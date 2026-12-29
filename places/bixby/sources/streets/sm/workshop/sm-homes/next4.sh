cd ~/Wanderlust-native/work/sm-homes; sh all.sh 1 2 3 4 | grep -E "stand as|have less"
sh chrome6.sh 4 1230 1730 1300 1330 1350 1400 1440 1500 1520 1560 1590 1620 1680
cd ../sm-streets; echo "== warm"; sh web_drive.sh "from=850&to=1400&late=1040&speed=11.2" 2>&1 | grep -E "frames|longest|parcels" | cut -c1-900
