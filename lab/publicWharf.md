# A public fishing pier

## Evidence

The [Pismo sunset photograph](../src/assets/journey/pismo.webp) by iPismo shows the broad fishing platform, horizontal rails, rows of piles and pole-mounted banners. See its [source record](../src/builder/pacificPhotos.json). [Pier Fishing in California](https://www.pierfishing.com/pismo-beach-pier/) describes cantilevered decks, wood planking, a 32 ft width and 42 in railing. Its [beach view](https://www.pierfishing.com/wp-content/uploads/2017/03/IMG_1535-768x512.jpg) shows single-arm lamps and occasional outward-raked piles. The [long view](https://www.pierfishing.com/wp-content/uploads/2017/03/Pismo_2008_Pier2-770x480.jpg) illustrates the rhythm of supports seen from the bluffs.

These references span different years and the article gives conflicting total lengths. The site supplies the playable length and platform dimensions independently. The four extensions approximate the outline with straight edges. The railing top is 1.07 m above the boards. Individual planks, bent spacing, bench construction, hues, wave banners and light positions are inferred. No new photographs enter the game.

## Reuse and cost

Call `publicWharf(group, spec, low)` on a transformed local group with its origin at the center of the landward threshold. Metres run up on Y and toward the ocean on +Z. Set `length`, `width`, an optional `seed` and three optional lists.

* Each `diamonds` entry has center station `z`, total `length` and full tip-to-tip `width`. The width rises linearly from base width to the peak and falls back. [wharfWidth](../src/builder/wharf.js) returns the widest overlapping section, or zero off either end. The deck, fishing rails and lamp placement use that profile. Rail centers sit 0.103 m inboard with a 0.219 m wide cap. Keep the entrance open and allow clearance for the player radius at angled edges.
* Each `benches` entry supplies `x`, `z` and a local yaw `angle` in radians. Zero faces −Z and a positive quarter turn faces −X. The 2 × 0.54 m footprint has a sitting surface at Y 0.47 m. Gameplay owns seat use and obstructions.
* Optional `fishing` rows specify `{z, side}` on a straight rail above open water. Side is −1 or +1 along local X. The cap-mounted socket and chest stay within 0.32 m of the edge. The sleeve, bent rod, cork grip, reel and line are original static detail. The full model adds brass fittings, wound line and latches. The actual fishing action belongs to gameplay.

Ring housings alternate on existing posts. The low-cost orange foam, reflective tape and hand line use the same opaque batch as the rail. The [available CC0 ring](../art/malibu-one.json) remains in Malibu. The new model uses original geometry with a lower triangle count for the repeated installations. Positions, equipment and details are inferred.

[Malibu's pier kit](../src/pierKit.js) supplies timber weathering and structural bents. The [registered CC0 timber](../art/malibu-one.json) by Rob Tuytel supplies the deck grain. New geometry and shader details are original. Seams, scuff marks, fasteners and amber light falloff use deck coordinates. Three mesh submissions cover the frame, planks and lamp lenses before shadow passes. No new textures or individual light objects are required.

Run `node lab/publicWharf.mjs` on Node 24. The [360.7 m Pismo layout](../src/builder/waterfronts.json) with four platforms, twelve benches, six ring stations and three fishing kits produced 44,806 triangles or 16,982 in economy. See the [site research](pismoResearch.md) for the survey provenance. The 52 m fixture with intersecting platforms and one angled bench produced 7,816 or 3,332. The test checks reordered data, deck boundaries, center aisle, side and end rails, seat height, orientation and material injection. It stubs texture loading and daylight. It does not measure GPU cost or gameplay collision. Check a view from the beach, an eye-level walk through the first extension and a turn inland at dusk in the integrated scene.

## Promenade lamps

[The tourism office's dusk photograph](https://experiencepismobeach.com/wp-content/smush-webp/2026/12/pismo-beach-letters-pier-plaza-dusk-hero-768x280.jpg.webp) informed the shepherd's crook, bell-shaped shade, dark finish and suspended banner. The stepped bronze plinth and sunset over waves are original. The wharf uses a smaller copy of the same fabric design. Lamp spacing, colours, orientation and dimensions are inferred. The photograph remains external.

Call `plazaLamps(group, positions, low)` with each post's local ground point `{x,y,z}` in metres and `angle` in radians. The plinth fits a 0.21 m collision radius. The arm extends 1.04 m along local +X before yaw rotation. The banner clears the deck by 2.37 m. Emissive glass and the flat pool approximation follow the existing night uniform. No new textures or scene lights are needed. Pass a fourth argument `heightAt(x, z)` on a graded path to align the pool with the paving. Two batches contain all posts and their light pools. Each adds 854 triangles in full detail or 408 in economy. The Node test verifies the graded pools and casts upward rays below two differently oriented lamp heads.
