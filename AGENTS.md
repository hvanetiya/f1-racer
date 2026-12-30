# Working on Formula Sprint

These instructions apply to the whole game. Read [README.md](README.md), [the design notes](docs/DESIGN.md) and the files on the affected code path before editing. Inspect `git status --short` and preserve unrelated changes.

## Start here

- Use standard Godot 4.3, GDScript and the Mobile renderer. Open `project.godot`. The entry point is `launcher.tscn`, which instantiates the 3D race in `main.tscn`. `oval.tscn` is a separate test scene.
- Keep landscape layout, 1280 × 720 UI coordinates and 60 Hz physics. Work in metres, seconds and radians. Convert speed for the HUD only. Keep tuning constants near the top of the owning script with units.
- Maintain the Android package ID and internal project name unless the task explicitly includes a save migration. Preserve existing config keys, compound indices, circuit IDs and mission IDs. Test old saves when adding choices.
- Use tabs in GDScript and typed values where inference is ambiguous. Keep each change scoped to a behaviour a player or test can observe.

## Choose the right layer

| Change | Read first | Regression to check |
| --- | --- | --- |
| Handling, grip, input | `car.gd`, `tilt.gd`, `controls.gd`, `race.gd` | Simultaneous tilt and pedals, brake priority, neutral calibration, passing |
| Tracks and opponents | `circuits.gd`, `monza_route.gd`, `racing_line.gd`, `race.gd` | Start seam, gates, elevation, lane bounds, yellow flags |
| Missions and saves | `challenge.gd`, `weekend.gd`, `setup.gd`, `launcher.gd`, `timing.gd` | Retry, old medals, unlocks, tyre use at lights out |
| Vehicle and presentation | `formula.gd`, `garage.gd`, `chase_camera.gd`, `graphics.gd` | Inspect the paddock and chase view, wheel motion, contrast and low detail |
| Packaging | `export_presets.cfg`, `.github/workflows/android-debug.yml` | Clean import, ARM64 export, named artifact, licence notices |

Never use a render frame as a physics step. Share generated meshes and materials where possible. Keep camera and HUD interpolation out of vehicle dynamics. The racing guide can be hidden without disabling assistance. Rush always leaves both pedals to the player.

## Verify

From the repository root with the Godot 4.3 console executable on PATH, run each command separately and inspect its result.

```sh
godot --headless --editor --path . --quit
godot --headless --path . --script tests/passing.gd
godot --headless --path . --script tests/iteration.gd
git diff --check
```

Use a disposable profile for tests that write `user://`. On Windows use the console executable and an isolated APPDATA directory. On Linux use an isolated XDG_DATA_HOME. Require exit code zero, the passing rows described in [the benchmark](docs/PASSING.md) and the text `Iteration smoke test passed`. Inspect engine diagnostics separately. A headless run cannot measure mobile FPS, sensor latency, audio quality or visual clipping.

For a fix, reproduce it first and add a focused assertion. For UI or mesh work inspect a real Mobile-renderer capture. For device tests record device, graphics preset, target, elapsed time and observed behaviour. Distinguish measured results, simulated results and untested claims.

## Delivery

- Keep generated imports, APKs, signing files, tokens, local paths, user saves and private conversation exports out of Git. Documentation media belongs under `docs/` with its `.gdignore` intact.
- Use original or appropriately licensed assets. Record authors, licences and modifications in `CREDITS.md` and include required notices in the export. Do not add third-party team marks.
- Update player instructions when controls or scoring change. Record the reason, test and limitation in the handoff. Log the exact model and effort label only if actually visible.
- Follow user authorization for publishing. Pushing `main` starts the debug build. A release tag publishes downloadable assets. Do not change repository visibility, transfer ownership or submit competition forms as part of a routine push.
