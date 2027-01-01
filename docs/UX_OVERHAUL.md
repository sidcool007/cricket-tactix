# UX overhaul: "Floodlit"

## What is wrong today (from the screenshots, not from taste)
- It reads as a dark dashboard: every screen is text in rectangles of equal weight. Nothing on it is a person, a team, a ground or a crowd, so nothing to care about.
- The menu has eight controls of nearly equal visual weight under one big button; the difficulty and format cards are muddy brown, teal and maroon slabs; the bowler picker is four lines of 16 px stats per bowler.
- The match screen is correct and legible but silent visually: a boundary, a six and a wicket look like a line of text changing. The players are 8 px dots.
- The result screen is a form (a headline, three tabs, a chart).
- Navy plus gold is competent and anonymous. A cricket game at night should look like a ground at night.

## Direction
- **Style:** cinematic sports broadcast at night: a floodlit ground, big numerals, team colours as the living accent, people with faces and kits. Poster-like hierarchy: one hero per screen, everything else quiet.
- **Palette:** dominant deep pitch-night green-black (not corporate navy); one warm floodlight gold for the primary action and key numbers; each team's two colours as the dynamic accent on its own cards, banners and avatars; neutrals for text. Contrast stays at WCAG AA (the layout audit and the contrast token checks stay in the gate).
- **Type:** keep Barlow Condensed (display) and Barlow Semi Condensed (labels); raise the contrast of scale: numerals much larger, captions smaller and rarer. No more than two families.
- **Imagery, all drawn at runtime (no asset pipeline, small APK, every player different):**
  - `Avatar`: a flat-illustrated bust (skin tone, hair, beard, cap or helmet, kit collar and stripe in the team's colours) seeded from the player id, used wherever a player is named.
  - `Floodlit` backdrop: stadium night with light cones, soft bokeh crowd and vignette, baked once to a texture so draw calls stay low.
  - `Moment` banners: a slammed typographic banner with a team-colour wipe, screen shake and particles for FOUR, SIX, WICKET, 50 and 100.
  - Shot icons for the five batting intents instead of "avg 1.1 / out 6%" text alone (the numbers stay, smaller, as a bar).
- **Motion:** staggered screen entrance, count-up numerals, spring press feedback, a short floodlight flare on big moments. Animations never change an outcome and can be skipped (existing rule).
- **Not doing:** neon, purple gradients, glassy stacked cards, emoji icons, fake urgency, stock art.

## Order of work (each step reviewed on real screenshots at four sizes, layout audit and the test gate kept green)
1. Core: `Avatar`, `Floodlit`, team-colour helpers.
2. Menu: hero scene, one primary action, a dock for the rest, a season card.
3. Match: player cards with portraits, moment banners, intent cards with shot icons, momentum strip.
4. Setup and bowler picker: poster tiles, a difficulty track, portrait cards.
5. Result: cinematic (player of the match portrait, big numerals, a celebration).
6. Teams, squad, career, stats: portraits and the same hierarchy.

## Status (what has shipped and what is still open)
Shipped, each checked on real screenshots at four sizes, the layout audit (121 screens, 0 errors in the latest run) and the UI bots:
- **Menu:** night-ground scene with a ball bowled toward the camera, one large PLAY, Cup and Career side by side, a four-button dock, a compact captain-level card.
- **Backdrop everywhere:** a soft stadium strip, baked once into a texture (the first layered version made the software-rendered UI bots much slower: see `docs/qa/PERFORMANCE_SECURITY.md`).
- **Portraits (`Avatar`):** matchup strip, bowler picker, squad rows and the player of the match; every player looks different and always the same.
- **Moments (`Moment`):** team-colour band, headline slam and screen shake for FOUR, SIX, WICKET, FIFTY, CENTURY, WIDE and NO BALL.
- **Bowler picker:** a single-column list with a portrait and three comparison numbers per bowler.
- **Result:** team-tinted hero, large scores, a player-of-the-match portrait.
- **Tiles (formats, difficulty, intents):** calm dark panels, a check badge and accent bar on the selected one, a threat meter on difficulty.
Still open: shot icons on the five intent cards, fielder tokens on the field view, count-up numerals, screen transitions, a crowd roar and light flare on big moments, a splash refresh, and the career, stats, challenges and settings screens are consistent but plain. None of it has been seen by a player.

## Limits
This is my reading of what will attract players; nothing here has been seen by a player. Human taste testing remains a separate step.
