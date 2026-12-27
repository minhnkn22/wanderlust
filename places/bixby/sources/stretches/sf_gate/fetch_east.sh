#!/bin/sh
# The shore east of the bridge, where Marine Drive and Long Avenue run: four pieces, each laid into the grid and deleted at once.
#   ATUM=<Atum World> WORK=<scratch> sh fetch_east.sh
set -e
set -o pipefail 2>/dev/null || true
H=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$WORK/east"
for i in 0 1 2 3; do
  south=$(python3 -c "print(round(37.8045 + 0.002 * $i, 4))"); north=$(python3 -c "print(round(37.8065 + 0.002 * $i, 4))")
  f="$WORK/east/e$i.npz"
  python3 "$ATUM/tools/measuring/lidar.py" https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_SanFrancisco_1_B23 "$f" --box -122.4745 "$south" -122.4672 "$north"
  python3 -I "$H/grid.py" "$WORK" "$f"
  /bin/rm "$f"
  [ "$(df -m "$WORK" | tail -1 | awk '{print $4}')" -gt 1500 ] || { echo "less than 1.5 GB free: stopped"; exit 1; }
done
