# Executable specification report

| ID | Result | Requirement |
|---|---|---|
| R-BOWL-REPERTOIRE | PASS | Only deliveries in the bowler's repertoire are ever bowled (B s11, A s10, CLAUDE.md) |
| R-BOWL-ONE-PER-OVER | PASS | One bowler completes each over (B s11) |
| R-BOWL-NO-CONSECUTIVE | PASS | No bowler bowls two overs in a row (B s11) |
| R-BOWL-BOUNCER-LIMIT | PASS | Bouncers per over never exceed the rule (B s11) |
| R-BOWL-QUOTA | PASS | No bowler exceeds the over quota (B s11) |
| R-FLOW-EXTRAS-NOT-LEGAL | PASS | Wides and no-balls do not add a legal ball (B s11) |
| R-FLOW-LEGAL-COUNTS | PASS | Every other delivery adds exactly one legal ball (B s11) |
| R-FLOW-STRIKE-ROTATION | PASS | Strike changes on odd runs and at the end of an over (B s11) |
| R-FH-WITHOUT-NOBALL | PASS | A free hit only follows a no-ball (B s11) |
| R-FH-ONLY-RUNOUT | PASS | Only a run-out can dismiss a batter on a free hit (CLAUDE.md, B s11) |
| R-FH-AFTER-NOBALL | PASS | A no-ball gives a free hit when the rule is on (B s11) |
| R-FH-CLEARS | PASS | The free hit clears after a legal ball (B s11) |
| R-FH-CARRIED | PASS | A free hit is not lost after a wide (cricket law 21.19) |
| R-SCORE-RUNS-CONSERVED | PASS | Team runs rise by exactly the runs of each ball (B s14 scorecard reconciles) |
| R-END-ALLOUT | PASS | An innings ends all out only at the wicket limit (B s11) |
| R-END-CHASE-IMMEDIATE | PASS | A chase ends the instant the target is reached, never earlier or later (B s11) |
| R-END-OVERS | PASS | An innings that runs its overs ends at exactly the over limit (B s11) |
| R-END-REASON-KNOWN | PASS | Every finished innings has a recognised end reason (B s11) |
| R-COMM-TRUTH | PASS | Every ball's commentary matches the resolved event: fours, sixes, extras, each dismissal type, run counts, bowler named, and nothing claimed that did not happen (C s4.7) |
| R-COMM-VARIETY | PASS | Commentary is varied: at least 10 different dot-ball sentences in the sample (C s4.7 'varied') |
| R-AI-LEGAL-ACTIONS | PASS | The full AI never submits an action the engine refuses (C: AI fairness, B s11) |
| R-COVERAGE-EVENTS | PASS | The sample exercised wides, no-balls, free hits, wickets, byes and leg-byes (so the checks above are not vacuous) |
| R-BAT-INTENT-NOT-OUTCOME | PASS | Every one of the five intents can end as a dot, a wicket or several different run counts (A s9, CLAUDE.md anti-patterns) |
| R-BAT-INTENT-IS-REAL | PASS | Intents still mean something: 4 and 6 do produce their own totals regularly (not a pure lottery) |
| R-BAT-FIVE-INTENTS-ONLY | PASS | Intents 0, 5, 7, -1 and 99 are refused (only 1/2/3/4/6 exist) |
| R-BOWL-ILLEGAL-TYPE-REFUSED | PASS | A delivery the bowler cannot bowl is refused, not repaired |
| R-BOWL-UNKNOWN-LINE-REFUSED | PASS | An unknown line is refused |
| R-BOWL-UNKNOWN-PLAN-REFUSED | PASS | An unknown plan is refused |
| R-BOWL-MISSING-TYPE-REFUSED | PASS | An empty delivery is refused |
| R-BOWL-PACE-NO-SPIN | PASS | A pace bowler is never offered a googly, flipper, slider or top-spinner (A s10) |
| R-BOWL-BOUNCER-LIMIT-ENFORCED | PASS | Repeated bouncer requests are refused once the over's limit is reached (B s11) |
| R-BOWL-NO-MID-OVER-SWAP | PASS | The bowler cannot be changed in the middle of an over (B s11) |
| R-BOWL-ELIGIBLE-ONLY | PASS | Out-of-range and ineligible bowler picks are refused by the engine |
| R-FLOW-NO-PLAY-AFTER-END | PASS | No ball can be played after the match is over |
| R-FIELD-POWERPLAY-LIMIT | PASS | Every field preset is legalised to at most 2 fielders outside the circle in the powerplay (CLAUDE.md fielding) |
| R-FIELD-OPEN-LIMIT | PASS | Every preset is legalised to at most 5 outside the circle after the powerplay |
| R-FIELD-SEVEN-PRESETS | PASS | Exactly the seven approved presets exist (attacking, balanced, defensive, powerplay, death overs, spin attack, boundary protection) |
| R-FIELD-PREVIEW-MATCHES-ENGINE | PASS | The field shown for a preset is the field the engine resolves with (B s11, s14) |
| R-FIELD-NO-RETROACTIVE-CHANGE | PASS | Changing the field after a ball does not alter anything already resolved |
| R-FIELD-UNKNOWN-REFUSED | PASS | An unknown preset cannot be committed |
| R-RESULT-MARGINS | PASS | Result text margins agree with the innings scores (runs and wickets) over 900 matches |
| R-TIE-SUPER-OVER | PASS | Tied matches go to a Super Over: 1 over, 2 wickets, one bowler per over (CLAUDE.md tie-break); 26 tie(s) seen |
| R-PERSIST-RESUME-EXACT | PASS | Saving and restoring after EVERY ball gives exactly the same match as never stopping (B s11, CLAUDE.md recovery) |
| R-PERSIST-CORRUPT-SAFE | PASS | Truncated or bit-flipped saves are rejected, never half-loaded |
| R-DIFF-NO-RIG | PASS | The outcome resolver never reads the difficulty level, so difficulty cannot rig a ball (CLAUDE.md AI, B s2) |
| R-DIFF-NO-RIG-DETECTOR | PASS | (self-check) the rigging detector does flag a real reference |
| R-AI-NO-PEEK | PASS | No AI decision function receives the human's pending intent or delivery (C: AI must not use hidden information) |
| R-DIFF-ONLY-EXECUTION | PASS | Difficulty enters the match only as AI execution consistency (and AI decision quality), at most 3 places in the engine |
| R-BAT-EXACTLY-FIVE | PASS | The batting intents are exactly 1, 2, 3, 4, 6 (SSOT, B s2) |
| R-DIFF-FOUR-LEVELS | PASS | Four difficulty levels exist (Rookie, Pro, Veteran, Legend) |
| R-UI-NO-ENUMS | PASS | Player-facing delivery, preset and bowler-style labels never show internal names like arm_ball or topspinner, and every delivery has a tip (C s4.3) |
| R-UI-SPEED-LABELS | PASS | Animation speed labels equal the real speeds (1x is 1.0, 2x is 2.0, 3x is 3.0) (C s4.5) |
| R-UI-SQUAD-CONDITION | PASS | Player condition is shown as qualitative form and fatigue labels with sensible thresholds (C s5 Teams: form and fatigue, stable vs temporary) |
| R-RULES-FORMATS | PASS | T20/T10/T5 rules: overs, powerplay (6/3/2), bowler quota (4/2/1) |
| R-RULES-DATA-DRIVEN | PASS | Rules are plain versioned data (version, name, overs, wickets...), not hard-coded in the engine (CLAUDE.md) |
| R-CONTENT-SCENARIOS | PASS | Eight authored challenge scenarios exist (B s9 Challenges) |
| R-CONTENT-TEAMS | PASS | Eight fictional teams with 11+ players each; no real club or player names (C boundaries) |
| R-UI-CONTRAST | PASS | Text/background token pairs meet WCAG AA contrast 4.5:1 (A s18 legibility, B s14) |
| R-RECORD-ONCE | PASS | A completed match is never counted twice, even if the result is submitted repeatedly (B s11, s14) |
| R-META-MODES | PASS | Quick Match, Tactix Cup, 8 Challenges, Daily Challenge, career stats, achievements, history and resume all exist as engine/Game features (B s2) |
| R-PERSIST-CORRUPT-REPORTED | PASS | A damaged save is reported to the player and set aside as .corrupt, not silently dropped (A s16 'save or restore failure', C s8) |
| R-META-STAR-CRITERIA-TRUTH | PASS | Challenge star criteria shown to the player equal the criteria that award stars, at every threshold (B s9, C s5) |
| R-META-STARS-ATTAINABLE-MATH | PASS | Three stars is arithmetically reachable from every scenario's starting position (the '/24 stars' total is honest) |
| R-META-STARS-ATTAINABLE-PLAY | PASS | Simulated play reaches 3 stars in at least 6 of 8 scenarios and 2 stars in all 8 ( s1=3 s2=3 s3=3 s4=3 s5=3 s6=3 s7=3 s8=3 ) |
| R-AI-SUBSTITUTIONS-ZERO | PASS | Across this whole run no AI action needed repairing (CricketMatch.ai_substitutions == 0) |

65 requirements
