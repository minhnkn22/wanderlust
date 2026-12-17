// Ground truth and scenery cues have different spatial precision. Keep this
// list independent of the carriageway chapter art and of journey progression.
import { readFileSync } from 'node:fs'
import archive from '../src/builder/pacificPhotos.json' with { type: 'json' }
import { registeredRoute } from './registeredRoute.mjs'
export { projectRoute } from './registeredRoute.mjs'
import book from '../src/data/roadbook.json' with { type: 'json' }
import atlas from '../src/data/coastal.json' with { type: 'json' }
import passage from '../src/builder/passage.json' with { type: 'json' }
import { ridge } from '../src/highland.js'

const added = {
  devils: [
    '3/32/Cliffs_at_devils_slide_california',
    'Lawrence Lansing',
    'CC BY 3.0',
    '51983330c165eaf21731ebd254bd5d4908b5074793c8324de59da276f8362c00',
  ],
  tunnel: [
    '5/52/Gaviota-tunnel',
    'DillyLynn',
    'CC BY-SA 3.0',
    '8df07ac2ce806286611339c50b13e58a88e8d335c440b6f1e21b91f9f41760d4',
  ],
  moss: [
    'd/d2/Moss_Landing_California_aerial_view',
    'U.S. Army Corps of Engineers',
    'Public domain',
    '7f61917f08fcbc330f136e359204f2760975da4e6e100d981c0bd48ea99acd9a',
  ],
  ynez: [
    'c/ca/North_Slope_Santa_Ynez_Mtns',
    'Clyde frogg',
    'Public domain',
    '4d72e338d3e8dd81a56a79b986cc697a349eabfe480852be6d2d9de24161bc25',
  ],
  marsh: [
    'd/d5/Pescadero_Marsh',
    'Jooojay',
    'CC BY-SA 4.0',
    'f775d7a96e0071bb900e586835d7968108367e2a9a60d02fc6d8116f09540a56',
  ],
}
export const originals = Object.fromEntries(
  Object.entries(added).map(([id, [path, author, license, sha256]]) => [
    id,
    {
      file:
        'https://commons.wikimedia.org/wiki/File:' +
        path.split('/').at(-1) +
        '.jpg',
      original:
        'https://upload.wikimedia.org/wikipedia/commons/' + path + '.jpg',
      license,
      author,
      sha256,
    },
  ]),
)

