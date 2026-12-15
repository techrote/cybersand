# FRAGMENT-CONTACT-004 evidence record (2026-12-15)

Dated evidence for the [guide](../../operations/fragment-contact-004.md). This record
grants no merge, Ready status, publication or default change. Raw traces and logs are
kept outside the checkout, in the investigator's WSL `fragment-004` directory. The
owner's original files in `CyberSand-Assessments/Consolidation-001/timber-337` were
read only and left unchanged.

## Identities

| Item | Value |
|---|---|
| Base | #1025 head `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`, tree `67d958b9c47ca6cece075af281172de5f9bdcb05` |
| Owner evaluator | `55f6c7661ceb6ae067ce319c4639cc7dbdf3bb0e`; `git diff --stat` against the base is empty for `native/`, `godot/native_extension/` and the mechanical scripts |
| Linux native runtime | `ec1e363b20fd59717c7d8d0c17031f8d9bded7a9d703336c2e34fd95d442bd50` (committed; unchanged) |
| Rapier Linux library | `e2be5d38…` (committed; unchanged) |
| Godot | 4.7-stable official, Linux, headless |
| Host | WSL2 Ubuntu 24.04; `taskset` CPU subsets; at most two Godot processes at once |

## Reproduction

The owner's `diagnostic_timber_337.gd` (sha256 prefix `9b3505`) ran unchanged in
Step mode. It held at 337 intervals / 1,348 segments with
`native_commit_native_material_motion_refused`, matching the owner's
`summary.json`. A tracing subclass recorded every body's pose, velocity, sleep
state, shapes, space membership and direct-state contacts per interval, plus
terrain instance and revision. Parameterized copies (target intervals, workers,
segments) were generated from the original by text substitution. The original
is preserved.

## Files

- `route-summary.json`: the owner-route matrix (workers 1/4, segments 1/2/4/8,
  Step and Play, base and candidate), body 15's per-interval trace on base and
  candidate, the fresh-drop matrix, the regression-test records (base, candidate,
  1,200-interval settlement), CPU timings, broad-suite and original-exact
  comparisons and the Tower observation.
- `body15-motion.svg`: body 15's cell bottom against interval for base and
  candidate. Squares mark intervals with a floor contact.

## Commands

| Run | Command (inside the base or candidate tree) | Timeout |
|---|---|---|
| Owner route | `godot --headless --path godot --script res://tests/diag_timber_337.gd -- --timber-mode=step\|play` with `TIMBER_TARGET`, `TIMBER_WORKERS`, `TIMBER_SEGMENTS` | 900 s |
| Regression | `--script res://tests/test_timber_acid_fragment_contact.gd -- [--timber-mode=play] [--timber-intervals=1200]` | 900–1,200 s |
| Activation | `--script res://tests/test_material_activation_sleep_contact.gd` (about 100 s) | 900 s |
| Broad suites | every `test_object_shard_*`, `test_mechanical_*`, `test_cumulative_mechanical_*`, `test_workbench_mechanical_*`, owner M5 playthrough tower/footing/acid/recut and recut support | 420 s each |
| Original exact | 16 ordinals × full/compact/debris with `CYBERSAND_M5_ORIGINAL_INPUT` from `tools/ci/m5_original_context.population`, `-- --rapier-production-owned` | 300 s each |
| CPU | `/usr/bin/time` on the owner route to interval 330, alternating base/candidate ×3 | 600 s |

## Gaps

- Linux only. No Windows TITAN RTX replay, hosted CI or runtime publication.
- The broad suites ran without CI case arguments. Only the three original-exact lanes need them; those were sampled separately (48 of 1,215 cases).
- The native NotResident motion diagnostic is still unpopulated. The owner-side witness covers the gap in GDScript.
- The 1-segment `translation_limit` hold and the Tower hold at tick 85 are unchanged and remain open.
