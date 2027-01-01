# lab

Measurement, capture, coverage, and automated playthrough helpers for testing a place without embedding game names or rules.

## Files

- `capture.gd`: attaches a 1280×720 `SubViewport` with the render loop paused for isolated deterministic frame captures (`attach`, `draw`).
- `flashes.gd`: detects single-frame bright-pixel flashes across consecutive rendered frames (`add`, `limit`, `count`, `moments`, `worst`).
- `frame.gd`: display-referred luminance histogram and camera registration record for an sRGB screenshot (`measure`, `camera_record`).
- `glyphs.gd`: scans scripts, scenes, resources, and JSON files for characters missing from a game's fonts (`lacking`, `strings`).
- `memory.gd`: reports renderer texture/buffer/main memory and per-node GPU memory breakdown (`now`, `line`, `weight`, `mesh_weight`, `worn`, `by_holder`, `screen`, `table`).
- `pace.gd`: measures uncapped frame-time distribution (`mean`, `median`, `p95`, `worst`, `shared`) without double-drawing freed GPU resources (`measure`).
- `walker.gd`: plays a `journey/line.gd` story end-to-end through game callbacks across six verification modes, reporting reached stops/steps/ways, spoken vs unspoken lines, counted skips, and exact stuck-condition diagnostics.

## Story walker (`walker.gd`)

`walker.gd` runs a `journey/line.gd` campaign (with optional `journey/step_host.gd` and `journey/trip.gd`) using callbacks supplied by the game so no game names, places, languages, or currencies appear in shared code. Rather than checking static markers alone, it invokes the game's step handlers and verifies that each step actually advances, fails outside its opening hours, survives a day's delay, recovers from lost steps, and produces an identical end state with zero double payments after JSON save/restore.

### Usage

```gdscript
const Walker := preload("res://addons/anka_world/lab/walker.gd")

var walker := Walker.new({
	"make_world": make_fresh_world,   # returns {line, step_host?, trip?, advance_hours?, snapshot?, restore?, dispose?}
	"handlers": {                     # dispatch by step.kind (or custom `step_kind` callable), or pass `do_step`
		"talk": do_talk_step,
		"use": do_use_step,
	},
	"lose_step": trigger_step_loss,   # optional; falls back to handler/do_step with ctx.lose = true
	"present": handle_presentation,   # optional; receives (item, ctx), returns true or calls line.finish(item.token)
	"ledger": read_end_ledger,        # optional; returns comparable wallet/payout counters for double-pay checks
	"expected_lines": all_line_ids,   # optional; reports any lines never spoken across the run
	"require_all_lines": true,        # optional; treat unspoken lines as an error
})
var report := walker.run_all()
assert(report.ok, Walker.format_report(report))
```

### Modes

Call `run_all(modes)` or any mode directly:

| Mode | Method | What it verifies |
| --- | --- | --- |
| `straight` | `run_straight(plan)` | Plays from start to finish on the default path, handling presentations and advancing to opening hours |
| `ways` | `run_ways()` | Exercises every way (`done` and each branch in `any`) of every step and confirms completion |
| `hours` | `run_hours()` | Plays a full day late at every stop, and tests every timed step at the midpoint of its closed hours (must not complete, plus optional `verify_closed`) and at its opening hour (must complete) |
| `lose` | `run_lose()` | Triggers `lost` on each losable step, confirms `is_step_lost` (not `is_step_done`), and finishes the campaign via its fallback/other way |
| `save_restore` | `run_save_restore(plan)` | JSON-round-trips `snapshot()` into a brand-new `make_world` at every step entry/exit and before, during, and after every queued presentation; rejects stale tokens and asserts identical end state and `ledger` (nothing paid twice) |
| `branches` | `run_branches()` | Plays every branch combination (explicit `config.branches` or auto-discovered from `any`, capped by `max_branch_runs` with excess combinations counted in `skips`) |

### Report and diagnostics

Every mode returns a dictionary with:
- `ok`: `true` iff `errors` is empty.
- `reached_stops`, `unreached_stops`, `reached_steps`, `unreached_steps`, `reached_ways`, `lost_tested`, `hours_tested`, `save_points`.
- `spoken_lines`, `unspoken_lines`: lines recorded via `ctx.say`, `config.hear`, or `world.spoken` compared against `expected_lines`.
- `skips`, `skip_count`: every check or step that could not run (unplayable stops, missing clock, handler returning `{"skip": reason}`, unreached branch/hour target, branch cap exceeded) is explicitly counted and never hidden.
- `errors`: each stuck failure includes `Walker.diagnose_stuck(...)`, naming the exact presentation token or `stop/step` and the exact unmet `when`, `requires`, `open`, `done`/`any`, or `lost` condition(s).
- `summary`: formatted via `Walker.format_report(report)`.

## What we considered and why it was not used

- **ChoiceScript `randomtest`**: plays branching scripts automatically and tracks line coverage, but is bound to ChoiceScript files and random walks rather than deterministic `journey/line.gd` mode matrices (closed/open hour checks, mid-presentation save/restore double-pay checks, and `StepHost` callbacks).
- **Generic Godot scene test runners (GUT / GdUnit4)**: provide assertion wrappers, not a campaign driver that understands `journey/line.gd` opening hours, blocking presentation tokens, lost-step fallbacks, and JSON snapshot equivalence. `walker.gd` stays a small `RefCounted` class that works in any headless `SceneTree` test or inside a full game test runner.

## Cost and limits

- `walker.gd` runs headless without a scene tree or window; pure simulation campaigns finish all six modes in tens of milliseconds. Full 3D game callbacks dominate runtime when wired to live navigation or physics.
- `walker.gd` calls `world.dispose()` (or `world.step_host.dispose()`) after every spawned world so closure cycles in `StepHost` handlers do not leak across multi-world runs.
- `walker.gd` cannot judge aesthetics, difficulty, or unwritten gameplay rules: it proves reachability, opening-hour enforcement, fallback recovery, line coverage, and save/restore idempotence for the callbacks the game supplies.
- Verified by `tests/anka_walker.gd` on two invented settings (an alpine weather station using `StepHost` and a custom clock, and a night botanical seed vault using `Trip` and a four-item presentation queue) plus seven broken-game fault tests.