// Values [lat,lon] are camera positions published as P1259 on Commons.
// Numeric s values are editorial road anchors, never assumed camera positions.
// The radius limits contextual display along the route in either direction.
const sites = [
  [
    'smp',
    240,
    1100,
    'Pier approach',
    'Santa Monica Pier',
    'Check the span of the arch, the angled neon sign and palm spacing at dusk.',
  ],
  [
    'sm',
    [34.008056, -118.498889],
    1600,
    'Beach',
    'Santa Monica',
    'The view from the sand shows the urban edge beyond the broad beach.',
  ],
  [
    'third',
    [34.015714, -118.496172],
    1250,
    'Pedestrian street',
    'Third Street Promenade',
    'Compare shop frontage widths, paving and tall palms.',
  ],
  [
    'tongva',
    [34.010367, -118.492369],
    1000,
    'Park',
    'Tongva Park',
    'Look at paving bands and the gaps between mature tree canopies.',
  ],
  [
    'incline',
    1580,
    1350,
    'Road',
    'California Incline',
    'Use the curved bluff edge and palms to check road scale. The picture may predate rebuilding.',
  ],
  [
    'point',
    [34.036336, -118.676033],
    3100,
    'Panorama',
    'Malibu Beach',
    'Compare bluff height, shoreline houses and interruptions in the tree line.',
  ],
  [
    'lagoon',
    18600,
    2100,
    'Beach',
    'Malibu Lagoon',
    'Check the sand berm, channel and pier silhouette.',
  ],
  [
    'creek',
    19300,
    1300,
    'Courtyard',
    'Malibu Country Mart',
    'Compare the height of the canopy and the small shops against the hills.',
  ],
  [
    'dume',
    31581,
    1700,
    'Beach',
    'Point Dume',
    'The view from sand shows the near-vertical cliff face.',
  ],
  [
    'zuma',
    32841,
    2100,
    'Beach',
    'Zuma Beach',
    'Look for a broad low beach and a distant layered ridge.',
  ],
  [
    'matador',
    37763,
    1500,
    'Beach',
    'El Matador',
    'Check separation between the sea stacks and wet sand in low sun.',
  ],
  [
    'hwy',
    56381,
    1800,
    'Road',
    'Point Mugu rock cut',
    'Compare the double yellow lines, steep exposed faces and narrow sea-side shoulder. The source geotag conflicts with the subject.',
  ],
  [
    'ventura',
    [34.274958, -119.291037],
    2800,
    'Beach',
    'Ventura State Beach',
    'Trace the low line of hills past the break.',
  ],
  [
    'wharf',
    90450,
    1700,
    'Pier',
    'Ventura Pier',
    'Check the railing height, pedestrian density and city behind the boardwalk.',
  ],
  [
    'barbara',
    135611,
    5000,
    'Aerial',
    'Santa Barbara waterfront',
    'Compare the coast arc and red tile roofs from above.',
  ],
  [
    'harbor',
    [34.424967, -119.700606],
    2400,
    'Street',
    'Downtown Santa Barbara',
    'Look for the low white stucco façades and the courtyard passage.',
  ],
  [
    'tunnel',
    [34.487333, -120.226639],
    1200,
    'Northbound road',
    'Gaviota Tunnel',
    'The portal sits against a broken sandstone cut. Check the approach bend, shoulder and median.',
  ],
  [
    'ynez',
    200705,
    9900,
    'Regional landscape',
    'Santa Ynez Mountains',
    'Compare the golden oak savanna against the darker, continuous north slope. No camera coordinates.',
  ],
  [
    'lompoc',
    221000,
    5300,
    'Mission',
    'La Purísima Mission',
    'Check red tile ridges, low plaster walls and dry foothills.',
  ],
  [
    'pismo',
    296127,
    2800,
    'Shore',
    'Pismo Pier',
    'Check reflected light and the rhythm of the pier piles.',
  ],
  [
    'morro',
    336025,
    4300,
    'Hilltop',
    'Morro Bay',
    'Measure the apparent height of Morro Rock above the low shoreline from the hills.',
  ],
  [
    'simeon',
    383000,
    4500,
    'Bay',
    'San Simeon',
    'Compare the long beach arc and wooded point against the low hills.',
  ],
  [
    'seals',
    387706,
    1900,
    'Wildlife',
    'Piedras Blancas',
    'Look at the dense seal colony, dark rocks and flowers on the bluff.',
  ],
  [
    'ragged',
    [35.815607, -121.359097],
    2200,
    'Clifftop',
    'Ragged Point coast',
    'Compare the repeated headlands, rusty faces and thin foam lines. This camera is north of the inn.',
  ],
  [
    'gorda',
    [35.876041, -121.445766],
    1450,
    'Roadside',
    'Gorda',
    'The roadside forecourt is compact, busy and immediately backed by a slope.',
  ],
  [
    'big',
    [36.162033, -121.673295],
    3200,
    'Clifftop',
    'Big Sur coast near McWay',
    'Compare the overlapping promontories, slanted strata and offshore rocks.',
  ],
  [
    'julia',
    [36.159897, -121.673156],
    1500,
    'Cove',
    'McWay Falls',
    'Check the waterfall against the small sand pocket, cliffs and turquoise shallows.',
  ],
  [
    'bixby',
    [36.372048, -121.902413],
    1750,
    'Bridge overlook',
    'Bixby Creek Bridge',
    'Compare the open spandrels and tower heights. This photograph looks back along the bridge from the north.',
  ],
  [
    'lobos',
    [36.520834, -121.941251],
    2100,
    'Cove',
    'Whalers Cove, Point Lobos',
    'Compare low cypress crowns, sheltered water and rocky ledges.',
  ],
  [
    'monterey',
    532724,
    3900,
    'Aerial',
    'Monterey Peninsula',
    'Trace the urban edge where it meets the wooded peninsula.',
  ],
  [
    'moss',
    560251,
    3700,
    'Aerial',
    'Moss Landing',
    'Check the narrow harbor, rectangular industrial parcels and branching Elkhorn Slough channels.',
  ],
  [
    'cruz',
    599732,
    3200,
    'Boardwalk',
    'Santa Cruz',
    'Compare the low beachfront attractions and high ridge behind the town.',
  ],
  [
    'marsh',
    [37.260936, -122.408317],
    2400,
    'Wetland',
    'Pescadero Marsh',
    'Compare the narrow water ribbon, patches of spring yellow and different widths of vegetation.',
  ],
  [
    'half',
    [37.471588, -122.436389],
    3800,
    'Aerial',
    'Pillar Point coast',
    'Compare the coastal patchwork, bluff line and distant breakwater.',
  ],
  [
    'devils',
    [37.568119, -122.516386],
    2000,
    'Clifftop',
    'Devil’s Slide',
    'Compare angular promontories and exposed pale rock. This view predates the bypass tunnel.',
  ],
  [
    'bridge',
    [37.808838, -122.47525],
    2200,
    'Overlook',
    'Golden Gate from Battery East',
    'Check the south tower against the distant headlands. The photograph is from the battery, away from the road.',
  ],
  [
    'marina',
    723200,
    1550,
    'Landmark',
    'Palace of Fine Arts',
    'Use the dome, colonnade and reflecting pond as a neighborhood reference.',
  ],
  [
    'cable',
    [37.803858, -122.420064],
    1250,
    'Street',
    'Hyde Street',
    'Compare the grade, overhead lines and waterfront sightline behind the cable car.',
  ],
  [
    'maritime',
    [37.8081, -122.4211],
    1000,
    'Waterfront',
    'San Francisco Maritime Park',
    'Look at the old vessels, wharf buildings and layered rigging.',
  ],
]

