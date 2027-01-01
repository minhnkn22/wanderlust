# The car's screen and the trip guide

A layer of plain ES modules over the game's canvas: no framework, no build step, nothing from another server at the start.
`tools/story_web.py` copies this folder into a page (without `make/`), lays `sources/words/words.json` beside it as
`words.json`, and adds a few lines that load `layer.js` once the game tells its state.

| File | What it does |
| --- | --- |
| `layer.js` | The entry: looks at the game's state four times a second, owns the keys, the tabs on the edge and `window.wanderlustScreen` |
| `screen.js`, `apps/` | The frame with its dock, and one file for each app. An app is a function `(pane, layer)` that returns any of `tick(state)`, `shown()`, `gone()`, `rest()`, `laid()`, `key(event)` |
| `tube.js` | The YouTube frame. It is never given another parent, because that would start the film again: it lies over its place in the screen, floats, or waits behind a tab |
| `radio.js` | Three stations made of notes by the browser. No recordings |
| `games/` | Four games. They draw only while they are played |
| `guide.js`, `data/places.json`, `guide/` | The card about a real place, once for each, and the list of all. [Where pictures and facts come from](guide/SOURCES.md) |
| `data/route.json` | The coast and the road for the Trip page |
| `film/` | The opening film over the loading page, from the first moment on: `film.js` is a plain script, and `tools/film.py` makes the rest. It sends `film:on`, then `film:off` or `film:seen` |
| `traveller.js` | Who travels: figure, colours and name, beside the figure that the game draws. After the film, and from the Car page |
| `words.js` | Reads the writing sheet. What the sheet lacks stands in `own`; a section `layer` in the sheet takes its place |
| `make/` | Makes the data again: `places.py` is where a place is added or changed |

## What it shares with the game

It reads `window.storyState`: `cruiseMph`, `cruiseMost`, `plate`, `clock`, `hour`, `area`, `place {id, name, metres}`,
`trip [{id, name, stamped, canStart, tracked}]`, `lat`, `lon`, `battery`, `autopilot`, `speed`, `seated`, `cardOpen`, `changing`,
`wordsHidden`, and, if they are there, `lights` and `windowOpen` (true or false) for the switches of the Car page.
`traveller` holds the screen that chooses one's figure: whether it is open, who, the look, the name and what there is to choose from (`game/story/traveller.gd`, `for_page()`).

It pushes onto `window.__storyCmds`: `act:auto`, `act:lights`, `act:window`, `cruise:set:MPH`, `plate:TEXT`, `track:ID`,
`start_at:ID`, `did:opened_screen` (for the lesson about the screen), `music:duck:0|1`, `reading:0|1` and `screen:0|1` (a card about a place or the screen is there, and the game's own panels beneath it wait), `focus:0|1`. What ends in `0|1` is sent only when it changes, however many parts want it.
`traveller.js` sends `traveller:` with `open`, `here` (the panel is there), `who:ID`, `face:ID` (only in builds with faces, `../CAST.md`), `look:{json}`, `name:TEXT`, `turn:RADIANS`, `frame:x0:y0:x1:y1` (the part of
the picture that it leaves free), `surprise`, `reset` or `done`. If no panel answers within 12 seconds the trip goes on without it.

Others call `window.wanderlustScreen`: `open(app?)`, `close()`, `toggle()`, `isOpen()`, `guide(id?)`, `key(event)`. An id of
`guide` is a place or a stop.

Keys: X screen, `;` guide, `` ` `` puts the video away and fetches it, O docks or floats it. The last two are the game's as long
as no video is there. Tab goes from the game into an open screen, Escape back. No key is taken while somebody types, and a key
that the game saw go down it also sees come up.

Kept in the browser, each checked when it is read: `wanderlust.screen.v1`, `.video.v1`, `.music.v1`, `.games.v1`, `.guide.v1`.

## Test

```sh
PLAYWRIGHT=…/playwright-core/index.mjs node places/bixby/tests/web_layer.mjs                # no network, no game
PLAYWRIGHT=… node places/bixby/tests/web_layer.mjs --youtube [--shelf]                       # a real film, and each one on the shelf
PLAYWRIGHT=… node places/bixby/tests/web_layer.mjs --shots DIR --back day.jpg,night.jpg
```
