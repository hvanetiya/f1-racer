# Design and engineering notes

## Storage and rendering budgets

Formula Sprint builds an offline race from route coordinates, mathematical surfaces and shared car geometry. This trades some start-up work and runtime memory for fewer files to download. The graphics controller adjusts the 3D workload separately from the car simulation. [Resource measurements](RESOURCES.md) record the source asset budget and the limits of our tests.

## A small racing game with room to learn

The initial request was simple. Make a phone feel like a steering wheel without filling the screen with buttons. Testing raised two more questions. Can a beginner get help without losing control of a pass? Can a player who knows little about motorsport understand what to improve on a second attempt?

The first question led to [a controlled passing test](PASSING.md). The second led to four short missions. In Defence, only newly covered distance in first place counts. In Apex, a driver can see exactly which side of the road the next gate occupies. Bronze opens the next level even if gold is out of reach. A player can practise these missions offline without waiting for Grand Prix tyre stock.

## Runtime map

```mermaid
flowchart TD
    A[Launcher and paddock] --> B[Race setup and weather]
    B --> C[Route and surface]
    C --> D[Racing line and speed plan]
    D --> E[Steering and pedal assistance]
    D --> F[Rival decisions]
    G[Tilt and touch] --> E
    E --> H[Player car at 60 Hz]
    H --> I[Race control and objectives]
    F --> I
    I --> J[Timing and results]
    H --> K[Chase camera and audio]
```

| Responsibility | Files | Decision |
| --- | --- | --- |
| Session | [launcher.gd](../launcher.gd), [setup.gd](../setup.gd), [weekend.gd](../weekend.gd) | Grand Prix spends a tyre use at lights out. Missions receive a separate dry setup. |
| Track | [monza_route.gd](../monza_route.gd), [circuits.gd](../circuits.gd), [cape_ridge.gd](../cape_ridge.gd) | A distance and lateral offset locate a point on a route. The custom speedway adds banking. |
| Planning | [racing_line.gd](../racing_line.gd), [racing_guide.gd](../racing_guide.gd) | Compare candidate lines using estimated lap time. Propagate braking limits backwards and acceleration forwards. |
| Player | [tilt.gd](../tilt.gd), [controls.gd](../controls.gd), [car.gd](../car.gd) | Neutral calibration and adjustable lock convert phone motion to steering. Front and rear grip respond to load, speed and surface. |
| Competition | [race.gd](../race.gd), [race_control.gd](../race_control.gd), [challenge.gd](../challenge.gd) | Rivals follow a path and respond to traffic. The player uses the vehicle model. Penalties can change the finishing order. |
| Presentation | [main.gd](../main.gd), [formula.gd](../formula.gd), [graphics.gd](../graphics.gd) | Share generated car meshes, animate wheels separately and adapt rendering independently of the fixed physics tick. |
| Feedback | [timing.gd](../timing.gd), [approach_map.gd](../approach_map.gd), [race_audio.gd](../race_audio.gd) | A thin local map, live order, revs and timed cues leave the road visible. |

## What we chose to leave out

A phone can run the game without a login or race server. Saves use Godot's local `user://` directory. There is no cross-device sync. Device time controls tyre refills, so changing the clock can affect them. Rivals use a cheaper speed profile than the player's tyre model. Contact, weather and flags are simplified. The seven named routes approximate real circuits using credited data. Cape Ridge is original. No team or series affiliation is implied.

## What to measure on a phone

Use the same circuit, settings and lap count for each comparison. Record the phone model, OS, GPU, screen refresh, detail, clarity and FPS target. Enable the in-game FPS display. Note the measured FPS and resolution at the start, after five minutes and after ten minutes. Repeat with auto-adjust off. Record stutter or missed input along with the numbers. Verify simultaneous tilt and braking, neutral calibration, app pause and save reload. A headless pass cannot answer these questions.
