# CLAUDE.md — Cricket Tactix

## Purpose
Operating instructions for Claude Code. Treat approved product decisions and SSOT.md as authoritative. Inspect the repository before changing anything.

## Product mission
Build a polished, offline-first Android cricket game with credible cricket simulation, meaningful tactical decisions, intelligent opposition AI, and premium 2D sports-broadcast presentation. The game must reward cricket judgement rather than button-mashing.

## Product baseline
- Android; offline-first; single-player against AI at launch. No online multiplayer at launch.
- T20 is the first complete format. ODI and Test may follow through an extensible rules architecture.
- User controls one team; AI controls the opposition.
- Full match flow: toss, XI selection, innings, scorecard, result, and persistent result.
- Global cricket content is a long-term goal, not a reason to delay a sound match engine.

### Batting
Exactly five batting intents: 1, 2, 3, 4, 6. No separate zero button and no running button. These are intents, not guaranteed outcomes. Any intent may resolve as a dot, a different run count, boundary, wicket, or extra based on delivery, batter, field, conditions, and simulation.

### Bowling
Select a delivery on every ball. Options depend on bowler style and repertoire. Pace examples: yorker, good length, full, short, bouncer, slower ball. Spin examples: stock ball and applicable top-spinner, googly, flipper, slider, or arm ball. Optional line and tactical intent may include control, attack, or variation. Never offer a delivery the bowler cannot execute. Choices influence probabilities; they do not dictate outcomes.

### Fielding
Initial presets: attacking, balanced, defensive, powerplay, death overs, spin attack, boundary protection. Custom placements may follow, with validation against fielding restrictions. Running, turning, fielding, run-outs, and overthrows are resolved by simulation.

## First vertical slice
Two national teams; complete playable T20; toss and XI; five batting intents; bowler-specific delivery choices; field presets; AI; authoritative ball resolution; animation; scorecard; saved result.

## Architecture principles
- Inspect the existing stack before deciding or migrating. Godot 4/GDScript is a proposed baseline, not an instruction to replace existing work.
- Match engine is authoritative and independent of UI, animation, audio, and rendering.
- Resolve a delivery into a structured event first. That event drives scoreboard, commentary, statistics, and presentation.
- Animation speed, skipped frames, and device performance must never affect outcomes.
- Use deterministic random seeds for reproducible tests and replay/debugging.
- Keep rules, player data, and competition configuration data-driven and versioned.
- Prefer a modular monolith. Do not add backend services, online infrastructure, or paid dependencies without demonstrated need and owner approval.

## Match engine and cricket rules
Represent match state explicitly: innings, score, wickets, legal balls, over, striker, non-striker, bowler, batting order, field, phase, target, and result.

Document a delivery pipeline covering bowler intent/execution, batter intent/ability/response, line/length/pace/spin/variation, conditions, field, match context, and probabilistic outcome.

Explicitly model dots, runs, boundaries, wickets, wides, no-balls, byes, leg-byes, penalties where applicable, run-outs, stumpings, catches, bowled, LBW, hit wicket, and other supported dismissals. Handle strike changes, crossing where applicable, over completion, bowler changes, innings transitions, target completion, and supported tie-break rules correctly.

Rules must be configurable and versioned by format, competition, and season. Do not claim official DLS unless a validated and authorised implementation exists; do not invent a simplistic substitute.

## Player model
Do not reduce players to one overall rating. Batting dimensions may include technique, timing, power, placement, running, and performance against pace, spin, short balls, and yorkers. Bowling dimensions may include pace, spin, accuracy, swing, seam, variations, stamina, and control. Fielding dimensions may include catching, throwing, ground fielding, agility, and wicketkeeping. Mental dimensions may include temperament, pressure response, aggression, consistency, and adaptability. Separate base ability from form, fitness, fatigue, confidence, and match state.

## AI
AI decisions use match state, matchups, observed history, conditions, field, innings phase, tactical objective, and player characteristics. Difficulty changes decision quality and execution consistency, not secret outcome rigging. AI must not access hidden information unavailable to a human. Provide concise, understandable tactical feedback without exposing hidden state.

## Statistical calibration
Build batch simulations; do not tune solely by intuition or a handful of matches. Track runs per over, dot rate, boundary rate, wicket rate, extras, strike rate, economy, partnerships, innings totals, chase success, and phase-specific scoring. Segment by ability, bowling type, conditions, and phase. Separate decision quality, execution quality, and outcome quality. Document data sources, sample sizes, assumptions, and changes. Never claim realism without evidence.

