# Cricket Tactix: Design Document (UI, UX, interaction)

Status: describes what is implemented as of 2026-12-24 (v0.1.0 debug build). Anything marked **Gap** is a known shortfall, not a promise. Nothing here has been usability-tested with players or run on a physical device yet; see section 13.

Authoritative sources: product rules in [SSOT.md](../SSOT.md), simulation in [MATCH_ENGINE.md](MATCH_ENGINE.md). This document never overrides them. The UI presents decisions and results; it cannot change an outcome.

## 1. Design pillars
1. **Judgement over reflex.** Every ball is a decision. There is no timing minigame, no button-mashing and no reward for tapping fast. The five batting intents and the bowler-specific deliveries are the whole control scheme.
2. **Readable at a glance.** Score, over, target, required rate and pressure are visible without opening anything. The player should always know what the situation is and what the options cost.
3. **Honest feedback.** Animations and sounds show an outcome the engine has already decided. Skipping or speeding up animation never changes a result. The coach explains the situation but never reveals hidden information.
4. **Respect the player.** Fully offline, no ads, no accounts, no telemetry, no purchases, no energy timers, no loot boxes. Retention comes from mastery and variety only.
5. **Broadcast, not toy.** A flat, confident sports-graphics look (slabs, chamfered corners, tabular numerals), deliberately not the glossy, glowing, gradient-heavy "app template" look.

## 2. Platform and ergonomics constraints
| Constraint | Decision |
|---|---|
| Device | Android phones, **portrait only**, one-handed thumb play is the design target |
| Canvas | 720 x 1280 base, `canvas_items` stretch, `expand` aspect. Taller phones (20:9) get more vertical space, narrower or wider screens scale. Checked at 540x960, 720x1280, 720x1560, 800x1066 |
| Scale | A 411 dp wide phone maps 720 canvas px to 411 dp, so **1 px is about 0.57 dp** |
| Safe area | Minimum 40 px top and 56 px bottom margin on every screen (`main.gd` `MIN_TOP`, `MIN_BOTTOM`), plus the OS display cutout and gesture-bar insets when larger. Reason: devices with soft buttons, collapsible menus or notches |
| Minimum text | 16 canvas px (about 9 dp), enforced centrally in `UI.label`. Body text is 22 px, scores and numbers 44 to 56 px |
| Touch targets | Decision controls (batting tiles 96 px+ tall, delivery tiles, BOWL, primary buttons 60 to 76 px) are at or above 48 dp equivalent. **Gap:** several secondary controls (for example CLOSE at 46 px, about 26 dp, and small ghost buttons) are below the 48 dp guideline and need enlarging after device testing |
| Orientation | Locked portrait (`screen/orientation=1`), immersive mode on |
| Permissions | None requested |

## 3. Visual language
### 3.1 Colour tokens (`src/ui/tok.gd`, never hard-code colours in screens)
| Token | Hex | Use |
|---|---|---|
| BG / BG_DEEP | #101820 / #0A1118 | Screen and backdrop |
| SURFACE | #18232D | Panels and cards |
| ELEVATED | #22313D | Raised controls, tabs |
| GOLD (dark, light) | #D8B45A (#A98733, #F0D58C) | Primary action, headings, key numbers, selection |
| GREEN | #247A4B | Pitch, success surfaces |
| TEXT / TEXT_2 | #F4F6F8 / #A9B4BE | Primary and secondary text |
| SUCCESS / WARN / DANGER | #55B985 / #E9B44C / #DC5C5C | Positive, caution, destructive or wicket |
| DIVIDER | #34424D | Hairlines, borders |
| BLUE | #4C8DDB | Intent 1 accent |

Batting intents each have their own accent so they are distinguishable by colour as well as by number and name: **1 ROTATE** blue, **2 PUSH** teal, **3 FIND GAP** amber, **4 BOUNDARY** orange, **6 GO BIG** red. Colour is never the only carrier: every tile also shows its number and a word.

### 3.2 Typography
Barlow family (SIL OFL 1.1): Condensed ExtraBold for display and score numerals, Condensed Bold for headings, Semi Condensed Bold and Medium for labels and body. Tabular numerals are on everywhere so scores do not jitter as digits change. Sizes: display 56, title 36, heading 26, body 22, caption 17, number 44. The font has no arrow, star or check glyphs, so these are drawn as vector shapes (`glyphs.gd`, `stars.gd`).

