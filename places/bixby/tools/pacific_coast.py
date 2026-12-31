"""The coastline of game/data/story/pacific_light.json out of the committed map tiles, north to south, within 200 m.

    python3 tools/pacific_coast.py ../../geodata [--write]

Without --write it only says whether the file has the same line. © OpenStreetMap contributors, ODbL 1.0, OpenMapTiles schema."""
import gzip,json,math,sys
from pathlib import Path
def varint(b,i):
    r=s=0
    while True:
        c=b[i];i+=1;r|=(c&127)<<s;s+=7
        if c<128:return r,i
def fields(b):
    i=0
    while i<len(b):
        k,i=varint(b,i)
        if k&7==0:v,i=varint(b,i)
        elif k&7==2:
            n,i=varint(b,i);v=b[i:i+n];i+=n
        elif k&7==1:v=b[i:i+8];i+=8
        else:v=b[i:i+4];i+=4
        yield k>>3,v
def ints(b):
    i=0;o=[]
    while i<len(b):
        v,i=varint(b,i);o.append(v)
    return o
zz=lambda v:(v>>1)^-(v&1)
def rings(g):
    i=0;x=y=0;cur=[];out=[]
    while i<len(g):
        c=g[i]&7;n=g[i]>>3;i+=1
        if c==7:
            out.append(cur+[cur[0]]);cur=[]
        else:
            for _ in range(n):
                x+=zz(g[i]);y+=zz(g[i+1]);i+=2
                cur.append((x,y))
    return out
segs=[]
for f in sorted(Path(sys.argv[1]).glob('10-*.pbf')):
    _,tx,ty=f.stem.split('-');tx=int(tx);ty=int(ty)
    b=f.read_bytes()
    if b[:2]==b'\x1f\x8b':b=gzip.decompress(b)
    for k,l in fields(b):
        if k!=3:continue
        l=list(fields(l));name=[v for a,v in l if a==1][0]
        if name!=b'water':continue
        ext=([v for a,v in l if a==5]or[4096])[0]
        keys=[v.decode() for a,v in l if a==3];vals=[v for a,v in l if a==4]
        for a,v in l:
            if a!=2:continue
            ft=list(fields(v));tags=ints(b''.join(x for q,x in ft if q==2))
            p={keys[tags[i]]:vals[tags[i+1]] for i in range(0,len(tags),2)}
            if b'ocean' not in p.get('class',b''):continue
            for r in rings(ints([x for q,x in ft if q==4][0])):
                for (x0,y0),(x1,y1) in zip(r,r[1:]):
                    if min(x0,x1)<0 or min(y0,y1)<0 or max(x0,x1)>ext or max(y0,y1)>ext:
                        # clip simple: drop what lies in the buffer
                        if (x0<0 and x1<0)or(y0<0 and y1<0)or(x0>ext and x1>ext)or(y0>ext and y1>ext):continue
                    if (x0==x1 and (x0<=0 or x0>=ext))or(y0==y1 and (y0<=0 or y0>=ext)):continue
                    segs.append(((tx*ext+x0,ty*ext+y0),(tx*ext+x1,ty*ext+y1)))
E_=4096*1024
def ll(p):
    return (math.degrees(math.atan(math.sinh(math.pi*(1-2*p[1]/E_)))),p[0]/E_*360-180)
# chain, joining ends within 60 units
nxt={}
for a,b in segs:nxt.setdefault(a,[]).append(b)
chains=[];used=set()
starts=[a for a,b in segs if a not in {q for _,q in segs}]
for s in starts+[a for a,_ in segs]:
    c=[s]
    while True:
        o=[q for q in nxt.get(c[-1],[]) if (c[-1],q) not in used]
        if not o:break
        used.add((c[-1],o[0]));c.append(o[0])
    if len(c)>1:chains.append(c)
d=lambda a,b:math.hypot(a[0]-b[0],a[1]-b[1])
merged=True
while merged:
    merged=False
    for i,c in enumerate(chains):
        best=min(((d(c[-1],e[0]),j) for j,e in enumerate(chains) if j!=i),default=(9e9,0))
        if best[0]<90:
            chains[i]=c+chains[best[1]];del chains[best[1]];merged=True;break
size=lambda c:sum(d(a,b) for a,b in zip(c,c[1:]))
chains.sort(key=size,reverse=True)
# The Golden Gate is closed by a line, and the four longest pieces are joined from north to south.
C=[[ll(p) for p in c] for c in chains if size(c)>900]
K=lambda a,b:math.hypot((a[0]-b[0])*111.2,(a[1]-b[1])*90)
near=lambda c,p:min(range(len(c)),key=lambda i:K(c[i],p))
def pick(a,b):
    # the chain that has both ends nearest
    return min(C,key=lambda c:K(c[near(c,a)],a)+K(c[near(c,b)],b))
main=C[0]
bol=C[1]
gate_s=(37.8106,-122.4772); gate_n=(37.8250,-122.4790)
i,j=near(bol,(37.899,-122.65)),near(bol,gate_n)
north=bol[i:j+1] if i<j else bol[j:i+1][::-1]
s=near(main,gate_s)
line=north+main[s:]
for a,b in [((34.134,-119.181),(34.0161,-118.824)),((34.0208,-118.831),(34.0117,-118.5014)),((34.0167,-118.5069),(33.7241,-118.34))]:
    c=pick(a,b);x,y=near(c,a),near(c,b)
    line+=c[x:y+1] if x<y else c[y:x+1][::-1]
def dp(p,t):
    keep={0,len(p)-1};st=[(0,len(p)-1)]
    while st:
        a,b=st.pop()
        if b-a<2:continue
        ax,ay=p[a][1]*90,p[a][0]*111.2;bx,by=p[b][1]*90,p[b][0]*111.2
        L=math.hypot(bx-ax,by-ay)or 1e-9
        m,k=0,0
        for i in range(a+1,b):
            x,y=p[i][1]*90,p[i][0]*111.2
            q=max(0,min(1,((x-ax)*(bx-ax)+(y-ay)*(by-ay))/L/L))
            e=math.hypot(x-ax-q*(bx-ax),y-ay-q*(by-ay))
            if e>m:m,k=e,i
        if m>t:keep|={k};st+=[(a,k),(k,b)]
    return [p[i] for i in sorted(keep)]
path=Path(__file__).parents[1]/'game/data/story/pacific_light.json'
data=json.loads(path.read_text())
coast=[[round(a,4),round(b,4)] for a,b in dp(line,.2)]
print(len(coast),'points,', 'the same as in the file' if coast==data['coast'] else 'NOT the same as in the file')
if '--write' in sys.argv:
    data['coast']=coast
    path.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n')
