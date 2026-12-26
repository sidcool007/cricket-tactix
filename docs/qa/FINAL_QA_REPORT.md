# Final QA report: Cricket Tactix 0.3.5 (versionCode 9)

Evidence set: `docs/qa/evidence/G4-v0.3.5-final/` (gate run at commit ebde7ed; SHA-256 of every archived file in its `MANIFEST.txt`). The documents next to this one are generated from or point into it: `TRACEABILITY_MATRIX.md`, `TEST_COVERAGE.md`, `DEFECT_REGISTER.md`, `AUDIT_MASTER.md`, `CHANGELOG_AUDIT.md`.

## 1. Sign-off recommendation

| Question | Answer |
|---|---|
| Is the match engine, scoring, persistence and meta-progression correct as far as executable checks can show? | **Yes.** Every executed check passes in the final gate (details in section 4). |
| Is it fit to hand to testers as a debug build on real phones? | **Yes.** |
| Is it fit for a public store release? | **No, not yet.** No physical device has been used (touch feel, haptics, audio, real frame rate, heat, battery are UNTESTED), there is no release signing, and the privacy policy still needs the owner's contact address. These are listed as open items, not as passed checks. |

Quality assessment (a judgement, labelled as one): the rules engine, scorekeeping, saves and progression are now the best-evidenced part of the product (13,630 unit checks, 65 rule requirements, 99 module checks, 35 re-introduced defects all caught). The presentation layer is verified for layout, text, navigation and flow, but "feels good on a phone" has not been established. The repository started this project rated 0/10 by the owner; I would put the verified engineering at about 8/10 and the unproven end-to-end product at about 6/10 until a phone has been used for a week.

## 2. Modules inspected

All modules in `AUDIT_MASTER.md`: menu and navigation, match setup, match engine and rules, bowling flow, match screen and overlays, result and scorecard, commentary, Quick Match, Tactix Cup, Challenges, Daily, interrupted-match recovery, career and stats, achievements, settings, How To Play, teams and data, AI, calibration, persistence, architecture and privacy, animation/audio/haptics, performance, Android build. The eight required journeys were each executed (section 4).

## 3. Defects found and fixed

17 defects in the product (1 P1, 5 P2, 10 P3, 1 P4), 10 earlier defects from the preceding rounds listed for completeness, and 9 defects in the test tooling itself that the self-tests exposed. Full table with reproduction, root cause, correction and regression test: `DEFECT_REGISTER.md`. The ones that matter most:

* **QA-D004 (P1)** a finished match was lost if the app was killed between the last ball and the result being recorded. Reproduced with a real SIGKILL (`evidence/defects/QA-D004-lost-final-result/`), fixed, regression-tested (Q-REC-01..04, kill journeys, mutations).
* **QA-D001 (P2)** Cup net run rate was understated six-fold (before/after evidence in `evidence/defects/QA-D001-nrr/`).
* **QA-D010 (P2)** a damaged profile silently became an empty career.
* **QA-D014 (P2)** commentary did not name a wicket that fell on a wide or no-ball.
* **QA-D017 (P2, performance)** the match screen issued 1,965 to 2,993 draw calls per frame (the menu: 147) because the scenery was redrawn live. Now about 150 (`evidence/perf_drawcalls_before_after.txt`). On the CI emulators the scripted bot needs 1.4 to 2.8 times less time per button press than before the change (seconds per press, commit e52e7ca versus ebde7ed: Android 10 0.21 to 0.15, 14 0.42 to 0.22, 15 0.54 to 0.27, 16 0.54 to 0.19; one run per commit on shared CI runners, so indicative only; `evidence/G4-v0.3.5-final/ci/emulator_perf_excerpt.txt`).
* **One finding that was not resolved:** QA-D016, a layout warning that appeared once in one gate run and could not be reproduced in 18 re-runs. The suspected causes were removed and a permanent two-line case was added, but it is recorded as "hardened, unproven" and not as fixed.

## 4. Tests executed (all numbers from the archived G4 run)

| Suite | Executed | Passed | Failed |
|---|---|---|---|
| Engine unit and invariant checks | 13,630 | 13,630 | 0 |
| Rule and design requirements (`R-*`) | 65 | 65 | 0 |
| Module checks (`Q-*`, 15 areas) | 99 | 99 | 0 |
| Engine fuzzer | 100 random matches | no invariant violation | 0 |
| Re-introduced defects (the checks must fail) | 35 (32 module, 3 engine) | 35 caught | 0 missed |
| Journeys through the real app (J1, J3, J4, J5, J7) with the saved profile read back | 5 | 5 | 0 |
| SIGKILL then relaunch then resume | 4 cases | 4 | 0 |
| UI chaos soak (random taps, Back, pause/resume, window resizes, kill/restore) | 3,001 actions | 0 soft-locks, 0 invariant violations, 0 touch targets under 82 px | 0 |
| Layout audit (clipping, overlap, size, off-screen, dead buttons) | 89 screens at 4 sizes | 0 errors | 0 |
| Screenshots | 89 | none blank | 0 |
| Calibration (150 matches) | 8.07 runs/over, dot 41.3%, boundary 15.9%, 5.98 wkts/innings, chase win 54% | all inside the project's bands | 0 |
| Exploit sweeps | smart batting 37% vs best fixed 13%; best fixed bowling 30% vs coach 70% | no dominant fixed strategy | 0 |
| Draw-call budget (600) | 89 screens, worst 225 | | 0 |
| GitHub Actions on Android 10, 14, 15, 16 emulators + APK invariants + test job (commit ebde7ed) | 6 jobs | 6 | 0 |

