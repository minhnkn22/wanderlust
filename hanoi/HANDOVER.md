# Taking this up in a session on your own computer

State of 25 December 2026, on Atum World 7e50db9. Branch `claude/elegant-hamilton-imr9xt`, both here and in Atum World. [STATE.md](STATE.md) says what is measured, estimated and guessed, [the log](../DEVELOPMENT_LOG.md) how it came.

## What nobody has seen yet

It has never run on a real graphics card. That comes first, and it needs a Mac or a PC:

```sh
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

Known to be weaker still: white walls are a little dark beside the road under a closed sky, benches, booths and gates have no dark at their feet, and of the streets with cars on the road only San Hô was held against a photograph.

## Given back to Atum World on 25 December

`tools/try.sh` with everything it does, the frame rates, the checks `water` and `stands`, room for a bus beside parked cars, and the light measurement had been written for this place. They are Atum World's now, and this place uses them from there. The commands above are the same.

- After a pull `sh tools/try.sh` finds that there is something new and makes the place again, ten minutes and the packing. This was tried from the state of the evening before. Saved drives stay.
- What is different here from other places stands in `try.json`: versions of Python packages, ports, buttons for a phone.
- Ten gates in the old villages had stood a kerb too low. The check `stands` found them, and Atum World's finish sets them right.

## In what order to go on

1. Numbers and pictures from a real graphics card.
2. What the owner says of light and plants now, beside Malibu and beside photographs from the same places.
3. Into Atum World, by data and without names of this place: strips, tree pits and mixed rows of tools/green.py, kerb, poles and bus bays of tools/furniture.py.
4. An independent review of both pull requests, and Malibu, Bixby and Saigon tried on this engine, before anything is merged.

Wanted from whoever is there: photographs of San Hô and of the tree avenue at the Sapphire towers from the street, TechnoPark and the lagoon by day, the lagoon by night, and the insides of VF 6, VF 9 and VF e34.

## Rules worth knowing first

- Change the engine in Atum World, never the copy in `game/addons` and `atum/`: `engine.py` refuses a copy that was changed. `python3 engine.py candidate CLONE COMMIT claude/elegant-hamilton-imr9xt` pins another state.
- After a change of plants or furniture: `python tools/furniture.py --check`, with the Python in `build/venv`. It tells what has become fewer and which strip has no lamps.
- Before a push: the checks, `python3 atum/tools/play/check.py tests/checks.json --together 2`.
- Photographs of others stay out of git. Their addresses are in `research/`.
