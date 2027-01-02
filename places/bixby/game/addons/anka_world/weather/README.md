# weather

Rain that falls round the eye, ground and walls that get wet and dry, and roofs that keep it off. `rain` is a number from 0 to 1 that the game decides.

```gdscript
var wet := Wet.new()                      # wet.gd
var rain := Rain.new()                    # rain.gd

func _ready():
	town.materials = {"road": wet.over(scans.surface("asphalt_02"), {"level": true}), "wall": wet.over(plaster, {"puddles": 0.0})}
	add_child(rain)
	rain.setup(roofs)                     # shelter.gd, may be left out
	wet.shelter(roofs)

func _process(dt):
	wet.step(dt, amount)
	rain.sync(dt, camera.global_position, amount, rig.day)
	rig.cover = amount
	car.show_at(dt, camera, {"rain": amount, ...})
```

- `wet.over(material)` makes a wettable copy of a standard material. Dry, it looks the same: on scanned asphalt, plaster and pavement the mean difference is 0.05 of 255 steps. Wet, it darkens as far as it
  is `porous`, mirrors at low angles, and puddles stand in the low places of level ground, with rings while it rains.
- `wettable.gdshaderinc` is that surface for a shader of your own: define `WETTABLE_PLACE` and `WETTABLE_MORE` before including it, as `streets/aged_road.gdshader` does. `wet.leave(material)` lets go of one that is thrown away.
- It soaks in half a minute and dries in some minutes (`soaks`, `dries`). A real street takes an hour or more.
- A shader of your own includes `wet.gdshaderinc` and joins with `wet.adopt(material)`.
- Drops stand in the world, not on the camera: whoever drives sees them come, whoever stands sees them fall. A cut of the camera is no gust.
- Without a photographed cloud deck a covered sky is the CIE standard overcast sky, three times as bright overhead as at the horizon.

## Sea mist along a coast

`sea_mist.gd` and `sea_mist.gdshader` draw a low bank of marine cloud or sea mist lying over the water and reaching ashore, with height (`base`, `top`), thickness (or Koschmieder `visibility`), `wind` and solar `hour` as settings. It works in both Forward+ and Compatibility (WebGL 2) and composes with `lighting/light_rig.gd`, `weather/` overcast rain (`rig.cover`) and `environment/` instead of overwriting them.

### Direct settings (no coastline file needed)

```gdscript
const SeaMist := preload("res://addons/anka_world/weather/sea_mist.gd")

var mist := SeaMist.new()
add_child(mist)
mist.setup(rig)
mist.sea_level = 0.0                # world Y of still water (metres)
mist.base = 0.0                     # metres above sea_level (0 = surface fog; 50..250 = lifted stratus)
mist.top = 220.0                    # cloud / inversion top above sea_level (metres)
mist.visibility = 850.0             # WMO Meteorological Optical Range (metres); sets `thickness`
mist.wind = Vector2(4.5, 2.0)       # drift over world XZ (m/s)
mist.inland_dir = Vector2(1.0, 0.0) # unit XZ vector pointing from sea toward land
mist.reach = 1500.0                 # peak inland reach (m); negative stands offshore
mist.tell_local(camera.global_position, clock.hour, base_haze, terrain_sun_access)
rig.update_light()
rig.update_sky()
# Every frame:
mist.follow(dt, camera.global_position)
```

Set `mist.use_diurnal = false` to apply `base`, `top`, `thickness` and `reach` literally without the 24-hour coastal burn-off cycle; leave `use_diurnal = true` (default) to advance the bank ashore overnight and retreat it offshore by midday.

### Coastline and climate stations mode

For long multi-region coasts, pass a `coast_data` dictionary to `mist.setup(rig, coast_data)` or `mist.read_coast(coast_data)` (`version: 1`, `coast: [[lat, lon], ...]`, `stations: [...]`, optional `sea_side: "right" | "left"`, `off_season`, `day.rows`), then call `mist.tell(where, hour, camera.global_position.y, day, declination, base_haze, terrain_sun_access)` when the sun updates and `mist.follow(dt, camera.global_position, where)` each frame. Call `mist.settle()` after a camera cut or teleport so nothing glides across. `SeaMist.coastal_profile()` returns optional `LightRig` glare overrides for low coastal sun.

### Integration with lighting and rain

