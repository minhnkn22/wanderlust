B="34.0060,-118.5110,34.0350,-118.4500"
Q="[out:xml][timeout:170];(way[highway]($B);node[highway]($B);way[building]($B);relation[building]($B);way[natural]($B);relation[natural]($B);way[leisure]($B);relation[leisure]($B);way[landuse]($B);relation[landuse]($B);node[natural=tree]($B);way[barrier]($B);way[man_made]($B);relation[restriction]($B););(._;>;);out;"
curl -sS -m 200 -A "generic-client/1.0" -o map.osm --data-urlencode "data=$Q" https://overpass-api.de/api/interpreter; ls -la map.osm; head -c 300 map.osm
