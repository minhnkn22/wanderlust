import valleysStudy from './central.json' with {type:'json'}
import channelStudy from './channel.json' with {type:'json'}
import sun from './sun.json' with {type:'json'}
import golden from './golden.json' with {type:'json'}
import {writeCoverage} from './coverage.mjs'
// node lab/benchmarks/gallery.mjs [dist/benchmarks.html]
// Retain capture.mjs WebP and JSON together in previous/ and current/.
// Embedding only the selected frames and photographs keeps this portable.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { isDeepStrictEqual } from 'node:util'
import { registeredRoute } from '../registeredRoute.mjs'
import views from './views.json' with { type: 'json' }
import sources from './photos.json' with { type: 'json' }

const base = dirname(fileURLToPath(import.meta.url))
const target = resolve(process.argv[2] ?? 'dist/benchmarks.html')
const terms = {
  'CC BY 2.0': 'https://creativecommons.org/licenses/by/2.0/',
  'CC BY 3.0': 'https://creativecommons.org/licenses/by/3.0/',
  'CC BY-SA 2.0': 'https://creativecommons.org/licenses/by-sa/2.0/',
  'Public domain': 'https://creativecommons.org/publicdomain/mark/1.0/',
  CC0: 'https://creativecommons.org/publicdomain/zero/1.0/',
  'CC BY-SA 3.0': 'https://creativecommons.org/licenses/by-sa/3.0/',
  'CC BY-SA 4.0': 'https://creativecommons.org/licenses/by-sa/4.0/',
}

