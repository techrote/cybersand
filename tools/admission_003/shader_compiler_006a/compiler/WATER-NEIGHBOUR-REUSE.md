# Exact Water neighbour reuse: execution specimen

`water_neighbour_reuse.py` starts from published B and produces the complete
shader SHA256
`93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c`
(159,418 bytes). Its portable entry point is
`generate_runtime_shader(B_bytes, "water_neighbour_reuse")`; both input and
complete output identities are fixed. This is separate from byte-count and
oriented-rank experiments. It does not change textures, uniforms, uploads,
resources, renderer selection, history predicates or authored float arithmetic.

## Actual repeated work in B

The actual complete B executable retains two distinct four-read regions. The
oriented coverage path for a partially filled Water cell reads right, left,
below and above with explicit level zero. Later, `material_colour` reads above,
below, left and right again for relief, contact and related finish consumers.
Both regions use the same current sampler and world coordinates. The second
region remains in the actual DXBC after the original compiler's optimization.

The independently authenticated B program in
[execution screen 48593657735](https://github.com/techrote/cybersand/actions/runs/48593657735)
is HLSL SHA256
`8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342`,
whole DXBC SHA256
`fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f`
and assembly SHA256
`6669c087baf66c30fd25c4912d05f104d0b34ff9c37c5898643e5563ebf680b5`.
The original operation-count/source review is retained in
`reviews/execution-screen-48593657735.json`. Static repeated samples establish
a candidate mechanism; they do not establish texture latency or speedup.

## Exact producer and consumer relationship

The original `sampled_water_condition_byte` and `sampled_material_id` helpers
contain identical `floor`, clamp, half-cell offset and world-size division
expressions. Both select the same current/previous sampler using
`previous_snapshot`, explicitly sample level zero, and decode the red component
with `int(floor(value * 255.0 + 0.5))`. The condition helper additionally decodes
the green component for Water. The source is immutable during the draw.

The candidate copies the decoded raw material ID before the condition helper
replaces a non-Water condition with zero. It does not substitute Water-only
IDs for the original neighbours.

| Original coverage read | Carrier lane | Existing finish consumer |
| --- | --- | --- |
| Right | `w` | Right neighbour |
| Left | `z` | Left neighbour |
| Below | `y` | Below neighbour |
| Above | `x` | Above neighbour |

Every carrier starts with validity false. Only completion of all four original
calls changes validity to true. The original gradient expressions, read order,
orientation, coverage masks and membership tests remain literal. The current
finish uses the carried vector when valid and otherwise executes its complete
original four-read gather.

## Protected paths and histories

Non-Water, disabled projection, hash coverage, fixed coverage and the original
sample-count-zero/sample-count-four early returns do not acquire a valid
carrier. Their original gather remains. Any other signed-count path retains
its original four-read behavior before validity is set; no normalized-byte
assumption is needed for that control flow.
A partially filled Water cell projected into Empty still consumes the raw
neighbours for its original Empty relief; the carrier retains those IDs. An
outside-view current finish likewise sees the same neighbours at the original
world coordinate.

The current projection and current material finish both retain
`previous_snapshot=false`. The previous projection has a separate carrier;
its bounded base-colour finish does not consume it. Existing full-history side
passes retain their bound current texture as the authority for both original
producers. This candidate does not replace that authority with
`reference_current_cell` or the palette-cache texture.

All additions are in the explicit ANGLE preprocessor domain. Native ordinary
and native full-history token streams equal B. Reversing the five changed
function representations reconstructs the entire original shader bytes.
The complete original texture-expression population is unchanged; runtime
work is removed only through reuse on the proven valid path.

## Independent source controls and workload exposure

The constructor refuses changed B bytes, repeated transformation and an
unregistered arm. Both other specialists independently reviewed sampler and
coordinate identity, raw-ID capture, lane mapping, validity and history
boundaries. Supplementary Godot 4.7.2 parser checks passed all three complete
domains and the original mask-7/mask-31 specializations; these are source/parser
checks, not the pinned 4.7 renderer qualification.

The original Water fixture's current RG8 plane SHA256 is
`7e9906de8d8c96b974ee733321295ccc0c9c4f186a505dd8428ef65614f98e61`.
It contains 5,768 partially filled Water cells among 16,896 logical cells
(34.14%). Its previous plane has 6,328 such cells (37.45%), whose separate
projection reads remain. These are logical input-cell proportions, not exact
physical-pixel counts or measured shader time.

## Actual preflight confirms the four-read bypass

The first actual-engine preflight in
[run 48604079488](https://github.com/techrote/cybersand/actions/runs/48604079488)
uses source `969334abb9337fa6a57eea0b4a2c618217abc068`. Provider artifact
`16433366513` has ZIP SHA256
`f1eecd581b64592030c039eac7b7efb5a2e0f072b8cd721d0ba744a67a5eb449`.
Independent replay checked all 201 archive members, 46 committed source inputs,
the natural successful owned processes, and the actual HLSL, whole DXBC and
post-clock disassembly joins. The source-pinned finite framebuffer reader
reports all five standalone rows exact; this population does not replace the
original affected backend and numerical qualification.

| Actual program | Identity |
| --- | --- |
| Complete HLSL SHA256 | `5328a3215673c5eeb1e92971a305db7d5007a6c7281beecb91d0435e84a50b5f` |
| Whole DXBC SHA256 | `efb33771359cba1e0f449505e3ca41aed2b4670c7f6e8e5d45348a431f476a1a` |
| Assembly SHA256 | `e4ef0069284069bf2b463febeb926f3f023e4aaf40d2b22f7abe6381b9bfabe0` |

Actual raw IDs survive in register `r8`, in the required x/y/z/w order. The
validity flag remains in `r5.x` across base-colour evaluation. A real
`if_z r5.x` encloses the complete fallback gather: 27 instructions, including
four `sample_l` operations, two vector divisions and the original clamp/decode
work. A valid carrier bypasses that entire region. The original implicit world
sample remains outside these controls.

The candidate has 19,400 static instructions versus B's 19,386 and the same
25 declared temporary registers. It retains all 17 catalogue switches, all
124 case-label occurrences, all 1,200 `dp3` instructions and all 55 static
explicit-LOD samples. The fallback samples remain in the binary but cease to
execute on the valid-carrier path. A temporary declaration count does not establish physical register
occupancy or scheduling cost. No catalogue switch or case deletion is observed;
the identified saving is the guarded gather, with broader original controls
still required.

The complete independent receipt is
`reviews/water-reuse-preflight-48604079488.json`, SHA256
`4f3953e72d41aad59f8763f674feea0328f1215b8d9bfb134ae2dcecb4c620da`.

## Corrected full-HD Water result: modest positive component evidence

The completed corrected-boundary artifact from the same run is
`16434846821`, ZIP SHA256
`b817888d0307ae5036b5bab719af9917f88b7caa681bccca7e179703b2f1469b`.
Independent custody replay checked all 297 archive members. The two actual
steady HLSL/DXBC pairs exactly equal the preflight B and candidate programs.
The naturally completed owned process returned zero in 724.438 seconds;
compilation, setup, HDR checks and warmup lie outside the measured intervals.

All four blocks have the corrected `frame_post_draw` boundary, 24 preceding
warmup callbacks and 128 original positive intervals. Every counter advances
once per interval; all absolute clock/frame ranges are disjoint. Independently
recomputed statistics retain all 256 observations per arm, including outliers.

| Full-HD fixed-input Water metric | B | Reuse candidate |
| --- | ---: | ---: |
| Mean frame interval | 959.542 ms | 938.640 ms |
| Median | 958.349 ms | 937.566 ms |
| 95th percentile | 972.657 ms | 953.591 ms |
| 99th percentile | 977.975 ms | 965.433 ms |
| Maximum | 984.839 ms | 986.107 ms |
| Effective component FPS | 1.042 | 1.065 |

![Every corrected Water interval, in separate matched-host comparisons](figures/corrected-water-distributions.svg)

The figure uses all observed intervals. Its second panel retains the separately
measured adverse byte-shift experiment; absolute panel costs come from different
hosts and cannot be compared as a candidate ranking. `plot_corrected_water.py`
reproduces it from the two pinned provider archives without smoothing or trimming.

The mean interval is 2.1783% lower and the median is 2.1686% lower. The ordered
block means are 960.237, 937.218, 940.062 and 958.846 milliseconds for B/C/C/B.
Both candidate blocks improve relative to both baseline blocks; the baseline
bookends differ by -0.1448%. The candidate maximum is slightly worse and is
retained. With only 256 observations per arm, the 99th-percentile statistic has
three observations in its upper tail; it is not a frame-time reliability claim.

This is one AMD EPYC 7763 Windows runner exposing two cores and four logical
processors, with Microsoft's software Basic Render Driver through ANGLE. The
engine's GPU timestamp field is unavailable on this route. All 512 frame
intervals exceed the 60 Hz budget. The result supports a modest fixed-input
component improvement consistent with the identified read bypass; it does not
establish substantial gameplay correction, physical-GPU throughput or broad
scene performance. Original source-bound numerical qualification and repeat
performance controls remain separate.

The independent program/vector receipt is
`reviews/water-reuse-steady-48604079488.json`. It joins actual binaries,
process closure, raw log, corrected clock boundaries, all interval statistics
and runner identity. Complete numerical/source-reader qualification belongs to
the independent qualification authority.

## Remaining rendering and performance gates

The first actual program preserves the valid carrier and effective branch, but
four integer values and a validity flag still live across base-colour
evaluation. Their changed scheduling may offset the saved reads. The actual
temporaries and instruction/control paths remain retained with full HLSL and
DXBC so later source, engine or backend results cannot silently inherit this
one program's finding.

The first original-engine finite raw screen and corrected-boundary natural
1920×1080 Water comparison are retained without removing samples. Non-Water
overhead, repeat measurements and actual full-history controls remain separate gates. Native source
identity does not replace native framebuffer qualification. A component result
does not establish active Main gameplay, physical-GPU FPS, original Main60 or
cold90 admission. This remains a partial experimental candidate until its
applicable original qualification and wider performance obligations are met.
