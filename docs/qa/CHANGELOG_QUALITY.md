# CHANGELOG (quality work). Each row: weakness, change, verification.

| Round | Weakness | Change | Verification |
|---|---|---|---|
| 5 | Teams could end with 3 or 4 bowling options after ageing; AI stalled with no legal bowler | `default_xi` guarantees five; quota waived as a last resort; ageing keeps a bowling floor | Q-LIFE-21, Q-LIFE-23 (mutation M52), sims |
| 5 | League ratings inflated over a long career | `Career.rebalance` keeps each league's average | Q-LIFE-22 (M53) |
| 5 | Signings eroded squad role balance | Same-role replacement, screen names who leaves | Q-LIFE-24 (M54) |
| 5 | Bowlers could not be called up | Per-role thresholds | Q-LIFE-15b (M50) |
| 5 | League strengths overlapped | Tiers 51/58/64/73, gap at least 4.3 | Q-LIFE-01, sims |
| 5 | Career card reused the Cup trophy; role chips misaligned the names; career hub had no next-match information; training focus had no default or explanation | New ladder icon, equal chips, next-match card, default focus with description | Screenshots before and after; layout audit in next gate |
| 5 | No way to watch a player's-eye playthrough | Drive bot `--style=player --shots=<dir>` | Matches played through the real UI, screenshots reviewed |
| 6 | Career hub was not scrollable: long hubs (two posts, offers) pushed SQUAD / END CAREER off screen | Body in a scroll container with pinned footer | Layout audit states career_offers/dual/sacked/capoffer/captain at two sizes |
| 6 | Stale resume soak lacked `Career.tick`; weak field check (Q-ASSIST-04) let mutation M59 survive | Soak fixed; Q-ASSIST-04 strengthened | G8 re-check, M59 caught |
| 6 | Board/captaincy scoring crashed on empty result stubs (found by gate G9, module QA) | Standing skips results without teams | Q-LIFE/Q-ASSIST/Q-JOB re-run; full suite ALL PASS (evidence `docs/qa/evidence/G9b-all-full/`) |
| 6 | Jobs and captaincy added (coach boards, offers, sacking; captain slots) | See docs/JOBS.md | Q-JOB-01..14, Q-CAP-01..10, M66-M81 all caught, SIMJ/SIMC2 sims 0 violations |
| 7 | Formats (T10, T20, Hundred, ODI, Test), a 40-week calendar, dual duty (a higher duty takes him from the lower team, which plays on without him), morale actions and 1x/2x/3x speed added | See docs/FORMATS.md, CALENDAR.md, JOBS.md | Q-FMT-*, Q-CAL-*, Q-ACT-*, Q-SPD-*, M82-M97 caught; format fuzzer 240 matches, calendar sims, Test and ODI UI bots; gate G10 |
| 7 | Mutation checks missed or skipped after the 0.7.0 change (M82, M85 missed; M47 masked by the calendar's format key; M50, M68, M69 stale) | Q-CAL-03 absolute check, new Q-CAL-04b, M47 plants both format lines, three patterns refreshed | G10 final run: 97 of 97 caught |
| 7 | Long simulations timed out when nine ran at once on four cores | Two waves, 3000 s limit, 3 careers for the batter/bowler sims; gate split into PART=1/2/3 | all-full PASS in G10 |
| 8 | Hundred strike and bowler-limit rules wrong (found by the correctness programme, Phase B) | Ends and strike change every ten balls; at most two sets in a row | Q-FMT-11, M98, M99 |
| 8 | AI planned on a model unlike the resolver | AI uses `Resolver.expected`; benchmark `tests/ai_resolver.gd` | T20 intent disagreement 33% to 17%; quick suite ALL PASS; exploit sweeps pass with narrower margins |
| 8 | Evidence manifest could not tell a dirty tracked tree from the untracked evidence folder | `tools/qa_archive.sh` records tracked changes and untracked files separately | next gate run |
| 8 | Saves checked for shape only; an impossible save vanished silently; a tied Hundred used six balls | `save_problem`, quarantine and report, super over keeps the set length | Q-REC-09, Q-REC-10, Q-FMT-12, M100-M103 |
| 8 | No independent check that each delivery's event matches the state change it caused, and no replay check | `tests/event_sequence.gd` referee (runs, legal balls, wickets, bowler and striker balls, free hit, strike, set and end-change boundaries) plus byte-identical replay from the same decisions; added to `tests/all.sh` | 18 matches in the quick suite; 240 in the full one; planted Hundred strike bug turns it red |
| 9 | Scorecards were not reconciled; saves not checked for totals; gate could run on a dirty tree and its parts exceeded the two-hour job limit | batter + extras = total, bowler runs, partnerships, falls of wickets (referee and `save_problem`); gate refuses tracked changes, records its start, runs in parts; CI runs the spec, module QA, format fuzzer and event-sequence referee | gate G11 (docs/qa/evidence/G11-correctness) |
| 9 | Q-REC-09's unaccounted-wickets damage was also refused by the fall-of-wicket check, so removing the batter-count check (M100) went unnoticed | the damage carries a matching fall-of-wicket entry | M100, M101, M104 caught |
| 9 | The full AI's field choice was close to random at every difficulty; the quick field rule behind the coach's advice is weak | spread-relative temperature in `AI.choose_field`; the quick rule is recorded as K-08 | Q-FMT-13, M105; `tests/field_presets.gd`, `tests/ai_difficulty.gd`, `tests/ai_resolver.gd` |
| 9 | Gate evidence predated the AI field-choice fix | Full gate G12-final on the latest source in five parts | docs/qa/evidence/G12-final: all stages pass, 105 of 105 mutations caught |
