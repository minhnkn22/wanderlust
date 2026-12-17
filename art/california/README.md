# Malibu offline survey pipeline

This directory is for rebuilding the optional scenery data. All of its outputs are already in the game. To regenerate, work in a fresh copy with the base game data present. Use Python 3 with the geodata requirements plus pyproj, scipy, Pillow and laspy[lazrs]. The source LAZ files and tile caches require extra space. Keep the cache outside the project. The geographic step uses OpenFreeMap vector tiles from geodata. If missing, first run the geodata refresh in the copy so the tile cache is present. Use a consistent snapshot.

From the project root, in Bash, use the following commands.

```bash
project="$PWD"
tools="$project/art/california"
cache="$(mktemp -d)"
cd "$cache"
python "$tools/survey.py"
python "$tools/route.py"
python "$tools/ortho.py"
python "$tools/raster.py"
python "$tools/tide.py"
python "$tools/horizon.py"
python "$tools/textures.py"
bash "$tools/export.sh" "$project/src/assets"
blender -b -t 4 -P "$tools/more.py" -- "$project/src/assets"
```

The route correction starts from the bundled original.json Census-based route and reassigns the local building sectors. The remaining steps read the corrected route. Geometry, LiDAR, aerial and vegetation data are tied to that alignment. Rebuilding geodata separately will overwrite it. The main project uses the baked outputs so runtime networking is unnecessary for these assets.

The terrain is a 3241 by 941 raster at two game metres per sample. The origin is (-19000, -3980). The height field uses nearest valid ground for missing returns, then a Gaussian smoothing pass. The road baseline uses four-metre intervals. A height peak in aerial green terrain provides a canopy candidate. The roof estimator samples the inner rectangle of a footprint and rejects poorly supported returns. All are approximations. Maps and elevations come from surveys on different dates. The ridge texture stores four maximum elevation angles per bearing. The signed shore distance texture stores four-metre cells in the same local coordinates. The data files use DEFLATE with zlib headers. See DATA.md for attribution and licensing.
