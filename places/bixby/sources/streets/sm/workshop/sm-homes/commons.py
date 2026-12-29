import json,sys,urllib.request,urllib.parse
def api(**q):
    q.update(format="json",action="query"); r=urllib.request.Request("https://commons.wikimedia.org/w/api.php?"+urllib.parse.urlencode(q),headers={"User-Agent":"generic-client/1.0"}); return json.load(urllib.request.urlopen(r,timeout=30))
seen=set()
for s in sys.argv[1:]:
    if s.startswith("geo:"): la,lo,rad=s[4:].split(","); d=api(generator="geosearch",ggscoord=la+"|"+lo,ggsradius=rad,ggslimit=80,ggsnamespace=6,prop="imageinfo",iiprop="url|extmetadata|size",iiurlwidth=800)
    else: d=api(generator="search",gsrsearch=s,gsrnamespace=6,gsrlimit=25,prop="imageinfo",iiprop="url|extmetadata|size",iiurlwidth=800)
    for p in d.get("query",{}).get("pages",{}).values():
        if p["title"] in seen or not p.get("imageinfo"): continue
        seen.add(p["title"]); i=p["imageinfo"][0]; print(p["title"][5:][:90],"|",i["extmetadata"].get("LicenseShortName",{}).get("value"),"|",i["width"],"|",i.get("thumburl"))
