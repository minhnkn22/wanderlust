"""Writes houses_styles.json: what stands along the walls of the houses between Dewey Street and Berkeley Street. python3 styles.py
After a change of SIGNS, in a checkout of the engine: python3 -m tools.fronts.boards SM/houses_styles.json FONT signs.webp, and signs.webp to game/data/story/sm_houses/signs.bin. FONT is Barlow 700 (SIL Open Font License), the `data` in addons/anka_world/interface/fonts/barlow.

Where a house stands, how high it is and what roof it has is measured (houses.json). All in here is inferred or invented: which wall has a window, a door or a garage, and its paint. The kinds are chosen from what
is commonly known of this part of Los Angeles County and from roofs, yards and parked cars on the aerial photograph, not from a survey of its streets: stucco bungalows of the 1920s to 40s with low roofs, stucco flats of the 1950s and 60s with sliding windows and cars below, shops at the pavement of Ocean Park Boulevard,
and halls and offices along the old railway. No number or brand is in here, and the names over the shops are invented. No house was looked at one by one.

Shops, offices and halls are blocks (blocks.py): their outline, height and ground are measured. By rule: a shop has glass from the knee to its board, one unit every seven metres, an office bands of glass or glass between piers, a block of flats sliding windows and balconies by turns, a hall windows of small panes, shutters and doors by turns, or, where one was made into studios as many here were, glass between piers and a way in under a board; one storey of that and high windows over it,
and each a parapet round its flat roof.
"""
import json
from pathlib import Path

p = lambda colour, skin="stucco": [colour, skin]
BASE = {"wall": p("#d9d0bd"), "accent": p("#d9d0bd"), "trim": p("#e8e4da", "paint"), "frame": p("#e4e2dc", "paint"), "rail": p("#4a4a48", "paint"), "base": p("#aaa598", "stucco"), "roof": p("#6f6a62", "shingle"), "sign": p("#b9b2a4", "paint"),
        "door": p("#6b4a35", "paint"), "louvre": p("#d8d3c8", "paint"), "glass": ["#aebcbc", 0.14], "clear": ["#bcd0cf", 0.12], "deck": p("#a9a59c", "felt"), "plant": p("#4c5a34", "leaves"), "steel": p("#9a9c9c", "metal"), "light": ["#ffdca8", 2.0], "lived": 0.7, "age": 0.18}
