# Corner Glaze — selective material-finish authoring preset

**Status:** fictional game material-presentation research only, bounded
standalone JS contract. No new numeric IDs, native patch, shader, physical
behavior, autonomous update or user-facing integration.
Exact cumulative parent `b8ad9415b555053b1e49f5f42f35391cbdb6e0d8`.

## Authoring use

Industrial brick masses can look uniformly dark; a map maker often wants
only the exposed convex corners of a block to carry a small accent.
Corner Glaze is a proposed explicit-selection finish brush preset: click
an eligible undecorated brick corner and apply the existing Glazed Green
finish. It makes orientation and breaks in masonry easier to read while
leaving the actual material identity and free space unchanged. Straight
edges, opposite-sided strips, all-filled cells, isolated blocks and
decorated cells are intentionally not treated. An author can still use
the ordinary finish painter to style any other eligible brick, or remove
the finish through that existing UI. This is not a new material reaction,
autotile shader, automatic recolouring rule, structural claim or real
glazing recipe.

## Exact existing donor contract

- [Material enum](../../../native/include/cybersand/material.hpp) blob
  `30bb93fa33b1a875a1ba3600050f703f64095dc9` owns IndustrialBrick 57.
  The [shadow catalogue](../../../materials/catalogue/catalogue.json)
  blob `52a7283b9db598717fcbda2884d9023bc49f19d7` confirms it is fixed
  Solid, kernel 0, canonical A/B zero, with no density motion/exchange.
- [Finish catalogue generator](../../material_finish/finishes.py) blob
  `a7f4a893e17427a6ef75594fcd3d443ac4b6ed70` includes ordinary existing
  `brick-glazed` 10, base 57, named Glazed green and described as restrained
  trim. Existing `brick-soot` 8 is a second eligible authored finish.
- [Generated finish registry](../../../native/include/cybersand/material_finish.hpp)
  blob `506247b8f14247e18c981bf48e21c79191b5cbb1` explicitly associates
  finish 10 with base 57 via `kBase`, and states that finishes are independent
  authored appearance bytes, never rules, products or colliders. Do not edit
  the generated header. Material identity and independent finish byte are
  distinct.
- [World API](../../../native/src/world.cpp) blob
  `2c7745837fb37daae131765a6672269cb09e64e9` has `World::set_finish`;
  it requires a stored chunk, validates the material/finish pair, and on
  changed value updates finish revision and dirty state. This is not itself
  an atomic five-sample compare-and-swap. Future author-tool integration must
  establish a coherent snapshot/review and revalidation in an actual allowed
  edit context before calling the existing method. The model does not invent
  a new simulation update or cross-worker transaction.

## One selected cell, four read-only neighbors

In an explicitly entered paused authoring context, preview exactly five
stored, coherent owned stationary foreground tuples in one permitted domain.
Self must be ordinary undecorated IndustrialBrick, finish 0, A=B=0.
Two direct orthogonal cardinal neighbors must be exact IndustrialBrick,
in one of N+E, E+S, S+W or W+N. The remaining two must be actual stored
Empty, finish 0. All samples must have A=B=0 and no masked, detached,
overlay, foreign or missing proxy cells. Already-authored finishes on
brick neighbors are allowed and strictly untouched. A diagonal never
substitutes for a cardinal neighbor. Adjacent nonbrick stock never substitutes
for a same-base corner; world exterior is not assumed Empty.

Review contains the exact original self and cardinal tuples and the proposed
new own finish. At explicit commit, redo the preview from current samples
and reject missing authority, refusal, changed geometry, stale snapshot,
changed source data, forged result or noncanonical state. Only an accepted
write changes own finish from 0 to existing 10. All other own fields and four
observed cells stay identical. If a finish already exists, no write, even
when it is 10. No repeated tick work, growth or propagation, no material
replacement, no cell allocation, no open-space fill, no novel per-world state,
no physical settings and no expanded ID or shader requirement.

For subsequent integration, require native brush/undo/history tests, compare
material identity, temperature, finish revision/dirty update, cross-chunk
read coherence and exact save/reopen for actual maps. Do not claim an actual
native appearance, active UI, performance or transaction from this oracle.

## Measured symbolic evidence

Node v24.24.0 `node tools/niche_material_lab/corner_glaze/oracle.js`:
PASS 57 focused assertions; all four rotations, single own finish byte,
read-only brick/Empty neighbors, opposite/nonconvex/blocked controls,
protected existing look, masked/foreign/missing/overlay controls, denied
operation, stale self and neighbor review, forged finish and user geometry
edit. Original objects are frozen and observations retained unchanged.
No native World, renderer, live editor or GPU execution.
