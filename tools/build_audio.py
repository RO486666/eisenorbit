#!/usr/bin/env python3
"""Erzeugt die Musik und alle Töne außer den Waffen rechnerisch (Waffen: danach build_sounds.py). Braucht numpy, scipy und ffmpeg.
Aufruf: python3 tools/build_audio.py  ->  assets/audio/*.ogg"""
import pathlib, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/audio"
SOUNDS = pathlib.Path(__file__).resolve().parent / "sounds"
RECORDED = ("laser", "plasma", "flak", "rocket", "beam", "music")   # kommen aus Aufnahmen, siehe build_sounds.py und QUELLEN.txt
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)

t = lambda d: np.arange(int(SR * d)) / SR
env = lambda x, a, k: np.minimum(x / a, 1) * np.exp(-x * k)
noise = lambda x: rng.uniform(-1, 1, len(x))
sweep = lambda x, f0, f1, k: np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-x * k)) / SR)

def filt(x, f, kind="low"):
    return sosfilt(butter(2, f, kind, fs=SR, output="sos"), x)

def save(name, x, vol=.8, q=4):
    if name in RECORDED:
        return
    x = np.asarray(x, float)
    fade = min(400, x.shape[0] // 4)
    if name != "music":
        x[-fade:] *= np.linspace(1, 0, fade).reshape((-1,) + (1,) * (x.ndim - 1))
    x = x / np.abs(x).max() * vol
    ch = 1 if x.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(ch), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(q), str((SOUNDS if name == "charge" else OUT) / f"{name}.ogg")], input=(x * 32767).astype("<i2").tobytes(), check=True)

def boom(d, low, k):
    x = t(d)
    return filt(noise(x), low * 9) * env(x, .004, k) + 1.2 * sweep(x, low * 2.4, low * .5, 7) * env(x, .004, k * .8) + .3 * filt(noise(x), [900, 4000], "band") * env(x, .002, k * 4)

x = t(.16); save("laser", sweep(x, 2100, 420, 26) * env(x, .002, 24) + .3 * sweep(x, 4200, 800, 26) * env(x, .002, 34))
x = t(.3); save("plasma", np.tanh(2.2 * sweep(x, 620, 110, 15)) * env(x, .003, 13) + .25 * filt(noise(x), 1800) * env(x, .002, 26))
x = t(.09); save("flak", filt(noise(x), [500, 3200], "band") * env(x, .001, 48) + .5 * sweep(x, 700, 180, 50) * env(x, .001, 45))
x = t(.6); save("rocket", filt(noise(x), [300, 2400], "band") * np.minimum(x / .05, 1) * np.exp(-x * 5) + .25 * sweep(x, 220, 90, 5) * env(x, .02, 6))
x = t(1.3); save("beam", (np.tanh(3 * np.sin(2 * np.pi * 92 * x + 2.5 * np.sin(2 * np.pi * 31 * x))) * .7 + sweep(x, 2600, 300, 3) * .35 + filt(noise(x), 900) * .6) * np.minimum(x / .02, 1) * np.exp(-x * 2.6))
save("boom_s", boom(.45, 90, 10)); save("boom_m", boom(1.0, 62, 5)); save("boom_l", boom(2.4, 42, 2.1), .95)
x = t(.05); save("click", np.sin(2 * np.pi * 1250 * x) * env(x, .001, 80))
x = t(.14); save("deny", np.tanh(2 * np.sin(2 * np.pi * 170 * x)) * env(x, .003, 20))
def chord(notes, gap, d, k):
    x = t(d + gap * len(notes)); o = np.zeros_like(x)
    for i, f in enumerate(notes):
        y = np.clip(x - i * gap, 0, None); o += (np.sin(2 * np.pi * f * y) + .3 * np.sin(4 * np.pi * f * y)) * np.minimum(y / .006, 1) * np.exp(-y * k)
    return o
save("built", chord([660, 880], .07, .28, 11), .5); save("upgrade", chord([523, 659, 784, 1047], .08, .5, 6), .6)
save("point", chord([440, 660], .12, .5, 6), .6); save("ability", chord([330, 495, 742], .05, .6, 5), .7)
save("win", chord([392, 494, 587, 784, 988], .16, 1.6, 2.2)); save("lose", chord([392, 330, 262, 196], .24, 1.6, 2.2))
x = t(.7); save("alarm", np.tanh(2 * np.sin(2 * np.pi * np.where((x % .24) < .12, 740, 555) * x)) * env(x, .005, 3), .6)
# Hyperraum: Ankunft fällt wie ein Peitschenknall in tiefes Grollen, Abflug zieht hoch und reißt ab.
x = t(1.5); save("jump", sweep(x, 1500, 48, 9) * np.exp(-x * 5) * .55 + np.sin(2 * np.pi * (46 * x + 5 * (1 - np.exp(-x * 14)))) * env(x, .004, 3.4) * .9 + filt(noise(x), [160, 2600], "band") * np.exp(-x * 9) * .7 + filt(noise(x), 240, "low") * env(x, .02, 3) * .8, .95)
x = t(.45); save("jump_s", sweep(x, 2400, 240, 12) * np.exp(-x * 11) * .6 + filt(noise(x), [700, 5000], "band") * np.exp(-x * 14) * .5, .6)
x = t(.9); save("warp_out", (sweep(x[::-1], 120, 2600, 4)[::-1] * .45 + filt(noise(x), [300, 4200], "band") * .6) * np.minimum(x / .5, 1) ** 2 * np.exp(-np.clip(x - .52, 0, None) * 13), .8)

