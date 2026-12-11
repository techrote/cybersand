---
title: Cumulative 009 Water recovery and resulting-source evidence
status: Current
document-kind: audit
scope: Authenticated Wave and Fast Lip recovery, ordinary Workbench controls, diagnostic native configuration and explicit remaining physical qualification gaps
last-reviewed: 2026-12-11
related-documents: [../../operations/workbench-water-lab.md, ../../architecture/wave-flow-v1.md]
---

# Cumulative 009 Water recovery

The common foundation now exposes the recovered Fast Lip reference through the
ordinary Water Lab, retains all eleven Water Dynamics profiles and adds a
separate Raw Wave reference. Actual Workbench Apply, numeric PF pour, prepared
native capacity, nonempty-cell retention, visible performance instrumentation
and collapsed-shelf access have resulting-source evidence. This is an
intermediate Draft/HOLD source checkpoint. Original owner Waterwall physical
populations and deferred PressureFlow defects are not declared resolved.

The [machine-readable receipt](water-recovery-receipt.json) contains full commit
and tree identities, runtime and fixture hashes, commands, named test
populations, original failed-attempt hashes and screenshot hashes. Each result
names its executed source; later application changes are not attributed to the
original build/import commit.

## Authenticated source and recovery decisions

| Donor | Selected implementation | Treatment |
| --- | --- | --- |
| #672 Waterwall spill | `5c415245b6ccf45168a60f0afb5e3626618795b7` | Existing native spill, application controls and apparatus retained |
| #676 ledge, deep slosh and crest flight | `57de8e73f93f10e63761b7e8d2430ddafcb970cb` | Existing sheet, coyote-flight and deep response implementation retained |
| #677 ramp and gameplay defaults | `f83e959e5ff2a5d14d8543c2e32a8f5666b1317f` | Existing gameplay options and floor response retained |
| #678 full face and downhill Wave | `2beee34807b74a157eadce1adbbf12adab0c39bd` | Existing full-face, fall-speed and deep-feed implementation retained |
| #679 accepted Wave and Oil | `e0817d3fe5b83e69b8fd42b4f522788ac4c4c814` | Existing Oil interactions retained; original native spill fixture is byte-identical |
| #920 accepted PressureFlow | `cedeb5d48e85c7229dc8f92401d1cbfca4454e3d` | Accepted main and cumulative functionality preserved; no solver changes |
| #922 Fast Lip | `27d41d8b8512bab6220be3e6ae707499a44ba84c` | Exact parameter bundle, explicit button, benchmark overrides and owner canvas recovered |
| #929 donor reconciliation | `260e8242b4af6c49f5a678cc7d5f627e80bc4751` | Prepared-native and actual-Apply semantics reconciled with the cumulative ownership model |
| #947 Water Dynamics | `54f5c6262127045820db8b59e403685b62487d77` | Existing #970 consolidation retained, including all original profile indices and comparison environments |

The exact #929 capacity/cancel/threshold and application test donor is
`52e06d60946c938820e3a32f9a597193527d9338`. Its native capacity function remains
unchanged. The native prepared-world rule was already present in #970; 009 did
not create another capacity implementation or change a numerical law. The rule
allocates 32,768 slots when Wave spill parcels are enabled with a launch budget
above 256. The PF inertia reference retains its existing 32,768-slot rule.

The original #922 owner's launch default was not promoted. In 009, Fast Lip is
an explicit profile/button and ordinary launch selections retain the cumulative
policy. Branch-local #929 publication workflows and stale runtime binaries were
not copied. The newer live #947 and #929 documentation heads are distinguished
from these owner-selected product commits in the portfolio register.

## Incorporated functionality

`godot/scripts/workbench_water_spray_panel.gd` exposes **Wave tuning → Fast lip
drain** and **Solvers & scenes → Wave Fast Lip · reference** through the same
staged profile path. Both select three Wave rounds, coast 256, throw speed 512
and 1,024 launches per tick. Apply must complete a native World replacement and
return the actual values before activation is claimed. Profile indices 0–10
and their labels remain intact; appended index 11 provides **Raw Wave ·
reference (spill off)** with the historical v2 parameters, spill and ballistic
allocation disabled. Gameplay Wave remains available independently.

