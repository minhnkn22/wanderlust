# lagoon

Lakes, canals and pools with sloping shores and a bed that is seen as far as the water is clear. `tools/lagoon` cuts the shores from outlines, `lagoon.gd` dresses them.
For a coast with tides and surf use `shore/` and a sea of its own.

```gdscript
lakes.open("res://data/shores.glb.bin", kinds, "res://assets/scans")
```

A kind: `level` of the water, `bed` {scan, metres, tone, tiles}, `shore` {scan, metres, low, high, relief}, `loss` (share of red, green and blue lost in each metre), `body`
(what deep water sends back), `wind` in m/s and `lap` in metres. `shelf`, `depth` and `reach` are read by the tool.

The surface is opaque. Its colour is worked out: the bed where the bent ray meets it, light gathered by ripples, what is lost on the way down and up, then the mirror of the
sky by `water/surface.gdshaderinc`. So it needs no second picture of the scene and lies under fog, shadows and screen-space reflections like any ground. Thirteen waves,
each at its own true speed, fade out where a pixel cannot hold them.

## Reflections, skyline, sun/moon path and detailed shores

Off by default so `still.gdshader` and `strand.gdshader` compile unchanged unless requested:

```gdscript
lakes.reflections = true       # before open(): planar mirror + skyline/lamp open-air fallback, Cox-Munk sun/moon path, daylight-gated caustics, night desaturation
lakes.detailed_shore = true    # before open(): uneven wet-wash waterline, shining film, optional trodden sand & shell/foam line
lakes.ripple_octaves = 7       # optional before open(): wave octaves (default 13, clamped 3..13) with amplitude scaled to preserve total slope variance
lakes.sky_rays = 3             # optional before open(): open-air reflection rays when reflections=true (default 5, clamped 1..5)
lakes.open("res://data/shores.glb.bin", kinds, "res://assets/scans")
lakes.set_water_layer(Mirror.SELF)
lakes.bind_rig(rig)
lakes.bind_skyline(skyline)
lakes.bind_sand(sand_relief, dry_low, dry_high)     # for sandy shores with shore/sand_relief.gd
lakes.light(rig, town_tone, window_glow, evening_wind, balance, city, city_way, dusk)
```

- Fewer ripples span the original wavelength range. Even sky budgets give both middle rays the full sky calculation and equal weight. Odd budgets use one full sky ray.
- `lakes.water_places()` extracts `[{"faces", "level", "look"}, ...]` for `environment/mirror.gd` `setup()`.
- `lakes.light(rig, town_tone, window_glow, ...)` automatically reads `rig.balance`, `rig.city_glow`, `rig.city_way` and `rig.dusk_glow` when omitted, so places using `LightRig` grading do not need to pass them manually.
- When `anka_mirror_on > 0.5`, water reflects the live planar mirror (`environment/mirror.gdshaderinc`). When the mirror is off or another surface holds it, water reflects 5 sky/cloud rays blended with the building horizon ring (`skyline.picture`) and draws directional lamp streaks (`skyline.lamps`) at night.
- **Cost & limits.** With `reflections = true`, `still.gdshader` uses 8 samplers (bed, mirror, skyline, lamps, sky LUT, 3 cloud/overcast maps); with `detailed_shore = true`, `strand.gdshader` uses 3 samplers (scan + 2 sand relief maps). Both stay within Compatibility's 11-sampler limit and run in Forward+ and `gl_compatibility` (where the mirror SubViewport is LDR). When off, neither `#define` (`ANKA_LAGOON_REFLECT`, `ANKA_SHORE_BEACH`) is emitted.

**Limits.** Nobody can be seen under the surface, and nothing that stands in the water shows through it. The bed is a slope from the shore, not a sounding. No waves from boats or swimmers.
