---
title: PixelFlyers local aircraft and compatibility witnesses
status: Current
document-kind: evidence
scope: Dated local diagnostic component execution, exact runtime and source identities, distinct from hosted or owner acceptance
canonical-for: []
last-reviewed: 2026-12-13
related-documents: [../../post976-aircraft-recovery.md, ../../../../operations/pixelflyers-post976-atmospheric-recovery-001/README.md]
---

# Post-976 local aircraft specialist evidence

This records executed local Linux diagnostics on 13 December 2026. The actual
Godot engine is pinned 4.7; the native library was freshly built from integrated
source with GCC 14.2 diagnostic drift and original O3 settings. These are not
hosted release, rendered gameplay, owner hardware, or merge acceptance records.

`diagnostic-runtime-identity.json` identifies the first combined runtime and its
native inputs. `compatibility-run-summary.json` identifies each actual command,
test hash, runtime hash, completion, wall time and source commit at the boundary.
The six original logs retain their actual terminal records in the local evidence
directory named by the summary. They are reserved for the mission evidence
archive; generated log files are not committed to Git.

| Existing current-main witness | Checks/assertions | Result |
|---|---:|---|
| Boat hydromechanics | 143 | PASS |
| Pending roster bounds | 88 | PASS |
| Native roster lifetime | 453 | PASS |
| Legacy physical flight profile | 852 | PASS |
| Legacy physical flight session | 273 | PASS |
| Ordinary legacy flight selection | 142 | PASS |

The boat log includes deliberate invalid-policy refusal diagnostics. Those are
positive-control rejection cases; its final record is 143 checks, zero failures.
All six processes exit zero without an engine or script error. Their wall times
are test execution costs, not render FPS, native tickrate or gameplay throughput.

The pinned force-model summary records 15,615 assertions in a minimal project
using the exact recovered force/atmosphere source. It does not instantiate
Rapier, native World or Main. `legacy-comparison-summary.json` records 4,500
exact receipts from current admitted main versus recovered force source, with
timing and the new diagnostic-only manual-control-scale field excluded.

To reconstruct the legacy comparison, place `test_legacy_compatibility.gd` at the
root of a minimal Godot project, copy the recovered force and atmosphere helpers
under their original resource paths, and extract
`godot/scripts/pixelflyers/flight_model.gd` from admitted main
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5` as
`res://scripts/pixelflyers/legacy_flight_model.gd`. Run the script with the pinned
engine. This fixture supplies old profiles and compares three force models and
six assistance modes; it is separate from current ordinary legacy flight tests.

The independent specialist's original29 application campaign and corrected
application cases have separate evidence and dispositions. A passing component
record here does not erase a failed native startup, snapshot or route there.

The follow-up `diagnostic-runtime-persistence-identity.json` records the new
source-matched local library after the current-capacity codec prerequisite. It
retains the earlier killed compiler attempts and explicit memory settings. The
optimization remains O3; the compiler is still diagnostic GCC14.2 drift. The
companion input inventory contains every 230 native source/header input plus
three builder inputs. This inventory was captured after the build and verified
unchanged against its finish commit; it is not a hosted pre-build custody claim.

`aircraft-activation-diagnostic.json` records the exact observed creation/owner
sleeping states and the wake-only control behind the narrow activation fix.
Its raw original log and probe remain in the mission evidence directory.

`rigid-actor-contact-summary.json` records 1,302 passing actual Main/native/Rapier
checks for a stock Wisp meeting the ordinary selectable passive barrel. P/W
keys supplied bounded thrust; actor-pair contact impulses were measured, then
both bodies continued for 90 physical steps with finite motion and aerodynamic
drag. Default impact erosion remained off. This is a collision/continuation
witness, not structural damage or controlled recovery. The first process was
SIGKILL before contact while the inherited test retained a retired World; its
separate record remains, and the test now releases that observation reference
after the unchanged teardown assertion.
