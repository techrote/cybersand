---
title: Opt-in absorption and material behaviour primitives
document-kind: contract
canonical-for: [opt-in-material-primitives, absorption-state-ownership]
status: Current
scope: Experimental native absorption and composable primitives; configuration, compact-state ownership, refusals and qualification boundaries
last-reviewed: 2026-12-06
related-documents: [materials-and-rule-kernels.md, material-appearance-and-rendering.md, water-design.md, world-storage-and-interest-region.md, ../decisions/ADR-010-failed-tick-quarantine.md]
---

# Opt-in absorption and material behaviour primitives

**Current contract; Experimental implementation; Draft/HOLD.** Wetting is off,
its four optional mechanisms are off, and no behaviour profiles are installed by
default. This bounded prototype uses existing material IDs. It does not admit a
new catalogue, ecology engine, substitute Water law or production runtime.
Native C++ owns cells; Godot owns configuration/presentation. Workers call no
Godot API. Cell width, selected Rapier backend and ownership rules are unchanged.

Provisional base: P5 `8a1c235842dc52fdd2929f631d81820d4d37348d`, tree
`ed8032d130a7c902a024cc8951481b1a58e8a364`. Foundation and five-feature final
joins remain separate admission obligations; old donor binaries do not qualify
this source union.

## Selected source and scope

