# journey

Pure data-driven travel simulation and stop progression: biological needs, a speed-scaled clock, a wallet with road pay, vehicle range and charging, consumables, rest, edge-triggered low-need notices, and a line of stops with out-of-order steps and contextual lessons. Holds no drawing, place names, coordinates, key names, or regional currencies; everything comes from the caller's data and callbacks.

## Files

- `trip.gd`: `RefCounted` simulation state (`step`, `route_clock`, `total_hours`, `advance_hours`, `consume`, `apply_order`, `pack_order`, `serving`, `take_portion`, `sleep`, `start_charge`, `service_restroom`, `rescue_power`, `simulate_leg`, `snapshot`, `restore`).
- `line.gd`: `RefCounted` line of stops, steps, opening hours, delayed consequences, lost branches, declarative beats with a token-gated blocking presentation queue, and contextual lessons (`configure`, `bind_trip`, `tick`, `look`, `holds`, `apply`, `did`, `open_window`, `is_open`, `opens_in`, `is_shut`, `schedule_later`, `drop_later`, `run_later`, `time_left`, `enqueue`, `blocked`, `presentation`, `finish`, `current_stop`, `current_step`, `current_lesson`, `complete_stop`, `complete_step`, `lose_step`, `is_step_lost`, `is_step_over`, `leave_open`, `revisit`, `set_lessons_enabled`, `format_actions`, `snapshot`, `restore`).
- `step_host.gd`: `RefCounted` runner for steps written in code — one active run at a time, `clear()` cancels all waiting coroutines and spots, waiting words (`near`, `press`, `talk`, `barks`, `rest`, `later`) using `interface/spots.gd` for `press`, and `resume()` to put standing world setup back after loading a save.
- `rest.gd`: `RefCounted` recovery quotes and inventory levies for hosts with their own health, clock and inventory.

`trip.format_money(amount)` accepts integer minor units. Optional
`currency.group` separates groups of three whole digits and puts a space
before a nonempty suffix. The sign remains first and the decimal point and
fraction are unchanged. Omit the separator or use an empty string to keep
the original spacing and ungrouped digits.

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

## Missions as data: hours, delayed events, lost steps, beats and blocking queue

Attach the game's clock once (`line.bind_trip(trip)` or `line.clock = func() -> float: return day * 24.0 + hour`) — `line.gd` keeps no second clock.

For repeatable beats (`once: false`), use the token returned by `enqueue` or `presentation()` each time. A supplied token is the base for later occurrences. The save retains the next counter and each finished token. The `way_matched(key, index)` signal reports the first successful condition list, counting a nonempty `done` first and then nonempty `any` entries from zero. If a target node disappears during `near` or `press`, the wait returns false on the next tick.

- **Opening hours**: put `"open": [from, to]` (or `{"from": from, "to": to}`) on a stop or step. Windows wrap cleanly over midnight (`[22, 5]` is 22:00 to 05:00 half-open). A closed step does not auto-complete on `tick()`/`look()`, though `lost` still triggers if a deadline passes. Ask `open_window(stop_id, step_id)` for `{has_window, open, from, to, opens_in, closes_in, shut}`, or `is_open()`, `opens_in()`, `is_shut()` (default lead `early_hours = 1.5`). In conditions, `hour 22-5` and `hour 9` read the bound clock automatically.
- **When a step begins**: `on` is applied and `step_entered` is sent once, when the step is the current one and its stop's `when` holds. If that `when` stops holding and holds again, the step does not begin a second time.
- **Delayed consequences**: in `apply()` (from `on`, `then`, `else` or directly), write `"in 24 fact alarm_missed"` or `"in 24 unless alarm_reset: fact alarm_missed"`, and `"drop fact alarm_missed"` to cancel. Or call `schedule_later(hours, results, drop_if, id)` / `drop_later(target)`. Pending entries survive `snapshot()`/`restore()`, prune immediately when `drop_if` holds, and fire in chronological order on `look()`/`run_later()`. `time_left(target)` returns hours remaining or `-1.0`.
- **Lost steps with another way on**: put `"lost": [...]` and `"else": [...]` on a step. If `done`/`any` holds while open, success wins; otherwise when `lost` holds, `line` records `lost_steps`, runs `else` (never `then`), emits `step_lost`, and lets a fallback step gated by `requires` become active before finishing the stop. Conditions distinguish `"step s/a"` (succeeded), `"lost s/a"` (lost), and `"past s/a"` (either).
- **Beats and the blocking presentation queue**: put `"beats": [...]` on a stop to declare when a `scene`, `card`, `paper` or `reward` plays — `"at": "start"`, `"after": "<step_id>"`, `"after_lost": "<step_id>"`, or `"at": "end"`, with optional `"when"`, `"then"`, `"data"`, `"token"` and `"once"` (default `true`). While `pending` is non-empty, `line.blocked()` is `true` and `look()`/`tick()` pause progression. Read `line.presentation()` and pass its `token` to `line.finish(token)` on both normal end and skip: only the front token dismisses it, applying its `then` (such as rewards) once even across skips and mid-queue save/load.

