# QUALITY SCORECARD

Scores are 0 to 10 per dimension. Status: **V** verified (executed evidence), **P** partly verified, **U** unverified (cannot be assessed here; capped and not counted as 9). A score above what the evidence supports is a defect in this document.

## Round 5 (2026-12-28, 0.4.0 plus simulation and UI fixes). Previous: 0.3.5 audit (FINAL_QA_REPORT in git history f11de7a)

| Dimension | Weight | Score | Status | Evidence | Why it is not 9 |
|---|---|---|---|---|---|
| Gameplay and strategic depth | 15% | 7.0 | P | Exploit sweeps: smart batting beats best fixed intent 27 v 13, hinted bowling beats best fixed 50 v 20; odds panel; reading the odds beats random play by 23 to 33 points at all four difficulties (320 matches run); 8 challenges, Cup, Careers | No human has played it; "is it fun", fairness and replay intent are unobserved. Capped at 7 until testers play |
| Cricket simulation and rule correctness | 15% | 8.5 | V | 13,678 unit checks, 65 rule requirements, 100-match fuzzer, 54 re-introduced defects all caught, engine odds match 40,000 resolved balls within 0.32 points, scorecards reconcile in 500+ soak matches, calibration 8.3 rpo, 40.4% dots, 16.6% boundaries, 5.8 wkts/inn | No independent cricket-expert review; calibration is against typical T20 ranges, not a data set (documented in CALIBRATION.md) |
| Architecture and code quality | 10% | 8.0 | P | Authoritative engine independent of UI, seeded RNG per ball, data-driven content, 26-section module tests, traceability matrix | `game.gd` and `match_screen.gd` are large; no second reviewer; no dead-code/leak sweep with a tool |
| AI and difficulty balance | 10% | 7.0 | P | AI uses only visible state, no rigging (tests); four difficulties; skill sweep win rates 88/80/80 for odds readers | Difficulty ladder is ordered (odds readers 88/80/80/58%, random 65/55/48/30%) but n=40 per cell; easy remains easy for random play; AI credibility not judged by a cricket strategist or players |
| UI and usability | 10% | 7.5 | P | Layout audit 101 screens at 4 sizes, 0 errors, touch targets at or above 82 px, 3000-action chaos soak, first decision in 6 taps; screenshots reviewed this round | No unguided human test; setup team step still faint (OPEN 8) |
| Visual design and brand identity | 10% | 7.5 | P | Consistent tokens (navy, gold, green, Barlow), reviewed screenshots of menu, modes, teams, setup, career, odds, field, result | Reviewed by the same author; no external design review; some flat rows (menu Cup and Career) |
| Stability and data integrity | 10% | 8.5 | V | Kill and resume journeys (4), interrupted-season equality (24 seasons), corrupted-save and recovery checks, profile soak 150 matches, idempotent completion | Fault injection on a real device lifecycle (low storage, process death under memory pressure) not done |
| Performance and Android quality | 10% | 6.0 | **U** | Draw calls at most 226 per frame; odds maths about 30 ms and cold start 0.6 to 1.2 s on emulators; CI on Android 10, 14, 15, 16 | No physical phone; emulator is software-rendered, so no frame-rate, GPU, battery, heat or memory-pressure claim is possible. Cannot exceed 6 |
| Progression, challenges and replayability | 5% | 7.0 | P | 150 captain and player careers simulated (0 violations after fixes), daily and challenges journeys pass | Pace of the ladder is unplayed; tours and key-moments mode not built |
| Audio, animation and feedback | 5% | 6.0 | **U** | Settings respected (tests), animation never controls engine (tests), haptics API wired | Audio and haptics never heard or felt on a device; animation feel unjudged |

**Weighted overall: 7.5 / 10.** (1.05 + 1.275 + 0.80 + 0.70 + 0.75 + 0.75 + 0.85 + 0.60 + 0.35 + 0.30; rounded.) The minimum gate (every dimension at least 9) is **not met**.