| Donor | Commit / tree | Reconciliation |
| --- | --- | --- |
| [#955](https://github.com/techrote/cybersand/pull/955) | `578c2b6be778401929044af570628dfe2ce8bbb5` / `0392019d07ac8d50038f02617f08c91de4ef6595` | Selected source includes general absorption and ENDAMPEN beyond the initial PR body. Retain Sand/Water, Sand/Brine, Dust/Water and Gunpowder/Water, with independently opt-in cohesion, heat drying, quench and slurry. |
| [#963](https://github.com/techrote/cybersand/pull/963) | `cb6ef77641047e1944640000e04bc852699eb775` / `563ff8c00b71f3f7da7ac36f0a84da7b510c9f30` | Retain all ten mechanisms. Exclude the selected pin's later forty-material catalogue and portfolio presets as required by this mission. The full PR is not blanket superseded. |

Both histories share merge base `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` with
P5. Direct parents are `ac93c7f196bc8ecad7df2615644c93bd563aaf40` (#955) and
`3b76094d931056b8f7ab8ecbc740139d4a0d8935` (#963). P5 has neither primitive
header. Its newer split kernel fragments, authoring, quantity accounting,
quarantine, bounded shader crossfade and complete existing catalogue remain.
Older whole-file donor replacements would overwrite newer cumulative work.

## Compact state ownership

Profiles replace their material's ordinary kernel; they do not add a conflicting
second interpretation. Native state is never reconstructed from visual bytes.

| Owner | `state_a` | `state_b` | Visual projection |
| --- | --- | --- | --- |
| Unprofiled material | Existing contract | Existing contract | Unchanged |
| Enabled absorption | 0–7 wetness; 8–9 liquid slot; 10–15 ground-traced support distance | Ordinary lane retained | Slot in 6–7; wetness/4 in 0–5, minimum nonzero level 1 |
| Metabolise / Replicate | 0–7 energy | No independent ownership | Neutral |
| Wander / Seek / Align | 8–9 heading; 11 blocked-turn memory | No independent ownership | Neutral |
| Carry | Bit 10, exactly one grain of its fixed carry material | No independent ownership | Neutral |
| Signal | Compatible energy/heading/cargo retained | 0 rest, 1/2 excited parity, 3+ refractory | Neutral |
| Lattice | Compatible energy retained | Support distance | Neutral |
| Clump | No energy/heading/cargo ownership | Bit 0 frozen for freeze variant | Neutral |
| Grow | No energy/heading/cargo ownership | Remaining tip length; zero inert stem | Neutral |

Neutral profile projection prevents energy, cargo or support being rendered as
old burn/charge/age state. A richer profile appearance needs a new projection
contract. Absorption tint serves direct/cached finishes and full/bounded previous
crossfades; the bounded path still performs no second full finish evaluation.

Absorption is behavioural moisture, not stored Water mass: it consumes no Water
and changes no density, solver or quantity law. A grain holds one liquid slot,
not a mixture. Disabling wetting stops its effects/appearance without resetting
wetness/support. `absorption_state_owned` remains in native configuration across
reset/preparation, so dormant wet history cannot silently become ordinary bytes.
Fresh default Worlds have no latch and retain the old contract.

## Supported combinations and explicit refusals

| Combination | Supported boundary |
| --- | --- |
| Wet Sand plus profiles on other materials | Independent owners; combined seven-profile worker fixture exercises coexistence. |
| Wetting plus profile on Sand/Dust/Gunpowder | Refused atomically in either order while wetting is enabled: same `state_a`. |
| Signal + Metabolise + Replicate | Supported: separate signal and energy lanes. |
| Lattice + Metabolise + Replicate | Supported: separate support and energy lanes. |
| Wander + Seek + Align; Signal plus agents | Supported within declared read bounds. |
| Wander + Carry | One ordinary default-state, ambient-temperature grain. |
| Signal + Lattice; Lattice + agents | Refused: lane or support/movement conflict. |
| Carry + Metabolise/Replicate | Refused: no cargo loss through starvation or duplication through replication. |
| Carry of a configured profile material | Refused: one cargo bit cannot store the other profile's private state. |
| Profile conversion consuming a configured carrier | Refused for food/signal/grow/replication roles: no silent cargo deletion. |
| Clump or Grow with another primitive | Refused: each owns a dedicated state/step contract. |
| Water source/product/cargo/consumed role | Refused, including classes containing Water. Sensing Water is allowed. |
| Experimental state plus ObjectShard extraction | Refused pending an explicit transferable state contract. |

Changing/removing a profile for an occupied material refuses without changing
cells, hashes or the prior profile set. Identical reinstall is idempotent.
Configure before painting, or explicitly clear; clear retains configuration.
World owns an immutable deep copy, not caller buffers or optimistic UI flags.
Failed/ticking Worlds refuse changes. Forty rows is a bounded profile capacity,
not forty new materials. Invalid/reserved IDs, duplicates, unknown bits and
out-of-range parameters refuse before publication. No capacity/rule radius is
increased. Seek permits at most eight probes and radius 32; Clump gathering at
most two probes and radius 32. Radii exceeding the existing protected read radius
are serial-only; multiple-worker installation explicitly refuses. The evaluation
preset stays within radius 2 and compares actual 1/2/4-worker execution.

## Configuration and lifecycle

Native setters `set_sand_wetting_enabled`, `set_absorption_mechanisms` and
`set_behaviour_profiles` return acceptance. Successful changes wake allocated
activity and dirty presentation at the control boundary. No per-tick profile
allocation occurs. Adapter getters report actual native configuration.

`create_material_primitives_world(gameplay_water, wetting, mechanisms, profiles)`
configures an empty initial owner before demo construction and returns null on
any refusal. It never clears an installed World to force acceptance. Ordinary
constructors stay unchanged. Demo reset, diagnostic reset and prepared
replacement retain native configuration. Seven explicit evaluation rows use
existing Rust (Lattice), Paste (Signal), Mite (Wander/Carry), Seed (life),
Cobblestone (Grow), Stone (Clump), CopperPipe (Wander/Seek/Align) IDs. This is a
development preset, not a new default catalogue.

**CYPS physical continuation and CYSD1 level save/import refuse experimental
ownership.** Neither format records profile configuration; CYSD1 also lacks the
16-bit state carrier. Refusal precedes output/mask mutation or owner replacement.
UI save callers must preserve their prior saved file. Ordinary save formats and
default-off behavior stay unchanged. Full native prepared tuples preserve state
and immutable configuration in memory; only declared owners gain wide-state
admission, and invalid absorption slots still refuse.

## Corrections and evidence boundaries

Concrete corrections beyond porting the donor mechanisms:

- Wet fall/slide retries retain activity only while movement is possible, avoiding
  sleep on an alternate-tick skip while allowing resting grains to sleep.
- Failed Grow child writes retain the original tip; failed food writes grant no
  energy; failed replication does not split parent energy.
- Carry changes cargo only after successful removal/deposit and refuses payloads
  whose wetness/state/temperature cannot fit in one bit.
- Complete ownership/bounds validation precedes immutable profile swaps.
  Experimental config fingerprints participate in state/physical hashes; ordinary
  default streams stay unchanged.
- Reset/preparation/readback retain native authority. Configured factory success
  requires successful initial demo construction and adapter health.
- Unsupported saves refuse instead of truncating or dropping configuration.

The nine original focused donor fixtures remain in the full native registry:
two wet, two absorption and five behaviour cases. Eight new cases in
`native/tests/material_primitives_qualification.inc` cover explicit-off parity,
atomic ownership, prepared/persistence custody, mixed workers, Signal/life and
Lattice/life, carry conservation, Grow/Clump and wet sleep/wakeup/toggle state.
They passed on the source-built lane v3: 611 physical hashes compared with the
literal byte oracle, zero differences; actual observed workers 1/2/4 ended with
state `5580811215890657587`, physical `1033471159732175848` after 128 ticks.
This is provisional Linux source evidence, not joined or Windows admission.
Raw logs and toolchain/source identities belong to the final mission ledger.

```sh
make -j1 BUILD_DIR=/tmp/cybersand-material-tests DEBUG_FLAGS='-O1 -g0' /tmp/cybersand-material-tests/tests
/tmp/cybersand-material-tests/tests 'material primitives'
/tmp/cybersand-material-tests/tests 'wet'
/tmp/cybersand-material-tests/tests 'absorption'
/tmp/cybersand-material-tests/tests 'behaviour'
```

Adapter test: `godot/tests/test_material_primitive_configuration.gd`. Drawn-frame
pixel test: `godot/tests/test_material_primitive_render.gd`, which fails without
a display instead of counting absent graphical assertions as a pass. Its
inherited 48×24 fixture qualifies unit pixels, not full application startup.
It tests both absorption slot tints and both crossfade source paths. Running the
bounded shader source on Linux does not claim Windows ANGLE execution. Engine
runs require isolated XDG/APPDATA profiles and a source-matched extension.
Original 90-second cold-launch and 60-second graphical predicates are unchanged.
Final joined runtime, hosted Windows and physical display claims remain distinct.

## Decision and reversibility

Explicit ownership/refusal avoids wider cells, hidden sidecars or silently
omitting a primitive. A cell/save migration or external per-cell sidecar would
enlarge this mission and alter storage/performance/custody contracts, so neither
was selected. Consequences are the listed incompatible combinations, neutral
profile appearance and no experimental file persistence. A later reviewed state
and save design can remove those limits. No missing scientific or production
evidence is inferred from this source convergence.
