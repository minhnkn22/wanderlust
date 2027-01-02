"""Makes the opening film of the page out of the pictures that tools/film.gd took of the game.

    python3 tools/film.py PICTURES --music sunset_plains.wav [--crf 28]
    python3 tools/film.py PICTURES --only point [--crf 25]        # one shot taken again, laid over its own place in the film that is there

PICTURES holds a folder for each shot of film_shots.json. Written are web/film/film.mp4, poster.webp and film.json, which tells
film.js when each line of sources/words/words.json comes. Each shot melts into the next. `grade` of a shot, 0 to 1, is how much of the
lift in the dark parts and the glow in the bright ones it gets, `warm` how golden its sky is. Needs ffmpeg and cwebp.
"""
import argparse
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
BIXBY = HERE.parent
MELT = 0.7  # Seconds of one shot over the next.
TITLE = 4.4  # The name has the first seconds to itself.
FULL = ((0, 0.01), (0.06, 0.085), (0.2, 0.25), (0.45, 0.545), (0.70, 0.79), (0.80, 0.88), (0.86, 0.96))


def look(much: float, warm: float) -> str:
    """Whites of the game's picture end at 0.86: they come near white here. Dark parts open up, the brightest glow a little, and a low sun's sky, which is
    plain white by then, turns to gold."""
    curve = " ".join(f"{x}/{min(1, x / 0.86 * 0.96) * (1 - much) + y * much:.4f}" for x, y in FULL)
    gold = f"curves=blue='0/0 0.55/0.55 1/{1 - warm:.3f}':green='0/0 0.6/0.6 1/{1 - warm * 0.35:.3f}'," if warm else ""
    return (f"format=gbrp,curves=all='{curve}',{gold}split[a{{n}}][b{{n}}];[b{{n}}]curves=all='0/0 0.7/0 1/1',gblur=sigma=30:steps=2[c{{n}}];"
            f"[a{{n}}][c{{n}}]blend=all_mode=screen:all_opacity={0.3 * much:.3f},eq=saturation=1.04")


def over(args, shot: dict, fps: int) -> None:
    """The new pictures melt in and out where the old ones did. Sound, words and times stay as they are."""
    film, new = args.out / "film.mp4", args.out / "film.new.mp4"
    row = next(row for row in json.loads((args.out / "film.json").read_text())["shots"] if row["id"] == shot["id"])
    folder = args.pictures / shot["id"]
    secs = row["secs"] + MELT
    if len(list(folder.glob("*.jpg"))) < round(secs * fps): raise SystemExit(f"{shot['id']}: {round(secs * fps)} pictures wanted")
    grade = look(shot.get("grade", 0.6), shot.get("warm", 0.0)).replace("{n}", "0")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(film), "-framerate", str(fps), "-t", f"{secs:.3f}", "-i", str(folder / "%04d.jpg"), "-filter_complex",
                    f"[1]{grade},hqdn3d=2:1.5:4:4,scale=1280:-2:flags=lanczos,format=yuva420p,fade=in:st=0:d={MELT}:alpha=1,fade=out:st={secs - MELT:.3f}:d={MELT}:alpha=1,setpts=PTS+{row['at']}/TB[new];"
                    "[0:v][new]overlay=eof_action=pass,format=yuv420p[film]", "-map", "[film]", "-map", "0:a", "-c:a", "copy",
                    "-c:v", "libx264", "-preset", "medium", "-crf", args.crf, "-profile:v", "high", "-g", "60", "-movflags", "+faststart", str(new)], check=True)
    new.replace(film)
    print(f"{film.stat().st_size / 1e6:.1f} MB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pictures", type=Path)
    parser.add_argument("--music", type=Path)
    parser.add_argument("--only", help="the shot that was taken again")
    parser.add_argument("--crf", default="28")
    parser.add_argument("--again", action="store_true", help="the film is there: only its words and its poster")
    parser.add_argument("--out", type=Path, default=BIXBY / "web/film")
    args = parser.parse_args()

    plan = json.loads((HERE / "film_shots.json").read_text())
    words = json.loads((BIXBY / "sources/words/words.json").read_text())["film"]
    text = {row["id"]: row["text"] for row in words["lines"]}
    fps = plan["fps"]
    if args.only:
        over(args, next(shot for shot in plan["shots"] if shot["id"] == args.only), fps)
        return
    if not args.music: parser.error("--music is wanted")
    inputs, filters, rows, at, last = [], [], [], 0.0, None
    for n, shot in enumerate(plan["shots"]):
        folder = args.pictures / shot["id"]
        count = len(list(folder.glob("*.jpg")))
        if count < shot["secs"] * fps:
            raise SystemExit(f"{shot['id']}: {count} pictures, {shot['secs'] * fps:.0f} wanted")
        secs = count / fps
        inputs += ["-framerate", str(fps), "-i", str(folder / "%04d.jpg")]
        filters.append(f"[{n}]{look(shot.get('grade', 0.6), shot.get('warm', 0.0)).replace('{n}', str(n))},format=yuv420p,settb=1/{fps},setpts=N[s{n}]")
        if last is not None:
            filters.append(f"[{last}][s{n}]xfade=transition=fade:duration={MELT}:offset={at:.3f}[m{n}]")
        last = f"m{n}" if last is not None else f"s{n}"
        rows.append({"id": shot["id"], "at": round(at, 2), "secs": round(secs - (MELT if n + 1 < len(plan["shots"]) else 0), 2), "text": text[shot["id"]]})
        at += secs - MELT
    whole = at + MELT
    filters.append(f"[{last}]fade=in:0:{fps},hqdn3d=2:1.5:4:4,scale=1280:-2:flags=lanczos,format=yuv420p[film]")  # Leaves that flicker cost five times as much as they show.
    music = len(plan["shots"])
    filters.append(f"[{music}:a]atrim=0:{whole},afade=in:0:d=2.5,afade=out:st={whole - 5:.2f}:d=5,loudnorm=I=-19:TP=-2:LRA=9,aresample=48000[sound]")
    args.out.mkdir(parents=True, exist_ok=True)
    film = args.out / "film.mp4"
    if not args.again: subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-i", str(args.music), "-filter_complex", ";".join(filters), "-map", "[film]", "-map", "[sound]",
                    "-c:v", "libx264", "-preset", "medium", "-crf", args.crf, "-profile:v", "high", "-pix_fmt", "yuv420p", "-g", "60", "-c:a", "aac", "-b:a", "128k",
                    "-t", f"{whole:.3f}", "-movflags", "+faststart", str(film)], check=True)
    poster = next(row for row in rows if row["id"] == "sunset")
    still = args.out / "poster.png"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(poster["at"] + 6), "-i", str(film), "-frames:v", "1", str(still)], check=True)
    subprocess.run(["cwebp", "-quiet", "-q", "78", str(still), "-o", str(args.out / "poster.webp")], check=True)
    still.unlink()
    said = {"film": "film.mp4", "title": words["title"], "title_secs": TITLE, "shots": rows, **{key: words[key] for key in ("skip", "start", "loading", "sound", "again")}}
    (args.out / "film.json").write_text(json.dumps(said, indent=1, ensure_ascii=False) + "\n")
    print(f"{film.stat().st_size / 1e6:.1f} MB, {whole:.1f} s")


if __name__ == "__main__":
    main()
