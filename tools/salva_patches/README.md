# Salva 0.10.0 CyberSand experiment patch (2026-12-05)

Status: **experimental, local only, not shipped.** The repository's
godot-rapier runtime (`godot/addons/godot-rapier2d`, v0.35.2) is unchanged;
this patch is the reviewable source of a locally built experiment.

## Build (reproduce)

1. Clone appsinacup/godot-rapier-physics at tag `v0.35.2` (commit `172c66f`).
2. Copy the crates.io `salva2d-0.10.0` sources next to it as `salva2d/` and
   apply `salva2d-0.10.0-cybersand.patch` (`patch -p1` inside `salva2d/`).
3. Append to godot-rapier's `Cargo.toml`:
   `[patch.crates-io]` / `salva2d = { path = "../salva2d" }`.
4. `cargo build --release --features "single-dim2,serde-serialize,parallel,register-docs,api-4-7"`
   (the official Windows build's features) and install
   `target/release/godot_rapier.dll` as
   `addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll`
   in a **separate test copy** of the project.

## Changes

- **Serial boundary loops (always on; the main gain).** `update_boundary_contacts`
  and DFSPH `compute_boundary_volumes` launched one parallel iterator per
  boundary. godot-rapier registers one boundary per collider (1,600 on the
  brushed water-silly-adv2 canvas) while all boundaries together held about
  1,800 sample points, so launch overhead cost ~5 ms per Salva step. They now
  run serially (`SALVA_PAR_BOUNDARY=1` restores the original).
- **`SALVA_SKIP_MASKED=1`.** Boundaries whose collision groups no fluid can
  interact with (exact terrain behind the coarse boundary) are cleared without
  visiting particles (boundary update 1.13 -> 0.50 ms per step).
- **Tuning switches (no measurable effect at Workbench step sizes):**
  `SALVA_CFL`, `SALVA_MAX_SUBSTEPS` (Salva already runs 1 substep),
  `SALVA_DENSITY_ERROR`, `SALVA_PRESSURE_ITER`, `SALVA_DIVERGENCE_ITER`
  (pressure converges in a few iterations).
- **Profiling:** `SALVA_PROFILE=N` prints averaged per-phase wall-clock times
  every N steps to stderr. `SALVA_*` variables are read once per process.

## Measured

Windowed, packaged launch settings, brushed water-silly-adv2, 600 ticks, same
session (the owner's own Godot was also running; compare within the table):

| Size / steps | Official 0.35.2 | Patched + SKIP_MASKED | Change |
|---|---|---|---|
| 5 / 2 | 18.3 ms | 7.7 ms | -58% |
| 3 / 2 | 23.6 ms | 9.9 ms | -58% |
| 2 / 4 | 52.4 ms | 34.9 ms | -33% |

Per Salva step at size 5 (4 threads) before the fix: fluid kernels 0.4 ms,
boundary kernels 3.2 ms, boundary volumes 2.1 ms. After: 0.36, 0.45, 0.08 ms.
Thread count matters too: the kernel/density phase did not scale with Rayon
threads (oversubscribed by the native simulation's worker pool); 4 threads was
best for size 5 before the fix, every thread best for size 2.

## Adoption

Shipping it means replacing a pinned, LFS-tracked runtime with provenance
records. That is an owner decision; the clean route is to upstream the serial
boundary loop change to dimforge/salva and take a godot-rapier release with it.

## Follow-up work (2026-12-05)
Upstream-quality versions of these fixes, the engine-free benchmark and the godot-rapier side (builds, a plain-Godot benchmark, `Fluid2D` API and settings issues) are planned in two public forks:
- techrote/salvaformance: issue #10 (boundary performance, do first) and #11 (follow-ups).
- techrote/godot-rapier-physics-pixelmod: issue #11 (builds, benchmark, CyberSand adoption) and #12 (API and settings fixes).
