# Formula Sprint · Codex evidence index

The central engineering question is how to deliver a complete offline race within a small mobile asset budget. Start with the [resource measurements](RESOURCES.md), then inspect the adaptive graphics controller in commit `785e249`. The project began with a flat test track. Its direction changed when phone tests exposed steering that fought overtakes and missions that could be completed before the first meaningful corner. This index connects those decisions to code. It was written at submission time. The private evidence pack contains the timestamped conversation and usage records.

## Eight stages of the work

These headings group the work retrospectively. Development moved back and forth between stages.

| Stage | What the developer asked for or observed | Codex contribution and trace |
| --- | --- | --- |
| 1 · Understand | Make touch pedals and phone steering work together on a small display. | Traced input and handling, introduced gyro steering and a follow camera. `0564667`, [tilt](../tilt.gd) |
| 2 · Define | Preserve control at speed, support short sessions, target 60 FPS and keep Android builds working. | Split simulation, presentation and packaging. `e0757fd`, [project settings](../project.godot) |
| 3 · Design | A beginner should be able to leave the suggested line and pass. | Planned curvature, acceleration and braking together, then separated the steering target from the displayed line. `7025d6d`, `5cc548f`, [experiment](PASSING.md) |
| 4 · Build | Develop the complete race in phases. | Implemented vehicle dynamics, 3D car, circuits, traffic, sound, menus and graphics across `d630fa8` through `cebd975`. [System map](DESIGN.md) |
| 5 · Test | Verify braking, track limits, automatic controls, touch and mission scoring. | Built a fixed-step Godot harness and ran simulated laps, input sequences and race scenarios. [Test source](../tests/iteration.gd), [observations](VALIDATION.md) |
| 6 · Review and refine | An early speed objective ended before the chicane. A circular high-speed challenge lacked overtaking. | Replaced the early modes in `d31f25a` with tiered missions and a banked race in `9c81c36`. Added Defence, Apex and levels in `0ec7cee`. |
| 7 · Deliver | Keep the game testable on Android after each iteration. | Corrected export settings in `579738f` and `94c54e4`, reviewed rendered views and reshaped the car in `46c5cf4`. [Demo](demo.mp4) |
| 8 · Automate | Make the same build and checks repeatable for a reviewer. | Maintained [Android CI](../.github/workflows/android-debug.yml), automated release assets for competition tags and added a [paired passing test](../tests/passing.gd). |

## Human decisions and Codex use

The developer selected the scope, drove builds on a phone, rejected the magnetic steering and easy missions, chose a grounded race over a points mode and requested a bodywork redesign after a livery pass. Codex inspected source, researched references, implemented changes, ran Godot scenarios, reviewed captures, compared failures and prepared Git commits. The final scope stays in Godot. Engine migration remained a feasibility discussion.

The local Codex record contains medium, high and xhigh effort settings. The original record identifies the model per turn. These are observations, not a claim that effort was manually selected or that a more expensive setting caused a better result. The submission pack lists the chronology. Private correspondence, account details and raw session files do not belong in the public repository.

## Inspect the history

```sh
git log --reverse --oneline
git diff d31f25a 9c81c36 -- challenge.gd race.gd
git show 0ec7cee -- tests/iteration.gd
git show 46c5cf4 -- formula.gd garage.gd
```

The current [agent instructions](../AGENTS.md) were added for reproducibility during submission preparation. They did not govern the earliest commits.
