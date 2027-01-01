extends RefCounted
## Automated playthrough harness for `journey/line.gd` stories.
## Plays a campaign end-to-end through game-supplied callbacks (how to perform each kind of step,
## handle blocking presentations, advance time, and snapshot/restore world state).
## Holds no game names, places, languages, or currencies.
##
## Modes:
##   - straight:      play straight through on the default path
##   - ways:          exercise every way (`done` / each branch of `any`) of every step
##   - hours:         play a day late, and test every timed step while closed (must not finish)
##                    and at its opening hour (must finish)
##   - lose:          lose each losable step (`lost`) and continue by its fallback/other way
##   - save_restore:  JSON save + fresh-world restore at every step boundary and in the middle of
##                    every queued presentation, asserting identical end state and no double payment
##   - branches:      play every branch combination (auto-discovered from `any` or supplied in config)

const DEFAULT_MODES := ["straight", "ways", "hours", "lose", "save_restore", "branches"]

var config := {}
var dt := 0.1
var patience := 24
var max_turns := 2000
var max_branch_runs := 32


func _init(cfg := {}) -> void:
	configure(cfg)


func configure(cfg: Dictionary) -> void:
	config = cfg.duplicate()
	dt = maxf(0.001, float(config.get("dt", 0.1)))
	patience = maxi(1, int(config.get("patience", 24)))
	max_turns = maxi(10, int(config.get("max_turns", 2000)))
	max_branch_runs = maxi(1, int(config.get("max_branch_runs", 32)))


## Runs the selected modes (all six by default) and returns a merged structured report.
func run_all(modes: Array = DEFAULT_MODES) -> Dictionary:
	var agg := _empty_report()
	for mode_raw in modes:
		var mode := str(mode_raw)
		var sub := {}
		match mode:
			"straight": sub = _run_straight_impl(false)
			"ways": sub = _run_ways_impl(false)
			"hours": sub = _run_hours_impl(false)
			"lose": sub = _run_lose_impl(false)
			"save_restore": sub = _run_save_restore_impl({}, false)
			"branches": sub = _run_branches_impl(false)
			_:
				sub = _empty_report()
				sub.errors.append({"mode": mode, "where": "walker", "message": "Unknown walker mode '%s'" % mode})
		agg.modes[mode] = sub
		_merge_into(agg, sub)
	_finalize_report(agg, true)
	return agg


func run_straight(plan := {}) -> Dictionary:
	return _run_straight_impl(true, plan)


func _run_straight_impl(check_coverage: bool, plan := {}) -> Dictionary:
	var rep := _empty_report()
	var res := _play_run("straight", plan, {})
	_absorb_run(rep, res)
	_finalize_report(rep, check_coverage)
	return rep


func run_ways() -> Dictionary:
	return _run_ways_impl(true)


func _run_ways_impl(check_coverage: bool) -> Dictionary:
	var rep := _empty_report()
	var template := _spawn_world()
	if template.is_empty():
		rep.errors.append({"mode": "ways", "where": "make_world", "message": "make_world did not return a world with a 'line'"})
		_finalize_report(rep, check_coverage)
		return rep
	var line = template.line
	var multi_steps := []
	for s: Dictionary in line.stops:
		if not bool(s.get("playable", true)):
			continue
		for st in s.get("steps", []):
			if not st is Dictionary or not st.has("id") or not bool(st.get("playable", true)):
				continue
			var ways := _ways_of(st)
			if ways.size() > 1:
				multi_steps.append({"key": "%s/%s" % [str(s.id), str(st.id)], "count": ways.size()})
	_dispose_world(template)

	# Always cover single-way steps on the default path first.
	var base := _play_run("ways", {}, {})
	_absorb_run(rep, base)

	for entry: Dictionary in multi_steps:
		var key: String = entry.key
		for w in range(entry.count):
			var way_tag := "%s#way%d" % [key, w]
			if way_tag in rep.reached_ways and w == 0:
				continue
			var run := _play_run("ways", {key: w}, {})
			_absorb_run(rep, run)
			if not (way_tag in run.reached_ways):
				var already_errored: bool = (run.errors as Array).any(func(e: Dictionary) -> bool: return str(e.get("where", "")) == key)
				if not already_errored:
					rep.skips.append({
						"mode": "ways",
						"where": way_tag,
						"reason": "step/way was not reached on the default route",
					})
	_finalize_report(rep, check_coverage)
	return rep


func run_hours() -> Dictionary:
	return _run_hours_impl(true)


func _run_hours_impl(check_coverage: bool) -> Dictionary:
	var rep := _empty_report()
	var probe := _spawn_world()
	if probe.is_empty():
		rep.errors.append({"mode": "hours", "where": "make_world", "message": "make_world did not return a world with a 'line'"})
		_finalize_report(rep, check_coverage)
		return rep
	var has_clock: bool = probe.line.clock.is_valid()
	var can_advance: bool = _can_advance_hours(probe)
	var timed_stops := {}
	var own_timed_steps := {}
	for s: Dictionary in probe.line.stops:
		if not bool(s.get("playable", true)):
			continue
		if s.has("open"):
			timed_stops[str(s.id)] = true
		for st in s.get("steps", []):
			if st is Dictionary and st.has("id") and bool(st.get("playable", true)) and st.has("open"):
				own_timed_steps["%s/%s" % [str(s.id), str(st.id)]] = true
	_dispose_world(probe)

	if not has_clock or not can_advance:
		rep.skips.append({
			"mode": "hours",
			"where": "hours",
			"reason": "clock or advance_hours callback not configured",
		})
		_finalize_report(rep, check_coverage)
		return rep

	# Part A: play through a full day late at each stop boundary.
	var late_run := _play_run("hours", {}, {"day_late": true})
	_absorb_run(rep, late_run)

	# Part B: test every timed step encountered — verify closed rejection AND opening-hour completion.
	var tested := {}
	var probe_run := _play_run("hours", {}, {"test_hours": true, "hours_tested_out": tested})
	_absorb_run(rep, probe_run)

	var tested_stops := {}
	for k in tested:
		tested_stops[str(k).get_slice("/", 0)] = true
	for sid in timed_stops:
		if not tested_stops.has(sid):
			rep.skips.append({
				"mode": "hours",
				"where": sid,
				"reason": "timed stop was not reached on the default route",
			})
	for key in own_timed_steps:
		if not tested.has(key):
			rep.skips.append({
				"mode": "hours",
				"where": key,
				"reason": "timed step was not reached on the default route",
			})
	_finalize_report(rep, check_coverage)
	return rep


