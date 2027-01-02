#!/usr/bin/env python3
"""Static checker for story folders driven by a game-supplied manifest.

Python standard library only. Knows no game names, places, languages or currencies.

Usage:
    python3 tools/story/check.py path/to/manifest.json [--json] [--strict]
    python3 tools/story/check.py path/to/story_dir     [--json] [--strict]
"""

from __future__ import annotations

import argparse
from collections import defaultdict, deque
import json
import math
from pathlib import Path
import re
import sys
from typing import Any

BUILTIN_CONDITIONS = {"done", "step", "lost", "past", "hour", "doing", "lesson", "fact"}
BUILTIN_RESULTS = {"fact", "unfact", "complete", "learn", "note", "in", "drop", "once", "if"}
BUILTIN_MOODS = {"neutral", "smile", "grin", "angry", "worried", "surprised", "hurt", "tired", "smug"}
BUILTIN_ACTS = {
    "talk_a", "talk_b", "talk_c", "nod", "shake_head", "shrug", "point",
    "arms_crossed", "hands_up", "laugh", "clap", "fist_bump", "handshake",
    "give", "take", "toss", "catch", "hold_phone", "phone_call",
    "sit_kerb", "stool", "chair", "lean", "wave",
}
PLACEHOLDER_RE = re.compile(r"\{([^{}]*)\}")
TEXT_KEY_RE = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$")
BUILTIN_UI_PREFIXES = ("ui.",)
BUILTIN_DEFAULT_KEYS = {
    "hud.closed", "hud.saved", "hud.loaded", "hud.save_failed", "hud.cant_save",
    "hud.hurry", "hud.skip", "hud.skip_again", "hud.hide_tips",
    "key.group.move", "key.group.story", "key.move", "key.run", "key.use", "key.use.short",
    "key.wait", "key.wait.short", "key.journal", "key.journal.short", "key.tips",
    "key.pause", "key.hurry", "key.hurry.short", "key.skip", "key.skip.short", "set.master",
    "spot.open_door", "spot.close_door", "hud.door_locked",
}
BUILTIN_MECHANICS: dict[str, dict[str, set[str]]] = {
    "climb": {
        "steps": {"climb", "rope"},
        "conditions": {"climbing", "climbed", "above", "below", "rope_anchored"},
        "results": set(),
        "placeholders": {"climb", "rope"},
        "words": {
            "key.climb", "key.climb.short", "key.climb.drop",
            "key.rope", "key.rope.short", "spot.climb_up", "spot.climb_down",
            "hud.no_hold", "hud.no_rope_anchor",
        },
    },
    "drive": {
        "steps": {"drive", "park", "stop_at"},
        "conditions": {"driving", "riding_scooter", "in_vehicle", "parked", "parked_at", "vehicle_at", "pulled_over", "cruising"},
        "results": {"park_vehicle"},
        "placeholders": {"enter", "handbrake", "view", "pull_over", "cruise_up", "cruise_down"},
        "words": {
            "key.enter", "key.enter.short", "key.exit_vehicle", "key.handbrake", "key.handbrake.short",
            "key.view", "key.view.short", "spot.enter_vehicle", "spot.ride_scooter", "hud.cannot_exit",
            "key.pull_over", "key.pull_over.short", "key.rejoin",
            "key.cruise_up", "key.cruise_up.short", "key.cruise_down", "key.cruise_down.short",
            "hud.pulled_over", "hud.no_pullout", "hud.cruise_off",
        },
    },
    "horse": {
        "steps": {"ride_horse", "horse"},
        "conditions": {"riding_horse", "on_horse", "horse_at"},
        "results": {"summon_horse"},
        "placeholders": {"mount", "horse_jump"},
        "words": {
            "key.mount", "key.mount.short", "key.dismount", "key.horse_jump", "key.horse_jump.short",
            "spot.mount_horse", "hud.cannot_dismount",
        },
    },
    "fight": {
        "steps": {"fight", "fight_lesson"},
        "conditions": {"fighting", "fight_won", "fight_lost", "lesson_done"},
        "results": {"start_fight", "end_fight"},
        "placeholders": {"strike", "heavy", "counter", "dodge", "grab", "disarm"},
        "words": {
            "key.strike", "key.strike.short", "key.heavy", "key.heavy.short",
            "key.counter", "key.counter.short", "key.dodge", "key.dodge.short",
            "key.grab", "key.grab.short", "key.disarm", "key.disarm.short",
            "spot.fight", "spot.spar", "hud.fight_won", "hud.fight_lost", "hud.lesson_done",
        },
    },
    "stealth": {
        "steps": {"stealth", "sneak"},
        "conditions": {"crouched", "hidden", "spotted", "wanted", "disguised", "outfit", "alert", "in_zone"},
        "results": {"outfit", "clear_heat", "alert_guards"},
        "placeholders": {"crouch", "hide", "disguise"},
        "words": {
            "key.crouch", "key.crouch.short", "key.hide", "key.hide.short", "key.unhide",
            "key.disguise", "key.disguise.short", "spot.hide", "spot.leave_hide", "spot.disguise",
            "hud.spotted", "hud.hidden", "hud.disguised", "hud.caught_retry",
        },
    },
}
STEP_TO_MECHANIC: dict[str, str] = {
    step_kind: mname
    for mname, spec in BUILTIN_MECHANICS.items()
    for step_kind in spec["steps"]
}
TEXT_FIELDS = ("name", "title", "text", "help", "why", "stinger", "head", "label", "heading", "about", "reaction")


class Issue:
    __slots__ = ("severity", "code", "where", "message")

    def __init__(self, severity: str, code: str, where: str, message: str) -> None:
        self.severity = severity
        self.code = code
        self.where = where
        self.message = message

    def to_dict(self) -> dict[str, str]:
        return {
            "severity": self.severity,
            "code": self.code,
            "where": self.where,
            "message": self.message,
        }