- Never overwrites `rig.cover` (overcast rain stays intact). Inside `sea_mist.gdshader`, `anka_overcast` and `anka_overcast_light` shift the bank to cool overcast grey under rain and dim forward sun scatter automatically, while foreground air between the eye and bank uses `anka_distance()` so the mist matches scene fog.
- Composes with `base_haze` (probabilistic union `1 - (1 - base) * (1 - mist)`) and `terrain_sun_access` (multiplicative), snapping `rig.haze` and `rig.sun_access` in 0.02 steps so climbing a headland does not churn the sky LUT.

### Typical numbers and published sources

| Quantity | Typical coastal range | Source |
| --- | --- | --- |
| Extinction $\sigma$ from visibility $V$ | $\sigma = \ln(20) / V \approx 2.996 / V$ (`SeaMist.extinction_for_visibility()`) | Koschmieder (1924), WMO Meteorological Optical Range (5% contrast threshold) |
| WMO Mist visibility | 1,000–5,000 m ($\sigma \approx 0.0006\text{–}0.0030\text{ m}^{-1}$) | WMO International Cloud Atlas / Guide to Meteorological Instruments and Methods of Observation |
| WMO Fog visibility (coastal advection fog) | $< 1,000$ m ($\sigma > 0.0030\text{ m}^{-1}$, typically 300–1,000 m) | WMO Guide to Meteorological Instruments and Methods of Observation |
| Marine layer / inversion top & base | Top ~200–600 m along cool upwelling coasts; base 0 m (surface fog) to 50–250 m (lifted stratus) | Clemesha et al. (2016, `doi:10.1002/2015GL067081`); NOAA / NWS marine layer climatology |
| Diurnal onshore / offshore cycle | ~17 h/day over ocean vs ~9 h/day on coast in peak summer; onshore overnight, offshore retreat by midday | USGS Torregrosa et al. (2016, 26,000 hourly GOES maps) |

### Cost and limits

- **Cost.** One full-screen triangle (1 draw call), 3 texture samplers total (`anka_mist_depth`, `anka_mist_lumps`, `anka_sky_lut`), 4 quadratic ray steps per pixel. On a 1,000-point coastline, `reading()` takes ~0.59 ms/call (called only when the sun updates) and a 12-hour drive adds ~1 sky LUT update over clear air. In Compatibility (WebGL 2), reading `hint_depth_texture` triggers a depth-buffer copy; set `mist.veiled = false` on low-end browsers to drop the triangle and depth copy while keeping rig haze and overhead sun dimming.
- **Limits.** In coastline mode the shore is fitted as a straight line over `2 * shore_fit` (default 10 km), so narrow coves and sharp headlands are approximated. The bank casts no ground shadows, dims direct sunlight by its mean overhead depth rather than billow by billow, skips reflection probes (`LAYER = 1 << 16` plus square-projection guard), and draws at `RENDER_PRIORITY_MIN` behind transparent glass and foliage.

Checked by `tests/anka_sea_mist.gd` (two unlike coasts, direct settings, overcast rain composition, 1,200-step diurnal continuity, 1,000-point cost) and `tests/anka_sea_mist_views.gd` (Forward+ and Compatibility stills).

## Tyre spray on a wet road (`spray.gd`, `spray.gdshader`)

Draws mist plumes and water drops thrown behind rolling wheels of up to `most` (8) nearby vehicles within `reach` (50 m) whenever surface `water > 0.05` and speed `>= slow` (3.5 m/s), in **1 MultiMesh draw call** (hidden with 0 draw calls when dry or stationary).

```gdscript
const Spray := preload("res://addons/anka_world/weather/spray.gd")

var spray := Spray.new()
add_child(spray)
lamps.reach([spray.look])         # street-lamp scatter through mist
beams.spray = spray               # headlight/tail-lamp forward scatter
# each drawn frame:
spray.step(dt, camera.global_position, beams.near, wet.amount, day_light)
```

- **Samplers & renderers.** Uses 3 samplers (`cloud`, `depth`, `anka_lamp_map`) with renderer-aware depth reconstruction; works in both Forward+ and Compatibility (`gl_compatibility`). Set `spray.warmup = 20` if a game wants zero first-rain shader compile hitch.
- **Limits.** Plumes use analytic age-based trajectories without collision against kerbs or car bodies, and read `hint_depth_texture` for soft fades.

Not here: snow, thunder, water that runs down gutters, umbrellas. The sound of rain is a bed in `audio/`.