// Match each source to an individual view. A photograph from the same region
// may establish materials or proportions without establishing a survey point.
// Optional street starts use the public road graph, with nodes ordered
// in the desired direction of travel. They are independent of the lens.
const coffeeStarts = {
  palomaFront: 'paloma',
  palomaRoom: 'paloma',
  palomaWindow: 'paloma',
  saltlineFront: 'saltline',
  saltlineRoom: 'saltline',
  canopyFront: 'canopy',
  canopyRoom: 'canopy',
}
const streetStarts = {
  pismoGarden: 'pismo-33~pismo-36',
  priceGarden: 'pismo-28~pismo-31',
  cruzGarden: 'cruz-0~cruz-7',
  oceanWest: 'lompoc-14~lompoc-7',
  oldTown: 'lompoc-7~lompoc-2',
  eveningBlocks: 'lompoc-14~lompoc-7',
  southH: 'lompoc-19~lompoc-18',
  pismoBlocks: 'pismo-24~pismo-28',
  guadalupeSide: 'guadalupe-14~guadalupe-9',
  oxnardSide: 'oxnard-8~oxnard-6',
  walnutSide: 'cruz-23~cruz-20',
}
const portSpots = {
  pismoSand: 'beach',
  pismoRamp: 'beach',
  cruzBeach: 'beach',
  cruzCrest: 'dipper',
  cruzDipper: 'dipper',
  cruzGlider: 'glider',
  cruzArcade: 'glider',
  pismoShops: 'surf',
  cruzShops: 'surf',
  clamRoom: 'kitchen',
  seabirdRoom: 'hotel',
}
const peninsula = {bayRow:'drive',bayMuseum:'aquarium',bayLovers:'lovers',bayShore:'gardens',bayLight:'light',bayDrive:'berwick'}
const byways = {cliffBluff:'light',cliffLight:'light',cliffRoad:'drive',cliffHomes:'manual',cliffSurf:'statue',cliffArch:'arch'}
const notes = {
  ...valleysStudy,
  ...channelStudy,
  ...sun,
  ...golden,
  sfCrab:['San Francisco','Fisherman’s Wharf','Face the water from Jefferson Street. Look for the ship’s wheel, seafood stand and working edge of the pier. The sign and shop are original interpretations.'],
  sfHyde:['San Francisco','Hyde Street turntable','The cable car turns in place at the end of the line. Look for the circular apron, tracks, handrails and wood seats.',{cableStudy:'Compare the cab proportions, canopy and paint. The photo is on the line, away from the turnaround.'}],
  sfSquare:['San Francisco','Ghirardelli Square','Look across the widened fountain court toward the old factory and ice cream counter.',{squareStudy:'Compare the brick, window rhythm and rooftop lettering. The game has a different sign and simplified footprint.'}],
  sfBasin:['San Francisco','Marina Boulevard','Look across the slips from the boulevard. Boats are placed against the mapped docks. Individual berths are approximate.'],
  sfField:['San Francisco','Crissy Field','Watch for kites, windsocks and the approach to the bridge across the former airfield. The meadow edge is interpreted.'],
  sfArch:['San Francisco','Fort Point','Look for the steel arch that carries the bridge over the brick fort.',{archStudy:'Compare the truss and tower silhouette from a different height. The game camera sits near the water.'}],
  sfPier: ['San Francisco','Pier 39 promenade','Look back toward the city from the middle of the pier. The walk follows the mapped deck. The shopfronts and overpasses are interpretations.',{sfPier:'Compare the timber crossings, shop gables, lanterns and flower barrels. The game uses a lower eye line and a wider walking lane.'}],
  sfOven: ['San Francisco','Sourdough at the bakery','An original street counter near the mapped Boudin Bakery Cafe. The bread bowls and the sugar donuts farther along are inspired by real pier specialties.'],
  sfCarousel: ['San Francisco','Carousel at dusk','See the two levels of moving horses, illuminated poles and striped roof. The ride position, artwork and motion are approximate.'],
  sfDocks: ['San Francisco','The sea lions of K-Dock','Look beyond the rail at the mapped floats. The colony is a simulation. The number of animals changes with the seasons in real life.'],
  smPark: ['Santa Monica','The midway entrance','Look for the loops and bulbs above the marquee. The gateway is an interpretation of the historical entrance.',{pacificEntry:'Compare the entrance structure and colours. The game uses original lettering and estimated dimensions.'}],
  smWheel: ['Santa Monica','Pacific Wheel at dusk','Compare the rim, suspended cabins and coaster. The park and wheel use mapped points. The track is an approximation.',{pacificWheel:'Use this earlier daytime close-up for the steelwork and the relationship between the rides.'}],
  smCustard: ['Santa Monica','Burgers at the window','A fictional take on Pier Burger at its mapped location. The striped awning, service counter and raised sign follow the restaurant’s photographs.'],
  smDeck: ['Santa Monica','End of the Trail','Walk west from the Route 66 marker. Watch the alignment of the promenade against the beach. The pier outline and sign position come from the map.'],
  bayRow: ['Monterey','Cannery Row','Look along the old industrial waterfront through the enclosed skybridges. The road is mapped. The corrugated walls, signs and packing sheds are built from references.'],
  bayMuseum: ['Monterey','At the Hovden Cannery','Approaching David Avenue. Compare the aquarium entrance, service towers and the closing view down the street. Exterior only.'],
  bayLovers: ['Pacific Grove','Lovers Point','The sandy cove sits behind an outcrop of granite. The headland outline and the road come from separate map features.'],
  bayShore: ['Pacific Grove','Along the outer shore','Watch for the cypress and low flowering groundcover above the exposed rock shelves. Flowering is seasonal in the real world.'],
  bayLight: ['Pacific Grove','Point Pinos Lighthouse','The beacon sits over the keeper’s cottage, inland from the rocky tip of the peninsula. Follow the trail back to the road.'],
  bayDrive: ['Pacific Grove','Ocean View Boulevard','Follow the two-lane road along the edge of the bay. The shoreline is on your right on the outbound drive.'],
  cliffBluff: ['Santa Cruz','Lighthouse Point at sunset','The mapped shoreline wraps around the Surfing Museum. Watch the headland, the path beside the museum and the surf beyond.'],
  cliffLight: ['Santa Cruz','Santa Cruz Surfing Museum','The reconstructed brick lighthouse sits on the surveyed point. Look for the lantern, iron rail and the five-second flash in the playable scene.'],
  cliffArch: ['Santa Cruz','Natural Bridges','The view west from the bluff. The sea stack follows mapped rock and elevation data. The arch opening and swell are modeled by hand.'],
  cliffRoad: ['Santa Cruz','West Cliff Drive','From the bluff road, the museum rises above Steamer Lane. Compare the curve of the drive and the space between the street and the cliff.'],
  cliffHomes: ['Santa Cruz','The houses on West Cliff','Individual building outlines shape this block. Rooflines, windows, fences and planting are interpretations.'],
  cliffSurf: ['Santa Cruz','Steamer Lane','The headland shelters the break. Surfers time a takeoff against the same moving wave that drives the foam.'],
  cruzCrest: [
    'Santa Cruz',
    'Above the lift hill',
    'Look toward the sunset along the track. This fixed lens is above the train. The playable ride follows the front car and banks with it.',
  ],
  cruzDipper: [
    'Santa Cruz',
    'Ocean Dipper',
    'The painted timber, red rails and station draw on the Giant Dipper. Track bends and construction are an interpretation.',
  ],
  cruzGlider: [
    'Santa Cruz',
    'Sunset Glide',
    'Look for moving chairs over the midway. Ride the cable line in the game to see the shore in motion.',
  ],
  cruzArcade: [
    'Santa Cruz',
    'Midway at dusk',
    'Lights along the midway share the same sun clock as the streets, rides and surf.',
  ],
  pismoShops: [
    'Pismo Beach',
    'A block from the pier',
    'See the inn, seafood kitchen and board shop behind the promenade. All three have walkable rooms and working counters.',
  ],
  cruzShops: [
    'Santa Cruz',
    'Beachfront shops',
    'The same shop plans fit a second waterfront with a different grade, order, color palette and staff. The businesses are fictional.',
  ],
  clamRoom: [
    'Pismo Beach',
    'Clam & Cove',
    'The doorway, tables, chairs and service counter all come from the same room plan.',
  ],
  seabirdRoom: [
    'Santa Cruz',
    'Seabird Hotel',
    'Look past the front desk toward the guest room. This compact fictional inn uses the same key and wake-up rules as roadside motels.',
  ],
  pismoSand: [
    'Pismo Beach',
    'Under the pier',
    'From the sand, look through the rows of timber piles. A walkable route now runs underneath the deck.',
    {
      pismoSunset: 'Compare the open spacing and low light between the piles.',
    },
  ],
  pismoRamp: [
    'Pismo Beach',
    'On the way down',
    'The ramp takes you from the plaza to the sand. The grade and beach furniture are estimates.',
  ],
  cruzBeach: [
    'Santa Cruz',
    'Main Beach',
    'Look back from the tideline at the amusement park. The shoreline follows a series of measured points.',
  ],
  cruzWharf: [
    'Santa Cruz',
    'Out on the wharf',
    'The wharf runs out over the bay before curving west near the end. Its dimensions and path are distinct from Pismo.',
  ],
  cruzPacific: [
    'Santa Cruz',
    'Toward Beach Street',
    'The downtown connection follows the mapped corridor from Laurel via Pacific Avenue. The buildings use regional styles.',
  ],

  pismoSurf: [
    'Pismo Beach',
    'Low tide under the pier',
    'Look along the piles at sunset. USGS imagery places the wet edge roughly a hundred metres beyond the first boards. Sand height and waves are estimates.',
    {
      pismoSunset:
        'Compare the low sun, the open water between piles and the silhouette of the railing.',
    },
  ],
  pismoGate: [
    'Pismo Beach',
    'Cypress and Pomeroy',
    'The walking route leaves the shared street grid at Cypress. The final block has a pedestrian slope to the plaza.',
    {
      pismoCypress:
        'Nearby Cypress Street gives a sense of block scale. This photograph is from a different intersection.',
    },
  ],
  pismoWalk: [
    'Pismo Beach',
    'The last block',
    'Follow the blue and gold pennants to the palm beds and plaza. The banners, paving and lamps are interpretations of the public space.',
  ],
  pismoLetters: [
    'Pismo Beach',
    'The letters light up',
    'The freestanding letters face the promenade. Watch their colored spill on the paving and the couple stopping for a picture.',
  ],
  pismoWharf: [
    'Pismo Beach',
    'The first diamond',
    'The mapped deck broadens into four fishing platforms. The first carries food trailers and a small gathering place.',
    { pismoSunset: 'Compare the lights and the proportions of the deck.' },
  ],
  pismoVendor: [
    'Pismo Beach',
    'Sundown kitchen',
    'Look across the counter at the menu, the attendant and the hills inland. Sundown is an original seaside kitchen.',
  ],
  pismoLunch: [
    'Pismo Beach',
    'Lunch on the water',
    'Striped parasols and scalloped hems shelter the benches. Guests arrive for lunch and supper.',
  ],
  pismoRail: [
    'Pismo Beach',
    'A line in the water',
    'A regular checks the reel at the rail. Fish past the breakers and release your catch.',
  ],
  pismoWest: [
    'Pismo Beach',
    'Last light on the boards',
    'Watch the western sky soften behind a fishing platform. The deck follows the mapped heading.',
    {
      pismoSunset:
        'Use this lower view for the horizon and sunset. The game camera is on the deck.',
    },
  ],

  palomaFront: [
    'Lompoc',
    'The door on South H',
    'Look past the red striped awning into Paloma. The original café fills an opening in a mapped building. You can walk straight through.',
    {
      lompocStreet:
        'A nearby street view for façade scale. The shopfront and business are fictional.',
    },
  ],
  palomaRoom: [
    'Lompoc',
    'Morning at Paloma',
    'This camera used to be inside a closed building. The new service counter, pastry case, tables and prices belong to the playable room. The interior is invented.',
  ],
  palomaWindow: [
    'Lompoc',
    'Looking back to the street',
    'Stand between the tables and look past the folded doors. The cars and people outside are on the same street you walked in from.',
  ],
  saltlineFront: [
    'Pismo Beach',
    'Saltline on Pomeroy',
    'Follow the blue tile across the short approach. The shared entrance fits a narrower building here. The shop and its sign are imagined.',
    {
      pismoCypress:
        'Nearby architecture and planting for comparison. This photograph shows another block.',
    },
  ],
  saltlineRoom: [
    'Pismo Beach',
    'Breakfast after the beach',
    'This dining room uses the same counter as Paloma. The sea glass latte and breakfast roll are available to take away or order at your table.',
  ],
  canopyFront: [
    'Santa Cruz',
    'Canopy on Highland',
    'See the changing depth of the paved approach where the street passes at an angle. The entrance is estimated and the brand is fictional.',
    {
      cruzMission:
        'A nearby building for regional trim and materials. This is a different street.',
    },
  ],
  canopyRoom: [
    'Santa Cruz',
    'Evening under the pendants',
    'The lights follow the positions of the tables and the back counter. Look for the maple latte and orchard bowl on the menu. This room is an original design.',
  ],
  pismoGarden: [
    'Pismo Beach',
    'Ocean View Avenue',
    'Compare window frames and the planting along the approach. The street and footprints come from maps. The gardens and doors are inferred.',
  ],
  priceGarden: [
    'Pismo Beach',
    'Along Price Street',
    'Look past the curb at how the building sits on its lot. A shared window shader estimates room depth and the placement of curtains.',
  ],
  cruzGarden: [
    'Santa Cruz',
    'Van Ness Avenue',
    'Look across the curb toward the house fronts. Their trim and planting come from the local street plan and regional style estimates.',
  ],

  oceanWest: [
    'Lompoc',
    'West Ocean beyond H Street',
    'Follow the narrow median toward I Street. The first stretch of pavement now leads to a second block, with sidewalks and shop windows on both sides.',
    {
      lompocRow:
        'The same westward view from closer to the junction. Compare storefront widths and shade along the curb.',
    },
  ],
  oldTown: [
    'Lompoc',
    'Above the Old Town grid',
    'Trace a way around the block and back to the highway. The street lines and footprints come from separate surveys. Roof forms and the space between buildings are inferred.',
    {
      lompocCorner:
        'A street-level view of the northwest corner at H Street. This shows the scale of the corner building, not the aerial layout.',
    },
  ],
  southH: [
    'Lompoc',
    'South H toward Cypress',
    'Look past the end of the planted strip to see the narrower cross street. Cypress Avenue links the next row of blocks.',
    {
      lompocStreet:
        'Looking south from the north side of Ocean Avenue. The game camera is already across that junction.',
    },
  ],
  eveningBlocks: [
    'Lompoc',
    'Last light on West Ocean',
    'Compare light inside the upper windows with the street lamps under the trees. The balances of daylight, shop lighting and street lighting follow the game clock.',
    {
      lompocRow:
        'A daytime check on the direction of the avenue and the scale of the buildings. The photograph gives no evidence about dusk lighting.',
    },
  ],
  pismoBlocks: [
    'Pismo Beach',
    'Pomeroy toward Price Street',
    'Look inland along Pomeroy to the crosswalk and the rising ground beyond Price. The road surface and curb share the same grade used by the car.',
    {
      pismoCypress:
        'A nearby seaward block on Cypress. Compare the scale of the shop windows, parked cars and palms. The streets have different alignments.',
    },
  ],
  guadalupeSide: [
    'Guadalupe',
    'Back to Guadalupe Street',
    'Look along 10th Street from the east side of town. Follow the trees toward Highway 1 and compare the spacing of the buildings on each side.',
    {
      guadalupeRoyal:
        'The Royal Theater is a reference for local materials and parapets. Its photograph has no camera tag.',
    },
  ],
  oxnardSide: [
    'Oxnard',
    'Ambrosia toward West Robert',
    'A short residential detour behind North Oxnard Boulevard. Follow the curb to the turn onto West Robert Avenue.',
    {
      oxnardTransit:
        'The transit centre farther south shows how the palms and concrete reflect the sun in Oxnard. It is on a different block.',
    },
  ],
  walnutSide: [
    'Santa Cruz',
    'Along Walnut Avenue',
    'Look beyond the next side street at the changes in roof pitch, garden setbacks and sidewalk shade on the inland side of Mission.',
    {
      cruzMission:
        'The house on Mission is a reference for building materials, roofline and trim. The block on Walnut has its own surveyed footprints.',
    },
  ],
  pier: [
    'Malibu',
    'The pier deck',
    'Follow the white rails toward the new walkway between the two buildings. The camera is closer to the end of the deck than in the photograph.',
    {
      deck: 'Same pier, looking out to sea. The camera distance differs.',
      pier: 'Same direction at dusk. Compare the benches and deck width.',
      inland: 'Reverse angle, looking back toward the mountains.',
    },
  ],
  pierGate: [
    'Malibu',
    'The pier entrance',
    'Compare the stepped blue sign, the height of its posts and the opening between the buildings. The photograph shows the lettering lit at dusk.',
    {
      pierGate:
        'The sign at dusk with the hills behind it. The game camera faces the sea.',
      inland: 'Looking inland from farther along the deck.',
      profile:
        'Side view from shore. Check the height of the deck above the surf.',
    },
  ],
  carbon: [
    'Malibu',
    'Carbon Beach',
    'Trace the street edge from the painted line to the buildings. Compare how the parking, wires and rooflines frame the coast.',
    {
      pch: 'Malibu street context, facing the opposite direction. The exact block is unverified.',
      eastern:
        'A westbound view about 4.4 km east of the pier, on a different stretch of highway.',
      beach:
        'Waterfront construction seen from the beach. The precise block is unknown.',
    },
  ],
  shore: [
    'Malibu',
    'The coast road',
    'Look for the pier through gaps along the highway. Compare the scale of the landing, the shoulder and the hillside.',
    {
      profile: 'Seen from shore, with a wider view of the mountains.',
      pch: 'Eastbound street context from Malibu. The game faces west.',
      shore:
        'Low angle from the sand. Inspect the structural rhythm beneath the deck.',
    },
  ],
  bixby: [
    'Big Sur',
    'Bixby Creek Bridge',
    'Follow the parapet toward the pale cliff. Compare the open bays beneath the road and the slope behind it. The timber lookout is a game addition.',
    {
      bixby:
        'Both views look south from the north side of the bridge. Framing differs.',
      gorge:
        'A second angle from the north bluff, farther out toward the ocean.',
      water: 'Wider landscape view under low cloud.',
    },
  ],
  gorge: [
    'Big Sur',
    'Across the gorge',
    'Trace the arch from rock to rock. Compare the depth of the ravine, the spacing of the supports and the mass of the far slope.',
    {
      gorge: 'North bluff photograph. The game camera is farther offshore.',
      water: 'A wider view of the same crossing and shoreline.',
      bixby: 'Closer to the northern abutment and road surface.',
    },
  ],
  road: [
    'Big Sur',
    'The bridge approach',
    'Watch where the striped pavement meets the concrete parapet. Check how the curve hides and then reveals the towers.',
    {
      road: 'Approach detail. Commons groups this image with Bixby, but the viewpoint and direction are unconfirmed.',
      bixby: 'View from the opposite side of the crossing, off the road.',
    },
  ],
  ocean: [
    'Santa Monica',
    'Ocean Avenue',
    'Follow the new green bike lane past the curb. The photograph shows how parked cars and a broader canopy change the space beside the storefronts.',
    {
      ocean:
        'Near the photographer’s tagged position on Ocean Avenue. Lens and camera height are estimated.',
      center: 'A few metres toward the centerline on the same street.',
      facade: 'Another block of Ocean Avenue, viewed from across the street.',
    },
  ],
  downtown: [
    'Santa Monica',
    'The shopfronts',
    'Compare the widths of the storefronts. Notice where the upper floors step back and how the awnings cast shade on the sidewalk.',
    {
      facade:
        'Architecture on the same avenue. Buildings and camera positions differ.',
      ocean: 'Looking along Ocean Avenue from near this intersection.',
      third:
        'Nearby pedestrian street. Compare only the human scale and planting.',
    },
  ],
  city: [
    'Santa Monica',
    'Along the park',
    'Compare how the tall palms, street trees and buildings divide the skyline along the boulevard.',
    {
      ocean: 'Street design farther south along the same avenue.',
      center: 'Centerline view from a different block.',
      facade: 'Building scale elsewhere on Ocean Avenue.',
    },
  ],
  shoreline: [
    'Santa Monica',
    'The northern blocks',
    'Trace the boulevard to its vanishing point. Compare the spacing of street trees and the patches of light between them.',
    {
      center:
        'Same boulevard, farther south. Use the lane and palm spacing for scale.',
      ocean: 'Looking past the bike lane on another block of Ocean Avenue.',
    },
  ],
  pierAve: [
    'Santa Monica',
    '23rd at Pier Avenue',
    'Check the scale of the crossing against the sidewalks, driveways and low buildings.',
  ],
  main: [
    'Santa Monica',
    'Berkeley at Nebraska',
    'Follow the intersection from the near curb to the open street beyond it.',
  ],
  cliff: [
    'Big Sur',
    'The coastal bend',
    'Compare the guardrail, the shoulder and the changing silhouette of the headland.',
  ],
  rocky: [
    'Big Sur',
    'Rocky Creek Bridge',
    'Compare the span of the arch and the depth of the cut at each end of the bridge. Look for exposed rock among the shrubs.',
    {
      rockyBridge:
        'Rocky Creek seen from its north end. The tagged camera was about 7 m from the road alignment.',
    },
  ],
  night: [
    'Garrapata',
    'Last light',
    'Follow the edge of the bluff against the water and inspect the guardrail in the fading light.',
    {
      garrapata:
        'The coastal trail in daylight. Compare the shape of the land against the sea. Camera location is uncertain.',
    },
  ],
  valley: [
    'Santa Ynez Mountains',
    'The inland grade',
    'Compare the texture of the verge and the ridges behind the road toward Lompoc.',
    {
      ynezOaks:
        'Santa Ynez Mountains. Compare oak cover on north-facing slopes with the open fields on the grade.',
    },
  ],
  gaviota: [
    'Gaviota Coast',
    'Grazing land',
    'Look across the fence line at the pockets of oak and the overlapping slopes.',
    {
      ynezOaks:
        'Regional reference for the tree cover on the Santa Ynez slopes.',
    },
  ],
  ridgeRun: [
    'Gaviota Coast',
    'The bluffs',
    'Follow the shoulder around the bluff. The local elevation survey captures the slope beside the road. The road itself still sits too low here.',
  ],
  vine: [
    'San Luis Obispo County',
    'Toward Morro Bay',
    'Look across the posts to the hills beyond. The planting pattern is inferred from the surrounding farmland. Individual vines have no survey coordinates.',
  ],
  field: [
    'Monterey Bay',
    'Salinas Valley fields',
    'Compare the angle of the beds, the colour of bare soil and the spacing of the irrigation lines.',
    {
      mossFields:
        'Fields near Moss Landing. The exact parcel and crop are unknown.',
      oxnardRows:
        'A different valley in Ventura County. Use only for bed spacing and exposed soil.',
    },
  ],
  rows: [
    'Monterey Bay',
    'The farm road',
    'Check how the furrows follow the field boundaries and how the ground changes along the shoulder.',
    { mossFields: 'Local field patterns. The camera location is unknown.' },
  ],
  cypress: [
    'Monterey Peninsula',
    'Cypress country',
    'Look for the shapes of the crowns against the sky and patches of shade across the road.',
  ],
  lobos: [
    'Monterey Peninsula',
    'Near Point Lobos',
    'Compare the gaps in the coastal woodland and the contrast between the open shoulder and the understorey.',
  ],
  hurricane: [
    'Big Sur',
    'Hurricane Point',
    'Follow the edge of the surveyed slope as the road bends above the Pacific.',
    {
      garrapata:
        'The coastal trail farther north. Compare the rock colour and exposed scrub.',
    },
  ],
  garrapata: [
    'Big Sur',
    'Garrapata headland',
    'Look past the rail at the bluff, the proportions of scrub and grass, and the edge of the ocean.',
    {
      garrapata:
        'Local trail view toward the sea. The exact bend and camera height are unknown.',
    },
  ],
  davenport: [
    'Santa Cruz County',
    'North of Davenport',
    'Compare the shapes of the bluffs and the shoulder. The surveyed land rises above the game road here.',
    {
      davenport:
        'Roughly 14 km farther south by road. Look for the level bluff and colour of the cliffs.',
    },
  ],
  beachRoad: [
    'Davenport',
    'San Vicente Beach',
    'Compare the grassland above the shoreline. The road view hides much of the beach below.',
    {
      davenport:
        'The tagged camera is about 148 m seaward of the road. The landmark rock is visible from the beach.',
    },
  ],
  freeway: [
    'Rincon',
    'Ventura Freeway',
    'Trace the markings along the edge of US 101 and compare the changing relief behind the highway.',
  ],
  limekiln: [
    'Big Sur',
    'Limekiln coast',
    'Inspect the cut beside the highway and the shape of the hillside above the guardrail.',
  ],
  presidio: [
    'San Francisco',
    'Park Presidio Boulevard',
    'Compare the spacing of the trees, the pattern of shade and the urban road edge.',
  ],
  pass: [
    'Gaviota',
    'Toward the pass',
    'Compare the hills behind the nearer trees and the open patches of pasture between groves.',
    {
      ynezOaks:
        'North-facing slopes in the Santa Ynez Mountains. The precise ridge is unidentified.',
    },
  ],
  lompoc: [
    'Lompoc',
    'North H Street',
    'Past College Avenue the storefronts sit farther apart. Follow the sidewalk to see where the trees give way to open lots.',
    {
      lompocStreet:
        'Ocean Avenue is about 930 m back along the route. Compare how the street changes north of the centre.',
    },
  ],
  hstreet: [
    'Lompoc',
    'At the corner of Ocean and H',
    'Look past the signal pole to the painted crossing and the break in the curb. Northbound Highway 1 turns here. Ocean Avenue continues west.',
    {
      lompocStreet:
        'The same junction seen from North H Street. The photograph looks south, across the path of the game camera.',
      lompocCorner:
        'The opposite corner across West Ocean Avenue. Compare the signal arm and the width of the crossing.',
    },
  ],
  hWest: [
    'Lompoc',
    'Westbound on Ocean Avenue',
    'The highway turns right into North H Street. Look straight ahead to see West Ocean Avenue continue past the signals.',
    {
      lompocRow:
        'From the junction looking down West Ocean. The game camera starts about 40 m farther east.',
      lompocCorner:
        'A closer look at the northwest corner, seen across Ocean Avenue.',
    },
  ],
  hSouth: [
    'Lompoc',
    'Southbound on H Street',
    'Follow H Street across Ocean Avenue. Compare the silhouette of the signal arms and the shade over the median beyond the junction.',
    {
      lompocStreet:
        'Both cameras look south at the same intersection. The tagged position is approximate and the photograph has a narrower view.',
      lompocCorner:
        'Looking back toward the northwest corner from across Ocean Avenue.',
    },
  ],
  hBank: [
    'Lompoc',
    'Looking across South H Street',
    'From the south sidewalk of East Ocean Avenue, look diagonally across the marked crossing. Notice the space between the corner building and the signal pole.',
    {
      lompocRow:
        'The photographer stood farther west, looking at the shops across West Ocean Avenue. Compare the depth of the sidewalk and the scale of the storefronts.',
    },
  ],
  hPlan: [
    'Lompoc',
    'Ocean and H from above',
    'Trace all four approaches. The game fits a smooth right turn between East Ocean Avenue and North H Street. The side streets extend only part of a block.',
  ],
  hDusk: [
    'Lompoc',
    'Evening on Ocean Avenue',
    'Look west at the signals against the sunset. Check how the headlamps pick out the curb, lane markings and crossing.',
    {
      lompocRow:
        'Daylight view down the same avenue, farther west. Use it for street proportions. The evening light is simulated.',
    },
  ],
  lilley: [
    'Lompoc',
    'The Lilley Building corner',
    'From across West Ocean Avenue, compare the line of the cornice, the depth of the awning and the way the storefront turns the corner.',
    {
      lompocCorner:
        'The same northwest corner seen from the south in July 2010. The game estimates the facade and the camera position.',
      lompocRow:
        'A second photograph taken in the same minute. Look west along the adjoining row of shops.',
    },
  ],
  tenth: [
    'Guadalupe',
    'Guadalupe Street at 10th',
    'Look across 10th Street to see how the shopfronts line up with the sidewalks. Compare the heights of the parapets with the width of the shops.',
    {
      guadalupeRoyal:
        'The town’s Royal Theater in 2013. Use the recessed doors and projecting marquee as local design references. The photograph has no camera tag.',
    },
  ],
  oxnard: [
    'Oxnard',
    'North Oxnard Boulevard',
    'Look north from just beyond West Robert Avenue. Compare the gaps between buildings, trees and driveways along the boulevard.',
    {
      oxnardTransit:
        'The transit centre is about 1.3 km south along the route. Compare the brickwork and sidewalk edges at this nearby landmark.',
    },
  ],
  robert: [
    'Oxnard',
    'West Robert Avenue',
    'Look left for the T junction where West Robert meets North Oxnard Boulevard. The opposite sidewalk runs past the junction without a break.',
    {
      oxnardTransit:
        'A pedestrian entrance in central Oxnard about 1.25 km earlier in the trip, 59 m east of the route. Compare the scale of the planting and paving only.',
    },
  ],
  cruz: [
    'Santa Cruz',
    'Mission Street',
    'Between Otis and Rigg, follow the tree line toward the shops and compare the gaps between driveways.',
    {
      cruzRoad:
        'The highway about 900 m earlier in the trip. Compare the transition from divided road to city street.',
      cruzMission:
        'An older building on a different block of Mission Street. Look at the roof overhang and wood trim.',
    },
  ],
  otis: [
    'Santa Cruz',
    'Mission Street at Otis',
    'Trace Otis Street across the highway. Look past the corners at the mix of low shops and taller buildings along Mission Street.',
    {
      cruzMission:
        'The 300 block of Mission Street, about 720 m back along the route and 69 m off the highway. Compare siding and window proportions.',
    },
  ],
  mission: [
    'Santa Cruz',
    'The city approach',
    'Compare the lane width, the planted verge and the transition to the city. The game still simplifies the divider.',
    {
      cruzRoad:
        'The camera is above the roadway, within 10 m of the registered route. The height and lens differ.',
    },
  ],
  pismo: [
    'Pismo Beach',
    'Dolliver Street',
    'Look across San Luis Avenue toward the hills. The building outlines come from aerial surveys. The elevations and shop names are interpretations.',
    {
      pismoCypress:
        'Cypress Street at Stimson Avenue, about 620 m earlier in the trip and 111 m toward the beach. Compare the height of the shops and the curbside parking.',
    },
  ],
  sanLuis: [
    'Pismo Beach',
    'San Luis Avenue',
    'Approach San Luis Avenue along Dolliver Street. Compare the width of the cross street with the space between the corner buildings.',
    {
      pismoCypress:
        'A nearby street on the beach side of Dolliver. The street trees and storefronts provide local context. The lane markings belong to Cypress Street.',
    },
  ],
  rivera: [
    'San Francisco',
    '19th Avenue at Rivera',
    'Follow the two sides of Rivera Street across 19th Avenue. Compare the corner setbacks, the windows on the side walls and the line of the sidewalks.',
  ],
}

