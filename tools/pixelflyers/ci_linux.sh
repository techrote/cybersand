#!/usr/bin/env bash
# Exact-source Linux companion to the extracted Windows evaluator gates.
set -euo pipefail
evidence=build/pixelflyers/linux
mkdir -p "$evidence"
python3 tools/pixelflyers/native_manifest.py capture --platform linux --output "$evidence/build-capture.json"
python3 tools/ci/check_ci_provider_policy.py
python3 -m venv "$RUNNER_TEMP/scons"
"$RUNNER_TEMP/scons/bin/python" -m pip install --require-hashes -r tools/requirements-build.txt
mkdir "$RUNNER_TEMP/godot-cpp"
git -C "$RUNNER_TEMP/godot-cpp" init
git -C "$RUNNER_TEMP/godot-cpp" remote add origin https://github.com/godotengine/godot-cpp.git
timeout 10m git -C "$RUNNER_TEMP/godot-cpp" fetch --depth=1 origin "$GODOT_CPP_COMMIT"
git -C "$RUNNER_TEMP/godot-cpp" checkout --detach FETCH_HEAD
test "$(git -C "$RUNNER_TEMP/godot-cpp" rev-parse HEAD)" = "$GODOT_CPP_COMMIT"
export GODOT_CPP_ROOT="$RUNNER_TEMP/godot-cpp"
export SCONS_PYTHON="$RUNNER_TEMP/scons/bin/python"
export SCONS_JOBS=2 CYBERSAND_REAL_CXX=/usr/bin/g++-13 LINUX_CXX=/usr/bin/g++-13
export CYBERSAND_NATIVE_OUTPUT="$RUNNER_TEMP/libcybersand_native.linux.x86_64.so"
timeout 35m tools/build_pinned_godot_cpp.sh linux 2>&1 | tee "$evidence/godot-cpp-build.log"
timeout 20m tools/build_native_extension.sh 2>&1 | tee "$evidence/native-build.log"
cp "$CYBERSAND_NATIVE_OUTPUT" "$evidence/libcybersand_native.linux.x86_64.so"
{ g++-13 --version; ld --version; sha256sum "$GODOT_CPP_ROOT/bin/libgodot-cpp.linux.template_debug.x86_64.a"; } > "$evidence/toolchain.txt"
python3 tools/pixelflyers/native_manifest.py sourcebuild --platform linux --binary "$CYBERSAND_NATIVE_OUTPUT" --capture "$evidence/build-capture.json" --toolchain "$evidence/toolchain.txt" --build-log "$evidence/native-build.log" --output "$evidence/runtime-provenance.json"
git lfs install --local
git lfs pull --include='godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so' --exclude=''
curl --fail --location --retry 3 --max-time 600 --output "$RUNNER_TEMP/godot-linux.zip" 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip'
echo "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c  $RUNNER_TEMP/godot-linux.zip" | sha256sum --check --strict
unzip -q "$RUNNER_TEMP/godot-linux.zip" -d "$RUNNER_TEMP/godot-linux"
cp "$CYBERSAND_NATIVE_OUTPUT" godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so
"$RUNNER_TEMP/godot-linux/Godot_v4.7-stable_linux.x86_64" --headless --path godot --editor --quit > "$evidence/import.log" 2>&1
export CYBERSAND_SOURCE_REVISION="$GITHUB_SHA" PIXELFLYERS_COUPLING_STRESS=4096
# Retain independent gate evidence even when another gate fails. Every status
# still contributes to the final failure; publication requires all original gates.
pxf_application_status=0
pxf_manifest_status=0
pxf_stager_status=0
pxf_gallery_status=0
pxf_native_status=0
pxf_wind_status=0
python3 tools/pixelflyers/run_qualification.py --godot "$RUNNER_TEMP/godot-linux/Godot_v4.7-stable_linux.x86_64" --project godot --output "$evidence/evidence" --include-host || pxf_application_status=$?
python3 tools/pixelflyers/test_native_manifest.py || pxf_manifest_status=$?
python3 tools/pixelflyers/test_stage_runtimes.py || pxf_stager_status=$?
python3 tools/pixelflyers/test_aerogenesis_gallery.py || pxf_gallery_status=$?
python3 tools/pixelflyers/run_native_qualification.py --compiler g++-13 --source-commit "$GITHUB_SHA" \
  --output "$evidence/evidence" --build-dir "$RUNNER_TEMP/pixelflyers-native-tests" || pxf_native_status=$?
if [[ "${GITHUB_REF:-}" == "refs/heads/renaissance/pixelflyers-atmospheric-003" ]]; then
  python3 tools/pixelflyers/compare_wind_samples.py --godot "$RUNNER_TEMP/godot-linux/Godot_v4.7-stable_linux.x86_64" --project godot --output "$evidence/evidence/wind-comparison" || pxf_wind_status=$?
fi
python3 - "$evidence/ci-gates.json" "$pxf_application_status" "$pxf_manifest_status" "$pxf_stager_status" "$pxf_gallery_status" "$pxf_native_status" "$pxf_wind_status" <<'PY'
import json, pathlib, sys
status = dict(zip(("application", "manifest", "stager", "gallery_receipts", "native", "renaissance_wind_comparison"), map(int, sys.argv[2:])))
result = {"exit_codes": status, "passed": all(value == 0 for value in status.values())}
pathlib.Path(sys.argv[1]).write_text(json.dumps(result, indent=2) + "\n")
print(json.dumps(result))
raise SystemExit(0 if result["passed"] else 1)
PY
