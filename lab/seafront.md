# Promenade shopfronts

One shared package supplies the street side of Pismo and Santa Cruz. The six names, placements, products, hours, architecture, clerks and interiors are fictional. The promenade's location and orientation come from the waterfront planner. The row does not claim measured building footprints, photo-matched interiors or real vendors' menus.

## Reuse and limits

The renderer uses the existing Three.js WebGL path. The full waterfront furnishing batch in `rooms.js` needs a larger 15.5 m opening and a different counter axis. The smaller insert reuses its coastal prints, fern and contact shadows individually. Other sources are the existing `Batch`, oak and jersey swatches from `textiles.js`, `RoundedBoxGeometry` from Three, the playable longboard from `shoreGear.js`, and the restaurant seats from `coffeeTables.js`. Their existing asset notices apply. Custom work comprises the cutaways, fronts, balconies, millwork, awnings, room furnishings, graphics and palette. No new third-party media, atlas downloads, APIs or package requirements. Bed linens, paint, timber and lamps share per-room geometry batches. Amber upper windows switch on after 17:33. The balconies are scenery. Public entry and the usable suite are on the ground floor.

`src/builder/seafront.json` v1 contains rooms in metres, meal and souvenir prices in cents and the placements by waterfront ID. Add a row under a site ID, with a stable individual ID and one of the three existing kinds. Local X follows the storefront. The threshold is at local Z zero, the back room extends along negative Z and positive Z faces the water. The site supplies world height. `src/builder/seafront.js` derives world transforms, the common wall and furniture footprints, guest standing points, pillow, clerk and table seats. The renderer adds floor boards 30 mm above the paving. Arrival, purchasing, sleep and people use the same venue objects via the waterfront adapter.

`townChart.js` computes the curved wharf outline, amusement paths, door and ride approaches, beach fills, ramp endpoints and projected tracks once from these layouts. The main and secondary dotted routes use the same path samples as movement. The short connector segments are drawn only after clearance checks. At low map scales, labels drop out before their geometry. Screen-space annotation stays upright under phone rotation.

## Checks

`node lab/seafront.test.mjs` checks both shop rows and a moved, rotated and reordered fixture. It samples all desk and return paths, bed access, inventory, counter blocking, kitchen seats, galley contact and 104 phone projections. `node lab/plazaGardenMap.mjs` checks pier and garden labels and signed wharf offsets. `node lab/townChart.mjs` checks the existing highway and street layers.

The CPU geometry check counted visible meshes before camera culling and shadow passes. A single active room row is shown with every window lit. The economy room cutoff is 54 m and standard is 82 m. Facades range out at 215 m or 330 m.

| Venue | Near meshes | Near triangles | Distant daytime meshes | Distant triangles |
| --- | ---: | ---: | ---: | ---: |
| Pelican House | 19 | 13,388 | 4 | 7,906 |
| Clam & Cove | 22 | 20,720 | 4 | 4,486 |
| Twin Fin | 25 | 18,948 | 4 | 2,566 |
| West Swell | 26 | 20,904 | 4 | 4,486 |
| Tide & Tackle | 21 | 18,764 | 4 | 2,566 |
| Seabird Hotel | 19 | 11,432 | 4 | 5,986 |

The initial seafront modules and venue data together measure 28,410 source bytes, or 9,629 bytes gzip level 9. Each active venue creates two canvas signs, 1024 × 160 and 768 × 320. The mounted rooms reuse the scanned textures and matching board models.

### Matched views

From the project root, run `node lab/benchmarks/capture.mjs pismoShops cruzShops clamRoom seabirdRoom`. The promenade views use the same camera poses for the before and after. See the individual `lab/benchmarks/current/*.json` files for measured full-scene draws and triangles.
