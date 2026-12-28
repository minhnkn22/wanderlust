# known.py: the city's trees by the kinds that are grown here: trees_known.json, for tools/landscape/growth.py
import json,collections
K={"Lagerstroemia":"crape","Schinus":"pepper","Lophostemon":"box","Ficus":"fig","Koelreuteria":"rain","Afrocarpus":"yew","Podocarpus":"yew","Jacaranda":"jacaranda","Platanus":"plane","Liquidambar":"sweetgum","Casuarina":"pine","Pinus":"pine","Cupressus":"pine","Agathis":"pine","Juniperus":"pine",
"Eucalyptus":"gum","Corymbia":"gum","Acacia":"gum","Brachychiton":"box","Geijera":"pepper","Cinnamomum":"box","Tristaniopsis":"box","Magnolia":"box","Metrosideros":"box","Eugenia":"box","Eriobotrya":"box","Cupaniopsis":"fig","Quercus":"fig","Ceratonia":"fig","Rhus":"fig","Arbutus":"pepper",
"Ulmus":"rain","Robinia":"rain","Ginkgo":"rain","Prunus":"rain","Pyrus":"rain","Cercis":"rain","Cassia":"rain","Erythrina":"rain","Phoenix":"date_palm","Washingtonia":"fan_palm"}
out=[];c=collections.Counter();no=collections.Counter()
for n,x,z,lo,hi,*_ in json.load(open("trees_city.json")):
    g=n.split(" ")[0]; k=K.get(g)
    if g=="Melaleuca": k="pepper" if "citrina" in n or "viminalis" in n else "paper"
    if not k: no[n]+=1; continue
    c[k]+=1; out.append([k,x,z,round(max(lo,8)*.3048,1),round(max(hi,12)*.3048,1)])
json.dump({"trees":out},open("trees_known.json","w"),separators=(",",":")); print(c,no,len(out))
