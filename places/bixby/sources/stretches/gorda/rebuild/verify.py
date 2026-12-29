"""Check the compiled public Gorda pack and report content hashes, omitting swell and separately versioned assets."""
from pathlib import Path
import hashlib,json,zlib
from PIL import Image
import numpy as np
from tools.play import store

base=Path('game/data/stretches/gorda')
source=Path('sources/stretches/gorda')
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def read(path):return json.loads(path.read_text())
def digest(files):return store.contents(Path('.'),[f.as_posix() for f in files])

meta=read(source/'map/map.json')
assert sha(source/'map/map.osm')==meta['sha256']
town=read(base/'town/town.json')
for rel in ['town/network.json','town/land.bin','town/levels.bin','town/walls.bin',
            'growth.bin','ground.webp','floor.webp','shore.json','roadside.json','houses/houses.json']:
    assert (base/rel).is_file(),rel
assert town['map']['sha256']==meta['sha256'] and town['packed']
assert {p.name for p in (base/'town').glob('*.glb.bin')}=={s['id']+'.glb.bin' for s in town['sections']}
assert sum(s['triangles'] for s in town['sections'])==town['report']['triangles']
assert not any(town['report'].get(k) for k in ('broken','tight','corners','overlap','stuck'))
for kind,unit in [('levels',1),('walls',20)]:
    size=(base/'town'/(kind+'.bin')).stat().st_size
    assert max(sum(s[kind]) for s in town['sections'])*unit==size
crossing=base/'bridges/way_122142050'
bridge=read(crossing/'bridge.json')
assert bridge['way']=='way/122142050' and bridge['pieces']
assert all((crossing/p).stat().st_size>0 for p in bridge['pieces'])
shore=read(base/'shore.json')
assert shore['level']==.9 and shore['shore'] and np.isfinite(shore['shore']).all()
holds=[base.as_posix()]
leave=[(base/foo).as_posix() for foo in ('houses','roadside.json','swell.*')]
files=[Path(f) for f in store.files(Path('.'),holds,[leave[-1]])]
for f in files:
    assert not f.is_symlink()
    if f.suffix in {'.json','.import'}:
        if f.suffix=='.json': read(f)
        raw=f.read_text()
        assert not any(k in raw for k in ('/workspace/', '/home/', '/Users/', '?sig=', '&sig=', 'file://')),f
stored=[Path(f) for f in store.files(Path('.'),holds,leave)]
assert sorted(p.name for p in stored if p.suffix=='.import')==['floor.webp.import','ground.webp.import']
growth=read(base/'growth.json')
assert len(zlib.decompress((base/growth['file']).read_bytes()))==growth['bytes']
houses=read(base/'houses/houses.json')['houses']
side=read(base/'roadside.json')
street=read(base/'town/network.json')['lanes']
assert all(l['id']==i for i,l in enumerate(street))
assert all(0<=k<len(street) for l in street for k in l['next'])
assert all(np.isfinite(l['points']).all() for l in street)
rail_metres=0.
for r in side.get('rails',[]):
    pts=np.asarray(r['points']).reshape(-1,3)
    rail_metres+=np.linalg.norm(np.diff(pts,axis=0),axis=1).sum()
dims=read(source/'aerial.json')['area']['size']
with Image.open(base/'ground.webp') as image:
    assert image.size==tuple(dims)
    image.verify()
with Image.open(base/'floor.webp') as floor:
    floor_size=list(floor.size)
    floor.verify()
with np.load('build/gorda/growth.npz') as g:
    heights=g['height']
    assert np.isfinite(heights).all()
    ground=dict(cells=int(heights.size),with_survey=int(np.sum(g['source']>=0)),crags=int(g['crags']))
with np.load('build/gorda/houses.npz') as q:
    ground['house_samples']=[int(q[k].size) for k in q.files if k.startswith('x')]
known=read(Path('input/lidar-sources.json'))
assert len(known['files'])==553
for node in known['files']:
    raw=Path('input/laser')/(str(node['survey'])+'-'+node['node']+'.laz')
    assert raw.stat().st_size==node['length'] and sha(raw)==node['sha256'],raw
registrations=read(Path('input/house-registration.json'))
matches={r['id']:r['east_south_m'] for r in registrations['observations'] if r['accepted']}
assert len(matches)==5 and matches==read(source/'map/changes.json')['shift']
assert matches==read(source/'roads.json')['changes']['shift']
mosaic={kind:read(Path(f'input/{kind}-sources.json')) for kind in ('aerial','aerial_fine')}
for kind,record in mosaic.items():
    for image in record['images']:
        raw=Path('input/ortho')/image['tile']
        assert raw.stat().st_size==image['bytes'] and sha(raw)==image['sha256'],raw
with np.load(source/'map/heights.npz') as field:
    values=field['height']
    assert values.shape==(1857,2241) and np.isfinite(values).all()
    assert list(field['at'])==[-2240,-1856] and float(field['step'])==2.
    elevations=dict(source=read(source/'ground.json')['model'],shape=list(values.shape),
        sha256_of_float32_metres=hashlib.sha256(values.astype('<f4').tobytes()).hexdigest(),
        lowest_m=round(float(values.min()),3),highest_m=round(float(values.max()),3))
inputs=[source/f for f in ('map/map.json','map/map.osm','map/changes.json','map/rules.json','map/bridges.json',
        'roads.json','crossings.json','colour.json','growing.json','houses.json','shore.json','ground.json')]
inputs+=sorted(source.glob('*_bridge.json'))+sorted(source.glob('*_gallery.json'))
inputs+=[Path('input')/f for f in ('tiles-source.json','aerial-sources.json','aerial_fine-sources.json',
        'lidar-sources.json','house-registration.json','greenness.json')]
evidence=dict(heights=elevations,area=read(source/'ground.json')['frame'],
    imagery={kind:len(item['images']) for kind,item in mosaic.items()},
    vegetation=read(Path('input/greenness.json')),inputs={p.as_posix():sha(p) for p in inputs})
payload=dict(version=1,pack='gorda',map_sha256=meta['sha256'],network_sha256=sha(base/'town/network.json'),
    holds=holds,leave=leave,map_store=dict(holds=[(source/'map/map.osm').as_posix()],leave=[],
        contents=digest([source/'map/map.osm']),files=1,size=(source/'map/map.osm').stat().st_size),
    files=len(stored),size=sum(p.stat().st_size for p in stored),contents=digest(stored),
    runtime_files=len(files),runtime_bytes=sum(p.stat().st_size for p in files),runtime_contents=digest(files),
    observation=dict(ground_grid=ground,laser_nodes=len(known['files']),photo_rgb=dims,ground_texture=floor_size),
    network=dict(lanes=len(street),primary_nonturn=sum(l.get('kind')=='primary' and 'junction' not in l for l in street)),
    surfaces=dict(sections=len(town['sections']),triangles=town['report']['triangles'],
                  bridge_pieces=len(bridge['pieces']),shore_pieces=len(shore['shore']),
                  shore_m=round(sum(row[2] for row in shore['shore']),1)),
    homes=dict(total=len(houses),roofs=sum(int(bool(h.get('seen'))) for h in houses)),
    passing=dict(rails=len(side.get('rails',[])),rail_length_m=round(float(rail_metres),3),trees=growth['trees']),
    bridge_plans=[p.name for p in sorted(source.glob('*_bridge.json'))],evidence=evidence)
Path('gorda-report.json').write_text(json.dumps(payload,indent=2)+'\n')
print(json.dumps(payload,indent=2))
