set -eu
dest=$1
for k in shrub_03 shrub_04 sand_rocks_small_01 coast_land_rocks_04 coastal_cliff_04; do
 src="$k/textures/$k"
 if [[ $k == shrub* ]]; then convert "${src}_diff_1k.jpg" "${k}alpha.png" -compose copyopacity -composite -resize 768x -quality 88 "$dest/$k.webp";else
 convert "${src}_diff_1k.jpg" \( "${src}_arm_1k.jpg" -channel R -separate +channel \) -compose multiply -composite -quality 86 "$dest/$k.webp"
 convert "${src}_nor_gl_1k.jpg" -resize 768x -quality 83 "$dest/${k}_n.webp"
 fi
done
for k in asphalt_06 worn_asphalt coast_sand_02 damp_beach_sand olive_veneer white_stucco leather_white fabric_leather_01 palm_tree_bark gravel_road;do
 src="$k/textures/$k"
 convert "${src}_diff_1k.jpg" -quality 88 "$dest/$k.webp"
 case "$k" in asphalt_06|damp_beach_sand|white_stucco|palm_tree_bark|gravel_road) continue;; esac
 convert "${src}_nor_gl_1k.jpg" -resize 768x -quality 88 "$dest/${k}_n.webp"
done
for n in kiara_interior illovo_beach_balcony lythwood_lounge;do
 curl -fsSL --retry 2 https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/${n}_1k.hdr -o "$n.hdr"
 convert "$n.hdr" -colorspace sRGB -quality 86 "$dest/$n.webp"
done
