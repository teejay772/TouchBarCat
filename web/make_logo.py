"""Draws the README logo: the sitting cat and a heart on a rounded tile.
Usage: python3 make_logo.py sprites.json out.svg
"""
import json
import sys

data = json.load(open(sys.argv[1]))
colors, sprites = data["colors"], data["sprites"]
SIZE = 256


def pixels(name, x0, y0, px):
    """The sprite as rects, with horizontal runs of one color merged."""
    out = []
    for r, row in enumerate(sprites[name]):
        c = 0
        while c < len(row):
            n = 1
            while c + n < len(row) and row[c + n] == row[c]:
                n += 1
            if row[c] in colors:
                out.append(f'<rect x="{x0 + c * px}" y="{y0 + r * px}" width="{n * px}" height="{px}" fill="{colors[row[c]]}"/>')
            c += n
    return "".join(out)


PX = 10
cat_w, cat_h = len(sprites["sit"][0]) * PX, len(sprites["sit"]) * PX
cat_x, cat_y = (SIZE - cat_w) // 2 - 10, 214 - cat_h   # the tail sticks out left, so nudge the body to the middle

svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}" width="{SIZE}" height="{SIZE}" role="img" aria-label="Touch Bar Cat logo: a chonky orange pixel cat with a heart">
<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#58B7CE"/><stop offset=".55" stop-color="#1F6F8B"/><stop offset="1" stop-color="#173B5E"/></linearGradient></defs>
<rect x="4" y="4" width="248" height="248" rx="52" fill="url(#g)" stroke="#fff" stroke-width="8"/>
<rect x="{cat_x + 10}" y="214" width="{cat_w - 10}" height="8" rx="4" fill="#0E2A45" opacity=".45"/>
<g shape-rendering="crispEdges">{pixels("sit", cat_x, cat_y, PX)}{pixels("heart", 178, 46, 6)}</g>
</svg>
'''
open(sys.argv[2], "w").write(svg)
print(f"{sys.argv[2]}: {len(svg) / 1024:.1f} KB")
