"""Check both wings and the entrance against the built town and the primary school study.

    python3 tools/check_court.py [--frame /path/to/school-court.png]
"""
import argparse
from pathlib import Path

import numpy as np

from check_bay import HERE, project, read, tones
from check_tower import bays, packed


def check(game, fronts=None):
    data = game / "data"
    source = read(HERE / "research/court.json")
    court, = [r for r in read(data / "landmarks.json")["rows"] if r.get("building") == source["building"]]
    index, strips = packed(fronts or data / "finish/fronts")
    frame = source["camera"], source["size"]
    height = (court["height"] + .3 - 1.6) / 4
    main, left, right = court["traces"]
    total = 0
    for trace in (left, right, main):
        courses = [{"floors": 4, "palette": court["band"]}]
        if trace is main:
            courses = [{"floors": 1, "cells": main["entrance"], "palette": court["band"]},
                       {"floors": 3, "palette": court["band"]}]
        count, point, along, out, _, _, _ = bays(index, strips, trace, courses, -.3, height, "vinschool")
        total += count
    if total != 197: raise ValueError(f"Expected all three faces, found {total} cells")

    def at(x, h, d=0.):
        px, pz = point + x * along + d * out
        return [px, h, pz]

    length = np.linalg.norm(main["to"] - point)
    middle = length / 2
    # Evaluate the fit with the dimensions actually given to the game.
    roof, head = court["height"], court["head"]
    anchors = [at(x, roof) for x in (0., length)]
    anchors += [at(middle, roof - drop) for drop in (2, 4, 6, 8, 10, 12, 13)]
    anchors.append(at(middle, .12))
    col = court["columns"]
    for x in col["along"]:
        anchors.extend(at(x, h, col["out"]) for h in (.12, head - court["thick"]))
    anchors += [at(x, head, court["deep"]) for x in (0., length)]
    letters = court["letters"]
    anchors.append(at(middle + letters["shift"], head + .02 + letters["high"], court["deep"] - .2))
    marks = np.asarray(source["marks"], float)
    if not np.allclose(anchors, marks[:, 2:], atol=.01): raise ValueError("Entrance geometry moved")
    residual = project(*frame, anchors) - marks[:, :2]
    residual[np.isnan(marks[:, :2])] = 0
    error = np.linalg.norm(residual, axis=1)
    if (error > np.array(source["residual_px"]) + .2).any(): raise ValueError("Court camera or building moved")
    plan, = read(data / "green.json")["courts"]
    trees = np.array(plan["spots"])
    if trees.shape != (12, 2): raise ValueError("Expected twelve trees on the paving")
    feet = np.c_[trees[:, 0], np.full(len(trees), .12), trees[:, 1]]
    miss = np.linalg.norm(project(*frame, feet) - source["tree_feet"], axis=1)
    if miss.max() > .5: raise ValueError("A staked tree moved")
    # Same wall and columns through a second lens. Its farther pair of tree
    # pits played no part in either the second camera solve or the roof fit.
    second = read(HERE / "research/court_return.json")
    verify = second["camera"], second["size"]
    samples = second["marks"]
    ids = [int(k) for k in samples]
    r = project(*verify, np.asarray(anchors)[ids]) - np.asarray(list(samples.values()), float)
    r[np.isnan(np.asarray(list(samples.values()), float))] = 0.
    actual = np.linalg.norm(r, axis=1)
    if np.any(actual > np.array(list(second["residual_px"]["marks"].values())) + .2):
        raise ValueError("Rear wall or column shifted in the second school view")
    pits = project(*verify, feet)
    distances = [np.linalg.norm(pits[int(k)] - mark) for k, mark in second["trees"].items()]
    if np.any(distances > np.array(list(second["residual_px"]["trees"].values())) + .2):
        raise ValueError("Tree moved in the second school view")

    for image, row in enumerate((source, second)):
        middle_x = middle + letters["shift"]
        letter_edge = [at(middle_x + x, head + .02 + y, court["deep"] - .2)
                       for x in (-letters["span"] / 2, letters["span"] / 2)
                       for y in (0., letters["high"])]
        lip = at(middle, head - court["fascia"], court["deep"])
        uv = project(row["camera"], row["size"], letter_edge + [lip])
        section = second["section"]
        limits = np.r_[uv[:4].min(axis=0), uv[:4].max(axis=0)]
        if (abs(limits - section["sign boxes"][image]).max() > 5. or
                abs(uv[-1, 1] - section["fascia lower edge y"][image]) > 3.):
            raise ValueError("Letter bounds or fascia no longer fit the photographed edge")
    print(f"PASS second view, {len(ids)} anchors, median {np.median(actual):.2f} px, "
          f"four pits within {max(distances):.2f} px")
    if fronts is None:
        finish = data / "finish"
        poses = read(finish / "things.json")
        first, n = read(finish / "finish.json")["plants_at"][plan["kind"]]
        plants = np.fromfile(finish / "plants.bin", "<f4").reshape(-1, 5)[first:first + n]
        for what, rows in (("tree", plants), ("pit", poses["pit"]), ("stakes", poses["stakes"])):
            spots = np.asarray(rows)[:, [0, 2]]
            placed = np.linalg.norm(trees[:, None] - spots[None], axis=-1) < .006
            if not (placed.sum(axis=1) == 1).all():
                raise ValueError(f"Expected one {what} at each of twelve observed feet")
    print(f"PASS {total} cells, {len(error)} landmarks, median {np.median(error):.2f} px, 12 tree feet within {miss.max():.2f} px")
    return source


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    parser.add_argument("--frame", type=Path)
    parser.add_argument("--fronts", type=Path, help="A separate bake of the same walls")
    args = parser.parse_args()
    reference = check(args.game, args.fronts)
    if args.frame: tones(args.frame, reference)
