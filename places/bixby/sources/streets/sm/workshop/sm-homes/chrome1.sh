cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | tail -14
sh web_drive.sh "views=200,200c,300c,500,500c,620,620c,780c&air=.2,.5" 2>&1 | tail -8
mkdir -p ../sm-homes/web2; cp shots/web/0[0-9][0-9]0*.jpg ../sm-homes/web2/
sh web_drive.sh "from=0&to=900&record=1" 2>&1 | tail -12
for f in shots/web/list* ; do ls -la $f; done
cp page/programs.json programs.keep.json
sh web_drive.sh "from=0&to=900" 2>&1 | tail -12
