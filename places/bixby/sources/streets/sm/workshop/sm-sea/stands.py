# stands.py: what masts.py found and what was read off its pictures by hand -> src/LEG/stands.json
import json
F={**json.load(open("found_olympic.json")),**json.load(open("found_shore.json"))}
N={846:"olympic_26th",1099:"olympic_cloverfield",1512:"olympic_20th",1878:"olympic_17th",2244:"olympic_14th",2610:"olympic_11th",2966:"olympic_lincoln",5121:"ocean_incline",5577:"incline_pch"}
# keep: number of the found one, or (number, its real length); add: foot, way, length, lamp
P={846:([1,0],[(-802,-794.5,-.33,-.94,12,4),(-831,-815.5,.2,.98,7,3)]),1099:([],[(-1044.5,-727,-.72,.69,14.5,4),(-1075,-708.5,.45,.89,17,4)]),
1512:([0,1],[(-1303,-393.5,.7,.71,11,0),(-1261.5,-394,-.72,-.69,8,3)]),1878:([0],[(-1561,-137,.68,.73,10,3),(-1549,-157,-.7,.7,7,3),(-1532,-108,.66,-.75,8,3)]),
2244:([0],[(-1784,121,-.69,-.72,9.5,3),(-1800,141,.7,-.7,7,3)]),2610:([0,1,2],[(-2041.5,375,-.65,-.76,9,3)]),2966:([2,(3,9.4)],[(-2352,622.5,.69,.72,8.9,0),(-2319.5,613.5,-.67,-.74,14,3)]),
3215:([0,1,(2,10)],[(-2532,441,.65,.75,6,3),(-2494,437.5,-.66,-.75,6,3)]),3424:([0,1,2],[(-2642.5,289.5,-.67,-.74,6.5,3)]),3630:([0,1,2,3],[]),3753:([0,1,(2,6.5)],[(-2907,228,.7,.71,8.5,3)]),3875:([0,1,2,3],[]),
3997:([0],[(-3062.5,416,.7,-.7,7,3)]),4118:([4,6,7],[]),4240:([0,(1,5.5)],[]),4363:([2,5,(9,6)],[(-3341,657.5,.66,.75,6,3)]),4491:([0,1],[]),4698:([0,1],[]),4910:([0,1],[]),
5121:([0,(1,10.5)],[(-3838.5,286,-.68,-.74,8,3),(-3878,291,.6,.8,8,3)]),5577:([(1,12.5),(2,12)],[(-4199,48.5,-.5,.87,10,3),(-4221,35,-.66,.75,7.5,3)])}
O={"olympic":{},"shore":{}}
for s,(keep,add) in P.items():
    rows=[]
    for k in keep:
        n,l=k if isinstance(k,tuple) else (k,None); r=list(F[str(s)][n]); r[4]=l or r[4]; r[5]=min(r[5],5.5) or 3.0; rows.append([round(v,2) for v in r])
    O["olympic" if s<2990 else "shore"][N.get(s,("lincoln_" if s<3632 else "santa_monica_" if s<4400 else "ocean_")+str(s))]=rows+[list(a) for a in add]
for l,m in O.items(): old=json.load(open(f"src/{l}/stands.json")) if __import__("os").path.exists(f"src/{l}/stands.json") else {}; json.dump(dict(about="Masts of the signals out of the laser's points of 2023: foot, way of the arm, its length, reach of its lamp (0: none). Lamps read off by hand, lumps that are none, and decks.",masts=m,lamps=old.get("lamps",[]),not_lamps=old.get("not_lamps",[]),decks=old.get("decks",[]),**{k:old[k] for k in("rails","footbridges") if k in old}),open(f"src/{l}/stands.json","w"),indent=1); print(l,sum(map(len,m.values())))
