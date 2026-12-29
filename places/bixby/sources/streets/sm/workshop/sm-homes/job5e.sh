cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | grep -iE "homes_5|carried|index.pck" | tail -12
sh ../sm-homes/job5c.sh