The PF pour SpinBox remains numeric from 0 through 32. Its value 8, bulk
transport and inertia are checked against actual native construction options.
The new **Applied PF transport** readback reports actual bulk/pour/inertia and
allocated capacity. These differences participate in STAGED/APPLIED status.
Unavailable native data clears old values; failed native ownership labels the
last completed readback rather than presenting it as live.

`godot/scripts/workbench_workspace_layout.gd` keeps the existing **Water Lab…**
action in the persistent quick-action row. Its original callback and controls
remain accessible with the shelf collapsed and after an ordinary scenario or
actor replacement. The graphical test places the existing Midge fleet actor;
it makes no PixelBoats or later PixelFlyers programme claim.

`godot/scripts/shared_workbench.gd` adds two persistent performance lines using
existing copied snapshot and main-loop counters: FPS, frame milliseconds,
completed ticks per wall second, tick and worker-step duration, render exchange,
snapshot copy, texture upload, Water law and requested/capacity worker counts.
Optional worker participation retains its observed tick and requires the
existing Details sampler. The displayed backend name distinguishes native from
scalar fallback. Sampling restarts on pause, preparation, failure, generation
replacement or backend replacement. The normal status refresh cadence is
150 milliseconds; tick-rate samples span at least one second.

`native/bench/pf_renaissance_bench.cpp` recovers #922's `w.FIELD` and `ws.FIELD`
override support while retaining the newer selected benchmark variants. The
exact owner canvas `native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt`
has SHA-256
`10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276`.
Benchmark syntax compilation passed; no new numerical tuning campaign ran.

## Resulting-source qualification

