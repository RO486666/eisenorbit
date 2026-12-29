#!/usr/bin/env python3
"""Zeichnet Effekte und Symbole und packt sie in einen Atlas.

Aufruf:  pip install cairosvg pillow numpy scipy && python3 tools/build_art.py
Ergebnis: assets/atlas.png und scripts/view/atlas.gd (Lage der Bilder im Atlas), assets/world_*.webp.
Schiffe, Stationen, Türme und Felsen kommen aus tools/relief (dort auch Feuer, Nebel, Sterne und Wolken).
"""
import io, math, random, pathlib, sys
import cairosvg
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets"
OUT.mkdir(exist_ok=True)
ATLAS_W, ATLAS_H = 2048, 1024

TEAM = dict(line="#4fd8ff", light="#d8f8ff", glow="#59e0ff")
# Bauart je Fraktion, die Teamfarbe steckt in plate, hi, line und glow.
UNION = dict(dark="#0a1c2a", hull="#566676", plate="#14749b", hi="#2aa6d4", **TEAM)
DOMINAT = dict(dark="#0a0d13", hull="#2e343f", plate="#0f5f85", hi="#2796c4", **TEAM)
VAEL = dict(dark="#10323f", hull="#9fb0b8", plate="#1b86ad", hi="#5cc4e6", **TEAM)


def pts(p):
    return " ".join(f"{x:.1f},{y:.1f}" for x, y in p)


class Ship:
    """Sammelt SVG-Ebenen. Koordinaten: Mitte = 0,0."""

    def __init__(self, w, h, pal, seed=1):
        self.w, self.h, self.p = w, h, pal
        self.o, self.defs, self.n = [], [], 0
        self.r = random.Random(seed)

    def poly(self, p, fill, line=None, sw=2.2, op=1):
        s = f'stroke="{self.p.get(line, line)}" stroke-width="{sw}" stroke-linejoin="round"' if line else ""
        self.o.append(f'<polygon points="{pts(p)}" fill="{self.p.get(fill, fill)}" opacity="{op}" {s}/>')

    def full(self, half, fill="hull", line="line", sw=2.2, greeble=0):
        """Umriss, der an der Achse beginnt und endet."""
        p = half + [(x, -y) for x, y in reversed(half) if abs(y) > .01]
        self.poly(p, fill, None)
        if greeble:
            self.greeble(p, greeble)
        self.poly(p, "none", line, sw)

    def pair(self, p, fill="plate", line="line", sw=2, greeble=0):
        for q in (p, [(x, -y) for x, y in p]):
            self.poly(q, fill, None)
            if greeble:
                self.greeble(q, greeble)
            self.poly(q, "none", line, sw)

    def greeble(self, p, n):
        """Kleine Platten in Nuancen, auf den Umriss beschnitten."""
        self.n += 1
        cid = f"c{self.n}"
        self.defs.append(f'<clipPath id="{cid}"><polygon points="{pts(p)}"/></clipPath>')
        xs, ys = [a for a, _ in p], [b for _, b in p]
        g = []
        for _ in range(n):
            w = self.r.uniform(.05, .22) * (max(xs) - min(xs))
            h = self.r.uniform(.05, .2) * (max(ys) - min(ys))
            x = self.r.uniform(min(xs), max(xs) - w)
            y = self.r.uniform(min(ys), max(ys) - h)
            c = self.r.choice(["dark", "plate", "plate", "hi"])
            g.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{self.p[c]}" opacity="{self.r.uniform(.25,.6):.2f}"/>')
        self.o.append(f'<g clip-path="url(#{cid})">{"".join(g)}</g>')

    def line(self, x1, y1, x2, y2, c="line", sw=1.6, op=.8, mirror=True):
        for s in ((1, -1) if mirror and (y1 or y2) else (1,)):
            self.o.append(f'<line x1="{x1}" y1="{y1*s}" x2="{x2}" y2="{y2*s}" stroke="{self.p.get(c,c)}" stroke-width="{sw}" opacity="{op}" stroke-linecap="round"/>')

    def dot(self, x, y, r, c="light", op=1, mirror=True, line=None):
        for s in ((1, -1) if mirror and y else (1,)):
            l = f'stroke="{self.p[line]}" stroke-width="1.6"' if line else ""
            self.o.append(f'<circle cx="{x}" cy="{y*s}" r="{r}" fill="{self.p.get(c,c)}" opacity="{op}" {l}/>')

    def turret(self, x, y, r=7, barrel=1.9, mirror=True):
        for s in ((1, -1) if mirror and y else (1,)):
            y0 = y * s
            for d in (-.4, .4):
                self.o.append(f'<line x1="{x}" y1="{y0+d*r}" x2="{x+r*barrel}" y2="{y0+d*r}" stroke="{self.p["light"]}" stroke-width="{r*.32:.1f}"/>')
            self.o.append(f'<circle cx="{x}" cy="{y0}" r="{r}" fill="{self.p["dark"]}" stroke="{self.p["line"]}" stroke-width="{max(1.5,r*.25):.1f}"/>')
            self.o.append(f'<circle cx="{x}" cy="{y0}" r="{r*.42:.1f}" fill="{self.p["hi"]}"/>')

    def windows(self, x1, x2, y, step=6, r=1.2):
        x = x1
        while x <= x2:
            if self.r.random() > .25:
                self.dot(x, y, r, "light", .9)
            x += step

    def nozzle(self, x, y, h, w=6, mirror=True):
        for s in ((1, -1) if mirror and y else (1,)):
            self.o.append(f'<rect x="{x-w}" y="{y*s-h/2}" width="{w}" height="{h}" fill="{self.p["dark"]}" stroke="{self.p["line"]}" stroke-width="1.6"/>')
            self.o.append(f'<rect x="{x-w-1.5}" y="{y*s-h/2+1}" width="3" height="{h-2}" fill="{self.p["glow"]}"/>')

    def svg(self):
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" viewBox="{-self.w/2} {-self.h/2} {self.w} {self.h}">'
                f'<defs>{"".join(self.defs)}</defs>{"".join(self.o)}</svg>')

    def img(self):
        return Image.open(io.BytesIO(cairosvg.svg2png(self.svg().encode()))).convert("RGBA")


