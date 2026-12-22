# UI (M5)

## Principles
- One decision per ball, readable at a glance: score, over chips, field and the action row never scroll.
- Risk is colour-coded on the five batting intents; the choice is never a guaranteed outcome.
- Animation only presents a resolved event and can be skipped. It never changes state.
- Fair play: the batter sees the field, not the delivery. The Coach hint uses public information only.
- Control dial: Every ball, Stance (attack/balanced/defend, pauses on wicket, over end, milestones, tight finish), Sim.

## Layout
M5c (spec alignment): stadium-style ground with stands, board and crowd; fielders, keeper, bowler and batters drawn as initial tokens (who stands where is a display mapping; the preset decides positions, the engine decides outcomes). Batter/bowler info and over/commentary are overlay panels in the field's corners, the control dial sits in the top bar.

Landscape base 1280x720, canvas_items stretch, expand aspect. Top bar (score, role, phase, scorecard), left panel (batters, bowler, partnership), centre ground, right panel (this over, pressure, commentary), bottom action bar.

## Code
`ui/app.gd` menu and toss, `ui/match_ui.gd` match screen, `ui/field_view.gd` ground and ball animation, `ui/theme.gd` palette and styles.

## Checking it
- `godot --headless --path . --script res://tools/ui_smoke.gd` plays a full match through the real screen.
- `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tools/ui_shot.gd -- /tmp/shots` writes PNGs.

## Known gaps
No audio or haptics, tutorial, settings, accessibility options (font scale, colour-blind palette), highlights/replay, kits. Not tested on a device or touch screen; no profiling.

## Spec gap list (CRICKET_TACTIX_UI_UX_FINAL_SPEC.md)
Done: palette tokens, five intents with descriptors, scoreboard with target/CRR/RRR, batter SR, over chips, scorecard tables and FoW, event-log commentary, pause with confirmations, field preview, safe-area insets, landscape layout.
Blocked or pending (engine or assets): format cards (T20 only exists), venue/weather (engine has pitch presets only), Playing XI, captain and wicketkeeper selection (engine has no XI selection yet), custom field placement (engine supports presets only), Player of the Match, key moments, match statistics screen, history, settings and volume controls (no audio yet), splash, teams/squads/player profiles, real portraits and crests (no licensed assets; fictional teams use text identity), custom font (system default for now).
Device checks (emulator, physical device, profiling) are not done.
