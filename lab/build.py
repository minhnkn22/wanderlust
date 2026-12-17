"""blender -b -t 2 --factory-startup -P lab/build.py -- lab/vehicles/juniper.json"""
import bpy,sys,struct,zlib,json,math
from math import sin,cos,pi
from pathlib import Path
profile=json.loads(Path(sys.argv[sys.argv.index('--')+1]).read_text())
name=profile['id']
bpy.ops.wm.read_factory_settings(use_empty=True)
packet=bytearray()
def grid(name,rows):
    w=len(rows[0])
    points=[v for row in rows for v in row]
    assert len(points)<65536
    faces=[(k,k+1,k+1+w,k+w) for k in range(len(points)-w) if k%w<w-1]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x,-z,y) for x,y,z,u,v in points],[],faces)
    mesh.update()
    uv=mesh.uv_layers.new()
    for loop in mesh.loops:uv.data[loop.index].uv=points[loop.vertex_index][-2:]
    for p in mesh.polygons:p.use_smooth=True
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    mesh.calc_loop_triangles()
    packet.extend(struct.pack('<24sII',name.encode(),len(points),len(mesh.loop_triangles)*3))
    for i,vert in enumerate(mesh.vertices):
        x,z,y=vert.normal
        packet.extend(struct.pack('<8h',*[round(v*18000) for v in points[i][:3]],*[round(v*31000) for v in (x,y,-z)],*[round(v*15000) for v in points[i][-2:]]))
    for tri in mesh.loop_triangles:packet.extend(struct.pack('<3H',*tri.vertices))
d=profile['fascia']
b=d['halfWidth']; r=d['corner']; a=b-r
# Centreline and inward normal of a continuous wrap. Metric UVs flow round the two radii.
half=[]
for i in range(33):
    t=i/32
    half.append((a*t,d['z']+d['bow']*t**3,0,0))
for i in range(1,22):
    h=i*pi/42
    half.append((a+r*sin(h),d['z']+d['bow']+r*(1-cos(h)),h,1-cos(h)))
start=half[-1][1]
for i in range(1,39):
    t=i/38
    half.append((b+.009*sin(pi*t),start+(d['doorEnd']-start)*t,pi/2,1+.4*t))
path=[(-x,z,-h,m) for x,z,h,m in reversed(half[1:])]+half
def sweep(label,section):
    rows=[];u=0
    for i,(x,z,h,m) in enumerate(path):
        if i:u+=math.dist((x,z),path[i-1][:2])
        row=[];v=0
        for j,(off,height) in enumerate(section):
            if j:v+=math.dist((off,height),section[j-1])
            row.append((x-off*.001*sin(h),d['belt']+.001*height-.042*m,z+off*.001*cos(h),u*.5,.5-v*.0005))
        rows.append(row)
    grid(label,rows)
# Cross sections in mm. A rolled lip, deep shadow gap, two aluminium edges and light guide.
sweep('brow',[(-94,42),(-50,45),(-22,46),(-10,45),(-4,43),(0,39),(2,33),(2,18),(1,12),(-2,9),(-13,8)])
sweep('flute',[(-13,9),(-13,5),(-11,0),(-12,-6),(-17,-9),(-25,-11),(-25,-44),(-6,-47)])
sweep('guide',[(-11,7),(-5,6),(-4,4),(-5,2),(-11,1)])
sweep('bevel',[(-16,1),(-4,1),(-4,-1),(-6,-2),(-15,-3)])
sweep('blade',[(-17,-44),(2,-41),(5,-42),(6,-44),(5,-46),(2,-47),(-9,-47)])
sweep('weave',[(-8,-46),(2,-47),(3,-51),(0,-69),(-4,-82),(-9,-86),(-19,-86)])
sweep('under',[(-18,-85),(-14,-88),(-13,-91),(-8,-94),(-6,-99),(-8,-128),(-20,-149),(-64,-166)])
# Instrument panel to windshield, filleted ends disappear into A pillar base.
rows=[]
for i in range(81):
    t=i/40-1;x=t*.942
    rows.append([(x,d['belt']+.043-.01*t**8-.004*sin(pi*j/8),-1.49+j/8*(.82+.12*t**4),x*.5,j*.05) for j in range(9)])
grid('cowl',rows)
w=profile['wheel']
def rim(label,n,detail):
    rows=[]
    for i in range(193):
        t=i*pi/96
        f=min(1,max(0,(-sin(t)*.168-.121)/.059))
        y=w['flat']*f*f*(3-2*f)
        bulge=math.exp(-((sin(t)-.34)/.19)**2)
        row=[]
        for j in range(n+1):
            h=j*2*pi/n
            if detail:q,l=-.009+.00079*cos(h),.0177+.00083*sin(h)
            else:
                q=(w['section']+.003*bulge)*cos(h)-.003*bulge
                l=(.0205+.002*bulge)*sin(h)-.001*max(0,-sin(h))**3*cos(32*t)
            rad=w['radius']+q
            row.append((rad*cos(t),rad*sin(t)+y,l,i/192*.564,j/n*.064))
        rows.append(row)
    grid(label,rows)
rim('rim',32,False)
rim('welt',8,True)
Path('src/assets/'+name+'.bin').write_bytes(zlib.compress(packet,9))
# Keep an editable source file with the wheel located in car space for other renderers.
for key in ('rim','welt'):
    obj=bpy.data.objects[key]
    x,y,z=w['center']
    obj.location=(x,-z,y)
    obj.rotation_euler.x=w['tilt']
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path('lab/vehicles/'+name+'.blend').resolve()),compress=True)
