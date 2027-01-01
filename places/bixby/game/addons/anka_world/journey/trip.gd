extends RefCounted
## Data-driven travel simulation: needs, scaled clock, wallet, road pay, vehicle range/charging,
## rest, consumables, and edge-triggered low-need notices.
## Holds no place names, coordinates, or regional numbers; everything comes from `rules`.

const DEFAULT_RULES := {
	"currency": {
		"symbol": "$",
		"minor_unit": 100,
		"decimals": 2,
		"suffix": false,
	},
	"clock": {
		"start_hour": 8.1,
		"hours_per_day": 24.0,
		"seconds_per_hour": 180.0,
		"highway_slow_speed": 3.0,
		"highway_fast_speed": 14.0,
		"highway_min_scale": 0.2,
		"use_12h": true,
	},
	"wallet": {
		"start": 5000,
		"road_pay_every_m": 16093.44,
		"road_pay_amount": 600,
	},
	"power": {
		"id": "battery",
		"label": "charging",
		"electric": true,
		"start": 78.0,
		"range_m": 492459.264,
		"speed_penalty_from": 30.0,
		"speed_penalty_rate": 0.018,
		"low_at": 20.0,
		"service_at": 22.0,
		"low_notice": "Time for a charging stop",
		"empty_notice": "Battery empty · Call for a charge",
		"charge_base_s": 3.0,
		"charge_per_pct_s": 0.36,
		"charge_curve": 1.43,
		"charge_clock_s_per_h": 60.0,
		"fuel_hours": 0.1,
		"rescue_level": 8.0,
		"rescue_hours": 0.5,
		"rescue_notice": "Emergency roadside assistance · +8% charge",
		"charge_done_notice": "Charging complete · 100%",
	},
	"caffeine": {
		"need": "energy",
		"step": 6.0,
		"cap": 18.0,
		"decay_s": 24.0,
	},
	"rest": {
		"short_hours": 2.0,
		"long_hours": 8.0,
		"short_price": 1800,
		"long_price": 5400,
		"night_from": 19.0,
		"night_to": 6.0,
		"tired_below": 17.0,
		"breakfast_from": 6.0,
		"breakfast_to": 11.0,
		"restroom_need": "comfort",
		"restroom_hours": 0.08,
	},
	"needs": [
		{
			"id": "food",
			"label": "food",
			"start": 78.0,
			"drain_s": 14.4,
			"drive_mult": 1.0,
			"idle_mult": 1.3,
			"walk_mult": 1.3,
			"run_mult": 1.3,
			"low_at": 20.0,
			"service_at": 22.0,
			"low_notice": "Time for a food stop",
			"sleep_per_h": -2.0,
			"breakfast_to": 100.0,
		},
		{
			"id": "water",
			"label": "water",
			"start": 68.0,
			"drain_s": 8.1,
			"drive_mult": 1.0,
			"idle_mult": 1.3,
			"walk_mult": 1.3,
			"run_mult": 1.3,
			"low_at": 20.0,
			"service_at": 30.0,
			"low_notice": "Time for a water stop",
			"sleep_per_h": -2.5,
			"breakfast_to": 100.0,
		},
		{
			"id": "comfort",
			"label": "restroom",
			"start": 90.0,
			"drain_s": 10.8,
			"drive_mult": 1.0,
			"idle_mult": 1.0,
			"walk_mult": 1.0,
			"run_mult": 1.0,
			"low_at": 20.0,
			"service_at": 30.0,
			"low_notice": "Time for a restroom stop",
			"sleep_per_h": -1.25,
			"hotel_to": 100.0,
		},
		{
			"id": "energy",
			"label": "rest",
			"start": 95.0,
			"drain_s": 28.8,
			"drive_mult": 1.0,
			"idle_mult": 0.82,
			"walk_speed": 0.3,
			"walk_mult": 1.3,
			"run_speed": 2.6,
			"run_mult": 2.3,
			"caffeine_affected": true,
			"low_at": 20.0,
			"service_at": 34.0,
			"low_notice": "Time for a rest stop",
			"sleep_per_h": 12.5,
			"hotel_per_h": 15.0,
		},
	],
	"items": {
		"food": {
			"action": "eat",
			"name": "Sea salt chips",
			"price": 225,
			"portions": 1,
			"per_portion": {"food": 32.0, "water": -3.0},
		},
		"water": {
			"action": "sip",
			"name": "Spring water",
			"price": 175,
			"portions": 4,
			"per_portion": {"water": 11.0, "comfort": -1.75},
		},
		"meal": {
			"action": "eat",
			"name": "Fresh meal",
			"price": 875,
			"portions": 3,
			"per_portion": {"food": 24.0},
		},
		"coffee": {
			"action": "sip",
			"name": "Cold brew",
			"price": 350,
			"portions": 3,
			"per_portion": {"water": 6.0, "comfort": -4.333333333333333},
			"caffeine": true,
		},
	},
}

