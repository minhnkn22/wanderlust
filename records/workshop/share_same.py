"""share_same.py FROM TO...: files of 256 KB and more that are the same, byte for byte, in FROM and TO take room once (APFS clones).
Each stays a file of its own: whoever changes one does not change the other. Times and rights are kept. Skips what changed within a minute."""
import ctypes, filecmp, os, sys, time
libc = ctypes.CDLL(None, use_errno=True)
base, saved, n = sys.argv[1], 0, 0
for other in sys.argv[2:]:
    for top in ("places/bixby/game", "places/bixby/sources", "godot"):
        for d, _, files in os.walk(os.path.join(base, top)):
            for f in files:
                a = os.path.join(d, f); b = os.path.join(other, os.path.relpath(a, base))
                try:
                    x, y = os.lstat(a), os.lstat(b)
                    if x.st_size < 262144 or x.st_size != y.st_size or not os.path.isfile(b) or os.path.islink(b) or time.time() - y.st_mtime < 60: continue
                    if not filecmp.cmp(a, b, False): continue
                    t = b + ".sharing"
                    if libc.clonefile(a.encode(), t.encode(), 0): continue
                    os.chmod(t, y.st_mode); os.utime(t, ns=(y.st_atime_ns, y.st_mtime_ns)); os.replace(t, b)
                    saved += x.st_size; n += 1
                except FileNotFoundError: pass
print(n, "files,", saved // 1000000, "MB shared")
