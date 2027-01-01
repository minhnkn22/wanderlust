extends RefCounted
## Data-driven journey state: opening cards, pins, ticket payment, 17 preview checkpoint flags,
## labelled advances across unbuilt legs, end card, free roam, and live Trip simulation
## (needs, scaled clock, wallet, road pay, battery, consumables, rest, and low-need notices).
## No place name or array-index special cases: a second location works with data files alone.

const Trip := preload("res://addons/anka_world/journey/trip.gd")
const Line := preload("res://addons/anka_world/journey/line.gd")

const TIPS := [0, 10, 15, 20]
const METRES_PER_MILE := 1609.344

var trip := Trip.new()
var line := Line.new()
var world_ask: Callable
var data := {}
var venues := {}
var checkpoints := []
var stages := []
var opening_cards := []
var service_stops := []
var _services_by_stretch := {}

var active_scene := ""
var traveller_name := "traveller"
var photos := 0

var hour: float:
	get: return trip.hour
	set(v): trip.hour = v
var day: int:
	get: return trip.day
	set(v): trip.day = maxi(1, v)
var cash_cents: int:
	get: return trip.cash
	set(v): trip.cash = v
var road_pay_cents: int:
	get: return trip.road_pay_earned
	set(v): trip.road_pay_earned = maxi(0, v)
var food: float:
	get: return trip.need_value("food")
	set(v): trip.set_need("food", v)
var water: float:
	get: return trip.need_value("water")
	set(v): trip.set_need("water", v)
var energy: float:
	get: return trip.need_value("energy")
	set(v): trip.set_need("energy", v)
var comfort: float:
	get: return trip.need_value("comfort")
	set(v): trip.set_need("comfort", v)
var battery: float:
	get: return trip.need_value("battery")
	set(v): trip.set_need("battery", v)
var caffeine: float:
	get: return trip.caffeine
	set(v): trip.caffeine = maxf(0.0, v)
var driven_metres: float:
	get: return trip.distance_m
	set(v): trip.distance_m = maxf(0.0, v)

# Preview flags stay strictly separate from production stamps.
var preview_stamps := {}
var stamps := {}
var paid_venues := {}
var checked_in_venues := {}
var applied_legs := {}
var leg_driven_m := 0.0
var card_index := 0
var end_card_open := false
var ending_waits_for_photo := false
var free_roam := false
var last_notice := ""


func open(journey_path: String) -> bool:
	var raw := FileAccess.get_file_as_string(journey_path)
	if raw == "":
		push_error("Could not read journey file: " + journey_path)
		return false
	var parsed = JSON.parse_string(raw)
	if not parsed is Dictionary:
		push_error("Invalid JSON in journey file: " + journey_path)
		return false
	var venue_map := {}
	for vpath in parsed.get("venues", []):
		var vraw := FileAccess.get_file_as_string(str(vpath))
		var vdata = JSON.parse_string(vraw)
		if not vdata is Dictionary or not vdata.has("id"):
			push_error("Invalid venue record: " + str(vpath))
			return false
		venue_map[str(vdata.id)] = vdata
	var ok_open := open_dict(parsed, venue_map)
	if ok_open:
		var services_path := str(parsed.get("services", "res://data/services.json"))
		if FileAccess.file_exists(services_path):
			open_services(services_path)
	return ok_open


func open_services(services_path: String) -> bool:
	var raw := FileAccess.get_file_as_string(services_path)
	if raw == "":
		return false
	var parsed = JSON.parse_string(raw)
	if not parsed is Dictionary or not parsed.get("stops") is Array:
		return false
	set_service_stops(parsed.stops)
	return true


func set_service_stops(stops: Array) -> void:
	service_stops = stops.duplicate(true)
	_services_by_stretch.clear()
	for s in service_stops:
		if s is Dictionary and str(s.get("stretch", "")) != "":
			_services_by_stretch.get_or_add(str(s.stretch), []).append(s)


func services_in_stretch(stretch_id: String) -> Array:
	return _services_by_stretch.get(stretch_id, [])


func nearest_service(stretch_id: String, pos: Vector3, max_dist := -1.0) -> Dictionary:
	if stretch_id == "":
		return {}
	var best := {}
	var best_d := INF
	for s in services_in_stretch(stretch_id):
		var at = s.get("at", [])
		if not at is Array or at.size() < 2:
			continue
		var limit := max_dist if max_dist > 0.0 else float(s.get("radius", 28.0))
		var d := Vector2(pos.x - float(at[0]), pos.z - float(at[1])).length()
		if d <= limit and d < best_d:
			best_d = d
			best = s
	return best


func service_label(stop: Dictionary) -> String:
	if trip.is_charging():
		return "Unplug (%d%%)" % roundi(battery)
	var kinds: Array = stop.get("services", [])
	if kinds.has("charge"):
		return "Charge here · %s" % str(stop.get("name", "Charger"))
	if kinds.has("fuel"):
		return "Charge / fuel here · %s" % str(stop.get("name", "Fuel stop"))
	if kinds.has("restroom"):
		return "Use restroom · %s" % str(stop.get("name", "Restroom"))
	if kinds.has("lodging") or kinds.has("hotel") or kinds.has("motel") or kinds.has("rest"):
		return "Rest here · %s" % str(stop.get("name", "Lodging"))
	if kinds.has("food") or kinds.has("cafe") or kinds.has("restaurant") or kinds.has("market"):
		return "Food & drink · %s" % str(stop.get("name", "Cafe"))
	if kinds.has("water"):
		return "Get water · %s" % str(stop.get("name", "Water"))
	return "Use service"


