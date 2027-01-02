# Changelog

## 0.8.0 (new look, saves, explainability, final audit)
- **Look.** A night-ground broadcast style (`docs/UX_OVERHAUL.md`): floodlit menu scene, drawn player portraits, team-colour moment banners with screen shake (four, six, wicket, fifty, century, wide, no ball), a matchup strip, a portrait bowler picker, a tinted result hero, calmer selectable tiles.
- **Saves.** Checkpoints are zstd-compressed (save format version 3; versions 1 and 2 still load): a five-day Test checkpoint falls from 1.3 MB to about 70 KB (Q-REC-11, M106).
- **Performance.** The backdrop is baked to one texture (menu draw calls about 240 to 76; the full-Test UI bot 9+ minutes and timing out, to 296 s). Measurements and a security review are in `docs/qa/PERFORMANCE_SECURITY.md`; `tests/perf_session.gd` times a long session.
- **Fixes.** A detached layout container on the menu (leaked an object), the bowling card overflowing on long names, and the gate's screenshot stage reading an earlier run's log.
- **Opening.** The studio card and the game splash now sit on the same floodlit ground as the menu (the boot background is the studio navy, with no engine logo); the fox mark is on the About page.
- **Gameplay.** A Test batter's choices follow the difficulty level (K-07); set batters make fewer hundreds (K-09: momentum cap 7 to 4, settling in 5 to 3; hundreds 9.6 to 4.6 per 100 innings, team bands unchanged).
- **Commentary.** More wordings for wides, no-balls, byes, leg-byes, dots and dismissals (the most repeated dot line fell from 76 to 41 uses in 30 matches); a variety guardrail is in the gate.
- **Cleanup.** Removed dead code (the old backdrop, banner label, an unused matchup line, two unused functions, the old menu hero art).
- Version 0.8.0, versionCode 14.

## 0.7.0 (every format, a calendar, dual duty)
The match engine and the careers grow up: six formats, a season calendar, and the rule that a person can only be in one place in a week. Rules and numbers are in `docs/FORMATS.md` and `docs/CALENDAR.md`.
- **Formats.** T5, T10, T20, **The Hundred** (100 balls in sets of five), **ODI** (50 overs, field limits 2/4/5 by phase, ten-over bowler quota) and **Test** (four innings, no overs limit, about 72 overs of play a day over five days, declarations, follow-on at a lead of 200, wins by an innings, runs or wickets, draws). A format is a rules dictionary (`Rules.make`); the engine reads balls per over, quotas, field limits and a scoring tempo from it, and an old save loads as T20. The setup screen starts all six.
- **Test cricket.** The batting captain can DECLARE; a leading captain is asked whether to enforce the follow-on (the AI decides by lead and time); the break screen says whose turn it is, the lead or the target and the overs left; the HUD shows innings, day and lead; SIM OVER plays ten overs while you are batting. The AI declares and enforces by rules of thumb on lead and time left.
- **Calendar.** A season is 40 weeks. Every team a person is with plays every competition of its level: Club T10 Blast; State T20 Trophy, One-Day Cup and Championship (Test); Franchise T20 League and Hundred; Nations T20 League, One-Day Series and Test Series, and one world event a season (T20 in even seasons, the One-Day Championship in seasons 1, 5, 9 and the Test Championship in seasons 3, 7, 11). Fictional names.
- **Dual duty.** A player is with up to three teams at once (a state team, a club or league team, a country) and can captain each. When two of his teams play in the same week the higher duty (country, league, state, club) gets him and the other plays without him: the match is played at once, he is not in the XI, a stand-in captain leads, the result counts in the table, it is not held against his captaincy, and a note tells him what happened. A coach with a club and a country has the same clashes; his assistant runs the lower side. The CALENDAR screen shows the next fixtures with ON DUTY / WITHOUT YOU.
- **Morale actions.** A coach or captain can lift the fans, the squad and the board: meet the fans, open training, praise the players, a bonding camp, brief the board, talk to the unhappy (coach), rally the dressing room (captain). Each costs morale points (four to start, half a point for every match played, at most eight); a full stand gains less than an empty one, and a board listens less in a losing slide. They move the three meters only, never the odds of a ball.
- **Speed.** 1x, 2x, 3x and SKIP.
- **Careers.** A call-up now adds a team instead of replacing one; figures are kept per league and brought to one scale per format, so an ODI or a Test counts like a T20 towards a call-up.
- **Tests.** Q-FMT-01..10, Q-CAL-01..12, Q-ACT-01..05, Q-SPD-01 (`calfmt` section), mutations M82-M97, `tests/format_calib.gd` (per-format calibration, gate bands), `tests/fuzz_formats.gd` (every format, with a referee that recomputes each Test result from the innings), `tests/sim_cal.gd` (calendar and dual-duty seasons), UI bots that play a whole ODI, Hundred and Test through the real screens.
- Version 0.7.0, versionCode 13.

