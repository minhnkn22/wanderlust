set -eu
for f in island_tree_02 tree_small_02 wild_rooibos_bush jacaranda_tree grass_medium_01 island_tree_01; do
 blender -b -t 3 -P nursery.py -- "$f" >> bake.log 2>&1
 convert "$f.png" -trim +repage -quality 90 "$f.webp"
done
