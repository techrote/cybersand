# OBJECTSHARD-SHARED-WEDGE-001 evidence record (2026-12-17/18)

Dated evidence for the [guide](../../operations/objectshard-shared-wedge-001.md).
No merge, workflow dispatch, runtime publication or default change.

## Identity

- Donor and base: `fa5f84c54e383583e2367158f58a26efcf91bcda` (`claude/objectshard-reciprocal-support`,
  unchanged). Branch `claude/objectshard-shared-wedge`.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed (not a release build), one build
  at a time with two jobs. Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux `e2be5d38…`,
  headless, one World worker on the Tower and four on the Press. Godot runs went two or three
  at a time, so step costs include contention. Matched runs with identical hashes still
  differ by up to about 25%.
- Linux extensions, all built from source, none committed:

  | Build | SHA-256 |
  | --- | --- |
  | Instrumented donor, `sw1` | `134756cd5d458551fcee1963b6f9ea27f7ab8cf4f327360c6d490f24a6aa9773` |
  | First candidate, `sw2`; plain/Deliver/w-runs | `4b17d95a1b27b47377db5b5a3c92c22ff618acc8a899265070776fe2ef643f71` |
  | Final, `sw3` | `cd0b69aba6db83c790d10ddb89bf19a7f5cb86b0d223a67767fce1b611026fb0` |
  | Donor | `5b799bf3fe50d75f0d24ddc5e709cfddc54b9ddac99c373ef5a15bb6053065d4` |
  | Base `887209e2` | `ae467e83727b13c4ff006faf1fd4d23bf08f81146a81d931f66e68f3380a0702` |

## Reproduction

```sh
# imported Godot project (Linux); CYBERSAND_WEDGE_OUT=<file> for the JSON witness
godot --headless --path godot --script res://tests/probe_object_shard_shared_wedge.gd -- \
  '{"segments":8,"jam":1,"mode":2,"pair":1,"steps":300,"track":[],
    "perturb":[{"step":200,"body":2,"impulse":[735,-1225],"torque":0}]}'
godot --headless --path godot --script res://tests/probe_object_shard_shared_wedge_press.gd -- \
  --wake --support-mode=2 --shared-wedge=1
```

- `jam`: 0 Off, 1 Arrest, 2 Bounce.
- `mode`: support reaction 0 off, 2 Deliver.
- `pair`: shared wedge 0 off, 1 on.
- `perturb` applies the gameplay impulse command, the same one as Workbench "pulse".
- Every step records arrests, new support records, all full bodies and compacts, and the
  candidate counters.
- [runs.json](runs.json) holds per-step arrests and costs for every run, sampled
  body/compact traces (every tenth step, steps 80–110 and 196–232 in full), the first
  support rows, the cycle witness rows, the kicks, a 900-step run and the Press lines.

## Cycle witness: previous Deliver, Arrest, 8 segments (`sw1`, hash `298ca4c8802a0e48`)

- **Divergence and onset.**
  - First divergence from plain is at step 84 (tick 86), the first delivered impact:
    compact 0 → body 2, `J` 1837.7 against a one-sided 5734.9, body 2 Δv (−16.3, +33.8)
    cells/s and +11.8 rad/s.
  - From step 101, every step has 16 arrests (187 of 199 steps).
- **The pair.**
  - Compact slot 0 sits at (184.59, 162.10), rotation 0.590. It is arrested against body 2
    (mass 49, at (181.36, 170.10), rotation 0.752) through carrier (184,172): one member,
    direction +y, normal (−0.56, 0.83).
  - Body 2 is arrested against compact 0 through carrier (183,172): one member, direction
    −y, normal (0.68, −0.73).
- **Outcomes in the cycle.**
  - `support_arrested` 3,067, `separating` 25, delivered and published 6, reverted 6 in
    total.
  - The compact submits a gravity-only (0, 0.32) cells/s each call. Body 2 submits about
    (0.12, 0.06) cells/s with 0.04 rad/s.
- **Motion.**
  - The compact pose is identical from step 150 through step 899.
  - Body 2 turns from 0.615 to 0.752 rad and moves +1.5 cells over steps 101–299, then
    0.752 to 0.755 by step 899, still at 15.8–16 arrests per step.
- **Kick at step 200** (`[735,−1225]`, about (15, −25) cells/s).
  - Deliver Arrest 8 and Deliver Bounce 8: World hash identical to the unkicked run, so
    the impulse is erased.
  - Plain Arrest 8 moves body 2 by 2.5 cells.
  - Plain Bounce 8 moves body 2 by 13.6 cells, and arrests per step fall from 8 to 0.

