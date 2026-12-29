import json,sys,filecmp
from pathlib import Path
S=Path.cwd(); G=S.parents[2]/"game/data/story"; sys.path[:0]=[str(S),str(Path.home()/"Wanderlust-native/work/dewey-engine")]
from tools.houses.dress import dress
for leg in("olympic","shore"):
    raw=(S/leg/"houses_measured.json").read_text(); said=json.loads(raw); par=G/("sm_houses_"+leg); st=json.load(open(par/"styles.json")); print(leg,said.keys(),"edges rule",st.get("edges"))
    out=Path.home()/"Wanderlust-native/work/sm-homes"/("re_"+leg); out.mkdir(exist_ok=True); print(str(dress(said,st,out,raw.encode()))[:200])
    print({f:filecmp.cmp(out/f,par/f,False) for f in("records.bin","roofs.bin","boxes.bin","index.json","styles.json")}, json.load(open(out/"index.json"))["made_from"],json.load(open(par/"index.json"))["made_from"])
