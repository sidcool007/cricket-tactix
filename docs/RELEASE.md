# Release checklist (Google Play)
Status: **not released.** Everything below that needs the owner's identity is marked OWNER.

## 1. Signing (OWNER, never commit)
Create the upload keystore once and keep it and its password outside the repository (password manager plus an offline backup; losing it blocks updates):
`keytool -genkeypair -v -keystore crickettactix-upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000`
In Godot: Project > Export > Android, set Release keystore, user and password through the editor settings or the `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables. `*.jks`, `*.keystore` and `*.apk` are git-ignored.

## 2. Build
Play requires an Android App Bundle: enable "Use Gradle Build" and export an AAB (needs the Android build template and a full Android SDK; the debug APK path used so far does not need them). Keep `package/unique_name` = `com.nerdfoxgames.crickettactix`, raise `version/code` for every upload, keep arm64-v8a, target the current required API level. Permissions must stay VIBRATE only (`ci/check_apk.sh` enforces this on the APK).

## 3. Before uploading
- Run on at least one physical phone (see docs/DEVICE_TEST_PLAN.md) and read the log. Not yet done.
- Profile a release build for frame rate on a mid-range phone. Not yet done.
- Install the AAB through an internal testing track and play a full match and a cup.

## 4. Store listing (draft text, edit freely)
- Title: Cricket Tactix
- Short description (80): Offline T20 cricket where every ball is a decision. No ads.
- Full description: Captain a T20 side against a smart AI. Pick a batting intent every ball, choose your bowler's delivery, set the field and read the match. Five batting intents and four difficulty levels, from Rookie to Legend. Tactix Cup, eight challenges, career stats, XP and achievements. Plays fully offline, no ads, no purchases, no account. All teams and players are fictional.
- Category: Sports. Content rating questionnaire: no violence, no gambling, no user-generated content.
- Needed assets: 512x512 icon (`store/icon_512.png`, done), 1024x500 feature graphic (not made), 2 to 8 phone screenshots (take on a real phone).

## 5. Data safety form
Collects nothing. No analytics, no ads, no network permission, no account. Data stays on the device in the app's private storage; uninstalling removes it.

## 6. Privacy policy (host this text at a public URL; Play requires one)
"Cricket Tactix, by The Nerd Fox Games Studio, does not collect, store on a server, share or sell any personal data. The game works offline and requests only the vibration permission, used for haptic feedback, which you can turn off in Settings. Game progress is saved only on your device and is removed when you uninstall. Contact: (OWNER: add a studio contact address here)."

## 7. Other OWNER items
- Play Console developer account (one-time fee, set by Google).
- Check the name "Cricket Tactix" and the studio name for trademark conflicts in the target markets.
- Decide any monetisation later; CLAUDE.md requires approval before adding it.