def shade(im, light=(-.35, -.75), seed=0):
    """Gibt flachen Zeichnungen Volumen: Wölbung am Rand, Plattenkanten, Glanz und Gebrauchsspuren."""
    a = np.asarray(im, np.float32) / 255
    rgb, al = a[..., :3], a[..., 3]
    lum = rgb @ np.array([.3, .5, .2], np.float32)
    size = max(im.size)
    dome = sum(gaussian_filter(al, size * k) * w for k, w in ((.012, .5), (.03, .9), (.07, 1.2)))
    h = dome * size * .055 + gaussian_filter(lum * al, .8) * 2.2
    gy, gx = np.gradient(h)
    n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    l = np.array([light[0], light[1], .62]); l /= np.linalg.norm(l)
    d = np.clip(n @ l, 0, 1)
    spec = np.clip(n @ (l + np.array([0, 0, 1])) / np.linalg.norm(l + np.array([0, 0, 1])), 0, 1) ** 26
    wear = gaussian_filter(np.random.default_rng(seed + 1).standard_normal(lum.shape), (1.2, 5)); wear /= wear.std()
    glow = np.clip((lum - .62) * 4, 0, 1)
    k = (.42 + .95 * d) * (1 + .045 * wear)
    out = rgb * (k + (1 - k) * glow)[..., None] + (spec * .30 * (1 - glow))[..., None] * (.6 + .4 * rgb)
    out = np.clip(out, 0, 1)
    return Image.fromarray((np.dstack([out, al]) * 255 + .5).astype(np.uint8))


