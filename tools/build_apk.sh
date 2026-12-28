#!/usr/bin/env bash
# Baut und prüft das signierte APK ohne Editor-Fenster.
#   ANDROID_HOME=/pfad/zum/sdk JAVA_HOME=/pfad/zum/jdk tools/build_apk.sh
# Braucht: Godot 4.7.2 als "godot" im Pfad, die Exportvorlagen, JDK 17+, build-tools.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_HOME:?ANDROID_HOME fehlt}" "${JAVA_HOME:?JAVA_HOME fehlt}"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.7.tres"
if [ ! -f "$cfg" ]; then
	mkdir -p "$(dirname "$cfg")"
	printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' "$ANDROID_HOME" "$JAVA_HOME" > "$cfg"
else
	sed -i.bak -e "s|^export/android/android_sdk_path = .*|export/android/android_sdk_path = \"$ANDROID_HOME\"|" \
		-e "s|^export/android/java_sdk_path = .*|export/android/java_sdk_path = \"$JAVA_HOME\"|" "$cfg"
fi
prop() { sed -n "s/^$1=//p" android/keystore.properties; }
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/android/release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(prop user)"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(prop password)"
version=$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg)
out="build/Eisenorbit-$version.apk"
mkdir -p build
# Damit das Spiel weiß, welche Version es ist (siehe scripts/app/updater.gd).
{ sed -n 's/^version\/code=//p' export_presets.cfg; echo "$version"; } > build.txt
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . --export-release Android "$out"
tool=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
"$tool/apksigner" verify --verbose "$out" | head -5
"$tool/aapt2" dump badging "$out" | grep -E "^package|sdkVersion|targetSdk|native-code|launchable|uses-permission"
ls -la "$out"
