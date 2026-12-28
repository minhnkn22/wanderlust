# Next stop: line of stops and contextual lessons

Design and status for `feat/next-stop` (Atum World `addons/anka_world/journey/line.gd`, pinned in `places/bixby/atum.lock.json`, wired into `places/bixby/game/`).

## What came from Veil of the Mandate (and what did not)

Taken over into `addons/anka_world/journey/line.gd` (from Veil's `game/story.gd`, `game/missions.gd`, `game/lessons.gd`, and `tests/game_ways.gd`):

- Plain-word conditions (`holds`) with `!` negation and plain-word results (`apply`: `fact`, `unfact`, `complete`, `learn`, `note`, `once k: res`, `if cond: res`) answered by the game through `ask` and `perform` callbacks.
- Data-driven steps (`done`, `any`, `on`, `then`) and contextual one-at-a-time lessons (`at`, `after`, `when`, `now`, `while`, `done`, `secs`, `priority`) with `{action}` placeholders formatted by the game into key caps (`Line.format_actions`).
- Out-of-order completion: `look()` evaluates all playable undone stops and their active steps so work done early is never asked again; lessons whose `done` already holds are marked known silently.
- Save/restore state (`facts`, `done_stops`, `done_steps`, `known_lessons`, `lessons_enabled`), with lessons toggleable and remembered across reloads.
- Headless test structure (`tests/next_stop.gd`) that plays every step of every playable stop in order, out of order, from saves, and with skips.

Left out on purpose: combat, stealth, guards, heat, failure states, time limits that fail or lock a stop, and scene-tree or drawing dependencies.

## Data format (`places/bixby/game/data/journey.json`)

- **Stop**: `{id, name, checkpoint?, scene?, venue?, stretch?, playable (default true), when?, then?, steps: [...]}`
  - Unbuilt stops set `"playable": false` and carry their real steps as dormant data so building the place only flips `"playable": true`.
  - Playable today (8): `dewey`, `berkeley`, `incline`, `pch`, `julia-pfeiffer`, `bixby`, `fort-point`, `bush`.
  - Dormant data (9): `cross-creek` (Malibu), `santa-barbara`, `pismo`, `piedras-blancas`, `ragged-point`, `gorda`, `king-city` (King City Supercharger), `point-lobos`, `santa-cruz`.
- **Step**: `{id, text, action?, playable (default true), requires?, when?, done?, any?, on?, then?}`
  - `requires` gates steps waiting on unmerged capabilities (e.g. `["can sit"]`, `["can eat", "can sip"]`, `["can window"]`, `["can arm"]`) so stops finish cleanly today and activate automatically once the hands module lands.
- **Lesson**: `{id, text, action?, after?, at?, when?, now?, while?, done?, secs?, priority?}`
  - Uses `{action}` names only (`move`, `run`, `use`, `enter`, `leave`, `brake`, `view`, `auto`, `order`, `sit`, `eat`, `sip`, `window`, `arm`, `photo`, `lights`, `stops`, `advance`); `story/hud.gd` resolves them to keyboard caps.

## Plain-word vocabulary answered by the game

- **Built into `Line`**: `done <stop>`, `step <stop>/<step>`, `doing <stop>`, `lesson <id>`, `fact <name>`, plus any active fact or transient `did(word)`.
- **Answered by `journey.gd`**: `paid <venue>`, `ordered <venue>`, `checked_in <venue>`, `stamped <cp>`, `at_scene <scene>`, `charging`, `photo_at <stop>`.
- **Answered by `story.gd` (`_ask_line`)**: `looked`, `walked`, `drove`, `in_car`, `on_foot`, `near_car`, `lights_on`, `autopilot`, `door_open <venue>`, `outside <venue>`, `near <venue> <anchor> <radius>`, `near_stop <cp>`, `at_stretch <stretch>`, `can <action>`, and hand words (`sat`, `ate`, `sipped`, `window_down`, `arm_out`) via `report_hand()`.

## HUD and save notes

- Shown with existing controls only (no colour, size, type, or layout changes): `cue` shows `"Next stop"` + stop name (+ distance) + current step; `card` keeps the Coast guide roadbook texts; `hint` puts the active lesson on its top row.
- Still needs UI slots if desired later: a dedicated lesson card/toast separate from the key row, and a visible UI toggle for `lessons_enabled` (already persisted in saves).
- Old v1/v2 saves without a `"line"` block reconcile completed stops from `preview_stamps` so halfway trips keep their stamps and ask only for the next open step.
