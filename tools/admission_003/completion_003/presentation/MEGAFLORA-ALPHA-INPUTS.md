# Exact Megaflora appearance input reduction — experimental

This isolated candidate is based on published source
`42a4b55a0b338343828af2b3d6aa4424dd03cacb`. It has no admission or performance
credit until its independent original controls and measured applications return.
The principal PR remains Experimental / Draft / HOLD.

## Source proof

For IDs167–197, `material_colour` has `local_finish_only=true`,
`uses_structured_fill=false`, and `building=false` because the last building ID
is131. The ID dispatch in `apply_material_flair` chooses
`apply_megaflora_finish` before consulting custom flair. That finish overwrites
every RGB component with its original botanical identity and coordinate hash;
its input alpha survives unchanged. No neighbour or contact function runs for
these IDs.

The candidate keeps the exact original variation, atlas coordinates and sampled
alpha, curve sample, `smoothstep`, alpha sample, `mix` and multiplication. It then
calls the byte-identical original Megaflora finish. Tint, brightness, emission RGB
and decoded flair inputs cannot affect this path and are omitted from its input
preparation. Live alpha edits, arbitrary curve values, botanical roles, phases,
coordinate variation, all31 identities and both history selections remain.
The dispatch keeps one return, consistent with the original FXC control-flow
practice. The sole generic flair call is inside the non-Megaflora branch, so
its now-unreachable Megaflora dispatch is removed rather than inlined twice.
Every other material keeps the original sequence of operations.

`material_base_colour` is byte-identical to G. This is necessary because ANGLE's
existing bounded previous-history crossfade calls it directly and consumes its
RGB. The separate emission pass, full-history ABI, current/previous images,
domain policies31/7, explicit OFF fallback, HDR storage, regional eligibility
and all live controls remain their original systems. The three exact vapour
program hashes and the material-domain source seal are renewed for this actual
shader; arbitrary edited shaders still fail closed.

## Qualification

The isolated workflow executes the original strict106-row/212-comparison
full-history oracle and original palette, sampling, prepass, emission, history,
source, material-domain, regional and particle controls. It uses a genuine
same-run Windows native build for original Main and Mature cases. Main's60-second
fixture clock and every original1,200-second Mature process clock remain.

An additive proof compares the candidate against the separately authenticated G
shader across all31 IDs and256 condition bytes, alternating current/previous calls,
negative world coordinates and seven live appearance configurations. They cover
authored inputs, live alpha, custom flair/HDR, reversed and equal curves,
nonfinite discarded RGB and nonfinite retained alpha/curve inputs. Its packed
float32 output is compared exactly, without introducing a tolerance. Every first
and steady return is saved, along with an independently rendered one-bit adverse
arm. The Python reader independently verifies all42 frame files and all444,416
component comparisons and adverse bits. This additive test does not replace the
original strict or application populations.

Source inspection and parser success do not establish numerical parity, startup
improvement, repeatable Mature completion, physical frame rates or owner acceptance.
