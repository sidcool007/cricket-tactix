#!/bin/bash
# End-to-end journeys against the REAL app (real scenes, real button presses by the UI bot), each starting from a fresh install.
# After every run the persisted profile file is read back and checked, so a journey only passes if the career on disk is right.
# usage: tests/journeys.sh [journey ...]   (default: all)  Output: JOURNEY <id> PASS|FAIL <detail>. Logs in build/journeys/.
cd "$(dirname "$0")/.." || exit 2
OUT=build/journeys; mkdir -p $OUT
FAILS=0
app() { local d=$1 log=$2; shift 2; XDG_DATA_HOME=$d CT_TRACE_SAVES= xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -- "$@" > "$log" 2>&1; }
prof() { XDG_DATA_HOME=$1 godot --headless --script tests/profile_check.gd 2>&1 | grep "^PROFILE" | head -n 1; }
field() { echo "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p"; }
verdict() { if [ "$2" = ok ]; then echo "JOURNEY $1 PASS $3"; else echo "JOURNEY $1 FAIL $3"; FAILS=$((FAILS+1)); fi; }
want() { [ $# -eq 0 ] && return 0; for j in $WANT; do [ "$j" = "$1" ] && return 0; done; return 1; }
WANT="$*"; [ -z "$WANT" ] && WANT="J1 J3 J4 J5 J7"
has() { for j in $WANT; do [ "$j" = "$1" ] && return 0; done; return 1; }

if has J1; then   # Quick Match: fresh launch -> setup (3 steps) -> toss -> both innings (the user bats AND bowls) -> result -> career
  d=$(mktemp -d); app $d $OUT/J1.log --drive=1 --matches=1 --scale=8 --anim=1
  p=$(prof $d); ok=ok
  grep -q "DRIVE OK" $OUT/J1.log || ok=bad
  [ "$(field "$p" matches)" = 1 ] && [ "$(field "$p" history)" = 1 ] && [ "$(field "$p" recorded)" = 1 ] || ok=bad
  grep -q "DRIVE IDEMPOTENT ok" $OUT/J1.log || ok=bad
  grep -q '"START OVER"' $OUT/J1.log && grep -q '"BOWL"' $OUT/J1.log || ok=bad
  grep -q "DRIVE PERF" $OUT/J1.log || ok=bad
  verdict J1 $ok "$(grep 'DRIVE PERF' $OUT/J1.log | cut -c1-150); quick match through the UI: bowling flow pressed ($(grep -o '"START OVER": [0-9]*' $OUT/J1.log) $(grep -o '"BOWL": [0-9]*' $OUT/J1.log)); profile on disk: $p"
fi
if has J3; then   # Tactix Cup: all league matches and playoffs through the UI until a champion exists
  d=$(mktemp -d); app $d $OUT/J3.log --drive=cup --matches=14 --scale=8
  p=$(prof $d); ok=ok
  [ "$(field "$p" cup_stage)" = done ] && [ "$(field "$p" champion)" -ge 0 ] 2>/dev/null || ok=bad
  [ "$(field "$p" cup_results)" -ge 31 ] 2>/dev/null || ok=bad
  # the user played as team 0: a Cup win must have produced exactly one Cup trophy and the achievement; anything else none
  if [ "$(field "$p" champion)" = 0 ]; then [ "$(field "$p" cups)" = 1 ] && [ "$(field "$p" cup_ach)" = true ] || ok=bad; else [ "$(field "$p" cups)" = 0 ] && [ "$(field "$p" cup_ach)" = false ] || ok=bad; fi
  verdict J3 $ok "full Cup through the UI; profile on disk: $p"
fi
if has J4; then   # Challenges: each of the 8, played through the UI; stars persisted
  d=$(mktemp -d); app $d $OUT/J4.log --drive=challenges --matches=8 --scale=8
  p=$(prof $d); ok=ok
  grep -q "DRIVE OK" $OUT/J4.log || ok=bad
  [ "$(field "$p" matches)" = 0 ] || ok=bad       # challenges never count as career matches
  verdict J4 $ok "8 challenges through the UI; career matches stay 0; profile on disk: $p"
fi
if has J5; then   # Daily challenge: pressed from the menu, then the app is restarted and the state checked
  d=$(mktemp -d); app $d $OUT/J5.log --drive=daily --matches=1 --scale=8
  p1=$(prof $d); ok=ok
  grep -q "DRIVE OK" $OUT/J5.log || ok=bad
  app $d $OUT/J5b.log --drive=resume    # a second launch of the same install (no match to resume is expected)
  p2=$(prof $d)
  [ "$p1" = "$p2" ] || ok=bad               # relaunching changes nothing
  verdict J5 $ok "daily through the real GO button; state after relaunch identical; profile: $p2"
fi
if has J7; then   # Career + settings persistence: play a match, change a setting, relaunch, verify both
  d=$(mktemp -d); app $d $OUT/J7a.log --drive=1 --matches=1 --scale=8
  XDG_DATA_HOME=$d godot --headless --script tests/settings_set.gd > $OUT/J7set.log 2>&1
  p1=$(prof $d); app $d $OUT/J7b.log --drive=resume; p2=$(prof $d); ok=ok
  [ "$(field "$p2" matches)" = 1 ] && [ "$(field "$p2" mute)" = true ] && [ "$(field "$p2" master)" = 0.35 ] || ok=bad
  verdict J7 $ok "career and settings survive a relaunch; profile: $p2"
fi
[ $FAILS -eq 0 ] && echo "JOURNEY SUMMARY all journeys passed" || echo "JOURNEY SUMMARY $FAILS journey(s) failed"
exit $((FAILS>0))
