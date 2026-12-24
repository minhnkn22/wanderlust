# Where the work stands

- **Works:** Vinhomes Ocean Park from map data, 3.3 by 2.5 km: streets, fronts, water, planting, furniture, people, traffic with taxis and buses, a car to get into that also drives to six places by itself. `sh tools/all.sh`
  makes all of it from `sources/` (5 minutes 51 on a busy server).
- **Whose code:** the place holds data and choices. Car, screen, traffic and its drawing, buses, sounds, keys, saves, photographs, clock and rain are Atum World's. `game/place/` is one short script for each kind of thing.
- **Being made elsewhere:** the VinFast cars and scooters. As soon as `game/assets/cars/vinfast_*` or `game/assets/bikes/vinfast_*` has `body.glb.bin`, `far.glb.bin` and `sheet.json`, it drives here without a change. For the
  player's own, `cabin.glb.bin` as well. Until then a Model Y stands in at the published size of each, which looks wrong for most of them, above all the short VF 3.

## Measured, 23 December 2026, software renderer, 1280 x 720

| Street view, 9:30 | Draws before, picture + shadows | Now | Of these the level ground, before | Now |
| --- | --- | --- | --- | --- |
| Sapphire | 1,467 + 1,298 | 558 + 700 | 923 + 573 | 21 + 13 |
| Between the towers | 1,643 + 1,171 | 583 + 550 | 1,062 + 600 | 20 + 11 |
| VinUni | 962 + 1,060 | 304 + 327 | 668 + 721 | 17 + 11 |
| Hải Âu | 241 + 407 | 135 + 222 | 99 + 164 | 5 + 10 |

What is left is mostly fronts (up to 237 + 399), plants and furniture. Shadows still draw 3.6 to 7.9 million triangles, nearly all of them fronts and plants: that is the next thing to bring down.
No frame rate was ever measured on a real graphics card.

## Air

Sky, horizon and distance come from one description, `air` in `game/data/place.json`: depth 0.55, exponent 1.34, albedo 0.84, a layer of 800 m. One sees about six kilometres. The depth for December, the asymmetry and the
height are estimates. Exponent and albedo are published for Hanoi. The sky was deep blue because the engine only guessed at light that haze scatters more than once, and had haze take as much from red as from blue. The
distance was a fog that the ground part had added by itself. A grey card of 18 % in the sun shows as 129 of 255, 118 would be exact, and in the shade as 82, before 69.

## Known to be wrong or missing

- 3,257 heights are estimates, 1,241 are guesses. Street widths are worked out from measured spacing, not surveyed. No lane counts from the map.
- Twenty outlines that a machine saw and that shut main streets were taken out (`tools/corrections.py`, `REMOVE`). Nobody looked at them in a photograph, so one or the other may be a real house. 338 lanes (360 before) are still tighter than
  2.2 m between buildings, mostly alleys in the villages.
- How many drive, which cars and how they are painted is chosen, not counted.
- Number plates: sizes and colours are published, the lettering is Liberation Sans.
- Rain wets level ground, glass and paint. Fronts, plants and furniture stay dry to look at.
- Lamp posts, benches, signs and trunks stop feet and wheels. People on foot walk along the footways of the map and do not look out for them.
- Light at dusk and dawn through such haze was not compared with anything. The glow of a city in its own haze at night is missing: the sky is as black as over the country.
- None of the pictures was compared with a photograph of the place: no openly licensed one has arrived yet.

## The showcase, decided by the owner on 23 December 2026

One polished drive for a proposal to VinFast and Vingroup: the VF 7 from the Sapphire towers past TechnoPark to the salt lagoon, by day and at night with the lights on. Whatever is seen on it comes first.
The rest of the electric fleet, scooters included, goes on beside it. No petrol cars.

## Wanted later: any vehicle in the player's own colours and artwork

Asked for by the owner on 24 December 2026, not urgent, after the VF 7 and the showcase. For every vehicle, scooters and the cars of the other places included, not for one model.

- **Works:** any colour, metal and flake, and other finishes such as a roof or a seat along with it (`paints` and `also`, Atum World's `vehicles/README.md`).
- **To build, in Atum World:** a picture on the paint. No car carries texture coordinates for its body, but the paint shader knows each point in the body's own metres, so one picture for each of left, right, top, front and rear can be laid on
  from outside, across doors and panels, without making a car again. Text must not come out mirrored on the other side. It stretches where a panel turns away.
- **From afar:** first the main colour only, then a small copy of the picture in the shared far draw.
- **For the player:** one place to choose colour, second colour and artwork for whatever they drive or ride, kept in the save. A place brings its own ready designs. A picture from outside is data, checked for size and kind.
- **Proof:** a car and a scooter, one of them from another place.

## To take this over

- **VinFast fleet:** no model exists yet. Traffic and the player drive stand-ins. 465 openly licensed photographs are listed in `tools/photos/queue.txt` by model. `python3 tools/photos/get.py tools/photos/queue.txt private/photos`
  brings them slowly, with licence, author and lens data, into a folder that git ignores. `research/briefs/vehicle.md` says how one car is made, `research/vf7/` holds the VF 7's published sizes, and Atum World's `recipes/cars/vinfast_vf7` the plumbing of a draft
  whose shapes are invented. The VF 7 has 24 photographs, one of them of a left-hand-drive cabin.
- **Ocean Park against photographs:** not done. Façades, trees, lamps, pavers and colours are estimates until somebody lays them beside the pictures `ocean_park`, `vfe34` and `vinbus` in that list.
