"""Baut die stufenlose Duckhaltung "hocke" aus der Zielhaltung: t=0 ganz tief, t=1 aufrecht.
Becken senken, Beine mit zwei Gelenken nachführen, Oberkörper vorbeugen, Waffe waagerecht lassen.
Richtet außerdem im Knien und Schleichen den Kopf auf (nur einmal auf frische Daten anwenden, Merker "kopf").
Aufruf im Ordner tools/boden: python haltung_ducken.py (ersetzt eine vorhandene Folge "hocke")."""
import json, math
from array import array

info = json.load(open('soldat_haltung.json', encoding='utf-8'))
data = array('f'); data.frombytes(open('soldat_haltung.bin', 'rb').read())
W = info['knochen'] * 12
if 'hocke' in info['folgen']:
    cut = info['folgen'].pop('hocke')[0]
    data = data[:cut * W]; info['zeilen'] = cut
joint = info['gelenke']
HIP, BELLY, CHEST, HEAD, AL, AR, FL, FR, TL, TR, SL, SR, OL, OR, GUN = range(15)
STEPS = 32

def get(row, b):
    o = row * W + b * 12
    return [list(data[o + k * 4:o + k * 4 + 4]) for k in range(3)]
def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) + (a[i][3] if j == 3 else 0) for j in range(4)] for i in range(3)]
def at(m, p): return [sum(m[i][k] * p[k] for k in range(3)) + m[i][3] for i in range(3)]
def sub(a, b): return [x - y for x, y in zip(a, b)]
def add(a, b): return [x + y for x, y in zip(a, b)]
def scl(a, s): return [x * s for x in a]
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def cross(a, b): return [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]
def norm(a):
    l = math.sqrt(dot(a, a)) or 1; return scl(a, 1 / l)
def frame(y, z):
    """Achsen mit y entlang des Knochens, z möglichst nach hinten."""
    y = norm(y); x = norm(cross(y, z)); z = cross(x, y)
    return [[x[i], y[i], z[i]] for i in range(3)]
def bone(bind_a, bind_b, a, b, back):
    """Matrix, die den Knochen bind_a-bind_b nach a-b bringt."""
    B = frame(sub(bind_a, bind_b), [0, 0, 1]); P = frame(sub(a, b), back)
    R = [[sum(P[i][k] * B[j][k] for k in range(3)) for j in range(3)] for i in range(3)]
    t = sub(a, [sum(R[i][k] * bind_a[k] for k in range(3)) for i in range(3)])
    return [R[i] + [t[i]] for i in range(3)]
def turn(pivot, angle):
    c, s = math.cos(angle), math.sin(angle)
    R = [[1, 0, 0], [0, c, -s], [0, s, c]]
    t = sub(pivot, [sum(R[i][k] * pivot[k] for k in range(3)) for i in range(3)])
    return [R[i] + [t[i]] for i in range(3)]
def shift(v): return [[1, 0, 0, v[0]], [0, 1, 0, v[1]], [0, 0, 1, v[2]]]

base = info['folgen']['zielen'][0] + 4
M = [get(base, b) for b in range(15)]
hip0 = at(M[HIP], joint[HIP])
out = []
for n in range(STEPS):
    t = n / (STEPS - 1)
    low = 1 - t
    # Becken: aufrecht wie beim Zielen, tief knapp über den Fersen und etwas nach hinten.
    drop = [0, -low * (hip0[1] - .40), low * .16]
    lean = -low * .30 * math.sin(math.pi * min(1, low * 1.1) * .5)   # nach vorn beugen
    hip = mul(shift(drop), M[HIP])
    at_hip = add(hip0, drop)
    body = mul(turn(at_hip, lean), shift(drop))
    # Arme, Kopf und Waffe bleiben waagerecht: nur mit der Brust verschieben.
    chest0 = at(M[CHEST], joint[CHEST])
    carry = shift(sub(at(body, chest0), chest0))
    pose = [None] * 15
    pose[HIP] = hip
    pose[BELLY] = mul(body, M[BELLY]); pose[CHEST] = mul(body, M[CHEST])
    for b in (HEAD, AL, AR, FL, FR, GUN): pose[b] = mul(carry, M[b])
    for side, (th, sh, ft) in enumerate(((TL, SL, OL), (TR, SR, OR))):
        # Linker Fuß vorn, rechter Fuß hinten auf dem Ballen.
        foot = at(M[ft], joint[ft])
        foot = add(foot, [(-.03, .05)[side] * low, (0, .05)[side] * low, (-.10, .17)[side] * low])
        top = at(hip, joint[th])
        a = math.dist(joint[th], joint[sh]); c = math.dist(joint[sh], joint[ft])
        d = sub(foot, top); L = min(math.sqrt(dot(d, d)), a + c - .002); d = norm(d)
        along = (a * a - c * c + L * L) / (2 * L)
        high = math.sqrt(max(0, a * a - along * along))
        pole = [(-.35, .45)[side] * low, 0.15, -1]
        pole = norm(sub(pole, scl(d, dot(pole, d))))
        knee = add(add(top, scl(d, along)), scl(pole, high))
        if knee[1] < .09: knee[1] = .09
        pose[th] = bone(joint[th], joint[sh], top, knee, [0, 0, 1])
        pose[sh] = bone(joint[sh], joint[ft], knee, foot, [0, 0, 1])
        move = sub(foot, at(M[ft], joint[ft]))
        pose[ft] = mul(shift(move), M[ft])
        if side: pose[ft] = mul(turn(add(foot, [0, -.08, -.08]), low * -.55), pose[ft])
    for m in pose:
        for r in m: out.extend(r)
# Beim Knien und Schleichen hebt jeder den Kopf und schaut nach vorn statt auf den Boden.
look = [r[:3] for r in get(base, HEAD)]
for clip in () if info.get('kopf') else ('knien', 'schleichen'):
    first, count, _ = info['folgen'][clip]
    for row in range(first, first + count + 1):
        # Ein Stück aus den Schultern heraus, sonst verschwindet das Gesicht hinter der Brust.
        neck = add(at(get(row, HEAD), joint[HEAD]), [0, .07, -.07])
        t = sub(neck, [dot(look[k], joint[HEAD]) for k in range(3)])
        o = row * W + HEAD * 12
        data[o:o + 12] = array('f', [v for k in range(3) for v in look[k] + [t[k]]])
info['kopf'] = True
info['folgen']['hocke'] = [info['zeilen'], STEPS - 1, 1.0]
info['zeilen'] += STEPS
data.extend(out)
open('soldat_haltung.bin', 'wb').write(data.tobytes())
json.dump(info, open('soldat_haltung.json', 'w', encoding='utf-8'), ensure_ascii=False)
for n in (0, 8, 16, 24, 31):
    row = info['zeilen'] - STEPS + n
    print(n, 'Kopf', round(at(get(row, HEAD), joint[HEAD])[1] + .27, 2), 'Waffe', round(at(get(row, GUN), [0, 0, 0])[1], 2))
