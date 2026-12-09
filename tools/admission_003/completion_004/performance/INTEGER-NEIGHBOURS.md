# Bounded integer material sampling — isolated experiment

This candidate is based on P `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It has not been integrated or published as a runtime.

The ANGLE-only helper keeps the literal original floor/clamp and R8/RG8 red-channel byte decode. Integer LOD0 addressing is selected separately for each history only when that draw's actual sampler dimensions are positive, at most 16384 and exactly equal to finite world_size_px, with finite input coordinates. All uncertain inputs execute the literal normalized-nearest function. Sampler dimensions are read in the vertex stage for every draw; there is no retained resource identity or cross-draw eligibility.

The function is used by cardinal neighbours, liquid vertical probes at 3/6/10 cells, and relief extent probes at 2/3/5/8 cells. Its correctness argument covers the finite resulting input coordinate, not only cardinal offsets. Actual emitted highp/binary32 is a requirement before any renderer qualification; the CPU centre screen is a supplement and does not assume D3D reciprocal is correctly rounded.

## Version1 evidence and disposition

The source-extracted Mesa llvmpipe component passed34 current/previous cases, explicit eligibility/adverse hit witnesses, same-object resize, rebinding, immediate live data update and134,225,920 exhaustive binary32 centre checks. These are component observations, not Godot/ANGLE, numerical-population, Main, Mature or physical qualification. The original application has not run for this source.

The balanced P/C/C/P component includes the new vertex queries and actual guards. Current-history p50 milliseconds were2.247/3.349/3.317/2.225; previous-history were2.170/3.251/3.326/2.275. This form is materially slower on the measured component and must not be adopted on a parity-only result. Raw samples, all failed/adverse information and original v1 source are retained. A follow-up may move only invariant dimension/world-size predicates into that draw's vertex stage; it requires its own measurement.

Receipt SHA256: `c774c1c13d461653524fa29b2e04bfbe09594d72986ea735921eb81ad1817465`. Raw NPZ SHA256: `37439f0322714c398d5ac2e761da5263c3e4159b4018e5fc5518717915bb2a5f`.
