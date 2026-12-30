# Formula Sprint

**An offline Android racing game for people who want help through a corner and control over a pass.**

![A navy single-seater approaches a rival on the banked Cape Ridge circuit](docs/rush.png)

[38-second demo](docs/demo.mp4) · [Player guide](docs/PLAYER_GUIDE.md) · [Passing experiment](docs/PASSING.md) · [Codex evidence](docs/EVIDENCE.md) · [Credits](CREDITS.md)

## The problem

On a phone, a small tilt has to communicate both “help me through this bend” and “let me move off the line”. During testing, steering assistance kept pulling the car back behind a slower rival. Turning help off made overtaking easier but put the whole burden of cornering back on the player.

Formula Sprint eases the pull toward the racing line during a lane change or close pass. Players can tune tilt, steering, braking, speed control and visual guidance independently. The same player can practise one skill in a short session, then race a full grid with fewer aids.

In [a repeatable 9° tilt test](docs/PASSING.md), Strong assistance with a fixed target left **0.67 m** between the car centres during overlap. The live controller left **2.85 m**. The test requires more than 2.35 m. Smaller tilts still failed. These are simulated distances on a straight, not human playtest statistics.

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
godot --headless --editor --path . --quit
godot --headless --path . --script tests/passing.gd
godot --headless --path . --script tests/iteration.gd
```

The first test prints a comparison table. The second should end with `Iteration smoke test passed`. Use a disposable Godot profile for testing. [AGENTS.md](AGENTS.md) explains the checks and save boundaries.

## Build and inspect

The [Android workflow](.github/workflows/android-debug.yml) exports the `Android Debug` preset on `main`. Competition tags also package the APK, demo and checksums as release assets. The display name is Formula Sprint. The older internal project and package names keep existing saves readable.

[Architecture and trade-offs](docs/DESIGN.md) · [Validation record](docs/VALIDATION.md) · [Asset licences](CREDITS.md)

The game targets 60 FPS with adaptive graphics. Sustained performance depends on hardware and temperature. The racing rules, contact model and elevations are simplified. Formula Sprint is an independent project without team or championship affiliation.
