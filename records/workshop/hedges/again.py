# make.py of malibu_fronts without the colours of the roofs, which did not change: the photograph of tones.py comes from a slow server
import sys,json,subprocess
from pathlib import Path
E_=Path('$HOME/Wanderlust-native/work/way-wt'); R=Path('$HOME/wanderlust/godot/regions/malibu_fronts'); W=Path('$HOME/Wanderlust-native/work/fronts')
plan=json.load(open(R/'survey.json'))
(W/'mass.json').write_text(json.dumps({**plan,'points':'sea.npz','outlines':json.load(open(R/'outlines.json')),'line':json.load(open(R/'../malibu_highway/plan.json'))['line']}))
subprocess.run([sys.executable,'-m','tools.houses.massing',W/'mass.json',W/'houses.json'],cwd=E_,check=True)
new=json.load(open(W/'houses.json')); old=json.loads(subprocess.run(['git','show','main:godot/regions/malibu_fronts/houses.json'],cwd=R,capture_output=True,check=True).stdout)
assert len(new['houses'])==len(old['houses'])
for a,b in zip(new['houses'],old['houses']):
    for k,v in b.items():
        if k not in a: a[k]=v
        elif k=='parts':
            for p,q in zip(a[k],b[k]):
                assert all(p[w]==q[w] for w in p if w in q),(p,q)
                p.update(q)
        else: assert a[k]==v,(k,a[k],v)
    a_=list(a); assert set(a_)==set(b)
new['houses']=old['houses']
(W/'houses.json').write_text(json.dumps(new,separators=(',',':')))
subprocess.run([sys.executable,'-m','tools.houses.dress',W/'houses.json',R/'style.json',R],cwd=E_,check=True)
(R/'houses.json').write_bytes((W/'houses.json').read_bytes())
json.dump(new,open('$HOME/Wanderlust-native/work/hedges/bounds.json','w'))
L=lambda q:sum(((a[0]-b[0])**2+(a[1]-b[1])**2)**.5 for a,b in zip(q,q[1:]))
print(sum(L([e['from'],e['to']]) for e in new['edges']),sum(L(h['line']) for h in new['hedges']))