# ---------------------------------------------------------------- Neutral, Effekte, Symbole
def white(a):
    """Graustufe 0..1 als weißes Bild mit Deckkraft."""
    a = np.clip(a, 0, 1)
    im = np.full(a.shape + (4,), 255, np.uint8)
    im[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(im)


def grid(w, h=None):
    h = h or w
    y, x = np.mgrid[0:h, 0:w]
    return (x + .5 - w / 2) / (w / 2), (y + .5 - h / 2) / (h / 2)


def noise(n, octaves, seed, base=4):
    """Kachelbares Rauschen: weißes Rauschen, mit Randumlauf weichgezeichnet."""
    rng = np.random.default_rng(seed)
    out = np.zeros((n, n))
    for o in range(octaves):
        g = gaussian_filter(rng.standard_normal((n, n)), n / (base * 2 ** o) / 2.6, mode="wrap")
        out += g / g.std() * .5 ** o
    lo, hi = np.percentile(out, (.5, 99.5))
    return np.clip((out - lo) / (hi - lo), 0, 1)


def effects():
    I = {}
    x, y = grid(128); r = np.hypot(x, y)
    I["glow"] = white(np.clip(1 - r, 0, 1) ** 2.2)
    I["core"] = white(np.clip(1.25 - r * 1.25, 0, 1) ** 1.2 * (r < 1) + np.clip(1 - r * 2.2, 0, 1))
    x, y = grid(256); r = np.hypot(x, y)
    I["shock"] = white(np.exp(-((r - .86) / .045) ** 2) + .35 * np.clip((r - .35) / .5, 0, 1) ** 2 * (r < .86))
    a = np.arctan2(y, x)
    # Schiffsschild: Waben, die am getroffenen Bug hell sind und zum Heck hin verschwinden
    u, v = x * 9 / np.maximum(.45 + .55 * np.sqrt(np.clip(1 - r * r, 0, 1)), .45), y * 9 / np.maximum(.45 + .55 * np.sqrt(np.clip(1 - r * r, 0, 1)), .45)
    q = v / .866; o = np.floor(q) % 2 * .5; hx = np.abs((u + o) % 1 - .5); hy = np.abs(q % 1 - .5)
    comb = np.clip((np.maximum(hx, hy * .9 + hx * .3) - .40) / .07, 0, 1)
    side = np.clip(np.cos(a) * r * 1.25 + .15, 0, 1) ** 1.3
    I["shield"] = white((np.exp(-((r - .93) / .022) ** 2) * .95 + .34 * np.clip(r / .93, 0, 1) ** 5 * (r < .93) + comb * .42 * (r < .93) * np.clip(r * 1.3 - .1, 0, 1)) * side + .10 * side * (r < .93))
    # Lichtring: außen scharf, innen weich
    I["ring"] = white(np.where(r > .94, np.exp(-((r - .94) / .012) ** 2), np.exp(-(.94 - r) / .035) * .75 + .25 * np.exp(-((r - .94) / .012) ** 2)) * (r < .995))
    I["disc"] = white((r < .97) * 1.0)
    x, y = grid(128, 32)
    I["bolt"] = white(np.exp(-(y / .35) ** 2) * np.clip(1 - np.abs(x) ** 3, 0, 1) * np.clip((x + 1.05), 0, 1))
    I["beam"] = white(np.exp(-(y / .4) ** 2) * np.ones_like(x))
    x, y = grid(128, 48)
    I["trail"] = white(np.exp(-(y / (.12 + .4 * (x + 1) / 2)) ** 2) * ((x + 1) / 2) ** 1.6 * np.clip((1 - x) * 12, 0, 1))
    # Trümmer
    for k in range(3):
        g = random.Random(80 + k); s = Ship(72, 72, dict(dark="#101318", hull="#4b525d", plate="#646c78", hi="#7d8692", line="#9aa4b0", light="#c8d0d8", glow="#ff9a3c"), 5 + k)
        o = [((26 + g.uniform(-15, 6)) * math.cos(i / 9 * math.tau), (20 + g.uniform(-12, 6)) * math.sin(i / 9 * math.tau)) for i in range(9)]
        s.poly(o, "hull"); s.greeble(o, 9); s.poly(o, "none", "dark", 2); I[f"debris{k}"] = shade(s.img(), seed=k)
    for k in range(2):   # weiche Schleier für Nebelfelder, von Strömungen verzogen
        x, y = grid(320); r = np.hypot(x, y); j, i = np.mgrid[0:320, 0:320].astype(float)
        u, v = noise(320, 2, 310 + k, 3) - .5, noise(320, 2, 320 + k, 3) - .5
        q = map_coordinates(noise(320, 7, 300 + k, 3), [j + u * 110, i + v * 110], order=1, mode="grid-wrap")
        I[f"cloud{k}"] = white(np.clip(1 - r * 1.02, 0, 1) ** .7 * np.clip((q - .30) * 2.0, 0, 1) ** 1.25)
    ore = dict(dark="#7a2606", hull="#d84a12", plate="#ff7a26", hi="#ffa24d", line="#ffd29a", light="#fff0d8", glow="#ff9a3c")
    s = Ship(96, 96, ore)
    s.poly([(-6, -40), (12, -18), (6, 34), (-16, 34), (-22, -14)], "hull", "line", 2.5); s.poly([(-6, -40), (12, -18), (0, 34), (-4, 34), (-6, -12)], "plate")
    s.poly([(24, -16), (36, 2), (26, 34), (8, 34), (12, 2)], "hull", "line", 2.5); s.poly([(24, -16), (36, 2), (26, 34), (22, 4)], "hi")
    s.poly([(-28, 0), (-16, 14), (-20, 34), (-36, 34), (-40, 16)], "plate", "line", 2.5)
    I["ic_ore"] = s.img()
    icons(I)
    return I


def icons(I):
    """Weiße Liniensymbole, 96x96."""
    L = 'fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"'
    W = L.replace('width="6"', 'width="11"')
    F = 'fill="#fff"'
    d = {
        "energy": f'<polygon {F} points="54,8 22,54 44,54 38,88 74,38 52,38"/>',
        "cap": f'<path {L} d="M48 14 L70 40 L70 66 L48 58 L26 66 L26 40 Z M34 80 H62"/>',
        "yard": f'<path {L} d="M18 78 L50 46 M58 14 a20 20 0 0 0 -12 32 l6 6 a20 20 0 0 0 30 -14 l-12 6 -12 -10 4 -14 Z"/>',
        "reactor": f'<circle {F} cx="48" cy="48" r="9"/><ellipse {L} cx="48" cy="48" rx="38" ry="15"/><ellipse {L} cx="48" cy="48" rx="38" ry="15" transform="rotate(60 48 48)"/><ellipse {L} cx="48" cy="48" rx="38" ry="15" transform="rotate(120 48 48)"/>',
        "mining": f'<path {L} d="M20 78 L58 36 M34 18 Q62 18 78 58 M34 18 Q48 30 58 36 Q70 42 78 58"/>',
        "weapon": f'<circle {L} cx="48" cy="48" r="26"/><path {L} d="M48 8 V32 M48 64 V88 M8 48 H32 M64 48 H88"/>',
        "shield": f'<path {L} d="M48 10 L80 22 V48 Q78 74 48 88 Q18 74 16 48 V22 Z"/>',
        "command": f'<path {L} d="M48 10 L58 38 H86 L64 56 L72 84 L48 66 L24 84 L32 56 L10 38 H38 Z"/>',
        "attack": f'<path {L} d="M20 20 L66 66 M76 20 L30 66 M56 78 L78 56 M18 56 L40 78 M66 66 L80 80 M30 66 L16 80"/>',
        "hold": f'<path {W} d="M30 18 V78 M66 18 V78"/>',
        "retreat": f'<path {L} d="M36 26 L14 48 L36 70 M16 48 H60 Q82 48 82 26"/>',
        "f_line": f'<path {F} d="M56 8 l16 10 -16 10 Z M56 39 l16 10 -16 10 Z M56 70 l16 10 -16 10 Z M26 8 l16 10 -16 10 Z M26 39 l16 10 -16 10 Z M26 70 l16 10 -16 10 Z"/>',
        "f_wedge": f'<path {F} d="M66 38 l18 11 -18 11 Z M40 20 l18 11 -18 11 Z M40 56 l18 11 -18 11 Z M12 4 l18 11 -18 11 Z M12 72 l18 11 -18 11 Z"/>',
        "f_block": f'<path {F} d="M14 14 h18 v18 h-18 Z M40 14 h18 v18 h-18 Z M66 14 h18 v18 h-18 Z M14 40 h18 v18 h-18 Z M40 40 h18 v18 h-18 Z M66 40 h18 v18 h-18 Z M14 66 h18 v18 h-18 Z M40 66 h18 v18 h-18 Z M66 66 h18 v18 h-18 Z"/>',
        "select": f'<path {L} stroke-dasharray="11 11" d="M12 14 H84 V74 H12 Z"/><path {F} d="M46 40 L84 62 L66 66 L58 84 Z"/>',
        "pause": f'<path {F} d="M26 16 h16 v64 h-16 Z M54 16 h16 v64 h-16 Z"/>',
        "speed": f'<path {F} d="M14 18 L46 48 L14 78 Z M48 18 L80 48 L48 78 Z"/>',
        "lock": f'<rect {F} x="22" y="42" width="52" height="40" rx="6"/><path {L} d="M32 42 V30 a16 16 0 0 1 32 0 V42"/>',
        "volley": f'<path {L} d="M12 28 H60 M12 48 H80 M12 68 H60 M48 16 L62 28 L48 40 M70 36 L84 48 L70 60 M48 56 L62 68 L48 80"/>',
        "surge": f'<path {L} d="M48 10 L78 22 V46 Q76 72 48 86 Q20 72 18 46 V22 Z M48 30 V64 M31 47 H65"/>',
        "strike": f'<path {L} d="M48 6 V46 M36 34 L48 48 L60 34 M20 58 Q48 40 76 58 M10 74 Q48 48 86 74 M30 84 H66"/>',
        "jump": f'<circle {L} cx="48" cy="48" r="36"/><path {L} d="M26 48 H66 M52 32 L68 48 L52 64"/>',
        "coin": f'<path {L} d="M48 10 L80 29 V67 L48 86 L16 67 V29 Z"/><path {W} d="M62 38 Q48 26 37 38 Q30 48 37 58 Q48 70 62 58"/>',
        "home": f'<path {F} d="M48 12 L86 46 H74 V82 H56 V58 H40 V82 H22 V46 H10 Z"/>',
        "all": f'<path {F} d="M48 10 l14 22 h-28 Z M24 46 l14 22 h-28 Z M72 46 l14 22 h-28 Z"/><path {L} d="M18 84 H78"/>',
        "small": f'<path {F} d="M48 26 l18 42 -18 -10 -18 10 Z"/>',
        "mid": f'<path {F} d="M48 10 L60 34 V74 H36 V34 Z M22 48 L32 44 V74 H22 Z M74 48 L64 44 V74 H74 Z"/>',
        "large": f'<path {F} d="M48 4 L62 28 V58 L82 66 V84 H14 V66 L34 58 V28 Z"/>',
        "check": f'<path {W} d="M18 50 L40 72 L78 26"/>',
        "close": f'<path {W} d="M24 24 L72 72 M72 24 L24 72"/>',
        "swords": f'<path {L} d="M18 18 L70 70 M78 18 L26 70"/>',
        "supply": f'<path {L} d="M14 34 L48 16 L82 34 V66 L48 84 L14 66 Z M14 34 L48 52 L82 34 M48 52 V84"/>',
        "flag": f'<path {L} d="M26 12 V86"/><path {F} d="M26 14 H78 L64 32 L78 50 H26 Z"/>',
        "tower": f'<path {L} d="M20 84 H76 L68 62 H28 Z M30 62 V44 H60 V62 M60 48 H86 M60 56 H86"/><circle {F} cx="45" cy="30" r="8"/>',
        "mine": f'<circle {F} cx="48" cy="48" r="20"/><path {L} d="M48 10 V24 M48 72 V86 M10 48 H24 M72 48 H86 M21 21 L31 31 M65 65 L75 75 M75 21 L65 31 M31 65 L21 75"/>',
        "dome": f'<path {L} d="M12 70 A36 40 0 0 1 84 70 M8 82 H88"/><circle {F} cx="48" cy="66" r="9"/><path {L} d="M48 44 V52"/>',
        "planet": f'<circle {L} cx="48" cy="48" r="24"/><path {L} d="M27 58 Q4 74 10 80 Q22 88 62 58 Q92 34 86 18 Q80 10 62 26"/>',
        "star": f'<path {F} d="M48 8 L60 36 L90 38 L67 58 L75 88 L48 71 L21 88 L29 58 L6 38 L36 36 Z"/>',
        "engine": f'<path {L} d="M30 12 H66 L74 44 H22 Z"/><path {F} d="M32 54 Q48 60 64 54 Q62 74 48 90 Q34 74 32 54 Z"/>',
        "crown": f'<path {L} d="M14 72 L10 28 L32 48 L48 18 L64 48 L86 28 L82 72 Z M18 84 H78"/>',
        "cut": f'<path {L} d="M12 48 H34 M62 48 H84 M40 34 L56 62 M56 34 L40 62"/>',
        "ship": f'<path {F} d="M86 48 L56 58 L44 78 L30 78 L36 58 L14 62 L14 34 L36 38 L30 18 L44 18 L56 38 Z"/>',
        "em_union": f'<path {L} d="M48 8 L82 28 V68 L48 88 L14 68 V28 Z M48 28 L65 38 V58 L48 68 L31 58 V38 Z"/><circle {F} cx="48" cy="48" r="7"/>',
        "em_dominat": f'<path {F} d="M48 6 L60 44 L90 30 L66 58 L74 90 L48 70 L22 90 L30 58 L6 30 L36 44 Z"/>',
        "em_vael": f'<path {L} d="M70 14 Q24 20 24 52 Q26 80 58 84 Q38 70 40 50 Q44 28 70 14 Z"/><circle {F} cx="64" cy="50" r="9"/>',
        "gear": f'<circle {L} cx="48" cy="48" r="16"/><path {W} d="M48 10 V20 M48 76 V86 M10 48 H20 M76 48 H86 M21 21 L28 28 M68 68 L75 75 M75 21 L68 28 M28 68 L21 75"/>',
    }
    for k, v in d.items():
        png = cairosvg.svg2png(f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">{v}</svg>'.encode())
        I["ic_" + k] = Image.open(io.BytesIO(png)).convert("RGBA")


def pack(images):
    at = Image.new("RGBA", (ATLAS_W, ATLAS_H))
    x = y = row = 0
    pad, rects = 6, {}
    for k, im in sorted(images.items(), key=lambda t: (-t[1].height, t[0])):
        if x + im.width + pad > ATLAS_W:
            x, y, row = 0, y + row, 0
        if y + im.height + pad > ATLAS_H:
            raise SystemExit("Atlas voll")
        at.paste(im, (x + pad // 2, y + pad // 2))
        rects[k] = (x + pad // 2, y + pad // 2, im.width, im.height)
        x += im.width + pad
        row = max(row, im.height + pad)
    print("Atlas bis Zeile", y + row, "Bilder", len(rects))
    at.save(OUT / "atlas.png")
    keys = sorted(rects)
    gd = ["class_name Atlas", "## Erzeugt von tools/build_art.py. Nicht von Hand ändern.", "", 'const TEX := preload("res://assets/atlas.png")', f"const SIZE := Vector2({ATLAS_W}, {ATLAS_H})", ""]
    gd += [f"const {k.upper()} := {i}" for i, k in enumerate(keys)]
    gd += ["", "const RECTS: Array[Rect2] = ["] + [f"\tRect2({a}, {b}, {c}, {d})," for a, b, c, d in (rects[k] for k in keys)] + ["]", "", "const NAMES := {"]
    gd += [f'\t"{k}": {i},' for i, k in enumerate(keys)] + ["}", ""]
    (ROOT / "scripts/view").mkdir(parents=True, exist_ok=True)
    (ROOT / "scripts/view/atlas.gd").write_text("\n".join(gd))


if __name__ == "__main__":
    pack(effects())
    if "atlas" not in sys.argv:   # Planeten brauchen eine halbe Minute extra
        import build_worlds
        build_worlds.main()
