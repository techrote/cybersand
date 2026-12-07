# Supplemental hosted K FXC calibration

Source-to-review apparatus for two own-process `D3DCompile` calls on installed
Windows Server 2022 tooling. It changes no CyberSand source, renderer, effects,
native payload, scientific fixture, startup predicate or watchdog. Default
`python -B calibrate.py` is inert. No compiler or engine was run to prepare it.

Input is original GitHub artifact 16046908232 from run 47787045760 attempt 1,
source `f48f890ed729fc280094c6e318bb9cda239e2142`, tree
`c0bf426660a3f42c82275b1ccc7f4233bdc58888`. API identity, exact wrapper size/hash
and CRC precede selecting its one authenticated functional-witness EGL program.
Expanded cache bytes and fixed ranges independently authenticated in the retained
program readback yield HLSL `6d88b1d8…` (205,071 bytes) and pixel DXBC `ba5fc1af…`
(589,072 bytes). Nothing else from the profile is extracted or published.

`probe.cpp` mechanically reuses retained probe source SHA-256
`65c807cd478f26abdec817ba5194e7701e05b8893d474db90db4489df16638fd`;
only its device/WARP arm and unused device headers were removed. The original
compile function, output stub reconstruction, O2 flags (49152), flags2=0,
`ANGLE_ENABLE_LOOP_FLATTEN=1`, `main`/`ps_5_0`, QPC and own-process CPU boundaries
are unchanged. Installed MSVC/SDK build this compile-only harness; no installers,
SDK DLL copies, renderer or device calls are admitted. Each owned child receives
seven distinct new application/data/cache/temp directories. Credentials go only
to the artifact-acquisition children and never enter logs or compiler children.

Two fresh probe processes each retain the literal 180-second ceiling. A failed
API or expected-DXBC byte comparison stops the sequence. System32 path, file
hash/version, loaded module path, source/build hashes, raw API observations,
compiled bytes and partial failures are retained under the new owned `public/`
directory. Whole profiles, environments, SDK binaries and the original artifact
wrapper are excluded. Timing is API wall/own CPU, without overhead subtraction.

This is the hosted **functional** program; ordinary CMD program identity remains
unestablished. Its HLSL differs from owner `4fcf27…` by the generated texture-size
helper although all compiled stages match. Do not claim a matched platform speed
ratio, Godot's loaded compiler identity, whole-Main causation, a cold cache, a
startup pass or admission. Every result remains Experimental / Draft / HOLD.

Validation before publication: `python -B -m unittest discover -s
tools/admission_003/hosted_fxc -p test_calibrate.py -v`, provider policy and
`git diff --check`, then independent source review. One branch push may register
one supplemental run only after the technical lead approves the frozen source.
