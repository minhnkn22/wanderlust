"""Package the packed story_web output for private local browser play.

The server is the pinned Atum World server, bound to loopback. The zip
has no dependency cache, saves, compiled app or downloaded source archive.
"""

from pathlib import Path
from time import localtime
from zipfile import ZIP_STORED, ZipFile, ZipInfo
import argparse
import json

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "Wanderlust California/"
LAUNCHER = """#!/bin/sh
set -eu
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
exec node start.mjs --open
"""
START = """import { handler } from './serve.mjs'
import { createServer } from 'node:http'
import { execFile } from 'node:child_process'
import { fileURLToPath } from 'node:url'
const site = fileURLToPath(new URL('./game/', import.meta.url))
const server = createServer(handler(site))
server.listen(8047, '127.0.0.1', () => {
  const home = 'http://127.0.0.1:8047/'
  console.log('Wanderlust California', home)
  console.log('Start on the incline', home + '?drive=coast')
  console.log('Evening at Point Mugu', home + '?drive=mugu')
  console.log('Sunset at Bixby', home + '?drive=sunset')
  console.log('Nob Hill at night', home + '?drive=night')
  console.log('Keep this window open while driving. Press Control-C to stop.')
  if (process.argv.includes('--open') && process.platform === 'darwin')
    execFile('/usr/bin/open', [home + '?drive=coast'], err => { if (err) console.error(err.message) })
})
"""
NOTES = """Wanderlust California • private playtest

Extract the whole folder. Use Node.js 22 or newer. No game engine installation or internet connection is needed.
On a Mac, open Play California.command. On other systems run node start.mjs from this folder.
Keep that window open while playing. Close it with Control-C when finished.

http://127.0.0.1:8047/                     The morning on Dewey Street
http://127.0.0.1:8047/?drive=coast         At the wheel on the California Incline
http://127.0.0.1:8047/?drive=malibu        Pull in by the pier
http://127.0.0.1:8047/?drive=mugu          The rock cut at Point Mugu
http://127.0.0.1:8047/?drive=sunset        Evening on Highway 1
http://127.0.0.1:8047/?drive=mist          Early mist at Big Sur
http://127.0.0.1:8047/?drive=carmel        Point Lobos approach
http://127.0.0.1:8047/?drive=bridge        Fort Point
http://127.0.0.1:8047/?drive=city          Into San Francisco
http://127.0.0.1:8047/?drive=night         Nob Hill to the hotel after dark

Drive with W A S D. G toggles driving assistance. Steering and braking give you the wheel.
C changes the camera. Use the left and right arrows to look around.
U hides the displays across map changes. Press U again for the guide.
Stop and press F to get out. E interacts.
On the assisted drive, Pismo offers a 90-minute in-game rest after the battery fills.
Press G within eight seconds of that message to drive on with the full battery.
7 takes a picture and P opens the album. T returns to visited stops. N rides ahead.
The browser keeps a separate journey and album for each start. These are separate from any hosted playtest.

For the whole story, open the plain address above. Press Enter for the opening cards.
Walk to the door, press E, then walk to the car and press F. G drives to Bubuey’s.
Step out when the car stops, walk through the gate and press Q at the counter.
At a table use E to sit, 3 to eat, 4 to sip and E to stand. Return to the car, press F and then G.
At the hotel, take the key at the desk with E. Follow the hall to the stairs and the room to its window.
Enter closes the end card. You can keep exploring. H shows all the controls.

Map services and data available from U.S. Geological Survey, National Geospatial Program.
© OpenStreetMap contributors. https://www.openstreetmap.org/copyright
"""


def add_bytes(archive, name, data, mode=0o644):
    item = ZipInfo(PREFIX + name, localtime()[:6])
    item.create_system = 3
    item.external_attr = (0o100000 | mode) << 16
    archive.writestr(item, data)


