# Completed physical orientation and continuous native rotation

The native coherent motion contract retains angular winding. Godot's actual
`Transform2D.get_rotation()` returns a principal angle. A completed orientation
comparison must account for this coordinate convention while continuous motion,
angular velocity and per-segment travel remain independently constrained.

Commit `f0147c2e5` corrects three existing qualification consumers. The scene
gallery retains exact binary32 position encoding and requires an **exact zero
periodic angular remainder**, with no new epsilon. Compact physical readback
uses its existing absolute `1e-5` floor on the local angular remainder; it no
longer permits an error tolerance proportional to accumulated full turns.
Actual backend angles must be finite principal values. Wrong phase, invalid
solver values and a backend value containing spurious winding are rejected.
The native continuous-angle envelope is unchanged.

`qualification.json` authenticates the original pinned Linux reports and the
separate actual-engine repeat. The pinned scene gallery passed its 4,196 engine
assertions but its scalar-angle reducer rejected one of 280 physical states:
`3.1415908336639404` and `-3.141594473515646` differ by exactly one binary64
turn. Corrected reduction passes, including all 58 adverse controls, while the
historical raw scalar-difference result remains `FAIL`. The compact cost report
passed 4,572 engine assertions; 243 of 3,240 physical states differ only by
winding, with a maximum periodic JSON residue of `7.11e-15`. Corrected reduction
passes all 16 adverse controls.

The original micro-material fixture's 170 failed scalar comparisons remain
failed historical evidence. A new execution on the pinned Godot and selected
Rapier backend, with the documented exploratory GCC14 native runtime, passes
2,576 assertions over 360 completed intervals. Independent native and actual
pose readbacks qualify all 360 intervals; 170 contain winding aliases. Its
maximum periodic JSON residue is `4.98e-14`. Wrong phase, nonprincipal backend
angle and nonfinite native angle controls are rejected by independent reduction.

These are qualification-consumer corrections, not new mechanical behavior or
permission for a full revolution inside a bounded solver segment. They do not
replace the final source-matched cross-platform campaign or alter the original
405-case representation denominators. Disposition remains Experimental / Draft /
HOLD pending the integration authority's complete frozen-candidate assessment.