function webp(path) {
  const bytes = readFileSync(path)
  const header = bytes.toString('ascii', 0, 16)
  if (
    !header.startsWith('RIFF') ||
    header.slice(8, 12) !== 'WEBP' ||
    bytes.readUInt32LE(4) + 8 !== bytes.length
  )
    throw Error('Incomplete WebP ' + path)
  let width, height
  switch (header.slice(12)) {
    case 'VP8X':
      width = 1 + bytes.readUIntLE(24, 3)
      height = 1 + bytes.readUIntLE(27, 3)
      break
    case 'VP8 ':
      width = bytes.readUInt16LE(26) & 16383
      height = bytes.readUInt16LE(28) & 16383
      break
    case 'VP8L': {
      const bits = bytes.readUInt32LE(21)
      width = 1 + (bits & 16383)
      height = 1 + ((bits >>> 14) & 16383)
      break
    }
    default:
      throw Error('Unknown WebP format ' + path)
  }
  return {
    width,
    height,
    bytes: bytes.length,
    src: 'data:image/webp;base64,' + bytes.toString('base64'),
  }
}
const route = registeredRoute()
// The station is the road anchor. An offset camera may be well offshore.
function anchor(where) {
  if (typeof where !== 'number') return null
  const k = route.findIndex((p) => p[2] >= where)
  if (k < 0) throw Error('Camera beyond route')
  const a = route[Math.max(0, k - 1)],
    b = route[k]
  const t = k ? (where - a[2]) / (b[2] - a[2]) : 0
  return [3, 4].map((i) => (a[i] + t * (b[i] - a[i])).toFixed(5)).join(', ')
}
const photos = {}
const frames = []
// Optional ordered selection for small, shareable field studies. A partial
// gallery must never replace the route coverage report.
const selection = [...new Set(process.argv.slice(3))]
const cameras = selection.length ? selection.map((id) => {
  if (!Object.hasOwn(views,id)) throw Error('Unknown camera '+id)
  return [id,views[id]]
}) : Object.entries(views)
for (const [id, view] of cameras) {
  if (!/^[a-zA-Z0-9_-]+$/.test(id)) throw Error('Invalid view ID')
  const files = ['previous', 'current'].map((folder) => join(base, folder, id))
  if (files.some((f) => !existsSync(f + '.webp') || !existsSync(f + '.json')))
    continue
  const stats = files.map((f) => JSON.parse(readFileSync(f + '.json', 'utf8')))
  if (
    stats.some(
      (s) =>
        s.error !== 0 ||
        ![s.hour, s.calls, s.triangles].every(Number.isFinite) ||
        !isDeepStrictEqual(s.view, view),
    ) ||
    Math.abs(stats[0].hour - stats[1].hour) > 1 / 60
  ) {
    console.warn('Skipping mismatched pose, time or renderer error for', id)
    continue
  }
  const [a, b] = files.map((f) => webp(f + '.webp'))
  if (a.width !== b.width || a.height !== b.height) {
    console.warn('Skipping mismatched dimensions for', id)
    continue
  }
  const [region, title, guide, refs = {}] = notes[id] ?? [
    'California',
    id,
    'Compare the two game captures from this camera.',
  ]
  for (const key of Object.keys(refs)) {
    if (photos[key]) continue
    const image = sources[key]
    if (
      !image ||
      !terms[image.license] ||
      !image.credit ||
      !image.source.startsWith('https://commons.wikimedia.org/wiki/File:')
    )
      throw Error('Missing photo credit for ' + key)
    photos[key] = {
      ...image,
      terms: terms[image.license],
      src: webp(join(base, image.file)).src,
    }
  }
  frames.push({
    id,
    region,
    title,
    guide,
    refs,
    view,
    a,
    b,
    stats,
    peninsula:peninsula[id],
    byway: byways[id],
    block: streetStarts[id],
    coffee: coffeeStarts[id],
    waterfront:
      view[0] === 'wharf'
        ? region === 'Santa Cruz'
          ? 'cruz'
          : 'pismo'
        : undefined,
    spot: portSpots[id],
    anchor: anchor(view[1]),
  })
}
if (selection.length && frames.length !== selection.length)
  throw Error('Incomplete camera selection')
