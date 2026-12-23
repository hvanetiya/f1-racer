# F1 Racer · Iteration 1

Open `project.godot` in Godot 4.3 and run the project. The landscape Android
game starts in `launcher.tscn`. Select a circuit, 1–10 laps, difficulty and
graphics quality. You start third in a field of six. Hold the throttle and
wait for the five red lights to go out.

## Driving

- On Android hold the phone in landscape with the screen angled towards you.
  Turn it like a steering wheel. Hold the right half for gas, the left half
  to brake, or release both to coast. Braking takes priority.
- On desktop use the arrow keys or WASD. Press P or Escape to pause.
- Use the pause button for Resume, Restart race and Race setup. Android Back
  toggles pause while racing.
- The eight-speed gearbox shifts automatically. Watch the rev lights, speed,
  gear, position, lap and minimap. Following closely reduces drag.
- Race time starts at lights out. Lap timing starts when crossing the line.
  Pass the checkpoints in order and cross forwards to finish each lap. Best
  times are stored separately per circuit under `user://`.

## Circuits and limits

| Circuit | Metres |
| --- | ---: |
| Monza | 5,793 |
| Mexico City | 4,304 |
| Interlagos | 4,309 |
| Austin | 5,513 |
| Suzuka | 5,807 |

These are approximate layouts. The roads are flat apart from Suzuka's
overpass. Pit buildings, grandstands, trees, landmarks, kerbs and run-off
are stylised. See [CREDITS.md](CREDITS.md) for sources and licensing.
The original test oval remains available separately in `oval.tscn`.

The player uses a two-axle model with load transfer, limited combined grip,
downforce and speed-dependent drag. The rivals use a planned path and
speed profile. Contacts are simplified. The game has no damage model or
pit strategy. Sounds are synthesized.

## Graphics and testing

Low is the Android default. It uses 70% 3D resolution, shorter draw distance,
fewer trees, simpler shadows and no MSAA. High adds 2× MSAA, more scenery,
longer shadows and higher resolution. The frame cap is 60 FPS. Device
performance depends on hardware and requires physical testing.

Run these commands from the project root with Godot 4.3 on the PATH.

```sh
godot --headless --editor --path . --quit
godot --headless --path . --script tests/iteration.gd
```

The smoke test drives the timing logic by sampling each centreline. It also
checks automatic shifts, grip, brake priority, grid order and touch pause.
It does not measure GPU performance or validate sensor calibration.

## Android build

The **Android debug APK** workflow runs on pushes to `main` and can be
started manually in GitHub Actions. It exports the **Android Debug** preset
for ARM64. Download `f1-racer-debug-apk` from the completed run's artifacts.