func service_matches_need(stop: Dictionary, need_id: String) -> bool:
	var kinds: Array = stop.get("services", [])
	if kinds.is_empty() or need_id == "":
		return false
	var pid := str(trip.rules.power.get("id", "battery"))
	var r_need := str(trip.rules.rest.get("restroom_need", "comfort"))
	if need_id == pid:
		return kinds.has("charge") or kinds.has("fuel")
	if need_id == r_need:
		return kinds.has("restroom")
	match need_id:
		"food":
			return kinds.has("food") or kinds.has("cafe") or kinds.has("restaurant") or kinds.has("market")
		"water":
			return kinds.has("water") or kinds.has("cafe") or kinds.has("food") or kinds.has("market")
		"energy":
			return kinds.has("lodging") or kinds.has("hotel") or kinds.has("motel") or kinds.has("rest")
	return false


func _service_item_for(stop: Dictionary, need_id: String) -> String:
	var items: Dictionary = trip.rules.get("items", {})
	var kinds: Array = stop.get("services", [])
	if need_id == "food":
		var prefer_meal := (kinds.has("cafe") or kinds.has("restaurant")) and items.has("meal")
		if prefer_meal:
			var meal_price := int(items.meal.get("price", 0))
			if cash_cents >= meal_price or not items.has("food"):
				return "meal"
		return "food" if items.has("food") else ("meal" if items.has("meal") else "")
	if need_id == "water":
		return "water" if items.has("water") else ""
	return ""


func service_cost(stop: Dictionary, need_id: String) -> int:
	if stop.is_empty() or need_id == "":
		return 0
	var pid := str(trip.rules.power.get("id", "battery"))
	var r_need := str(trip.rules.rest.get("restroom_need", "comfort"))
	if need_id == pid or need_id == r_need:
		return 0
	var prices: Dictionary = stop.get("prices", {})
	if need_id == "energy":
		var hrs := trip.sleep_length()
		var long_h := float(trip.rules.rest.get("long_hours", 8.0))
		if hrs >= long_h and prices.has("rest_long"):
			return int(prices.rest_long)
		if hrs < long_h and prices.has("rest_short"):
			return int(prices.rest_short)
		return trip.room_rate(hrs)
	if prices.has(need_id):
		return int(prices[need_id])
	var item_key := _service_item_for(stop, need_id)
	if item_key != "":
		return int(trip.rules.get("items", {}).get(item_key, {}).get("price", 0))
	return 0


func can_afford_service(stop: Dictionary, need_id: String) -> bool:
	return cash_cents >= service_cost(stop, need_id)


## Finds the first urgent need (ordered by Trip.urgent_needs) that has a reachable stop ahead.
## Returns `{"need": String, "stop": Dictionary}` or `{}` when no urgent need has a stop ahead.
func pick_best_service_stop(stretch_id: String, car_pos: Vector3, heading: Vector3, refused := {}, extra_stretches := []) -> Dictionary:
	for need in trip.urgent_needs():
		var cand := pick_service_stop(stretch_id, car_pos, heading, need, refused, extra_stretches)
		if not cand.is_empty():
			return {"need": need, "stop": cand}
	return {}


func service_reason_text(need_id: String) -> String:
	var pid := str(trip.rules.power.get("id", "battery"))
	if need_id == pid:
		return "low battery" if bool(trip.rules.power.get("electric", true)) else "low fuel"
	match need_id:
		"comfort": return "restroom break"
		"food": return "food stop"
		"water": return "water stop"
		"energy": return "rest stop"
	return need_id


## Picks the ahead service stop in `stretch_id` (and optionally upcoming `extra_stretches`
## formatted as `[{"id": sid, "offset": Vector2(dx, dz)}]`) for `need_id`, skipping `refused`.
## For power/battery, picks the LAST reachable stop before reserve runs out (so we don't stop early if a further one is safely reachable).
func pick_service_stop(stretch_id: String, car_pos: Vector3, heading: Vector3, need_id: String, refused := {}, extra_stretches := []) -> Dictionary:
	if stretch_id == "" or need_id == "":
		return {}
	var flat_h := Vector2(heading.x, heading.z)
	if flat_h.length_squared() > 1e-6:
		flat_h = flat_h.normalized()
	else:
		flat_h = Vector2(0.0, -1.0)
	var groups := [{"id": stretch_id, "offset": Vector2.ZERO, "ahead_stretch": false}]
	for row in extra_stretches:
		if row is Dictionary and str(row.get("id", "")) != "":
			groups.append({"id": str(row.id), "offset": row.get("offset", Vector2.ZERO), "ahead_stretch": true})
	var ahead := []
	for grp in groups:
		var sid_group: String = grp.id
		var off: Vector2 = grp.offset
		var is_next: bool = grp.ahead_stretch
		var max_dist := 14000.0 if is_next else 6500.0
		for sv in services_in_stretch(sid_group):
			var sid := str(sv.get("id", ""))
			if sid == "" or bool(refused.get(sid, false)):
				continue
			if not service_matches_need(sv, need_id):
				continue
			var at: Array = sv.get("at", [])
			if at.size() < 2:
				continue
			var wx := float(at[0]) + off.x
			var wz := float(at[1]) + off.y
			var delta := Vector2(wx - car_pos.x, wz - car_pos.z)
			var dist := delta.length()
			if dist < 24.0 or dist > max_dist:
				continue
			if not is_next and delta.normalized().dot(flat_h) < 0.15:
				continue
			var entry: Dictionary = sv.duplicate(true)
			entry["local_at"] = [wx, wz]
			ahead.append([dist, entry])
	if ahead.is_empty():
		return {}
	ahead.sort_custom(func(a, b): return a[0] < b[0])
	var pid := str(trip.rules.power.get("id", "battery"))
	if need_id == pid:
		var electric := bool(trip.rules.power.get("electric", true))
		var range_m := float(trip.rules.power.get("range_m", 492459.264))
		var rem_m := (trip.power / 100.0) * range_m
		var safe_m := maxf(0.0, rem_m - 4000.0)
		# For EVs, prefer real charging stations over plain fuel stops whenever one is reachable.
		var pool := ahead
		if electric:
			var chargers := ahead.filter(func(r): return (r[1].get("services", []) as Array).has("charge"))
			if not chargers.is_empty():
				pool = chargers
		# Prefer a suitable stop in the current stretch before deferring to the next stretch.
		var local_pool := pool.filter(func(r): return str(r[1].get("stretch", "")) == stretch_id)
		var pick_from := local_pool if not local_pool.is_empty() else pool
		var chosen: Dictionary = {}
		for row in pick_from:
			if float(row[0]) <= safe_m:
				chosen = row[1]
		if not chosen.is_empty():
			return chosen
		# If already inside reserve margin, take the nearest stop ahead we can still reach (or closest).
		return pick_from[0][1]
	return ahead[0][1]


