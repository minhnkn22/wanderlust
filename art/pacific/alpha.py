from fetch import *
trees='island_tree_02 tree_small_02 wild_rooibos_bush jacaranda_tree grass_medium_01 island_tree_01'.split()
def alpha(n):
 d=catalog(n)
 key=next(k for k in d if 'alpha' in k.lower())
 print(n,list(d[key]['1k']))
 cache(n+'/alpha.png',d[key]['1k']['png']['url'])
if __name__=='__main__':
 with cf.ThreadPoolExecutor(5) as pool:list(pool.map(alpha,trees))
