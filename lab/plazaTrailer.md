# Polished food trailers

[Experience Pismo Beach](https://www.experiencepismobeach.com/) identifies an Airstream information center on the pier. In its [plaza dusk photo](https://experiencepismobeach.com/wp-content/smush-webp/2026/12/pismo-beach-letters-pier-plaza-dusk-hero.jpg.webp), the trailers sit past the illuminated letters, with rounded bright rooflines, dark openings and rooftop equipment visible at the far right. [Airstream's Flying Cloud](https://www.airstream.com/travel-trailers/flying-cloud/) and its [curb elevation](https://a-us.storyblok.com/f/1023767/1920x1080/9d1e085a11/flying-coud-exterior-curb.jpg/m/768x0/filters:quality(74)) informed the pressed aluminum, narrow seams, dark inset windows, awning arms and roof vents. The photographs were used for visual study only.

The food stands, kitchen, tandem running gear, paintwork, illustrated marquees and dimensions are original interpretations. The photograph does not establish individual vehicle models, exact vendor positions or current menus. The visitor site's separate Pier Plaza page was inaccessible during this review.

## Reuse and placement

Use `plazaTrailer(group, {name, subtitle, accent, menu})` in a local Y-up group, with numeric sRGB accent and menu entries containing name and price in cents. Changing the menu and paint requires data only. Counter display food is illustrative. Gameplay uses the kiosk's actual catalogue. Axles sit along Z, the 6.6 × 2.55 m shell runs along X, the deck is Y = 0 and the hatch faces +Z. Allow 6.7 m across for marker lights. Put staff at (0, 0.40, 0.60) facing +Z and the customer at (0, 0, 2.04). The service ledge ends at Z = 1.38 and the overhead sign at 2.181. The site owns people, interaction, collision and lifetime. Retain shared materials when unloading generated geometries.

The installed Three.js rounded box offers a closed solid. The [maintained extension](https://threejs.org/docs/#RoundedBoxGeometry) would require additional cuts, inset walls and seam UVs. The game's vehicle kit supplies road cars, and the [Kenney Car Kit](https://www.kenney.nl/assets/car-kit) lists a CC0 transport set without a documented matching walk-up kitchen. No prebuilt mesh with this open service area and placement contract was identified. The indexed shell and game batches use the existing Three.js renderer, lighting environment, canvas helpers and price formatter. There are no new runtime downloads, external artwork, dependencies or scene lights.

## Checks

Run `node lab/plazaTrailer.mjs` to check two differently branded and rotated stands. The test records canvas lettering and uses Three.js raycasts on the actual baked geometry to check staff space, counter depth, rear wall and open hatch. It runs without a browser. One stand accounts for 13,554 triangles, nine visible mesh submissions before shadow passes and 924,160 generated texture pixels, about 3.53 MiB RGBA before mipmaps. The 512² alloy tile is shared. The module is about 6.5 kB gzipped on its own.

For visual comparison use a front camera at (0, 1.65, 7.6) looking at (0, 1.53, 0) and a corner camera at (4.8, 1.62, 5.4) looking at (0, 1.7, 0). Check that the server remains visible, the menu faces outward, the staff's head clears the opening and highlights wrap continuously around the shell. The geometry regression does not verify rendered lighting or frame rate.
