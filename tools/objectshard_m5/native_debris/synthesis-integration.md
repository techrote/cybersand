# Native debris integration seam

Experimental ObjectShard M5 synthesis only. The World owns every material cell;
this lane owns bounded motion claims and no additional material inventory.

## Attributable adoption

The selected donor is #907 implementation
`d70e91ad376ff721c4f05edf1c7f2b770cf1027d`, tree
`a15672a7878982dc6df3ebb176f36924ad6deef7`. Its reauthenticated corrective run
`47387608232` completed successfully on Linux optimized, Linux ASan/UBSan, and
Windows MSVC. Those results retain their original isolated-World scope.

| File | Donor blob | Synthesis treatment |
|---|---|---|
| `lab.hpp` | `ff986776666eee1b40ed156eec10a9c77634f327` | Exact dependency copy; inherited-motion conversion and unit definitions. |
| `world_lane.hpp` | `954cbfca6467bec638da387c313c7919988f5a57` | Owner scheduling split, exact credited-payload motion adoption, provisional active-peer support. |
| `world_v2_probe.cpp` | `e3f32491c9e817abbfb54bcf09eac1d5350d564e` | Exact original probe copy; preserved successor regression. |
| `world_owner_probe.cpp` | New | Supplementary real-World scheduling, adoption, and compact-release qualification. |

No off-grid carrier, standalone custom solver, native liquid law, material ID,
production save contract, persistent Cell field, or full coherent capacity is
changed by these files.

## Serialized owner protocol

After the common Coordinator has actually credited native material and the
physical owner has acknowledged terrain installation and transfer retirement,
call `adopt_material(expected_world, expected_tick, position, payload, velocity)`.
The expected World is `World::material_audition_world_id()`, not the separate
Coordinator incarnation. The exact completed native tick and stored material,
state A/B, and numerical temperature must match. Refusal changes no material.
Accepted adoption creates only a motion claim. It does not prove Registry debit,
destination credit, canonical payload identity, or physical installation.
The completed frontier publishes newly accepted claims immediately: detached
motion and the launch ledger must describe the same population. Each admitted
cell appends to reserved publication storage in bounded constant work. No full
population copy per atom or additional native interval is involved.

For one admitted native interval:

1. Finish the actual mechanical interval and acquire the existing native owner
   barrier. Resolve pending material/geometry transactions before proceeding.
2. Call `Lane::begin_interval(segments)`. It executes bounded motion relocation
   against actual native occupancy; it never calls `World::tick()`. Every integer
   segment count from 1 through 16 is supported; 0 and values above 16 refuse.
3. Advance the existing authoritative World exactly once through its ordinary
   owner. Run the existing Coordinator post-tick services and terrain rebuild.
4. Call `Lane::finish_interval(native_elapsed_ns)`. Only the actual completed
   tick plus one can publish new motion state. Install the resulting terrain
   revision before admitting further physical progression.

`advance()` remains a convenience for the original standalone donor probes. The
integrated owner must use the split interface. Duplicate begin/finish, admission
or edit during an unfinished interval, and publication of unfinished motion
are refused. A completion attempted before the native tick leaves the interval
pending; it does not replay motion. A skipped frontier, failed World, or changed
World identity invalidates motion claims while leaving actual native material.
If the owner fails after a committed relocation it must preserve actual results
and quarantine the session, not invent rollback or blindly retry the interval.

Every non-tick edit path must call `before_external_edit()` before mutation. It
revokes motion claims, with represented momentum accounting, without changing
material. The coarse hard-surface revision remains a supplementary fence; it is
not universal same-tuple ABA protection. The prototype's bounded owner domain
must exclude unmediated edits. A retired native deposit requires explicit fresh
motion admission after support removal; there is no automatic rubble wake law.

## Compact release correction and retained control

The historical contact rule permanently retired a claim on every collision.
For a compact released component, a still-moving admitted neighbour is only
provisional support. The candidate keeps that colliding claim alive after its
explicit inelastic velocity loss, so it can continue once the neighbour moves.
It retires naturally after contact with native support that no longer has a
motion claim. This applies only to already-admitted active claims.