The diagnostic native library was built from
`a56a38638771ef5389eaaeb18f6543afd25d86a7`, tree
`cdee98ee0e5c7fe7a0270cc988cdb5aa37f9d00e`, whose published equal-tree foundation
is `58d5ef00c211ce5b9fc08747721571b8f65929cd`. The Water application changes do not
alter those native/GDExtension build inputs. Runtime SHA-256 is
`608d4215a6e583b634845e7d4a9a8f817e03bf9a36381a5dd9c898e16c6d733a`.
The committed Rapier runtime is
`e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
The environment was Godot 4.7.2, GCC 14.2.0, ld 2.44 and exact godot-cpp
`101ae38034304346a46ea9ea84ae156d3e860496`. This is a diagnostic Linux build,
not a production runtime promotion or Windows evaluator qualification.

| Executed case | Result and scope | Exact application source |
| --- | --- | --- |
| Unchanged `native_fast_lip_capacity` extraction | PASS 133 native assertions; 120 ticks, 32,768 capacity, zero capacity skips, 4,843 launches, quantity 1,836,000; cancellation and threshold controls | Local `3924c8b18847081c1d73a9b5cb988aec166ec1da`, tree `596a9c618293a43f2f97fce2c343c64e5f19cfde`; published equal-tree `85cd549d4b88556256d9e82c604bebc602ae46ed` |
| `test_wave_fast_lip_workbench_apply.gd` | PASS, 8.504 seconds; six nonempty solver/profile transitions, actual native settings, 120 Fast Lip ticks, refusal ownership and presentation lifecycle controls | `7ea5978353b33215273341e0afaedde7a5215bad`, tree `fc0f5874de709bc9057d542178fd55d620adb2d1` |
| `test_water_dynamics_profiles.gd` | PASS original 12/12 transitions, 11.096 seconds; unchanged population on `lip-006`, 24 native ticks after each load | Same `7ea5978` source |
| `test_workbench_wave_spill.gd` | PASS 942 assertions, 6.420 seconds; native admission/conservation/ballistics/body reaction and real application Apply; includes the unchanged 133 controls | Same `7ea5978` source |
| `test_water_workbench_accessibility.gd` | PASS 33 assertions, 23.501 seconds; real X11 pointer, viewport bounds and three framebuffer captures at 1280×720 and 960×640, then `coast-006` plus existing fleet actor | `cb9868d4a2aae0afab69cccec943f1fdc881b31f`, tree `0ac3da19bf1d9584b725dc51a5f2f4c4f1f349d3` |

The six positive conversions ran on paused, representable, nonempty authored
Water: Gameplay → Fast Lip → PF bulk inertia → Fast Lip → Gameplay → Raw →
Fast Lip. Every receipt retained 14,231,040 Water quantity units and clipped zero
material cells. Native readback confirmed Fast Lip's exact four parameters and
32,768 slots, PF bulk/inertia with numeric pour 8 and 32,768 slots, and Raw
Wave's disabled spill and zero allocated ballistic slots.

After 120 Fast Lip ticks, an evolved overfilled Wave → PF conversion was
deliberately requested. Existing native admission refused the unrepresentable
per-cell Water payload. The test verified unchanged generation 9, revision 130,
tick 121, native Fast Lip configuration and Water quantity. This negative result
is retained ownership behavior, not a solver defect hidden by normalization.

The first full application attempt was killed with exit 137 under resource
pressure. The second timed out with exit 124 after the extended fixture wrongly
expected evolved overfilled Wave to fit PF and wrongly expected 4,096 allocated
slots with ballistics disabled. Both logs and hashes remain in the receipt.
Correcting test ordering and asserting the explicit refusal produced the pass
above; no native admission rule or original 133-check population was weakened.

## Preserved regression populations and remaining evidence

| Population | Evidence in this mission |
| --- | --- |
| Original owner vertical Waterwall | **NOT RERUN.** Historical `setup-water-wall.json` SHA-256 `925096d1e9984b855b5465309ef12869a47e29052e0cabd5a25788a051b77107` remains identified by the retained 2026-11-17 audit |
| Original owner angled Waterwall | **NOT RERUN.** Exact owner fixture identity not newly authenticated; historical adverse observations remain outstanding |
| Original owner shallow-angle Waterwall | **NOT RERUN.** Exact owner fixture identity not newly authenticated; historical adverse observations remain outstanding |
| Native Wave flow | Original `native/tests/test_wave_flow.cpp`, **34/34 PASS** on the distinct M5 candidate described below; not run on the earlier foundation runtime |
| Native Wave spill | Original `native/tests/test_wave_spill.cpp`, byte-identical to #679; **45 PASS, 2 FAIL** on the distinct M5 candidate described below |
| Godot synthetic spill and prepared capacity | The 942-check population executed. It includes a raised reservoir/ledge, native conservation, lava interaction, generic ballistics, body-push reaction, controls and application Apply. It is not the original owner Waterwall map population |
| Water Dynamics original headless profile population | All 12 transitions executed on `lip-006`. The separate accessibility test loads `coast-006` paused. The full eleven-environment graphical physical campaign was not repeated |

The standalone native populations are distinct from the hosted core 215-test
binary. Wave flow names include **waves propagate and interfere** and **slosh
short ripples and shallow front**. Spill names include **deep draw limits
opposing pool faces**, **floor gain requires real level terrain and conserves
both shares**, **crest Apply adopts the replacement flight law**, **full face
covers dry and falling receivers**, **waterfall lands fills and rejoins**, and
ten Oil interaction cases. Their complete registered names and source hashes are
in the receipt. These cases ran in their own binaries, independently of the
Godot assertion count. All ten Oil cases, the full-face/deep-feed/floor/crest
cases and the flow/slosh cases passed on that M5 candidate. Two historical hash
oracle cases failed and remain explicit qualifications below.

Existing native `wave_waterwall` and the graphical
`workbench_waterwall_capture.gd`/`workbench_waterwall_crest_probe.gd` apparatus
remain available. No owner canvas is silently substituted for another angle.
Physical divergence and the historical angled/shallow-angle observations are
retained for later owner acceptance.

## M5 candidate preservation supplement

The [separate M5 receipt](water-m5-receipt.json) binds a second execution to
`b3abff64ac8fff3dae093f52709fd27d997fadf3`, tree
`ccda8e3eebbbf099489deb737b2dab7c7c10b956`, and freshly built native runtime
`6f02e28506837b202c87e7414626ee30b8749086ae1e94282e1e53d2a3ffa1c2`.
The committed Rapier runtime remains the `e2be5d3866…` identity above. Test and
Water application bytes were independently compared with the selected commit,
and both runtime hashes were independently recomputed before execution.

| M5 resulting-source case | Result |
| --- | --- |
| Actual Fast Lip/PF/Raw Apply, retained-cell conversions, 120 ticks and explicit refusal | PASS, 8.038 seconds |
| Original Water Dynamics profile population | PASS 12/12, 9.937 seconds |
| Original Godot spill plus unchanged native capacity controls | PASS 942 assertions, 6.306 seconds |
| Actual displayed Water accessibility, including compact viewport and coast/Midge transition | PASS 33 assertions and three fresh framebuffer captures, 13.511 seconds |
| Original native Wave flow binary | PASS 34/34, 21.959 seconds |
| Original native Wave spill binary | **45 PASS, 2 FAIL**, 33.889 seconds; exit 1 |

The failed original controls are:

- **disabled spill reproduces the base law**: the combined physical/state/content
  oracle diverged from the pinned base law at scene 0, substeps 1, workers 1.
- **stream draw zero is the earlier spill World**: the physical/state oracle
  diverged from the pinned spill World at ballistic 0, share 0.

The existing assertions do not identify which hash stream first diverged.
A subsequent bounded comparison reran both original cases on published
foundation `85cd549d4b88556256d9e82c604bebc602ae46ed` and M5 `b3abff64`.
Both fail at the same first input. A separate print-only observer, preserving
the original predicates, reports byte-identical output across those arms:

| First failing input | Actual physical hash | Historical pin | Other observed hashes |
| --- | --- | --- | --- |
| Base law, scene 0 / substeps 1 / workers 1 | `a5e14a56ac287996` | `844fd61f59021a8a` | State `25901bdfd968b993` and content `fa45619fc83ac4cd` match their pins |
| Stream draw 0, ballistic 0 / share 0 | `da3e0ecfe8efbf99` | `52e829f3cb1be141` | State `f005b77dbc1b9234` matches its pin; content `b44791811117ed51` is identical across arms |

This establishes inherited foundation physical-hash pin divergence at those
observed inputs rather than a newly introduced M5 difference. It does not
establish the root cause or restore full historical hash compatibility. The
remaining samples behind each case's first failing predicate are not silently
treated as passed. These failures are not classified as deferred PressureFlow
defects. No golden constant, fixture or tolerance was changed.
Passing application controls and the other 45 spill cases do not cancel these
failures. The native runner used `CYBERSAND_PHYSICAL_HASH_ORACLE`; its exact
commands, object hashes and terminal lines are retained in the M5 receipt.

The M5 object source was
`935e91f8febbc21a088764d9557dde8c79b311db`, tree
`1f6dbfcce918b59be53c67eedcf2e84b1f09c832`. A Git comparison independently
confirmed that its native/GDExtension inputs equal the tested `b3abff64` source.
These later results remain separate from the earlier `608d4215…` runtime
evidence and are interface preservation evidence, not complete M5 or physical
Water acceptance.

## Continuation and disposition

Carry this Water application source forward on the one cumulative branch. M5
must retain the existing prepared-liquid capacity logic, staged/applied split,
generation fences and actual native readback. After an admitted M5 native change,
repeat the targeted Apply/refusal and spill interfaces against its own exact
runtime, and bind any original 34/47 native test results to that M5 source
separately. Do not reuse these earlier native hashes as qualification of a
changed World implementation.

Fast Lip/configuration/accessibility recovery is **integrated and functionally
verified within the recorded diagnostic scope**. Broader historical Wave
behavior and physical owner acceptance remain partially qualified. Original
Water Dynamics profiles and comparison scenes are preserved; their complete
visual/physical population remains outside this intermediate campaign.

PressureFlow spiking, persistent oscillation, connected-column instability,
fast PF gas instability, sealed/evacuated-atmosphere sensitivity and Sand/Water
compartment exhaustion under C2048 remain owner-deferred. No PressureFlow
numerical redevelopment, gas topology/allocator redesign, speculative damping,
capacity escalation, new global liquid default or runtime promotion is part of
this recovery. No Windows artifact is represented as containing these changes
unless independently built and identified by the cumulative delivery owner.
