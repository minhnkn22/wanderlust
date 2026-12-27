# Engine proposal: Streaming parcel cleanup and non-mipmapped CPU road-wear image

Included in the `"engine: ..."` commit under `godot/malibu/addons/anka_world/` for moving upstream to Atum World:

- `onward/later.gd`: adds `Later.drop_pack(folder)` to delete the temporary `.pck` file written to `OS.get_temp_dir()` by `bring()` once its resources have been loaded into memory, reclaiming browser Emscripten MEMFS space (~28 MB for `people.pck`).
- `streets/worn.gd`: calls `clear_mipmaps()` on the CPU `_light` images after uploading the mipmapped `Texture2DArray` to the GPU, since `Worn.light()` only samples mip level 0.