Failures that occurred during the audit and what happened to them (nothing was hidden):

* Gate G1: the QA-mutation stage failed (6 of 32 mutations not caught: one test was weak, four mutations did not compile, one pattern was stale). Corrected; re-run in G2 to G4, all caught. See `evidence/G1-v0.3.5-candidate/NOTE.txt`.
* Gate G1: the layout audit reported 4 warnings (QA-D016, above).
* CI on commit c529438: red, because the engine mutation check addressed its target by line number. Fixed; CI green afterwards.
* Before each fix, the new check was run on the unfixed code and failed (`evidence/defects/*/before_fix.txt`).

## 5. Performance results

| Measurement | Result | What it is, and is not |
|---|---|---|
| Draw calls per frame, match screen | 1,965 to 2,993 before, 138 to 179 after; worst of 89 audited screens 225 | Renderer batching count under software GL. Not a frame time. |
| Cold start on emulators | 0.6 to 1.2 s (CI logs, 3 launches each) | Software-rendered emulators on shared CI runners |
| Memory (PSS) after a 3,000-event monkey storm | 185 to 238 MB | Emulator. Rises by up to 52 MB during the storm; not investigated further |
| AI decision cost | 17 ms per AI ball on this server CPU (`evidence/perf_probe_v0.3.4.txt`) | A phone CPU may be several times slower; never measured there |
| Match pacing | T20 about 28 min at 5 s thinking, T5 about 7 min | From the game's own animation timings |
| UI bot frame samples (`DRIVE PERF`) | median 52 to 126 ms of script time per frame | Taken with the bot scanning the whole scene each frame at 8x animation speed on a software renderer. An upper bound for that setup. **Do not read it as a game frame rate.** |

Not measured at all: frame rate on a phone, GPU time, battery, temperature, low-storage behaviour on a device.

## 6. Remaining limitations and open items

1. **No physical device** (UNTESTED): touch feel at real size, haptics, audio output, gesture navigation, real GPU frame time, thermal and battery behaviour, low-storage handling.
2. Every emulator launch logs 4 "Program linking failed" GL messages (also in the 0.3.4 logs). The app renders and every check passes; the cause is unexplained and could be specific to the software GL (K-05).
3. Android 10 launcher re-launch can restart the engine (stock export template behaviour). Progress is not lost (K-01).
4. QA-D016 is hardened, not proven.
5. Calibration is against the project's own bands, not against real match data.
6. Release signing, store listing, rights-cleared real content and the owner's contact address in the privacy policy are not done (out of the agreed scope or owner decisions).
7. Out of scope by the mandate and therefore not audited: online multiplayer, real-player database, colour-blind mode, TalkBack, DLS, rain, Test and ODI, auctions, custom field placement.

## 7. Build and install results

| Item | Result |
|---|---|
| Local debug build | `build/CricketTactix.apk`, 81,348,405 bytes, SHA-256 `97884a131754fd1c2434b1becdc7dcf4988540c9560de97d9e7d3af283870100`, package `com.nerdfoxgames.crickettactix`, versionName 0.3.5, versionCode 9, minSdk 24, targetSdk 36, ABIs arm64-v8a and armeabi-v7a, permission VIBRATE only |
| `ci/check_apk.sh` (package id, permissions, adaptive icon, 64-bit) | passed |
| Signature | verifies with APK Signature Scheme v2 and v3. **Debug certificate.** This is not a release build and cannot go to a store. |
| Install and run | CI installs and runs the CI-built debug APK of the same commit on Android 10, 14, 15 and 16 emulators: cold start, a scripted match, kill and resume, pause and resume, monkey storm, all passed. This local file was not itself installed on a device. |

## 8. How to reproduce everything

```
tests/qa_full.sh <label>        # about 35 minutes: all.sh full, journeys, kill journeys, both mutation harnesses, then archives to docs/qa/evidence/<label>/
python3 tools/qa_trace.py docs/qa/evidence/<label> > docs/qa/TRACEABILITY_MATRIX.md
python3 tools/qa_coverage.py docs/qa/evidence/<label> > docs/qa/TEST_COVERAGE.md
```
