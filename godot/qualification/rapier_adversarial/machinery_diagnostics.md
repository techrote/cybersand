# Machinery contact-observation diagnostics

**Research / Draft-HOLD.** These additive specimens separate physical impact,
reported contact points, callback dispatch and actual integration. They make no
scheduler, ownership, persistence or production-integration decision. The
[original machinery fixtures and signatures](machinery.md) remain unchanged,
including the 32-body contact-observation failure and its two invalid controls.

The main finding is specific: the pinned backend can transfer momentum correctly
while reporting no contact points. The translated two-body reduction identifies a
strict, post-solve reporting predicate at its floating-point boundary. A different
high-speed reduction can report a point without transferring momentum. A contact
count alone therefore substantiates neither impact nor its absence.

## Files and scope

| File | Purpose |
| --- | --- |
| [machinery_diagnostics.gd](machinery_diagnostics.gd) | Minimal node-backed `World2D` probe; actual server state, direct contact points, narrow-phase pair impulses, callback observations and optional internal-state exports. |
| [machinery_diagnostics.py](machinery_diagnostics.py) | Registered deterministic cases, exact runtime admission, isolated project staging, process supervision, receipt reader and fixed physical checks. |
| [machinery_diagnostics_test.py](machinery_diagnostics_test.py) | Reader rejection tests, strict-control tests and optional re-evaluation of retained engine receipts. |

Each case starts a separate process and a minimal project using the selected
checkout's Rapier extension. `--target-root` records that checkout's Git identity
and selects its registered runtime bytes. **It does not load either the candidate
direct or owned architecture adapter.** Use the [main laboratory
runner](../../../tools/ci/run_rapier_adversarial.py) and [operations
guide](../../../docs/operations/rapier-adversarial-lab.md) for those qualifications.
These probes provide backend and observer evidence against which architecture
results can be interpreted.

## Reproduction and admission

Use Python 3.10 or later and Godot
`4.7.stable.official.5b4e0cb0f`. The driver admits these registered x86_64 runtimes:

| Artifact | SHA256 |
| --- | --- |
| Linux Godot executable | `f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75` |
| Linux Rapier `.so` | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Windows Rapier `.dll` | `b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7` |

