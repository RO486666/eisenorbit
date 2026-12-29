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
# Fehlt einer installierten exe der passende Rechenkern (tools/kern), tauscht sie sich selbst gegen diese aus, siehe updater.gd.
core=$(cat windows/core.txt)
grep -q "^const KERN := $core " scripts/sim/battle_sim.gd || { echo "windows/engine.exe.xz passt nicht zu BattleSim.KERN, tools/build_engine_windows.sh laufen lassen"; exit 1; }
code=$(sed -n '1p' build.txt)
sha=$(sha256sum build/Eisenorbit.exe | cut -d' ' -f1)
sig=$(printf '%s|exe|%s' "$code" "$sha" | tools/sign.sh)
python3 - build/update.json "$core" "$(stat -c %s build/Eisenorbit.exe)" "$sha" "$sig" <<'P'
import json, sys
f, core, size, sha, sig = sys.argv[1:]
m = json.load(open(f)); m["pc"] = {"core": int(core), "size": int(size), "sha256": sha, "signature": sig}
json.dump(m, open(f, "w"))
P
cat build/update.json; ls -la build/Eisenorbit.exe