const LOW_HYSTERESIS := 5.0

var rules := {}
var need_defs := []
var need_by_id := {}

var hour := 8.1
var day := 1
var cash := 5000
var road_pay_earned := 0
var distance_m := 0.0
var needs := {}
var power := 78.0
var caffeine := 0.0
var charging := {}
var _provisions: Array[Dictionary] = []
var _was_low := {}
var _was_empty := false


func _init(custom_rules := {}) -> void:
	configure(custom_rules)


func configure(custom_rules := {}) -> void:
	rules = _merge_rules(DEFAULT_RULES, custom_rules)
	need_defs = []
	need_by_id = {}
	for row in rules.get("needs", []):
		if row is Dictionary and row.has("id"):
			var d: Dictionary = row.duplicate(true)
			need_defs.append(d)
			need_by_id[str(d.id)] = d
	reset()


static func _merge_rules(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in over:
		var v = over[k]
		if v is Dictionary and out.get(k) is Dictionary and k != "items":
			out[k] = _merge_rules(out[k], v)
		elif v is Dictionary:
			out[k] = v.duplicate(true)
		elif v is Array:
			out[k] = v.duplicate(true)
		else:
			out[k] = v
	return out


func reset() -> void:
	var clk: Dictionary = rules.clock
	var wal: Dictionary = rules.wallet
	var pwr: Dictionary = rules.power
	hour = float(clk.get("start_hour", 8.1))
	day = 1
	cash = int(wal.get("start", 5000))
	road_pay_earned = 0
	distance_m = 0.0
	needs = {}
	for d in need_defs:
		needs[str(d.id)] = clampf(float(d.get("start", 100.0)), 0.0, 100.0)
	power = clampf(float(pwr.get("start", 100.0)), 0.0, 100.0)
	caffeine = 0.0
	_provisions.clear()
	charging = {}
	_sync_low_memory()


func _sync_low_memory() -> void:
	_was_low = {}
	for d in need_defs:
		var id := str(d.id)
		_was_low[id] = float(needs.get(id, 100.0)) < float(d.get("low_at", 20.0))
	var pwr: Dictionary = rules.power
	var pid := str(pwr.get("id", "battery"))
	_was_low[pid] = power < float(pwr.get("low_at", 20.0))
	_was_empty = power <= 0.0


## Clock scaling factor on open highway: slows biological/clock time at cruise speed without affecting mileage or battery.
func route_clock(speed_mps: float) -> float:
	var clk: Dictionary = rules.clock
	var slow := float(clk.get("highway_slow_speed", 3.0))
	var fast := float(clk.get("highway_fast_speed", 14.0))
	var min_s := float(clk.get("highway_min_scale", 0.2))
	if fast <= slow:
		return 1.0
	var s := smoothstep(slow, fast, absf(speed_mps))
	return 1.0 - (1.0 - min_s) * s


func _advance_hour(delta_hours: float) -> void:
	if delta_hours <= 0.0 or not is_finite(delta_hours):
		return
	var hpd := maxf(1.0, float(rules.clock.get("hours_per_day", 24.0)))
	var total := hour + delta_hours
	day += floori(total / hpd)
	hour = fposmod(total, hpd)


## Total elapsed hours across days, suitable as a `Line.clock` callable.
func total_hours() -> float:
	return float(day - 1) * maxf(1.0, float(rules.clock.get("hours_per_day", 24.0))) + hour


## Advances the clock by `delta_hours` without draining needs.
func advance_hours(delta_hours: float) -> void:
	_advance_hour(delta_hours)


func _apply_road_pay(prev_m: float, next_m: float) -> int:
	var wal: Dictionary = rules.wallet
	var every := float(wal.get("road_pay_every_m", 0.0))
	var pay := int(wal.get("road_pay_amount", 0))
	if every <= 0.0 or pay <= 0 or next_m <= prev_m:
		return 0
	var prev_blocks := int(floor(prev_m / every))
	var next_blocks := int(floor(next_m / every))
	var earned := maxi(0, next_blocks - prev_blocks) * pay
	if earned > 0:
		cash += earned
		road_pay_earned += earned
	return earned


## Advances clock, needs, power, mileage, road pay, and active charging.
## `moved_m`: if >= 0, uses exact measured displacement (in metres) for mileage & power; otherwise `abs(speed_mps) * dt`.
## Returns `{notices: Array[String], road_pay: int, charge_done: bool, dt_scaled: float}`.
func step(dt: float, speed_mps: float, walking := false, clock_scale := 1.0, on_highway := false, moved_m := -1.0) -> Dictionary:
	var notices: Array[String] = []
	if dt <= 0.0 or not is_finite(dt):
		return {"notices": notices, "road_pay": 0, "charge_done": false, "dt_scaled": 0.0}
	var rate := route_clock(speed_mps) if (on_highway and not walking) else maxf(0.0, clock_scale)
	var dt_scaled := dt * rate
	var sph := maxf(1.0, float(rules.clock.get("seconds_per_hour", 180.0)))
	_advance_hour(dt_scaled / sph)

	var spd := absf(speed_mps)
	var caf: Dictionary = rules.caffeine
	var caf_need := str(caf.get("need", "energy"))
	var caf_decay := maxf(0.001, float(caf.get("decay_s", 24.0)))
	var fading := minf(caffeine, dt_scaled / caf_decay) if caffeine > 0.0 else 0.0
	caffeine = maxf(0.0, caffeine - fading)

	for d in need_defs:
		var id := str(d.id)
		var drain_s := float(d.get("drain_s", 0.0))
		if drain_s <= 0.0:
			continue
		var load := float(d.get("drive_mult", 1.0))
		if walking:
			var run_spd := float(d.get("run_speed", INF))
			var walk_spd := float(d.get("walk_speed", 0.0))
			if spd > run_spd:
				load = float(d.get("run_mult", d.get("walk_mult", 1.0)))
			elif spd > walk_spd:
				load = float(d.get("walk_mult", 1.0))
			else:
				load = float(d.get("idle_mult", d.get("walk_mult", 1.0)))
		var val := float(needs.get(id, 100.0)) - (dt_scaled * load) / drain_s
		if bool(d.get("caffeine_affected", false)) or id == caf_need:
			val -= fading
		needs[id] = clampf(val, 0.0, 100.0)

	var road_pay := 0
	var charge_done := false
	var pwr: Dictionary = rules.power
	var dist := moved_m if (moved_m >= 0.0 and is_finite(moved_m)) else spd * dt
	# Walking can leave the vehicle plugged in. Driving, including a simulated leg, cannot.
	if not walking and dist > 0.0 and is_charging():
		stop_charge()
	if not charging.is_empty():
		var connected := minf(dt, float(charging.left))
		var left := float(charging.left) - connected
		var dur := maxf(0.001, float(charging.duration))
		var from := float(charging.from)
		var curve := float(pwr.get("charge_curve", 1.43))
		var f := 1.0 - left / dur
		power = clampf(from + (100.0 - from) * (1.0 - pow(1.0 - f, curve)), 0.0, 100.0)
		var charge_sph := maxf(1.0, float(pwr.get("charge_clock_s_per_h", 60.0)))
		_advance_hour(connected / charge_sph)
		charging.left = left
		if left <= 0.0:
			power = 100.0
			charging = {}
			charge_done = true
			var done_txt := str(pwr.get("charge_done_notice", "Charging complete · 100%"))
			if done_txt != "":
				notices.append(done_txt)
	elif not walking and dist > 0.0:
		var prev_m := distance_m
		distance_m += dist
		road_pay = _apply_road_pay(prev_m, distance_m)
		var range_m := maxf(1.0, float(pwr.get("range_m", 492459.264)))
		var pen_from := float(pwr.get("speed_penalty_from", 30.0))
		var pen_rate := float(pwr.get("speed_penalty_rate", 0.018))
		var factor := 1.0 + maxf(0.0, spd - pen_from) * pen_rate
		power = clampf(power - (dist * 100.0 / range_m) * factor, 0.0, 100.0)

	notices.append_array(collect_low_notices())
	return {"notices": notices, "road_pay": road_pay, "charge_done": charge_done, "dt_scaled": dt_scaled}


## Returns newly-triggered low notices (edge-triggered with hysteresis so nothing spams).
func collect_low_notices() -> Array[String]:
	var out: Array[String] = []
	for d in need_defs:
		var id := str(d.id)
		var val := float(needs.get(id, 100.0))
		var low_at := float(d.get("low_at", 20.0))
		var was := bool(_was_low.get(id, false))
		if val < low_at and not was:
			_was_low[id] = true
			var txt := str(d.get("low_notice", ""))
			if txt != "":
				out.append(txt)
		elif val >= low_at + LOW_HYSTERESIS and was:
			_was_low[id] = false
	var pwr: Dictionary = rules.power
	var pid := str(pwr.get("id", "battery"))
	var p_low := float(pwr.get("low_at", 20.0))
	if power <= 0.0 and not _was_empty:
		_was_empty = true
		_was_low[pid] = true
		var etxt := str(pwr.get("empty_notice", ""))
		if etxt != "":
			out.append(etxt)
	elif power > 0.0 and _was_empty:
		_was_empty = false
	if power > 0.0 and power < p_low and not bool(_was_low.get(pid, false)):
		_was_low[pid] = true
		var ltxt := str(pwr.get("low_notice", ""))
		if ltxt != "":
			out.append(ltxt)
	elif power >= p_low + LOW_HYSTERESIS and bool(_was_low.get(pid, false)):
		_was_low[pid] = false
	return out


## Applies one coffee/caffeine boost (capped so caffeine cannot stack infinitely).
func apply_caffeine() -> float:
	var caf: Dictionary = rules.caffeine
	var nid := str(caf.get("need", "energy"))
	if not needs.has(nid):
		return 0.0
	var step_v := float(caf.get("step", 6.0))
	var cap_v := float(caf.get("cap", 18.0))
	var cur := float(needs[nid])
	var gain := minf(step_v, minf(100.0 - cur, cap_v - caffeine))
	if gain <= 0.0:
		return 0.0
	needs[nid] = clampf(cur + gain, 0.0, 100.0)
	caffeine += gain
	return gain


## Consumes an item from `rules.items`. When `portions <= 0`, consumes the whole item (`item.portions`).
func consume(kind: String, portions := -1) -> bool:
	var items: Dictionary = rules.get("items", {})
	if not items.has(kind):
		return false
	var spec: Dictionary = items[kind]
	var n := portions if portions > 0 else maxi(1, int(spec.get("portions", 1)))
	var per: Dictionary = spec.get("per_portion", {})
	var use_caf := bool(spec.get("caffeine", false))
	for _i in n:
		for nid in per:
			var id := str(nid)
			if needs.has(id):
				needs[id] = clampf(float(needs[id]) + float(per[nid]), 0.0, 100.0)
		if use_caf:
			apply_caffeine()
	_sync_low_memory()
	return true


## Keep items for later. The caller owns the bill, including any repeat-order policy.
## The most recent order goes in front, retaining menu order within one purchase.
func pack_order(rows: Array, source := "") -> int:
	var batch: Array[Dictionary] = []
	for row in rows:
		var kind := str(row.get("item", "")) if row is Dictionary else str(row)
		var item: Dictionary = rules.items.get(kind, {})
		if str(item.get("action", "")).is_empty(): continue
		var label := str(item.get("name", kind))
		if row is Dictionary: label = str(row.get("name", label))
		batch.append({"kind": kind, "name": label, "source": source, "remaining": maxi(1, int(item.get("portions", 1)))})
	_provisions.assign(batch + _provisions)
	return batch.size()


## A copy for the HUD or for placing a prop. An empty dictionary means there is none.
func serving(action: String) -> Dictionary:
	for row in _provisions:
		if rules.items[row.kind].action == action: return row.duplicate()
	return {}


## Call once on contact. The returned serving has its new count, including zero for the last bite.
func take_portion(action: String) -> Dictionary:
	for i in _provisions.size():
		var row: Dictionary = _provisions[i]
		if rules.items[row.kind].action != action: continue
		if not consume(row.kind, 1): return {}
		row.remaining -= 1
		if row.remaining <= 0: _provisions.remove_at(i)
		return row.duplicate()
	return {}


func _restore_provisions(saved) -> void:
	_provisions.clear()
	if not saved is Array: return
	for row in saved:
		if not row is Dictionary: continue
		var kind := str(row.get("kind", ""))
		var item: Dictionary = rules.items.get(kind, {})
		if str(item.get("action", "")).is_empty(): continue
		var left = row.get("remaining", 0)
		if not (left is int or left is float) or not is_finite(left) or left < 1: continue
		_provisions.append({"kind": kind, "name": str(row.get("name", item.get("name", kind))),
			"source": str(row.get("source", "")), "remaining": int(minf(left, maxi(1, int(item.get("portions", 1)))))})


## Applies a list of ordered menu rows (each with optional `item` matching `rules.items`).
func apply_order(rows: Array) -> int:
	var applied := 0
	for row in rows:
		var kind := str(row.get("item", "")) if row is Dictionary else str(row)
		if kind != "" and consume(kind):
			applied += 1
	return applied


func sleep_length() -> float:
	var r: Dictionary = rules.rest
	var caf_need := str(rules.caffeine.get("need", "energy"))
	var e := float(needs.get(caf_need, 100.0))
	var tired := float(r.get("tired_below", 17.0))
	var night_from := float(r.get("night_from", 19.0))
	var night_to := float(r.get("night_to", 6.0))
	var is_night := (hour >= night_from or hour < night_to) if night_from > night_to else (hour >= night_from and hour < night_to)
	return float(r.get("long_hours", 8.0)) if (e < tired or is_night) else float(r.get("short_hours", 2.0))


func room_rate(hours: float) -> int:
	var r: Dictionary = rules.rest
	return int(r.get("long_price", 5400)) if hours >= float(r.get("long_hours", 8.0)) else int(r.get("short_price", 1800))


## Sleeps for `hours` (if <= 0, picks `sleep_length()`). Clears caffeine debt before restoring needs.
func sleep(hours := -1.0, hotel := false, breakfast := false) -> Dictionary:
	var dur := hours if hours > 0.0 else sleep_length()
	var caf_need := str(rules.caffeine.get("need", "energy"))
	if needs.has(caf_need) and caffeine > 0.0:
		needs[caf_need] = maxf(0.0, float(needs[caf_need]) - caffeine)
	caffeine = 0.0
	_advance_hour(dur)
	var r: Dictionary = rules.rest
	var bf_from := float(r.get("breakfast_from", 6.0))
	var bf_to := float(r.get("breakfast_to", 11.0))
	var meal_served := breakfast and hour >= bf_from and hour < bf_to
	for d in need_defs:
		var id := str(d.id)
		var cur := float(needs.get(id, 100.0))
		if meal_served and d.has("breakfast_to"):
			cur = float(d.breakfast_to)
		elif hotel and d.has("hotel_to"):
			cur = float(d.hotel_to)
		elif hotel and d.has("hotel_per_h"):
			cur += dur * float(d.hotel_per_h)
		elif d.has("sleep_per_h"):
			cur += dur * float(d.sleep_per_h)
		needs[id] = clampf(cur, 0.0, 100.0)
	_sync_low_memory()
	return {
		"hours": dur,
		"hotel": hotel,
		"breakfast_served": meal_served,
		"hour": hour,
		"day": day,
		"energy": float(needs.get(caf_need, 100.0)),
	}


## Starts electric charging (timed curve) or performs instant fuel refill.
func start_charge() -> Dictionary:
	var pwr: Dictionary = rules.power
	if power >= 99.99:
		return {"ok": false, "full": true, "message": "Fully charged"}
	if bool(pwr.get("electric", true)):
		var base_s := float(pwr.get("charge_base_s", 3.0))
		var per_pct := float(pwr.get("charge_per_pct_s", 0.36))
		var dur := ceilf(base_s + (100.0 - power) * per_pct)
		charging = {"from": power, "duration": dur, "left": dur}
		return {"ok": true, "charging": true, "duration": dur, "message": "Charging · %ds" % int(dur)}
	power = 100.0
	_advance_hour(float(pwr.get("fuel_hours", 0.1)))
	_sync_low_memory()
	return {"ok": true, "charging": false, "duration": 0.0, "message": "Tank full"}


func stop_charge() -> void:
	charging = {}


func is_charging() -> bool:
	return not charging.is_empty()


## Restroom break: restores the configured restroom need to 100 and advances the clock.
func service_restroom() -> Dictionary:
	var r: Dictionary = rules.rest
	var nid := str(r.get("restroom_need", "comfort"))
	if needs.has(nid):
		needs[nid] = 100.0
	_advance_hour(float(r.get("restroom_hours", 0.08)))
	_sync_low_memory()
	return {"ok": true, "need": nid, "message": "Restroom break"}


## Emergency roadside assistance when power is empty (or very low): never strands the player, free of charge.
func rescue_power() -> Dictionary:
	var pwr: Dictionary = rules.power
	var lvl := float(pwr.get("rescue_level", 8.0))
	var hrs := float(pwr.get("rescue_hours", 0.5))
	charging = {}
	power = maxf(power, lvl)
	_advance_hour(hrs)
	_sync_low_memory()
	return {
		"ok": true,
		"power": power,
		"hours": hrs,
		"message": str(pwr.get("rescue_notice", "Emergency roadside assistance · +8% charge")),
	}


## Returns all needs currently below their service threshold, ordered most urgent first
## (power first when low, then biological needs sorted by ascending value / service_at ratio).
func urgent_needs() -> Array[String]:
	var out: Array[String] = []
	var pwr: Dictionary = rules.power
	var p_at := float(pwr.get("service_at", 22.0))
	if power < p_at:
		out.append(str(pwr.get("id", "battery")))
	var ranked := []
	for d in need_defs:
		var id := str(d.id)
		var s_at := float(d.get("service_at", 22.0))
		var v := float(needs.get(id, 100.0))
		if v < s_at:
			ranked.append([v / maxf(1.0, s_at), id])
	ranked.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for row in ranked:
		out.append(str(row[1]))
	return out


## Returns the most urgent service needed (`""` when everything is comfortable), using service thresholds.
func needs_service() -> String:
	var ordered := urgent_needs()
	return ordered[0] if not ordered.is_empty() else ""


## Deterministic leg simulation using the exact same `step()` loop as real driving.
## Optional `opts`: `dt` (1.0), `on_highway` (true), `clock_scale` (1.0), `service_every_m` (0 = no auto-stops),
## `service_stops` (Array of metre offsets where services exist).
func simulate_leg(leg_m: float, speed_mps := 24.0, opts := {}) -> Dictionary:
	var out := {
		"distance_m": 0.0,
		"road_pay": 0,
		"stops": [],
		"notices": [],
	}
	if leg_m <= 0.0 or speed_mps <= 0.0:
		return out
	var dt := clampf(float(opts.get("dt", 1.0)), 0.05, 5.0)
	var on_hw := bool(opts.get("on_highway", true))
	var clk_scale := float(opts.get("clock_scale", 1.0))
	var stop_every := float(opts.get("service_every_m", 0.0))
	var stop_list: Array = opts.get("service_stops", [])
	var next_stop_idx := 0
	var next_periodic := stop_every if stop_every > 0.0 else INF
	var covered := 0.0
	var pwr: Dictionary = rules.power
	var pid := str(pwr.get("id", "battery"))
	var restroom_need := str(rules.rest.get("restroom_need", "comfort"))
	var caf_need := str(rules.caffeine.get("need", "energy"))
	while covered < leg_m:
		var slice_m := minf(speed_mps * dt, leg_m - covered)
		var slice_dt := slice_m / speed_mps
		var res := step(slice_dt, speed_mps, false, clk_scale, on_hw, slice_m)
		covered += slice_m
		out.distance_m += slice_m
		out.road_pay += int(res.road_pay)
		for n in res.notices:
			out.notices.append(n)
		# Check if an assisted stop is reached.
		var at_stop := false
		if not stop_list.is_empty():
			while next_stop_idx < stop_list.size() and float(stop_list[next_stop_idx]) <= covered:
				at_stop = true
				next_stop_idx += 1
		elif covered >= next_periodic:
			at_stop = true
			next_periodic += stop_every
		if at_stop and needs_service() != "":
			var did := []
			if power < float(pwr.get("service_at", 22.0)):
				var ch := start_charge()
				if ch.get("charging", false):
					var rem := float(ch.duration)
					while is_charging() and rem > -1.0:
						step(minf(1.0, maxf(0.1, float(charging.get("left", 0.1)))), 0.0, false, 1.0, false, 0.0)
						rem -= 1.0
				did.append(pid)
			if needs.has(restroom_need) and float(needs[restroom_need]) < float(need_by_id[restroom_need].get("service_at", 30.0)):
				service_restroom()
				did.append(restroom_need)
			for kind in ["water", "meal", "food", "coffee"]:
				var item: Dictionary = rules.get("items", {}).get(kind, {})
				if item.is_empty():
					continue
				var per: Dictionary = item.get("per_portion", {})
				var want := false
				for nid in per:
					var id := str(nid)
					if float(per[nid]) > 0.0 and need_by_id.has(id) and float(needs.get(id, 100.0)) < float(need_by_id[id].get("service_at", 25.0)):
						want = true
						break
				if not want and bool(item.get("caffeine", false)) and need_by_id.has(caf_need) and float(needs.get(caf_need, 100.0)) < 18.0:
					want = true
				if want:
					var cost := int(item.get("price", 0))
					if cash >= cost:
						cash -= cost
						consume(kind)
						did.append(kind)
			if needs.has(caf_need) and float(needs[caf_need]) < float(need_by_id[caf_need].get("service_at", 34.0)):
				sleep(float(rules.rest.get("short_hours", 2.0)), false, false)
				did.append("rest")
			if not did.is_empty():
				out.stops.append({"at_m": covered, "actions": did})
		elif bool(opts.get("rescue_if_empty", false)) and power <= 0.0:
			rescue_power()
			out.stops.append({"at_m": covered, "actions": ["rescue"]})
	return out


## Lifts needs and power that lie below `levels` ({id: level}) up to them and leaves the others alone. For a road that was skipped:
## the stops on it were made, too, and nobody is set down with an empty battery.
func raise_to(levels: Dictionary) -> void:
	var pid := str(rules.power.get("id", "battery"))
	for id in levels:
		var to := clampf(float(levels[id]), 0.0, 100.0)
		if str(id) == pid: power = maxf(power, to)
		elif needs.has(id): needs[id] = maxf(float(needs[id]), to)
	_sync_low_memory()


func need_value(id: String) -> float:
	if id == str(rules.power.get("id", "battery")):
		return power
	return float(needs.get(id, 0.0))


func set_need(id: String, value: float) -> void:
	var v := clampf(value, 0.0, 100.0)
	if id == str(rules.power.get("id", "battery")):
		power = v
	elif needs.has(id):
		needs[id] = v
	_sync_low_memory()


func gauges() -> Array:
	var out := []
	for d in need_defs:
		var id := str(d.id)
		var v := float(needs.get(id, 100.0))
		out.append({"id": id, "value": v, "low": v < float(d.get("low_at", 20.0))})
	var pwr: Dictionary = rules.power
	var pid := str(pwr.get("id", "battery"))
	out.append({"id": pid, "value": power, "low": power < float(pwr.get("low_at", 20.0))})
	return out


func clock_text() -> String:
	var hpd := int(round(float(rules.clock.get("hours_per_day", 24.0))))
	var total_mins := int(round(hour * 60.0)) % (hpd * 60)
	if total_mins < 0:
		total_mins += hpd * 60
	var whole := total_mins / 60
	var mins := total_mins % 60
	if not bool(rules.clock.get("use_12h", true)):
		return "%02d:%02d" % [whole, mins]
	var h12 := whole % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mins, "AM" if whole < 12 else "PM"]


