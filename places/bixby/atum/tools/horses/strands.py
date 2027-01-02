"""Paints strands.png.bin (or strands.png with --plain): four strips of long
hairs side by side, root at the top. Alpha is the hair, red its shade from hair
to hair."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

W, H = 512, 512
DEFAULT_OUT = Path(__file__).parents[2] / "assets" / "horses" / "stock"


def main(out_dir=None, plain=False):
	g = np.random.default_rng(11)
	shade, cover = np.full((H, W), 0.5), np.zeros((H, W))
	y = np.arange(H) / (H - 1)
	cell = W // 4
	for c in range(4):
		for _ in range(130):
			x0 = 6 + g.random() * (cell - 12)
			pull = (0.5 - x0 / cell) * cell * (0.10 + 0.55 * g.random())
			x = c * cell + x0 + pull * y ** 1.6 + 2.5 * np.sin(y * (3 + 4 * g.random()) + g.random() * 6)
			end = 0.38 + 0.62 * g.random() ** 0.8
			thick = 1.5 + 1.3 * g.random()
			tone = np.clip(0.5 + g.normal() * 0.2, 0.05, 1)
			for dx in range(-3, 4):
				px = np.clip(np.round(x).astype(int) + dx, c * cell + 1, (c + 1) * cell - 2)
				a = np.clip(thick * (1 - 0.55 * y / end) - np.abs(px - x), 0, 1) * (y < end)
				r = np.arange(H)
				shade[r, px] = shade[r, px] * (1 - a) + tone * a
				cover[r, px] = np.maximum(cover[r, px], a)
	# Colour runs on under the clear parts, so that no fringe shows where it is made smaller.
	out = np.stack([shade * 255] * 3 + [cover * 255], -1).astype(np.uint8)
	dest = Path(out_dir) if out_dir else DEFAULT_OUT
	dest.mkdir(parents=True, exist_ok=True)
	name = "strands.png" if plain else "strands.png.bin"
	Image.fromarray(out).save(dest / name, format="PNG")
	return dest / name


if __name__ == "__main__":
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--out", default=None)
	parser.add_argument("--plain", action="store_true")
	args = parser.parse_args()
	print(main(args.out, args.plain))