`PeerSupport::immediate_deposit_control` preserves the historical behavior for
matched negative-control execution. The supplementary nine-cell 3-by-3 specimen
compares that behavior with `PeerSupport::provisional` and records the number of
cells left suspended above the basin. The result must be reported from actual
execution; this source note does not confer a physical PASS.

## Physical scope

The lane admits ambient, zero-state Wood 7, RedBrick 43, and SteelPlate 62. The
actual integrated transfer route may be narrower. Source material admission is
owned by the Coordinator; this lane cannot broaden it.

Motion units are q256 cells per 1/60-second native interval. Gravity remains
9 q/interval squared, speed cap 2048 q/interval, with perfectly inelastic contact.
The motion ledger uses the existing Registry unit-square gameplay mass policy;
the density-proxy helper in the retained general laboratory dependency is not
used for this lane's momentum ledger. The point comparator and finite
swept-square/snapped-prefix approximation are retained. Neither is a general
rotating rigid-body CCD implementation. Native material chemistry continues
unchanged. Contact with coherent occupancy does not establish reciprocal
mechanical impulse or calibrated fluid coupling.

## Typed translating native destination

`Coordinator::prepare_native_debris_hold` is separate from the original
stationary `prepare_fragment_hold`. Its typed `NativeDebris` reservation cannot
be substituted with a reference token. Both use the same factored Registry
capture, canonical tuples, exact debit prefix, parent geometry mutation, native
credit and installed-terrain acknowledgement.

The new route admits zero-state RedBrick at numerical temperature 200, exact
integer source coordinates, zero rotation/spin and finite linear velocity. The
actual owner preflights all inherited velocities against the q256 cap before
debit. It never repairs projection, rounds a fractional source pose, searches
for nearby empty cells, or broadens hot/stateful/Wood/Steel eligibility.

Completed native-destination geometry remains paused until exact capture-tick
placement and retirement finish. Only its own placement may cross that hold;
unrelated geometry, ordinary promotion, contact continuation and quarantine
barriers remain closed. Placement preflights witness-generation capacity before
the first native write and preserves successful-prefix quarantine on unexpected
postcommit failure.

The translating actual-engine specimen uses an existing owner velocity command,
one actual Rapier/native interval, then a structural cut. An explicitly undamped
source travels at 60 cells/second on each axis and releases nine cells at exact
integer coordinates. Actual frozen velocity is separately observed as zero;
authenticated completed source motion supplies destination launch and parent
reactivation. A fractional-source control must refuse before material debit.

Launch linear momentum, orbital angular momentum about the original physical
COM, kinetic energy and q256 error use one gameplay mass unit per occupied cell,
matching the coherent source. Admitted source spin is zero. Subsequent gravity,
contact dissipation, clamping and revocation remain separate ledger terms. No
matched trajectory, general rotational equivalence or calibrated SI claim follows.

## Reproduction and evidence scope

Compile each probe with C++20 and the exact integrated `native/src/world.cpp`,
`material_rules.cpp`, `scheduler_geometry.cpp`, and `settled_world_discovery.cpp`,
using `-pthread -Inative/include`. `world_owner_probe` executes the 40 requested
worker/segment/contact combinations and checks identical native physical hashes
between split-owner and standalone-wrapper schedules for 120 intervals each.
A separate frontier specimen exercises all 16 admitted segment counts. Worker
requests are not measured worker participation. Run `world_v2_probe`
separately to preserve original cases, including native environment and dense
population coverage. The original 405 common fixtures are not implicitly passed
by either probe.

The interface version preceding executor loss passed local GCC 14 syntax
checking. Actual local World compilation was killed even with serial O0, no
debug information, and aggressive GCC garbage collection. The executor then
became unavailable with repeated 502 errors. The files were recovered through
exact donor blobs and retained edits, including a final correction to admit the
existing mechanical interval's full 1-through-16 segment domain. The recovered
source subsequently passed 48,514 hosted MSVC owner checks at
`effc51415787e1fd049848cc88e5d624f8cae50c`; immutable artifact and exact input
readback are in the audit's `native-owner-msvc-effc5141.json`. This native proof
does not establish G2–G4 or change the first actual-engine failure. Later source
adds three immediate-admission publication checks and passed 48,517 local GCC
diagnostic checks. Exact-source/platform campaigns and actual-engine dispositions
remain in the synthesis qualification register. Donor results retain their
original source and scope.
