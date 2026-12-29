#!/usr/bin/env bash
# Setzt die Windows-Version zusammen: Engine und Spielpaket in einer einzigen Datei, build/Eisenorbit.exe.
# Läuft nach tools/build_update.sh. Dasselbe Paket ist auch das Update für Handy und PC.
set -euo pipefail
cd "$(dirname "$0")/.."
xz -dkc windows/engine.exe.xz > build/engine.exe
python3 - build/engine.exe build/spiel.pck build/Eisenorbit.exe <<'P'
import struct, sys
exe, pck = open(sys.argv[1], 'rb').read(), open(sys.argv[2], 'rb').read()
assert exe[:2] == b'MZ' and pck[:4] == b'GDPC'
exe += b'\0' * (-len(exe) % 8)
pck += b'\0' * (-(len(pck) + 12) % 8)
open(sys.argv[3], 'wb').write(exe + pck + struct.pack('<Q', len(pck)) + b'GDPC')   # so findet Godot ein angehängtes Paket
P
ls -la build/Eisenorbit.exe
