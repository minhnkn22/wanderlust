# People with private packs

Some of the people in this game can be private: pictured, synthetic performers of the owner's studio, who blink, look up and speak. Everybody else's game has the people of Microsoft Rocketbox in
the same places, and nothing is missing from it. One switch decides: whether the environment variable `WANDERLUST_CAST` names a folder of packs when the game runs or a page is built.

**This repository is public. No mesh, picture, screenshot, name or description of a performer may be committed here, written in a log or sent to an outside service.** They have numbers (`p013`), and
[cast.json](game/data/cast.json) says which number plays which part, in which clothes and colours. All are grown-ups, 21 or older, in everyday clothes.

## Playing and building with them

```sh
export WANDERLUST_CAST=/a/folder/outside/the/repository       # 24 MB, readable by its owner alone
"$GODOT" --path game res://story.tscn                         # they are there
python3 tools/story_web.py --out ... --template ...           # a page with them, and PRIVATE.txt in it: for the owner's private link only
env -u WANDERLUST_CAST python3 tools/story_web.py ...         # a page for everybody
python3 tools/cast.py page PAGE                               # before a page is published: says "nobody private" or stops
```

A page holds the sheet, the word `data/cast/packs.json`, and a parcel for each folder that the sheet asks for, under `parts/data/cast`. `game/story/cast.gd` fetches a parcel when the place where somebody works is
drawn, one after another, and puts them in the place of who stood there. Who cannot be fetched leaves things as they were. Somebody and their clothes are 1.5 to 1.8 MB, and a recording up to 0.9 MB more.

## Who it is for

| Part | Where | What changes |
| --- | --- | --- |
| The host | the desk of the house on Dewey Street | looks up at whoever comes in, speaks, types on |
| Who takes the order, one who waits, three who sit | Bubuey's | look up at whoever comes near. Everybody else there is as before |
| Reception | the desk of the hotel in San Francisco | somebody stands there and greets. Without packs there is a name and a key, as before |
| The traveller | everywhere | the screen at the beginning offers four more women and four more men. Hair, skin, top, bottoms and shoes take the colours of the screen. Their hands and sleeves are on the wheel |

A new part is a row in `cast.json`. A place offers its people to be replaced with `close_ups()`: name of the part -> what takes over ([sm_bubueys.gd](game/story/places/sm_bubueys.gd), [sm_dewey.gd](game/story/places/sm_dewey.gd), [sf_golden_gate.gd](game/story/places/sf_golden_gate.gd)).
The traveller's old figure goes on underneath and moves the new one, so steps, chairs, doors and the wheel are the same.

## What keeps them out

- `.gitignore` leaves out `game/data/cast/` and `cast/`.
- `tools/cast.py` refuses a folder of packs inside the repository. `check` looks at every tracked and every new file for the marks of a pack, for pictures named after a number, and, if packs are at hand, for the same bytes under any name.
- `tests/cast_private.py` tries all of that on a made-up repository and a made-up page. GitHub runs both on every change.
- `story_web.py` stops if a page built without packs has any of them in it.

None of this can see a screenshot under a harmless name. Pictures from a game with packs, such as those of `tests/cast_views.gd`, belong outside the repository. Nor can a private page keep a secret from whoever has its address.

## Checks

```sh
python3 tests/cast_private.py && python3 tools/cast.py check
"$GODOT" --headless --path game --script "$PWD/tests/cast.gd"            # without packs, and with packs of nobody (balls) that the test makes
WANDERLUST_CAST=... "$GODOT" --headless --path game --script "$PWD/tests/traveller.gd"      # the same for servings.gd and dewey_house.gd
WANDERLUST_CAST=... "$GODOT" --path game --rendering-method gl_compatibility --script "$PWD/tests/cast_views.gd" -- /outside cafe hotel faces body cost
```

## Cost

On an M2 at 1080p in the browser's renderer, for one person: 1.8 ms at 1.5 m, 0.7 ms at 4 m, 0.3 ms at 12 m. At Bubuey's, measured five times while other programs kept the same laptop busy: 1.4 to 5.0 ms at the counter (two of
them in the picture, median 3.1) and 1.3 to 5.2 ms in the court (four, median 2.5). Script and drawing calls are 0.5 ms of it. The Rocketbox people there came out between -1.0 and 1.7 ms, which says how far single figures can be
trusted. Measure again on a quiet laptop before promising a frame rate.

## Made from

`people/performer.gd` and `tools/people/performer.py` of Atum World draw and pack them ([how](https://github.com/minhnkn22/atum-world)). Heads, outfits and weaves come from the owner's studio and
are licensed to nobody here. The recordings are Microsoft Rocketbox's (MIT, [notice](game/assets/people/lookout/CREDITS.md)) and so are the bodies under the clothes. The rules for the weaves and light are measured or published ones, named in the engine's notes.

## Seen in a real browser

A page with packs, made by `story_web.py`, ran in Chrome on the same M2 on 2 January 2027: the traveller's screen with both figures, the host, the counter and the court. 3.2 MB of packs come at the start, 1.8 MB with
the house and 9.9 MB with the café, each when the place is drawn, and clothes that two people share come once. The hotel's reception was seen in the browser's renderer, but not in a page. Chrome on the studio's Linux machine lost its
WebGL context in one run, 0.2 s after the first performer had come, and had none to begin with in the next. It is lost there with the packs kept from the page too, so the performers are not the cause. On the M2 it held in all runs.

Before a release the warm-up list of the web page has to be recorded again (`tools/story_record.sh`): the shaders of the performers are new, and without them in the list their first picture waits for the compiler.

Left for later: the visitors at the viewpoints, who are still Rocketbox's.
