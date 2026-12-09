# Experimental Empty program-row transport

This isolated candidate starts from published P `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It contains neither the integer-predicate experiment nor the withdrawn cellular-loop bound or isolated Empty-first branch experiment.

## Bounded change

Only the ANGLE bounded-crossfade shader variant gains four flat `vec4` values and one flat eligibility value. Every vertex reads the same four literal coordinates from the actually bound live program texture at LOD zero. A fragment may consume those values only for exact material ID zero and an actual program texture size of 4 by 256. All nonempty IDs and unsupported texture dimensions retain the original four per-fragment reads. Other renderer variants retain their original source branch.

The transformation preserves the original Empty row coordinates exactly: `(0.125, 0.5/256)`, `(0.375, 0.5/256)`, `(0.625, 0.5/256)` and `(0.875, 0.5/256)`. Every value is sampled anew for each draw. There is no CPU cache, retained cross-draw state, new owner authority, default switch or traversal bound. No vertex position, UV, body transform or source-color hint is changed.

All color arithmetic remains in the fragment function in its original order, including condition response, tint, alpha, emission and custom flair. The variation-dependent material-color lookup remains per fragment. Current and previous callers use their original material IDs and conditions and the actual program bound for that draw. Native source, runtime publication, immutable images, live controls and history ownership remain unchanged.

## Proof and execution boundaries

`verify_empty_program_transport.py` reconstructs the exact P shader by removing only the registered vertex declarations/function and replacing the bounded four-read selection with its original statements. It verifies the literal fallback samples, source scope and exactly representable coordinates. This is a source transformation proof; stage precision, resource binding and renderer behavior still require actual execution.

Godot documents full precision as the default and flat varyings as uninterpolated values: <https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html>. Actual emitted ANGLE/DXBC precision and the unchanged original HDR controls remain authoritative for this candidate.

The additive `verify_empty_program_transport_egl.py` executes the extracted original and candidate functions on software Mesa EGL with RGBA32F outputs. It exercises all byte IDs and varied conditions, signed-zero/HDR/alpha inputs, custom Empty flair, consecutive in-place updates, replacement program texture objects, RGBA32F/RGBA16F programs, and unsupported dimensions. Separate paired current/previous base-color calls use distinct IDs and conditions at four blend values, including extrapolation. The observer records a transport-hit witness and an altered-row adverse control. These component controls do not substitute for full Godot, ANGLE, Main, original Mature or physical acceptance.

Local component timing samples are retained, including adverse tails and earlier versions of the observer. Their median movement is an exploratory observation, not a demonstrated complete-renderer or original-workload gain. Original numerical families, full-history106/212, all23 live-body controls, live LUT behavior and balanced original Main/Mature execution must independently qualify before any selection. No previous emission-only experiment supplies this candidate's acceptance evidence.

## Registration and qualification

Only the canonical shader and its five exact source/hash readers change. Frozen historical shader references and numerical predicates are untouched. The existing registered source controls, ordinary palette/prepass/sampling/emission/history controls, all seven domain controls and strict full-history population remain mandatory. The final source must separately meet the complete application, publication, portable and physical acceptance obligations.