like = lambda wall, trim="#e8e4da", frame="#e4e2dc", door="#6b4a35", of="cream", **more: {"like": of, "wall": p(wall), "accent": p(wall), "trim": p(trim, "paint"), "frame": p(frame, "paint"), "door": p(door, "paint"), **more}
boards = lambda wall, trim="#ece9e0", door="#7a3f33": {**like(wall, trim, trim, door), "wall": p(wall, "boards"), "accent": p(wall, "boards")}
PALETTES = {
    "cream": BASE, "white": like("#e6e3da", door="#3f5560"), "sand": like("#cdbb9b", door="#4d5a4b"), "grey": like("#b8b6ae", "#eceae4", door="#5a3a34"), "sage": like("#b3b89f", door="#5d4636"), "blue": like("#a9b7bd", "#f0eee8", door="#883f36"),
    "peach": like("#d4bfa8", door="#54433a"), "clay": like("#b39a83", "#dccdb7", door="#4a3a30"), "oat": like("#c9c2b2", "#8b8578", "#cfccc4"), "boards white": boards("#e2dfd6"), "boards grey": boards("#8f979a"), "boards green": boards("#7f8a72"), "boards tan": boards("#b5a283"),
    "new white": like("#ebe9e4", "#3b3b3a", "#2f3030", "#8a5a38", accent=p("#8d6543", "boards"), age=0.08), "new grey": like("#8f9190", "#343535", "#2c2d2d", "#9b6a42", accent=p("#6c5442", "boards"), age=0.08),
    "flat white": like("#e4e0d6", "#c9c3b5", "#b9bbb9", age=0.25), "flat tan": like("#c6b89f", "#e6dfcf", "#c2c4c2", age=0.25), "flat pink": like("#cbb1a3", "#eadfd2", "#c2c4c2", age=0.25), "flat green": like("#aebaa8", "#e6e2d6", "#c2c4c2", age=0.25), "flat grey": like("#a9a8a2", "#dcd9d0", "#b0b2b0", age=0.22),
    "shop white": like("#dcd8cd", "#a49e92", "#8f9292", accent=p("#8a4f43", "paint"), age=0.28), "shop brick": {**like("#87695c", "#d8d0c2", "#5f6262"), "wall": p("#87695c", "brick")}, "shop blue": like("#c3c8c6", "#6d8590", "#8f9292", accent=p("#4c6d7c", "paint"), age=0.25), "shop tan": like("#bfb095", "#8c7a60", "#6c6e6d", accent=p("#5f6c50", "paint"), age=0.28),
    "office white": like("#dedbd3", "#b5b3ac", "#55595b", glass=["#8fa3a8", 0.24], age=0.2, lived=0.5), "office sand": like("#c7b79c", "#9f927c", "#4a4d4f", glass=["#7f9396", 0.24], age=0.2, lived=0.5), "office brick": {**like("#84695d", "#c7bcab", "#4d4f50", glass=["#8fa3a8", 0.22], age=0.2, lived=0.5), "wall": p("#84695d", "brick")},
    "hall white": like("#d5d3cb", "#9da09e", "#77797a", door="#8a8f90", age=0.35), "hall grey": like("#a7a8a4", "#7f8483", "#666969", door="#5e7480", age=0.35), "hall tan": like("#bfae90", "#8f836d", "#666969", door="#7d776a", age=0.35),
    "hall blue": like("#8c9da3", "#5d6a6e", "#3d4344", door="#c9a25c", age=0.3), "hall dark": like("#5a5c5a", "#3f4140", "#2c2e2e", door="#b4543c", age=0.25), "hall cream": like("#d8cdb4", "#a5987c", "#4a4d4f", door="#3f5560", age=0.3), "hall brick": {**like("#80604f", "#b9ab98", "#3d4344", door="#4c5a34", age=0.3), "wall": p("#80604f", "brick")}}
SKINS = {"stucco": {"metres": 1.0, "rough": 0.92}, "paint": {"metres": 1.0, "rough": 0.55}, "boards": {"metres": 1.0, "rough": 0.8}, "brick": {"metres": 1.0, "rough": 0.9}, "shingle": {"metres": 1.4, "rough": 0.95}, "felt": {"rough": 0.95}, "metal": {"rough": 0.45, "metal": 0.5}, "leaves": {"rough": 0.95}, "tile": {"rough": 0.85}}