func format_money(amount: int) -> String:
	var cur: Dictionary = rules.currency
	var sym := str(cur.get("symbol", "$"))
	var unit := maxi(1, int(cur.get("minor_unit", 100)))
	var dec := maxi(0, int(cur.get("decimals", 2)))
	var neg := "-" if amount < 0 else ""
	var abs_v := absi(amount)
	var body := ""
	if dec == 0 or unit == 1:
		body = "%d" % abs_v
	else:
		body = ("%d.%0" + str(dec) + "d") % [abs_v / unit, abs_v % unit]
	var group := str(cur.get("group", ""))
	if group != "":
		for i in range(body.get_slice(".", 0).length() - 3, 0, -3):
			body = body.insert(i, group)
		if bool(cur.get("suffix", false)) and sym != "" and not sym.begins_with(" "): sym = " " + sym
	return (neg + body + sym) if bool(cur.get("suffix", false)) else (neg + sym + body)


func snapshot() -> Dictionary:
	return {
		"hour": hour,
		"day": day,
		"cash": cash,
		"road_pay_earned": road_pay_earned,
		"distance_m": distance_m,
		"needs": needs.duplicate(true),
		"power": power,
		"caffeine": caffeine,
		"charging": charging.duplicate(true),
		"provisions": _provisions.duplicate(true),
	}


