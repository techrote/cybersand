# Pixelboats Renaissance final mechanical qualification — 2026-12-01

**Record state: candidate 8 native, both complete-source campaigns and the independently extracted Windows application passed.**
**Integration disposition: Draft/HOLD pending physical owner evaluation.**

This audit separates measured behavior, bounded mathematical checks and supported
interactions that do not yet have a dedicated behavioral witness. It does not
convert a control, preset button or finite-state check into a complete mechanical
qualification. Raw logs remain in the original CI artifacts; compact evidence
records are linked below.

## Candidate and evidence custody

The final implementation candidate is
[`4a86ff073231651fb3a0a6db94e360dbc68f5d6f`](https://github.com/techrote/cybersand/commit/4a86ff073231651fb3a0a6db94e360dbc68f5d6f).
Its [source-bound evaluation](https://github.com/techrote/cybersand/actions/runs/46567484613)
rebuilds and attests Linux and Windows native runtimes, runs the complete source
matrix and, only after the Windows source matrix passes, seals and independently
extracts the Windows evaluator. Godot 4.7 stable and the existing Rapier 0.35.2
integration remain pinned; no Rapier research implementation was substituted.

| Candidate 8 receipt | Exact identity / result |
| --- | --- |
| Pinned runtime build | [Job 142369996608](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142369996608): passed; build artifact `15449039963`, ZIP SHA-256 `e5ca16008da31d7fbe956f0195230ccbcab1bf3e34e00d3489e464affa5bdf04` |
| Native regression and sanitizer job | [Job 142369996092](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142369996092): passed; artifact `15450436662`, ZIP SHA-256 `bd8019a657e75dc9ea76b59587e83756cd16ee4953de3a8fbe9c8c56b9d33cdd` |
| Linux native SHA-256 and original source report | `911644a787cb5c0f90989cb0859ca99d56cd11d8da3ad04712eea562c00c8a98` (5,804,392 bytes); [job 142377275303](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142377275303) passed; report `a265a56c1b2d590a829cb6edf05d732b29b7b68c188310d010e3a7b2755760ae` |
| Windows native SHA-256 and original source report | `75370a089a1bbc66ac9296fb6e3d654197e3fe3e521d4b1f1a843c551fa33b14` (7,048,192 bytes); [job 142377275328](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142377275328) passed; report `406b78238e292c8d63a1dd0cc9d82232ba5bc70fd6e9843ac504ffe3a020df7c` |
| Original source process logs | All 30 per-process hashes matched the downloaded report on each platform; selected original identities are in [mechanics-candidate8-evidence.json](mechanics-candidate8-evidence.json) |
| Sealed evaluator ZIP and manifest | Inner ZIP `fea7d2cb8f0cc524c0c2d9123e5e53f0b62fb756914516bc93bc337442b84081` (97,199,570 bytes); manifest `cf5df14991f2e2452043c301a8d15eaed26b8ff06877a7ae796a779d7c929b74`; independently extracted execution passed |
| Independently extracted application report and logs | [Job 142393321044](https://github.com/techrote/cybersand/actions/runs/46567484613/job/142393321044): passed; artifact `15453736248`, ZIP SHA-256 `6a5088e7f2a9390788f545e1bbde419316de4ce686fec47c2412bffcdf369696`; report `bc140198d593732aa407642e464ec0203f81c70e29cfbb7ab2e2c9ec989ace9d` |
| Physical Windows 11 / Ryzen 5 5600X / TITAN RTX / 1920×1080 | Pending owner evaluation |

The preceding candidate 4 has independently verified component evidence in
[mechanical-windows-candidate4-component.json](mechanical-windows-candidate4-component.json):
the original artifact ZIP, qualification report and every case-log hash were
checked after download. Its hydro, Renaissance mechanics, cruise, complete
headless coast journey and principal graphical cases exited naturally with code
zero and no diagnostic error. The overall source campaign **failed** because
compact and principal fresh-process voyages each failed exact paused native-state
preservation. That failure is retained. Both candidate 8 complete-source campaigns now pass
the repaired checkpoint and fresh-process voyage witnesses. Candidate 8's
separately extracted application also passes those witnesses.

The unchanged mechanical fixture identities are:

| Fixture | Git blob |
| --- | --- |
| `test_pixelboats_hydromechanics.gd` | `77dfa2dd955a24a9273e7c74b258be18e1043b0c` |
| `test_pixelboats_renaissance_mechanics.gd` | `ab634585a268c7f24b53118ab910696946c641ff` |
| `test_pixelboats_hydro_geometry.gd` | `330f1acc4d72e6be94177b13ab9c48eac9a651fc` |
| Lab / Workbench witness, refreshed in candidate 8 | `fcc2fa85a90e6ff02c4a0a62264406c946cea1dc` |

A direct compact mechanical invocation is:

```sh
Godot_v4.7-stable_linux.x86_64 --headless --path godot \
  --script res://tests/test_pixelboats_renaissance_mechanics.gd
```

This uses the real native extension and Rapier owners in a 256-high × 384-wide
basin, with fixed 1/60-second physical steps. The full qualification driver binds
the source, dependency/runtime identities, process completion and original logs.
A direct headless command alone is not evidence of the graphical or packaged
application gates.

The final source campaign requires the complete source matrix. The separately
extracted campaign is explicitly scoped as `packaged_application`: it reruns the
mechanical fixtures, all seven inherited application regressions, actual
principal-world graphical operation and both fresh-process voyages. It omits
only `test_pixelboats_large_world_native` and `test_pixelboats_large_world`,
whose full campaigns already ran before sealing the same source/runtime. The
extracted report records the sealed upstream full-report SHA-256; this is not a
second end-to-end traversal claim.

## Force and mass semantics

The source contracts are the [controller](../../../godot/scripts/pixelboat_controller.gd),
[runtime](../../../godot/scripts/pixelboat_runtime.gd),
[mass model](../../../godot/scripts/pixelboat_mass.gd) and
[equipment implementation](../../../godot/scripts/pixelboat_equipment.gd), at the
candidate commit identified above.

Propulsion is a slewed force at the stern; steering is an independent bounded
pitch torque. Keyboard thrust retains full requested authority while steering.
Reverse authority is reduced. Native wetness gates ordinary propulsion, so a dry
propulsor supplies no thrust. Kick is a separate bounded, cooldown-limited impulse
at the propulsion attachment; it can be used as an explicit laboratory impulse.

Pump and Unweight alter effective gravitational force. Defaults are 2.5× and
0.2× ordinary weight; both together request the configured neutral multiplier,
normally 1×. The multipliers are absolute targets. They preserve hull inertial
mass, rotational inertia and cellular gravity. The modifier is applied to the
hull **and every attached equipment body**. A released payload, anchor or drogue
immediately leaves the modified assembly and retains ordinary body gravity.
Restowed equipment rejoins the modifier on the next physical boundary. Brace
adds bounded angular resistance without locking attitude.

Ballast and owned compartment Water alter actual hull mass, custom local center
of mass and moment of inertia. The hull loading is recomputed absolutely from the
dry hull, ballast and complete Water receipt. Independently represented equipment
mass is never added to hull mass. Internal redistribution preserves linear
momentum and center-of-mass-frame spin angular momentum; a uniform reference
velocity does not manufacture trim torque. The collider origin remains fixed:
this is a discrete mass-map approximation, not a resolved actuator trajectory or
a model of positional recoil.

Laboratory ballast addition uses the local body-point velocity; removal uses
outlet motion. Native Water transfer uses cumulative ingress and discharge,
including equal throughflow with unchanged final mass. Inlet velocity is an
explicit estimate from available native flow. Exact integer Water ownership does
**not** establish exact coupled fluid/body momentum or energy conservation.

A native Water receipt survives rejection of an obsolete force packet after
identity validation. Absolute quantities and monotonic generation/revision
checks prevent duplicate loading. Restore initializes the saved mass map without
replaying historical ingress momentum. Fresh-owner admission reserves capacity
for full permitted ballast and all 168 compartment cells before accepting the
vessel.

The default density is 0.02 mass units per full Water cell. Position, velocity,
force and inertia use native cell-based units; they are not calibrated SI metres
or newtons. Rotation is planar pitch in radians.

## Final source process measurements

Both complete-source campaigns passed all 30 engine processes, including import
and the two separate voyage-creation processes. The original ZIP, report and
per-process hashes were checked independently after download. Selected receipts
and full-precision mechanical measurements are retained in
[mechanics-candidate8-evidence.json](mechanics-candidate8-evidence.json).

| Actual process | Assertions / semantic steps | Linux wall seconds | Windows wall seconds |
| --- | --- | ---: | ---: |
| Core hydromechanics, headless | 123 checks | 20.198 | 16.262 |
| Renaissance mechanics, headless | 435 checks / 7,679 steps across resets | 44.072 | 34.482 |
| Calm cruise, headless | 37 checks / 5,040 steps across three trials | 39.222 | 30.759 |
| Geometry invariance, headless | 43 checks | 1.773 | 1.670 |
| Paused checkpoint and continuation | 501 checks | 7.339 | 6.132 |
| Real Workbench / Physics Lab, graphical | 265 checks | 434.080 | 403.581 |

For the 7,559 ordinarily timed compact mechanical steps, p50 / p95 / maximum
were 4.810 / 6.196 / 9.477 ms on Linux and 3.728 / 4.631 / 6.082 ms on Windows.
The separate 120-step delayed-receipt sequence is not included in that timing
sample. These are bounded headless fixture timings, not graphical frame times or
target-hardware measurements.

Steady calm forward speed was 22.783 cells/s on Linux and 23.786 on Windows.
The full requested thrust/steering/Brace/Kick pilot measured 26.383 / 26.397
cells/s at 60 Hz input, and 26.256 / 26.293 at 15 Hz input, respectively. These
25-second controlled trials use the final 20 seconds for the steady-speed
measurement. They establish a calm-basin speed budget; the complete coast
journeys remain separate actual witnesses.

## Individually exercised mechanics

Both candidate 8 complete-source campaigns reran the behaviors below. The
custody table identifies the original reports; the packaged rerun is recorded
separately below.

| Capability | Meaningful witness | Practical boundary |
| --- | --- | --- |
| Buoyancy and equilibrium | Actual equipped vessel settles within a bounded draft; full and partial native displacement have independently checked units and restoring moment. | Exterior waterline is a bounded row-gauge approximation, not a pressure-field solution. |
| Forward, reverse and coasting | Actual hull gains forward speed, brakes and travels astern; neutral propulsion reaches zero and Water resistance reduces coasting speed. | Cruise figures describe the tested Workboat and calm basin, not every vessel/environment. |
| Steering and Brace | Opposite airborne torque directions; actual free spin decreases with Brace while remaining nonzero; wet thrust remains active. | No automatic upright servo or three-dimensional yaw/roll is supplied. |
| Pump and Unweight | Actual immersion increases under Pump and decreases under Unweight without changing inertial properties; simultaneous inputs return neutral. | Crest-timed skipping and hard re-entry under these exact inputs need a dedicated witness. |
| Ballast and trim | Actual mass, COM and inertia change; pure momentum checks include coasting-frame invariance and equal ingress/bilge. | Airborne ballast-transfer trajectory and internal actuator recoil are not resolved. |
| Anchor and Kick | Laboratory tether under thrust/Pump; a measured physical-anchor load with Unweight; nonzero actual Kick and cooldown. | Deliberate overload is proved by the pure tether law, not a measured runtime break/recovery campaign. |
| Payload release | Carry joints retire, inventory decreases, attached mass falls, and the same independent bodies remain present. | Each physical release does not have a separately measured angular-momentum residual. |
| Drogue | Real body deployment, reverse-thrust operation, native-water-dependent drag path and physical retrieval. | No paired braking-distance or stabilization-effectiveness comparison. |
| Flooding and bilge | Real asymmetric ingress raises inertial mass; full 168-cell flooding, loss of equilibrium and bilge-only recovery conserve external plus internal integer quantity. | Full flooding/recovery is isolated in calm Water, with 0.5 ballast on the Flooding Test Vessel. |
| Input and live parameters | Cancellation clears actual constant forces/torques; invalid cadence revokes held controls; configured neutral, angular damping and anchor attachment reach real body/force state. | Ctrl+S retains Workbench Save and neutral boat input; reverse plus Pump uses Ctrl+Down. |
| Geometry regression | An obscured side gauge no longer halves lift; known air remains distinct; equivalent rectangle covers produce the same integrated lift/moment. | Two unknown exterior gauges infer no support; drag still uses bounded samples. |
| Capacity and restoration | Invalid nonfinite parameters, excessive future loading, duplicate receipts and malformed release-grace data are refused; older optional settings restore explicit defaults. | This is not arbitrary live hull-topology or payload-inventory reconfiguration. |

The full-flood witness adds exactly 42,840 native quantity units, equivalent to
168 full cells and 3.36 mass units at the default density. Its 600-step fill
follows 180 settling steps; 360 bilge steps return all owned Water and restore
flotation without teleportation, Unweight or a pose reset. In the final Windows
run, the recorded hull y-position changes from 94.989 dry to 137.679 full, then
97.870 after bilge recovery; positive y is downward. At full loading the assembly
mass is 11.53 and downward velocity is 8.880 cells/s. Linux records the same Water
quantity and mass with corresponding y-values 94.387 / 140.352 / 97.283 and full
velocity 8.461 cells/s. Cross-platform trajectories are not asserted identical. The delayed-receipt
trial deliberately changes mass/trim after generating the native result:
the large first change rejects old force while retaining the Water receipt;
119 of 120 subsequent hull wrenches were admitted on both final-source platforms.

The Lab uses these same runtime APIs. The final candidate includes a witness that accepted
scheduled ballast/trim appear in untouched editors, unfinished Pump text and an
unapplied Kick draft survive passive refresh, Stop reports stopped, and explicit
Apply preserves the experiment's actual loading. The reviewed synchronization
performs no runtime writes or automatic Apply; it preserves focused editors,
open dropdowns and changed drafts. Candidate 8 additionally corrects two editor
increments that had rounded untouched gravity-ramp and tether-stiffness defaults.
Three new real-UI assertions require faithful display, accepted Apply, and
unchanged complete vessel/flood settings when no value was edited.

## Compound stress: precise coverage

The detailed source-bound
[mechanical qualification map](mechanical-qualification-map-candidate3.json)
records commands, measured counts and limitations for every requested combination.
The following classifications distinguish a dedicated runtime sequence from
coexistence inside the compound run.

| Requested combination | Demonstrated scope | Not established by that evidence |
| --- | --- | --- |
| Anchor + full thrust | 90-step actual forward/Pump sequence with laboratory tether. | Maximum-speed deployment or peak sustained constraint load. |
| Anchor + Kick | Actual bounded impulse with tether deployed. | Measured peak impulsive tether response. |
| Anchor + Pump | Dedicated sequence and 640 Pump-held compound steps. | Ground-contact envelope or peak-load limit. |
| Anchor + Unweight | 120-step physical-anchor sequence; measured end load; compound laboratory tether. | A load envelope across all attachment/slack settings. |
| Anchor + rough Water | 1,800 real rough-water steps with laboratory tether. | Deliberately forced runtime break and recovery. |
| Unweight + crest + Pump | Repeated gravity cycling in driven Water. | Input aligned to a measured crest followed by a qualified hard re-entry. |
| Grounded + Pump | Shared runtime support. | Dedicated grounded-Pump contact witness. |
| Maximum ballast + full thrust | Compound ballast cycle reaches the configured maximum while thrust varies. | Sustained maximum-ballast/full-thrust comparison. |
| Extreme trim + rough Water | Initial trim 0.8 and varying trim under actual forcing. | An isolated extreme-trim stability envelope. |
| Ballast change airborne | Pure mass laws plus separate airborne and ballast controls. | A dedicated airborne mass-transfer trajectory. |
| Drop Weight during rotation | Two releases during torque/rough-water excitation. | Release-time angular velocity and angular-momentum residual for each payload. |
| Drop Weight while anchored | Two payloads released with laboratory tether retained. | Peak constraint-load change across release. |
| Drogue + reverse | 90 actual reverse-thrust steps with device deployed. | Comparative stopping distance. |
| Drogue + rough Water | Deployed physical drogue throughout the compound segment. | Comparative stabilization or peak tether load. |
| Flooding + Pump | Real inlet/bilge throughflow while Pump cycles. | Isolated retained flooded-mass Pump response. |
| Flooding + Unweight | Real throughflow while Unweight cycles. | Isolated retained partial/full-water Unweight response. |
| Flooding + extreme trim | 120 lagged-receipt trim/inlet steps plus compound operation. | Maximal-trim flooded equilibrium. |
| Flooding + Drop Weight | Real exchange and two releases in the same runtime. | Isolated release from a fully flooded, rotating vessel. |
| Bilge + rough Water | Bilge operates during rough forcing; full recovery is separately measured in calm Water. | Fully flooded recovery under rough forcing. |
| Multiple vessels/payloads | Two actual vessels, independent Pump and inventories, each releasing one payload. | Large-fleet scaling or a long-duration leak campaign. |

The compound segment uses a real bounded Water actuator: amplitude 30, period
64 ticks, current -2, region 16×150 at (320,80). It issues 640 Pump-held, 560
Unweight-held and 600 Brace-held steps, 18 Kick edges, two payload releases,
four ballast changes and varying independent thrust, torque and trim.
Every observed part pose and linear velocity remains finite; mass, inertia and
tether loads remain finite.

In candidate 8, cumulative ingress equals discharge exactly on each platform:
56,871 quantity units on Linux and 56,478 on Windows, with zero final internal
quantity on both. Bilge rate 18 exceeds inlet rate 8. This is a useful
rough-water **throughflow** witness, not retained full-flood recovery. Final
anchor/drogue loads are zero and break count is zero; neither proves that the
tethers were continuously taut or records a peak-load envelope.

## Constraints, equipment and lifetime

Each vessel starts with five real rigid bodies, ten native collision proxies and
eight actual carrying pin joints: one hull, two payloads, an anchor and a drogue.
The laboratory anchor and both equipment tethers use a unilateral bounded
implicit spring-damper force law; they are not extra Rapier rope joints.

The compound measurement begins after drogue deployment, at five bodies and six
carry joints. It ends at five bodies and two joints after both payload releases.
The laboratory tether remains deployed. Two-vessel operation admits ten bodies
and twenty proxies; after one payload release per vessel it retains ten bodies
and twelve actual carry joints. These are observed owner counts, not fabricated
global Rapier counters.

Physical anchor and drogue retrieval changes eight carrying joints to four and
back to eight, reattaching only close to the authored cradle. The witness permits
a 5.1-cell observed tolerance. Paused restoration preserves real part poses and
velocities and then continues for 60 physical steps. Collision immunity on
release lasts at most 0.2 seconds; its elapsed state persists. Restowing an anchor
must not reinstate permanent collision immunity against a mature detached payload.
The repaired voyage witness also checks that maturity survives fresh-process
reopening.

All five profiles construct and advance; additional deploy/drop/reset cycles
retain the expected bounded roster. This does not establish an engine-global
absence of leaked objects over many hours. Payloads are a finite existing roster:
there is no live refill or unbounded spawning.

The Renaissance fixture completes 7,679 semantic steps across resets.
Its measured compound run is 1,800 steps / 30 simulated seconds; the longest
same-vessel lifetime in that fixture is 1,984 steps / 33.067 seconds including
settling and deployment. These must not be labelled a long soak.

The final candidate 8 end-to-end journeys reached the principal world's
destination on both hosted platforms: the fixture reports 16,964 native and
physical steps on Windows, and 16,997 on Linux. These are already journey deltas
from the fixture's captured start counters. Each crossing log has 123 records,
including its initial region, and 122 actual forward 64-cell transitions. The
one-actor/five-body/eight-joint roster remains unchanged. These journeys are much
longer than the compact compound test, but do not exercise every advanced feature
continuously or measure long-term memory growth.

## Persistence and cross-lane adversarial review

Candidate 4's full fresh-process voyages identified a real mismatch in exact
paused native state. Republishing an unchanged paused body cleared/reinstalled
its mask and woke retained Wave activity. Candidate 5/6 adds a paused-only
read-only raster path guarded by exact physical state, ignoring only publication
serial. Ordinary resumed preparation and every genuine physical-state change
retain the normal mask, material, displacement and wake operations.

The body-bearing regression checks 33 unchanged paused publications, paired
ordinary continuation, subpixel translation/rotation, velocity-only changes,
roster refusal and real Water under a temporarily moved/restored body. Independent
review caught an invalid initial fixture attempt to paint Water through an
active body mask; it was corrected by moving the body aside, painting legally,
then returning it. The unchanged production write guard remains intact.

The corrected old-runtime negative control completed 501 checks with exactly
34 intended paused-state failures and no unexpected failures. A source-matched
GCC14/O0 diagnostic build then completed 501 checks with zero failures. This is
causal diagnostic evidence. The pinned candidate 5 Windows release subsequently
passed all 501 checks and both full fresh-process voyages (76 compact / 79
principal checks, with 120 continued physical steps each), in
[job 142336896456](https://github.com/techrote/cybersand/actions/runs/46555591909/job/142336896456).
Both candidate 8 complete-source campaigns independently pass those same
checkpoint and voyage witnesses. Its independently extracted Windows application
also passes them, with the exact upstream source report bound into the receipt.

Live voyages persist real compartment quantity, loaded mass properties, every
physical part's pose and velocity, ballast, trim, equipment topology and release
grace. Held controls restart neutral. Rapier solver warm-start caches are rebuilt,
so future rigid trajectories are not promised bit-identical. Live voyage
persistence currently requires Wave Flow. Native codec equality alone does not
qualify application continuation.

## Actual Windows package boundary

Candidate 5 passed its complete Windows source campaign and sealed an evaluator,
but the first real owner-entry attempt failed before importing or launching the
game. Independent archive extraction and PowerShell VerifyOnly had both passed.
The actual Windows PowerShell process could not resolve `Get-FileHash` during the
launcher's manifest hashing. This illustrates why source execution and
VerifyOnly are not substitutes for launching the extracted application.

The [negative package record](owner-launch-candidate5-negative.json) retains the
original artifact identity and independently verified hashes of all three logs.
Candidate 7 replaced only that command with the verifier's existing .NET stream
SHA256 pattern, with both stream and algorithm disposed. Candidate 8 retains
that repair unchanged. Independent source
review confirmed that verification, source binding, isolated-copy creation,
import, smoke execution and the post-launch seal check remain unchanged.
Candidate 7's [extracted job 142387383020](https://github.com/techrote/cybersand/actions/runs/46564670288/job/142387383020)
subsequently passed both actual owner-entry iterations and the complete scoped
extracted campaign: all 28 natural code-zero processes, copied-module inspection,
deliberate altered-source refusal, and restored-payload verification. The original
ZIP and all process-log hashes were independently checked after download. The final
candidate 8 independently passes the same complete scoped package gate. Its
extracted report binds the exact previously verified Windows source report
`406b78238e292c8d63a1dd0cc9d82232ba5bc70fd6e9843ac504ffe3a020df7c`.
All 28 original gameplay/import logs match their declared hashes and show natural
code-zero completion. Both actual owner-launch logs carry the Boat completion
marker and correct source/native identities; all four import/game stderr files
are empty. Actual copied-module inspection verifies the packaged GUI executable,
VC runtime, native extension and pinned Rapier DLL. Deliberately altered
`pixelboat_controller.gd` is refused, and restored bytes verify again.

The module-inspection process is deliberately stopped after successful
inspection; it is a separate bounded probe, not one of the 28 natural gameplay
completions. No intermediate candidate package is substituted for candidate 8.
Original identities for launch, module, tamper and restored-verification receipts
are retained in [mechanics-candidate8-evidence.json](mechanics-candidate8-evidence.json).

The extracted Windows campaign again passes 435 mechanical checks / 7,679 steps
in 45.082 seconds, 37 cruise checks / 5,040 steps in 39.603 seconds, and all 265
graphical Workbench/Lab checks in 441.773 seconds. Both compact and principal
fresh-process voyages pass, with 76 and 79 reopen checks respectively and 120
continued physical steps each.

## Remaining physical and engineering limits

The intended owner evaluation must still judge ordinary forward/reverse feel,
steering strength, wave-skipping/re-entry, camera, rough-water readability,
grounding and impact recovery, maximum-speed anchor deployment, and the practical
usefulness of the five vessel profiles. No hosted or headless receipt establishes
60 FPS on the owner's TITAN RTX.

The specifically unproved compound cases remain identified above. Other explicit
approximations are exterior row-gauge waterlines, bounded surface drag samples,
estimated incoming Water velocity, instantaneous mass-map redistribution,
hydrostatic local-compartment relaxation without a slosh velocity field,
and force-based tethers rather than a general rope solver. There is no hull
fracture, trapped-air, heat/solute or three-dimensional stability model.

Candidate 8's source principal-world graphical witnesses measured approximately
1.92 rendered FPS on hosted Windows and 2.95 on hosted Linux, using the supported
compatibility configuration. The separate headless journeys measured simulation
throughput, not graphical performance; their `render_fps` fields must not be used
as presentation claims. These hosted results do not qualify responsive target-GPU
presentation. Godot static-memory counters are not total process RSS.

Acceptance remains **HOLD pending owner physical Windows evaluation**.
The passing final source matrix and independently extracted package establish a
coherent automated candidate. They do not erase the explicitly bounded proofs,
qualify the owner's physical hardware, or authorize a mainline merge.
