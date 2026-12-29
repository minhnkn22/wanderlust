cd ~/Wanderlust-native/work/sm-streets; H=~/Wanderlust-native/tools/heavy.sh
$H sh web_build.sh | grep "ERROR" | grep -v "older\|story.gd\|Older\|imported" > build6.log
rm -f d6_*.txt; for q in "from=0&to=850" "from=850&to=1700" "from=1700&to=2500" "from=2500&to=3270" "from=0&to=850&things=0" "from=850&to=1700&things=0" "views=60,250,500,750,1000,1250,1500,1750,2000,2250,2500,2750,3000,3250"; do $H sh web_drive.sh "$q" > "d6_$(echo $q | tr '&=,' '___' | cut -c1-40).txt"; done
sh chain5.sh > chain6.log 2>&1
