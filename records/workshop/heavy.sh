#!/bin/sh
# One heavy job at a time on this 8 GB Mac, whoever starts it: heavy.sh COMMAND...
# Waits for its turn (macOS lockf), then until a quarter of the memory is free, at most three minutes.
# Not begun with less than 2.5 GB of disk free: a build that runs full stops everybody (29 December).
# A job is ended after 40 minutes, so that one that hangs does not hold everybody up: HEAVY_LIMIT=seconds for longer ones.
if [ -n "$HEAVY" ]; then exec "$@"; fi
export HEAVY=1
exec lockf -k /tmp/wanderlust-heavy.lock sh -c '
i=0; while [ "$(memory_pressure | sed -n "s/.*free percentage: \([0-9]*\)%.*/\1/p")" -lt 25 ] && [ $i -lt 36 ]; do sleep 5; i=$((i+1)); done
if [ "$(df -m /System/Volumes/Data | tail -1 | awk "{print \$4}")" -lt 2500 ]; then echo "heavy.sh: less than 2.5 GB of disk free, not begun" >&2; exit 75; fi
exec timeout -k 10 "${HEAVY_LIMIT:-2400}" "$@"' heavy "$@"
