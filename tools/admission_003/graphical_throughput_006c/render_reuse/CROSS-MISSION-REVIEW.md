# 006C cross-mission source compatibility review

This is a read-only review of published sibling heads observed at
**2026-12-10 15:14:27 UTC**. It does not select either sibling, combine branches,
renew source seals, or transfer existing qualification to a combined source.

| Lane | Exact observed head | Tree |
|---|---|---|
| 006A, [PR #972](https://github.com/techrote/cybersand/pull/972), `renaissance/admission-003-shader-compiler-006a` | `ee380ba739d9023816498e8f1a7637443396202e` | `05e362a6ab5b405fc2ac34f73dfa823facd7e538` |
| 006B, `renaissance/admission-003-native-cadence-006b` | `694302d52746a941a7c3a7a3664edcf1cbc768a0` | `79d9c08004f2fa826a37b4d8c3346d44f5b5c767` |
| 006C reviewed parent source | `bde1651a7f2c596b8236dd5b1b0c444438cef0f2` | `3abc4d7f635f0e675175b0f8338aa3241bd53a36` |

Both sibling comparisons start at frozen B. The first retrieval saw A at
`70fd72f1…` and B at `1e3cf523…`; both advanced during this review. The later
commits were fetched and their additional file populations inspected. The
machine-readable review records both observations so that the earlier
palette-only assessment cannot be mistaken for the final shared-file result.

## Shared files and owner interfaces

Both sibling `main.gd` files still exactly equal B: Git blob
`abe54e59e92e95228be166a7d817a8f01e0468e4`, SHA256
`dac4662748d63901a17630e69a2068789861598c8670af96e81f0d03dbcd98e0`.
Consequently neither observed sibling currently edits the textual locations of
006C's Main hooks. This is a source observation, not a clean-merge promise.

006C's owned Main changes are the optional proof-owner setup, private program
creation, `setup_glow_pipeline`, `set_glow_enabled`,
`_guard_palette_material_domain`, synchronous domain revocation, exact full-image
publication and consumer rebinding, and `_exit_tree` retirement. They leave
worker Step/acknowledgement APIs and shader selection predicates unchanged.
006B changes `simulation_worker.gd`, introduces a compiled wait bridge and
registers that bridge. Its current patch does not change Main, the snapshot
record schema, image publication implementation or render-acknowledgement
method. Its copied owner predicate still checks render acknowledgement, and
its native wait return value is not tick authority. Those interfaces must
remain intact when the sources are combined. See the exact
[006B worker](https://github.com/techrote/cybersand/blob/694302d52746a941a7c3a7a3664edcf1cbc768a0/godot/scripts/simulation_worker.gd)
and [compiled bridge](https://github.com/techrote/cybersand/blob/694302d52746a941a7c3a7a3664edcf1cbc768a0/godot/native_extension/cyber_native_cadence_wait.hpp).

The substantive shared production file is `vapour_source_certificate.gd`:

| 006A change | 006C change | Required convergence handling |
|---|---|---|
| Replace the three admitted palette-program SHA256 literals | Add exact native RG8 domain scanning with literal fallback and counters | Keep both changes; replacing the whole helper with either donor loses the other mechanism |
| Update `palette_material_domain_variant.SOURCE_SHA256` | Retain the original family/domain certificate and shader-selection predicates | Use the reviewed shader's matching source identity; do not weaken source authentication |
| Change the complete palette shader's bounded compiler representation | Keep the separate literal emission shader and final composition | Requalify actual combined numerical and backend outputs |

The A source audit itself explicitly requests preservation of 006C functional
helper changes and renewed seals for any changed combined bytes. The current
three A palette identities are canonical
`7e758d9759d8cbc5b452edef32ee803c8e1387101ca44758c1dc84bc4315e3bc`,
bounded `7d4702207fe5b9ee5aafcb5e57a164e328cb0c5297559f62dbb7139dbeb6b6b3`,
and full-history
`79827c47eeb31df957950a91b5e86115f29d1260060450762b640cd058d1296a`.
These identities describe that exact observed A shader only; this review does
not admit them into 006C. See A's
[source audit](https://github.com/techrote/cybersand/blob/ee380ba739d9023816498e8f1a7637443396202e/docs/audits/admission-003-shader-compiler-006a-case-private-source.md)
and [vapour certificate](https://github.com/techrote/cybersand/blob/ee380ba739d9023816498e8f1a7637443396202e/godot/scripts/vapour_source_certificate.gd).

A one-file `git merge-file -p` analysis against B completed without conflict and
kept both the new palette seals and C's native scanner. It wrote only stdout
and an evidence receipt, not a working source or branch. Its hypothetical
combined file SHA256 is
`b56c75f7bc2834546c85f0abb2c6596a14846f6bce2511a8f502164646405edd`.
This mechanical result is neither integration nor runtime qualification.
The two lanes also edit `docs/reference/status-and-roadmap.md` and
`docs/systems/material-appearance-and-rendering.md`; their conclusions and
dispositions require a deliberate documentation reconciliation. No changed
path overlaps between observed B and C were found.

## Shader identity and literal fallback

The observed A shader change is in `material_palette.gdshader`, not the
separate emission shader. A's `material_emission.gdshader` still hashes to
`35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d`,
and `material_appearance_lut.gd` remains B bytes. The palette and final glow
composition continue drawing while 006C may reuse only a returned emission
target. Therefore this palette-only compiler change does **not** trigger the
emission helper's shader guard. That is consistent with the product's actual
dependencies; it is not a broad final-image equivalence claim.

If a later donor changes the emission shader bytes, `create_target` rejects
the unknown hash and Main creates the original literal target. If the owned
shader changes in place, its `changed` callback restores literal updates;
every guard also directly compares its current code and resource identity.
If the program LUT changes, the private-program validity and both-history
domain proof must be rebuilt or reuse is refused. A different program layout
requires an explicit proof/integration update; the current 4×256 RGBA16F
contract is not extensible by assumption.

Palette identity has a separate effect: applying A's shader while retaining
C's old `PALETTE_PROGRAMS` literals and variant source seal fails closed and
can disable existing vapour-source absence certification and material-domain
variants. Updating those reviewed literals is necessary for applicability,
but does not bypass the original numerical requirements. Both histories,
TIME effects, current/previous divergence, live bodies, target recreation,
foreign observers and generation changes retain their literal fallbacks.

## Native source and timing compatibility

006B's new `CyberNativeCadenceWait` class requires a genuinely compiled native
extension with that registered class. Its worker requests only
`native_inner_poll` or `interruptible_sliced_deadline`; absent configuration or
an unavailable bridge returns the published polling policy. The bridge owns
bounded waits and copied-state notifications, not a World, texture, physics
object or acknowledgement. The source retains the wait object through worker
joins and notifies on shutdown/fresh accepted body samples. Its latest
published increment adds observation/replay tools, not another production
change. These are implementation observations; neither optional mode is
selected by this review.

006C's qualification deliberately uses frozen B native binaries. Reusing those
binaries with B's optional mode would merely select fallback, whereas replacing
them with a fresh B-lane build invalidates C's exact native artifact binding.
007 must join the new compiled source, retained simulation/projection inputs,
native binary, Godot/Rapier provenance and scientific results explicitly.
The native `presentation_material_domain` helper used by C's scanner must
remain available and exact. Its absence uses the literal scan; a changed
implementation needs its own byte/domain controls.

Faster owner wakeup can change which completed snapshots arrive between
graphical frames, how often both history contents differ, and cache hit rates.
Performance from the independent lanes is therefore nonadditive. Skipping an
identical upload must still advance the authoritative publication/serial
receipt and perform the existing acknowledgement. Verify acknowledgement
wake responsiveness, pause/Step, world replacement, cancellation and worker
join with each B mode and C enabled, including actual live-body coupling.

## Required 007 qualification

1. Freeze explicit selected source commits, construct one reviewed integration,
   and renew only the seals justified by those exact bytes. Preserve all
   original production predicates and use source-pinned observers for any
   forwarded original routes.
2. Rebuild/bind the exact native input when B is included, retain Godot 4.7 and
   Rapier pins, and rejoin the affected scientific/physical-state evidence.
3. Rerun the original native-GL atlas byte oracle, ANGLE/native backend controls,
   complete-domain OFF and explicit ON, both histories, palette variants,
   full-history numerical/presentation and original Main60/cold90 populations.
4. Reexecute C's both-history/program property-list forced draws, blocked-signal
   controls, source-absence controls, empty/sparse/dense/animated inputs,
   camera/palette/body movement, resize/recreation, cancellation and retirement.
5. Reexecute exact completed-image one-tick Step, Wave invalidation, liquid
   lifetime, live-body and ordinary Workbench/capture/reopening controls with
   the actual selected B mode. Preserve original work and generation/serial
   authority even when the visual resource is reused.
6. Run balanced same-host combined fixed-work experiments with all source,
   binary, camera/effect and physical-state custody, and repeat the unchanged
   scoped Mature/focused graphical routes to natural completion. Retain the
   currently observed botanical Step regression and other adverse tails.

No result in this review grants selected status, Ready status, a merge, or
principal admission. `CROSS-MISSION-REVIEW.json` contains source hashes,
file populations, overlap details and the exact evidence paths.