if (!selection.length) frames.sort((a, b) => (a.anchor ? a.view[1] : 0) - (b.anchor ? b.view[1] : 0))
if (!frames.length)
  throw Error(
    'No matching captures. Run lab/benchmarks/capture.mjs for both previous and current.',
  )
const fontDir = join(base, '../../node_modules/@fontsource/barlow')
const fonts = ['500-normal', '700-normal', '900-italic']
  .map((spec) => {
    const [weight, style] = spec.split('-')
    const data = readFileSync(
      join(fontDir, 'files/barlow-latin-' + spec + '.woff2'),
    ).toString('base64')
    return (
      '@font-face{font-family:Barlow;font-weight:' +
      weight +
      ';font-style:' +
      style +
      ';src:url(data:font/woff2;base64,' +
      data +
      ') format("woff2")}'
    )
  })
  .join('')
const compass =
  'data:image/svg+xml;base64,' +
  readFileSync(join(base, '../../src/assets/compass.svg')).toString('base64')
const svg = (path) =>
  '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
  path +
  '</svg>'
const left = svg('<path d="m15 5-7 7 7 7"/>')
const right = svg('<path d="m9 5 7 7-7 7"/>')
const expand = svg('<path d="M15 4h5v5M15 20h5v-5M9 20H4v-5M4 9V4h5"/>')
const arrowsep = svg('<path d="m8 8-4 4 4 4m8-8 4 4-4 4"/>')

