#!/usr/bin/env python3
"""Zeichnet alle Schiffe, Stationen, Effekte und Symbole und packt sie in einen Atlas.

Aufruf:  pip install cairosvg pillow numpy scipy && python3 tools/build_art.py
Ergebnis: assets/atlas.png, assets/nebula.webp, assets/stars_*.png,
          assets/icon*.png und scripts/view/atlas.gd (Lage der Bilder im Atlas).
Alle Schiffe sind in Blau gezeichnet, Rot entsteht im Shader durch Vertauschen der
Farbkanäle (scripts/view/batch.gdshader). Grau bleibt dabei Grau.
Alle Schiffe zeigen nach rechts (+x). Umrisse werden nur für die untere Hälfte
angegeben und an der Längsachse gespiegelt.
"""
import io, math, random, pathlib
import cairosvg
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets"
OUT.mkdir(exist_ok=True)
ATLAS_W, ATLAS_H = 4096, 2048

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


S = {}

# ---------------------------------------------------------------- Union: kantig, industriell
def union():
    p = UNION
    s = Ship(120, 96, p, 2)  # Jäger
    s.pair([(-34, 10), (-6, 9), (6, 38), (-16, 42), (-30, 30)], "plate")
    s.line(4, 38, 24, 38, "light", 3)
    s.full([(52, 0), (30, 7), (4, 12), (-34, 13), (-42, 6), (-42, 0)], "hull", greeble=6)
    s.full([(26, 0), (18, 5), (4, 5), (0, 0)], "light", None)
    s.nozzle(-42, 0, 16, 7)
    S["u_fighter"] = s

    s = Ship(170, 104, p, 3)  # Korvette
    s.pair([(-52, 14), (4, 14), (18, 30), (4, 44), (-40, 44), (-58, 30)], "plate", greeble=6)
    s.line(12, 36, 44, 36, "light", 3.2)
    s.full([(74, 0), (62, 10), (34, 13), (22, 20), (-46, 20), (-60, 12), (-60, 0)], "hull", greeble=12)
    s.full([(44, 0), (36, 7), (12, 7), (6, 0)], "hi", "line", 1.6)
    s.turret(-18, 0, 8)
    s.nozzle(-60, 0, 18, 8); s.nozzle(-56, 34, 13, 7)
    S["u_corvette"] = s

    s = Ship(256, 128, p, 4)  # Fregatte
    s.pair([(-84, 26), (30, 26), (52, 38), (40, 54), (-60, 54), (-92, 42)], "plate", greeble=12)
    s.full([(114, 0), (114, 12), (96, 24), (62, 24), (48, 34), (-70, 34), (-86, 26), (-104, 26), (-104, 0)], "hull", greeble=26)
    s.pair([(70, 8), (106, 8), (106, 14), (92, 20), (70, 20)], "dark", "line", 1.5)
    for x in (-62, -34, -6, 22):
        s.full([(x + 20, 0), (x + 18, 9), (x + 2, 9), (x, 0)], "dark", "line", 1.5)
    s.windows(-70, 40, 28, 7)
    s.turret(50, 0, 9); s.turret(-20, 42, 7)
    s.nozzle(-104, 13, 18, 9); s.nozzle(-92, 42, 12, 8)
    S["u_frigate"] = s

    s = Ship(256, 144, p, 5)  # Raketenfregatte: zwei Rümpfe, offene Mitte
    s.pair([(-100, 26), (-60, 18), (40, 18), (66, 30), (100, 34), (108, 46), (84, 62), (-70, 62), (-104, 50)], "hull", greeble=20)
    s.pair([(-52, 28), (30, 28), (30, 50), (-52, 50)], "dark", "line", 1.5)
    for x in range(-46, 26, 13):
        s.pair([(x, 32), (x + 8, 32), (x + 8, 46), (x, 46)], "hi", "light", 1)
    s.full([(46, 0), (34, 14), (-40, 20), (-76, 12), (-76, 0)], "plate", greeble=10)
    s.turret(4, 0, 8)
    s.windows(50, 90, 50, 7)
    s.nozzle(-102, 38, 18, 9); s.nozzle(-76, 0, 16, 8)
    S["u_missile"] = s

    s = Ship(384, 176, p, 6)  # Kreuzer
    s.pair([(-150, 34), (-70, 40), (60, 40), (96, 52), (70, 78), (-96, 78), (-150, 62)], "plate", greeble=20)
    s.pair([(-80, 52), (44, 52), (56, 58), (44, 68), (-80, 68)], "dark", "line", 1.6)
    s.full([(176, 0), (170, 14), (128, 22), (104, 40), (30, 46), (-120, 46), (-140, 30), (-164, 28), (-164, 0)], "hull", greeble=44)
    s.pair([(116, 6), (164, 6), (160, 12), (124, 17)], "dark", "light", 1.3)
    s.full([(92, 0), (80, 18), (24, 20), (8, 0)], "plate", "line", 1.8, 8)
    s.full([(-34, 0), (-44, 18), (-110, 18), (-120, 0)], "dark", "line", 1.8)
    s.line(-110, 9, -44, 9, "glow", 3, .9)
    s.windows(-110, 90, 34, 7, 1.4)
    s.turret(56, 0, 11); s.turret(-12, 0, 11); s.turret(-20, 60, 9); s.turret(34, 60, 9)
    s.nozzle(-164, 14, 22, 11); s.nozzle(-150, 48, 20, 10)
    S["u_cruiser"] = s

    s = Ship(440, 232, p, 7)  # Träger: zwei Hangardecks
    s.pair([(-170, 44), (-120, 34), (110, 34), (160, 44), (196, 60), (196, 84), (150, 104), (-140, 104), (-180, 84)], "plate", greeble=30)
    s.pair([(-126, 56), (150, 56), (184, 66), (184, 80), (150, 90), (-126, 90)], "dark", "light", 1.8)
    for x in range(-110, 150, 26):
        s.line(x, 73, x + 13, 73, "glow", 3, .9)
    s.full([(150, 0), (140, 20), (100, 36), (-150, 40), (-190, 28), (-196, 0)], "hull", greeble=50)
    s.full([(70, 0), (60, 20), (-10, 24), (-40, 16), (-46, 0)], "plate", "line", 1.8, 10)
    s.full([(48, 0), (42, 9), (10, 9), (4, 0)], "light", None)
    s.windows(-140, 120, 30, 7, 1.5)
    s.turret(106, 0, 10); s.turret(-90, 0, 10); s.turret(-150, 74, 8)
    s.nozzle(-196, 12, 20, 12); s.nozzle(-180, 62, 26, 11)
    S["u_carrier"] = s

    s = Ship(512, 232, p, 8)  # Schlachtschiff
    s.pair([(-200, 44), (-150, 56), (40, 56), (76, 70), (52, 104), (-150, 104), (-206, 82)], "plate", greeble=34)
    s.pair([(90, 40), (180, 40), (222, 52), (196, 74), (110, 74)], "plate", greeble=12)
    s.full([(238, 0), (230, 22), (190, 36), (128, 40), (100, 60), (-150, 64), (-184, 44), (-222, 40), (-222, 0)], "hull", greeble=70)
    s.pair([(150, 8), (226, 8), (222, 18), (184, 28), (150, 28)], "dark", "light", 1.6)
    s.full([(110, 0), (96, 28), (-20, 32), (-50, 20), (-56, 0)], "plate", "line", 2, 16)
    s.full([(30, 0), (24, 13), (-24, 13), (-30, 0)], "light", None)
    s.full([(-80, 0), (-92, 26), (-160, 26), (-172, 0)], "dark", "line", 2)
    s.line(-160, 13, -94, 13, "glow", 4, .95)
    s.windows(-150, 120, 48, 7, 1.6)
    for x in (-130, -70, -10):
        s.turret(x, 82, 12)
    s.turret(78, 0, 15); s.turret(150, 56, 11)
    s.nozzle(-222, 20, 30, 14); s.nozzle(-206, 64, 28, 12)
    S["u_battleship"] = s

    s = Ship(720, 320, p, 9)  # Dreadnought mit Bugkanone
    s.pair([(-290, 60), (-220, 72), (70, 72), (120, 92), (90, 146), (-200, 146), (-300, 112)], "plate", greeble=56)
    s.pair([(130, 48), (250, 44), (326, 58), (300, 92), (150, 100)], "plate", greeble=22)
    s.pair([(-170, 100), (50, 100), (66, 110), (50, 132), (-170, 132)], "dark", "line", 2)
    s.full([(340, 0), (336, 20), (270, 34), (190, 50), (150, 76), (-200, 86), (-250, 60), (-316, 56), (-316, 0)], "hull", greeble=120)
    s.full([(344, 0), (342, 12), (120, 14), (110, 0)], "dark", "light", 2)
    s.line(126, 0, 334, 0, "glow", 7, 1, False)
    s.line(126, 0, 334, 0, "light", 2.5, 1, False)
    for x in (160, 200, 240, 280):
        s.line(x, 18, x + 14, 30, "line", 3)
    s.full([(100, 0), (84, 38), (-60, 44), (-100, 26), (-106, 0)], "plate", "line", 2.4, 26)
    s.full([(36, 0), (28, 18), (-40, 18), (-48, 0)], "light", None)
    s.full([(-130, 0), (-146, 36), (-240, 36), (-254, 0)], "dark", "line", 2.4)
    s.line(-240, 12, -146, 12, "glow", 5); s.line(-240, 25, -146, 25, "glow", 3)
    s.windows(-210, 140, 66, 8, 1.8); s.windows(-200, 80, 58, 8, 1.4)
    for x in (-140, -70, 0):
        s.turret(x, 116, 15)
    s.turret(-190, 62, 11); s.turret(210, 72, 13); s.turret(70, 0, 15)
    s.nozzle(-316, 28, 42, 17); s.nozzle(-300, 86, 36, 15)
    S["u_dreadnought"] = s

    s = Ship(72, 64, p, 10)  # Drohne
    s.pair([(-10, 10), (14, 12), (26, 22), (6, 22), (-14, 18)], "plate")
    s.full([(16, 0), (10, 10), (-16, 12), (-22, 0)], "hull", greeble=4)
    s.dot(4, 0, 4); s.nozzle(-20, 0, 10, 5)
    S["u_drone"] = s

    s = Ship(560, 640, p, 11)  # Werft: Halbmond, Öffnung nach rechts
    arc = lambda r, a: (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))
    ring = [arc(236, a) for a in range(62, 299, 8)] + [arc(150, a) for a in range(292, 67, -9)]
    ring = [(x + 34, y) for x, y in ring]
    s.poly(ring, "hull"); s.greeble(ring, 120); s.poly(ring, "none", "line", 3)
    inner = [(x + 34, y) for x, y in [arc(214, a) for a in range(74, 287, 8)] + [arc(186, a) for a in range(286, 73, -8)]]
    s.poly(inner, "dark", "line", 2)
    for a in range(80, 284, 12):
        x, y = arc(200, a); s.dot(x + 34, y, 5, "glow" if (a // 12) % 2 else "light", .95, False)
    s.pair([(84, 176), (150, 160), (214, 176), (236, 206), (214, 262), (130, 286), (60, 262), (54, 214)], "plate", "line", 3, 34)
    s.pair([(110, 196), (190, 192), (208, 214), (192, 244), (120, 254), (92, 230)], "dark", "line", 2)
    s.turret(150, 222, 19)
    s.full([(40, 0), (30, 54), (-40, 78), (-130, 92), (-226, 76), (-244, 40), (-244, 0)], "plate", "line", 3, 50)
    s.full([(10, 0), (0, 34), (-60, 48), (-130, 46), (-160, 0)], "hull", "line", 2.2, 20)
    s.dot(-76, 0, 26, "dark", 1, False, "line"); s.dot(-76, 0, 16, "glow", 1, False); s.dot(-76, 0, 8, "light", 1, False)
    s.turret(-200, 0, 17); s.turret(-116, 170, 15)
    for y in (22, 60, 98):
        s.line(60, y, 130, y, "line", 3, .7); s.dot(136, y, 4, "glow")
    S["u_station"] = s

    s = Ship(320, 150, p, 12)  # Zerstörer: schlanker Rumpf mit Turmreihe
    s.pair([(-124, 26), (-40, 30), (24, 30), (52, 42), (30, 60), (-96, 60), (-128, 48)], "plate", greeble=16)
    s.full([(150, 0), (142, 11), (104, 18), (72, 30), (-96, 34), (-116, 22), (-138, 20), (-138, 0)], "hull", greeble=36)
    s.pair([(94, 5), (138, 5), (134, 10), (102, 13)], "dark", "light", 1.2)
    s.full([(20, 0), (12, 14), (-34, 15), (-46, 0)], "plate", "line", 1.7, 6)
    s.line(-104, 9, -54, 9, "glow", 2.6, .9)
    s.windows(-90, 66, 25, 7, 1.3)
    s.turret(72, 0, 9); s.turret(42, 0, 9); s.turret(-72, 0, 9); s.turret(-30, 46, 8)
    s.nozzle(-138, 10, 17, 10); s.nozzle(-126, 38, 16, 9)
    S["u_destroyer"] = s

    s = Ship(340, 300, p, 13)  # Bastion: Schildring um schweren Rumpf
    s.pair([(-60, 40), (20, 40), (46, 92), (30, 120), (-50, 120), (-76, 92)], "plate", greeble=20)
    ring = [(118 * math.cos(math.radians(a)), 118 * math.sin(math.radians(a))) for a in range(0, 360, 10)]
    hole = [(98 * math.cos(math.radians(a)), 98 * math.sin(math.radians(a))) for a in range(360, -1, -10)]
    s.poly(ring + ring[:1] + hole, "hull"); s.greeble(ring + ring[:1] + hole, 50); s.poly(ring, "none", "line", 2.4); s.poly(hole, "none", "line", 2)
    for a in range(15, 360, 30):
        s.dot(108 * math.cos(math.radians(a)), 108 * math.sin(math.radians(a)), 5, "glow", 1, False)
    s.full([(160, 0), (146, 16), (90, 26), (60, 40), (-90, 44), (-120, 28), (-150, 24), (-150, 0)], "hull", greeble=40)
    s.dot(0, 0, 30, "dark", 1, False, "line"); s.dot(0, 0, 19, "glow", 1, False); s.dot(0, 0, 9, "light", 1, False)
    s.turret(84, 0, 10); s.turret(-74, 0, 10); s.windows(-110, 110, 34, 8, 1.4)
    s.nozzle(-150, 12, 20, 11); s.nozzle(-72, 104, 18, 9)
    S["u_special"] = s


# ---------------------------------------------------------------- Dominat: Klingen und Stacheln
def dominat():
    p = DOMINAT
    s = Ship(120, 96, p, 22)
    s.pair([(-8, 6), (8, 16), (34, 40), (-4, 30), (-30, 40), (-22, 16)], "plate")
    s.full([(54, 0), (20, 8), (-6, 12), (-44, 8), (-32, 0)], "hull", greeble=6)
    s.full([(24, 0), (12, 5), (-2, 4), (-4, 0)], "light", None)
    s.nozzle(-34, 0, 11, 6)
    S["d_fighter"] = s

    s = Ship(170, 104, p, 23)
    s.pair([(30, 12), (62, 34), (22, 30), (2, 48), (-10, 30), (-46, 46), (-36, 26), (-66, 24), (-44, 10)], "plate", greeble=8)
    s.full([(76, 0), (40, 10), (18, 18), (-40, 18), (-62, 8), (-54, 0)], "hull", greeble=12)
    s.full([(40, 0), (28, 7), (6, 7), (-2, 0)], "hi", "line", 1.6)
    s.turret(-20, 0, 8); s.nozzle(-56, 0, 13, 7)
    S["d_corvette"] = s

    s = Ship(256, 128, p, 24)
    s.pair([(60, 16), (112, 40), (58, 38), (36, 58), (16, 40), (-20, 58), (-30, 40), (-78, 56), (-70, 36), (-112, 32), (-84, 14)], "plate", greeble=16)
    s.full([(118, 0), (84, 14), (50, 26), (-60, 28), (-88, 16), (-104, 12), (-94, 0)], "hull", greeble=26)
    s.full([(70, 0), (54, 11), (10, 13), (-10, 0)], "dark", "line", 1.7)
    s.line(16, 5, 56, 5, "glow", 2.5)
    s.pair([(-20, 6), (-14, 18), (-54, 18), (-66, 8)], "hi", "line", 1.4)
    s.turret(78, 0, 8); s.turret(4, 30, 7); s.nozzle(-96, 0, 18, 9)
    S["d_frigate"] = s

    s = Ship(256, 144, p, 25)
    s.pair([(-60, 14), (0, 22), (50, 26), (110, 56), (54, 50), (20, 66), (-10, 52), (-60, 66), (-58, 48), (-106, 50), (-86, 28)], "hull", greeble=20)
    s.pair([(-44, 28), (28, 34), (44, 42), (20, 48), (-44, 46)], "dark", "line", 1.5)
    for x in range(-38, 28, 13):
        s.pair([(x, 34), (x + 8, 35), (x + 8, 44), (x, 43)], "glow", "light", 1)
    s.full([(74, 0), (30, 12), (-50, 18), (-92, 10), (-80, 0)], "plate", greeble=10)
    s.turret(6, 0, 8); s.nozzle(-84, 0, 16, 8); s.nozzle(-88, 38, 12, 7)
    S["d_missile"] = s

    s = Ship(384, 176, p, 26)
    s.pair([(90, 22), (172, 60), (96, 54), (60, 82), (34, 58), (-20, 84), (-32, 60), (-100, 82), (-92, 56), (-168, 58), (-140, 34), (-120, 20)], "plate", greeble=26)
    s.full([(180, 0), (130, 18), (90, 36), (10, 44), (-100, 42), (-136, 24), (-164, 20), (-146, 0)], "hull", greeble=44)
    s.full([(120, 0), (96, 16), (40, 22), (20, 0)], "dark", "line", 2)
    s.line(44, 8, 98, 6, "glow", 3)
    s.pair([(10, 10), (0, 30), (-60, 32), (-96, 20), (-90, 8)], "hi", "line", 1.6, 5)
    s.windows(-100, 80, 38, 8, 1.4)
    s.turret(4, 0, 11); s.turret(132, 0, 8); s.turret(50, 50, 9); s.turret(-40, 52, 9)
    s.nozzle(-150, 0, 24, 11); s.nozzle(-150, 42, 13, 9)
    S["d_cruiser"] = s

    s = Ship(440, 232, p, 27)
    s.pair([(60, 30), (140, 44), (206, 96), (130, 82), (90, 112), (50, 90), (-20, 112), (-40, 92), (-120, 112), (-116, 88), (-196, 92), (-160, 60), (-150, 34)], "plate", greeble=36)
    s.pair([(-110, 52), (100, 52), (140, 68), (96, 78), (-110, 80)], "dark", "light", 1.8)
    for x in range(-98, 100, 26):
        s.line(x, 66, x + 13, 66, "glow", 3)
    s.full([(172, 0), (130, 20), (80, 36), (-120, 42), (-170, 24), (-198, 18), (-180, 0)], "hull", greeble=50)
    s.full([(100, 0), (76, 20), (10, 26), (-30, 14), (-40, 0)], "plate", "line", 1.8, 10)
    s.full([(60, 0), (46, 9), (14, 9), (4, 0)], "light", None)
    s.turret(126, 0, 9); s.turret(-90, 0, 11); s.nozzle(-182, 0, 28, 12); s.nozzle(-168, 74, 18, 10)
    S["d_carrier"] = s

    s = Ship(512, 232, p, 28)
    s.pair([(120, 30), (232, 84), (130, 74), (92, 110), (56, 80), (0, 112), (-20, 84), (-90, 112), (-100, 84), (-180, 108), (-160, 76), (-232, 76), (-190, 44), (-160, 26)], "plate", greeble=46)
    s.full([(244, 0), (180, 22), (120, 48), (20, 60), (-140, 58), (-184, 34), (-226, 28), (-204, 0)], "hull", greeble=70)
    s.full([(168, 0), (130, 22), (60, 30), (30, 0)], "dark", "line", 2.2)
    s.line(66, 12, 128, 8, "glow", 4)
    s.pair([(20, 12), (4, 44), (-80, 46), (-140, 30), (-130, 10)], "hi", "line", 1.8, 8)
    s.full([(-10, 0), (-20, 11), (-66, 11), (-76, 0)], "light", None)
    s.windows(-140, 110, 52, 8, 1.6)
    s.turret(24, 0, 14); s.turret(190, 0, 10)
    for x in (60, -30, -110):
        s.turret(x, 74, 12)
    s.nozzle(-208, 0, 34, 14); s.nozzle(-206, 56, 18, 11)
    S["d_battleship"] = s

    s = Ship(720, 320, p, 29)
    s.pair([(170, 44), (330, 120), (190, 104), (150, 152), (100, 112), (20, 154), (0, 116), (-100, 154), (-116, 118), (-230, 150), (-206, 108), (-330, 112), (-270, 64), (-230, 40)], "plate", greeble=80)
    s.full([(300, 0), (240, 36), (170, 64), (30, 82), (-200, 80), (-260, 48), (-322, 40), (-290, 0)], "hull", greeble=120)
    s.pair([(130, 18), (250, 14), (346, 26), (256, 34), (150, 40)], "hi", "line", 2.4, 6)
    s.full([(346, 0), (300, 10), (110, 12), (96, 0)], "dark", "light", 2)
    s.line(116, 0, 326, 0, "glow", 7, 1, False); s.line(116, 0, 326, 0, "light", 2.5, 1, False)
    s.full([(84, 0), (60, 34), (-40, 42), (-90, 20), (-100, 0)], "plate", "line", 2.4, 24)
    s.full([(30, 0), (20, 16), (-36, 16), (-48, 0)], "light", None)
    s.pair([(-120, 10), (-130, 50), (-200, 54), (-250, 30), (-240, 10)], "dark", "line", 2.2)
    s.line(-226, 22, -140, 22, "glow", 5); s.line(-214, 38, -140, 38, "glow", 3)
    s.windows(-190, 150, 70, 8, 1.8)
    s.turret(60, 0, 15); s.turret(210, 64, 12); s.turret(-170, 0, 13)
    for x in (110, 10, -90):
        s.turret(x, 104, 15)
    s.nozzle(-294, 0, 46, 17); s.nozzle(-290, 80, 26, 14)
    S["d_dreadnought"] = s

    s = Ship(72, 64, p, 30)
    s.pair([(-10, 6), (12, 12), (30, 26), (2, 20), (-18, 24)], "plate")
    s.full([(20, 0), (4, 9), (-18, 8), (-24, 0)], "hull", greeble=4)
    s.dot(2, 0, 4); s.nozzle(-20, 0, 9, 5)
    S["d_drone"] = s

    s = Ship(560, 640, p, 31)  # Station: Klingenkranz, Öffnung nach links wird im Spiel gedreht
    for k, (a, l) in enumerate(((66, 306), (92, 276), (118, 290), (146, 270))):
        t = math.radians(a); c, q = math.cos(t), math.sin(t)
        half = [(110, 0), (150, 34), (l - 50, 30), (l, 0)]
        s.pair([(x * c - y * q, x * q + y * c) for x, y in half + [(x, -y) for x, y in reversed(half) if y]], "plate", "line", 3, 14)
    arc = lambda r, a: (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))
    ring = [arc(206, a) for a in range(56, 305, 8)] + [arc(132, a) for a in range(300, 59, -9)]
    s.poly(ring, "hull"); s.greeble(ring, 110); s.poly(ring, "none", "line", 3)
    inner = [arc(184, a) for a in range(66, 295, 8)] + [arc(158, a) for a in range(294, 65, -8)]
    s.poly(inner, "dark", "line", 2)
    for a in range(72, 292, 12):
        x, y = arc(171, a); s.dot(x, y, 5, "glow" if (a // 12) % 2 else "light", .95, False)
    s.full([(150, 0), (60, 30), (20, 74), (-60, 88), (-150, 60), (-262, 40), (-226, 0)], "plate", "line", 3, 50)
    s.full([(70, 0), (20, 30), (-60, 48), (-120, 34), (-140, 0)], "hull", "line", 2.2, 20)
    s.dot(-40, 0, 26, "dark", 1, False, "line"); s.dot(-40, 0, 16, "glow", 1, False); s.dot(-40, 0, 8, "light", 1, False)
    s.turret(-176, 0, 16); s.turret(70, 190, 17); s.turret(-96, 156, 15); s.turret(96, 0, 12)
    S["d_station"] = s

    s = Ship(320, 150, p, 32)
    s.pair([(70, 18), (142, 52), (80, 46), (48, 68), (28, 46), (-30, 68), (-40, 46), (-104, 64), (-92, 42), (-144, 40), (-110, 18)], "plate", greeble=18)
    s.full([(150, 0), (108, 14), (66, 30), (-70, 32), (-108, 18), (-136, 14), (-122, 0)], "hull", greeble=34)
    s.full([(96, 0), (72, 13), (18, 16), (0, 0)], "dark", "line", 1.8)
    s.line(20, 6, 74, 5, "glow", 2.6)
    s.pair([(-10, 8), (-18, 23), (-66, 24), (-88, 9)], "hi", "line", 1.5, 4)
    s.turret(106, 0, 8); s.turret(-34, 0, 9); s.turret(36, 40, 8); s.turret(-56, 42, 8)
    s.nozzle(-124, 0, 20, 10); s.nozzle(-126, 30, 12, 8)
    S["d_destroyer"] = s

    s = Ship(340, 220, p, 33)  # Sturmbock: zwei Rammklingen um die Plasmakanone
    s.pair([(-90, 30), (10, 34), (60, 44), (164, 30), (110, 66), (40, 78), (56, 100), (-20, 84), (-60, 104), (-70, 80), (-150, 84), (-120, 52)], "plate", greeble=34)
    s.pair([(30, 50), (140, 38), (100, 58), (40, 66)], "hi", "light", 2)
    s.full([(96, 0), (70, 26), (20, 42), (-90, 44), (-126, 26), (-156, 20), (-140, 0)], "hull", greeble=44)
    s.full([(130, 0), (128, 10), (20, 15), (6, 0)], "dark", "light", 2)
    s.line(20, 0, 124, 0, "glow", 8, 1, False); s.line(20, 0, 124, 0, "light", 3, 1, False)
    s.pair([(-20, 10), (-30, 32), (-90, 32), (-112, 12)], "dark", "line", 1.8)
    s.line(-98, 20, -36, 20, "glow", 4)
    s.turret(-4, 26, 9); s.turret(-60, 62, 10)
    s.nozzle(-142, 0, 28, 12); s.nozzle(-134, 62, 18, 10)
    S["d_special"] = s


# ---------------------------------------------------------------- Vael: gewachsen, weich, Sicheln
def smooth(p, n=7):
    """Weicher offener Zug durch alle Punkte (Catmull-Rom)."""
    q = [p[0]] + p + [p[-1]]
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1], q[i], q[i + 1], q[i + 2]
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out + [p[-1]]


def vael():
    p = VAEL

    def sickle(s, x, y, l, w, bend, fill="plate", tip=1.0):
        """Sichelflügel: wächst bei x,y aus dem Rumpf und biegt nach vorn (bend>0) oder hinten."""
        outer = smooth([(x - l * .30, y), (x - l * .22, y + w * .62), (x + bend * .35, y + w * .98), (x + bend, y + w * tip)])
        inner = smooth([(x + bend, y + w * tip), (x + bend * .30 + l * .10, y + w * .70), (x + l * .20, y + w * .30), (x + l * .34, y)])
        s.pair(outer + inner, fill, "line", 1.8, 5)

    def body(s, l, w, nose=.25, ribs=5, eye=.0, r=None):
        half = smooth([(l * .5, 0), (l * (.5 - nose * .4), w * .20), (l * .12, w * .46), (-l * .18, w * .5), (-l * .40, w * .26), (-l * .5, 0)])
        s.full(half, "hull", "line", 2, 10)
        core = smooth([(l * .34, 0), (l * .10, w * .20), (-l * .16, w * .24), (-l * .36, 0)])
        s.full(core, "plate", "line", 1.5)
        for i in range(ribs):
            x = -l * .30 + i * l * .52 / max(1, ribs - 1)
            s.line(x, w * .16, x - l * .035, w * .38, "dark", max(1.4, w * .035), .75)
        r = r or w * .15
        s.dot(l * eye, 0, r * 1.5, "dark", 1, False, "line"); s.dot(l * eye, 0, r, "glow", 1, False); s.dot(l * eye, 0, r * .5, "light", 1, False)

    def pods(s, pp, r):
        for x, y in pp:
            s.dot(x, y, r * 1.5, "dark", 1, True, "line"); s.dot(x, y, r, "glow"); s.dot(x + r * .3, y, r * .45, "light")

    s = Ship(120, 96, p, 42); sickle(s, -4, 7, 44, 36, 34); body(s, 88, 28, ribs=3, eye=.05); s.nozzle(-40, 0, 9, 5); S["v_fighter"] = s
    s = Ship(170, 104, p, 43); sickle(s, -34, 10, 54, 38, -28, "hull"); sickle(s, 14, 9, 52, 40, 34); body(s, 146, 38, ribs=4, eye=.08); s.nozzle(-68, 0, 12, 6); S["v_corvette"] = s
    s = Ship(256, 128, p, 44); sickle(s, -66, 16, 70, 40, -34, "hull"); sickle(s, 0, 20, 88, 42, 46); body(s, 230, 56, ribs=6, eye=.12); pods(s, [(-30, 38)], 5); s.nozzle(-110, 0, 18, 8); S["v_frigate"] = s
    s = Ship(256, 144, p, 45); sickle(s, 30, 16, 80, 52, 62); sickle(s, -50, 18, 80, 52, -50); body(s, 190, 52, ribs=5, eye=-.1); pods(s, [(-20, 34), (4, 36), (-42, 34)], 6); s.nozzle(-92, 0, 16, 8); S["v_missile"] = s
    s = Ship(320, 150, p, 46); sickle(s, -84, 18, 84, 46, -44, "hull"); sickle(s, -10, 24, 92, 48, 40); sickle(s, 60, 14, 60, 34, 46, "hi"); body(s, 290, 62, ribs=8, eye=.14); pods(s, [(-46, 40), (-14, 46)], 6); s.nozzle(-138, 0, 20, 9); S["v_destroyer"] = s
    s = Ship(384, 176, p, 47); sickle(s, -104, 24, 104, 56, -54, "hull"); sickle(s, -20, 32, 120, 52, 56); sickle(s, 78, 18, 74, 44, 58, "hi"); body(s, 346, 86, ribs=9, eye=.10); pods(s, [(-70, 48), (-34, 56), (4, 56)], 7); s.nozzle(-164, 0, 26, 11); S["v_cruiser"] = s
    s = Ship(400, 240, p, 48)  # Phantom: flacher Rochen
    s.pair(smooth([(150, 6), (90, 40), (20, 96), (-70, 116), (-150, 108), (-100, 74), (-90, 40), (-150, 8)]), "plate", "line", 2.2, 26)
    s.pair(smooth([(70, 24), (10, 70), (-70, 92), (-70, 60), (-40, 26)]), "dark", "line", 1.6)
    body(s, 370, 58, ribs=9, eye=.22); pods(s, [(-60, 74), (-24, 66), (10, 50)], 6)
    s.line(110, 0, 178, 0, "glow", 6, 1, False); s.line(110, 0, 178, 0, "light", 2, 1, False); s.nozzle(-178, 0, 18, 10); S["v_special"] = s
    s = Ship(440, 232, p, 49); sickle(s, -110, 40, 150, 70, -80, "hull"); sickle(s, 20, 46, 170, 66, 96); sickle(s, 120, 24, 70, 48, 70, "hi"); body(s, 390, 136, .3, 10, -.05)
    pods(s, [(-120, 50), (-84, 60), (-46, 66), (-8, 66), (30, 60), (66, 48)], 9); s.nozzle(-186, 0, 34, 13); S["v_carrier"] = s
    s = Ship(512, 232, p, 50); sickle(s, -150, 30, 130, 78, -72, "hull"); sickle(s, -40, 44, 160, 70, 70); sickle(s, 70, 38, 120, 66, 84); sickle(s, 160, 18, 70, 44, 70, "hi"); body(s, 476, 122, ribs=12, eye=.12)
    pods(s, [(-100, 68), (-56, 76), (-10, 78), (36, 72)], 9); s.nozzle(-226, 0, 36, 14); S["v_battleship"] = s
    s = Ship(720, 320, p, 51); sickle(s, -220, 44, 180, 106, -100, "hull"); sickle(s, -90, 62, 210, 94, 70); sickle(s, 50, 62, 190, 92, 110); sickle(s, 190, 34, 120, 70, 130, "hi"); body(s, 680, 172, ribs=16, eye=.08, r=28)
    s.line(110, 0, 336, 0, "glow", 8, 1, False); s.line(110, 0, 336, 0, "light", 3, 1, False)
    pods(s, [(-170, 88), (-120, 100), (-60, 106), (0, 106), (60, 98), (120, 82)], 11); s.nozzle(-326, 0, 48, 17); S["v_dreadnought"] = s
    s = Ship(72, 64, p, 52); sickle(s, 4, 6, 26, 20, 18); body(s, 46, 24, ribs=0, eye=0, r=4); S["v_drone"] = s
    s = Ship(560, 640, p, 53)  # Station: Blüte mit zwei großen Sicheln
    for k, a in enumerate((58, 84, 110, 136, 160)):
        t = math.radians(a); c, q = math.cos(t), math.sin(t); l = (300, 262, 280, 250, 262)[k]
        petal = smooth([(96, -30), (l * .62, -44), (l * .92, -20), (l, 6)]) + smooth([(l, 6), (l * .80, 34), (l * .5, 40), (96, 30)])
        s.pair([(x * c - y * q, x * q + y * c) for x, y in petal], "plate" if k % 2 else "hull", "line", 3, 12)
        for d in (150, 190, 226):
            s.dot(d * c, d * q, 7, "glow", .95)
    s.full(smooth([(170, 0), (120, 70), (20, 132), (-100, 120), (-190, 60), (-240, 0)]), "hull", "line", 3, 60)
    s.full(smooth([(110, 0), (60, 56), (-40, 84), (-130, 50), (-170, 0)]), "plate", "line", 2.4, 20)
    for x in range(-150, 100, 26):
        s.line(x, 70 - abs(x + 30) * .3, x - 12, 100 - abs(x + 30) * .3, "dark", 5, .7)
    s.dot(-30, 0, 44, "dark", 1, False, "line"); s.dot(-30, 0, 30, "glow", 1, False); s.dot(-30, 0, 15, "light", 1, False)
    s.turret(120, 0, 13); s.turret(-190, 0, 15); s.turret(70, 100, 14); s.turret(-110, 96, 14)
    S["v_station"] = s


# ---------------------------------------------------------------- Verteidigungstürme
def towers():
    p = UNION
    s = Ship(150, 150, p, 70)
    oct_ = lambda r, o=22.5: [(r * math.cos(math.radians(a + o)), r * math.sin(math.radians(a + o))) for a in range(0, 360, 45)]
    for a in range(0, 360, 90):
        t = math.radians(a + 45); c, q = math.cos(t), math.sin(t)
        s.poly([(x * c - y * q, x * q + y * c) for x, y in [(40, -15), (68, -10), (68, 10), (40, 15)]], "plate", "line", 2.2)
    s.poly(oct_(52), "hull"); s.greeble(oct_(52), 26); s.poly(oct_(52), "none", "line", 2.6); s.poly(oct_(36), "dark", "line", 2)
    for a in range(0, 360, 45):
        s.dot(44 * math.cos(math.radians(a)), 44 * math.sin(math.radians(a)), 2.6, "glow", 1, False)
    S["tw_base"] = s
    s = Ship(120, 80, p, 71)  # Flakturm: vier kurze Rohre
    for y in (-15, -6, 6, 15):
        s.poly([(8, y - 2.6), (44, y - 2.6), (44, y + 2.6), (8, y + 2.6)], "light", "dark", 1)
    s.full([(18, 0), (18, 20), (-16, 22), (-24, 12), (-24, 0)], "plate", "line", 2, 5); s.dot(-6, 0, 7, "glow", 1, False)
    S["tw_flak"] = s
    s = Ship(120, 80, p, 72)  # Plasmaturm: zwei schwere Rohre
    for y in (-11, 11):
        s.poly([(8, y - 6), (54, y - 4), (54, y + 4), (8, y + 6)], "hull", "line", 1.8); s.line(16, y, 50, y, "glow", 3, 1, False)
    s.full([(18, 0), (12, 24), (-20, 26), (-32, 14), (-32, 0)], "plate", "line", 2.2, 6); s.dot(-8, 0, 10, "dark", 1, False, "line"); s.dot(-8, 0, 6, "glow", 1, False)
    S["tw_plasma"] = s
    s = Ship(130, 90, p, 73)  # Raketenturm: zwei Magazine
    s.full([(10, 0), (6, 14), (-24, 14), (-34, 0)], "hull", "line", 2)
    s.pair([(-26, 10), (32, 10), (32, 36), (-26, 36)], "plate", "line", 2.2, 5)
    for y in (17, 29):
        for x in (4, 20):
            s.dot(x, y, 4.6, "dark", 1, True, "line"); s.dot(x + 1, y, 2.2, "light")
    S["tw_rocket"] = s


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


def fire(I):
    """Feuerball in 16 Bildern: weißer Kern, aufreißende Flammen, dunkler Rauch."""
    n, a, b = 144, noise(288, 6, 91, 5), noise(288, 6, 92, 5)
    x, y = grid(n); r = np.hypot(x, y); ang = np.arctan2(y, x)
    for f in range(16):
        t = f / 15
        size = .34 + .60 * (1 - (1 - t) ** 2.6)
        zoom = 1.0 / (.55 + size * .75)
        u = lambda q, o: q[((y * zoom * 70 + 144 + o) % 288).astype(int), ((x * zoom * 70 + 144 - o) % 288).astype(int)]
        edge = r / size + (u(a, f * 2) - .5) * (.55 + .5 * t)
        body = np.clip((1 - edge) * (5 - 2.2 * t), 0, 1)
        heat = np.clip((1.18 - edge * .8) * (1.25 - 1.25 * t ** .8) + (u(b, -f * 3) - .5) * .9, 0, 1.3)
        holes = np.clip((u(b, f * 4) - .15 - .75 * t ** 1.5) * 5, 0, 1)
        col = np.stack([np.clip(.10 + heat * 2.1, 0, 1), np.clip(.07 + (heat - .28) * 1.75, .05, 1), np.clip(.07 + (heat - .70) * 1.9, .045, 1)], 2)
        al = body * (holes if t > .25 else np.maximum(holes, 1 - t * 4)) * np.clip((1 - t) * 3.2, 0, 1)
        I[f"fire{f:02d}"] = Image.fromarray((np.dstack([col, np.clip(al, 0, 1)]) * 255).astype(np.uint8))


def effects():
    I = {}
    x, y = grid(128); r = np.hypot(x, y)
    I["glow"] = white(np.clip(1 - r, 0, 1) ** 2.2)
    I["core"] = white(np.clip(1.25 - r * 1.25, 0, 1) ** 1.2 * (r < 1) + np.clip(1 - r * 2.2, 0, 1))
    x, y = grid(256); r = np.hypot(x, y)
    I["shock"] = white(np.exp(-((r - .86) / .045) ** 2) + .35 * np.clip((r - .35) / .5, 0, 1) ** 2 * (r < .86))
    x, y = grid(256); r = np.hypot(x, y); a = np.arctan2(y, x)
    I["shield"] = white((np.exp(-((r - .9) / .03) ** 2) * .9 + .30 * np.clip(r / .9, 0, 1) ** 4 * (r < .9)) * np.clip(np.cos(a) * 1.3 - .1, 0, 1) ** 1.2)
    I["ring"] = white(np.clip(1 - np.abs(r - .94) / .035, 0, 1))
    dash = (np.sin(a * 12) > -.1)
    I["ring_dash"] = white(np.clip(1 - np.abs(r - .94) / .03, 0, 1) * dash)
    I["disc"] = white((r < .97) * 1.0)
    x, y = grid(128, 32)
    I["bolt"] = white(np.exp(-(y / .35) ** 2) * np.clip(1 - np.abs(x) ** 3, 0, 1) * np.clip((x + 1.05), 0, 1))
    I["beam"] = white(np.exp(-(y / .4) ** 2) * np.ones_like(x))
    x, y = grid(128, 48)
    I["trail"] = white(np.exp(-(y / (.12 + .4 * (x + 1) / 2)) ** 2) * ((x + 1) / 2) ** 1.6 * np.clip((1 - x) * 12, 0, 1))
    n = noise(128, 5, 5); x, y = grid(128); r = np.hypot(x, y)
    I["smoke"] = white(np.clip(1 - r, 0, 1) ** .9 * np.clip(n * 1.7 - .45, 0, 1))
    I["spark"] = white(np.clip(1 - np.abs(y) * 9 - np.abs(x) * .9, 0, 1) + np.clip(1 - np.abs(x) * 9 - np.abs(y) * .9, 0, 1))
    I["white"] = Image.new("RGBA", (16, 16), (255, 255, 255, 255))
    # Rakete, Trümmer
    s = Ship(48, 24, UNION); s.pair([(-18, 2), (-6, 2), (-16, 9)], "hi", None); s.full([(20, 0), (10, 4), (-16, 4), (-16, 0)], "light", "line", 1.5); I["rocket"] = s.img()
    for k in range(3):
        g = random.Random(80 + k); s = Ship(72, 72, dict(dark="#101318", hull="#4b525d", plate="#646c78", hi="#7d8692", line="#9aa4b0", light="#c8d0d8", glow="#ff9a3c"), 5 + k)
        o = [((26 + g.uniform(-15, 6)) * math.cos(i / 9 * math.tau), (20 + g.uniform(-12, 6)) * math.sin(i / 9 * math.tau)) for i in range(9)]
        s.poly(o, "hull"); s.greeble(o, 9); s.poly(o, "none", "dark", 2); I[f"debris{k}"] = shade(s.img(), seed=k)
    fire(I)
    for k in range(2):   # weiche Wolken für Nebelfelder
        x, y = grid(256); r = np.hypot(x, y); q = noise(256, 6, 300 + k, 3)
        I[f"cloud{k}"] = white(np.clip(1 - r * 1.02, 0, 1) ** .8 * np.clip(q * 1.5 - .25, 0, 1))
    n = noise(128, 5, 77); I["grime"] = Image.fromarray(np.dstack([(n * 255).astype(np.uint8)] * 3 + [np.full((128, 128), 255, np.uint8)]))
    # Asteroiden und Erz
    for k in range(3):
        rng = random.Random(40 + k); s = Ship(160, 160, dict(dark="#15161b", hull="#33343d", plate="#454651", hi="#5a5b66", line="#7d7f8c", light="#a5a7b3", glow="#ff9a3c"), 50 + k)
        o = [((58 + rng.uniform(-12, 14)) * math.cos(i / 11 * math.tau), (58 + rng.uniform(-12, 14)) * math.sin(i / 11 * math.tau)) for i in range(11)]
        s.poly(o, "hull"); s.greeble(o, 14); s.poly([(x * .72 - 7, y * .72 - 7) for x, y in o], "plate", None, op=.55)
        for _ in range(5):
            cx, cy, cr = rng.uniform(-30, 30), rng.uniform(-30, 30), rng.uniform(4, 11)
            s.dot(cx, cy, cr, "dark", .7, False); s.dot(cx + 1.5, cy + 1.5, cr * .75, "hull", .9, False)
        for _ in range(4):
            cx, cy = rng.uniform(-32, 32), rng.uniform(-32, 32); q = rng.uniform(5, 10)
            s.poly([(cx, cy - q * 1.4), (cx + q * .7, cy), (cx, cy + q), (cx - q * .7, cy)], "#ff7a26", "#ffd08a", 1.4)
        s.poly(o, "none", "line", 2)
        I[f"rock{k}"] = shade(s.img(), seed=k)
    for k in range(3):
        rng = random.Random(60 + k); s = Ship(120, 120, dict(dark="#17181d", hull="#3a3c46", plate="#4b4d59", hi="#5f616d", line="#20222a", light="#a5a7b3", glow="#ffffff"), 90 + k)
        o = [((44 + rng.uniform(-14, 12)) * math.cos(i / 10 * math.tau), (38 + rng.uniform(-12, 12)) * math.sin(i / 10 * math.tau)) for i in range(10)]
        s.poly(o, "hull"); s.greeble(o, 10)
        for _ in range(4):
            cx, cy, cr = rng.uniform(-22, 22), rng.uniform(-20, 20), rng.uniform(4, 10)
            s.dot(cx, cy, cr, "dark", .7, False); s.dot(cx + 1.5, cy + 2, cr * .72, "plate", .9, False)
        I[f"stone{k}"] = shade(s.img(), seed=20 + k)
    ore = dict(dark="#7a2606", hull="#d84a12", plate="#ff7a26", hi="#ffa24d", line="#ffd29a", light="#fff0d8", glow="#ff9a3c")
    s = Ship(96, 96, ore)
    s.poly([(-6, -40), (12, -18), (6, 34), (-16, 34), (-22, -14)], "hull", "line", 2.5); s.poly([(-6, -40), (12, -18), (0, 34), (-4, 34), (-6, -12)], "plate")
    s.poly([(24, -16), (36, 2), (26, 34), (8, 34), (12, 2)], "hull", "line", 2.5); s.poly([(24, -16), (36, 2), (26, 34), (22, 4)], "hi")
    s.poly([(-28, 0), (-16, 14), (-20, 34), (-36, 34), (-40, 16)], "plate", "line", 2.5)
    I["ic_ore"] = s.img()
    # Relaisstation (neutral, wird eingefärbt)
    g = dict(dark="#2a2d33", hull="#7d838f", plate="#a3a9b5", hi="#c3c8d2", line="#ffffff", light="#ffffff", glow="#ffffff")
    s = Ship(256, 256, g, 60)
    for k in range(3):
        t = math.tau * k / 3 - math.pi / 2; c, q = math.cos(t), math.sin(t)
        P = lambda L: [(x * c - y * q, x * q + y * c) for x, y in L]
        a = P([(30, -12), (84, -12), (84, 12), (30, 12)]); s.poly(a, "hull", "line", 2.4)
        b = P([(80, -34), (108, -22), (112, 0), (108, 22), (80, 34), (74, 0)]); s.poly(b, "plate"); s.greeble(b, 8); s.poly(b, "none", "line", 2.4)
    o = [(46 * math.cos(i / 6 * math.tau), 46 * math.sin(i / 6 * math.tau)) for i in range(6)]
    s.poly(o, "hull"); s.greeble(o, 14); s.poly(o, "none", "line", 3)
    s.dot(0, 0, 24, "dark", 1, False, "line"); s.dot(0, 0, 13, "light", 1, False)
    I["relay"] = shade(s.img())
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
        "grid": f'<path {L} d="M14 14 H82 V82 H14 Z M37 14 V82 M60 14 V82 M14 37 H82 M14 60 H82"/><path {F} d="M37 37 h23 v23 h-23 Z M14 60 h23 v22 h-23 Z"/>',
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


def background():
    n = 1024
    a, b, c, d = noise(n, 8, 11, 3), noise(n, 8, 23, 3), noise(n, 7, 37, 2), noise(n, 8, 51, 6)
    cloud = np.clip(a * 1.7 - .62, 0, 1) ** 1.4
    warm = np.clip(b * 1.8 - .85, 0, 1) ** 1.5
    lane = np.clip(1.25 - c * 1.25, 0, 1) * (1 - np.clip((d - .55) * 3.2, 0, .8))   # dunkle Staubbahnen
    ridge = np.clip(1 - np.abs(d - .5) * 9, 0, 1) ** 2 * cloud                       # helle Fäden
    base = np.zeros((n, n, 3)) + np.array([5, 7, 14])
    base += (cloud * lane)[..., None] * np.array([34, 74, 112])
    base += (warm * lane)[..., None] * np.array([112, 66, 40])
    base += (cloud * warm)[..., None] * np.array([110, 48, 120])
    base += ridge[..., None] * np.array([46, 70, 92])
    base += np.random.default_rng(1).uniform(-1, 1, base.shape)
    Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(OUT / "nebula.webp", quality=90)
    for i, (cnt, big) in enumerate(((420, 0), (150, 9))):
        m = 1024; rng = np.random.default_rng(70 + i)
        im = np.zeros((m, m, 3), np.float32)
        for _ in range(cnt):
            px, py = rng.integers(0, m, 2)
            im[py, px] += rng.uniform(.25, 1) ** 2 * np.array([1, .95, .9]) * rng.uniform(.7, 1.1, 3)
        im = gaussian_filter(im, (.75, .75, 0), mode="wrap") * 3.2
        fl = np.zeros_like(im)
        for _ in range(big):
            px, py = rng.integers(0, m, 2); c = rng.uniform(.5, 1)
            for d in range(-13, 14):
                f = c * (1 - abs(d) / 14) ** 3
                fl[(py + d) % m, px] += f; fl[py, (px + d) % m] += f
            fl[py, px] += 2
        im += gaussian_filter(fl, (.6, .6, 0), mode="wrap") + gaussian_filter(fl, (5, 5, 0), mode="wrap") * 3
        im = np.clip(im, 0, 1); al = im.max(2, keepdims=True)
        Image.fromarray((np.dstack([im / np.maximum(al, 1e-4), al]) * 255).astype(np.uint8)).save(OUT / f"stars_{i}.png")


def planets():
    """Vier Himmelskörper für den Hintergrund, beleuchtet von links oben."""
    N = 900
    x, y = grid(N); R = .74
    px, py = x / R, y / R; rr = np.hypot(px, py)
    z = np.sqrt(np.clip(1 - rr ** 2, 0, 1))
    lon, lat = np.arctan2(px, z + 1e-6), np.arcsin(np.clip(py, -1, 1))
    def tex(q, sx=1.0, sy=1.0, off=0):
        m = q.shape[0]
        u, v = (lon / math.pi * m * .5 * sx + off) % m, (lat / math.pi * m * .5 * sy + off * .7) % m
        u0, v0 = u.astype(int), v.astype(int); fu, fv = u - u0, v - v0
        g = lambda i, j: q[(v0 + j) % m, (u0 + i) % m]
        return (g(0, 0) * (1 - fu) + g(1, 0) * fu) * (1 - fv) + (g(0, 1) * (1 - fu) + g(1, 1) * fu) * fv
    A, B, C = noise(1024, 8, 201, 4), noise(1024, 8, 202, 5), noise(1024, 7, 203, 3)
    ramp = lambda v, ks, cs: np.stack([np.interp(v, ks, [c[i] for c in cs]) for i in range(3)], 2)
    a, b, c = tex(A), tex(B, off=100), tex(C, off=300)
    warp = tex(A, .5, 5, 40) * .16 + tex(B, 1.4, 6, 9) * .05
    band = (np.sin((lat * 9 + warp * 16)) * .5 + .5) * .75 + tex(C, .4, 7) * .25
    vein = np.abs(a - .5) * 1.3 + np.abs(b - .5) * .7 + np.clip(.45 - c, 0, 1) * .5
    kinds = {
        "terra": (ramp(a, [0, .47, .5, .53, .66, .82, 1], [(5, 18, 42), (12, 46, 84), (30, 84, 110), (96, 92, 62), (62, 84, 48), (96, 86, 70), (190, 196, 200)]), (90, 170, 255), .9),
        "gas": (ramp(band, [0, .3, .5, .7, 1], [(92, 52, 34), (168, 108, 66), (214, 170, 122), (150, 92, 64), (232, 204, 164)]), (255, 190, 130), .6),
        "lava": (ramp(vein, [0, .05, .11, .18, .3, 1], [(255, 208, 90), (255, 120, 24), (150, 34, 8), (44, 20, 20), (32, 26, 30), (74, 64, 66)]), (255, 110, 50), .8),
        "ice": (ramp(a * .6 + b * .4, [0, .4, .5, .6, 1], [(46, 86, 116), (104, 150, 176), (164, 198, 212), (206, 226, 232), (246, 250, 252)]), (150, 220, 255), .8),
    }
    gy, gx = np.gradient(gaussian_filter(a, 1.2)); bump = np.clip((gx + gy) * 16, -.5, .5)
    L = np.array([-.62, -.50, .60]); L /= np.linalg.norm(L)
    for k, (col, atm, haze) in kinds.items():
        col = col / 255
        dif = np.clip(px * L[0] + py * L[1] + z * L[2] - (0 if k == "gas" else bump * .8), 0, 1)
        lit = dif ** .85 * 1.15
        if k == "terra":
            cl = np.clip((b - .52) * 4, 0, 1) * .85; col = col * (1 - cl[..., None]) + cl[..., None] * .95
        out = col * lit[..., None]
        if k == "lava":
            out += np.clip(1 - vein * 7, 0, 1)[..., None] * np.array([1, .36, .06]) * .85
        at = np.array(atm) / 255
        rim = np.clip(rr, 0, 1) ** 5 * haze * np.clip(dif * 1.6 + .06, 0, 1)
        out = out * (1 - rim[..., None] * .6) + at * rim[..., None]
        inside = np.clip((1 - rr) * N * R * .5, 0, 1)
        halo = np.exp(-np.clip(rr - 1, 0, 9) * 17) * np.clip((px * L[0] + py * L[1]) * .75 + .38, 0, 1) * .55 * (rr >= .99)
        al = np.maximum(inside, halo)
        rgb = out * inside[..., None] + at * (1 - inside[..., None])
        if k == "gas":   # Ring, hinten vom Planeten verdeckt
            t = math.radians(-18); qx, qy = x * math.cos(t) - y * math.sin(t), (x * math.sin(t) + y * math.cos(t)) / .24
            q = np.hypot(qx, qy); line = noise(1024, 6, 9, 14)[500]
            ring = ((q > .80) & (q < .985)) * (.25 + .75 * line[(q * 1023).clip(0, 1023).astype(int)]) * np.clip((q - .80) * 30, 0, 1) * np.clip((.985 - q) * 40, 0, 1)
            ring *= np.where((qy < 0) & (rr < 1), 0, 1) * .85
            shadow = np.where((qx > .1) & (qy < 0), .5, 1.0)
            rc = np.array([.86, .74, .6]) * shadow[..., None]
            rgb = rgb * (1 - ring[..., None]) + rc * ring[..., None]; al = np.maximum(al, ring)
        Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255).astype(np.uint8)).save(OUT / f"planet_{k}.webp", quality=88, alpha_quality=90)


