cd ~/Wanderlust-native/work/sm-streets; H=~/Wanderlust-native/tools/heavy.sh
$H sh web_build.sh | grep "ERROR" | grep -v "older\|story.gd\|Older\|imported"
cp spy2.js page/; cp page/index.html page/index.keep.html; sed 's#<head>#<head><script src="spy2.js"></script>#' page/index.keep.html > page/index.html
$H sh web_drive.sh "from=850&to=1700" --no-sandbox --js-flags=--trace-gc > trace.txt; cp chrome.log trace.log
cp page/index.keep.html page/index.html
$H sh web_drive.sh "from=0&to=850&whole=0" > nowhole.txt
