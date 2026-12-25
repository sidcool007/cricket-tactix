# Design traceability: what ChatGPT specified and what happened to it

Three documents were supplied: **(A)** `CRICKET_TACTIX_UI_UX_FINAL_SPEC.md` (visual and UX source of truth, written for landscape), **(B)** `CRICKET_TACTIX_FINAL_CLAUDE_INSTRUCTIONS.md` (match-screen rebuild, quality and acceptance criteria), **(C)** `Cricket_Tactix_Claude_Implementation_Brief.md` (audit, redesign and release execution brief, 7 phases). Status as of v0.3.2, 2026-12-25. "Verified" means a test, screenshot or CI run exists; "built" means implemented but not independently verified.

## Decisions that override the documents
| Topic | Document said | Decision | Who |
|---|---|---|---|
| Orientation | A: landscape primary | **Portrait** (720x1280 base) | Owner, message 2 |
| Colour-blind mode, TalkBack | B/C: accessibility | **Out of scope this release**; shape plus text, not colour alone, on the over strip and risk meters | C's own boundaries |
| Custom field placement, DLS, rain, Test/ODI, auctions | A/C | Not built (C excludes them); seven presets only | C |
| Real teams, players, grounds | A mentions team identity | Fictional content only | C |

## Phase status of document C (7 phases)
| Phase | Status | Evidence / what is missing |
|---|---|---|
| 1 Baseline and critical defects | **Done** | SIM OVER bypass, non-transactional bowler pick, Cup free-retry loophole fixed with regression tests; chaos soak 0 soft-locks |
| 2 Design-system foundation | **Done in substance** | Tokens in `tok.gd`, shared components (`GButton`, `Tile`, `Frame`, `MenuCard`, `PlayerCard`), lint test fails on raw colours outside illustration files. No separate Figma-style library (not needed for a code-built UI) |
| 3 Match screen | **Done** | Four zones, utilities quieter than decisions, FIELD hidden while batting, legal vs extras over strip (diamonds), SIM OVER explained with STOP, chase line, one-line coach, bigger field |
| 4 Product journey | **Mostly done** | Menu with resume card, 3-step setup, toss coin, innings break, result (Summary/Scorecard/Analysis), commentary feed, Cup (PLAY vs SIMULATE, forfeit warns it is a loss), challenges, teams, career, settings, empty states. Not re-audited line by line: player-profile depth in Teams |
| 5 Presentation polish | **Partly done** | Event-driven animation, banners, haptics, adaptive music exist. Animation rhythm, haptic strength and audio balance are **unverified on a real device** |
| 6 Balance and exploit regression | **Done** | `tests/all.sh full`: batting sweep smart 37% vs best fixed 13%; bowling sweep best fixed 30% vs smart 70%; fuzzer; calibration bands; mutation check |
| 7 Android validation and handoff | **Partly done** | Emulators API 10/14/15/16 green in CI, APK checks, 4 screen sizes rendered. **No physical device.** Release keystore not created |

## Document B acceptance criteria
| Criterion | Status |
|---|---|
| No greybox, clipped or unfinished screen in scoped flows | Verified by screenshot review at 4 sizes (contact sheets) |
| Navy/gold identity consistent | Verified by screenshots |
| No hard-coded colours outside the token system | **Done**: enforced by `test_ui_token_lint`. Exception: illustration code (field, hero art, logo mark, coin, backdrops, splash screens) |
| Text minimum | Done: 20 px floor on labels/buttons (B asked 16); 16 px only on on-pitch markers |
| Touch targets 48 dp | Verified: chaos bot audit, 0 targets under 82 px at 720 wide |
| No essential control hidden or clipped | Verified at 540x960, 720x1280, 720x1560, 800x1066 |
| Field circular and proportionate | Verified by screenshots |
| Score, over, target, required rate, pressure readable | Verified (chase screenshot: target, need, balls, RRR, tension bar) |
| Five intents visible and one-tap; bowling compact; only legal deliveries | Verified (engine refuses illegal deliveries; fuzz tests illegal inputs) |
| SKIP/FAST/NORMAL never change the result | By construction: outcomes depend only on seed, innings and ball number, not time or animation; `test_determinism_and_save` |
| Pause, resume, save/exit, abandon, forfeit | Verified by UI bots and chaos soak |
| Scorecard totals reconcile with event log | Verified: `test_analysis_consistency` (phase table, delivery mix, dismissals, commentary all sum to the scorecard) |
| Results and career not duplicated | Verified (`_already_recorded`; Cup forfeit idempotent) |
| Save recovery restores last resolved delivery | Verified by tests (truncation, bit flip, partial `.tmp`) |
| Engine tests, UI smoke, fuzz, chaos, exploit tests pass | Verified: 14 of 14 in `tests/all.sh full` |
| Final screenshots reviewed at all sizes | Done for the match, menu, setup, cup, challenges, teams, career, settings, result screens |
| Physical device testing | **Not done** (no phone available) |
| Docs reflect the implementation | Done (this round); known gaps in `KNOWN_ISSUES.md` |

