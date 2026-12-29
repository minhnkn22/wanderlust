cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | grep -iE "error|sections|homes" | tail -8
F='frames|most|from |steps|longest|parcels|phys_footprint|gpu|error|SCRIPT'
sh web_drive.sh "views=100c,430c,620,620c,780c&air=.06,0" 2>&1 | grep -iE "$F|MB" | cut -c1-260; mkdir -p ../sm-homes/web23; cp shots/web/*.jpg ../sm-homes/web23/
cp page/programs.json programs.keep.json
echo "== drive"; sh web_drive.sh "from=0&to=900&late=40&speed=11.2" 2>&1 | grep -E "$F" | cut -c1-900
