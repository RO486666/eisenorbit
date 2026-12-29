#!/usr/bin/env python3
"""Malt die Oberflächen der Planeten als abgewickelte Weltkarten (2:1) und das Rauschbild
für Sonnen, Wolken und schwarze Löcher. Die Kugelform, Drehung und Beleuchtung macht der
Shader scripts/view/planet.gdshader.

Aufruf: python3 tools/build_worlds.py [Name ...]    (läuft auch am Ende von build_art.py)
Ergebnis: assets/world_<name>.webp und assets/noise.png
"""
import pathlib, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets"
W, H = 1024, 512
lon = (np.arange(W) + .5) / W * 2 * np.pi
lat = ((np.arange(H) + .5) / H - .5) * np.pi
LON, LAT = np.meshgrid(lon, lat)
XYZ = np.stack([np.cos(LAT) * np.cos(LON), np.sin(LAT), np.cos(LAT) * np.sin(LON)])


def fbm(seed, freq=2.0, octaves=7, gain=.52, ridge=False, warp=None, squash=1.0):
    """Rauschen auf der Kugel, dadurch ohne Naht und ohne verzerrte Pole."""
    rng = np.random.default_rng(seed); out = 0; amp = 1; total = 0
    p = XYZ * np.array([1, squash, 1])[:, None, None]
    if warp is not None:
        p = p + warp
    for o in range(octaves):
        g = rng.random((32, 32, 32)); f = freq * 2 ** o
        q = map_coordinates(g, (p * f + 7.3 + o * 3.1) % 32, order=1 if o > 3 else 3, mode="grid-wrap")
        if ridge:
            q = 1 - np.abs(q * 2 - 1)
        out = out + q * amp; total += amp; amp *= gain
    out = out / total; lo, hi = np.percentile(out, (.5, 99.5))
    return np.clip((out - lo) / (hi - lo), 0, 1)


def ramp(v, stops):
    k = [s[0] for s in stops]
    return np.stack([np.interp(v, k, [s[1][i] for s in stops]) for i in range(3)], 2)


def craters(seed, n, rmin, rmax):
    """Höhenbild mit Einschlagkratern."""
    rng = np.random.default_rng(seed); h = np.zeros((H, W))
    for _ in range(n):
        v = rng.standard_normal(3); v /= np.linalg.norm(v); r = rmin * (rmax / rmin) ** (rng.random() ** 2.2)
        d = np.arccos(np.clip((XYZ * v[:, None, None]).sum(0), -1, 1)) / r
        h += np.where(d < 1, (d ** 2 - .75) * .8, np.where(d < 1.6, np.exp(-(d - 1) * 5) * .25, 0)) * min(1, r * 9)
    return h


def relief(col, h, k=5.0):
    """Leichte Schattierung, damit Gebirge auch in flachem Licht Form haben."""
    gy, gx = np.gradient(gaussian_filter(h, .8, mode="wrap")); s = np.clip(1 + (gx * .6 + gy) * k, .55, 1.5)
    return col * s[..., None]


def cities(land, seed, density=.5):
    """Lichter: helle Knoten mit einem Straßennetz dazwischen."""
    a = fbm(seed, 5, 4); b = fbm(seed + 1, 9, 4, ridge=True); g = np.random.default_rng(seed).random((H, W))
    base = np.clip((a - (1 - density)) * 4, 0, 1) * land
    net = np.clip((b - .80) * 6, 0, 1) * base
    dots = (g > .90) * base * g
    e = gaussian_filter(dots, .7, mode="wrap") * 2.4 + net * .55
    return np.clip(e, 0, 1.3)


