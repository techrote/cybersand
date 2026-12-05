# SALVA-LIQUID-PERFORMANCE-RENAISSANCE-002 — measurement handoff

**Disposition: Draft / HOLD.** This apparatus is authored, not executed. It does not authenticate a portable runtime.

## Exact-source inputs

Baseline application head: `e9114e5572a51618534c1ee300a8d82f7ba44d1d` (#923). Candidate: the current frozen #938 head. Use separately built, source-matched native extension and selected Rapier/Godot engine for each checkout. Record commit/tree, engine and extension SHA-256, actual renderer, OS, CPU/GPU, window size, worker counts, VSync state and harness SHA-256. Reject LFS pointer-only runtimes. Never relabel a previous binary as a new native build.

Use the same `measure_workbench_salva_renaissance.gd` bytes in each project as a test-only overlay, with no modification of application source or native binary. The profile retains fixed completed intervals, renderer and framebuffer evidence, wall/native/whole-space solver and presentation observations, static memory, terrain count and install observations, initial/end particle populations and observed containment failures. It does not claim isolated fluid kernel time or continuous containment.

Example from the selected project root with a source-matched executable (PowerShell):

```powershell
$env:CYBERSAND_TEST_ARTIFACT_DIR = "C:\salva-eval\baseline-r8-detailed-4-A1"
& $Godot --path "$Project\godot" --rendering-method gl_compatibility --resolution 1920x1080 --audio-driver Dummy --script res://tests/measure_workbench_salva_renaissance.gd -- --profile-radius=8 --profile-boundary=4 --profile-segments=2 --profile-terrain=detailed --profile-extent=512 --profile-basin=512 --profile-intervals=600 --profile-horizon=fixed_intervals --salva-no-coupling --salva-no-calm-steps
```

Set `$Godot` and `$Project` explicitly for each run. Keep unique output folders. Run ABBA in fresh processes for each comparable policy and repeat the pair. Suggested matrix: radius 4/8/12/16, segments 4/2/1/1, simple/detailed floor, exact (0) and coarse (4) on both sources, 8-cell coarse optionally, adaptive (1) on candidate only. Default population targets approximately 65,536 nominal lattice cells at each radius; within a pair hold exact population, radius, segments, seed coordinates, fixture, horizon, and renderer constant. Do not compare reduced populations as a speedup. Preserve original failures and samples; do not average incomplete rows. Compare source-matched medians and tails of whole-space solver, boundary worker and install, CPU presentation, frame times, and whole-process memory from the existing resident-memory sampler where available.

The detailed synthetic floor is NOT the owner's adv2 canvas. The exact owner save and its hash must be supplied separately before an adv2 replay can be reported. Do not use the synthetic fixture as replacement owner evidence.

The new adaptive policy disables unjournaled automatic cell chemistry. Comparisons turn automatic coupling and adaptive calm steps off on both sources for attribution; run a separate full-feature cohort later. Fixed-region hybrid journal, dynamic hard edits, physical floor/wall leakage and large-fall behaviour need independent real-engine controls. No native Water default, solver law or production programme is changed.
