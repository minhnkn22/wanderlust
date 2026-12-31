# journey

Pure data-driven travel simulation and stop progression: biological needs, a speed-scaled clock, a wallet with road pay, vehicle range and charging, consumables, rest, edge-triggered low-need notices, and a line of stops with out-of-order steps and contextual lessons. Holds no drawing, place names, coordinates, key names, or regional currencies; everything comes from the caller's data and callbacks.

## Files

- `trip.gd`: `RefCounted` simulation state (`step`, `route_clock`, `consume`, `apply_order`, `sleep`, `start_charge`, `service_restroom`, `rescue_power`, `simulate_leg`, `snapshot`, `restore`).
- `line.gd`: `RefCounted` line of stops, steps, and contextual lessons (`configure`, `tick`, `look`, `holds`, `apply`, `did`, `current_stop`, `current_step`, `current_lesson`, `complete_stop`, `complete_step`, `set_lessons_enabled`, `format_actions`, `snapshot`, `restore`).

## Usage

```gdscript
const Trip := preload("res://addons/anka_world/journey/trip.gd")
const Line := preload("res://addons/anka_world/journey/line.gd")

var trip := Trip.new(rules)
var res := trip.step(dt, speed_mps, walking, 1.0, on_highway)
for msg in res.notices:
    hud.say(msg)

var line := Line.new({"stops": stops_data, "lessons": lessons_data})
line.ask = func(words: PackedStringArray) -> bool: return answer_world(words)
line.tick(dt)
var text := Line.format_actions(line.current_lesson().get("text", ""), keys.cap)
```

## Leave a stop open

Call `line.leave_open(id)` to move guidance past an unfinished stop. This preserves work already done and awards nothing. A lesson that no longer applies clears immediately. The next `tick()` selects a lesson for the new context. `current_stop()` and `current_step()` return `{}` if all unfinished stops are left open. Check `done_stop_count()` for actual progress.

`line.left_open(id)` reports the choice. Call `line.revisit(id)` on an open stop to make it the current destination, even if an earlier stop remains unfinished. The latest return choice takes priority until the player finishes that stop or leaves it open again. Guidance then resumes in the original order. Both changes return `true` only when the choice changes.

Explicit `current_step(id)` and automatic completion still work while away. Saves retain the open stops and the chosen return destination using known, unfinished IDs. Older saves start in the usual order with none left open.

The extra storage is one dictionary entry per open stop. Guidance adds one lookup per unfinished stop examined. The place decides when to leave or revisit.

## Cost and limits

- Runs without a scene tree or window; pure dictionary/array checks (`O(stops + lessons)` per tick, well under 0.1 ms).
- Performs no drawing, spatial queries, or key binding: the game answers world words in `ask`, resolves `{action}` tokens into key caps, and handles custom results in `perform`.
- No failure states, timers that lock progress, or branching combat/stealth rules: steps complete in any order of arrival, unplayable stops stay dormant data until turned on, and lessons can be disabled and saved.

Verified by `tests/anka_trip.gd` (coastal EV drive in USD, Hokkaido winter drive in JPY, 100 km assisted simulation) and `tests/anka_line.gd` (a harbour ferry run and a pottery kiln workshop).

## Takeaway portions

Give each eligible item in the rules an `action`, for example `"sip"`, `"eat"` or `"warm"`. A custom item table replaces the default one. Call `pack_order(rows, source)` once after payment. Each row is an item key or a dictionary with `item` and optional display `name`. The method returns the number packed. Rows without a known action are skipped. The caller controls payment and repeat purchases.

`serving(action)` returns a detached copy of the first matching provision with its kind, source, name and remaining count. Fresh orders come first. Call `take_portion(action)` at the gesture's point of contact. It applies one set of effects, returning the new count including zero on the last taste. Both lookups return an empty dictionary for an empty bag. `apply_order` still consumes an entire meal on the spot.

The bag takes one small record per serving and a lookup walks it in order. Save the trip as usual. Old receipts never turn into free second meals. A restore skips an unknown item and clamps its count to the current recipe. The `anka_trip` checks also try a second rule set with a different action.
