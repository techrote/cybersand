# Native debris Renaissance implementation and qualification boundary

Date: 2026-12-05. Disposition: Experimental / Draft/HOLD.

This successor starts from the actual #917 H implementation and its audit-only
publication 3925554479c106c06c17ac695cdb4c014e7c1755. Historical H results remain
bound to executed source 6c008c411beb9fbfb0fd8546f30850e2c7cecbdf; they do not
qualify the changes described here.

## Material authority and continuing motion

The existing native World remains the only native material owner. The existing
Coordinator already installs one bounded mutation journal. Two read-only World
accessors now expose that journal's actual global and coordinate write witnesses.
The witness includes a watch generation, journal incarnation and revision.
Watch generation increments when the Coordinator attaches a new watch, so a
destroyed/recreated Coordinator in the same World cannot authenticate an older
motion claim using coincidentally equal coordinates, payload and revision.

The sparse debris lane associates each claim with its actual coordinate witness.
Unrelated later native credits and managed edits retain earlier claim identity,
position and velocity. An actual payload or temperature ABA invalidates the old
claim even if its final tuple matches. A changed or protected claimed coordinate
loses its motion claim and retains its material in the World. Relocation refreshes
the claim from the actual destination write witness.

The before_managed_edit method admits only the completed exclusive-owner boundary
and, when claims are active, an available real journal. It does not grant material
write or transfer authority. The reconcile_owner_mutations method observes
subsequent actual writes and republishes the surviving cohort. Native adoption
performs the same reconciliation before adding new claims. The original
before_external_edit method remains an explicit complete motion-revocation control.

The lane owns no second World, material registry or Cell field. Persistent Cell
storage is unchanged. New sparse witness storage is accounted as a lower bound
alongside existing motion vectors and hash-table buckets; allocator/node
overhead is not included in that lower bound.

## Failure and time semantics

One lane interval consists of native motion preparation, the owner's one existing
World tick, and completed publication. The lane never introduces a second native
tick or mechanical clock. A changed World, lost/replaced watched source or
missed native frontier invalidates the old motion authority.

Independent review found that a replaced watch after an actual native tick must
return a failed lane completion even though the tick already completed. The
successor preserves the actual tick and counters, marks the lane held, revokes
the obsolete claims and returns failure. It does not invent rollback. An added
native control exercises this boundary. Foreign-thread mutation calls refuse
before reading or modifying owner state.

Unwatched standalone donor Worlds retain the historical coarse hard-surface
revision fence. They do not acquire simultaneous-edit qualification from the
integrated journal path. Native worker journal effects currently use
conservative dirty rectangles; chemistry may therefore invalidate a local
untouched claim in the same affected rectangle. Exact serial owner edits and
destination credits have per-coordinate witnesses. This change does not claim
perfect motion retention across every native chemical workload.

## Declared material and capacity domain

The integrated moving destination adds ambient, zero-state Wood (7) and
SteelPlate (62) to RedBrick (43). This is a separately selected moving-native
domain. The historical stationary reference and compact destination retain
their own narrower material eligibility. Hot, stateful and living material
remain unsupported.

The experimental application bounds remain 256 atoms per transfer and 4,096
simultaneous sparse claims. Ordinary coherent bodies remain limited to sixteen.
The native motion law remains the finite swept-square/staircase approximation,
with separate point and historical immediate-deposit controls. It is not
general rigid-body CCD, calibrated SI dynamics or a mechanical-equivalence
claim. Exact integer-grid, zero-angle, zero-spin native projection remains the
supported direct-release domain.

Fresh explicit native motion after support removal is exercised in the native
owner probe using current World payload and a new motion identity. It is not
automatic wake, welding, reaggregation or a production Workbench capability
unless separately exposed and executed by the application.

## Executable specimens and independent reduction

The native world_renaissance_probe.cpp exercises:

- Simultaneous actual World motion claims for RedBrick, Wood and SteelPlate,
  with requested worker limits 1/2/4/6 and separately recorded actual
  participation. The tiny three-cell specimen used one participating worker
  under each requested limit; it does not establish parallel scaling.
- Per-coordinate payload and temperature ABA, protected occupancy and retained
  unrelated claim identity.
- Same-World watch reattachment, foreign-thread refusal and a replaced watch
  after an actual completed native tick.