func use_service(stop: Dictionary, need_id := "") -> Dictionary:
	if trip.is_charging():
		trip.stop_charge()
		var msg := "Unplugged · %d%%" % roundi(battery)
		last_notice = msg
		return {"ok": true, "gained": false, "action": "unplug", "message": msg}
	if stop.is_empty():
		return {"ok": false}
	var kinds: Array = stop.get("services", [])
	var pid := str(trip.rules.power.get("id", "battery"))
	var r_need := str(trip.rules.rest.get("restroom_need", "comfort"))
	var target := need_id
	if target == "":
		var wants_power := kinds.has("charge") or kinds.has("fuel")
		if wants_power and (not kinds.has("restroom") or battery < 99.0 or comfort >= 30.0):
			target = pid
		elif kinds.has("restroom"):
			target = r_need
		elif service_matches_need(stop, "energy") and energy < 80.0:
			target = "energy"
		elif service_matches_need(stop, "food") and food <= water:
			target = "food"
		elif service_matches_need(stop, "water"):
			target = "water"
	if target == "" or not service_matches_need(stop, target):
		return {"ok": false, "reason": "unsupported"}
	if target == pid:
		var ch := trip.start_charge()
		last_notice = str(ch.get("message", ""))
		ch["action"] = "charge"
		ch["gained"] = bool(ch.get("ok", false))
		return ch
	if target == r_need:
		var before_r := float(trip.needs.get(r_need, 100.0))
		if before_r >= 99.9:
			return {"ok": false, "reason": "full", "gained": false}
		var rr := trip.service_restroom()
		var gained_r := float(trip.needs.get(r_need, 100.0)) > before_r + 0.01
		last_notice = str(rr.get("message", "Restroom break"))
		rr["action"] = "restroom"
		rr["gained"] = gained_r
		rr["ok"] = bool(rr.get("ok", false)) and gained_r
		return rr
	if target == "food" or target == "water":
		var before_v := float(trip.needs.get(target, 100.0))
		if before_v >= 99.9:
			return {"ok": false, "reason": "full", "gained": false}
		var item_key := _service_item_for(stop, target)
		if item_key == "":
			return {"ok": false, "reason": "unsupported", "gained": false}
		var spec: Dictionary = trip.rules.get("items", {}).get(item_key, {})
		var price := service_cost(stop, target)
		var item_name := str(spec.get("name", item_key))
		if cash_cents < price:
			var no_msg := "Not enough cash for %s (%s)" % [item_name, money_text(price)]
			last_notice = no_msg
			return {"ok": false, "reason": "no_cash", "gained": false, "message": no_msg}
		trip.cash -= price
		trip.consume(item_key)
		var after_v := float(trip.needs.get(target, 100.0))
		var gained := after_v > before_v + 0.01
		var ok_msg := ("%s · Free" % item_name) if price == 0 else ("%s · %s" % [item_name, money_text(price)])
		last_notice = ok_msg
		return {"ok": gained, "gained": gained, "action": target, "item": item_key, "cost": price, "message": ok_msg}
	if target == "energy":
		var before_e := float(trip.needs.get("energy", 100.0))
		if before_e >= 99.9:
			return {"ok": false, "reason": "full", "gained": false}
		var hrs := trip.sleep_length()
		var price := service_cost(stop, "energy")
		if cash_cents < price:
			var no_msg := "Not enough cash to rest (%s)" % money_text(price)
			last_notice = no_msg
			return {"ok": false, "reason": "no_cash", "gained": false, "message": no_msg}
		trip.cash -= price
		var sl := trip.sleep(hrs, true, true)
		var after_e := float(trip.needs.get("energy", 100.0))
		var gained := after_e > before_e + 0.01
		var ok_msg := "Rested %d h · %s" % [roundi(hrs), money_text(price)]
		last_notice = ok_msg
		sl["ok"] = gained
		sl["gained"] = gained
		sl["action"] = "rest"
		sl["cost"] = price
		sl["message"] = ok_msg
		return sl
	return {"ok": false, "reason": "unsupported", "gained": false}


func open_dict(parsed: Dictionary, venue_map: Dictionary) -> bool:
	data = parsed.duplicate(true)
	venues = venue_map.duplicate(true)
	checkpoints = data.get("checkpoints", [])
	stages = data.get("stages", [])
	reset()
	return not checkpoints.is_empty()


func reset() -> void:
	var start: Dictionary = data.get("start", {})
	traveller_name = str(start.get("name", "traveller"))
	trip.configure(data.get("trip", {}))
	if start.has("hour"):
		trip.hour = float(start.hour)
	trip.day = 1
	if start.has("cash_cents"):
		trip.cash = int(start.cash_cents)
	for nid in ["food", "water", "energy", "comfort", "battery"]:
		if start.has(nid):
			trip.set_need(nid, float(start[nid]))
	trip.distance_m = 0.0
	trip.road_pay_earned = 0
	photos = 0
	active_scene = str(start.get("scene", ""))
	if active_scene == "" and not checkpoints.is_empty():
		active_scene = str(checkpoints[0].get("scene", ""))
	preview_stamps = {}
	stamps = {}
	paid_venues = {}
	checked_in_venues = {}
	applied_legs = {}
	leg_driven_m = 0.0
	for cp in checkpoints:
		preview_stamps[str(cp.id)] = false
	end_card_open = false
	ending_waits_for_photo = false
	free_roam = false
	last_notice = ""
	_build_opening_cards()
	card_index = 0 if not opening_cards.is_empty() else -1
	_earn_home_checkpoints()
	_reset_line()