func run_lose() -> Dictionary:
	return _run_lose_impl(true)


func _run_lose_impl(check_coverage: bool) -> Dictionary:
	var rep := _empty_report()
	var probe := _spawn_world()
	if probe.is_empty():
		rep.errors.append({"mode": "lose", "where": "make_world", "message": "make_world did not return a world with a 'line'"})
		_finalize_report(rep, check_coverage)
		return rep
	var losable: Array[String] = []
	for s: Dictionary in probe.line.stops:
		if not bool(s.get("playable", true)):
			continue
		for st in s.get("steps", []):
			if st is Dictionary and st.has("id") and bool(st.get("playable", true)):
				var lost_c = st.get("lost", [])
				if lost_c is Array and not lost_c.is_empty():
					losable.append("%s/%s" % [str(s.id), str(st.id)])
	_dispose_world(probe)

	for target_key in losable:
		var run := _play_run("lose", {}, {"lose_targets": {target_key: true}})
		_absorb_run(rep, run)
		var did_skip: bool = (run.skips as Array).any(func(sk: Dictionary) -> bool: return str(sk.get("where", "")) == target_key)
		if target_key in run.lost_tested:
			continue
		if not did_skip and run.errors.is_empty():
			rep.skips.append({
				"mode": "lose",
				"where": target_key,
				"reason": "losable step was not reached on the default route",
			})
	_finalize_report(rep, check_coverage)
	return rep


func run_save_restore(plan := {}) -> Dictionary:
	return _run_save_restore_impl(plan, true)


func _run_save_restore_impl(plan: Dictionary, check_coverage: bool) -> Dictionary:
	var rep := _empty_report()
	var base := _play_run("save_restore", plan, {})
	_absorb_run(rep, base)
	if not base.errors.is_empty():
		_finalize_report(rep, check_coverage)
		return rep
	var expected_end: Dictionary = base.end_state
	var checked := {"count": 0}
	var save_run := _play_run("save_restore", plan, {
		"save_check": true,
		"expected_end": expected_end,
		"save_counter": checked,
	})
	_absorb_run(rep, save_run)
	rep.save_points += int(checked.count)
	_finalize_report(rep, check_coverage)
	return rep


func run_branches() -> Dictionary:
	return _run_branches_impl(true)


func _run_branches_impl(check_coverage: bool) -> Dictionary:
	var rep := _empty_report()
	var plans: Array = []
	if config.get("branches") is Array and not (config.branches as Array).is_empty():
		for p in config.branches:
			if p is Dictionary:
				plans.append(p.duplicate(true))
	else:
		var probe := _spawn_world()
		if probe.is_empty():
			rep.errors.append({"mode": "branches", "where": "make_world", "message": "make_world did not return a world with a 'line'"})
			_finalize_report(rep, check_coverage)
			return rep
		var points := []
		for s: Dictionary in probe.line.stops:
			if not bool(s.get("playable", true)):
				continue
			for st in s.get("steps", []):
				if st is Dictionary and st.has("id") and bool(st.get("playable", true)):
					var ways := _ways_of(st)
					if ways.size() > 1:
						points.append({"key": "%s/%s" % [str(s.id), str(st.id)], "count": ways.size()})
		_dispose_world(probe)
		if points.is_empty():
			plans.append({})
		else:
			var total := 1
			for pt: Dictionary in points:
				total *= int(pt.count)
				if total > max_branch_runs:
					break
			if total <= max_branch_runs:
				plans = [{}]
				for pt: Dictionary in points:
					var next_plans := []
					for base_p: Dictionary in plans:
						for w in range(pt.count):
							var copy := base_p.duplicate(true)
							copy[pt.key] = w
							next_plans.append(copy)
					plans = next_plans
			else:
				# Exceeds Cartesian cap: test each choice individually and count the skipped combinations.
				plans.append({})
				for pt: Dictionary in points:
					for w in range(1, pt.count):
						plans.append({pt.key: w})
				rep.skips.append({
					"mode": "branches",
					"where": "branches",
					"reason": "branch combinations exceeded max_branch_runs (%d); tested each choice individually" % max_branch_runs,
				})

	for plan: Dictionary in plans:
		var run := _play_run("branches", plan, {})
		_absorb_run(rep, run)
	_finalize_report(rep, check_coverage)
	return rep


