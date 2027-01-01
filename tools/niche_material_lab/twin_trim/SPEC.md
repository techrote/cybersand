# Twin Trim — explicit paired finish accents for fictional Painted Steel panels

**Status:** purely visual, selection-bounded appearance research, standalone JS contract only. Parent `304c4f643c0ed214d97c95e61217423c698cf00b`. No new material or finish ID, physical change, automatic update, engine/shader edit or native editor integration.

## Authoring niche

A dark industrial panel often reads as a single flat silhouette. Pair thin accents on opposite sides of a rectangular Painted Steel selection, leaving the centre as the authored colour. Choose vertical side accents or horizontal top/bottom accents, each one or two in-game cells thick. Choose existing Bone (20) for bright trim, Petrol enamel (43) for a subdued teal alternative, or Plum lacquer (123) for a deeper contrast. This is a cosmetic composition tool, not a light source, safety marking, physical surface model, automatic bevel or new shading behavior.

Distinct from Corner Glaze: no local convex-neighbor inference or masonry. This operation explicitly selects a bounded, same-base rectangular panel, validates both edge bands together, then produces a reversible proposed picture with symmetric finish placement. Interior finishes remain authored and untouched. It does not alter the material geometry, accept vacant pixels, fill holes, invent physical affordances or designate actual hazard markings.

## Source-grounded existing appearance contract

- [Material enum](../../../native/include/cybersand/material.hpp), exact blob `30bb93fa33b1a875a1ba3600050f703f64095dc9`: PaintedSteel 63.
- [Existing finish catalogue](../../material_finish/finishes.py), exact blob `a7f4a893e17427a6ef75594fcd3d443ac4b6ed70`: 20 paint-bone, 43 paint-enamel, 123 paint-plum, all base 63; existing valid finish bytes also include 19, 21, 30, 31, 110, 111, 122 and 124.
- [Generated finish registry](../../../native/include/cybersand/material_finish.hpp), exact blob `506247b8f14247e18c981bf48e21c79191b5cbb1`: finish bytes are independent authored appearance choices, never rules, colliders or products. No generated header or palette change.
- Existing `World::set_finish` is a single-cell API, not proof of atomic multi-cell brush transactions. This oracle is a pure proposed-picture transformation, not a native batch commit.
 
## Proposed bounded review

Explicit selection width/height 1–32 cells; span perpendicular to the chosen bands must exceed twice the chosen thickness, preserving a central strip. All selected cells must be actual coherent, owned, stored, stationary Painted Steel in one allowed authoring context, no overlays or detached/proxy cells; position identity must match the selection exactly. Different supported appearance bytes in the interior are allowed. On the two bands, an unstyled cell may receive the chosen finish, an already matching cell stays unchanged, and any other authored finish refuses the entire preview (rather than overwrite it or quietly produce asymmetric trim). Wrong material, invalid finish, missing cells or uncertain ownership likewise refuse. No new material, temperature/state, collision, occupancy or light-setting changes.

Review captures the exact original selected picture, requested rectangle/axis/thickness/accent, target indices and count of new finish edits. Recomputed submitted review must match; stale revision, wrong selection and forged changes refuse with original picture unchanged. An already styled selection has no changes and creates no history. A future authoring tool must prove actual allowed edit transaction, undo/redo, chunk/owner/finish revision and save/reopen behavior before admission; do not infer native atomicity or rendered appearance from the abstract result. No broad editor/renderer implementation requested.

## Evidence

Standalone Node oracle (execution result recorded in lab index): exhaustive small dimensions, both axes and thicknesses, three existing accents; independent distance-to-edge oracle, maximum 32×32 selection, partial same-finish controls, preserved interior styling, stale/forged reviews, wrong material, missing/foreign/detached or overlay records, exact coordinates and protected border. No native World, actual renderer, UI, shader, GPU or physical behavior qualification.

Executed Node v24.21.0: PASS 3072 geometry/palette combinations, 229429 assertions, exit 0.
