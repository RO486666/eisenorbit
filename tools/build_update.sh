#!/usr/bin/env bash
# Baut das Update-Paket, das installierte Spiele beim Start selbst laden:
#   build/spiel.pck   das ganze Spiel ohne Engine
#   build/update.json Versionsnummer, Engine, Prüfsumme und Signatur
# Läuft nach tools/build_apk.sh (braucht dieselben Schlüssel und build.txt).
set -euo pipefail
cd "$(dirname "$0")/.."
code=$(sed -n '1p' build.txt); name=$(sed -n '2p' build.txt)
engine=$(cat android/engine.txt)
preset="${PRESET:-Android}"
godot --headless --path . --export-pack "$preset" build/spiel.pck
sha=$(sha256sum build/spiel.pck | cut -d' ' -f1)
sig=$(printf '%s|%s|%s' "$code" "$engine" "$sha" | tools/sign.sh)
printf '{"code": %s, "name": "%s", "engine": "%s", "size": %s, "sha256": "%s", "signature": "%s"}\n' \
	"$code" "$name" "$engine" "$(stat -c %s build/spiel.pck)" "$sha" "$sig" > build/update.json
cat build/update.json; ls -la build/spiel.pck
