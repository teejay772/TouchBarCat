"""Builds an animated SVG of the Touch Bar Cat for a GitHub profile README.

GitHub shows README images through <img>, which runs CSS animations inside an SVG
but no scripts. So the whole loop is CSS keyframes on one 28-second timeline:
each frame is a group that is shown or hidden at the right moments, and the cat
group slides across. Usage: python3 make_svg.py sprites.json out.svg
"""
import json
import sys

data = json.load(open(sys.argv[1]))
colors, sprites = data["colors"], data["sprites"]

W, H = 840, 60          # strip size; GitHub shows it at the README's width
PX = 3                  # one sprite pixel = 3 SVG units
GROUND = 56             # where the cat's paws are
L = 28.0                # loop length, seconds


def pct(t):
    return f"{100 * t / L:.3f}%"


def paths(rows, x0=0, y0=0):
    """One <path> per color, with horizontal runs of pixels merged."""
    runs = {}
    for r, row in enumerate(rows):
        c = 0
        while c < len(row):
            ch = row[c]
            n = 1
            while c + n < len(row) and row[c + n] == ch:
                n += 1
            if ch in colors:
                x, y, w = x0 + c * PX, y0 + r * PX, n * PX
                runs.setdefault(ch, []).append(f"M{x} {y}h{w}v{PX}h-{w}z")
            c += n
    return "".join(f'<path fill="{colors[ch]}" d="{"".join(d)}"/>' for ch, d in runs.items())


# The story, as (start, end, frame) — frames alternate inside some segments.
schedule = []


def hold(start, end, frame):
    schedule.append((start, end, frame))


def alternate(start, end, frames, every):
    t, i = start, 0
    while t < end - 1e-9:
        schedule.append((t, min(end, t + every), frames[i % len(frames)]))
        t += every
        i += 1


alternate(0, 9, ["walk1", "walk2"], 0.25)            # waddle in
hold(9, 10.2, "sit")                                 # sit down
hold(10.2, 10.4, "sitBlink")                         # blink
hold(10.4, 11, "sit")
alternate(11, 15, ["groom1", "groom2"], 0.4)         # wash (its favourite)
alternate(15, 21, ["sleep1", "sleep2"], 1.0)         # nap, breathing
hold(21, 22.4, "sit")                                # wake up, a little heart
alternate(22.4, L, ["walk1", "walk2"], 0.25)         # waddle off

frames = sorted({f for _, _, f in schedule})


def visibility_keyframes(frame):
    """step-end keyframes: 1 while the frame is on screen, 0 otherwise."""
    on = sorted((s, e) for s, e, f in schedule if f == frame)
    points = [(0.0, 0)]
    for s, e in on:
        points.append((s, 1))
        points.append((e, 0))
    points.append((L, points[0][1]))
    merged = {}
    for t, v in points:
        merged[round(t, 4)] = v          # a later value at the same time wins
    return " ".join(f"{pct(t)}{{opacity:{v}}}" for t, v in sorted(merged.items()))


# Where the cat is (left edge): walk in to the middle, stay, walk off to the right.
STOP = 380
move = [(0, -70), (9, STOP), (22.4, STOP), (L, W + 10)]
move_kf = " ".join(f"{pct(t)}{{transform:translate({x}px,0)}}" for t, x in move)

css = [
    f".cat{{transform:translate({STOP}px,0);animation:move {L}s linear infinite}}",
    f"@keyframes move{{{move_kf}}}",
]
groups = []
for f in frames:
    rows = sprites[f]
    y0 = GROUND - len(rows) * PX
    still = 1 if f == "sit" else 0         # with no animation, only the sitting cat shows
    css.append(f".{f}{{opacity:{still};animation:{f} {L}s step-end infinite}}")
    css.append(f"@keyframes {f}{{{visibility_keyframes(f)}}}")
    groups.append(f'<g class="{f}">{paths(rows, 0, y0)}</g>')

# z's while napping: two little z's float up from the head every 2 seconds.
css.append(f".zs{{opacity:0;animation:zs {L}s step-end infinite}}")
css.append(f"@keyframes zs{{0%{{opacity:0}}{pct(15.3)}{{opacity:1}}{pct(21)}{{opacity:0}}}}")
css.append(".z{animation:z 2s linear infinite;fill:#8b93a1;font:bold 11px ui-monospace,Menlo,monospace}")
css.append(".z2{animation-delay:-1s}")
css.append("@keyframes z{0%{transform:translate(0,0);opacity:0}15%{opacity:1}100%{transform:translate(10px,-18px);opacity:0}}")
zs = ('<g class="zs"><text class="z" x="62" y="30">z</text>'
      '<text class="z z2" x="62" y="30">z</text></g>')

# A heart floats up when it wakes.
heart_y = GROUND - 12 * PX - 2
css.append(f".heart{{opacity:0;animation:heart {L}s linear infinite}}")
css.append(f"@keyframes heart{{0%{{opacity:0}}{pct(21.2)}{{opacity:0;transform:translate(0,0)}}"
           f"{pct(21.3)}{{opacity:1}}{pct(22.2)}{{opacity:0;transform:translate(0,-12px)}}100%{{opacity:0}}}}")
heart = f'<g class="heart">{paths(sprites["heart"], 54, heart_y - 6 * PX + 10)}</g>'

css.append("@media (prefers-reduced-motion:reduce){*{animation:none!important}}")

svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
       f'role="img" aria-label="A small pixel cat walks by, sits, grooms itself, naps and walks on">'
       f'<style>{"".join(css)}</style>'
       f'<g class="cat">{"".join(groups)}{zs}{heart}</g></svg>')
open(sys.argv[2], "w").write(svg)
print(f"{sys.argv[2]}: {len(svg) / 1024:.1f} KB, frames: {', '.join(frames)}")