## 0.6.0 (careers with consequences)
A career is a job: it can be earned, lost and offered. Rules and limits are in `docs/JOBS.md`.
- **Coach career.** A coach holds at most one club (Club, State or Franchise) and one country at a time; with both he plays two Cups a season. Each job has a board with a season objective taken from the squad's rating rank and the board's ambition (patient, balanced, demanding) and three meters: board confidence, fan mood and squad spirit. Results move them (an upset moves them more), fans want runs as well as wins, and players left out of the side become unhappy; with low spirit the player who waited longest asks to leave. Meeting the objective raises reputation, missing it badly gets the coach sacked, and a sacked coach is always offered a club job so a career can never get stuck.
- **Offers.** After each season clubs and countries notice reputation: a State job needs 34, a Franchise job 54, a country 70 and two seasons as a coach. An employed coach is only tempted by a bigger job; he can resign between seasons for a small reputation cost.
- **Player career: earning the captaincy.** A player becomes a candidate at 24 with two seasons at the team, 25 matches, temperament 55 and reputation for the level; the board still chooses (about one season in two). A captain leads one team per slot (club or league, state, country), has board, fan and team meters and an objective, and loses the armband (and has to wait three seasons) if he misses it badly without leading by example. A call-up hands the captaincy of the old team over. As captain he chooses the bowler of every over and the field.
- **Screens.** Coach and player career hubs show the board, fans and squad meters, the season review, job offers (ACCEPT) and, for a player, the captaincy checklist and the board's offer. The career hub now scrolls with its main buttons pinned (long pages used to push SQUAD and END CAREER off the screen).
- **International league** is closed: nobody is promoted into it or relegated out of it (a coach reaches a country through an offer).
- **Gate fixes.** The season-resume soak and one assistant-coach check were stale and are repaired (G8).
- **Tests.** Q-JOB-01..14 and Q-CAP-01..09, mutations M66-M81, simulations `tests/sim_jobs.gd` (three coach policies) and `tests/sim_cap.gd` (player to captain), new layout-audit states.
- Version 0.6.0, versionCode 12.