func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	if from.has("hour") and is_finite(float(from.hour)):
		hour = fposmod(float(from.hour), maxf(1.0, float(rules.clock.get("hours_per_day", 24.0))))
	if from.has("day"):
		day = maxi(1, int(from.day))
	if from.has("cash"):
		cash = int(from.cash)
	if from.has("road_pay_earned"):
		road_pay_earned = maxi(0, int(from.road_pay_earned))
	if from.has("distance_m") and is_finite(float(from.distance_m)):
		distance_m = maxf(0.0, float(from.distance_m))
	if from.get("needs") is Dictionary:
		for d in need_defs:
			var id := str(d.id)
			if from.needs.has(id) and is_finite(float(from.needs[id])):
				needs[id] = clampf(float(from.needs[id]), 0.0, 100.0)
	if from.has("power") and is_finite(float(from.power)):
		power = clampf(float(from.power), 0.0, 100.0)
	if from.has("caffeine") and is_finite(float(from.caffeine)):
		caffeine = clampf(float(from.caffeine), 0.0, float(rules.caffeine.get("cap", 18.0)))
	_restore_provisions(from.get("provisions", []))
	if from.get("charging") is Dictionary and from.charging.has("left") and float(from.charging.left) > 0.0:
		charging = from.charging.duplicate(true)
	else:
		charging = {}
	_sync_low_memory()
