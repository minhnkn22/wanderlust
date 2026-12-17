from fetch import *
def fetchSky(n):
 quality='2k' if n.startswith('klopp') else '4k'
 f=catalog(n)['hdri'][quality]['hdr']
 cache(n+'-full.hdr',f['url'])
with cf.ThreadPoolExecutor(3) as pool:list(pool.map(fetchSky,'qwantani_sunset_puresky kloofendal_48d_partly_cloudy_puresky kloppenheim_02_puresky'.split()))
