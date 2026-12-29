# Workshop

The scripts that build, look at and measure the way in Santa Monica, as they lay in `~/Wanderlust-native/work/sm-homes`, `sm-streets` and `sm-sea` on 29 December 2026. A copy for safety, not tidy: paths in them are those of the Mac mini, and many were used once. To use them, copy each folder back to where it lay.

What one needs again:

| Script | What for |
|---|---|
| `sm-homes/cycle.sh` | town, things beside the way, houses and colours, until the outlines are stable. 20 minutes, through `heavy.sh` |
| `sm-homes/job7b.sh` | the cycle, pictures, web page, pictures in Chrome and three timed drives: what is still to run for the seventh stretch |
| `sm-homes/last6.sh`, `solids.sh`, `sm-sea/solid.sh`, `sm-streets/story.sh`, `saves.sh` | the checks before a delivery |
| `sm-homes/sheet6.py` | the contact sheet: driver, chase view, photograph, laser |
| `sm-homes/offgreen.py`, `ongreen.py`, `unseen.py`, `double.py`, `kerbfit.py` | cars on the cycle lane, walls that stop a car and are not drawn, zebras painted twice, kerbs beside the laser |
| `sm-streets/ref_*.json`, `refs.json`, `lines.json`, `sm-sea/*.json` | what was read off photographs and fitted on the way to `traced.json` |

Not here, because it is large and can be fetched again: the laser's points and the aerial photographs (`homes_fetch.py`, `sm-sea/fetch.py`, `naip.py`, `noaa.py`), and `sm-sea/links`, a folder of links to `places/bixby/game` that Godot opens in its place. `told_N.json` and `houses_left.json` are written by `homes.py draw`. Sources: USGS, NAIP, NOAA, the National Bridge Inventory (public domain) and OpenStreetMap (ODbL).
