# How the data in this folder was made

Nothing in here travels with the game: `tools/story_web.py` leaves `make/` out.

- `route.py` writes `data/route.json`: the road from the corners of the game's own sections (`game/data/through`), the coast from Natural Earth 1:10m land (public domain, https://www.naturalearthdata.com), cropped and simplified, and the places of the stops from `sources/through/stops.json` and `game/data/venues`.
- `places.py` holds the text of every place in the trip guide, and with `photos.py` fetches the pictures from Wikimedia Commons, checks maker and licence there and writes `data/places.json`, `guide/*.webp` and `guide/SOURCES.md`.
