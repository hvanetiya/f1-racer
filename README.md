# Formula Sprint

**A lightweight offline racing simulator for Android, built around a small asset budget and adaptive graphics.**

![A navy single-seater approaches a rival on the banked Cape Ridge circuit](docs/rush.png)

[38-second demo](docs/demo.mp4) · [Player guide](docs/PLAYER_GUIDE.md) · [Passing experiment](docs/PASSING.md) · [Codex evidence](docs/EVIDENCE.md) · [Credits](CREDITS.md)

## How much racing can fit on a phone?

A player with limited storage should be able to install one game, go offline and drive a full race. Formula Sprint builds cars and track scenery from code, shares meshes across the grid and adapts the rendering workload as frame times change. The player still gets tyre grip limits, weight transfer under braking, slipstreaming, eight gears and weather-dependent strategy.

**528,653 bytes** cover the seven audio clips, two fonts and four interface or launcher graphics in the tagged source. The car bodies, circuit meshes and roadside objects are generated in Godot. The verified Android ARM64 debug APK for gfg-v1.0.1 is **24.82 MB** (24,817,210 bytes), including the engine, code and imported resources. [See exactly what was counted](docs/RESOURCES.md).

The game keeps physics at 60 ticks per second while rendering can scale down for a slower device. In a controlled test, simulated slow frames triggered lower 3D resolution before scene detail fell. Sustained Android FPS and installed size still need device measurements.

### Making the same simulation approachable

Players can adjust tilt, steering, braking and speed assistance independently. A phone tester reported that the first steering aid pulled them behind slower rivals. The revised controller leaves room for a pass. In a [scripted 9° steering comparison](docs/PASSING.md), minimum lateral separation increased from 0.67 m with a fixed target to 2.85 m with the live controller.

## Try it in two minutes

1. Open **Releases** on this repository and download `Formula-Sprint-arm64.apk` from the competition release. This is a debug build for Android ARM64. Alternatively, run the source below.
2. Hold the phone in landscape. In **Driving aids & tilt**, tap **Set neutral** at your comfortable angle and **Done**. Start with Light steering and Strong braking.
3. Choose **Apex**. Wait for the five red lights to go out. Hold the right half to accelerate, tilt to steer and press the left half to brake. Aim the car's centre through the turquoise gates. Six gates and a finish within 118 seconds earn the first bronze.
4. Try **Rush** to feel the difference. The banked circuit leaves both pedals to you. Follow a rival, pull out of the slipstream and lift off for the bend.

![Apex gives the driver the next gate direction, distance, time and missed gates](docs/apex.png)

## Six ways to race

| Mode | Goal | Venue |
| --- | --- | --- |
| Grand Prix | Choose laps, tyres and difficulty for a six-car race | Seven approximate real circuits |
| Comeback | Start sixth and work through the field in one lap | Red Bull Ring |
| Knockout | Stay out of last place at every elimination | Suzuka |
| Defence | Lead as much new distance as possible | Monza |
| Apex | Thread 12 gates against the clock | Interlagos |
| Rush | Carry speed through banked turns and race five rivals | Cape Ridge, an original 5.46 km course |

Each of the four missions has five levels. Bronze unlocks the next challenge. Medals and settings stay on the device. Missions and Rush have unlimited attempts. Grand Prix uses a separate tyre inventory. See the [full rules, settings and limitations](docs/PLAYER_GUIDE.md).

## Run from source

Use standard Godot **4.3 stable** with the Mobile renderer. Import `project.godot` and press F5. The paddock opens first. Use the mouse in menus and WASD or arrow keys to drive on desktop. Press P or Escape to pause. No game server, account or external asset download is required.

```sh
godot --headless --path . --import
godot --headless --path . --script tests/passing.gd
godot --headless --path . --script tests/iteration.gd
```

The first test prints a comparison table. The second should end with `Iteration smoke test passed`. Use a disposable Godot profile for testing. [AGENTS.md](AGENTS.md) explains the checks and save boundaries.

## Build and inspect

The [Android workflow](.github/workflows/android-debug.yml) exports the `Android Debug` preset on `main`. Competition tags also package the APK, Godot project ZIP and checksums as release assets. The display name is Formula Sprint. The older internal project and package names keep existing saves readable.

[Architecture and trade-offs](docs/DESIGN.md) · [Validation record](docs/VALIDATION.md) · [Asset licences](CREDITS.md)

The game targets 60 FPS with adaptive graphics. Sustained performance depends on hardware and temperature. The racing rules, contact model and elevations are simplified. Formula Sprint is an independent project without team or championship affiliation.
