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

## Cost and limits

- Runs without a scene tree or window; pure dictionary/array checks (`O(stops + lessons)` per tick, well under 0.1 ms).
- Performs no drawing, spatial queries, or key binding: the game answers world words in `ask`, resolves `{action}` tokens into key caps, and handles custom results in `perform`.
- No failure states, timers that lock progress, or branching combat/stealth rules: steps complete in any order of arrival, unplayable stops stay dormant data until turned on, and lessons can be disabled and saved.

Verified by `tests/anka_trip.gd` (coastal EV drive in USD, Hokkaido winter drive in JPY, 100 km assisted simulation) and `tests/anka_line.gd` (a harbour ferry run and a pottery kiln workshop).
