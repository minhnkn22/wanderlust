from common import *
f=R+"tests/streets_views.json"; V=json.load(open(f)); V={k:v for k,v in V.items() if not k.startswith("sea")}
OFF=[(0,4),(2990,4),(3000,4.5),(3640,4.5),(4500,4.5),(4560,5),(5110,5),(5140,2),(5560,2),(5640,5),(6060,5)]
S=[500,750,1000,1100,1180,1250,1500,1750,2000,2250,2500,2750,2930,3100,3300,3500,3680,3900,4200,4450,4600,4800,5000,5100,5170,5250,5350,5450,5540,5650,5800,5950]
for s in S:
    a,b=(np.array(WAY.interpolate(t).coords[0]) for t in(s-3,s+3)); u=(b-a)/np.hypot(*(b-a)); o=np.interp(s,*zip(*OFF)); p=(a+b)/2+o*np.array([-u[1],u[0]]); V["sea%04d"%s]=[round(p[0],2),None,round(p[1],2),round(u[0],4),round(u[1],4)]
# towards the pier: from the corner of Ocean Avenue, from the park's edge, down on the Incline
P=np.array(json.load(open(R+"sources/streets/sm/pier.json"))["wheel"]).mean(0)
if P is not None:
    for n,s,o in (("pier_corner",4500,-8),("pier_park",4900,-24),("pier_incline",5200,-6)):
        a,b=(np.array(WAY.interpolate(t).coords[0]) for t in(s-3,s+3)); u=(b-a)/np.hypot(*(b-a)); p=(a+b)/2+o*np.array([-u[1],u[0]]); w=(P-p)/np.hypot(*(P-p)); V["sea_"+n]=[round(p[0],2),None,round(p[1],2),round(w[0],4),round(w[1],4)]
json.dump(V,open(f,"w"),indent=0)
