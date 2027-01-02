#!/usr/bin/env python3
"""Baut das ganze Spiel mit Bodenkampf als Testfassung fürs Handy: build/Eisenorbit-Test.apk

    python tools/spiel_handy.py             fürs Handy (arm64)
    python tools/spiel_handy.py --emulator  für das nachgemachte Handy am PC (x86_64)

Sie heißt auf dem Handy "Eisenorbit Test", liegt neben dem normalen Spiel, holt keine Updates und wird nicht als Update veröffentlicht.
GitHub baut sie bei jedem Stand des Arbeitszweigs und legt sie unter einen festen Link (.github/workflows/handy-test.yml).
Sie läuft mit der normalen Godot-Vorlage, denn die kleine Engine (tools/engine_options.py) hat noch kein 3D. Der schnelle
Rechenkern für große Raumschlachten (tools/kern) fehlt darin. Sonst gilt alles aus tools/boden_handy.py.
"""
import re
import subprocess
import sys

from boden_handy import BUILD, ROOT, TEMPLATE, export, put

STAGE = BUILD / "spiel-handy"
PARTS = ("assets", "boden", "data", "scenes", "scripts")


def main():
    emulator = "--emulator" in sys.argv
    names = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", *PARTS], cwd=ROOT, capture_output=True, check=True).stdout.decode("utf8")
    want = {n for n in names.split("\0") if n and (ROOT / n).is_file()}
    for part in PARTS:
        for old in (STAGE / part).rglob("*"):
            if old.is_file() and old.relative_to(STAGE).as_posix() not in want:
                old.unlink()
    for n in want:
        put(STAGE / n, (ROOT / n).read_bytes())
    project = (ROOT / "project.godot").read_text(encoding="utf8")
    put(STAGE / "project.godot", re.sub(r'(?m)^config/name=.*', 'config/name="Eisenorbit Test"', project).encode())
    preset = (ROOT / "export_presets.cfg").read_text(encoding="utf8")
    for a, b in [('custom_template/debug=""', f'custom_template/debug="{TEMPLATE.as_posix()}"'), ("res://android/engine-arm64.apk", ""),
                 ('"de.eisenorbit.game"', '"de.eisenorbit.test"'), ('package/name="Eisenorbit"', 'package/name="Eisenorbit Test"')]:
        assert a in preset, a
        preset = preset.replace(a, b)
    if emulator:
        preset = preset.replace("arm64-v8a=true", "arm64-v8a=false").replace("x86_64=false", "x86_64=true")
    put(STAGE / "export_presets.cfg", preset.encode())
    return export(STAGE, "Android", BUILD / ("Eisenorbit-Test-Emulator.apk" if emulator else "Eisenorbit-Test.apk"))


if __name__ == "__main__":
    sys.exit(main())
