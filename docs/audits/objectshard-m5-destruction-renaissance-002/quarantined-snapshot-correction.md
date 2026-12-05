# Quarantined material snapshot correction

The bounded synchronization export exposed a real error-path regression in the original moving comparisons. Native correctly returned a complete current quarantined snapshot with `ok=false`; `_find_material` discarded that observation because it treated the success predicate as an evidence-availability predicate. Both failing compact trajectories then raised `Invalid access ... generation`, and the strict campaign correctly failed rather than accepting incomplete final schedules.

Correction `2df72e420` retains the fresh complete read-only row only when its session and World incarnation match and its payload is not bounded. A rejected non-quarantined/malformed frame still refuses. Every existing mutation, quarantine and native ownership gate remains unchanged. No cached historical payload is substituted and no native build or solver change is required.

## Actual reproduction and correction

The complete unchanged sixty-pair original-motion runner executed against the exact pinned R4 native binary, selected Rapier and Godot4.7. Archived source `1b322e619f8a97a123d4e829240e704858dd8ce0` received only the corrected `_find_material` body. The process completed 29,574 assertions with no raw script/runtime diagnostics. Its exit code remains1 because both physical motion-envelope refusals remain present. The unchanged independent reader passed all22 adverse controls and retained 118 complete trajectories, two refused trajectories and14,301 actual continuation intervals.

This is a source-identified overlay regression witness, not a new complete candidate qualification. The original405 matching obligation and representation-equivalence disposition remain unchanged. The companion JSON binds raw log, native/engine/backend bytes, corrected owner, unchanged fixtures/readers and full independent reduction.

## Remaining physical failures

Original identities0010 and0307 still exceed the admitted compact-motion envelope. Final full schedules, authoritative native material, quarantined compact material, rejected actual mechanical advancement and explicit final resource disposal remain visible. This correction repairs evidence access; it grants no broader motion or retirement domain.

The unchanged synchronization snapshot witness also passes after the correction:1,287 actual assertions and15 independently rejected corruptions, including exact fresh projection, complete cold lookup, changed payload/geometry, forced full pending custody, foreign-thread refusal and caller mutation isolation.
