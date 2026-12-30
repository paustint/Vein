#!/usr/bin/env python3
"""Turn Lucide SVGs into pkg/theme/icons.blood.

usage: python3 -I scripts/icons.py <folder of lucide .svg files> > pkg/theme/icons.blood
Every shape becomes quadratic curves in hundredths of Lucide's 24-unit box.
"""
import math, re, sys
import xml.etree.ElementTree as ET

ICONS = """database layers table-2 eye eye-off file-code folder folder-open chevron-right chevron-down
chevron-left chevrons-up-down pin key-round list-filter columns-3 ellipsis play square plus search x
refresh-cw check terminal server lock square-function list-ordered shapes puzzle circle-alert download upload
copy trash-2 history scroll-text pencil unplug panel-right align-left route rows-3 arrow-up arrow-down
arrow-right link-2 log-out table-properties info ban minus folder-plus circle-dot sigma""".split()

NUM = re.compile(r"[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?")
ARGS = dict(M=2, L=2, H=1, V=1, C=6, S=4, Q=4, T=2, A=7, Z=0)

def tokens(d):
    i = 0
    while i < len(d):
        ch = d[i]
        if ch.isalpha():
            yield ch; i += 1
        elif ch in " ,\n\t":
            i += 1
        else:
            m = NUM.match(d, i); yield m.group(); i = m.end()

def arc(p, rx, ry, rot, large, sweep, q):
    if p == q: return []
    phi = math.radians(rot); c, s = math.cos(phi), math.sin(phi)
    dx, dy = (p[0]-q[0])/2, (p[1]-q[1])/2
    x, y = c*dx+s*dy, -s*dx+c*dy
    k = x*x/rx/rx + y*y/ry/ry
    if k > 1: rx *= math.sqrt(k); ry *= math.sqrt(k)
    n = max(0, rx*rx*ry*ry - rx*rx*y*y - ry*ry*x*x)
    f = math.sqrt(n/(rx*rx*y*y + ry*ry*x*x)) * (-1 if large == sweep else 1)
    cx, cy = f*rx*y/ry, -f*ry*x/rx
    mx, my = c*cx-s*cy+(p[0]+q[0])/2, s*cx+c*cy+(p[1]+q[1])/2
    a0 = math.atan2((y-cy)/ry, (x-cx)/rx); a1 = math.atan2((-y-cy)/ry, (-x-cx)/rx)
    d = a1-a0
    if sweep and d < 0: d += 2*math.pi
    if not sweep and d > 0: d -= 2*math.pi
    step = math.pi/2 if max(rx, ry) <= 2.1 else math.pi/3
    parts = max(1, math.ceil(abs(d)/step - 1e-6))
    def at(a, r=1.0):
        u, v = rx*r*math.cos(a), ry*r*math.sin(a)
        return (mx+c*u-s*v, my+s*u+c*v)
    out = []
    for i in range(parts):
        b0, b1 = a0+d*i/parts, a0+d*(i+1)/parts
        out.append((at(b0), at((b0+b1)/2, 1/math.cos((b1-b0)/2)), at(b1)))
    return out

def line(p, q): return (p, ((p[0]+q[0])/2, (p[1]+q[1])/2), q)

def cubic(p, a, b, q):
    out, n = [], 4
    def at(t):
        u = 1-t
        return tuple(u**3*p[i]+3*u*u*t*a[i]+3*u*t*t*b[i]+t**3*q[i] for i in (0, 1))
    for i in range(n):
        t0, t1 = i/n, (i+1)/n
        s, e, m = at(t0), at(t1), at((t0+t1)/2)
        out.append((s, tuple(2*m[j]-(s[j]+e[j])/2 for j in (0, 1)), e))
    return out

