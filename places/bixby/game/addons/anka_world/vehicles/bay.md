# Exposed compartments and underside

After `car.wear(wreck)` and before the panel split in `shell.take()`, call `preload("res://addons/anka_world/vehicles/bay.gd").new().setup(car)` once. Omit this call for ordinary traffic. The stock paint mesh holds a single cached indexed surface. Each car gets its own material in the body finish table, so the normal `Wreck.changed` path handles impact, repair and subsequent wear. A loose panel can leave without taking the equipment with it.

## Fit and sources

The paint counts in [panel_ranges.gd](panel_ranges.gd) identify the three stock body files. Unknown counts draw nothing. Recheck a replaced pack even if its count matches. The two axle centres use half the distance between the front and rear wheel pivots in each pack's `sheet.json`. The stock packs are centred between axles. Their README and CREDITS files give the source and scale.

| Pack | Wheelbase in sheet (m) | Sample near nose, Z (m) | Highest body vertex in sample, Y (m) | Estimated radiator top Y (m) |
| --- | ---: | ---: | ---: | ---: |
| [Model Y](../../../assets/cars/model_y/) | 2.890 | −2.05 | 0.88 | 0.705 |
| [Defender 110](../../../assets/cars/defender_110/) | 2.803 | −1.75 | 1.26 | 1.035 |
| [S90](../../../assets/cars/volvo_s90/) | 2.941 | −2.05 | 0.90 | 0.745 |

Heights are rounded measurements of `body_*` POSITION vertices in each `body.glb.bin` within 85 mm of the sample and 520 mm of centre. Samples spaced 150 mm apart along Z guided radiator, bulkhead and tray clearance. These are exterior measurements. All internal layouts, colours, metallic fractions and the clearances in `FIT` are visual estimates. The port-equipped pack gets a storage tub and battery shield. The other two share a generic engine and exhaust. The hybrid's electric equipment is missing. The components remain stand-ins pending measured internal layouts and a matched photographic comparison.

Godot's SurfaceTool builds the combined mesh once. A private finish samples the same crush grid and interpolation as the skin. The lift limit tapers from 160 mm at rail height to an estimated 55 mm high in the bay to keep the cover from following the bonnet fold. Downward movement stops at an estimated 35 mm. Normals stay in the original local frame. Large hits can stretch components through one another and the stock body. The visual gear adds no separate inertia, contacts, detachable parts, coolant or powertrain simulation.

## Checks

Run `godot --headless --path . --script tests/anka_bay11.gd -- timing`. The stock baseline fails with `Missing stock bay`. Synthetic offset blows test equal physical displacement with and without the bay, timed deformation, mesh sharing, independent repair and wearing an existing wreck. Fixed compatibility-renderer views covered intact cars, removed front covers, an offset hit and the underside. The bonnet and bumper were explicitly hidden for these inspection views.

Godot 4.7.2 headless in the shared Linux workspace, 31 alternating batches of ten warmed change notifications per arm, excluding two warmups. Median microseconds for the whole notification path without and with the finish were 192.2 / 198.6, 122.5 / 129.5 and 164.5 / 168.3 in table order. Small differences include scheduling noise. First builds took 3.3–7.9 ms, a second instance on an already damaged car took 102–231 µs. One opaque surface adds 2,668 triangles on the electric car and 3,336 on each combustion car, plus any shadow passes. GPU frame time on target hardware remains unmeasured.
