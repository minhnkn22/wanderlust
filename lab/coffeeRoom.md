# California coffee room

The open-front café is a shared, invented fit-out for Paloma, Saltline and Canopy. The interior layout, finishes and artwork represent local design choices. No field measurements or specific real-world café interiors were used.

## Placing another venue

Add the venue to `src/builder/coffeehouses.json`. Call `coffeeRoom(group, spec)` with the laid-out venue. The group's origin is the middle of the doorway at finished floor height. Local metres run right on X, up on Y and out to the street on Z. The v1 room is 8 × 7 × 3.24 m. The shell expects that fixed plan, paired tables in two rows and the rear serving bar. The venue owns access, seating, collisions, service and visibility. Never bake the group transform into batches as the material uses local positions for shading.

Venue accent and wood colours come from the layout as numeric sRGB. The slate lists up to eight valid menu items in order, using the same names and integer-cent prices as service. The canvas is cached by name, accent and displayed items. Counter bounds and table positions also drive the floor shading. The fill under pendants and over the back bar is a shader approximation. No additional scene lights are needed.

## Reuse and budget

The kit reuses the existing espresso rig, coastal prints, fern, oak, walnut and stone textures, and six instances of the catalogued pastry scan. No new downloaded models or texture files. Keep the cached pastry geometry and shared materials alive across unloads. Each distinct 1536 × 512 menu uses about 3 MiB of RGBA before mipmaps. The room module is about 6 kB gzipped on its own.

The isolated room produced 13 mesh submissions before shadow passes and 24,032 triangles including 11,940 for the pastry instances. This excludes the front, furniture and actors. Geometry-only Node probes used real batches and scan data with stubbed canvas and texture loading. Both a three-item and an eight-item variant had finite attributes, with unobstructed horizontal rays at 1.14 m through the entrance to Z −4.36, down the staff aisle at X 2.56 to Z −6.05 and behind the bar at X −0.60 from Z −5.82 to −6.18. Repeat after rotating the group by 1.25 radians.

For visual review compare a doorway camera at (0, 1.56, 0.8) aimed at (−0.7, 1.38, −5.3) and the right front table at (2.48, 1.20, −0.61) aimed at (−1.1, 1.4, −4.5). Check menu contrast, tray glass, picture lights, foreground door trim and the server's return path at noon and dusk. Geometry checks alone do not verify rendering or hardware frame rate.
