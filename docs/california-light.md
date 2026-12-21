# California Light

The L key now visits morning mist, 08:00, noon, golden hour, sunset, blue hour and night in sequence, advancing from the current game time. Shift+L retains the cabin lean. All use the ordinary game clock and the existing save field.

The native adapter shares the photographed dome, solar heading, terrain horizon and exposure shoulder between sky and reflected water. It shears higher clouds very slowly, while holding the sun and moon anchors. The overcast panorama adds a second thin moving veil. The morning marine layer follows the rising sun and dissipates with elevation. Rain replaces it. Terrain shadow also attenuates the solar path across open water and the sand. Cooler surf at twilight keeps the wash distinct from the warm reflection. The camera retains ACES and the previous filtered shadows.

These are artistic approximations, not a measured weather forecast or date-specific solar ephemeris. Clouds are layered panoramas rather than simulated volumes. The world axes assume the existing east–west sun path. All imagery comes from the credited skies in DATA.md. No new assets or dependencies.

For the [15 paired views](../records/runs/engines/california-light) substitute views.json in a disposable generated project, then use the standard capture command. For the fixed-step time lapse use the editor with godot/tests/california_light.gd and user arguments `--capture-trial <empty-directory> <absolute-path-to-study-views.json>`. Encode the 540 JPG frames at 30 fps. Solar time advances faster than surf and brush. This film cannot measure real-time performance.