function connect(frames, photos) {
  const el = (id) => document.getElementById(id)
  const text = (id, value) => {
    el(id).textContent = value
  }
  const pad = (value) => String(value).padStart(2, '0')
  const count = (i, n) => pad(i + 1) + ' / ' + pad(n)
  const number = (n) => n.toLocaleString('en-US')
  const modes = [...document.querySelectorAll('[data-split]')]
  const dialog = el('inspect')
  let index = 0,
    refIndex = 0
  let expanded
  function divide(value) {
    value = Number(value)
    el('wipe').value = value
    el('wipe').setAttribute(
      'aria-valuetext',
      value + ' percent before and ' + (100 - value) + ' percent after',
    )
    el('compare').style.setProperty('--cut', value + '%')
    el('rule').hidden = value === 0 || value === 100
    el('oldTag').hidden = value < 23
    el('newTag').hidden = value > 77
    modes.forEach((btn) =>
      btn.setAttribute(
        'aria-pressed',
        Number(btn.dataset.split) ===
          (value === 0 || value === 100 ? value : 50),
      ),
    )
  }
  function photo(n) {
    const entries = Object.entries(frames[index].refs)
    if (!entries.length) return
    refIndex = (n + entries.length) % entries.length
    const [key, direction] = entries[refIndex]
    const ref = photos[key]
    el('photoSwitch').hidden = entries.length < 2
    text('photoCount', count(refIndex, entries.length))
    el('real').src = ref.src
    el('real').alt = ref.caption
    text('caption', ref.caption)
    text('angle', direction)
    text('credit', ref.credit)
    el('source').href = ref.source
    text('terms', ref.license)
    el('terms').href = ref.terms
    if (dialog.open) text('detailTitle', ref.caption)
  }
  function show(i, link = true) {
    index = (i + frames.length) % frames.length
    const item = frames[index]
    const [kind, where, eye, aim, hour, fov] = item.view
    const minutes = Math.round(hour * 60) % 1440
    const stamp =
      (Math.floor(minutes / 60) % 12 || 12) +
      ':' +
      pad(minutes % 60) +
      (minutes < 720 ? ' AM' : ' PM')
    const size = item.a.width + ' × ' + item.a.height
    const street = Array.isArray(where)
    const play = new URL(
      location.protocol === 'file:' ? './Wanderlust.html' : './',
      location.href,
    )
    // The player enters through a public game start, never the lab camera.
    // Districts open by the district café and piers on the pedestrian deck.
    const pier = {smWheel:'wheel',smCustard:'custard',smDeck:'trail',smPark:'park'}[item.id]
    const bayPier={sfPier:'arrival',sfDocks:'lions',sfCarousel:'carousel',sfOven:'bread'}[item.id]
    const cityWalk={sfCrab:'wharf',sfSquare:'square',sfHyde:'hyde',sfField:'drive',sfBasin:'drive'}[item.id]
    const page={deweyGate:'home',berkeley:'patio',grant:'grant',columbus:'columbus',crooked:'gardens',bush:'hotel'}[item.id]
    if(page){play.searchParams.set('journey',page)} else if(item.id==='sfArch'){
      play.searchParams.set('gate','1')
    } else if(cityWalk){
      play.searchParams.set('bayside',cityWalk)
      play.searchParams.set('hour',hour)
    } else if(bayPier){
      play.searchParams.set('pier39',bayPier)
      play.searchParams.set('hour',hour)
    } else if(pier){
      play.searchParams.set('pierday',pier)
      play.searchParams.set('hour',hour)
    } else if (street) {
      play.searchParams.set('district', kind)
      if (hour < 12) play.searchParams.set('light', 'morning')
    } else if (kind === 'pier') {
      play.searchParams.set('dream', '1')
    } else {
      if(item.peninsula)play.searchParams.set('monterey',item.peninsula)
      else if(item.byway) play.searchParams.set('westcliff',item.byway)
      else if (item.waterfront) {
        play.searchParams.set('waterfront', item.waterfront)
        if (item.spot) play.searchParams.set('spot', item.spot)
        if (['pismoGate', 'pismoWalk', 'cruzPacific'].includes(item.id))
          play.searchParams.set('approach', '1')
      } else if (item.coffee) play.searchParams.set('coffee', item.coffee)
      else if (item.block) play.searchParams.set('block', item.block)
      else play.searchParams.set('mile', (where / 1609.344).toFixed(5))
      play.searchParams.set('hour', hour)
    }
    el('game').href = play.href
    el('game').lastChild.textContent = street
      ? ' Visit district'
      : kind === 'pier'
        ? ' Walk the pier'
        : item.peninsula ? ' Visit Monterey Bay' : item.byway ? ' Visit West Cliff' : item.waterfront
          ? ' Visit waterfront'
          : item.coffee
            ? ' Visit café'
            : item.block
              ? ' Drive this street'
              : ' Drive this mile'
    const locationText = item.peninsula?'Monterey Peninsula':item.byway ? 'West Cliff Drive' : street
      ? 'Street grid'
      : 'Mile ' + (where / 1609.344).toFixed(1)
    text('region', item.region)
    text('title', item.title)
    document.title = item.title + ' · Wanderlust Realism Lab'
    text('meta', [locationText, stamp, fov + '° FOV'].join('  ·  '))
    text('guide', item.guide)
    text('count', count(index, frames.length))
    el('picker').value = item.id
    const same = item.a.src === item.b.src
    el('unchanged').hidden = !same
    el('compare').style.aspectRatio = item.a.width + ' / ' + item.a.height
    el('compare').style.setProperty('--ratio', item.a.width / item.a.height)
    for (const [id, side] of [
      ['before', item.a],
      ['after', item.b],
    ]) {
      el(id).src = side.src
      el(id).alt = item.title + ' · ' + id
    }
    text('counts', size + ' px')
    el('survey').hidden = street || location.protocol === 'file:'
    if (!street) el('survey').href = './coast.html?station=' + where
    text(
      'camera',
      (street
        ? item.region + ' grid ' + where.slice(0, 2).join(', ')
        : 'Route station ' +
          number(where) +
          ' m  ·  Road anchor ' +
          item.anchor) +
        '  ·  ' +
        kind +
        ' camera  ·  Eye [' +
        eye.join(', ') +
        ']  ·  Aim [' +
        aim.join(', ') +
        ']',
    )
    const rows = el('metrics')
    rows.replaceChildren()
    item.stats.forEach(({ calls, triangles }, k) => {
      const side = k ? item.b : item.a
      const row = rows.insertRow()
      for (const value of [
        k ? 'After' : 'Before',
        number(calls),
        number(triangles),
        number(Math.round(side.bytes / 1024)) + ' KiB',
      ])
        row.insertCell().textContent = value
    })
    const hasRefs = Object.keys(item.refs).length > 0
    el('place').hidden = !hasRefs
    el('viewer').classList.toggle('solo', !hasRefs)
    if (hasRefs) photo(0)
    const strip = el('rail')
    Array.from(strip.children).forEach((thumb, j) =>
      thumb.setAttribute('aria-current', String(j === index)),
    )
    const active = strip.children[index]
    strip.scrollLeft =
      active.offsetLeft - (strip.clientWidth - active.offsetWidth) / 2
    if (link && location.hash.slice(1) !== item.id) {
      try {
        history.replaceState(null, '', '#' + item.id)
      } catch {
        location.hash = item.id
      }
    }
  }
  function fromLink() {
    const query = new URLSearchParams(location.search)
    const id = location.hash.slice(1) || query.get('view')
    show(
      Math.max(
        0,
        frames.findIndex((f) => f.id === id),
      ),
      false,
    )
  }
  function expand(id) {
    expanded = el(id)
    text('detailTitle', id === 'compare' ? frames[index].title : el('real').alt)
    el('large').append(expanded)
    dialog.showModal()
    if (id === 'compare') el('wipe').focus()
  }
  dialog.onclose = () => {
    el(expanded.id + 'Mount').append(expanded)
    el('zoom' + expanded.id).focus({ preventScroll: true })
    expanded = null
  }
  el('close').onclick = () => dialog.close()
  dialog.onclick = (e) => {
    if (e.target === dialog) dialog.close()
  }
  el('zoomcompare').onclick = () => expand('compare')
  el('zoomreference').onclick = () => expand('reference')
  el('reference').onclick = () => {
    if (!dialog.open) expand('reference')
  }
  el('wipe').oninput = (e) => divide(e.target.value)
  modes.forEach((btn) => (btn.onclick = () => divide(btn.dataset.split)))
  el('back').onclick = () => show(index - 1)
  el('next').onclick = () => show(index + 1)
  el('prevPhoto').onclick = () => photo(refIndex - 1)
  el('nextPhoto').onclick = () => photo(refIndex + 1)
  el('picker').onchange = (e) => show(e.target.selectedIndex)
  document.addEventListener('keydown', (e) => {
    if (e.metaKey || e.ctrlKey || e.altKey || e.target.matches('input,select'))
      return
    if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return
    const step = e.key === 'ArrowRight' ? 1 : -1
    if (dialog.open && expanded.id === 'compare') return
    e.preventDefault()
    if (dialog.open || el('photoSwitch').contains(e.target))
      photo(refIndex + step)
    else show(index + step)
  })
  window.addEventListener('hashchange', () => {
    if (dialog.open) dialog.close()
    fromLink()
  })
  frames.forEach(({ id, b, region, title }, i) => {
    const label = region + ' · ' + title
    el('picker').add(new Option(label, id))
    const thumb = document.createElement('button')
    const img = document.createElement('img')
    img.alt = ''
    img.src = b.src
    img.loading = 'lazy'
    thumb.setAttribute('aria-label', label)
    thumb.onclick = () => show(i)
    const titleNode = document.createElement('span')
    titleNode.textContent = title
    thumb.append(img, titleNode)
    el('rail').append(thumb)
  })
  el('nav').hidden = frames.length === 1
  el('film').hidden = frames.length === 1
  divide(50)
  fromLink()
}

