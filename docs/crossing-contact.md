# Crossing post contact

The pier reverse replay passed through a shaft in both previous builds.
The object is the support for the crossing sign in roadFurniture.js.
Its old position, base radius and top are now in
[src/data/pierCrossing.json](../src/data/pierCrossing.json). The browser
renderer and native route compiler read the same placement. This is
existing art in road metres, not a newly surveyed position. The two
mirrored supports are the only new obstacles. No change to map extent.

The native controller tests vertical shafts before the apron or deck can
grant a free path. A walker uses the existing radius. A car uses its
oriented traffic rectangle and stops on contact instead of treating a
pole like a continuous roadside rail. Old overlapping poses may travel
out of penetration. Existing save fields and route IDs are unchanged.
Old route files still load, but regenerate route.json before testing.

The [headless replay](../records/runs/engines/crossing-contact/headless.log)
uses the preset-local shaft centre measured from the r61 mesh in the
[parking study](godot-parking-motion.md). It exercises the original reverse
turn, drive-away, a running approach to the opposite support, a moved
fixture and escape from an overlapping pose. The full-lock reverse replay
now expects to stop. This is discrete collision detection with a constant
radius, not a tapered or swept mesh. Decorative street furniture outside
this crossing is unchanged. Recheck in motion and on Metal after the
M3 visual handoff.
