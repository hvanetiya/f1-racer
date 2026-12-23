# F1 Racer

A landscape Godot 4.3 Android driving prototype with an open-wheel car and
chase camera. The Mobile renderer targets 60 FPS. Open `project.godot` and
run the project to drive Monza. Run `oval.tscn` separately in the editor for
the original handling test.

## Monza

The flat 5,793 m course uses hand-fitted curves based on the
[circuit guide](https://www.monzanet.it/en/circuit/) and
[FIA map](https://www.fia.com/system/files/decision-document/2025_monza_event_-_circuit_map_-_monza_2025.pdf).
Landmark proportions were checked against [Tomislav Bacinger's circuit
coordinates](https://github.com/bacinger/f1-circuits/blob/master/circuits/it-1922.geojson)
([MIT licence](https://github.com/bacinger/f1-circuits/blob/master/LICENSE.md)).
The scenery and run-off areas are approximate. The road, barriers, surface
grip and HUD map share the centreline in `monza_route.gd`. Asphalt uses the
original handling in `car.gd`. Kerbs, grass and gravel progressively reduce grip.

Cross the chequered line to start the timer. Each lap must pass the bends in
order and cross the line forwards. **Restart** returns you to the grid and
clears the current lap. Your best lap stays on the device in `user://monza.cfg`.

## Controls

On Android, hold the phone in landscape with both ends level and the screen
angled toward you. Turn it like a steering wheel. Lower the right end to turn
right or the left end to turn left. Full steering takes 32 degrees.
Hold the right half of the screen for gas or the left half to brake. Lift both
thumbs to coast. Braking takes priority if both sides are held.

On desktop, use the arrow keys or WASD to steer, accelerate and brake.

## Android build

The **Android debug APK** workflow runs on pushes to `main` and can also be
started manually from GitHub Actions. Download `f1-racer-debug-apk` from the
completed run's artifacts.
