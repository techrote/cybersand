# Independent compiler and execution review — 006A

## Disposition and selected source

**Select Water neighbour reuse only as a modest, experimental integration
donor. The definitive compiler/startup and substantial gameplay-performance
objectives remain open. Draft/HOLD is required.**

The shader-only implementation is
`097fff3b161694bce6f8ab658137e78035f8f13a`, descended from published B
`cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`. Its canonical shader SHA256 is
`93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c`.
Independent publication review reconstructs the committed shader exactly from
the reviewed constructor, verifies that the implementation changes only the
shader, and verifies the subsequent literal-only source seals and appended Main
registration. Q and B registrations remain present. The receipt is
`reviews/published-water-source-097fff3b.json`.

The native GL ordinary and full-history preprocessor token streams remain B's
original streams. The explicit ANGLE implementation preserves complete-domain
OFF, domain ON and masks 7/31, the eight-ID dispatch, authored arithmetic,
current/previous histories, all original material cases and HDR output. No
native runtime, renderer configuration, texture ownership, upload mechanism,
resource reuse policy, Water parameter or application timing boundary changes
are part of this shader implementation. Native/backend qualification remains
an independent execution gate; source-token equality does not replace it.

## Actual execution improvement and its limits

Original partial, oriented Water coverage samples four neighbours to derive
coverage. The complete material finish later samples those same immutable
texels and decodes their material IDs again. The implementation carries the
already decoded **raw IDs**, before non-Water condition filtering, in the exact
above/below/left/right order. A per-call validity flag becomes true only after
all four original reads. Every other path retains the original gather. Separate
current and previous carriers preserve the original sampler authority, including
full-history side bindings and partial Water that projects to Empty.

Actual ANGLE output retains this mechanism. The valid IDs survive across base
colour evaluation, and a real `if_z` surrounds the 27-instruction fallback
gather, including all four redundant explicit-LOD samples. The candidate keeps
25 declared temporary registers. It has 19,400 static instructions versus B's
19,386 because the fallback remains present; the saving is conditional execution,
not source length or a smaller static instruction count. No catalogue switch
or case deletion is observed. Actual program and source proofs are retained in
`WATER-NEIGHBOUR-REUSE.md` and its linked receipts.

