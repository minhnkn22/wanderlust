# Regard

Relationships, feelings, memory, delayed word-of-mouth, and hourly schedules/meetings in pure `RefCounted` GDScript. No editor plugin, no autoload, no scene nodes, no spawning or drawing, and no game names or prose.

## Files

- `regard.gd`: one relationship (`Regard.new(rules, state)`) and a cast-wide circle (`Regard.circle(rules_by_id, state)`). Caller owns the mutable save dictionary; older saves without new keys load cleanly.
- `schedule.gd`: hourly whereabouts and arranged meetings (`Schedule.new(data)`), wrapping over midnight, supporting specific days / repeating cycles and `when` conditions, yielding when a mission claims a person so nobody is in two places, and tracking on-time, late, and stood-up meetings. Uses the same schedule JSON format as `tools/story/check.py`.

## Single relationship (`regard.gd`)

Load `regard.gd` once per person or organisation with a JSON rule table and a separate mutable save dictionary. All new fields are optional; existing rule tables and saves continue to work unchanged.

```json
{
  "min": -5, "max": 10, "caps": [2, 5, 10], "reason_limit": 12,
  "uncap_when": ["fact sworn"],
  "scales": {
    "trust": {"min": -3, "max": 6, "start": 0},
    "warmth": {"min": 0, "max": 8, "start": 1},
    "fear": {"min": 0, "max": 5, "start": 0}
  },
  "steps": [
    {"id": "estranged", "override": true, "when": ["fact feud"]},
    {"id": "hostile", "from": -5},
    {"id": "wary", "from": -2},
    {"id": "stranger", "from": 0},
    {"id": "deckhand", "from": 2},
    {"id": "trusted", "from": 4, "chapter": 1}
  ],
  "blocks": [{"id": "feud", "when": ["fact feud"]}],
  "chapters": [
    {"id": "mend_nets", "after": "first_haul", "min_bond": 1, "topic": "net_story", "floor": 2},
    {"id": "night_tide", "after": "done lantern_run", "min_bond": 3, "topic": "tide_secret", "gain": 1}
  ],
  "milestones": [
    {"id": "boat_key", "chapter": 2, "min_bond": 6, "when": ["fact storm_clear"], "done_when": ["fact sworn"], "after_visit": true}
  ],
  "actions": {
    "gift": {
      "items": {"smoked_eel": {"bond": 2, "warmth": 2}, "brass_hook": 2},
      "default_gain": 1, "per_day": 2,
      "wear": [1.0, 0.5, 0.0], "wear_days": 3
    },
    "favours": {"from": 2, "min_scales": {"trust": 1}, "max_scales": {"fear": 2}, "days": 1, "limit": 2, "tiers": [[2, "rope"], [5, "skiff"]]},
    "amends": {"through": -1, "gain": 2, "scales": {"trust": 1}, "days": 1}
  },
  "choices": {
    "storm_blame": {
      "once": true, "remember": "blame_pick",
      "options": {"own_up": {"bond": 1, "scales": {"trust": 2}}, "deny": {"bond": -2, "scales": {"trust": -2}}}
    }
  }
}
```

Key methods on `Regard`:
- `move(by, reason="", at=NAN)` / `bond(holds=Callable())` / `raw_bond()` / `chapter()`: clamped raw standing and chapter-capped visible standing (uncapped when `uncap_when` holds).
- `feeling(scale, holds=Callable())` / `feelings(holds=Callable())` / `shift(scale, by, reason="", at=NAN)`: read and change additional named scales (`trust`, `warmth`, `fear`, ...).
- `step(holds=Callable())` / `step_id(holds=Callable())`: named standing step from `rules.steps` (first matching `override: true` wins; otherwise last matching numeric/chapter/condition threshold).
- `next_step(day, progress, holds=Callable())`: returns a structured token dictionary for UI display without hardcoded prose (`blocked`, `amends`, `story`, `bond`, `wait`, `visit`, `milestone`, `grow`, `max`).
- `visit(event, day, progress, opts={})`: advances the next chapter in order; supports plain strings or dicts in `rules.chapters` (`after`, `when`, `min_bond`, `floor`, `gain`, `days`, `progress`) and optional `post_story_when`/`post_story_days` fallback.
- `act(action, day, progress, item="", opts={})`: returns `{}` without mutation on refusal. Supports `from`/`through`/`chapter`, `min_scales`/`max_scales`, `when`, `group`, `days`, `progress`, `limit`, `per_day`, `cooldown_hours`, `default_gain` (for unlisted gifts; omit to reject unknown gifts), `bonus` (in `opts`), and diminishing returns via `wear` with `wear_days` or `wear_hours` recovery. Returns `{bond, tier, gain, liked, scales, wear}`.
- `choose(topic, option, day=0, progress=0, opts={})`: dialogue or world choices with `once`/`limit`/`per_day`/`days`/`cooldown_hours`/`wear`, scale shifts, and memory recording.
- `remember(key, value=true, at=NAN)` / `knows(key)` / `memory(key, default=null)` / `forget(key)` / `memories()`: remembered choices, facts, and rumours.
- `reasons(limit=-1, scale="")` / `last_reason(scale="")`: bounded log (`reason_limit`, default 12) of the last standing and scale changes (`{scale, by, to, reason, at?}`).

## Cast circle & delayed word-of-mouth (`Regard.circle`)

```gdscript
const Regard := preload("res://addons/anka_world/regard/regard.gd")
const Schedule := preload("res://addons/anka_world/regard/schedule.gd")

var circle := Regard.circle(rules_by_id, save.regard)
circle.bind_line(line)

var sched := Schedule.new(schedule_data)
sched.bind_line(line)

# Plug straight into journey/line.gd without glue:
line.ask = func(w: PackedStringArray) -> bool: return circle.ask(w) or sched.ask(w)
line.perform = func(w: PackedStringArray) -> void:
    if not circle.perform(w): sched.perform(w)
```

