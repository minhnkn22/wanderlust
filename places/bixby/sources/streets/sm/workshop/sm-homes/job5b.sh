cd ~/Wanderlust-native/work/sm-homes; sh count1.sh 342 350 358 366 374 382 390 398 406 414 422 > after5.txt; cat after5.txt
cd ../sm-streets; sh web_build.sh 2>&1 | grep -iE "error|sections|homes|carried|index.pck" | tail -12
sh web_drive.sh "views=1720,1720c,1800,1800c,1880,1880c,1960,1960c,2040,2040c,2120,2120c&air=.06,0" 2>&1 | grep -iE "MB|rror" | cut -c1-200
mkdir -p ../sm-homes/web_5; for k in 1720 1800 1880 1960 2040 2120; do cp shots/web/$k.jpg shots/web/${k}c.jpg ../sm-homes/web_5/; done
