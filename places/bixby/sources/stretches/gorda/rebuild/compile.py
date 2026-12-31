"""The offline phases of Gorda's native pack. Run in this directory after data.py."""
import os
from pathlib import Path
import sys
from limited import run

s = Path("sources/stretches/gorda")
t = Path("game/data/stretches/gorda")
t.mkdir(exist_ok=True,parents=True)
stages = {
    "roads": ["streets.straighten", s/"roads.json", s/"map/changes.json"],
    "align": ["overlap.py"],
    "crossings": ["streets.crossings", s/"crossings.json", s],
    "streets": ["streets.build", s/"map", t/"town", s/"map/rules.json", s/"map/changes.json"],
    "shifts": ["houses.scattered", s/"houses.json", "--shifts"],
    "houses": ["houses.scattered", s/"houses.json", t/"houses"],
    "colour": [],
    "bridges": [],
    "growth": ["landscape.growth", s/"growing.json", t/"growth"],
    "shore": ["landscape.shore", s/"shore.json", t/"shore.json"],
    "verge": ["sources/road/verge.py", s, t],
}

def step(kind,*params):
    prefix=[sys.executable,"-u"]
    if kind.endswith(".py"):prefix += [kind]
    else:prefix += ["-m","tools."+kind]
    status=run(prefix+list(map(str,params)))
    if status:raise SystemExit(status)

for name in sys.argv[1:] or stages:
    if name=="colour":
        step("greenness.py","rgb")
        reference=os.environ.get("WILLOW_GROUND","game/data/stretches/willow_creek/ground.webp")
        step("greenness.py","mask","--willow",reference)
    elif name=="bridges":
        for obj in ("bridge","gallery"):
            for plan in sorted(s.glob("*_"+obj+".json")):
                (t/"bridges").mkdir(exist_ok=True)
                leaf=plan.stem.removesuffix("_bridge")
                step("streets."+obj,plan,s/"map",t/"town",t/"bridges"/leaf)
    else:step(*stages[name])
