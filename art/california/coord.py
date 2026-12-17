from pyproj import Transformer
import json,numpy as np
from shapely.geometry import LineString,Point
from pathlib import Path
src=Path(__file__).resolve().parents[2]/'src'
proj=Transformer.from_crs(3857,4326,always_xy=True)
def tolocal(x,y):
 lon,lat=proj.transform(x,y)
 return (lon+118.497)*90600,(34.011-lat)*111100
line=LineString([p[:2] for p in json.load(open(src/'data/road.json'))['points']])
