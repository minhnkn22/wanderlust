cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | grep -iE "homes_6|carried|index.pck" | tail -4
sh web_drive.sh "views=2160,2160c,2240,2240c,2300,2300c,2360,2360c,2440,2440c,2510,2510c&air=.06,0" 2>&1 | grep -iE "[0-9]c*: .*MB|SCRIPT" | cut -c1-200
mkdir -p ../sm-homes/web_6; for k in 2160 2240 2300 2360 2440 2510; do cp shots/web/$k.jpg shots/web/${k}c.jpg ../sm-homes/web_6/; done
for q in "from=1550&to=2560" "from=1550&to=2560"; do echo "== $q"; uptime | sed 's/.*load/load/'; sh web_drive.sh "$q&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels" | cut -c1-900; done