## 0.5.0 (assistant coach)
For captains and coaches who want to run the team rather than tap every ball.
- **Assistant coach (match option, default on in a Captain Career).** You choose the bowler each over, the bowling plan (CONTROL, NORMAL, ATTACK), the line (OFF, STUMPS, LEG) and, if you want, the ball (a yorker, a slower ball, a googly). The coach bowls every ball inside that plan, choosing from the same odds you can see. Batting: DEFEND, BALANCED, ATTACK or AUTO; the coach picks each shot from the situation. COACH ON/OFF takes the ball back to you at any moment. The coach only advises on the field: it sets a field for you each over, you may change it any time, and a late suggestion appears as an APPLY button. (`docs/COACH.md`)
- **Custom field.** Besides the seven presets the captain can place all nine fielders: tap a fielder, tap where he should stand. Fielders are named for where they stand, the layout is checked against the powerplay and normal limits before it is accepted, it changes the real odds and it survives a save and reload.
- **Injuries, healing and replacements (career leagues).** Players get hurt after matches (fast bowlers most, fitter players less), heal match by match and the off-season; the assistant coach never picks an injured player, replaces him with the best fit player and reports to you on the career screen. You cannot select an injured player in the squad; they are marked OUT with the matches remaining. Your own created player in a Player Career is never injured. Not built: injuries during a match, substitute fielders.
- **Fault injection.** A career, saved match or cup with a valid checksum but a wrong shape is refused safely instead of crashing; one wrong-typed profile field keeps its default and the rest loads.
- **Simulations.** Long-horizon career and soak simulations are part of the full gate (`tests/sim_career.gd`, `tests/sim_soak.gd`); they found and fixed six career bugs.
- **UI.** New Career icon, equal role chips on the team list, a next-match card and a default, explained training focus in the career hub.
- Version 0.5.0, versionCode 11.

