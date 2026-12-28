cd ~/Wanderlust-native/work/sm-streets; H=~/Wanderlust-native/tools/heavy.sh
$H sh web_build.sh | grep "ERROR" | grep -v "older\|story.gd\|Older\|imported" > build8.log
rm -f shots/web/*; $H sh web_drive.sh "views=0,155,405,655,905,1155,1405,1655,1905,2155,2405,2655,2905,3155" > d8_views.txt
for r in "0 850" "850 1700" "1700 2500" "2500 3270"; do set -- $r; $H sh web_drive.sh "from=$1&to=$2" > d8_$1.txt; done