func _reset_line() -> void:
	line.configure({"stops": data.get("stops", []), "lessons": data.get("lessons", [])})
	line.ask = _ask_line
	if not line.stop_done.is_connected(_on_line_stop_done):
		line.stop_done.connect(_on_line_stop_done)


func _on_line_stop_done(stop: Dictionary) -> void:
	var cp_id := str(stop.get("checkpoint", stop.get("id", "")))
	if preview_stamps.has(cp_id):
		preview_stamps[cp_id] = true
	if not stop.get("approach", false) and stop.get("playable", true):
		stamps[str(stop.get("chapter", stop.id))] = true
	if stop.get("finish", false) and not free_roam:
		ending_waits_for_photo = true


## A completion photograph needs a frame with no card in front of the view.
func finish_stay() -> void:
	if ending_waits_for_photo:
		ending_waits_for_photo = false
		end_card_open = true


func _ask_line(words: PackedStringArray) -> bool:
	if words.is_empty():
		return false
	match words[0]:
		"paid":
			return words.size() >= 2 and paid_venues.has(words[1])
		"ordered":
			return words.size() >= 2 and (paid_venues.has(words[1]) or line.has_fact("ordered." + words[1]))
		"checked_in":
			return words.size() >= 2 and checked_in_venues.has(words[1])
		"stamped":
			return words.size() >= 2 and bool(preview_stamps.get(words[1], false))
		"at_scene":
			return words.size() >= 2 and active_scene == words[1]
		"charging":
			return trip.is_charging()
		"photo_at":
			return words.size() >= 2 and line.has_fact("photo_at." + words[1])
	if world_ask.is_valid():
		return bool(world_ask.call(words))
	return false


func step_line(dt: float) -> void:
	if card_open():
		return
	line.tick(dt)


func set_lessons_enabled(on: bool) -> void:
	line.set_lessons_enabled(on)


func _complete_dormant_before(stop_id: String) -> void:
	for s: Dictionary in line.stops:
		var sid := str(s.id)
		if sid == stop_id:
			return
		if not bool(s.get("playable", true)) and str(s.get("checkpoint", "")) == "":
			line.complete_stop(sid, false)


func _complete_trailing_dormant(after_id: String) -> void:
	var passed := false
	for s: Dictionary in line.stops:
		var sid := str(s.id)
		if not passed:
			if sid == after_id:
				passed = true
			continue
		if not bool(s.get("playable", true)) and str(s.get("checkpoint", "")) == "":
			line.complete_stop(sid, false)
		else:
			return


func _reconcile_line_from_stamps() -> void:
	var any_after_origin := active_scene != str(data.get("start", {}).get("scene", "sm"))
	for cp in checkpoints:
		var cid := str(cp.id)
		if cid != "dewey" and bool(preview_stamps.get(cid, false)):
			any_after_origin = true
			break
	for s: Dictionary in line.stops:
		var sid := str(s.id)
		var cp_id := str(s.get("checkpoint", ""))
		if cp_id == "dewey":
			if any_after_origin:
				line.complete_stop(sid, false)
		elif cp_id != "" and bool(preview_stamps.get(cp_id, false)):
			_complete_dormant_before(sid)
			line.complete_stop(sid, false)
			_complete_trailing_dormant(sid)


func _build_opening_cards() -> void:
	opening_cards = []
	var origin_venue: Dictionary = venues.get(str(data.get("origin", "")), {})
	var first_stop_id := str(data.get("first_stop", {}).get("venue", ""))
	var meal_venue: Dictionary = venues.get(first_stop_id, {})
	var finish_label := str(data.get("finish_view", ""))
	var goal := finish_label.split(" · ")[0] if finish_label != "" else ""
	var vars := {
		"area": str(data.get("area", origin_venue.get("area", ""))),
		"region": str(data.get("region", "")),
		"miles": str(int(data.get("route_miles_reference", 0))),
		"goal": goal,
		"address": str(origin_venue.get("address", "")),
		"name": traveller_name,
		"meal": str(meal_venue.get("name", "")),
	}
	for row in data.get("opening", []):
		opening_cards.append({
			"kicker": _fmt(str(row.get("kicker", "")), vars),
			"title": _fmt(str(row.get("title", "")), vars),
			"body": _fmt(str(row.get("body", "")), vars),
		})


func _earn_home_checkpoints() -> void:
	var origin_id := str(data.get("origin", ""))
	for cp in checkpoints:
		if str(cp.get("rule", "")) == "home" and (origin_id == "" or str(cp.get("venue", "")) == origin_id):
			preview_stamps[str(cp.id)] = true


func opening_active() -> bool:
	return card_index >= 0 and card_index < opening_cards.size()


func card_open() -> bool:
	return opening_active() or end_card_open


func current_card() -> Dictionary:
	if opening_active():
		var c: Dictionary = opening_cards[card_index]
		return {
			"kind": "opening",
			"index": card_index + 1,
			"of": opening_cards.size(),
			"kicker": c.kicker,
			"title": c.title,
			"body": c.body,
		}
	if end_card_open:
		return end_card()
	return {}


func advance_opening() -> bool:
	if not opening_active():
		return false
	card_index += 1
	if card_index >= opening_cards.size():
		card_index = -1
		var origin_venue: Dictionary = venues.get(str(data.get("origin", "")), {})
		last_notice = str(origin_venue.get("welcome", ""))
		return false
	return true


func skip_opening() -> void:
	if opening_active():
		card_index = -1
		var origin_venue: Dictionary = venues.get(str(data.get("origin", "")), {})
		last_notice = str(origin_venue.get("welcome", ""))


func close_end_card() -> bool:
	if not end_card_open:
		return false
	end_card_open = false
	free_roam = true
	last_notice = str(data.get("texts", {}).get("after", "Nothing ends here"))
	return true