## Content, licensing, and data integrity
Candidate competitions include ICC Cricket World Cup, T20 World Cup, Champions Trophy, World Test Championship, Asia Cup, bilateral series, and tri-series. Candidate leagues include IPL, BBL, PSL, SA20, The Hundred, CPL, BPL, LPL, ILT20, and MLC. IPL franchises: Mumbai Indians, Chennai Super Kings, Royal Challengers Bengaluru, Kolkata Knight Riders, Rajasthan Royals, Sunrisers Hyderabad, Delhi Capitals, Punjab Kings, Gujarat Titans, Lucknow Super Giants.

Publicly available information does not automatically grant commercial rights. Assess licensing, publicity, trademark, database, and platform requirements before shipping real player identities/likenesses, team marks, league branding, competition marks, kits, or protected material. Track provenance and licence status. Use fictional/sample content where rights are not cleared. Separate player identity from season-specific squad membership and registration.

## Persistence and recovery
Persist resolved state safely with schema versioning and explicit migrations. An interruption during animation restores the last fully resolved delivery, not a partially applied visual state. Use safe checkpoints and test recovery. SQLite is optional and must be justified; do not add it by default.

## Presentation and Android quality
Prioritise clarity, responsive controls, legible score information, and coherent cricket broadcast aesthetics. Five batting intents must be immediately distinguishable. Bowling options must be contextual. Animations communicate already-resolved events and may be shortened or skipped without affecting simulation. Use original or properly licensed art, audio, fonts, and assets; track provenance.

Aim for smooth performance on capable mid-range Android devices; 60 FPS is a target to validate, not a promise. Profile release builds. Test aspect ratios, pause/resume, backgrounding, low storage, interrupted saves, and lifecycle events. Launch must work offline. Avoid unnecessary permissions and dependencies.

## Monetisation and privacy
Monetisation is a later decision. Do not introduce intrusive ads, energy systems, loot boxes, or pay-to-win mechanics. Obtain approval before implementation. Do not collect personal data or add telemetry without purpose, privacy review, and owner approval. Never commit credentials, signing keys, tokens, or secrets.

## Documentation
Maintain README.md (overview/setup/status), SSOT.md (approved requirements), CHANGELOG.md, architecture and match-engine documentation, rules/player-data documentation, AI/calibration methodology, asset/licensing register, test strategy/results, known limitations, and save/recovery documentation as the project grows. Do not create empty documents just to populate a tree.

## Claude Code workflow
1. Inspect repository structure, Git status, code, and relevant docs before editing.
2. State scope, assumptions, dependencies, and acceptance criteria; plan non-trivial work.
3. Make the smallest coherent change; do not rewrite unrelated files.
4. Add/update tests. Run relevant tests, builds, static checks, and formatting where available.
5. Inspect the final diff for regressions, secrets, accidental files, and scope creep.
6. Update docs/changelog where appropriate.
7. Report exactly what changed, what was tested, results, and what remains unverified.

Never claim completion merely because the project compiles. Never claim a test passed unless actually run and inspected. If tools/environment are unavailable, state the limitation and next practical step.

## Git safety
Check git status before editing or committing. Never discard/reset/overwrite/rebase user work without approval. Use focused descriptive commits. Do not commit caches, build outputs, secrets, signing material, or machine-specific configuration. Do not force-push. Use feature branches for substantial work and review every diff before committing.

## Testing gates
Add tests for delivery resolution, scoring, extras, wickets, strike changes, over completion, innings transitions, target completion, deterministic replay, and save/load recovery as systems are implemented. Add state invariants and scorecard consistency checks. Use batch simulations for statistical checks and integration tests for a full T20 match and app lifecycle. Do not advance past critical correctness failures; record limitations.

## Anti-patterns
- Hard-code outcomes to button choices or let UI/animation mutate authoritative state.
- Make every batting intent produce its named run count.
- Offer impossible deliveries or secretly rig outcomes by difficulty.
- Treat all extras or dismissals as interchangeable.
- Add every league/player before the core match is sound.
- Assume public data grants licensing rights.
- Build backend infrastructure before proving offline gameplay.
- Optimise without profiling or mark work complete without evidence.

## Recommended implementation order
1. Repository/environment audit. 2. Confirm stack and SSOT. 3. Domain models and versioned rules. 4. Match state and deterministic event engine. 5. Batting/bowling resolution. 6. Fielding/extras/dismissals/innings. 7. AI. 8. Batch simulation/calibration. 9. Complete T20 vertical slice. 10. Presentation/animation/audio/UX. 11. Squad and competition content after rights review. 12. Additional formats/career/auction. 13. Device validation and release hardening.

## Definition of done
A task is done only when acceptance criteria are met, relevant tests have actually run, results have been reviewed, documentation is current, and limitations are explicit. Gameplay features require verification of both authoritative simulation and player-facing experience.