- Natural support deposition followed by fresh explicit native admission.
- Separate loaded 64/256/1,024 native motion populations with unchanged
  complete material inventory, actual relocations and storage measurements.

This native probe explicitly does not generate a Registry debit receipt.

The Godot test_object_shard_m5_renaissance_native.gd supplies the actual
Registry/selected-backend counterpart. It uses sixteen full bodies, actual
managed structural cuts and exact source transfers to all three native material
identities, then executes simultaneous continued motion and natural deposition.
A separate same-parent specimen captures and debits a second component after
the first committed topology change while the earlier claims remain active.
Per-interval evidence includes actual native cell/state/temperature/occupancy
reads, all full-body material arrays and complete native material counts.

The reduce_renaissance_native.py oracle independently checks those observations
against the original canonical source-partition and installed-geometry oracle,
using an explicit versioned material domain. Its ten adverse controls alter
material, prior claims, census, coherent inventory, protected occupancy,
temperature, semantic time, recapture revision and physical identity. The old
reducer's default remains RedBrick only; historical evidence is still read under
its original semantics.

The retained sequential lifecycle control now probes a genuine stale source
generation while earlier native motion remains active. A versioned record
distinguishes this successor from H's former broad active-motion refusal.
The explicit complete-revocation control remains separately exercised.

## Executed successor frontiers and preserved failures

The immutable H substrate remains the regression reference. Renaissance results
are attributed to their actual source and runtime; an audit-only publication or
corrected evidence reducer does not change the executed implementation.

| Executed source | Native / actual-engine result relevant to this lane |
|---|---|
| `def6153ed400717b5bdc28deaf7d31c53562ecb6`, tree `10e91b070efcb8e20be32597183902373ac7ef95` | First integrated source. Actual further cut refused through the legacy action path on both engine platforms. Native Coordinator qualification also failed before the new motion probe could execute. These failures remain historical evidence. |
| `d7249952e2fbad138b5a604d0f772cefb0add249`, tree `e92a19f01d41a10fdfcc6527f4b2db43e8c21c24` | Native optimized, sanitizer and MSVC campaigns passed. Actual engine cut committed, but retained-parent geometry acknowledgement still used the old broad active-motion fence; both platforms failed the continuation witness. |
| `21a3f4e1d68e169b81861ccaff4f70a9b816b911`, tree `ba170f94deec175322a47d646a3f6120d7882dff` | Both actual engine platforms passed all four continuing-native cases and ten independent adverse controls, including three material identities, recapture after a committed same-parent cut, and 1,024 simultaneous native cells. Both passed the three-material Acid wells and nine adverse controls. The newly added wake fixture failed one strict physical-hash assertion. |
| `60d1721d83ea96c66161696c4a829854c0cc25e7`, tree `377275886d8ea503f6af94c2719e08520217bc1b` | Corrected wake passed independent reduction and eleven adverse controls. The actual Windows 4,096-cell process executed 975,790 checks without a fixture failure. Its original independent reducer failed before loaded-sample processing because eight accumulators had nine initializer values. A one-line corrected reducer subsequently reproduced complete custody and all ten adverse refusals from the unchanged original raw log. The full D campaign remains failed because its original reducer, new cache tests and other application controls did not all pass. |
| `e0b04e960fb0a02b1d48b9adafd381157381a719`, tree `ba9aac37ebe2ea3d1b0ea766c002ee95f87161ae` | The native optimized, sanitizer and MSVC campaigns failed the historical immediate-deposit negative control: its constructor inherited the new completed-support default. The successor explicitly selects the original rest law for that historical peer-contact comparison. Its local replay passed 50,597 checks. Windows actual-engine execution independently passed the 4,096-cell population and all thirteen adverse controls, including admission stages, but failed all six new contact cases during source admission because their detached Wall barriers were promoted. The original E campaign remains failed. |
| `55360fc199ff0cf0d1367d39cb55ad11b8908c71`, tree `f62fe2e5455aff04061586ca95f4fe757f81d56c` | All three native modes passed 159,255 ordinary assertions, 50,597 historical native-owner checks and 335,726 Renaissance native-owner checks per mode, with the accepted-main 193-case foundation retained. Both actual-engine platforms passed all 38 registered M5/owner processes and 35 independent reductions, including the six completed-support contact cases and 4,096-cell population. The whole campaign remains failed because the separate ordinary-launcher runner omitted `--workbench`. |
| `25fbf19673ca2e0e00408bf05c2093465462025d`, tree `558b13c31d8309c6feeff1636146e8df98634103` | All three native modes retained the complete support controls and native/foundation passes. Both actual-engine platforms passed the 4,096-cell population with twenty-five adverse controls, six support cases with twenty-one adverse controls, and the loaded 90+90-interval Brick crumble with twenty-three adverse controls. The new bounded query executed thirty-one times per platform without changing material, claims, clocks or native hash. The original whole campaign remains failed because the policy reader assumed a native lane existed before the first native release. |

