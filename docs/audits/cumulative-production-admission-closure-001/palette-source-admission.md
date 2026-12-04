# Exact palette source admission

Mission: **CUMULATIVE-PRODUCTION-ADMISSION-CLOSURE-001**. Disposition: **Draft/HOLD**.

The frozen schema-5 control remains `867b31fcb3bee9a7b092e74641e30053fe1bb27a`.
Its material rows, species laws, native cell representation, save contracts and
original scientific obligations remain frozen. This separate mission admits
only the exact renderer input `godot/shaders/material_palette.gdshader`; it
adds no shader permission to any earlier mission and no native-law permission
to this renderer route.

## Retained dispatch transition

Implementation commit: `e5a3cd523fac560fc42b2d56e0c3beac807309e7`.

| Input | LF SHA-256 |
| --- | --- |
| Frozen control and immediate predecessor shader | `fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425` |
| Exact retained dispatch implementation | `ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32` |

The original cumulative shader replaced the constant equality chains in
`apply_building_finish` and `apply_material_flair` with exclusive switch cases.
Independent source review parses both original chains and both switches,
checks every ID, every branch body, the default, terminating breaks, the outer
flair fallback and every other significant token in the complete shader.
The source review passed for all 101 selected IDs. No finish arithmetic,
material identity, crossfade selection or renderer default changed in this
transition. Four adversarial source-review tests also reject changed IDs,
branch arithmetic, defaults, fallthrough, tails and pure-kernel arguments.

Reproduce the retained dispatch review with:

```sh
python3 tools/material_catalogue/palette_source_review.py --kind dispatch --original-source 867b31fcb3bee9a7b092e74641e30053fe1bb27a --candidate-source e5a3cd523fac560fc42b2d56e0c3beac807309e7
```

The earlier retained [transformation receipt](../../../tools/cumulative_mechanical/evidence/palette-switch-transformation.json)
and [graphical comparison receipt](../../../tools/cumulative_mechanical/evidence/palette-dispatch-cold-qualification.json)
remain separate observations. Source admission makes no runtime or performance
claim. The failed current-source guard in Documentation run `47304951917`
remains a historical failure; this review closes its missing admission route.

## Exclusive cellular-field call selection

Implementation commit: `b79e4bb0bf02d1d8900d8ae7288cf69e45a7aed0`.

| Input | LF SHA-256 |
| --- | --- |
| Retained switch shader | `ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32` |
| Exact shared-kernel implementation | `305282c4f54ce80267eb8cf233c30badab5b32455c992b7aca3cc5c92a3f7afc` |

The new implementation selects the original pixel, scale and seed arguments
for the nine exclusive building IDs 90, 101, 106, 108, 111, 112, 113, 122 and
126 before making one `cell_field` call. Other material IDs skip that call.
Independent source review reconstructs every original tuple from the original
branch declaration, requires the exact selector and positive-size guard, and
substitutes each alias back to its original call. Every remaining significant
token in the complete shader, including the pure kernel, is identical. Changed
seeds, scales, material selectors, guards, kernel arithmetic and aliases fail
the negative controls.

Reproduce the source review with:

```sh
python3 tools/material_catalogue/palette_source_review.py --kind cell-field --original-source e5a3cd523fac560fc42b2d56e0c3beac807309e7 --candidate-source b79e4bb0bf02d1d8900d8ae7288cf69e45a7aed0
```

The retained [argument transformation](../../../tools/cumulative_mechanical/evidence/admission-palette-cell-field-transformation.json)
and [Linux graphical comparison](../../../tools/cumulative_mechanical/evidence/admission-palette-cell-field-equivalence.json)
provide separate evidence. All 38 captured raw frames (10,846,208 bytes) were
byte-identical, including the full and bounded complete 198-ID finish probes
and original crossfade captures. Six graphical processes completed naturally
with status zero. The original 1,274 crossfade assertions and 31 compile guards
remain unchanged. These observations support this bounded rendering change;
they are not Windows startup, owner GPU or complete application acceptance.

## Graphical and scientific limits

The repaired Windows cold diagnostic `47303881673` executed all four original
and shader-overlay arms naturally. Its first graphical render submission took
53,601 ms in the retained original arm and 55,034 ms in the switch arm. That
single matched observation establishes no switch-only startup improvement.
It also does not qualify the complete later application: each overlay retains
explicit diagnostic provenance and its original archive source identity.

The original extracted cumulative graphical witness failed and remains FAIL.
Its 60-second predicate has not changed. Native and mechanical acceptance,
complete extracted application execution and physical owner evaluation remain
independent gates. The 8,192-tick maturity requirement, the 8,294-tick observed
rest frontier, original forest failures, retained 0.9499123083002411 ordinary
material result below 0.95, and full-law ThreadSanitizer spill timeout are not
altered by this renderer source review.
