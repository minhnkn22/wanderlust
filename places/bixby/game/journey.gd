extends RefCounted
## Data-driven journey state: opening cards, pins, ticket payment, 17 preview checkpoint flags,
## labelled advances across unbuilt legs, end card, and free roam.
## No place name or array-index special cases: a second location works with data files alone.

const TIPS := [0, 10, 15, 20]
const METRES_PER_MILE := 1609.344

var data := {}
var venues := {}
var checkpoints := []
var stages := []
var opening_cards := []

var active_scene := ""
var traveller_name := "traveller"
var hour := 8.1
var day := 1
var cash_cents := 5000
var food := 78.0
var water := 68.0
var energy := 95.0
var comfort := 90.0
var battery := 78.0
var driven_metres := 0.0
var photos := 0

# Preview flags stay strictly separate from production stamps.
var preview_stamps := {}
var stamps := {}
var paid_venues := {}
var checked_in_venues := {}
var card_index := 0
var end_card_open := false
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
	return open_dict(parsed, venue_map)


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
	hour = float(start.get("hour", 8.1))
	day = 1
	cash_cents = int(start.get("cash_cents", 5000))
	food = float(start.get("food", 78.0))
	water = float(start.get("water", 68.0))
	energy = float(start.get("energy", 95.0))
	comfort = float(start.get("comfort", 90.0))
	battery = float(start.get("battery", 78.0))
	driven_metres = 0.0
	photos = 0
	active_scene = str(start.get("scene", ""))
	if active_scene == "" and not checkpoints.is_empty():
		active_scene = str(checkpoints[0].get("scene", ""))
	preview_stamps = {}
	stamps = {}
	paid_venues = {}
	checked_in_venues = {}
	for cp in checkpoints:
		preview_stamps[str(cp.id)] = false
	end_card_open = false
	free_roam = false
	last_notice = ""
	_build_opening_cards()
	card_index = 0 if not opening_cards.is_empty() else -1
	_earn_home_checkpoints()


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
			"footer": "Card %d / %d · Enter next · Space skip intro" % [card_index + 1, opening_cards.size()],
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
	var earned := earned_preview_count()
	var total := checkpoints.size()
	var miles := driven_miles()
	return {
		"kind": "end",
		"kicker": str(dest_venue.get("address", "")),
		"title": "%s · Checked in" % str(dest_venue.get("name", "Trip complete")),
		"body": "%d / %d preview stamps · %.2f mi driven · Day %d · %s · Cash %s · %d photos" % [
			earned, total, miles, day, clock_text(), money_text(cash_cents), photos,
		],
		"footer": "Enter or Space to continue in free roam",
	}


func next_unearned() -> Dictionary:
	for cp in checkpoints:
		if not bool(preview_stamps.get(str(cp.id), false)):
			return cp
	return {}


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
		out.scene = str(v.get("scene", out.scene))
		out.at = _vec3(v.get("door", v.get("at", [])))
	return out


func can_advance_cut() -> bool:
	if card_open() or free_roam:
		return false
	var cp := next_unearned()
	if cp.is_empty():
		return false
	return bool(cp.get("cut", false)) or bool(cp.get("allow_cut", false))


## Advances one unbuilt stop per action. Never credits simulated mileage, road pay, or production stamps.
func advance_cut() -> Dictionary:
	if not can_advance_cut():
		return {"ok": false}
	var cp := next_unearned()
	var cp_id := str(cp.id)
	var prev_scene := active_scene
	var next_scene := str(cp.get("scene", active_scene))
	preview_stamps[cp_id] = true
	if next_scene != "":
		active_scene = next_scene
	var msg := ""
	if not bool(cp.get("cut", false)) and str(cp.get("rule", "")) == "near":
		msg = _arrival_text(cp)
	else:
		msg = "Model cut (unbuilt leg) · %s (%d / %d preview)" % [str(cp.get("name", cp_id)), earned_preview_count(), checkpoints.size()]
	last_notice = msg
	return {
		"ok": true,
		"id": cp_id,
		"name": str(cp.get("name", cp_id)),
		"scene_changed": active_scene != prev_scene,
		"scene": active_scene,
		"at": _vec3(cp.get("at", [])),
		"message": msg,
	}


