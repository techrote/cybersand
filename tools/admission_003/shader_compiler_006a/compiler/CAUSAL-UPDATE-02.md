# 006A independent compiler review: topology and fresh application bridge

Disposition remains Experimental / Draft / HOLD. The measurements below do not
select a corrective runtime shader.

## Second balanced matrix

[Run 48562400550](https://github.com/techrote/cybersand/actions/runs/48562400550)
uses observer `43a318fe6e6a61f14070f7882dd396caebd40bb8`. Artifact `16412569529`
has archive SHA256
`f8d6373cefda4ded8912cabd70b02ae8c1e990946f2f1d528e5acfb5eaf6e869`.
The specialist independently verified all six input hashes, four completed
DXBC hashes, and four retained assembly hashes against their original receipts.

| Arm | Compiler wall seconds | Mean thread CPU seconds | Result |
|---|---|---:|---|
| Complete B/Q | 32.7826590 / 37.1808586 | 34.9609375 | Both entire DXBC outputs exact original |
| Inout carrier | 33.8543447 / 35.3844163 | 34.6093750 | About 1.036% balanced wall reduction; insufficient margin |
| Two-stage loop with explicit `[loop]` | Both original 180-second watchdogs expired | Unavailable | No completed bytecode |

The small carrier change cannot establish a useful improvement amid the
retained baseline drift. Explicit loop retention also fails to cure the
two-stage specimen. Default loop unrolling alone is therefore insufficient to
explain that specimen's pathology. The new exact single-iteration fragment and
region specimens are different: they have no phase-dependent work, no phase-2
break, and the fragment form initializes its expensive locals inside the body.

## Actual bytecode structure

The pinned Windows `D3DDisassemble` observer completed after the timed trials.
No additional compile pass or GPU execution was used for this inspection.

| Observed property | B/Q | Inout carrier |
|---|---:|---:|
| Whole DXBC bytes | 589,544 | 589,212 |
| Instructions | 19,386 | 19,370 |
| Declared temporary registers | 25 | 25 |
| Loops / switches / if blocks | 9 / 17 / 217 | 9 / 17 / 217 |
| Calls / labels / returns | 0 / 0 / 1 | 0 / 0 / 1 |
| Maximum lexical if depth | 35 | 35 |
| Maximum lexical loop / switch depth | 2 / 2 | 2 / 2 |

The carrier's arithmetic opcode differences are add -2, fraction -5, move -10,
and conditional move +1. Its control-flow counts, loop spans and maximum nesting
are unchanged. The nine original loop spans contain only 26–48 instruction
lines. The largest original switches span 6,694 and 5,869 instruction lines.

The 35-level path directly identifies the original structured material chain:
pipe IDs 68/69, followed by hazard 76, insulation 75, cables 74, planks 46,
corrugation 64, glass 55, neon 77–79, and the subsequent structured cases through
plates 62/63. This is a concrete emitted control-flow structure. It does not
identify an internal FXC optimizer pass or prove physical GPU register pressure.

## Implemented disjoint structured guards

`structured_guards.py` transforms three exact chains of 15, 8 and 9 branches
into independent original guarded blocks. It keeps each default block under the
explicit complement of its original chain. The shared geometry calculations,
original scoped default setup, single burn tail and single return remain in
their original domains. The supported eight-ID building/flair dispatch remains
unchanged.

The selector parser accepts only registered integer comparisons and boolean
operations on the unmodified material ID. It rejects float expressions,
assignments, chained comparisons, overlaps and changed baseline input. The
constant-boundary partition covers all 4,294,967,296 signed int32 values in
37, 17 and 23 intervals for the three chains. This is an exhaustive domain
partition, including negative and future IDs, rather than a sample over the
catalogue alone.

The shader specimen SHA256 is
`d06785c67f3670b9545edf57c8afbfe67245dc4b6a23712d9214fd92f169c5d8`;
the corresponding direct complete HLSL specimen SHA256 is
`b95f35e36c36c178fa73b2abfe1cc25152e677363d457bce1d2d76a845a47d88`.
Specialist 2 independently matched all 36 original braced integer-guarded
arithmetic bodies, confirmed native preprocessed token identity, original
single exits and the one shared burn call. Three complete and two original-mask
parses passed on supplementary Godot 4.7.2. These are source/parser checks, not
Godot 4.7 runtime, framebuffer or compiler-performance qualification.

This mechanism is distinct from the earlier slower structured switch. It adds
no switch, helper boundary, range tree, early return, floating reassociation, or
material removal. Its extra predicate evaluations and any steady-state cost
remain a real qualification obligation if compiler measurements are promising.

## Fresh current B application-to-compiler bridge

[Run 48563894268](https://github.com/techrote/cybersand/actions/runs/48563894268)
uses source `571cdb3acd350f593549a84304955e3e62aff51d`, tree
`678cd2b94b472740937533deb73cab0a1044c765`, with B's unchanged shader. Artifact
`16414816422` is 5,077,228 bytes, SHA256
`08e9d2614466736d470807792912ea11ce286a1623b1a83cbd72fd3d3df3fafd`.
Its original Main case fails the internal 60-second requirement. The separately
owned post-Main producer then naturally completes within its unchanged
180-second diagnostic bound.

The producer's actual complete input is 206,574 bytes, SHA256
`8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342`.
Its cached whole pixel DXBC and separately recompiled output are both 589,544
bytes, SHA256
`fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f`.
This independently confirms that the current actual B engine input/output remain
exactly the recovered Q/B programs used by the direct specimens.

Godot is exactly `4.7.stable.official.5b4e0cb0f`; its GUI executable SHA256 is
`b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`.
The system compiler remains the original E37A SHA256 with file version
`10.0.20348.5773`. The native runtime source and build remain genuine
`5feaf97c9bde0525b360bbb3f25a978d75aaddc6`, independently recorded from the
shader/observer source.

The producer returns the requested world 68.143 seconds after its submission;
its ready receipt is observed at 81.4696531 seconds and it exits at 92.7858367
seconds. The subsequent separate direct compiler takes 60.7294332 seconds wall
and 60.7343750 seconds thread CPU; device creation takes 0.0063985 seconds and
pixel-shader creation 0.0653199 seconds. These are separate executions and must
not be subtracted to assign an exact residual engine or GPU interval.

The startup artifact retains engine, compiler, adapter, source and runtime
identity but does not retain the CPU model. Consequently the 31–35-second
baselines on other direct-matrix jobs cannot be treated as this application's
compiler time, nor can the exact hardware cause of the difference be asserted.
No shader substitution, hidden prewarming or duplicate complete-program
construction is supported by these observations.
