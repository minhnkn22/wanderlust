# Offline asset preparation

The scenery and car data ship in src/assets. For the separate character preparation step in a source checkout, see the main README. The packaged HTML includes all gameplay resources. For a manual rebuild from the project root, use Python 3 with numpy and Pillow, Blender 4.3, curl and ImageMagick.

```sh
project="$PWD"
cache="$(mktemp -d)"
(
  cd "$cache"
  python3 "$project/art/fetch.py"
  bash "$project/art/pack.sh" "$project/src/assets"
  blender -b -t 4 -P "$project/art/bake.py" -- "$project/src/assets"
)
python3 art/malibu.py
```

Blender bakes transformed normals, UVs and geometry in material batches. Positions and UVs use fixed point quantization, indices use 16 bits. Each zlib stream contains a series of 32-byte headers with a 24-byte padded ASCII role, vertex count and index count followed by eight signed 16-bit components per vertex and unsigned 16-bit indices. All words are little endian. The runtime decoder is in src/meshkit.js.

Use `node art/compare.mjs overlook cockpit,,,3 daylight,15400,13` for selected Chromium renders in /tmp. Each argument is a filename stem followed by optional distance, hour, view and camera offset. Run with Chromium installed at /usr/bin/chromium.

Run `sh art/pacific/build.sh` from the repository root after installing the npm dependencies to rebuild the sky crops and nursery atlas. This needs internet access, Blender 4.3, Python 3, ImageMagick and space for the intermediate files. The script prints its temporary working directory. The game loads the packaged WebP files directly.

Run `python3 art/wardrobe.py /path/to/makehuman/makehuman/data /path/to/packs` to rebuild the fitted hair, garments and shoes in `src/assets/wear`. The packs and hashes are listed in `art/wardrobe-inputs.json`; see DATA.md.

Run `node art/trees/bake.mjs jacaranda` to rebuild a baked tree in `src/assets/trees` and its record in `src/data/trees.json`. It needs the npm dependencies, Chromium for Playwright (`CHROMIUM_PATH`), Python 3 with Pillow and about 220 MB of scratch space. Inputs are pinned in `art/trees/inputs.json` and fetched outside the repository; pass `--source DIR` to reuse a download. `REVIEW=DIR` also writes renders of the untouched source. See the baked trees entry in ASSETS.md.
