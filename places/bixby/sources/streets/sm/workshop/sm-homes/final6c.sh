cd ~/Wanderlust-native/work/sm-homes; sh cycle.sh > cycle6f.out 2>&1; sh cafe.sh cafe_c > cafe_c.out 2>&1
cd ../sm-streets; sh web_build.sh 2>&1 | grep -iE "homes_6|carried|index.pck"
sh web_drive.sh "views=120,180,1660,1775,2160,2160c,2240,2440&air=.06,0" 2>&1 | grep -E "SCRIPT|TIMEOUT"; mkdir -p ../sm-homes/web_6b; for k in 0120 0180 1660 1775 2160 2160c 2240 2440; do cp shots/web/$k.jpg ../sm-homes/web_6b/; done
