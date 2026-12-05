# Codex handover: Salva performance and the godot-rapier pixelmod forks

Two public forks owned by techrote, with **four issues in total**. Each issue is a complete plan: goal, evidence, approach and acceptance criteria per part. Read the issue fully before starting it.

| Order | Issue | What |
|---|---|---|
| 1 | **techrote/salvaformance#10** | Boundary performance: engine-free benchmark, opt-in phase profiling, the two fixes, upstream draft |
| 2 | **techrote/godot-rapier-physics-pixelmod#11** | Reproducible addon builds (v0.35.2 and main) with the patched Salva, plain-Godot tilemap benchmark, boundary-registration measurement, CyberSand adoption notes |
| any time | **techrote/godot-rapier-physics-pixelmod#12** | `Fluid2D` API and settings fixes (point API, collision groups, fluid thread control, tuning), then upstream drafts |
| after 1 | **techrote/salvaformance#11** | Follow-ups: thread scaling, next hotspots, and a `pixelmod` experiment branch |

- salvaformance is a fork of dimforge/salva (master = 0.11.0).
- godot-rapier-physics-pixelmod is a fork of appsinacup/godot-rapier-physics (main uses salva 0.11 and rapier 0.36).

The closed issues in both repositories are the earlier fine-grained version of the same plan, kept for reference only.

## Context in one paragraph
The owner's 2D pixel engine (CyberSand) uses Salva particle liquids through godot-rapier v0.35.2 (salva 0.10.0). Its levels have many small colliders, and godot-rapier registers one Salva boundary per collider (1,600 in the reference scene). Salva launches one Rayon parallel iterator per boundary in two loops (`update_boundary_contacts`, `compute_boundary_volumes`), and that launch overhead cost about 5 ms per fluid step. A local patch that runs those loops serially, and skips boundaries no fluid can interact with, cut the physics step from **18.3 to 7.7 ms** at particle radius 5. The job: prove it engine-free, make upstream-quality fixes, build the addon with them, then fix the `Fluid2D` API surprises and look for the next hotspots.

## Reference material
- Experimental patch against salva 0.10.0 (environment-variable switches and profiling hacks; **do not upstream as is**): CyberSand repository, branch `claude/salva-core-big-particles` (draft PR techrote/cybersand#923), file `tools/salva_patches/salva2d-0.10.0-cybersand.patch` and its `README.md`. The README has the build recipe and every measurement.
- CyberSand architecture notes on the Salva integration: same branch, `docs/architecture/workbench-salva.md`, from "Coarse liquid boundary" onwards.
- Official Windows build features (verified): `single-dim2,serde-serialize,parallel,register-docs,api-4-7`, MSVC toolchain.

## Rules
- Measure before and after every change. Record machine, thread count, scenario and numbers in the issue (as a comment) and in `docs/perf/` of the fork. Headless Godot is about 2.5× slower than windowed for fluids, so measure Godot scenes windowed.
- Upstream-bound branches: minimal diffs, no environment-variable switches, no behaviour change beyond float tolerance, dim2 and dim3, `parallel` on and off, `cargo fmt`, `cargo clippy -D warnings`.
- Experimental or emergent behaviour (tiny-particle clip-through, huge-particle globules, wave breaking, short kernel reach) goes on the `pixelmod` branch with `docs/pixelmod.md`. The owner values these as toggles. Never put them in upstream PRs.
- **Do not post to dimforge or appsinacup repositories, or open PRs there.** Write the drafts in the issues, and the owner approves them.
- Prefer working through a whole issue in one run. Only open a new issue for a finding that truly needs separate work.
- Disk space on the owner's machine is tight. Release builds of godot-rapier need several GB of `target/`. Clean old targets.
- These repositories are public. Keep personal data, local paths and private links out of commits, issues and comments.

## Definition of done for this handover
- salvaformance#10 complete with benchmarks and the upstream draft.
- pixelmod#11 complete, with a Windows DLL artifact plus sha256 for CyberSand to try.
- pixelmod#12 and salvaformance#11 progressed or updated with a clear next step.
