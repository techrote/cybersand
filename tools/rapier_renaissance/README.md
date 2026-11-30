# RAPIER-RENAISSANCE-R02 apparatus

This directory is research-only. It does not change CyberSand persistence contracts or dependency locks.

The Godot fixture lives at:

godot/tools/rapier_renaissance/state_semantics_fixture.gd

The Python runner launches it in fresh Godot processes and compares lossless f64 body-state traces.

## Current Windows example

From the repository root:

    python tools/rapier_renaissance/run_r02_state_semantics.py ^
      --godot C:\Godot_v4.7-stable_win64_console.exe ^
      --suite ^
      --out artifacts\rapier-r02\current

Use a source-matched executable path if the console binary differs.

## Prospective v0.36.1 example

Run the same source tree against an isolated source-matched Godot Rapier v0.36.1 build. Do not replace production dependency locks merely to run the research.

For v0.36.1, repeat with:

    --rapier-threads 1
    --rapier-threads 2
    --rapier-threads 4

and one run with the default worker count.

Godot Rapier v0.35.2 does not honor GODOT_RAPIER_NUM_THREADS; its worker count is chosen from the machine performance-core count.

## Outputs

Each scenario writes:

- StateManager Rust bincode snapshot;
- StateManager JSON snapshot;
- StateManager GodotBase64 snapshot;
- CYSD1-like body projection JSON;
- same-process comparison report;
- fresh-process restore reports;
- suite summary with exact mismatch step and maximum numerical delta.

The fixture records body transform basis/origin, linear velocity, angular velocity and sleeping as f64 bytes, using the same lossless encoding style as the existing coupling-lockstep witness.

## Interpretation

A mismatch is not automatically a failure.

- Same exact backend/build StateManager continuation: investigate any bit mismatch.
- Body projection reconstruction: classify numerical and mechanical differences.
- Rapier 0.35 to 0.36: do not require bitwise equality.
- Cross-platform: require bitwise equality only for specifically qualified deterministic fixtures.

## Not covered by the generic micro-fixture

The generic fixture does not fake CyberSand native Water or ObjectShard. Use r02_matrix.json to run those against their real source-matched apparatus.

## Important upstream limitations under test

- Godot Rapier StateManager import loses the custom separation-ray query dispatcher because Rapier skips that field in serde.
- StateManager shape add/remove is explicitly incomplete.
- v0.36 snapshot format is not compatible with v0.35.
- StateManager PhysicsObjects does not include the separate Salva fluids pipeline.
