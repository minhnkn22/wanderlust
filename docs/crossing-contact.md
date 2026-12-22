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

## Assisted entry

The former approach cut across the support. The first integrated matrix
stopped short on 20 of 80 approaches. The route now provides optional
approach geometry for one direction. Enter the bay 36 m out, align 14 m
out and return from a 42 cm seaward offset over the final 8 m. These are
fitted manoeuvre parameters. The original stop and other direction stay
unchanged. In the isolated approach from 80 m at 15 m/s, both 30 and
60 Hz trials kept at least 41 cm of body clearance. The gameplay trip
then boarded, bought coffee, visited both benches and returned. Normal
reverse-camera inputs backed 2.57 m in both dry and wet conditions in
the headless probe. These are controller results, not rendered evidence.

An in-memory Vite production bundle included the shared crossing data
without replacing the browser release. The prior retained native fixture
can run the new tests after regenerating data/route.json.

Final native regression on 2db657b passed all 45 entries including 80 assisted approaches, manual and automatic resume, vehicle handling and on-foot checks.

## Review follow-up

The first overlap rule depended on exact equality along a flank. On the
old straight reverse pose (2.5 m back from the preset), one second of
throttle at 30 Hz left 100 mm penetration unchanged. For a car already
overlapping, allow up to 0.3 mm per update of numeric drift only while
the centre moves farther from the shaft. Entry from a clear pose still
has zero allowance. The same pose cleared with normal forward throttle
at 30 and 60 Hz. The contact and gameplay tests passed on this correction.
The earlier full 45-entry suite ran before the tolerance adjustment.
