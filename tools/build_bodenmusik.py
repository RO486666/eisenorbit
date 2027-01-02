"""Erzeugt die Musik des Bodenkampfs: drei Spuren im selben Takt, die das Spiel je nach Gefecht übereinanderlegt.
Braucht nur Blender, das bringt numpy und den Ogg-Schreiber mit:
  blender -b --factory-startup --python tools/build_bodenmusik.py   ->  assets/audio/boden_*.ogg
Alles wird im Kreis gerechnet: Was am Ende ausklingt, klingt am Anfang weiter, darum hört man keine Naht."""
import pathlib
import aud
import numpy as np

SR = 44100
BEAT = 60 / 100
BARS = 24
N = int(round(SR * BEAT * 4 * BARS))
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/audio"
rng = np.random.default_rng(486)
# Zwei Takte je Akkord, d-Moll. Zahlen sind Halbtöne über dem tiefen D.
CHORDS = [(0, 3, 7), (-4, 0, 3), (3, 7, 10), (-2, 2, 5), (0, 3, 7), (5, 8, 12), (-4, 0, 3), (-5, -1, 2),
          (0, 3, 7), (-4, 0, 3), (5, 8, 12), (-5, -1, 2)]
hz = lambda n, octave=0: 36.708 * 2 * 2 ** (n / 12 + octave)
secs = lambda d: np.arange(int(SR * d)) / SR


def put(track, sound, beat, vol=1.0, pan=0.0):
    """Setzt einen Klang auf einen Schlag, über das Ende hinaus geht es vorn weiter."""
    at = (int(round(beat * BEAT * SR)) + np.arange(len(sound))) % N
    for side, gain in ((0, np.cos((pan + 1) * np.pi / 4)), (1, np.sin((pan + 1) * np.pi / 4))):
        np.add.at(track[side], at, sound * vol * gain)


def tone(f, d, bright, attack, release, wobble=0.0):
    """Sägezahn aus Obertönen, oben weich abgeschnitten."""
    x = secs(d)
    out = np.zeros_like(x)
    bend = wobble * np.sin(2 * np.pi * 5.2 * x + rng.uniform(0, 6)) / 5.2
    for k in range(1, max(2, int(min(7000, bright * 5) / f))):
        out += np.sin(2 * np.pi * f * k * x + k * f * bend + rng.uniform(0, 6)) / k / (1 + (f * k / bright) ** 2)
    return out * np.minimum(x / attack, 1) * np.clip((d - x) / release, 0, 1)


def band(x, low, high):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(s / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4), len(x))


def drum(f, d, punch=1.0):
    x = secs(d)
    body = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.6 * np.exp(-x * 34))) / SR) * np.exp(-x * 4.2 / d)
    skin = band(rng.uniform(-1, 1, len(x)), 120, 1500) * np.exp(-x * 26) * punch
    return (body + skin) * np.minimum(x / .002, 1)


def snap(d=.2, low=900, high=6000, k=22):
    x = secs(d)
    return band(rng.uniform(-1, 1, len(x)), low, high) * np.exp(-x * k) * np.minimum(x / .002, 1)


def hall(track, wet, long=2.2):
    """Großer Raum: Faltung im Kreis, links und rechts verschieden."""
    x = np.arange(N) / SR
    out = []
    for side in track:
        room = band(rng.normal(0, 1, N) * np.exp(-x * 6.9 / long) * (x > .018), 180, 4200)
        room /= np.sqrt((room ** 2).sum())
        out.append(side + wet * np.fft.irfft(np.fft.rfft(side) * np.fft.rfft(room), N))
    return np.array(out)