## Native controls

| Suite | Result |
| --- | --- |
| `test_object_shard_coordinator`, adds `m5_shared_wedge_excitation` | 564,931 checks, 0 failures |
| `test_object_shard_contact` | 81,540 checks, 0 failures |

`m5_shared_wedge_excitation` covers:

- **Off.** Every persistent arrest is full rest.
- **On, gravity-scale increments.** Identical full rest, never excited.
- **On, a sliding kick into Wall.** It keeps an inelastic normal stop with bounded
  friction, (16, −27.4) cells/s and 9.1 rad/s, at energy 14,400 → 5,102.
- **Decay.** The kept speed then shrinks by at most 0.8× per call, from 33.7 to 24.7,
  19.8 and 15.8, and rests after 19 calls without gaining energy.

## Matched Godot comparison (300 steps)

Per-run results:
- `p` plain, `d` previous Deliver, `c` candidate (Deliver + shared wedge, `sw3`), `w` shared
  wedge without Deliver.
- "Late" is arrests per step over the last 50 steps.
- "Motion" is the summed body displacement over steps 100–300.

| Run | Arrests | Late | p50 / p95 µs | First divergence | Hash | Motion |
| --- | ---: | ---: | --- | ---: | --- | ---: |
| p Arrest 2 | 5 | 0 | 6912 / 9922 | – | `43817f9d56d90a65` | 1.75 |
| d Arrest 2 | 5 | 0 | 7139 / 10304 | – | same | 1.75 |
| c Arrest 2 | 5 | 0 | 8845 / 12445 | – | same | 1.75 |
| p Bounce 2 | 3 | 0 | 7748 / 10364 | – | `6bd6212bcb49a66d` | 2.11 |
| d Bounce 2 | 3 | 0 | 7938 / 10468 | – | same | 2.11 |
| c Bounce 2 | 3 | 0 | 9043 / 12684 | – | same | 2.11 |
| p Arrest 4 | 466 | 4 | 12052 / 19445 | – | `93a80219190482de` | 45.30 |
| d Arrest 4 | 656 | 4 | 15382 / 21189 | 84 | `eaca7d4cf0ad36c4` | 5.03 |
| c Arrest 4 | 6 | 0 | 12645 / 18099 | 84 | `ec2b3428fd5b3a85` | 48.88 |
| p Bounce 4 | 811 | 4 | 13783 / 21521 | – | `ed6f24e9e2158a3a` | 3.22 |
| d Bounce 4 | 27 | 0 | 10184 / 16992 | 84 | `8692dcb2513c21c0` | 4.57 |
| c Bounce 4 | 18 | 0 | 11286 / 17147 | 84 | `862c46ba7b35aa59` | 4.74 |
| p Arrest 8 | 72 | 0 | 14497 / 21011 | – | `cfb927571be3af30` | 8.76 |
| d Arrest 8 | 3269 | 16 | 24038 / 28802 | 84 | `298ca4c8802a0e48` | 2.65 |
| c Arrest 8 | 3118 | 16 | 28260 / 39286 | 84 | `c6babb1d899a57d4` | 3.12 |
| p Bounce 8 | 1629 | 8 | 22232 / 26037 | – | `69986542770011ce` | 0.49 |
| d Bounce 8 | 3273 | 16 | 24069 / 28285 | 84 | `417de8e1940825ee` | 1.36 |
| c Bounce 8 | 1530 | 8 | 26326 / 37143 | 84 | `6e1dd7546bf4cad6` | 5.97 |

Candidate counters:

| Run | Excitations | Retained | Compositions | Energy refusals |
| --- | ---: | ---: | ---: | ---: |
| c Arrest 8 | 9 | 14 | 2,982 | 0 |
| c Bounce 8 | 8 | 44 | 2 | 0 |
| c Bounce 4 | 0 | 0 | 1 | 0 |

- No support row gained energy in any run.
- The shared wedge without Deliver (`w`) is identical to plain at 2 and 4 segments, and at
  Bounce 8. At Arrest 8 it differs, with 94 arrests (`fcaf550d75dc3bf7`).

**Parity.**
- Jam Off with the candidate on is World-hash identical to the base: 83 / 85 / 84,
  `ade6679006bc5951`, `338f92fb5da9b474` and `76b3bed79b4477ce`.
