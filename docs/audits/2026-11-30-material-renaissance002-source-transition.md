---
title: Material Renaissance 002 exact source identity transition
status: Current
document-kind: evidence
scope: Draft/HOLD schema-3 source admission preserving both earlier catalogue checkpoints and receipt archives
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [../operations/material-renaissance-002/catalogue-closure.md, ../operations/material-renaissance-002/gallery-costs.md, ../operations/github-development-and-release.md]
---

# MATERIAL-RENAISSANCE-002 — exact source identity transition

**Draft/HOLD.** This record authenticates source custody for the schema-3 experimental gallery. It does not grant production promotion, runtime publication, performance clearance or owner acceptance.

The retained predecessor is #813 closing commit `b9f3e0f579a63b286a9cbf77968578debb0988c0`, following its qualified runtime source `41da04299612101cebc5df9787a697329177d653`. The immutable #353-A lock remains unchanged. The original schema-1 to schema-2 source checkpoint `6daaf1f3b9680778d0af2f5fff8c25318d6a2a96` remains unchanged and is reauthenticated against the retained predecessor before this new checkpoint is admitted.

The exact successor source commit is `c402baed7b7dabb1f0d249ac7105fac22932b623`, tree `f245f45a126b58e3813f9b75117c7d3ae2da1335`, on `integration/material-renaissance-002`. It retains every material rows 0–160, Invalid10, the Gas alias, the 56 compact pair rules and 19 specialized records, the old state/descriptor carriers and all old kernel ordinals. IDs 161–166 and kernels 31–32 are the only additions. Every new rule descriptor has maximum write radius 1.

## Deliberately bounded changes

The six identities are Crystal Solution, Wick Fibre, Reactive Foam, Edge Weaver, Memory Mesh and Nutrient Vein. Their hard-surface and granular-support flags are explicit, with only Wick Fibre, Memory Mesh and Nutrient Vein true. Native capability masks remain the sole generated production consumer; shadow catalogue output remains tooling-only.

The original living-law include is byte-identical. The only admitted change to the original exotic-law include adds active Memory Mesh to the old `charged_neighbour` predicate. Synaptech still applies its own inhibitor, body-mask and refractory admission. No pre-existing-material scene can meet this newly appended-material predicate. The guard rejects any other old exotic-law change.

The current LCB policy identity includes Crystal Solution as the sixteenth liquid while preserving transport-v1 dimensions and Water normalization. The original receipt archive and the #813 receipt archive are both frozen. Their stale policy envelopes remain refusal controls; newly measured physical facts and independently assembled receipt bytes are kept in a separate MR002 generation.

## Source-custody inventory

The following 36 LF-normalized hashes are authenticated both at the retained source commit and against current regular files. A missing, symlinked or changed file requires a further explicitly reviewed checkpoint. A dash denotes a newly introduced source absent from #813.

