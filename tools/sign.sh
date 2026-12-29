#!/usr/bin/env bash
# Unterschreibt den Text aus der Standardeingabe mit dem Schlüssel der APK und gibt die Signatur als Base64 aus.
set -euo pipefail
cd "$(dirname "$0")/.."
prop() { sed -n "s/^$1=//p" android/keystore.properties; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
pw="$(prop password)"
PW="$pw" "$JAVA_HOME/bin/keytool" -importkeystore -srckeystore android/release.jks -srcstorepass:env PW \
	-destkeystore "$tmp/k.p12" -deststoretype PKCS12 -deststorepass:env PW -srcalias "$(prop user)" >/dev/null 2>&1
PW="$pw" openssl pkcs12 -in "$tmp/k.p12" -nodes -nocerts -passin env:PW 2>/dev/null | openssl pkey -out "$tmp/k.pem"
[ -n "${PUBLIC_KEY_OUT:-}" ] && openssl pkey -in "$tmp/k.pem" -pubout -out "$PUBLIC_KEY_OUT"
openssl dgst -sha256 -sign "$tmp/k.pem" | base64 -w0
