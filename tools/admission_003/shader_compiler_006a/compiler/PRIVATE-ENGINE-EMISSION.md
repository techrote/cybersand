# Actual private-case emission and compiler-input boundary

The actual shader source produced the original complete vertex and pixel DXBC
byte-for-byte. Its emitted HLSL is nevertheless distinct from the earlier direct
specimen. The negative synthetic ABBA result must not be assigned to the actual
compiler input without measuring that input.

## Authenticated actual source

Hosted [run48576808222](https://github.com/techrote/cybersand/actions/runs/48576808222)
used source `ee380ba739d9023816498e8f1a7637443396202e`, tree
`05e362a6ab5b405fc2ac34f73dfa823facd7e538`. Artifact16421435482 contains the
original Main repetition1 and a separate complete-program producer. Its ZIP is
5,275,092 bytes, SHA256
`3072daf6c7bf5fab9840767e576fe4d9678fd4c6f6a4705b158f4f119c7d796f`.

| Input/output | Identity |
|---|---|
| Actual palette shader | `7e758d9759d8cbc5b452edef32ee803c8e1387101ca44758c1dc84bc4315e3bc` |
| Actual bounded complete variant | `7d4702207fe5b9ee5aafcb5e57a164e328cb0c5297559f62dbb7139dbeb6b6b3` |
| Actual engine HLSL, 242,204 bytes | `389bdd9787445774880bdf6b33758e7b20f333554c8edb99547564e00a6c67ad` |
| Earlier synthetic HLSL, 235,629 bytes | `b30774f53894bd935b0c5b877f6a431277475d12629d6f328087f63f1098f185` |
| Actual full pixel DXBC, 589,544 bytes | `fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f` |
| Actual full vertex DXBC, 4,272 bytes | `6e09c9753e93431e47385d630d99b9b214816c4feb374ec9e44ebd1b6b3fe151` |

Both complete bytecodes equal the original Q/B programs. The separate original
API helper also reproduced the entire cached pixel bytecode from the actual
242,204-byte input. Its one observation was53.0104378s wall and53.0s thread CPU,
using the same E37A compiler module and flags49152/0. This is not a balanced
comparison with B and does not establish an improvement.

The separate producer naturally closed after180 frames in76.4131549s under its
unchanged180s watchdog; readiness was observed at66.246994s. It reported explicit
domainOFF, no specialization, absent-family mask0, original root HDR, pinned
Godot4.7, actual ANGLE and genuine retained native source/build5feaf97. These
producer clocks are not the original Main60 clocks.

## Exact source differences

`review_private_emission.py` binds the three complete input hashes, all95
function signatures and all nonfunction HLSL tokens. Its result is:

| Function population | Actual difference from the direct specimen |
|---|---|
| 70 functions | Identical tokens |
| 22 functions | Ordinary scoped numeric local suffix renumbering |
| Engine `main` |20 declared locals renumbered by a consistent116-ID offset |
| Building finish |58 private identifiers mapped;58 declarations move into an immediately nested case block |
| Material flair |58 private identifiers mapped;57 declarations move into an immediately nested case block |

The building and flair bodies also add parentheses around117 introduced
identifier-only result-copy statements. Only those exact copy forms may be
normalized; arithmetic grouping and other operators remain visible.

For each of the115 declaration moves, the direct declaration is the first
statement in its outer case block. The immediately following inner block
contains its uses and is followed immediately by the outer closing brace. The
initializer's immutable input binding is unchanged. After explicitly recording
these moves, matching the private identifiers bijectively and comparing scoped
local suffixes, **all literals, arithmetic grouping, operators, predicates,
selectors and original call targets match**. The raw source differences remain
retained, and the comparison does not relabel them as identical compiler inputs.

This is the useful counterexample to transferring compiler timings by semantic
equivalence: a source scope change can alter intermediate compiler work even
when the final full GPU program is identical. The actual input must be compiled
in its own balanced population.

## Measurement and admission status

The earlier repeated synthetic population remains negative: b307… averaged
5.03731% slower than B over two ABBA blocks. The actual389bdd… input was not in
that population. `actual_private_input.py` imports the exact observed input from
the pinned provider archive, checks nine independently hashed custody members,
the complete-OFF producer, original engine/native/compiler identities and full
bytecode reproduction, and returns the bytes without rewriting them. All
acquisition occurs before the compiler trial clocks. The positive control and
20 corrupted-evidence refusals are retained.

The exact actual input subsequently completed two balanced ABBA blocks in
[run48582462589](https://github.com/techrote/cybersand/actions/runs/48582462589),
artifact16422168649. Its 8,844,756-byte archive has SHA256
`14d0e1c6a3845f08be3ed1ce96f0b41f549b82641dd4d974c1a562373f94cf0e`.
All80 members,12 pinned observer inputs and all eight raw compiler records were
independently checked. The E37A module, original flags49152/0,180s child bound,
complete input identity and complete original DXBC reproduction held in every
trial.

| Population | B wall mean | Actual private wall mean | Improvement |
|---|---:|---:|---:|
| First ABBA block |57.2633893s|52.25305295s|8.74963%|
| Second ABBA block |57.7655992s|56.07317395s|2.92982%|
| All eight trials |57.51449425s|54.16311345s|5.82702%|
| Thread CPU, all eight |57.5078125s|54.1640625s|5.81443%|

This is a modest measured improvement for the actual input, distinct from the
negative synthetic result. All eight full DXBCs and disassemblies still equal
B. The candidate's individual wall times were52.7100884,51.7960175,51.9060748,
and60.2402731 seconds. Its final repetition was slower than every baseline
repetition, and none achieved the45s engineering objective on this host. This
population therefore establishes a useful partial compiler result, not reliable
Main60 margin. It does not identify which particular scope/name/copy difference
caused the improvement, or measure candidate-specific optimizer-pass costs.

The actual shader also has insufficient startup reliability: original Main
repetition1 naturally completed all125 assertions/two captures at58.650s
requested-world return, while repetition2 failed its original60s assertion at
62.401s. The separate original cold90 route passed. Specialist3 independently
validated those original outcomes; they remain separate from this compiler
source review. A single successful Main does not select the source for admission.

Captured bytecode identity proves preservation for this exact complete ordinary
program and binding layout. It does not substitute for the original native
historical atlas, full-history transport, specialized-domain and strict
cross-backend populations. This mechanism remains unselected because the
measured improvement is insufficient to establish reliable original startup.

## Reproduction and retained records

```sh
python tools/admission_003/shader_compiler_006a/compiler/review_private_emission.py \
  --baseline /absolute/path/to/original-B-input.hlsl \
  --specimen /absolute/path/to/b307-private-specimen.hlsl \
  --actual /absolute/path/to/389bdd-actual-engine-input.hlsl \
  --output /absolute/path/to/new-private-mapping.json
```

`006a-evidence/private-case-emission-review/` retains the unrestricted initial
comparison and full textual differences. The explicit mapping is
`006a-evidence/private-case-emission-mapping.json`; every moved local and every
permitted identifier mapping is listed. The exact input-import control is
`specialist1-specimens/actual-private-input-controls.json`. The original artifact
retains source templates, full bytecodes, cache custody, original producer and
API logs, engine/compiler observations and original Main evidence.
`006a-evidence/specialist1-actual-private-compiler-review.json` retains the full
eight-trial independent replay, source/provider joins, exact flags and both
ABBA block calculations. The earlier synthetic adverse result remains retained
under its own input hash and population.
