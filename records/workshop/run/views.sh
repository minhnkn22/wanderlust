# views.sh BEFORE AFTER OUT: the 15 fixed views (OUT/b is kept if it is full) of two built projects, one after the other, and how much they differ.
. ~/Wanderlust-native/tools/build-1480c48.env; mkdir -p $3/b $3/a
for r in b a; do # pictures of an unchanged "before" are taken once: point OUT/b at them
[ $r = b ] && [ $(ls $3/b/*.png 2>/dev/null | wc -l) = 15 ] && continue
[ $r = b ] && P=$1 || P=$2
perl -e 'alarm 115; exec @ARGV' "$GODOT" --path $P --audio-driver Dummy -- --capture $3/$r --offscreen -NSAppSleepDisabled YES 2>&1 | grep -A3 ERROR; done
~/Wanderlust-native/tools/py/bin/python - $3 <<'P'
import sys,glob,os,numpy as np
from PIL import Image
d=sys.argv[1]; b=sorted(glob.glob(d+'/b/*.png')); print(len(b),'before',len(glob.glob(d+'/a/*.png')),'after')
for p in b:
    x,y=(np.asarray(Image.open(q).convert('RGB')).astype(float) for q in (p,p.replace('/b/','/a/')))
    print('%-14s %.2f of 255 on average, %.2f%% of points by more than 24'%(os.path.basename(p)[:-4],abs(x-y).mean(),(abs(x-y).max(2)>24).mean()*100))
P