Short complete example:

```gdscript
var data := {
	"stops": [
		{
			"id": "shift",
			"name": "Night Shift",
			"open": [22, 5],
			"beats": [
				{"at": "start", "kind": "scene", "id": "briefing"},
				{"after": "unlock", "kind": "paper", "id": "roster", "then": ["fact roster.read"]},
				{"at": "end", "kind": "card", "id": "shift_card"},
				{"at": "end", "kind": "reward", "id": "shift_pay", "then": ["give cash 500"]},
			],
			"steps": [
				{
					"id": "unlock",
					"open": [23, 3],
					"on": ["light lamp_a"],
					"done": ["gate_open"],
					"then": ["in 24 unless filed: fact fine_due"],
				},
				{
					"id": "catch",
					"when": ["step shift/unlock"],
					"done": ["caught"],
					"lost": ["fled"],
					"else": ["fact trail_open"],
				},
				{"id": "trail", "requires": ["fact trail_open"], "done": ["found_stash"]},
			],
		},
	],
}
var line := Line.new(data)
line.bind_trip(trip)
line.tick(dt)
if line.blocked():
	var ev := line.presentation()
	# Show ev.kind / ev.id, then on normal end OR skip:
	line.finish(ev.token)
```

## Coded steps and post-load resume (`step_host.gd`)

`step_host.gd` runs one coded step coroutine at a time and knows no person, prop, place or HUD of a game: the host passes a shared `interface/spots.gd` and the few callables it needs (`position`, `resolve_point`, `converse`, `show_bark`, `bark_busy`, `reading_time`, `on_clear`, `on_resume`).

```gdscript
const StepHost := preload("res://addons/anka_world/journey/step_host.gd")

var host := StepHost.new(line, {
	"spots": spots,
	"position": func() -> Vector3: return player.global_position,
	"resolve_point": resolve_place,
	"converse": play_talk,
	"show_bark": hud.bark,
	"bark_busy": hud.is_busy,
	"reading_time": calc_reading_time,
	"on_clear": cleanup_step_props,
	"standing_rules": {"set": ["post", "light"], "clear": ["unpost", "dim"]},
	"on_resume": func(standing: Array, _stop: Dictionary, _step: Dictionary) -> void:
		line.apply(standing),
})
host.register("shift/unlock", func(run: int) -> void:
	if not await host.near(run, "east_gate", 2.0): return
	if not await host.press(run, "gate", "east_gate", 2.0, "Unlock"): return
	line.set_fact("gate_open"))
# Each frame while free:
host.tick(dt)
# After line.restore(saved):
host.resume()
# On teardown when handlers capture `host`:
host.dispose()
```

Every waiting word (`near`, `press`, `talk`, `barks`, `rest`, `later`) returns `false` if `clear()` ended the run or the step changed meanwhile. `clear()` also removes only spots under `spot_prefix` (default `"step."`) and wakes parked coroutines immediately. Registering `"kind:<kind>"` (such as `"kind:use"`, `"kind:talk"`, `"kind:choice"`) handles any step with that `kind` unless an explicit `"stop/step"` or `"step"` handler is registered.

## Cost and limits

