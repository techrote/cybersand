# Actual original-compiler CPU attribution

## Scope and custody

This is a diagnostic attribution of one unchanged complete compiler call, not
an application startup result or a balanced performance comparison. Hosted run
[48572953392](https://github.com/techrote/cybersand/actions/runs/48572953392), source
`40d63f87844731a051637dc09cc05b14b2b995c5`, retained the original complete HLSL,
the original helper, `main` / `ps_5_0`, flags `49152 / 0`,
`ANGLE_ENABLE_LOOP_FLATTEN=1`, and the actual System32 compiler. The profile
neither attached a debugger nor changed compiler flags, heap configuration or
the system sample interval. Its unique owned WPR session was closed.

| Item | Exact identity |
|---|---|
| Hosted artifact | `16417359411` |
| Artifact ZIP SHA256 | `8e71e67726ad7e947ce42b3961f9daeaadfcb5a1085a2dbd65f90ecf819963ad` |
| HLSL, 206,574 bytes | `8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342` |
| D3DCompiler_47.dll, 4,575,232 bytes | `e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7` |
| Whole reproduced DXBC, 589,544 bytes | `fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f` |
| ETL, 76,546,048 bytes | `8ee21494aa84ddd318734cdddae7ee7403219a81c9a86b0a8bb338c16418e5ae` |
| Compiler PDB GUID / age | `c8a45322-ac0c-29eb-b3f2-32b8867f5abf` / `1` |
| Matched Microsoft public PDB SHA256 | `cac584b84879da16fb5f836ebd72b2d5430de01380bc409cd3ef92753affaa94` |

The unchanged helper recorded D3DCompile wall time **57.0525586 seconds** and
thread CPU time **57.03125 seconds**. Separate device and pixel-shader creation
were 0.011685 and 0.0586593 seconds. These are profiled observations with
uncalibrated recording overhead; they carry no Main60 or balanced-performance
credit. The host was the four-CPU Windows 2022 runner `1000207271`, AMD family
25/model17/stepping1, image `20261129.381.1`.

## Independent replay and coverage

`review_profile.py` replays all **57,087** raw and symbolized sample pairs. It
requires the same timestamp, thread, process, frame order, module, load address
and relative address in each pair. It independently rebuilds every exclusive,
inclusive, thread, per-second and full-stack aggregate and checks the original
summary. It also verifies captured process lifetime, compiler-relative addresses,
retained ETL/output/decoded-file hashes and the original configuration.

All samples belonged to PID7004 and its completed zero-exit lifetime. There were
**57,084 samples with stacks**, **57,014 with the compiler in their stack**, and
**55,309 with the compiler at the sampled leaf**. All55,309 compiler leaf samples
resolved to public function names. The trace reported **zero lost events**,
zero excluded unknown-process samples and no symbol-resolution failures. Three
samples lacked stacks. The main thread6232 accounted for57,084 samples; three
other threads accounted for one sample each.

The exact raw addresses remain retained alongside symbols. Symbol resolution
does not license assumptions about unpublished implementation details.

## Observed compiler work

The following outer pass populations were disjoint in every retained stack:

| Observed call ancestry | Samples | Fraction of all owned samples |
|---|---:|---:|
| `CProgram::Optimize` | 31,948 | 55.9637% |
| `CProgram::Vectorize` | 23,814 | 41.7153% |
| All other observed ancestry | 1,325 | 2.3210% |

The first/last Optimize samples occurred at trace-relative1122.1216/33103.2625ms;
Vectorize at33104.2618/56921.7102ms. Those are sample endpoints, not instrumented
pass entry/exit events or exact durations.

| Function | Exclusive leaf samples | Inclusive samples |
|---|---:|---:|
| `CProgram::HasReference` | 8,863 | 8,879 |
| `CProgram::ReadWriteInfo` | 8,162 | 14,688 |
| `CProgram::MatchComplexTree` | 3,638 | 13,533 |
| `CProgram::CompactPool_AllExcluded` | 3,487 | 8,285 |
| `CProgram::ReadWriteInfo_WriteInfo` | 3,461 | 3,878 |
| `CProgram::CompactPool_Excluded` | 2,671 | see raw complete aggregate |
| `CProgram::CombineInstructions` | 2,205 | see raw complete aggregate |
| `CProgram::ReadWriteInfo_ReadInfo` | 2,027 | see raw complete aggregate |

`ApplyMatchAndReplace` occurred in14,054 inclusive samples and
`CompactRegisters` in8,488. Inclusive populations overlap and must not be added.
The largest exact stack,5,243 samples, was `HasReference → MatchComplexTree →
MatchAndReplace → ApplyMatchAndReplace → SimplifyInstructions → Optimize`.
The next major stack,3,477 samples, was `CompactPool_AllExcluded →
CompactPool_MergeComponent → CompactPool_MergeMov → CompactPool_Paint →
CompactPool_Process → CompactRegisters → Vectorize`.

Read/write analysis occurred in both main phases. For example,2,756 samples had
the compiler ancestry `ReadWriteInfo → CombineInstsVectorized → Vectorize`;
2,374 had `ReadWriteInfo → PropagatePredicates → Optimize`;1,186 had
`ReadWriteInfo → PropagatePredicates_FixDataFlow → PropagatePredicates`.

## Causal conclusions and next discriminators

The recorded cost is overwhelmingly inside actual compiler optimization and
vectorization, with substantial reference/dataflow analysis and register
compaction. Parsing, application submission, shader-object creation and waiting
for a duplicate program cannot explain this sampled complete call.

This narrows the useful source experiments to the representation of interacting
expression graphs and partial-vector writes. It does **not** prove that source
length, final instruction count, maximum if depth, or final temporary count
predicts compile cost. The earlier independent-guard experiment already reduced
maximum emitted if depth35→14 without improving compiler time. The whole-fragment
loop increased final declared temporaries25→111 and more than doubled time;
barriers did not provide a viable correction.

The measured private-case candidate remains causally plausible: it changes the
HLSL input from206,574 to235,629 bytes while both first repetitions produce the
original complete DXBC byte-for-byte. Different intermediate reference graphs
can require different work before converging to the same machine program. This
is an inference consistent with the profile, not an observed reduction in any
particular pass. The original baseline/Q pair had identical HLSL and therefore
did not supply the same source-level causal intervention.

Next discriminators are a clean repeated ABBA population, separate building and
flair private-case arms, actual Godot/ANGLE emission from the corrected shader,
and—if the gain persists—a second owned profile of that exact emitted input.
The profile also motivates a distinct RGB/alpha carrier experiment: preserve
each authored operation while representing RGB and alpha independently before
their copy-only result join. Neither source proof nor this profile provides
rendering qualification; actual original controls remain mandatory.

The separate two-program draw partition showed promising summed compiler cost,
but is not a complete runtime implementation. It would require both components
to compile naturally before readiness, exact current/previous-history and
blending ownership, original numerical qualification and actual steady-state
cost. Its single-component times are never substituted for complete OFF startup.

## Subsequent clean private-case confirmation: rejected

The clean repeated population subsequently completed in
[run48574421945](https://github.com/techrote/cybersand/actions/runs/48574421945),
artifact16418973207, ZIP SHA256
`9c033517058bf5b45842b88ac0a9a536e232cb505e2c5b83b6f2e7ccb0675f6a`.
Two independent ABBA blocks produced the following actual wall-time means:

| Population | Baseline | Private cases | Candidate regression |
|---|---:|---:|---:|
| First ABBA block | 74.9644313s | 81.07346935s | 8.14925% |
| Second ABBA block | 71.459883s | 72.7266975s | 1.77276% |
| All eight trials | 73.21215715s | 76.900083425s | 5.03731% |

Overall thread CPU means were73.17578125s and76.875s. All eight complete DXBCs
and all eight complete disassemblies were identical to B. Every raw input,
output, disassembly and timing/configuration record was independently verified
in `006a-evidence/specialist1-case-confirmation-review.json`.

The synthetic private-case input is therefore **rejected as a reliable compiler
performance correction**. The family discriminator was prepared but its
dispatch prerequisite failed. The initial9.59255% favorable matrix remains retained as
an adverse example of why one balanced population does not establish reliable
margin. No pass-specific improvement follows from the original-input profile.

### Actual engine input has a separate timing question

The completed application producer in
[run48576808222](https://github.com/techrote/cybersand/actions/runs/48576808222)
subsequently supplied actual private-case HLSL, SHA256
`389bdd9787445774880bdf6b33758e7b20f333554c8edb99547564e00a6c67ad`.
Its115 private declarations are inside existing inner case blocks; the synthetic
input puts those declarations just outside the blocks. This is a lexical scope
difference in addition to mangled identifiers and copy-statement parentheses.
Both emitted and independently recompiled whole DXBC still match B exactly,
but identical final code does not establish identical intermediate compiler cost.
The negative synthetic repetition cannot substitute for a balanced timing of
this actual captured input. The separate actual-input ABBAABBA comparison in
run48582462589 measured B57.51449425s versus candidate54.16311345s mean wall
time: a5.8270195% improvement, with a60.2402731s candidate repetition retained.
The two ABBA blocks improved8.74963% and2.92982%, respectively.
The explicit whole-program mapping and its reproduction script are retained in
`PRIVATE-ENGINE-EMISSION.md` and`review_private_emission.py`; declaration-scope
moves are reported as compiler-input changes, not silently erased as renaming.

Original Main60 r1 naturally passes125 assertions and two captures, with a
58.650-second requested-world interval on an Intel Xeon6973P-C runner. The
second fresh-host repetition fails the unchanged startup assertion at62.401
seconds on an AMD EPYC7763 runner. The separate cold90 population passes all
four original rows in74.949 seconds total. Independent raw-reader, source,
native-runtime, cache and artifact replay confirms these mixed outcomes. The
application source remains unselected because repeatable Main60 and useful
startup margin have not been established. The modest actual-input compiler
improvement is retained without treating it as original application admission.

## Subsequent RGB/alpha representations: adverse result

The profile-informed per-case and whole-function RGB/alpha representations
completed in [run48580815104](https://github.com/techrote/cybersand/actions/runs/48580815104).
Artifact16423596501 has ZIP SHA256
`d15cad3a6dad6399180cee94a075a15142c601eeb6a7777e9a74eb0ea9c4a30f`.
The whole-function arm starts directly from B and does not introduce the
private-case graph, so it tests the component representation independently.

| Same-host mirrored population | Wall mean | Thread CPU mean | Wall change versus B |
|---|---:|---:|---:|
| B |69.69101125s|69.6875s|—|
| Synthetic private vec4 control |70.66181525s|70.6484375s|+1.39301%|
| Per-case RGB/alpha |80.86516775s|80.8671875s|+16.03386%|
| Whole-function RGB/alpha |81.7490336s|81.734375s|+17.30212%|

All eight whole DXBCs and disassemblies equal B, retaining25 temporaries and
19386 instructions. Both RGB representations are rejected as reliable compiler
improvements. The first per-case repetition was93.9246446s and the second
67.8056909s; this variability is preserved. It does not justify selecting the
favorable individual repetition. The original compiler profile motivated a
discriminating experiment but did not predict its outcome.

The independent replay verified all69 archive members,14 committed observer
inputs and every raw input/output/configuration/timing record. Its receipt is
`006a-evidence/specialist1-rgb-alpha-compiler-review.json`. The actual private
389bdd input remains a separate population from the synthetic control here.

The standalone complete-pair prototype subsequently exposed continued shader
work after discard, despite exact O2 component-bytecode custody. See
`PAIR-CACHE-AND-DISCARD.md` for the authenticated metadata, actual program
identities and the next explicit-ownership-branch discriminator.

## Reproduction

Unpack the retained profile artifact and run:

```sh
python tools/admission_003/shader_compiler_006a/compiler/review_profile.py \
  --profile /absolute/path/to/compiler-profile-48572953392 \
  --output /absolute/path/to/new-independent-profile-review.json
```

The current independent output is
`006a-evidence/specialist1-profile-review.json`. The complete archive retains
the raw ETL, decoded samples, PDBs, exact NuGet packages and lock, compiled reader,
reader source, original helper, whole original input/output, command logs and
custody receipt. Selective local extraction is recorded; omitted archive members
are not mislabeled as independently read by this replay.
