// District metres, +Y up. Decorative transforms use the same anchors as routing.
export const streets = [
  {
    key: 'dew',
    id: 'sm',
    venue: 'sm/dewey',
    kind: 'garden',
    beds: [
      [-4.4, -7.8],
      [3.6, -7.8],
    ],
    blooms: [0xc63057, 0xeb5684, 0xfff5d6],
  },
  {
    key: 'coffee',
    id: 'sm',
    venue: 'sm/bubueys',
    kind: 'terrace',
    colors: [0xffdeb0, 0xfff3cf],
  },
  {
    key: 'front',
    id: 'sf',
    venue: 'sf/golden-gate',
    kind: 'inn',
    colors: [0xffd188],
    letter: 'HOTEL',
  },
  {
    key: 'gate',
    id: 'sf',
    point: [2081.7, -686.4],
    approach: [28, 0.52, 1.57],
    kind: 'gate',
    name: 'Chinatown · Dragon Gate',
    letter: '天下為公',
    colors: [0xe63920, 0xb91e14],
  },
  {
    key: 'italia',
    id: 'sf',
    point: [944, -460.2],
    approach: [22, -20.5, 2.26],
    kind: 'flags',
    name: 'North Beach · Columbus Avenue',
    colors: [0x118456, 0xfff8dc, 0xc62c2b],
    angle: 0.69,
  },
  {
    key: 'switch',
    id: 'sf',
    point: [630, 184.5],
    approach: [1.8, -16, 3.142],
    kind: 'bends',
    name: 'Lombard Street · Crooked block',
    street: 'Lombard Street',
    blooms: [0x8a8bea, 0xfba8c5, 0xef739c, 0x9eb3f6, 0xfff4dd],
  },
]
export function frontage(site, venues) {
  if (!site.venue) return site.point
  const point = venues.find((q) => q.uid === site.venue)?.front
  if (!point) throw Error('Missing frontage ' + site.venue)
  return point
}
// A shared scenic start is upstream of the destination. Store its offset
// in district metres so moving a sight also moves its approach.
export function streetStart(pin, pack = streets) {
  const view = pack.find((q) => q.key === pin.sight)?.approach
  if (!view) return
  return { x: pin.x + view[0], z: pin.z + view[1], angle: view[2] }
}
export function streetPins(pack = streets) {
  return pack
    .filter((q) => q.name)
    .map(({ id, point: [x, z], name, key }) => ({ id, x, z, name, sight: key }))
}
// Select the mapped block by its endpoint, independent of label order or direction.
export function gardenSpine({ point: [x, z], street }, labels) {
  for (const [name, p] of labels) {
    if (name !== street || p.length < 12) continue
    const path = Array.from({ length: p.length / 2 }, (_, i) => [
      p[2 * i] - x,
      p[2 * i + 1] - z,
    ])
    if (Math.hypot(...path.at(-1)) < 1) path.reverse()
    if (Math.hypot(...path[0]) < 1) return path
  }
  return []
}
// Photo keys refer to credited regional views. Venue and sight IDs resolve to
// live navigation targets instead of a second list of coordinates.
export const goldenBook = {
  version: 1,
  title: 'The Golden Journey',
  subtitle: 'Santa Monica to San Francisco',
  sections: ['Santa Monica', 'The coast', 'San Francisco'],
  pages: [
    [
      'home',
      0,
      'venue',
      'sm/dewey',
      'sm',
      'Wake up on Dewey Street. Step through the front garden and find your car by the kerb.',
    ],
    [
      'patio',
      0,
      'venue',
      'sm/bubueys',
      'third',
      'Park off Berkeley Street for a Chagaccino on the patio. Choose the breakfast drive to continue to the pier after paying.',
      'pier',
    ],
    [
      'pier',
      0,
      'name',
      'Santa Monica Pier',
      'smp',
      'Walk out over the water for the wheel and the sound of the surf. Return to your car and pick a stop on Highway 1.',
    ],
    [
      'cross',
      1,
      'name',
      'Malibu · Cross Creek',
      'lagoon',
      'Take a seat at the creek. Look for the gap where the lagoon meets the Pacific.',
    ],
    [
      'rookery',
      1,
      'name',
      'Piedras Blancas · Elephant Seals',
      'seals',
      'Find Nora at the lookout. Bring the camera to the rail for a frame of the colony.',
    ],
    [
      'ragged',
      1,
      'name',
      'Ragged Point',
      'ragged',
      'Walk past the lodges to the rail. Watch the south coast disappear into the mist.',
    ],
    [
      'julia',
      1,
      'name',
      'Julia Pfeiffer Burns · Vista Point',
      'julia',
      'Pull off beneath the trees. Frame the Pacific between the branches.',
    ],
    [
      'arch',
      1,
      'name',
      'Bixby Creek Bridge · Viewpoint',
      'bixby',
      'Step out at the viewpoint and look back at the arch. Try the same shot in evening light.',
    ],
    [
      'reserve',
      1,
      'name',
      'Point Lobos · Highway 1',
      'lobos',
      'Ask Lee about the headland before you turn toward Monterey Bay.',
    ],
    [
      'hotel',
      2,
      'venue',
      'sf/golden-gate',
      'hotel',
      'Check in at 775 Bush Street. Stay overnight and start the city walk in the morning.',
    ],
    [
      'grant',
      2,
      'sight',
      'gate',
      'dragon',
      'Follow Grant Avenue north from Bush Street under the green tiled gate into Chinatown.',
    ],
    [
      'columbus',
      2,
      'sight',
      'italia',
      'italy',
      'Look up for the Italian tricolour over Columbus Avenue in North Beach.',
    ],
    [
      'gardens',
      2,
      'sight',
      'switch',
      'lombard',
      'Pause at the Leavenworth end and look west through eight bends and banks of flowers.',
    ],
    [
      'bay',
      2,
      'name',
      'Pier 39',
      'pier39',
      'Leave the car and follow the planks toward the bay. Try the carousel or a bite by the water.',
    ],
    [
      'fleet',
      2,
      'name',
      'Fisherman’s Wharf',
      'fleet',
      'Follow the waterfront past the fishing boats. Take a photo for your album before heading west.',
    ],
    [
      'finish',
      2,
      'name',
      'Golden Gate Bridge · Fort Point',
      'bridge',
      'End the drive below the bridge. Wait for the towers to catch the last sunlight, or turn south and keep going.',
    ],
  ],
}
