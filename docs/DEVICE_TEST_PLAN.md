# Device test plan (manual, before any store release)

Run on at least: a 2 GB-RAM Android 10 phone, a mid-range Android 13+ phone, a tall 20:9 phone with gesture navigation, a phone with a notch or camera cut-out.

| # | Check | Pass when |
|---|---|---|
| 1 | Install the debug APK, open it | Studio splash (fox), then game splash, then menu, under 4 s on the slow phone |
| 2 | Play a full T20 as batter, tapping 1, 2, 3, 4, 6 | 3 usually scores 3; 6 sometimes gets out; no freeze; sounds and haptics on every ball |
| 3 | Boundary, six, wicket | Distinct sound and vibration pattern each, no crash |
| 4 | Settings: music, effects, crowd sliders, mute, vibration off | Takes effect immediately, persists after restart |
| 5 | Home button mid-ball, return after 1 minute | Resumes at the last resolved ball, audio returns |
| 6 | Kill the app mid-over, reopen, CONTINUE MATCH | Same score, same bowler, same over |
| 7 | Rotate / split-screen / font scale 130% | Layout intact, nothing under system bars |
| 8 | Airplane mode | Everything works (the app has no internet permission) |
| 9 | Low storage (fill the phone) | Message shown on save failure, game keeps running |
| 10 | 30 minute session, then profile in Android Studio or `dumpsys meminfo` | No steady growth in memory, no thermal throttling dialog |
| 11 | Back gesture on every screen | Never exits mid-match without confirmation |
| 12 | Uninstall, reinstall | Fresh profile, no leftovers |

Log anything that fails with the device model, Android version and `adb logcat` excerpt.
