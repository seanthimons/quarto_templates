#!/usr/bin/env bash
# Render a deck to both formats and write PNG contact sheets for visual review.
#
#   scripts/preview.sh [-f prefix] deck.qmd [outdir]
#
# -f picks the format family: epa (default), wireframe or epa-modern, which renders
# <prefix>-pptx and <prefix>-revealjs.
# Writes <outdir>/pptx-NN.png, <outdir>/revealjs-NN.png and the contact sheets
# <outdir>/pptx-sheet.png and <outdir>/revealjs-sheet.png (default outdir:
# _preview/<deck name>). Needs quarto, plus LibreOffice (soffice) for pptx and
# Chrome/Chromium for revealjs; pdftoppm (poppler) and ImageMagick (magick)
# for the images. A missing tool skips that format with a message.
set -euo pipefail

prefix=epa
while getopts f: opt; do
  case $opt in
    f) prefix=$OPTARG ;;
    *) echo "usage: scripts/preview.sh [-f prefix] deck.qmd [outdir]" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))

qmd=${1:?usage: scripts/preview.sh [-f prefix] deck.qmd [outdir]}
dir=$(cd "$(dirname "$qmd")" && pwd)
name=$(basename "$qmd" .qmd)
out=${2:-_preview/$name}
mkdir -p "$out"
out=$(cd "$out" && pwd)

sheet() { # prefix
  if command -v magick >/dev/null; then
    magick montage "$out/$1"-*.png -tile 4x -geometry 480x270+4+4 "$out/$1-sheet.png"
    echo "contact sheet: $out/$1-sheet.png"
  else
    echo "magick (ImageMagick) not found; per-slide images are in $out, no contact sheet" >&2
  fi
}

# PowerPoint: render, convert to PDF with LibreOffice, rasterise.
quarto render "$qmd" --to "$prefix-pptx"
if command -v soffice >/dev/null && command -v pdftoppm >/dev/null; then
  soffice --headless --convert-to pdf --outdir "$out" "$dir/$name.pptx" >/dev/null
  rm -f "$out"/pptx-*.png
  pdftoppm -r 60 -png "$out/$name.pdf" "$out/pptx"
  sheet pptx
else
  echo "soffice or pdftoppm not found; skipping pptx images" >&2
fi

# reveal.js: render, then screenshot each slide at 1920x1080 with headless
# Chrome. (reveal's ?print-pdf mode does not honour this theme's slide CSS.)
quarto render "$qmd" --to "$prefix-revealjs"
chrome=$(command -v google-chrome || command -v chromium || command -v chromium-browser || true)
if [[ -n $chrome ]]; then
  html="$dir/$name.html"
  # Slide ids in document order (title slide, then every level-1/2 slide);
  # reveal.js navigates to #/<id>, which also reaches vertically nested slides.
  mapfile -t ids < <(grep -oE '<section id="[^"]+"[^>]*class="[^"]*(quarto-title-block|slide level[12])' "$html" |
    sed -E 's/<section id="([^"]+)".*/\1/')
  rm -f "$out"/revealjs-*.png
  i=0
  for id in "${ids[@]}"; do
    i=$((i + 1))
    "$chrome" --headless --disable-gpu --no-sandbox --hide-scrollbars \
      --window-size=1920,1080 --virtual-time-budget=4000 \
      --screenshot="$out/$(printf 'revealjs-%02d.png' "$i")" \
      "file://$html#/$id" >/dev/null 2>&1
  done
  sheet revealjs
else
  echo "Chrome/Chromium not found; skipping revealjs images" >&2
fi