### 3.3 Shape, depth and motion
- **Chamfered corners:** panels and buttons with radius 6 or more get a cut top-left and bottom-right corner (clamped 5 to 14 px) and nearly square opposite corners. This is the main shape signature.
- **Flat depth:** no glows, glass sheen or drop-shadow stacks. Depth comes from surface steps (BG, SURFACE, ELEVATED) and 1 to 2 px borders.
- **Gold slant tick** marks screen titles. A diagonal slab and crease lines form the backdrop. Menu hero is an illustrated pitch with stumps and a ball on a dotted arc.
- **Motion principles:** short (80 to 300 ms) eased tweens, press feedback on every control, one emphasis per event. No decorative idle animation that costs frames.

### 3.4 Things deliberately avoided
Neon or purple gradients, glowing outlines, glossy pills, generic emoji icons, centred "hero with three cards" layouts, stock-art stadiums, and any dark pattern (fake urgency, hidden costs, guilt copy).

## 4. Component library (`src/ui/`)
| Component | File | Notes |
|---|---|---|
| Design tokens, fonts, theme | `tok.gd` | Single source for colours, sizes, font variants, chamfer box factory |
| Layout helpers | `ui.gd` | `label`, `vbox`, `hbox`, `panel`, `divider`; 16 px text floor |
| Button | `gbutton.gd` | Variants: primary (gold), secondary, ghost, danger, tab. Optional vector glyph |
| Tile | `tile.gd` | Large selectable tile with title, caption, accent, badge ("COACH"), disabled reason |
| Frame | `frame.gd` | Screen scaffold: BACK button, titled header with gold tick, scrolling body |
| Backdrop | `backdrop.gd` | Flat stadium-night background shared by screens |
| Crest | `crest.gd` | Procedural team badge from the team's two colours |
| Field view | `field_view.gd` | Top-down ground, fielders, pitch, ball path, shot ribbon, hit-stop |
| Scorecard / player card | `scorecard_view.gd`, `player_card.gd` | Full card; skill bars for every dimension, form, fatigue |
| Stars, confetti, how-to | `stars.gd`, `confetti.gd`, `how_to.gd` | Reward and onboarding pieces |
| Toast | `main.gd` | Non-blocking messages (achievements, daily complete, save problems) |
| Pressure strip | `match_screen.gd` `Tension` | Chase or innings progress bar tinted by pressure on the batting side |

## 5. Information architecture
```mermaid
flowchart TD
    Splash --> Menu
    Menu -->|PLAY / Quick Match| Setup
    Menu -->|Tactix Cup| Cup[Tournament hub]
    Menu --> Challenges
    Menu -->|Daily challenge GO| Match
    Menu --> Teams
    Menu --> Stats[Stats and achievements]
    Menu --> Settings
    Menu -->|CONTINUE MATCH| Match
    Menu -->|HOW TO PLAY| HowTo
    Setup[Setup: Match / Teams / Squad] --> Match
    Cup -->|PLAY MATCH| Setup2[Squad pick] --> Match
    Challenges --> Match
    Match --> Result
    Result --> Menu
    Result --> Cup
```
Navigation rules:
- A single back stack (`Game.go` / `Game.back`). The **Android back button** calls the active screen's `on_back()`: in a match it opens the Pause menu (or closes the open overlay), never leaves silently; elsewhere it goes up one level; on the menu it does nothing (the app is left with the OS Home or recents gesture). **Gap:** no "press back again to exit" pattern yet.
- Screens never nest more than two levels deep (menu, section, detail). Overlays (toss, innings break, scorecard, field plan, pause, confirmations) are modal and block the screen beneath them.
- A match in progress is checkpointed after every resolved delivery and offered as **CONTINUE MATCH** on the menu.

## 6. Core flows
### 6.1 First launch
Splash (procedurally generated audio is prepared here) then Menu with the **4-card How To Play** over it (skippable, reopenable from HOW TO PLAY). Default team, Pro difficulty, T20.

### 6.2 Quick match
1. **PLAY** opens Setup. Three tabs with a persistent Next/Previous: **1 MATCH** (format T20, T10, T5; difficulty with one-line descriptions; venue or random; ODI and TEST appear greyed as future), **2 TEAMS** (your team and opponent with ratings and bios), **3 SQUAD** (pick 11 of the squad, ORDER AND ROLES tab for batting order, captain, keeper, with role badges and batting and bowling ratings).
2. **START MATCH** opens the match screen with the **toss overlay**: venue, pitch and weather summary, HEADS or TAILS. The winner chooses BAT FIRST or BOWL FIRST with a one-line pitch tip (dew, turn, seam). The AI chooses by conditions.
3. Play (section 7). **Innings break** overlay shows score, top scorer, best bowling, and the target before the second innings.
4. **Result** screen: result line, margin, player of the match, stats earned, new achievements, confetti on a win, and tabbed full scorecards for both innings. Buttons: **PLAY AGAIN** (quick match, opens setup pre-filled for a rematch) and **MAIN MENU**; in the cup **CONTINUE** returns to the hub; in a challenge **CHALLENGES** and **RETRY**.

