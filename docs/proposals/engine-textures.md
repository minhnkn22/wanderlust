# Engine proposal: Pre-packed S3TC/BPTC GPU textures (`ATEX`)

Included in the `"engine: ..."` commit under `godot/malibu/addons/anka_world/` for moving upstream to Atum World:

- `pictures.gd`: adds a 16-byte self-describing `ATEX` header (`ATEX` + version + `Image.Format` + mipmap flag + dark/flipped flags + width + height + raw length + zstd payload) with `is_packed()`, `is_dark_packed()`, `decode_image()`, `load_image()`, `load_texture()`, and build-time `encode_image()`. Plain PNG/JPEG/WebP files continue to load unchanged; if the runtime GPU lacks `s3tc`/`bptc`, `decode_image()` decompresses automatically.
- `pictures_pack.gd`: headless build tool that converts standalone textures in-place into S3TC (DXT1 for opaque, DXT5 for alpha) with pre-generated mipmaps, optional vertical flip (`--flip`), alpha-edge repair on transparent PNGs, dark-print detection, and optional `zstd -9` compression.
- `display/simple.gd`: `Simple.dark()` reads `meta(&"dark")` in O(1) without decompressing or reading back from the GPU.
- `display/stack.gd`: `Stack.layered()` passes already-compressed mipmapped layers directly into `Texture2DArray.create_from_images()` when size and format match instead of decompressing back to `RGB8`.
- `fronts/fronts.gd`: keys the shared `_layers` cache by `scans.folder` (instead of `scans.get_instance_id()`) so multiple `Fronts` instances share wall texture arrays, calls `scans.image()` directly when available to avoid a GPU upload + readback round-trip, and preserves compressed layer formats in `Texture2DArray` and `goods()`.
- `people/standing.gd`, `people/seated.gd`, `planting/grove.gd`, `dressing/bodywork.gd`, `stones/stones.gd`: load textures through `Pictures.load_texture()`.
