cd ~/Wanderlust-native/work/sm-streets; export LIMIT=170
for q in "from=0&to=1200" "from=1100&to=2300" "from=2200&to=3400"; do echo "== $q"; uptime | sed 's/.*load/load/'; sh web_drive.sh "$q&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels|TIMEOUT" | cut -c1-900; done
