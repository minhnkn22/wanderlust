from view import *
from tools.streets.traced import Along
T=json.load(open(R+"sources/streets/sm/traced.json"))["streets"]
st=Street("olympic")
for t in T:
    L=Along([pl.metres(*p) for p in t["line"]]); 
    for s,o in ((30,0),(46,14),(46,0),(46,-14),(75,0)): 
        q=st.at(s,o); print(t["key"],"len %.0f"%L.length,(s,o),[np.round(v,1) for v in L.where(q)] if hasattr(L,"where") else "", "%.0f"%L.line.distance(__import__("shapely").Point(q)))
