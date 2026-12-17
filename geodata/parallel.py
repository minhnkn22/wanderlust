"""From geodata/ with the existing vector tile tools. Read only cached OpenFreeMap tiles.
Resample the main line on perpendiculars to the game road. Positive is right.
Output is a local cross-section, not a routable rail network."""
from pathlib import Path
import json, math, subprocess
import numpy as np
from shapely.geometry import LineString
from shapely.strtree import STRtree
from alignment import xy, pixels, dist
from get import get

def survey(start, end, step):
    # Match roadbook.py's registration offsets at each cross section.
    data = Path('../src/data')
    offsets = np.array(json.loads((data / 'registration.json').read_text())['offsets'])
    script = """import {along} from '../src/drivePath.js'
    const a=[];for(let s=%d;s<=%d;s+=%d){let p=along(s);a.push([s,p.x,p.z,p.angle])}
    console.log(JSON.stringify(a))""" % (start,end,step)
    stations=json.loads(subprocess.check_output(['node','--input-type=module','-e',script]))
    tiles={}
    for x,z,lon,lat in xy[(dist>start-2000)&(dist<end+2000)]:
        u,v=pixels(x,z,14)
        for i in range(math.floor((u-44)/256),math.floor((u+44)/256)+1):
            for j in range(math.floor((v-44)/256),math.floor((v+44)/256)+1):
                tiles.setdefault((i,j),(x,z,lat,u,v))
    lines=[]
    for (i,j),(x,z,lat,u,v) in tiles.items():
        if not Path(f'{i}-{j}.pbf').is_file():continue
        scale=40075017*math.cos(math.radians(lat))/2**26
        base=np.array([x,z])+(np.array([i,j])*256-[u+.5,v+.5])*scale*16
        for f in get(i,j).get('transportation',{}).get('features',[]):
            props,geom=f['properties'],f['geometry']
            if props.get('class')!='rail' or props.get('service') or props.get('brunnel')=='tunnel':continue
            coords=geom['coordinates']
            for path in ([coords] if geom['type']=='LineString' else coords):
                lines.append((LineString(base+scale*np.array(path)),props.get('brunnel')=='bridge'))
    index=STRtree([v[0] for v in lines])
    samples=[]
    for s,x,z,theta in stations:
        p=np.array([x,z])+[np.interp(s,offsets[:,0],offsets[:,k],left=0,right=0) for k in (1,2)]
        across=np.array([math.cos(theta),-math.sin(theta)])
        section=LineString([p-across*360,p+across*360])
        options=[]
        for i in index.query(section):
            hit=lines[i][0].intersection(section)
            if not hit.is_empty and hit.geom_type=='Point':
                options.append([round(float((np.array(hit.coords[0])-p)@across),1),int(lines[i][1])])
        if options:samples.append([s,*min(options,key=lambda v:abs(v[0]))])
    return samples
if __name__=='__main__':
    windows=[(93000,108000),(155004,186000),(265200,269040),(281640,284160),(291600,294780)]
    rows=[row for a,b in windows for row in survey(a,b,12)]
    rows=[r for r in rows if abs(r[1])>12]
    Path('../src/data/coastRail.json').write_text(json.dumps(rows,separators=(',',':'))+'\n')
    for k in range(93000,295000,1000):
        chunk=[r for r in rows if k<=r[0]<k+1000]
        if chunk:print(k,len(chunk),int(np.median([r[1] for r in chunk])),sum(r[2] for r in chunk))