func check_proximity(pos: Vector3) -> Dictionary:
	if card_open():
		return {}
	for cp in checkpoints:
		var cp_id := str(cp.id)
		if bool(preview_stamps.get(cp_id, false)):
			continue
		if str(cp.get("rule", "")) != "near" or bool(cp.get("cut", false)):
			continue
		if str(cp.get("scene", active_scene)) != active_scene:
			continue
		var target := _vec3(cp.get("at", []))
		if not target.is_finite():
			continue
		var dist := Vector2(pos.x - target.x, pos.z - target.z).length()
		if dist <= float(cp.get("radius", 45.0)):
			preview_stamps[cp_id] = true
			var msg := _arrival_text(cp)
			last_notice = msg
			return {"ok": true, "id": cp_id, "name": str(cp.get("name", cp_id)), "message": msg}
	return {}


func _arrival_text(cp: Dictionary) -> String:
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
		"names": rows.map(func(r): return str(r.name)),
		"subtotal": subtotal,
		"tip_percent": tip_pct,
		"tip": tip,
		"total": subtotal + tip,
	}


## Pays the default (or selected) order once per venue. Repeat calls never charge again.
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
	if cash_cents < total:
		return {"ok": false, "reason": "insufficient_cash", "total": total, "cash_cents": cash_cents}
	cash_cents -= total
	paid_venues[venue_id] = receipt
	food = minf(100.0, food + 20.0)
	water = minf(100.0, water + 18.0)
	var earned_id := ""
	for cp in checkpoints:
		if str(cp.get("rule", "")) == "order" and str(cp.get("venue", "")) == venue_id:
			preview_stamps[str(cp.id)] = true
			earned_id = str(cp.id)
	var msg := "Paid %s at %s (%s)" % [
		money_text(total),
		str(venues[venue_id].get("name", venue_id)),
		", ".join(receipt.names),
	]
	last_notice = msg
	return {
		"ok": true,
		"already_paid": false,
		"receipt": receipt,
		"checkpoint": earned_id,
		"message": msg,
	}


## Checks in at a hotel venue. Earns any matching checkin checkpoint and opens the end card once.
func check_in(venue_id: String) -> Dictionary:
	if not venues.has(venue_id):
		return {"ok": false, "reason": "unknown_venue"}
	var v: Dictionary = venues[venue_id]
	var already := bool(checked_in_venues.get(venue_id, false))
	checked_in_venues[venue_id] = true
	var earned_id := ""
	for cp in checkpoints:
		if str(cp.get("rule", "")) == "checkin" and str(cp.get("venue", "")) == venue_id:
			preview_stamps[str(cp.id)] = true
			earned_id = str(cp.id)
	if not already and not free_roam and earned_id != "":
		end_card_open = true
	var msg := str(v.get("welcome", "Checked in."))
	last_notice = msg
	return {
		"ok": true,
		"already": already,
		"checkpoint": earned_id,
		"end_card": end_card_open,
		"message": msg,
	}


func add_driven_metres(metres: float) -> void:
	if metres > 0.0 and is_finite(metres):
		driven_metres += metres


func take_photo() -> int:
	photos += 1
	return photos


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


func clock_text() -> String:
	var total_mins := int(round(hour * 60.0)) % (24 * 60)
	if total_mins < 0:
		total_mins += 24 * 60
	var whole := total_mins / 60
	var mins := total_mins % 60
	var h12 := whole % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mins, "AM" if whole < 12 else "PM"]


static func money_text(cents: int) -> String:
	return "$%d.%02d" % [cents / 100, absi(cents) % 100]


