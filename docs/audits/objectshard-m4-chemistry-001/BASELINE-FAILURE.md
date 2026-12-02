# OBJECTSHARD-M4-CHEMISTRY-001 — retained baseline failure

Disposition: Draft/HOLD; Shard A only. Branch root bd00a3f9565815027477b959856a250280bd449f. Parent #797; coordination #840.

## Executed frozen evidence recovered before fixture changes

- Frozen application 86294ac0de4c20865a9faea40289db3f21e92c1e; tree e3f4ce2461317cbad89a30b7f14e20b412dc0a64. Original probe dbd4ec4d21065ff91b7fbe2e4ab12d51ae479bef; workflow a5474f225ca82a299ba96f7f51abffa8e0ce0634.
- Run [46770354939](https://github.com/techrote/cybersand/actions/runs/46770354939), job 143081946413, [retained artifact 15553345298](https://github.com/techrote/cybersand/actions/runs/46770354939/artifacts/15553345298). Downloaded exact 44,760-byte ZIP, independently computed SHA-256 b8a916757b25021afa4a3f205923ff71c1db17e16ae56f7a1b2aa655983c4176 matching job upload digest; all entry CRCs pass.
- ACID-INVESTIGATION.json: status investigation_not_passed; errors []; verified_payload_files 27554; unchanged_original_payload_verified true; import natural completion true, return 0, 16.75 s; actual probe return 1, not timed out, 7.75 s.
- Probe receipt: 68 checks, sole failing assertion "ordinary radius-zero Acid brush admitted"; acid_stamps empty; no release, motion or contact opportunities witnessed; attached World tick 1, no live inventory, no physical intervals. No claim of chemistry or collision failure from execution. Both stored-material witnesses have SHA-256 cc3e5dc74b97efadeccd62e0809b8a0ac665c18f0ab875bdadb324ea95a7c120; both rendered RG8 witnesses b49e385c70a8a2cc83dfcbf021f6bc161e92bbbe7c21c5c64aa7b10210636b69. This is a fixture admission failure, not delivery failure. Do not repeat successful delivery replay.
- Fixture attempted bench._brush.value=0 and required applied.brush==0. Workbench Setup validates brush and brush stamps in [2,24]; the ordinary exact-cell Paint Editor has a separate route. Never relax production input policy merely to make a test pass.

## Source-level diagnosis, not runtime conclusion

At branch root native/src/world.cpp KernelReadCursor::visible returns Material::Wall for transient occupancy (269); Acid first attempts movement, then lifecycle-gated deterministic neighbour (stream 40), rejecting Empty/Wall/Acid. On success target becomes Empty and Acid strength decreases by 24, disappearing when exhausted (4162 onwards). No Acid product is defined in this kernel. Do not conflate this law with unrelated pair reactions. object_shard_coordinator.hpp ExposureKind has only WaterExtinction and FireIgnition; coordinator advance_chemistry handles owner-local Wood, Fire and Smoke; no native Acid exposure adapter is present. This is a source-level ownership discontinuity, not a measured physical failure.

## Constraints for follow-up

Keep Wall sentinel, native material authority, ownership identity, geometry barriers and rectangle cap 32768 intact. First establish legal Acid input, ordinary natural severance and genuinely observed active-body exposure. Preserve failed and positive receipts independently. Separate test-only frozen execution from new-runtime qualification. Do not modify physical bridge, shared workflows, frozen branch or build scripts; do not merge.
