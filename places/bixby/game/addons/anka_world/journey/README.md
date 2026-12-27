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
