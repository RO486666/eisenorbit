#!/usr/bin/env python3
"""Macht aus den Aufnahmen in tools/sounds/ die Waffentöne des Spiels. Braucht numpy, scipy und ffmpeg.
Aufruf: python3 tools/build_sounds.py  ->  assets/audio/{laser,plasma,flak,rocket,beam,charge}.ogg
Erst build_audio.py laufen lassen: Das Aufladen und das Brennen der Lanze kommen von dort.
Neue Aufnahme: Datei nach tools/sounds/<Urheber>/ legen, unten eintragen, Urheber in assets/audio/QUELLEN.txt und menu.gd nennen."""
import pathlib, subprocess
import numpy as np
from scipy.signal import butter, resample_poly, sosfilt

SR = 44100
HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent / "assets/audio"
WAV = HERE / "sounds/baradari"


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def loud(x, w=.12):
    """Lautester Augenblick, so bewertet wie das Ohr hört (A-Kurve), in dB."""
    n = int(SR * w)
    x = np.concatenate([x, np.zeros(n)])
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1)
    a = 1.2589 * 12194**2 * f**4 / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2))
    c = np.cumsum(np.fft.irfft(np.fft.rfft(x) * a, len(x)) ** 2)
    return 10 * np.log10(((c[n:] - c[:-n]) / n).max() + 1e-12)


def cut(x, length, fade):
    """Stille am Anfang weg, kürzen und weich ausblenden: Im Gefecht feuern viele zugleich."""
    x = x[max(0, int(np.argmax(np.abs(x) > .02)) - 40):][:int(SR * length)].copy()
    n = min(int(SR * fade), len(x))
    x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return x


def pitch(x, up):
    """Höher und kürzer (über 1) oder tiefer und länger (unter 1)."""
    return resample_poly(x, 100, int(round(100 * up)))


def save(name, x, level):
    x = sosfilt(butter(2, 40, "high", fs=SR, output="sos"), x)
    x = x * 10 ** ((level - loud(x)) / 20)
    peak = np.abs(x).max()
    if peak > .9:   # Spitzen rund statt abgeschnitten
        x = np.where(np.abs(x) < .6, x, np.sign(x) * (.6 + .32 * np.tanh((np.abs(x) - .6) / .32)))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")], input=(x * 32767).astype("<i2").tobytes(), check=True)
    print("%-7s %.2f s  %.1f dB  Spitze %.2f" % (name, len(x) / SR, loud(x), np.abs(x).max()))


slime, ice, fire, rocket = (read(WAV / f"{n}.wav") for n in ("slimeball", "iceball", "flaunch", "rlaunch"))
save("laser", cut(pitch(slime, 1.25), .32, .2), -13.0)
save("plasma", cut(fire, .5, .2), -13.0)
save("flak", cut(pitch(fire, 1.6), .16, .08), -18.5)
save("rocket", cut(rocket, 1.15, .6), -14.0)
save("beam", cut(ice, 1.4, .5), -12.5)

# Die Lanze lädt singend auf, dann schlägt der Superlaser ein: dieselbe Aufnahme viel tiefer, darunter brennt der Strahl.
AT = int(SR * 1.6)
x = read(HERE / "sounds/charge.ogg")
low = cut(pitch(ice, .62), 2.4, 1.0)
x[:AT] *= .8
x[AT:] *= .5
hit = 1.15 * low / np.abs(low).max()
x[AT:AT + len(hit)] += hit
save("charge", x, -12.5)
