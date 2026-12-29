cd ~/Wanderlust-native/work/sm-streets
for q in "from=1050&to=1500" "from=1050&to=1500"; do echo "== $q"; uptime | sed 's/.*load/load/'; sh web_drive.sh "$q&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels" | cut -c1-900; done
sh web_drive.sh "views=1800,1800c,1880,1880c,2040,2040c&air=.06,0" 2>&1 | grep -E "[0-9]: .*MB|SCRIPT" | cut -c1-200
for k in 1800 1880 2040; do cp shots/web/$k.jpg shots/web/${k}c.jpg ../sm-homes/web_5/; done
