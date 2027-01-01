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
PLACEHOLDER_RE = re.compile(r"\{([^{}]*)\}")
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
        self.dialogues: dict[str, Any] = {}
        self.cutscenes: dict[str, dict[str, Any]] = {}
        self.episodes: list[dict[str, Any]] = []
        self.schedules: dict[str, list[dict[str, Any]]] = defaultdict(list)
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
        for a in raw.get("assets", []):
            if isinstance(a, str):
                self._check_asset_file(a, "manifest.assets", audio=False)
        for a in raw.get("audio", []):
            if isinstance(a, str):
                self._check_asset_file(a, "manifest.audio", audio=True)

        return True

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
                    self._ingest_person_schedule(cid, item.get("schedule", item.get("day")), f"{where}.{cid}")
        elif isinstance(spec, dict):
            for k, v in spec.items():
                cid = str(k)
                self.known_cast.add(cid)
                if isinstance(v, dict):
                    self._ingest_person_schedule(cid, v.get("schedule", v.get("day")), f"{where}.{cid}")
        else:
            self.err("invalid_manifest", where, "cast must be a list or object")

    def _ingest_person_schedule(self, who: str, slots: Any, where: str) -> None:
        if not isinstance(slots, list):
            return
        for i, slot in enumerate(slots):
            if not isinstance(slot, dict):
                self.err("invalid_schedule", f"{where}[{i}]", "Schedule slot must be an object")
                continue
            place = slot.get("place")
            if not isinstance(place, str) or not place.strip():
                self.err("invalid_schedule", f"{where}[{i}]", "Schedule slot missing place")
                continue
            iv = self._parse_open(slot.get("open", slot), f"{where}[{i}]")
            if iv is None:
                continue
            self.schedules[who].append({
                "who": who,
                "place": place,
                "intervals": iv,
                "raw": slot,
                "where": f"{where}[{i}]",
            })

    def _ingest_stops(self, doc: Any, where: str) -> None:
        if isinstance(doc, list):
            raw_stops = doc
            raw_lessons = []
            raw_spoilers = []
        elif isinstance(doc, dict):
            raw_stops = doc.get("stops", doc.get("missions", []))
            raw_lessons = doc.get("lessons", [])
            raw_spoilers = doc.get("spoilers", [])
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
        if isinstance(doc, dict):
            for who, slots in doc.items():
                self._ingest_person_schedule(str(who), slots, f"{where}.{who}")
        elif isinstance(doc, list):
            for idx, entry in enumerate(doc):
                if not isinstance(entry, dict):
                    continue
                who = str(entry.get("who", entry.get("id", "")))
                if not who:
                    self.err("invalid_schedule", f"{where}[{idx}]", "Schedule entry missing 'who'/'id'")
                    continue
                self._ingest_person_schedule(who, entry.get("schedule", entry.get("day", [])), f"{where}.{who}")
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
        for key in sorted(all_keys):
            entry = {lang: tables[lang][key] for lang in langs if lang in tables and key in tables[lang]}
            self._check_localized(entry, f"texts.{key}")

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
        self._check_cutscenes()
        self._check_artifacts()
        self._check_stops_and_steps()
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
                    self._check_assets_on_obj(line, at)
                    if "text" in line:
                        self._check_localized(line["text"], f"{at}.text")
                    elif self.languages and any(l in line for l in self.languages):
                        self._check_localized({l: line[l] for l in self.languages if l in line}, at)
            elif isinstance(content, dict):
                for variant, val in content.items():
                    at = f"dialogues.{sid}.{variant}"
                    if isinstance(val, dict):
                        who = val.get("who", val.get("speaker"))
                        if who is not None:
                            self._check_cast_ref(str(who), at)
                        self._check_assets_on_obj(val, at)
                        if "text" in val:
                            self._check_localized(val["text"], f"{at}.text")
                        else:
                            self._check_localized(val, at)
                    elif isinstance(val, str):
                        self._extract_placeholders(val, at)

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

                for field in ("on", "then", "else"):
                    for res in step.get(field, []):
                        self._parse_result(str(res), f"{tat}.{field}", stop_id=sid, step_id=stid)

                for lref in step.get("lines", []):
                    if isinstance(lref, str):
                        self._check_line_ref(lref, f"{tat}.lines")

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
            if "text" in lesson:
                self._check_localized(lesson["text"], f"{lat}.text")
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
                self._check_place_ref(slot["place"], slot["where"])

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
                    if a["place"] != b["place"] and self._overlaps(a["intervals"], b["intervals"]):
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
                    for slot in sched_slots:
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
