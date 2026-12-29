extends RefCounted
## Save schema v2 migration and read-only legacy importers (older story v1, road v1, and Malibu v1/v0).
## Never modifies source files during legacy import.

const Keep := preload("res://addons/anka_world/interface/keep.gd")

const VERSION := 2
const MALIBU_SAVE_PREFIX := "user://malibu-one-v1"
const ROAD_SAVE_PREFIX := "user://game"


## Missing line data means this file predates step tracking. Keep fills
## missing dictionaries recursively, so do not invent a fresh first step.
static func read_story(keep, defaults: Dictionary) -> Dictionary:
	if defaults.get("journey") is Dictionary:
		defaults.journey.erase("line")
	return keep.read("auto", defaults)


## Upgrades an older story save (v1) or foreign save (v0) to schema v2 without losing progress.
static func upgrade(from_version: int, data: Dictionary) -> Dictionary:
	if from_version >= VERSION:
		return data
	if data.has("journey") and data.journey is Dictionary:
		return _upgrade_story_v1(data)
	if is_malibu_save(data):
		return from_malibu(data)
	if is_road_save(data):
		return from_road(data)
	return data


static func _upgrade_story_v1(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var j: Dictionary = out.journey.duplicate(true)
	if not j.has("road_pay_cents"):
		j["road_pay_cents"] = 0
	if not j.has("caffeine"):
		j["caffeine"] = 0.0
	if not j.has("applied_legs") or not (j.applied_legs is Dictionary):
		var legs := {}
		var preview = j.get("preview_stamps", {})
		if preview is Dictionary:
			for cp_id in preview:
				if bool(preview[cp_id]):
					legs["cut:" + str(cp_id)] = true
		j["applied_legs"] = legs
	out["journey"] = j
	out["migrated_from"] = "story_v1"
	return out


static func is_malibu_save(data: Dictionary) -> bool:
	return not data.has("journey") and data.has("food") and data.has("water") and data.has("battery") and (data.has("car") or data.has("cash"))


static func is_road_save(data: Dictionary) -> bool:
	return not data.has("journey") and not is_malibu_save(data) and data.has("hour") and data.has("at")


## Converts a Malibu envelope (ATUMKEEP v1 or raw v0 store_var, body version 1) into a story v2 snapshot.
## Uses safe story coordinates (no foreign Malibu transform applied) and preserves trip state.
static func from_malibu(data: Dictionary) -> Dictionary:
	var hour := _finite(data.get("hour", 8.1), 8.1)
	hour = fposmod(hour, 24.0)
	var cash := maxi(0, int(data.get("cash", 5000)))
	var mileage := maxf(0.0, _finite(data.get("mileage", 0.0), 0.0))
	var food := clampf(_finite(data.get("food", 78.0), 78.0), 0.0, 100.0)
	var water := clampf(_finite(data.get("water", 68.0), 68.0), 0.0, 100.0)
	var comfort := clampf(_finite(data.get("comfort", 90.0), 90.0), 0.0, 100.0)
	var energy := clampf(_finite(data.get("energy", 95.0), 95.0), 0.0, 100.0)
	var battery := clampf(_finite(data.get("battery", 78.0), 78.0), 0.0, 100.0)
	var caffeine := clampf(_finite(data.get("caffeine", 0.0), 0.0), 0.0, 18.0)
	return {
		"imported_from": "malibu",
		"journey": {
			"active_scene": "sm",
			"hour": hour,
			"day": 1,
			"cash_cents": cash,
			"road_pay_cents": 0,
			"food": food,
			"water": water,
			"comfort": comfort,
			"energy": energy,
			"battery": battery,
			"caffeine": caffeine,
			"driven_metres": mileage,
			"applied_legs": {},
			"card_index": -1,
			"end_card_open": false,
			"free_roam": false,
		},
	}


## Converts a Bixby road v1 save ({hour, held, rain, stretch, at, yaw, ride}) into a story v2 snapshot.
static func from_road(data: Dictionary) -> Dictionary:
	var hour := fposmod(_finite(data.get("hour", 8.1), 8.1), 24.0)
	var stretch := str(data.get("stretch", "bixby"))
	if stretch == "":
		stretch = "bixby"
	var out := {
		"imported_from": "road_v1",
		"stretch": stretch,
		"journey": {
			"active_scene": "big_sur",
			"hour": hour,
			"day": 1,
			"applied_legs": {},
			"card_index": -1,
			"end_card_open": false,
			"free_roam": false,
		},
	}
	var at = data.get("at")
	if at is Vector3 and at.is_finite():
		out["at"] = at
	var y = data.get("yaw")
	if (y is float or y is int) and is_finite(float(y)):
		out["yaw"] = float(y)
	if data.get("ride") is Dictionary:
		out["ride"] = data.ride.duplicate(true)
	return out


## Strictly read-only import from legacy Malibu or Road save prefixes.
## Uses Keep.all() which only opens files with FileAccess.READ, leaving every source byte untouched.
static func import_read_only(malibu_prefix := "", road_prefix := "") -> Dictionary:
	if malibu_prefix != "":
		var mk := Keep.new(malibu_prefix, 1)
		mk.foreign = Keep.stored_var
		for row in mk.all(["auto", "manual"]):
			if row.data is Dictionary and is_malibu_save(row.data):
				return {"ok": true, "source": "malibu", "file": str(row.file), "data": from_malibu(row.data)}
	if road_prefix != "":
		var rk := Keep.new(road_prefix, 1)
		for row in rk.all(["auto"]):
			if row.data is Dictionary and is_road_save(row.data):
				return {"ok": true, "source": "road_v1", "file": str(row.file), "data": from_road(row.data)}
	return {}


static func _finite(val, fallback: float) -> float:
	if val is float or val is int:
		var f := float(val)
		if is_finite(f):
			return f
	return fallback
