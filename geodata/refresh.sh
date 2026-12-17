#!/bin/sh
set -eu
cd "$(dirname "$0")"
curl -fsSL https://tiles.openfreemap.org/planet -o freemap.json
curl -fsSL https://www2.census.gov/geo/tiger/TIGER2024/PRISECROADS/tl_2024_06_prisecroads.zip -o primary.zip
curl -fsSL https://www2.census.gov/geo/tiger/TIGER2024/ROADS/tl_2024_06075_roads.zip -o SF.zip
curl -fsSL https://www2.census.gov/geo/tiger/GENZ2024/shp/cb_2024_us_state_500k.zip -o coastline.zip
python extract.py
python route.py
python prepare.py
python strip.py
python streets.py
python waypoints.py
