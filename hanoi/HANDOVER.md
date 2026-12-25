# Taking this up in a session on your own computer

State of 25 December 2026, on Atum World 1876ab2. Branch `claude/elegant-hamilton-imr9xt`, both here and in Atum World. [STATE.md](STATE.md) says what is measured, estimated and guessed, [the log](../DEVELOPMENT_LOG.md) how it came.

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

Light and vegetation are not at Malibu's level. That is right, and the reasons were found in the code:

- **Light:** sky, sun and tone curve are shared. Contact shade (SSAO), light between near surfaces (SSIL), and shade for plants, furniture and people were never switched on here nor in the starter. On a Saigon street they help, modestly. The leaf shader lets about twice too much sky into a crown and five times too much light through leaves that face up. Being mended in Atum World.
- **Plants:** Malibu's are cut from Poly Haven's scans. Ten of the 15 kinds here wear one and the same leaf. A tool that makes plants out of free scans is being written in Atum World's `tools/planting`.
- **Places for plants:** strips with ground cover, a low yellow-green hedge and stemless fan palms, trees of several kinds in one row, pits with poles, a high kerb.

These three are unfinished and not in this branch. As far as they had come they lie on `claude/elegant-hamilton-imr9xt-unfinished`: here the places for plants, in Atum World the scanned turf, eighteen kinds of plants and the light as far as it had come. It is a copy for safety: nothing there has passed the checks as a whole.

## Given back to Atum World on 25 December

`tools/try.sh` with everything it does, the frame rates, the checks `water` and `stands`, room for a bus beside parked cars, and the light measurement had been written for this place. They are Atum World's now, and this place uses them from there. The commands above are the same.

- After a pull `sh tools/try.sh` finds that there is something new and makes the place again, ten minutes and the packing. This was tried from the state of the evening before. Saved drives stay.
- What is different here from other places stands in `try.json`: versions of Python packages, ports, buttons for a phone.
- Ten gates in the old villages had stood a kerb too low. The check `stands` found them, and Atum World's finish sets them right.

## In what order to go on

1. Numbers and pictures from a real graphics card.
2. The three above, compared with Malibu and with photographs from the same places.
3. Exposure under a closed sky, windows by day (four times too light) and the shadow below cars, measured again after the light is in.
4. An independent review of both pull requests, and Malibu, Bixby and Saigon tried on this engine, before anything is merged.

Wanted from whoever is there: photographs of San Hô and of the tree avenue at the Sapphire towers from the street, TechnoPark and the lagoon by day, the lagoon by night, and the insides of VF 6, VF 9 and VF e34.

## Rules worth knowing first

- Change the engine in Atum World, never the copy in `game/addons` and `atum/`: `engine.py` refuses a copy that was changed. `python3 engine.py candidate CLONE COMMIT claude/elegant-hamilton-imr9xt` pins another state.
- Before a push: the checks, `python3 atum/tools/play/check.py tests/checks.json --together 2`.
- Photographs of others stay out of git. Their addresses are in `research/`.
