cd ~/Wanderlust-native/work/sm-homes
sh cycle.sh > cycle7b.out 2>&1
sh see7.sh see_d 2480 2520 2540:15 2550:-20 2560:20 2620:-20 2780:-15 3320:15 3300:25 > see_d.out 2>&1
cd ../sm-streets; sh web_build.sh 2>&1 | grep -iE "homes_7|carried|index.pck|ERR"
V=1660,1700,1775,2160,2500,2540,2600,2600c,2650,2650c,2740,3110,3150c,3150,3240,3330,3330c
sh web_drive.sh "views=$V&air=.06,0" 2>&1 | grep -E "SCRIPT|TIMEOUT"; mkdir -p ../sm-homes/web_7; for k in $(echo $V | tr , ' '); do f=$(printf %04d ${k%c}); case $k in *c) f=${f}c;; esac; cp shots/web/$f.jpg ../sm-homes/web_7/; done
sh ../sm-homes/drives.sh > ../sm-homes/drives7.out 2>&1