def chord(bar):
    return CHORDS[(bar // 2) % len(CHORDS)]


def calm():
    t = np.zeros((2, N))
    for i, notes in enumerate(CHORDS):
        for j, n in enumerate(notes):
            for detune, pan in ((-.06, -.7), (.05, .7), (0, 0)):
                put(t, tone(hz(n + detune, 1), BEAT * 9.5, 620, 1.9, 2.2, .003), i * 8, .15, pan * (.5 + j * .2))
        put(t, tone(hz(notes[0] if notes[0] > -3 else notes[0] + 12, 0), BEAT * 8.4, 170, .5, .9), i * 8, .42)
    # Einsame Glocke weit weg, mit Echo.
    for beat, n in ((2, 7), (5, 3), (6.5, 5), (18, 10), (21, 7), (34, 12), (37, 10), (38.5, 7), (50, 2), (53, 5), (66, 7), (69, 3), (70.5, 2), (82, 8), (85, 5)):
        x = secs(2.8)
        f = hz(n, 2)
        bell = (np.sin(2 * np.pi * f * x) + .35 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x * 3)) * np.exp(-x * 2.1) * np.minimum(x / .004, 1)
        for e in range(4):
            put(t, bell, beat + e * .75, .15 * .5 ** e, (-.5, .5, -.3, .3)[e])
    return hall(t, .8, 3.4)


def fight():
    t = np.zeros((2, N))
    big, low, mid = drum(52, .9), drum(68, .6), drum(98, .38, 1.3)
    for bar in range(BARS):
        b = bar * 4
        for at, v in ((0, 1), (1.5, .6), (2.5, .8)) if bar % 2 == 0 else ((0, 1), (1, .5), (2.5, .8), (3.25, .6)):
            put(t, big, b + at, .85 * v)
        for at in (.75, 1, 2, 3, 3.5):
            put(t, low, b + at, .32 * rng.uniform(.7, 1), -.35)
        for at in (1.25, 1.75, 2.75, 3.75):
            put(t, mid, b + at, .2 * rng.uniform(.7, 1.1), .4)
        put(t, snap(), b + 1, .34, .1)
        put(t, snap(), b + 3, .38, -.1)
        if bar % 4 == 3:
            for k in range(8):
                put(t, mid, b + 3 + k / 8, .12 + k * .035, -.5 + k / 8)
        # Treibende tiefe Streicher in Achteln mit Betonung.
        notes = chord(bar)
        root = notes[0] if notes[0] > -3 else notes[0] + 12
        for k in range(16):
            if k % 8 in (3, 7) and bar % 4 != 3:
                continue
            n = root + (notes[2] - notes[0] if k in (6, 14) else 0)
            x = tone(hz(n, 0), .2, 900, .006, .1)
            put(t, x * np.exp(-secs(.2) * 9), b + k / 4, .38 if k % 4 == 0 else .24, -.25)
    return hall(t, .3, 1.5)


def peril():
    t = np.zeros((2, N))
    for i, notes in enumerate(CHORDS):
        # Blech: schwillt an und fällt auf den nächsten Akkord.
        for j, n in enumerate(notes):
            x = tone(hz(n, 1), BEAT * 7.6, 1500, .5, .5, .004)
            put(t, x * (.35 + .65 * np.linspace(0, 1, len(x)) ** 1.5), i * 8, .15, (j - 1) * .5)
        x = tone(hz(notes[0] if notes[0] > -3 else notes[0] + 12, 0), BEAT * 1.6, 800, .02, .5)
        put(t, x, i * 8, .4)
        put(t, x, i * 8 + 4, .3)
    # Das Thema in Hörnern.
    for beat, long, n in ((0, 3, 12), (3, 1, 10), (4, 4, 7), (8, 3, 8), (11, 1, 7), (12, 4, 3), (16, 3, 10), (19, 1, 12), (20, 4, 15), (24, 2, 14), (26, 2, 10), (28, 4, 9),
                          (32, 3, 12), (35, 1, 14), (36, 4, 15), (40, 3, 17), (43, 1, 15), (44, 4, 12), (48, 3, 15), (51, 1, 12), (52, 4, 8), (56, 4, 9), (60, 4, 13),
                          (64, 3, 12), (67, 1, 10), (68, 4, 7), (72, 3, 15), (75, 1, 12), (76, 4, 8), (80, 4, 12), (84, 4, 17), (88, 4, 13), (92, 4, 9)):
        for detune, pan in ((-.05, -.3), (.05, .3)):
            put(t, tone(hz(n + detune, 1), long * BEAT * 1.05, 1900, .05, .18, .005), beat, .16, pan)
    for k in range(BARS * 16):
        put(t, snap(.06, 5000, 12000, 70), k / 4, (.2 if k % 4 == 2 else .09) * rng.uniform(.8, 1), .3)
    return hall(t, .45, 2.0)


for name, track, loud in (("boden_ruhe", calm(), .10), ("boden_kampf", fight(), .13), ("boden_not", peril(), .11)):
    track = np.tanh(track * loud / np.sqrt((track ** 2).mean()) * 1.1) * .9
    print("SPUR", name, "Länge %.2f s" % (N / SR), "Spitze %.2f" % np.abs(track).max(), "Lautheit %.3f" % np.sqrt((track ** 2).mean()), "Naht %.4f" % np.abs(track[:, 0] - track[:, -1]).max())
    aud.Sound.buffer(track.T.astype(np.float32).copy(order="C"), SR).write(str(OUT / (name + ".ogg")), SR, aud.CHANNELS_STEREO, aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 96000)