## Document A screen inventory
| Item | Status |
|---|---|
| Main menu | Built, verified |
| Format, team selection, venue (pitch type, stadium), Playing XI, toss | Built, verified. Weather is not shown because the engine has none (A says do not invent conditions) |
| Match screen, batting, bowling | Built, verified |
| Field presets | Built, verified. Custom placement: excluded |
| Commentary | **Added this round**: ball-by-ball feed in the in-match scorecard overlay and the result scorecard tab; test ties it to the scorecard |
| Scorecard, statistics | Built, verified |
| Pause menu | Built, verified |
| Result | Built, verified |
| Player cards and team management | Built (XI selection, captain, keeper, batting order); no contracts or training (not in scope) |
| Transitions, error handling | Screen fades, toasts (now wrapping), save-failure warning, corrupt-save fallback (silent, documented) |
| Animation architecture (event-driven, skippable) | Built; engine resolves first, UI consumes the event |
| Audio | 28 effects, adaptive music, master/music/effects/crowd/mute; not tuned on a device |
| Accessibility | Font floor and touch size done; colour-blind and TalkBack excluded |

## What is still open (priority order)
1. Physical-device pass (frame rate, haptics, audio, gesture bar), using `docs/DEVICE_TEST_PLAN.md`.
2. Release keystore, privacy-policy contact address, store assets, and a licence check on the AI-generated logo.
3. Animation, haptic and audio tuning from real play.
4. Player-profile depth in Teams, and a corrupt-save message.


## Update v0.3.4: executable verification (no phone needed)
The tables above were my assessment. Since then the claims have been turned into tests that run with `tests/all.sh`:

* **`tests/spec_rules.gd` (64 requirements, each with an ID).** Rules and gameplay: wides and no-balls, legal-ball counts, strike rotation, free hit (set, only run-out, carried over a wide, clears), bowler quota, no consecutive overs, bouncer limit (and its enforcement), repertoire, refused illegal actions, powerplay and open field limits, preview equals engine field, chase ends immediately, all-out, super over, result margins, save and restore after every ball, corrupt save reported, record once, five intents only and each can end as a dot or a wicket, difficulty cannot rig the resolver, AI receives no pending human choice, commentary tells the truth (fours, sixes, extras, each dismissal, run counts), commentary variety, no internal enum names shown, speed labels equal real speeds, text contrast, challenge star criteria equal the scoring and every scenario can reach 3 stars.
* **Layout audit** on 87 screenshots (every screen at four sizes plus setup steps, toss, break, cup, career tabs, many-extras over, first-run guide, and a long-name stress).
* **Experience and pacing guardrails**, **first decision in 7 taps**, **mutation check**, **fuzzer**, **chaos soak**.

Defects these checks found and fixed in this round (none would have been found by the earlier bots, which pressed buttons directly): setup TEAMS step overflowed the screen and hid PREVIOUS/NEXT; team profile text cut off; Teams style line clipped; in-match scorecard stretched wider than the screen with long names (CLOSE off-screen); bowler picker clipped long names; first-run SKIP button too small; the engine silently repaired illegal deliveries instead of refusing them; challenge star rules made 3 stars impossible in two scenarios; animation speed "2x" really ran at 2.4x; red text contrast below 4.5:1; FIELD shown during the toss; corrupt saves silently disappeared.

Features added to close gaps in the documents: ball-by-ball commentary view, match stats from the in-match card, "your squad today" form and fatigue, star criteria shown before a challenge, captains on the toss panel, mode and innings on the resume card, "START CHASE", How To Play in Settings, wrapping over strip, no overshoot animation.

Still not verifiable without people or a device: whether it is fun, how the animation timing and haptics feel, real frame rate, one-handed reach.