## 0.4.0 (player-perspective update)
From a critical look at the game as a player: the odds were hidden, ratings barely mattered, the content was thin and there was no reason to come back.
- **You can see your chances.** Each of the five shots shows the runs a ball you can expect and your chance of getting out; ODDS lists every outcome (dot, 1, 2, 3, 4, 6, out). Delivery tiles and the bowler picker show the same for bowling (rating, wicket chance, runs a ball against the batter on strike). The figures are the resolver's own arithmetic and match 40,000 resolved balls to within 0.32 percentage points.
- **Ratings matter more.** A weak batter against an elite bowler is dismissed about 1.7 to 2 times as often as an elite batter against a weak bowler, with far fewer sixes and more dots (before: about 1.6 times; measured again after the content rewrite). Team strength gaps are smaller (the best team beats the worst about 61-68%, it was 92-96%) while stars and weak links inside a squad are bigger. The cost, measured: fewer close finishes (docs/CALIBRATION.md).
- **Career modes.** Captain Career and Player Career over four leagues (Club, State, Franchise, International): ageing, development, retirement, youth, promotion and relegation, academy prospects, create-a-cricketer, play only your own batting and bowling, training focus (docs/CAREER.md).
- **Roster editor.** Edit team names, codes and player names, copy the whole roster as text and paste it back (validated; a bad paste changes nothing). The built-in content stays fictional.
- **Content.** New invented name pools (the old pools could form real cricketers' names), unique surnames per squad, age and potential for every player, plain-language tags ("Struggles against the short ball"), age in the squad list.
- **UI.** Menu without duplicate entries, Cup shortcut and career shortcut, match length shown in setup instead of a promise of ODI and Test, runs-over-the-match chart on the result, possessives fixed, one-time tips at the first shot and first bowler choice.
- **Fixes.** The menu showed v0.3.4 on the 0.3.5 build; the scenery performance work of 0.3.5 now caches one texture per field size.
- **Simulation round (found by long-horizon simulations, then fixed).** `tests/sim_career.gd` plays whole careers (captain and player, every role, 25 seasons) and `tests/sim_soak.gd` plays focus-mode matches, interrupted seasons, hundreds of recorded profile matches and every league and format. They found: a default XI with only four bowling options after ageing (the match's AI could then stall with no legal bowler), league ratings inflating over a long career, signings eroding a squad's balance of batters and bowlers, call-up thresholds that a bowler could never reach, and league strengths overlapping after promotions. All fixed (details: DEFECT_REGISTER QA-D024..D029).
- Version 0.4.0, versionCode 10. Quality evidence: docs/qa/ (gate results listed there).

## 0.3.5 (audit release)
Result of the complete audit, repair and QA mandate. Every change below has a test or a measurement in `docs/qa/` (defect register: `docs/qa/DEFECT_REGISTER.md`, requirement matrix generated from executed results: `docs/qa/TRACEABILITY_MATRIX.md`).
- **Fix (P1): a finished match could be lost.** If the app was killed between the last ball and the result being recorded, the career never counted the match and the save file was orphaned. The result is now recorded exactly once at the next launch and its result screen opens.
- **Performance: the match screen issued about 2,000 to 3,000 draw calls per frame** because the stadium scenery (crowd, boards, arcs) was redrawn as ~1,800 separate canvas commands every frame. It is baked into a texture once per field size (the field changes size when the bowler picker opens): about 150 draw calls per frame (measured on the software renderer; no phone measurement exists yet).
- **Fixes (Cup):** net run rate was understated six-fold; ties in the table had no defined order; a forfeit distorted net run rate; top scorers and wicket takers are keyed by player id.
- **Fixes (progress):** a damaged profile file is set aside and the player is told (it used to be silently replaced by an empty career); the daily streak can no longer be farmed by moving the clock back; career highest score ignores Challenges; best bowling figures are recorded and shown; the "Fifer" achievement (which was awarded at four wickets) is now "Four-for"; team XI validation rejects duplicates and out-of-range players.
- **Fix: commentary** named only the extra when a wicket fell on a wide or no-ball and left out runs completed before a run-out. A no-ball run-out is drawn as an extra in the over strip.
- **Quality tooling:** `tests/qa_modules.gd` (99 checks across Cup, Daily, career, achievements, Challenges, settings, data, profile, recovery, architecture, setup, scorecard accuracy, commentary, overlays), UI journeys against the real app with the saved profile read back (`tests/journeys.sh`), SIGKILL-and-resume journeys (`tests/journey_kill.sh`), 32 re-introduced defects that the checks must catch (`tests/qa_mutation.sh`), a draw-call budget in `tests/all.sh`, `tests/qa_full.sh` (the whole gate, archived with checksums in `docs/qa/evidence/`), a generated requirement matrix (`tools/qa_trace.py`).
- Layout audit hardened (waits for the screen to settle, fixed-seed content, two-line sentence case). CI-breaking line-number dependency in the engine mutation check removed.
- Version 0.3.5, versionCode 9. Not changed: rules, calibration, ratings, difficulty behaviour, permissions (VIBRATE only), dependencies.

## 0.3.4
- **Testing without a phone.** `tests/spec_rules.gd` (64 requirements with IDs), live-scene layout audit (clipping, covered or overlapping or undersized or off-screen controls, emulated touch routing) on 87 screenshots incl. long-name stress, pacing probe, experience guardrails, first-decision tap count. `docs/TESTING.md`, `docs/DESIGN_TRACEABILITY.md`.
- **Fixes found by those checks:** setup TEAMS step overflow (PREVIOUS/NEXT unreachable); team profile cut off; long names widening the in-match scorecard (CLOSE off-screen), clipping the bowler picker and the Teams list; first-run SKIP too small; challenge stars made 3 stars unreachable in two scenarios (thresholds now scale to each scenario and are shown before play); speed "2x" was 2.4x; red text contrast; FIELD shown during the toss.
- **Engine:** illegal deliveries, lines and plans are refused instead of silently repaired (AI helper paths are counted and must be zero).
- **Features:** ball-by-ball commentary, match stats and "your squad today" (form, fatigue) in the in-match card, captains on the toss, mode and innings on the resume card, START CHASE, How To Play in Settings, wrapping over strip, damaged-save notice (file kept as .corrupt), no overshoot easing.

## 0.3.3 (also contains 0.3.2 and 0.3.1)
- **Commentary.** Ball-by-ball commentary (newest first, grouped by over) in the in-match scorecard overlay and the result scorecard tab, built from the stored log and reconciled with the scorecard by test.
- **Design system.** UI chrome colours moved into `Tok`; `test_ui_token_lint` fails on raw colour literals outside illustration files.
- `docs/DESIGN_TRACEABILITY.md`: status of every ChatGPT design requirement.
- **Fix: free retry in the Tactix Cup.** Starting any other match (or PLAY MATCH again) overwrote an unfinished Cup match's save while the fixture stayed pending, so a losing Cup game could be escaped and replayed. An unfinished Cup match is now settled as a forfeit (a loss) first, and the player is told. `tests/cup_integrity.gd` guards it.
- **Match strip.** Wides and no-balls are diamonds (shape, not just tint), the strip shows legal balls bowled (4/6), old chips leave the layout immediately; toasts wrap and sit below the scoreboard; the SIM OVER notice says it stops at the over's end or a wicket.
- **Logo.** The owner-supplied shield logo is now the launcher icon (legacy, adaptive and themed monochrome built from it), the splash screen and the menu header (`tools/make_brand_from_logo.py`). Version 0.3.1, versionCode 5.

## 0.3.0 (implementation brief)
- Test tooling: `tests/all.sh` (one-command suite) and `tests/mutation_check.sh` (deliberate bugs must be caught), both documented in `docs/TESTING.md`.
- Menu logo spacing fixed (it touched the captain card).
- **Fix: SIM OVER decided for the player.** At the end of a SIM OVER the screen auto-picked the next over's bowler and field before stopping. Control now returns before any next-over decision (`src/app/sim_over.gd`, `test_sim_over`). SIM OVER explains itself when started ("auto-plays the rest of this over with a standard captain, tap STOP to take over") and shows STOP while running.
- **Fix: bowler selection is transactional.** The overlay no longer writes to the match on open or on each tap; START OVER commits the bowler and field together and the engine re-validates quota and last-over rules.
- **Match screen.** FIELD is hidden while batting (it was a dead-looking button); the utility row (PAUSE, CARD, SIM OVER, SKIP) is a quiet ghost style so the five intents and bowling controls are clearly the decisions; the coach is a single line instead of a card, giving the field more room. Disabled-option reasons now say why ("Quota complete (4 of 4 ov)", "Bouncer limit: 2 this over").
- **Result analysis.** New phase table per innings (powerplay, middle, death: runs, balls, run rate, dot %, wickets), boundary share, dismissal kinds and, for your bowling, a delivery-mix table. Built only from the stored ball log (new compact keys on each log entry; older saves show a "saved before ball-level analysis" note). `test_analysis_consistency` proves the tables add up to the scorecard.
- **Tooling.** The chaos bot audits touch-target height (0 under 82 px at 720 wide); baseline strategy sweeps, fuzz and calibration recorded in `docs/TESTING.md`.
- Version 0.3.0, versionCode 4.

## 0.2.0 (unreleased)
- **Fix: intent fidelity.** Intents 2 and 3 now score their own run count more often than any other run total (a 3 used to resolve as a single about three times as often as three). Outcome table and `CAL` retuned (offset 49, b4 0.84, w 0.55): 7.9 runs/over, 41% dots, 15% boundaries, 5.9 wickets/innings, 51% chase wins over 800 matches. `test_intent_fidelity` guards it.
- **Audio rebuilt.** 28 sound effects and four adaptive music stems rendered by `tools/make_audio.py` into `assets/audio/*.ogg` (1.3 MB); nothing is synthesised at launch any more. Menu theme; in a match the bed always plays, the beat joins with pressure and the tension stem comes in for the last overs and tight chases. Music slider added. Sound ducks under big moments and pauses when the app is backgrounded.
- **Haptics.** `Haptics` module with distinct patterns for dots, runs, fours, sixes, wickets, milestones and results. `VIBRATE` permission declared (it was missing).
- **Branding.** The Nerd Fox Games Studio splash (animated fox mark), app id `com.nerdfoxgames.crickettactix`, new adaptive and monochrome icons, About/Credits/Privacy screen, studio name on the menu.
- **UI.** Home: captaincy card (level, rank, XP bar), CONTINUE MATCH as the hero action, six menu cards with drawn icons, daily challenge row. Batting tiles carry a five-pip risk meter. Result: Summary / Scorecard / Analysis tabs (most productive intent, turning point, best batting and bowling) and an XP strip. Career: Overview / Records / Achievements tabs with recent-form chips. Settings scrolls.
- **Progression.** XP and eight captaincy ranks (cosmetic only, never affects match outcomes), eight new achievements.
- **Fixes.** Pause-menu Hints toggle during the toss no longer errors (found by the chaos bot).
- **Engine upgrade.** Godot 4.4.1 to 4.7.1: on 4.4.1 the Android 10 emulator crashed (engine initialised twice) and Android 16 failed to link a canvas shader; all four emulators pass on 4.7.1.
- **Death overs.** `CAL.death` 8 to 32: death overs now score about 8.5 runs/over (was 7.8, below the powerplay's 8.6), first-innings average 168.
- **Toss.** Animated coin that spins, bounces and lands on the engine's result (presentation only).
- **Bowling options** lay out as 2x2 when a bowler has four deliveries (no orphaned tile).
- **Legibility.** Ball radius 3.5 to 5.5 px minimum with a halo and brighter trail; close-in fielders drawn smaller without numbers so the crease no longer piles up; the chase pressure strip is 12 px with a green-to-red gradient.
- **Rewards.** Six cosmetic ball-trail colours unlocked at levels 1, 2, 4, 6, 8, 10, picked in Career, announced on the result screen at level-up. Presentation only (`src/app/trails.gd`, unit-tested).
- **Audit round (text size, loopholes, polish).**
  - Text floor raised from 16 to 20 px (about 10-11 dp on a phone; 16 px was about 8-9 dp, below Android's recommendation). On-pitch markers keep 16 px (`UI.FIELD_FONT`). Tile subtitles and tags follow the new floor. Match-screen cards were tightened (partnership moved into the card header, bowler style and overs share a row) and the pitch area minimum lowered 300 to 250 px so the bowling layout still clears the bottom safe margin.
  - Music loop seam fixed: the four music stems jumped 6-9x a normal sample step at the loop point (a faint tick every 19 s). The per-stem reverb now runs circularly and the seam gets a 4 ms fade; measured 0.1-0.3x after. Crowd bed was already seamless (1.3x). Not listened to: this is measured, not heard.
  - Accessibility: new Settings toggle "Calm effects" removes the wicket screen shake and softens the boundary glow. Presentation only; results are unaffected. Existing saves pick up the default (off) automatically.
  - Master-bus limiter so the three music stems, crowd and big hits can never clip.
  - XP base now scales with match length (a T5 win no longer pays as much as a T20 win); formula moved to `src/app/progress.gd` and unit-tested.
  - 32-bit ARM (armeabi-v7a) added alongside arm64: many budget phones run a 32-bit OS and could not install an arm64-only app. Debug APK size 30 to 60 MB (a Play bundle serves one architecture per device). Not run on a 32-bit device or emulator: CI emulators are x86_64.
  - CI: the emulator autotest budget is now 540 s (was 240 s) and logs its elapsed time and the GL shader-link error count; bisecting showed the larger text floor makes the software-GL emulator 1.5-2x slower, not that the game fails (see docs/TESTING.md).
  - Back on the home screen asks to press again to exit (it used to do nothing).
  - Removed an unused Label created per match screen (it never joined the tree, so it leaked: likely the stray label noted earlier).
- **CI.** `.github/workflows/ci.yml` (tests, fuzzer, calibration, debug APK, APK invariants) and an Android emulator job (install, launch, self-driven match, restart persistence, touch storm, crash scan) adapted from the studio's Traybound pipeline.

## Unreleased (earlier work)
- UI/UX pass (phases 1 to 3 of the final brief). Presentation only: Resolver, AI, calibration constants, ratings and rules are untouched.
  - Match screen: compact context cards, 44 px over chips, persistent last-ball panel, committed tile stays lit while a ball plays, 3-column delivery grid, bowler and field choice as a compact bottom sheet with disabled reasons, FIELD shows AI FIELD while batting, coach line hidden when bowling.
  - Touch targets raised to 48 dp (84 canvas px) globally in `GButton` and `Tile`; squad rows, info buttons and order buttons follow.
  - Result screen scrolls as one page, shows overs, top scorer and best bowling (derived from stored innings), confetti drawn behind content.
  - Setup: compact difficulty cards with SELECTED tags, squad kept when moving between steps (reset only if the team changes), START MATCH disabled with the reason until the XI is valid, rating legend.
  - Settings: mute visibly disables the volume sliders and keeps their levels. Tactix Cup abandon now asks for confirmation. Stats show EARNED or LOCKED as text.
  - Field markers and tags respect the 16 px text floor.
- Godot 4.4 project: deterministic T20/T10/T5 engine, delivery pipeline, fielding presets, extras, dismissals, super over, save/restore checkpoints.
- AI captain and batter/bowler decision model with four difficulty levels; Sim Over uses the same difficulty-bound heuristics as background fixtures.
- Fictional content: 8 teams, procedural squads, 6 venues, 5 pitch types.
- Modes: Quick Match, Tactix Cup (league and playoffs), 8 Challenges with stars, achievements, career stats and history.
- Full portrait (720x1280) phone UI: match screen, setup wizard, teams, stats, settings, tournament, challenges, result, overlays.
- Calibration pass: `CAL.fit` (0.5) and `CAL.death` (8.0) added after the bowling-exploit check showed a single delivery policy dominating.
- Dev tooling: batch calibration, exploit checks, UI-driven full-match bot (`--drive`), screenshot hook.
- Known: no Android build or on-device validation has been done. See docs/TESTING.md.
- Visual pass: floodlit backdrop on all screens, drawn vector icons, glossy primary buttons, tinted intent tiles, animated menu ball, team-coloured score bar.
- Daily challenge with a day streak (one scenario per UTC day), first-run How to Play guide, confetti on wins and sixes, chase/innings progress strip tinted by pressure.
- Coach delivery hint is now a seeded pick among the top three options instead of the optimum.
- Safe margins: 40 px top and 56 px bottom minimum on every screen.
- Drive bot waits for screen transitions (fixes a race that stalled multi-match runs).
- Restyle: flat broadcast-graphics look (chamfered shapes, no glows or gloss, drawn menu illustration, diagonal title slab).
- Hit effects: tapering ribbon behind boundary shots and a brief hit-stop on contact for fours, sixes and wickets.
- Engine: predictability rule so repeating one attacking intent no longer works. Balance sweep results in docs/CALIBRATION.md.
- Restyle applied to every screen: splash uses the diagonal-slab logo, gold tick on screen titles, numbered challenge cards. Removed the unused stadium-art class.
- Balance: player-skill edge compressed (`skill` 0.3) after probes showed blowouts and a 100% strongest-team win rate. Innings SD 55 to 30, 100+ run margins 25% to 2%, close finishes 8% to 30%.
- Dev tooling: `--drive=cup` plays a whole Tactix Cup through the UI; `tests/spread_probe.gd`, `tests/strength_probe.gd`, `tests/margin_probe.gd`.
- Legibility floor: no text below 16 canvas px (about 9 dp on a typical phone).
- Android: first debug APK exported and signature-verified (see docs/ANDROID_BUILD.md). Not yet run on a device.
- Fixes from adversarial testing: engine refuses illegal input; toss, elect and innings-break are idempotent; bowler cannot be changed mid-over (bouncer limit could be bypassed); saves are atomic with .bak and .tmp recovery and SHA-256 checksums; a finished match can never be counted twice; Attacking field is now a real trade-off rather than a trap.
- Dev tooling: engine fuzzer, chaos (monkey) bot, field strategy sweep.
- Docs: new docs/DESIGN.md (UI, UX, interaction, accessibility, known gaps, usability plan); SSOT updated with platform and presentation rules, modes, difficulty, anti-exploit rules, calibration targets, release gates, status and new decisions; README status corrected.
