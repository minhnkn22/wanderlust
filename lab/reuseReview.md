# Reuse review for enterable buildings

## What shipped

The cafés reuse Three.js, the street and building data, the existing pastry scan, surface textures, staff and guest animation, regulars, menu, payment, receipt, table service and Auto walking. The new [layout](../src/builder/coffeehouses.js) uses the existing [metre transforms](../src/boarding.js) for arbitrary street angles. The earlier [room frame](../src/builder/roomFrame.js) still serves rooms facing a quarter turn.

The custom pieces are the opening in the façade, room and furniture geometry, the material effects and the Web Audio café layer. Each venue reads the same floor plan. One decorative model would still need a navigable door, matching chair heights, collision geometry and a service aisle. Using the existing room kit keeps these aligned, supports offline use and adds no external engine dependency. This choice is specific to this layout. We have not profiled an alternative full imported café.

## Next comparison

Furnish a salon and a café at different street angles with licensed catalog objects. Check scale, orientation, local bounds and memory against the existing game. Keep each doorway, seat, obstacle and staff waypoint in the same local metre frame.

## Furniture worth testing

[Poly Haven](https://docs.polyhaven.com/en/faq#can-i-use-these-assets-commercially) releases its assets under CC0. These free candidates have published glTF manifests. Sizes include the 1K glTF and all its listed dependencies. Polygon counts are the publisher’s estimates. Neither has been imported or profiled here.

| Asset and author | Source cost | First fit check |
| --- | --- | --- |
| [Vintage barber chair](https://api.polyhaven.com/info/BarberShopChair_01) by Fernando Quinn | [879,179 bytes](https://api.polyhaven.com/files/BarberShopChair_01), 4,280 polygons | The listed 1.328 m dimension could exceed the 1.23 m collider in `retail.js`. Measure the footrest, cushion and approach before fitting two chairs. |
| [Outdoor table and two chairs](https://api.polyhaven.com/info/outdoor_table_chair_set_01) by James Ray Cock | [1,242,380 bytes](https://api.polyhaven.com/files/outdoor_table_chair_set_01), 9,828 polygons | Check separability and seat height. Fit staff passage and tray clearance to the seat positions. |

Pin source hashes in the [existing art register](../art/malibu-one.json). Extend the converter and `coastProps.js` for close instances. Preserve procedural furniture at distance. [Kenney Furniture Kit](https://www.kenney.nl/assets/furniture-kit) offers 140 free CC0 objects for testing layouts.

## People and movement

* Keep `walker.js`, CMU motion, `tableService.js` and crowd detail levels. Prototype one staff body from [MakeHuman core art](https://static.makehumancommunity.org/about/license.html) (CC0, software and community additions have separate terms). Test skinning, uniform fit, seat contact and tray reach. [Adobe permits game use](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html). Keep the current Mixamo mesh out of source archives per [project policy](../DATA.md).
* Keep analytic room contacts and aisle routes on one floor. If irregular layouts defeat those routes, test [three-pathfinding](https://github.com/donmccurdy/three-pathfinding) ([MIT](https://github.com/donmccurdy/three-pathfinding/blob/master/LICENSE)) on a clearance-adjusted walkable mesh. Moving patrons still need local avoidance.
* Compare stairs against [Rapier’s character controller](https://rapier.rs/docs/user_guides/javascript/character_controller/) in the existing contact lab first. [Apache 2.0](https://github.com/dimforge/rapier.js/blob/master/LICENSE), no licence fee. The installed 0.21.0 compatibility module alone measures 1,655,409 bytes gzipped with embedded WASM. Retain applicable notices if shipping either library.

Verify entry, occupied-seat detours, service return, exit and unload/re-entry in both layouts. Compare fixed views, bytes and draw counts against the [coffee room baseline](coffeeRoom.md).
