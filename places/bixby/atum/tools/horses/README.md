# Horses and oxen builder

Builds rigged `pony`, `courier`, `war`, `mule` and `ox` models, their contact JSONs
(seat, stirrups, reins, bit, mouth, hoof bounds) and the hair strand sheet into
[assets/horses/stock](../../assets/horses/stock).

## Requirements

Python 3 with `numpy`, `scipy`, `embreex`, `fast-simplification` and `Pillow`.

## Usage

```sh
python3 tools/horses/fetch.py                               # downloads source GLBs to ~/.cache/atum-world/horses and checks SHA-256
python3 tools/horses/build.py                               # builds all five kinds into assets/horses/stock/*.glb.bin + .json + strands.png.bin
python3 tools/horses/build.py --out path/to/dir --plain pony courier
```

`sources.json` records the upstream Objaverse/Sketchfab paths, authors, licences (both CC BY 4.0)
and SHA-256 digests. All output models face `-Z` with feet at `Y = 0` in metres.