const styles = `
:root{color-scheme:dark;--sand:#faf5e8;--grey:#b3c0c4;--sea:#101b21;--line:#344249;--sun:#ffcf76;--gold:#ffbf56}
*{box-sizing:border-box}
[hidden]{display:none!important}
body{margin:0;background:#0d171c;color:var(--sand);font:500 16px/1.4 Barlow,system-ui,sans-serif}
body:has(dialog[open]){overflow:hidden}
main{width:min(94%,1650px);margin:auto;padding:0 0 32px}
h1,p,figure{margin:0}
svg{width:19px;height:19px;flex-shrink:0}
a{color:var(--sun);text-underline-offset:3px}
button,select,.go{cursor:pointer;color:inherit;font:inherit;border:1px solid var(--line);background:var(--sea);border-radius:7px;min-height:36px}
button,.go{display:inline-flex;align-items:center;justify-content:center;gap:6px;padding:0 9px}
button:hover,select:hover,.go:hover{background:#25353b;border-color:#526268}
a:hover{color:white}
:focus-visible{outline:3px solid var(--sun);outline-offset:2px}
header,.row,.cluster,.bar,.brand,.swap,.mode{display:flex;align-items:center;gap:10px}
.row,header,.bar{justify-content:space-between}
header{height:72px;border-bottom:1px solid var(--line)}
.brand{font-weight:900;font-style:italic;letter-spacing:-.025em;font-size:23px}
.brand img{width:37px;height:37px}
.brand small{border-left:1px solid var(--line);padding-left:18px;margin-left:10px;color:var(--grey)}
.go{font-size:14px;text-decoration:none;padding:0 14px;font-weight:700}
.go svg{width:15px}
small,.tag,.bar>span{font:700 12px/1.35 Barlow,sans-serif;color:var(--grey);text-transform:uppercase;letter-spacing:.14em}
.intro{padding:24px 0 19px;align-items:flex-end;gap:16px}
.context{display:flex;align-items:center;column-gap:14px;flex-wrap:wrap;row-gap:4px}
#region{color:var(--sun);display:inline-flex;align-items:center;gap:10px}
#region:before{content:"";height:2px;width:23px;background:var(--gold)}
#meta{line-height:1.2;font-size:14px;color:var(--grey);font-variant-numeric:tabular-nums;white-space:pre}
h1{font:normal clamp(34px,3.5vw,56px)/1.09 Georgia,serif;letter-spacing:-.037em;margin-top:6px}
#nav{flex-shrink:0}
select{max-width:28vw;min-height:40px;padding:0 9px;font-weight:500;font-size:15px;min-width:0;text-overflow:ellipsis}
#count,#photoCount,#counts{font-variant-numeric:tabular-nums;font-size:14px;color:var(--grey);white-space:nowrap}
#count{margin:0 6px}
#nav button{width:40px;height:40px}
#viewer{display:grid;grid-template-columns:minmax(0,2.1fr) minmax(310px,1fr);column-gap:clamp(18px,2vw,32px);--photo-height:clamp(210px,21vw,367px)}
#viewer.solo{display:block;max-width:1070px;margin:auto}
.bar{min-height:52px;border-top:1px solid var(--line)}
.bar>span{color:var(--sand)}
.mode,.swap{gap:0}
.mode button,.swap button{min-height:32px;font-size:14px;font-weight:700;padding:0 12px;border-radius:0}
.mode button:first-child,.swap button:first-child{border-radius:6px 0 0 6px}
.mode button+button,.swap button+button{border-left:0}
.mode button:last-child,.swap button:last-child{border-radius:0 6px 6px 0}
.mode button[aria-pressed=true]{background:var(--sun);color:#17212a;border-color:var(--sun)}
.bar .zoom,.swap button{width:34px;min-height:32px;padding:0}
#photoSwitch{gap:8px}
#compare,#reference{position:relative;overflow:hidden;user-select:none;background:#070e13;border-radius:9px}
#compare{width:100%;aspect-ratio:16/9;isolation:isolate}
#compare img,#reference img{display:block;width:100%;height:100%;object-fit:contain}
#compare img,#rule,.tag,#wipe{position:absolute}
#compare img,#wipe{inset:0}
#before{clip-path:inset(0 calc(100% - var(--cut)) 0 0)}
.tag{color:white;top:14px;left:14px;background:#0c141fca;padding:5px 10px;font-size:11px;border-radius:4px;letter-spacing:.12em}
#newTag{left:auto;right:14px}
#rule{top:0;bottom:0;width:2px;background:#fff;box-shadow:0 0 3px #0006;left:var(--cut);transform:translateX(-50%)}
#rule svg{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);width:44px;height:44px;background:var(--sun);padding:7px;color:var(--sea);border-radius:50%;box-shadow:0 2px 14px #0006}
#wipe{opacity:0;cursor:ew-resize;touch-action:pan-y;width:100%;height:100%;margin:0;appearance:none;background:none}
#wipe::-webkit-slider-thumb{appearance:none;width:1px;height:100%}
#wipe::-moz-range-thumb{border:0;width:1px;height:100%}
#compare:has(:focus-visible){outline:3px solid var(--sun);outline-offset:3px}
#reference{height:var(--photo-height);cursor:zoom-in}
#reference:after{content:"";position:absolute;inset:0;box-shadow:inset 0 0 0 1px #fff1;border-radius:inherit}
#guide,#caption{font-size:clamp(16px,1.1vw,18px);padding-top:13px}
#guide{max-width:76ch}
#angle{font-size:15px;color:var(--grey);padding-top:6px}
#unchanged{color:var(--sun);margin-top:8px}
.credit,.help,details,#camera{color:var(--grey);font-size:14px}
.credit{padding-top:10px}
.credit a{white-space:nowrap}
.help{padding-top:9px}
#film .help{padding:0}
#viewer section,#place{min-width:0}
#camera{overflow-wrap:anywhere}
#film,details{border-top:1px solid var(--line);margin-top:22px;padding-top:14px}
#film .row{margin-bottom:10px}
#rail{display:flex;gap:11px;position:relative;overflow-x:auto;scrollbar-width:thin;scrollbar-color:#56656a transparent;padding:3px 3px 10px}
#rail button{flex:none;width:clamp(140px,11.3vw,185px);padding:3px;display:block;text-align:left;overflow:hidden;border:1px solid transparent;background:transparent}
#rail button:hover{background:#25353b}
#rail button[aria-current=true]{border-color:var(--gold);color:var(--sun)}
#rail img{display:block;width:100%;aspect-ratio:16/9;object-fit:cover;border-radius:4px}
#rail span{display:block;padding:4px 3px;font-size:14px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
summary{cursor:pointer;font-weight:700;color:var(--sand)}
summary span{margin-left:10px;font-weight:500}
details p{margin:10px 0}
table{border-collapse:collapse;width:min(610px,100%);font-variant-numeric:tabular-nums}
th,td{text-align:right;padding:6px;border-bottom:1px solid var(--line)}
th:first-child,td:first-child{text-align:left}
dialog{margin:auto;border:0;background:transparent;max-width:100vw;max-height:100dvh;width:100%;color:var(--sand);padding:12px}
dialog::backdrop{background:rgb(5 11 14/.98)}
dialog .row{max-width:1400px;margin:0 auto 10px}
#detailTitle{font-size:16px;line-height:1.2}
#large #compare{width:min(100%,calc((100dvh - 110px) * var(--ratio)));margin:auto}
#large #reference{height:calc(100dvh - 120px);cursor:default;background:none}
#large #reference:after{display:none}
@media (pointer:coarse){.bar .zoom,.mode button,.swap button{min-height:39px}.swap button,.bar .zoom{width:39px}#film .help{display:none}}
@media(max-width:930px){
main{width:min(94%,800px)}
.intro{align-items:start;flex-direction:column;gap:15px;padding:17px 0}
#nav{width:100%;gap:8px}
select{flex:1;max-width:none;font-size:16px}
#viewer{display:block}
#place{margin-top:20px}
#reference{height:min(65vw,420px)}
}
@media(max-width:570px){
main{width:100%;padding:0 14px 24px}
header{height:59px}
.brand{font-size:18px;gap:6px}
.brand img{width:31px;height:31px}
.brand small,#count,#film .row span{display:none}
.go{padding:0 8px;font-size:13px}
.bar>span{font-size:11px;letter-spacing:.09em}
.mode button{font-size:13px;padding:0 9px}
.bar,.bar .cluster{gap:6px}
.tag{top:7px;left:7px;padding:3px 6px;font-size:9px}
#newTag{right:7px}
#rule svg{width:34px;height:34px}
#rail button{width:124px}
#meta{font-size:13px}
#nav button{width:37px}
#detailTitle{font-size:14px}
}
@media(max-width:380px){
.mode button{padding:0 7px}
.bar>span{letter-spacing:.03em}
#photoCount{font-size:12px}
.brand{font-size:16px}
}
`

