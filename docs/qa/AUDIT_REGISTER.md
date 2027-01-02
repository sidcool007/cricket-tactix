# AUDIT REGISTER (module by module)

Status: V verified by executed tests and inspection, P partly, U unverified. "Last inspected" is the round. Findings point to `DEFECT_REGISTER.md`.

| Module | Inspected | Status | Evidence | Open findings |
|---|---|---|---|---|
| Startup, scene management, autoloads (`main.gd`, `game.gd`) | R5 | P | Journeys J1,J3..J7, chaos soak, recovery | `game.gd` large (maintainability) |
| Navigation and Android back | R5 | V | Chaos soak (Back, pause/resume, resize), journeys | none |
| Main menu, modes | R5 | V | Screenshots, layout audit | Career icon duplicated the Cup (fixed R5) |
| Match setup (format, teams, XI, toss) | R5 | V | Q-SETUP, journeys, spec rules | faint selected state (OPEN 8) |
| Resolver, odds (`resolver.gd`) | R5 | V | unit, odds-vs-resolved 0.32 pts, 3 engine mutations, 51 QA mutations | none |
| Match engine rules (extras, wickets, strike, overs, targets, super over) | R5 | V | 13,678 checks, 65 rule reqs, fuzzer, reconciliation in 500+ soak matches | none |
| AI (`ai.gd`) | R5 | P | no hidden info checks, skill sweep, exploit sweeps | difficulty 3 pending; credibility unjudged by humans |
| Match UI (scoreboard, field, tiles, overlays) | R5 | P | Layout audit, screenshots, odds overlay reviewed | no human test |
| Bowler picker, field overlay | R5 | P | Q-UX, screenshots | none |
| Pause, save and exit, recovery | R5 | V | kill/resume journeys, Q-REC, 24 interrupted seasons | device lifecycle not exercised |
| Result and scorecards | R5 | V | reconciliation, screenshots (result, scorecard) | none |
| Tactix Cup | R5 | V | cup integrity, journeys, Q-CUP | none |
| Challenges (8) and Daily | R5 | V | journeys, Q-CHAL, Q-DAILY (UTC, streak, duplicates) | none |
| Career statistics, achievements | R5 | V | Q-CAR, Q-ACH, profile soak 150 | none |
| Teams and player data | R5 | V | Q-CONT, name guard, roster editor tests | ratings cluster (several equal 71s), design choice |
| Career modes (Captain, Player) | R5 | P | 24 simulated careers, Q-LIFE 24 checks, screenshots | found and fixed QA-D021..D029; unplayed by humans |
| Settings and onboarding | R5 | V | Q-SET, Q-HOW, first decision in 6 taps | none |
| Persistence and migration | R5 | V | SaveStore tests, corrupted data, schema checks | none |
| Audio, haptics | R5 | U | settings respected | never heard on a device |
| Animation, trails, confetti | R5 | P | animation cannot change outcome (tests) | feel unjudged |
| Performance | R5 | U | draw-call budget, emulator timings | no device |
| Android build, signing, permissions | R5 | P | `ci/check_apk.sh`, signature v2 and v3, VIBRATE only, 4 emulators | debug-signed; no release build; no device |
| Hundred rules: ends, strike, consecutive bowling, super over (`cricket_match.gd`, `rules.gd`) | R9 | V | Q-FMT-11, Q-FMT-12, event-sequence referee, M98, M99, M102 | official playing conditions not checked (FORMAT_RULES.md "verify" cells) |
| AI probability model (`ai.gd`, `resolver.gd`) | R9 | P | `tests/ai_resolver.gd`: distance to observed 0.043 against 0.087 (T20) and 0.076 (Hundred); exploit sweeps | benchmarked for T20 and the Hundred only; fielding sweep shows no benefit from the adaptive field choice (EXPLOIT_REPORT E4c) |
| Match save validation (`CricketMatch.save_problem`) | R9 | V | Q-REC-09 (13 kinds of damage), Q-REC-10, fuzz assertion after every ball in 240 matches, M100, M101, M103, M104 | career, Cup and profile validators not deepened |
| Scorecard and event consistency | R9 | V | `tests/event_sequence.gd` 240 matches, 1,682,929 checks; byte-identical replay | career and tournament statistics not reconciled against the event history |
| Daily challenge clock handling (`game.gd` 607-632) | R9 | P | inspection only | EXPLOIT_REPORT E1 (clock set forward locks the daily), E2 |
| Save format and compression (`save_store.gd`, v3 zstd) | R7 | V | Q-REC-09/10/11, spec R-PERSIST-*, four kill -9 journeys, mutation M106, perf probe (Test checkpoint 1.3 MB to 70 KB) | none |
| Coach hint reasons (`ai.gd hint_intent`) | R7 | P | Q-HINT-01 forced chases, mutation M107, `tests/hint_honesty.gd`, docs/qa/EXPLAINABILITY.md | other reason branches not sampled at scale; QA-D039 fixed |
| UI overhaul components (`avatar.gd`, `moment.gd`, `floodlit*.gd`, `tile.gd`, bowler cards, menu, result) | R7 | P | layout audit 121 screens, UI bots, draw-call budget, screenshots, Q-UX/Q-OVL checks, mutation M36 | no human taste test; no physical device |
| Replayability and individual statistics | R7 | P | `tests/replay_study.gd` in the gate, `tests/individual_stats.gd` (report), docs/qa/REPLAYABILITY.md, STATISTICS_CREDIBILITY.md | K-09 individual spread looks wide; AI-versus-AI only |
| Opening screens (studio card, game splash, About page, boot splash) | R8 | P | layout audit and screenshots at three sizes, UI bots, chaos soak | no device; no human judgement |
| Commentary wording (`commentary.gd`) | R8 | V | R-COMM-TRUTH, Q-COMM-01, commentary variety guardrail row | wording quality unjudged by people |
| Test batting and difficulty (`ai.gd test_intent`) | R8 | P | Q-FMT-14, mutation M108, full-AI Test UI bot | effect sizes small; no human test |
| Batter momentum and spread (`resolver.gd` conf knobs) | R8 | P | individual statistics guardrail row, calibration bands all formats | K-09 ducks explained by the tail only; approximate public context |