## Produces a human-readable diagnostic describing why `line` is stuck right now.
static func diagnose_stuck(line, stop: Dictionary, step: Dictionary, target_way: Array = [], losing := false) -> String:
	if line == null:
		return "stuck: line is null"
	if line.blocked():
		var ev: Dictionary = line.presentation()
		return "stuck on blocking presentation '%s' (kind=%s, id=%s): finish(token) was not called" % [
			str(ev.get("token", "")), str(ev.get("kind", "")), str(ev.get("id", "")),
		]
	if stop.is_empty():
		var open_ids := []
		for s: Dictionary in line.stops:
			if bool(s.get("playable", true)) and not line.is_stop_done(str(s.id)):
				open_ids.append(str(s.id))
		return "stuck: no current stop (unfinished playable stops: %s)" % [str(open_ids)]
	var sid := str(stop.id)
	var stop_unmet := _unmet_conditions(line, stop.get("when", []))
	if not stop_unmet.is_empty():
		return "stuck before stop '%s': unmet stop 'when' condition(s): %s" % [sid, str(stop_unmet)]
	if step.is_empty():
		var gated := []
		for st in stop.get("steps", []):
			if st is Dictionary and st.has("id") and bool(st.get("playable", true)) and not line.is_step_over(sid, str(st.id)):
				var req_u := _unmet_conditions(line, st.get("requires", []))
				gated.append("%s/%s requires %s" % [sid, str(st.id), str(req_u)])
		return "stuck in stop '%s': no active undone step (%s)" % [sid, ", ".join(gated) if not gated.is_empty() else "all steps unplayable or finished"]
	var stid := str(step.id)
	var key := "%s/%s" % [sid, stid]
	var step_unmet := _unmet_conditions(line, step.get("when", []))
	if not step_unmet.is_empty():
		return "stuck at '%s': unmet step 'when' condition(s): %s" % [key, str(step_unmet)]
	if not line.is_open(sid, stid):
		var win: Dictionary = line.open_window(sid, stid)
		return "stuck at '%s': closed at hour %.2f (open [%.2f, %.2f), opens in %.2f h)" % [
			key, line.hour_of_day(), float(win.from), float(win.to), float(win.opens_in),
		]
	if losing:
		var lost_unmet := _unmet_conditions(line, step.get("lost", []))
		return "stuck losing '%s': unmet 'lost' condition(s): %s" % [key, str(lost_unmet)]
	if not target_way.is_empty():
		var way_unmet := _unmet_conditions(line, target_way)
		return "stuck at '%s': unmet condition(s): %s" % [key, str(way_unmet)]
	var ways := _ways_of(step)
	if ways.is_empty():
		return "stuck at '%s': step has no 'done' or 'any' conditions" % key
	var parts := []
	for w: Array in ways:
		parts.append(str(_unmet_conditions(line, w)))
	return "stuck at '%s': unmet completion condition(s): %s" % [key, " OR ".join(parts)]


static func format_report(rep: Dictionary) -> String:
	var lines := []
	var status := "OK" if bool(rep.get("ok", false)) else "FAIL"
	lines.append("%s: stops %d/%d, steps %d/%d, ways %d, lost %d, hours %d, saves %d, lines %d spoken / %d unspoken, skips %d, errors %d" % [
		status,
		(rep.get("reached_stops", []) as Array).size(),
		(rep.get("reached_stops", []) as Array).size() + (rep.get("unreached_stops", []) as Array).size(),
		(rep.get("reached_steps", []) as Array).size(),
		(rep.get("reached_steps", []) as Array).size() + (rep.get("unreached_steps", []) as Array).size(),
		(rep.get("reached_ways", []) as Array).size(),
		(rep.get("lost_tested", []) as Array).size(),
		(rep.get("hours_tested", []) as Array).size(),
		int(rep.get("save_points", 0)),
		(rep.get("spoken_lines", []) as Array).size(),
		(rep.get("unspoken_lines", []) as Array).size(),
		int(rep.get("skip_count", 0)),
		(rep.get("errors", []) as Array).size(),
	])
	for err: Dictionary in rep.get("errors", []):
		lines.append("  ERROR [%s] %s: %s" % [str(err.get("mode", "")), str(err.get("where", "")), str(err.get("message", ""))])
	for sk: Dictionary in rep.get("skips", []):
		lines.append("  SKIP  [%s] %s: %s" % [str(sk.get("mode", "")), str(sk.get("where", "")), str(sk.get("reason", ""))])
	if not (rep.get("unspoken_lines", []) as Array).is_empty():
		lines.append("  UNSPOKEN: %s" % [", ".join(rep.unspoken_lines)])
	return "\n".join(lines)


# -- Core simulation loop --

func _play_run(mode: String, way_plan: Dictionary, opts: Dictionary) -> Dictionary:
	var world := _spawn_world()
	if world.is_empty():
		return {
			"errors": [{"mode": mode, "where": "make_world", "message": "make_world did not return a world with a 'line'"}],
			"skips": [],
			"reached_stops": {},
			"reached_steps": {},
			"reached_ways": {},
			"lost_tested": {},
			"hours_tested": {},
			"spoken": {},
			"end_state": {},
		}
	var matched := {}
	var record := func(key: String, index: int): matched[key] = index
	world.line.way_matched.connect(record)
	var res := _drive_world(world, mode, way_plan, opts)
	world.line.way_matched.disconnect(record)
	for key in matched:
		var actual: int = matched[key]
		res.reached_ways["%s#way%d" % [key, actual]] = true
		if way_plan.has(key) and int(way_plan[key]) != actual:
			res.errors.append({"mode": mode, "where": key,
				"message": "Requested way %d but completed way %d" % [int(way_plan[key]), actual]})
	_dispose_world(world)
	return res