The checkpoint C wake failure was independently read from the retained Linux and
Windows artifacts. Only the physical hash changed, from
`55c65f1f5acda6f2` to `0a65a67d2e71a560`, at unchanged native tick 28 and
mechanical step 108. Complete native/coherent material and prior motion remained
unchanged. An expired composition receipt caused the first malformed inspection
to refresh native activity while rebuilding the same protected footprint.
The successor performs value-only duplicate/schema/World/tick preflight before
composition. A successful inspection explicitly prepares completed occupancy
with complete before/after payload, mask and time observations. Every subsequent
refusal still requires the original strict unchanged physical hash. This is a
correction to the ownership preparation boundary, not removal of the failure
oracle.

The wake route admits fresh zero-velocity claims for an explicit bounded list of
current native cells. It uses exact World identity, tick, payload and
watch-generation/incarnation/revision witnesses, staged capacity reservation,
fresh serials and all-or-refuse admission. It writes no material and advances no
time. It is not automatic collapse, bonding or reaggregation.

## Native material interaction

The actual Acid wells use three previously released and deposited nine-cell
components: RedBrick, Wood and SteelPlate. The fixture authors exactly 66 Wall
cells and nine Acid cells with strength 255, records all 120 well cells, retains
all sixteen coherent inventories, and continues the existing native kernel.

On both checkpoint C actual engine platforms, all 27 target cells dissolved and
the nine Acid cells retained their material identities while consuming exactly
648 strength units, 24 per dissolved cell. The independent oracle closes each
well, all source and sink terms, retained coherent payload, actual terrain
removal and shared time. Pair-rule precedence and the existing
`int.kernel.acid.corrosion.v1` behavior remain unchanged. This is a separate
versioned transformation oracle; the historical closed-inventory reducer is
unchanged. Neither numerical temperature nor this chemistry witness establishes
thermodynamic energy continuity.

## Population and coordination evidence

The 4,096-cell specimen uses sixteen independent actual parents and sixteen
canonical transfers of 256 cells at one completed frontier. Each parent retains
256 coherent cells. All ordinary coherent limits and the already declared
4,096-claim research budget remain unchanged. No numerical capacity constant was
increased to obtain this result.

The corrected independent readback of original checkpoint D Windows execution
established:

| Observation | Actual result |
|---|---:|
| Simultaneously active native claims | 4,096 |
| Full coherent bodies | 16 |
| Actual canonical transfers | 16 |
| Loaded native intervals | 368 |
| Active-cell interval observations | 868,352 |
| Actual relocations | 315,392 |
| Peer contact events | 86,016 |
| Naturally deposited / revoked claims | 4,096 / 0 |
| Actual participating native workers | 3–4 |
| Retained coherent / deposited native RedBrick cells | 4,096 / 4,096 |

Final native matter occupies four dense 16 by 64 columns, from y=156 through
y=219, with 1,024 cells per column and no unoccupied cells inside each measured
extent. This result includes sustained activity: 56 intervals began with all
4,096 claims active, followed by 237 intervals with 1,024–4,095 active claims.

| Measured Windows scope | p50 | p99 | Worst |
|---|---:|---:|---:|
| Loaded owner interval, 368 samples | 17.269 ms | 20.514 ms | 23.246 ms |
| Owner interval while all 4,096 were active, 56 samples | 18.770 ms | 23.246 ms | 23.246 ms |
| Native claim motion, nested in owner interval | 0.606 ms | 1.289 ms | 1.396 ms |
| Native World tick, nested in owner interval | 0.475 ms | 0.630 ms | 0.824 ms |
| Detached native publication, nested in owner interval | 0.133 ms | 0.339 ms | 0.390 ms |
| Complete synchronous admission, sixteen samples | 108.449 ms | 160.342 ms | 160.342 ms |
| Separate exhaustive evidence readback | 60.778 ms | 94.505 ms | 97.901 ms |

