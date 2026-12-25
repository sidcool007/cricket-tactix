#!/usr/bin/env bash
# Runs on a booted Android emulator: installs the debug APK, launches it, runs the in-app autotest
# (plays level 1 with real taps, checks reward + save), restarts the app and checks persistence,
# and fails on crashes/ANRs. Evidence (screenshots, logcat, device info) goes to $2.
#   ci/emulator_smoke.sh build/crickettactix-debug.apk ci-out
set -uo pipefail
APK="${1:?apk}"; OUT="${2:-ci-out}"; PKG="com.nerdfoxgames.crickettactix"; ACT="$PKG/com.godot.game.GodotAppLauncher"  # exported launcher alias (GodotApp itself is not exported)
mkdir -p "$OUT"
fail() {
  echo "SMOKE FAIL: $*"; adb logcat -d > "$OUT/logcat.txt" 2>&1 || true
  # Put the evidence in the job log itself so it can be read without downloading the artifact.
  echo "---- logcat: crashes, Godot and app lines (last 120) ----"
  grep -E "FATAL EXCEPTION|AndroidRuntime|Fatal signal|ANR in|DEBUG +:|libc +:|godot|Godot|GodotApp|crickettactix|am_crash|am_proc_died|Process .* has died|ActivityManager.*(crickettactix|Start proc|Displayed|Killing)" "$OUT/logcat.txt" | tail -120
  echo "---- running processes ----"; adb shell ps -A 2>/dev/null | grep -i crickettactix || echo "(crickettactix is not running)"
  exit 1
}
shot() { adb exec-out screencap -p > "$OUT/$1.png" 2>/dev/null || true; }
wait_for() { # pattern seconds
  local n=0; while [ $n -lt "$2" ]; do
    if adb logcat -d -s godot:I | grep -q "AUTOTEST FAIL"; then adb logcat -d -s godot:I | grep "AUTOTEST"; fail "in-app autotest reported a failure"; fi
    adb logcat -d -s godot:I | grep -q "$1" && return 0; sleep 2; n=$((n+2)); done; return 1; }

adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ]; do sleep 2; done
{ echo "== device"; adb shell getprop ro.product.model; adb shell getprop ro.build.version.sdk; adb shell wm size; adb shell wm density
  adb shell dumpsys display | grep -iE "cutout|DisplayInfo" | head -5; } > "$OUT/device.txt" 2>&1
adb install -r "$APK" || fail "install failed"
sleep "${SETTLE_AFTER_INSTALL:-20}"  # let package verification / dexopt / Play Protect finish (a launch right after install died once on API 34)
[ -n "${CUTOUT:-}" ] && { adb shell cmd overlay enable "$CUTOUT" >> "$OUT/device.txt" 2>&1 || echo "cutout overlay not available" >> "$OUT/device.txt"; }
adb logcat -c

# 1) plain cold launch must stay alive and render
adb shell am start -n "$ACT" >/dev/null; sleep 14
if [ -z "$(adb shell pidof "$PKG" | tr -d '\r')" ]; then
  # Observed on the API 34 emulator: the first launch right after install can die within ~0.1 s.
  # Do not hide it: dump the unfiltered log around the launch, warn loudly, retry once like a user would.
  echo "::warning::first launch after install did not survive (see 'first-launch diagnostics' above); retrying once"
  echo "---- first-launch diagnostics: the app's own log lines + activity lifecycle events ----"
  adb logcat -d -b all -v threadtime > "$OUT/first_launch_all_buffers.txt" 2>&1 || true
  APP_PID=$(grep -m1 "am_proc_start.*$PKG" "$OUT/first_launch_all_buffers.txt" | sed -E 's/.*am_proc_start: \[[0-9]+,([0-9]+),.*/\1/')
  echo "app pid at first launch: ${APP_PID:-unknown}"
  { grep -E "wm_(create|destroy|finish|pause|stop|resume|restart|relaunch|set_resumed|on_)[a-z_]*:.*(crickettactix|godot)|am_(proc_start|proc_died|kill|crash|anr|finish_activity|destroy_activity)[a-z_]*:.*(crickettactix|$APP_PID)|Fatal signal|FATAL EXCEPTION|ANR in" "$OUT/first_launch_all_buffers.txt"
    [ -n "${APP_PID:-}" ] && awk -v p="$APP_PID" '$3==p' "$OUT/first_launch_all_buffers.txt"; } | sort -u | head -250
  echo "---- activity state ----"; adb shell dumpsys activity activities 2>/dev/null | grep -iE "crickettactix|mResumed|ResumedActivity|topResumed" | head -10
  adb logcat -c
  adb shell am start -n "$ACT" >/dev/null; sleep 14
  [ -n "$(adb shell pidof "$PKG" | tr -d '\r')" ] || fail "app is not running after launch (also after one retry)"
  FIRST_LAUNCH_DIED=1
fi
shot "01_launch_menu"

# 2) in-app autotest, phase 1 (real taps through the real UI)
adb shell am force-stop "$PKG"; sleep 1
adb shell "run-as $PKG sh -c 'mkdir -p files && touch files/autotest'" || fail "cannot create the autotest trigger (debuggable build expected)"
adb logcat -c
adb shell am start -n "$ACT" >/dev/null
sleep 8; shot "02_autotest_playing"
wait_for "AUTOTEST phase1 PASS" 560 || fail "autotest phase 1 did not finish in time"
adb logcat -d -s godot:I | grep -E "AUTOTEST phase1 PASS" | sed "s/^/PERF /" | head -n 1
echo "PERF GL shader link errors in the autotest launch: $(adb logcat -d | grep -c 'Program linking failed')"
sleep 3

