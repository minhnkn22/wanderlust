# the whole of malibu_fronts/make.py after the download, into work/hedges/new
import sys,json,shutil,subprocess
from pathlib import Path
E_=Path('$HOME/Wanderlust-native/work/way-wt'); R=Path('$HOME/wanderlust/godot/regions'); W=Path('$HOME/Wanderlust-native/work/hedges')
plan=json.load(open(R/'malibu_fronts/survey.json')); plan['edges']={**plan['edges'],"high":[0.6,8.5],"colour":"../trees/seen.png","area":{"at":[-1960,-680]},"pixel":1,"asphalt":0.12}
(W/'mass.json').write_text(json.dumps({**plan,'points':'../fronts/sea.npz','outlines':json.load(open(R/'malibu_fronts/outlines.json')),'line':json.load(open(R/'malibu_highway/plan.json'))['line']}))
subprocess.run([sys.executable,'-m','tools.houses.massing',W/'mass.json',W/'houses.json'],cwd=E_,check=True)
a,b=json.load(open(W/'houses.json')),json.load(open(R/'malibu_fronts/houses.json'))
strip=lambda h:[{k:v for k,v in o.items() if k!='warm' and k!='roof'} for o in h]
print('same houses',len(a['houses']),len(b['houses']),[ (x['id']) for x,y in zip(a['houses'],b['houses']) if x['at']!=y['at'] or [p['box'] for p in x['parts']]!=[p['box'] for p in y['parts']]][:5])
json.dump(a,open(W/'bounds.json','w')); print([h['tone'] for h in a['hedges']][:12])
