#!/usr/bin/env python3
"""Draws docs/art/*.svg. Standard library only; the same seed gives the same art."""
import math, random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "art"
BG, RED, WHITE, GREY = "#0c0c0c", "#e01e3c", "#f4eeee", "#8d8583"
SHADES = ["#3d0512", "#6b0a1e", "#94102a", "#c01835", "#e01e3c", "#ff4d63", "#ff9aa5", "#ffe3e6"]

def bezier(p0, p1, p2, p3, n=90):
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        yield tuple(u**3*a + 3*u*u*t*b + 3*u*t*t*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3))

def halftone(veins, width, height, step=6.0):
    """A dot screen lit from the upper left, visible only inside the veins."""
    segments = []
    for curve, r0, r1 in veins:
        points = list(bezier(*curve))
        for i in range(len(points) - 1):
            segments.append((points[i], points[i + 1], r0 + (r1 - r0) * i / (len(points) - 1)))
    buckets = {}
    for a, b, r in segments:
        for gx in range(int((min(a[0], b[0]) - r) // 40), int((max(a[0], b[0]) + r) // 40) + 1):
            for gy in range(int((min(a[1], b[1]) - r) // 40), int((max(a[1], b[1]) + r) // 40) + 1):
                buckets.setdefault((gx, gy), []).append((a, b, r))
    dots = [[] for _ in SHADES]
    y, row = step / 2, 0
    while y < height:
        x = step / 2 + (step / 2 if row % 2 else 0)
        while x < width:
            best = None
            for a, b, r in buckets.get((int(x // 40), int(y // 40)), []):
                dx, dy = b[0] - a[0], b[1] - a[1]
                t = max(0, min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy or 1)))
                ox, oy = x - a[0] - t * dx, y - a[1] - t * dy
                d = math.hypot(ox, oy) / r
                if d < 1 and (best is None or d < best[0]):
                    best = (d, ox / r, oy / r, r)
            if best:
                d, nx, ny, r = best
                nz = math.sqrt(max(0, 1 - nx * nx - ny * ny))
                light = max(0, -0.45 * nx - 0.65 * ny + 0.61 * nz)
                shade = min(len(SHADES) - 1, int((0.12 + 0.62 * light + 0.45 * light**12) * len(SHADES)))
                radius = step * (0.24 + 0.30 * (1 - d * d)) * min(1, 0.55 + r / 30)
                dots[shade].append(f"M{x-radius:.1f} {y:.1f}a{radius:.1f} {radius:.1f} 0 1 0 {2*radius:.1f} 0a{radius:.1f} {radius:.1f} 0 1 0 {-2*radius:.1f} 0")
            x += step
        y += step * 0.87
        row += 1
    return "".join(f'<path fill="{c}" d="{"".join(d)}"/>' for c, d in zip(SHADES, dots) if d)

def ragged(points, rng, amount=1.8, every=13):
    out = []
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        n = max(1, int(math.dist(a, b) // every))
        for k in range(n):
            x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            out.append((x + rng.uniform(-amount, amount), y + rng.uniform(-amount, amount)))
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in out) + "Z"

# Tall condensed capitals on a 100 x 220 box (I is narrower).
LETTERS = {
    "V": (112, [(0, 0), (40, 0), (56, 150), (72, 0), (112, 0), (80, 220), (32, 220)]),
    "E": (90, [(0, 0), (90, 0), (90, 42), (40, 42), (40, 88), (80, 88), (80, 128), (40, 128), (40, 178), (90, 178), (90, 220), (0, 220)]),
    "I": (42, [(0, 0), (42, 0), (42, 220), (0, 220)]),
    "N": (108, [(0, 0), (40, 0), (70, 112), (70, 0), (108, 0), (108, 220), (68, 220), (38, 108), (38, 220), (0, 220)]),
}

def word(text, x, y, rng):
    paths = []
    for ch in text:
        w, pts = LETTERS[ch]
        paths.append(ragged([(x + px, y + py) for px, py in pts], rng))
        x += w + 18
    return "".join(paths)

def svg_path(curve):
    p0, p1, p2, p3 = curve
    return f"M{p0[0]} {p0[1]}C{p1[0]} {p1[1]} {p2[0]} {p2[1]} {p3[0]} {p3[1]}"

def pulse(curve, seconds, delay, size):
    return (f'<circle r="{size}" fill="url(#glow)" opacity="0">'
            f'<set attributeName="opacity" to="1" begin="{delay}s"/>'
            f'<animateMotion dur="{seconds}s" begin="{delay}s" repeatCount="indefinite" path="{svg_path(curve)}"/></circle>')

def tagline(rows, x, y):
    """Monospace text with stamped red boxes; textLength keeps boxes and words aligned."""
    rng, out, cw = random.Random(7), [], 13.2
    for r, parts in enumerate(rows):
        cx, cy = x, y + r * 40
        for text, boxed in parts:
            w = len(text) * cw
            if boxed:
                out.append(f'<path fill="{RED}" d="{ragged([(cx-4, cy-22), (cx+w+3, cy-22), (cx+w+3, cy+9), (cx-4, cy+9)], rng, 1.1, 9)}"/>')
            colour, weight = (BG, 700) if boxed else (WHITE, 400)
            out.append(f'<text x="{cx:.1f}" y="{cy}" fill="{colour}" font-weight="{weight}" textLength="{w:.1f}" lengthAdjust="spacingAndGlyphs" xml:space="preserve">{text}</text>')
            cx += w
    return f'<g font-family="ui-monospace,SFMono-Regular,Menlo,Consolas,monospace" font-size="22">{"".join(out)}</g>'

def banner():
    W, H, rng = 1200, 480, random.Random(3)
    trunk = ((1260, 70), (1010, 90), (1040, 300), (800, 250))
    veins = [
        (trunk, 46, 24),
        (((800, 250), (640, 215), (600, 60), (380, 34)), 24, 4),
        (((800, 250), (690, 290), (700, 420), (470, 462)), 20, 3),
        (((1075, 150), (1000, 40), (900, 70), (810, -20)), 20, 8),
        (((995, 214), (1080, 300), (1010, 400), (1140, 500)), 22, 9),
        (((900, 262), (930, 350), (840, 390), (870, 500)), 14, 4),
        (((640, 168), (560, 180), (540, 90), (470, 110)), 9, 2),
        (((1040, 112), (1110, 190), (1170, 190), (1230, 260)), 15, 6),
        (((700, 380), (650, 360), (600, 400), (570, 385)), 7, 2),
        (((470, 56), (420, 100), (340, 40), (250, 52)), 6, 1.5),
    ]
    pulses = "".join(pulse(c, s, d, r) for c, s, d, r in [
        (trunk, 2.6, 0, 26), (veins[1][0], 2.6, 1.3, 17), (veins[2][0], 2.6, 1.5, 15), (veins[4][0], 3.4, 0.9, 16)])
    text = tagline([
        [("a ", False), ("POSTGRES CLIENT", True), (" that only reads", False)],
        [("what you ", False), ("ACTUALLY OPEN", True), (".", False)],
        [("300 schemas. ", False), ("NO SWEAT", True), (". written in ", False), ("BLOOD", True), (".", False)],
    ], 70, 342)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-label="Vein: a Postgres client that only reads what you actually open. Written in Blood.">
<defs><radialGradient id="glow"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".3" stop-color="#ff8a96" stop-opacity=".7"/><stop offset="1" stop-color="{RED}" stop-opacity="0"/></radialGradient></defs>
<rect width="{W}" height="{H}" fill="{BG}"/>
{halftone(veins, W, H)}
{pulses}
<path fill="{RED}" stroke="{BG}" stroke-width="12" paint-order="stroke" d="{word("VEIN", 66, 62, rng)}"/>
{text}
</svg>
'''

def divider():
    W, H = 1200, 46
    main = ((-10, 24), (300, -6), (520, 52), (760, 22))
    veins = [(main, 2, 9), (((760, 22), (900, 5), (1040, 44), (1210, 20)), 9, 2),
             (((430, 26), (470, 44), (520, 40), (560, 46)), 4, 1.5), (((820, 18), (860, 2), (900, 8), (930, -2)), 5, 1.5)]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="presentation">
<defs><radialGradient id="glow"><stop offset="0" stop-color="#fff"/><stop offset=".4" stop-color="#ff6b7d" stop-opacity=".7"/><stop offset="1" stop-color="{RED}" stop-opacity="0"/></radialGradient></defs>
{halftone(veins, W, H, 4.5)}{pulse(main, 3.2, 0, 9)}
</svg>
'''

OUT.mkdir(parents=True, exist_ok=True)
(OUT / "banner.svg").write_text(banner())
(OUT / "divider.svg").write_text(divider())