- `circle.person(id)`: returns the `Regard` instance bound to `save.regard.people[id]`.
- `circle.spread(from_id, key, delay_hours, opts={})`: queues delayed word-of-mouth (`to`, `tag`, `only_met`, `bond`, `scales`, `reason`, `unless`, `skip_if_known`).
- `circle.tell(who, key, value=true, opts={})`: remembers `key` directly on `who` and cancels any pending delayed rumour for `(who, key)`.
- `circle.advance(now_hours=NAN)` (alias `tick()`): delivers all due rumours in deterministic `(at, order)` order and emits `heard(who, entry)`.

## Hourly schedules & meetings (`schedule.gd`)

Accepts the same schedule formats checked by `tools/story/check.py` (`{who: [slots]}`, `{who: {schedule, when, unlock}}`, `[{id, schedule, when, unlock}]`, or `{days_per_cycle, hours_per_day, people}`).

```json
{
  "days_per_cycle": 7,
  "people": {
    "bren": {
      "schedule": [
        {"from": 6, "to": 14, "place": "south_pier", "do": ["talk", "gift", {"id": "sail", "when": ["fact storm_clear"]}]},
        {"from": 14, "to": 20, "place": "smokehouse", "do": ["talk", "gift"]},
        {"from": 6, "to": 14, "place": "market_square", "days": [3, 6], "priority": 1, "do": ["talk", "buy_fish"]}
      ]
    }
  }
}
```

- **Over-midnight & days**: `[from, to)` wraps cleanly over midnight; an overnight shift (`from > to`) belongs to the day it started on, and `days_per_cycle` repeats 1-indexed days (`1..N`).
- **Queries**: `where(who, now=NAN)`, `who_at(place, now=NAN)`, `activities(who, now=NAN)`, `can_do(who, action, now=NAN)`, `next_open(who, now=NAN)`, `next_hour(target_hour, now=NAN)`.
- **Mission yielding**: `claim(who, owner, place="")`, `release(who, owner="")`, `claimed_by(who)`, `sync_claims(claimed, owner="mission")`. Claimed people disappear from `where()`/`who_at()` and yield any active meeting via `meeting_yielded` without standing the player up.
- **Arranged meetings**: `arrange(who, place, at_hours, opts={})` (with `early`, `grace`, `late`, `do`, `on_attend`, `on_late`, `on_stood_up`), `arrive(who_or_id, place="", now=NAN)` (returns `on_time`, `late` with `late_by`, `early` with `wait_hours`, `stood_up`, `claimed`, or `none`), `cancel_meeting(who_or_id, reason="cancelled")`, `meeting_status(who_or_id, now=NAN)`.
- **Signals**: `moved`, `yielded`, `released`, `meeting_arranged`, `meeting_ready`, `meeting_late`, `meeting_attended`, `meeting_stood_up`, `meeting_yielded`, `meeting_cancelled`.
- **Save/restore**: `snapshot()` and `restore(data)` round-trip claims, meetings, and place tracking through JSON.

## Plain-word `journey/line.gd` conditions & results

| Where | Condition (`ask`) | Result (`perform`) |
| --- | --- | --- |
| `regard.gd` (`Circle`) | `bond <who> [op] <n>`, `feeling <who> <scale> [op] <n>`, `standing <who> <step_id>`, `chapter <who> [op] <n>`, `knows <who> <key> [val]` | `bond <who> <delta> [reason...]`, `feeling <who> <scale> <delta> [reason...]`, `remember <who> <key> [val]`, `forget <who> <key>`, `tell <who> <key> [val]`, `spread <from> <key> <hours> [bond:<d>] [<scale>:<d>] [tag:<t>] [to:<a,b>]` |
| `schedule.gd` | `at <who> <place>`, `available <who>`, `can_do <who> <action>`, `claimed <who> [owner]`, `meeting <who> [status]` | `claim <who> <owner> [place]`, `release <who> [owner]`, `meet <who> <place> <in_hours> [grace] [late]`, `cancel_meeting <who>` |

Comparison `[op]` supports `>=` (default when omitted), `<=`, `>`, `<`, `==`, `!=`.

## What we considered and why it was not used

- **NPC Relationship & Gifting System / NPC Routine Scheduler (grgy078033, MIT)**: focused Godot 4 plugins for relationship levels, gifts, and schedules, but built around Godot `Resource` files and `Node` components rather than caller-owned JSON state, chapter-capped standing, delayed word-of-mouth, mission-yielding claims, or `journey/line.gd` `ask`/`perform` verbs.
- **Pandora (MIT)** and **Dialogue Manager (Nathan Hoad, MIT)**: strong MIT-licensed RPG database and dialogue addons for Godot 4, but ship as editor plugins/autoloads with their own storage formats. `addons/anka_world` requires zero editor plugins, zero autoloads, and plain JSON data shared with `tools/story/check.py`.

## Cost and limits

- Pure `RefCounted` GDScript; `O(steps + actions)` per call for `Regard`, `O(people * slots + meetings)` per `Schedule.tick()`, zero scene nodes or per-frame allocations when idle, frame-rate independent (driven by monotonic clock hours and integer days).
- Does not spawn actors, pathfind, draw UI, hold inventory, or format localized prose: callers own inventory, dialogue lines, actor placement, and formatting of `next_step()` tokens.
- Verified by `tests/anka_gameplay.gd` (unchanged legacy callers), `tests/anka_regard.gd` (two invented settings: a fishing village with market days and a night train crew, at 20/60/144 Hz and across mid-run JSON saves), and `tests/story_check.py` (schedule day/condition/overnight bilocation linting).
