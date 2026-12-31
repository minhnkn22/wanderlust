"""Shared exterior props and measured vegetation for the venue writer."""
import math
import random
from itertools import pairwise

import numpy as np
import shapely as sh

from .quay import equip, paint
from .venue import clean, faces, right, rounded, unit, xyz


def trees(site):
    style, features = site.style, site.features
    if not style.get("tree"): return
    # Filter observed crowns whose centroids are physically impossible places to grow a trunk.
    keep_clear = [site.ground.platform]
    for k in ("lots", "buildings"):
        keep_clear.extend(clean(row["ring"]) for row in features.get(k, []))
    for k in ("trails","roads"):
        keep_clear.extend(sh.LineString(row["points"]).buffer(row["width_m"]*.5+.45) for row in features.get(k, []))
    for path in site.style.get("keep_clear", []):
        keep_clear.append(sh.LineString(path).buffer(.9))
    for p in site.data.get("anchors",{}).values(): keep_clear.append(sh.Point(p[0],p[-1]).buffer(1.8))
    mask = sh.union_all(keep_clear,grid_size=.05)
    sh.prepare(mask)
    found, trunks = {}, {}
    rng = random.Random(style.get("seed", 67))
    rows = [(*f["at"],4.2) for f in features.get("trees",[])] + list(site.data.get("crown_xzr", []))
    for x,z,r in rows:
        if sh.intersects_xy(mask, x,z): continue
        y = site.ground.level([x,z])
        if site.ground.water is not None and y < site.ground.water+.5: continue
        scale = max(.50,min(r/5.,1.39))
        found.setdefault(style["tree"],[]).extend(rounded([x,y-.18,z,rng.uniform(-math.pi,math.pi),scale]))
        trunks.setdefault(style["tree"], []).append(rounded([x,z,.36*scale,y+6.,y-.3]))
    # A coarser layer of scrub or wood, using mapped polygons. Species, density and trunk positions are supplied choices.
    kinds = style.get("growth", {})
    limit = style.get("plant_limit",300)
    used = 0
    for area in features.get("ground",[]):
        if area["kind"] not in kinds or used >= limit: continue
        spec = kinds[area["kind"]]
        g = clean(area["ring"])
        sh.prepare(g)
        lo,top,hi,bottom=g.bounds
        spread = max(1.,spec["spacing"])
        for x_ in np.arange(lo+spread*.5,hi,spread):
            if used>=limit: break
            for z_ in np.arange(top+spread*.5,bottom,spread):
                if used>=limit: break
                x = float(x_ + spread*rng.uniform(-.42,.42))
                z = float(z_ + spread*rng.uniform(-.42,.42))
                if not sh.contains_xy(g,x,z) or sh.intersects_xy(mask,x,z): continue
                y=site.ground.level([x,z])
                if site.ground.water is not None and y<site.ground.water+.5: continue
                scale=rng.uniform(.68,1.13)*spec.get("scale",1.)
                found.setdefault(spec["kind"],[]).extend(rounded([x,y-.14,z,rng.uniform(-math.pi,math.pi),scale]))
                if spec.get("trunk",False): trunks.setdefault(spec["kind"], []).append(rounded([x,z,.31*scale,y+5,y-.32]))
                used+=1
    if found: site.plan["trees"] = found
    if trunks: site.plan["trunks"] = trunks


def fence(site, row):
    length = row.get("pitch",2.65)
    high = row.get("height",1.)
    p = np.asarray(row["points"])
    n = 0
    for a,b in pairwise(p):
        steps = max(1,math.ceil(math.dist(a,b)/length))
        posts = np.linspace(a,b,steps+1)
        for c,d in pairwise(posts):
            y, z = site.ground.level(c), site.ground.level(d)
            if not n: site.mesh.box("beam",xyz(c,y+high*.42),[.13,high*1.32,.13])
            site.mesh.box("beam",xyz(d,z+high*.42),[.13,high*1.32,.13])
            for level in [.43,.94]:
                site.mesh.tube("lath",[xyz(c,y+high*level),xyz(d,z+high*level)],.057,6)
            site.wall(c,d,max(y,z)+high)
            n+=1


def lamp_rows(site):
    pitch = site.style.get("pier",{}).get("lamp_every")
    if not pitch or not site.ground.deck: return
    rows = []
    style = site.style["pier"]
    ring = np.array(site.ground.deck["ring"])
    for i,(a,b)in enumerate(pairwise(np.vstack([ring,ring[0]]))):
        if i in style.get("open_edges",[]):continue
        span = math.dist(a,b)
        if span<pitch*.67: continue
        inward = -right(unit(b-a))
        for distance in np.arange(pitch*.5,span-1.,pitch):
            p = a+unit(b-a)*distance+inward*.075
            y = site.ground.deck_height(p)+style.get("lamp_height",.84)
            rows.append(rounded([*xyz(p,y),*inward]))
    if rows: site.plan["lamps"] = rows


def notices(site):
    signs = []
    for row in site.style.get("signs", []):
        p, d = np.array(row["at"]), unit(np.array(row["face"]))
        wide = row["width"]
        y = site.ground.level(p)
        h = y + row["height"]
        tall = min(.67, wide*.185)
        if row.get("letters"):
            site.mesh.box("trim",xyz(p,y+.14),[wide+.65,.32,.82],faces(d))
            site.block(p,d,wide+.65,.82,h+.98,y-.1)
            signs.append(dict(at=rounded(xyz(p,y+.30)),face=rounded(d),text=row["text"],width=wide,letters=True,
                              depth=row.get("depth",.34),tone=row.get("tone","297493")))
            continue
        site.mesh.box("frame",xyz(p,h),[wide,tall,.073],faces(d))
        if row.get("posts"):
            for sign in (-1,1):
                q = p+right(d)*(sign*wide*.37)
                site.mesh.box("beam",xyz(q,(h+y)*.5),[.09,h-y,.09],faces(d))
                site.posts.append(rounded([*q,.09,h,y]))
        signs.append(dict(at=rounded(xyz(p+d*.042,h)),face=rounded(d),text=row["text"],width=wide,height=tall))
    if signs:site.plan["signs"]=signs


def stripes(site):
    rows = site.style.get("markings",[])
    if not rows:return
    patches = []
    for r in rows:
        p = np.array(r["at"])[[0,-1]]
        t = unit(np.asarray(r["nose"]))
        start = p + right(t)*(r.get("width", 3. if "post" in r else 2.4)*.5)
        end = start + t*2.31
        patches.append(sh.LineString([start-t*2.31, end]).buffer(.05,cap_style="flat"))
    paint(site, sh.union_all(patches), "edge", .039)


def fit(site):
    trees(site)
    for item in site.style.get("fences",[]): fence(site,item)
    lamp_rows(site)
    notices(site)
    stripes(site)
    equip(site)
    for key in ("boats","beach"):
        if key in site.style:site.plan[key]=site.style[key]
