#!/usr/bin/env bash
# Verifies an APK against the project's release invariants. Usage: ci/check_apk.sh path.apk [aapt path]
set -euo pipefail
APK="${1:?apk}"
AAPT="${2:-aapt}"
B="$("$AAPT" dump badging "$APK")"
echo "$B" | grep -E "^package:|targetSdkVersion|sdkVersion|native-code"
grep -q "name='com.nerdfoxgames.crickettactix'" <<<"$B" || { echo "FAIL: package id is not com.nerdfoxgames.crickettactix"; exit 1; }
# the only permission allowed is VIBRATE (haptics); anything else (INTERNET, storage, ...) is a regression
PERMS="$(echo "$B" | grep "^uses-permission" | sed -E "s/.*name='([^']+)'.*/\1/" | sort -u | tr '\n' ' ')"
echo "permissions: ${PERMS:-none}"
for p in $PERMS; do [ "$p" = "android.permission.VIBRATE" ] || { echo "FAIL: unexpected permission $p"; exit 1; }; done
ADAPTIVE="$(unzip -l "$APK" | grep -E "res/.*anydpi.*\.xml" || true)"
echo "adaptive icon resources: ${ADAPTIVE:-none}"
[ -n "$ADAPTIVE" ] || { echo "FAIL: no adaptive launcher icon"; exit 1; }
grep -q "native-code: 'arm64-v8a'" <<<"$B" || { echo "FAIL: no arm64-v8a (64-bit) native code"; exit 1; }
grep -q "armeabi-v7a" <<<"$B" || echo "NOTE: no armeabi-v7a build: 32-bit-OS phones (common on budget Android Go devices) cannot install this APK"
ZIPALIGN="$(dirname "$AAPT")/zipalign"
if [ -x "$ZIPALIGN" ]; then
  "$ZIPALIGN" -c -P 16 -v 4 "$APK" > /tmp/zipalign.txt 2>&1 && echo "16 KB zip alignment: OK" || echo "NOTE: not 16 KB aligned (Godot 4.4 templates; required for Play from Godot 4.5)"
fi
echo "APK size: $(stat -c %s "$APK") bytes"
echo "APK checks passed (package id, VIBRATE-only permissions, adaptive icon, 64-bit)"