KINDS = {
    "wall": {"back": "blind"}, "boarded": {"back": "blind", "courses": 0.18},
    "door": {"left": 0.17, "right": 0.17, "head": 0.62, "deep": 0.14, "back": "shutter", "slats": 9.0, "surround": 0.08},
    "low door": {"left": 0.12, "right": 0.12, "head": 0.2, "deep": 0.08, "back": "shutter", "slats": 9.0},
    "porch": {"left": 0.12, "right": 0.12, "head": 0.45, "deep": 0.9, "back": "shutter", "slats": 9.0},
    "picture": {"left": 0.3, "right": 0.3, "sill": 0.75, "head": 0.55, "deep": 0.08, "panes": 3, "surround": 0.09, "room": 5.0},
    "sash": {"left": 0.45, "right": 0.45, "sill": 0.95, "head": 0.55, "deep": 0.08, "panes": 2, "surround": 0.08}, "sash lights": {"left": 0.45, "right": 0.45, "sill": 0.95, "head": 0.55, "deep": 0.08, "panes": 2, "lights": 2, "lights_up": 3, "surround": 0.08},
    "bath": {"left": 0.75, "right": 0.75, "sill": 1.35, "head": 0.55, "deep": 0.07, "panes": 1, "surround": 0.07},
    "garage": {"left": 0.2, "right": 0.2, "head": 0.45, "deep": 0.15, "back": "shutter", "slats": 0.53, "surround": 0.08},
    "slider": {"left": 0.35, "right": 0.35, "sill": 1.0, "head": 0.45, "deep": 0.06, "panes": 2, "surround": 0.03}, "slider wide": {"left": 0.3, "right": 0.3, "sill": 0.7, "head": 0.45, "deep": 0.06, "panes": 3, "surround": 0.03, "room": 5.0},
    "balcony": {"left": 0.3, "right": 0.3, "head": 0.4, "deep": 0.12, "panes": 2, "out": 1.1, "rail": "bars", "room": 5.0},
    "carport": {"left": 0.12, "right": 0.12, "head": 0.4, "deep": 1.0, "back": "shutter", "slats": 9.0},
    "glass": {"left": 0.08, "right": 0.08, "sill": 0.3, "head": 0.5, "deep": 0.12, "panes": 3, "room": 6.0}, "dark band": {"left": 0.0, "right": 0.0, "sill": 0.8, "head": 0.6, "deep": 0.1, "panes": 2, "room": 7.5},
    "shop": {"left": 0.12, "right": 0.12, "sill": 0.45, "head": 0.95, "deep": 0.18, "panes": 2, "room": 8.0, "shelves": 0.3}, "shop door": {"left": 0.12, "right": 0.12, "head": 0.95, "deep": 0.6, "panes": 2, "room": 8.0}, "shop awning": {"left": 0.12, "right": 0.12, "sill": 0.45, "head": 0.95, "deep": 0.18, "panes": 2, "room": 8.0, "shelves": 0.3, "awning": 0.9, "awning_drop": 0.45},
    "roller": {"left": 0.3, "right": 0.3, "head": 1.3, "deep": 0.15, "back": "shutter", "slats": 0.1}, "high light": {"left": 0.3, "right": 0.3, "sill": 2.9, "head": 0.6, "deep": 0.08, "panes": 3, "room": 7.5}, "tilt": {"back": "blind", "courses": 2.4},
    # Halls: a window of small panes in steel, glass between piers where one was made into offices, its way in under a board.
    "steel sash": {"left": 0.3, "right": 0.3, "sill": 1.0, "head": 1.1, "deep": 0.1, "panes": 3, "lights_up": 4, "room": 7.5}, "steel sash high": {"left": 0.3, "right": 0.3, "sill": 0.7, "head": 1.0, "deep": 0.1, "panes": 3, "lights_up": 2, "room": 7.5},
    "studio bay": {"left": 0.32, "right": 0.32, "sill": 0.25, "head": 1.2, "deep": 0.24, "panes": 3, "room": 8.0}, "studio way in": {"left": 0.2, "right": 0.2, "head": 1.2, "deep": 0.9, "panes": 2, "room": 8.0, "hood": 0.6, "hood_out": 0.7, "hood_slot": "sign", "says": "office"},
    # Blocks: a shop under its board or its cloth, the way into an office, storeys of glass, and the edge of a flat roof.
    "shop signed": {"left": 0.14, "right": 0.1, "sill": 0.4, "head": 0.82, "deep": 0.22, "panes": 3, "room": 8.0, "shelves": 0.3, "hood": 0.6, "hood_out": 0.12, "hood_slot": "sign"},
    "shop awned": {"left": 0.14, "right": 0.1, "sill": 0.4, "head": 0.82, "deep": 0.22, "panes": 3, "room": 8.0, "shelves": 0.3, "awning": 1.0, "awning_drop": 0.5, "awning_plain": 1},
    "shop entry": {"left": 0.08, "right": 0.08, "head": 0.82, "deep": 0.7, "panes": 1, "room": 8.0}, "shop bay": {"left": 0.1, "right": 0.14, "sill": 0.4, "head": 0.82, "deep": 0.22, "panes": 2, "room": 8.0, "shelves": 0.3},
    "office way in": {"left": 0.25, "right": 0.25, "head": 1.2, "deep": 1.1, "panes": 3, "room": 8.0, "shelves": 0.0, "hood": 0.62, "hood_out": 0.5, "hood_slot": "sign", "says": "office"},
    "office ground": {"left": 0.0, "right": 0.0, "sill": 0.35, "head": 0.9, "deep": 0.25, "panes": 2, "room": 7.5}, "office band": {"left": 0.0, "right": 0.0, "sill": 0.95, "head": 0.75, "deep": 0.16, "panes": 2, "room": 7.5},
    "office bay": {"left": 0.42, "right": 0.42, "sill": 0.55, "head": 0.6, "deep": 0.38, "panes": 2, "room": 7.5}, "edge": {"back": "blind", "cope": 0.16, "cope_out": 0.05},
    "gable": {"body": "hip", "inset": 0.0}, "hip 1": {"body": "hip", "inset": 0.12}, "hip 2": {"body": "hip", "inset": 0.25}, "hip 3": {"body": "hip", "inset": 0.38}, "hip 4": {"body": "hip", "inset": 0.5}, "lean": {"body": "lean"}, "cone": {"body": "cone"}}


