# Bounded integer material sampling — isolated experiment

This candidate is based on P `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It has not been integrated or published as a runtime.

The ANGLE-only helper keeps the literal original floor/clamp and R8/RG8 red-channel byte decode. Integer LOD0 addressing is selected separately for each history only when that draw's actual sampler dimensions are positive, at most 16384 and exactly equal to finite world_size_px, with finite input coordinates. All uncertain inputs execute the literal normalized-nearest function. Sampler dimensions are read in the vertex stage for every draw; there is no retained resource identity or cross-draw eligibility.

The function is used by cardinal neighbours, liquid vertical probes at 3/6/10 cells, and relief extent probes at 2/3/5/8 cells. Its correctness argument covers the finite resulting input coordinate, not only cardinal offsets. Actual emitted highp/binary32 is a requirement before any renderer qualification; the CPU centre screen is a supplement and does not assume D3D reciprocal is correctly rounded.

## Version1 evidence and disposition

The source-extracted Mesa llvmpipe component passed34 current/previous cases, explicit eligibility/adverse hit witnesses, same-object resize, rebinding, immediate live data update and134,225,920 exhaustive binary32 centre checks. These are component observations, not Godot/ANGLE, numerical-population, Main, Mature or physical qualification. The original application has not run for this source.

The balanced P/C/C/P component includes the new vertex queries and actual guards. Current-history p50 milliseconds were2.247/3.349/3.317/2.225; previous-history were2.170/3.251/3.326/2.275. This form is materially slower on the measured component and must not be adopted on a parity-only result. Raw samples, all failed/adverse information and original v1 source are retained. A follow-up may move only invariant dimension/world-size predicates into that draw's vertex stage; it requires its own measurement.

Receipt SHA256: `c774c1c13d461653524fa29b2e04bfbe09594d72986ea735921eb81ad1817465`. Raw NPZ SHA256: `37439f0322714c398d5ac2e761da5263c3e4159b4018e5fc5518717915bb2a5f`.

## Version2 follow-up and rejection

Version2 moves only actual-dimension/world-size eligibility into the current draw's vertex shader. Each history passes a separate exact flat integer flag; finite input coordinates remain checked per call, with the original literal fallback.

The expanded component covers all cardinal, liquid3/6/10 and relief2/3/5/8 offsets,204 current/previous cases and106,952,304 eligible calls. Parity, explicit hit/adverse witnesses, live mutations and resize/rebinding pass. This does not establish actual Godot/ANGLE precision, compilation, renderer equivalence or original application acceptance.

Balanced P/C/C/P p50 milliseconds: current2.689/3.811/3.610/2.599; previous2.500/3.545/3.483/2.533. Both candidate arms remain substantially slower than both baseline arms. Invariant hoisting does not rescue this mechanism in the measured component. Both versions are rejected for integration; no original hosted campaign is dispatched for them. Their source, raw values, distributions and negative observations remain recoverable.

Version2 receipt SHA256: `80c239c5170c651e2d007536dccbc244751ba022255608e3cdacab4403b4892e`. Raw NPZ SHA256: `23c56908d2363f1a41ea99333a02d3cb0374195e3dc42b93b683a3ff0f0cdba1`.