### 6.3 Tactix Cup
Hub shows the league table, your next fixture and the stage (7 league rounds, top four to semi-finals, then the final). PLAY MATCH goes through squad pick then the same match flow. Other fixtures are simulated by the same engine. Abandoning a cup match is a **forfeit and counts as a loss**; the confirmation says so before it happens.

### 6.4 Challenges and the daily challenge
Eight hand-built scenarios start mid-match (last-over chase, defend the death, collapse and rescue, powerplay strangle, need 45 off 24, spin web, super over, run machine). Each awards 1 to 3 stars based on margin. One scenario is featured per calendar day (UTC) as the **Daily Challenge**; winning it extends a day streak. Retrying is free and always a fresh random opponent and conditions. A missed day resets the streak to zero; the copy stays neutral (no guilt, no countdown pressure, no penalty beyond the streak itself).

### 6.5 Pause, resume, interruption
Pause menu offers: resume, **SAVE AND EXIT TO MENU**, RESTART MATCH (not in the cup), and ABANDON (or FORFEIT in the cup) behind a confirmation. App pause, losing focus and close requests all save the match. Returning always restores the last fully resolved delivery, never a half-played animation.

## 7. The match screen
Top to bottom (720 canvas px wide):
1. **HUD banner:** team crest and name, score and wickets in large gold numerals, overs, innings, a **POWERPLAY** badge while the powerplay lasts and a **FREE HIT** badge after a no-ball, current and projected run rate (projection appears after two overs) or required rate, target and balls left when chasing. A thin **pressure strip** under it fills with chase or innings progress and tints as pressure rises.
2. **Field view:** the whole ground from above. Fielders are numbered discs, the striker and bowler are labelled, the pitch shows the ball path. Boundary shots draw a coloured ribbon along the ball's route.
3. **Context panels:** *At the crease* (both batters with runs, balls, strike rate, hand, partnership) and *Bowling* (bowler figures and style). Tapping CARD opens the full scorecard and player cards.
4. **Over strip:** this over's balls as coloured chips (runs, dots, boundaries in gold, wickets in red, extras tagged).
5. **Coach line** (Rookie and Pro only, switchable): one sentence of advice drawn only from information the human can see.
6. **Commentary box:** short generated text per ball with the result.
7. **Action area** (changes by role, below).
8. **Bottom bar:** PAUSE, FIELD, CARD, SIM OVER (auto-play the over), speed (SKIP, 1x, 2x).

### 7.1 Batting controls
Five equal-width tiles **1 ROTATE, 2 PUSH, 3 FIND GAP, 4 BOUNDARY, 6 GO BIG**, tinted by risk (cool to hot). One tap commits the ball. There is no zero, no run button and no confirm step. A small **COACH** badge may mark the suggested tile on easier difficulties, never as a guarantee. Intents are shown as intent, never as outcome.

### 7.2 Bowling controls
- **Over start:** a bowler picker lists the 11 with role, style, overs left and a disabled reason ("Bowled last over", "Quota complete"). A field preset grid appears with the coach's suggested preset pre-selected.
- **Each ball:** delivery tiles list **only what that bowler can bowl** (pace: stock lengths, yorker, short, bouncer, slower ball; spin: stock, top-spinner, googly, flipper, slider, arm ball). A bouncer tile is disabled with the reason when the over's limit is reached. Then **line** (OFF, STUMPS, LEG), **plan** (CONTROL, NORMAL, ATTACK) and the **BOWL** button. A one-line tip under the tiles explains the selected delivery.
- Choices shift probabilities. Repeating a delivery or intent is penalised, so variety is rewarded; the UI hints at this ("batters learn your patterns") rather than showing numbers.

### 7.3 Field
Seven presets (Attacking, Balanced, Defensive, Powerplay, Death overs, Spin attack, Boundary protection) selectable any time between balls from FIELD, previewed live on the field view. Fielding restrictions are applied automatically and the UI says when a preset was adjusted for the powerplay.