func _drive_world(world: Dictionary, mode: String, way_plan: Dictionary, opts: Dictionary) -> Dictionary:
	var line = world.line
	var out := {
		"errors": [],
		"skips": [],
		"reached_stops": {},
		"reached_steps": {},
		"reached_ways": {},
		"lost_tested": {},
		"hours_tested": {},
		"spoken": {},
		"end_state": {},
	}
	var say_fn := func(line_id: String) -> void:
		if line_id != "":
			out.spoken[line_id] = true

	var lose_targets: Dictionary = opts.get("lose_targets", {})
	var save_check := bool(opts.get("save_check", false))
	var expected_end: Dictionary = opts.get("expected_end", {})
	var save_counter: Dictionary = opts.get("save_counter", {"count": 0})
	var day_late := bool(opts.get("day_late", false))
	var test_hours := bool(opts.get("test_hours", false))
	var hours_tested_out: Dictionary = opts.get("hours_tested_out", {})

	var delayed_stops := {}
	var tested_hour_steps := {}
	var saved_step_entries := {}
	var saved_step_exits := {}
	var saved_queue_states := {}

	var last_state_tag := ""
	var stuck_turns := 0
	var turns := 0

	# Initial tick so start beats & initial step enter cleanly.
	_tick_world(world)
	_collect_spoken(world, out.spoken)

	while turns < max_turns:
		turns += 1
		_collect_spoken(world, out.spoken)

		# 1. Blocking presentation queue
		if line.blocked():
			var item: Dictionary = line.presentation()
			var token := str(item.get("token", ""))
			var q_tag := "pres:%s#%d" % [token, line.pending.size()]
			if q_tag != last_state_tag:
				last_state_tag = q_tag
				stuck_turns = 0
			else:
				stuck_turns += 1
				if stuck_turns > patience:
					out.errors.append({"mode": mode, "where": token, "message": diagnose_stuck(line, line.current_stop(), line.current_step())})
					return out

			# Mid-queue save/restore check BEFORE finishing this presentation
			if save_check and not saved_queue_states.has("before:" + q_tag):
				saved_queue_states["before:" + q_tag] = true
				_verify_save_restore(world, mode, "mid_queue:" + token, way_plan, expected_end, "", out, save_counter)
				if not out.errors.is_empty():
					return out

			var pres_res = _handle_presentation(world, item, mode, say_fn)
			if pres_res is Dictionary and pres_res.has("skip"):
				out.skips.append({"mode": mode, "where": token, "reason": str(pres_res.skip)})
				return out
			if pres_res is Dictionary and pres_res.has("error"):
				out.errors.append({"mode": mode, "where": token, "message": str(pres_res.error)})
				return out

			var finished_now: bool = not line.blocked() or str(line.presentation().get("token", "")) != token
			if not finished_now and save_check and not saved_queue_states.has("during:" + q_tag):
				saved_queue_states["during:" + q_tag] = true
				# Multi-tick presentation still active: save/restore mid-presentation catches pre-finish double pay
				_verify_save_restore(world, mode, "during_queue:" + token, way_plan, expected_end, "", out, save_counter)
				if not out.errors.is_empty():
					return out
			if finished_now and save_check and not saved_queue_states.has("after:" + q_tag):
				saved_queue_states["after:" + q_tag] = true
				# Verify save/restore right after popping this item (mid-queue if more remain, or post-reward)
				_verify_save_restore(world, mode, "after_queue:" + token, way_plan, expected_end, token, out, save_counter)
				if not out.errors.is_empty():
					return out

			_tick_world(world)
			continue

		# 2. Check campaign completion
		if _all_playable_done(line):
			break

		var stop: Dictionary = line.current_stop()
		if stop.is_empty():
			out.errors.append({"mode": mode, "where": "campaign", "message": diagnose_stuck(line, stop, {})})
			return out
		var sid := str(stop.id)

		# Handle unplayable stop explicitly
		if not bool(stop.get("playable", true)):
			out.skips.append({"mode": mode, "where": sid, "reason": "stop is marked playable=false; completed directly"})
			line.complete_stop(sid)
			_tick_world(world)
			continue

		out.reached_stops[sid] = true

		# Day-late shift before starting a stop
		if day_late and not delayed_stops.has(sid):
			delayed_stops[sid] = true
			_advance_world_hours(world, line.hours_per_day)
			_tick_world(world)
			if line.blocked():
				continue

		# Stop `when` gate
		var stop_when: Array = stop.get("when", [])
		if not stop_when.is_empty() and not line.holds(stop_when):
			var sw_tag := "stop_when:" + sid
			if sw_tag != last_state_tag:
				last_state_tag = sw_tag
				stuck_turns = 0
			else:
				stuck_turns += 1
				if stuck_turns > patience:
					out.errors.append({"mode": mode, "where": sid, "message": diagnose_stuck(line, stop, {})})
					return out
			# Try advancing time if a delayed consequence is waiting to unlock this stop
			if _can_advance_hours(world) and not line.pending_later().is_empty():
				var earliest := _next_later_delta(line)
				if earliest > 0.0:
					_advance_world_hours(world, earliest + 0.01)
			_tick_world(world)
			continue

		var step: Dictionary = line.current_step(sid)
		if step.is_empty():
			var ns_tag := "no_step:" + sid
			if ns_tag != last_state_tag:
				last_state_tag = ns_tag
				stuck_turns = 0
			else:
				stuck_turns += 1
				if stuck_turns > patience:
					out.errors.append({"mode": mode, "where": sid, "message": diagnose_stuck(line, stop, step)})
					return out
			_tick_world(world)
			continue

		var stid := str(step.id)
		var key := "%s/%s" % [sid, stid]
		out.reached_steps[key] = true

		# Opening-hours verification (closed rejection + open completion) from snapshot right before this step
		if test_hours and not tested_hour_steps.has(key) and line.open_window(sid, stid).has_window:
			tested_hour_steps[key] = true
			hours_tested_out[key] = true
			out.hours_tested[key] = true
			_verify_step_hours(world, stop, step, way_plan, out)
			if not out.errors.is_empty():
				return out

		# Save/restore at step entry boundary
		if save_check and not saved_step_entries.has(key):
			saved_step_entries[key] = true
			_verify_save_restore(world, mode, "before_step:" + key, way_plan, expected_end, "", out, save_counter)
			if not out.errors.is_empty():
				return out

		# If step is currently closed outside opening hours, advance to its opening hour
		if not line.is_open(sid, stid):
			if _can_advance_hours(world):
				var wait_h: float = line.opens_in(sid, stid)
				if is_finite(wait_h) and wait_h > 0.0:
					_advance_world_hours(world, wait_h + 0.01)
					_tick_world(world)
					continue
			out.errors.append({"mode": mode, "where": key, "message": diagnose_stuck(line, stop, step)})
			return out

		var losing := bool(lose_targets.get(key, false))
		var ways := _ways_of(step)
		var way_idx := -1 if losing else clampi(int(way_plan.get(key, 0)), 0, maxi(0, ways.size() - 1))
		var target_way: Array = step.get("lost", []) if losing else (ways[way_idx] if way_idx >= 0 and way_idx < ways.size() else [])

		var s_tag := "step:%s:%s" % [key, "lose" if losing else str(way_idx)]
		if s_tag != last_state_tag:
			last_state_tag = s_tag
			stuck_turns = 0
		else:
			stuck_turns += 1
			if stuck_turns > patience:
				out.errors.append({"mode": mode, "where": key, "message": diagnose_stuck(line, stop, step, target_way, losing)})
				return out

		var unmet := _unmet_conditions(line, target_way)
		var ctx := {
			"world": world,
			"line": line,
			"stop": stop,
			"step": step,
			"stop_id": sid,
			"step_id": stid,
			"key": key,
			"mode": mode,
			"way": target_way.duplicate(true),
			"way_index": way_idx,
			"ways": ways.duplicate(true),
			"lose": losing,
			"attempt": stuck_turns + 1,
			"unmet": unmet,
			"say": say_fn,
		}

		var step_res = _invoke_step_callback(ctx)
		if step_res is Dictionary and step_res.has("skip"):
			out.skips.append({"mode": mode, "where": key, "reason": str(step_res.skip)})
			return out
		if step_res is Dictionary and step_res.has("error"):
			out.errors.append({"mode": mode, "where": key, "message": str(step_res.error)})
			return out

		_tick_world(world)
		_collect_spoken(world, out.spoken)

		# Record outcome if step completed or was lost
		if losing and line.is_step_lost(sid, stid):
			out.lost_tested[key] = true
		elif not losing and line.is_step_done(sid, stid) and ways.is_empty():
			out.reached_ways["%s#way%d" % [key, way_idx]] = true
		elif losing and line.is_step_done(sid, stid):
			out.errors.append({"mode": mode, "where": key, "message": "Step '%s' succeeded when attempting to lose it" % key})
			return out

		# Save/restore right after a step finishes (and before its presentation queue drains if any, or after)
		if save_check and line.is_step_over(sid, stid) and not saved_step_exits.has(key):
			saved_step_exits[key] = true
			_verify_save_restore(world, mode, "after_step:" + key, way_plan, expected_end, "", out, save_counter)
			if not out.errors.is_empty():
				return out

	if turns >= max_turns and (line.blocked() or not _all_playable_done(line)):
		out.errors.append({"mode": mode, "where": line.current_step_key(), "message": "Exceeded max_turns (%d): %s" % [max_turns, diagnose_stuck(line, line.current_stop(), line.current_step())]})
		return out

	_collect_spoken(world, out.spoken)
	out.end_state = _end_signature(world)
	return out


