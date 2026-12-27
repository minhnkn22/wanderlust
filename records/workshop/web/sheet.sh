# [VAR=…] sheet.sh OUT SECONDS: a drive in the outside view, a picture every 5 s, all on one sheet
rm -f /tmp/try/drive-*; SIZE=${SIZE:-1470,830,2} KEYS=${KEYS:-gc} SHOTS=2 LIMIT=$(($2 + 35)) sh ~/Wanderlust-native/work/web/try.sh $2 2>&1 | cut -c1-200 | grep "PASS\|FAIL\|ERROR"
~/Wanderlust-native/tools/py/bin/python3 - $1 <<'P'
from PIL import Image; import glob,sys
f=sorted(glob.glob('/tmp/try/drive-*.png')); s=Image.new('RGB',(4*480,(len(f)+3)//4*270))
for i,p in enumerate(f): s.paste(Image.open(p).convert('RGB').resize((480,270)),((i%4)*480,(i//4)*270))
s.save(sys.argv[1])
P
