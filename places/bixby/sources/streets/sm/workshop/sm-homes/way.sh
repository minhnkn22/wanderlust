# way.sh OUT: the whole way from Dewey Street to the café in Chrome, from the driver's seat at 25 mph, then a picture each 100 m (NOBUILD=1: the page as it is)
cd ~/Wanderlust-native/work/sm-streets; mkdir -p ../sm-homes/$1
[ -z "$NOBUILD" ] && sh web_build.sh 2>&1 | grep -iE "homes_6|carried|index.pck"
for r in 0,1100 1100,2300 2300,3400; do V=$(python3 -c "a,b=$r; print(','.join(f'{s}' for s in range(a+(a==0)*20,b,100)))"); sh web_drive.sh "views=$V&air=.06,0" 2>&1 | grep -E "SCRIPT|ERR" | head -3; for k in $(echo $V | tr , ' '); do cp shots/web/$(printf %04d $k).jpg ../sm-homes/$1/; done; done
sh web_drive.sh "from=0&to=3400&speed=11.2" 2>&1 | grep -E "frames|most|longest|parcels|from " | cut -c1-1200