const scriptValue = (data) => JSON.stringify(data).replaceAll('<', '\\u003c')
const html = `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>California comparisons · Wanderlust Realism Lab</title>
<meta name="theme-color" content="#0d171c">
<link rel="icon" href="${compass}">
<style>${fonts}${styles}</style>
<script type="text/plain" id="barlow-license">${readFileSync(join(fontDir, 'LICENSE'), 'utf8')}</script>
</head>
<body>
<main>
<header>
  <div class="brand"><img src="${compass}" alt="">WANDERLUST <small>Realism Lab</small></div>
  <a class="go" id="game" href="./index.html">${left} Back to game</a>
</header>
<noscript>Enable JavaScript to compare the game captures and photographs.</noscript>
<section class="intro row" aria-label="Scene">
  <div aria-live="polite" aria-atomic="true">
    <div class="context"><small id="region">California</small><span id="meta"></span></div>
    <h1 id="title">Coastal comparisons</h1>
  </div>
  <nav class="cluster" id="nav" aria-label="Choose a camera">
    <select aria-label="Jump to a view" id="picker"></select>
    <span id="count"></span>
    <button id="back" aria-label="Previous view" title="Previous view">${left}</button>
    <button id="next" aria-label="Next view" title="Next view">${right}</button>
  </nav>
</section>
<div id="viewer">
  <section aria-label="Game comparison">
    <div class="bar">
      <span>In game</span>
      <div class="cluster">
        <div class="mode" role="group" aria-label="Comparison mode">
          <button data-split="100">Before</button>
          <button data-split="50">Split</button>
          <button data-split="0">After</button>
        </div>
        <button class="zoom" id="zoomcompare" aria-label="Expand comparison" title="Expand comparison">${expand}</button>
      </div>
    </div>
    <div id="compareMount">
      <div id="compare">
        <img id="after" draggable="false" alt="Current frame">
        <img id="before" draggable="false" alt="Previous frame">
        <span id="oldTag" class="tag">Before</span><span id="newTag" class="tag">After</span>
        <div id="rule">${arrowsep}</div>
        <input type="range" min="0" max="100" value="50" id="wipe" aria-label="Reveal the previous frame from the left">
      </div>
    </div>
    <p id="guide"></p>
    <p class="help">Drag across the scene or focus the divider and use the arrow keys.</p>
    <p id="unchanged" hidden>These two captures are identical.</p>
  </section>
  <figure id="place">
    <div class="bar">
      <span>Photograph</span>
      <div class="cluster">
        <div id="photoSwitch" class="cluster"><span id="photoCount"></span>
          <div class="swap">
            <button id="prevPhoto" aria-label="Previous photograph" title="Previous photograph">${left}</button>
            <button id="nextPhoto" aria-label="Next photograph" title="Next photograph">${right}</button>
          </div>
        </div>
        <button class="zoom" id="zoomreference" aria-label="Expand photograph" title="Expand photograph">${expand}</button>
      </div>
    </div>
    <div id="referenceMount"><div id="reference"><img id="real" alt="Reference photograph"></div></div>
    <figcaption aria-live="polite" aria-atomic="true">
      <p id="caption"></p>
      <p id="angle"></p>
      <p class="credit"><span id="credit"></span> · <a id="terms" target="_blank" rel="noopener"></a> · <a id="source" target="_blank" rel="noopener">Wikimedia Commons ↗</a> · Resized WebP</p>
    </figcaption>
  </figure>
</div>
<p><a href="./coverage.html">See coverage along the California route ↗</a></p>
<nav id="film" aria-label="All paired views">
  <div class="row"><small>${frames.length} matched views</small><span class="help">← &nbsp; → &nbsp; Browse views</span></div>
  <div id="rail"></div>
</nav>
<details>
  <summary>Camera &amp; render data <span id="counts"></span></summary>
  <p id="camera"></p>
  <table>
    <thead><tr><th>Frame</th><th>Draw calls</th><th>Triangles</th><th>WebP</th></tr></thead>
    <tbody id="metrics"></tbody>
  </table>
  <p>Both game frames use the same camera settings. Render counts describe one captured frame. Actual playback speed depends on the device.</p>
  <p><a id="survey" href="./coast.html">Open this station in the coastal survey ↗</a></p>
</details>
</main>
<dialog id="inspect" aria-labelledby="detailTitle">
  <div class="row">
    <p id="detailTitle"></p>
    <button id="close" aria-label="Close expanded view" title="Close (Esc)">${svg('<path d="m6 6 12 12M6 18 18 6"/>')}</button>
  </div>
  <div id="large"></div>
</dialog>
<script>(${connect.toString()})(${scriptValue(frames)},${scriptValue(photos)})</script>
</body></html>`
mkdirSync(dirname(target), { recursive: true })
writeFileSync(target, html)
if (!selection.length) writeCoverage(target,frames,route.at(-1)[2])
console.log(
  'Wrote',
  target,
  frames.length,
  'matched pairs,',
  Object.keys(photos).length,
  'photographs,',
  (Buffer.byteLength(html) / 1048576).toFixed(2),
  'MiB',
)
