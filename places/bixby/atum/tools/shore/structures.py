"""Platforms, railings and houses. Each wall is drawn from the same segment used by the footing."""
import math
from itertools import pairwise

import numpy as np
import shapely as sh
from shapely.ops import split

from ..kerbside.mesh import unit
from .venue import xyz, right, faces, rounded, clean, solids


def pier(site):
    deck = site.ground.deck
    if not deck: return
    style = site.style.get("pier", {})
    mesh, height = site.mesh, site.ground.deck_height
    plan = dict(ring=deck["ring"], y=deck["y"], ramp=site.ground.ramp)
    site.plan["deck"] = plan
    pieces = [site.ground.platform]
    if plan["ramp"]:
        ramp = plan["ramp"]
        a, b = np.array(ramp["from"]), np.array(ramp["to"])
        n = right(unit(b-a)) * site.ground.platform.length
        for p in (a,b):
            pieces = [q for piece in pieces for q in split(piece, sh.LineString([p-n,p+n])).geoms]
    for piece in pieces:
        mesh.area("timber", list(piece.exterior.coords)[:-1], lambda q: np.array([height(p) for p in q]))
    tint = style.get("rail", "trim")
    thickness = float(style.get("depth", .44))
    gap = float(style.get("post_gap", 2.65))
    repeat = int(style.get("pile_every", 2))
    if gap <= .2 or repeat < 1: raise ValueError("A railing needs positive post spacing")
    ring = np.array(deck["ring"])
    for edge, (a,b) in enumerate(pairwise(np.vstack([ring, ring[0]]))):
        span = math.dist(a,b)
        if span < .025: continue
        n = right(unit(b-a))
        start, end = height(a), height(b)
        mesh.quad("beam", xyz(a,start), xyz(b,end), xyz(b,end-thickness), xyz(a,start-thickness), xyz(n,0), step=6.)
        if edge in style.get("open_edges", []): continue
        site.wall(a,b,max(start,end)+1.07,min(start,end)-.2)
        levels = style.get("rails", [.36,.72,1.055])
        for y in levels:
            if abs(start-end) < .02:
                site.bar(tint, a,b,start+y,.079 if y==levels[-1] else .048,.092)
            else:
                mesh.tube(tint, [xyz(a,start+y),xyz(b,end+y)], .042, 6)
        count = math.ceil(span/gap)
        for i in range(count):
            p = a+(b-a)*i/count
            y = height(p)
            mesh.box(tint,xyz(p,y+.47),[.118,1.24,.118],faces(n))
            if i % repeat: continue
            bottom = float(site.ground.slope(*p))
            if y-bottom < .55: continue
            mesh.tube("pile", [xyz(p,bottom-.45),xyz(p,y-.16)],style.get("pile_radius",.22),8)
            if span > 6:
                # One diagonal knee under the edge girder.
                q = p+unit(b-a)*1.6
                mesh.tube("beam", [xyz(p,y-2.2),xyz(q,y-.27)],.106,5)
    if "gate" in style:
        gate = style["gate"]
        p, t = np.array(gate["at"])[::2], unit(np.array(gate["seaward"]))
        h, top = height(p), gate["height_m"]
        u = right(t)*gate["half_m"]
        for sign in (-1,1):
            q = p+u*sign
            mesh.box("trim",xyz(q,h+top*.5),[.26,top,.26],faces(t))
            mesh.box("frame",xyz(q,h+.195),[.41,.39,.41],faces(t))
            site.posts.append([*rounded(q),.26,h+top,h-.1])
        site.bar("trim",p-u*1.14,p+u*1.14,h+top,.23,.35)
        site.bar("frame",p-u,p+u,h+top+.43,.65,.12)


def opening(point, a, t, span):
    p = np.array(point)
    along = np.clip(np.dot(p-a,t),0,span)
    return np.linalg.norm(p-a-along*t),along


