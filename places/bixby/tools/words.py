"""Puts the writing into the game: sources/words/words.json (the words) and menu-facts.json (the café's dishes and prices).

    python3 tools/words.py            write game/data/words.json, game/data/journey.json and the café's menu
    python3 tools/words.py --check    say whether they are up to date, and write nothing

What a stop, a lesson and an opening card say belongs to the journey, a dish to its café, and everything else to data/words.json, which the
screen reads. Change the words in sources/words/words.json and run this again.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
WORDS = HERE / "sources/words/words.json"
FACTS = HERE / "sources/words/menu-facts.json"
JOURNEY = HERE / "game/data/journey.json"
CAFE = HERE / "game/data/venues/sm_bubueys.json"
SCREEN = HERE / "game/data/words.json"
SCREEN_PARTS = ["film", "host", "auto", "hud", "plate", "counter", "screen", "way", "guide", "traveller", "hotel"]
# What a dish counts as when it is eaten or drunk: trip.items in the journey.
DRINKS = {"Coffee": "coffee", "Tea": "tea", "Smoothies": "smoothie"}
WITHOUT_CAFFEINE = {"horchata", "hot_chocolate"}
USUAL = ["chagaccino", "little_gordo"]


def written(value, deep=0):
    """JSON as those files are written by hand: a line for each name, and lists without names in one line."""
    pad = "  " * (deep + 1)
    if isinstance(value, dict) and value:
        rows = [f"{pad}{json.dumps(k, ensure_ascii=False)}: {written(v, deep + 1)}" for k, v in value.items()]
        return "{\n" + ",\n".join(rows) + "\n" + "  " * deep + "}"
    if isinstance(value, list) and any(isinstance(v, dict) for v in value):
        return "[\n" + ",\n".join(pad + written(v, deep + 1) for v in value) + "\n" + "  " * deep + "]"
    return json.dumps(value, ensure_ascii=False)


def journey(words):
    out = json.loads(JOURNEY.read_text())
    for card, said in zip(out["opening"], words["opening"]["cards"], strict=True):
        card.update(said)
    stops = {row["id"]: row for row in out["stops"]}
    for name, said in words["stops"].items():
        row = stops[name]
        row["guide"], row["caption"] = said["guide"], said["caption"]
        for step in row["steps"]:
            step["text"] = said["steps"][step["id"]]
    lessons = {row["id"]: row for row in out["lessons"]}
    for name, text in words["lessons"].items():
        lessons[name]["text"] = text
    out["first_stop"]["order"] = USUAL
    return out


def cafe(words):
    out = json.loads(CAFE.read_text())
    out["default_order"] = USUAL
    out["menu"] = [{
        "id": row["id"], "name": row["name"], "section": row["section"],
        "item": "drink" if row["id"] in WITHOUT_CAFFEINE else DRINKS.get(row["section"], "meal"),
        "price": row["price"], "detail": words["menu"][row["id"]],
    } for row in json.loads(FACTS.read_text())]
    return out


def main(check):
    words = json.loads(WORDS.read_text())
    wanted = {JOURNEY: journey(words), CAFE: cafe(words), SCREEN: {part: words[part] for part in SCREEN_PARTS}}
    late = []
    for path, data in wanted.items():
        text = written(data) + "\n"
        if path.exists() and json.loads(path.read_text()) == data: continue
        late.append(path.relative_to(HERE).as_posix())
        if not check: path.write_text(text)
    print(("Out of date: " if check else "Written: ") + ", ".join(late) if late else "The words are in the game")
    return 1 if check and late else 0


if __name__ == "__main__":
    sys.exit(main("--check" in sys.argv[1:]))