Corrected reduction of the original checkpoint D Linux raw artifact also passed
all ten adverse controls. Material, transfer, interval, relocation, contact and
final dense-column observations were identical to the Windows result. Actual
native participation was 2–4 workers. Linux loaded owner p50/p99/worst measured
25.218/29.384/30.762 ms; complete admission measured
125.876/199.869/199.869 ms. Nested motion, World tick and publication p50 values
were 0.990, 0.504 and 0.358 ms. Separate exhaustive diagnostics had a 67.223 ms
p50. The original D campaign and original reducer failure remain unchanged.

The next specimen source additionally records the six sequential native bridge
operations of each admission through the existing optional owner timer. Its
separate `cybersand.m5.native-owner-admission-stages.v1` contract validates exact
operation order, transaction identity, accepted results and containment within
the whole admission duration. The remaining duration is explicitly unclassified
outside-bridge work, including scene geometry and orchestration. No native-stage
timing is fabricated for the earlier D execution, which did not export it.

Nested timings must not be added to their enclosing owner duration. The loaded
owner calls completed 57.85 intervals per summed measured second; this excludes
separate diagnostics and is not rendered application throughput. The declared
8 ms Main pump budget does not bound these already executing synchronous
admissions. Native motion is a small part of the measured interval cost;
coordination and geometry remain the practical performance priority.

The Windows lane's sparse storage lower bound was 491,520 bytes with all 4,096
claims active and 360,448 bytes after they deposited. Godot's static
allocator reading grew from 195,172,875 to 599,130,739 bytes during this
evidence-rich fixture. That reading includes the process's accumulated
diagnostic data, is not isolated lane memory, and is not process RSS. Hosted
measurements do not predict the owner's Ryzen/TITAN hardware.

Checkpoint E's Windows execution retained the same complete 4,096-cell material
and motion outcome and independently passed all thirteen population adverse
controls. The additional sixteen admission observations separated the following
sequential scopes. They are measurements of this hosted execution, not a
controlled hardware-matched speedup claim against D.

| E Windows admission scope, sixteen samples | p50 | p99 / worst |
|---|---:|---:|
| Complete synchronous transition | 71.821 ms | 104.354 ms |
| Native bridge prepare | 7.960 ms | 11.919 ms |
| Native bridge source freeze/debit | 6.580 ms | 9.816 ms |
| Native bridge geometry acknowledgement | 6.076 ms | 8.257 ms |
| Native bridge destination reservation | 5.070 ms | 7.381 ms |
| Native bridge material credit | 4.477 ms | 5.337 ms |
| Native bridge terrain acknowledgement/adoption | 6.375 ms | 8.733 ms |
| Remaining scene geometry and owner orchestration | 36.492 ms | 54.855 ms |

The six native bridge scopes summed to 593.742 ms across all sixteen admissions;
the explicitly unclassified remainder was 602.479 ms of the 1,196.221 ms total.
That remainder includes actual scene geometry, synchronization and orchestration;
it is not isolated solver computation. Individual percentiles must not be added.
Several indivisible bridge operations still exceeded the 8 ms Main pump budget.
Loaded owner p50/p99/worst measured 17.455/32.756/36.300 ms over 368 intervals.
Nested native motion, World tick and publication p50 values were 0.703, 0.458 and
0.153 ms. Source/tree, job, archive hash and the complete reduction are retained
in `native-evidence/checkpoint-e-native4096-windows-stages.json`.

The unchanged E Linux raw log was independently replayed locally with all
thirteen adverse controls; its complete reduction equals the hosted result.
It retains the same material, motion and deposition totals. Whole admission
p50/p99/worst was 61.161/93.109/93.109 ms, and the outside-bridge remainder was
27.943/45.892/45.892 ms. Loaded owner p50/p99/worst was
21.495/25.510/30.712 ms. The native sparse storage lower bound was 493,544 bytes
with all 4,096 claims active and 362,472 bytes after deposition. The formula
includes retained hash-table buckets, so these lower bounds are platform-specific. The
raw process receipt, independently verified native artifact, complete reduction
and limits are recorded in `native-evidence/checkpoint-e-native4096-linux-stages.json`.