The addon source is
[`172c66f5a88bf1164c2b8cf2d775ed889edefd75`](https://github.com/appsinacup/godot-rapier-physics/tree/172c66f5a88bf1164c2b8cf2d775ed889edefd75),
v0.35.2, using Rapier2D 0.35.1 and the repository's registered cooperative BVH join
patch. This report does not attribute these observations to that patch.

Linux, from the laboratory checkout:

```bash
python3 godot/qualification/rapier_adversarial/machinery_diagnostics.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --target-root /absolute/path/to/candidate-checkout \
  --suite all \
  --output /absolute/path/to/new-results/machinery-linux
```

Windows PowerShell, with paths and the executable hash supplied by the verified
pinned toolchain installation:

```powershell
python "$LabRoot/godot/qualification/rapier_adversarial/machinery_diagnostics.py" `
  --godot "$Godot" --godot-sha256 "$VerifiedGodotSha256" `
  --target-root "$CandidateRoot" --suite all `
  --output "$Results/machinery-windows"
```

The existing runtime lock supplies the Linux archive identity; it does not pin a
Windows executable hash. Windows therefore requires the independently verified
executable SHA256 and records its caller-supplied provenance. The exact version
and registered DLL hash remain mandatory. The Linux executable pin cannot be
overridden. Windows launch plumbing has reader coverage; **this specialist's
recorded engine runs are Linux only**. A hosted Windows run must retain its own
identity and raw results before anyone claims Windows validation.

`--suite controls` runs the six clean positive/control pairs. `--suite smoke`
includes the retained translated contact failure. `--suite all` includes physical
and observation failures and is expected to return exit code 1 on the measured
runtime. Exit 0 means every registered expectation in that invocation matched;
exit 1 preserves a completed result with an unmet expectation; exit 2 indicates
an apparatus/admission error. Each case's process log and evaluation further
distinguish runtime errors from physical failures. Preserve outputs with an
unconditional artifact-upload step when using CI.

Select exact cases using comma-separated `--cases`; repeat using `--repeat 2`
through `--repeat 5`. Output directories must be new. Temporary minimal projects
are removed after execution; completed receipts, exports and logs are written
directly into the selected output directory. Do not use an expendable temporary
directory as the only copy of completed evidence.

Reader tests, including retained actual-engine evidence:

```bash
python3 godot/qualification/rapier_adversarial/machinery_diagnostics_test.py -v \
  --campaign /absolute/path/to/results/machinery-linux
```

## Physical and observation requirements

The driver writes `registration.json` before execution. It does not inherit or
retune the main laboratory's performance policy. These small diagnostics have
binary physical/observer outcomes; they establish no DEGRADED performance band.

| Requirement | Fixed envelope |
| --- | --- |
| Integration | 120 observations at nominal `dt = 1/60`; actual manual calls recorded separately from engine frames and callbacks. |
| First projectile motion | At least half of `min(initial_v / 60, initial surface separation)`. |
| Impact transfer | Target speed gain and projectile speed loss each reach at least half of the ideal inelastic-transfer reference. |
| Momentum | Maximum whole-window vector error at most `max(0.01, 1e-5 × initial momentum magnitude)`. |
| Translational energy | Increase at most `max(0.01, 1e-5 × initial translational energy)`. |
| Isolated known impulse | Immediate delta-v error at most `1e-4` against `impulse / mass`. |
| Ground support | Actual drop at least 30; final center at most 0.6 below the nominal resting center; final vertical speed at most 1. |
| Required contact visibility | At least one reported target contact point in every pair. Physical-transfer success does not waive this requirement. |
| Callback witness | Exactly one pre-teardown callback per body per actual manual integration. This diagnoses callback multiplicity; callbacks never supply the semantic-step counter. |
| Internal-state capture | Every requested step produces the declared file and matching SHA256. Metadata without retained bytes fails. |

The reader rejects process errors, non-finite or malformed states, missing or
duplicated observations, changed configuration, unknown contact owners,
over-capacity point lists, incorrect semantic counts, unbalanced lifetime and
missing requested captures. Physical trace hashes include positions, velocities,
angles, mass, mode and sleep state; they deliberately exclude contact-reporting
fields. They are same-runtime trace comparisons, not cross-platform determinism
guarantees.

Every hostile control requires **all** registered failure codes and no unrelated
ones. A matching negative retains raw `outcome: FAIL` and receives disposition
`CONTROL_DETECTED`. An unmatched success is `CONTROL_MISSED`; partial, unrelated
or process failures are `CONTROL_INVALID`. This preserves the distinction between
detecting a fault and qualifying a clean paired control.

| Hostile control | Required failure code(s) |
| --- | --- |
| Contact reporting disabled | `MD_CONTACT_NOT_VISIBLE` |
| Collision layers/masks disabled | `MD_IMPACT_TRANSFER_MISSING` |
| All integration calls suppressed | `MD_FIRST_ADVANCE_MISSING`, `MD_IMPACT_TRANSFER_MISSING` |
| Isolated impulse omitted | `MD_ISOLATED_IMPULSE_RESPONSE` |
| Support floor omitted | `MD_GROUND_SUPPORT_MISSING` |
| Two flushes per integration | `MD_CALLBACK_MULTIPLICITY` |

## Translation reduction and the reporting boundary

The default impact uses a mass-4 box, a mass-0.25 circle, initial projectile speed
180 and separation 45. It has zero gravity, damping, restitution and friction.
Both placements first transfer momentum at completed step 13. Their initial total
momentum is 45; the ideal common velocity is approximately 10.5882353.

| Observation | Target x = 64 | Target x = 224 |
| --- | ---: | ---: |
| Target velocity immediately after first transfer | 10.5881805419922 | 10.5882358551025 |
| Projectile velocity immediately after first transfer | 10.5890960693359 | 10.5882339477539 |
| Target point samples across 120 observations | 40 | 0 |
| Maximum independent narrow-phase target impulse | 42.352725982666 | 42.3529434204102 |
| Physical-impact requirement | PASS | PASS |
| Required contact visibility | PASS | FAIL |

The addon dispatches point reports after stepping and applies a second contact
filter in
[`physics_world.rs`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs).
For effective cached contact distance `d`, relative normal velocity `v_n`,
reporting allowance `a`, length unit `L` and timestep `dt`, its predicate is:

```text
keep = (d < a * L) or (d + v_n * dt < a * L)
```

Both comparisons are strict. The captured step-13 backend manifold has cached
distance **2.0**, normal `[-1, 0]`, a solver contact and a nonzero solver impulse at
both placements. The registered default allowance 0.02 and length unit 100 place
that distance on the boundary. The filter uses the bodies' updated velocities;
the solver has already responded to the contact.

At x = 64 the projectile remains approximately 0.000916 faster after the solve,
so the velocity clause admits the point until the velocities converge. At x = 224
it is approximately 0.00000191 slower, and neither strict clause admits it. Across
all 108 post-transfer observations at each default placement, the sign of the
closing velocity predicts contact visibility with zero disagreements. This
source-grounded boundary explanation is supported by actual exported solver
state, not just a correlation between final positions.

A matched diagnostic changes only the configured report allowance. Allowance
0.01999 produces zero point samples at both placements; 0.02 produces 40 and 0;
0.02000001 produces 108 at both. The complete physical trace hash at each placement
is unchanged across these matched observations. This is an observer experiment,
not a proposed production setting or an adjustment to the original contact
requirement.

Other treatments narrow the scope:

| Treatment | Measured result |
| --- | --- |
| Report cap 1, 4 or 64 | Same 40/0 split. Cap 0 suppresses the visible x = 64 reports while retaining its physical trace. |
| Force threshold 1 or `1e12` | x = 64 reports fall to one or zero samples, respectively, without changing its physical trace. |
| Box/box | 80/0 point samples; the split persists. |
| Circle/circle | 107/107 samples; shape pair matters. |
| Circle target / box projectile | 40/0 samples. |
| Manual step/flush order and frequency | The translated visibility gap persists. Automatic stepping also gives 40/0, with its own frame-based observation cadence. |
| Direct-state readback versus functioning force callback | Both expose the same point-visibility gap. |
| Contact depth threshold | Unsupported treatment in the pinned public 2D API; the addon virtual setter is a no-op and getter returns zero. Receipts explicitly mark it unsupported. |

The pair-impulse query reads narrow-phase impulses independently of the reported
point list. It is corroborating backend evidence, not a second physics engine.
Velocity exchange, momentum, trajectory and that impulse together substantiate
impact in this reduction.

## Callback order, sleep and CCD assumptions

Registering the force callback before the first direct-state creation produces
zero callback observations in this reduction. Registering it after the initial
snapshot produces 120 callbacks per body before cleanup. The exact addon
[`RapierBody` implementation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs)
builds callback arguments from an existing direct state; later direct-state
creation does not rebuild that argument array. This supports a registration-order
dependency. Neither ordering changes the physical trace or cures the contact
reporting boundary.

The [`space flush implementation`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space.rs)
dispatches callbacks. Two flushes per integration produce 240 pre-teardown
callbacks per body for 120 actual integrations. The paired multiplicity control
detects exactly its registered fault. The receipt also retains final callback
totals including the cleanup flush; those totals are deliberately separate from
the pre-teardown witness.

Heavy-target and low-speed cases expose an assumption in the whole-window
momentum requirement: sleeping eventually zeros velocity. The original six such
FAILs remain retained. Matched cases that disable sleep pass the same unchanged
conservation threshold. These results identify a sleep-policy interaction after
successful impact; they do not establish a missing collision.

At speeds 1000 and 12000, both dynamic participants with CCD enabled can fail to
transfer momentum. At speed 1000, a reported point can still appear. Matched cases
with projectile CCD enabled and target CCD disabled transfer momentum under the
same physical checks. The [flight diagnostics](flight_diagnostics.md) trace this
to Rapier2D 0.35.1's CCD tier policy, which excludes bullet/bullet pairs. The addon
also maps the requested Godot CCD modes to a Boolean backend flag. These cases
must not be summarized as proof that a contact point means impact, or as a general
failure to set the CCD flag.

## Retained evidence and validation

The specialist's evidence root is
`/workspace/scratch/df9aef6ba063/evidence/machinery-followup`. Each campaign retains
its own source copies, runtime/source identity, registration, case plan, raw
requests, receipts, process logs, process results and evaluations. Internal state
exports are retained beside the relevant receipts. Old outcomes are never
rewritten after apparatus improvements.

| Campaign | Cases | Recorded result and interpretation |
| --- | ---: | --- |
| `v1-smoke` | 7 | Four FAIL and three invalid controls: parser failure caused by an unavailable depth-threshold method. No physical conclusion. |
| `v2-smoke` | 7 | Three PASS, one contact-visibility FAIL, three clean detected controls. |
| `v3-report-boundary` | 12 | Twelve physical PASS; contact-report treatments preserve the physical traces. |
| `v4-controls` | 10 | Five positive PASS and five clean detected controls. |
| `v5-forensics` | 91 | 81 PASS and 10 FAIL: six whole-window sleep/conservation cases and four high-speed transfer cases. |
| `v6-sleep-ccd-reduction` | 10 | Ten matched-treatment PASS; earlier FAILs remain unchanged. |
| `v7-state-callback` | 10 | Recorded physical PASS; four intended export cases captured no internal files because JSON float/int membership was mishandled. These are not valid internal-state-capture evidence. |
| `v8-state-callback` | 6 | Four export apparatus FAILs from an incorrect enum argument, one callback positive PASS, one clean duplicate-flush control. |
| `v9-state-export` | 4 | Four PASS, all five requested internal captures per case present. These establish the solver-manifold evidence above. |
| `v10-portable-freeze` | 17 | Ten PASS, one retained translated-contact FAIL and six clean detected controls. Four export cases include verified retained file hashes. Runner exit 1 correctly preserves the positive failure. |

Selected immutable campaign identities (`identity.json` SHA256):

| Campaign | Identity SHA256 |
| --- | --- |
| `v4-controls` | `c606d68e0015a74739908657c55afd84c15eb224d4926a1db9901262b61d3004` |
| `v5-forensics` | `37642374c2c98647ae366febc9620ff1f7954466ef27084d7ea66dbee109c704` |
| `v9-state-export` | `2bfc9a92e92bf7b080450f07984935984586c256984c7b9086f4c5b2be30fa23` |
| `v10-portable-freeze` | `2b878eb76afb9946fde5c86b204a4c04b640bed68d20096fe420d68653209e5d` |

The v9 default x = 64 raw receipt SHA256 is
`282d2133f3cca35d4a925e6b7b171ba919fea0e089c1905db16f9e7fda739550`;
the default x = 224 receipt is
`5ef81eb65aac428b6b0fbff6b6fa217427a6d623fff1da5bef616e53caa4d685`.
Their physical trace hashes are respectively
`eeacb79a311be57cc3188be74bc4f64686da90ca7e1ab543f3d5397c67c0b2dd`
and `777cc079d250733f1c446adf4c2255c553fee7f598b4ebeb4eb4e2cb244b3301`.
The corresponding allowance-treatment receipts preserve those same physical
hashes while their reported contact lists differ.

The reader suite has 26 tests, including actual re-evaluation of 132 retained
engine receipts from v4, v5, v6, v9 and v10. Its validation log and source hashes
are retained in `v10-reader-validation`. Synthetic analytic records test reader
behavior only; they are never substituted for physical engine runs. The final
probe and driver source hashes are also recorded in each campaign's
`identity.json`; these source copies distinguish earlier apparatus revisions
from the final reader.

Frozen source identities used by v10 and its reader validation:

| Source | SHA256 |
| --- | --- |
| `machinery_diagnostics.gd` | `65d689b930f06689cc8acbf7b18b0ef7041df9bfcb8b911dbdee5d20141e7ecc` |
| `machinery_diagnostics.py` | `ae249bcc0b5b1daa330163e116a4141900d5e050923e4472c315ad6d58051567` |
| `machinery_diagnostics_test.py` | `efa3b238225489c1646ad46841ef4479b2d7cd6f04771097217deaf57742eeb5` |

The probes perform extensive readback and optional serialization. Their elapsed
process time is diagnostic overhead, not a production step-latency benchmark.
They establish no memory envelope, native-allocation census, graphical validation,
exact replay guarantee, Windows engine result or candidate-ownership acceptance.
The main laboratory retains those distinct qualification responsibilities.
