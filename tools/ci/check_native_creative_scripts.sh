#!/usr/bin/env bash
# Actual Godot compilation admission, not an editor import exit-code proxy.
# Called with the exact selected runtime and an existing imported project.
set -euo pipefail
godot_bin="$1"
output="$2"
mkdir -p "$output"
git rev-parse HEAD > "$output/source-sha.txt"
df -h . "$RUNNER_TEMP" /dev/shm > "$output/storage.txt"
"$godot_bin" --version > "$output/godot-version.txt"

run_check() {
    local label="$1"
    shift
    local log="$output/$label.log"
    local rc=0
    timeout 240 "$godot_bin" --headless --path godot "$@" > "$log" 2>&1 || rc=$?
    cat "$log"
    if grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script .*Compilation failed' "$log"; then
        printf 'Native creative script compilation failed: %s\n' "$label" >&2
        return 1
    fi
    if (( rc != 0 )); then
        printf 'Godot failed: %s (exit %d)\n' "$label" "$rc" >&2
        return "$rc"
    fi
}

run_check import --editor --import
for script in \
    scripts/workbench_paint_editor_executor.gd \
    scripts/simulation_worker.gd \
    scripts/workbench_paint_editor_shapes.gd \
    scripts/workbench_paint_procedural.gd \
    scripts/workbench_paint_editor_controller.gd \
    scripts/workbench_paint_editor_overlay.gd \
    scripts/main.gd \
    tests/test_paint_editor_native.gd \
    tests/test_paint_editor_shapes.gd \
    tests/bench_native_creative_authoring.gd \
    tests/bench_native_authoring_hotpath_004.gd \
    tests/test_creative_procedural_gallery.gd \
    tests/run_native_creative_owner.gd; do
    run_check "$(basename "$script" .gd)" --script "res://$script" --check-only
done
printf 'NATIVE_CREATIVE_SCRIPT_COMPILE_PASS %s\n' "$(git rev-parse HEAD)" | tee "$output/receipt.txt"
