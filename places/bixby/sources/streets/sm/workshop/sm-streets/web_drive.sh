# web_drive.sh [QUERY]: the page in Chrome, e.g. 'from=0&to=600'
D=$HOME/Wanderlust-native/work/dewey-room; W=$HOME/Wanderlust-native/work/sm-streets; Q=$1; [ $# -gt 0 ] && shift; U=$(mktemp -d)
node $D/webtest/serve.mjs $W/page $W/shots/web & S=$!
sleep 1
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=$U --no-first-run --use-angle=metal --enable-gpu --ignore-gpu-blocklist --hide-scrollbars --window-size=1280,720 "$@" --enable-logging=stderr "http://127.0.0.1:8791/?$Q" >$W/chrome.log 2>&1 & C=$!
wait $S; echo "query $Q"; for p in $(pgrep -f "user-data-dir=$U"); do t=$(ps -o command= -p $p | grep -oE -- "--type=(renderer|gpu-process)"); [ -n "$t" ] && echo "$t $(footprint -p $p 2>/dev/null | grep -iE "Footprint: |phys_footprint_peak" | tr -s " " | tr "\n" " " | cut -c1-200)"; done; kill $C; sleep 1; rm -rf $U; grep CONSOLE $W/chrome.log | grep -v "^$" | cut -c1-260 | sort | uniq -c | head -12