# 3) restart the process and verify persistence (phase 2)
adb shell am start -n "$ACT" >/dev/null
wait_for "AUTOTEST phase2 PASS" 150 || fail "autotest phase 2 (persistence after restart) did not pass"

# 4) normal launch again, then background/foreground cycle
adb shell am start -n "$ACT" >/dev/null; sleep 10; shot "03_menu_after_autotest"
adb shell input keyevent KEYCODE_HOME; sleep 3
adb shell am start -n "$ACT" >/dev/null; sleep 4
[ -n "$(adb shell pidof "$PKG" | tr -d '\r')" ] || fail "app died across background/foreground"
shot "04_after_resume"
adb shell dumpsys meminfo "$PKG" | grep -E "TOTAL|Graphics" | head -3 >> "$OUT/device.txt" 2>&1

# 5) performance + stress: cold-start timing, memory, then a monkey storm of random touches
mem_pss() { adb shell dumpsys meminfo "$PKG" | awk '/TOTAL PSS:|TOTAL +[0-9]/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+$/) {print $i; exit}}'; }
for i in 1 2 3; do
  adb shell am force-stop "$PKG"; sleep 2
  T=$(adb shell am start -W -n "$ACT" | tr -d '\r' | awk '/TotalTime/ {print $2}')
  echo "PERF cold start $i: TotalTime=${T:-?} ms"
  sleep 6
done
PSS0=$(mem_pss); echo "PERF memory before monkey: PSS=${PSS0:-?} KB"
# Random touches near the screen edge become the system Back gesture, and Back twice on the home screen exits the app by design.
# Use 3-button navigation for the storm so that cannot happen; the app's own exits are still logged (APP_EXIT) and told apart from crashes.
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1 || echo "NOTE: could not switch to 3-button navigation"
adb logcat -c
echo "---- monkey storm (3000 random touch/motion events, seed 4242) ----"
adb shell monkey -p "$PKG" -s 4242 --throttle 30 --pct-touch 75 --pct-motion 25 --pct-syskeys 0 --pct-appswitch 0 --pct-nav 0 --pct-majornav 0 --pct-trackball 0 --pct-anyevent 0 -v 3000 > "$OUT/monkey.txt" 2>&1 || true
tail -4 "$OUT/monkey.txt"
# Only this app's own crashes count: Monkey also reports crashes of system apps (e.g. the emulator's launcher) it taps outside our window.
if grep -E "// CRASH: $PKG|// NOT RESPONDING: $PKG|ANR in $PKG" "$OUT/monkey.txt" | grep -q .; then grep -E "// CRASH: $PKG|// NOT RESPONDING: $PKG" "$OUT/monkey.txt" | head -5; fail "monkey stress found a crash or ANR in $PKG"; fi
grep -E "// CRASH: " "$OUT/monkey.txt" | grep -v "$PKG" | sed 's/^/NOTE (not this app): /' | head -3
if [ -z "$(adb shell pidof "$PKG" | tr -d '\r')" ]; then
  # Two non-crash ways to end up here: the app's own exit rule (logged as APP_EXIT), or Android 10-style handling of the launcher
  # intent that Monkey sends at its start (Godot's activity template destroys the engine: "Destroying Godot Engine").
  # Real crashes (Fatal signal / FATAL EXCEPTION for this package) are still caught by the logcat check below.
  if adb logcat -d | grep -qE "APP_EXIT|OnGodotTerminating"; then
    echo "NOTE: the app exited without crashing during the storm ($(adb logcat -d | grep -oE 'APP_EXIT [a-z_]*|OnGodotTerminating' | head -1)); relaunching."
    adb shell am start -n "$ACT" >/dev/null; sleep 8
    [ -n "$(adb shell pidof "$PKG" | tr -d '\r')" ] || fail "app did not relaunch after its own exit"
  else
    fail "app is not running after the monkey storm and it did not exit by its own rule (crash?)"
  fi
fi
PSS1=$(mem_pss); echo "PERF memory after monkey: PSS=${PSS1:-?} KB"
if [ -n "${PSS1:-}" ] && [ "$PSS1" -gt 700000 ]; then fail "memory after monkey storm is above 700 MB PSS ($PSS1 KB)"; fi
adb shell dumpsys meminfo "$PKG" | grep -E "Native Heap|Dalvik Heap|Graphics|TOTAL" | head -6 | sed 's/^/PERF /'
shot "05_after_monkey"

adb logcat -d > "$OUT/logcat.txt" 2>&1
if grep -E "Process: $PKG|ANR in $PKG|Fatal signal [0-9]+ .*\($PKG|Fatal signal [0-9]+ .*\(s\.crickettacti" "$OUT/logcat.txt" | head -5 | grep -q .; then
  grep -E "Process: $PKG|ANR in $PKG|Fatal signal" "$OUT/logcat.txt" | head; fail "crash/ANR of $PKG found in logcat"; fi
grep -E "AUTOTEST" "$OUT/logcat.txt" | head
[ "${FIRST_LAUNCH_DIED:-0}" = "1" ] && echo "SMOKE PASS WITH WARNING: the first launch after install died once (retry worked); see diagnostics" || echo "SMOKE PASS"
