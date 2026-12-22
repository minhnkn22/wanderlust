# Shared by the staged scripts only. Physics can run zero or many times per draw.
extends RefCounted

static var us := {}
static var peaks := {}
static var physics_calls := 0
static var added := []
static var removed := []
static var changed_frames := 0
static var visibility := []

static func finish(label: String, start: int):
	var duration := Time.get_ticks_usec() - start
	us[label] = us.get(label, 0) + duration

static func reset():
	us.clear()
	physics_calls = 0
	added.clear()
	removed.clear()
	visibility.clear()

static func close_frame(gap: int, tile_delta: int):
	assert(added.size() - removed.size() == tile_delta)
	if added or removed: changed_frames += 1
	us.outside = gap - us.get("physics", 0) - us.main
	for label in us:
		peaks[label] = maxi(peaks.get(label, 0), us[label])

static func sample() -> String:
	return " physics_calls=%d us=%s added=%s removed=%s" % [
		physics_calls, JSON.stringify(us), JSON.stringify(added), JSON.stringify(removed)]