def path(d):
    out, toks, i, cmd = [], list(tokens(d)), 0, None
    cur = start = (0.0, 0.0); last = None
    # Arc flags may be run together with what follows: "0 01-2 2".
    fixed = []
    while i < len(toks):
        t = toks[i]
        if t.isalpha(): cmd = t; fixed.append(t); i += 1; n = 0; continue
        if cmd in "aA" and n % 7 in (3, 4) and len(t) > 1:
            fixed.append(t[0]); toks[i] = t[1:]; n += 1; continue
        fixed.append(t); n += 1; i += 1
    toks, i = fixed, 0
    while i < len(toks):
        if toks[i].isalpha(): cmd = toks[i]; i += 1
        up, rel = cmd.upper(), cmd.islower()
        a = [float(x) for x in toks[i:i+ARGS[up]]]; i += ARGS[up]
        o = cur if rel else (0.0, 0.0)
        pt = lambda k: (a[k]+o[0], a[k+1]+o[1])
        if up == "M": cur = start = pt(0); cmd = "l" if rel else "L"; continue
        if up == "Z":
            if cur != start: out.append(line(cur, start))
            cur = start; continue
        if up == "L": nxt = pt(0); out.append(line(cur, nxt))
        elif up == "H": nxt = (a[0]+o[0], cur[1]); out.append(line(cur, nxt))
        elif up == "V": nxt = (cur[0], a[0]+o[1]); out.append(line(cur, nxt))
        elif up == "A": nxt = pt(5); out += arc(cur, a[0], a[1], a[2], a[3] != 0, a[4] != 0, nxt)
        elif up == "C": nxt = pt(4); last = pt(2); out += cubic(cur, pt(0), last, nxt)
        elif up == "S":
            nxt = pt(2); c1 = (2*cur[0]-last[0], 2*cur[1]-last[1]) if last else cur
            last = pt(0); out += cubic(cur, c1, last, nxt)
        elif up == "Q": nxt = pt(2); out.append((cur, pt(0), nxt))
        else: raise SystemExit("unsupported "+cmd)
        if up not in "CS": last = None
        cur = nxt
    return out

def shapes(root):
    out = []
    for e in root:
        t = e.tag.split("}")[-1]; g = lambda k, d=0: float(e.get(k, d))
        if t == "path": out += path(e.get("d"))
        elif t in ("circle", "ellipse"):
            rx = g("r") or g("rx"); ry = g("r") or g("ry"); x, y = g("cx"), g("cy")
            out += arc((x-rx, y), rx, ry, 0, False, True, (x+rx, y)) + arc((x+rx, y), rx, ry, 0, False, True, (x-rx, y))
        elif t == "line": out.append(line((g("x1"), g("y1")), (g("x2"), g("y2"))))
        elif t in ("polyline", "polygon"):
            n = [float(x) for x in NUM.findall(e.get("points"))]; p = list(zip(n[::2], n[1::2]))
            if t == "polygon": p.append(p[0])
            out += [line(a, b) for a, b in zip(p, p[1:])]
        elif t == "rect":
            x, y, w, h = g("x"), g("y"), g("width"), g("height"); r = g("rx") or g("ry")
            out += path(f"M{x+r} {y}H{x+w-r}A{r} {r} 0 0 1 {x+w} {y+r}V{y+h-r}A{r} {r} 0 0 1 {x+w-r} {y+h}H{x+r}A{r} {r} 0 0 1 {x} {y+h-r}V{y+r}A{r} {r} 0 0 1 {x+r} {y}") if r else path(f"M{x} {y}H{x+w}V{y+h}H{x}Z")
        else: raise SystemExit("unsupported <"+t+">")
    return out

camel = lambda n: "".join(p.capitalize() for p in n.split("-"))
print("/// Icon outlines from Lucide 0.468 (ISC licence, see pkg/theme/LUCIDE-LICENSE).")
print("/// Written by scripts/icons.py; do not edit.\nnamespace theme\n")
print("@derive(Copy, Eq)\npub enum Icon {\n    " + "\n    ".join(camel(n) for n in ICONS) + "\n}\n")
body, data = [], []
for n in ICONS:
    q = [v for seg in shapes(ET.parse(f"{sys.argv[1]}/{n}.svg").getroot()) for p in seg for v in (round(p[0]*100), round(p[1]*100))]
    body.append(f"        .{camel(n)} => ({len(data)}, {len(data)+len(q)})")
    data += q
print("/// Curves of six numbers each: start, control and end, in hundredths of a 24-unit box.")
print(f"priv const OUTLINES: [i32; {len(data)}] = [")
for i in range(0, len(data), 24): print("    " + ", ".join(map(str, data[i:i+24])) + ",")
print("]\n\n/// Where an icon's curves start and end in `OUTLINES`.")
print("priv fn outline(i: theme.Icon) -> (u64, u64) {\n    match i {\n" + "\n".join(body) + "\n    }\n}")
