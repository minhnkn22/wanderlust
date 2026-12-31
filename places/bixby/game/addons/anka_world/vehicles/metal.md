# Local sheet folds

Set `sheet_metal` on a [wreck](wreck.gd) before loading damage or attaching the car. It defaults to false. The same setting should be used when loading that car again. The save format stays the same.

```gdscript
var dent := Car.Wreck.new(folder)
dent.sheet_metal = true
car.wear(dent)
dent.press(Vector3(.52, .57, -2.4), Vector3.BACK, 210000., {"wide": .42})
```

## What bends

The five loaded faces still determine contact intrusion, the cabin, hub displacement and the coordinates returned by `at()`. The nose, tail, both sides and roof are evaluated in that order. A flank hit can reuse the sum through the two ends, retaining the bonnet and compound corner folds. A batch starts again at the earliest face that changed. A restored state, repair or change to the corner or front model invalidates earlier sums. Sharing a wreck between several views now also reuses the 3D texture until the metal changes.

[Paint](../dressing/paint.gdshader) and [trim](../dressing/trim.gdshader) follow that same field and add a short [zigzag](../dressing/bent.gdshaderinc) where it compresses. With rest wavelength L and fractional shortening e, each sloping segment keeps its length when its amplitude is L / 4 × √(e × (2 − e)). The main body fold has already taken some of that length. The visual remainder has a 55 mm cap. The pattern follows original body coordinates as the car moves. The same ridge positions govern reflected highlights, chipped paint and small gaps near heavily buckled edges. The layered glass option separately makes panes follow the coarse frame without the zigzag.

The large bonnet fold uses the existing fitted `LIFT` and `LID` from the photographs of [NHTSA test 11288](../../../SOURCES.md#crashes). The [crash table](README.md#wrecks) covers the underlying grid. The secondary wavelengths of 32, 27 and 37 cm, their angles, conversion of side and roof intrusion to local shortening, lift fractions, coating response and 32–62 cm intrusion range for opening splits are estimates. No new camera match or material calibration was available. The split removes painted pixels. It does not sever triangles, change the collision hull or release a rigid body. The separate panel mounts handle whole part release. Sharp folds on sparse triangles can expose lining and a severe crush can intersect interior trim.

## Cost and checks

`godot --headless --fixed-fps 60 --path . --script tests/anka_metal10.gd` compares the final field byte for byte at each update, saved damage and hub motion with and without the option. It also exercises two-at-a-time loading, reload, repair, a corner model change and reusing materials and textures. A fault that reused a stale prefix failed on the second impact. The previous revision failed on the absent option.

Append `-- timing` to alternate the two settings. Godot 4.7.2 on the shared AMD EPYC cloud machine gave these ranges of four warmed averages. Each covers 80 presses, repeating a ten-hit sequence of nose, tail, flank and roof loads with one repair per sequence. The times include the damage checks and exclude drawing and vehicle dynamics.

| Body | Regular rebuild | Reuse cumulative grids | Extra grid storage per cached face |
| --- | ---: | ---: | ---: |
| Model Y | 3.06–3.88 ms | 1.83–2.43 ms | 52,416 bytes |
| Defender 110 | 5.32–5.57 ms | 2.66–3.45 ms | 84,672 bytes |

At most four extra grids persist per damaged car. A first hit or another hit to the front recomputes every loaded face. With `-- timing front`, isolated frontal hits during concurrent software rendering ranged from 5.41–7.21 to 5.74–8.57 ms on the first body and 5.07–8.89 to 6.56–8.13 ms on the second. The ranges overlap and show no clear saving. Compatibility closeups covered the roof, flank and offset nose of both bodies. Forward+ fell back to OpenGL on this host. GPU frame cost remains unmeasured.