The same Linux batch also shows where further profiling should concentrate.
Its first and sixteenth 256-cell admissions took 32.017 and 93.109 ms; native
credit itself took 4.747 and 5.299 ms. The measured work outside the six native
bridge calls grew from 13.583 to 45.892 ms. These are actual within-process
observations while existing claims increased from zero to 3,840, with sixteen
full resources throughout. They implicate admission and coordination as a useful
profiling target; they do not isolate a particular allocation, snapshot or
geometry operation and do not establish a causal speedup.

Checkpoint F independently reproduced the same 4,096 active claims, sixteen
canonical transfers, 368 loaded intervals, 868,352 direct payload observations,
315,392 relocations, 86,016 peer contacts and 4,096 natural depositions on both
platforms, with zero revoked or remaining claims. Its original Linux raw logs
were independently replayed with thirteen adverse population controls and
twenty-one adverse contact controls. The results equal the original hosted
reductions. The later observer extension explicitly reports its absence when
reading these historical logs.

| F measured scope | Linux p50 / p99 / worst | Windows p50 / p99 / worst |
|---|---:|---:|
| Complete synchronous admission, sixteen samples | 55.901 / 88.489 / 88.489 ms | 65.766 / 101.010 / 101.010 ms |
| Loaded owner interval, 368 samples | 17.582 / 20.756 / 21.894 ms | 17.574 / 21.474 / 21.969 ms |
| Native World tick, nested scope | 0.519 / 1.095 / 1.331 ms | 0.499 / 0.581 / 0.755 ms |
| Native motion, nested scope | 0.604 / 1.212 / 1.267 ms | 0.709 / 1.494 / 1.555 ms |

These remain hosted workload observations, without a controlled cross-checkpoint
speedup or owner-hardware claim. Admission still exceeds the Main pump budget.
Exact source, runtime, process hashes, stage distributions and scoped results
are retained in `native-evidence/checkpoint-f-native-actual-engine-readback.json`.

The next specimen revision measures the separate read-only `compact_frontier`
query every twelve loaded intervals. It brackets that call with exact native
and mechanical clocks, the actual World physical-state hash, complete material
census and retained-payload summaries, and a separately versioned SHA256 of
every current native claim tuple. The independent reader recomputes the claim
digest from direct cell observations and requires a four-slot response with no
copied native or material populations, at most 4,096 serialized bytes, and
unchanged bracketed observations. Its operation timing is nested within separate
diagnostics and lies outside the measured simulation interval. Twelve new
adverse controls cover missing/off-cadence observations, changed state, copied
populations, identity, byte count and timing. Exact G Linux and Windows execution
passed all twenty-five population adverse controls. Each platform performed
thirty-one queries over 128–4,096 live native claims, returning 518–523 bytes.
Independent raw replay reproduced both complete hosted reductions. A separate
specialist also recomputed the query claim hashes and byte counts without using
the observer oracle. Source-matched timings and their limits are recorded in
`performance-review.md`; complete G custody is in
`native-evidence/checkpoint-g-native-actual-engine-readback.json`. Historical
D/E/F records retain their explicit absence of this new measurement.

Raw per-interval retained payload summaries use the separately named
`cybersand.m5.observed-payload-le-i64-sha256.v1` contract. They are independently
derived from complete initial and final source arrays, preserve occupied
coordinates/material/state/temperature/role/incarnation, and deliberately
exclude advancing due schedules. They do not replace or reinterpret
`registry-fragment-atom-fnv64-v1`.

## Completed support successor

Source review found a consequential limitation in the original motion
approximation: any non-peer contact could retire a native claim, even when it
hit a side wall or ceiling and had no support below. This could leave suspended
native structural matter. The new `completed_hard_below` rest law keeps the
zeroed claim after unsupported contact so that gravity continues on the next
native interval. A claim retires only if an actual hard native cell, actual
completed protected occupancy, or the lower domain boundary supports it
directly below.

A moving native neighbor remains provisional. Native chemistry may remove or
soften support after motion preparation, so the law checks support again at the
completed native frontier before retiring the claim. A withdrawn support keeps
the claim live. The historical `immediate_contact_control` remains executable
and unchanged as a control.