def front(site, opts, a, b, normal, base, top, entry):
    mesh = site.mesh
    span = math.dist(a,b)
    if span < .025: return
    t = unit(b-a)
    finish = opts.get("finish", "wall")
    def face(name, first, last, low, high, push=0.):
        if last <= first or high <= low: return
        p, q = a+first*t+push*normal, a+last*t+push*normal
        mesh.quad(name, xyz(p,low),xyz(q,low),xyz(q,high),xyz(p,high),xyz(normal,0))
    if entry is not None:
        here, wide, y = entry
        x0, x1 = max(0,here-wide/2),min(span,here+wide/2)
        h = min(y+2.6,top-.15)
        face(finish,0,x0,base,top)
        face(finish,x1,span,base,top)
        face(finish,x0,x1,h,top)
        site.wall(a,a+x0*t,top)
        site.wall(a+x1*t,b,top)
        for x in (x0,x1): mesh.box("trim",xyz(a+t*x,(h+y)*.5),[.12,h-y,.24],faces(normal))
        site.bar("trim",a+t*(x0-.1),a+t*(x1+.1),h+.1,.20,.28)
    else:
        face(finish,0,span,base,top)
        site.wall(a,b,top)
    if span<2.1 or not opts.get("windows"): return
    margin = min(.6,span*.1)
    n = max(1,math.floor((span-2*margin)/opts.get("bay",2.8)))
    pitch = (span-2*margin)/n
    wide = min(1.72,.62*pitch)
    y = site.ground.level((a+b)*.5)
    for f in range(min(int(opts.get("levels",5)), max(1,int((top-y)/3.1)))):
        floor = y+f*3.16
        low,high = floor+.88,min(floor+2.41,top-.46)
        if high-low < .72: continue
        for i in range(n):
            x = margin+(i+.5)*pitch
            if f==0 and entry is not None and abs(x-entry[0])<entry[1]*.5+wide*.5+.15: continue
            first, last = x-wide*.5,x+wide*.5
            if first<.15 or last>span-.15: continue
            face("trim",first-.066,last+.066,low-.09,high+.10,.028)
            face("glass",first,last,low,high,.042)
            face("frame",x-.023,x+.023,low,high,.055)
            face("frame",first,last,high-.4,high-.35,.054)
            if opts.get("sills"):
                p = a+t*x+normal*.078
                mesh.box("trim",xyz(p,low-.076),[wide+.22,.14,.24],faces(normal))
    if opts.get("eave"):
        site.bar("trim",a+normal*.078,b+normal*.078,top-.17,.24,.34)


def buildings(site):
    style = site.style.get("buildings", {})
    details = style.get("details", {})
    around = np.array(style.get("around",site.data.get("bay",{}).get("at",[0.,0.,0.])))
    focus = sh.Point(around[[0,-1]])
    for row in site.features.get("buildings",[]):
        key = row["id"]
        if key in style.get("omit",[]) or row["kind"]=="roof": continue
        for g in solids(clean(row["ring"])):
            # Exterior in clockwise mathematical order, so its left normal faces out.
            shape = sh.geometry.polygon.orient(g,sign=-1.)
            pts = np.array(shape.exterior.coords)
            opts = {"windows":shape.distance(focus)<style.get("reach",65.),**details.get(key,{})}
            if not opts.get("height_m",row.get("height_m")): continue
            y = np.array([site.ground.level(p)for p in pts[:-1]])
            top = float(np.median(y))+float(opts.get("height_m",row["height_m"]))
            base = float(min(y)-.36)
            entry = None
            if "door" in opts:
                door = opts["door"]
                target = np.asarray(door["at"])
                near, along, entry = min((*opening(target,a,unit(b-a),math.dist(a,b)),i) for i,(a,b) in enumerate(pairwise(pts)))
                if near>4: raise ValueError("The door is too far from its building")
                at = pts[entry]+unit(pts[entry+1]-pts[entry])*along
                datum = site.ground.level(at)
                site.plan.setdefault("doors",{})[key] = dict(at=rounded(xyz(at,datum)), face=rounded(right(unit(pts[entry+1]-pts[entry]))), width=door["width"])
            for i,(a,b) in enumerate(pairwise(pts)):
                front(site,opts,a,b,right(unit(b-a)),base,top,(along,door["width"],datum) if entry==i else None)
            if opts.get("gable"):
                gable(site,pts[:-1],opts,top)
            else:
                site.mesh.area(opts.get("roof","roof"),pts[:-1],lambda p:np.full(len(p),top))
            if entry is None: site.plan.setdefault("solid", []).append([rounded(p) for p in pts[:-1]])
            site.plan["buildings"] += 1


def gable(site, ring, opts, base):
    """A pitched roof on a four-corner footprint. The ridge follows the long dimension."""
    if len(ring) != 4:
        raise ValueError("A pitched roof needs a quadrangle")
    if np.linalg.norm(ring[0]-ring[1]) > np.linalg.norm(ring[0]-ring[3]):
        ring = np.roll(ring, 1, axis=0)
    rise = opts["gable"]
    finish = opts.get("roof", "roof")
    a, b, c, d = ring
    first, last = (a+b)*.5, (c+d)*.5
    top = base + rise
    for left, right_, mid, away in ((a,b,first,first-last), (c,d,last,last-first)):
        up = xyz(unit(away), 0)
        wide = math.dist(left, right_)
        site.mesh.add(opts.get("finish","wall"), [xyz(left,base),xyz(right_,base),xyz(mid,top)], [up]*3,
                      [[0,0],[wide,0],[wide*.5,rise]], [[0,1,2]])
        for q in [left, right_]:
            site.mesh.tube("trim",[xyz(q,base), xyz(mid,top)],.087,6)
        if opts.get("vent") and rise>.78:
            out = mid + unit(away)*.066
            for y in np.arange(.28,rise*.64,.12):
                site.mesh.box("frame",xyz(out,base+y),[.76,.065,.075],faces(away))
    for p,q in ((a,d),(b,c)):
        site.mesh.quad(finish, xyz(p,base),xyz(q,base),xyz(last,top),xyz(first,top),[0,1,0])
        site.bar("trim",p,q,base-.04,.165,.19)
    site.bar(finish,first,last,top+.045,.093,.14)


