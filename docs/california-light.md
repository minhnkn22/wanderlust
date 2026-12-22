# California Light

The L key now visits morning mist, 08:00, noon, golden hour, sunset, blue hour and night in sequence, advancing from the current game time. Shift+L retains the cabin lean. All use the ordinary game clock and the existing save field.

The native adapter shares the photographed dome, solar heading, terrain horizon and exposure shoulder between sky and reflected water. It shears higher clouds very slowly, while holding the sun and moon anchors. The overcast panorama adds a second thin moving veil. The morning marine layer follows the rising sun and dissipates with elevation. Rain replaces it. Terrain shadow also attenuates the solar path across open water and the sand. Reduced twilight surf brightness keeps the wash distinct from the warm reflection. The camera retains ACES and the previous filtered shadows.

These are artistic approximations, not a measured weather forecast or date-specific solar ephemeris. Clouds are layered panoramas rather than simulated volumes. The world axes assume the existing east–west sun path. All imagery comes from the credited skies in DATA.md. No new assets or dependencies.

For the [15 paired views](../records/runs/engines/california-light) substitute views.json in a disposable generated project, then use the standard capture command. For the fixed-step time lapse use the editor with godot/tests/california_light.gd and user arguments `--capture-trial <empty-directory> <absolute-path-to-study-views.json>`. Encode the 540 JPG frames at 30 fps. Solar time advances faster than surf and brush. This film cannot measure real-time performance.

## Verification

The 30 native runner entries passed on Godot 4.7.2. Both quality modes check the morning haze, its retreat and the absence of an extra layer in overcast conditions. Tests also cover the seven L presets and Shift+L. The Editor shoreline test exercised two sites across 120 frames each. The Pacific pack was regenerated for the native export from the unchanged Living Coast scene data. All other files in the previous generated data folder matched the new ones byte for byte. The previous scratch cache had expired.

Run `python3 godot/tests/california_light.py <previous-png-folder> <current-png-folder>` on the original 1280 × 720 images. The fixed sky patch above Carbon Beach had 44,315 pixels at luma 245 or higher at golden hour before the change and 4,983 afterward. At sunset that count went from 17,973 to 174. These numbers measure highlight compression, not perceived realism. Full-frame mean absolute RGB changes were 0.15 at night and 0.13 in heavy rain. The WebP records are for visual review, not numeric reproduction. One editor study run reported twelve ObjectDB instances left at shutdown.

The signed archive is 244,654,124 bytes. Its 15 standard views retained the same camera data, draw and primitive counts as Living Coast. The low sun test measured local contrasts of 103.7 and 60.5. The 76.13 s Moonbucks to pier replay in rain completed 72 wiper cycles with 21.50 ms p95, 381.69 ms maximum and six gaps over 100 ms. The machine experienced substantial concurrent load during testing. No causal attribution or sustained frame-rate claim. The time-lapse script needed an explicit float type before capture. No runtime changes followed review.

The reviewed runtime sets sun access during world synchronization before drawing, including the first frame. Standalone shader experiments without world synchronization must supply that uniform. The marine palette and eastward morning assumption belong to this Pacific sky model. Revisit them before applying it to another region. Cloud motion refreshes the light probe at roughly 0.2 s intervals during the day even in economy mode.

The 240-frame M2 daytime cockpit trials measured 19.26 ms median (20 sky updates) in standard mode and 17.18 ms (19 updates) in economy. The night camera recorded zero sky refreshes in both passes. The standard night maximum reached 137.50 ms. These are total wall intervals and do not isolate cubemap cost.
