"""Compare captured images, without modifying the frames. Uses the lab's Pillow."""
import json
import argparse
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

RUNS = Path(__file__).resolve().parents[2] / 'records/runs'
BASE = RUNS / 'engines/visual-parity/baseline'
# Fixed regions in the 1280 x 720 frame. Avoid animated people and the display.
DRIVER = '15444-14-normal-driver'
CAFE = '15444-14-normal-walk'
# The original cabin box includes windshield and asphalt. Keep it for continuity,
# but measure surfaces separately so a brighter road cannot hide crushed trim.
INTERIOR = {
    'cabin': (10, 490, 475, 659),
    'road': (15, 390, 280, 445),
    'visor': (230, 22, 415, 84),
    'wheel': (35, 541, 278, 608),
    'door': (965, 570, 1210, 670),
}
REGIONS = {
    DRIVER: {'slope': (1040, 220, 1270, 395), **INTERIOR},
    CAFE: {'canopy': (190, 8, 1070, 87), 'paving': (110, 520, 495, 700)},
    DRIVER.replace('-14-', '-21-'): INTERIOR,
    CAFE.replace('-14-', '-21-'): {'canopy': (190, 8, 1070, 87), 'paving': (110, 520, 495, 700)},
    'carbon': {'rock': (0, 230, 195, 485), 'sand': (988, 435, 1235, 670)},
    'pier': {'ridge': (20, 15, 447, 134), 'water': (40, 216, 460, 501)},
}


def frame(path, native=True):
    with Image.open(path) as image:
        if native and image.size != (1280, 720):
            raise ValueError(f"Unexpected size in {path}: {image.size}")
        if max(ImageStat.Stat(image.convert('RGB')).stddev) < 1:
            raise ValueError(f"Blank or flat capture: {path}")
        return image.convert('RGB').resize((1280, 720), Image.Resampling.BILINEAR)


def stats(image):
    luma = image.convert('L')
    histogram = luma.histogram()
    n = sum(histogram)
    return dict(mean=round(ImageStat.Stat(luma).mean[0], 2),
                contrast=round(ImageStat.Stat(luma).stddev[0], 2),
                near_black_pct=round(100 * sum(histogram[:9]) / n, 2),
                near_white_pct=round(100 * sum(histogram[247:]) / n, 2))


# Additional fixed boxes for the cabin pass. Opt in to keep prior reports reproducible.
CABIN_DETAIL = dict(dash=(60, 485, 260, 518), liner=(465, 60, 604, 95),
                    pillar=(744, 337, 775, 355), hand=(326, 654, 358, 699),
                    strip=(683, 517, 781, 549))


# Keep the existing broad boxes. Narrower samples separate the near ridge
# from bright buildings and the distant headland from open sky.
COAST_DETAIL = {
    'pier': dict(near_slope=(215, 18, 427, 68), headland=(760, 98, 898, 129),
                 jetty=(719, 204, 927, 222), jetty_face=(1070, 219, 1160, 232)),
    'carbon': dict(headland=(869, 167, 946, 199), rock_face=(24, 277, 138, 380)),
}


def compare(folder, baseline=BASE, cabin=False, coast=False):
    previous = json.loads((baseline / 'metrics.json').read_text())
    candidate = json.loads((folder / 'metrics.json').read_text())
    if candidate.keys() != previous.keys():
        raise ValueError('Expected the same 15 camera IDs as the native baseline')
    result = {}
    for name, ref in previous.items():
        now = candidate[name]
        for field in ('camera', 'fov'):
            if ref[field] != now[field]:
                raise ValueError(f"{name}: {field} changed")
        new = frame(folder / (name + '.webp'))
        row = result[name] = {key + '_delta': now[key] - ref[key] for key in ('calls', 'primitives')}
        if name not in REGIONS:
            continue
        source = 'malibu-shore' if name in ('carbon', 'pier') else 'malibu/roadside'
        web = frame(RUNS / source / 'after' / (name + '.webp'), False)
        old = frame(baseline / (name + '.webp'))
        # Compare broad color and tone, reducing sensitivity to subpixel edges.
        small = [im.resize((80, 45), Image.Resampling.BOX) for im in (web, old, new)]
        row['rgb_mae_vs_browser'] = [round(sum(ImageStat.Stat(
            ImageChops.difference(small[0], im)).mean) / 3, 2) for im in small[1:]]
        regions = REGIONS[name]
        if cabin and name.endswith('-driver'):
            regions = {**regions, **CABIN_DETAIL}
        if coast and name in COAST_DETAIL:
            regions = {**regions, **COAST_DETAIL[name]}
        for label, box in regions.items():
            row[label] = {key: stats(im.crop(box)) for key, im in
                          zip(('browser', 'baseline', 'candidate'), (web, old, new))}
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--baseline', type=Path, default=BASE)
    parser.add_argument('--cabin', action='store_true', help='Measure additional driver trim regions')
    parser.add_argument('--coast', action='store_true', help='Measure rocky shore and distant slopes')
    args = parser.parse_args()
    print(json.dumps(compare(args.folder, args.baseline, args.cabin, args.coast), indent=2))