func end_card() -> Dictionary:
	var dest_venue: Dictionary = venues.get(str(data.get("destination", "")), {})
	var summary := "%d / %d stops" % [earned_production_count(), chapter_count()] if not line.stops.is_empty() else "%d / %d stops" % [earned_preview_count(), checkpoints.size()]
	return {
		"kind": "end",
		"kicker": str(dest_venue.get("address", "")),
		"title": str(dest_venue.get("name", "Trip complete")),
		"body": "%s  ·  %.1f mi  ·  Day %d  ·  %s  ·  P for your journal" % [summary, driven_miles(), day, clock_text()],
	}


func chapter_count() -> int:
	var ids := {}
	for stop: Dictionary in line.stops:
		ids[str(stop.get("chapter", stop.id))] = true
	return ids.size()


func next_unearned() -> Dictionary:
	for cp in checkpoints:
		if not bool(preview_stamps.get(str(cp.id), false)) and not line.left_open(_stop_of(str(cp.id))):
			return cp
	return {}


func _stop_of(checkpoint: String) -> String:
	for stop: Dictionary in line.stops:
		if str(stop.get("checkpoint", stop.id)) == checkpoint: return str(stop.id)
	return ""


func active_pin() -> Dictionary:
	if free_roam or end_card_open:
		return {}
	var cp := next_unearned()
	if cp.is_empty():
		return {}
	var out := {
		"id": str(cp.id),
		"name": str(cp.get("name", cp.id)),
		"rule": str(cp.get("rule", "")),
		"scene": str(cp.get("scene", active_scene)),
		"stretch": str(cp.get("stretch", "")),
		"cut": bool(cp.get("cut", false)),
		"allow_cut": bool(cp.get("cut", false)) or bool(cp.get("allow_cut", false)),
		"letter": str(cp.get("letter", "")),
		"venue": str(cp.get("venue", "")),
		"at": _vec3(cp.get("at", [])),
		"radius": float(cp.get("radius", 45.0)),
	}
	if out.venue != "" and venues.has(out.venue):
		var v: Dictionary = venues[out.venue]
		out.name = str(v.get("name", out.name))
		out.letter = str(v.get("letter", out.letter))
		out.kind = str(v.get("kind", ""))
		out.scene = str(v.get("scene", out.scene))
		out.at = _vec3(v.get("door", v.get("at", [])))
	# Metres of another town say nothing here.
	out.elsewhere = out.scene != active_scene
	if out.elsewhere:
		out.at = Vector3.INF
	return out


## The town driver and the sign both aim at a venue's parking bay, if it has one.
func town_goal(pin: Dictionary) -> Vector3:
	if pin.get("elsewhere", false) or pin.get("stretch", "") != "": return Vector3.INF
	var venue: Dictionary = venues.get(pin.get("venue", ""), {})
	var bay := _vec3(venue.get("bay", []))
	return bay if bay.is_finite() else pin.get("at", Vector3.INF)


func can_advance_cut() -> bool:
	if card_open() or free_roam:
		return false
	var cp := next_unearned()
	if cp.is_empty():
		return false
	return bool(cp.get("cut", false)) or bool(cp.get("allow_cut", false)) or str(cp.get("scene", active_scene)) != active_scene


## Advances one unbuilt stop per action, running the exact same Trip updates as driving once per leg.
## Idempotent via `applied_legs` so retries or reloads never spend, pay, or stamp twice.
func advance_cut() -> Dictionary:
	if not can_advance_cut():
		return {"ok": false}
	var cp := next_unearned()
	var cp_id := str(cp.id)
	var prev_scene := active_scene
	var next_scene := str(cp.get("scene", active_scene))
	# A place that is really there has still to be visited: the cut only leaves out the road to it.
	var visit := next_scene != prev_scene and not bool(cp.get("cut", false)) and not bool(cp.get("passage", false))
	# Entering a scene and skipping the approach are two ways of travelling the same leg.
	var leg_key := "cut:" + cp_id
	var leg_m := float(cp.get("leg_metres", 0.0))
	var sim := {"distance_m": 0.0, "road_pay": 0, "notices": []}
	if leg_m > 0.0 and not applied_legs.get(leg_key, false) and not applied_legs.get("visit:" + cp_id, false):
		applied_legs[leg_key] = true
		# Subtract distance already driven since the previous checkpoint so driving + N never double-counts a leg.
		var remaining_m := maxf(0.0, leg_m - leg_driven_m)
		if remaining_m > 0.0:
			var cut_speed := float(data.get("trip", {}).get("cut_speed_mps", 24.0))
			sim = trip.simulate_leg(remaining_m, cut_speed, {"dt": 1.0, "on_highway": true})
			# Whoever skips a road also made the stops on it: nobody arrives with an empty battery, and what they had above this stays.
			trip.raise_to(data.get("trip", {}).get("skip_leaves", {}))
	leg_driven_m = 0.0
	if not visit:
		preview_stamps[cp_id] = true
		_complete_dormant_before(cp_id)
		line.complete_stop(cp_id, false)
		_complete_trailing_dormant(cp_id)
	if next_scene != "":
		active_scene = next_scene
	var msg := ""
	if visit:
		msg = "Arriving at %s" % str(cp.get("name", cp_id))
	elif not bool(cp.get("cut", false)) and str(cp.get("rule", "")) == "near":
		msg = _arrival_text(cp)
	else:
		msg = "Riding ahead · %s" % str(cp.get("name", cp_id))
	last_notice = msg
	return {
		"ok": true,
		"id": cp_id,
		"name": str(cp.get("name", cp_id)),
		"scene_changed": active_scene != prev_scene,
		"scene": active_scene,
		"at": _vec3(cp.get("at", [])),
		"distance_m": float(sim.distance_m),
		"road_pay": int(sim.road_pay),
		"notices": sim.notices,
		"message": msg,
	}


## Advances live clock, needs, battery, road pay, and charging. Returns `{notices, road_pay, charge_done}`.
func step_trip(dt: float, speed_mps: float, walking: bool, on_highway: bool, moved_m := -1.0) -> Dictionary:
	var before_m := trip.distance_m
	var res := trip.step(dt, speed_mps, walking, 1.0, on_highway, moved_m)
	leg_driven_m += maxf(0.0, trip.distance_m - before_m)
	if not res.notices.is_empty():
		last_notice = str(res.notices[0])
	return res


