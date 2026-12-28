#!/bin/sh
# The laser points of the bridge and its south shore, cut to the box at once: fifteen slices of 0.002 degrees
# of latitude, 64 million points, 590 MB in WORK/pts. No raw tile is kept.
#   ATUM=<Atum World> WORK=<scratch> sh fetch.sh
set -e
mkdir -p "$WORK/pts"
i=0
while [ $i -lt 15 ]; do
  south=$(python3 -c "print(round(37.8050 + 0.002 * $i, 4))"); north=$(python3 -c "print(round(37.8070 + 0.002 * $i, 4))")
  [ -f "$WORK/pts/s$i.npz" ] || python3 "$ATUM/tools/measuring/lidar.py" https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_SanFrancisco_1_B23 "$WORK/pts/s$i.npz" --box -122.4815 "$south" -122.4745 "$north"
  i=$((i + 1))
done
