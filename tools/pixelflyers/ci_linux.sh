#!/usr/bin/env bash
# Fresh pinned build and independent scoped witnesses; retain every adverse result.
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
export SCONS_JOBS=2 CYBERSAND_NATIVE_BUILD_JOBS=2 CYBERSAND_REAL_CXX=/usr/bin/g++-13 LINUX_CXX=/usr/bin/g++-13
export CYBERSAND_NATIVE_OUTPUT="$RUNNER_TEMP/libcybersand_native.linux.x86_64.so"
timeout 35m tools/build_pinned_godot_cpp.sh linux 2>&1 | tee "$evidence/godot-cpp-build.log"
timeout 25m tools/build_native_extension.sh 2>&1 | tee "$evidence/native-build.log"
cp "$CYBERSAND_NATIVE_OUTPUT" "$evidence/libcybersand_native.linux.x86_64.so"
{ g++-13 --version; ld --version; sha256sum "$GODOT_CPP_ROOT/bin/libgodot-cpp.linux.template_debug.x86_64.a"; } > "$evidence/toolchain.txt"
python3 tools/pixelflyers/native_manifest.py sourcebuild --platform linux --binary "$CYBERSAND_NATIVE_OUTPUT" --capture "$evidence/build-capture.json" --toolchain "$evidence/toolchain.txt" --build-log "$evidence/native-build.log" --output "$evidence/runtime-provenance.json"
git lfs install --local
git lfs pull --include='godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so' --exclude=''
curl --fail --location --retry 3 --max-time 600 --output "$RUNNER_TEMP/godot-linux.zip" 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip'
echo "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c  $RUNNER_TEMP/godot-linux.zip" | sha256sum --check --strict
unzip -q "$RUNNER_TEMP/godot-linux.zip" -d "$RUNNER_TEMP/godot-linux"
engine="$RUNNER_TEMP/godot-linux/Godot_v4.7-stable_linux.x86_64"
cp "$CYBERSAND_NATIVE_OUTPUT" godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so
"$engine" --headless --path godot --editor --quit > "$evidence/import.log" 2>&1
# Godot can exit zero after an import parse error; compilation is a separate gate.
python3 - "$evidence/import.log" <<'PY'
import pathlib,sys
text=pathlib.Path(sys.argv[1]).read_text(errors='replace')
if any(x in text for x in ('SCRIPT ERROR','Parse Error','Failed to load')):
    print(text[-131072:]); raise SystemExit('Project import failed before gameplay')
PY
export CYBERSAND_SOURCE_REVISION="$GITHUB_SHA" PIXELFLYERS_COUPLING_STRESS=4096
# All independent gates execute; no earlier failure is made green by a later success.
pxf_application_status=0
pxf_manifest_status=0
pxf_gallery_contract_status=0
pxf_native_status=0
pxf_atmosphere_status=0
pxf_takeoff_status=0
pxf_rendered_status=0
pxf_live_status=0
pxf_continuous_status=0
python3 tools/pixelflyers/run_qualification.py --godot "$engine" --project godot --output "$evidence/evidence" --include-host --include-post976-preservation --include-post976-aircraft || pxf_application_status=$?
python3 tools/pixelflyers/run_post976_takeoff_landing.py --godot "$engine" --project godot --output "$evidence/takeoff-landing" || pxf_takeoff_status=$?
python3 tools/pixelflyers/test_native_manifest.py || pxf_manifest_status=$?
python3 tools/pixelflyers/test_aerogenesis_gallery.py || pxf_gallery_contract_status=$?
python3 tools/pixelflyers/run_native_qualification.py --compiler g++-13 --source-commit "$GITHUB_SHA" --output "$evidence/evidence" --build-dir "$RUNNER_TEMP/pixelflyers-native-tests" || pxf_native_status=$?
if timeout 120 git fetch --no-tags origin b0acff0546d80acf076e965ea610720314e5f2bc; then
  python3 tools/pixelflyers/post976_atmosphere_probe.py --godot "$engine" --output "$evidence/atmosphere" || pxf_atmosphere_status=$?
else
  pxf_atmosphere_status=$?
fi
if ! command -v xvfb-run >/dev/null || ! command -v openbox >/dev/null || ! command -v xprop >/dev/null; then
  sudo apt-get update
  sudo apt-get install -y xvfb openbox x11-utils
fi
export LIBGL_ALWAYS_SOFTWARE=1
xvfb-run -a -s '-screen 0 1920x1080x24' python3 tools/pixelflyers/run_rendered.py --godot "$engine" --project godot --output "$evidence/rendered" || pxf_rendered_status=$?
xvfb-run -a -s '-screen 0 1920x1080x24' bash tools/pixelflyers/managed_lab.sh python3 tools/pixelflyers/run_live_rendered.py --godot "$engine" --project godot --output "$evidence/live-rendered" || pxf_live_status=$?
xvfb-run -a -s '-screen 0 1920x1080x24' python3 tools/pixelflyers/run_post976_continuous.py --godot "$engine" --project godot --output "$evidence/continuous" || pxf_continuous_status=$?
python3 - "$evidence/ci-gates.json" "$pxf_application_status" "$pxf_manifest_status" "$pxf_gallery_contract_status" "$pxf_native_status" "$pxf_atmosphere_status" "$pxf_takeoff_status" "$pxf_rendered_status" "$pxf_live_status" "$pxf_continuous_status" <<'PY'
import json,pathlib,sys
status=dict(zip(('application','manifest','gallery_contract','native','atmosphere','takeoff_landing','rendered','live_input','continuous_input'),map(int,sys.argv[2:])))
result={'exit_codes':status,'passed':all(value==0 for value in status.values()),'disposition':'Experimental / Draft / HOLD'}
pathlib.Path(sys.argv[1]).write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result))
raise SystemExit(0 if result['passed'] else 1)
PY