### 7.4 Result feedback ("juice")
| Event | Visual | Audio | Haptic |
|---|---|---|---|
| Dot or run | Ball path, chip added | bat cue | none |
| Extra (wide, no-ball) | Banner ("NO BALL · FREE HIT" after a no-ball) | tick | none |
| Four | Ribbon to the rope, 80 ms hit-stop | four cue, crowd swell | 25 ms |
| Six | Aerial arc, ribbon, 130 ms hit-stop, confetti burst | six cue, bigger crowd swell | 40 ms |
| Wicket | Stumps break or fielder flash, 160 ms hit-stop | wicket cue, crowd swell | 60 ms |
| 50 or 100 | "FIFTY!" or "CENTURY!" banner with the batter's name | none extra | none |
| Win | Confetti | win cue | none |
All feedback is skippable (animation speed SKIP) and none of it changes state. Vibration respects the Settings toggle. Sound is synthesised at startup, so there are no audio assets to license.

## 8. Difficulty UX
Four named levels with a one-line promise each: **Rookie** (relaxed AI, coach on), **Pro** (fair contest, coach on), **Veteran** (reads your patterns, no coach), **Legend** (ruthless, near-perfect execution, no coach). Difficulty alters only AI decision quality and execution consistency. This is stated in the UI copy so players trust that losses are not rigged.

## 9. Progression and retention (ethical by design)
Career stats and the last 40 matches, 11 achievements (for example First Victory, Century, Fifer, Veteran Slayer, Super Over Hero, Tactix Cup Champions), challenge stars, the daily streak and the cup. All rewards are cosmetic or informational. No currency, timers, gating by waiting, ads or purchases. RESET CAREER DATA is available in Settings behind a confirmation.

## 10. Settings
Audio: master, effects, crowd ambience, mute, vibration. Gameplay: coach hints, animation speed (SKIP, NORMAL, FAST). About text states offline, no ads, no tracking, fictional content. Destructive reset requires confirmation.

## 11. Error, edge and interruption states
| Situation | Design response |
|---|---|
| Double tap on any commit button | Engine calls are idempotent; second tap is ignored |
| App killed or backgrounded mid-ball | Last resolved delivery restored, CONTINUE MATCH offered |
| Save write fails (storage full) | One toast: "Could not save progress. Free up some storage."; last good checkpoint stays intact |
| Corrupt save file | Falls back to temp or backup copy; if none, the match is simply not offered |
| Destructive actions (abandon, forfeit, reset) | Always a two-step confirmation that states the consequence |
| Tournament match abandoned | Counted as a loss, stated before confirming |
| No bowler available | Message instead of an empty picker (quota rules relax automatically if everyone is exhausted) |

## 12. Copy and tone
Short, active, cricket-literate, never patronising. Labels are verbs or cricket terms (BOWL, FIND GAP, GO BIG). Errors say what happened and what to do. No exclamation spam, no fake urgency. Numbers are always the hero: runs, overs, rates.

## 13. Known gaps and validation plan
| # | Gap | Plan |
|---|---|---|
| 1 | Not run on a physical Android device or emulator | Install the debug APK, measure frame rate, touch comfort, safe-area margins, audio latency, thermal behaviour |
| 2 | Some secondary buttons under 48 dp | Measure on device, enlarge CLOSE and ghost buttons |
| 3 | No colour-blind mode (intents also carry numbers and words, wicket vs boundary chips differ by label too) | Add a patterned or high-contrast option if testing shows confusion |
| 4 | No screen-reader (TalkBack) labelling | Add content descriptions for critical flows if accessibility becomes a requirement |
| 5 | No left-handed or one-hand reach layout option | Evaluate after thumb-reach testing |
| 6 | No landscape or tablet-specific layouts | Tablets use the scaled portrait layout |
| 7 | Hit-stop, ribbon and confetti have not been reviewed in motion | Review on device; tune durations |
| 8 | No first-time-user or usability study | Run 5 to 8 moderated sessions; measure time to first ball, drop-off, comprehension of the five intents |
| 9 | Hardest AI decision costs about 18 ms per ball on a server CPU | Measure on a mid-range phone; if it hitches, precompute or simplify search |
| 10 | Only English, fictional content | Localisation and licensed content are later decisions |

Usability success criteria to test: a new player starts their first ball within 60 seconds of opening the app; at least 8 of 10 players can explain the five intents after one over; no player needs the how-to to find PAUSE, FIELD or CARD; a full T20 completes in 25 to 40 minutes at normal speed, a T5 in under 10.
