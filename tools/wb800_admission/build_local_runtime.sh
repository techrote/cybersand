#!/usr/bin/env bash
# WB800 local Windows GDExtension build of one exact commit (diagnostic custody only).
#
# Usage (WSL):  build_local_runtime.sh <source.tar> <label> <output-dir>
#   <source.tar>  `git archive -o source.tar <commit> native godot/native_extension`
#   <label>       usually the full commit ID (recorded in build.log)
# Environment:   WB800_TOOLCHAIN (default ~/cs-consolidation-b/windows-toolchain) must
#                contain llvm-mingw/ (clang 23.1) and a pinned godot-cpp/ build.
#
# This is the CI compile line (same sources, -O3 -DNDEBUG, prefix maps) with a local
# godot-cpp library, so the DLL is NOT CI custody. It never defines
# CYBERSAND_PHYSICAL_HASH_ORACLE.
set -euo pipefail
archive="$1"; label="$2"; out="$3"
T="${WB800_TOOLCHAIN:-$HOME/cs-consolidation-b/windows-toolchain}"
GC=$T/godot-cpp
CXX=$T/llvm-mingw/bin/x86_64-w64-mingw32-g++
src=$HOME/khyber-native-build/$label
rm -rf "$src"; mkdir -p "$src" "$out"
tar -x -C "$src" -f "$archive"
cd "$src"
files="godot/native_extension/cyber_native_cell_world.cpp godot/native_extension/cyber_world_generator.cpp godot/native_extension/material_baseline_file.cpp godot/native_extension/persistent_area_storage.cpp godot/native_extension/register_types.cpp native/src/world.cpp native/src/world_generation.cpp native/src/generation_fields.cpp native/src/generation_typed_fields.cpp native/src/generation_spatial.cpp native/src/generation_grammar.cpp native/src/generation_planes.cpp native/src/generation_places.cpp native/src/render_snapshot.cpp native/src/settled_world_discovery.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp"
$CXX --version | head -1 > "$out/build.log"
echo "label $label" >> "$out/build.log"
$CXX -std=c++20 -O3 -DNDEBUG -DWINDOWS_ENABLED -shared -pthread -Wno-c++11-narrowing \
  -ffile-prefix-map="$src"=. -ffile-prefix-map="$GC"=godot-cpp \
  -I"$src/native/include" -I"$GC/include" -I"$GC/gen/include" -I"$GC/gdextension" \
  $files "$GC/bin/libgodot-cpp.windows.template_debug.x86_64.a" -Wl,--no-undefined -static \
  -o "$out/cybersand_native.windows.x86_64.dll" >> "$out/build.log" 2>&1
if grep -aq "per-byte oracle" "$out/cybersand_native.windows.x86_64.dll"; then
  echo "refusing: oracle-enabled DLL" >&2; exit 2
fi
sha256sum "$out/cybersand_native.windows.x86_64.dll" | tee -a "$out/build.log"
