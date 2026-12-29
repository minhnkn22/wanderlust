# journey

Pure data-driven travel simulation for any road trip: biological needs, a speed-scaled clock, a wallet with road pay, vehicle range and charging, consumables, rest, and edge-triggered low-need notices. Holds no place names, coordinates, or regional currencies; every rate, price, need definition, and text comes from the caller's rules dictionary.

## Files

- `trip.gd`: `RefCounted` simulation state (`step`, `route_clock`, `consume`, `apply_order`, `sleep`, `start_charge`, `service_restroom`, `rescue_power`, `simulate_leg`, `snapshot`, `restore`).

## Usage

```gdscript
const Trip := preload("res://addons/anka_world/journey/trip.gd")

var trip := Trip.new(rules)
var res := trip.step(dt, speed_mps, walking, 1.0, on_highway)
for msg in res.notices:
    hud.say(msg)
```

Runs without a scene tree or window; verified by `tests/anka_trip.gd` against two independent rule sets (a coastal EV drive in USD and a winter drive in JPY with different needs) plus a 100 km assisted low-battery simulation.

## Takeaway portions

Give each eligible item in the rules an `action`, for example `"sip"`, `"eat"` or `"warm"`. A custom item table replaces the default one. Call `pack_order(rows, source)` once after payment. Each row is an item key or a dictionary with `item` and optional display `name`. The method returns the number packed. Rows without a known action are skipped. The caller controls payment and repeat purchases.

`serving(action)` returns a detached copy of the first matching provision with its kind, source, name and remaining count. Fresh orders come first. Call `take_portion(action)` at the gesture's point of contact. It applies one set of effects, returning the new count including zero on the last taste. Both lookups return an empty dictionary for an empty bag. `apply_order` still consumes an entire meal on the spot.

The bag takes one small record per serving and a lookup walks it in order. Save the trip as usual. Old receipts never turn into free second meals. A restore skips an unknown item and clamps its count to the current recipe. The `anka_trip` checks also try a second rule set with a different action.
