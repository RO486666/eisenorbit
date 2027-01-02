#!/usr/bin/env bash
# Baut die schlanke Android-Engine (nur 2D, nur 64 Bit) und legt sie als Exportvorlage unter
# android/engine-arm64.apk ab. Nur nötig, wenn die Datei fehlt oder Godot aktualisiert wird.
#   tools/build_engine.sh /pfad/zum/godot-quellcode-4.7.2
# Braucht: scons, NDK 29.0.14206865 im ANDROID_HOME, die normalen Exportvorlagen.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
src="$(cd "${1:?Pfad zum Godot-Quellcode fehlt}" && pwd)"
: "${ANDROID_HOME:?ANDROID_HOME fehlt}"
arch="${ARCH:-arm64}"; abi="arm64-v8a"; [ "$arch" = x86_64 ] && abi="x86_64"
out="${OUT:-$root/android/engine-$arch.apk}"
base="${TEMPLATE:-$HOME/.local/share/godot/export_templates/4.7.2.stable/android_release.apk}"
cp "$root/tools/engine_options.py" "$src/custom.py"
cd "$src"
# Einmalig: Update-Lader einbauen. Die Kennung muss zu android/engine.txt passen.
grep -q _find_update_pack core/config/project_settings.cpp || patch -p1 < "$root/tools/engine.patch"
export BUILD_NAME="$(cat "$root/android/engine.txt")"
[ -n "$(find thirdparty/swappy-frame-pacing -name '*.a' 2>/dev/null)" ] || python3 misc/scripts/install_swappy_android.py
scons platform=android arch="$arch" target=template_release swappy=yes -j"${JOBS:-$(nproc)}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lib/$abi"
"$ANDROID_HOME"/ndk/29.0.14206865/toolchains/llvm/prebuilt/*/bin/llvm-strip --strip-unneeded \
	-o "$tmp/lib/$abi/libgodot_android.so" "platform/android/java/lib/libs/release/$abi/libgodot_android.so"
(cd "$tmp" && unzip -q "$base" "lib/$abi/libc++_shared.so")
cp "$base" "$tmp/t.apk"
zip -dq "$tmp/t.apk" 'lib/*'
(cd "$tmp" && zip -9 -q t.apk lib/"$abi"/*)
mv "$tmp/t.apk" "$out"
ls -la "$out"
