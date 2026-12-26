# Taking this up in a session on your own computer

State of 26 December 2026, on Atum World 864cd96. Branch `claude/elegant-hamilton-imr9xt`, both here and in Atum World. [STATE.md](STATE.md) says what is measured, estimated and guessed, [the log](../DEVELOPMENT_LOG.md) how it came.

**Before a named place is built or judged:** look for photographs of that very place, and write into [research/places.json](research/places.json) where was looked, what each picture gives and what was not found. It has 26 pictures and 14 places without one, of 25 December 2026. That had not been done for the schools, and they were built after one photograph of one gate.

## What nobody has seen yet

It has never run on a real graphics card. That comes first, and it needs a Mac or a PC:

```sh
git -C ~/ocean-park checkout -- hanoi/game/data/ground  # only once, if a version before 26 December was built there
git -C ~/ocean-park pull          # or: git clone --depth 1 --branch claude/elegant-hamilton-imr9xt https://github.com/minhnkn22/wanderlust.git ~/ocean-park
cd ~/ocean-park/hanoi
sh tools/try.sh numbers           # builds the place the first time, then two minutes of measuring, into numbers.txt
sh tools/try.sh pictures          # the 13 views of the showcase drive, into pictures/
sh tools/try.sh                   # drive it yourself. ? lists every key
sh tools/try.sh browser           # played here, seen in a browser elsewhere over Tailscale
```

Look for: frames a second in each view and the slowest frames, jerks in the first minute, whether the first start hangs (then start again), whether the picture is soft (`--every-line` in README.md), leaves that flicker from afar.

`pictures` was only tried up to the point where a graphics card is needed. `browser` was tried twice: 30 pictures a second without drawing, and a few real pictures from a software renderer, which came through whole.

## What the owner said last

Light and vegetation were not at Malibu's level on 24 December. Since then all three causes were worked on, and the owner has not seen the result yet:

- **Light:** light and shade that near things throw at each other, field shade for plants, furniture and people, and leaves that no longer glow inside a crown. It comes with Atum World, in full and middle quality. What it costs on a real graphics card nobody knows: `finish.depth = "light"` in `place/finish.gd`, before `sky()`, leaves it out.
- **Plants:** nineteen kinds from Atum World's `assets/plants/street`, thirteen of them out of free scans. None is of the species that stands here.
- **Places for plants:** the strip with a high kerb, a low hedge, ground cover and palms without a stem, three kinds of trees mixed in the rows at Hải Âu 3, 10 and 15, in pits with poles.

- **Shops:** cafés, restaurants, hairdressers and doctors have whole rooms behind the pane, all shops something over their heads, and lit letters burn by day.
- **What seemed to float:** cars by night and from behind, scooters at a kerb, lamp posts and trunks. Each has its dark on whatever ground is there, road, kerb or slabs, and scooters stand on their wheels. Trunks had been drawn inside out.
- **Parked cars** stand where photographs show them, by kind of street: `research/parking.json`. In 301 streets they stand along one kerb on the road, and traffic moves over.

Known to be weaker still: white walls are a little dark beside the road under a closed sky, the piers of school gates look like raw concrete, the deep part of the lagoon is paler than on its photograph, huts there throw no shadow at 17:00, and of the streets with cars on the road only San Hô was held against a photograph.

## Given back to Atum World on 25 December

`tools/try.sh` with everything it does, the frame rates, the checks `water` and `stands`, room for a bus beside parked cars, and the light measurement had been written for this place. They are Atum World's now, and this place uses them from there. The commands above are the same.

- After a pull `sh tools/try.sh` finds that there is something new and makes the place again, ten minutes and the packing. This was tried from the state of the evening before. Saved drives stay.
- What is different here from other places stands in `try.json`: versions of Python packages, ports, buttons for a phone.
- Ten gates in the old villages had stood a kerb too low. The check `stands` found them, and Atum World's finish sets them right.

## What lies elsewhere

- Atum World's backup branch `claude/elegant-hamilton-imr9xt-unfinished` has the folder `workbench`: scenes and scripts that measure light, cars, costs and walks, what was tried and did not work, and what is open for each vehicle. This repository's branch of that name keeps older states of Ocean Park and nothing that is still needed.
- **Five cars can not be built again from Git alone:** Defender, Porsche 930, Volvo S90, VW T1 and Wrangler start from other people's models (CC BY 4.0) that are not kept anywhere here. Their `recipe.json` in Atum World has address and checksum. The finished cars are in Git.

## In what order to go on

1. Numbers and pictures from a real graphics card.
2. What the owner says of light and plants now, beside Malibu and beside photographs from the same places.
3. Into Atum World, by data and without names of this place: strips, tree pits and mixed rows of tools/green.py, kerb, poles and bus bays of tools/furniture.py.
4. An independent review of both pull requests, and Malibu, Bixby and Saigon tried on this engine, before anything is merged.

Wanted from whoever is there: photographs of San Hô and of the tree avenue at the Sapphire towers from the street, TechnoPark by day, the lagoon by night, the kindergarten's edge and the school gates from the street, and the insides of VF 6, VF 9 and VF e34.