## Leaving an area retires its optional lessons. A skipped action never
## awards a photograph, a completion stamp or the cost of another leg.
func leave_behind(checkpoint: String) -> void:
	for stop: Dictionary in line.stops:
		var cp := str(stop.get("checkpoint", stop.id))
		if preview_stamps.get(cp, false): line.complete_stop(str(stop.id), false)
		if cp == checkpoint: break


func check_proximity(pos: Vector3, stretch_id := "") -> Dictionary:
	if card_open():
		return {}
	for cp in checkpoints:
		var cp_id := str(cp.id)
		if bool(preview_stamps.get(cp_id, false)):
			continue
		if str(cp.get("rule", "")) != "near":
			continue
		if bool(cp.get("cut", false)) and not cp.has("at"):
			continue
		if str(cp.get("scene", active_scene)) != active_scene:
			continue
		if cp.has("stretch") and str(cp.stretch) != stretch_id:
			continue
		var target := _vec3(cp.get("at", []))
		if not target.is_finite():
			continue
		var dist := Vector2(pos.x - target.x, pos.z - target.z).length()
		if dist <= float(cp.get("radius", 45.0)):
			preview_stamps[cp_id] = true
			applied_legs["cut:" + cp_id] = true
			leg_driven_m = 0.0
			_complete_dormant_before(cp_id)
			if cp.get("passage", false) or not line.stop_by_id(cp_id).get("playable", true):
				line.complete_stop(cp_id, false)
				_complete_trailing_dormant(cp_id)
			line.look()
			var msg := _arrival_text(cp)
			last_notice = msg
			return {"ok": true, "id": cp_id, "name": str(cp.get("name", cp_id)), "message": msg, "drive_on": bool(cp.get("drive_on",false))}
	return {}


func _arrival_text(cp: Dictionary) -> String:
	if cp.get("passage", false): return str(cp.name)
	var tmpl := str(data.get("texts", {}).get("fort_point", "{name} · {miles} mi travelled · 7 to photograph the bay"))
	return _fmt(tmpl, {
		"name": str(cp.get("name", cp.id)),
		"miles": str(int(round(driven_miles()))),
	})


## Calculates a cafe bill in cents, matching src/cafe.js.
func bill(venue_id: String, item_ids := [], tip_percent := -1) -> Dictionary:
	var v: Dictionary = venues.get(venue_id, {})
	if v.is_empty():
		return {}
	var wanted: Array = item_ids if not item_ids.is_empty() else v.get("default_order", [])
	var tip_pct: int = tip_percent if tip_percent >= 0 else int(v.get("default_tip", 15))
	if not (tip_pct in TIPS):
		return {}
	var by_id := {}
	for row in v.get("menu", []):
		by_id[str(row.id)] = row
	var rows := []
	var subtotal := 0
	for id in wanted:
		if not by_id.has(str(id)):
			return {}
		var row: Dictionary = by_id[str(id)]
		rows.append(row)
		subtotal += int(row.price)
	if rows.is_empty():
		return {}
	var tip := int(round(float(subtotal * tip_pct) / 100.0))
	return {
		"items": wanted.duplicate(),
		"rows": rows,
		"names": rows.map(func(r): return str(r.name)),
		"subtotal": subtotal,
		"tip_percent": tip_pct,
		"tip": tip,
		"total": subtotal + tip,
	}


## Pays the default (or selected) order once per venue and packs the portions. Their effect comes at the mouth.
## Repeat calls never charge again.
func pay_order(venue_id: String, item_ids := [], tip_percent := -1) -> Dictionary:
	if not venues.has(venue_id):
		return {"ok": false, "reason": "unknown_venue"}
	if paid_venues.has(venue_id):
		var prior: Dictionary = paid_venues[venue_id]
		var msg := "%s · Already paid (%s)" % [str(venues[venue_id].get("name", venue_id)), money_text(int(prior.total))]
		last_notice = msg
		return {"ok": false, "already_paid": true, "receipt": prior, "message": msg}
	var receipt := bill(venue_id, item_ids, tip_percent)
	if receipt.is_empty():
		return {"ok": false, "reason": "invalid_order"}
	var total := int(receipt.total)
	if trip.cash < total:
		var short_msg := "Not enough cash (%s needed, %s on hand)" % [money_text(total), money_text(trip.cash)]
		last_notice = short_msg
		return {"ok": false, "reason": "insufficient_cash", "total": total, "cash_cents": trip.cash, "message": short_msg}
	trip.cash -= total
	var saved_receipt := receipt.duplicate(true)
	saved_receipt.erase("rows")
	paid_venues[venue_id] = saved_receipt
	trip.pack_order(receipt.rows, venue_id)
	var earned_id := ""
	for cp in checkpoints:
		if str(cp.get("rule", "")) == "order" and str(cp.get("venue", "")) == venue_id:
			preview_stamps[str(cp.id)] = true
			earned_id = str(cp.id)
			leg_driven_m = 0.0
	var msg := "Paid %s at %s (%s)" % [
		money_text(total),
		str(venues[venue_id].get("name", venue_id)),
		", ".join(receipt.names),
	]
	line.set_fact("ordered." + venue_id, true)
	line.look()
	last_notice = msg
	return {
		"ok": true,
		"already_paid": false,
		"receipt": saved_receipt,
		"checkpoint": earned_id,
		"message": msg,
	}