## What would move each score (the honest path to 9)
- Performance, Audio, Stability: a physical device run (`docs/DEVICE_TEST_PLAN.md`): cold start, 20-minute session with frame times, battery, background and kill cycles, sound and haptics check.
- Gameplay, AI, UI, Visual, Progression: 3 to 5 unguided playtests. Protocol: do not explain; record time to first ball, where they hesitate, which tile they press and why, whether they can say why they won or lost, whether they start a second match; fix recurring problems; repeat.
- Architecture: an independent reviewer (second session or person) given only the repository and the mandate, reporting findings without access to this register.
- Simulation: an external cricket reader comparing a few simulated scorecards and the calibration table.

## Round history
| Round | Date | Overall | Notes |
|---|---|---|---|
| 0.3.5 audit | 2026-12 | not scored on this scale | Gates G1 to G4 |
| 5 | 2026-12-28 | 7.5 | Gate G7 green (146+5 module checks incl. fault injection, 56 mutations caught, 25 simulated careers, 60 focus matches, 240 league matches, 150-match profile soak, 101-screen layout audit). First scoring on this framework. Simulation round found 6 defects (QA-D024..D029), all fixed with regression checks |

## Round 6 (2026-12-30, correctness programme, gate G11)
No new score is awarded this round: scores follow executed evidence and the product still lacks the evidence a 9 needs (a physical device, a human playtest, release signing, verified official rules).

| Dimension | Effect of this round | Status |
|---|---|---|
| Cricket simulation and rule correctness | Hundred ends/strike/bowler limits/tie-break corrected; scorecards reconcile after every ball in 240 matches; deterministic replay verified; official rules still unchecked | V for the project's own rules, U for the official playing conditions |
| AI and difficulty balance | probability model now matches the resolver; sweeps still pass with narrower margins on small samples; adaptive field choice no better than fixed presets; difficulty fairness not re-measured | P |
| Stability and persistence | semantic save validation, impossible saves set aside and reported | V (match saves), P (career, Cup, profile) |
| Gameplay depth, UI/UX, audio, performance, Android release | not re-assessed | unchanged: P or U |

Round 6 update (2026-12-31): the gate evidence for the dimensions above is now G12-final (commit 6c919f9), which includes the AI field-choice fix (AI and difficulty balance stays P: fielding now sharper, Test batting still ignores difficulty, K-07). No score is awarded.

Round 7 update (2027-01-01): gate evidence is now G13-final (evidence commit 53b37e5). No score is awarded here. What the new evidence supports, dimension by dimension:
- UI and presentation: the look was rebuilt; layout audit (121 screens, four sizes, 0 errors), UI bots, draw-call budget (worst 398 of 600) and screenshots pass. Partly verified: nobody has judged whether it attracts players, and no physical device was used.
- Performance: measured on a desktop-class CPU only (`docs/qa/PERFORMANCE_SECURITY.md`); a phone is expected to be 3 to 10 times slower for AI decisions and is unmeasured. A real save-size problem (1.3 MB per ball checkpoint in a Test) and a renderer cost were found and fixed.
- Explainability: a real contradiction between the coach's reason and its recommendation was found and fixed and is guarded by a forced-position check; other reason branches were not sampled at scale.
- Replayability: AI-versus-AI guardrails pass (varied winners, totals, dismissals and heroes); this is a floor, not a fun score.
- Statistics: stored figures are consistent with the simulated events; the simulated individual spread looks too wide against rough public ranges (K-09, open, not tuned).
- Security: no dynamic code, safe decode, no network permission; saves are checksummed, not signed, so a rooted user can edit them (accepted for an offline game).

Round 8 update (2027-01-02): gate evidence is now G14-final (evidence commit 966a6c8). No score is awarded here. Since Round 7: the opening screens were integrated into the new look (visual checks and layout audit only; no person has seen them on a device), commentary repetition was measured and reduced with a guardrail, a Test batter now follows the difficulty level (measured by a check that compares levels and a planted-bug test), the individual batting spread was retuned toward rough public ranges (hundreds; ducks explained by the tail and left alone), and the gate exposed and fixed a weak check (ordering-only stance test). Unchanged and unverified: real-device performance, human judgement of look and feel, and the accepted limits K-08 and E1.