func hud_state(player_pos: Vector3, seated: bool) -> Dictionary:
	var pin := active_pin()
	var area := str(data.get("areas", {}).get(active_scene, active_scene))
	var pin_text := "Free roam · %s" % str(data.get("texts", {}).get("after", "Nothing ends here"))
	if not pin.is_empty():
		var tag := "[%s] " % pin.letter if pin.letter != "" else ""
		var dist_str := ""
		if pin.scene == active_scene and pin.at.is_finite():
			dist_str = " (%.0f m)" % Vector2(player_pos.x - pin.at.x, player_pos.z - pin.at.z).length()
		if pin.cut:
			pin_text = "Next (unbuilt leg · press N): %s%s" % [tag, pin.name]
		else:
			pin_text = "Pin: %s%s%s" % [tag, pin.name, dist_str]
	var stage := current_stage()
	var stage_line := ""
	if stage.size() >= 3 and not free_roam:
		stage_line = "%s · %s — %s" % [str(stage[0]), str(stage[1]), str(stage[2])]
	var scene_label := str(scene_spec().get("label", area))
	var gauges_line := "%s · Cash %s · Food %d · Water %d · Energy %d · Comfort %d · Battery %d%%" % [
		clock_text(), money_text(cash_cents), int(food), int(water), int(energy), int(comfort), int(battery),
	]
	var progress_line := "%s · Preview stamps %d/%d · Driven %.2f mi · Mode: %s" % [
		scene_label, earned_preview_count(), checkpoints.size(), driven_miles(), "Car" if seated else "Foot",
	]
	var lines := [gauges_line, progress_line, pin_text]
	if stage_line != "":
		lines.append(stage_line)
	return {
		"status": "\n".join(lines),
		"card": current_card(),
		"pin": pin,
		"area": area,
		"hour": hour,
		"gauges": [
			{"id": "food", "value": food, "low": food < 20.0},
			{"id": "water", "value": water, "low": water < 20.0},
			{"id": "comfort", "value": comfort, "low": comfort < 20.0},
			{"id": "energy", "value": energy, "low": energy < 20.0},
			{"id": "battery", "value": battery, "low": battery < 20.0},
		],
	}


func snapshot() -> Dictionary:
	return {
		"active_scene": active_scene,
		"traveller_name": traveller_name,
		"hour": hour,
		"day": day,
		"cash_cents": cash_cents,
		"food": food,
		"water": water,
		"energy": energy,
		"comfort": comfort,
		"battery": battery,
		"driven_metres": driven_metres,
		"photos": photos,
		"preview_stamps": preview_stamps.duplicate(true),
		"stamps": stamps.duplicate(true),
		"paid_venues": paid_venues.duplicate(true),
		"checked_in_venues": checked_in_venues.duplicate(true),
		"card_index": card_index,
		"end_card_open": end_card_open,
		"free_roam": free_roam,
	}


func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	active_scene = str(from.get("active_scene", active_scene))
	traveller_name = str(from.get("traveller_name", traveller_name))
	hour = float(from.get("hour", hour))
	day = int(from.get("day", day))
	cash_cents = int(from.get("cash_cents", cash_cents))
	food = float(from.get("food", food))
	water = float(from.get("water", water))
	energy = float(from.get("energy", energy))
	comfort = float(from.get("comfort", comfort))
	battery = float(from.get("battery", battery))
	driven_metres = float(from.get("driven_metres", driven_metres))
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
	card_index = int(from.get("card_index", card_index))
	end_card_open = bool(from.get("end_card_open", end_card_open))
	free_roam = bool(from.get("free_roam", free_roam))


static func _fmt(tmpl: String, vars: Dictionary) -> String:
	var out := tmpl
	for k in vars:
		out = out.replace("{%s}" % k, str(vars[k]))
	return out


static func _vec3(arr) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.INF