func _verify_save_restore(
	source_world: Dictionary,
	mode: String,
	label: String,
	way_plan: Dictionary,
	expected_end: Dictionary,
	already_finished_token: String,
	out: Dictionary,
	save_counter: Dictionary
) -> void:
	var raw_snap: Dictionary = _snapshot_world(source_world)
	var encoded := JSON.stringify(raw_snap)
	var decoded = JSON.parse_string(encoded)
	if not decoded is Dictionary:
		out.errors.append({"mode": mode, "where": label, "message": "Snapshot did not round-trip through JSON"})
		return

	var restored := _spawn_world()
	if restored.is_empty():
		out.errors.append({"mode": mode, "where": label, "message": "make_world failed during save_restore"})
		return
	_restore_world(restored, decoded)
	save_counter.count = int(save_counter.count) + 1

	# Verify stale presentation token cannot replay or double-pay after load
	if already_finished_token != "":
		if restored.line.finish(already_finished_token):
			out.errors.append({
				"mode": mode,
				"where": label,
				"message": "Already-finished presentation token '%s' succeeded again after save/restore" % already_finished_token,
			})
			_dispose_world(restored)
			return

	var sub := _drive_world(restored, mode, way_plan, {})
	_dispose_world(restored)
	for k in sub.spoken:
		out.spoken[k] = true
	if not sub.errors.is_empty():
		for e: Dictionary in sub.errors:
			out.errors.append({
				"mode": mode,
				"where": label,
				"message": "After restore at %s: %s" % [label, str(e.message)],
			})
		return
	if not _dict_equal(sub.end_state, expected_end):
		out.errors.append({
			"mode": mode,
			"where": label,
			"message": "End state after restore at %s differs from baseline (possible double payment or lost state).\n  got:      %s\n  expected: %s" % [
				label, JSON.stringify(sub.end_state), JSON.stringify(expected_end),
			],
		})


