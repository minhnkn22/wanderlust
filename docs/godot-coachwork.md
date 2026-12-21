# Panoramic glass and painted vehicle surfaces

In the previous export, side windows and roof received a single 0.5 opacity
and the body lost its clear coat. The new adapter retains the coat and pane
roles independently of slot order. Existing Juniper caches use the material
signature and moving door material to distinguish the roof from the batched
rear sides. The cabin glass remains separate. Other car shapes require their
own glass boundaries. The fitted borders in solar.gdshader follow the local
metre frame in src/greenhouse.js. These are not measured transmission values.

The two materials share filtered flakes, water bead detail and a world-space
reflection lookup adapted from src/reflections.js. The clear coat uses native
lighting. As in src/glazing.js the [CC0 Illovo Beach Balcony](https://polyhaven.com/a/illovo_beach_balcony)
panorama already used for windows supplies a subdued horizon in daylight.
It is a proxy photographed elsewhere, independent of local car position.
See the [asset register](../godot/regions/malibu.json). No new maps, models
or viewport passes. The probe trial (v3) picked up the immediate street but
increased frame cost and reported seven texture RIDs at exit. It was removed.
Local moving reflections, side-window distortion and water flow are open.

A scratch vehicle-only Chromium extraction produced the same 12,253,244-byte
GLB byte for byte. The updated metadata changes only optical roles. Both
the legacy and new fixtures found one moving pane, two side groups, one
panoramic shell and four painted groups. Run node godot/check.mjs with a
generated project. For matched images run godot/tests/coachwork_views.gd
against that project, passing -- --capture-trial and an empty folder.

[Metal trials](../records/runs/engines/coachwork/metal.log) use 30 presented
intervals after 15 warm frames per pose. Compare before and matched on the
same M2. Counts are steady frame draws. Median increases ranged from 0.10
to 1.30 ms. The intermediate v4 had a 2.12 s stall. The final short 55 fps
capped drive had one 105 ms interval. No sustained performance claim.
