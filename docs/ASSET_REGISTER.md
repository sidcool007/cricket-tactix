# Asset and licence register

| Asset | Source | Licence | Notes |
|---|---|---|---|
| Barlow Condensed ExtraBold / Bold, Barlow Semi Condensed Medium / Bold (`assets/fonts/*.ttf`) | Jeremy Tribby, Google Fonts | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) | Embedded, unmodified. Glyph coverage checked: no arrows/stars/checkmarks, so those are drawn as shapes in code. |
| App icon (`assets/icon.png`, `icon_192.png`, `icon_fg_432.png`, `icon_bg_432.png`, `icon_mono_432.png`, `store/icon_512.png`) | Superseded in v0.3.1 by the owner-supplied logo (see the logo section below); the old drawing is `tools/make_brand.py` | Project | Ball on pitch inside a boundary rope. Adaptive foreground/background and a monochrome layer for themed icons. |
| The Nerd Fox mark and studio splash (`src/ui/fox_mark.gd`, `src/ui/screens/studio_splash.gd`) | The Nerd Fox Games Studio, shared from the studio's Traybound project (same owner) | Studio; all rights reserved | Vector polygons drawn in code. Brand constants in `src/app/brand.gd`. |
| Team crests | Procedurally drawn in `src/ui/crest.gd` | Project | Colours are generic; no real club/league marks. |
| Stadium, field, crowd | Procedurally drawn (`floodlit_art.gd`, `field_view.gd`, `menu_screen.gd` hero) | Project | No photographs or third-party art. |
| Confetti, vector glyphs and stars | Procedurally drawn (`confetti.gd`, `glyphs.gd`, `stars.gd`) | Project | No icon fonts or third-party icon sets. |
| Sound effects (28), crowd loop and four adaptive music stems (`assets/audio/*.ogg`) | Rendered offline by `tools/make_audio.py` (numpy synthesis: oscillators, filtered noise, FFT reverb) and encoded with ffmpeg to OGG Vorbis | Project | No samples, no third-party recordings. Music is an original progression (Bm-G-D-A, 100 BPM). Regenerate with `python3 tools/make_audio.py`. |
| Teams, players, venues, tournament names | Invented (`src/engine/content.gd`) | Project | Name pools rewritten 2026-12-27: the earlier pools contained real cricketers' surnames (e.g. Southee, Latham, Neesham, Bracewell, Brathwaite) that could combine with first names into real people. The new pools are invented only and Q-CONT-01/02 enforce unique surnames per squad and a best-effort deny list of famous real surnames; this is a guard, not a legal clearance. Resemblance to real people or clubs is otherwise coincidental. Real content requires a rights review first (see CLAUDE.md). |

No telemetry, network access, ads, analytics or purchases exist in the project.

## Logo and launcher icons (v0.3.0)
| Asset | Files | Source and provenance | Licence status |
|---|---|---|---|
| Cricket Tactix shield logo | `store/logo_source_user_supplied.webp` (original), `assets/brand/logo.png` (background removed), `assets/icon*.png`, `store/icon_512.png` | Supplied by the project owner, who states they created it with an AI image tool (ChatGPT). Processed by `tools/make_brand_from_logo.py` (background keyed out, icon sizes generated). | OWNER: confirm the image tool's terms allow commercial use of the output and that the artwork may be used as a trademark. AI-generated images may have limited copyright protection; consider having a designer redraw it before wide release. |
| Previous drawn wordmark and icon | `tools/make_brand.py`, `Logo`/`SplashLogo` classes (now unused) | Original drawing in this repo | Own work |
