set -eu
target="$1"
curl -fsSL https://dl.polyhaven.org/file/ph-assets/Models/png/1k/shrub_02/shrub_02_alpha_1k.png -o alpha.png
for k in coastal_cliff_01 coastal_cliff_02 coast_rocks_02 grass_bermuda_01 shrub_02; do
  p="$k/textures/$k"
  convert ${p}_diff_1k.jpg \( ${p}_arm_1k.jpg -channel R -separate +channel \) -compose multiply -composite -quality 86 "$target/$k.webp"
  if [ "$k" = shrub_02 ]; then
    convert ${p}_diff_1k.jpg alpha.png -compose CopyOpacity -composite -quality 86 "$target/$k.webp"
  elif [ "$k" != grass_bermuda_01 ]; then
    convert ${p}_nor_gl_1k.jpg -resize 768x -quality 84 "$target/${k}_n.webp"
  fi
done
k=grass_bermuda_01
curl -fsSL https://dl.polyhaven.org/file/ph-assets/Models/png/1k/$k/${k}_alpha_1k.png -o blades.png
convert "$k/textures/${k}_diff_1k.jpg" blades.png -compose CopyOpacity -composite -quality 89 "$target/$k.webp"
