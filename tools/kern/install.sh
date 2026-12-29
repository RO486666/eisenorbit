#!/usr/bin/env bash
# Legt den Rechenkern in einen Godot-Quellbaum: tools/kern/install.sh /pfad/zum/godot-quellcode
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "${1:?Pfad zum Godot-Quellcode fehlt}" && pwd)"
mkdir -p "$src/modules/kern"
for f in config.py SCsub register_types.h register_types.cpp kern.h kern_fields.h kern_macros.h kern.cpp paint.cpp; do
	cmp -s "$here/$f" "$src/modules/kern/$f" || cp "$here/$f" "$src/modules/kern/$f"
done
h="$src/modules/gdscript/gdscript.h"
grep -q raw_members "$h" || sed -i 's|^\tVariant debug_get_member_by_index(int p_idx) const.*|&\n\tVariant *raw_members() { return members.ptrw(); }   // für modules/kern|' "$h"
grep -q raw_members "$h"
