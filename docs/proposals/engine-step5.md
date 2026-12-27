# Engine proposal: Car sheet caching, early glTF buffer release, and MEMFS truncation

Included in the `"engine: ..."` commit under `godot/malibu/addons/anka_world/` for moving upstream to Atum World:

- `streets/lot_cars.gd`: caches `Car.sheet_of(folder)` by folder inside `place()` and `beside()` instead of re-reading and parsing `sheet.json` once per parked car (~483 parses reduced to 6 unique models, saving ~40 MB of WASM heap peak during startup).
- `onward/later.gd`: truncates temporary `.pck` files to 0 bytes (`FileAccess.open(..., WRITE)` + `close()`) before `DirAccess.remove_absolute()` so Emscripten MEMFS immediately sets `node.contents = null` and releases the backing `Uint8Array` even if a stream reference lingers.
- `dressing/bodywork.gd`: releases the raw GLB `bytes` buffer right after `Lighter.read()` and clears `kept` right after applying LODs, before `doc.generate_scene(state)` allocates the scene meshes (trimming ~15–25 MB off the glTF parse peak for large car/cabin models).
