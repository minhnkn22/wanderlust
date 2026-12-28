cd ~/Wanderlust-native/work/sm-streets; H=~/Wanderlust-native/tools/heavy.sh
while pgrep -f all6.sh >/dev/null; do sleep 5; done
$H sh web_build.sh | grep "ERROR" | grep -v "older\|story.gd\|Older\|imported" > build7.log
rm -f shots/web/*; $H sh web_drive.sh "views=0,155,405,655,905,1155,1405,1655,1905,2155,2405,2655,2905,3155" > d7_views.txt
cp spy2.js page/; cp page/index.html page/index.keep.html; sed 's#<head>#<head><script src="spy2.js"></script>#' page/index.keep.html > page/index.html
for k in 1 2; do $H sh web_drive.sh "from=0&to=850" > d7_0_$k.txt; grep -o "SPY2.*\", s" chrome.log > d7_spy_$k.txt; done
