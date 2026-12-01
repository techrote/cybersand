---
title: MACHINERY-LAB-001 decision packet
status: Current
document-kind: reference
scope: Research machinery handoff, measured decisions, preserved failures and qualification boundaries
canonical-for: [machinery-laboratory-disposition]
last-reviewed: 2026-12-01
related-documents: [../../systems/machinery-lab.md, ../../operations/machinery-lab.md, excavation.md, recovery.md, cranes-and-articulated-tools.md]
---

# MACHINERY-LAB-001 decision packet

**Disposition: Research / Draft-HOLD.** [PR #831](https://github.com/techrote/cybersand/pull/831)
contains independent machinery checkpoints on
`research/pixeltanks-machinery-lab-001`, targeting `integration/pixeltanks-genesis-001`.
The mission began at frozen source `170a962f5f89a31f16fed8eb39b0db1f69643926`.
The integration branch may advance independently. There is no automatic merge.

The answer to the mandate is a small set of mechanically accountable primitives:
limited powered joints, bounded native cargo, local material commands, explicit
independent-body attachment, validated anchors, tension-only winches, real support
feet and movable retained mass. Their usefulness depends on actual reach,
reaction forces, load envelope, preparation and failure consequences.

## Recommended disposition

| Mechanism | Disposition | Evidence boundary |
| --- | --- | --- |
| Limited hinge/slider targets | PRODUCTION CANDIDATE | Measured finite effort, limits, wake, reconstruction and retirement |
| Native bucket custody and receipt audit | PRODUCTION CANDIDATE | Bounded exact native state, full collect/lift/reopen/deposit cycle |
| Local blade pushing | PRODUCTION CANDIDATE | Conserved native displacement within physical reach |
| Profile grading and durable earthworks | EXPERIMENTAL | Initial cuts conserve matter; loose surfaces subsequently slump |
| Direct endpoint winch and visual line | PRODUCTION CANDIDATE | Bounded force/power, reciprocal reactions, explicit admission and release |
| Static-surface anchor | PRODUCTION CANDIDATE for valid rigid support | Actual surface and epoch checks; material strength remains unqualified |
| Physical stabiliser deployment | PRODUCTION CANDIDATE on measured rigid footing | Matched loaded tilt/contact/load-transfer witnesses |
| Small rated tool socket | PRODUCTION CANDIDATE within explicit envelope | Same-space claim, geometric and load checks, external identity retained |
| Crane | EXPERIMENTAL as a vehicle-level system | Small loads work; overloading is not a rated capability |
| Ballast/Trim | EXPERIMENTAL | Preparation and support geometry materially alter tipping |
| Pump/Unweight/Kick | EXPERIMENTAL / LAB | Defensible bounded internal actions; general recovery benefit unproven |
| Drop Weight ownership primitive | PRODUCTION CANDIDATE | Same body/mass/momentum retained after constraint release |
| Segmented rope | REFERENCE | More bodies/joints; no rated reel or demonstrated wrapping advantage |
| Single-cable rollover strategy | REJECT for tested upright objective | Chassis hangs near 90 degrees despite haul and lift |
| 12/40-unit inherited crane overloads | REJECT for measured controlled holding | Saturation/holding errors; forty-unit case also violates hook error limit |

Production candidate is a proposed integration disposition inside the measured
envelope. It does not mean accepted mainline, universal safety, real-machine
rating or physical owner approval.

## Findings that change the design

[Excavation](excavation.md) preserved distinct material, state and temperature
tuples through bounded cargo and fresh World reconstruction. Native O2/sanitized
and actual-Godot receipts remain separately scoped. Grade cuts of 144/209/216
cells were fully accounted in native berms, but their mean surface errors after
120 settling ticks became 13.58/9.50/8.92 cells. Persistent engineered slopes
need Terramechanics support/strength semantics.

[Recovery](recovery.md) demonstrated ditch, steep-slope, stuck-force and mud-like
force-proxy objectives. The proxies do not implement deformable mud. The partial
rollover strategy failed its unchanged 0.7-radian upright criterion. A weak cable
stayed at its 1,000-unit applied rating and broke on its third overloaded step.
The loaded winch completed 36,000 fixed ticks under its force/power/span caps.

The matched six-unit crane support comparison reduced mean absolute tilt from
0.368124 to 0.034524 radians, about 90.62%. Removing the front plate raised mean
tilt to 0.982624 radians and removed front-foot support. Brace therefore depends
on physical footing. See [retained support evidence](evidence/recovery/recovery-supports-final.json).

[Ballast and crane experiments](cranes-and-articulated-tools.md) distinguish
preparation from recovery after loading. Prepared inward ballast peaked at
0.007743 radians; outward ballast overturned. With load already present, inward
motion peaked at 0.214484 radians and failed the unchanged 0.15 limit despite
eventual recovery. [Both protocols remain explicit](evidence/cranes/ballast-soak-final.json).
The two loaded tool soaks each completed 30,000 fixed ticks with retained payloads.

## Qualification and retained failures

The [source-bound runner and hosted workflow](../../operations/machinery-lab.md#reproduce-qualification)
are the authoritative campaign route. Their original artifacts bind exact tested
source, engine/native/Rapier identities, timing scopes, process results and
rendered captures. Current run links and the final source disposition are recorded
on PR #831; a component run is never relabelled as full qualification.

Development evidence includes the recovered 171-check crane corpus, the 50-check
six-row ballast/tool campaign, 273 recovery checks, 52 scenario checks and 47
support checks. Their [raw recovery receipt](evidence/recovery/receipt.json)
and [raw crane observations](evidence/cranes/crane-recovered.json) retain their
actual source scope. The later graphical/persistence integration has its own
qualification gate.

Retained negatives include crane overload, cold-loaded ballast, unsuccessful
rollover, removed footing, blocked material deposition, invalid anchors, stale
World/space targets, malformed continuation and duplicate/future receipts.
Development also exposed and repaired a dynamically typed reconstruction-array
handoff, a receipt refusal checked too late, missing detached-ballast winch
admission, a graphical restore boolean mismatch and an unreachable demo grade.
Executable regressions preserve those contracts.

Executor outages and full disks interrupted some development runs. A lost
temporary raw file is identified as lost; empty, truncated or killed-process
output is never a pass. The later naturally completed trials and hosted artifacts
are separately identified. Physical Windows evaluation was unavailable throughout.

## Ownership and limits

Read the [contract](../../systems/machinery-lab.md) and
[operator guide](../../operations/machinery-lab.md). PixelTanks owns final
integration. The selected physics architecture owns Rapier and scheduling.
Terramechanics owns deformable ground. No track architecture, material-identity
system, weapon progression or universal tool plugin framework is introduced.
Cloud controls, rendered mechanisms and scripted operations do not establish
physical machinery feel.