## What was begun and is not built

The owner stopped new work on 26 December so that all of it could be saved. Nothing below is started. Addresses of the photographs are in [research/places.json](research/places.json), the cameras for ours beside them in [research/beside.json](research/beside.json).

**Primary Vinschool** (`way/1222468000`). It has four storeys, taupe panels, the canopy with its letters and four trees in the court. Missing, by the photograph of the gate:

- At the front corner of the wing on the right a taupe portal, some three storeys high, before a tall glazed bay. The canopy and its columns are in `game/data/landmarks.json`, `vinschool canopy` and the two rows after it: a portal can be made there too.
- A gatehouse at the right of the gate, white, with emblem and name on its street side. Ours has the name on the wall at the left: `over.grounds.named` in `game/data/finish.json`.
- The piers of the gate look like concrete and should be painted plaster. Their roughness, 0.88, is written into the engine's `roadside/grounds.gd` (`pier`), and `ware.gdshader` gives everything over 0.8 a grain. It wants a key in the look of the edge, in Atum World.
- Louvres on the white piers of the court. The middle wing has bands of windows from column to column and glass at the ground, ours has the piers of the other wings. Its columns are darker than ours.
- The beach at 17:00: huts and loungers throw no shadow. Perhaps the houses behind stand in the sun, nobody has checked.

**Vinschool kindergarten** (`way/1222468011` and `way/1222468024`, heights 14.5 and 16.0 m estimated from a raster). It wears the primary school's front, which is wrong. The photograph shows three storeys, white, with upright panels between the windows from floor to floor, in no even order: pale blue #a3c6d1, taupe #bc9f95, mint #93ccb0, and grey #b5aaa0 as a band over windows. White frames, each window with a railing of upright bars before its lowest third. In the middle white slats over two storeys, below them a black steel canopy on the whole width of the entrance, TRƯỜNG MẦM NON VINSCHOOL in blue on the roof's edge, glass at the ground. The colours are as photographed under a pale sky. It wants a style of its own in `game/data/fronts.json` and a line in `tools/fronts.py`, which today gives every name with Vinschool the same style. Three storeys belong into `SEEN` in `tools/corrections.py`, as for the primary school. That program needs the network, so put the same row into `sources/ocean-park/changes.json` and `counted.json`.

**Streets of villas and rows** at Sao Biển and Ngọc Trai, as rules by quarter and by kind (detached, paired, row, shophouse), each held against one photograph: a low white wall with rendered piers, black bars, gates of two leaves for each plot, one round tree with a full crown before each house, grass or a hedge at the foot of the wall, black lantern posts with two arms. Fence and gate exist as a maker in Atum World's `roadside/grounds.gd`: the plot of a villa is one more kind there, not a second maker.

**Salt lagoon:** the row of low posts with ropes at the water (which shore has them is not known), clumps of canna some 1.2 m high at the lawn (a new kind for Atum World's `tools/planting`), rings and a flared foot on the coconuts' trunks. The shelf is a little too green, and the deep part paler than in the photograph.

**What the palms cost:** since 26 December they keep open leaves from a street away. Counted with 24 pairs of leaflets, before they were cut to 20, they are 8 percent of all triangles on the beach (5 before), 7 from the air over the lagoon (3) and 16 on the street with the most palms (7), shadows included. What that is in milliseconds nobody has measured.

**Pools of Ngọc Trai:** round, a pale rim, brown paving, a clipped hedge.

**The old village's lane** is 2 m of road between walls, so nothing fits on the ground. It wants things on the walls, cables, washing, meters, and people walking. As a rule, not as one set piece.

**Smaller:** cloth of the cafés' parasols is grainy, manholes are large, streets in San Hô have no dashed line in the middle, and Brighton College's sign stands on brick in the photograph and on white in ours.

## Places without a picture, and what needs an open host

The list is `not_found` and `not_searched` in [research/places.json](research/places.json). `cdn.onehousing.vn` (San Hô from the street, playgrounds) and `thedeweyschools.edu.vn` refused the machine this was made on. On your own computer a browser opens them. Vinhomes's own site and Pexels refuse programs: look with your eyes, do not get round it. Every address marked `not tried` is just that.

## Our picture beside the photograph

`tools/beside.py` says how. It writes the cameras for the game, tells which photographs are wanted and where to save them, puts photograph and ours side by side, and reads colours out of a box. The photographs stay in `private/`, which Git does not see. Judge at the hour of the photograph: a white wall in the evening sun is no measure for one in the morning.

## Rules worth knowing first

- Change the engine in Atum World, never the copy in `game/addons` and `atum/`: `engine.py` refuses a copy that was changed. `python3 engine.py candidate CLONE COMMIT claude/elegant-hamilton-imr9xt` pins another state.
- After a change of plants or furniture: `python tools/furniture.py --check`, with the Python in `build/venv`. It tells what has become fewer and which strip has no lamps.
- Before a push: the checks, `python3 atum/tools/play/check.py tests/checks.json --together 2`. And `python3 tests/papers.py`: no file may name a folder of your computer.
- Photographs of others stay out of git. Their addresses are in `research/`.
