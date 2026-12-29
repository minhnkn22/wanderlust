#!/bin/sh
# there.sh NAME [more options]: the page on the MacBook played there, at its sharp screen; results /tmp/NAME_story.json and _road.json. Only while nobody uses it.
cd ~/Wanderlust-native/work/story || exit 1; n=$1; shift
idle=$(ssh -o BatchMode=yes MACBOOK 'ioreg -c IOHIDSystem | grep HIDIdleTime | head -1 | grep -o "[0-9]*$"'); [ "${idle:-0}" -gt "${IDLE_NS:-1800000000000}" ] || { echo "in use, not measured"; exit 1; }
for m in ${MODES:-story road}; do
  timeout -k 10 1500 node check_there.mjs --on MACBOOK --url http://localhost:8765/story/index.html --port 9342 --mode $m --dpr ${DPR:-2} "$@" > /tmp/${n}_$m.json 2>/tmp/${n}_$m.err
  tail -2 /tmp/${n}_$m.err
  python3 -c "
import json;d=json.load(open('/tmp/${n}_$m.json'));print('\n'.join(d['drives']));print(len(d['checks']),'checks',d['errors'],d['readyMs'],d['memory'],d['frames'],d['ahead'])"
done
