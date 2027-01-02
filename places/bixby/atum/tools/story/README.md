# tools/story

Static checking for story data folders before a game runs. Python standard library only; holds no game names, places, languages, or currencies.

## Files

- `check.py`: reads a story folder through a game-supplied manifest JSON, checks references, conditions, languages, opening hours, delayed consequences, audio/assets, spoilers, and cast bilocation, keeping errors and warnings apart.

## Usage

```sh
python3 tools/story/check.py path/to/story/manifest.json
python3 tools/story/check.py path/to/story/manifest.json --json
python3 tools/story/check.py path/to/story/manifest.json --strict
```

You may also pass a directory containing `manifest.json` or `story.manifest.json`. Exit code is `1` on any error (`--strict` also exits `1` on warnings) and `0` otherwise. Plain sentences are printed by default; `--json` outputs `{"ok", "errors", "warnings", "stats"}`.

## Manifest format

All relative paths resolve from `root` (defaults to the manifest's directory). Omit any optional section that a game does not use.

```json
{
  "root": ".",
  "hours_per_day": 24,
  "languages": ["en", "de"],
  "placeholders": ["station", "speed"],
  "cast": ["katrin", "lukas"],
  "places": ["base_hut", "ridge_mast"],
  "scenes": ["dawn_radio"],
  "conditions": ["near", "calibrated"],
  "results": ["give", "post", "unpost"],
  "placement_verbs": {"set": ["post"], "clear": ["unpost"]},
  "initial_facts": ["season.winter"],
  "external_facts": ["mast_reached"],
  "output_facts": ["shift.complete"],
  "audio_dir": "audio",
  "asset_dir": "assets",
  "files": {
    "stops": "stops.json",
    "dialogues": ["dialogues.json"],
    "cutscenes": "cutscenes.json",
    "texts": {"en": "loc/en.json", "de": "loc/de.json"},
    "episodes": "episodes.json",
    "schedules": "schedules.json",
    "artifacts": "artifacts.json"
  },
  "spoilers": [
    {"until": "cable_audit", "words": ["sabotage"], "facts": ["cable.cut"]}
  ]
}
```

## What `check.py` checks

| Check | Severity | Catches |
| --- | --- | --- |
| Choices | Error | No open answer, shut first or leave answer, non-numeric time limit, or a timed question without an open fallback |
| Duplicate keys & IDs | Error | Duplicate JSON keys; duplicate stop, step, lesson, dialogue, cutscene, artifact, or episode IDs |
| Dangling IDs | Error | Unknown stops, steps, scenes, cast, places, lessons, line references (`scene:index` / `scene:variant` / `scene:id`), speaker mismatches, and unknown condition/result verbs |
| Circular & unreachable conditions | Error | Direct cycles in `when`/`requires` (`done`, `step`, `lost`, `past`), indirect fact cycles, contradictory `X`/`!X`, impossible `lost` references, and steps with no satisfiable completion condition |
| Fact consistency | Error / Warning | Facts read anywhere (`when`, `requires`, `done`, `any`, `lost`, `if`, `unless`) and never set (error); facts set and never read (warning) |
| Languages & placeholders | Error | Missing translation for a declared language, empty text, unbalanced `{...}` braces, placeholder mismatch between languages, and unknown placeholders |
| Opening hours | Error | Malformed `open` windows, step `open` windows that can never intersect their stop's `open` window (half-open `[from, to)` modulo `hours_per_day`, wrapping over midnight), and `hour` conditions disjoint from `open` |
| Delayed `in` consequences | Error / Warning | Self-rescheduling `in 0` loops and negative delays (error); unconditional `in` consequences with no `unless` and no matching `drop` (warning); `drop` matching nothing and one-shot `in 0` (warning) |
| Audio & assets | Error | Missing files listed in `audio`, `voice`, `voiced_audio_refs`, `asset`, or `assets` |
| Spoilers | Error | Any stop/step/note/dialogue/cutscene text or condition before `until` (or inside an episode/stop with `must_not_spoil` / `forbid_words` / `forbid_facts`) that reveals a forbidden word (Unicode word-boundary, case-insensitive, across every language) or forbidden fact early |
| Bilocation | Error | One cast member placed in two distinct places in the same step, across concurrent unordered steps of the same stop, in overlapping cast schedule windows (wrapping over midnight), across unordered timed stops, or in a timed stop/scene conflicting with their schedule unless `override_schedule: true` |
| Unused dialogue scenes | Warning | Dialogue scenes defined in `dialogues` and never referenced by any stop, beat, cutscene, or episode |

## What we considered and why it was not used

Before writing `check.py`, we reviewed maintained open-source dialogue and interactive-fiction validators:

- **ink (`inklecate`)** and **Yarn Spinner (`ysc`)**: strong static compilers for dangling targets, variable types, and syntax, but tightly coupled to `.ink` and `.yarn` scripting languages and external .NET/C# toolchains. Atum World stories are plain JSON driving `addons/anka_world/journey/line.gd`.
- **ChoiceScript (`quicktest` / `randomtest`)**: validates branching graphs and unreachable text, but expects ChoiceScript indentation files and a Node.js runtime, and has no model for modular opening hours, delayed `in` consequences, cast schedules, or spoilers.
- **Dialogic (Godot plugin)** and **Twine (`Tweego`)**: editor- or HTML-passage-oriented formats rather than headless CI validators over split mission, cutscene, localization, and schedule JSON tables.
- **Vale**: useful for prose style linting, but cannot resolve story graph reachability, `journey/line.gd` condition/result semantics, opening-hour intersections, delayed consequence drops, or cast bilocation.

A single stdlib Python checker driven by a game manifest runs headless in milliseconds with zero dependencies and validates the exact `journey/line.gd` semantics shared across projects.

## Cost and limits

- Runs in milliseconds on typical story folders (`O(stops * steps + placements^2 + lines * spoiler_words)`), standard library only.
- Static reachability is conservative over custom game `ask` verbs (treated as satisfiable unless a built-in/fact dependency blocks them); runtime behaviour, animations, navigation, and save/restore invariants are verified by `addons/anka_world/lab/walker.gd`.
- Verified by `tests/story_check.py` on two invented settings (an English/German alpine weather station and an English/Spanish botanical seed vault) plus 44 hand-injected fault cases.
