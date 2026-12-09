# Isolated exact case partition for the complete shader

Disposition: Experimental / Draft / HOLD. No original rendered or application qualification is claimed by this source record.

The source starts from published P (`4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`). It contains neither the rejected family-loop boundary nor the Empty-program and integer-predicate experiments.

Only on the existing ANGLE backend, the large existing building-ID and flair switches receive an outer integer `selector / 8` dispatch. Each selected inner switch retains the entire original case clauses, bodies, shared labels and original break targets. A single extra outer break leaves that selected bucket. Every inner and outer fallback contains the exact original no-op default. Signed division by positive eight cannot overflow, including INT32_MIN. Unknown and negative selector values therefore retain the original fallback.

The shared labels84/85,114/119 and14/15 each remain inside one bucket. The source transform refuses a shared-label group crossing a bucket boundary. Both switches retain their original case order within the corresponding bucket. The smaller building-cell preparation switch, all pre/post calculations, all float expressions, live uniforms, both histories, structured-fill function and every existing loop remain unchanged.

All additions are guarded by `CYBER_BOUNDED_CROSSFADE`. Removing those exact added blocks reconstructs the entire P shader byte-for-byte, so native OpenGL retains the original program. No vertex function, varying, new uniform, runtime cache or native-source change is introduced. The five source identity registries change only to the exact derived canonical/bounded/full-history/mask7 digests.

The compiler hypothesis is that bounded case groups may reduce the cost of a large control-flow merge. Source simplicity, a mathematical selection proof or an instruction-count change does not establish this. The first required discriminator is the actual complete program on one Windows host in P/candidate/candidate/P order, retaining natural outcomes, exact compiler identity, raw emitted HLSL/DXBC and independent bytecode reproduction.

The prior rejected structured-fill if-to-switch experiment left these building/flair switches unchanged. The separately rejected exact-one family-loop experiment stalled both requested-world draws at its180-second diagnostic boundary; its full qualification remained disarmed. Neither negative experiment is a premise for accepting this candidate.

`verify_bucketed_switches.py` checks the complete source reconstruction, each unchanged case-body hash, shared labels, derived source registrations,1,029 representative signed32 selections per switch and the finite-known-case/entire-unknown-complement partition. This proves source selection only. Actual Godot/ANGLE translation, all original numerical families, strict106/212 controls, original23 live-body controls, default/complete Main and unchanged original Mature remain necessary before integration. No watchdog, expected image, scientific predicate, authored work, effect or production default is changed.
