"""Retain thin rectangular combination lamps in a traffic envelope."""
import numpy as np


def frame(row, housing, projection, depth):
    """A closed dark box with an equal-area luminous perimeter.

    Use eight points on the border so it crosses more pixel centres than a
    subpixel line parallel to the image edges. Keep the four extremities.
    """
    _, name, v, n, f, shade = row
    p = v[f].astype(float)
    low, high = p.min((0, 1)), p.max((0, 1))
    w, h, t = high - low
    if not (.10 < w < .18 and .14 < h < .26 and t < .025 and low[2] > 1.
            and (high[0] < -.25 if name == "turn-rl" else low[0] > .25)):
        raise ValueError(f"Check the rectangular rear lamp {name}")
    signed = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 2] / 2
    area = signed.sum()
    centre = (low + high) / 2
    inset = .5 * (high[:2] - low[:2]) - np.abs(p[:, :, :2] - centre[:2])
    if signed.min() < -1e-7 or not (.05 < area / (w*h) < .22) or inset.min(2).max() > .012:
        raise ValueError(f"Expected a thin luminous border at {name}")

    # The face sees more sky than the narrow gap behind it. Take the two
    # levels from this case in the close bake and interpolate on the walls.
    _, _, q, normals, _, light = housing
    local = ((np.abs(q[:, :2] - centre[:2]) < .5 * (high[:2] - low[:2]) + .004).all(1)
             & (q[:, 2] > high[2] - depth))
    samples = (light[local & (normals[:, 2] > .6)], light[local & (normals[:, 2] < .6)], shade[n[:, 2] > .6])
    if min(map(len, samples)) < 3:
        raise ValueError(f"Insufficient shade samples around {name}")
    face_light, side_light, lens_light = map(np.median, samples)

    # Spread eight points evenly around an ellipse spanning the same
    # rectangle. Solve 2b(s-2b) for the border b that emits the original
    # area when seen from the rear.
    cut_x, cut_y = .5 * (1. - np.sqrt(.5)) * np.array([w, h])
    s = w + h - cut_x - cut_y
    border = .25 * (s - np.sqrt(s*s - 4*area))

    def loop(b):
        x, y = w/2 - b, h/2 - b
        u, r = x - cut_x, y - cut_y
        return np.array([[0, -y, 0], [u, -r, 0], [x, 0, 0], [u, r, 0],
                         [0, y, 0], [-u, r, 0], [-x, 0, 0], [-u, -r, 0]])

    outer, inner = loop(0.), loop(border)
    front = np.array([[-1, -1, 0], [1, -1, 0], [1, 1, 0], [-1, 1, 0]]) * [w/2, h/2, 1.]
    back = front - [0., 0., depth]
    trim = [inner, back[::-1]]
    lamp = []
    for i in range(4):
        j, k = (i + 1) % 4, 2 * i
        # The middle of each side is shared by the case and the light.
        trim.extend([[back[i], back[j], outer[k]], [back[i], outer[k], front[i]],
                     [back[j], front[j], outer[k]], [outer[k], front[j], outer[k+1]],
                     [outer[k+1], front[j], outer[(k+2) % 8]]])
    for i in range(8):
        j = (i + 1) % 8
        lamp.append([outer[i], outer[j], inner[j], inner[i]])

    def mesh(finish, polygons):
        triangles = np.array([[q[0], q[i], q[i+1]] for q in polygons for i in range(1, len(q)-1)])
        a, b, c = triangles.transpose(1, 0, 2)
        normals = np.cross(b-a, c-a)
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        points = triangles.reshape(-1, 3) + [*centre[:2], high[2] + projection]
        faces = np.arange(len(points)).reshape(-1, 3)
        if finish == "trim":
            light = np.where(triangles.reshape(-1, 3)[:, 2] < 0., side_light, face_light)
        else:
            light = np.full(len(points), lens_light)
        return finish, points, np.repeat(normals, 3, axis=0), faces, light

    return [mesh("trim", trim), mesh(name, lamp)]


def rectangular(rows, *, projection, depth):
    """Turn the border into dark trim for wrapping, then supply a copy at each level."""
    if not (.0 < projection < .035 and projection + .025 < depth < .12):
        raise ValueError("Expected a shallow case with the border in front of the shell")
    lamps = [row for row in rows if row[1] in ("turn-rl", "turn-rr")]
    if sorted(row[:2] for row in lamps) != [("body", "turn-rl"), ("body", "turn-rr")]:
        raise ValueError("Expected two rear combination lamps")
    shell = [row for row in rows if row[1] not in ("turn-rl", "turn-rr")]
    slots = [i for i, row in enumerate(shell) if row[:2] == ("body", "trim")]
    if len(slots) != 1:
        raise ValueError("Expected a static trim surface around the rear lamps")
    slot = slots[0]
    image = [part for row in lamps for part in frame(row, shell[slot], projection, depth)]
    _, _, v, n, f, shade = shell[slot]
    for _, _, p, b, t, a in lamps:
        f = np.vstack([f, t + len(v)])
        v, n, shade = np.vstack([v, p]), np.vstack([n, b]), np.r_[shade, a]
    shell[slot] = ("body", "trim", v, n, f, shade)
    return shell, image
