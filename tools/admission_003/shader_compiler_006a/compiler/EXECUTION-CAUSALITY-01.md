# Sustained shader execution: independent causal review

The active objective is sustained rendering efficiency. Compiler startup timing
is retained as recovery evidence; it does not select a production candidate.
No runtime, resource ownership, upload architecture, simulation authority,
renderer default, original watchdog or numerical assertion changes here.

## Actual guarded programs retain an ownership branch

[Guarded standalone run 48588545202](https://github.com/techrote/cybersand/actions/runs/48588545202)
used source `a20137861011a661113a881f576ba8ddb3f57fa8`. Provider artifact
`16426178214` has ZIP SHA256
`529b3d1abad2431fb5d1151d98f72b179deed01dde08b8ea7906324e211791f7`.
The independent replay checked all 211 archive members, 24 committed source
inputs, and the process, request, stage, raw log, emitted HLSL, whole DXBC and
assembly joins. Both arm processes naturally returned zero with closed owned
process trees. This is the standalone population, not original Main/cold or the
complete registered rendering qualification.

| Actual program | Whole DXBC SHA256 | Instructions | Declared temporaries |
| --- | --- | ---: | ---: |
| B | `fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f` | 19,386 | 25 |
| Guarded building | `11045c1c00354973752b1133e037ef7cbbafb6e589eb49419cfc015699300118` | 7,862 | 24 |
| Guarded complement | `974d7d557721dc9e118da0ddb3fc3792a334473d38c078542226c61a4c66688a` | 13,180 | 24 |

The building bytecode tests the actual displayed material against 81 and 131
and combines that with `inside_view`. Its positive branch encloses the large
material computation; the rejected branch ends with unconditional discard.
The complement retains the inverse ownership branch. This directly addresses
the earlier discard-only representation, whose arithmetic followed discard
without an ownership skip. Static instruction counts do not measure execution
latency or physical register occupancy.

All five standalone raw comparisons were exact. Their three-sample synchronized
whole-graph timing medians nevertheless regress:

| Fixture | B median, microseconds | Guarded pair median, microseconds | Change |
| --- | ---: | ---: | ---: |
| All 256, first state | 78,988 | 81,993 | +3.80% |
| Partition quad edges | 107,995 | 120,990 | +12.03% |
| Current 81, previous 1 and 2 | 157,886 | 168,002 | +6.41% |
| All 256, settled | 75,000 | 81,991 | +9.32% |
| All 256, swapped R8 | 77,999 | 82,853 | +6.22% |

These are three samples per state from separate ordered arm processes. They are
neither sustained FPS distributions nor GPU-only durations. The first sample
of each state is visibly higher and remains in the evidence. A pooled median
across different states does not replace matched sustained measurements.

## Generated incoming colour work explains a distinct overhead mechanism

B has one static implicit texture sample instruction. Each guarded component
has four: the original user world sample and three mutually exclusive Godot
incoming CanvasItem colour alternatives for MSDF, LCD and ordinary textures.
The normal TextureRect path executes one of those three alternatives, not all
three. The MSDF alternative also retains derivative and texture-size work.

The actual HLSL and DXBC show why these alternatives remain live. An owned path
overwrites the complete output colour, but a discarded path retains the
incoming colour through the generated final output. B overwrites colour on
every path, allowing the default colour setup to disappear. The guarded
representation therefore introduced observable generated work even though
discard suppresses its output.

The separately reviewed `guarded_zero` experiment assigns a constant colour
immediately before each existing unconditional discard. It keeps discard and
every owned expression. Removing those constant assignments reconstructs all
four original guarded shader/HLSL components exactly; both native preprocessor
domains are unchanged. This is a dead-value correction, not transparent
blending. Actual emitted elimination, strict pixels and positive sustained
performance remain required.

## Pinned Godot timing APIs do not supply ANGLE GPU timestamps

All statements in this section refer to the actual engine source revision
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, not a later engine or a generic API
expectation. The source identities are recorded in
`provenance/godot-render-timing.json`.

[RendererViewport](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.cpp)
captures timestamps around viewport rendering. Its CPU and GPU getters convert
their stored differences to milliseconds. CPU timestamps come from
`OS::get_ticks_usec()`; they describe the rendering submission interval and can
include synchronous driver work, but omit scripts, simulation and later
explicit synchronization. They are not per-thread CPU consumption counters.

[GLES3 utilities](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/drivers/gles3/storage/utilities.cpp)
issue and read GPU timestamp queries only when `GL_API_ENABLED` is compiled
and `RasterizerUtilGLES3::is_gles_over_gl()` is true. The
[Windows backend](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/windows/display_server_windows.cpp)
calls `RasterizerGLES3::make_current(false)` for `opengl3_angle`; native
`opengl3` selects true. Consequently these viewport APIs do not populate GPU
query measurements on the pinned ANGLE route, including WARP. A zero or other
raw field is not evidence of a free GPU operation; the benchmark must mark the
ANGLE GPU duration unavailable.

The GLES3 timestamp storage has a three-frame ring. Readback consumes an older
frame, so a getter immediately after a draw cannot be silently paired with that
draw's wall duration. The benchmark records synchronized whole-graph wall time
separately and must retain frame association and availability for auxiliary
rendering counters. Neither first compilation nor capture encoding belongs in
the sustained frame population.

## Density rejection: source hypothesis rejected by actual lowering

`particle_density_guard.py` starts from exact B and changes only the explicit
ANGLE domain of `lattice_particle`. The original initial hash `h` and returned
`h` remain literal. The density factor is the existing
`step(1.0 - density, h)`. When it is zero, the original final hit is the product
of zero and another step result, hence exactly positive zero. The position
hashes and local-distance computation cannot affect either returned component.

The candidate initializes hit to zero and evaluates the original position,
local coordinate and complete hit expression only when that factor is nonzero.
Both original position hash expressions and the accepted hit arithmetic remain
literal. It retains one public return, every material callsite and both history
paths. At source level this bypasses two hash calls for each density-rejected
particle without changing noise expressions or banking unrelated calls.

The portable constructor admits only B and the registered arm
`particle_density_guard`, then requires the entire generated source hash
`bf83aa4d03246ac22bfefeb08b3c0910a700ba1380925c4e0fa09d332a339970`.
The synthetic HLSL hash is
`150790614670164a1568843bbcdd635a53c1f4b986ce88a3d8d2a98aaa2f4c9e`;
it is not actual engine-emission custody. Native ordinary and full-history
preprocessed tokens equal B. Independent parser/source review passed.

The subsequent actual-engine screen
[48593657735](https://github.com/techrote/cybersand/actions/runs/48593657735)
passed all five finite raw framebuffer comparisons, but the compiler flattened
the new branch. The complete opcode histogram equals B plus 18 `and`
instructions; every original hash, sample and control-flow ancestry remains.
The two position hashes therefore still execute before the density mask. The
execution mechanism is rejected, and this arm was removed from the sustained
1920×1080 request. The actual program identities and independent instruction
replay are retained in `EXECUTION-CAUSALITY-02.md` and
`reviews/execution-screen-48593657735.json`.

## The large indexed-array compiler reduction is adverse evidence

[Indexed result run 48585956500](https://github.com/techrote/cybersand/actions/runs/48585956500)
used the original compiler module and flags. The B/C/C/B mean compiler times
were 61.12144275 and 31.3364665 seconds. The candidate's whole DXBC changes to
`4e3817b4134b53b0145e7b11619d799758c106b3b4ec1b5243b40013ffb5804f`.

Independent replay verifies all 53 archive members, 26 committed source inputs
and all four raw compiler logs. It also finds that every one of the eight core
flair switches disappears: 57 case-label occurrences are gone, while the
building switches and labels remain. Static instructions fall from 19,386 to
12,717; sine/cosine and hash arithmetic also falls. There is one actual
indexable array despite two source arrays, and no replacement 57-way if chain.
The original helper continues to fail its whole-DXBC equality assertion for
both changed outputs; that failure is retained.

The source inverse preserves the authored cases, but this executable reduction
is strong evidence of a lowering defect rather than an approved optimization.
The separate actual framebuffer request was never dispatched before the
execution-priority change, so no pixel defect has been established. The
initialized-array repair's compiler request was also withdrawn before
publication. No compiler improvement, rendering or application admission is
granted. Both source experiments remain recoverable; the active mission
evaluates sustained execution instead of extending compiler-only trials.

Independent raw receipts: `specialist1-guarded-execution-review.json`
SHA256 `85000655e023a26b7087ea05491c8eb095f7d89928d1a11bd54ca780aceea7e9`,
`specialist1-indexed-adverse-review.json` SHA256
`d15b3c18da274d63bbc40ad000dc48aa96a2cde8f46241d00d299b8215299001`.
