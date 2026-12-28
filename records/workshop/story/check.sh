#!/bin/sh
# check.sh WORKTREE: the page that is there, played through in Chrome (again.sh without building)
W=$HOME/Wanderlust-native/work/story; cd "$1" || exit 1
$HOME/Wanderlust-native/tools/heavy.sh node places/bixby/tools/story_browser_check.mjs --page "$W/page" --port 8031 --mode ${2:-story} --shots "$W/web" > "$W/check.json" 2> "$W/check.err"
echo "exit $?"; tail -3 "$W/check.err" | cut -c1-300
python3 -c "
import json;d=json.load(open('$W/check.json'));print('\n'.join(d.get('drives',[])));print(len(d['checks']),'checks, errors',d['errors'],[c['msg'] for c in d['checks'] if not c['ok']],d['memory'],d['frames'],d['readyMs'],d.get('ahead'))"
sh $W/sheet.sh
