# Formula Sprint

Open `project.godot` in Godot 4.3 and run the project. The landscape Android
game starts in `launcher.tscn`. Select a circuit, 1–10 laps, difficulty and
graphics quality. You start third in a field of six. Wait for all five red
lights to go out and listen for the high tone before touching gas. An early
tap or hold limits engine power for the first 1.6 seconds. Braking is safe.

## Driving

- On Android hold the phone in landscape with the screen angled towards you.
  Turn it like a steering wheel. Hold the right half for gas, the left half
  to brake, or release both to coast in manual mode. Braking takes priority.
- On desktop use the arrow keys or WASD. Press P or Escape to pause.
- Use the pause button for Resume, Restart race and Race setup. Android Back
  toggles pause while racing.
- The eight-speed gearbox shifts automatically. Watch the rev lights, speed,
  gear, position and lap. The white ribbon above the speed shows the next
  section of road in perspective. You are yellow and nearby rivals are red.
  Following closely reduces drag.
- Race time starts at lights out. Lap timing starts when crossing the line.
  Pass the checkpoints in order and cross forwards to finish each lap. Best
  times are stored separately per circuit under `user://`.

## Driving aids

Open **Driving aids & tilt** in Race setup or Pause. Tap **Done** to apply
and save changes on this device. The defaults are Light steering, Strong
braking, Limit speed assist and a visible racing line.

- **Tilt sensitivity** controls how far you turn the phone to reach full
  steering. Hold it at your normal driving angle and tap **Set neutral**.
  Tap **+** for a quicker response or **−** for finer control. Full lock ranges
  from 15° to 60° and starts at 35°. The dial shows tilt and steering input
  before assists and speed limits. Drag it to try the curve without sensors.
- **Steering** helps aim through bends. Light gives extra help on tight
  turns and near the edge when you give very little input. Strong also
  guides you through gentler bends. Both relax the pull toward the racing line when
  you change lanes or run alongside a rival. Off gives you full control.
- **Brake** slows the car for approaching corners. Light applies partial
  braking. Strong starts earlier and can use full pressure. You can always
  brake harder. Off leaves braking to you.
- **Speed** controls the throttle. Off gives manual gas. Limit eases power
  before corners while you hold gas. Auto keeps accelerating after you tap
  gas once after lights out. Hold brake to stop. Releasing it resumes Auto.
  Tap gas again after pausing, restarting, spinning or going onto grass or
  gravel. Speed assist cannot brake on its own.
- **Racing line** displays green arrows for available speed, amber to lift
  and red to brake. Hiding the arrows keeps the other assists active.

The aids don't avoid collisions or guarantee you can make a corner. Steer
around traffic and allow extra room if you leave the racing line.

At race setup the planner smooths changes in curvature over the whole lap,
leaving two metres from the car's centre to each track edge. It compares a
wider line with a shorter alternative. It works backwards from corners for
braking and forwards for acceleration, using grip, downforce, power and drag.
The faster predicted lap supplies the arrows, steering target and rivals'
preferred path. This approximates a fast dry lap without traffic. The model
doesn't guarantee the fastest possible time.

## Circuits and limits

| Circuit | Metres |
| --- | ---: |
| Monza | 5,793 |
| Mexico City | 4,304 |
| Interlagos | 4,309 |
| Austin | 5,513 |
| Suzuka | 5,807 |
| Red Bull Ring | 4,318 |
| Spa-Francorchamps | 7,004 |

These are approximate layouts. The Red Bull Ring in Spielberg has a
65 m elevation range with a climb to Turn 3 and a downhill run to Turn 4.
Spa drops to Eau Rouge, climbs through Raidillon and reaches the high
point near Les Combes. Its elevation range is about 102 m. Both height
profiles are hand-shaped. Lap distances are measured in plan view.
The other courses are flat apart from Suzuka's overpass. Pit buildings, grandstands, trees, landmarks, kerbs and run-off
are stylised. See [CREDITS.md](CREDITS.md) for sources and licensing.
The original test oval remains available separately in `oval.tscn`.

The player uses a two-axle model with load transfer, limited combined grip,
downforce and speed-dependent drag. The rivals use a planned path and
speed profile. Contacts are simplified. The game has no damage model or
pit strategy. Sounds are synthesized.

## Graphics and testing

The chase camera lowers and widens at speed, looks through corners and
rises under braking. Both player and rivals lean under load. Rival cars
steer into lane changes and their wheels turn with distance travelled.

Open **Graphics & frame rate** in Race setup. Tap **Done** to save.
Start with Auto detail, Auto clarity, 60 FPS and Auto-adjust on.

- **Scene detail** sets the top quality. Auto starts from a GPU estimate
  on Android (High for Adreno 750, Low for unknown GPUs). Low builds a
  simpler track and trees. Medium adds textured vegetation, surface wear
  and more scenery. High adds longer shadows, edge blur and 2× MSAA.
  Ultra increases the view to 610 m, extends shadows and uses 4× MSAA.
- **3D clarity** controls the resolution per axis. Choose 65%, 80%, 100%
  or Auto. The automatic pixel budgets rise from 0.95 to 3.9 million
  pixels depending on detail, with a minimum scale of 50%. The HUD stays
  at display resolution.
- **Frame rate** sets a race cap of 30, 60, 90 or 120 FPS. A lower
  reported screen refresh rate limits the target. The game does not
  force the phone to change display modes. Physics stays at 60 Hz.
- **Auto-adjust** reduces resolution and detail in steps after two
  consecutive slow windows. It tries a higher step after at least 14
  steady seconds. It never goes above the chosen settings. Static meshes
  stay loaded during the race. Select Low before starting to reduce those
  as well. Switch Auto-adjust off to hold settings fixed.
- **FPS display** shows measured race FPS, active detail and resolution
  scale. Allow a few seconds after lights out for the first measurement.

The device panel reads the GPU and display rate locally. Android's
`ro.soc.model` can be a chip code or unavailable, in which case the
panel shows the logical core count. Device information is not uploaded.
Actual sustained FPS depends on the phone, display mode and temperature.

Run these commands from the project root with Godot 4.3 on the PATH.

```sh
godot --headless --editor --path . --quit
godot --headless --path . --script tests/iteration.gd
```

The smoke test checks graphics controls, simulated FPS drops and recovery,
timing gates, automatic shifts, grip, brake priority,
grid order, countdown cues, early starts, car width, Spa elevation and touch controls. On each circuit it compares predicted lap
times against the centreline, then drives solo laps using both
scripted pedals and automatic gas and braking. It checks simulated tilt,
overtaking, steering jumps and excursions. A six-car Red Bull Ring lap
also checks grade, camera motion, steering assistance, rival orientation
and body movement under braking.
It does not measure GPU performance or validate sensor calibration.

## Android build

The Android display name is Formula Sprint. The internal Godot project name
and Android package ID remain unchanged to preserve existing save locations.

The **Android debug APK** workflow runs on pushes to `main` and can be
started manually in GitHub Actions. It exports the **Android Debug** preset
for ARM64. Download `f1-racer-debug-apk` from the completed run's artifacts.
