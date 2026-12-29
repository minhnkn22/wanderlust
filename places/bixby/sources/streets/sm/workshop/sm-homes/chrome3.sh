export BIXBY=$HOME/Wanderlust-native/work/snap2; cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | grep -iE "error|sections|homes" | tail -8
F='frames|most|from |steps|longest|parcels|phys_footprint|gpu|error|SCRIPT'
echo "== with"; sh web_drive.sh "views=620,780" 2>&1 | grep -iE "$F|MB" | cut -c1-260
echo "== without"; sh web_drive.sh "views=620,780&late=99999" 2>&1 | grep -iE "$F|MB" | cut -c1-260
sh web_drive.sh "views=430c,500,620,620c,700c,780c&air=.06,0" >/dev/null 2>&1; mkdir -p ../sm-homes/web22; cp shots/web/0430c.jpg shots/web/0500.jpg shots/web/0620.jpg shots/web/0620c.jpg shots/web/0700c.jpg shots/web/0780c.jpg ../sm-homes/web22/
echo "== record"; sh web_drive.sh "from=0&to=900&late=40&speed=30&record=1" 2>&1 | grep -E "$F" | cut -c1-900
cp page/programs.json programs.keep.json
echo "== drive"; sh web_drive.sh "from=0&to=900&late=40&speed=11.2" 2>&1 | grep -E "$F" | cut -c1-900