Local actual World execution used the exact D native implementation objects and
headers, plus the changed lane and probe. It passed 335,726 checks, twenty matched
point/finite/contact-rest controls, and one explicit support-withdrawal control.
Independent specialist readback reproduced those results. For each of RedBrick,
Wood and SteelPlate, the historical side-wall control remains stranded at
(11,8); the successor retains motion and reaches actual lower support at
(11,59), after 55 intervals. The ceiling control similarly remains at (8,17);
the successor reaches (8,59), after 50 intervals. A controlled one-Wall sink
between motion preparation and native completion preserves the live claim
instead of retiring it.

The independent corner diagnostic still observes a finite-square crossing in
the swept-point control. The finite candidate avoids that measured crossing,
but retains its snapped-prefix, complete contact-dissipation and projection
limitations. These are local diagnostic results, not general rigid-body CCD.
Support that disappears after a claim has already retired still requires a
fresh explicit wake; there is no automatic support-collapse claim.
Protected coherent occupancy is a blocking sample in this native approximation.
The lane dissipates native contact motion without applying a matched reaction
impulse to the coherent resource. The thin-barrier successor specimens use
stationary Wall terrain; they do not qualify general moving-body contact or
two-way momentum exchange.

The additional actual-engine contact fixture uses actual owner impulses to
establish 420 cells/second translation, canonical source debit/native credit,
a second owner impulse to stop the retained parent, thin wall and ceiling
contacts, raw current and below-cell payload observations, full material
accounting, and eventual lower-terrain deposition. It covers all three
structural materials and has twenty-one independent adverse evidence controls.
Barrier contact has its own witness: prior velocity toward the barrier, a
stopped still-live claim at the exact adjacent cell, positive contact increment,
and an actual neighboring Wall readback. Generic contacts among the released
cells cannot satisfy this specific physical claim. Empty space or a still-live
native neighbor below is recorded separately as missing stable support.
Final retired material is independently checked against the barrier side as
well, so disappearance from the active-claim roster cannot hide a crossing.
Godot 4.7 parse and Python syntax checks passed. A local actual-engine replay
then used the exact E native runtime with the corrected fixture and reader that
are present unchanged in frozen F. All six cases passed 15,328 fixture checks;
all twenty-one independent adverse controls refused. Specialist C independently
replayed the original raw log and reproduced the complete reduction. Each wall
case completed 109 native intervals, each ceiling case 114, with three actual
unsupported adjacent-Wall contacts retained per case. All nine cells reached
actual hard support. Inherited q256 velocity residual was zero for these exact
420-cells/second launches. Runtime, fixture, reader and raw hashes are recorded
in `native-evidence/completed-support-engine-local-readback.json`. This scoped
E-runtime/F-fixture result does not qualify F's separate accepted-main refresh;
that refresh was subsequently exercised by fresh F Linux and Windows runs. Both
passed the same six contact cases and all twenty-one adverse controls. Each
material/barrier case retained three actual adjacent-Wall contacts, crossed no
barrier, preserved zero inherited q256 velocity residual, and deposited all nine
cells on actual hard support. The unrelated F launcher failure remains recorded.

The later loaded Brick-crumble specimen exposed a separate mechanical failure:
after a real cut and compact transfer, the retained full parent crossed its
unchanged four-cell native floor and entered the existing bounds quarantine.
The original mixed-source run completed 90 intervals before the cut and only
38 afterward. Independent native readback found unchanged Wall inventory,
authoritative terrain geometry and available actual terrain resource identities,
with no native motion claims. A verified explicit wake after retained-parent
geometry reactivation subsequently completed the unchanged 90+90 specimen.
The original failure and narrower evidence scope are preserved in
`native-evidence/loaded-brick-floor-failure-readback.json`; this is not a native
motion-law correction or permission to relax the bounds fence. Subsequent
homogeneous G Linux and Windows executions each passed the unchanged 90+90
interval specimen and twenty-three independent adverse controls. Independent
raw replay reproduced both hosted reductions, including actual retained-parent
floor contacts, complete material custody and acknowledged resource disposal.