def world(name):
    a, b, c = fbm(hash_(name), 1.7, 8), fbm(hash_(name) + 1, 3.2, 7), fbm(hash_(name) + 2, 7, 6)
    pole = np.abs(LAT) / (np.pi / 2); light = np.zeros((H, W, 3))
    if name in ("terra", "ocean", "jungle"):
        sea = {"terra": .50, "ocean": .70, "jungle": .36}[name]
        h = a * .75 + b * .25
        low, mid, high = {"terra": ((70, 98, 48), (120, 112, 70), (110, 92, 74)), "ocean": ((54, 112, 66), (130, 140, 84), (150, 140, 110)),
                          "jungle": ((30, 92, 74), (64, 60, 120), (150, 96, 170))}[name]
        deep = {"terra": (8, 30, 74), "ocean": (4, 58, 98), "jungle": (18, 26, 74)}[name]
        shore = {"terra": (34, 104, 138), "ocean": (30, 150, 170), "jungle": (60, 130, 170)}[name]
        col = ramp(h, [(0, deep), (sea - .12, tuple(int(x * 1.3) for x in deep)), (sea - .015, shore), (sea, (182, 168, 122) if name != "jungle" else (120, 180, 150)),
                       (sea + .03, low), (sea + .16, mid), (sea + .30, high), (1, (225, 228, 232))])
        land = np.clip((h - sea) * 60, 0, 1)
        dry = np.clip((c - .5) * 2, 0, 1) * land * .55 * (name == "terra")
        col = col * (1 - dry[..., None]) + np.array([176, 140, 88]) * dry[..., None]
        col = relief(col, h * land, 9)
        ice = np.clip((pole + b * .16 - .86) * 9, 0, 1) * (name != "jungle"); col = col * (1 - ice[..., None]) + np.array([232, 240, 246]) * ice[..., None]
        if name == "terra":
            light += cities(land, 40, .42)[..., None] * np.array([255, 196, 110])
        if name == "jungle":
            v = np.clip(1 - np.abs(b - .5) * 26, 0, 1) * land * (c > .35); light += v[..., None] * np.array([90, 240, 220]) * .8
    elif name in ("lava", "ash"):
        v = np.abs(a - .5) * 1.5 + np.abs(b - .5) * .8 + np.clip(.45 - c, 0, 1) * .4
        col = ramp(v, [(0, (120, 40, 14)), (.10, (74, 30, 22)), (.24, (46, 38, 40)), (.5, (70, 62, 62)), (1, (112, 100, 96))])
        if name == "ash":
            col = ramp(a * .6 + b * .4, [(0, (30, 26, 30)), (.4, (58, 48, 48)), (.6, (92, 70, 60)), (.8, (74, 66, 70)), (1, (140, 126, 120))])
        col = relief(col, a * .6 + b * .4, 12)
        k = np.clip(1 - v * (6.5 if name == "lava" else 11), 0, 1)
        light += ramp(k, [(0, (0, 0, 0)), (.25, (120, 20, 2)), (.6, (255, 96, 14)), (1, (255, 214, 110))])
        if name == "ash":
            light += cities(np.ones((H, W)), 60, .50)[..., None] * np.array([255, 120, 60])
    elif name in ("gas", "storm"):
        w = np.stack([fbm(80 + i, 2.2, 5, squash=2.2) - .5 for i in range(3)])
        t = LAT * 1.0 + w[0] * .22 + w[1] * .10; r = np.random.default_rng(5 if name == "gas" else 9)
        band = np.interp(t, np.linspace(-2, 2, 44), gaussian_filter(r.random(44), .55))
        band = (band - band.min()) / np.ptp(band)
        fine = fbm(90, 3, 7, squash=9, warp=w * .5)
        m = np.clip(band * .72 + fine * .34, 0, 1)
        col = ramp(m, [(0, (104, 58, 38)), (.28, (176, 112, 70)), (.5, (222, 178, 126)), (.7, (158, 98, 70)), (1, (240, 218, 182))] if name == "gas" else
                   [(0, (16, 34, 86)), (.3, (32, 82, 150)), (.55, (92, 168, 208)), (.75, (44, 98, 168)), (1, (206, 236, 246))])
        ex, ey = np.angle(np.exp(1j * (LON - 2.2))) / .42, (LAT - .36) / .17     # großer Wirbel
        d = np.hypot(ex, ey); sw = np.clip(1.15 - d, 0, 1)
        sp = np.sin(np.arctan2(ey, ex) * 2 + d * 11 + fine * 2) * .5 + .5
        spot = np.array([196, 84, 54] if name == "gas" else [225, 245, 252]) * (.65 + .45 * sp[..., None])
        sw = np.clip(sw * 3, 0, 1)[..., None]; col = col * (1 - sw) + spot * sw
        if name == "storm":
            bolt = np.clip((fbm(95, 6, 5, ridge=True) - .86) * 9, 0, 1) * np.clip((b - .55) * 5, 0, 1); light += bolt[..., None] * np.array([190, 225, 255])
    elif name == "rust":
        h = a * .6 + b * .3 + c * .1 + craters(31, 60, .03, .22) * .22
        col = ramp(h, [(0, (74, 30, 20)), (.3, (138, 62, 34)), (.5, (182, 96, 52)), (.7, (206, 134, 80)), (1, (236, 192, 142))])
        ore = np.clip((fbm(33, 8, 5, ridge=True) - .84) * 8, 0, 1); col = relief(col, h, 13); col += ore[..., None] * np.array([70, 60, 30]); light += ore[..., None] * np.array([110, 44, 8])
    elif name == "moon":
        h = a * .35 + b * .2 + craters(41, 260, .02, .34) * .75
        col = ramp(h, [(-.6, (44, 46, 52)), (0, (84, 86, 92)), (.3, (128, 128, 130)), (.6, (164, 162, 160)), (1.2, (214, 212, 208))]); col = relief(col, h, 16)
        light += cities((c > .6) * 1.0, 71, .3)[..., None] * np.array([255, 190, 120])
    elif name == "ice":
        crack = np.clip(1 - np.abs(b - .5) * 22, 0, 1) + np.clip(1 - np.abs(a - .5) * 30, 0, 1)
        col = ramp(a * .55 + c * .45, [(0, (110, 158, 190)), (.35, (170, 206, 224)), (.6, (214, 232, 240)), (1, (250, 252, 254))])
        col = col * (1 - np.clip(crack, 0, 1)[..., None] * .62) + np.array([30, 96, 140]) * np.clip(crack, 0, 1)[..., None] * .5
        col = relief(col, a * .5 + b * .3 + craters(51, 40, .03, .15) * .3, 9)
    elif name == "city":
        h = a * .6 + b * .4; plates = np.random.default_rng(3).random((64, 128)).repeat(8, 0).repeat(8, 1) * .5 + np.random.default_rng(4).random((128, 256)).repeat(4, 0).repeat(4, 1) * .5
        col = ramp(plates * .6 + h * .4, [(0, (52, 58, 70)), (.5, (92, 98, 110)), (1, (150, 152, 158))]); col = relief(col, h, 5)
        gx = (np.arange(W) % 32 < 1) | (np.arange(W) % 128 < 2); gy = (np.arange(H) % 32 < 1) | (np.arange(H) % 128 < 2)
        lines = (gx[None, :] | gy[:, None]) * np.clip((c - .35) * 3, 0, 1)
        light += (cities(np.ones((H, W)), 81, .72) + gaussian_filter(lines * .8, .6, mode="wrap"))[..., None] * np.array([255, 214, 150])
    out = np.vstack([col, light])
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(OUT / f"world_{name}.webp", quality=92, method=6)


def hash_(name):
    return sum((i + 3) * ord(ch) for i, ch in enumerate(name)) % 997


NAMES = ["terra", "ocean", "jungle", "lava", "ash", "gas", "storm", "rust", "moon", "ice", "city"]


def main(names=None):
    for n in names or NAMES:
        world(n)
    if names:
        return
    sys.path.insert(0, str(pathlib.Path(__file__).parent))
    from build_art import noise
    n = 512
    r = noise(n, 7, 301, 4); g = 1 - np.abs(noise(n, 6, 302, 4) - .5) * 2; b = noise(n, 6, 303, 10)
    lo, hi = np.percentile(g, (2, 99.8)); g = np.clip((g - lo) / (hi - lo), 0, 1)
    Image.fromarray((np.dstack([r, g, b]) * 255).astype(np.uint8)).save(OUT / "noise.png")


if __name__ == "__main__":
    main(sys.argv[1:] or None)
