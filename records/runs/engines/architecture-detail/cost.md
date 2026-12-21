Milliseconds per unpresented 1280 x 720 frame, Apple M2 Mac mini, Godot 4.7.2 Forward+ Metal, one serial run each.
Fixed views: 90 frames after the picture. Moving passes: 312 frames along the pass. Not a frame rate.

view | before | pass off | after | economy before | economy after | draw calls before -> after | primitives before -> after
--- | --- | --- | --- | --- | --- | --- | ---
beach-house-14 | 12.36 | 12.29 | 13.09 | 9.30 | 10.17 | 908 -> 925 | 1810204 -> 1820624
beach-house-21 | 10.35 | 10.35 | 11.30 | 7.82 | 8.65 | 928 -> 945 | 1810244 -> 1820664
close-door | 9.27 | 9.45 | 9.69 | 6.54 | 6.82 | 70 -> 87 | 997129 -> 1017969
close-house | 11.27 | 11.26 | 12.25 | 8.09 | 8.98 | 104 -> 123 | 1146860 -> 1170248
close-mullion | 9.03 | 9.15 | 9.52 | 6.27 | 6.62 | 68 -> 85 | 993493 -> 1014333
close-sill | 10.41 | 10.49 | 11.11 | 7.72 | 8.24 | 113 -> 130 | 1290498 -> 1311338
door-14 | 9.43 | 9.46 | 9.77 | 6.50 | 6.96 | 58 -> 70 | 905058 -> 917960
door-21 | 7.41 | 7.48 | 8.41 | 4.77 | 5.75 | 59 -> 71 | 905060 -> 917962
drive-14-moving | 17.25 | 17.32 | 18.60 | 15.01 | 16.59 |  | 
drive-21-moving | 11.09 | 10.96 | 12.71 | 8.85 | 10.65 |  | 
house-14 | 11.84 | 11.91 | 13.01 | 8.82 | 9.99 | 116 -> 136 | 1212551 -> 1236895
house-21 | 9.81 | 9.78 | 11.16 | 7.09 | 8.43 | 124 -> 144 | 1212567 -> 1236911
house-rain | 11.84 | 12.14 | 13.30 | 8.86 | 9.80 | 117 -> 137 | 1214401 -> 1238745
inland-14 | 13.77 | 13.65 | 14.58 | 10.05 | 10.77 | 118 -> 124 | 1200044 -> 1204148
inland-21 | 10.22 | 10.38 | 11.19 | 7.24 | 8.13 | 120 -> 126 | 1200048 -> 1204152
road-14 | 12.60 | 12.50 | 13.42 | 9.60 | 10.28 | 249 -> 272 | 1705732 -> 1733528
road-21 | 10.11 | 10.17 | 10.96 | 7.48 | 8.46 | 278 -> 301 | 1705790 -> 1733586
seaward-14 | 10.78 | 10.80 | 12.01 | 7.80 | 8.68 | 73 -> 83 | 1037469 -> 1054889
seaward-21 | 8.69 | 8.92 | 9.63 | 5.92 | 6.73 | 74 -> 84 | 1037471 -> 1054891
shops-14 | 10.85 | 10.88 | 11.09 | 7.67 | 7.83 | 935 -> 943 | 1277782 -> 1283802
shops-21 | 8.74 | 8.78 | 9.02 | 5.98 | 6.35 | 945 -> 953 | 1277802 -> 1283822
villa-14 | 9.77 | 9.97 | 10.25 | 7.00 | 7.52 | 65 -> 76 | 920616 -> 931220
villa-21 | 7.77 | 7.75 | 8.47 | 5.12 | 5.92 | 66 -> 77 | 920618 -> 931222
villa-rain | 9.72 | 9.88 | 10.54 | 7.03 | 7.54 | 66 -> 77 | 922466 -> 933070
walk-14-moving | 15.50 | 15.40 | 16.48 | 12.88 | 13.67 |  | 
walk-21-moving | 8.72 | 8.78 | 9.65 | 6.44 | 7.50 |  | 

mean of 22 fixed views | 10.27 | 10.34 | 11.08 | 7.39 | 8.12
mean of 4 moving passes | 13.14 | 13.12 | 14.36 | 10.80 | 12.10

after minus before, fixed views: 0.25 to 1.46 ms; moving: drive-14-moving +1.35, drive-21-moving +1.62, walk-14-moving +0.98, walk-21-moving +0.93
economy after minus economy before, fixed: 0.16 to 1.34 ms; moving: drive-14-moving +1.58, drive-21-moving +1.80, walk-14-moving +0.79, walk-21-moving +1.06

buildings (after): {"build_ms": 273.903, "fittings": 176, "lights": 149, "lit": 72, "members": 28790, "night": 1.0, "panes": 9164, "plaster": true, "runs": 1376, "sections": 8, "triangles": 254312, "wall_vertices": 717930}
buildings (economy after): {"build_ms": 277.498, "fittings": 176, "lights": 149, "lit": 72, "members": 28790, "night": 1.0, "panes": 9164, "plaster": true, "runs": 1376, "sections": 8, "triangles": 254312, "wall_vertices": 717930}
