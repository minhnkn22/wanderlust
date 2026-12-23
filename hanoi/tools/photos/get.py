"""python3 tools/photos/get.py tools/photos/queue.txt private/photos: files of Wikimedia Commons with licence, author and date from their pages, one at a time. The queue may grow while it runs."""
import sys,json,time,re,html,hashlib,urllib.parse,urllib.request,urllib.error,os
UA={"User-Agent":"AtumWorldPhotoTool/1.0 (open source research tool)"}
q,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True); idx=out+"/index.json"; rows=json.load(open(idx)) if os.path.exists(idx) else {}
def get(u):
    for k in range(14):
        try: time.sleep(1.5); return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=90).read()
        except urllib.error.HTTPError as e:
            if e.code!=429: print("skip",e.code,u,flush=True); return None
            w=min(int(e.headers.get("Retry-After") or 10),660)+3; print("wait",w,flush=True); time.sleep(w)
        except Exception as e: print("err",e,flush=True); time.sleep(5)
strip=lambda s:html.unescape(re.sub(r"\s+"," ",re.sub("<[^>]+>"," ",s))).strip()
idle=0; late=[]; last=False
while idle<120:
    todo=[l.rstrip("\n").split("\t") for l in open(q) if l.strip()]; todo=[t for t in todo if t[1] not in rows and t[1] not in late]
    if not todo and late and not last: last=True; late=[]; continue
    if not todo: idle+=1; time.sleep(5); continue
    idle=0; model,name=todo[0]; n=name.replace(" ","_"); n=n[0].upper()+n[1:]; h=hashlib.md5(n.encode()).hexdigest()
    page="https://commons.wikimedia.org/wiki/File:"+urllib.parse.quote(n); t=(get(page) or b"").decode()
    f=lambda i:(lambda m:strip(m[1])[:300] if m else "")(re.search(r'<t[dh][^>]*>\s*'+{"fileinfotpl_aut":"Author","fileinfotpl_date":"Date","fileinfotpl_desc":"Description"}[i]+r'\s*</t[dh]>\s*<td[^>]*>(.*?)</td>',t,re.S))
    blocks="".join(t[m.start():m.start()+2500] for m in re.finditer("licensetpl",t))
    lurl=sorted({x.rstrip("/") for x in re.findall(r"https?://creativecommons.org/(?:licenses|publicdomain)/[a-z\-]+/[0-9.]+",blocks)}); lic=[x.split("creativecommons.org/")[1].replace("licenses/","CC ").replace("publicdomain/zero","CC0") for x in lurl] or (["public domain"] if "public domain" in blocks.lower() else [])
    exif={k:strip(m[1]) for k in ("exif-model","exif-focallength","exif-focallengthin35mmfilm","exif-datetimeoriginal","exif-orientation") if (m:=re.search(r'class="'+k+r'(?: [^"]*)?".*?<td[^>]*>(.*?)</td>',t,re.S))}
    size=max(re.finditer(r"([\d,]+) × ([\d,]+) pixels",t),key=lambda m:int(m[1].replace(",","")),default=None); wide=int(size[1].replace(",","")) if size else 0
    data=None; want=[w for w in ((3840,1920,1280,960) if model=="vf7" else (1920,1280,960)) if w<wide] if wide else [1280]
    for w in want[:1]: data=get(f"https://thumb.wikimedia.org/wikipedia/commons/thumb/{h[0]}/{h[:2]}/{urllib.parse.quote(n)}/{w}px-{urllib.parse.quote(n)}")
    if not data and not want and last: data=get(f"https://upload.wikimedia.org/wikipedia/commons/{h[0]}/{h[:2]}/"+urllib.parse.quote(n))
    if not data and not want and not last: late.append(name); print("later",name,flush=True); continue
    r=dict(model=model,title=name,page=page,licence=lic,licence_url=lurl,author=f("fileinfotpl_aut"),date=f("fileinfotpl_date"),about=f("fileinfotpl_desc"),original=[int(x.replace(",","")) for x in size.groups()] if size else None,exif=exif,taken="2026-12-23")
    if data:
        os.makedirs(f"{out}/{model}",exist_ok=True); p=f"{model}/"+re.sub(r"[^\w.\-]+","_",name); open(f"{out}/{p}","wb").write(data); r.update(file=p,bytes=len(data),sha256=hashlib.sha256(data).hexdigest())
    rows[name]=r; json.dump(rows,open(idx,"w"),ensure_ascii=False,indent=1); print(model,name,lic,len(data or b""),flush=True)