## A stay with its own final steps gives the player a key. The view earns the stamp.
## Journeys with a simple check-in checkpoint still end at the desk.
func check_in(venue_id: String) -> Dictionary:
	if not venues.has(venue_id):
		return {"ok": false, "reason": "unknown_venue"}
	var v: Dictionary = venues[venue_id]
	var already := bool(checked_in_venues.get(venue_id, false))
	checked_in_venues[venue_id] = true
	var earned_id := ""
	for cp in checkpoints:
		if str(cp.get("rule", "")) == "checkin" and str(cp.get("venue", "")) == venue_id:
			leg_driven_m = 0.0
			if line.stop_by_id(str(cp.id)).get("finish", false):
				continue
			preview_stamps[str(cp.id)] = true
			earned_id = str(cp.id)
	if not already and not free_roam and earned_id != "":
		end_card_open = true
	line.look()
	var msg := str(v.get("welcome", "Checked in."))
	last_notice = msg
	return {
		"ok": true,
		"already": already,
		"checkpoint": earned_id,
		"end_card": end_card_open,
		"message": msg,
	}


## Sleeps at a hotel or home venue, applying hotel energy/comfort recovery and morning breakfast if included.
func sleep_at_venue(venue_id: String, hours := -1.0) -> Dictionary:
	if not venues.has(venue_id):
		return {"ok": false, "reason": "unknown_venue"}
	var v: Dictionary = venues[venue_id]
	var dur := hours if hours > 0.0 else trip.sleep_length()
	var is_hotel := str(v.get("kind", "")) in ["hotel", "home"]
	var breakfast := bool(v.get("breakfast", false))
	var res := trip.sleep(dur, is_hotel, breakfast)
	var msg := ("%s%d%% energy" % ["Breakfast included · " if res.breakfast_served else "Rested · ", roundi(res.energy)])
	last_notice = msg
	res["ok"] = true
	res["message"] = msg
	return res


## A car break uses the ordinary sleep rules, without a hotel or breakfast.
func rest_in_car(minutes := 0) -> Dictionary:
	var hours := minutes / 60.0 if minutes > 0 else float(trip.rules.rest.get("short_hours", 2.0))
	var res := trip.sleep(hours, false, false)
	var msg := "Rested %d min · %d%% energy" % [roundi(hours * 60.0), roundi(res.energy)]
	last_notice = msg
	res["ok"] = true
	res["message"] = msg
	return res


## Free emergency roadside assistance when battery is empty (matches src/journey.js service 'rescue').
func rescue_battery() -> Dictionary:
	var res := trip.rescue_power()
	last_notice = str(res.message)
	return res


func add_driven_metres(metres: float) -> void:
	if metres > 0.0 and is_finite(metres):
		var prev := trip.distance_m
		trip.distance_m += metres
		leg_driven_m += metres
		trip._apply_road_pay(prev, trip.distance_m)


func take_photo(stop_ids := []) -> int:
	photos += 1
	line.did("photo_taken")
	for sid in stop_ids:
		line.set_fact("photo_at." + str(sid), true)
	line.look()
	return photos


func pin_for_stop(stop: Dictionary) -> Dictionary:
	if stop.is_empty():
		return {}
	var cp_id := str(stop.get("checkpoint", stop.id))
	var cp := {}
	for row in checkpoints:
		if str(row.id) == cp_id:
			cp = row
			break
	var out := {
		"id": str(stop.id),
		"name": str(stop.get("name", stop.id)),
		"scene": str(stop.get("scene", cp.get("scene", active_scene))),
		"stretch": str(stop.get("stretch", cp.get("stretch", ""))),
		"cut": not bool(stop.get("playable", true)) or bool(cp.get("cut", false)),
		"letter": str(cp.get("letter", "")),
		"venue": str(stop.get("venue", cp.get("venue", ""))),
		"at": _vec3(cp.get("at", [])),
		"radius": float(cp.get("radius", 45.0)),
	}
	if out.venue != "" and venues.has(out.venue):
		var v: Dictionary = venues[out.venue]
		out.letter = str(v.get("letter", out.letter))
		out.kind = str(v.get("kind", ""))
		out.scene = str(v.get("scene", out.scene))
		out.at = _vec3(v.get("door", v.get("at", [])))
	out.elsewhere = out.scene != active_scene
	if out.elsewhere:
		out.at = Vector3.INF
	return out


func next_stop_info() -> Dictionary:
	var stop := line.current_stop()
	if stop.is_empty():
		return {}
	return {
		"stop": stop,
		"step": line.current_step(str(stop.id)),
		"lesson": line.current_lesson(),
		"pin": pin_for_stop(stop),
		"done_count": earned_production_count(),
		"total_count": chapter_count(),
		"playable": bool(stop.get("playable", true)),
	}


func driven_miles() -> float:
	return driven_metres / METRES_PER_MILE


func earned_preview_count() -> int:
	var n := 0
	for k in preview_stamps:
		if bool(preview_stamps[k]):
			n += 1
	return n


func earned_production_count() -> int:
	var n := 0
	for k in stamps:
		if bool(stamps[k]):
			n += 1
	return n


func current_stage() -> Array:
	var cp := next_unearned()
	var idx := int(cp.get("stage", stages.size() - 1)) if not cp.is_empty() else stages.size() - 1
	if idx >= 0 and idx < stages.size():
		return stages[idx]
	return []


func scene_spec(scene_id := "") -> Dictionary:
	var id := scene_id if scene_id != "" else active_scene
	return data.get("scenes", {}).get(id, {})


func scene_venues(scene_id := "") -> Array:
	var out := []
	for vid in scene_spec(scene_id).get("venues", []):
		if venues.has(str(vid)):
			out.append(venues[str(vid)])
	return out


func can_load_checkpoint(cp: Dictionary) -> bool:
	var cp_id := str(cp.get("id", ""))
	if not bool(preview_stamps.get(cp_id, false)):
		return false
	var sc := str(cp.get("scene", ""))
	var v_id := str(cp.get("venue", ""))
	if sc == "" and v_id != "" and venues.has(v_id):
		sc = str(venues[v_id].get("scene", ""))
	if sc == "" or not data.get("scenes", {}).has(sc):
		return false
	if not bool(cp.get("cut", false)):
		return true
	if str(cp.get("stretch", "")) != "" or cp.has("at"):
		return true
	var origin_scene := str(data.get("start", {}).get("scene", ""))
	var spec: Dictionary = data.scenes[sc]
	return sc != origin_scene and (spec.has("road") or spec.has("entry_car"))


