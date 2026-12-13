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