func _verify_step_hours(
	source_world: Dictionary,
	stop: Dictionary,
	step: Dictionary,
	way_plan: Dictionary,
	out: Dictionary
) -> void:
	var sid := str(stop.id)
	var stid := str(step.id)
	var key := "%s/%s" % [sid, stid]
	var win: Dictionary = source_world.line.open_window(sid, stid)
	if not win.has_window:
		return
	var period: float = maxf(1.0, source_world.line.hours_per_day)
	var from_h := float(win.from)
	var to_h := float(win.to)
	var closed_span := fposmod(from_h - to_h, period)
	if is_zero_approx(closed_span):
		return  # Full-day window, never closed

	var snap: Dictionary = JSON.parse_string(JSON.stringify(_snapshot_world(source_world)))
	var ways := _ways_of(step)
	var way_idx := clampi(int(way_plan.get(key, 0)), 0, maxi(0, ways.size() - 1))
	var target_way: Array = ways[way_idx] if way_idx < ways.size() else []

	# 1. Midpoint of closed hours: must NOT be open and must NOT complete even if attempted
	var shut_at := fposmod(to_h + closed_span * 0.5, period)
	var w_closed := _spawn_world()
	_restore_world(w_closed, snap)
	_jump_to_hour(w_closed, shut_at)
	_tick_world(w_closed)
	if w_closed.line.is_open(sid, stid):
		out.errors.append({"mode": "hours", "where": key, "message": "Step '%s' reported open at closed hour %.2f (window [%.2f, %.2f))" % [key, shut_at, from_h, to_h]})
		_dispose_world(w_closed)
		return
	var ctx_closed := {
		"world": w_closed,
		"line": w_closed.line,
		"stop": stop,
		"step": step,
		"stop_id": sid,
		"step_id": stid,
		"key": key,
		"mode": "hours",
		"way": target_way.duplicate(true),
		"way_index": way_idx,
		"ways": ways.duplicate(true),
		"lose": false,
		"attempt": 1,
		"unmet": _unmet_conditions(w_closed.line, target_way),
		"say": func(_s: String) -> void: pass,
	}
	var verify_closed_fn = config.get("verify_closed", Callable())
	if verify_closed_fn is Callable and verify_closed_fn.is_valid():
		var vc = verify_closed_fn.call(ctx_closed)
		if vc is bool and not vc:
			out.errors.append({"mode": "hours", "where": key, "message": "verify_closed failed at closed hour %.2f for '%s'" % [shut_at, key]})
			_dispose_world(w_closed)
			return
		elif vc is Dictionary and vc.has("error"):
			out.errors.append({"mode": "hours", "where": key, "message": str(vc.error)})
			_dispose_world(w_closed)
			return
	# Try performing the step while closed — line.gd MUST prevent it from completing!
	_invoke_step_callback(ctx_closed)
	_tick_world(w_closed)
	if w_closed.line.is_step_done(sid, stid):
		out.errors.append({"mode": "hours", "where": key, "message": "Step '%s' completed while closed at hour %.2f (window [%.2f, %.2f))" % [key, shut_at, from_h, to_h]})
		_dispose_world(w_closed)
		return
	_dispose_world(w_closed)

	# 2. Opening hour: must be open and MUST complete when performed
	var w_open := _spawn_world()
	_restore_world(w_open, snap)
	_jump_to_hour(w_open, fposmod(from_h + 0.05, period))
	_tick_world(w_open)
	if not w_open.line.is_open(sid, stid):
		out.errors.append({"mode": "hours", "where": key, "message": "Step '%s' stayed closed at opening hour %.2f" % [key, from_h]})
		_dispose_world(w_open)
		return
	for attempt in range(1, patience + 1):
		if w_open.line.is_step_done(sid, stid):
			break
		if w_open.line.blocked():
			_handle_presentation(w_open, w_open.line.presentation(), "hours", func(s: String) -> void: out.spoken[s] = true)
			_tick_world(w_open)
			continue
		var ctx_open := {
			"world": w_open,
			"line": w_open.line,
			"stop": stop,
			"step": step,
			"stop_id": sid,
			"step_id": stid,
			"key": key,
			"mode": "hours",
			"way": target_way.duplicate(true),
			"way_index": way_idx,
			"ways": ways.duplicate(true),
			"lose": false,
			"attempt": attempt,
			"unmet": _unmet_conditions(w_open.line, target_way),
			"say": func(s: String) -> void:
				if s != "":
					out.spoken[s] = true,
		}
		var r = _invoke_step_callback(ctx_open)
		if r is Dictionary and r.has("skip"):
			out.skips.append({"mode": "hours", "where": key, "reason": str(r.skip)})
			_dispose_world(w_open)
			return
		_tick_world(w_open)
	if not w_open.line.is_step_done(sid, stid):
		out.errors.append({"mode": "hours", "where": key, "message": "At opening hour %.2f: %s" % [from_h, diagnose_stuck(w_open.line, stop, step, target_way, false)]})
	_dispose_world(w_open)


# -- World & callback helpers --

func _spawn_world() -> Dictionary:
	var maker = config.get("make_world", Callable())
	if maker is Callable and maker.is_valid():
		var w = maker.call()
		if w is Dictionary and w.get("line") != null:
			return w
	elif config.get("line") != null:
		return {"line": config.line}
	return {}


