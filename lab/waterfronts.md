# Walking from Cypress Street to the Pacific

Start from Travel → Explore the coast → Pismo Beach Pier or open
`?waterfront=pismo&hour=18.38`. Add `&approach=1` to start beside the
intersection. The street entrance is also reachable through the Pomeroy
Avenue turn off Dolliver Street. Walk down the final block and turn left
toward the illuminated letters. The same car remains parked on Pomeroy
when using the fast travel start.

Press G for a walk to the tip. Press it again to take over. When on
the boards, G plots a walk back to the driver's door and resumes the drive.
Both serving windows are on the first diamond. Press E at the counter,
order and pay, then take your drink or meal to a free seat. Use E to sit or
stand, 3 for a meal and 4 for coffee. Approach a local and press E to talk.
Use J to cast from a side rail beyond the surf and J again at the bite.
Catch and release counts appear in the existing outings journal.

## Reuse and evidence

- [Measurements and sources](pismoResearch.md) describe which lengths come
  from mapped features. The city photos are references. The 360.7 m
  timber run and separate plaza approach follow different bearings.
- A versioned place record owns the two frames, plaza, walks, fishing
  stations, residents, shifts and menu references. Add records in
  `src/builder/waterfronts.json` for the same form of pier with a straight
  street approach and an angled wharf. The adapter resolves the existing
  street and curb lane. The portable builder does all transformations,
  seating, obstacle checks and waypoint selection without Three.js.
- [Pier and lamp](publicWharf.md), [letters and shade](plazaLetters.md),
  [gardens](plazaGarden.md), [picnic tables](plazaPicnic.md),
  [trailer](plazaTrailer.md) and [sound](wharfSound.md) include their
  reference, cost and reuse decisions. The Malibu pier, household material
  library, crowd rigs, café receipts and schedules, existing shader library,
  route planner and map were already usable offline. Building a second
  dining or animation engine would duplicate state. No paid assets,
  external tile streaming, new dependencies or third party meshes.
- The diamond envelope, grade and landing are simplified. Individual
  overhanging fishing bays, the full parking lot, restrooms and playground
  remain unmodeled. The sand under this deck is scenery. The waterline
  view in the gallery is a study camera. The food businesses, actors,
  picnic furniture, promenade shape and lamp placements are interpretations.
  Fast travel starts on foot. The day clock continues while strolling.
- Run `npm run lab:waterfront` for Pismo and a translated, rotated,
  regraded fixture. `npm run lab:wharfTrip` exercises movement and commerce
  in Chromium using accelerated game frames. `npm run lab:motelEntry`
  separately checks the floor, manual approach and assisted desk arrival
  at all lodges plus a full Poppy Fields stay. Screenshots and draw counts
  come from the real renderer via [the comparisons guide](benchmarks/README.md).
  The automated game logic runs do not measure hardware frame rates.