# Der Schwarm brüllt: tiefe, rau schwingende Kehle mit zwei wandernden Resonanzen, darunter ein Klicken wie von Kiefern.
x = t(2.3); f = 62 + 34 * np.exp(-((x - .55) / .42) ** 2) - 14 * x / 2.3 + 5 * np.sin(2 * np.pi * 7.3 * x); ph = 2 * np.pi * np.cumsum(f) / SR
throat = np.tanh(4 * np.sin(ph + 1.7 * np.sin(ph * .5)) * (1 + .6 * np.sin(2 * np.pi * 27 * x))) + .55 * filt(noise(x), 2200) * (1 + np.sin(2 * np.pi * 27 * x))
clicks = filt(noise(x), [1400, 5200], "band") * np.exp(-((x * 17) % 1) * 9) * env(np.clip(x - 1.0, 0, None), .05, 2.2) * (x > 1.0)
save("roar", (filt(throat, [170, 620], "band") * 1.2 + filt(throat, [900, 1700], "band") * .5 * np.exp(-((x - .6) / .5) ** 2) + filt(throat, 150) * .7) * np.minimum(x / .12, 1) * np.exp(-np.clip(x - .9, 0, None) * 2.4) + .35 * clicks, .9)

# Lanze: ein Singen, das immer höher wird, dann reißt der Strahl los und brüllt. Ionenstoß: Knistern nach einem Schlag. Megaschiff: Horn aus der Tiefe.
x = t(5.4); up = np.clip(x / 1.6, 0, 1); go = x > 1.6; y = np.clip(x - 1.6, 0, None); ph = 2 * np.pi * np.cumsum(90 + 520 * up ** 3) / SR
hum = (np.sin(ph) + .5 * np.sin(2.01 * ph) + .3 * np.sin(3.02 * ph)) * up ** 2 * ~go
burn = np.tanh(3 * (np.sin(2 * np.pi * 54 * x) + .7 * np.sin(2 * np.pi * 81.5 * x) + .5 * np.sin(2 * np.pi * 163 * x + 3 * np.sin(2 * np.pi * 11 * x)))) * .7 + filt(noise(x), [300, 3200], "band") * .8 + filt(noise(x), 160, "low") * 1.4
save("charge", hum * .45 + burn * go * np.minimum(y / .03, 1) * np.exp(-np.clip(y - 2.6, 0, None) * 2.6) * (1 + .8 * np.exp(-y * 7)), .95)
x = t(1.5); gate = (np.repeat(np.random.default_rng(5).random(len(x) // 420 + 1), 420)[:len(x)] > .55)
save("emp", np.sin(2 * np.pi * (58 * x + 9 * (1 - np.exp(-x * 12)))) * env(x, .004, 4) + sweep(x, 3200, 180, 7) * np.exp(-x * 6) * .4 + filt(noise(x), [1800, 7000], "band") * gate * np.exp(-x * 2.6) * .8, .9)
x = t(4.2); horn = sum(np.sin(2 * np.pi * f * x + .8 * np.sin(2 * np.pi * f * .5 * x)) / (i + 1) for i, f in enumerate((49, 73.5, 98, 147, 196)))
save("titan", np.tanh(1.6 * horn) * np.minimum(x / .22, 1) * np.exp(-np.clip(x - 1.9, 0, None) * 1.7) * .8 + filt(noise(x), 130, "low") * np.exp(-x * 1.1) * 1.6 + sweep(x, 1500, 40, 6) * np.exp(-x * 4) * .5, .95)

# Musik: ruhige Klangfläche, 64 s, nahtlos (alles läuft im Kreis)
D = 64; N = SR * D; x = np.arange(N) / SR; L = np.zeros(N); R = np.zeros(N)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
chords = [(38, 53, 57, 60, 64), (34, 53, 58, 62, 65), (41, 53, 57, 60, 67), (36, 52, 55, 60, 62)] * 2
seg = N // len(chords)
win = np.sin(np.linspace(0, np.pi, seg * 2)) ** 1.3
for c, notes in enumerate(chords):
    idx = (np.arange(seg * 2) + c * seg - seg // 2) % N; y = np.arange(seg * 2) / SR
    for j, m in enumerate(notes):
        for det in (-.12, .13):
            f = hz(m) * 2 ** (det / 12); ph = rng.uniform(0, 6)
            saw = sum(np.sin(2 * np.pi * f * h * y + ph * h) / h ** 1.7 for h in range(1, 6)) * (.34 if j else .8)
            pan = .5 + .35 * np.sin(j * 2 + det * 9)
            np.add.at(L, idx, saw * win * pan); np.add.at(R, idx, saw * win * (1 - pan))
for k in range(int(D / .5)):  # leise Glockenpunkte
    if rng.random() < .3:
        c = chords[int(k * .5 / (D / len(chords))) % len(chords)]; f = hz(c[rng.integers(1, 5)] + 24); n = int(SR * 2.4); y = np.arange(n) / SR
        g = np.sin(2 * np.pi * f * y) * np.exp(-y * 2.2) * np.minimum(y / .01, 1) * .16; i0 = (int(k * .5 * SR) + np.arange(n)) % N; p = rng.uniform(.2, .8)
        np.add.at(L, i0, g * p); np.add.at(R, i0, g * (1 - p))
for k in range(int(D / 2)):  # tiefer Puls
    n = int(SR * .9); y = np.arange(n) / SR; g = np.sin(2 * np.pi * 46 * y) * np.exp(-y * 5) * np.minimum(y / .01, 1) * .7; i0 = (int(k * 2 * SR) + np.arange(n)) % N
    np.add.at(L, i0, g); np.add.at(R, i0, g)
save("music", np.stack([L, R], 1), .6, 3)