def rows(street, front, side, back, wall="wall", ends=0.35):
    """Rows for the five roles. A wall too short for its pattern takes the first of it that fits."""
    def row(cells, one, least=0.75):
        return {"ends": [[wall, ends]], "plain": wall, "repeat": cells, "short": [{"from": 1.7, "repeat": [one], "least": least, "plain": wall}]}
    return {"street": row(street, street[0]), "front": row(front, front[0]), "side": row(side, side[0]), "back": row(back, back[0]), "party": wall}


def home(windows, big, wall="wall"):
    small, gap = ["bath", 2.2], [wall, 1.0]
    up = rows([[windows, 2.3], gap], [[windows, 2.3], gap], [small, [wall, 1.8], [windows, 2.2]], [[windows, 2.3], gap], wall)
    ground = rows([[big, 3.0], ["door", 1.3], [windows, 2.3], [wall, 0.5]], [[windows, 2.3], gap], [small, [wall, 1.8], [windows, 2.2]], [["slider wide", 2.8], [wall, 0.8]], wall)
    return [{"floors": 1, "rows": ground}, {"rows": up}]


def shed(door="garage", wide=2.9):
    row = lambda cells: {"ends": [["wall", 0.15]], "plain": "wall", "repeat": cells, "least": 0.7}
    return [{"rows": {"street": row([[door, wide]]), "front": "wall", "side": {"ends": [["wall", 0.4]], "repeat": [["bath", 2.4]], "least": 0.9, "plain": "wall"}, "back": "wall", "party": "wall"}}]


