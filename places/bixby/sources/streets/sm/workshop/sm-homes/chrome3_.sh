cd ~/Wanderlust-native/work/sm-streets
sh web_build.sh 2>&1 | grep -iE "error|sections|pck|parts" | tail -8
sh web_drive.sh "views=620c,780c,950c,1050,1150c,1250c,1330c,1480c,1570,1650c,1750c,1850c,2000c,2100c,2250c,2330,2400c,2520c&air=.06,0" 2>&1 | grep -E "END|ERR|MB pict|steps" | cut -c1-300
mkdir -p ../sm-homes/web3; rsync -a shots/web/ ../sm-homes/web3/
sh web_drive.sh "from=0&to=2560&record=1" 2>&1 | grep -E "frames|from |steps|longest|most" | cut -c1-600
cp page/programs.json programs.keep.json
