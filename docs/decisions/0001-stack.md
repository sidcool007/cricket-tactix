# ADR 0001: Stack — Godot 4.4.1 + GDScript

Status: accepted (owner delegated the choice, 2026-12-20). Constraint: free, no Android Studio in the authoring workflow.

## Decision
- **Engine/game:** Godot 4.4.1 (MIT, no fees), GDScript, Compatibility (OpenGL) renderer for mid-range Android and the web build.
- **Engine layer is pure logic** (`engine/`): no Nodes, scenes, audio or timing. Presentation (`presentation/`, later) only consumes events.
- **Tests:** dependency-free runner (`tests/run_tests.gd`). No addon is added until it earns its place (CLAUDE.md: avoid unnecessary dependencies).
- **Persistence:** versioned text snapshots with SHA-256 integrity and `.bak` fallback. No SQLite.
- **Builds:** headless tests in GitHub Actions. A browser (HTML5) build is the quick playtest path; the Android APK/AAB is built in CI (the Android SDK is not reachable from the authoring sandbox). Signing keys are never committed.

## Why not the alternatives
- Unity: runtime-fee/licensing history and heavier tooling. Flutter/Flame, libGDX or native Kotlin: more code for UI/animation and no better engine-test story.
- C# in Godot: exporting to Android is supported but adds a .NET toolchain; not needed while GDScript is fast enough.

## Evidence (measured 2026-12-20, 2 vCPU sandbox, headless)
~44–60 full T20 matches/s and ~10,000 balls/s through the whole stack, so 10,000-match calibration batches take a few minutes. If a later, richer resolver becomes too slow, only `engine/resolve/` moves to a GDExtension/C#; the event interface is unchanged.

## Determinism policy
Own integer PCG32 (verified against reference vectors) instead of Godot's RNG, so seeds survive engine upgrades. Resolution uses only `+ - * /` on floats then integer rounding; no transcendental functions. Cross-device (ARM vs x86) equality is still to be verified on hardware.

## Revisit when
Device profiling shows the frame budget cannot be met, or a licensing/export issue appears.
