# F1 Racer - Test Track

A minimal Godot 4.3 Android driving prototype: a flat oval track, a simple black
F1 car, and touch controls for steering, throttle, and braking. The project is
locked to landscape orientation.

On Android, hold the phone in landscape with both ends level and the screen
angled toward you. Turn it like a steering wheel. Lower the right end to turn
right or the left end to turn left. Full steering takes 32 degrees. Hold
THROTTLE or BRAKE while turning. LEFT and RIGHT override tilt while pressed.

Open `project.godot` in Godot 4.3 to run the project. On desktop, use the arrow
keys or WASD in addition to the on-screen controls.

The **Android debug APK** workflow runs on pushes to `main` and can also be
started manually from GitHub Actions. Download `f1-racer-debug-apk` from the
completed run's artifacts.
