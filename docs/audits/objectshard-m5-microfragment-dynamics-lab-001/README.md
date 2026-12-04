# OBJECTSHARD-M5-MICROFRAGMENT-DYNAMICS-LAB-001

**MICROFRAGMENT LAB PARTIAL — TARGETED ENGINEERING REQUIRED. Draft/HOLD.**

## Source custody

Working branch starts at exactly `b009820be21c2fa82f9e87bf47b659f0f3f3a478` (#886 application).
All specified source/runtime commit identities resolve through GitHub. The donor
branch is one runtime-publication commit ahead, with the frozen application as
its merge base. Published runtime `d52688eb2e49079019db66ac81abf7cedc80ed3e`,
tree `0cb9dc8aa289dc51f4b165befa50271ebd5ad1c8` as reported by #886; the hosted
reference job verifies it independently. Cumulative compatibility identities
`9c80df0d4db2a2ce9b74885b5ee097030e82531f` and
`8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8` resolve; no cumulative integration attempted.
Reviewed PR summaries #797, #851, #852, #850, #863, #886, #856, #854, #857, #858
and #510; inspected actual frozen ObjectShard header, owner and native fixture
source, consumer-adapter contract, interval/population report, and
[canonical M5 handover](https://github.com/techrote/cybersand/blob/5b24b77d59fca3893a20defb04e50022a4dd036a/docs/audits/objectshard-m4-reliability-20261128/m5-handover.md).
#510 deliberately transformed RedBrick into Sand/Rust; this lab does not import
that policy. Existing native storage, material laws, save, renderer, ownership,
coherent-body and terrain budgets are untouched.

Direct Git checkout/network and Godot are unavailable locally. GitHub API
publication is available; local compiler is GCC 14.2.0 on x86_64 Linux, Intel
Xeon Platinum 8573C (five exposed logical CPUs). No pinned full native build,
Godot or owner Windows execution took place locally.

## Evidence and decisions

| Donor | Scope | Disposition |
| --- | --- | --- |
| development001 | finite authored wall, discrete candidates | retained development only; finite barrier and overlap oracle were inadequate |
| lab.cpp, candidate002 | cell-square compound vs bounding rectangle; synthetic terrain, fragment pairs | 207/720 thin-wall PASS, 513 FAIL including 171 full crossings; all 40 population profiles custody/activity controls pass, physical fidelity INCONCLUSIVE |
| swept_plane.cpp, candidate003 | exact convex directional support and analytic time-of-impact for infinite plane; bounding proxy control | 720/720 limited plane PASS; not general CCD |
| reference_owned.gd | actual native World/full rigid reference apparatus; 25 cases, 1/8/16 bodies | authored from frozen APIs, NOT_RUN at local handover; hosted result separate |
| selected-backend pooled/batched roster | no production-owner patch | NOT_RUN |

Candidate002 optimized uses 60 intervals per population, 1/4 segments; all 720
wall cases use 30 intervals and 1/2/4/8/16 segments. Structural unit mass, cell
intrinsic inertia 1/6, local COM derived from occupied cell centres. The
reference fixture uses production friction .78 and zero restitution, whereas
standalone uses .35 and .15 above the velocity threshold. The reference
apparatus is not a matched trajectory comparator yet. It records actual
native origin and COM rather than silently treating them as equal.

For 4,096 4-cell L fragments, four segments:
- Cell exact: 983,040 updates; 345,280 candidate pairs, 3,870,464 SAT tests,
  6,016 resolved fragment-pair contacts; p50/p95/worst 8.551/14.380/15.093 ms.
- Bounding proxy: same updates; 287,360 candidate pairs, 273,600 SAT tests,
  156,288 resolved pair contacts; p50/p95/worst 6.823/9.470/10.317 ms.
- Persistent vector/record capacity accounting only 1,769,472 bytes each;
  transient bucket allocations, process RSS and rendering not included.
- Every population sample observes all fragments moving (speed or angular
  threshold 1e-6); no sleeping. Paired sparse population, not dense rubble.
  No full floor escape at sampled interval boundaries. At most one deepest
  contact per body/terrain and per pair per substep, **not a complete manifold**.
  Broad phase is rebuilt each segment; pairs created by correction may wait
  until next segment. These are limitations, not hidden caps.
- Proxy resolves ~26x pair contacts for the 4,096/4 case: unacceptable as a
  fidelity-equivalent replacement without a new contact error envelope.
  Timing is single-run exploratory; host tails retained, including a 70.273 ms
  worst 1,024/1 exact interval. Not matched native throughput.

Candidate003 resolves first plane contact from exact corner trajectories
partitioned at analytic derivative roots. Hull has 4–5 vertices in tested
fixtures. Hull support agrees with all material corners at 3,072 sampled
directions, and four analytic root controls pass. 720/720 registered cases
complete; max sampled intrusion 1.7763568394e-15 cell, max cumulative
separation correction 1.8e-8 cell, max positive relative energy gain zero,
max events/segment 18; zero refusal. At most 64 events/segment and 8*pi
angular span allowed. A refusal retains explicit incomplete status (local
fixture rolls its pose back to interval start; not native rollback).
Independent finite sampling is not a continuous oracle for arbitrary shapes.
In 135/360 matched hull/box comparisons final pose differs; 75/360 event
counts differ. Exact support is the preferred *plane* donor; no hull-only
general concave collision selection. Discrete high-speed candidate remains
failed; the original selected backend 38/50 physical CCD result is unchanged.

ASan+UBSan (leak detection enabled) completed 720 discrete wall cases and
40 shortened 6-interval populations; discrete wall receipts exactly match
optimized. Swept-plane full matrix and analytic controls completed with
ASan+UBSan; raw receipts byte-identical to optimized. Sanitizer times are
not performance comparisons. No independent specialist or owner acceptance.

## Reproduce

From the repository root:
```sh
p=tools/objectshard_m5/microfragment_dynamics
g++ -std=c++17 -O3 -Wall -Wextra -Wpedantic -Werror "$p/lab.cpp" -o /tmp/m5-lab
g++ -std=c++17 -O3 -Wall -Wextra -Wpedantic -Werror "$p/swept_plane.cpp" -o /tmp/m5-plane
/tmp/m5-lab 60 > /tmp/discrete.csv
/tmp/m5-plane > /tmp/sweep.csv
python3 "$p/reduce.py" /tmp/discrete.csv /tmp/sweep.csv /tmp/register.json
```
The independent reducer validates the complete case matrix, unique stable IDs,
column counts and dispositions; population custody/activity evidence is
explicitly INCONCLUSIVE physically. See criteria.md and sweep-criteria.md
(pre-execution local registrations); source and receipt blob/SHA256 bindings
are in evidence-manifest.json. Raw development001 source and CSV remain
immutable. The hosted job produces fresh source/tree and platform receipts.

## Integration handover

Recommended next experiment: preserve selected backend and owner interval;
first measure a batched selected-backend roster reference at 1–256 bodies
outside existing ObjectShard admission limits, with equal contact scope.
Compare native exact occupied-cell geometry with coalesced exact rectangles,
cached support hull, and geometry-revision-bound spatial buckets.
Use swept support only where the geometric boundary is demonstrably a plane.
General finite cell/edge/vertex collision needs a swept broad phase and
contact manifolds; dynamic pair collision needs reciprocal CCD and angular
momentum accounting. Positional correction in candidate002 is not an
angular momentum-conserving impulse. Do not hide failure behind clamp,
subdivision, sleep or rendering interpolation. Preserve M4 16/16384/65536/
512/1024/32768 limits and the selected backend correction. Neither
candidate is admitted to actual World, chemistry, native materials or Rapier.

Transition sibling owns transaction authority. Proposed value seam (NOT
implemented): reserve_destination(source world/session/id/generation, geometry
revision, exact payload digest, quantity, completed frontier); admit_exact
(lease, payload including role/state/temperature/schedule, COM-local geometry,
completed pose/motion); refuse_without_debit(reason, stale/capacity witness);
advance(accepted owner interval, bounded segments); publish_completed
(immutable per-id, revision, pose serial, payload digest); prepare_retirement
(destination reservation, source digest, exact motion); acknowledge_release
(authoritative destination-credit receipt). No experimental solver may debit
World, overwrite existing Rapier poses, or retire inventory itself. The
reference lab is fixture-local custody only; generation fields are scaffolding,
not implemented fences. Define world/fragment interaction and equal-opposite
response before admitting mixed representations. Preserve parent motion at
actual COM with both momentum components and angular momentum oracle.

### Remaining gates
- Actual matched full-rigid/batched selected-backend comparison (different
  friction, trajectory and scope in prepared reference apparatus).
- Actual mixed native World terrain/full body/lightweight fragment specimen,
  native debris destination, admitted chemistry, occupancy generations,
  protected edits, sleep/wake, real lifecycle/capacity/refusal, save/recovery.
- Contact-rich dense rubble, explicit allocation and RSS telemetry, native
  workers 1/2/4/6, full segment/population matrix, Windows owner evaluator.
- Independent scientific review and portable Windows physical acceptance.
- Do not infer a size threshold or change production runtime/default.

### Write set
Only tools/objectshard_m5/microfragment_dynamics/, this audit directory and the
single opt-in branch-scoped qualification workflow. No changes to native,
Godot production, runtime, main, sibling lanes or donor branches.
