# F1 Racer - Test Track

A landscape Godot 4.3 Android driving prototype with a 3D oval, an open-wheel
car and a chase camera. The Mobile renderer targets 60 FPS. The track and car
meshes are generated at startup. Driving and camera tuning live in `car.gd`.

On Android, hold the phone in landscape with both ends level and the screen
angled toward you. Turn it like a steering wheel. Lower the right end to turn
right or the left end to turn left. Full steering takes 32 degrees.
Hold the right half of the screen for gas or the left half to brake. Lift both
thumbs to coast. Braking takes priority if both sides are held.

Open `project.godot` in Godot 4.3 to run the project. On desktop, use the arrow
keys or WASD to steer, accelerate and brake.

The **Android debug APK** workflow runs on pushes to `main` and can also be
started manually from GitHub Actions. Download `f1-racer-debug-apk` from the
completed run's artifacts.
