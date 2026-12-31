"""Markings, public fixtures and safety equipment on a paved or timber quay."""
import math

import numpy as np
import shapely as sh

from .venue import faces, right, rounded, solids, unit, xyz


def paint(site, patch, finish="edge", height=.04):
    """A painted strip on the ground, continuing over a quay without dropping to the bed below."""
    if site.ground.deck:
        for g in solids(patch.intersection(site.ground.platform)):
            ring = np.asarray(g.exterior.coords)[:-1]
            site.mesh.area(finish, ring, lambda points: np.array([site.ground.deck_height(p)+height for p in points]))
        patch = patch.difference(site.ground.platform)
    site.ground.band(site.mesh, finish, patch, height)


def road(site):
    """A road painted on a deck. The timber and pitch of the deck continue under it."""
    if not site.ground.deck: return
    opts = site.style.get("pier", {}).get("paint", {})
    for row in site.features.get("roads", []):
        if row["id"] not in opts.get("ways", []): continue
        line = sh.LineString(row["points"])
        at = row["width_m"]*.5
        for side in (-1., 1.):
            edge = line.offset_curve(side*(at-.10))
            if not edge.is_empty:
                paint(site, edge.buffer(.05, cap_style="flat").intersection(site.ground.platform), "edge", .018)
        if not row.get("flow") and row.get("lanes",1)>1:
            paint(site,line.buffer(.055,cap_style="flat").intersection(site.ground.platform),"stripe",.02)


def lifesaver(site, row):
    """Ring with alternating tape bands, hand line, cradle and painted backboard."""
    at = np.asarray(row["at"])
    forward = unit(np.asarray(row["face"]))
    u = -right(forward)
    y = site.ground.level(at)
    yaw = faces(forward)
    place = lambda offset, h, along: xyz(at+forward*along+u*offset, y+h)
    high = row.get("height",1.574)
    r = row.get("radius",.282)
    w = row.get("tube",.083)
    box = (r+w)*2+.15
    site.mesh.box("metal",place(0,high-.39,-.10),[.137,.47,.133],yaw)
    site.mesh.box("case",place(0,high,-.06),[box,box+.032,.076],yaw)
    site.mesh.box("trim",place(0,high+box*.5+.024,.03),[box+.075,.053,.287],yaw)
    for k in range(8):
        start = k * math.pi*.25
        half = math.pi / (16 if k%2 else 5+1/3)
        arc = np.linspace(start-half,start+half,5 if k%2 else 8)
        ps = [place(r*math.cos(a),high+r*math.sin(a),.093) for a in arc]
        site.mesh.tube("linen" if k%2 else "safety",ps,w,7)
    def rope(a):
        span = r + w*.78 + .06*math.cos(2*a)**2
        return place(span*math.cos(a),high+span*math.sin(a),.109)
    site.mesh.tube("linen",[rope(a) for a in np.linspace(0.,math.tau,33)],.011,4)
    for wide,tall in ((.057,.22),(.22,.057)):
        site.mesh.box("linen",place(0,high,-.012),[wide,tall,.018],yaw)


def scopes(site, row):
    """Paired eyepieces and barrels on a cast pedestal."""
    p,t = np.array(row["at"]), unit(np.asarray(row["face"]))
    y = site.ground.level(p)
    high = row.get("height",1.54)
    site.mesh.tube("metal",[xyz(p,y-.15),xyz(p,y+.08),xyz(p,y+.14),xyz(p,y+high-.12)],[.2,.2,.083,.069],10)
    site.mesh.box("frame",xyz(p,y+high-.05),[.347,.252,.318],faces(t))
    for side in (-1,1):
        at = p + right(t)*side*.085
        site.mesh.tube("trim",[xyz(at-t*.22,y+high),xyz(at+t*.24,y+high)],[.048,.093],12)
        site.mesh.tube("glass",[xyz(at+t*.24,y+high),xyz(at+t*.263,y+high)],.086,12,True)
        site.mesh.tube("rubber",[xyz(at-t*.279,y+high),xyz(at-t*.22,y+high)],.052,10,True)
    site.posts.append(rounded([*p,.39,y+high+.12,y-.1]))


def lighting(site, rows):
    lamps=[]
    for row in rows:
        p = np.array(row["at"])
        y = site.ground.level(p)
        direction = unit(np.asarray(row["face"]))
        lamps.append(rounded([*xyz(p,y),*direction]))
        site.posts.append(rounded([*p,.24,y+5.,y-.25]))
    if lamps: site.plan["street_lamps"] = dict(at=lamps,style=site.style.get("lamp_style",{}))


def equip(site):
    road(site)
    lighting(site,site.style.get("street_lamps",[]))
    for row in site.style.get("lifesavers",[]): lifesaver(site,row)
    for row in site.style.get("viewers",[]): scopes(site,row)
