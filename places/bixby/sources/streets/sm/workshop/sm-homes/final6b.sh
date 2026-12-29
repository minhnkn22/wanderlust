cd ~/Wanderlust-native/work/sm-homes; sh cycle.sh > cycle6e.out 2>&1
cd ../sm-streets; sh web_build.sh 2>&1 | grep -iE "homes_6|carried|index.pck"
sh web_drive.sh "views=835,1500,1660,2000,2160,2160c,2240,2240c,2300,2300c,2360,2360c,2440,2440c,2510,2510c,3000&air=.06,0" 2>&1 | grep -E "SCRIPT|TIMEOUT"
mkdir -p ../sm-homes/web_6; for k in 0835 1500 1660 2000 2160 2160c 2240 2240c 2300 2300c 2360 2360c 2440 2440c 2510 2510c 3000; do cp shots/web/$k.jpg ../sm-homes/web_6/; done
