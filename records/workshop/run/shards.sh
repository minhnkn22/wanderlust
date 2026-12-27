# Native suite in four parts: shards.sh PROJECT
# On 24 December 2026 a runaway test took 11 GB in each of the four parts and the computer restarted. So the parts are stopped when memory runs out.
cd ~/wanderlust; . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT NODE_OPTIONS=--max-old-space-size=1500; P=$1; L=~/Wanderlust-native/work/logs; mkdir -p $L
tree() { for c in $(pgrep -P $1); do tree $c; echo $c; done; }
pids=""
for i in 1 2 3 4; do (node godot/check.mjs $P --shard $i/4 > $L/sh$i.log 2>&1; echo "shard $i $?") & pids="$pids $!"; done
( low=0; while sleep 1; do
  free=$(memory_pressure -Q | sed -n 's/.*percentage: \([0-9]*\)%.*/\1/p'); [ "${free:-100}" -lt 7 ] && low=$((low+1)) || low=0
  [ $low -ge 3 ] && { echo "STOPPED: $free% of memory free"; for p in $pids; do kill -9 $(tree $p) 2>/dev/null; done; break; }
done ) & guard=$!
wait $pids; kill $guard 2>/dev/null
grep -h "Failed:\|ERROR:" $L/sh?.log | sort | uniq -c | head -20