- The final rebuild reproduces exactly:
  - plain Arrest 8 and Bounce 4;
  - Deliver Arrest 8, Bounce 4 and Bounce 8 (the donor hashes);
  - shared wedge alone at Arrest 8.

**Candidate eight-segment Arrest at rest.**
- Body 2 sits at (184.371, 171.554), rotation 1.0879, and the compact at (184.80, 162.596),
  both identical at steps 150, 200, 250 and 299.
- The published velocities stay near (−0.04, 0.07) and (0.04, −0.02) cells/s: a small
  bounded residue with no displacement.

## Kicks at step 200 (body 2, `[735,−1225]`)

| Run | Arrests per step (180–200 / 201–230 / 260+) | Body 2 moved over steps 200→230 |
| --- | --- | ---: |
| Plain Arrest 8 (`sw1`) | 0 / 0 / 0 | 2.54 |
| Plain Bounce 8 (`sw1`) | 8 / 0 / 0 | 13.56 |
| Deliver Arrest 8 (`sw1`) | 16 / 16 / 16 | 0, hash unchanged |
| Deliver Bounce 8 (`sw1`) | 16 / 16 / 16 | 0, hash unchanged |
| Candidate Arrest 8 | 16 / 3.1 / 9.8 | 6.89 |
| Candidate Bounce 8 | 8.1 / 3.8 / 8.0 | 4.37 |
| Candidate Arrest 4 | 0 / 0.1 / 0 | 3.97 |
| Candidate Bounce 4 | 0 / 0 / 0 | 4.23 |
| Wedge only, Arrest 8 | 0 / 0 / 0 | 13.21 |
| Wedge only, Bounce 8 | 8 / 0 / 0 | 13.56 |
| Deliver Arrest 4 (`sw1`) | 4 / 3.5 / 4 | 1.47 |
| Deliver Bounce 4 (`sw1`) | 0 / 0 / 0 | 4.53 |

Support-moved controls kicked body 10 with `[1485,−1485]` (`sw1`):

| Run | Body 10 moved | Arrests per step |
| --- | ---: | --- |
| Plain Arrest 4 | 1.54 | unchanged |
| Plain Bounce 8 | 0.20 | 8 → 6.7 → 8 |
| Deliver Arrest 4 | 0.004 | unchanged |

The compact rests on body 10 in Deliver Arrest 4. Body 10 barely moves there, consistent
with the same persistent-arrest erasure seen in the Deliver pair.

## Rubble Press (`sw3`)

- `--wake`, `--wake --bounce` and `--compact`, with Deliver plus the candidate, the
  candidate alone, or off, all print `PRESS PASS`.
- Stage hashes are identical across modes (`1bdd604dad72493d`, `1639248355eaa186`,
  `c213142a77742d02`; compact `9616c491ca148da7`, `b55f61a82f459098`, `d21307435d30fdbd`).
- No candidate counter fires.

## Godot regressions (`sw3`, defaults)

- `test_object_shard_held_frame`: `M5_HELD_FRAME 85`.
- `test_object_shard_m5_loaded_support`, `test_object_shard_grazing_continuity`
  (`c062ceabb2b463af`) and `test_object_shard_compact_capacity`: all pass.
- `test_object_shard_lever_holds` reports the base's existing `pivot_rubble` failure,
  unchanged.

## Adverse results and gaps

- **Eight-segment cost is worse than plain.**
  - p50 rises 95% for Arrest and 18% for Bounce, and p95 rises 40–90%.
  - The candidate settles the pair but keeps one arrest per resting body per substep.
- **The first candidate (`sw2`) left the pair as a deadlock.**
  - The kick on Deliver Bounce 8 was still erased.
  - Composition never fired, because the reaction was classified `support_arrested`
    before it reached composition.
  - Fixed in `sw3` by admitting a support at persistent rest.
- **Composition has no native fixture.**
  - It is covered only by Godot evidence: 2,985 compositions, no energy refusals, and
    per-row energy checks.
  - Native coverage is the excitation, decay and rest rules.
- **Asymmetric and rotating supports.**
  - These appear in Godot: body 2 is tilted at 0.75–1.16 rad, contacts are off-centre and
    reactions carry spin.
  - Natively they are covered by the donor's off-centre test.
- Linux only; Windows and Web, and 2-worker or 8-worker World settings, were not run. There
  is no Workbench control.
