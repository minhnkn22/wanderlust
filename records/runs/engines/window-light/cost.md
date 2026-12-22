Milliseconds per unpresented 1280 x 720 frame, Apple M2 Mac mini, Godot 4.7.2 Forward+ Metal, offscreen, one serial run each.
Fixed views: 90 frames after the picture. Moving passes: 312 frames along the pass. Not a frame rate. Run to run, a figure moves by about 0.3 ms.
The poses are the 26 of records/runs/engines/architecture-detail/poses.json, so the columns continue that record's table.

view | before | switched off | after | economy before | economy after | after minus switched off
--- | --- | --- | --- | --- | --- | ---
beach-house-14 | 13.82 | 13.59 | 13.69 | 10.47 | 10.49 | +0.11
beach-house-21 | 12.13 | 11.43 | 12.23 | 9.01 | 9.52 | +0.80
close-door | 9.88 | 9.92 | 9.87 | 7.11 | 7.20 | -0.05
close-house | 12.65 | 12.55 | 12.62 | 9.64 | 9.41 | +0.07
close-mullion | 9.78 | 9.63 | 9.57 | 6.89 | 6.79 | -0.06
close-sill | 11.54 | 11.33 | 11.93 | 8.79 | 8.53 | +0.60
door-14 | 10.39 | 10.11 | 10.12 | 7.35 | 7.21 | +0.01
door-21 | 8.56 | 8.42 | 9.73 | 5.90 | 6.71 | +1.31
drive-14-moving | 18.43 | 19.52 | 18.49 | 16.51 | 16.07 | -1.02
drive-21-moving | 12.52 | 13.42 | 14.42 | 10.64 | 11.72 | +1.00
house-14 | 13.82 | 13.30 | 13.58 | 10.08 | 10.28 | +0.28
house-21 | 11.49 | 11.28 | 13.20 | 8.67 | 9.52 | +1.92
house-rain | 13.88 | 13.74 | 13.33 | 10.20 | 10.17 | -0.41
inland-14 | 15.35 | 14.80 | 14.96 | 11.08 | 11.02 | +0.17
inland-21 | 11.66 | 11.49 | 12.61 | 8.70 | 9.17 | +1.12
road-14 | 13.91 | 13.61 | 13.62 | 10.73 | 10.66 | +0.01
road-21 | 11.64 | 11.43 | 11.64 | 8.78 | 9.11 | +0.21
seaward-14 | 12.43 | 12.19 | 12.07 | 9.01 | 9.15 | -0.12
seaward-21 | 10.01 | 9.82 | 11.09 | 7.10 | 8.16 | +1.27
shops-14 | 11.72 | 11.29 | 11.53 | 8.23 | 8.23 | +0.24
shops-21 | 9.49 | 9.22 | 9.22 | 6.60 | 6.71 | -0.00
villa-14 | 10.75 | 10.98 | 10.61 | 7.81 | 7.81 | -0.37
villa-21 | 9.05 | 8.62 | 9.54 | 6.24 | 6.67 | +0.91
villa-rain | 10.99 | 10.64 | 10.41 | 8.02 | 7.97 | -0.23
walk-14-moving | 16.71 | 17.22 | 16.78 | 13.94 | 14.23 | -0.44
walk-21-moving | 10.17 | 10.08 | 11.40 | 7.56 | 8.34 | +1.32
**mean of 14 fixed day views** | 12.21 | 11.98 | 12.00 | 8.96 | 8.92 | +0.02
**mean of 8 fixed night views** | 10.50 | 10.21 | 11.16 | 7.62 | 8.20 | +0.94
**mean of 2 moving day passes** | 17.57 | 18.37 | 17.64 | 15.23 | 15.15 | -0.73
**mean of 2 moving night passes** | 11.35 | 11.75 | 12.91 | 9.10 | 10.03 | +1.16

Draw calls and primitives are the same in every column of a row: the pass adds lights, not geometry.
Shadow draw calls in the saved frame are 0 at night in all columns: the entrance lights' shadow maps are drawn when a light first shows and kept.

## What was tried and dropped

Night views only, same machine and harness, before the final style was fixed. Mean of the 8 fixed night views and of the 2 moving night passes.

configuration | fixed | moving
--- | --- | ---
before | 10.50 | 11.35
rectangle lights, 2 storeys, 9 m reach, drawn to 80 m, shadows to 30 m | 22.71 | 28.72
the same without shadows | 18.52 | 22.27
rectangle lights, ground floor, 6 m reach, drawn to 50 m, no shadows | 14.21 | 15.85
the same with shadows to 12 m | 15.16 | 18.06
the same drawn to 26 m, no shadows | 13.51 | 14.89
cosine lobes, ground floor, 6 m reach, drawn to 50 m, no shadows | 10.67 | 11.73
cosine lobes, 2 storeys, 9 m reach, drawn to 80 m, no shadows | 11.42 | 13.56
the same with shadows to 30 m | 20.43 | 27.86
final style, entrance lights shadowless | 11.40 | 13.33
final style | 11.40 | 13.12

The rectangle rows used a light 2.4 times too strong, found and corrected by window_light_metal.gd afterwards. Their cost does not depend on strength.
