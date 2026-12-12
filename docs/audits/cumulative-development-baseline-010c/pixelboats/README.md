# PixelBoats cumulative 010C: source-bound recovery and application qualification

The selected CP13 boats operate inside the actual cumulative Workbench on the
shared final 010C native module. Ordinary piloting, native Water forcing,
flooding and bilge, physical depth control, towing, original cargo delivery,
continuous harbour rescue and the supported Survey submerged route pass their
executed original physical predicates. Wave and the supported cumulative B2
voyage domain survive separate-process reopening with exact paused native
state before real continuation. This is bounded hosted qualification. The
owner's ocean-performance acceptance remains open. A bounded comparison also
identifies **44.38% lower native throughput in the complete cumulative
checkpoint than the selected CP13 source**; the introduction point is not isolated.

The [canonical owner guide](../../../operations/pixelboats-cumulative-010c.md)
gives every ordinary launcher route, original map, vessel, control, Water Lab
route and limitation. Mission 010A owns the product executable; this directory
contains evidence and source identities, not a standalone vehicle executable.

## Exact source and runtime

| Item | Executed identity |
| --- | --- |
| Cumulative starting product | `b9c2bce5da53e061b402cc9865c7cfef3d58e0b7` |
| Final executed application | `0be0eaf1a7a30e714e8d55819696434d829f5d13` |
| Final executed tree | `5aa5b592751945f944e4b65aab0417165069de1e` |
| Native build source | `cb00a33e008fc418bbbf1ccf28edb7c203925adb` |
| Native build tree | `db0b0c0d320190829f09a2ed63ca705cda24f415` |
| Public recovery source checkpoint | `544f9aa195d28358c225623be6dbe22d734a9eb7` |
| Native module SHA256 | `2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8` |
| Native bytes | 9,070,960 |
| Rapier module SHA256 | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` |
| Godot / Rapier | 4.7.2 official / 0.35.2 |
| godot-cpp source | `101ae38034304346a46ea9ea84ae156d3e860496` |
| Host | Linux 6.18.64, glibc 2.41, 9 logical CPUs, Xeon Platinum 8370C at 2.80 GHz |

Only the portable class registry changed between the native build source and
the final application freeze; it does not change the compiled native code.
The native module was built from all twenty translation units with GCC 14.2,
`-O3 -DNDEBUG -fPIC -shared -pthread -fno-math-errno` and the recorded
godot-cpp archive. This toolchain differs from the pinned owner/Windows
campaign and is not a substitute for it.

[Runtime receipt](provenance/final-runtime-receipt.json),
[complete compile receipt](provenance/final-native-compilation.json), and
[executed source-file hashes](provenance/executed-source.json) bind the actual
producer, consumers, fixtures and shared World. Every fixture run checks the
application HEAD, module SHA256 and tracked product diff before and after its
case. All final cases use an empty tracked product diff. User data, config and
cache directories are separate per case. No final source or native edit was
made during these measurements.

## Authenticated donor choice

| Source | Identity and retained purpose |
| --- | --- |
| CP13 selected consumer | `519482693611b1d5602218f5b77219cc10b12a69`, tree `815da50a7ebb35fc4dc0e9cbd4cd705fe7ca9631`, PR [#968](https://github.com/techrote/cybersand/pull/968), `renaissance/pixelboats-maritime-004` |
| CP10 maritime implementation | `670855ce1442411cce0728fd4e4634bc682529c6`, tree `41e364d9c8efafce715404f853b1b7b5b479ae95` |
| CP05 historical fallback | `49bbb4b5eeeb67257dc59544782b0ff0c9004b36`, tree `4528583d1d1430bded929afdc8abcd45b8631255`, PR [#940](https://github.com/techrote/cybersand/pull/940) |
| Shared donor ancestor | `2e8d81dd9510657e537e52a6e9e493e9576bf89c` |

The 12 December refresh found CP13 still at the observed branch head. Selection
rests on the useful maritime equipment and restored controls, with original
Windows source and independently extracted application execution, rather than
head recency. The CP13 campaign
[47661022521](https://github.com/techrote/cybersand/actions/runs/47661022521)
finished **failed, 13/17 jobs passed**. Native/build, Windows source/extraction,
four extracted expedition entries, Archipelago/Trench journeys and Linux Cargo
passed. Linux compact Reef refloating, both full Reef journeys and Windows
Cargo remained failed. The older CP05 campaign
[47553140215](https://github.com/techrote/cybersand/actions/runs/47553140215)
succeeded and remains an authenticated fallback source, not a second bundled
product.

The [owner report](https://github.com/techrote/cybersand/pull/968#issuecomment-7459026511)
recorded **5–12 rendered FPS on TITAN RTX and failed interactive acceptance**.
Restoring the Water controls did not close that acceptance failure. See the
[authentication receipt](provenance/donor-authentication.json) and
[successor/owner refresh](provenance/successor-refresh.json) for the fetched
metadata and original campaign observations.

## Implementation and common interfaces

The earliest boat consumer recovery is scoped commit `c4ed549a4` (director
integration `0ba7d729f`): 22 scripts, 46 original fixtures, four native consumer
includes, four headers and six native fixtures. Later scoped fixes preserve
Workbench Quick Actions, actual Water-law metadata, compact telemetry,
readback identity, exact tank-v1 sampling and current voyage validation. The
canonical guide lists their director integration commits; current voyage
adaptation is `cc7972f82` / director `b1fb8915c`.

The native consumers call the admitted shared `set_water_driver`,
`get_water_driver`, `get_pixelboat_flooding_state`,
`restore_pixelboat_flooding_state` and `capture_pixelboats_checkpoint` APIs.
They read actual material, fractional Water, carrier velocity and body masks.
Withdrawal precedes compartment acceptance; discharge is constrained by real
external capacity. Water changes actual mass, centre of mass and inertia.
Tow forces retain both original bodies, equal/opposite force and moment,
finite winch work and release/break limits. Nothing supplies scripted poses
or a second Water owner.

Shared World and custody admission came from mechanical authority 010B:
`2146dce5939647a7a32f1bc9936b579226d142fa`,
`d4401d863d6015855b6a4d98a51bf798cdd268ea`,
`bd90d8523ab28185baec319c15c78675080cf724` and
`c8f5625833b0df2ec3aab7c8024552ab55313642`.
The director reconciled them with the cumulative adapter. The boat lane did
not replace the shared World or import donor PressureFlow kernels. Cumulative
per-column occupied-mask bounds already superseded the CP12 query-cache delta.

Existing `MechanicalTerrain` ownership dispatches the original tank-v1
sampler, including fixed fluid gravity 156 independent of Pump/Unweight.
Ordinary boats use the CP13 sampler. The
[tank adapter source receipt](provenance/tank-v1-adapter-source-receipt.json)
records exact donor-body identity after indentation. A separately reran the
original amphibian fixture on the final module; its 33 checks passed. Ordinary
boat hydromechanics is an explicit opt-in on the stable Workbench body contract
and does not require compact/debris M5 transitions. Native capture and Wave
driver mutation retain coherent-registry and mechanical-lease custody guards.

## Final functional and physical cases

All entries in this table executed on the final application/module identities
above. Counts include repeated per-tick checks; they are not distinct scenario
counts. Full raw output and structured terminal records are under
[final-functional](final-functional/summary.json) and
[final-operations](final-operations/summary.json).

| Original fixture / explicit cumulative adapter | Actual result | What completed |
| --- | --- | --- |
| `test_pixelboats_water_driver.gd` | 269 checks, 0 failures | Native forcing, wake and actuator admission |
| `test_pixelboats_workbench.gd` | 276 / 0 | 22 ordinary physical phases, controls, focus rearm, ballast, live terrain edit, Wave/current/inertial material coupling |
| `test_pixelboats_flooding.gd` | 12,653 / 0 | 1,801 native ticks with real compartment transfers |
| `test_pixelboats_flooding_workbench.gd` | 71 / 0 | Asymmetric ingress, loading/COM, wet replacement refusal, Unweight/Brace, true bilge and dry retained Water Apply |
| `test_pixelboats_cumulative_pressure_checkpoint.gd` | 663 / 0 | Standard PF and B2 current-format checkpoints, exact paused bytes/masks, 64-step matched continuation, eight foreign-custody negative cases per law |
| `test_pixelboats_towing.gd` | 44 / 0 | Original coupled tow and salvage mechanics |
| `test_pixelboats_marine_operations.gd --marine-case=depth` | 5,355 / 0 | Real tank-controlled descent, second-depth ascent, emergency emptying |
| Same original, `--marine-case=rough` | 3,313 / 0 | Breach loading and bilge refloat under actual rough-water forcing |
| Same original, `--marine-case=impact` | 101 / 0 | Actual contact-driven persistent breach damage |
| `test_pixelboats_maritime_equipment.gd` | 33 / 0 | Original cargo lifted, transported, released and delivered with unchanged body/mass/roster |
| `test_pixelboats_pressure_bulk_mechanics.gd` | 481 / 0 | Actual B2 occupancy, native profile readback and the original maritime vessel population |
| `test_pixelboats_voyage.gd` | Creator 33 / 0; fresh reopener 76 / 0 | Exact paused Wave continuation and resumed physical operation in a different process |
| `test_pixelboats_cumulative_pressure_voyage.gd` | Creator 41 / 0; original fresh reopener 60 / 0 | Current B2 identity, exact native/compartment/mask custody, live tow and conserved continuation |
| `test_pixelboats_harbour_rescue.gd` | 6,743 / 0 | Original damaged unpowered casualty towed into shelter, repaired, pumped and released |
| `test_pixelboats_submerged_navigation.gd` | 6,506 / 0 | Default supported Survey powered underwater travel, finite shared trim/depth pump budget, ascent and emergency surfacing |

The ordinary Workbench run completes real native and physical steps in each
phase. Headless `render_fps` fields from that original fixture are not used as
presentation-performance evidence.

The wet Water Apply witness retains exactly 11,756 owned quanta, hull mass
4.422039 and paused physical hash `4320fa9f861a7925` across refusal, with
unchanged generation and clocks. Real bilge returns the inventory to the
external World. Dry retained Apply then admits three native substeps, zero
owned Water and the dry mass 3.5. Its freshly paused rig has no completed
mechanical flooding observation yet, so the post-Apply check reads the actual
native capsule.

The depth run holds means near 155.70 and 119.13 cells at its two requested
depths, then resurfaces near 98.26 through tank discharge. The rough-water run
loads the damaged hull down to mean y238.93 and recovers it to mean y106.11
while retaining its 0.85/0.45 breaches. These are original physical observations,
not substituted trajectories.

Cargo delivery advances 2,715 native / 2,716 physical ticks. The original
2.6-mass cargo is lifted from y389.99 to y308.43 by finite winch work 13,163.74,
transported 426.57 cells and settles inside the receiving cradle. Harbour
rescue advances 2,424 native and physical completions, tows the original
casualty from x361.84 to harbour x189.80, and pumps it empty through F9 repair
and bilge controls. All eleven original bodies and exactly 25,348,530 Water
quanta remain accounted for.

## Continuation domains and original-contract differences

Cumulative maritime pressure voyages are explicitly **C1024, ballistic
construction enabled, B2 pour0, B2 inertia off, gas cadence1, atmosphere
recheck0, atmosphere threshold16,384**. Their actual native identity is
**CYPS4 / physical hash4** for both standard PF and B2. B2 is independently
bound by the law, construction options and native bytes. Later pour, inertia
or gas settings remain usable for physical evaluation; Main clears voyage
admission when those settings leave this continuation domain. These results
do not qualify saves for all twelve Water Lab profiles.

The separate cumulative adapters override only the exact donor version
predicate, assert the actual native method/capsule identity, and retain the
original physical and continuation checks. The B2 result records
`original_donor_version_predicate=false`. Old donor **CYPS8/hash8** data is
explicitly refused; it is not reinterpreted or migrated by changing a label.
Cumulative hash8 belongs to material primitives and is not the donor B2 format.
The original pressure fixtures remain unchanged.

Public flooding restore now accepts the exact current dry dictionary only,
at a completed native boundary with no foreign custody. Nonzero inventory
belongs to the paired private native World checkpoint. The donor fixture that
removes `transfer_ledger` and `tank_credit` before a public restore has an
obsolete admission expectation. Its unchanged original failure must not be
reported as a passing physical assertion. The [unchanged original reruns](final-original-contracts/summary.json) produce
these exact failed expectations:

| Unchanged original | Actual terminal result | Exact failed boundary |
| --- | --- | --- |
| `test_pixelboats_pressure_checkpoint.gd` | 663 checks, 1 failure, exit1 | B2 expected donor native format8; cumulative uses its actual current identity |
| `test_pixelboats_marine_flooding.gd` | 24,896 checks, 2 failures, exit1 | Two legacy dictionaries without transfer ledger/tank credit were expected to migrate through public restore |
| `test_pixelboats_pressure_bulk_flooding.gd` | 12,451 checks, 2 failures, exit1 | One incomplete legacy restore and the old B2-specific hash8 expectation |
| `test_pixelboats_pressure_voyage.gd` two-profile parent | 202 aggregate checks; parent failure, exit1 | Standard creator40/0 and reopener60/0 pass. B2 creator40/1 fails only its old format predicate; its separate reopener60/0 completes exact continuation |
| Same original, direct `--pressure-solver pressure` | Creator40/0 and reopener60/0, exit0 | Supported standard PF also passes the direct one-profile invocation |

The direct standard invocation repeats that profile from the two-profile parent;
it is not counted as additional scenario coverage. No other physical,
conservation or custody predicate fails in these original boundary reruns.
Their process failures remain process failures. The current-domain adapter
passes above do not relabel these originals as passing. Wall timings from this
boundary batch are not performance evidence: the isolated donor build was
allowed to proceed concurrently.

The early full-module run at `c37afac8b782e0967b30c744173b4d2a140189d2`
(module `d974974315b27dc275e47dd81ecd3da100cea1241a6f2db2805961bb45dfd0d0`)
had one failure in the newly added post-dry-Apply observation check. Actual dry
Apply succeeded; the test incorrectly interpreted an as-yet absent rig receipt
as a Water quantity. `5f19efe71` / director `9d4013257` checks the paused native
capsule instead. The original failure and full log remain under
[early-combined-core](early-combined-core/summary.json). It is not erased or
misclassified as a physical Water-conservation failure.

## Ocean, rendering and performance scope

The clean original graphical `test_pixelboats_large_world_display.gd` passes
**447 checks / 0 failures**, process exit0 and no ERROR diagnostics. It uses
**Long Coast, 8192×1024**, one actual motor boat with five physical bodies and
eight joints. Root/A/C reported all other mission lanes idle and root retained
the source/module freeze throughout the two ocean invocations. Rendering is
OpenGL4.5 Compatibility on **Mesa25.0.7 llvmpipe / LLVM19.1.7**, a hosted
software renderer. The record is [final-ocean-dummy](final-ocean-dummy/summary.json).

| Measured live-play quantity | Actual clean result |
| --- | --- |
| Rendered FPS | **4.540**, 158 frames in 34.803313 seconds |
| Native simulation progression | **5.172 steps/s**, 180 completed native ticks |
| Physical progression | **5.172 steps/s**, 180 completed physical ticks |
| Frame interval p50 / p95 / p99 | 185.953 / 396.700 / 553.595 ms |
| Native step cost p50 / p95 / p99 | 92.747 / 209.888 / 381.139 ms |
| Coupled completion interval p50 / p95 / p99 | 180.025 / 384.288 / 525.191 ms |
| Texture upload p50 / p95 / p99 | 8.501 / 49.671 / 80.375 ms |
| Requested / observed native workers | 4 / 4 |
| Startup plus actual far-edge authoring | 75.676096 seconds, separate from measured play |

This is poor hosted interactive throughput. It does not close ocean-performance
acceptance. The hull advances from x168.00 to x228.36 under actual input. The
fixture also verifies native far-edge paint, ten distinct material views,
continued offscreen native/physical owners, stable body/joint counts and
retirement with the worker thread joined. Its ten landmark images deliberately
inspect static bed material through real post-draw crops and native probes;
they are not owner-facing interface screenshots or full-route traversal.

The [first invocation](final-ocean/summary.json) also passes its physical/display
predicates (445/0, process0) but its harness returns1 because this host has no
ALSA device. Godot emits `ERR_CANT_OPEN` and falls back to Dummy audio. That raw
failure is preserved. The clean repetition adds only `--audio-driver Dummy`;
fixture source, native module and every physical/display threshold are unchanged.
No other diagnostics were filtered. The first measured interval was 4.083 FPS
and 4.867 native steps/s; it is kept separately and is not averaged into the
clean result. Exact command transcriptions and Xorg logs accompany both runs.

The original `test_pixelboats_pressure_workbench.gd` passes **1,834 checks**
with both actual principal pressure consumers complete. It runs the same
authored **Archipelago, 8192×1024, eleven bodies**, with four requested native
workers, selected native solver receipts and no Wave actuator. It retains
exactly **208,066,740 external-plus-owned Water quanta** through both measured
windows, actual propulsion and offscreen continuation. See
[final-pressure-ocean](final-pressure-ocean/summary.json).

| Headless principal profile | Completed native / physical ticks | Measured wall seconds | Physical completions/s | Native cost p50 / p95 / p99 ms |
| --- | --- | --- | --- | --- |
| Standard PressureFlow | 179 / 180 | 36.454233 | 4.938 | 156.370 / 287.327 / 380.243 |
| Historical maritime B2 | 181 / 180 | 31.940356 | 5.636 | 126.800 / 196.902 / 255.461 |

Both explicitly report `rendered_fps=null`. These single headless Archipelago
windows are not a rendered-FPS result and cannot be ranked directly against
the graphical Long Coast/five-body workload. The changing count of occupied
Water cells after settling is an actual response to the different laws, while
total Water remains equal. The ordinary live controls allow the owner to
select and compare the same environment with the supported laws.

The unchanged original native Long Coast cohort,
`test_pixelboats_large_world_native.gd -- --canvas=long_coast`, passes **1,135
checks**. It uses the actual finite 8,388,608-cell scene and Wave driver, two
native substeps, four workers, **64 warmup and 128 measured native ticks**,
with no rigid bodies or GPU. At the final source it measures **28.507 native
steps/s**, native step p50/p95/p99 **29.668/64.336/86.564 ms**, and native packet
p50/p95 **0.466/2.822 ms**. There are zero whole-world fallback packets and 127
bounded local seam edits. Its 184,079,374-byte native checkpoint survives disk
reopen and sixteen exact four-worker/one-worker continuation steps. This is
native World/driver continuity, not the omitted principal vessel/UI voyage
roundtrip. See [final-native-principal](final-native-principal/summary.json).

### Bounded matched donor comparison

Specialist A independently builds exact CP13 source
`519482693611b1d5602218f5b77219cc10b12a69` under the same hosted toolchain and runs
one original native principal case and one original graphical case. Its native
module SHA256 is
`41043cc15dc48591efa0f0da4be9270a8411b6c6ddb6623302127c06eacb05d2`
(5,880,032 bytes). Both cases pass (native1,135/0; graphical495/0).
[Exact paired receipts and source inventory](../cp13-ocean-comparison/README.md)
remain attributable to that independent lane; C independently reduces the raw
terminal metrics.

| Matched original native Long Coast cohort | CP13 donor | Complete cumulative checkpoint |
| --- | --- | --- |
| Native throughput | 51.248399 steps/s | 28.506678 steps/s |
| Wall time for 128 measured ticks | 2.497639 s | 4.490176 s |
| Native step p50 | 18.300 ms | 29.668 ms |
| Native step p95 | 22.812 ms | 64.336 ms |

**Observed native throughput is 44.3755% lower**, and the measured interval is
79.7768% longer in the cumulative checkpoint. This is a substantial observed
regression between the two complete source checkpoints. The percentage
describes one quiet matched native window per checkpoint. All twenty recorded
workload/frontier values match: warmup and measured tick population, worker
count, Water quantity/cells, packet bytes, no full-refresh fallback, captured
clock and resumed continuity. Wave parameters and common Wave defaults match.
The full construction dictionaries are not identical: the derived
`workbench_pressure_large_repair` readback differs false/true because it reports
the common head-repair budget relative to 4,194,304 cells. The fixture does not
request a large repair and active Wave parameters are identical; that disclosed
PressureFlow budget field is not silently discarded from the comparison.

This pair does **not isolate the introduction point** among prior cumulative009
changes, common adapter integration, build/code-layout effects or this mission's
vehicle recovery. It is not evidence of a newly designed Water algorithm.
Both source builds use Godot4.7.2 and the same authenticated Rapier dependency
`e2be5d…`; this deliberately substitutes CP13's historical Rapier LFS dependency
`566e68…` for platform comparability. No owner-hardware equivalence is claimed.

Graphical CP13 records 5.9509 FPS and 4.9591 native steps/s; cumulative records
4.5398 FPS and 5.1719 native steps/s. Those rendered workloads are **not matched
in view size** despite the same requested window and display wrapper: CP13
world crop1713×964 / camera960×540 versus cumulative1409×793 / camera480×270.
No FPS-regression percentage or rendering-causality conclusion is drawn.
The optional compactor is off in the donor. The scope ends at these two pairs;
no renderer or numerical Water redevelopment follows from this diagnostic.

The optional CP13 journal compactor was **off by default** and enabled only by
`CYBERSAND_RENDER_PENDING_COMPACT=1`. Its shared journal rewrite lacks cumulative
ACK/recovery/publication qualification; no algorithm incompatibility was
established. Both the donor default and cumulative worker take full-refresh
recovery at journal pressure. The donor's finite tile-grid metadata budget
is retained with cumulative immutability and monotonic generation/ACK rules.
The pure helper is dormant. The optional compactor mode is unavailable and its
specific fixture now requires the real capability explicitly. Its omission
alone does not prove a regression from donor-default behavior.

## Earlier algorithm and construction evidence

The exact CP13 native header population passes **2,903 hydromechanics checks**
and **188,819 compartment checks**, including 12,600 relaxation ticks and
10,000 transfer cycles. ASan and UBSan pass these populations with leak checking
disabled. The initial LeakSanitizer fatal under host ptrace is preserved; leak
validation is not claimed. See [native-headers](native-headers/receipt.json),
[initial sanitizer failure](native-headers/sanitizer-receipt.json) and
[ASan/UBSan receipt](native-headers/asan-ubsan-receipt.json).

The unified native hydromechanics population passes 3,007 checks with retained
tank-v1 assertions. Its relevant headers and fixtures are byte-identical
between that integration and the final source:
[exact comparison](provenance/native-header-final-equivalence.json).
The actual earlier combined runtime separately passes hydromechanics143/0,
geometry43/0, cavities565/0 and worker23/0; their raw logs remain in the early
runtime directory with that runtime's distinct identity.

Construction/source checks additionally passed the original renaissance
contracts (199,384 checks, 112 scene/canvas pairs and 11 experiments), seven-size
rectangle sweep (253), canvas contract (53) and the new applied-Water metadata
fixture (25). Those are construction/value-only evidence, not physical ocean
traversal or frame-rate measurements.

## Fixture custody and omissions

[Final source custody](provenance/final-fixture-source-custody.json) records all
49 boat fixtures: 40 original files are byte-identical, two differ only at EOF,
four have explicitly scoped cumulative adaptations, and three are new named
metadata/current-format fixtures. The four changed originals are Workbench
(persistent controls/shelf), flooding Workbench (wet/dry Apply), large display
(optional capability telemetry), and optional compact display (requires real
capability). No original physical refloat/travel threshold or deadline was
relaxed.

Not qualified by this lane: the owner's hardware, Windows execution on the
final source, full principal ocean voyages or large-world vessel/UI live-save roundtrips,
optional Tug submerged navigation, the historical Reef refloat/journey failures,
the Windows full Cargo deadline, compact/debris M5 destruction, an old CYPS8
migration, all-profile continuation, or opt-in render-journal compaction.
Original four expeditions and maps remain accessible. Long-route failures,
exact-cell-boundary sampling alias, deep PF outlet-capacity limits and extended
submerged expeditions remain explicit residuals. This planar numerical model
does not claim resolved CFD or exact global fluid/body momentum conservation.

No standalone vehicle packaging, production-runtime promotion, mainline merge,
duplicate CP12 mask cache, numerical PressureFlow redevelopment or new vehicle
architecture is part of this contribution.

## Reproduction and evidence handling

Run the named scripts in the actual cumulative `godot` project with the recorded
native module and Rapier present. Use `godot --headless --path godot --script
res://tests/<fixture>` for the headless cases. Marine variants append
`-- --marine-case=depth`, `rough` or `impact`. The current pressure-voyage
adapter defaults to B2; the standard profile is selected with
`-- --pressure-solver pressure`. Graphical large-display execution requires
Compatibility OpenGL and an actual X display; use `--audio-driver Dummy` on
this audio-less host. Set `CYBERSAND_SOURCE_REVISION` to the actual checkout
identity and `CYBERSAND_PIXELBOATS_OUTPUT` to a case-specific evidence directory.
Keep XDG data/config/cache directories isolated.

A pass requires the fixture's terminal result, process exit and absence of
unexpected diagnostics, not merely successful startup. Raw console and
structured terminal files are copied unchanged. `original-run-receipt.json`
retains the original absolute paths; adjacent `summary.json` only relocates
those artifact paths for review. No voyage blobs, module binaries, generated
UIDs or user data are committed. The final audit manifest hashes each included
evidence file. Screenshots remain separately identified by the original
fixture's byte hashes and are not substituted for the physical receipts.
