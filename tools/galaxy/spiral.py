"""Malt die Spirale hinter der Sternkarte: python3 tools/galaxy/spiral.py -> assets/galaxy.webp"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
W, H = 1536, 904
rng = np.random.default_rng(11)
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
u = (x / W * 2 - 1) * 1.0
v = (y / H * 2 - 1) * 1.0
r = np.hypot(u, v) + 1e-4
a = np.arctan2(v, u)

def fbm(base, seed, octs=6, gain=0.55):
    g = np.random.default_rng(seed)
    out = np.zeros((H, W), np.float32); amp = 1.0; tot = 0
    for o in range(octs):
        n = base * 2 ** o
        grid = g.random((int(n * H / W) + 4, n + 4)).astype(np.float32)
        z = zoom(grid, (H / (grid.shape[0] - 3), W / (grid.shape[1] - 3)), order=3)[:H, :W]
        out += amp * z; tot += amp; amp *= gain
    return out / tot

n1, n2, n3 = fbm(5, 1), fbm(9, 2), fbm(22, 3, 5, 0.6)
warp = (n1 - 0.5) * 1.5
twist = 3.1 * np.log(r / 0.13)
def arm(k, off, width, w=1.0):
    p = np.cos(k * (a - twist + warp * 0.5) + off)
    return np.exp((p - 1) / width) * w
arms = arm(2, 0.0, 0.30) + arm(2, 2.0, 0.16, 0.42) + arm(3, 0.8, 0.18, 0.22)
disc = np.exp(-((r / 0.62) ** 2.2)) 
fade = np.clip((1.04 - r) / 0.32, 0, 1) ** 1.5
cloud = np.clip((n2 * 0.6 + n3 * 0.4 - 0.33) * 2.6, 0, 1.6)
body = arms * cloud * fade * (0.35 + 0.65 * disc)
haze = np.exp(-r / 0.30) * 0.35 * (0.6 + 0.8 * n1) * fade
core = np.exp(-(r / 0.075) ** 1.15) * 1.7 + np.exp(-r / 0.13) * 0.55
# Staubbänder an der Innenkante der Arme
lane = np.exp((np.cos(2 * (a - twist + warp * 0.5) + 0.75) - 1) / 0.10) * np.clip(n3 * 2.4 - 0.7, 0, 1) * np.clip(r / 0.12 - 0.4, 0, 1) * fade
dust = np.exp(-lane * 2.0) * np.exp(-np.clip(n2 - 0.56, 0, 1) * 5.0 * np.clip(r * 5, 0, 1))
blue = np.array([0.20, 0.42, 0.85]); teal = np.array([0.22, 0.62, 0.80]); warm = np.array([1.0, 0.72, 0.42]); rose = np.array([1.0, 0.28, 0.42])
t = np.clip(r / 0.55, 0, 1)[..., None]
col = body[..., None] * ((1 - t) * (warm * 0.7 + blue * 0.3) + t * (blue * (1 - n1[..., None]) + teal * n1[..., None]))
col += haze[..., None] * (warm * 0.55 + blue * 0.45)
# leuchtende Sternentstehungsgebiete
knots = np.zeros((H, W), np.float32); pts = np.zeros((H, W, 3), np.float32)
p = body / body.max(); p2 = (p ** 1.5).ravel(); p2 /= p2.sum()
for i in rng.choice(W * H, 260, p=p2):
    knots[i // W, i % W] += rng.random() ** 2 * 260
col += gaussian_filter(knots, 6.5)[..., None] * rose * 1.0 + gaussian_filter(knots, 2.4)[..., None] * np.array([1, .6, .7]) * 0.10
# Sterne folgen der Helligkeit
q = (body + haze * 0.8 + core * 0.25 + 0.015 * fade); q = q.ravel() / q.sum()
for i in rng.choice(W * H, 26000, p=q):
    c = 0.10 + rng.random() ** 7 * 1.3
    pts[i // W, i % W] += c * (np.array([0.75, 0.88, 1.0]) if rng.random() < 0.7 else np.array([1.0, 0.82, 0.62]))
col = col * dust[..., None] + core[..., None] * np.array([1.0, 0.82, 0.60]) * (0.35 + 0.65 * dust[..., None])
col += pts * 0.75 + gaussian_filter(pts, (1.1, 1.1, 0)) * 0.9
col = 1 - np.exp(-col * 1.25)
edge = np.clip((1.0 - np.maximum(abs(u), abs(v))) / 0.08, 0, 1)[..., None]
img = np.clip(col * edge, 0, 1) ** (1 / 1.55)
img[img < 0.012] = 0
Image.fromarray((img * 255).astype(np.uint8)).save('assets/galaxy.webp', quality=82, method=6)
