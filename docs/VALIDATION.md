# Validation record

The game under test was revision `46c5cf4`. The submission adds documentation, a benchmark and release automation. It does not change the race simulation.

## Local checks

Godot 4.3 stable on Windows. The [integration suite](../tests/iteration.gd) exited with code 0 and printed `Iteration smoke test passed`. It used an isolated profile. The [passing comparison](../tests/passing.gd) exited with code 0 and produced [16 rows](passing.csv).

| Scripted run | Observed result |
| --- | --- |
| Comeback, reference driver | First in 75.617 s, gold |
| Comeback, held throttle with assistance | First in 80.050 s, silver |
| Knockout, reference driver | Five eliminations survived in 85 s, gold |
| Knockout, held throttle | Retired after 11.033 s, no medal |
| Defence | Led 100% of the lap in 90.700 s, gold |
| Apex | 12 gates in 85.017 s, gold |
| Rush, two throttle lifts | Second in 65.633 s, no brake input |

The held-throttle cases are intentional negative controls. Results describe this input sequence on this build. A faster phone should not alter the fixed simulation tick.

## Planner predictions

The same model estimates both columns. The comparison tests the path planner against a centreline under its own assumptions. It does not establish a real driver's time saving.

| Circuit | Planned lap (s) | Centreline (s) |
| --- | ---: | ---: |
| Monza | 87.25 | 94.67 |
| Mexico City | 84.30 | 93.70 |
| Interlagos | 77.70 | 86.41 |
| Austin | 108.88 | 123.60 |
| Suzuka | 99.49 | 112.42 |
| Red Bull Ring | 72.47 | 78.70 |
| Spa | 113.47 | 126.30 |

## What the video shows

The [silent demo](demo.mp4) was captured from desktop Godot's Mobile renderer on Intel HD Graphics 520. Frames were sampled from a fixed-step simulation, then captioned. At 0:04 a slow-motion overhead comparison uses the same 9° Strong test as the benchmark with contacts disabled. At 0:12.5 the normal chase view shows Apex. Around 0:23 it switches to a later section of Rush. The final screen shows the mission picker. The captions and overhead test camera are editorial aids.

## Boundaries and diagnostics

The sandbox reported a root-certificate-store error on headless startup. The offline assertions completed. Known dummy-renderer null mesh messages were filtered from the console summary. A separate temporary camera capture harness reported resources still referenced on exit. The overhead run printed 0.66993 and 2.84898 m, consistent with the standalone test. The capture harness is outside the game.

No sustained Android FPS, battery, thermal, sensor or user-study figures are reported. The project owner played earlier Android builds. A fresh tagged APK still needs an install and smoke run. For a manual check, calibrate neutral, start Apex, pass a gate, pause and restart, then try a six-car Rush race. Check save persistence after reopening the game.

## Fresh archive check

A first-run check on Windows exposed incomplete imports after an immediate editor quit. The launcher could exit with status zero while the SVG and WAV dependencies were missing. The competition workflow now uses Godot's dedicated import mode. Reproduce by extracting the source into a new directory, running the import command in the README, then running the game. Check the console for resource or script errors as well as the exit status.
