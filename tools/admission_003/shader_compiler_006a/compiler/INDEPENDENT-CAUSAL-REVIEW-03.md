# Compiler causality after five complete diagnostic matrices

Disposition remains Experimental / Draft / HOLD. No runtime corrective shader
is selected by these measurements. Each comparison below uses its own balanced
same-host B repetitions; times from different jobs are not interchangeable.

## Original paths, unchanged compiler flags

The parent recovered pinned ANGLE
[`Renderer11.cpp`](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/libANGLE/renderer/d3d/d3d11/Renderer11.cpp).
Specialist 1 independently recomputed its 174,277-byte source identity:
SHA256 `cbace4d005f9696eadf9580c92ce19fefecd90541e13ccd35625af41fd983853`,
Git blob `9a1ba6f4a8eaa88e0996aae0ec527e98c9e55664`.

The D3D11 `compileToExecutable` path selects optimization level 2. IEEE
strictness is an explicit shader workaround; skip-validation and skip-
optimization configurations are fallback attempts after a failed default
compile. This matches the actual successful original helper's flags 49152/0.
Other-backend compiler feature names cannot be assumed to change this path.
No compiler flags, default renderer setting, compiler module or engine source
have been changed in this mission.

## Structural loop and exclusive-building matrix

[Run 48564843317](https://github.com/techrote/cybersand/actions/runs/48564843317)
uses source `0dc83c4963482632800aa54bdaab2a7823f0012c`, tree
`02f76628409da257db5649c5a30e06aac2ba64dc`. Its archive SHA256 is
`c2304d1b9064387a94a6beea4d13067b71cedde3c8131026648f03ccc331ac75`.

| Arm | Mean compiler wall / thread CPU seconds | Relative wall change |
|---|---:|---:|
| Complete B | 46.5895274 / 46.5781250 | Control |
| Explicit exclusive building branch | 48.82957985 / 48.8281250 | +4.808060% |
| Exact once-only complete fragment | 101.9559142 / 101.8515625 | +118.838696% |
| Exact once-only finish region | Both original 180-second bounds expire | Incomplete; no completed bytecode |

The exclusive-building arm retains B's 25 declared temporary registers,
17 switches, 217 if blocks, 9 loops and maximum if depth 35. Its 19,316
instructions are fewer than B's 19,386, but the compiler is slower.

The fragment wrapper really retains a 19,273-instruction outer loop. Maximum
loop nesting rises from 2 to 3; declared temporary registers rise from 25 to
111. Its 19,480 instructions differ only modestly in total count, while implicit
sampling changes from one sample instruction to four, with new coarse X/Y
derivatives and a resource-size query. The 55 explicit-LOD sample instructions
remain. This is a material optimizer/code-generation change, not a harmless
source barrier. Static temporaries do not establish physical GPU occupancy, but
the compiler regression already rejects this representation.

Both completed candidate repetitions reproduce their respective whole DXBC
and assembly bytes. Specialist 1 independently verified all six completed
DXBC/assembly hashes. The loop specimens remain source-derived direct compiler
inputs; no actual Godot emission or GPU numerical approval is claimed.

## Ambient return representation and bounded ablations

[Run 48565505749](https://github.com/techrote/cybersand/actions/runs/48565505749)
uses source `c5aa1f394314a75e57cd471618a55feee84e2a2b`, tree
`42edfc76beda0d4239ce5ac0abc859e87978c398`. Archive SHA256 is
`d5affec6ab71b2b8690e57ae8c2d390e9efed60537fa3fcb95047c167a536127`.

| Arm | Mean compiler wall / thread CPU seconds | Relative wall change |
|---|---:|---:|
| Complete B | 65.8806410 / 65.8281250 | Control |
| Ambient single exit | 67.18364105 / 67.1875000 | +1.977819% |
| Ambient removed, nondeployable | 54.53368935 / 54.5312500 | -17.223499% |
| Growth removed, nondeployable | 61.70825415 / 61.6953125 | -6.333252% |

The single-exit arm retains maximum if depth 35, 25 declared temporaries and
the original switch/loop/if populations. It removes ten instructions, including
eight moves, but fails to improve compiler cost. The original X4000 warning
therefore was not evidence that this return representation caused the dominant
cost.

Ambient ablation removes 962 instructions, 36 if blocks, three loops and eleven
explicit-LOD sample instructions. Growth ablation removes 341 instructions,
20 if blocks, two loops and two explicit-LOD samples. Both retain maximum if
depth 35 and 25 declared temporaries. Their timings are interaction observations,
not additive region costs, and never authorize removing those effects.
All eight completed DXBC and assembly inventories were independently verified.

## Proven disjoint structured guards and private results

[Run 48567230125](https://github.com/techrote/cybersand/actions/runs/48567230125)
uses source `5af53d9c7613a76b2adf8f18aa707fc2650c7a0c`, tree
`8cb3d06ce6d35128c9184f13b6d689078f51b9e4`. Artifact `16415502700` has archive
SHA256 `e9ebc903cd21646a70537d33b95a2b59beab17b9fc640f27f65bbbcab18b12fd`.

| Observed property | B | Independent guards | Private branch results |
|---|---:|---:|---:|
| Mean wall seconds | 46.9700855 | 47.41893695 | 52.24082365 |
| Mean thread CPU seconds | 46.9531250 | 47.3515625 | 52.2421875 |
| Relative wall change | Control | +0.955611% | +11.221479% |
| Instructions | 19,386 | 19,324 | 19,341 |
| Maximum lexical if depth | 35 | 14 | 14 |
| If blocks | 217 | 210 | 210 |
| Declared temporaries | 25 | 25 | 27 |

The intended emitted graph change actually happened. The exact source-domain
proof and shallower branch graph are therefore insufficient to predict faster
FXC compilation. All six whole DXBC and assembly hashes were independently
verified. Neither arm earns runtime selection or numerical acceptance credit.

## Next discriminators

`noise_leaf_loop.py` keeps every original noise call site and argument, while
evaluating each noise sample's four exact hash corners through one small
uniform loop. It preserves the hash function, first corner `i` without an added
zero, other corner additions, fade arithmetic and final nested interpolation.
The unsigned XOR cursor proof covers every seed; the four-result shift register
uses copies only. Native ordinary and full-history preprocessed tokens are
identical. Both independent specialists approved the source proof and
supplementary parser controls only. A separate explicitly hinted HLSL arm is
nondeployable and discriminates loop retention.

The source change still may alter FXC constant propagation and hash rounding;
the rejected direct-noise bank remains the relevant numerical warning. Actual
unhinted engine emission, original strict numerical populations, startup and
steady-state rendering cost remain necessary if timing is promising.

`profile_fxc.py` adds a separate, independently reviewed WPR CPU attribution
route. It retains the original compiler/helper/flags/input and complete-DXBC
identity requirement, profiles only one bounded original workload, then decodes
owned-process stacks with a pinned official Microsoft reader. Public PDB
coverage and actual host support must be observed. See [PROFILE.md](PROFILE.md)
for ownership, source/dependency custody and interpretation limits. This is
intended to identify the actual hot compiler work after instruction counts and
maximum nesting have repeatedly failed as predictors.
