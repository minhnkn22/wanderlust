"""Assemble named pieces with their original attributes. No snapping or blending at the middle plane."""
import numpy as np


class Heap(dict):
    """{(part, finish): [mesh, ...]}. Build the right side, `put` makes the left."""

    def put(s, part, finish, *meshes, mirror=True):
        for m in meshes:
            if m is None or not len(m[2]):
                continue
            m = tuple(np.asarray(q) for q in m)
            s.setdefault((part, finish), []).append(m)
            if mirror:
                other = lambda n: n[:-1] + "l" if n.endswith(("-fr", "-rr", "-r")) else n
                v, n, f, *t = m
                s.setdefault((other(part), other(finish)), []).append((v * [-1, 1, 1], n * [-1, 1, 1], f[:, ::-1], *t))
