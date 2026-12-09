# Isolated exact-one finish-body compiler experiment

Disposition: experimental, no original application or numerical acceptance claimed.

This source is based only on published P (`4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`). It is separate from the withdrawn cell-bound experiment, the predicate experiments and the live Empty program experiment.

On the existing ANGLE bounded-crossfade variant only, every vertex writes the full-precision literal `1.0` to one flat varying. Three complete finish bodies (`apply_building_finish`, `apply_material_flair`, `apply_structured_fill`) execute inside a loop with integer start zero and exclusive bound `int(1.0)`. Each original body executes once, in its original operation order. Its final return remains outside the loop. No original switch, arithmetic expression, texture coordinate, material selection, effect, history, native input, position, body transform or uniform value changes. Other backends retain the original bodies after preprocessing.

The hypothesis is that a dynamic control-flow boundary may bound the legacy compiler's optimization across these large bodies. This is not the prior cell-loop hypothesis: that experiment's actual emitted code already retained the original nested three-iteration loops and became slower with a varying bound. No reduction in emitted instructions or compile time is assumed here.

`verify_family_execution_loop.py` reconstructs the entire original shader and each complete function body from the candidate, verifies the exact derived source registrations, and records all three original-body hashes. It proves the source transformation and its exact-one contract; it does not prove how the engine, ANGLE or compiler executes it.

The first experiment must compare actual complete emitted programs on one Windows host in P/candidate/candidate/P order, retaining the compiler, flags, engine, program streams, natural application results and exact reproduction of all compiled bytecode. If there is no useful compiler benefit, reject the candidate. A supported result still requires the original numerical populations, both histories, original23 live-body controls, original default and complete-shader Main startup, and original Mature workload performance before any integration. The unchanged full final-source admission obligations remain mandatory.
