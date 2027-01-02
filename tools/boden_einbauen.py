#!/usr/bin/env python3
"""Baut den Bodenkampf ins Hauptspiel ein: kopiert alles, was tools/boden/gefecht.tscn braucht, nach boden/.

    python tools/boden_einbauen.py            kopieren
    python tools/boden_einbauen.py --pruefen  nur nachsehen, ob boden/ noch zum Original passt

Geändert wird immer nur in tools/boden/, nie in boden/.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FROM, TO = ROOT / "tools/boden", ROOT / "boden"
TEXT = {".gd", ".gdshader", ".tscn"}
LINK = re.compile(rb"res://(?!assets/|\.\./)([A-Za-z0-9_]+\.[a-z]+)")


def collect():
    """Alles, was von gefecht.tscn aus erreichbar ist. Tests und Werkzeuge bleiben so von selbst draußen."""
    todo, out = ["gefecht.tscn"], {}
    while todo:
        name = todo.pop()
        src = FROM / name
        if name in out or not src.exists():
            continue
        data = src.read_bytes()
        if src.suffix in TEXT:
            todo += [m.decode() for m in LINK.findall(data)]
            data = LINK.sub(rb"res://boden/\1", data).replace(b"\r\n", b"\n")
        out[name] = data
    return out


def main():
    want = collect()
    have = {p.name: p.read_bytes() for p in TO.glob("*") if p.is_file() and p.suffix not in (".uid", ".import")} if TO.exists() else {}
    have = {n: d.replace(b"\r\n", b"\n") if Path(n).suffix in TEXT else d for n, d in have.items()}
    stale = sorted(n for n in want.keys() | have.keys() if want.get(n) != have.get(n))
    if "--pruefen" in sys.argv:
        print("boden/ ist aktuell" if not stale else "Veraltet, bitte tools/boden_einbauen.py starten: " + ", ".join(stale))
        return bool(stale)
    TO.mkdir(exist_ok=True)
    for n in stale:
        if n in want:
            (TO / n).write_bytes(want[n])
        else:
            (TO / n).unlink()
            (TO / (n + ".uid")).unlink(missing_ok=True)
    print(f"{len(want)} Dateien, {len(stale)} geändert")
    return 0


sys.exit(main())
