cd ~/Wanderlust-native/work/sm-streets
for q in "from=1280&to=2160" "from=1280&to=2160" "from=1660&to=2160&late=1700"; do echo "== $q"; uptime | sed 's/.*load/load/'; sh web_drive.sh "$q&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels|from " | cut -c1-900; done
