# Formula Sprint player guide

Open `project.godot` in Godot 4.3 and run the project. The landscape Android
game starts in `launcher.tscn`. Choose a livery and tap **Choose mode**.
In Grand Prix you start third in a field of six. Wait for all five red
lights to go out and listen for the high tone before touching gas. An early
tap or hold limits engine power for the first 1.6 seconds. Braking is safe.

## Modes

- **Grand Prix** keeps the seven circuits, race rules, tyre strategy and rivals.
- **Comeback** starts you sixth at the Red Bull Ring. Race one lap against
  five rivals. Fourth earns bronze, second earns silver and a clean win
  within 78 seconds from lights out earns gold on level one. The time
  limit falls to 76 seconds and the field gets faster.
- **Knockout** eliminates the last car at Suzuka every 17 seconds at first.
  The interval drops by one second per level as the field speeds up. Survive
  two cuts for bronze, four for silver or all five cleanly for gold.
  Return any illegally gained place before the next cut to avoid elimination.
- **Defence** puts you on pole at Monza. Score by leading on the road.
  Repeating a stretch cannot earn credit twice. A clean win with 75% led
  earns gold at first. By level five, defend 95% against faster rivals.
- **Apex** is a solo precision lap at Interlagos. Aim the centre of your
  car between the turquoise posts. Finish before the timer runs out, including
  penalties. The 12 gates narrow and your time drops from 118 to 94 seconds.
- **Rush** is a six-car race around Cape Ridge, an original 5.46 km course
  with banked turns, changing elevation and bridges over the bay. Tilt to
  steer and hold right to accelerate. Release to coast. The left brake
  remains available. Automatic throttle, brake and speed aids and the guide
  line are disabled for this race. Steering assistance follows your setting.
  Follow another car for a tow, then pull alongside while the effect fades.

Each of the four missions has five levels. Bronze or better unlocks the next
one in the mode picker. Restart retries the current level. Use the arrows
to replay unlocked levels. Existing medals count toward level one.
Missions and Rush have dry conditions, soft tyres and unlimited retries.
Gold requires no jump start, track-limit strikes or penalties. Your highest
medal for each level is saved in `user://challenges.cfg`. The three circles in
the mode picker show the medals you have earned. Midnight navy is the new
default livery. Existing saves using the old papaya default switch once.
You can reselect papaya in the paddock.

## Grand Prix setup

1. **Paddock** shows your car in a 3D service bay. Tap a colour to preview
   the livery. Open the driving aids or graphics settings here.
2. **Circuit** lets you select a track, lap count and rival difficulty.
3. **Strategy** shows the automatic forecast, grip and available tyre sets.
   Select a compound and tap **Start race**. Back takes you to the previous
   step. The forecast stays fixed while you compare tyres.

The grip percentages compare with the original dry asphalt grip. Grass,
gravel and kerbs still affect grip.

| Conditions | Soft | Medium | Hard | Wet |
| --- | ---: | ---: | ---: | ---: |
| Clear | **110.5%** | 105.5% | 100% | 84% |
| Cloudy | **108%** | 103.5% | 98% | 88% |
| Hot | 99% | 105.5% | **108%** | 78% |
| Rain | 63% | 60% | 56% | **94%** |

The chance of rain is 20% at Monza,
12% at Mexico City, 32% at Interlagos, 15% at Austin, 30% at Suzuka,
24% at the Red Bull Ring and 40% at Spa. These are game settings. The forecast stays fixed during the
race and on direct restarts. Returning to setup rolls a new forecast.
Rain adds spray-like streaks, darker skies and wet asphalt. Rivals adjust
their pace for the conditions independently of your tyre choice.

Each compound starts with three uses. Lights out spends one, including
after a restart. Leaving the grid before lights out costs nothing. Each
compound recovers one use every ten minutes up to three, even with the
game closed. Pick another compound if yours runs out. If all four run out
you must wait for the next refill. The timer uses the device clock. Choices
and refill times are saved locally in `user://garage.cfg`. See `weekend.gd`
for the grip table, rain chances and timer. There is no tyre wear or pit stop.

## Race control

The five pairs of red lights are mounted on the start gantry. The lamps
remain visible after the lights go out. The left timing strip lists all
six cars in race order, with fictional rival codes and a stripe matching
each car. Your row is highlighted in white.

- Rivals react after a repeatable delay, hold their lane off the grid,
  check for closing cars before moving across and leave room alongside.
  They slow under yellow and yield when being lapped. You can still collide.
- Yellow means slow down and avoid overtaking. Green means the caution
  has ended. White warns about a slow car ahead. Blue asks you to let a
  faster car lap you. The chequered flag marks the finish.
- Keeping a tyre on the white line is legal. All four wheels beyond it
  invalidate the lap for best time. Each excursion counts once. The third
  gets a final black-and-white warning. Each further one adds five seconds.
- If you gain a place off track or under yellow, let the same driver back
  through within five seconds. Keeping the advantage or crossing the finish
  with the place still owed adds ten seconds. The provisional result counts
  down while following cars can beat your adjusted time.
- A severe crash ends your race immediately with a DNF. Restart or return to
  setup. A light scrape is survivable. The threshold is 12 m/s closing speed
  into the contact, so a glancing brush at high speed can still be safe.

This is a simplified sprint ruleset inspired by the [FIA penalty guidelines](https://www.fia.com/sites/default/files/2026_f1_penalty_guidelines.pdf#page=2)
and [flag signals](https://api.fia.com/system/files/documents/appendix_h_2026_published_12032026.pdf#page=19).
The return window and crash threshold are game choices. Rivals are constrained
to stay on track. Penalty adjudication applies to the player. There is no
fault review, safety car, red flag suspension or black flag disqualification.

## Driving

- On Android hold the phone in landscape with the screen angled towards you.
  Turn it like a steering wheel. Hold the right half for gas, the left half
  to brake, or release both to coast in manual mode. Braking takes priority.
- On desktop use the arrow keys or WASD. Press P or Escape to pause.
- Use the pause button for Resume, Restart race and Race setup. Android Back
  toggles pause while racing.
- The eight-speed gearbox shifts automatically. Watch the rev lights, speed,
  gear, position and lap. The thin white line above the speed shows the next
  section of road in perspective. It leans into turns and lowers as you
  speed up. The yellow arrow is you. Red arrows mark nearby rivals.
  Following closely reduces drag.
- Race time starts at lights out. Lap timing starts when crossing the line.
  Pass the checkpoints in order and cross forwards to finish each lap. Best
  times are stored separately per circuit under `user://`.

## Driving aids

Open **Driving aids & tilt** in the paddock or Pause. Tap **Done** to apply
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
preferred path. This estimates a fast lap for the selected tyres and weather without traffic. The model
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
are stylised. See [CREDITS.md](../CREDITS.md) for sources and licensing.
The original test oval remains available separately in `oval.tscn`.

The player uses a two-axle model with load transfer, limited combined grip,
downforce and speed-dependent drag. The rivals use a planned path and
speed profile. Contacts are simplified. Damage does not accumulate. Sounds are synthesized.

## Graphics and testing

The chase camera lowers and widens at speed, looks through corners and
rises under braking. Both player and rivals lean under load. Rival cars
steer into lane changes and their wheels turn with distance travelled.

Open **Graphics** in the paddock. Tap **Done** to save.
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

The smoke test checks the garage, offline refills, wet grip, launch reaction,
traffic gaps, penalties, crash retirement, graphics controls, simulated FPS drops and recovery,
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
