# Can a beginner still choose a passing lane?

A phone tester reported that steering help felt magnetic. It helped them stay on the racing line, then pulled them back toward a slower rival when they tried to pass. That is a concrete failure for a racing game. The driver has to be able to choose a different line.

[Watch the split-screen test](demo.mp4) · [Read all 16 runs](passing.csv) · [Run the experiment](../tests/passing.gd)

## What changed

The planner supplies a fast path for an empty circuit. In traffic, the driver can have a better idea. In [Race.steering](../race.gd), recent steering input and nearby cars progressively move the steering target toward the driver's current lane. The offset stays inside the planner's limit. The controller blends back after the manoeuvre. Light assistance can still help with a tight bend or a likely departure.

## Test design

Run `godot --headless --path . --script tests/passing.gd` after importing with Godot 4.3. The experiment runs the actual player physics on Monza's start straight at 60 Hz. Each pair starts 25 m behind a scripted rival. The player travels at 52 m/s and the rival at 39 m/s. Apply gas and tilt right for 34 ticks, countersteer at 82% of that angle for 28 ticks, then hold neutral through tick 136.

The **fixed** comparison calls the car's steering helper with the planner's target and nominal assist strength. It is a constructed baseline, not a recording of a historical release. **Live** calls the current race controller. Both use the same input trace and car. The test moves the rival in a straight line with collision response disabled so a contact cannot push the cars apart and improve the result.

A pass clears this test when all three conditions hold.

- While the longitudinal gap is under 5.65 m, lateral centre separation always exceeds 2.35 m.
- Peak displacement from the straight's centre stays under 4.8 m.
- The player finishes more than 5.65 m ahead.

## Observed minimum lateral separation

Godot 4.3 stable, desktop headless. Values are metres between centres, not the space between tyres. Bold entries meet all three conditions.

| Initial tilt | Light fixed | Light live | Strong fixed | Strong live |
| ---: | ---: | ---: | ---: | ---: |
| 5° | 1.104 | 1.273 | 0.259 | 1.086 |
| 7° | 1.894 | 2.182 | 0.503 | 1.975 |
| 9° | **2.720** | **3.095** | 0.670 | **2.849** |
| 11° | **3.478** | **4.013** | 0.894 | **3.702** |

At 9° with Strong assist, the live controller cleared the threshold by 0.499 m. Both 5° and 7° still failed. A live 11° input with Light assist reached 4.693 m of displacement, close to the 4.8 m test limit. Simply steering more has costs.

This isolates a straight-line manoeuvre. There are no human success rates here. The test does not establish comfort on different phones or safety in a corner. The separate [integration suite](../tests/iteration.gd) exercises normal race contact and asserts a clear 9° pass on both settings.

## Next player study

Give a new player two attempts on the same circuit, then let them adjust assistance and repeat. Alternate the starting setting across players. Record clean passes, departures, time to finish and whether the driver felt in control. Keep failures and device settings. Ask permission before recording anyone. No such study is claimed here.
