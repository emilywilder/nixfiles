# Builds a WhiteSur GRUB theme with a custom background.
# Expects: $src (grub2-themes checkout), $image, $width, $height, $out
set -eu

# Pick the closest size of WhiteSur's icons, fonts and layout.
if   [ "$height" -le 1080 ]; then size=1080p; menuFont=16; termFont=16
elif [ "$height" -le 1440 ]; then size=2k;    menuFont=24; termFont=24
else                              size=4k;    menuFont=32; termFont=32
fi

mkdir -p "$out"
cp -r "$src/assets/assets-whitesur/icons-$size" "$out/icons"
cp "$src/assets/assets-select/select-$size/"*.png "$out/"
cp "$src/assets/info-$size.png" "$out/info.png"
cp "$src/common/dejavu_sans_$menuFont.pf2" "$src/common/unifont-$termFont.pf2" "$out/"
chmod -R u+w "$out"

sed -e "s/^terminal-font:.*/terminal-font: \"Unifont Regular $termFont\"/" \
    -e 's/"#cccccc"/"#e6e6e6"/' \
    "$src/config/theme-$size.txt" > "$out/theme.txt"

# Background for the GRUB command line.
magick -size 8x8 'xc:rgba(0,0,0,0.8)' -strip "PNG32:$out/terminal_box_c.png"

# WhiteSur's wallpaper has a frosted glass panel painted into it.
# Paint the same panel into the custom image.
work=$(mktemp -d)
full="${width}x${height}"
x0=$(( width / 4 ));             x1=$(( width * 3 / 4 ))
y0=$(( height * 236 / 1000 ));   y1=$(( height * 764 / 1000 ))
radius=$(( height / 15 ))

magick "$image" -auto-orient -resize "$full^" -gravity center -extent "$full" \
  -alpha off -colorspace sRGB -strip "$work/base.png"
magick "$work/base.png" -resize 10% -blur 0x6 -resize "$full!" \
  -fill black -colorize 35 "$work/frost.png"
magick -size "$full" xc:black -fill white \
  -draw "roundrectangle $x0,$y0 $x1,$y1 $radius,$radius" "$work/mask.png"
magick "$work/mask.png" -resize 25% -blur "0x$(( height / 216 ))" -resize "$full!" \
  -evaluate multiply 0.5 "$work/shadow.png"
magick -size "$full" xc:black "$work/black.png"
magick "$work/base.png" "$work/black.png" "$work/shadow.png" -composite "$work/shaded.png"
# GRUB can't read progressive JPEGs, hence -interlace none.
magick "$work/shaded.png" "$work/frost.png" "$work/mask.png" -composite \
  -interlace none -sampling-factor 4:2:0 -quality 90 "$out/background.jpg"