## All checkpoints in itinerary order, with earned status and whether "Start here" can load that stop.
func stop_list() -> Array:
	var out := []
	for i in checkpoints.size():
		var cp: Dictionary = checkpoints[i]
		var cp_id := str(cp.get("id", ""))
		var v_id := str(cp.get("venue", ""))
		var sc := str(cp.get("scene", ""))
		var at := _vec3(cp.get("at", []))
		if v_id != "" and venues.has(v_id):
			var v: Dictionary = venues[v_id]
			if sc == "":
				sc = str(v.get("scene", ""))
			if not at.is_finite():
				at = _vec3(v.get("door", v.get("at", [])))
		var earned := bool(preview_stamps.get(cp_id, false))
		out.append({
			"index": i + 1,
			"id": cp_id,
			"name": str(cp.get("name", cp_id)),
			"scene": sc,
			"stretch": str(cp.get("stretch", "")),
			"venue": v_id,
			"at": at,
			"earned": earned,
			"can_load": can_load_checkpoint(cp),
		})
	return out


func clock_text() -> String:
	return trip.clock_text()


func money_text(cents: int) -> String:
	return trip.format_money(cents)


func hud_state() -> Dictionary:
	var pin := active_pin()
	var area := str(scene_spec().get("area", data.get("areas", {}).get(active_scene, active_scene)))
	var step := next_stop_info()
	var guide: Array = step.get("stop", {}).get("guide", [])
	var note := {}
	if not free_roam and guide.size() == 2:
		note = {"kicker": "ROAD JOURNAL    %d / %d" % [earned_production_count(), chapter_count()], "title": str(guide[0]), "story": str(guide[1])}
	elif line.stops.is_empty():
		var stage := current_stage()
		if not free_roam and stage.size() >= 3: note = {"kicker": str(stage[1]), "title": str(stage[0]), "story": str(stage[2])}
	var scene_label := str(scene_spec().get("label", area))
	return {
		"card": current_card(),
		"pin": pin,
		"area": area,
		"hour": hour,
		"clock": clock_text(),
		"purse": money_text(cash_cents),
		"story": note,
		"street": scene_label,
		"gauges": trip.gauges(),
		"next_stop": step,
	}


func snapshot() -> Dictionary:
	return {
		"active_scene": active_scene,
		"traveller_name": traveller_name,
		"hour": hour,
		"day": day,
		"cash_cents": cash_cents,
		"road_pay_cents": road_pay_cents,
		"food": food,
		"water": water,
		"energy": energy,
		"comfort": comfort,
		"battery": battery,
		"caffeine": caffeine,
		"driven_metres": driven_metres,
		"trip": trip.snapshot(),
		"photos": photos,
		"preview_stamps": preview_stamps.duplicate(true),
		"stamps": stamps.duplicate(true),
		"paid_venues": paid_venues.duplicate(true),
		"checked_in_venues": checked_in_venues.duplicate(true),
		"applied_legs": applied_legs.duplicate(true),
		"leg_driven_m": leg_driven_m,
		"card_index": card_index,
		"end_card_open": end_card_open or ending_waits_for_photo,
		"free_roam": free_roam,
		"line": line.snapshot(),
	}


func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	# A scene may have become part of another since that was written.
	var saved := str(from.get("active_scene", active_scene))
	if data.get("scenes", {}).is_empty() or data.scenes.has(saved): active_scene = saved
	traveller_name = str(from.get("traveller_name", traveller_name))
	if from.get("trip") is Dictionary:
		trip.restore(from.trip)
	if from.has("hour") and is_finite(float(from.hour)): trip.hour = float(from.hour)
	if from.has("day"): trip.day = maxi(1, int(from.day))
	if from.has("cash_cents"): trip.cash = int(from.cash_cents)
	if from.has("road_pay_cents"): trip.road_pay_earned = maxi(0, int(from.road_pay_cents))
	if from.has("driven_metres") and is_finite(float(from.driven_metres)): trip.distance_m = maxf(0.0, float(from.driven_metres))
	if from.has("caffeine") and is_finite(float(from.caffeine)): trip.caffeine = maxf(0.0, float(from.caffeine))
	for nid in ["food", "water", "energy", "comfort", "battery"]:
		if from.has(nid) and is_finite(float(from[nid])):
			trip.set_need(nid, float(from[nid]))
	photos = int(from.get("photos", photos))
	var saved_preview = from.get("preview_stamps", {})
	if saved_preview is Dictionary:
		for cp in checkpoints:
			var id := str(cp.id)
			if saved_preview.has(id):
				preview_stamps[id] = bool(saved_preview[id])
	var saved_stamps = from.get("stamps", {})
	if saved_stamps is Dictionary:
		stamps = saved_stamps.duplicate(true)
	var saved_paid = from.get("paid_venues", {})
	if saved_paid is Dictionary:
		paid_venues = saved_paid.duplicate(true)
	var saved_checkin = from.get("checked_in_venues", {})
	if saved_checkin is Dictionary:
		checked_in_venues = saved_checkin.duplicate(true)
	var saved_legs = from.get("applied_legs", {})
	if saved_legs is Dictionary:
		applied_legs = saved_legs.duplicate(true)
	if from.has("leg_driven_m") and is_finite(float(from.leg_driven_m)):
		leg_driven_m = maxf(0.0, float(from.leg_driven_m))
	card_index = int(from.get("card_index", card_index))
	end_card_open = bool(from.get("end_card_open", end_card_open))
	free_roam = bool(from.get("free_roam", free_roam))
	if from.get("line") is Dictionary:
		line.restore(from.line)
	else:
		_reset_line()
		_reconcile_line_from_stamps()


static func _fmt(tmpl: String, vars: Dictionary) -> String:
	var out := tmpl
	for k in vars:
		out = out.replace("{%s}" % k, str(vars[k]))
	return out


static func _vec3(arr) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.INF