- Runs without a scene tree or window; pure dictionary/array checks (`O(stops + lessons + later)` per tick, well under 0.1 ms).
- `step_host.gd` holds one active run ID and uses `interface/spots.gd` (`O(spots)` per lookup). If registered handlers are GDScript lambdas that capture `host`, call `host.dispose()` on teardown to release the closure cycle.
- Performs no drawing, spatial queries, HUD layout, or key binding: the game answers world words in `ask`, resolves `{action}` tokens into key caps, formats `open_window` numbers in its own language (`interface/loc.gd`), and handles custom results in `perform`.
- Old `line.gd` saves and data without `open`, `lost`, `later`, `beats` or `pending` load and run unchanged.
- `line.gd` has no built-in branching dialogue graph, act-summary UI, or combat/stealth rules: those stay in the game or in dedicated modules.

Verified by `tests/anka_trip.gd` (coastal EV drive in USD, Hokkaido winter drive in JPY, 100 km assisted simulation), `tests/anka_line.gd` (harbour ferry run and pottery kiln workshop), and `tests/anka_campaign.gd` (harbour night watchman with custom clock and bilingual French/English baker's week with `Trip` and `Loc`).

## Takeaway portions

Give each eligible item in the rules an `action`, for example `"sip"`, `"eat"` or `"warm"`. A custom item table replaces the default one. Call `pack_order(rows, source)` once after payment. Each row is an item key or a dictionary with `item` and optional display `name`. The method returns the number packed. Rows without a known action are skipped. The caller controls payment and repeat purchases.

`serving(action)` returns a detached copy of the first matching provision with its kind, source, name and remaining count. Fresh orders come first. Call `take_portion(action)` at the gesture's point of contact. It applies one set of effects, returning the new count including zero on the last taste. Both lookups return an empty dictionary for an empty bag. `apply_order` still consumes an entire meal on the spot.

The bag takes one small record per serving and a lookup walks it in order. Save the trip as usual. Old receipts never turn into free second meals. A restore skips an unknown item and clamps its count to the current recipe. The `anka_trip` checks also try a second rule set with a different action.

## Rest against an inventory

`rest.gd` is for a host with its own health, clock and inventory. Keep
`Trip.sleep` for ordinary travel. Apply each rest once through the chosen API.

```gdscript
const Rest := preload("res://addons/anka_world/journey/rest.gd")
var rate := Rest.stamina_rate(energy, [[10, 0.35], [25, 0.55]])
var offer := {"requires": "quiet", "hours": 3, "energy": 50, "cap": 80, "health": 10}
var outcome := Rest.apply(offer, energy, inventory, rest_rng, facts, protected_ids)
```

The curve is an ascending list of exclusive upper bounds and stamina
multipliers. Above the last band the rate is 1. The host drains energy and
decides when to force sleep. Give the rest system a separate seeded RNG.
An unmet fact or unaffordable `cost` returns {} with the inventory intact.
On success `apply` deducts the cost and losses from integer item counts.
Set energy to the result's `energy`, add its `health`, advance its `hours`
and report its `lost` dictionary. A cap (default 100) never reduces energy.
The game owns health limits, time events, saving and ending a search.

Example rule rows, with stand-in prices and amounts.

| Offer | Fields |
| --- | --- |
| Tea or meal | `{"cost":{"token":1},"energy":20,"health":5}` |
| Inn | `{"cost":{"token":4},"hours":8,"energy":100}` |
| Safe room | `{"requires":"access","hours":4,"energy":100}` |
| Hiding | Use the quiet offer above after checking pursuit |
| Street | `{"hours":4,"energy":50,"cap":75,"levy":{"item":"token","fraction":0.25,"limit":10},"loot":["bread","fruit"],"draws":1,"quantity":2}` |

The levy rounds up. Draws choose distinct stocked kinds without replacement
and take up to `quantity` per kind (default one). Protected IDs override
both loss lists. Voluntary prices still apply. Use small trusted tables of
nonnegative counts. The curve and payment are linear scans and building a
unique loot list takes at worst quadratic time in its length.
`tests/anka_gameplay.gd` also uses this API for battery exchange on another scale.