def app_icon():
    neb = Image.open(OUT / "nebula.webp").convert("RGBA").crop((300, 200, 812, 712)).resize((432, 432), Image.LANCZOS)
    st = Image.open(OUT / "stars_1.png").crop((0, 0, 432, 432)); neb.alpha_composite(st)
    fg = Image.new("RGBA", (432, 432))
    x, y = grid(432)
    g = white(np.clip(1 - np.hypot(x, y) * 1.3, 0, 1) ** 1.6 * .55); g = Image.composite(Image.new("RGBA", g.size, (60, 190, 255, 255)), Image.new("RGBA", g.size), g.getchannel("A"))
    fg.alpha_composite(g)
    st = shade(S["u_station"].img()).resize((210, 240), Image.LANCZOS); fg.alpha_composite(st, (84, 96))
    sh = shade(S["u_battleship"].img()).resize((190, 86), Image.LANCZOS).rotate(24, expand=True, resample=Image.BICUBIC); fg.alpha_composite(sh, (170, 150))
    neb.convert("RGB").save(OUT / "icon_bg.png"); fg.save(OUT / "icon_fg.png")
    full = neb.copy(); full.alpha_composite(fg); full.crop((60, 60, 372, 372)).resize((192, 192), Image.LANCZOS).save(OUT / "icon.png")


if __name__ == "__main__":
    union(); dominat(); vael(); towers()
    imgs = {k: shade(s.img(), seed=i) for i, (k, s) in enumerate(S.items())}
    imgs.update(effects())
    pack(imgs)
    background()
    planets()
    app_icon()