def pack(page, target, notices):
    page = page.resolve()
    if target.resolve().is_relative_to(page):
        raise ValueError("Keep the archive outside the runtime folder")
    if not (page / "index.html").is_file() or not (page / "parts").is_dir():
        raise ValueError("Expected a packed story_web page with local parts")
    pieces = (page / "pieces.js").read_text()
    book = json.loads(pieces.split("=", 1)[1].strip().rstrip(";"))
    required = [
        "index.js",
        "index.wasm",
        "programs.json",
        "pieces.js",
        "ahead.js",
        "steady.js",
        "horizon.js",
        "shelf.js",
        "courier.js",
        "web/layer.js",
        "web/film/film.js",
        "web/film/film.json",
        "web/film/film.mp4",
        "web/data/places.json",
        "words.json",
    ]
    for key in ["index.pck", "boot.pck"]:
        required.extend(row[0] for row in book.get(key, []))
    if not book.get("index.pck"):
        raise ValueError("Split and compress the page first")
    for name in required:
        if not (page / name).is_file() and not (page / (name + ".br")).is_file():
            raise ValueError("Missing " + name)
    target.parent.mkdir(parents=True, exist_ok=True)
    stage = target.with_suffix(target.suffix + ".part")
    with ZipFile(stage, "w", compression=ZIP_STORED, allowZip64=True) as archive:
        for file in sorted(page.rglob("*")):
            name = file.relative_to(page)
            if file.is_symlink() or any(s.startswith(".") for s in name.parts):
                continue
            if not file.is_file():
                continue
            if (
                name.as_posix() != "index.html"
                and file.with_name(file.name + ".br").exists()
            ):
                continue
            archive.write(file, PREFIX + "game/" + name.as_posix())
        for module in ["serve.mjs", "publish.mjs"]:
            archive.write(ROOT / "atum/tools/play/web" / module, PREFIX + module)
        for name, file in {
            "Game sources.md": ROOT / "CREDITS.md",
            "Trip guide sources.md": ROOT / "web/guide/SOURCES.md",
            "Survey sources.md": ROOT.parents[1] / "DATA.md",
            "Geography/relief.json": ROOT / "sources/through/relief/record.json",
            "Geography/imagery.json": ROOT / "sources/through/imagery.json",
            "Geography/readings.json": ROOT / "sources/through/readings/record.json",
            "Geography/withheld.json": ROOT / "sources/through/withheld/record.json",
            "Geography/lane_counts.json": ROOT / "sources/through/lane_counts.json",
            "Geography/lane_ways.bin": ROOT / "sources/through/lane_ways.bin",
            "Geography/marin_elevation.json": ROOT / "sources/stretches/sf_gate/marin_elevation.json",
            "Engine license": ROOT / "atum/LICENSE",
            "Engine sources.md": ROOT / "atum/SOURCES.md",
            "Godot.txt": notices / "Godot.txt",
            "Godot-third-party.json": notices / "Godot-third-party.json",
        }.items():
            archive.write(file, PREFIX + "Credits/" + name)
        game = ROOT / "game"
        for file in sorted(game.rglob("*")):
            if file.name in {"CREDITS.md", "LICENSE"} and file.is_file():
                archive.write(
                    file, PREFIX + "Credits/" + file.relative_to(game).as_posix()
                )
        add_bytes(archive, "Play California.command", LAUNCHER, 0o755)
        add_bytes(archive, "start.mjs", START)
        add_bytes(archive, "Read me.txt", NOTES)
    with ZipFile(stage) as archive:
        bad = archive.testzip()
        if bad:
            raise ValueError("CRC failure in " + bad)
        print(len(archive.namelist()), "files checked,", stage.stat().st_size, "bytes")
    stage.replace(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("page", type=Path)
    parser.add_argument("zip", type=Path)
    parser.add_argument(
        "--notices", type=Path, required=True, help="Folder written by story_notices.gd"
    )
    args = parser.parse_args()
    pack(args.page, args.zip, args.notices)
