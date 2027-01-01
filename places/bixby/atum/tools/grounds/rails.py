"""One low barrier along an open path, sampled at post centres.

Pass the posts to roadside/kit.gd and the boxes to streets/footing.gd.
Stop and start separate runs either side of an entrance. Coordinates are metres.
"""
import math


def rail(path, height, *, every, high, radius):
    """Posts of equal height on a ground function height(x, z). Even out the last short span."""
    if not 0 < 2 * radius < min(every, high) or not all(map(math.isfinite, (every, high, radius))):
        raise ValueError("the diameter must fit between posts and below their tops")
    if path.is_empty or path.is_ring or not path.is_simple or not 2 * radius < path.length:
        raise ValueError("use an open path longer than a post diameter")
    count = max(1, round(path.length / every))
    posts, boxes = [], []
    for i in range(count + 1):
        p = path.interpolate(i / count, normalized=True)
        at = [round(float(x), 4) for x in (p.x, height(p.x, p.y), p.y)]
        if not all(map(math.isfinite, at)):
            raise ValueError("a post has no ground")
        if posts:
            x, _, z = posts[-1]
            dx, dz = at[0] - x, at[2] - z
            length = math.hypot(dx, dz)
            if length <= 2 * radius:
                raise ValueError("two posts overlap at a bend")
            # Godot turns +X towards -Z. Cover the end posts as well as the cords.
            boxes.append([round(x + dx/2, 4), round(z + dz/2, 4), round(length/2 + radius, 5),
                          radius, round(-math.atan2(dz, dx), 6), high])
        posts.append(at)
    return {"posts": posts, "high": high, "radius": radius}, boxes
