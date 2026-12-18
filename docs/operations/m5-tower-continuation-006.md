---
title: Fragmentation Tower jam response (M5-TOWER-CONTINUATION-006)
status: Current
document-kind: guide
scope: Why the ObjectShard M5 Fragmentation Tower holds at native tick 83-85, the opt-in Jam response (proven-support contact arrest with cascade, grain arrest, bounded discretization admissions), the unchanged reference, controls, measured results, adverse cases and remaining limits
canonical-for: [m5-tower-continuation-006, tower-jam-response, contact-arrest]
last-reviewed: 2026-12-17
related-documents: [owner-playthrough-m5.md, ../audits/m5-tower-continuation-006/README.md]
---

# Fragmentation Tower jam response (M5-TOWER-CONTINUATION-006)

**Draft/HOLD, opt-in, corrected after admission review.** The base is the published combined
`be51b82d939682c38842fb4282a94ace60223802` (#1037); the branch was kept on this base. The
**Jam response** setting defaults to Off. With Off, the Tower reproduces the base's World
hashes. Native, debris-lane, extension and GDScript sources change. No binary is published
and no Workbench Split file is touched.

Evidence: [M5-TOWER-CONTINUATION-006 record](../audits/m5-tower-continuation-006/README.md).
It retains both the pre-correction evidence and the correction.

## Exact settlement shortcuts (default on)

Native finite peer motion predicts an immediately adjacent, uncommitted
grain directly below a grain moving down within its column. Only a successful
dependency reorder skips the sweep. Other paths retain the full sweep.
Peer chains can reuse validation after pruning within a watched preparation
while the hard revision and mutation frontier match. Masks are checked for
each member. A deferred attempt resumes with full checks. Neither shortcut
puts material to sleep or changes the owner response contract.

The native qualification control selects either shortcut before admission.
The Workshop uses both. Diagnostics expose cumulative `settle_predicted`
and `settle_chain_reused` in `debris_stats`. Sleep remains independently
selectable and initially disabled.

Prediction also reuses an unchanged waiting edge during preparation.
The uncommitted graph starts empty. Every edge change still checks for
a path back to the waiting piece. Committing a piece removes it from
that graph. Repeating an existing edge therefore needs no cycle walk.
The scheduler still checks the peer, swaps positions and commits in the
original order. This saves repeated scans even though dependency visits
remain high. `settle_edge_reused` counts those avoided checks. Disabling
prediction in the native differential control restores the full walk.

### Adjacent dependency walk

With both settlement shortcuts enabled, a successful adjacent prediction
marks that edge for the rest of preparation. An edge change clears its mark.
The proposal and live source are fixed until commitment. While the stored
mutation frontier and hard revision remain trusted, the scheduler follows
these marked edges without reconstructing a proposal or looking up the
same claim again. No World writes or owner callbacks occur inside the walk.
Each visit rechecks the peer mask and commitment and performs the original
swap. A changed dependency, new interval or deferred preparation cannot
reuse the old proof. `settle_adjacent_visits` counts visits through this path.

Local WSL test on 409e81e77e31ac27b0a5d3e80f23146c33b07953 plus this
change on 17 December 2026. The native World probe passed 2,476,435
checks under a 240 s limit. The 4,096-carrier scripted support trace matched
across one and four workers and all four combinations of shortcuts.
An uninstrumented 16,384-grain fixed shelf, four segments, one worker,
24 warmup and 32 measured steps, sleep off, gave ABBA medians of
55.60 / 41.68 / 41.92 / 57.28 ms (A is the base). These local harnesses
linked reused simulation objects while the lane was rebuilt. Other tests
were active on the host. Treat these as preliminary timings only.

Rebuilt Linux extension SHA-256
dd6538931f6094688338adee5084419405b754ff7b6958845c279e21ace3d553
with the same [late recut setup](../audits/m5-grazing-continuity-001/README.md).
Four-worker Tower cuts at 1169 (four segments) and 695 (two segments)
matched the base World hashes every interval through 2,200 steps for
both initial source sets, 180 s limit per process. Windows checks pending.

### Dependency validation evidence, 17 December 2026

Base 08645f629162f1afb1097e2129d95464939d403c with this lane and owner
qualification delta. WSL2 Linux x86-64, GCC 13, C++20 -O3 -DNDEBUG,
no local timeout. Run world_renaissance_probe.cpp with the ObjectShard
objects. All 2,473,906 checks passed including activation controls.
The external fixed_shelf_smoke.cpp at ffdcc42f72 (side 64, one repetition)
matched eight traces between builds across both shortcuts and one/four
requested workers. Traces include motion, World hashes and selected
ordered owner fields, 5,632 commits per run. The timed one-worker awake
arm with both shortcuts went from 10.33 to 6.73 ms median.

An earlier scratch variant with unconditional unchanged-edge reuse
and no diagnostic increment measured 121.95/124.39 ms control versus
46.51/45.16 ms candidate on side 128, one worker, four segments, sleep
off, both shortcuts on, 24 warmup and 32 measured intervals in ABBA
order. These scripted native shelf timings do not measure gameplay FPS.

### Earlier qualification

On 16 December 2026 the WSL2 Linux x86-64 GCC 13.3 -O2 native
`world_renaissance_probe.cpp` at 7291f2bd69 plus this integration delta
passed 2,473,898 checks. The four-grain column compares per-step motion,
World hash, sleep and owner counts across four arms with sleep off and on,
including a terrain edit. Earlier Godot 4.7 / Rapier 0.35.2 headless testing
on a2df60d7 plus the isolated exact patch retained Tower holds at ticks 928
and 1423 for late cuts 693 and 701. These shortcuts do not resolve them.

## Debris sleep (experimental, off by default)

In Destruction Workshop, toggle **Debris sleep** beside Jam response. The
setting applies to native ballistic debris and stays selected when replacing
a scene within the workshop. Turn it off to wake all remaining sleeping
grains. A refused change leaves the checkbox at its previous value. Switching
off does not restore velocity already discarded.

Use it for large piles on fixed structures. **With Sleeping weight
Weightless (default), sleeping rubble stops loading its support.** The
optional Carried (wake) and Carried (rest) choices keep its weight and moment
on the supporting body; see
[Sleeping weight](objectshard-sleep-load-001.md). For counterweights, floating platforms, machinery or subtle
movement, leave sleep off. At interval start, a support moving faster than 0.5 cell/s or rotating
faster than 0.01 rad/s wakes the pile even when the occupied cells remain
the same. Slower motion without local raster changes can go unnoticed. This approximation changes trajectories and is
independent of Jam response.

The session passes the setting to the native World between segments. After
12 quiet interval counts in one cell, a live grain resting on an owner mask
or another sleeper may sleep. Its World cell and motion claim remain owned.
The lane clears velocity and its velocity residual, recording the removed
components. A bottom-up support check before motion and after completion
propagates wakes from changed support, nearby material or mask changes and
impulses. Scratch space is reserved by lane capacity and height. Inspect
`debris_stats` for `debris_sleep`, `asleep_now`, `sleeps`, `wakes`,
`sleep_drop_x` and `sleep_drop_y15`. The last two accumulate signed x and
vertical lattice velocity removed at entry, without a reciprocal impulse.

On 16 December 2026 the isolated Linux build on main a2df60d7 plus this
sleep change passed 46 headless Godot 4.7 checks in
`res://tests/test_object_shard_m5_tower_jam_response.gd` (175 s limit,
extension SHA-256 `51f0b84e481520de7046aec1254a6c6da871e811321f59f4f1eb5ed3b46064e6`).
An earlier test compared decimal counter strings to integers and stopped
early despite returning zero. The corrected assertions convert the counters.
A separate one-worker WSL native lab with 16,384 grains on an immovable
test shelf measured 69.83 ms off and 4.55 ms on for motion, tick and finish
combined (median of three alternating run medians, intervals 300–399).
13,312 grains slept. In a 4,096-grain split test at interval 400, withdrawing
one shelf woke 1,808 grains, leaving 1,472 asleep on the other shelf.
These exploratory numbers exclude rendering and dynamic Rapier coupling.
No desktop speed or loaded-support accuracy claim follows from them.

The subsequent motion guard on 16 December passed the same 46 checks
(extension SHA-256 `64167b56d423bb772ebfb26c5fc4385de44e2ed03d157e0d202655e8156f4431`).
The initial zero tolerance kept all grains awake on the Tower due to small
residual velocities. The native owner-contact control now exercises unchanged
occupancy with a moving support, continued movement, rest and withdrawal.
The WSL native Renaissance probe passed 2,472,534 checks. A split-shelf lab
marked one mask moving at interval 300 without changing any cells. All 1,824
sleepers on it woke and the 1,472 on the separate support stayed asleep.
The fixed-shelf timing above predates this guard.

## Rotating grazing contacts

On 17 December 2026 the strict coordinator increased the per-rectangle
advancement limit from 128 to 512 for changing angles only. Translation
keeps 128. The shared relocation probe budget still covers every probe,
including refinement. Jam Off still requires a nonpositive sampled gap.
No new tolerance, owner, work queue, storage, setting or recovery action
is involved. Existing successes follow the same path. A previously
exhausted sweep can now find contact or expose a later refusal.

The following table describes the historical short route. Retesting it
with this change gave a destination refusal at tick 83 with two segments,
at 85 with four and at 84 with eight. See the [late recut controls](../audits/m5-grazing-continuity-001/README.md)
for the different route where additional advancement restores progress.

## What holds and why

Route: Destruction Workshop > Fragmentation Tower > cut source 2 and release compact, then
cut source 6 and release native.

| Segments | Off hold | First refusal | Cause |
|---|---|---|---|
| 1 | 83 | `claim_already_penetrated` | A RedBrick grain lies 0.19 px inside full body 2's starting pose. |
| 2 | 83 | `contact_sweep_budget` | A grazing sweep exhausts 128 conservative-advancement steps (gap 6×10⁻⁹ px). |
| 4, 8, 16 | 85, 84, 83 | `contact_chain_destination_unavailable` | A falling compact body wedges grains against full body 2; every admissible chain direction ends at that body. |

Each such refusal carries a `chain` diagnostic in its motion diagnostic: per direction, the
stop reason, margin and member count, plus `chain_support_proven` and an 11×11 occupancy map.

## Jam response (opt-in)

**Controls.**
- Destruction Workshop > settings > **Jam response**:
  - **Off** (default, the reference);
  - **Arrest** (restitution 0);
  - **Bounce** (restitution 0.35).
- Scripts: `ObjectShardOwnedSession.set_contact_arrest(enabled, restitution)`.
- Native: `object_shard_set_contact_arrest`, `Coordinator::set_contact_arrest`.

Changes are refused unless the owner is at a segment boundary. The Godot owner refuses while it
is stepping, dispatching, prepared or awaiting native. Native code refuses in Prepared or
Constraint, while a reciprocal response is pending, and during a compact cohort dispatch.

**Behaviour with the option on.**

1. **Proven support only.** An owner is arrested only when its contact chain is refused and
   support is *proven*: at least one admissible push direction ended at
   - the resident edge,
   - immutable or foreign rigid occupancy,
   - solid native matter, or
   - a member destination inside rigid occupancy;

   and every other admissible direction ended likewise, or cannot separate the contact even at
   the law's 8-cell reach.

   None of these prove support, and each keeps the explicit refusal:
   - chain capacity (64 members);
   - another plan's reservation;
   - an unmovable, stale or unknown claim;
   - powder, liquid or gas;
   - a short reach, or an exhausted run;
   - velocity-lattice refusals (`contact_quantization_*`).
2. **Contact arrest.** The owner is accepted at its exact previous accepted pose. It receives a
   finite contact impulse at the grain, with the chosen restitution and Coulomb friction (μ 0.6).
   - Velocities are rounded toward zero until the stored kinetic energy of that owner does not
     exceed its submitted energy.
   - An owner arrested again in the next accepted call is brought to rest.
   - The whole cohort is then planned again under the unchanged rules.
3. **No induced rigid overlap.** After every arrest, each arrested owner's rewound shapes are
   compared, as exact oriented rectangles, with every other full and compact owner. An overlap
   deeper than both the submitted and previous configurations by more than 1/64 cell counts as
   created by the rewind. The other owner is then cascade-arrested against the arrested one.
   This is limited to 4 owners per segment; beyond that the whole cohort refuses before commit
   (`contact_arrest_overlap_capacity` / `_induced_overlap`), with poses, compact observations and
   masks restored. Resting bodies in the backend already overlap by about 0.05 cell; the 1/64
   slack absorbs the few 10⁻⁴ cell a rewind adds to that.
4. **Exact restore.**
   - **Full bodies:** the Godot owner restores the transform it recorded before the step.
   - **Compact bodies:** native code records each live compact's exact transform and
     observation serial at segment prepare. It also seeds that frontier on original and
     microfragment installation and on split children, and clears it on slot release.

   The origin must match exactly and the rotation basis within 1×10⁻⁵, the backend's binary32
   re-derivation. Acknowledgement goes through the existing response protocol
   (`native_motion_response_required`, `pose_rewind: true`).
5. **Grains in the native tick.** A grain may stop in its last clear cell instead of refusing,
   via the lane's ordinary static-hit response, with no owner impulse. This applies in two cases:
   - its sweep meets two different owners at the same instant;
   - its reciprocal impulse would gain energy on the lattice.
6. **Bounded discretization admissions.** All of the following work is charged to the shared
   relocation probe budget:
   - **Grazing sweep:** advancement may continue to 1,024 steps (strict rotation 512, translation 128). If it still
     exhausts within 0.05 cell, contact is placed at its proven-separated frontier.
   - **Embedded grain:** a grain embedded ≤ 0.5 cell in a starting pose is a time-zero contact
     that the ordinary chain must still eject.
   - **Squeeze reach:** a supported chain may use the law's 8-cell translation cap.
   - **Reorder:** a contact blocked only by a reservation may be planned first, with 2 full
     replans at most.

## Four-segment continuation (16 December 2026)

At tick 89 the first two equal-mass grains share an exact axial half step.
The original five whole-chain rounding choices missed a valid response.
With Arrest or Bounce enabled, only after those choices fail with an energy
refusal, try one additional encoding. Split each even run of identical axial
half steps between the two nearest integers in chain order, separating the
leading grains from the trailing grains. This preserves each split run's axial
sum. Round the transverse component to nearest. Check capacity, every suffix
impulse, body tension and stored energy again. Failure preserves the original
refusal. Off keeps the original five choices. The candidate adds one bounded
pass over at most 64 grains and changes no support or ownership rules.

In the Linux Godot 4.7 headless comparison against #1045 (108 paired cases,
150 intervals), only the four-segment zero-gap Arrest and Bounce routes
changed. Both continued past tick 89 and completed the sample. This establishes
continued stepping. Repeated arrests can still cost time at apparent rest.
The following earlier measurements describe the pre-split implementation.

