# Airframe destruction research tools

Research / Draft-HOLD. See the [mission handoff](../../docs/research/pixelflyers-airframe-destruction-lab.md)
and [structural contract](../../docs/systems/cellular-airframe-structure.md).
These tools build an isolated project without replacing production scenes,
native binaries or the selected Rapier artifacts.

## Build and run

Use Python 3.10+, Git/LFS and C++20: GCC on Linux, or the Visual Studio 2022 x64
Native Tools environment on Windows. First materialize the existing selected
platform-specific Rapier LFS object.

```text
python tools/airframe_lab/run_native.py --suite all
python tools/airframe_lab/bootstrap.py
python tools/airframe_lab/build.py --godot-cpp build/airframe-lab/toolchain/godot-cpp
python tools/airframe_lab/fetch_engine.py --output build/airframe-lab/engine
python tools/airframe_lab/stage_project.py
python tools/airframe_lab/run_godot.py --engine build/airframe-lab/engine/Godot_v4.7-stable_linux.x86_64
```

On Windows substitute Godot_v4.7-stable_win64_console.exe in the engine path.
For the graphical evaluator, run the pinned engine with
`--path build/airframe-lab/project`. Windows also includes the GUI executable
Godot_v4.7-stable_win64.exe.

Bootstrap requires network access for checksum-verified Godot/SCons and pinned
godot-cpp. The engine is 4.7.stable.official.5b4e0cb0f; godot-cpp is
101ae38034304346a46ea9ea84ae156d3e860496 with API 4.7. Dirty or different binding
source, stale bridge receipts and mismatched Rapier artifacts refuse staging.

Native suites cover structure, aerodynamics, breakup, scenarios, secondary
fragment damage and actual World return. Linux supports `--sanitize --suite`
for structure, aerodynamics, breakup, scenarios and fragment_damage.
Leak checking is enabled; `--disable-leak-check` is an explicitly limited local
fallback, not the hosted configuration.

The runtime campaign runs four independent processes: native bridge, strict
session codec, actual crash/gear/CCD/water apparatus and complete host physics.
A nonzero exit, Godot error, missing/negative verdict or stale stage fails.
Commands, source and binary hashes and structured results remain in
build/airframe-lab. Partial success is not a campaign pass.

## Evaluator

Choose a fixture and damage case; Run/Pause and Reset control comparison.
Click the aircraft viewport for a puncture. Overlays show material, support or
strength. Pressure/control sliders, gear collapse, impact specimens, settled
demotion and JSON reconstruction are exposed. Space pauses; R resets; D damages;
G toggles gear; Q/E apply opposite control commands.

Coral parcels remain pending material, not acknowledged World writes.
The standalone project has no production World worker. Gear wheels carry
auxiliary mass outside the native ledger; water is a plane-force proxy.
Fixed-flow trim is a comparison instrument, including external balance for
the unpowered glider.

```text
python tools/airframe_lab/run_godot.py --engine <pinned-engine> --capture --output build/airframe-lab/render-results
```

Linux capture needs a display such as Xvfb, Mesa OpenGL and Pillow 11.3.0.
It advances the actual damaged scene and retains a nonempty 1440 by 900 PNG;
final layout still requires inspection.

## Qualification

The [native](../../.github/workflows/airframe-destruction-native.yml) and
[actual runtime](../../.github/workflows/airframe-destruction-runtime.yml)
workflows retain source-named successful and failed evidence for 90 days.
Source/run identities in the handoff determine which bytes were qualified.
Hosted Windows execution does not establish owner physical flight/destruction
acceptance. Keep the PR Draft-HOLD.