def beacon(site):
    """An attached hall and tapered tower. Gallery and lantern sections are part of the place's profile."""
    spec = site.style.get("light")
    if not spec: return
    t = unit(np.asarray(spec["axis"]))
    x = -right(t)
    tower, hall = spec["tower"], spec["hall"]
    p = np.array(tower["at"])[::2]
    base = float(tower["at"][1])
    def rectangle(place, inset=0.):
        w,d = np.array(place["size"])*.5-inset
        mid = np.array(place["at"])[::2]
        return np.array([mid-x*w-t*d,mid-x*w+t*d,mid+x*w+t*d,mid+x*w-t*d])
    y = base + hall["wall_m"]
    walls = rectangle(hall)
    opts = {"finish":spec.get("finish","wall"), "roof":spec.get("roof","roof"),
            "windows":True, "eave":True, "sills":True, "gable":hall["ridge_m"]-hall["wall_m"], "vent":True}
    for a,b in pairwise(np.vstack([walls,walls[0]])):
        front(site,opts,a,b,right(unit(b-a)),base-.46,y,None)
    gable(site,walls,opts,y)
    floor, crown = rectangle(tower), rectangle(tower,tower["taper_m"])
    top = base + tower["wall_m"]
    for i in range(4):
        a,b = floor[i-1], floor[i]
        way = right(unit(b-a))
        site.mesh.quad(opts["finish"],xyz(a,base-.14),xyz(b,base-.14),xyz(crown[i],top),xyz(crown[i-1],top),xyz(way,0))
        site.wall(a,b,top)
        site.bar("trim",a,b,base+.14,.30,.155)
    for ring in (walls, floor): site.plan.setdefault("solid",[]).append([rounded(q) for q in ring])
    site.plan["buildings"] += 1
    for high in tower.get("openings",[]):
        curve = tower["taper_m"]/tower["wall_m"]
        def pane(width, low, up, lift, finish):
            def corner(w, y):
                at=p-t*(tower["size"][1]*.5-y*curve+lift)+x*w
                return xyz(at,base+y)
            site.mesh.quad(finish,corner(-width,low),corner(width,low),corner(width,up),corner(-width,up),xyz(-t,0))
        pane(.32,high-.58,high+.59,.04,"trim")
        pane(.24,high-.47,high+.49,.063,"glass")
        pane(.03,high-.47,high+.49,.071,"trim")
        pane(.24,high-.04,high+.03,.078,"trim")
    for y,w,thickness,finish in spec["gallery"]:
        site.mesh.box(finish,xyz(p,base+y),[w,thickness,w],faces(t))
    rail = spec["rail"]
    for along,away in ((x,t),(t,-x),(-x,-t),(-t,x)):
        a,b = (p+rail["half"]*(away+s*along) for s in (-1,1))
        site.mesh.tube("trim",[xyz(a,base+rail["foot"]),xyz(a,base+rail["top"])],.033,6)
        for h in rail["bars"]:
            site.mesh.tube("trim",[xyz(a,base+h),xyz(b,base+h)],.022,6)
    for h0,h1,r0,r1,finish,detail in spec["bands"]:
        for i in range(spec["facets"]):
            def corner(j, h, r):
                angle = (j+.5)*math.tau/spec["facets"]
                return xyz(p+(x*math.cos(angle)+t*math.sin(angle))*r,base+h)
            a,b,c,d = corner(i,h0,r0),corner(i+1,h0,r0),corner(i+1,h1,r1),corner(i,h1,r1)
            site.mesh.quad(finish,a,b,c,d,xyz((np.array(a)[::2]+np.array(b)[::2])*.5-p,0))
            if detail: site.mesh.tube(detail,[a,d],.045,5)
    for finish,profile in spec["spire"]:
        site.mesh.lathe(finish,*p,[(r,base+h) for r,h in profile],12)
    if "mast" in spec:
        at = np.array(spec["mast"])[::2]
        y = site.ground.level(at)
        h = y+spec["mast_m"]
        site.mesh.box("trim",xyz(at,y+.06),[.36,.18,.36],faces(t))
        site.mesh.tube("trim",[xyz(at,y-.25),xyz(at,h)],[.075,.042],10,ends=True)
        site.posts.append(rounded([*at,.36,h,y-.3]))