## Windows integration (15 December 2026)

In the measured Tower route try **Mechanical segments** 2 and **Jam response** Bounce
for faster play, or 8 for both responses. The default 4 still stops. Other cuts can
produce different outcomes. Changing segments also changes the motion integration.

On Windows, 2-segment Arrest held at tick 108 with six arrests and
`contact_chain_destination_unavailable`, including a fresh repeat. Linux completed.
The cause of this difference is unknown. Both modes reached tick 361 at 8 and 16
segments. See the [integration measurements](../audits/m5-tower-continuation-006/README.md#integrated-windows-control).

## Measured results (Linux, 360 continuation intervals per run)

The committed probe `godot/tests/probe_object_shard_m5_tower_jam.gd`, run by
`tools/m5_tower_continuation/run_matrix.py`, gives:

| Segments | Off | Arrest | Bounce |
|---|---|---|---|
| 1 | hold 83 | hold 83, reservation (`contact_chain_destination_unavailable`, support unproven) | hold 83, same |
| 2 | hold 83 | **361**, 507 arrests, p50 7.4 / p99 11.1 ms | **361**, 8 arrests, 5.6 / 10.4 ms |
| 4 | hold 85 | hold 89, `contact_quantization_adds_energy` | hold 89, same |
| 8 | hold 84 | **361**, 4,248 arrests, 22.0 / 30.1 ms | **361**, 2,057 arrests, 19.0 / 24.5 ms |
| 16 | hold 83 | **361**, 2,605 arrests, 24.6 / 42.1 ms | **361**, 119 arrests, 19.2 / 34.3 ms |

What these runs measured:
- **Reference prefix.** Every opt-in run has the same World physical-state hash as Off at every
  interval before Off's hold (82–84 intervals).
- **Determinism.** 1 vs 4 native workers, and a repeat 1-worker run, give identical
  per-interval World hash traces and final hashes for all 15 combinations.
- **Settlement.** Completed runs end with full-body kinetic energy (translational plus
  rotational, Rapier bodies only, compact bodies excluded) ≤ 1.84 over their last 10 intervals.
- **Timing scope.** Interval wall time is the synchronous interval step, with three processes on
  separate CPU sets (2-5, 6-9, 10-11 on a 12-CPU host). It is not a frame-rate claim and not comparable across machines.

## Adverse evidence and limits

- **4 segments (both modes): tick 89, `contact_quantization_adds_energy`.** A chain push exists,
  but the five original choices missed the split described above. The refusal alone
  provides no evidence of support.
- **1 segment (both modes): tick 83.** The single admissible direction is blocked by another
  chain's reservation, even after reordering (4 replans also fail). The smallest next fix is
  joint planning of the two conflicting chains.
- **Earlier build (`e37351f6`).** It arrested on capacity and lattice refusals and did not check
  induced overlap; both independent reproducers were accepted. Its "all five segment counts
  complete" result does not hold for the corrected code. The Windows evaluation of that build
  does not cover the changed code.
- **Momentum.** It is not conserved locally for arrests, grain arrests or absorbs; the supported
  jam absorbs it. The energy guard is per arrested owner. Whole-scene energy is not asserted
  beyond the settlement measurement above.
- **Cost.** A body resting on a proven jam is re-arrested each segment; those intervals cost more.
- **Not run:** Windows/MSVC, GUI and hosted CI. Mirrored layouts are not in the gallery.

## Protected source changes

- **Native core.**
  - `object_shard_coordinator.{hpp,cpp}`: chain trace, support proof, arrest and cascade,
    overlap closure, reorder, admissions, metrics.
  - `object_shard_native_contact.hpp`: sweep iteration cap, skin, embedded contact, all charged
    to the probe budget.
- **Debris lane.** `tools/objectshard_m5/native_debris/world_lane.hpp` and `owner_contact.hpp`:
  tie arrest and absorb.
- **Extension.**
  - `mechanical_native_interval.inc`, `object_shard_m5_adapter.inc`,
    `object_shard_m5_native_boundary.inc`;
  - the split commit, split and retirement includes (frontier seeding);
  - `cyber_object_shard_m5_state.hpp`, `cyber_native_cell_world.{hpp,cpp}`,
    `cyber_object_shard_lab.cpp`.
- **GDScript.** `object_shard_owned_session.gd`, `mechanical_interval_session.gd`,
  `object_shard_m5_destruction_lab.gd`.
- **Tests and probes.**
  - `native/tests/test_object_shard_contact_arrest.inc`
  - `godot/tests/test_object_shard_m5_tower_jam_response.gd`
  - `godot/tests/probe_object_shard_m5_tower_jam.gd`
  - `tools/m5_tower_continuation/run_matrix.py`

## M5 Tower impulse continuation

With arrest disabled, a single native carrier whose nearest encoded velocity fails reciprocal energy admission may try the four corners of the same velocity cell. Each candidate uses the original mass, centre, normal and contact point, a recomputed reciprocal body impulse and torque, and the existing energy and capacity checks. The accepted receipt reports velocity_corner and the boundary counts lifetime_corner_contacts. No additional carrier is allocated. With arrest enabled the previous absorption route remains available.

For at most 64 live grains the bounded peer sweep may use up to 32 correction passes before the final read-only conflict check. Larger populations retain 16. The peer_extra_passes count includes checks beyond pass index 16. An unresolved conflict still holds.

On 17 December 2026 the Linux Godot 4.7 headless run of res://tests/test_object_shard_held_frame.gd with script argument --pulse used the local changes over 4eb10472db (extension SHA-256 8dc7110674d29b84d5eb9fa50882a6d96b1659fbdd398856bff0882161b0b670). The Tower shelf removals at 319 and 713, compact recut of 6 and right push at 2144 reached 2200 within the 180 second limit. Both counters fired. The earlier energy hold at 2148 and corner-only sweep hold at 2183 remain adverse controls. The short route still held at 85. Other routes and platforms require independent checks.

### Combined contact checks on 17 December 2026

Local integration over b4628bef8a adds a bound on the incoming velocity before integer conversion in the final split fallback. The native contact test (GCC C++20 -O2, Linux) passed 1,529 checks including 100,000 generated cases with 86,600 unchanged acceptances and 13,400 fallback acceptances. These generated cases do not estimate an in-game success rate.

Godot 4.7 Linux headless with extension 3207d1315f2bcc77748214dc1ea812277373bdd1b170b8b60cc51e397f669112 ran the impulse and short routes above and res://tests/probe_object_shard_dense_contact.gd with route levers and 2, 4 and 8 segments (180 second limit each). The pulse reached 2200, the short route held at 85 and the levers ran from 121 to 321. This covers the combined adjacent walk, chain splitting, single-carrier corners and small-pile projection. It does not establish general jam resolution.

## Shallow Tower contact experiment

The experimental shallow start rule uses the deepest starting overlap among all shapes of the candidate owner. A positive depth up to 1/256 cell can enter ordinary time-zero contact resolution with Jam off. This is a bounded approximation. It neither admits a separated gap as a contact nor authorizes a jam arrest. Closing, clearance, dependency, energy, custody and work limits still apply. Jam retains its separate half-cell bound. The existing contact_embed_admissions_total includes both modes.

On 17 December 2026 Linux Godot 4.7 headless, Jam off, four workers, four segments, the Tower cuts at 702 held at 737 with both two and four sources on 19494ef7b4. A diagnostic build measured two start depths of 0.000243507749426275 and 0.002801374608193741 cells in each route. The uninstrumented solution 4da1f4388a (extension SHA-256 67bb40a3f6fb6c794e4b29902524159220795d9c1828bbf06a9c06ac4bb785d1) passed res://tests/test_object_shard_grazing_continuity.gd with --shallow and --shallow-all, two admissions each, and the six existing cases with none (180 seconds per case). All reached 2,200 completed steps without arrest. The GCC C++20 -O2 coordinator test passed 563,794 checks under a 300 second limit. The threshold is a gameplay choice. These observations do not establish the origin of the overlap or general stability.