| Protected input | #813 LF SHA-256 | Successor LF SHA-256 |
|---|---|---|
| `docs/reference/liquid-policy-wire-vectors.json` | `31857225f30a99bb886c267fd62731dde55477f65038bbd1120e71f17a168d1b` | `7d5b5a9e4b70f2055f5215d3ee4b71e81f7132305c197decf64695637cdf02e7` |
| `docs/reference/liquid-run-receipt-vectors.json` | `5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8` | `5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8` |
| `docs/reference/liquid-solver-capability-matrix.json` | `77fa9b7ae98176d73da11a2ee0d699ff0172be43fd3a2a601adff32853fba4b4` | `ebd4657b54f42f56b8a25da6c6da6b53644ebb161583a53dc1100057b5ca8e58` |
| `docs/reference/water-normalization-vectors.json` | `ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17` | `ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17` |
| `godot/scripts/cell_world.gd` | `3dfa2a4a466812f3c1e0296b4a4638aaecd78580ba9ad62d27ed3de064bf1ebd` | `c70466d73e73db2595959b90e7365237e3a3c360f09778c4771cf8a17b55275f` |
| `godot/scripts/interaction_policy.gd` | `ba4acd7587b044ca412caaa75c740a6487f59ed6cae09c4d9d271a7342d06742` | `ba4acd7587b044ca412caaa75c740a6487f59ed6cae09c4d9d271a7342d06742` |
| `godot/scripts/material_appearance_lut.gd` | `e7ddc61d278f9a59df34e0dcdd4c439ae809c1c79b15dbf1f048f238ba08028e` | `a3264e2051a120081f92e107f5b5664a4c63e0b9c96324106afa5ed974407086` |
| `godot/scripts/transport_profiles.gd` | `ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21` | `ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21` |
| `godot/shaders/material_palette.gdshader` | `ed1df9f96115193291b42d31e175f76ea25aecd20dc4b6b36bc515d5dbb2eb1b` | `19f2bcfd16bb208d732564125fdc2a0e511422624c90994d90cf8e09b8a24f31` |
| `materials/catalogue/catalogue.json` | `00eb6d443280f36e1dab08c8113bef1a7651f847f7ec2cd4c60ab76b86c8659d` | `4b2bca99167a7f583cb215c2571f4d3a12d6fdc41c355257e58bbab3f5356b54` |
| `native/include/cybersand/interaction_rules.hpp` | `aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5` | `aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `cf47e660e121275c2e37d709a0c0ecfa5a82292fada25a05ce79c3b3cf568757` | `049d552a429f2527a45cfafe56a70144783b127d297ec2916887a3c462ddd1c8` |
| `native/include/cybersand/liquid_solver_policy.hpp` | `c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e` | `c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e` |
| `native/include/cybersand/material.hpp` | `a4b6a985894d54806cf4354eadbb410dfe8c2abbe7188d961d3764e93f7c00f5` | `58f073bc0d4c654c7e9945002534720086090f0ac48f4cb7cfa6473ffe873fd4` |
| `native/include/cybersand/material_appearance.hpp` | `4cfb8becc41b283b3bf33e5d200a0eb60736c8e5e30ab89290bbbcbb26492ab9` | `ce3a3e16e542f0b1c6ef8b513eb7a6e29d024860030130fbc61f57288997b840` |
| `native/include/cybersand/material_audition.hpp` | `b78f19ea58bc99cf4902f1d67326cac654e045a999d37433e9ddc2f96ba1bbcb` | `5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3` |
| `native/include/cybersand/material_capabilities.hpp` | `3ad4ad756373ca7fbca8533c3aea94f1b693e05e818c6891c5d957e9801c3948` | `0387a5afedaf4c523981197b3a1ee24af395b74b5e4b80bb69eb6ab29859fd30` |
| `native/include/cybersand/material_rules.hpp` | `175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362` | `175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362` |
| `native/include/cybersand/precision_storage.hpp` | `7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266` | `7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266` |
| `native/include/cybersand/quantity_ledger.hpp` | `d8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79` | `d8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79` |
| `native/include/cybersand/transport_policy.hpp` | `5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29` | `5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29` |
| `native/include/cybersand/water_experiment_policy.hpp` | `60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf` | `60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf` |
| `native/src/material_renaissance002_artistic.inc` | `— new source` | `62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a` |
| `native/src/material_renaissance002_living.inc` | `— new source` | `a5d057be069d25e5659dd85ff5bac18e3234d980739bca64bf366704a6666f85` |
| `native/src/material_renaissance_exotic.inc` | `ab99cdc968bce6c446d91a231c0c8dde316689e21c45b01bbe1f15d8a76ab498` | `2b487d4e9ead80329773b452f09ef1d4b154a43d002fc3e614bcaeaa9ede1ac8` |
| `native/src/material_rules.cpp` | `94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d` | `94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d` |
| `native/src/world.cpp` | `a60a17cac3e77a50fd6414707e2d02d07dd8d6966ef6fa7fcd98bd734b4189f4` | `0558839ec26abf4b26bba77c5a32563ac0bc7bc66107601a7b09383f850971a4` |
| `native/src/world_inertial.inc` | `51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491` | `51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491` |
| `native/src/world_living_kernels.inc` | `1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a` | `1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a` |
| `native/src/world_pressure.inc` | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` |
| `native/src/world_quantity.inc` | `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489` | `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489` |
| `tools/lcb/derive_capability_matrix.py` | `8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea` | `8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea` |
| `tools/lcb/native_policy_artifacts.py` | `1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230` | `1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230` |
| `tools/lcb/policy_contract.py` | `8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98` | `8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98` |
| `tools/material_catalogue/compiler.py` | `6abf04fdb0db4a28afbb07eff5188b71d1ac686650c1cb8354078e564ce5994a` | `e6c32670a45182f65af2e2a6bef5ef897f9331f74061cf34a524128b255d4862` |
| `tools/material_catalogue/native_capabilities.py` | `4f7f475a87c59d14611c51b903bd430f1cd5951613c9cf5e7acd255db19badb5` | `e8ef9784c2c52958e1e6b5e6bcf36c306774af3c501e021643d2be05606813a5` |

## Qualification and remaining HOLD

Source-level structural checks passed against these exact two generations. The schema-3 guard has 24 adversarial custody tests covering retained ancestry, both admission chains, committed records, old IDs and capabilities, unauthorized new descriptors/radii, mask drift, source drift, symlinks and unexpected consumers. Native receipt qualification passed 88 assertions and all seven complete-byte comparisons against the independent Python oracle. The six authored gallery recipes retain equal early and late state tuples across 1/4 requested workers and all three repeats in the separate advisory cost campaign.

The source-bound compatibility, Lab-import and exhaustive native-parity checks are performed after this audit and its guard pin are committed; an uncommitted record cannot satisfy admission. The performance closure remains **HOLD**: the predecessor's 94.3084% registered sparse-rest result is retained, and neither the epoch-clear diagnostic nor the gallery cost campaign replaces the registered matrix. Owner physical Windows evaluation is pending. The independently owned performance-convergence change is not imported by this checkpoint.

Detailed evidence and limitations are in `docs/operations/material-renaissance-002/catalogue-closure.md`, `performance-closure.md` and `gallery-costs.md`.