export function footpoint(points, [lat, lon]) {
  let best = Infinity,
    station
  const scale = 111320 * Math.cos((lat * Math.PI) / 180)
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1],
      b = points[i]
    const x = (a[4] - lon) * scale,
      y = (a[3] - lat) * 110980
    const u = (b[4] - a[4]) * scale,
      v = (b[3] - a[3]) * 110980
    const t = Math.max(0, Math.min(1, -(x * u + y * v) / (u * u + v * v)))
    const d = Math.hypot(x + t * u, y + t * v)
    if (d < best) {
      best = d
      station = a[2] + t * (b[2] - a[2])
    }
  }
  return { s: Math.round(station), offset: Math.round(best) }
}
export function sightlines() {
  const points = registeredRoute()
  const media = sites
    .map(([id, anchor, radius, kind, title, caption]) => {
      const { author, license, file } = originals[id] || archive[id]
      const path = added[id]
        ? 'lab/sightlines/' + added[id][0].split('/').at(-1)
        : 'src/assets/journey/' + id
      const gps = Array.isArray(anchor) ? anchor : null
      const { s, offset } = gps ? footpoint(points, anchor) : { s: anchor }
      if (!(
        radius > 0 &&
        s >= 0 &&
        s <= atlas.length &&
        author &&
        license &&
        file &&
        (!gps || offset <= 1500)
      ))
        throw Error('Bad reference ' + id)
      const src =
        'data:image/webp;base64,' +
        readFileSync(path + '.webp').toString('base64')
      return {
        id,
        gps,
        offset,
        s,
        radius,
        kind,
        title,
        caption,
        author,
        license,
        file,
        src,
      }
    })
    .sort((a, b) => a.s - b.s)
  if (new Set(media.map((r) => r.id)).size !== media.length)
    throw Error('Duplicate photograph')
  const { columns, cells, size, colourSamples } = atlas
  return {
    points,
    media,
    length: atlas.length,
    spans: book.spans,
    chapters: passage.chapters,
    columns,
    cells,
    size,
    colourSamples,
    grade: Array.from({ length: Math.ceil(atlas.length / 25) + 1 }, (_, i) =>
      Math.round(ridge.height(Math.min(i * 25, atlas.length)) * 10),
    ),
    aerial:
      'data:image/webp;base64,' +
      readFileSync('src/assets/coastal.webp').toString('base64'),
  }
}