func _dispose_world(world: Dictionary) -> void:
	var disp = world.get("dispose", Callable())
	if disp is Callable and disp.is_valid():
		disp.call()
	elif world.get("step_host") != null and world.step_host.has_method("dispose"):
		world.step_host.dispose()


func _tick_world(world: Dictionary) -> void:
	var custom_tick = world.get("tick", Callable())
	if custom_tick is Callable and custom_tick.is_valid():
		custom_tick.call(dt)
		return
	if world.get("step_host") != null:
		world.step_host.tick(dt)
	world.line.tick(dt)


func _snapshot_world(world: Dictionary) -> Dictionary:
	var snap_fn = world.get("snapshot", Callable())
	if snap_fn is Callable and snap_fn.is_valid():
		return snap_fn.call()
	var base := {"line": world.line.snapshot()}
	if world.get("trip") != null:
		base["trip"] = world.trip.snapshot()
	return base


func _restore_world(world: Dictionary, data: Dictionary) -> void:
	var rest_fn = world.get("restore", Callable())
	if rest_fn is Callable and rest_fn.is_valid():
		rest_fn.call(data)
		return
	if data.has("trip") and world.get("trip") != null:
		world.trip.restore(data.trip)
	if data.has("line"):
		world.line.restore(data.line)
	else:
		world.line.restore(data)
	if world.get("step_host") != null:
		world.step_host.resume()


func _can_advance_hours(world: Dictionary) -> bool:
	var adv = world.get("advance_hours", Callable())
	if adv is Callable and adv.is_valid():
		return true
	return world.get("trip") != null


func _advance_world_hours(world: Dictionary, delta_hours: float) -> void:
	if delta_hours <= 0.0:
		return
	var adv = world.get("advance_hours", Callable())
	if adv is Callable and adv.is_valid():
		adv.call(delta_hours)
	elif world.get("trip") != null:
		world.trip.advance_hours(delta_hours)


func _jump_to_hour(world: Dictionary, target_hour: float) -> void:
	var set_h = world.get("set_hour", Callable())
	if set_h is Callable and set_h.is_valid():
		set_h.call(target_hour)
		return
	var cur: float = world.line.hour_of_day()
	if is_nan(cur):
		return
	var delta := fposmod(target_hour - cur, maxf(1.0, world.line.hours_per_day))
	if delta < 1e-4:
		delta = world.line.hours_per_day
	_advance_world_hours(world, delta)


func _next_later_delta(line) -> float:
	var now: float = line.now_hours()
	var best := INF
	for entry: Dictionary in line.pending_later():
		best = minf(best, maxf(0.0, float(entry.at) - now))
	return 0.0 if best == INF else best


func _invoke_step_callback(ctx: Dictionary):
	if bool(ctx.lose):
		var lose_fn = config.get("lose_step", Callable())
		if lose_fn is Callable and lose_fn.is_valid():
			return lose_fn.call(ctx)
	var handlers = config.get("handlers", {})
	if handlers is Dictionary and not handlers.is_empty():
		var kind := ""
		var kind_fn = config.get("step_kind", Callable())
		if kind_fn is Callable and kind_fn.is_valid():
			kind = str(kind_fn.call(ctx.step, ctx.stop))
		else:
			kind = str(ctx.step.get("kind", ""))
		if kind != "" and handlers.has(kind):
			var h = handlers[kind]
			if h is Callable and h.is_valid():
				return h.call(ctx)
	var do_fn = config.get("do_step", Callable())
	if do_fn is Callable and do_fn.is_valid():
		return do_fn.call(ctx)
	return {"skip": "no handler or do_step callback configured for '%s'" % str(ctx.key)}


func _handle_presentation(world: Dictionary, item: Dictionary, mode: String, say_fn: Callable):
	var pres_fn = config.get("present", Callable())
	if pres_fn is Callable and pres_fn.is_valid():
		var res = pres_fn.call(item, {"world": world, "line": world.line, "mode": mode, "say": say_fn})
		if res is bool and res:
			world.line.finish(str(item.get("token", "")))
		return res
	world.line.finish(str(item.get("token", "")))
	return true


func _collect_spoken(world: Dictionary, bag: Dictionary) -> void:
	var hear_fn = config.get("hear", Callable())
	if hear_fn is Callable and hear_fn.is_valid():
		var heard = hear_fn.call(world)
		if heard is Array:
			for h in heard:
				bag[str(h)] = true
		elif heard is Dictionary:
			for k in heard:
				if bool(heard[k]):
					bag[str(k)] = true
	var sp = world.get("spoken")
	if sp is Array:
		for h in sp:
			bag[str(h)] = true
	elif sp is Dictionary:
		for k in sp:
			if bool(sp[k]):
				bag[str(k)] = true


func _end_signature(world: Dictionary) -> Dictionary:
	var line = world.line
	var snap: Dictionary = line.snapshot()
	var step_states := {}
	for s: Dictionary in line.stops:
		var sid := str(s.id)
		for st in s.get("steps", []):
			if st is Dictionary and st.has("id"):
				var stid := str(st.id)
				var key := "%s/%s" % [sid, stid]
				if line.is_step_lost(sid, stid):
					step_states[key] = "lost"
				elif line.is_step_done(sid, stid):
					step_states[key] = "done"
				else:
					step_states[key] = "open"
	var sig := {
		"done_stops": snap.get("done_stops", {}),
		"step_states": step_states,
		"facts": snap.get("facts", {}),
		"finished_tokens": snap.get("finished_tokens", {}),
		"pending": snap.get("pending", []),
		"later": snap.get("later", []),
	}
	var ledger_fn = config.get("ledger", Callable())
	if ledger_fn is Callable and ledger_fn.is_valid():
		sig["ledger"] = ledger_fn.call(world)
	elif world.get("trip") != null:
		sig["cash"] = int(world.trip.cash)
	return JSON.parse_string(JSON.stringify(sig))


