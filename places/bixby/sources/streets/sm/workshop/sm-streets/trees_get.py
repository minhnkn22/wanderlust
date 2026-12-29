# the city's street trees within 60 m of the way: kind, height class, trunk class, place. Nothing else is asked for, no address
import urllib.request,urllib.parse,json,collections
from common import *
import shapely
W0,Z0=WAY.bounds[:2]; W1,Z1=WAY.bounds[2:]
lo0,la1=lonlat(W0-70,Z0-70); lo1,la0=lonlat(W1+70,Z1+70)
def ask(u): return json.load(urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"generic-client/1.0"}),timeout=60))["result"]
R_="54d5b905-d4b5-4b5d-8e68-823df6c04b2f"; rows=[]; off=0
while True:
    sql=f'SELECT "name_botanical","height_min","height_max","dbh_min","dbh_max","latitude","longitude" FROM "{R_}" WHERE "latitude" BETWEEN {la0:.6f} AND {la1:.6f} AND "longitude" BETWEEN {lo0:.6f} AND {lo1:.6f} ORDER BY "latitude","longitude" LIMIT 5000 OFFSET {off}'
    got=ask("https://data.santamonica.gov/api/3/action/datastore_search_sql?"+urllib.parse.urlencode({"sql":sql}))["records"]; rows+=got; off+=5000
    if len(got)<5000: break
out=[]
for r in rows:
    try: x,z=pl.metres(float(r["longitude"]),float(r["latitude"]))
    except: continue
    if WAY.distance(shapely.Point(x,z))<60: out.append([r["name_botanical"].strip(),round(x,2),round(z,2)]+[float(r[k] or 0) for k in("height_min","height_max","dbh_min","dbh_max")])
json.dump(out,open("trees_city.json","w"),separators=(",",":"))
print(len(rows),len(out)); c=collections.Counter(r[0] for r in out); print(len(c)); [print(n,k) for k,n in c.most_common(45)]
