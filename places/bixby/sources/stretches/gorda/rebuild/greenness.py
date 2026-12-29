"""Vegetation coverage for the RGB-only public mosaic.

Use the common ground recipe for all reflected colours. Learn only the separate
vegetation mask from the overlap of an adjacent NIR-derived ground pack. Keep the
laser heights and RGB measurements independent from that estimate. If the
photograph changes season at the cut, feather the registered colours separately.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy import ndimage

SHAPE=(32,24,16,3)
REFERENCE=Path("game/data/stretches/willow_creek/ground.webp")

def features(rgb,canopy):
    """Normalized visible colour contrasts, brightness and observed canopy height."""
    r,g,b=np.moveaxis(rgb.astype("f4"),2,0)
    rg=np.clip(np.floor(16+44*(g-r)/(g+r+4)),0,31).astype("i4")
    gb=np.clip(np.floor(9+30*(g-b)/(g+b+4)),0,23).astype("i4")
    value=np.clip(np.floor((r+2*g+b)/64),0,15).astype("i4")
    layer=(canopy>=.6).astype("i4")+(canopy>=2.5).astype("i4")
    return ((rg*SHAPE[1]+gb)*SHAPE[2]+value)*SHAPE[3]+layer

def fit(keys,alpha):
    # Smooth across adjacent colour bins only. Keep low cover separate from trees.
    keys=keys.ravel()
    def histogram(weights=None):
        out=np.bincount(keys,weights,minlength=int(np.prod(SHAPE))).reshape(SHAPE)
        return ndimage.gaussian_filter(out.astype(float),(.65,.65,.65,0))
    count=histogram()
    total=histogram(alpha.ravel())
    live=count>=5.
    assert np.any(live)
    bins=total/np.maximum(count,1.e-9)
    closest=ndimage.distance_transform_edt(~live,return_distances=False,return_indices=True)
    return np.clip(bins[tuple(closest)],0,1).astype('f4').ravel()

def estimate(model,keys):return model[keys]

def metrics(guessed,seen):
    a,b=guessed>.12,seen>.12
    return dict(n=int(a.size),mae=round(float(np.mean(abs(guessed-seen))),4),
                mean_seen=round(float(seen.mean()),4),mean_inferred=round(float(guessed.mean()),4),
                overlap_green=round(float((a&b).sum()/max(1,(a|b).sum())),4))

def repair_joint(out, peer, seam, land, fade=96):
    """Measure the visible step, then blend actual registered observations only if needed."""
    cols = peer.shape[1]
    assert seam > 12 and seam+fade <= peer.shape[0] and len(land) <= cols-fade
    assert out.shape[0] >= peer.shape[0] and out.shape[1] >= cols and land.any()
    def jump(north,south):
        return float(np.abs(north[:len(land)][land].astype('f4')-south[:len(land)][land]).mean())
    ordinary = ([jump(peer[i-1],peer[i]) for i in range(seam-11,seam+1)]
                +[jump(out[i-1],out[i]) for i in range(seam+1,seam+13)])
    before = jump(peer[seam-1],out[seam])
    # Preserve both flights if the boundary fits the observed per-metre changes nearby.
    change = before > max(ordinary)+.5
    changed = 0
    if change:
        def smooth(u):
            v = np.clip(u.astype('f4')/fade,0,1)
            return v*v*(3-2*v)
        # Gamma-encoded bytes describe reflected light. Interpolate in linear light.
        values = np.arange(256,dtype='f4')/255
        lut = np.where(values <= .04045, values/12.92, ((values+.055)/1.055)**2.4)
        vertical = smooth(seam+fade-np.arange(seam+fade))
        lateral = smooth(cols-np.arange(cols))
        for i in range(0,seam+fade,32):
            j = min(seam+fade,i+32)
            weight = (vertical[i:j,None]*lateral[None,:])[:,:,None]
            a, b = out[i:j,:cols], peer[i:j]
            mixed = (1-weight)*lut[a]+weight*lut[b]
            bright = np.where(mixed<=.0031308,12.92*mixed,1.055*mixed**(1/2.4)-.055)
            result = np.rint(np.clip(bright,0,1)*255).astype('u1')
            changed += int(np.count_nonzero(np.any(a!=result,axis=2)))
            a[:] = result
        assert np.array_equal(out[seam,:len(land)],peer[seam,:len(land)])
    after = jump(peer[seam-1],out[seam])
    assert after <= before+.0001
    return dict(land_pairs=int(land.sum()),before=round(before,4),after=round(after,4),
                largest_ordinary_step=round(max(ordinary),4),changed_rgb_samples=changed,
                transition_m=fade if change else 0)

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text())

def make_rgb(plan_file,dst):
    from tools.landscape.colour import colour
    plan=read(plan_file)
    for k in {"map","photo","high"}&set(plan):plan[k]=str(plan_file.parent/plan[k])
    value=colour(plan)
    assert value.dtype==np.uint8 and value.shape==(3712,4480,3)
    np.save(dst,value)
    print("Aerial ground from calibrated RGB",value.shape,flush=True)

def compile_mask(rgb_file,reference,source,dst):
    from PIL import Image
    from tools.polyhaven import told
    plan=read(source/"colour.json")
    rgb=np.load(rgb_file,mmap_mode="r")
    height,width,_=rgb.shape
    with Image.open(reference) as earlier:
        assert earlier.mode=="RGBA" and earlier.size==(3584,3584)
        sample=np.asarray(earlier)
    assert width==4480 and height==3712 and plan["step"]==1.
    # The two integer ground frames agree in metres at the join.
    # Gorda x+768 and z+2112 give Willow Creek x and z.
    x0,z0=plan["area"]["at"]
    delta_x,delta_z=768,2112
    first_x,first_z=x0+delta_x+1792,z0+delta_z+1792
    ncols,nrows=sample.shape[1]-first_x,sample.shape[0]-first_z
    assert (ncols,nrows)==(3264,1536)
    peer=sample[first_z:,first_x:]
    inside=peer[:,:,3].astype("f4")/255
    with np.load(source/plan["high"]) as d:
        high=d["height"]
        assert list(d["at"])==[x0,z0] and d["step"]==2.
    with np.load(source/"map"/"heights.npz") as d:
        ground=d["height"].astype("f4")
        assert list(d["at"])==[x0,z0] and d["step"]==2.
    def band(start,stop,columns):
        return np.ix_((np.arange(start,stop)+1)//2,(np.arange(columns)+1)//2)
    at=band(0,nrows,ncols)
    valid=ground[at]>3.
    indices=features(rgb[:nrows,:ncols],high[at])
    # Hold out whole 96 m blocks to measure agreement beyond nearby individual pixels.
    reserved=((np.arange(nrows)[:,None]//96+2*(np.arange(ncols)[None,:]//96))%4)==0
    test=valid&reserved
    train=valid&~reserved
    model=fit(indices[train],inside[train])
    check=metrics(estimate(model,indices[test]),inside[test])
    print("Observed greenness on held-out 96 m blocks",check,flush=True)
    assert check['n']>100000 and check['mae']<.34
    model=fit(indices[valid],inside[valid])
    del indices,valid,test,train
    output=np.empty((height,width,4),'u1')
    output[:,:,:3]=rgb
    for start in range(0,height,128):
        stop=min(start+128,height)
        at=band(start,stop,width)
        alpha=estimate(model,features(rgb[start:stop],high[at]))
        # Continue the measured northern field through the cut at local z=-1024.
        # The transition ends 96 m later in the southern section.
        if start<nrows:
            end=min(stop,nrows)
            weight=np.clip((-928.-z0-np.arange(start,end)[:,None])/96.,0,1)
            weight=weight*np.clip((ncols-np.arange(ncols)[None,:])/96.,0,1)
            window=alpha[:end-start,:ncols]
            window+=weight*(inside[start:end]-window)
        alpha[ground[at]<=plan["water"]]=0.
        output[start:stop,:,3]=np.rint(255.*alpha).astype("u1")
    assert np.array_equal(output[:,:,:3],rgb)
    # The common ownership strip ends at x=832. Gorda first owns z=-1024.
    seam = int(-1024-z0)
    shared_columns = int(832-x0)
    coast = ground[band(seam,seam+1,shared_columns)][0] > 2.
    # The western 256 m of this frame lie outside Willow's ownership.
    coast[:int(-1984-x0)]=False
    joint=repair_joint(output[:,:,:3],peer[:,:,:3],seam,coast)
    print("Ground colour steps in sRGB bytes",joint,flush=True)
    assert np.array_equal(output[seam+96:,:,:3],rgb[seam+96:])
    assert np.array_equal(output[:,ncols:,:3],rgb[:,ncols:])
    dst.parent.mkdir(exist_ok=True,parents=True)
    Image.fromarray(output).save(dst,quality=88,alpha_quality=60,method=3,exact=True)
    told(dst,fine=True)
    stats=dict(method="Visible colour and observed canopy calibrated on registered Willow Creek vegetation",
               measured_overlap=reference.name,willow_sha256=sha(reference),rgb_sha256=sha(rgb_file),
               colour_registration=joint,changed_rgb_samples=joint['changed_rgb_samples'],
               check=check,green_share=round(float((output[:,:,3]>=31).mean()),4),
               output_sha256=sha(dst))
    Path("input/greenness.json").write_text(json.dumps(stats,indent=2)+'\n')
    print("Vegetation mask",stats,flush=True)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("phase",choices=["rgb","mask"])
    parser.add_argument("--willow",type=Path,default=REFERENCE)
    options=parser.parse_args()
    source=Path("sources/stretches/gorda")
    rgb=Path("build/gorda/ground-rgb.npy")
    if options.phase=="rgb":make_rgb(source/"colour.json",rgb)
    else:compile_mask(rgb,options.willow,source,Path("game/data/stretches/gorda/ground.webp"))

if __name__=="__main__":main()
