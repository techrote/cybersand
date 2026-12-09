# Experimental integer material predicates

This isolated candidate starts from published source `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It changes only the bodies of `is_relief_solid` and `is_liquid_surface` in the canonical palette shader. Five source-registration readers receive only the corresponding exact shader hashes. It does not contain the withdrawn cell-bound experiment or the isolated Empty-first experiment.

The two predicates use fixed unsigned membership words for the original literal low material IDs. The solid predicate retains its original inclusive 38–131 range and unknown-ID fallback. Each shift independently masks its count to 0–31, including negative and extreme signed inputs, so correctness does not depend on short-circuit evaluation. The original boolean return values and every subsequent bool-to-float conversion, color operation, texture sample, history operation, selected branch body, live body transform and fallback remain unchanged.

The motivation is to reduce repeated material classification in neighbour relief. This is an engineering hypothesis. Source simplification and component parity do not establish a compiler or application benefit. The complete-shader compiler, original default and explicit-OFF Main routes, complete numerical populations and unchanged Mature1200 workload require actual execution before any selection. Existing original failures remain failures.

## Exact source proof

Run `python tools/admission_003/completion_004/performance/verify_integer_predicates.py --output <receipt.json>` from the candidate checkout. The proof independently regenerates both words from the frozen original ID enumerations, checks 1,984 predicate comparisons including all byte IDs and signed extremes, and partitions the entire signed-32-bit domain. Replacing only the two candidate bodies with their frozen original bodies reconstructs the complete P shader byte for byte. This establishes the bounded source transformation, not renderer or performance qualification.

## Executed component screen

`verify_integer_predicates_egl.py` extracts the actual original and candidate functions and executes them on a local Mesa EGL RGBA32F surface. It checks 1,048,576 relief pixels covering all 256 byte material IDs and 4,096 neighbour combinations per ID, including HDR and signed-zero input colors. A separate pass exercises 992 distinct signed-int32 inputs against the literal classification oracle. Both original and candidate outputs matched exactly. The retained adverse relief mutation changed 1,020 pixels; the adverse membership mutation changed 1,057 pixels. This software Mesa component result does not qualify Godot, ANGLE, complete-shader startup, Mature, physical hardware or performance.

Raw receipts and logs are retained externally with the mission recovery evidence. Source control readers, numerical fixtures, watchdogs, application workload, native source, genuine runtime publication, scientific predicates, user controls and production defaults remain unchanged.

## Historical discrimination

The complete predecessor transcript and retained source were searched deliberately before this candidate. The earlier structured-fill if-to-switch transformation was recovered at `f790415e92c7e4c99e0474ce1c71afef56e9f31a` and rejected because ordinary complete-shader startup still failed; it is not repeated here. The subsequent cell-bound candidate was withdrawn after actual DXBC showed the baseline already contained the same loops and the balanced compiler comparison was adverse. Neither negative experiment is a premise of this candidate's acceptance.

## Corrective split-word source

The first large-literal candidate `ed6f59f642bdfc31a3c9e9b6e56746811209bfb8` failed actual original palette, sampling and full-history numerical controls. Its mathematical source proof and direct GLSL/Mesa screen did not pass through Godot's numeric-literal parser and do not establish renderer equivalence. Those original failures and the four Main-OFF failures remain retained.

This separate corrective candidate constructs each32-bit mask from two unsigned16-bit halves before any shift/OR. Each source literal is at most65535, exactly representable as signed32 and float32; no out-of-range signed source literal enters the uint constructor. Both complete words and all guards are mathematically unchanged. The primary pinned Godot source parses an unsuffixed hex value as an integer token before assigning it to signed32 storage; actual emitted-program and pinned-engine witnesses adjudicate the earlier failure. This correction requires its own complete original numerical and workload execution and does not inherit failed-candidate acceptance.
