# California — All 17 Stops Playable & King City Supercharger Hub

Date: 2 January 2027  
Branch: `feat/all-coastal-attractions`  
Atum World pin: `b35a4242` (unchanged; zero edits to `addons/anka_world/`)

## What was built

- **Reusable runtime:** `places/bixby/game/story/places/attraction.gd` and `coastal_attractions.gd` mount data-driven coastal and town attractions from one authoritative JSON (`data/story/attractions/*.json`), deriving walkable decks/ramps, solid collisions, named walking spots (`near_spot`), venue anchors (`order`, `checkin`, `bedside`, `bay`, `yard`), seating (`hands.sit` + `rested`), interactive docent NPCs (`talked`), Atum `Fixture` charging posts, warm evening lights, photo zones, and automatic procedural road-tree clearing (`_clear_foliage()`).
- **Nine newly playable attractions** (3D visual builders authored by Claude Opus 5.6):
  1. **Malibu Pier (`south_004`):** Cold Brew kiosk, ocean-view benches, beach access ramp to surf (`malibu_pier.json`, `south/malibu_pier`).
  2. **Santa Barbara (`south_038`):** Stearns Wharf promenade, Spanish-revival café pavilion, harbour tables (`santa_barbara.json`, `south/sb_stearns`).
  3. **Pismo Beach (`south_083`):** bleached-cedar dune boardwalk, octagonal surf overlook, dune fencing, surfboard rack, benches (`pismo.json`).
  4. **Piedras Blancas (`south_109`):** split-rail boardwalk overlook, interpretive shelter, 26 sculpted elephant seals, docent Nora (`piedras_blancas.json`).
  5. **Ragged Point (`south_114`):** Big Sur Gateway arch, cypress bluff trail, Ragged Point Inn lodge check-in & overnight sleep (`ragged_point.json`, `south/ragged_lodge`).
  6. **Gorda (`big_sur/gorda` & `central_000`):** Gorda Springs General Store, redwood picnic deck, King City turnoff signpost (`gorda.json`, `big_sur/gorda_store`).
  7. **King City Supercharger (`scene: "king_city"`):** standalone Salinas Valley hub reusing the compact drivable town layout with custom warm Salinas Valley materials (`king_city_looks.gd`), 8 Atum `charging_post` stalls under a solar canopy, Salinas Valley Diner & shaded patio (`king_city.json`, `king_city/diner`), connected via a non-intrusive detour from Gorda and northbound return onto Big Sur toward McWay Falls.
  8. **Point Lobos (`north_004`):** 8 wind-sculpted Monterey cypresses, granite outcrops, trailhead overlook, naturalist Lee (`point_lobos.json`).
  9. **Santa Cruz (`north_026`):** West Cliff promenade, benches, Mark Abbott Memorial Lighthouse / Surfing Museum with glowing dusk beacon (`santa_cruz.json`).

## Headless verification (`checks.json`)

All **65 / 65** tests in `places/bixby/tests/checks.json` passed on `acer-aspire` (Godot 4.7.2 headless):
- `attractions`: **48 / 48** checks (all 9 new stops end-to-end, King City mid-stop reload, detour & northbound return)
- `story`: **214 / 214** checks
- `next_stop` (`order` 208, `explore` 18, `save` 26, `older` 6, `skip` 36, `window` 6): **300 / 300** checks
- `through`: **401 / 401** checks (continuous Highway 1 crossings unchanged both ways)
- `saves`: **66 / 66** checks (v1/v2 upgrade & 18-stop `T` list)
- `trip`: **69 / 69** checks
- `pier_parking`: **131 / 131** checks
- `take_time` (all 9 sub-runs including `follow` 9/9): **all passing**
- All remaining 45 engine/road/view/cast checks: **all passing**

## Chrome WebGL2 verification (`nm-macbook`)

Built via `story_web.py` (`105 MB` initial boot download, unchanged vs Round 8). Verified all 9 stops via `?drive=` direct starts in headless Chrome 159 (`--use-angle=metal`, 0 console/page/WebGL errors):

| Stop | Scene / Stretch | FPS | Draws | Active Step Verified |
|---|---|---:|---:|---|
| Malibu Pier | `south / south_004` | 53.0 | 228–243 | `cross-creek/water` |
| Santa Barbara | `south / south_038` | 55.0 | 249–261 | `santa-barbara/table` |
| Pismo Beach | `south / south_083` | 23.3 (warm-up) | 190–212 | `pismo/surf` |
| Piedras Blancas | `south / south_109` | 51.7 | 173–175 | `piedras-blancas/seals` |
| Ragged Point | `south / south_114` | 46.6 | 196–221 | `ragged-point/bluff` |
| Gorda | `big_sur / gorda` | 58.0 | 438–814 | `gorda/morning` |
| King City Supercharger | `king_city` | 59.9 | 238–459 | `king-city/plug` |
| Point Lobos | `north / north_004` | 55.3 | 208–226 | `point-lobos/cypress` |
| Santa Cruz | `north / north_026` | 53.1 | 215–251 | `santa-cruz/sea` |

## Independent Opus visual review

- **Pass 1 (20 frames):** **HOLD** on 3 issues — procedural road trees growing through Point Lobos & Santa Cruz, dark WebGL2 headlight shadow stripes at King City night, and Gorda ramp grass tufts / unobstructed Malibu ramp. Confirmed Malibu Pier renders with proper white/weathered-wood colours in Chrome WebGL2 (not red).
- **Fixes applied:** `Attraction._clear_foliage()` clearing road trees/shrubs across attraction footprints + sightline rects, disabling WebGL2 Compatibility shadows on the wide 68° headlight cone in `story.gd`, raising Gorda's ramp entry to `0.17 m`, and aligning Point Lobos guide/caption/NPC wording with the coastal reserve trailhead.
- **Pass 2 (8 retakes):** **GO** — all 8 retakes passed (King City bays & diner at night stripe-free, Point Lobos & Santa Cruz completely clear of road trees, Malibu beach ramp verified).

## Upstream Atum World candidates

1. `landscape/profile_land.gd` / `profile_verge.gd`: accept landmark exclusion rectangles with crown margins so road vegetation never spawns inside roadside attractions.
2. `vehicles/lights.gd`: disable or bias shadows on the wide 68° `SpotLight3D` headlight cone in `gl_compatibility` (WebGL2) to prevent night shadow-map striping across flat ground and facades.
