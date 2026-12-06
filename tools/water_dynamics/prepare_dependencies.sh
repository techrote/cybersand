#!/usr/bin/env bash
set -euo pipefail
# Reuse only exact resources found in this runner before any network acquisition.
target="$1"
: "${RUNNER_TEMP:?}"
mkdir -p build/water-runtime
{
    df -h; free -h; lscpu; command -v g++-13 || true
    find "$RUNNER_TEMP" "$HOME/.cache" "$GITHUB_WORKSPACE" -maxdepth 3 \
      \( -name '*godot*' -o -name '*mingw*' -o -name '*scons*' \) -print 2>/dev/null || true
} > build/water-runtime/resources.txt
revision=101ae38034304346a46ea9ea84ae156d3e860496
if test ! -e "$RUNNER_TEMP/godot-cpp"; then
    mkdir "$RUNNER_TEMP/godot-cpp"
    git -C "$RUNNER_TEMP/godot-cpp" init
    git -C "$RUNNER_TEMP/godot-cpp" remote add origin https://github.com/godotengine/godot-cpp.git
    timeout 10m git -C "$RUNNER_TEMP/godot-cpp" fetch --depth=1 origin "$revision"
    git -C "$RUNNER_TEMP/godot-cpp" checkout --detach FETCH_HEAD
fi
test "$(git -C "$RUNNER_TEMP/godot-cpp" rev-parse HEAD)" = "$revision"
test -z "$(git -C "$RUNNER_TEMP/godot-cpp" status --porcelain --untracked-files=no)"
if test ! -x "$RUNNER_TEMP/scons/bin/python"; then
    python3 -m venv "$RUNNER_TEMP/scons"
    "$RUNNER_TEMP/scons/bin/python" -m pip install --require-hashes -r tools/requirements-build.txt
fi
"$RUNNER_TEMP/scons/bin/python" -c 'import SCons; assert SCons.__version__ == "4.10.1"'
if test "$target" = windows; then
    archive="$RUNNER_TEMP/llvm-mingw.tar.xz"
    if test ! -f "$archive"; then
        timeout 10m curl -fL --retry 3 --output "$archive" https://github.com/mstorsjo/llvm-mingw/releases/download/20260826/llvm-mingw-20260826-ucrt-ubuntu-22.04-x86_64.tar.xz
    fi
    echo "cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65  $archive" | sha256sum --check --strict
    if test ! -e "$RUNNER_TEMP/llvm-mingw"; then
        mkdir "$RUNNER_TEMP/llvm-mingw"
        tar -xJf "$archive" -C "$RUNNER_TEMP/llvm-mingw" --strip-components=1
    fi
    test -x "$RUNNER_TEMP/llvm-mingw/bin/x86_64-w64-mingw32-g++"
    if test ! -e "$RUNNER_TEMP/llvm-mingw/bin/x86_64-w64-mingw32-gcc-ar"; then
        ln -s llvm-ar "$RUNNER_TEMP/llvm-mingw/bin/x86_64-w64-mingw32-gcc-ar"
    fi
fi
