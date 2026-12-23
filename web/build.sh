#!/bin/bash
# Rebuilds the web versions of the cat from the app's pixel art (Sources/Sprites.swift):
#   web/out/touchbar-cat.svg  animated strip for a GitHub profile README (CSS only, no scripts)
#   web/out/cat.js            interactive cat for a website: <script src="cat.js" defer></script>
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p web/out
python3 - <<'PY'
import re, json
src = open("Sources/Sprites.swift").read()
sprites = {}
for name, body in re.findall(r'static let (\w+) = Sprite\(\[(.*?)\]\)', src, re.S):
    rows = re.findall(r'"([^"]*)"', body)
    w = max(map(len, rows))
    sprites[name] = [r.ljust(w, ".") for r in rows]
colors = {ch: "#%02x%02x%02x" % tuple(round(float(v) * 255) for v in rgb)
          for ch, *rgb in re.findall(r'"(\w)": NSColor\(srgbRed: ([\d.]+), green: ([\d.]+), blue: ([\d.]+)', src)}
art = {"colors": colors, "sprites": sprites}
json.dump(art, open("web/out/sprites.json", "w"))
js = open("web/cat.template.js").read().replace("__ART__", json.dumps(art, separators=(",", ":")))
open("web/out/cat.js", "w").write(js)
PY
python3 web/make_svg.py web/out/sprites.json web/out/touchbar-cat.svg
# The README's own pictures
python3 web/make_logo.py web/out/sprites.json docs/logo.svg
cp web/out/touchbar-cat.svg docs/cat-strip.svg
echo "Built web/out/cat.js, web/out/touchbar-cat.svg and the README pictures in docs/"
