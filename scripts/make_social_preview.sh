#!/bin/bash
# Erzeugt das Vorschaubild für GitHub (docs/social-preview.png, 1280 × 640 Pixel).
#
# GitHub zeigt es, wenn jemand einen Link zum Repository teilt. Hochladen lässt
# es sich nur von Hand: Repository → Settings → General → Social preview.
#
# Es besteht aus App-Symbol, Name, Claim, Monogramm und einem englischen
# Screenshot. Benötigt werden rsvg-convert und ImageMagick:
#   brew install librsvg imagemagick
#
# Aufruf aus dem Projektordner:  ./scripts/make_social_preview.sh

set -euo pipefail
cd "$(dirname "$0")/.."

NAME="Semikolon"
LINE1="Your data,"
LINE2="just as it is."
SCREENSHOT="docs/screenshots/store/en/1-tabelle.png"
ICON="Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png"
MONOGRAM="Resources/Monogram.png"
OUT="docs/social-preview.png"

for tool in rsvg-convert magick; do
    command -v "$tool" >/dev/null || { echo "Fehlt: $tool (brew install librsvg imagemagick)" >&2; exit 1; }
done

# rsvg-convert liest Bilder nur aus dem Ordner der SVG-Datei; darum ein Arbeitsordner.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
magick "$SCREENSHOT" -resize 1240x "$work/shot.png"
magick "$ICON" -resize 208x208 "$work/icon.png"
cp "$MONOGRAM" "$work/monogram.png"

FONT="Helvetica Neue, Helvetica, Arial, sans-serif"
cat > "$work/preview.svg" <<EOF
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1280" height="640" viewBox="0 0 1280 640">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6f6f9"/><stop offset="1" stop-color="#d5dce7"/></linearGradient>
<clipPath id="c"><rect x="610" y="130" width="620" height="388" rx="14"/></clipPath>
<filter id="s" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="14" stdDeviation="16" flood-color="#1e293b" flood-opacity="0.28"/></filter>
</defs>
<rect width="1280" height="640" fill="url(#bg)"/>
<image x="64" y="72" width="104" height="104" xlink:href="icon.png"/>
<text x="64" y="262" font-family="$FONT" font-size="82" font-weight="700" fill="#1e293b">$NAME</text>
<text x="66" y="328" font-family="$FONT" font-size="33" fill="#475569">$LINE1</text>
<text x="66" y="372" font-family="$FONT" font-size="33" fill="#475569">$LINE2</text>
<text x="66" y="440" font-family="$FONT" font-size="24" fill="#64748b">Free · Open Source · macOS</text>
<image x="57" y="529" width="58" height="58" xlink:href="monogram.png"/>
<text x="126" y="567" font-family="$FONT" font-size="26" font-weight="700" fill="#475569">SR Projects</text>
<rect x="610" y="130" width="620" height="388" rx="14" fill="#fff" filter="url(#s)"/>
<image x="610" y="130" width="620" height="388" preserveAspectRatio="xMidYMid slice" clip-path="url(#c)" xlink:href="shot.png"/>
<rect x="610.5" y="130.5" width="619" height="387" rx="14" fill="none" stroke="#aab2bf" stroke-opacity="0.8"/>
</svg>
EOF
rsvg-convert -w 1280 -h 640 "$work/preview.svg" -o "$OUT"
echo "Geschrieben: $OUT"
