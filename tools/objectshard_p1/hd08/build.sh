#!/usr/bin/env bash
set -u
T=$HOME/claude-p1-dec18/toolchain
D=$HOME/claude-p1-dec18/hd08diag3
rm -rf "$D"; mkdir -p "$D/out"; cd "$D"; tar xf "$1/src08.tar"
python3 "$1/patch_diag.py" tools/objectshard_m5/native_debris/world_lane.hpp && python3 "$1/patch_diag2.py" tools/objectshard_m5/native_debris/world_lane.hpp && python3 "$1/patch_diag3.py" tools/objectshard_m5/native_debris/world_lane.hpp
GODOT_CPP_ROOT=$T/godot-cpp WINDOWS_CXX=$T/llvm-mingw-20260826-ucrt-ubuntu-22.04-x86_64/bin/x86_64-w64-mingw32-clang++ \
  CYBERSAND_NATIVE_OUTPUT=$D/out/cybersand_native.windows.x86_64.dll CYBERSAND_NATIVE_BUILD_JOBS=2 \
  bash tools/build_native_extension_windows.sh > out/win-build.log 2>&1
echo "win-build-exit $?"; grep -m5 "error" out/win-build.log; sha256sum out/cybersand_native.windows.x86_64.dll