flats = lambda ground: [{"floors": 1, "rows": ground}, {"rows": rows([["slider wide", 2.9], ["balcony", 2.9], ["wall", 0.5]], [["slider wide", 2.9], ["wall", 0.7]], [["slider", 2.0], ["wall", 1.0], ["bath", 2.1]], [["slider", 2.1], ["wall", 1.1]])}]
STYLES = {
    "bungalow": {"storey": 2.75, "low": 2.4, "plain": "wall", "most": {"door": 1, "low door": 1, "picture": 2}, "palettes": ["cream", "cream", "white", "white", "sand", "grey", "sage", "blue", "peach", "oat"], "over": 0.45, "zones": home("sash", "picture"), "foot": 0.6, "parapet": 0.25},
    "cottage": {"like": "bungalow", "palettes": ["white", "cream", "blue", "sage", "clay"], "over": 0.5, "zones": home("sash lights", "picture")},
    "boarded": {"like": "bungalow", "plain": "boarded", "palettes": ["boards white", "boards grey", "boards green", "boards tan"], "over": 0.55, "zones": home("sash lights", "picture", "boarded")},
    "with garage": {"like": "bungalow", "most": {"door": 1, "low door": 1, "garage": 1, "picture": 1}, "zones": [{"floors": 1, "rows": rows([["garage", 2.9], ["wall", 0.6], ["door", 1.3], ["picture", 3.0]], [["sash", 2.3], ["wall", 1.0]], [["bath", 2.2], ["wall", 1.8], ["sash", 2.2]], [["slider wide", 2.8], ["wall", 0.8]])}, {"rows": rows([["sash", 2.3], ["wall", 1.0]], [["sash", 2.3], ["wall", 1.0]], [["bath", 2.2], ["wall", 1.8]], [["sash", 2.3], ["wall", 1.0]])}]},
    "new": {"like": "bungalow", "storey": 3.0, "palettes": ["new white", "new white", "new grey"], "over": 0.35, "parapet": 0.5, "most": {"door": 1, "low door": 1, "garage": 1}, "zones": [{"floors": 1, "rows": rows([["glass", 2.6], ["door", 1.4], ["garage", 2.9], ["wall", 0.6]], [["glass", 2.6], ["wall", 1.0]], [["bath", 2.2], ["wall", 1.8]], [["glass", 3.0], ["wall", 0.6]])}, {"rows": rows([["glass", 2.6], ["wall", 1.1]], [["glass", 2.6], ["wall", 1.1]], [["bath", 2.2], ["wall", 1.8]], [["glass", 2.8], ["wall", 0.7]])}]},
    "shed": {"like": "bungalow", "palettes": ["cream", "white", "sand", "grey"], "over": 0.2, "most": {"garage": 2}, "zones": shed()},
    "flats": {"storey": 2.8, "low": 2.4, "plain": "wall", "most": {"door": 2, "low door": 1, "carport": 4}, "palettes": ["flat white", "flat white", "flat tan", "flat pink", "flat green", "flat grey", "cream"], "over": 0.5, "foot": 0.6, "parapet": 0.45, "zones": flats(rows([["slider wide", 2.9], ["wall", 0.6], ["door", 1.3], ["slider", 2.1]], [["slider", 2.1], ["wall", 1.0]], [["slider", 2.0], ["wall", 1.0], ["bath", 2.1]], [["garage", 2.7], ["garage", 2.7], ["wall", 0.4]]))},
    "flats on posts": {"like": "flats", "zones": flats(rows([["carport", 2.7], ["carport", 2.7], ["wall", 0.4], ["door", 1.3]], [["slider", 2.1], ["wall", 1.0]], [["slider", 2.0], ["wall", 1.0], ["bath", 2.1]], [["garage", 2.7], ["garage", 2.7], ["wall", 0.4]]))},
    "shop": {"storey": 3.4, "low": 2.6, "plain": "wall", "most": {"shop door": 3, "door": 1}, "palettes": ["shop white", "shop brick", "shop blue", "shop tan"], "over": 0.3, "foot": 0.6, "parapet": 0.7, "zones": [{"floors": 1, "rows": rows([["shop", 2.7], ["shop door", 1.5], ["shop awning", 2.7], ["wall", 0.3]], [["shop", 2.7], ["wall", 1.0]], [["wall", 3.0], ["slider", 2.0]], [["door", 1.4], ["wall", 3.0], ["roller", 3.4], ["wall", 2.0]], ends=0.3)}, {"rows": rows([["slider wide", 2.7], ["wall", 0.6]], [["slider wide", 2.7], ["wall", 0.6]], [["slider", 2.0], ["wall", 1.6]], [["slider", 2.0], ["wall", 1.6]])}]},
    "office": {"storey": 3.7, "low": 2.8, "plain": "wall", "most": {"shop door": 2}, "palettes": ["office white", "office white", "office sand", "office brick"], "over": 0.3, "foot": 0.6, "parapet": 1.0, "zones": [{"floors": 1, "rows": rows([["glass", 3.0], ["shop door", 1.8], ["glass", 3.0]], [["dark band", 3.0]], [["dark band", 3.0]], [["dark band", 3.0], ["wall", 3.0]], ends=0.8)}, {"rows": rows([["dark band", 3.0]], [["dark band", 3.0]], [["dark band", 3.0]], [["dark band", 3.0]], ends=0.8)}]},
    "hall": {"storey": 6.5, "low": 3.0, "plain": "tilt", "most": {"door": 2, "roller": 3}, "palettes": ["hall white", "hall white", "hall grey", "hall tan"], "over": 0.2, "foot": 0.6, "parapet": 0.8, "zones": [{"rows": rows([["high light", 3.2], ["door", 1.4], ["tilt", 2.4], ["roller", 3.8], ["tilt", 2.4]], [["high light", 3.2], ["tilt", 4.8]], [["tilt", 4.8], ["high light", 3.2]], [["roller", 3.8], ["tilt", 4.8]], wall="tilt", ends=0.6)}]},
    "school": {"like": "office", "storey": 3.6, "palettes": ["sand", "cream", "clay"], "over": 0.9, "zones": [{"rows": rows([["glass", 2.9], ["glass", 2.9], ["door", 1.6]], [["glass", 2.9]], [["wall", 3.0], ["slider", 2.2]], [["slider wide", 2.8]], ends=0.6)}]}}
