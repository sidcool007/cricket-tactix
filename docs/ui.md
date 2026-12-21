# UI (M5)

## Principles
- One decision per ball, readable at a glance: score, over chips, field and the action row never scroll.
- Risk is colour-coded on the five batting intents; the choice is never a guaranteed outcome.
- Animation only presents a resolved event and can be skipped. It never changes state.
- Fair play: the batter sees the field, not the delivery. The Coach hint uses public information only.
- Control dial: Every ball, Stance (attack/balanced/defend, pauses on wicket, over end, milestones, tight finish), Sim.

## Layout
Landscape base 1280x720, canvas_items stretch, expand aspect. Top bar (score, role, phase, scorecard), left panel (batters, bowler, partnership), centre ground, right panel (this over, pressure, commentary), bottom action bar.

## Code
`ui/app.gd` menu and toss, `ui/match_ui.gd` match screen, `ui/field_view.gd` ground and ball animation, `ui/theme.gd` palette and styles.

## Checking it
- `godot --headless --path . --script res://tools/ui_smoke.gd` plays a full match through the real screen.
- `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tools/ui_shot.gd -- /tmp/shots` writes PNGs.

## Known gaps
No audio or haptics, tutorial, settings, accessibility options (font scale, colour-blind palette), highlights/replay, kits. Not tested on a device or touch screen; no profiling.
