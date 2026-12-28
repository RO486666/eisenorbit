#!/usr/bin/env bash
# Baut das Update-Paket, das installierte Spiele beim Start selbst laden:
#   build/spiel.pck   das ganze Spiel ohne Engine
#   build/update.json Versionsnummer, Engine, Prüfsumme und Signatur
# Läuft nach tools/build_apk.sh (braucht dieselben Schlüssel und build.txt).
set -euo pipefail
cd "$(dirname "$0")/.."
prop() { sed -n "s/^$1=//p" android/keystore.properties; }
code=$(sed -n '1p' build.txt); name=$(sed -n '2p' build.txt)
engine=$(cat android/engine.txt)
preset="${PRESET:-Android}"
godot --headless --path . --export-pack "$preset" build/spiel.pck
sha=$(sha256sum build/spiel.pck | cut -d' ' -f1)
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
pw="$(prop password)"
PW="$pw" "$JAVA_HOME/bin/keytool" -importkeystore -srckeystore android/release.jks -srcstorepass:env PW \
	-destkeystore "$tmp/k.p12" -deststoretype PKCS12 -deststorepass:env PW -srcalias "$(prop user)" >/dev/null 2>&1
PW="$pw" openssl pkcs12 -in "$tmp/k.p12" -nodes -nocerts -passin env:PW 2>/dev/null | openssl pkey -out "$tmp/k.pem"
sig=$(printf '%s|%s|%s' "$code" "$engine" "$sha" | openssl dgst -sha256 -sign "$tmp/k.pem" | base64 -w0)
[ -n "${PUBLIC_KEY_OUT:-}" ] && openssl pkey -in "$tmp/k.pem" -pubout -out "$PUBLIC_KEY_OUT"
printf '{"code": %s, "name": "%s", "engine": "%s", "size": %s, "sha256": "%s", "signature": "%s"}\n' \
	"$code" "$name" "$engine" "$(stat -c %s build/spiel.pck)" "$sha" "$sig" > build/update.json
cat build/update.json; ls -la build/spiel.pck
