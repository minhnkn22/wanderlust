"""Preserve small clear lamp covers and the reflections down curved fairings."""
import numpy as np

from . import pack
from .shapes import face, grid


def ends(groups):
    """Front and rear extents in metres, using only vertices on drawn faces.

    Measure one part at a time. Expanding every triangle into a list of
    corners kept two large copies of the scooter alive through packing.
    """
    low = np.full(3, np.inf)
    high = -low
    for pieces in groups.values():
        for v, _, faces, *_ in pieces:
            if not len(faces):
                continue
            used = np.zeros(len(v), dtype=bool)
            used[faces] = True
            p = v[used]
            low = np.minimum(low, p.min(0))
            high = np.maximum(high, p.max(0))
    if not np.isfinite([low, high]).all():
        raise ValueError("Missing or non-finite scooter geometry")
    print("reaches", low.round(4), high.round(4), "length", round(float(high[2]-low[2]), 4))
    return [round(float(-low[2]), 3), round(float(high[2]), 3)]


def fairings(groups, turn, finishes=("paint",)):
    """Options for pack.write on fitted scooters.

    A scooter's cowl is close to the rider and small enough for a large
    change in reflection over a millimetre. Weight the fitted directions,
    and keep them at bends even on narrow triangles beside a moulding.
    Lamp covers have very few rows across a lens. Keep the whole surface
    over the projector and light guides, including the moving handlebar.
    """
    covers = [piece for (_, finish), pieces in groups.items() if finish == "lens" for piece in pieces]
    if not covers:
        raise ValueError("Missing lamp covers")
    return dict(turn={**turn, **dict.fromkeys(finishes, .12)},
                rounded=("seat", "chrome", *finishes),
                held={"lens": pack.join(covers)[0]})


def crown(points, wheel):
    """Recover the ellipse of an unthinned tyre from twowheel.tyre.

    At depth d below the middle of the crown the lateral coordinate
    satisfies x² = 2d·a²/b − d²·a²/b². Use only the curved tread, and
    reject any shape that cannot be described by the two semiaxes.
    """
    p = np.asarray(points, float) - wheel["pivot"]
    x = p[:, 0]
    d = wheel["radius"] - np.linalg.norm(p[:, 1:], axis=1)
    band = d < .25 * np.ptp(x)
    A = np.stack((2*d, -d*d), axis=1)[band]
    u, v = np.linalg.lstsq(A, x[band]**2, rcond=None)[0]
    if not (u > 0 and v > 0):
        raise ValueError("Expected a rounded motorcycle tread")
    a, b = u/np.sqrt(v), u/v
    error = np.hypot(x[band]/a, 1 - d[band]/b) - 1
    if not (.01 < a < .15 and .01 < b < wheel["radius"] and np.max(np.abs(error)) < .002):
        raise ValueError("Tread does not fit an ellipse")
    return [round(float(a), 6), round(float(b), 6)]


def tread(groups, parts):
    """Supply the two contact profiles to the fleet, in metres."""
    for key, wheel in parts.items():
        if wheel["role"] == "wheel":
            wheel["crown"] = crown(pack.join(groups[key, "rubber"])[0], wheel)


def mudguard(hub, span, half_width, crown, lip):
    """Rear blade round the wheel axis, with a fourth-order fall to the lips."""
    a = np.radians(np.linspace(*span, 18))[:, None]
    x = np.linspace(-1., 1., 11)
    radius = crown - (crown - lip)*x**4
    points = np.stack([np.broadcast_to(half_width*x, (len(a), len(x))),
                       hub[1] + radius*np.sin(a), hub[2] + radius*np.cos(a)], axis=-1)
    return face(grid(points), (0, .9, .2))
