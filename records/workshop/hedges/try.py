import sys,json,numpy as np,time
from pathlib import Path
sys.path.insert(0,'$HOME/Wanderlust-native/work/way-wt')
from tools.houses import massing,bounds
R=Path('$HOME/wanderlust/godot/regions'); W=Path('$HOME/Wanderlust-native/work/hedges')
line=json.load(open(R/'malibu_highway/plan.json'))['line']; survey=json.load(open(R/'malibu_fronts/survey.json'))
d=np.load(W/'../fronts/sea.npz'); g=~np.isin(d['kind'],(7,18)); x,z,y,n=(d[k][g] for k in('x','z','y','nth'))
t=time.time(); h,base=massing.over(line,x[:],z[:],y.astype(float)); print('over',time.time()-t)
H=json.load(open(R/'malibu_fronts/houses.json'))['houses']; rings=[massing.corners(o,p).tolist() for o in H for p in o['parts']]
said={**survey['edges'],'within':[14.4,18.5],'high':[0.6,8.5],'colour':'../trees/seen.png','area':{'at':[-1960,-680]},'pixel':1}
e,hg=bounds.bounds(said,line,rings,x,z,h,n>1,W); print('done',time.time()-t)
L=lambda q:sum(np.hypot(*np.diff(np.array(q),axis=0).T))
print(len(e),'pieces',sum(L([k['from'],k['to']]) for k in e),'m;',len(hg),'hedges',sum(L(k['line']) for k in hg),'m'); print([(round(L(k['line'])),np.median(k['wide']),np.median(k['high'])) for k in hg])
json.dump({'edges':e,'hedges':hg},open(W/'bounds.json','w'))
