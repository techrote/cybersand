# Mechanical correctness and retained limits

Evidence date: 3 December 2026. This record covers the independently reopened
`ec3755372b78ab6929c86492b8e2a9eeeb3cfe52` desktop builds and the local owner
correction at `978bc748d7f40325204c2cba6d515aedd3aeeb30`. The final qualification
register owns the later frozen application and published-checkout disposition.
All measurements below distinguish an actual mechanical result from a requested
command. No new solver patch is selected by this report.

## Selected backend evidence

The original Linux and Windows artifacts from
[run 46987534903](https://github.com/techrote/cybersand/actions/runs/46987534903)
were downloaded, checked against the Actions archive digests, CRC checked, and
reopened with the unchanged source-bound backend auditor. The reducer recomputed
the original raw observations rather than trusting the hosted green status.
The complete identities, raw-case hashes and results are in
[mechanical-evidence.json](mechanical-evidence.json).

| Gate | Linux | Windows | Scope |
| --- | ---: | ---: | --- |
| Original selected-backend boundary observations | 162/162 | 162/162 | Original numerical and query predicates retained |
| Required analytical mass and query supplement | 108/108 | 108/108 | Actual response, query freshness and unchanged snapshot bytes |
| Exploratory CCD clamp observations | 16 | 16 | A clamp alone is not complete contact-response qualification |
| Exploratory transverse CCD misses | 4 | 4 | Physical misses retained; these were not mandatory supplemental gates |
| Raw-core geometry lifetimes | 12 | 12 | Standalone selected-core executable, not Godot RSS reclamation |
| Held-owner negative controls | 6 | 6 | Retained geometry ownership is detected |
| Cross-World pair-contact lifetimes | 6 | 6 | 24 local analytical impulses, 24 foreign-pair zero observations and 12 detach/reattach controls per platform |
| Live one-way mutation lifetimes | 224/224 | 224/224 | Two natural processes, 9,744 actual steps per platform |

This is fresh **archive readback**, not a new Windows execution. It establishes
what those exact compiled bytes already executed. The backend build source and
all compiled inputs remain separately bound; neither an application-source
change nor this readback relabels the build source.

## Owner transform capture

The ordinary bridge captured active-body transforms before query callbacks.
The production owner then read every authoritative transform again after the
callbacks, including sleeping bodies, to publish its completed observation.
The first capture was redundant on the owned route.

The selected change makes the first capture overridable and bypasses it only on
the owned route. It keeps the active-body census, actual solver step, query
flush, authoritative dynamic-property reads, final scalar transform reads and
detached completed arrays. The compatibility route retains its original
capture. This is removal of repeated observation work, not an altered solver,
shorter step or cached-transform shortcut.

Both the original and corrected implementations executed the same fourteen
actual-engine cases, for **28/28 passing processes**. The cases cover ownership,
compatibility retirement, publication, observer demand, membership, native
property changes, mass publication, application points, native replacement on
both routes, analytical wrench response, semantic reconstruction and Workbench
on both routes. The expanded observation fixture passes **245 checks on each
implementation**, including a contact callback that changes an active body's
pose and a sleeping body's pose and mass. The final published observation and
next native body packet must report the server's post-callback values. Previously
returned observations must remain detached and unchanged.

The separate inclusive comparison executed 288 passing processes and retained
all adverse timing profiles. Its sampled physical trajectories and final body
states were exactly equal across implementations and observer cadences. That
comparison does not observe every internal solver step. See
[coupled-performance.md](coupled-performance.md) for its measured limits.

## Transverse CCD disposition

The supplemental fixture uses a radius-five circle at `(-500, 0)` moving at
30,000 distance units/second, with shape CCD enabled, against a rectangle of
half-extents `(2, 80)` and mass 1,000,000. Gravity and damping are zero; the
measured duration is exactly `1/60` second. A noncolliding circle at y=100,000
must travel the intended 500 units at the intended velocity before the collision
observation is interpreted.

| Target | Initial pose / velocity | Projectile final x | Target final pose | Retained interpretation |
| --- | --- | ---: | --- | --- |
| Fixed | `(-250, 0)`, stationary | −256.5 | `(-250, 0)` | Exploratory clamp |
| Stationary dynamic | `(-250, 0)`, stationary | −256.5 | `(-250, 0)` | Exploratory clamp |
| Approaching dynamic | `(-250, 0)`, `(-12000, 0)` | −456.5 | `(-450, 0)` | Exploratory clamp against the selected end-pose approximation |
| Departing dynamic | `(-250, 0)`, `(12000, 0)` | approximately −56.5 | `(-50, 0)` | Exploratory clamp against the selected end-pose approximation |
| Transverse dynamic | `(-250, 250)`, `(0, -30000)` | approximately 0.0000153 | approximately `(-250, -250.000031)` | **Miss: both bodies cross the same location halfway through the step** |

Each target configuration has four repetitions per platform. The historical
`t1` and `t4` labels are not evidence of separately selected Rapier worker counts:
the selected addon chooses its pool from performance-core policy and does not
honor that experimental environment label. All twenty exact rows per platform
are retained in the JSON, including before/after velocities and free controls.
The projectile retains its requested x velocity even in the clamp rows. Those
rows therefore cannot prove a reciprocal impulse, a correct impact time or
energy conservation.

The selected CCD implementation discovers targets through ordinary AABBs and
treats moving targets at their end pose. A transverse target can cross the
projectile between the initial and final target poses without entering that
candidate set. Changing only the narrow-phase cast to relative velocity cannot
establish conservative discovery or reciprocal response.

**Disposition: unsupported transverse moving-target CCD remains explicit.**
The four failures are not converted to passes or erased by the successful
required mass/query gates. No enlarged geometry, speed limit, extra independent
stepper or global tolerance change is introduced as a purported correction.

## Isolated CCD alternatives

The retained [translation experiment](../../../research/rapier-backend-repair-001/EXPERIMENTAL-CCD.md)
refines an already accepted convex translational candidate; it does not repair
transverse discovery. Its 758 translated observations still retain 201 required
failures. The separate initial-overlap alternative improves 28 witnesses while
suppressing legitimate tangential motion in six deep-overlap controls. It remains
rejected. Angular/full-turn/torque exclusions and all original negative-control
dispositions remain intact.

The matched cost experiment also retains adverse contact tails: the 128-box
contact-pulse p99 changes from 3,346.25 to 9,907.42 microseconds. Neither a narrow
thin-wall success nor a convenient average justifies adopting that experiment.
The separate six-setting allowed-error study retains its 240 observations and
2,880 steps: the original-size failures remain, and the 0.001 treatment also
breaks previously successful tiny-shape cases. There is no selected solver or
dependency retuning in Admission 004.

## Completed contact impulse limitation

The unchanged `contact_impulse_frontier.py` was freshly executed on Linux using
the exact current selected backend, pinned Godot executable and committed
fixture. Its ten cases retain six observation intervals each, with 54 actual
solver steps: the omitted-step control performs none. All lifetimes retire
naturally, read/flush operations preserve authoritative state and the snapshot
bytes are unchanged by observation.

| Physical population | Actual outcome | Public total/pair aggregate |
| --- | --- | --- |
| Speed 120, mass 1 or 2, contact reports 0 or 32 | Impact occurs at tick 0 | 4/4 cases agree with mass × velocity change |
| Speed 12,000, mass 1 or 2, contact reports 0 or 32 | Impact occurs at tick 1 | **4/4 cases omit the complete-step impulse** |
| Missing wall | No impact | Negative control detected |
| Omitted solver step | No impact or completed physical time | Negative control detected |

At high speed, reported per-contact impulses are 12,000 and 24,000 for masses
one and two when contact reporting is enabled. These and actual momentum change
demonstrate the collision. The total/pair aggregate still reads the final
manifold and can lose an earlier CCD substep's contribution. Contact reporting
enabled/disabled does not change the measured physical or aggregate traces.
The complete raw observations and fixture/runtime hashes are in the evidence
JSON and original local archive.

**Disposition: aggregate getters are not a complete CCD-step impulse ledger.**
Consumers needing cumulative structural-load accounting must not use them as
such. The isolated impulse-accumulation experiment remains separate. The current
solved-contact publication patch is still useful within its actual scope; it
does not claim to solve this different aggregate problem.

## Native and Workbench evidence

The source-derived native inventory has 192 ordered tests. Each name and order
was matched against the original normal, ASan/UBSan and MSVC logs from
[run 46987534869](https://github.com/techrote/cybersand/actions/runs/46987534869).
Archive hashes, receipt/log hashes, source and tree, zero exits and completion
were checked. ASan retains the original `detect_leaks=0` exclusion; it is not a
LeakSanitizer pass. The MSVC auditor separately reopens all sixteen process
controls and the default 1 MiB native test stack. Current exact Job retirement
passes; exhaustive historical retained-handle coverage remains false and is
not relabeled. See [native-gate-inventory.json](native-gate-inventory.json).

The root's prepared-response correction was independently executed with the
owner optimization at application source `64da9afab`. The same fixture with the
original Main/worker reproduces exactly two refusals on both routes; corrected
legacy and owned each pass 118 checks, with no additional mechanical step or
force replay and natural cleanup. This constructs a reachable exclusive-owner
ordering with real native World/RIDs; its worker Thread is deliberately not
started. It is not a reproduction of a specific hosted scheduling race.

## Historical corpus remains additive

The [retained exact-scope ledger](../../../tools/rapier_production/final_F_original_dispositions.json)
still covers 1,542 original executions and 200 original nonpassing rows. The
original #835 population remains 620 executions: 383 PASS, 26 FAIL, seven
DEGRADED, 162 CONTROL_DETECTED and 42 CONTROL_INVALID. The full #854 and cold
successor remain separate campaigns.

The later exact-request replay at `48f476d0` retains 68 scoped corrections,
36 corrected controls, 16 reproduced failures, 26 unresolved degradations,
48 apparatus limitations and six unresolved or changed outcomes. Its 164
matched original rows and 49,984 recomputed motion checks do not rewrite any
original verdict. The refused `ec375537` corpus run cannot close any newer
scope; it never reached the registered mechanical population. Final-source
successor execution must be recorded separately.