static func _dict_equal(a, b) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _dict_equal(a[k], b[k]):
				return false
		return true
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _dict_equal(a[i], b[i]):
				return false
		return true
	return a == b


static func _ways_of(step: Dictionary) -> Array:
	var out := []
	var done_c = step.get("done", [])
	if done_c is Array and not done_c.is_empty():
		out.append(done_c)
	var any_c = step.get("any", [])
	if any_c is Array:
		for w in any_c:
			if w is Array and not w.is_empty():
				out.append(w)
	return out


static func _unmet_conditions(line, list) -> Array:
	var out := []
	if not list is Array:
		return out
	for raw in list:
		var s := str(raw).strip_edges()
		if s == "":
			continue
		if not line.holds([s]):
			out.append(s)
	return out


static func _all_playable_done(line) -> bool:
	for s: Dictionary in line.stops:
		if bool(s.get("playable", true)) and not line.is_stop_done(str(s.id)):
			return false
	return true


# -- Report aggregation --

func _empty_report() -> Dictionary:
	return {
		"ok": true,
		"modes": {},
		"reached_stops": [],
		"unreached_stops": [],
		"reached_steps": [],
		"unreached_steps": [],
		"reached_ways": [],
		"lost_tested": [],
		"hours_tested": [],
		"save_points": 0,
		"spoken_lines": [],
		"unspoken_lines": [],
		"skips": [],
		"skip_count": 0,
		"errors": [],
		"summary": "",
		"_reached_stops": {},
		"_reached_steps": {},
		"_reached_ways": {},
		"_lost_tested": {},
		"_hours_tested": {},
		"_spoken": {},
	}


func _absorb_run(rep: Dictionary, run: Dictionary) -> void:
	for e in run.errors:
		rep.errors.append(e)
	for sk in run.skips:
		rep.skips.append(sk)
	for k in run.reached_stops:
		rep._reached_stops[k] = true
	for k in run.reached_steps:
		rep._reached_steps[k] = true
	for k in run.reached_ways:
		rep._reached_ways[k] = true
	for k in run.lost_tested:
		rep._lost_tested[k] = true
	for k in run.hours_tested:
		rep._hours_tested[k] = true
	for k in run.spoken:
		rep._spoken[k] = true


func _merge_into(dst: Dictionary, src: Dictionary) -> void:
	for e in src.errors:
		dst.errors.append(e)
	for sk in src.skips:
		dst.skips.append(sk)
	for k in src.reached_stops:
		dst._reached_stops[k] = true
	for k in src.reached_steps:
		dst._reached_steps[k] = true
	for k in src.reached_ways:
		dst._reached_ways[k] = true
	for k in src.lost_tested:
		dst._lost_tested[k] = true
	for k in src.hours_tested:
		dst._hours_tested[k] = true
	for k in src.spoken_lines:
		dst._spoken[k] = true
	dst.save_points += int(src.save_points)


func _finalize_report(rep: Dictionary, check_coverage := true) -> void:
	var all_stops := {}
	var all_steps := {}
	var probe := _spawn_world()
	if not probe.is_empty():
		for s: Dictionary in probe.line.stops:
			if not bool(s.get("playable", true)):
				continue
			var sid := str(s.id)
			all_stops[sid] = true
			for st in s.get("steps", []):
				if st is Dictionary and st.has("id") and bool(st.get("playable", true)):
					all_steps["%s/%s" % [sid, str(st.id)]] = true
		_dispose_world(probe)

	rep.reached_stops = _sorted_keys(rep._reached_stops)
	rep.reached_steps = _sorted_keys(rep._reached_steps)
	rep.reached_ways = _sorted_keys(rep._reached_ways)
	rep.lost_tested = _sorted_keys(rep._lost_tested)
	rep.hours_tested = _sorted_keys(rep._hours_tested)
	rep.spoken_lines = _sorted_keys(rep._spoken)

	var unreached_stops := []
	for sid in _sorted_keys(all_stops):
		if not rep._reached_stops.has(sid):
			unreached_stops.append(sid)
	rep.unreached_stops = unreached_stops

	var unreached_steps := []
	for key in _sorted_keys(all_steps):
		if not rep._reached_steps.has(key):
			unreached_steps.append(key)
	rep.unreached_steps = unreached_steps

	var unspoken := []
	for raw in config.get("expected_lines", []):
		var lid := str(raw)
		if lid != "" and not rep._spoken.has(lid):
			unspoken.append(lid)
	unspoken.sort()
	rep.unspoken_lines = unspoken

	if check_coverage and bool(config.get("require_all_lines", false)) and not unspoken.is_empty():
		rep.errors.append({
			"mode": "coverage",
			"where": "lines",
			"message": "%d expected line(s) were never spoken: %s" % [unspoken.size(), ", ".join(unspoken)],
		})

	rep.skip_count = rep.skips.size()
	rep.ok = rep.errors.is_empty()
	rep.erase("_reached_stops")
	rep.erase("_reached_steps")
	rep.erase("_reached_ways")
	rep.erase("_lost_tested")
	rep.erase("_hours_tested")
	rep.erase("_spoken")
	rep.summary = format_report(rep)


static func _sorted_keys(d: Dictionary) -> Array:
	var out := d.keys()
	out.sort()
	return out
