# A small asset budget for eight circuits

Formula Sprint builds seven approximate real circuits and the original Cape Ridge speedway. The player and five opponents share generated car parts. The game uses a two-axle player model and a less expensive path and speed model for opponents. The engineering goal is to keep the decisions that make racing interesting even when the phone has less graphics capacity.

## Storage evidence at gfg-v1.0.1

| Source files | Count | Bytes |
| --- | ---: | ---: |
| Synthesized mono WAV clips | 7 | 293,660 |
| Barlow font files | 2 | 220,544 |
| Launcher images and SVG mark | 4 | 14,449 |
| **Total** | **13** | **528,653** |

Reproduce with `git ls-tree -rl gfg-v1.0.1 -- audio branding`. Sum the byte column for files ending in .wav, .ttf, .png and .svg. Godot import instructions and font licences are outside this specific count. Licences are included in the distribution.

This counts the source media in those two directories only. APK size, installed footprint, memory and GPU workload are separate measurements. The engine, scripts, circuit coordinates, shaders and packaged resource formats all affect the final build. The demonstration video is documentation, excluded from game import by `docs/.gdignore`.

## What scales at runtime

- [Car geometry](../formula.gd) is generated and cached. The garage and field reuse it. This avoids shipping a separate model for each paint choice.
- [Circuit data](../circuits.gd) and [route construction](../monza_route.gd) describe the road in metres. [Scenery](../monza_scenery.gd) supplies visual references for speed. Generation still uses processing time and memory.
- [Graphics settings](../graphics.gd) use the Android GPU name as an initial estimate. Unknown adapters start at Low. With auto-adjust enabled, two consecutive slow windows trigger a step down. Recovery initially requires 14 steady windows.
- At the 50% scale floor a 2560 × 1440 image has a nominal 1280 × 720 3D buffer. That is one quarter of the original pixel count. Frame time also depends on geometry, shading, CPU and driver costs. Physics continues at a fixed 60 Hz.

## What the tests establish

Run [the integration suite](../tests/iteration.gd) as described in the [README](../README.md). The graphics test feeds synthetic 40 ms intervals to a controller targeting 60 FPS. It checks transient resistance, resolution reduction before detail reduction, recovery, the lower bound and preservation of user preferences. The test passed on desktop. It does not benchmark a phone.

To complete device validation, measure the downloaded APK and Android storage after installation separately. Use the same race, camera and grid across devices. Log preset, clarity, refresh rate, measured FPS and temperature conditions at start, five and ten minutes. Compare Auto against fixed quality. Keep observed results separate from the 60 FPS target.
