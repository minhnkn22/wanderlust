cd ~/Wanderlust-native/work/sm-streets
for q in "from=790&to=1330&late=1040" "from=1230&to=1730" "from=1230&to=1730"; do echo "== $q"; uptime | sed 's/.*load/load/'; sh web_drive.sh "$q&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels" | cut -c1-700; done
