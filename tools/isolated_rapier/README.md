# Isolated Rapier and World owner on Windows

This headless experiment tests whether one complete CyberSand mechanical turn can advance independently of a consuming Godot process. It uses the existing [Rapier session](../../docs/architecture/rapier-owned-physics-sessions.md), [Workbench material interval](../../docs/architecture/workbench-mechanical-material.md) and pinned Windows player. No source or runtime files are changed in the evaluator.

## Run

Use a verified loose-file Windows evaluator with its matching `binding.json`. The output directory must be new. Run from the checkout in PowerShell with `$n` set to the assessment directory containing the binding.

```powershell
$b = Get-Content -LiteralPath "$n/binding.json" -Raw | ConvertFrom-Json
python -B tools/isolated_rapier/run.py $b.root "$n/isolated-proof" --pin-sha256 $b.pin
```

For a relocated extraction use its absolute path in place of `$b.root`. The supplied manifest hash must come from the trusted assessment. The runner verifies the selected project files, Godot executable and libraries while copying them into the new directory, adds only these two test scripts, and redirects profiles. It needs the evaluator's original Godot 4.7 editor executable for script mode. No extra Python packages are needed. Raw observations and status go to each arm's `console.log` and `result.json`. Use `identity.json` for engine, native, Rapier and harness identities and `comparisons.json` for equality and first differences. Per response, the runner allows 15 seconds for the direct and request/reply arms. Each paced client process has a 30 second limit.

## What this tests

- The child owns one native 512 × 256 World, two cellular workers, one inactive Rapier space and eight actual 19-cell ObjectShard bodies from the M5 synthesis fixture. Gravity, two signed impulses, floor impact and settlement span 150 native turns with four manually stepped Rapier segments each. The initial terrain tick is outside this count.
- The local control computes inputs inside the owner. The isolated arms send the same inputs via a one-request command pipe. All four segment responses and the actual World commit stay together on the owner's main thread. The ownership checks in `rapier_owned_session.gd` remain in force. No live bodies, RIDs or scene objects cross the boundary.
- The first four arms alternate local, isolated, isolated, local. Wrong epoch, duplicate, future and malformed commands after turn 48 must consume zero steps. All arms must match every accepted turn's binary64 pose and motion packet, body IDs, shard inventory digests and revisions, material counts and observed ticks. The final native material and colour planes must hash identically. The resulting evidence covers these fields, not internal solver caches.
- Two additional clients use Godot's pipe API. A GDScript thread sends at most one command at a time, targeting 60 turns/s independently of the host. A lock protects replacement of the last accepted, detached pose buffer. Each main-thread callback records a digest of what it saw. Each read must match its accepted packet exactly. A stale or invalid reply terminates the test. Host callback targets are 30 and 120 Hz. These are headless process callbacks.
- Timings exclude the first ten turns for service and round-trip distributions. The direct service timer measures `run_material_interval`. The Python request/reply residual also includes reader scheduling and serialization. Paced Godot round trips include both polling ends, simulation, capture and packet handling. The paced deadline count covers all turns. Performance observations are descriptive. No speed gate is inferred.

## Evidence and limits

On Main, 21 December 2026, `CyberSand-Assessments/Independent21/rapier/run2` used the 6e7a0a562311 Windows player, Godot 4.7 and the repaired 0.35.2 Rapier build. All six arms matched. The two Godot clients sustained 60.01 accepted turns/s over 149 intervals at 30.00 and 120.01 callbacks/s. The latter sampled the last completed packet 125 times while a request was in flight. Full Godot round-trip p95 measured 7.56 and 7.31 ms. A preliminary nonblocking pipe test stopped after one turn on a transient empty read. The test now polls for a bounded interval in that case.

The demonstration handles a small value packet with fixed inputs. It does not deliver a playable process boundary or measure presentation FPS. A live adapter would also need bounded immutable pixel patches, actor and terrain descriptors, command and edit fencing, replacement, failure recovery, and input-to-display latency checks. Keep a single owner per World and complete the four dependent segments before publishing. Do not move the current live Rapier space into the cellular pool or duplicate the World for a second simulation.
