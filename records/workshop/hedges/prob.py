import sys,numpy as np,json
from PIL import Image
sys.path.insert(0,'$HOME/Wanderlust-native/work/way-wt')
from tools.houses.bounds import Along,cells
line=json.load(open('$HOME/wanderlust/godot/regions/malibu_highway/plan.json'))['line']; w=Along(line)
rows=np.asarray(Image.open('../trees/seen.png')); 
d=np.load('flat2.npz'); u=-d['u']; ok=(u>13)&(u<20); many,share,top,tw=cells(d['a'][ok].astype(float),u[ok],d['h'][ok],(d['nth'][ok]>1).astype(float),(len(w.s),18),14.4)
for a in map(float,sys.argv[1:]):
    i=int((a-15100)/.5); p=w.place(np.repeat(w.s[i]+.25,18),14.4*-1-(np.arange(18)+.5)*.25)
    g=rows[(p[:,1]+680).astype(int),(p[:,0]+1960).astype(int),3]/255
    print(int(a),'green',' '.join(f'{v:4.2f}' for v in g)); print('      top ',' '.join(f'{v:4.1f}' for v in top[i])); print('      shar',' '.join(f'{v:4.1f}' for v in share[i])); print('      twic',' '.join(f'{v:4.1f}' for v in tw[i]))
