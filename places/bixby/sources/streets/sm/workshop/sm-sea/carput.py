from common import *
C=[a for a in json.load(open('cars_shore.json')) if a['off'] in(-5.0,-6.0,11.2,9.9) and a['s']>=4500 and not any(abs(a['s']-q)<5 for q in (4684,4706,4893,4920)) and not 4818<a['s']<4835]
C+=[{"s":3640+x/6,"off":o,"rgb":c} for x,o,c in ((350,-9.7,[190]*3),(520,-9.7,[200]*3),(575,-9.7,[190]*3),(1130,-9.7,[200]*3),(408,5.9,[190]*3))]
def paint(c):
    r,g,b=c; m=sum(c)/3
    if r-g>18: return "#6e1d1f"
    if b-r>28: return "#2b4262"
    return "#e6e7e6" if m>160 else "#a9adb0" if m>138 else "#6d7175" if m>112 else "#17181a"
out=[]
for a in sorted(C,key=lambda a:a['s']):
    p,q=(np.array(WAY.interpolate(a['s']+d).coords[0]) for d in(-4,4)); t=(q-p)/np.hypot(*(q-p)); x=np.array(WAY.interpolate(a['s']).coords[0])+a['off']*np.array([-t[1],t[0]])
    if any(np.hypot(*(x-o['at']))<5.2 for o in out): continue
    w=t if a['off']>0 else -t; out.append({"at":x.round(2).tolist(),"yaw":round(float(np.arctan2(-w[0],-w[1])),3),"paint":paint(a['rgb'])})
f=R+'sources/streets/sm/shore/stands.json'; d=json.load(open(f)); d['cars']=out; json.dump(d,open(f,'w'),indent=1); print(len(out))
from collections import Counter; print(Counter(o['paint'] for o in out))
f=R+'sources/streets/sm/street.py'; t=open(f).read()
a='''    stand = choose(cars(p, edge), np.random.default_rng(1965))
'''
assert a in t
t=t.replace(a,'''    # Where the survey flew over empty kerbs early in the morning, stands.json has those of a photograph at noon, with the paint they have there.
    seen = [{"top": 1.5, **r} for r in READ.get("cars", [])]
    stand = choose([r for r in cars(p, edge) if not any(np.hypot(*np.subtract(r["at"], q["at"])) < 5.5 for q in seen)] + seen, np.random.default_rng(1965))
''').replace('''            r[key] = of[''','''            if key not in r: r[key] = of[''')
open(f,'w').write(t)
