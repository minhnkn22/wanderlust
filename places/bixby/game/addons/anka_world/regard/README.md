# Regard

Load `regard.gd` once per person or organisation, with a JSON rule table and
a separate mutable save dictionary. The following numbers are example tuning.

```json
{
  "min": -3, "max": 9, "chapters": ["met", "helped"], "caps": [1, 4, 9],
  "actions": {
    "chat": {"gain": 1, "group": "gesture", "progress": true},
    "flirt": {"group": "gesture", "progress": true, "tiers": [[0, "hello"], [3, "invite"]]},
    "gift": {"items": {"pear": 2}, "group": "gesture", "progress": true},
    "perk": {"from": 4, "days": 1},
    "forgive": {"through": -1, "gain": 2, "days": 1}
  }
}
```

```gdscript
var contact := preload("res://addons/anka_world/regard/regard.gd").new(rules, saved)
contact.visit(completed_event, day, milestones)
var result := contact.act("gift", day, milestones, offered_item)
if not result.is_empty():
    take_item(offered_item)
```

`move(delta)` clamps raw standing to the scale. `bond()` applies the cap for
the current zero-based `chapter()` without discarding earned gains. Omit
chapters and caps for an ordinary reputation scale. `visit` accepts the next
event in order at nonnegative standing. Subsequent visits need a later day
and a higher cumulative count of distinct milestones. Pass the same monotonic
counters after a reload.

`act(action, day, milestones, item="")` returns {} without mutation on refusal.
`from`, `through` and minimum `chapter` are inclusive. A group shares its last
action stamp. Set matching delays on all its members. `days` sets a minimum
gap and `progress` requires both a later day and new history. The last matching
ascending tier uses standing before the action. Success returns its `tier`
(or an empty string) and the new visible `bond`. Item tables replace the gain
and reject unknown gifts. Check possession before calling. Inventory, dialogue,
world gates and applying perks belong to the host.

One stamp per used group and one for visits. Work per action scales with tier
count. Save the dictionary as JSON. Keep rule IDs stable across saves.
`tests/anka_gameplay.gd` covers personal visits, forgiveness, a reload and
an organisation granting clearance.
