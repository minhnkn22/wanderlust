"""Run after npm run build. Keep all playable starts on one offline game file."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from html import escape
from urllib.parse import urlencode
import argparse

root = Path(__file__).resolve().parents[1]
dist = root / 'dist'
parser = argparse.ArgumentParser()
parser.add_argument('target', nargs='?', type=Path)
parser.add_argument('--monterey',action='store_true')
args = parser.parse_args()
peninsula = args.monterey
slug = 'Monterey' if peninsula else 'West-Cliff'
target = args.target or root.parent / f'Wanderlust-{slug}.zip'
title = 'Monterey to Pacific Grove' if peninsula else 'West Cliff Drive'
place = 'MONTEREY BAY' if peninsula else 'SANTA CRUZ'
opening = 'Monterey.html' if peninsula else 'West Cliff.html'
hero = 'bayDrive' if peninsula else 'cliffBluff'
park_at = 'Point Pinos' if peninsula else 'Natural Bridges'
walk = 'Point Pinos Lighthouse' if peninsula else 'Natural Bridges'
destination = 'the lighthouse' if peninsula else 'the arch'
starts = [
    ('Drive Cannery Row',dict(monterey='drive',hour=16.8)),
    ('Sunset in the cabin',dict(monterey='sunset',view='driver',hour=17.4)),
    ('From Highway 1',dict(monterey='turn',hour=16.8)),
    ('Aquarium frontage',dict(monterey='aquarium',hour=15.6)),
    ('Lovers Point',dict(monterey='lovers',hour=16.3)),
    ('The lighthouse',dict(monterey='light',hour=17.2)),
    ('West Cliff Drive',dict(westcliff='drive',hour=17.3)),
] if peninsula else [
    ('Follow the sunset', dict(westcliff='drive', hour=17.3)),
    ('From the driver’s seat', dict(westcliff='drive', view='driver', hour=17.28)),
    ('Start on Highway 1', dict(westcliff='turn', hour=16.9)),
    ('Lighthouse Point', dict(westcliff='light', hour=17.45)),
    ('Mitchell’s Cove', dict(westcliff='mitchell', hour=15.75)),
    ('Natural Bridges', dict(westcliff='arch', hour=17.36)),
]
links = ''.join(f'<a href="Wanderlust.html?{escape(urlencode(q))}">{label}</a>' for label, q in starts)
start = '''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>''' + title + ''' · Wanderlust</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0b1c2b;color:#fff;font:16px/1.45 system-ui}
main{display:flex;flex-direction:column;justify-content:flex-end;min-height:100vh;padding:6vw;background:linear-gradient(0deg,#081520 4%,#081520dc 24%,transparent 78%),url(views/bluff.webp) center / cover}
small{font-weight:750;letter-spacing:.19em;color:#ffd785}h1{font-size:clamp(40px,7vw,100px);letter-spacing:-.065em;line-height:.96;margin:.2em 0}
nav{display:flex;gap:10px;flex-wrap:wrap;margin:20px 0 12px}a{color:inherit;text-underline-offset:.25em}
nav a{font-size:.94rem;font-weight:640;padding:.76em 1.1em;border:1px solid #c7e1ef55;background:#0b2537bb;border-radius:30px;text-decoration:none}
nav a:first-child,nav a:hover,nav a:focus{background:#ffda79;color:#0b1c2b}
p{margin:.5em 0;max-width:66ch}footer{margin-top:2em;color:#c1d2dd;font-size:.88rem}footer a{display:inline-block;margin-right:1.4em}
</style><main><small>WANDERLUST　 /　 ''' + place + '''</small>
<h1>''' + title + '''</h1><nav>''' + links + '''</nav>
<p>Press <b>G</b> to take over or resume Autopilot. At ''' + park_at + ''', stop and press <b>F</b> to get out. Use <b>L</b> to walk to ''' + destination + '''.</p>
<footer><a href="Wanderlust.html">Main journey and saved progress</a><a href="benchmarks.html#''' + hero + '''">Compare the scenery</a><a href="coverage.html">California coverage</a><a href="NOTICES.txt">Credits</a></footer></main></html>'''
play = f"""WANDERLUST   /   {place}

Extract this folder before opening the game in a desktop browser with WebGL 2.
Open {opening} to jump into the scene or Wanderlust.html to play the main
journey with local autosaves. The direct starts leave your normal save alone.

In the main journey press T, select Explore the coast and find {title}.
WASD drives or walks. Arrows look around. G toggles Autopilot. When stopped, F
gets out. L opens the local walks. Choose {walk} to walk to {destination}.
At the overlook press G to walk back, board and return to Highway 1.

The game and comparison gallery run offline. External videos, Earth, Street View
and source links need a connection. This is a virtual drive. Geography is based
on open data and interpreted scenery. It does not show current road conditions.
"""
with ZipFile(target, 'w', compression=ZIP_DEFLATED, compresslevel=2) as z:
    for name in ['Wanderlust.html','benchmarks.html','coverage.html','coverage.json','NOTICES.txt','cruzWaterfront.json']:
        z.write(dist / name, name)
    z.writestr('PLAY.txt', play)
    z.writestr(opening, start)
    z.write(root / f'lab/benchmarks/current/{hero}.webp','views/bluff.webp')
    for src in [*dist.glob('geo/bay*'), *root.glob('lab/bay*.md'), *root.glob('geodata/bay*.py'),
                root/'lab/monterey.md',*dist.glob('geo/*liff*'), *root.glob('lab/cliff*.md'), *root.glob('geodata/cliff*.py'),
                root/'DATA.md', root/'lab/westCliff.md']:
        z.write(src, src.relative_to(dist if dist in src.parents else root))
with ZipFile(target) as z:
    assert z.testzip() is None
    assert 'geo/westCliff.json' in z.namelist()
    assert 'geo/bayRoad.json' in z.namelist()
    assert 'geo/bayPark.json' in z.namelist()
    assert opening in z.namelist()
    print(target, len(z.namelist()), 'files checked', target.stat().st_size, 'bytes')
