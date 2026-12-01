---
title: PixelTanks equipment qualification on Linux and Windows
status: Current
document-kind: reference
scope: Exact-source GENESIS equipment evidence at candidates 7 and 8 and the independently executed launcher revision; not owner physical acceptance
canonical-for: [pixeltanks-equipment-qualification]
last-reviewed: 2026-12-01
related-documents: [../../systems/pixeltanks-equipment.md]
---

# PixelTanks equipment qualification on Linux and Windows

**Disposition: implemented and automatically qualified within the witnesses below; Draft/HOLD pending owner physical Windows evaluation.** This record covers source
`547930a08182243fb66dfdd9daf76551ec786a68` (candidate 7), using the pinned Godot 4.7-stable engine, retained Rapier dependency and native DLL/shared library built from that exact source. It does not assert that candidate 7 produced a qualified portable evaluator.

Original results are retained in [workflow 46549185983](https://github.com/techrote/cybersand/actions/runs/46549185983), specifically [Linux job 142310580098](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142310580098) and [Windows job 142318798553](https://github.com/techrote/cybersand/actions/runs/46549185983/job/142318798553). The Windows runner was hosted Windows Server 2022, not the owner's Windows 11 / Ryzen 5 5600X / TITAN RTX machine.

## Completed apparatus

All entries below finished naturally with empty failure lists on both platforms. Each uses actual runtime mechanics, Rapier steps and, where indicated, the source-built native cellular World.

| Witness | Linux checks | Windows checks | What the result establishes |
| --- | ---: | ---: | --- |
| Equipment mechanics | 126 | 126 | Powered blade, excavator and crane assemblies; bounded commands; teardown; fresh paused restoration of support geometry |
| Native equipment transfer | 53 | 53 | Real cellular collection, release and displacement, receipt admission and material custody |
| Loaded actuators | 50 | 50 | 5,400 steps across six load/gravity cases; bounded target tracking and real suspended load |
| Recovery | 71 | 71 | Ground and moving-body cables, slack, overload, attachment removal, automatic COM and live hooked-body destruction |
| Outriggers | 47 | 47 | Positive support load, reduced loaded tilt and real contact loss after removing the loaded support plate |
| Complete native excavation | 14 | 14 | Collect, save/reopen while loaded, powered lift and complete unload with conservation |
| Native crane lifecycle | 19 | 19 | Actual heavy-crate lift, world-roster rebuild while attached, release and physical reacquisition |
| Shared Physics Lab schedules | 81 | 81 | 16,080 runtime ticks, meaningful anchor loading, excavation, bulldozing and compound excitation |
| Sustained four-machine workload | 400 | 400 | 18,240 runtime ticks, offscreen activity, conservation, midpoint continuation and bounded body ownership |

The canonical [equipment contract](../../systems/pixeltanks-equipment.md) identifies source/test paths, force semantics, ownership and retained earlier failed experiments. The machine-readable [development evidence](equipment-development-evidence.json) preserves original observations and their source identities.

## Measured physical and cellular effects

The native crane witness ran the ordinary interactive preset for 1,080 ticks on an unfrozen ATLAS with deployed supports and an independent crate of model mass 6. Payload lift was **16.170 cells on Linux and 16.180 on Windows**. Mean holding tilt was approximately 0.0431 radians (2.47 degrees) on both; maximum hook separation was 0.02744 and 0.02747 cell respectively. Both runs rebuilt the native roster while holding the load, subsequently released it, restored collision/query eligibility and reacquired it. Final body count was eight, including the one deliberately authored distant crate.

The complete excavation witness collected **15 actual Sand cells**, retained all 15 in native custody through save/reopen, raised the physical bucket mouth approximately 12.08 cells and released all 15 within five subsequent native ticks. The complete World-plus-cargo Sand ledger remained 1,250 and final cargo count/mass were zero. This proves a complete transfer cycle, rather than only a nonzero digging counter.

In the free-chassis outrigger comparison, the Linux loaded retracted case averaged 0.3681 radian of tilt; deployed supports reduced that to 0.03452. The separate support-loss case removed the exact collider carrying the front foot after checking its actual contact identity. It recorded 269 ticks without that foot contact and a peak tilt of 1.045 radians while bodies remained finite and the hook remained attached. This is a valid loss of stability; it does not establish automatic self-righting.

Recovery qualification includes zero slack force, bounded equal/opposite moving-body cable forces, an isolated momentum residual of zero, overload release, and an offset AUTO-COM body whose predicted 96-unit cable force agreed with the applied force. Deleting a hooked external body directly retired its hook without deleting the owned three-link apparatus; the surviving mechanism then completed 60 further physics steps.

## Sustained integrated workload

The long run used two EXCAVATORs, a MAMMOTH and a TERRAFORMER in a 1,024-wide by 512-high native World. All machines remained physically active while unselected or offscreen. The 18,000 controlled ticks followed 240 warmup ticks, with 31 retained checkpoints.

| Observation | Linux | Windows |
| --- | ---: | ---: |
| Cells collected / released | 196 / 196 | 200 / 200 |
| Conservative blade/rut relocations | 5,187 | 3,884 |
| Semantic step median | 3.358 ms | 3.060 ms |
| Semantic step p95 / p99 | 3.712 / 3.938 ms | 3.289 / 3.520 ms |
| Steps per measured step-second | 294.48 | 325.35 |
| Complete test wall time | 65.17 s | 59.03 s |

Both runs preserved the complete Sand ledger across World and all cargo banks. The original 15 parts became 16 through one intentional ballast release. Midpoint continuation retired all 16 old bodies, reconstructed the four-machine fleet once, and preserved exact serialized native bytes and cargo tuples. The differing OS transfer totals are compatible with the asserted conservation; these results do not claim bitwise cross-platform mechanical trajectories.

Rendering is excluded from these step timings. They are not rendered FPS or a principal-hardware prediction. Tracked Godot static allocations grew approximately 3.17 MB, including bounded runtime histories and retained test checkpoints; that observation excludes total native allocator memory, process RSS and GPU allocation and has no memory pass threshold.

An earlier candidate-5 long run failed both nonzero-material-effect gates: its unsupported authored grains fell out of the bucket's finite reach before collection. Candidate 7 corrected only initial apparatus placement, supported the material on actual native Concrete shelves and selected the dozer in its granular bed first. All authoring preceded the fixed conservation baseline; no later reseeding or cargo injection was used. The original effect and conservation gates remained intact.

## Boundaries and remaining qualification

- Granular cutting uses a bounded tool-mouth footprint and conservative native cell transfer. It is not a calibrated soil-cutting or continuum momentum model. Hard blocks and liquids cannot become bucket cargo.
- Actuator telemetry reports applied torque and modeled gravity compensation; complete solver joint reaction loads are unavailable. Force, mass and pressure values use explicit simulation units.
- Outriggers are constrained powered feet with bounded controller effort. They have no certified hydraulic capacity, and unfavorable reach or support loss can tip the machine.
- Ground anchor/winch behavior is a tension-only spring-damper approximation. Crane attachment is a real pin to an independently owned body; an opposed-jaw contact grapple, flexible multi-link crane cable, dedicated trencher and articulated bridge layer remain absent.
- Save/reopen reconstructs owned bodies, targets, feet and admitted native cargo. External hook pins, ground anchors and winch attachments intentionally release; transient held controls are cleared.
- The loaded-actuator fixture uses a fixed reaction frame. The separate free ATLAS crane and outrigger witnesses provide the stated stability evidence; arbitrary load/terrain combinations are not qualified.
- Candidate 7's aggregate workflow failed only two worker-continuation test assertions that incorrectly compared a hash containing intentionally reconstructed transient rigid occupancy. Candidate 8 replaced those assertions with exact serialized native bytes, cargo, worker getter and physical pose checks while retaining live 1/4-worker equality. The historical candidate-7 aggregate result remains failed; candidate 8's independent execution is recorded below.
- Portable archive sealing, independent extraction, cold owner-launch continuation and physical Windows 11 evaluation have separate acceptance evidence. These equipment results do not substitute for them.

## Candidate 8 source execution and packaged-entry diagnosis

A fresh full campaign at application source
`0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8`, tree
`bb0602b929c822899c419b13124d0cac15f177f6`, completed successfully in
[Linux job 142324160507](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142324160507)
and [Windows job 142336135941](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142336135941).
All seven equipment suites again passed their respective **126, 53, 50, 71, 47, 14 and 19 checks**.
The shared Lab passed 81, sustained fleet passed 400, and corrected worker
continuation passed **29** checks on each platform. Original process logs
contain no failed assertion or runtime diagnostic.

The repeated native crane and excavation effects agreed with the source-7
values above, including actual release/reacquisition after a roster rebuild
and complete 15-cell unloading. The new 18,240-tick long runs again reported
196 collected/released with 5,187 relocations on Linux, and 200 collected/released
with 3,884 relocations on Windows. Both preserved the complete material ledger,
exact midpoint native bytes/cargo and expected 16-body ownership.

The Windows source job sealed a 97,144,809-byte evaluator ZIP. Its original
archive SHA-256 was
`13fea1d785eba3c111b9697e45b96d92d9ee31d6260cfd969caf9bc5f66bb5f1`;
manifest SHA-256 was
`32cce4284c8fb02f450ca4db448bd9b4e61d53d0531c59871d2000f35446ed63`;
native DLL SHA-256 was
`44e80261df9f19260308cb53ed0ccdb064ddf75927fa59d7f7b9400af002e2db`.
These identify the original archive, not a later launcher revision.

[Independent extraction job 142341781340](https://github.com/techrote/cybersand/actions/runs/46553340580/job/142341781340)
verified the archive and complete payload, then **failed the first ordinary
owner entry before creating the runtime profile or starting Godot**.
[Diagnostic job 142344940397](https://github.com/techrote/cybersand/actions/runs/46560061656/job/142344940397)
read the original launcher log and reproduced the same failure: Windows
PowerShell could not resolve `Get-FileHash` after payload verification.
The source-process passes therefore did not establish a working owner launcher.

The bounded repair replaces that one manifest-hash call with streaming .NET
SHA-256, matching the inherited verifier's existing approach to module-autoload
differences. It changes no Godot, native, simulation, save or control code and
retains every payload verification check. The
[mission closeout](../../audits/2026-12-01-pixeltanks-genesis.md) owns the separately
identified packaging-source revision, changed-file inventory, resealed archive
and subsequent independent cold-launch/application/module/tamper results.
This source-execution record does not convert the failed original entry into
a pass or grant owner physical acceptance.

## Revised archive independently executed

The [launcher revision campaign 46561020220](https://github.com/techrote/cybersand/actions/runs/46561020220)
completed successfully on 2026-12-01. Packaging source
`1ed1368d6423bff1a1f5d0aeee7d26766a871707` applied the committed launcher repair to
the exact original source-8 archive. The revision operation asserted complete
payload membership and every original hash before changing only
`tools/pixeltanks/launch.ps1`; the remaining **1,631 payload files** stayed
byte-identical. Godot, Rapier, the native DLL and all application/test scripts
remain source 8. This is an explicitly recorded packaging revision, not a
native rebuild or a rebinding of the application source identity.

The revised [owner evaluator artifact 15446150531](https://github.com/techrote/cybersand/actions/runs/46561020220/artifacts/15446150531)
contains the 97,145,469-byte evaluator ZIP with archive SHA-256
`c921ab35703795b2207592ef1089ded58ffa5c35e0cdde2bbc23e1b1b3bcdcd9`
and manifest SHA-256
`9f564585f886f7deb9dede626d57a4a886029d084371a643b502e1785b55c9de`.
The original archive and revision delta remain in its provenance receipt.
The native DLL hash is unchanged from the source-8 value above.

A separate fresh Windows runner in
[independent extracted job 142349789932](https://github.com/techrote/cybersand/actions/runs/46561020220/job/142349789932)
completed every gate successfully:

- Verified and extracted the revised archive, including its complete manifest.
- Invoked the distributed `Open PixelTanks.cmd` for a genuine create/save/exit
  process and a separate fresh reopen process; both ordinary owner-entry
  invocations completed successfully.
- Passed all **25 source-bound cases** from the extracted application: import,
  20 PixelTanks cases and four inherited Workbench regressions. Equipment
  mechanics, native transfer, loaded actuators, recovery, outriggers, complete
  excavation and crane lifecycle repeated their **126, 53, 50, 71, 47, 14 and
  19** checks with empty failure lists. Shared Lab 81, four-machine long run
  400 and worker continuation 29 also passed.
- Proved that running Windows module paths and hashes belonged to the copied
  package, then refused deliberate application-source tampering and verified
  the restored original bytes.

The [independent execution evidence artifact 15447065855](https://github.com/techrote/cybersand/actions/runs/46561020220/artifacts/15447065855)
retains the source-bound result, actual owner process logs, module inventory
and tamper/restoration evidence. Its uploaded evidence ZIP was 5,779,653 bytes
with SHA-256
`211c8e5c47f1acb524ae3792aa7f3861ca7cab2e5dbb103e4145a266a959abba`;
this evidence-archive hash is distinct from the owner evaluator hash.

This establishes execution of the actual distributed evaluator on hosted
Windows. The first archive's launcher failure remains part of the record.
The owner's Windows 11 hardware, interactive mechanical judgement and final
physical acceptance remain **Draft/HOLD**.