A separately labelled actual-engine old-law control ran the new fixture against
the exact D native runtime and selected Rapier bytes. Its initial setup exposed
two fixture defects: an unattached Wall barrier was legitimately promoted into a
second coherent body, and a conditional empty command array lost its GDScript
element type. The successor roots the vertical barrier to the existing floor
and the ceiling to the World boundary, records the exact larger Wall footprint,
and uses an explicitly typed command array. These changes do not modify the
native support law. The corrected diagnostic executed 11,380 checks over all six
material/contact cases. Each old-law wall case left three cells at x=59,
y=60..62; each ceiling case left three at y=37, x=24..26. Six other cells reached
the floor. The new independent physical oracle refuses all six records at the
specific live Wall-contact/support gate. Its source/runtime hashes and 24
expected physical failures are recorded in
`native-evidence/old-law-contact-engine-control.json`; the complete raw log and
exact executed fixture are retained outside Git for the raw-evidence deliverable.
This is deliberately a mixed-source negative control, not a qualified successor
runtime.

The accepted #920 source at `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`
preserves the public stored-material/protected-occupancy read semantics through
new inline helpers. Its existing relocation route still validates an occupied
source, empty destination and unprotected destination before `move_cell`.
Its new opt-in bulk Water paths write Water/Empty directly and update their own
quantity, activity and pressure bookkeeping; they do not establish complete
ObjectShard journal coverage. The dry accepted-domain cache must therefore
retain its uncached all-material guard. Neither these source observations nor
the dry debris specimens qualify a fluid-coupling or universal write-witness
claim. The independently owned Water laws remain unchanged by this lane.

## Remaining native admission limits

Direct native release still requires exact integer-grid placement, zero
orientation and zero intrinsic spin. The launch calculation uses the completed
parent COM and point velocity, but the admitted direct-native domain does not
thereby acquire rotating-parent qualification. No overlapping projected cells
are dropped or moved to nearby empty locations. Unsupported geometry, angular
motion, payload state, protected occupancy or capacity must retain the source
or use another separately admitted representation.

There is no integrated authoritative off-grid carrier. There is no automatic
bonding, coherent reaggregation or exact future solver continuation. Numerical
temperature is preserved only in the admitted ambient domain; material-bound
energy, living state and biological scheduling still need their own versioned
transfer contract and qualification. The supplementary specimens here do not
count as original common-405 matched cases.


## Final I native execution and independent readback

The final executable source is `caee385d5dc09e1f193d3db97b12d32a08be118b`,
tree `a710810202326a855600dac39127351d6a0c9d41`, campaign
[47485245231](https://github.com/techrote/cybersand/actions/runs/47485245231).
Fresh Linux and Windows actual-engine execution passed the simultaneous
4,096-cell population, three-material completed-support contacts, explicit
wake, native chemistry and continuing destruction specimens. Historical
failures described above remain unchanged.

Independent local positive replay of each original I population and support
report reproduced the hosted reductions exactly. Original process log hashes,
actual native runtime bytes and all 144 native source-input hashes per platform
matched the exact I source. The original hosted 25 population and 21 contact
adverse controls per platform are retained and source-bound. Large local I
adverse copies were not repeated during final readback under the shared memory
budget; those controls had already been independently rerun against the
unchanged native/runtime/fixture/oracle source at G. Rebuilt runtime artifact
identities are separately bound. This distinction is explicit in
`native-evidence/checkpoint-i-native-actual-engine-readback.json`.

Each platform again records sixteen canonical 256-cell transfers, 4,096 active
claims, 368 loaded intervals, 868,352 direct active-payload observations,
315,392 relocations, 86,016 peer contacts and 4,096 actual depositions with zero
revocations or final claims. Four requested native workers produced actual
participation ranges of 1–4 on Linux and 3–4 on Windows. The six support cases
retain three actual adjacent-Wall contacts each, have zero barrier crossings
and zero inherited q256 velocity residual in the supported exact-grid launch,
and deposit all nine cells onto actual hard support.

Independent readback of all three I native modes reproduced the 335,726-check
Renaissance probe, its twenty matched contact/support controls, the original
immediate-contact and point-corner adverse outcomes, and the completed-support
withdrawal witness. This preserves the physical approximation's limits. Final
loaded, admission, observer and actual backend timings, with separate memory
and presentation qualifications, are in `performance-review.md`. No native
capacity constant or ordinary coherent limit was increased.