# Shops, offices and halls that stand as one block.
same = lambda row, **more: {"front": row, "corner": row, "side": row, "back": row, "party": "wall", **more}
long = lambda cells, ends=0.6, **more: {"ends": [["wall", ends]], "repeat": cells, "plain": "wall", "least": 0.6, "short": [{"from": 2.2, "repeat": [cells[0]], "least": 0.5, "plain": "wall"}], **more}
quiet = long([["wall", 3.4], ["bath", 2.2], ["wall", 2.2]])
offices = lambda ground, up: [{"floors": 1, "rows": same(long([[ground, 3.2]] * 3), front=long([[ground, 3.2], [ground, 3.2], ["office way in", 3.4], [ground, 3.2], [ground, 3.2]]))}, {"rows": same(long([[up, 3.2]]))}]
HALLS = ["hall white", "hall cream", "hall grey", "hall tan", "hall blue", "hall dark", "hall brick"]
halls = lambda ground, up: [{"floors": 1, "rows": same(long([["tilt", 4.8], ["door", 1.4], ["tilt", 4.8]]), front=long(ground, 0.5), corner=long(ground, 0.5), back=long([["tilt", 4.8], ["roller", 3.6]]), party="tilt")}, {"rows": same("tilt", front=long(up, 0.5), corner=long(up, 0.5), party="tilt")}]
STYLES |= {
    "storefronts": {"storey": 3.4, "low": 2.6, "plain": "wall", "unit": 7.2, "palettes": ["shop white", "shop brick", "shop blue", "shop tan", "cream", "sand"], "foot": 0.6, "parapet": 0.85, "crown": {"front": "edge"},
                    "zones": [{"floors": 1, "rows": same(quiet, front=long([[["shop signed", "shop signed", "shop awned"], 3.7], ["shop entry", 1.25], ["shop bay", 1.8]], 0.2, least=0.75), corner=long([["shop bay", 2.8], ["wall", 1.2]]), back=long([["door", 1.4], ["wall", 3.4], ["roller", 3.2], ["wall", 2.0]]))}, {"rows": same(long([["slider wide", 2.7], ["wall", 0.8]]))}]},
    "ribbon office": {"storey": 3.9, "low": 2.8, "plain": "wall", "palettes": ["office white", "office sand", "office white"], "foot": 0.6, "parapet": 0.95, "crown": {"front": "edge"}, "most": {"office way in": 1}, "zones": offices("office ground", "office band")},
    "pier office": {"like": "ribbon office", "palettes": ["office sand", "office brick", "office white"], "zones": offices("office bay", "office bay")},
    # A hall has a storey of doors and windows and, where it is high enough, one of high windows. Its other walls stay slabs.
    "workshop": {"storey": 4.2, "low": 2.4, "plain": "tilt", "palettes": HALLS, "foot": 0.6, "parapet": 0.6, "crown": {"front": "edge"}, "most": {"roller": 4, "door": 4},
                 "zones": halls([["steel sash", 2.8], ["steel sash", 2.8], ["tilt", 1.2], ["door", 1.4], ["roller", 3.6], ["tilt", 1.2]], [["steel sash high", 2.8], ["steel sash high", 2.8], ["tilt", 7.4]])},
    "studio": {"like": "workshop", "most": {"studio way in": 1, "roller": 1}, "zones": halls([["studio bay", 3.0], ["studio bay", 3.0], ["studio way in", 2.8], ["studio bay", 3.0], ["studio bay", 3.0], ["tilt", 2.4]], [["steel sash high", 3.0], ["tilt", 1.2]])},
    "stores behind": {"like": "workshop", "most": {"roller": 6, "door": 3}, "zones": halls([["roller", 3.6], ["tilt", 1.4], ["roller", 3.6], ["door", 1.4], ["steel sash", 2.8], ["tilt", 1.0]], [["tilt", 4.8], ["steel sash high", 2.8]])},
    "apartment block": {"storey": 2.8, "low": 2.4, "plain": "wall", "palettes": ["flat white", "flat tan", "flat pink", "flat green", "flat grey"], "foot": 0.6, "parapet": 0.55, "crown": {"front": "edge"}, "most": {"door": 3, "garage": 4},
                        "zones": [{"floors": 1, "rows": same(long([["slider", 2.1], ["wall", 1.1], ["bath", 2.0], ["wall", 0.8]]), front=long([["slider wide", 2.9], ["wall", 0.9], ["door", 1.3], ["wall", 0.6], ["slider", 2.1], ["wall", 0.6]]), back=long([["garage", 2.7], ["garage", 2.7], ["wall", 0.4]]))},
                                  {"rows": same(long([["slider", 2.1], ["wall", 1.1], ["bath", 2.0], ["wall", 0.8]]), front=long([["slider wide", 2.9], ["wall", 0.5], ["balcony", 2.9], ["wall", 0.9]]))}]},
    "classrooms": {"like": "school", "crown": {"front": "edge"}, "parapet": 0.5, "zones": [{"rows": same(long([["glass", 2.9], ["glass", 2.9], ["door", 1.6]]), side=long([["wall", 3.0], ["slider", 2.2]]))}]}}
