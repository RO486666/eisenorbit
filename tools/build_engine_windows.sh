#!/usr/bin/env bash
# Baut die Windows-Engine unter Linux und legt sie gepackt als windows/engine.exe.xz ab.
# Nur nötig, wenn Godot aktualisiert wird, sich android/engine.txt ändert (beide Engines tragen dieselbe Kennung)
# oder der Rechenkern in tools/kern. Installierte PC-Versionen holen sich die neue exe dann von selbst.
#   tools/build_engine_windows.sh /pfad/zum/godot-quellcode-4.7.2
# Braucht: scons, mingw-w64 mit posix-Threads (update-alternatives --set x86_64-w64-mingw32-g++ ...-posix).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
src="$(cd "${1:?Pfad zum Godot-Quellcode fehlt}" && pwd)"
cp "$root/tools/engine_options.py" "$src/custom.py"
cp "$root/windows/eisenorbit.ico" "$src/platform/windows/godot.ico"
cd "$src"
grep -q _find_update_pack core/config/project_settings.cpp || patch -p1 < "$root/tools/engine.patch"
"$root/tools/kern/install.sh" "$src"   # Rechenkern für große Schlachten
echo "module_kern_enabled=True" >> custom.py
export BUILD_NAME="$(cat "$root/android/engine.txt")"
[ -d bin/build_deps/angle-x86_64-gcc ] || python3 misc/scripts/install_angle.py   # Ersatz für alte Grafiktreiber
scons platform=windows arch=x86_64 use_mingw=yes angle=yes module_astcenc_enabled=yes d3d12=no winrt=no sdl=no \
	windows_subsystem=gui -j"${JOBS:-$(nproc)}"
x86_64-w64-mingw32-strip -s bin/godot.windows.template_release.x86_64.exe -o /tmp/engine.exe
xz -9e -T0 -c /tmp/engine.exe > "$root/windows/engine.exe.xz"
sed -n 's/.*VERSION = \([0-9]*\);.*/\1/p' "$root/tools/kern/kern.h" > "$root/windows/core.txt"
ls -la "$root/windows/engine.exe.xz"
