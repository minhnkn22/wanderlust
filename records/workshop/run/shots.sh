# shots.sh PROJECT SCRIPT OUT: run a picture script on a built game and make one contact sheet.
. ~/Wanderlust-native/tools/build-1480c48.env; mkdir -p $3
perl -e 'alarm 100; exec @ARGV' "$GODOT" --path $1 --audio-driver Dummy --script $2 -- --capture-trial $3 $4 $5 2>&1 | grep -i "error\|OK\|ms\|COST" | head -20
cd $3; ~/Wanderlust-native/tools/py/bin/python -c "
import glob
from PIL import Image
f=sorted(x for x in glob.glob('*.png') if x!='sheet.png');n=len(f);r=(n+1)//2;s=Image.new('RGB',(1600,450*r))
for i,k in enumerate(f):s.paste(Image.open(k).convert('RGB').resize((800,450)),(i%2*800,i//2*450))
s.save('sheet.png');print(f)"