SIGNS = [{"say": "MORROW LAUNDRY", "tones": ["e8e2d2", "2d4a63"]}, {"say": "Tilda's Flowers", "tones": ["33493f", "f0e8d4"]}, {"say": "HALLAM HARDWARE", "tones": ["7a3028", "f3ead6"]}, {"say": "Finch & Daughter", "under": "tailors", "tones": ["26303a", "e8dfca"]},
         {"say": "PELHAM OPTICAL", "tones": ["ded9cc", "22242a"]}, {"say": "Blue Kettle Cafe", "tones": ["3b5a70", "f4eedf"]}, {"say": "ARDEN CLEANERS", "tones": ["e9e3d4", "7a3028"]}, {"say": "Marisol Bakery", "tones": ["c9a25c", "3a261a"]},
         {"say": "ASHBY & WELLS", "tones": ["4a4d50", "e6e3da"], "for": "office"}, {"say": "CLOVERLINE", "tones": ["d6d2c6", "303438"], "for": "office"}, {"say": "HALDEN PARTNERS", "tones": ["2f3a42", "dfdacd"], "for": "office"}, {"say": "OAKHURST CLINIC", "tones": ["dad6ca", "35524c"], "for": "office"}]
HOMES = ["house", "residential", "yes", "garage", "detached"]
TRADE = ["commercial", "office", "public", "civic", "hotel"]
CHOOSE = [
    {"block": True, "use": ["retail"], "style": {"storefronts": 1}}, {"block": True, "use": TRADE, "high": [0, 5.6], "style": {"storefronts": 2, "pier office": 1}}, {"block": True, "use": TRADE, "style": {"ribbon office": 1, "pier office": 1}},
    {"block": True, "use": ["school", "kindergarten", "college", "university"], "style": {"classrooms": 1}}, {"block": True, "use": ["industrial", "warehouse"], "style": {"studio": 2, "workshop": 2, "stores behind": 1}}, {"block": True, "use": ["apartments", "residential", "house", "detached"], "style": {"apartment block": 1}}, {"block": True, "high": [0, 9], "style": {"workshop": 1}}, {"block": True, "style": {"ribbon office": 1}},
    {"use": ["school", "kindergarten"], "style": {"school": 1}}, {"use": ["industrial", "warehouse"], "high": [0, 3.2], "area": [0, 120], "style": {"shed": 1}}, {"use": ["industrial", "warehouse"], "style": {"hall": 3, "office": 1}}, {"use": ["retail"], "style": {"shop": 1}},
    {"use": ["commercial", "office"], "area": [0, 700], "high": [0, 7.5], "style": {"shop": 2, "office": 1}}, {"use": ["commercial", "office"], "style": {"office": 1}},
    {"use": ["apartments"], "area": [0, 60], "style": {"shed": 1}}, {"use": ["apartments"], "style": {"flats": 2, "flats on posts": 1}},
    {"area": [0, 48], "style": {"shed": 1}}, {"use": HOMES, "area": [900, 99999], "high": [0, 9], "style": {"hall": 1}}, {"use": HOMES, "area": [900, 99999], "style": {"office": 1}}, {"use": HOMES, "area": [420, 900], "style": {"flats": 2, "flats on posts": 1}},
    {"use": HOMES, "pitched": False, "high": [4.6, 99], "style": {"new": 3, "flats": 1}}, {"use": HOMES, "high": [4.8, 99], "style": {"new": 1, "bungalow": 2, "boarded": 1}}, {"use": HOMES, "style": {"bungalow": 5, "cottage": 3, "boarded": 2, "with garage": 2}}, {"style": {"bungalow": 1}}]
ABOUT = " ".join(__doc__.split("\n\n", 1)[1].split())
if __name__ == "__main__":
    said = {"about": ABOUT, "true_colour": True, "skins": SKINS, "palettes": PALETTES, "kinds": KINDS, "room": {"door": [0.7, 1.95, "low door"], "low door": [0.65, 1.7], "garage": [2.1, 1.9], "carport": [2.1, 1.9], "roller": [2.4, 2.4], "high light": [1.5, 0.5], "shop door": [0.9, 2.0]}, "usual": "bungalow",
            "roofs": {"roof": [{"warm": [1.9, 99], "skin": "tile"}, {"skin": "shingle"}], "deck": [{"skin": "felt"}]}, "choose": CHOOSE, "named": {}, "styles": STYLES, "signs": SIGNS, "signs_sight": 60,
            # Garden walls: where they stand and how high is measured, plaster or boards and their paint are not.
            "edges": {"wall": {"kinds": ["wall", "wall", "boarded"], "palettes": ["white", "cream", "sand", "grey", "boards tan"], "thick": 0.18}}}
    Path(__file__).with_name("houses_styles.json").write_text(json.dumps(said, ensure_ascii=False, indent=1) + "\n")