The corrected 1920×1080 Water comparison in
[run 48604079488](https://github.com/techrote/cybersand/actions/runs/48604079488)
uses B/C/C/B, 24 explicit warmup frames and 128 measured intervals per block.
Every one of the 512 frame intervals, frame counters, absolute boundaries and
statistics has been independently replayed. No observation is removed.

| Corrected fixed-input Water metric | B | Selected reuse candidate |
| --- | ---: | ---: |
| Mean interval | 959.542 ms | 938.640 ms |
| Median interval | 958.3485 ms | 937.5655 ms |
| 95th percentile | 972.657 ms | 953.591 ms |
| Maximum | 984.839 ms | 986.107 ms |
| Effective component FPS | 1.042 | 1.065 |

The mean improves 2.1783%; the median improves 2.1686%. Both candidate block
means are below both baseline block means. The maximum is slightly worse and
is retained. These are fixed-input component observations on Microsoft's
software Basic Render Driver through ANGLE, with GPU timestamps unavailable.
Every frame exceeds the 60 Hz budget. This is useful partial evidence for the
identified bypass, not substantial gameplay correction, physical-GPU throughput,
a tail-reliability guarantee or broad scene performance.

![All corrected Water frame intervals](figures/corrected-water-distributions.svg)

The figure's panels come from separate hosts. Absolute costs between panels
must not rank the two candidates. `plot_corrected_water.py` authenticates both
provider archives and reproduces the SVG and optional PNG from all observations.

## Alternatives and adverse executable evidence

The mission retains implemented alternatives and their actual failures. A
smaller source or instruction count was never treated as a performance result.

| Mechanism | Actual executable finding | Selection consequence |
| --- | --- | --- |
| Water oriented rank | Removes integer mask construction; 24 fewer static instructions. Hash-mode noise is hoisted onto other Water modes. Extra static divides occupy complementary routes. Corrected mean −1.0853%, median −1.0733% on its own host. | Retain as an isolated modest alternative. No combination with reuse was tested or selected. |
| Water byte shift | Both original divide-by-255 operations remain unconditional. Added shift/comparison/select work totals eight extra instructions. Corrected mean +0.7751%, median +0.7128%. | Reject as an execution correction. |
| Final cell-owner hash | Eight owner-hash evaluations per executed 3×3 search are genuinely removed. More loop-carried values and 25→26 declared temporaries remain. | No qualified sustained positive result; initial affected-panel timing was adverse and used the defective v1 boundary. |
| Corrosion contribution guards | Three real run-noise gates hold 16/12/16 hash bodies. The two live deep-noise regions remain unconditional and are masked afterward. | No qualified sustained positive result; initial affected-panel timing was adverse and used v1. |
| Particle density guard | All expensive hash/distance work remains unconditional; only predicates are added. | Reject the intended work-removal mechanism. |
| Compact neighbour eligibility | A genuine four-sample gate with a shorter predicate survives. | Initial scene differences do not establish a useful corrected gain. |
| Overlay override | Actual material-work bypass survives where overlays cover pixels. | Large-body companion evidence does not establish ordinary-scene gameplay improvement; v1 timings remain limited. |
| Two-component draw partition | Exact standalone frames and lower first-return costs were observed, but additional draw execution substantially worsened the discard-only version; guarded versions still cost more in the short matched controls. | No Main integration or rendering-architecture selection. |

The initial steady observer performed texture inventory after warmup. That
readback drained the graphics queue: the problem included the first partial
interval and further transient intervals. Those raw vectors and numerical
results are retained with their limitation. They are not trimmed, repaired,
relabelled as corrected FPS or silently replaced. Corrected v2 moves inventory
before the unchanged warmup population and anchors every measured interval at
the final warmup draw callback.

Complete actual-program receipts include
`reviews/cell-owner-actual-execution.json`,
`reviews/corrosion-actual-execution.json`,
`reviews/water-byte-shift-steady-48604079488.json` and
`reviews/water-rank-steady-48604079488.json`. All four cell and all four corrosion
steady programs were joined to their actual preflight HLSL and whole DXBC.

## Compiler and application boundaries remain separate

The compiler investigation recovered genuine emitted input, retained the latest
valid observer, performed bounded matched direct comparisons, and captured a
symbolized CPU profile. Optimizer/vectorization/reference-dataflow work dominates
the observed compiler stack population; those sampled counts are unweighted
attribution, not exact pass durations. Source reshaping can alter compiler work
even when final DXBC is identical. It therefore matters that the synthetic
private-case specimen and actual engine emission differ in declaration scope.
Their measurements remain separate.

The retained eleven direct matrices reject reliable gains from bucket helpers,
burn factoring, loop barriers, alternative carriers, flattened structured guards,
RGB/alpha representations and local noise loops. The actual private-case input
showed a modest matched mean benefit but inadequate reliable startup margin.
The indexed-result apparent large improvement lost all 57 flair case labels in
the executable; it remains a suspected miscompile, **not a proved pixel defect**,
because its proposed actual pixel request was never dispatched. Source and
adverse versions remain recoverable in the experiment ledger.

Selected reuse source is also joined to the actual Main diagnostic in
[run 48609518687](https://github.com/techrote/cybersand/actions/runs/48609518687):

| Actual complete program | SHA256 |
| --- | --- |
| Emitted HLSL | `5328a3215673c5eeb1e92971a305db7d5007a6c7281beecb91d0435e84a50b5f` |
| Whole DXBC | `efb33771359cba1e0f449505e3ca41aed2b4670c7f6e8e5d45348a431f476a1a` |
| Live observed compiler file | `e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7` |

All 111 producer artifact members, nine diagnostic source inputs and 153 native
inputs were checked. The complete-domain-OFF diagnostic uses the genuine retained
native source/build `5feaf97c…`; its source identity is not relabelled as the new
shader commit. The actual HLSL and whole DXBC exactly match the standalone and
corrected steady programs. Independently decoding the failed original Main r2
caches finds the same complete program, while retaining that producer's failure.

The separate direct helper reproduces the whole DXBC with the original module,
`main`/`ps_5_0`, flags 49152/0 and loop macro 1. It measures **49.0816298 seconds
wall and 49.078125 seconds thread CPU**. Device creation takes 0.0052843 seconds
and pixel-shader creation 0.0492449 seconds in that helper. These are separate
post-original diagnostic API observations, not in-engine compiler timing, GPU
execution, a balanced compiler improvement or a Main60 pass. `build.compiler`
identifies the C++ compiler `cl.exe`; it is kept distinct from D3DCompiler.

| Original application route | Preserved result |
| --- | --- |
| Complete Main60, repetition 1 | PASS: 125 original assertions, two captures; requested-world interval 57.037 s. |
| Complete Main60, repetition 2 | FAIL: 14 checks, no captures; original authored-start assertion fails, requested-world interval 66.267 s; natural exit 1. |
| Separate full-history cold90 | Natural PASS in 77.052 s; original first-return 68.534926 s and four finite/progress rows. |

The independent qualification specialists replay these original fixture results.
The cold component does not substitute for the strict full-reference visual
population. Main r2 remains a genuine deadline failure; a successful isolated
repetition and a direct compiler time are not reliable startup margin. See
`reviews/water-main-r1-emission-48609518687.json` and
`reviews/water-main-r2-failed-cache-48609518687.json` for the independent program
and failed-cache boundaries.

## Remaining admission and integration boundaries

Original palette/native/backend, sampling and the other affected source-bound
results are tracked by the independent qualification authority. This compiler
review does not grant those gates by inference. Large original source archives
are recovered through a read-only transport: retain every scientific member,
verify the original provider digest and complete manifest, and reproduce any
omitted redundant source tar exactly with the original Git/LFS export environment.
The secondary scientific replay executes the original reader AST after explicit
external provider, source, manifest and cohort joins. Its source review is
`reviews/palette-recovery-replay-source-review.json`; the actual cohort outcomes
remain separate. Recovery is not a new qualification run or a reason to weaken a
reader.

The qualification authority owns the final applicable gate matrix, including
which original populations remain pending or unexecuted. Neither this review nor
the component figure grants strict 106-row/212-comparison qualification,
physical-GPU gameplay, the complete
cumulative admission, or the unresolved reliable Main60/compiler objective.
Convergence must preserve these exclusions and the failed versions. No untested
combination, native replacement, renderer workaround, timing change, principal
branch advance, sibling-branch change or PR966 readiness change is authorized
by the selected donor.

`COMPILER-EXECUTION-CUSTODY.json` indexes the exact compiler-review source,
constructors, receipts and figure bytes, plus original provider archive
references. The separately updated experiment ledger retains every earlier
matrix and rejected version. A source-only bundle requires the published B
prerequisite; the mission recovery volumes carry the original provider archives.