class StoryChecker:
    def __init__(self, manifest_path: Path) -> None:
        self.manifest_path = manifest_path.resolve()
        self.base_dir = self.manifest_path.parent
        self.errors: list[Issue] = []
        self.warnings: list[Issue] = []

        self.manifest: dict[str, Any] = {}
        self.root: Path = self.base_dir
        self.hours_per_day: float = 24.0
        self.languages: list[str] = []
        self.allowed_placeholders: set[str] | None = None
        self.known_cast: set[str] | None = None
        self.known_places: set[str] | None = None
        self.known_scenes: set[str] = set()
        self.scene_aliases: dict[str, str] = {}
        self.known_conditions: set[str] | None = None
        self.known_results: set[str] | None = None
        self.known_moods: set[str] = set(BUILTIN_MOODS)
        self.known_acts: set[str] = set(BUILTIN_ACTS)
        self.mechanics: dict[str, dict[str, Any]] = {}
        self.mechanic_default_keys: set[str] = set()
        self.known_holds: set[str] = set()
        self.known_vehicles: set[str] = set()
        self.known_horses: set[str] = set()
        self.known_fights: set[str] = set()
        self.known_hides: set[str] = set()
        self.known_outfits: set[str] = set()
        self.known_guards: set[str] = set()
        self.placement_set_verbs: set[str] = set()
        self.placement_clear_verbs: set[str] = set()
        self.initial_facts: set[str] = set()
        self.external_facts: set[str] = set()
        self.output_facts: set[str] = set()
        self.audio_dir: Path = self.base_dir
        self.asset_dir: Path = self.base_dir

        self.stops: list[dict[str, Any]] = []
        self.stop_by_id: dict[str, dict[str, Any]] = {}
        self.stop_index: dict[str, int] = {}
        self.steps_by_stop: dict[str, dict[str, dict[str, Any]]] = {}
        self.lessons: list[dict[str, Any]] = []
        self.lesson_by_id: dict[str, dict[str, Any]] = {}
        self.notices: list[dict[str, Any]] = []
        self.dialogues: dict[str, Any] = {}
        self.choices: dict[str, dict[str, Any]] = {}
        self.has_choices_file: bool = False
        self.place_doc: dict[str, Any] | None = None
        self.people_doc: dict[str, Any] | None = None
        self.regard_doc: dict[str, Any] | None = None
        self.text_table_keys: set[str] | None = None
        self.cutscenes: dict[str, dict[str, Any]] = {}
        self.episodes: list[dict[str, Any]] = []
        self.schedules: dict[str, list[dict[str, Any]]] = defaultdict(list)
        self.schedule_cycle: int = 0
        self.artifacts: dict[str, dict[str, Any]] = {}
        self.spoiler_rules: list[dict[str, Any]] = []

        self.written_facts: set[str] = set()
        self.read_facts: dict[str, list[str]] = defaultdict(list)
        self.referenced_scenes: set[str] = set()
        self.delayed_entries: list[dict[str, Any]] = []
        self.drop_targets: list[tuple[str, str]] = []
        self.stop_scenes: dict[str, set[str]] = defaultdict(set)
        self.step_scenes: dict[tuple[str, str], set[str]] = defaultdict(set)
        self.placements: list[dict[str, Any]] = []

    def err(self, code: str, where: str, message: str) -> None:
        self.errors.append(Issue("error", code, where, message))

    def warn(self, code: str, where: str, message: str) -> None:
        self.warnings.append(Issue("warning", code, where, message))

    # -- JSON loading with duplicate key detection --

    def _load_json(self, path: Path, label: str) -> Any:
        if not path.is_file():
            self.err("missing_file", label, f"Missing file: {path}")
            return None

        def hook(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
            obj: dict[str, Any] = {}
            for k, v in pairs:
                if k in obj:
                    self.err("duplicate_key", label, f"Duplicate JSON key {k!r}")
                obj[k] = v
            return obj

        try:
            text = path.read_text(encoding="utf-8")
            return json.loads(text, object_pairs_hook=hook)
        except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
            self.err("invalid_json", label, f"Cannot read JSON: {exc}")
            return None

    def _resolve(self, raw: str, base: Path | None = None) -> Path:
        p = Path(raw)
        if p.is_absolute():
            return p
        return (base or self.root) / p

    def _as_paths(self, val: Any) -> list[str]:
        if isinstance(val, str):
            return [val]
        if isinstance(val, list):
            return [str(v) for v in val if isinstance(v, str)]
        return []

    # -- Opening-hour interval helpers (half-open [from, to) mod period) --

    def _parse_open(self, raw: Any, where: str) -> list[tuple[float, float]] | None:
        if raw is None:
            return None
        if isinstance(raw, list) and len(raw) >= 2:
            a, b = raw[0], raw[1]
        elif isinstance(raw, dict) and "from" in raw and "to" in raw:
            a, b = raw["from"], raw["to"]
        else:
            self.err("invalid_open_window", where, f"Malformed open window {raw!r}; expected [from, to] or {{from, to}}")
            return None
        if not (isinstance(a, (int, float)) and not isinstance(a, bool) and isinstance(b, (int, float)) and not isinstance(b, bool)):
            self.err("invalid_open_window", where, f"Non-numeric open window {raw!r}")
            return None
        af, bf = float(a), float(b)
        if not (math.isfinite(af) and math.isfinite(bf)) or af < 0.0 or bf < 0.0 or af > self.hours_per_day or bf > self.hours_per_day:
            self.err("invalid_open_window", where, f"Open window {raw!r} is outside [0, {self.hours_per_day:g}]")
            return None
        return self._intervals(af, bf)

    def _intervals(self, start: float, end: float) -> list[tuple[float, float]]:
        p = self.hours_per_day
        s = start % p
        e = end % p
        if abs((end - start) % p) < 1e-9:
            return [(0.0, p)]
        if s < e:
            return [(s, e)]
        out: list[tuple[float, float]] = []
        if s < p:
            out.append((s, p))
        if e > 0.0:
            out.append((0.0, e))
        return out

    def _point_interval(self, hour: float) -> list[tuple[float, float]]:
        p = self.hours_per_day
        h = hour % p
        eps = 1e-4
        if h + eps <= p:
            return [(h, h + eps)]
        return [(h, p), (0.0, eps)]

    @staticmethod
    def _intersect(a: list[tuple[float, float]], b: list[tuple[float, float]]) -> list[tuple[float, float]]:
        out: list[tuple[float, float]] = []
        for a0, a1 in a:
            for b0, b1 in b:
                lo = max(a0, b0)
                hi = min(a1, b1)
                if hi - lo > 1e-9:
                    out.append((lo, hi))
        return out

    @classmethod
    def _overlaps(cls, a: list[tuple[float, float]], b: list[tuple[float, float]]) -> bool:
        return bool(cls._intersect(a, b))

    # -- Manifest & data loading --

    def load(self) -> bool:
        raw = self._load_json(self.manifest_path, self.manifest_path.name)
        if not isinstance(raw, dict):
            self.err("invalid_manifest", self.manifest_path.name, "Manifest must be a JSON object")
            return False
        self.manifest = raw
        if "root" in raw and isinstance(raw["root"], str):
            self.root = self._resolve(raw["root"], self.base_dir)
        else:
            self.root = self.base_dir

        hpd = raw.get("hours_per_day", 24)
        if isinstance(hpd, (int, float)) and not isinstance(hpd, bool) and hpd > 0:
            self.hours_per_day = float(hpd)
        else:
            self.err("invalid_manifest", "manifest.hours_per_day", f"Invalid hours_per_day: {hpd!r}")

        langs = raw.get("languages", [])
        if isinstance(langs, list):
            self.languages = [str(x) for x in langs if isinstance(x, str) and x.strip()]

        if "language_names" in raw:
            ln = raw["language_names"]
            if not isinstance(ln, dict):
                self.err("invalid_manifest", "manifest.language_names", "manifest.language_names must be an object")
            else:
                for k, v in ln.items():
                    if self.languages and str(k) not in self.languages:
                        self.err("unknown_language", f"manifest.language_names.{k}", f"Language name for undeclared language {k!r}")
                    if not isinstance(v, str) or not v.strip():
                        self.err("empty_text", f"manifest.language_names.{k}", f"Language name for {k!r} must be a non-empty string")
                for lang in self.languages:
                    if lang not in ln:
                        self.err("missing_language", "manifest.language_names", f"Missing language_names entry for {lang!r}")

        if "moods" in raw and isinstance(raw["moods"], list):
            self.known_moods.update(str(x) for x in raw["moods"] if isinstance(x, str) and x.strip())
        if "acts" in raw and isinstance(raw["acts"], list):
            self.known_acts.update(str(x) for x in raw["acts"] if isinstance(x, str) and x.strip())

        if "placeholders" in raw and isinstance(raw["placeholders"], list):
            self.allowed_placeholders = {str(x) for x in raw["placeholders"]}

        if "cast" in raw:
            self._load_cast_spec(raw["cast"], "manifest.cast")

        if "places" in raw:
            if isinstance(raw["places"], list):
                self.known_places = {str(x) for x in raw["places"]}
            elif isinstance(raw["places"], dict):
                self.known_places = {str(k) for k in raw["places"].keys()}
            else:
                self.err("invalid_manifest", "manifest.places", "manifest.places must be a list or object")

        if "scenes" in raw:
            if isinstance(raw["scenes"], list):
                self.known_scenes.update(str(x) for x in raw["scenes"])
            elif isinstance(raw["scenes"], dict):
                for k, v in raw["scenes"].items():
                    self.known_scenes.add(str(k))
                    if isinstance(v, str):
                        self.scene_aliases[str(k)] = v
                        self.known_scenes.add(v)

        if "conditions" in raw and isinstance(raw["conditions"], list):
            self.known_conditions = {str(x) for x in raw["conditions"]}
        if "results" in raw and isinstance(raw["results"], list):
            self.known_results = {str(x) for x in raw["results"]}
        if "mechanics" in raw:
            self._ingest_mechanics(raw["mechanics"], "manifest.mechanics")

        pv = raw.get("placement_verbs", {})
        if isinstance(pv, dict):
            self.placement_set_verbs = {str(x) for x in pv.get("set", [])}
            self.placement_clear_verbs = {str(x) for x in pv.get("clear", [])}

        self.initial_facts = {str(x) for x in raw.get("initial_facts", [])}
        self.external_facts = {str(x) for x in raw.get("external_facts", [])}
        self.output_facts = {str(x) for x in raw.get("output_facts", [])}
        self.written_facts.update(self.initial_facts)
        self.written_facts.update(self.external_facts)

        self.audio_dir = self._resolve(str(raw["audio_dir"])) if isinstance(raw.get("audio_dir"), str) else self.root
        self.asset_dir = self._resolve(str(raw["asset_dir"])) if isinstance(raw.get("asset_dir"), str) else self.root

        for rule in raw.get("spoilers", []):
            if isinstance(rule, dict):
                self.spoiler_rules.append({**rule, "_where": "manifest.spoilers"})

        files = raw.get("files", {})
        if not isinstance(files, dict):
            self.err("invalid_manifest", "manifest.files", "manifest.files must be an object")
            return False

        # Load cast/places files if provided under files
        for p in self._as_paths(files.get("cast")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._load_cast_spec(doc, p)
        for p in self._as_paths(files.get("places")):
            doc = self._load_json(self._resolve(p), p)
            if isinstance(doc, list):
                self.known_places = (self.known_places or set()) | {str(x) for x in doc}
            elif isinstance(doc, dict):
                self.known_places = (self.known_places or set()) | {str(k) for k in doc.keys()}

        # Load stops / missions
        for p in self._as_paths(files.get("stops")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_stops(doc, p)

        # Load dialogues
        for p in self._as_paths(files.get("dialogues")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_dialogues(doc, p)

        # Load cutscenes
        for p in self._as_paths(files.get("cutscenes")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_cutscenes(doc, p)

        # Load artifacts
        for p in self._as_paths(files.get("artifacts")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_artifacts(doc, p)

        # Load episodes
        for p in self._as_paths(files.get("episodes")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_episodes(doc, p)

        # Load schedules
        for p in self._as_paths(files.get("schedules")):
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_schedules(doc, p)

        # Load choices, place, people, regard if provided
        for p in self._as_paths(files.get("choices")):
            self.has_choices_file = True
            doc = self._load_json(self._resolve(p), p)
            if doc is not None:
                self._ingest_choices(doc, p)
        for p in self._as_paths(files.get("place")):
            doc = self._load_json(self._resolve(p), p)
            if isinstance(doc, dict):
                self.place_doc = doc
                if isinstance(doc.get("places"), dict) and self.known_places is None:
                    self.known_places = {str(k) for k in doc["places"].keys()}
                if "mechanics" in doc:
                    self._ingest_mechanics(doc["mechanics"], f"{p}.mechanics")
            elif doc is not None:
                self.err("invalid_place", p, "Place file must be a JSON object")
        for p in self._as_paths(files.get("mechanics")):
            doc = self._load_json(self._resolve(p), p)
            if isinstance(doc, dict):
                self._ingest_mechanics(doc.get("mechanics", doc), p)
            elif isinstance(doc, list):
                self._ingest_mechanics(doc, p)
            elif doc is not None:
                self.err("invalid_mechanics", p, "Mechanics file must be a JSON object or list")
        for p in self._as_paths(files.get("people")):
            doc = self._load_json(self._resolve(p), p)
            if isinstance(doc, dict):
                self.people_doc = doc
                if self.known_cast is None:
                    self.known_cast = set()
                    if "player" in doc:
                        self.known_cast.add("player")
                    if isinstance(doc.get("cast"), dict):
                        self.known_cast.update(str(k) for k in doc["cast"].keys())
            elif doc is not None:
                self.err("invalid_people", p, "People file must be a JSON object")
        for p in self._as_paths(files.get("regard")):
            doc = self._load_json(self._resolve(p), p)
            if isinstance(doc, dict):
                self.regard_doc = doc
            elif doc is not None:
                self.err("invalid_regard", p, "Regard file must be a JSON object")

        # Load localized text tables
        texts_spec = files.get("texts")
        if isinstance(texts_spec, dict):
            self._check_language_tables(texts_spec)
        else:
            for p in self._as_paths(texts_spec):
                doc = self._load_json(self._resolve(p), p)
                if doc is not None:
                    self._check_texts_in_value(doc, p)

        # Check manifest-listed assets
        self._apply_mechanic_vocab()
        for a in raw.get("assets", []):
            if isinstance(a, str):
                self._check_asset_file(a, "manifest.assets", audio=False)
        for a in raw.get("audio", []):
            if isinstance(a, str):
                self._check_asset_file(a, "manifest.audio", audio=True)

        return True

    def _ingest_mechanics(self, spec: Any, where: str) -> None:
        if isinstance(spec, list):
            for idx, item in enumerate(spec):
                if not isinstance(item, str) or not item.strip():
                    self.err("invalid_mechanics", f"{where}[{idx}]", "Mechanic entry must be a non-empty string")
                    continue
                mname = item.strip()
                if mname not in BUILTIN_MECHANICS:
                    self.err("unknown_mechanic", f"{where}[{idx}]", f"Unknown mechanic {mname!r}")
                    continue
                self.mechanics.setdefault(mname, {})
        elif isinstance(spec, dict):
            for k, val in spec.items():
                mname = str(k).strip()
                if mname not in BUILTIN_MECHANICS:
                    self.err("unknown_mechanic", f"{where}.{mname}", f"Unknown mechanic {mname!r}")
                    continue
                if isinstance(val, bool):
                    if val:
                        self.mechanics.setdefault(mname, {})
                    else:
                        self.mechanics.pop(mname, None)
                elif isinstance(val, dict):
                    prev = self.mechanics.get(mname, {})
                    self.mechanics[mname] = {**prev, **val}
                else:
                    self.err("invalid_mechanics", f"{where}.{mname}", f"Mechanic {mname!r} config must be true/false or an object")
        else:
            self.err("invalid_mechanics", where, "mechanics must be a list or object")

    def _apply_mechanic_vocab(self) -> None:
        for mname in self.mechanics:
            spec = BUILTIN_MECHANICS[mname]
            if self.known_conditions is not None:
                self.known_conditions.update(spec["conditions"])
            if self.known_results is not None:
                self.known_results.update(spec["results"])
            if self.allowed_placeholders is not None:
                self.allowed_placeholders.update(spec["placeholders"])
            self.mechanic_default_keys.update(spec["words"])

    def _load_cast_spec(self, spec: Any, where: str) -> None:
        if self.known_cast is None:
            self.known_cast = set()
        if isinstance(spec, list):
            for item in spec:
                if isinstance(item, str):
                    self.known_cast.add(item)
                elif isinstance(item, dict) and "id" in item:
                    cid = str(item["id"])
                    self.known_cast.add(cid)
                    self._ingest_person_schedule(
                        cid,
                        item.get("schedule", item.get("day")),
                        f"{where}.{cid}",
                        self._extract_when_list(item),
                        int(item.get("days_per_cycle", 0)) if isinstance(item.get("days_per_cycle"), int) else 0,
                    )
        elif isinstance(spec, dict):
            for k, v in spec.items():
                cid = str(k)
                self.known_cast.add(cid)
                if isinstance(v, dict):
                    self._ingest_person_schedule(
                        cid,
                        v.get("schedule", v.get("day")),
                        f"{where}.{cid}",
                        self._extract_when_list(v),
                        int(v.get("days_per_cycle", 0)) if isinstance(v.get("days_per_cycle"), int) else 0,
                    )
        else:
            self.err("invalid_manifest", where, "cast must be a list or object")

    @staticmethod
    def _extract_when_list(obj: dict[str, Any]) -> list[str]:
        out: list[str] = []
        raw_when = obj.get("when")
        if isinstance(raw_when, list):
            out.extend(str(x).strip() for x in raw_when if str(x).strip())
        elif isinstance(raw_when, str) and raw_when.strip():
            out.append(raw_when.strip())
        raw_unlock = obj.get("unlock")
        if isinstance(raw_unlock, str) and raw_unlock.strip():
            out.append(raw_unlock.strip())
        elif isinstance(raw_unlock, list):
            out.extend(str(x).strip() for x in raw_unlock if str(x).strip())
        return out

    def _ingest_person_schedule(
        self,
        who: str,
        slots: Any,
        where: str,
        person_when: list[str] | None = None,
        person_cycle: int = 0,
    ) -> None:
        if not isinstance(slots, list):
            return
        base_when = list(person_when or [])
        for i, slot in enumerate(slots):
            if not isinstance(slot, dict):
                self.err("invalid_schedule", f"{where}[{i}]", "Schedule slot must be an object")
                continue
            place = slot.get("place")
            away = bool(slot.get("away", False))
            if not away and (not isinstance(place, str) or not place.strip()):
                self.err("invalid_schedule", f"{where}[{i}]", "Schedule slot missing place")
                continue
            iv = self._parse_open(slot.get("open", slot), f"{where}[{i}]")
            if iv is None:
                continue
            days_set: set[int] | None = None
            if "days" in slot and slot["days"] is not None:
                raw_days = slot["days"]
                if not isinstance(raw_days, list) or any(
                    not isinstance(d, int) or isinstance(d, bool) or d < 1 for d in raw_days
                ):
                    self.err("invalid_schedule", f"{where}[{i}].days", f"Schedule slot days must be positive integers: {raw_days!r}")
                    continue
                if raw_days:
                    days_set = set(raw_days)
            raw_pri = slot.get("priority", 0)
            pri = int(raw_pri) if isinstance(raw_pri, int) and not isinstance(raw_pri, bool) else 0
            raw_cyc = slot.get("cycle", person_cycle or self.schedule_cycle)
            cyc = int(raw_cyc) if isinstance(raw_cyc, int) and not isinstance(raw_cyc, bool) and raw_cyc > 0 else 0
            slot_when = base_when + self._extract_when_list(slot)
            raw_win = slot.get("open", slot)
            if isinstance(raw_win, list) and len(raw_win) >= 2:
                raw_from, raw_to = float(raw_win[0]), float(raw_win[1])
            elif isinstance(raw_win, dict) and "from" in raw_win and "to" in raw_win:
                raw_from, raw_to = float(raw_win["from"]), float(raw_win["to"])
            else:
                raw_from, raw_to = 0.0, self.hours_per_day
            self.schedules[who].append({
                "who": who,
                "place": str(place or ""),
                "intervals": iv,
                "raw_from": raw_from,
                "raw_to": raw_to,
                "days": days_set,
                "cycle": cyc,
                "when": slot_when,
                "away": away,
                "priority": pri,
                "raw": slot,
                "where": f"{where}[{i}]",
            })

    def _ingest_stops(self, doc: Any, where: str) -> None:
        if isinstance(doc, list):
            raw_stops = doc
            raw_lessons = []
            raw_spoilers = []
            raw_notices = []
        elif isinstance(doc, dict):
            raw_stops = doc.get("stops", doc.get("missions", []))
            raw_lessons = doc.get("lessons", [])
            raw_spoilers = doc.get("spoilers", [])
            raw_notices = doc.get("notices", [])
        else:
            self.err("invalid_stops", where, "Stops document must be a list or object")
            return

        if not isinstance(raw_stops, list):
            self.err("invalid_stops", where, "stops must be a list")
            return

        for idx, raw in enumerate(raw_stops):
            if not isinstance(raw, dict) or not raw.get("id"):
                self.err("invalid_stop", f"{where}[{idx}]", "Stop entry must be an object with non-empty 'id'")
                continue
            sid = str(raw["id"])
            if sid in self.stop_by_id:
                self.err("duplicate_id", f"{where}/{sid}", f"Duplicate stop id {sid!r}")
                continue
            self.stop_index[sid] = len(self.stops)
            self.stops.append(raw)
            self.stop_by_id[sid] = raw
            self.steps_by_stop[sid] = {}
            steps = raw.get("steps", [])
            if not isinstance(steps, list):
                self.err("invalid_stop", f"{where}/{sid}", "Stop 'steps' must be a list")
                continue
            for sidx, st in enumerate(steps):
                if not isinstance(st, dict) or not st.get("id"):
                    self.err("invalid_step", f"{where}/{sid}.steps[{sidx}]", "Step entry must be an object with non-empty 'id'")
                    continue
                stid = str(st["id"])
                if stid in self.steps_by_stop[sid]:
                    self.err("duplicate_id", f"{sid}/{stid}", f"Duplicate step id {stid!r} in stop {sid!r}")
                    continue
                self.steps_by_stop[sid][stid] = st

        if isinstance(raw_lessons, list):
            for idx, l in enumerate(raw_lessons):
                if not isinstance(l, dict) or not l.get("id"):
                    self.err("invalid_lesson", f"{where}.lessons[{idx}]", "Lesson must be an object with non-empty 'id'")
                    continue
                lid = str(l["id"])
                if lid in self.lesson_by_id:
                    self.err("duplicate_id", f"lesson/{lid}", f"Duplicate lesson id {lid!r}")
                    continue
                self.lessons.append(l)
                self.lesson_by_id[lid] = l

        if isinstance(raw_spoilers, list):
            for rule in raw_spoilers:
                if isinstance(rule, dict):
                    self.spoiler_rules.append({**rule, "_where": f"{where}.spoilers"})

        if isinstance(raw_notices, list):
            for idx, entry in enumerate(raw_notices):
                if not isinstance(entry, dict):
                    self.err("invalid_notice", f"{where}.notices[{idx}]", "Notice entry must be an object")
                    continue
                self.notices.append({**entry, "_where": f"{where}.notices[{idx}]"})
        elif raw_notices is not None:
            self.err("invalid_notice", f"{where}.notices", "notices must be a list")

    def _ingest_choices(self, doc: Any, where: str) -> None:
        if not isinstance(doc, dict):
            self.err("invalid_choices", where, "Choices file must be a JSON object")
            return
        for key, val in doc.items():
            cid = str(key)
            if cid in self.choices:
                self.err("duplicate_id", f"{where}/{cid}", f"Duplicate choice id {cid!r}")
                continue
            if not isinstance(val, dict):
                self.err("invalid_choice", f"{where}/{cid}", "Choice entry must be an object")
                continue
            self.choices[cid] = val

    def _ingest_dialogues(self, doc: Any, where: str) -> None:
        scenes_obj = doc.get("scenes") if isinstance(doc, dict) and "scenes" in doc else doc
        if not isinstance(scenes_obj, dict):
            self.err("invalid_dialogues", where, "Dialogues file must be an object or have a 'scenes' object")
            return
        for key, val in scenes_obj.items():
            sid = str(key)
            if sid in self.dialogues:
                self.err("duplicate_id", f"{where}/{sid}", f"Duplicate dialogue scene id {sid!r}")
                continue
            self.dialogues[sid] = val
            self.known_scenes.add(sid)

    def _ingest_cutscenes(self, doc: Any, where: str) -> None:
        if isinstance(doc, dict) and isinstance(doc.get("cutscenes"), list):
            entries = [(str(c.get("id", "")), c) for c in doc["cutscenes"] if isinstance(c, dict)]
        elif isinstance(doc, dict):
            entries = [(str(k), v) for k, v in doc.items() if isinstance(v, dict)]
        else:
            self.err("invalid_cutscenes", where, "Cutscenes file must be an object or contain a 'cutscenes' list")
            return
        for cid, entry in entries:
            if not cid:
                self.err("invalid_cutscene", where, "Cutscene missing 'id'")
                continue
            if cid in self.cutscenes:
                self.err("duplicate_id", f"{where}/{cid}", f"Duplicate cutscene id {cid!r}")
                continue
            self.cutscenes[cid] = entry
            self.known_scenes.add(cid)

    def _ingest_artifacts(self, doc: Any, where: str) -> None:
        if isinstance(doc, list):
            items = [(str(a.get("id", "")), a) for a in doc if isinstance(a, dict)]
        elif isinstance(doc, dict):
            items = [(str(k), v) for k, v in doc.items() if isinstance(v, dict)]
        else:
            self.err("invalid_artifacts", where, "Artifacts file must be a list or object")
            return
        for aid, item in items:
            if not aid:
                self.err("invalid_artifact", where, "Artifact missing 'id'")
                continue
            if aid in self.artifacts:
                self.err("duplicate_id", f"{where}/{aid}", f"Duplicate artifact id {aid!r}")
                continue
            self.artifacts[aid] = item

    def _ingest_episodes(self, doc: Any, where: str) -> None:
        eps = doc.get("episodes") if isinstance(doc, dict) and "episodes" in doc else doc
        if not isinstance(eps, list):
            self.err("invalid_episodes", where, "Episodes file must be a list or have an 'episodes' list")
            return
        seen_ids: set[str] = set()
        for idx, ep in enumerate(eps):
            if not isinstance(ep, dict):
                self.err("invalid_episode", f"{where}[{idx}]", "Episode entry must be an object")
                continue
            eid = str(ep.get("id", f"episode_{idx}"))
            if eid in seen_ids:
                self.err("duplicate_id", f"{where}/{eid}", f"Duplicate episode id {eid!r}")
                continue
            seen_ids.add(eid)
            self.episodes.append(ep)

    def _ingest_schedules(self, doc: Any, where: str) -> None:
        if isinstance(doc, dict) and "people" in doc and isinstance(doc["people"], (dict, list)):
            cyc = doc.get("days_per_cycle", 0)
            if isinstance(cyc, int) and not isinstance(cyc, bool) and cyc > 0:
                self.schedule_cycle = cyc
            self._ingest_schedules(doc["people"], where)
            return
        if isinstance(doc, dict):
            for who, entry in doc.items():
                if isinstance(entry, dict):
                    slots = entry.get("schedule", entry.get("day", []))
                    pwhen = self._extract_when_list(entry)
                    pcyc = int(entry.get("days_per_cycle", 0)) if isinstance(entry.get("days_per_cycle"), int) else 0
                    self._ingest_person_schedule(str(who), slots, f"{where}.{who}", pwhen, pcyc)
                else:
                    self._ingest_person_schedule(str(who), entry, f"{where}.{who}")
        elif isinstance(doc, list):
            for idx, entry in enumerate(doc):
                if not isinstance(entry, dict):
                    continue
                who = str(entry.get("who", entry.get("id", "")))
                if not who:
                    self.err("invalid_schedule", f"{where}[{idx}]", "Schedule entry missing 'who'/'id'")
                    continue
                pwhen = self._extract_when_list(entry)
                pcyc = int(entry.get("days_per_cycle", 0)) if isinstance(entry.get("days_per_cycle"), int) else 0
                self._ingest_person_schedule(who, entry.get("schedule", entry.get("day", [])), f"{where}.{who}", pwhen, pcyc)
        else:
            self.err("invalid_schedule", where, "Schedules file must be a list or object")

    # -- Language & placeholder checks --

    def _extract_placeholders(self, text: str, where: str) -> list[str]:
        if not isinstance(text, str):
            self.err("invalid_text", where, f"Expected string text, got {type(text).__name__}")
            return []
        if not text.strip():
            self.err("empty_text", where, "Text string is empty")
            return []
        names = PLACEHOLDER_RE.findall(text)
        if text.count("{") != text.count("}") or text.count("{") != len(names):
            self.err("malformed_placeholder", where, f"Unbalanced or nested braces in text: {text!r}")
        cleaned: list[str] = []
        for n in names:
            tok = n.strip()
            if not tok:
                self.err("malformed_placeholder", where, f"Empty placeholder '{{}}' in text: {text!r}")
                continue
            cleaned.append(tok)
            if self.allowed_placeholders is not None and tok not in self.allowed_placeholders:
                self.err("unknown_placeholder", where, f"Unknown placeholder {{{tok}}} in text")
        return sorted(cleaned)

    def _is_lang_dict(self, obj: Any) -> bool:
        if not isinstance(obj, dict) or not obj or not self.languages:
            return False
        lang_set = set(self.languages)
        keys = set(obj.keys())
        return bool(keys & lang_set) and keys <= lang_set

    def _check_localized(self, val: Any, where: str) -> None:
        if isinstance(val, str):
            self._extract_placeholders(val, where)
            return
        if not isinstance(val, dict):
            return
        if self.languages:
            missing = [lang for lang in self.languages if lang not in val]
            if missing:
                self.err("missing_language", where, f"Missing translation for language(s): {', '.join(missing)}")
            present = [lang for lang in self.languages if lang in val]
            if not present:
                return
            first_lang = present[0]
            first_val = val[first_lang]
            if isinstance(first_val, list):
                for lang in present:
                    lv = val[lang]
                    if not isinstance(lv, list):
                        self.err("invalid_text", f"{where}.{lang}", f"Expected list to match {first_lang}")
                        continue
                    if len(lv) != len(first_val):
                        self.err("length_mismatch", f"{where}.{lang}", f"List length {len(lv)} in {lang} differs from {len(first_val)} in {first_lang}")
                for i in range(min((len(val[l]) for l in present if isinstance(val[l], list)), default=0)):
                    self._check_localized({l: val[l][i] for l in present if isinstance(val[l], list)}, f"{where}[{i}]")
                return
            ref_tokens: list[str] | None = None
            ref_lang = ""
            for lang in present:
                toks = self._extract_placeholders(val[lang], f"{where}.{lang}")
                if ref_tokens is None:
                    ref_tokens = toks
                    ref_lang = lang
                elif toks != ref_tokens:
                    self.err(
                        "placeholder_mismatch",
                        where,
                        f"Placeholder mismatch between {ref_lang} ({ref_tokens}) and {lang} ({toks})",
                    )

    def _check_language_tables(self, mapping: dict[str, Any]) -> None:
        tables: dict[str, dict[str, Any]] = {}
        for lang, rel in mapping.items():
            if not isinstance(rel, str):
                continue
            doc = self._load_json(self._resolve(rel), rel)
            if isinstance(doc, dict):
                tables[str(lang)] = doc
            elif doc is not None:
                self.err("invalid_text_table", rel, "Language table must be a JSON object")
        langs = self.languages or list(tables.keys())
        for lang in langs:
            if lang not in tables:
                self.err("missing_language_file", "manifest.files.texts", f"Missing text table for language {lang!r}")
        all_keys: set[str] = set()
        for t in tables.values():
            all_keys.update(t.keys())
        self.text_table_keys = set(all_keys)
        for key in sorted(all_keys):
            entry = {lang: tables[lang][key] for lang in langs if lang in tables and key in tables[lang]}
            self._check_localized(entry, f"texts.{key}")

    def _check_text_key(self, text: Any, where: str) -> None:
        if not isinstance(text, str) or self.text_table_keys is None:
            return
        if not TEXT_KEY_RE.match(text):
            return
        if text.startswith(BUILTIN_UI_PREFIXES) or text in BUILTIN_DEFAULT_KEYS or text in self.mechanic_default_keys:
            return
        if text not in self.text_table_keys:
            self.err("missing_text_key", where, f"Text key {text!r} is missing from language tables")

    def _check_texts_in_value(self, value: Any, where: str) -> None:
        if isinstance(value, dict):
            if self._is_lang_dict(value):
                self._check_localized(value, where)
                return
            if self.languages and any(l in value for l in self.languages):
                lang_subset = {l: value[l] for l in self.languages if l in value}
                self._check_localized(lang_subset, where)
            for k, v in value.items():
                if k in self.languages:
                    continue
                if isinstance(v, (dict, list)):
                    self._check_texts_in_value(v, f"{where}.{k}")
                elif k in TEXT_FIELDS and isinstance(v, str):
                    self._extract_placeholders(v, f"{where}.{k}")
        elif isinstance(value, list):
            for i, item in enumerate(value):
                self._check_texts_in_value(item, f"{where}[{i}]")

    # -- Asset / audio existence checks --

    def _check_asset_file(self, rel: str, where: str, *, audio: bool) -> None:
        if not rel or not isinstance(rel, str):
            self.err("missing_asset", where, f"Empty {'audio' if audio else 'asset'} path")
            return
        base = self.audio_dir if audio else self.asset_dir
        cand1 = self._resolve(rel, base)
        cand2 = self._resolve(rel, self.root)
        if not cand1.is_file() and not cand2.is_file():
            kind = "audio" if audio else "asset"
            self.err("missing_asset", where, f"Missing {kind} file {rel!r} (looked in {cand1})")

    def _check_assets_on_obj(self, obj: dict[str, Any], where: str) -> None:
        for key in ("audio", "voice"):
            val = obj.get(key)
            if isinstance(val, str):
                self._check_asset_file(val, f"{where}.{key}", audio=True)
            elif isinstance(val, list):
                for i, item in enumerate(val):
                    if isinstance(item, str):
                        self._check_asset_file(item, f"{where}.{key}[{i}]", audio=True)
        for key in ("voiced_audio_refs",):
            val = obj.get(key)
            if isinstance(val, list):
                for i, item in enumerate(val):
                    if isinstance(item, str):
                        self._check_asset_file(item, f"{where}.{key}[{i}]", audio=True)
        for key in ("asset", "assets"):
            val = obj.get(key)
            if isinstance(val, str):
                self._check_asset_file(val, f"{where}.{key}", audio=False)
            elif isinstance(val, list):
                for i, item in enumerate(val):
                    if isinstance(item, str):
                        self._check_asset_file(item, f"{where}.{key}[{i}]", audio=False)

    # -- Condition & result parsing --

    def _parse_condition(self, raw: str, where: str, *, context: str) -> dict[str, Any] | None:
        line = str(raw).strip()
        if not line:
            return None
        negated = line.startswith("!")
        body = line[1:].strip() if negated else line
        words = body.split()
        if not words:
            return None
        head = words[0]
        rec: dict[str, Any] = {"raw": line, "body": body, "negated": negated, "head": head, "words": words}

        if head == "done":
            if len(words) < 2:
                self.err("malformed_condition", where, f"Condition {line!r} missing stop id")
            elif words[1] not in self.stop_by_id:
                self.err("dangling_stop", where, f"Condition {line!r} references unknown stop {words[1]!r}")
            return rec

        if head in ("step", "lost", "past"):
            if len(words) < 2 or "/" not in words[1]:
                self.err("malformed_condition", where, f"Condition {line!r} must use '<stop>/<step>'")
                return rec
            sid, stid = words[1].split("/", 1)
            if sid not in self.stop_by_id:
                self.err("dangling_stop", where, f"Condition {line!r} references unknown stop {sid!r}")
            elif stid not in self.steps_by_stop[sid]:
                self.err("dangling_step", where, f"Condition {line!r} references unknown step {stid!r} in stop {sid!r}")
            return rec

        if head == "doing":
            if len(words) < 2:
                self.err("malformed_condition", where, f"Condition {line!r} missing stop id")
            elif words[1] not in self.stop_by_id:
                self.err("dangling_stop", where, f"Condition {line!r} references unknown stop {words[1]!r}")
            return rec

        if head == "lesson":
            if len(words) < 2:
                self.err("malformed_condition", where, f"Condition {line!r} missing lesson id")
            elif words[1] not in self.lesson_by_id:
                self.err("dangling_lesson", where, f"Condition {line!r} references unknown lesson {words[1]!r}")
            return rec

        if head == "fact":
            if len(words) < 2:
                self.err("malformed_condition", where, f"Condition {line!r} missing fact name")
            else:
                self.read_facts[words[1]].append(where)
                rec["fact"] = words[1]
            return rec

        if head == "hour":
            if len(words) < 2:
                self.err("malformed_condition", where, f"Condition {line!r} missing hour range")
                return rec
            spec = words[1]
            try:
                if "-" in spec:
                    a_s, b_s = spec.split("-", 1)
                    rec["hour_intervals"] = self._intervals(float(a_s), float(b_s))
                else:
                    h = float(spec)
                    rec["hour_intervals"] = self._intervals(h, (h + 1.0) % self.hours_per_day)
            except ValueError:
                self.err("malformed_condition", where, f"Invalid hour condition {line!r}")
            return rec

        if head == "near":
            if len(words) >= 2 and self.known_places is not None and words[1] not in self.known_places:
                self.err("dangling_place", where, f"Condition {line!r} references unknown place {words[1]!r}")
            if self.known_conditions is not None and head not in self.known_conditions:
                self.err("unknown_condition", where, f"Unknown condition verb {head!r} in {line!r}")
            return rec

        if head in ("climbing", "climbed") and len(words) >= 2 and self.known_holds and words[1] not in self.known_holds:
            self.err("dangling_hold", where, f"Condition {line!r} references unknown climb hold {words[1]!r}")
        if head in ("in_vehicle", "parked", "vehicle_at") and len(words) >= 2 and self.known_vehicles and words[1] not in self.known_vehicles:
            self.err("dangling_vehicle", where, f"Condition {line!r} references unknown vehicle {words[1]!r}")
        if head in ("on_horse", "horse_at") and len(words) >= 2 and self.known_horses and words[1] not in self.known_horses:
            self.err("dangling_horse", where, f"Condition {line!r} references unknown horse {words[1]!r}")
        if head == "outfit" and len(words) >= 2 and self.known_outfits and words[1] not in self.known_outfits:
            self.err("dangling_outfit", where, f"Condition {line!r} references unknown outfit {words[1]!r}")

        # Single-word bare fact or custom condition verb
        if len(words) == 1:
            if self.known_conditions is not None and head in self.known_conditions:
                return rec
            if context in ("when", "requires", "if", "unless") or self.known_conditions is not None:
                self.read_facts[head].append(where)
                rec["fact"] = head
            return rec

        if self.known_conditions is not None and head not in self.known_conditions:
            self.err("unknown_condition", where, f"Unknown condition verb {head!r} in {line!r}")
        return rec

    def _parse_result(
        self,
        raw: str,
        where: str,
        *,
        stop_id: str = "",
        step_id: str = "",
        inside_delay: float | None = None,
    ) -> None:
        line = str(raw).strip()
        if not line:
            return
        if line.startswith("once "):
            colon = line.find(":")
            if colon > 5:
                key = "once." + line[5:colon].strip()
                self.written_facts.add(key)
                self._parse_result(line[colon + 1 :].strip(), where, stop_id=stop_id, step_id=step_id, inside_delay=inside_delay)
                return
            self.err("malformed_result", where, f"Malformed 'once' result: {line!r}")
            return

        if line.startswith("if "):
            colon = line.find(":")
            if colon > 3:
                cond = line[3:colon].strip()
                self._parse_condition(cond, where, context="if")
                self._parse_result(line[colon + 1 :].strip(), where, stop_id=stop_id, step_id=step_id, inside_delay=inside_delay)
                return
            self.err("malformed_result", where, f"Malformed 'if' result: {line!r}")
            return

        words = line.split()
        if not words:
            return
        head = words[0]

        if head == "fact":
            if len(words) < 2:
                self.err("malformed_result", where, f"Result {line!r} missing fact name")
            else:
                self.written_facts.add(words[1])
            return

        if head == "unfact":
            if len(words) < 2:
                self.err("malformed_result", where, f"Result {line!r} missing fact name")
            return

        if head == "complete":
            if len(words) < 2:
                self.err("malformed_result", where, f"Result {line!r} missing stop id")
            elif words[1] not in self.stop_by_id:
                self.err("dangling_stop", where, f"Result {line!r} references unknown stop {words[1]!r}")
            return

        if head == "learn":
            if len(words) < 2:
                self.err("malformed_result", where, f"Result {line!r} missing lesson id")
            elif words[1] not in self.lesson_by_id:
                self.err("dangling_lesson", where, f"Result {line!r} references unknown lesson {words[1]!r}")
            return

        if head == "note":
            return

        if head == "in":
            if len(words) < 3:
                self.err("malformed_result", where, f"Result {line!r} missing delay or consequence")
                return
            try:
                delay = float(words[1])
            except ValueError:
                self.err("invalid_delay", where, f"Non-numeric delay {words[1]!r} in {line!r}")
                return
            if not math.isfinite(delay) or delay < 0.0:
                self.err("invalid_delay", where, f"Negative or non-finite delay {delay} in {line!r}")
                return
            idx_num = line.find(words[1], 2)
            rest = line[idx_num + len(words[1]) :].strip()
            drop_cond = ""
            if rest.startswith("unless "):
                colon = rest.find(":")
                if colon > 7:
                    drop_cond = rest[7:colon].strip()
                    rest = rest[colon + 1 :].strip()
                else:
                    self.err("malformed_result", where, f"Malformed 'unless' clause in {line!r}")
                    return
            if not rest:
                self.err("malformed_result", where, f"Empty delayed consequence in {line!r}")
                return
            if drop_cond:
                self._parse_condition(drop_cond, where, context="unless")
            if inside_delay is not None and delay == 0.0:
                self.err("reschedule_zero", where, f"Delayed consequence reschedules itself with 'in 0': {line!r}")
            self.delayed_entries.append({
                "where": where,
                "stop_id": stop_id,
                "step_id": step_id,
                "delay": delay,
                "drop_cond": drop_cond,
                "body": rest,
                "raw": line,
            })
            self._parse_result(rest, where, stop_id=stop_id, step_id=step_id, inside_delay=delay)
            return

        if head == "drop":
            target = line[4:].strip()
            if not target:
                self.err("malformed_result", where, f"Result {line!r} missing drop target")
            else:
                self.drop_targets.append((target, where))
            return

        if head == "scene":
            if len(words) >= 2:
                self._check_scene_ref(words[1], where, stop_id=stop_id, step_id=step_id)
            return

        if head == "begin":
            if len(words) >= 2 and words[1] not in self.stop_by_id:
                self.err("dangling_stop", where, f"Result {line!r} references unknown stop {words[1]!r}")
            if self.known_results is not None and head not in self.known_results:
                self.err("unknown_result", where, f"Unknown result verb {head!r} in {line!r}")
            return

        if head in self.placement_set_verbs and len(words) >= 3:
            who, place = words[1], words[2]
            self._check_cast_ref(who, where)
            self._check_place_ref(place, where)
            if stop_id:
                self._record_placement(who, place, "step" if step_id else "stop", where, stop_id=stop_id, step_id=step_id)

        if self.known_results is not None and head not in self.known_results:
            self.err("unknown_result", where, f"Unknown result verb {head!r} in {line!r}")

    def _check_cast_ref(self, who: str, where: str) -> None:
        if self.known_cast is not None and who not in self.known_cast:
            self.err("dangling_cast", where, f"Unknown cast member {who!r}")

    def _check_place_ref(self, place: str, where: str) -> None:
        if self.known_places is not None and place not in self.known_places:
            self.err("dangling_place", where, f"Unknown place {place!r}")

    def _check_scene_ref(self, scene_id: str, where: str, *, stop_id: str = "", step_id: str = "") -> None:
        resolved = self.scene_aliases.get(scene_id, scene_id)
        self.referenced_scenes.add(scene_id)
        self.referenced_scenes.add(resolved)
        if stop_id:
            self.stop_scenes[stop_id].add(scene_id)
            self.stop_scenes[stop_id].add(resolved)
        if stop_id and step_id:
            self.step_scenes[(stop_id, step_id)].add(scene_id)
            self.step_scenes[(stop_id, step_id)].add(resolved)
        if scene_id not in self.known_scenes and resolved not in self.known_scenes:
            self.err("dangling_scene", where, f"Unknown scene {scene_id!r}")

    def _check_line_ref(self, token: str, where: str, *, expected_speaker: str | None = None) -> None:
        if ":" not in token:
            self.err("dangling_line", where, f"Line reference {token!r} must use '<scene>:<index|id>'")
            return
        scene_key, ref = token.split(":", 1)
        resolved = self.scene_aliases.get(scene_key, scene_key)
        self.referenced_scenes.add(scene_key)
        self.referenced_scenes.add(resolved)
        target = self.dialogues.get(scene_key, self.dialogues.get(resolved))
        if target is None:
            self.err("dangling_scene", where, f"Line reference {token!r} points to unknown dialogue scene {scene_key!r}")
            return
        if isinstance(target, dict):
            if ref not in target:
                self.err("dangling_line", where, f"Unknown line variant {token!r}")
                return
            entry = target[ref]
        elif isinstance(target, list):
            entry = None
            if ref.isdigit():
                idx = int(ref)
                if 0 <= idx < len(target):
                    entry = target[idx]
            else:
                for row in target:
                    if isinstance(row, dict) and str(row.get("id", "")) == ref:
                        entry = row
                        break
            if entry is None:
                self.err("dangling_line", where, f"Out-of-range or unknown line {token!r}")
                return
        else:
            self.err("dangling_line", where, f"Dialogue scene {scene_key!r} has unsupported shape")
            return

        if expected_speaker is not None and isinstance(entry, dict):
            who = entry.get("who", entry.get("speaker"))
            if who is not None and str(who) != expected_speaker:
                self.err(
                    "speaker_mismatch",
                    where,
                    f"Line {token!r} is spoken by {who!r}, not cast role {expected_speaker!r}",
                )

    def _record_placement(
        self,
        who: str,
        place: str,
        scope_kind: str,
        where: str,
        *,
        stop_id: str = "",
        step_id: str = "",
        trigger: str = "",
        scene_id: str = "",
        intervals: list[tuple[float, float]] | None = None,
        override_schedule: bool = False,
    ) -> None:
        self.placements.append({
            "who": who,
            "place": place,
            "scope_kind": scope_kind,
            "where": where,
            "stop_id": stop_id,
            "step_id": step_id,
            "trigger": trigger,
            "scene_id": scene_id,
            "intervals": intervals,
            "override_schedule": override_schedule,
        })

    # -- Main checking passes --

    def check(self) -> dict[str, Any]:
        if not self.load():
            return self.report()

        self._check_dialogues()
        self._check_choices()
        self._check_place_doc()
        self._check_people_and_regard()
        self._check_cutscenes()
        self._check_artifacts()
        self._check_stops_and_steps()
        self._check_notices()
        self._check_lessons()
        self._check_episodes()
        self._check_schedules()
        self._check_facts()
        self._check_reachability_and_cycles()
        self._check_delayed()
        self._check_spoilers()
        self._check_bilocation()
        self._check_unused_scenes()

        return self.report()

    def _check_mood_and_act(self, obj: dict[str, Any], where: str) -> None:
        if "mood" in obj and obj["mood"] not in (None, ""):
            m = obj["mood"]
            if not isinstance(m, str) or m not in self.known_moods:
                self.err("unknown_mood", f"{where}.mood", f"Unknown mood {m!r}")
        if "act" in obj and obj["act"] not in (None, ""):
            a = obj["act"]
            if not isinstance(a, str) or a not in self.known_acts:
                self.err("unknown_act", f"{where}.act", f"Unknown act {a!r}")

    def _check_dialogues(self) -> None:
        for sid, content in self.dialogues.items():
            if isinstance(content, list):
                for i, line in enumerate(content):
                    at = f"dialogues.{sid}[{i}]"
                    if not isinstance(line, dict):
                        self.err("invalid_line", at, "Dialogue line must be an object")
                        continue
                    who = line.get("who", line.get("speaker"))
                    if who is not None:
                        self._check_cast_ref(str(who), at)
                    if "place" in line and isinstance(line["place"], str):
                        self._check_place_ref(line["place"], at)
                    self._check_mood_and_act(line, at)
                    self._check_assets_on_obj(line, at)
                    if "text" in line:
                        self._check_localized(line["text"], f"{at}.text")
                        self._check_text_key(line["text"], f"{at}.text")
                    elif self.languages and any(l in line for l in self.languages):
                        self._check_localized({l: line[l] for l in self.languages if l in line}, at)
            elif isinstance(content, dict):
                for variant, val in content.items():
                    at = f"dialogues.{sid}.{variant}"
                    if isinstance(val, dict):
                        who = val.get("who", val.get("speaker"))
                        if who is not None:
                            self._check_cast_ref(str(who), at)
                        self._check_mood_and_act(val, at)
                        self._check_assets_on_obj(val, at)
                        if "text" in val:
                            self._check_localized(val["text"], f"{at}.text")
                            self._check_text_key(val["text"], f"{at}.text")
                        else:
                            self._check_localized(val, at)
                    elif isinstance(val, str):
                        self._extract_placeholders(val, at)

    def _check_choices(self) -> None:
        for cid, entry in self.choices.items():
            at = f"choices.{cid}"
            for field in ("over", "ask", "note"):
                if field in entry and entry[field] not in (None, ""):
                    self._check_localized(entry[field], f"{at}.{field}")
                    self._check_text_key(entry[field], f"{at}.{field}")
            options = entry.get("options")
            way_out = entry.get("way_out")
            least = 1 if way_out else 2
            if not isinstance(options, list) or len(options) < least:
                self.err("invalid_choice", f"{at}.options", f"Choice {cid!r} must have at least {least} option{'s' if least > 1 else ''}")
                continue
            if way_out:
                # Words, or {"text", "note", "then"}.
                whole = way_out if isinstance(way_out, dict) and "text" in way_out else {"text": way_out}
                for field in ("text", "note"):
                    if whole.get(field):
                        self._check_localized(whole[field], f"{at}.way_out.{field}")
                        self._check_text_key(whole[field], f"{at}.way_out.{field}")
                for res in whole.get("then", []):
                    self._parse_result(str(res), f"{at}.way_out.then")
                if "leave" in entry:
                    self.err("invalid_choice", f"{at}.leave", f"Choice {cid!r} has both 'leave' and 'way_out'")
            for res in entry.get("late", []):
                self._parse_result(str(res), f"{at}.late")
            opt_ids: set[str] = set()
            open_ids: set[str] = set()
            for idx, opt in enumerate(options):
                oat = f"{at}.options[{idx}]"
                if not isinstance(opt, dict):
                    self.err("invalid_choice", oat, "Choice option must be an object")
                    continue
                oid = opt.get("id")
                if not isinstance(oid, str) or not oid.strip():
                    self.err("invalid_choice", oat, "Choice option missing non-empty 'id'")
                elif oid == "way_out":
                    self.err("invalid_choice", oat, "The option id 'way_out' stands for the row that leads out")
                elif oid in opt_ids:
                    self.err("duplicate_id", oat, f"Duplicate option id {oid!r} in choice {cid!r}")
                else:
                    opt_ids.add(oid)
                    shut = opt.get("shut")
                    if shut is None or shut is False or shut == "":
                        open_ids.add(oid)
                if "text" not in opt:
                    self.err("invalid_choice", oat, "Choice option missing 'text'")
                else:
                    self._check_localized(opt["text"], f"{oat}.text")
                    self._check_text_key(opt["text"], f"{oat}.text")
                for field in ("note", "shut"):
                    if field in opt and isinstance(opt[field], (str, dict)) and opt[field]:
                        self._check_localized(opt[field], f"{oat}.{field}")
                        self._check_text_key(opt[field], f"{oat}.{field}")
                for res in opt.get("then", []):
                    self._parse_result(str(res), f"{oat}.then")
            # Match Choice.fault so a checked story can always open the prompt.
            if not open_ids and not way_out:
                self.err("invalid_choice", at, "Every answer is shut")
            seconds = entry.get("seconds", 0)
            if type(seconds) not in (int, float) or not math.isfinite(seconds):
                self.err("invalid_choice", f"{at}.seconds", "Time limit must be a finite number")
                seconds = 0
            if seconds > 0 and "otherwise" not in entry:
                self.err("invalid_choice", at, "Timed choice needs an open 'otherwise' answer, or \"\" for none")
            for key in ("otherwise", "leave", "first"):
                if key not in entry:
                    continue
                # Nobody answers, and whoever asked is told that time is over.
                if key == "otherwise" and entry[key] == "":
                    continue
                if not isinstance(entry[key], str) or entry[key] not in opt_ids:
                    self.err("invalid_choice", f"{at}.{key}", f"Choice {cid!r} {key!r} references unknown option {entry[key]!r}")
                elif (key != "otherwise" or seconds > 0) and entry[key] not in open_ids:
                    self.err("invalid_choice", f"{at}.{key}", f"Choice {cid!r} {key!r} references a shut answer")

    @staticmethod
    def _valid_vec3(v: Any) -> bool:
        return (
            isinstance(v, list)
            and len(v) >= 3
            and all(isinstance(x, (int, float)) and not isinstance(x, bool) and math.isfinite(float(x)) for x in v[:3])
        )

    def _check_place_doc(self) -> None:
        if not isinstance(self.place_doc, dict):
            return
        doc_places = set(self.place_doc["places"].keys()) if isinstance(self.place_doc.get("places"), dict) else None
        self._check_place_mechanics(doc_places)
        wait = self.place_doc.get("wait")
        if wait is not None:
            if not isinstance(wait, dict):
                self.err("invalid_place", "place.wait", "place.wait must be an object")
            else:
                wp = wait.get("place")
                if not isinstance(wp, str) or not wp.strip():
                    self.err("invalid_place", "place.wait.place", "place.wait missing 'place'")
                else:
                    self._check_place_ref(wp, "place.wait.place")
                    if doc_places is not None and wp not in doc_places:
                        self.err("dangling_place", "place.wait.place", f"place.wait references unknown place {wp!r} not in place.places")
                if "label" in wait:
                    self._check_localized(wait["label"], "place.wait.label")
                    self._check_text_key(wait["label"], "place.wait.label")
                if "radius" in wait:
                    r = wait["radius"]
                    if not isinstance(r, (int, float)) or isinstance(r, bool) or not math.isfinite(float(r)) or float(r) <= 0:
                        self.err("invalid_place", "place.wait.radius", f"Invalid wait radius {r!r}")
        mp = self.place_doc.get("map")
        if mp is not None:
            if not isinstance(mp, dict):
                self.err("invalid_place", "place.map", "place.map must be an object")
            else:
                if "credit" in mp and mp["credit"]:
                    self._check_localized(mp["credit"], "place.map.credit")
                    self._check_text_key(mp["credit"], "place.map.credit")
                pins = mp.get("pins", [])
                if not isinstance(pins, list):
                    self.err("invalid_place", "place.map.pins", "place.map.pins must be a list")
                else:
                    for i, pin in enumerate(pins):
                        pat = f"place.map.pins[{i}]"
                        if not isinstance(pin, dict) or not pin.get("id"):
                            self.err("invalid_place", pat, "Map pin must be an object with 'id'")
                            continue
                        if isinstance(pin.get("place"), str):
                            self._check_place_ref(pin["place"], f"{pat}.place")
                            if doc_places is not None and pin["place"] not in doc_places:
                                self.err("dangling_place", f"{pat}.place", f"Map pin references unknown place {pin['place']!r}")
                        for field in ("says", "note"):
                            if field in pin and pin[field]:
                                self._check_localized(pin[field], f"{pat}.{field}")
                                self._check_text_key(pin[field], f"{pat}.{field}")
                        when_raw = pin.get("when", [])
                        when_list = when_raw if isinstance(when_raw, list) else ([when_raw] if when_raw else [])
                        for cond in when_list:
                            self._parse_condition(str(cond), f"{pat}.when", context="when")

    def _check_place_mechanics(self, doc_places: set[str] | None) -> None:
        assert isinstance(self.place_doc, dict)
        # climbs
        climbs = self.place_doc.get("climbs")
        if climbs is not None:
            if not isinstance(climbs, list):
                self.err("invalid_place", "place.climbs", "place.climbs must be a list")
            else:
                for i, row in enumerate(climbs):
                    cat = f"place.climbs[{i}]"
                    if not isinstance(row, dict):
                        self.err("invalid_climb", cat, "Climb row must be an object")
                        continue
                    hid = row.get("id")
                    if not isinstance(hid, str) or not hid.strip():
                        self.err("invalid_climb", cat, "Climb row missing non-empty 'id'")
                    elif hid in self.known_holds:
                        self.err("duplicate_id", cat, f"Duplicate climb id {hid!r}")
                    else:
                        self.known_holds.add(hid)
                    kind = str(row.get("kind", "ladder"))
                    if kind not in ("ladder", "pipe", "ledge", "rope"):
                        self.err("invalid_climb", f"{cat}.kind", f"Unknown climb kind {kind!r}")
                    if not self._valid_vec3(row.get("at")):
                        self.err("invalid_climb", f"{cat}.at", "Climb row requires finite 3-element 'at'")
                    h = row.get("height", 3.0)
                    if not isinstance(h, (int, float)) or isinstance(h, bool) or not math.isfinite(float(h)) or float(h) <= 0.0:
                        self.err("invalid_climb", f"{cat}.height", f"Invalid climb height {h!r}")
                    for pf in ("foot_place", "top_place"):
                        if isinstance(row.get(pf), str) and row[pf]:
                            self._check_place_ref(row[pf], f"{cat}.{pf}")
                            if doc_places is not None and row[pf] not in doc_places:
                                self.err("dangling_place", f"{cat}.{pf}", f"Climb references unknown place {row[pf]!r}")
                    for tf in ("spot_up", "spot_down"):
                        if tf in row and row[tf]:
                            self._check_localized(row[tf], f"{cat}.{tf}")
                            self._check_text_key(row[tf], f"{cat}.{tf}")

        # vehicles
        vehicles = self.place_doc.get("vehicles")
        if vehicles is not None:
            if not isinstance(vehicles, list):
                self.err("invalid_place", "place.vehicles", "place.vehicles must be a list")
            else:
                for i, row in enumerate(vehicles):
                    vat = f"place.vehicles[{i}]"
                    if not isinstance(row, dict):
                        self.err("invalid_vehicle", vat, "Vehicle row must be an object")
                        continue
                    vid = row.get("id")
                    if not isinstance(vid, str) or not vid.strip():
                        self.err("invalid_vehicle", vat, "Vehicle row missing non-empty 'id'")
                    elif vid in self.known_vehicles:
                        self.err("duplicate_id", vat, f"Duplicate vehicle id {vid!r}")
                    else:
                        self.known_vehicles.add(vid)
                    vkind = str(row.get("kind", "car"))
                    if vkind not in ("car", "scooter"):
                        self.err("invalid_vehicle", f"{vat}.kind", f"Unknown vehicle kind {vkind!r}")
                    if isinstance(row.get("place"), str) and row["place"]:
                        self._check_place_ref(row["place"], f"{vat}.place")
                    elif not self._valid_vec3(row.get("at")):
                        self.err("invalid_vehicle", f"{vat}.at", "Vehicle row requires 'place' or finite 3-element 'at'")

        # horses
        horses = self.place_doc.get("horses")
        if horses is not None:
            if not isinstance(horses, list):
                self.err("invalid_place", "place.horses", "place.horses must be a list")
            else:
                for i, row in enumerate(horses):
                    hat = f"place.horses[{i}]"
                    if not isinstance(row, dict):
                        self.err("invalid_horse", hat, "Horse row must be an object")
                        continue
                    hid = row.get("id")
                    if not isinstance(hid, str) or not hid.strip():
                        self.err("invalid_horse", hat, "Horse row missing non-empty 'id'")
                    elif hid in self.known_horses:
                        self.err("duplicate_id", hat, f"Duplicate horse id {hid!r}")
                    else:
                        self.known_horses.add(hid)
                    hkind = str(row.get("kind", "courier"))
                    if hkind not in ("pony", "courier", "war", "mule", "ox"):
                        self.err("invalid_horse", f"{hat}.kind", f"Unknown horse kind {hkind!r}")
                    if isinstance(row.get("place"), str) and row["place"]:
                        self._check_place_ref(row["place"], f"{hat}.place")
                    elif not self._valid_vec3(row.get("at")):
                        self.err("invalid_horse", f"{hat}.at", "Horse row requires 'place' or finite 3-element 'at'")

        def rows(spec, field, path):
            items = spec.get(field, [])
            if not isinstance(items, list):
                self.err("invalid_place", f"{path}.{field}", f"{field} must be a list")
                return []
            return items

        # fights
        fights = self.place_doc.get("fights")
        if fights is not None:
            if not isinstance(fights, dict):
                self.err("invalid_place", "place.fights", "place.fights must be an object")
            else:
                for fid, fspec in fights.items():
                    self.known_fights.add(str(fid))
                    fat = f"place.fights.{fid}"
                    if not isinstance(fspec, dict):
                        self.err("invalid_fight", fat, "Fight spec must be an object")
                        continue
                    if isinstance(fspec.get("place"), str) and fspec["place"]:
                        self._check_place_ref(fspec["place"], f"{fat}.place")
                    for ridx, rival in enumerate(rows(fspec, "rivals", fat)):
                        if isinstance(rival, dict) and isinstance(rival.get("who"), str):
                            self._check_cast_ref(rival["who"], f"{fat}.rivals[{ridx}].who")

        # stealth (guards, hides, outfits)
        stealth_doc = self.place_doc.get("stealth")
        if isinstance(stealth_doc, dict):
            for i, g in enumerate(rows(stealth_doc, "guards", "place.stealth")):
                if isinstance(g, dict):
                    gid = str(g.get("id", f"guard_{i}"))
                    self.known_guards.add(gid)
                    if isinstance(g.get("who"), str):
                        self._check_cast_ref(g["who"], f"place.stealth.guards[{i}].who")
                    if isinstance(g.get("place"), str):
                        self._check_place_ref(g["place"], f"place.stealth.guards[{i}].place")
            for i, h in enumerate(rows(stealth_doc, "hides", "place.stealth")):
                if isinstance(h, dict):
                    hid = str(h.get("id", f"hide_{i}"))
                    self.known_hides.add(hid)
                    if isinstance(h.get("place"), str):
                        self._check_place_ref(h["place"], f"place.stealth.hides[{i}].place")
            for i, o in enumerate(rows(stealth_doc, "outfits", "place.stealth")):
                if isinstance(o, dict):
                    oid = str(o.get("id", o.get("outfit", f"outfit_{i}")))
                    self.known_outfits.add(oid)
                    if isinstance(o.get("place"), str):
                        self._check_place_ref(o["place"], f"place.stealth.outfits[{i}].place")

    def _check_people_and_regard(self) -> None:
        if isinstance(self.people_doc, dict):
            cast_map = self.people_doc.get("cast", {})
            if isinstance(cast_map, dict):
                for cid, info in cast_map.items():
                    pat = f"people.cast.{cid}"
                    self._check_cast_ref(str(cid), pat)
                    if not isinstance(info, dict):
                        continue
                    for field in ("name", "note"):
                        if field in info and info[field]:
                            self._check_localized(info[field], f"{pat}.{field}")
                            self._check_text_key(info[field], f"{pat}.{field}")
                    when_raw = info.get("when", [])
                    when_list = when_raw if isinstance(when_raw, list) else ([when_raw] if when_raw else [])
                    for cond in when_list:
                        self._parse_condition(str(cond), f"{pat}.when", context="when")
                    for kidx, know in enumerate(info.get("knows", [])):
                        kat = f"{pat}.knows[{kidx}]"
                        if isinstance(know, str):
                            self._check_localized(know, kat)
                            self._check_text_key(know, kat)
                        elif isinstance(know, dict):
                            if "text" in know:
                                self._check_localized(know["text"], f"{kat}.text")
                                self._check_text_key(know["text"], f"{kat}.text")
                            kw = know.get("when", [])
                            for cond in (kw if isinstance(kw, list) else ([kw] if kw else [])):
                                self._parse_condition(str(cond), f"{kat}.when", context="when")
        if isinstance(self.regard_doc, dict):
            for cid in self.regard_doc.keys():
                self._check_cast_ref(str(cid), f"regard.{cid}")

    def _check_notices(self) -> None:
        for entry in self.notices:
            where = str(entry.get("_where", "notices"))
            has_fact = "fact" in entry and isinstance(entry["fact"], str) and bool(entry["fact"].strip())
            has_when = "when" in entry and bool(entry["when"])
            if not has_fact and not has_when:
                self.err("invalid_notice", where, "Notice must specify 'fact' or 'when'")
            if has_fact:
                self.read_facts[entry["fact"].strip()].append(f"{where}.fact")
            if has_when:
                wlist = entry["when"] if isinstance(entry["when"], list) else [entry["when"]]
                for cond in wlist:
                    self._parse_condition(str(cond), f"{where}.when", context="when")
            if "text" not in entry:
                self.err("invalid_notice", where, "Notice missing 'text'")
            else:
                self._check_localized(entry["text"], f"{where}.text")
                self._check_text_key(entry["text"], f"{where}.text")

    def _check_card_rows(self, rows: Any, where: str) -> None:
        if not isinstance(rows, list):
            self.err("invalid_card_row", where, "Card 'rows' must be a list")
            return
        for ridx, row in enumerate(rows):
            rat = f"{where}[{ridx}]"
            if not isinstance(row, list) or len(row) < 2:
                self.err("invalid_card_row", rat, "Card row must be a [label, value] pair")
                continue
            self._check_localized(row[0], f"{rat}[0]")
            self._check_text_key(row[0], f"{rat}[0]")
            val = row[1]
            if isinstance(val, str):
                self._check_localized(val, f"{rat}[1]")
                self._check_text_key(val, f"{rat}[1]")
            elif isinstance(val, dict):
                if "standing" in val:
                    who = val["standing"]
                    if not isinstance(who, str) or not who.strip():
                        self.err("invalid_card_row", f"{rat}[1].standing", "Card standing row needs non-empty cast id")
                    else:
                        self._check_cast_ref(who, f"{rat}[1].standing")
                        if self.regard_doc is not None and who not in self.regard_doc:
                            self.err("dangling_regard", f"{rat}[1].standing", f"Card standing references {who!r} not in regard rules")
                elif "first" in val:
                    branches = val["first"]
                    if not isinstance(branches, list) or not branches:
                        self.err("invalid_card_row", f"{rat}[1].first", "Card 'first' must be a non-empty list of [conditions, text]")
                    else:
                        for bidx, branch in enumerate(branches):
                            bat = f"{rat}[1].first[{bidx}]"
                            if not isinstance(branch, list) or len(branch) < 2:
                                self.err("invalid_card_row", bat, "Card 'first' entry must be [conditions, text]")
                                continue
                            conds = branch[0] if isinstance(branch[0], list) else [branch[0]]
                            for cond in conds:
                                self._parse_condition(str(cond), f"{bat}[0]", context="when")
                            self._check_localized(branch[1], f"{bat}[1]")
                            self._check_text_key(branch[1], f"{bat}[1]")
                    if "else" in val and val["else"]:
                        self._check_localized(val["else"], f"{rat}[1].else")
                        self._check_text_key(val["else"], f"{rat}[1].else")
                elif self._is_lang_dict(val):
                    self._check_localized(val, f"{rat}[1]")
                else:
                    self.err("invalid_card_row", f"{rat}[1]", f"Unknown card row expression {val!r}; expected 'standing', 'first', or localized text")

    def _check_cutscenes(self) -> None:
        for cid, scene in self.cutscenes.items():
            at = f"cutscenes.{cid}"
            self._check_assets_on_obj(scene, at)
            self._check_texts_in_value(scene, at)
            scene_place = scene.get("place")
            if isinstance(scene_place, str):
                self._check_place_ref(scene_place, at)
            scene_iv = self._scene_intervals(scene, at)
            override_sched = bool(scene.get("override_schedule", False))

            cast_roles: dict[str, str] = {}
            cast_map = scene.get("cast", {})
            if isinstance(cast_map, dict):
                for tag, desc in cast_map.items():
                    role = str(desc.get("role", tag)) if isinstance(desc, dict) else str(desc)
                    self._check_cast_ref(role, f"{at}.cast.{tag}")
                    cast_roles[str(tag)] = role
                    tag_place = desc.get("place") if isinstance(desc, dict) else None
                    if isinstance(tag_place, str):
                        self._check_place_ref(tag_place, f"{at}.cast.{tag}")
                        self._record_placement(
                            role, tag_place, "cutscene", f"{at}.cast.{tag}",
                            scene_id=cid, intervals=scene_iv, override_schedule=override_sched,
                        )
                    elif isinstance(scene_place, str) and not scene.get("shots"):
                        self._record_placement(
                            role, scene_place, "cutscene", f"{at}.cast.{tag}",
                            scene_id=cid, intervals=scene_iv, override_schedule=override_sched,
                        )

            shots = scene.get("shots", [])
            if isinstance(shots, list):
                for idx, shot in enumerate(shots):
                    if not isinstance(shot, dict):
                        continue
                    sat = f"{at}.shots[{idx}]"
                    self._check_assets_on_obj(shot, sat)
                    shot_place = shot.get("place", scene_place)
                    if isinstance(shot.get("place"), str):
                        self._check_place_ref(shot["place"], sat)
                    shot_cast_tags: set[str] = set()
                    for field in ("put", "go"):
                        val = shot.get(field)
                        if isinstance(val, dict):
                            for tag in val:
                                if cast_roles and str(tag) not in cast_roles:
                                    self.err("dangling_cast", f"{sat}.{field}", f"Unknown cast tag {tag!r} in cutscene {cid!r}")
                                shot_cast_tags.add(str(tag))
                    for line_ref in shot.get("says", []):
                        if isinstance(line_ref, list) and len(line_ref) >= 2:
                            tag = str(line_ref[0])
                            token = str(line_ref[1])
                            if cast_roles and tag not in cast_roles:
                                self.err("dangling_cast", f"{sat}.says", f"Unknown cast tag {tag!r} in cutscene {cid!r}")
                            shot_cast_tags.add(tag)
                            role = cast_roles.get(tag, tag)
                            if ":" in token:
                                self._check_line_ref(token, f"{sat}.says", expected_speaker=role)
                            elif isinstance(line_ref[1], dict):
                                self._check_localized(line_ref[1], f"{sat}.says")
                    if isinstance(shot_place, str):
                        for tag in shot_cast_tags:
                            role = cast_roles.get(tag, tag)
                            self._record_placement(
                                role, shot_place, "cutscene", sat,
                                scene_id=cid, intervals=scene_iv, override_schedule=override_sched,
                            )

    def _scene_intervals(self, obj: dict[str, Any], where: str) -> list[tuple[float, float]] | None:
        if "open" in obj:
            return self._parse_open(obj["open"], where)
        if "hour" in obj and isinstance(obj["hour"], (int, float)) and not isinstance(obj["hour"], bool):
            return self._point_interval(float(obj["hour"]))
        return None

    def _check_artifacts(self) -> None:
        for aid, item in self.artifacts.items():
            at = f"artifacts.{aid}"
            self._check_assets_on_obj(item, at)
            self._check_texts_in_value(item, at)
            for res in item.get("gives", []):
                self._parse_result(str(res), f"{at}.gives")

    def _check_stops_and_steps(self) -> None:
        def gated_hours(hours, conditions, where, context):
            for cond in conditions:
                parsed = self._parse_condition(str(cond), where, context=context)
                if not parsed or "hour_intervals" not in parsed:
                    continue
                allowed = parsed["hour_intervals"]
                if parsed["negated"]:
                    for a, b in allowed:
                        hours = self._intersect(hours, [(0.0, a), (b, self.hours_per_day)])
                else:
                    hours = self._intersect(hours, allowed)
            return hours

        for stop in self.stops:
            sid = str(stop["id"])
            sat = f"stop/{sid}"
            self._check_assets_on_obj(stop, sat)
            for f in ("name", "title", "why", "stinger"):
                if f in stop:
                    self._check_localized(stop[f], f"{sat}.{f}")

            stop_open = self._parse_open(stop.get("open"), f"{sat}.open")
            stop_override = bool(stop.get("override_schedule", False))

            stop_hours = gated_hours([(0.0, self.hours_per_day)], stop.get("when", []), f"{sat}.when", "when")
            if not stop_hours or (stop_open and not self._overlaps(stop_hours, stop_open)):
                self.err("open_hours_disjoint", f"{sat}.when", f"Stop {sid!r} hour conditions cannot meet its open window")

            for res in stop.get("then", []):
                self._parse_result(str(res), f"{sat}.then", stop_id=sid)

            rewards = stop.get("rewards", {})
            if isinstance(rewards, dict):
                for res in rewards.get("unlock", []):
                    self._parse_result(str(res), f"{sat}.rewards.unlock", stop_id=sid)

            for field in ("cutscene_on_start", "cutscene_on_end", "epilogue"):
                sc = stop.get(field)
                if isinstance(sc, str) and sc:
                    self._check_scene_ref(sc, f"{sat}.{field}", stop_id=sid)
                    self._record_scene_placements_in_stop(sc, sid, "", field, stop_open, stop_override)

            # Stop-level presence
            self._ingest_presence(stop.get("presence"), sat, sid, "", stop_open, stop_override)

            # Stop-level beats
            for bidx, beat in enumerate(stop.get("beats", [])):
                if not isinstance(beat, dict):
                    continue
                bat = f"{sat}.beats[{bidx}]"
                self._check_assets_on_obj(beat, bat)
                self._check_texts_in_value(beat.get("data", {}), f"{bat}.data")
                after_step = str(beat.get("after", beat.get("after_lost", "")))
                if after_step and after_step not in self.steps_by_stop[sid]:
                    self.err("dangling_step", bat, f"Beat references unknown step {after_step!r} in stop {sid!r}")
                for cond in beat.get("when", []):
                    self._parse_condition(str(cond), f"{bat}.when", context="when")
                for res in beat.get("then", []):
                    self._parse_result(str(res), f"{bat}.then", stop_id=sid, step_id=after_step)
                kind = str(beat.get("kind", "scene"))
                bid = str(beat.get("id", ""))
                trigger = str(beat.get("at", "")) or (f"after:{after_step}" if "after" in beat else f"after_lost:{after_step}" if "after_lost" in beat else "")
                if kind == "card" and isinstance(beat.get("data"), dict) and "rows" in beat["data"]:
                    self._check_card_rows(beat["data"]["rows"], f"{bat}.data.rows")
                if kind == "scene" and bid:
                    self._check_scene_ref(bid, bat, stop_id=sid, step_id=after_step)
                    self._record_scene_placements_in_stop(bid, sid, after_step, trigger, stop_open, stop_override)
                for lref in beat.get("lines", []):
                    if isinstance(lref, str):
                        self._check_line_ref(lref, f"{bat}.lines")

            # Steps
            for step in stop.get("steps", []):
                if not isinstance(step, dict) or not step.get("id"):
                    continue
                stid = str(step["id"])
                tat = f"{sid}/{stid}"
                self._check_assets_on_obj(step, tat)
                for f in ("text", "help"):
                    if f in step:
                        self._check_localized(step[f], f"{tat}.{f}")

                step_open = self._parse_open(step.get("open"), f"{tat}.open")
                combined_open = stop_open
                if step_open is not None:
                    if stop_open is not None:
                        inter = self._intersect(stop_open, step_open)
                        if not inter:
                            self.err(
                                "open_hours_disjoint",
                                f"{tat}.open",
                                f"Step {tat!r} open hours {step.get('open')!r} can never meet stop {sid!r} open hours {stop.get('open')!r}",
                            )
                        combined_open = inter
                    else:
                        combined_open = step_open

                step_override = bool(step.get("override_schedule", stop_override))

                # Line.look checks both gates together, including while closed.
                # Only success needs the opening window. A deadline can lose a closed step.
                gates = gated_hours(stop_hours, step.get("requires", []), f"{tat}.requires", "requires")
                gates = gated_hours(gates, step.get("when", []), f"{tat}.when", "when")
                success = self._intersect(gates, combined_open) if combined_open is not None else gates
                if not gates or (not success and not step.get("lost")):
                    self.err("open_hours_disjoint", tat, f"Step {tat!r} has no time satisfying its gates and opening hours")
                for field, hours in (("done", success), ("lost", gates)):
                    if not gated_hours(hours, step.get(field, []), f"{tat}.{field}", field) and hours:
                        self.err("open_hours_disjoint", f"{tat}.{field}", f"No time satisfies {field!r} for step {tat!r}")
                for widx, way in enumerate(step.get("any", [])):
                    if isinstance(way, list):
                        where = f"{tat}.any[{widx}]"
                        if not gated_hours(success, way, where, "done") and success:
                            self.err("open_hours_disjoint", where, f"No time satisfies this way of completing {tat!r}")

                for field in ("on", "then", "else", "win", "lose"):
                    for res in step.get(field, []):
                        self._parse_result(str(res), f"{tat}.{field}", stop_id=sid, step_id=stid)

                # Mechanic step kind and row references
                skind = str(step.get("kind", ""))
                req_mech = STEP_TO_MECHANIC.get(skind)
                if req_mech and self.mechanics and req_mech not in self.mechanics:
                    self.err("missing_mechanic", tat, f"Step {tat!r} has kind {skind!r} which requires mechanic {req_mech!r}")
                hold_ref = step.get("hold", step.get("climb"))
                if isinstance(hold_ref, str) and hold_ref:
                    if hold_ref not in self.known_holds:
                        self.err("dangling_hold", f"{tat}.hold", f"Step {tat!r} references unknown climb hold {hold_ref!r}")
                veh_ref = step.get("vehicle")
                if isinstance(veh_ref, str) and veh_ref:
                    if veh_ref not in self.known_vehicles:
                        self.err("dangling_vehicle", f"{tat}.vehicle", f"Step {tat!r} references unknown vehicle {veh_ref!r}")
                horse_ref = step.get("horse")
                if isinstance(horse_ref, str) and horse_ref:
                    if horse_ref not in self.known_horses:
                        self.err("dangling_horse", f"{tat}.horse", f"Step {tat!r} references unknown horse {horse_ref!r}")
                fight_ref = step.get("fight")
                if isinstance(fight_ref, str) and fight_ref and fight_ref not in self.known_fights:
                    self.err("dangling_fight", f"{tat}.fight", f"Step {tat!r} references unknown fight {fight_ref!r}")
                for ridx, rival in enumerate(step.get("rivals", []) if isinstance(step.get("rivals"), list) else []):
                    if isinstance(rival, dict) and isinstance(rival.get("who"), str):
                        self._check_cast_ref(rival["who"], f"{tat}.rivals[{ridx}].who")
                for park_field in ("park_at", "drive_to", "stop_at"):
                    if isinstance(step.get(park_field), str) and step[park_field]:
                        self._check_place_ref(step[park_field], f"{tat}.{park_field}")

                # Optional waypoints (`way` / `via`)
                raw_way = step.get("way", step.get("via"))
                way_list = raw_way if isinstance(raw_way, list) else ([raw_way] if isinstance(raw_way, dict) else [])
                for widx, wp in enumerate(way_list):
                    if not isinstance(wp, dict):
                        continue
                    wat = f"{tat}.way[{widx}]"
                    if isinstance(wp.get("who"), str):
                        self._check_cast_ref(wp["who"], f"{wat}.who")
                    if isinstance(wp.get("place"), str):
                        self._check_place_ref(wp["place"], f"{wat}.place")
                    if "label" in wp and wp["label"]:
                        self._check_localized(wp["label"], f"{wat}.label")
                        self._check_text_key(wp["label"], f"{wat}.label")
                    for cfield in ("when", "until"):
                        craw = wp.get(cfield, [])
                        for cond in (craw if isinstance(craw, list) else ([craw] if craw else [])):
                            self._parse_condition(str(cond), f"{wat}.{cfield}", context="when")

                for lref in step.get("lines", []):
                    if isinstance(lref, str):
                        self._check_line_ref(lref, f"{tat}.lines")

                if self.has_choices_file and "choice" in step and step["choice"]:
                    cid = str(step["choice"])
                    if cid not in self.choices:
                        self.err("dangling_choice", f"{tat}.choice", f"Step {tat!r} references unknown choice {cid!r}")

                # Mark & presence placements
                mark = step.get("mark")
                if isinstance(mark, dict):
                    who = mark.get("who")
                    place = mark.get("place")
                    if isinstance(who, str):
                        self._check_cast_ref(who, f"{tat}.mark.who")
                    if isinstance(place, str):
                        self._check_place_ref(place, f"{tat}.mark.place")
                    if isinstance(who, str) and isinstance(place, str):
                        self._record_placement(
                            who, place, "step", f"{tat}.mark",
                            stop_id=sid, step_id=stid, intervals=combined_open, override_schedule=step_override,
                        )

                self._ingest_presence(step.get("presence"), tat, sid, stid, combined_open, step_override)

                # Step-level cast dict {who: place}
                step_cast = step.get("cast")
                if isinstance(step_cast, dict):
                    for who, desc in step_cast.items():
                        self._check_cast_ref(str(who), f"{tat}.cast.{who}")
                        place = desc.get("place") if isinstance(desc, dict) else desc
                        if isinstance(place, str):
                            self._check_place_ref(place, f"{tat}.cast.{who}")
                            self._record_placement(
                                str(who), place, "step", f"{tat}.cast.{who}",
                                stop_id=sid, step_id=stid, intervals=combined_open, override_schedule=step_override,
                            )

    def _ingest_presence(
        self,
        raw: Any,
        where: str,
        stop_id: str,
        step_id: str,
        default_open: list[tuple[float, float]] | None,
        default_override: bool,
    ) -> None:
        if not isinstance(raw, list):
            return
        for i, row in enumerate(raw):
            if not isinstance(row, dict):
                continue
            pat = f"{where}.presence[{i}]"
            who = row.get("who")
            place = row.get("place")
            if isinstance(who, str):
                self._check_cast_ref(who, pat)
            if isinstance(place, str):
                self._check_place_ref(place, pat)
            if isinstance(who, str) and isinstance(place, str):
                iv = self._parse_open(row.get("open"), pat) if "open" in row else default_open
                self._record_placement(
                    who, place, "step" if step_id else "stop", pat,
                    stop_id=stop_id, step_id=step_id, intervals=iv,
                    override_schedule=bool(row.get("override_schedule", default_override)),
                )

    def _record_scene_placements_in_stop(
        self,
        scene_id: str,
        stop_id: str,
        step_id: str,
        trigger: str,
        default_open: list[tuple[float, float]] | None,
        default_override: bool,
    ) -> None:
        resolved = self.scene_aliases.get(scene_id, scene_id)
        cs = self.cutscenes.get(scene_id, self.cutscenes.get(resolved))
        if isinstance(cs, dict):
            place = cs.get("place")
            iv = self._scene_intervals(cs, f"cutscenes.{scene_id}") or default_open
            ov = bool(cs.get("override_schedule", default_override))
            if isinstance(place, str) and isinstance(cs.get("cast"), dict):
                for tag, desc in cs["cast"].items():
                    role = str(desc.get("role", tag)) if isinstance(desc, dict) else str(desc)
                    tplace = desc.get("place", place) if isinstance(desc, dict) else place
                    if isinstance(tplace, str):
                        self._record_placement(
                            role, tplace, "beat" if trigger else "step", f"{stop_id}/{trigger or step_id}:{scene_id}",
                            stop_id=stop_id, step_id=step_id, trigger=trigger, scene_id=scene_id,
                            intervals=iv, override_schedule=ov,
                        )

    def _check_lessons(self) -> None:
        for lesson in self.lessons:
            lid = str(lesson["id"])
            lat = f"lesson/{lid}"
            for field in ("text", "fingers"):
                if field in lesson:
                    self._check_localized(lesson[field], f"{lat}.{field}")
            after = lesson.get("after")
            if isinstance(after, str) and after and after not in self.lesson_by_id:
                self.err("dangling_lesson", f"{lat}.after", f"Lesson {lid!r} references unknown 'after' lesson {after!r}")
            for entry in lesson.get("at", []):
                s = str(entry)
                if "/" in s:
                    sid, stid = s.split("/", 1)
                    if sid not in self.stop_by_id:
                        self.err("dangling_stop", f"{lat}.at", f"Lesson {lid!r} references unknown stop {sid!r}")
                    elif stid not in self.steps_by_stop[sid]:
                        self.err("dangling_step", f"{lat}.at", f"Lesson {lid!r} references unknown step {stid!r} in stop {sid!r}")
                elif s not in self.stop_by_id:
                    self.err("dangling_stop", f"{lat}.at", f"Lesson {lid!r} references unknown stop {s!r}")
            for field in ("when", "now"):
                for cond in lesson.get(field, []):
                    self._parse_condition(str(cond), f"{lat}.{field}", context="when")
            for item in lesson.get("done", []):
                if isinstance(item, list):
                    for cond in item:
                        self._parse_condition(str(cond), f"{lat}.done", context="done")
                else:
                    self._parse_condition(str(item), f"{lat}.done", context="done")

    def _check_episodes(self) -> None:
        for ep in self.episodes:
            eid = str(ep.get("id", "episode"))
            eat = f"episode/{eid}"
            self._check_assets_on_obj(ep, eat)
            self._check_texts_in_value(ep, eat)
            for sid in ep.get("stops", ep.get("missions", [])):
                if str(sid) not in self.stop_by_id:
                    self.err("dangling_stop", eat, f"Episode {eid!r} references unknown stop {sid!r}")
            for cid in ep.get("cutscenes", ep.get("scenes", [])):
                self._check_scene_ref(str(cid), eat)
            for end_id in ep.get("endings", []):
                self._check_scene_ref(str(end_id), f"{eat}.endings")
            for ji in ep.get("jump_ins", []):
                if isinstance(ji, dict):
                    mid = str(ji.get("stop", ji.get("mission", "")))
                    if mid and mid not in self.stop_by_id:
                        self.err("dangling_stop", f"{eat}.jump_ins", f"Jump-in references unknown stop {mid!r}")

    def _check_schedules(self) -> None:
        for who, slots in self.schedules.items():
            self._check_cast_ref(who, f"schedules.{who}")
            for slot in slots:
                if slot["place"]:
                    self._check_place_ref(slot["place"], slot["where"])
                for cond in slot.get("when", []):
                    self._parse_condition(cond, f"{slot['where']}.when", context="when")
                for act in slot["raw"].get("do", []) if isinstance(slot["raw"].get("do"), list) else []:
                    if isinstance(act, dict):
                        for cond in self._extract_when_list(act):
                            self._parse_condition(cond, f"{slot['where']}.do", context="when")

    # -- Fact read/write consistency --

    def _check_facts(self) -> None:
        for fact, places in sorted(self.read_facts.items()):
            if fact not in self.written_facts:
                self.err(
                    "fact_never_set",
                    places[0],
                    f"Fact {fact!r} is read (e.g. at {places[0]}) but never set anywhere",
                )
        for fact in sorted(self.written_facts):
            if fact in self.initial_facts or fact in self.external_facts or fact in self.output_facts:
                continue
            if fact.startswith("once."):
                continue
            if fact not in self.read_facts:
                self.warn("fact_never_read", "facts", f"Fact {fact!r} is set but never read anywhere")

    # -- Reachability and circular when/step/fact checks --

    def _collect_cond_refs(self, cond_list: list[Any]) -> tuple[list[tuple[str, str]], bool]:
        """Returns (positive dependency refs, has_contradiction)."""
        refs: list[tuple[str, str]] = []
        pos: set[str] = set()
        neg: set[str] = set()
        for raw in cond_list:
            line = str(raw).strip()
            if not line:
                continue
            is_neg = line.startswith("!")
            body = line[1:].strip() if is_neg else line
            (neg if is_neg else pos).add(body)
            if is_neg:
                continue
            words = body.split()
            if not words:
                continue
            head = words[0]
            if head == "done" and len(words) >= 2:
                refs.append(("stop", words[1]))
            elif head in ("step", "lost", "past") and len(words) >= 2 and "/" in words[1]:
                refs.append((head, words[1]))
            elif head == "fact" and len(words) >= 2:
                refs.append(("fact", words[1]))
            elif len(words) == 1 and (self.known_conditions is None or head not in self.known_conditions):
                refs.append(("fact", head))
        return refs, bool(pos & neg)

    def _collect_result_effects(self, res_list: list[Any]) -> tuple[set[str], set[str]]:
        """Returns (facts_set, stops_completed)."""
        facts_set: set[str] = set()
        stops_completed: set[str] = set()
        for raw in res_list:
            line = str(raw).strip()
            while line.startswith(("once ", "if ")):
                colon = line.find(":")
                if colon < 0:
                    break
                if line.startswith("once "):
                    facts_set.add("once." + line[5:colon].strip())
                line = line[colon + 1 :].strip()
            words = line.split()
            if not words:
                continue
            if words[0] == "in" and len(words) >= 3:
                idx_num = line.find(words[1], 2)
                rest = line[idx_num + len(words[1]) :].strip()
                if rest.startswith("unless "):
                    colon = rest.find(":")
                    if colon > 7:
                        rest = rest[colon + 1 :].strip()
                f2, s2 = self._collect_result_effects([rest])
                facts_set.update(f2)
                stops_completed.update(s2)
            elif words[0] == "fact" and len(words) >= 2:
                facts_set.add(words[1])
            elif words[0] == "complete" and len(words) >= 2:
                stops_completed.add(words[1])
        return facts_set, stops_completed

    def _check_reachability_and_cycles(self) -> None:
        # 1. Explicit structural cycle check on stop/step when & requires graph
        graph: dict[str, set[str]] = defaultdict(set)
        for stop in self.stops:
            sid = str(stop["id"])
            snode = f"stop:{sid}"
            refs, _ = self._collect_cond_refs(stop.get("when", []))
            for kind, target in refs:
                if kind == "stop" and target in self.stop_by_id:
                    graph[snode].add(f"stop:{target}")
                elif kind in ("step", "lost", "past") and "/" in target:
                    ts, tst = target.split("/", 1)
                    if ts in self.stop_by_id and tst in self.steps_by_stop[ts]:
                        graph[snode].add(f"step:{target}")
            for step in stop.get("steps", []):
                if not isinstance(step, dict) or not step.get("id"):
                    continue
                stid = str(step["id"])
                tnode = f"step:{sid}/{stid}"
                graph[tnode].add(snode)
                for field in ("when", "requires"):
                    refs, _ = self._collect_cond_refs(step.get(field, []))
                    for kind, target in refs:
                        if kind == "stop" and target in self.stop_by_id:
                            graph[tnode].add(f"stop:{target}")
                        elif kind in ("step", "lost", "past") and "/" in target:
                            ts, tst = target.split("/", 1)
                            if ts in self.stop_by_id and tst in self.steps_by_stop[ts]:
                                graph[tnode].add(f"step:{target}")

        # Find cycles via 3-color DFS
        color: dict[str, int] = {}
        reported_cycles: set[frozenset[str]] = set()
        stack: list[str] = []

        def dfs(u: str) -> None:
            color[u] = 1
            stack.append(u)
            for v in sorted(graph.get(u, ())):
                c = color.get(v, 0)
                if c == 1:
                    cyc = stack[stack.index(v) :] + [v]
                    key = frozenset(cyc)
                    if key not in reported_cycles:
                        reported_cycles.add(key)
                        self.err("circular_condition", v, f"Circular condition dependency: {' -> '.join(cyc)}")
                elif c == 0:
                    dfs(v)
            stack.pop()
            color[u] = 2

        for node in sorted(graph.keys()):
            if color.get(node, 0) == 0:
                dfs(node)

        # 2. Fixed-point reachability (catches indirect fact cycles, impossible lost, unplayable gates, contradictions)
        reach_facts: set[str] = set(self.initial_facts) | set(self.external_facts)
        for item in self.artifacts.values():
            af, _ = self._collect_result_effects(item.get("gives", []))
            reach_facts.update(af)

        enterable_stops: set[str] = set()
        done_stops: set[str] = set()
        enterable_steps: set[str] = set()
        done_steps: set[str] = set()
        lost_steps: set[str] = set()
        has_lost_def: set[str] = set()

        for stop in self.stops:
            sid = str(stop["id"])
            for step in stop.get("steps", []):
                if isinstance(step, dict) and step.get("id"):
                    if step.get("lost"):
                        has_lost_def.add(f"{sid}/{step['id']}")

        def conds_possible(cond_list: list[Any], *, allow_external_bare: bool = False) -> bool:
            refs, contra = self._collect_cond_refs(cond_list)
            if contra:
                return False
            for kind, target in refs:
                if kind == "stop":
                    if target not in done_stops:
                        return False
                elif kind == "step":
                    if target not in done_steps:
                        return False
                elif kind == "lost":
                    if target not in lost_steps:
                        return False
                elif kind == "past":
                    if target not in done_steps and target not in lost_steps:
                        return False
                elif kind == "fact":
                    if target not in reach_facts and not allow_external_bare:
                        return False
            return True

        changed = True
        while changed:
            changed = False
            for stop in self.stops:
                sid = str(stop["id"])
                playable = bool(stop.get("playable", True))
                if not playable:
                    continue
                if sid not in enterable_stops:
                    if conds_possible(stop.get("when", [])):
                        enterable_stops.add(sid)
                        changed = True
                if sid not in enterable_stops:
                    continue

                # Start beats
                for beat in stop.get("beats", []):
                    if isinstance(beat, dict) and beat.get("at") == "start":
                        if conds_possible(beat.get("when", [])):
                            fset, sc = self._collect_result_effects(beat.get("then", []))
                            if not fset <= reach_facts:
                                reach_facts.update(fset)
                                changed = True
                            for tsid in sc:
                                if tsid in self.stop_by_id and tsid not in done_stops:
                                    done_stops.add(tsid)
                                    changed = True

                stop_open = self._parse_open_silent(stop.get("open"))
                active_playable_steps: list[str] = []
                for step in stop.get("steps", []):
                    if not isinstance(step, dict) or not step.get("id"):
                        continue
                    if not bool(step.get("playable", True)):
                        continue
                    stid = str(step["id"])
                    key = f"{sid}/{stid}"
                    req_ok = conds_possible(step.get("requires", []))
                    if req_ok:
                        active_playable_steps.append(key)
                    if not req_ok or not conds_possible(step.get("when", [])):
                        continue
                    step_open = self._parse_open_silent(step.get("open"))
                    if stop_open is not None and step_open is not None and not self._overlaps(stop_open, step_open):
                        continue
                    if key not in enterable_steps:
                        enterable_steps.add(key)
                        changed = True
                        fset, sc = self._collect_result_effects(step.get("on", []))
                        if not fset <= reach_facts:
                            reach_facts.update(fset)
                            changed = True
                        for tsid in sc:
                            if tsid in self.stop_by_id and tsid not in done_stops:
                                done_stops.add(tsid)
                                changed = True
                        cid = str(step.get("choice", ""))
                        if cid and cid in self.choices:
                            out = self.choices[cid].get("way_out")
                            for opt in self.choices[cid].get("options", []) + [out, {"then": self.choices[cid].get("late", [])}]:
                                if isinstance(opt, dict):
                                    cf, cs = self._collect_result_effects(opt.get("then", []))
                                    if not cf <= reach_facts:
                                        reach_facts.update(cf)
                                        changed = True
                                    for tsid in cs:
                                        if tsid in self.stop_by_id and tsid not in done_stops:
                                            done_stops.add(tsid)
                                            changed = True

                    # Can this step succeed?
                    can_succeed = False
                    done_c = step.get("done", [])
                    if isinstance(done_c, list) and done_c:
                        if conds_possible(done_c, allow_external_bare=self.known_conditions is None):
                            can_succeed = True
                    any_c = step.get("any", [])
                    if isinstance(any_c, list):
                        for way in any_c:
                            if isinstance(way, list) and way and conds_possible(way, allow_external_bare=self.known_conditions is None):
                                can_succeed = True
                    if can_succeed and key not in done_steps:
                        done_steps.add(key)
                        changed = True
                        fset, sc = self._collect_result_effects(step.get("then", []))
                        reach_facts.update(fset)
                        for tsid in sc:
                            if tsid in self.stop_by_id:
                                done_stops.add(tsid)
                        for beat in stop.get("beats", []):
                            if isinstance(beat, dict) and beat.get("after") == stid and conds_possible(beat.get("when", [])):
                                bf, bs = self._collect_result_effects(beat.get("then", []))
                                reach_facts.update(bf)
                                for tsid in bs:
                                    if tsid in self.stop_by_id:
                                        done_stops.add(tsid)

                    # Can this step be lost?
                    lost_c = step.get("lost", [])
                    if isinstance(lost_c, list) and lost_c:
                        if conds_possible(lost_c, allow_external_bare=self.known_conditions is None) and key not in lost_steps:
                            lost_steps.add(key)
                            changed = True
                            fset, sc = self._collect_result_effects(step.get("else", []))
                            reach_facts.update(fset)
                            for tsid in sc:
                                if tsid in self.stop_by_id:
                                    done_stops.add(tsid)
                            for beat in stop.get("beats", []):
                                if isinstance(beat, dict) and beat.get("after_lost") == stid and conds_possible(beat.get("when", [])):
                                    bf, bs = self._collect_result_effects(beat.get("then", []))
                                    reach_facts.update(bf)
                                    for tsid in bs:
                                        if tsid in self.stop_by_id:
                                            done_stops.add(tsid)

                if sid not in done_stops and active_playable_steps and all((k in done_steps or k in lost_steps) for k in active_playable_steps):
                    done_stops.add(sid)
                    changed = True
                    fset, sc = self._collect_result_effects(stop.get("then", []))
                    reach_facts.update(fset)
                    for tsid in sc:
                        if tsid in self.stop_by_id:
                            done_stops.add(tsid)
                    rewards = stop.get("rewards", {})
                    if isinstance(rewards, dict):
                        rf, rs = self._collect_result_effects(rewards.get("unlock", []))
                        reach_facts.update(rf)
                        for tsid in rs:
                            if tsid in self.stop_by_id:
                                done_stops.add(tsid)
                    for beat in stop.get("beats", []):
                        if isinstance(beat, dict) and beat.get("at") == "end" and conds_possible(beat.get("when", [])):
                            bf, bs = self._collect_result_effects(beat.get("then", []))
                            reach_facts.update(bf)
                            for tsid in bs:
                                if tsid in self.stop_by_id:
                                    done_stops.add(tsid)

        # Report unreachable stops/steps (and indirect fact cycles)
        for stop in self.stops:
            sid = str(stop["id"])
            if not bool(stop.get("playable", True)):
                continue
            if sid not in enterable_stops:
                _, contra = self._collect_cond_refs(stop.get("when", []))
                reason = "contradictory 'when' conditions" if contra else f"unmet or circular 'when' conditions: {stop.get('when', [])}"
                self.err("unreachable_stop", f"stop/{sid}", f"Stop {sid!r} is unreachable ({reason})")
                continue
            for step in stop.get("steps", []):
                if not isinstance(step, dict) or not step.get("id") or not bool(step.get("playable", True)):
                    continue
                stid = str(step["id"])
                key = f"{sid}/{stid}"
                # Check impossible `lost` references explicitly
                for field in ("when", "requires"):
                    refs, _ = self._collect_cond_refs(step.get(field, []))
                    for kind, target in refs:
                        if kind == "lost" and target not in has_lost_def and "/" in target:
                            ts, tst = target.split("/", 1)
                            if ts in self.stop_by_id and tst in self.steps_by_stop[ts]:
                                self.err(
                                    "unreachable_step",
                                    f"{key}.{field}",
                                    f"Step {key!r} requires 'lost {target}', but step {target!r} has no 'lost' condition",
                                )
                if key not in enterable_steps:
                    _, c_when = self._collect_cond_refs(step.get("when", []))
                    _, c_req = self._collect_cond_refs(step.get("requires", []))
                    if c_when or c_req:
                        self.err("unreachable_step", key, f"Step {key!r} has contradictory 'when'/'requires' conditions")
                    else:
                        self.err("unreachable_step", key, f"Step {key!r} is unreachable (its 'when'/'requires' or open hours can never be satisfied)")
                elif key not in done_steps and key not in lost_steps:
                    self.err("unreachable_step", key, f"Step {key!r} has no satisfiable completion condition ('done' or 'any')")

    def _parse_open_silent(self, raw: Any) -> list[tuple[float, float]] | None:
        if raw is None:
            return None
        if isinstance(raw, list) and len(raw) >= 2:
            a, b = raw[0], raw[1]
        elif isinstance(raw, dict) and "from" in raw and "to" in raw:
            a, b = raw["from"], raw["to"]
        else:
            return None
        if not (isinstance(a, (int, float)) and not isinstance(a, bool) and isinstance(b, (int, float)) and not isinstance(b, bool)):
            return None
        af, bf = float(a), float(b)
        if not (math.isfinite(af) and math.isfinite(bf)) or af < 0.0 or bf < 0.0 or af > self.hours_per_day or bf > self.hours_per_day:
            return None
        return self._intervals(af, bf)

    # -- Delayed consequences check --

    def _check_delayed(self) -> None:
        dropped_set = {t for t, _ in self.drop_targets}
        matched_drops: set[str] = set()

        # Detect zero-delay cycles through `complete <stop>` or identical target rescheduling
        zero_edges: dict[str, set[str]] = defaultdict(set)
        for entry in self.delayed_entries:
            body = entry["body"]
            delay = entry["delay"]
            if delay == 0.0:
                src = f"stop:{entry['stop_id']}" if entry["stop_id"] else entry["where"]
                words = body.split()
                if words and words[0] == "complete" and len(words) >= 2:
                    zero_edges[src].add(f"stop:{words[1]}")
                elif words and words[0] == "in":
                    # Already flagged if nested; also guard self-loop
                    zero_edges[src].add(src)
                elif words and words[0] == "fact" and len(words) >= 2:
                    # Check if setting this fact directly triggers a stop/step whose on/then schedules the same in 0
                    fact_name = words[1]
                    for other in self.delayed_entries:
                        if other["delay"] == 0.0 and other["body"] == body and other["where"] == entry["where"]:
                            continue
                        if other["stop_id"]:
                            st_obj = self.stop_by_id.get(other["stop_id"], {})
                            conds = list(st_obj.get("when", []))
                            if other["step_id"]:
                                step_obj = self.steps_by_stop.get(other["stop_id"], {}).get(other["step_id"], {})
                                conds.extend(step_obj.get("when", []))
                                conds.extend(step_obj.get("requires", []))
                                conds.extend(step_obj.get("done", []))
                            refs, _ = self._collect_cond_refs(conds)
                            if ("fact", fact_name) in refs:
                                zero_edges[src].add(f"stop:{other['stop_id']}")

        # Check cycles in zero_edges
        seen_zero_cycles: set[frozenset[str]] = set()
        for start in sorted(zero_edges.keys()):
            q: deque[list[str]] = deque([[start]])
            while q:
                path = q.popleft()
                cur = path[-1]
                for nxt in zero_edges.get(cur, ()):
                    if nxt == start:
                        key = frozenset(path)
                        if key not in seen_zero_cycles:
                            seen_zero_cycles.add(key)
                            self.err("reschedule_zero", start, f"Delayed 'in 0' consequence forms a zero-delay reschedule loop: {' -> '.join(path + [nxt])}")
                    elif nxt not in path:
                        q.append(path + [nxt])

        for entry in self.delayed_entries:
            body = entry["body"]
            delay = entry["delay"]
            drop_cond = entry["drop_cond"]
            where = entry["where"]

            # Direct zero-delay self-triggering on stop's own `complete`
            words = body.split()
            if delay == 0.0 and words and words[0] == "complete" and len(words) >= 2 and words[1] == entry["stop_id"]:
                self.err("reschedule_zero", where, f"Delayed 'in 0' consequence reschedules its own stop {words[1]!r}")
            elif delay == 0.0 and not (words and words[0] == "in"):
                self.warn("zero_delay", where, f"Delayed consequence uses 'in 0' (fires immediately without waiting): {entry['raw']!r}")

            has_drop = False
            if drop_cond:
                has_drop = True
            if body in dropped_set:
                has_drop = True
                matched_drops.add(body)
            if not has_drop:
                self.warn(
                    "undropped_delay",
                    where,
                    f"Delayed consequence {entry['raw']!r} has no 'unless' condition and no matching 'drop'",
                )

        for target, where in self.drop_targets:
            if target not in matched_drops:
                self.warn("dangling_drop", where, f"'drop {target}' does not match any delayed 'in' consequence")

    # -- Spoilers check --

    def _collect_text_blobs_for_stop(self, stop: dict[str, Any]) -> list[tuple[str, str, str]]:
        """Returns [(where, lang, text)] for a stop, its steps, notes, and referenced scenes/lines."""
        sid = str(stop["id"])
        blobs: list[tuple[str, str, str]] = []

        def add_val(val: Any, where: str) -> None:
            if isinstance(val, str):
                blobs.append((where, "", val))
            elif isinstance(val, dict):
                if self.languages and any(l in val for l in self.languages):
                    for l in self.languages:
                        if l in val:
                            if isinstance(val[l], str):
                                blobs.append((f"{where}.{l}", l, val[l]))
                            elif isinstance(val[l], list):
                                for idx, item in enumerate(val[l]):
                                    if isinstance(item, str):
                                        blobs.append((f"{where}.{l}[{idx}]", l, item))
                else:
                    for k, v in val.items():
                        if isinstance(v, (str, dict, list)) and k in TEXT_FIELDS:
                            add_val(v, f"{where}.{k}")

        for f in ("name", "title", "why", "stinger"):
            if f in stop:
                add_val(stop[f], f"stop/{sid}.{f}")
        for res in stop.get("then", []):
            s = str(res).strip()
            if s.startswith("note "):
                blobs.append((f"stop/{sid}.then", "", s[5:].strip()))
        for step in stop.get("steps", []):
            if not isinstance(step, dict) or not step.get("id"):
                continue
            stid = str(step["id"])
            for f in ("text", "help"):
                if f in step:
                    add_val(step[f], f"{sid}/{stid}.{f}")
            for field in ("on", "then", "else"):
                for res in step.get(field, []):
                    s = str(res).strip()
                    if s.startswith("note "):
                        blobs.append((f"{sid}/{stid}.{field}", "", s[5:].strip()))
        for scene_id in sorted(self.stop_scenes.get(sid, ())):
            blobs.extend(self._collect_text_blobs_for_scene(scene_id, f"stop/{sid}"))
        return blobs

    def _collect_text_blobs_for_scene(self, scene_id: str, owner: str) -> list[tuple[str, str, str]]:
        blobs: list[tuple[str, str, str]] = []
        resolved = self.scene_aliases.get(scene_id, scene_id)
        dlg = self.dialogues.get(scene_id, self.dialogues.get(resolved))
        if isinstance(dlg, list):
            for i, line in enumerate(dlg):
                if isinstance(line, dict):
                    at = f"{owner} -> scene/{resolved}[{i}]"
                    if "text" in line:
                        t = line["text"]
                        if isinstance(t, str):
                            blobs.append((at, "", t))
                        elif isinstance(t, dict):
                            for l, v in t.items():
                                if isinstance(v, str):
                                    blobs.append((f"{at}.{l}", l, v))
                    else:
                        for l in self.languages:
                            if l in line and isinstance(line[l], str):
                                blobs.append((f"{at}.{l}", l, line[l]))
        elif isinstance(dlg, dict):
            for var, val in dlg.items():
                at = f"{owner} -> scene/{resolved}.{var}"
                if isinstance(val, str):
                    blobs.append((at, "", val))
                elif isinstance(val, dict):
                    for l, v in val.items():
                        if isinstance(v, str) and (not self.languages or l in self.languages):
                            blobs.append((f"{at}.{l}", l, v))
        cs = self.cutscenes.get(scene_id, self.cutscenes.get(resolved))
        if isinstance(cs, dict):
            for idx, shot in enumerate(cs.get("shots", [])):
                if not isinstance(shot, dict):
                    continue
                for line_ref in shot.get("says", []):
                    if isinstance(line_ref, list) and len(line_ref) >= 2:
                        tok = line_ref[1]
                        if isinstance(tok, str) and ":" in tok:
                            sc_k, ref = tok.split(":", 1)
                            d2 = self.dialogues.get(sc_k, self.dialogues.get(self.scene_aliases.get(sc_k, sc_k)))
                            entry = None
                            if isinstance(d2, dict):
                                entry = d2.get(ref)
                            elif isinstance(d2, list) and ref.isdigit() and 0 <= int(ref) < len(d2):
                                entry = d2[int(ref)]
                            if isinstance(entry, dict):
                                at = f"{owner} -> cutscene/{scene_id}.shots[{idx}] ({tok})"
                                if isinstance(entry.get("text"), str):
                                    blobs.append((at, "", entry["text"]))
                                elif isinstance(entry.get("text"), dict):
                                    for l, v in entry["text"].items():
                                        if isinstance(v, str):
                                            blobs.append((f"{at}.{l}", l, v))
                                else:
                                    for l in self.languages:
                                        if l in entry and isinstance(entry[l], str):
                                            blobs.append((f"{at}.{l}", l, entry[l]))
                        elif isinstance(tok, str):
                            blobs.append((f"{owner} -> cutscene/{scene_id}.shots[{idx}]", "", tok))
        return blobs

    def _collect_facts_in_stop(self, stop: dict[str, Any]) -> list[tuple[str, str]]:
        """Returns [(where, fact_name)] mentioned in conditions or results of a stop."""
        sid = str(stop["id"])
        found: list[tuple[str, str]] = []

        def scan_conds(lst: list[Any], where: str) -> None:
            for raw in lst:
                s = str(raw).strip().lstrip("!").strip()
                w = s.split()
                if len(w) >= 2 and w[0] == "fact":
                    found.append((where, w[1]))
                elif len(w) == 1 and w[0] and (self.known_conditions is None or w[0] not in self.known_conditions):
                    found.append((where, w[0]))

        def scan_res(lst: list[Any], where: str) -> None:
            for raw in lst:
                s = str(raw).strip()
                while s.startswith(("once ", "if ")):
                    colon = s.find(":")
                    if colon < 0:
                        break
                    if s.startswith("if "):
                        scan_conds([s[3:colon].strip()], where)
                    s = s[colon + 1 :].strip()
                w = s.split()
                if len(w) >= 2 and w[0] in ("fact", "unfact"):
                    found.append((where, w[1]))
                elif len(w) >= 3 and w[0] == "in":
                    idx_num = s.find(w[1], 2)
                    rest = s[idx_num + len(w[1]) :].strip()
                    if rest.startswith("unless "):
                        colon = rest.find(":")
                        if colon > 7:
                            scan_conds([rest[7:colon].strip()], where)
                            rest = rest[colon + 1 :].strip()
                    scan_res([rest], where)

        scan_conds(stop.get("when", []), f"stop/{sid}.when")
        scan_res(stop.get("then", []), f"stop/{sid}.then")
        for beat in stop.get("beats", []):
            if isinstance(beat, dict):
                scan_conds(beat.get("when", []), f"stop/{sid}.beats")
                scan_res(beat.get("then", []), f"stop/{sid}.beats")
        for step in stop.get("steps", []):
            if not isinstance(step, dict) or not step.get("id"):
                continue
            tat = f"{sid}/{step['id']}"
            for f in ("requires", "when", "done", "lost"):
                scan_conds(step.get(f, []), f"{tat}.{f}")
            for way in step.get("any", []):
                if isinstance(way, list):
                    scan_conds(way, f"{tat}.any")
            for f in ("on", "then", "else"):
                scan_res(step.get(f, []), f"{tat}.{f}")
        return found

    @staticmethod
    def _word_matches(word: str, text: str) -> bool:
        if not word or not text:
            return False
        pat = re.compile(r"(?i)(?<!\w)" + re.escape(word) + r"(?!\w)")
        return pat.search(text) is not None

    def _check_spoilers(self) -> None:
        # 1. Explicit spoiler rules with `until` stop
        for rule in self.spoiler_rules:
            until = str(rule.get("until", ""))
            where_rule = str(rule.get("_where", "spoilers"))
            words = [str(w) for w in rule.get("words", rule.get("must_not_spoil", [])) if str(w).strip()]
            facts = {str(f) for f in rule.get("facts", []) if str(f).strip()}
            if not until:
                self.err("invalid_spoiler_rule", where_rule, "Spoiler rule missing 'until' stop id")
                continue
            if until not in self.stop_by_id:
                self.err("dangling_stop", where_rule, f"Spoiler rule references unknown 'until' stop {until!r}")
                continue
            limit_idx = self.stop_index[until]
            for stop in self.stops[:limit_idx]:
                sid = str(stop["id"])
                # Skip a stop that explicitly requires `done <until>`
                refs, _ = self._collect_cond_refs(stop.get("when", []))
                if ("stop", until) in refs:
                    continue
                for where, _lang, text in self._collect_text_blobs_for_stop(stop):
                    for w in words:
                        if self._word_matches(w, text):
                            self.err(
                                "spoiler",
                                where,
                                f"Line reveals forbidden word {w!r} early (forbidden until stop {until!r})",
                            )
                if facts:
                    for where, fact in self._collect_facts_in_stop(stop):
                        if fact in facts:
                            self.err(
                                "spoiler",
                                where,
                                f"Stop {sid!r} references forbidden fact {fact!r} early (forbidden until stop {until!r})",
                            )

        # 2. Per-stop `must_not_spoil` / `forbid_words` / `forbid_facts`
        for stop in self.stops:
            sid = str(stop["id"])
            words = [str(w) for w in stop.get("must_not_spoil", stop.get("forbid_words", [])) if str(w).strip()]
            facts = {str(f) for f in stop.get("forbid_facts", []) if str(f).strip()}
            if not words and not facts:
                continue
            for where, _lang, text in self._collect_text_blobs_for_stop(stop):
                for w in words:
                    if self._word_matches(w, text):
                        self.err("spoiler", where, f"Line in stop {sid!r} reveals forbidden word {w!r}")
            for where, fact in self._collect_facts_in_stop(stop):
                if fact in facts:
                    self.err("spoiler", where, f"Stop {sid!r} references forbidden fact {fact!r}")

        # 3. Episode-level `must_not_spoil` / `forbid_words` / `forbid_facts`
        for ep in self.episodes:
            eid = str(ep.get("id", "episode"))
            words = [str(w) for w in ep.get("must_not_spoil", ep.get("forbid_words", [])) if str(w).strip()]
            facts = {str(f) for f in ep.get("forbid_facts", []) if str(f).strip()}
            if not words and not facts:
                continue
            ep_stops = [self.stop_by_id[str(s)] for s in ep.get("stops", ep.get("missions", [])) if str(s) in self.stop_by_id]
            checked_scenes: set[str] = set()
            for stop in ep_stops:
                sid = str(stop["id"])
                checked_scenes.update(self.stop_scenes.get(sid, ()))
                for where, _lang, text in self._collect_text_blobs_for_stop(stop):
                    for w in words:
                        if self._word_matches(w, text):
                            self.err("spoiler", where, f"Line in episode {eid!r} reveals forbidden word {w!r}")
                for where, fact in self._collect_facts_in_stop(stop):
                    if fact in facts:
                        self.err("spoiler", where, f"Episode {eid!r} stop {sid!r} references forbidden fact {fact!r}")
            for cid in ep.get("cutscenes", ep.get("scenes", [])):
                sc = str(cid)
                if sc in checked_scenes:
                    continue
                for where, _lang, text in self._collect_text_blobs_for_scene(sc, f"episode/{eid}"):
                    for w in words:
                        if self._word_matches(w, text):
                            self.err("spoiler", where, f"Line in episode {eid!r} scene {sc!r} reveals forbidden word {w!r}")

    # -- Bilocation check --

    def _step_precedes(self, stop_id: str, a_step: str, b_step: str) -> bool:
        """True if b_step transitively depends on a_step (via step/lost/past or unique fact) inside stop_id."""
        if not a_step or not b_step or a_step == b_step:
            return False
        # Map facts uniquely produced by a step within this stop
        fact_producers: dict[str, set[str]] = defaultdict(set)
        for stid, st_obj in self.steps_by_stop.get(stop_id, {}).items():
            for field in ("then", "else"):
                fset, _ = self._collect_result_effects(st_obj.get(field, []))
                for f in fset:
                    fact_producers[f].add(stid)
        visited: set[str] = set()
        stack = [b_step]
        while stack:
            cur = stack.pop()
            if cur in visited:
                continue
            visited.add(cur)
            st = self.steps_by_stop.get(stop_id, {}).get(cur)
            if not isinstance(st, dict):
                continue
            for field in ("when", "requires"):
                refs, _ = self._collect_cond_refs(st.get(field, []))
                for kind, target in refs:
                    if kind in ("step", "lost", "past") and "/" in target:
                        ts, tst = target.split("/", 1)
                        if ts == stop_id:
                            if tst == a_step:
                                return True
                            stack.append(tst)
                    elif kind == "fact" and target in fact_producers and len(fact_producers[target]) == 1:
                        prod = next(iter(fact_producers[target]))
                        if prod == a_step:
                            return True
                        stack.append(prod)
        return False

    def _stop_precedes(self, a_stop: str, b_stop: str) -> bool:
        if not a_stop or not b_stop or a_stop == b_stop:
            return False
        visited: set[str] = set()
        stack = [b_stop]
        while stack:
            cur = stack.pop()
            if cur in visited:
                continue
            visited.add(cur)
            st = self.stop_by_id.get(cur)
            if not isinstance(st, dict):
                continue
            refs, _ = self._collect_cond_refs(st.get("when", []))
            for kind, target in refs:
                if kind == "stop":
                    if target == a_stop:
                        return True
                    stack.append(target)
                elif kind in ("step", "lost", "past") and "/" in target:
                    ts = target.split("/", 1)[0]
                    if ts == a_stop:
                        return True
                    stack.append(ts)
        return False

    def _mutually_exclusive(self, conds_a: list[Any], conds_b: list[Any]) -> bool:
        pos_a, neg_a = set(), set()
        for raw in conds_a:
            s = str(raw).strip()
            if not s:
                continue
            if s.startswith("!"):
                neg_a.add(s[1:].strip())
            else:
                pos_a.add(s)
        for raw in conds_b:
            s = str(raw).strip()
            if not s:
                continue
            if s.startswith("!"):
                if s[1:].strip() in pos_a:
                    return True
            elif s in neg_a:
                return True
        return False

    def _conds_for_placement(self, p: dict[str, Any]) -> list[Any]:
        out: list[Any] = []
        sid = p["stop_id"]
        stid = p["step_id"]
        if sid and sid in self.stop_by_id:
            out.extend(self.stop_by_id[sid].get("when", []))
        if sid and stid and stid in self.steps_by_stop.get(sid, {}):
            st = self.steps_by_stop[sid][stid]
            out.extend(st.get("when", []))
            out.extend(st.get("requires", []))
        return out

    def _schedule_day_pieces(self, slot: dict[str, Any]) -> list[tuple[int, float, float]]:
        p = self.hours_per_day
        s = float(slot["raw_from"]) % p
        e = float(slot["raw_to"]) % p
        if abs((float(slot["raw_to"]) - float(slot["raw_from"])) % p) < 1e-9:
            return [(0, 0.0, p)]
        if s < e:
            return [(0, s, e)]
        pieces: list[tuple[int, float, float]] = []
        if s < p:
            pieces.append((0, s, p))
        if e > 0.0:
            pieces.append((1, 0.0, e))
        return pieces

    def _schedules_overlap(self, a: dict[str, Any], b: dict[str, Any]) -> bool:
        if a.get("away") or b.get("away"):
            return False
        if self._mutually_exclusive(a.get("when", []), b.get("when", [])):
            return False
        # A higher-priority conditional override (gated by `when` or `days`) intentionally replaces a lower-priority slot.
        pa, pb = int(a.get("priority", 0)), int(b.get("priority", 0))
        if pa > pb and (a.get("when") or a.get("days")):
            return False
        if pb > pa and (b.get("when") or b.get("days")):
            return False
        days_a: set[int] | None = a.get("days")
        days_b: set[int] | None = b.get("days")
        if days_a is None and days_b is None:
            return self._overlaps(a["intervals"], b["intervals"])
        cyc = int(a.get("cycle") or b.get("cycle") or self.schedule_cycle or 0)
        for da, a0, a1 in self._schedule_day_pieces(a):
            for db, b0, b1 in self._schedule_day_pieces(b):
                if min(a1, b1) - max(a0, b0) <= 1e-9:
                    continue
                if days_a is None or days_b is None:
                    return True
                if cyc > 0:
                    sa = {((d - 1 + da) % cyc) + 1 for d in days_a}
                    sb = {((d - 1 + db) % cyc) + 1 for d in days_b}
                else:
                    sa = {d + da for d in days_a}
                    sb = {d + db for d in days_b}
                if not sa.isdisjoint(sb):
                    return True
        return False

    def _check_bilocation(self) -> None:
        reported: set[tuple[str, str, str, str]] = set()

        def emit_bilo(who: str, a_where: str, a_place: str, b_where: str, b_place: str, reason: str) -> None:
            key = (who, min(a_where, b_where), max(a_where, b_where), reason)
            if key in reported:
                return
            reported.add(key)
            self.err(
                "bilocation",
                f"{a_where} vs {b_where}",
                f"Bilocation: {who!r} is in both {a_place!r} ({a_where}) and {b_place!r} ({b_where}) {reason}",
            )

        # 1. Schedule vs Schedule overlaps for the same person
        for who, slots in sorted(self.schedules.items()):
            for i in range(len(slots)):
                for j in range(i + 1, len(slots)):
                    a, b = slots[i], slots[j]
                    if a["place"] != b["place"] and self._schedules_overlap(a, b):
                        emit_bilo(who, a["where"], a["place"], b["where"], b["place"], "in overlapping schedule hours")

        # 2. Placements grouped by person
        by_who: dict[str, list[dict[str, Any]]] = defaultdict(list)
        for p in self.placements:
            by_who[p["who"]].append(p)

        for who, plist in sorted(by_who.items()):
            # 2a. Pairwise placement conflicts
            for i in range(len(plist)):
                for j in range(i + 1, len(plist)):
                    a, b = plist[i], plist[j]
                    if a["place"] == b["place"]:
                        continue
                    if a["scene_id"] and a["scene_id"] == b["scene_id"]:
                        continue
                    if self._mutually_exclusive(self._conds_for_placement(a), self._conds_for_placement(b)):
                        continue
                    # Same stop
                    if a["stop_id"] and a["stop_id"] == b["stop_id"]:
                        sid = a["stop_id"]
                        same_step = a["step_id"] == b["step_id"]
                        ordered = (
                            self._step_precedes(sid, a["step_id"], b["step_id"])
                            or self._step_precedes(sid, b["step_id"], a["step_id"])
                        )
                        if ordered:
                            continue
                        if a["intervals"] is not None and b["intervals"] is not None:
                            if not self._overlaps(a["intervals"], b["intervals"]):
                                continue
                        if same_step and a["trigger"] == b["trigger"]:
                            emit_bilo(who, a["where"], a["place"], b["where"], b["place"], f"in the same stop {sid!r}")
                        elif not same_step:
                            emit_bilo(who, a["where"], a["place"], b["where"], b["place"], f"across concurrent steps of stop {sid!r}")
                        continue
                    # Different stops or standalone cutscenes with overlapping explicit hour windows
                    if a["intervals"] is not None and b["intervals"] is not None:
                        if a["stop_id"] and b["stop_id"] and (
                            self._stop_precedes(a["stop_id"], b["stop_id"])
                            or self._stop_precedes(b["stop_id"], a["stop_id"])
                        ):
                            continue
                        if self._overlaps(a["intervals"], b["intervals"]):
                            emit_bilo(who, a["where"], a["place"], b["where"], b["place"], "in overlapping hour windows")

            # 2b. Timed placement vs cast schedule
            sched_slots = self.schedules.get(who, [])
            if sched_slots:
                for p in plist:
                    if p["override_schedule"] or p["intervals"] is None:
                        continue
                    p_conds = self._conds_for_placement(p)
                    for slot in sched_slots:
                        if slot.get("away"):
                            continue
                        if self._mutually_exclusive(p_conds, slot.get("when", [])):
                            continue
                        if p["place"] != slot["place"] and self._overlaps(p["intervals"], slot["intervals"]):
                            emit_bilo(
                                who, p["where"], p["place"], slot["where"], slot["place"],
                                "during the same hour window (override_schedule not set)",
                            )

    def _check_unused_scenes(self) -> None:
        for sid in sorted(self.dialogues.keys()):
            if sid not in self.referenced_scenes:
                self.warn("unused_scene", f"dialogues.{sid}", f"Dialogue scene {sid!r} is never referenced")

    # -- Reporting --

    def report(self) -> dict[str, Any]:
        return {
            "ok": len(self.errors) == 0,
            "errors": [e.to_dict() for e in self.errors],
            "warnings": [w.to_dict() for w in self.warnings],
            "stats": {
                "stops": len(self.stops),
                "steps": sum(len(v) for v in self.steps_by_stop.values()),
                "lessons": len(self.lessons),
                "dialogues": len(self.dialogues),
                "cutscenes": len(self.cutscenes),
                "episodes": len(self.episodes),
                "errors": len(self.errors),
                "warnings": len(self.warnings),
            },
        }


def format_plain(rep: dict[str, Any]) -> str:
    lines: list[str] = []
    errors = rep["errors"]
    warnings = rep["warnings"]
    stats = rep["stats"]
    if errors:
        lines.append(f"Errors ({len(errors)}):")
        for e in errors:
            lines.append(f"  [ERROR:{e['code']}] {e['where']}: {e['message']}")
    if warnings:
        lines.append(f"Warnings ({len(warnings)}):")
        for w in warnings:
            lines.append(f"  [WARN:{w['code']}] {w['where']}: {w['message']}")
    status = "OK" if rep["ok"] else "FAIL"
    lines.append(
        f"{status}: {stats['stops']} stops, {stats['steps']} steps, "
        f"{stats['dialogues']} dialogues, {stats['cutscenes']} cutscenes, "
        f"{stats['errors']} errors, {stats['warnings']} warnings."
    )
    return "\n".join(lines)


def resolve_manifest(target: Path) -> Path:
    if target.is_dir():
        for name in ("manifest.json", "story.manifest.json"):
            cand = target / name
            if cand.is_file():
                return cand
        return target / "manifest.json"
    return target


def check_story(manifest_path: str | Path) -> dict[str, Any]:
    checker = StoryChecker(resolve_manifest(Path(manifest_path)))
    return checker.check()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Check a story folder through a game manifest.")
    parser.add_argument("manifest", help="Path to the game's story manifest JSON or story directory")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Emit machine-readable JSON")
    parser.add_argument("--strict", action="store_true", help="Exit 1 on warnings as well as errors")
    args = parser.parse_args(argv)

    rep = check_story(args.manifest)
    if args.strict and rep["warnings"]:
        rep["ok"] = False

    if args.as_json:
        print(json.dumps(rep, indent=2, ensure_ascii=False))
    else:
        print(format_plain(rep))
    return 0 if rep["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
