"""python3 clicks.py TAPE.wav [FROM_SECOND]: where a recording breaks off, comes back or jumps, which one hears as a click.

A click is a step that the sound around it does not explain: the second difference of one sample against the usual one of the 20 ms about it.
A hole is a stretch of exact silence between two sounds: the mixer came too late (web/bridge.js)."""
import sys, wave
import numpy as np

with wave.open(sys.argv[1]) as f: rate, x = f.getframerate(), np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(float) / 32768
start = int(float(sys.argv[2]) * rate) if len(sys.argv) > 2 else int(np.argmax(np.abs(x) > 1e-3))
x = x[start:]
bend = np.abs(np.diff(x, 2, prepend=0, append=0)[: len(x)])
wide = int(rate * 0.02)
usual = np.sqrt(np.convolve(bend**2, np.ones(wide) / wide, "same") - bend**2 / wide)
jumps = np.flatnonzero((bend > 9 * usual) & (bend > 0.004))
clicks = [int(j) for i, j in enumerate(jumps) if i == 0 or j - jumps[i - 1] > rate * 0.004]
still = np.concatenate([[0], (np.abs(x) < 0.6 / 32768).astype(int), [0]])
on, off = np.flatnonzero(np.diff(still) == 1), np.flatnonzero(np.diff(still) == -1)
holes = [(a, b) for a, b in zip(on, off) if 64 <= b - a < rate and a > rate * 0.05]
seconds = len(x) / rate
print(f"{seconds:.0f} s, loudness {np.sqrt((x**2).mean()):.4f}: {len(clicks)} clicks, {len(holes)} holes of together {sum(b - a for a, b in holes) / rate * 1000:.0f} ms")
print("clicks at", " ".join(f"{(c + start) / rate:.2f}" for c in clicks[:60]))
print("holes at", " ".join(f"{(a + start) / rate:.2f}+{(b - a) / rate * 1000:.0f}ms" for a, b in holes[:60]))
sys.exit(1 if clicks or holes else 0)
