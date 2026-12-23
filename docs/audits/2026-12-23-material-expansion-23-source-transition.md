---
status: Current
authority: Historical
scope: Recorded source-only boundary; no execution or acceptance authority
---

# MATERIAL-EXPANSION-23 source transition — 2026-12-23

- Mission: **MATERIAL-EXPANSION-23**.
- Predecessor, main's 198-slot source: `7f34f8d926275ec1faac59af2bec31ccf77c2829`.
- Reviewed source checkpoint: `079250cdd60e9a80f3bdf7321abdf33cb72f33b0`; tree `155489f1067af898c47ae7155b01446c27089079`.
- Last native source the predecessor's own chain admits: `b04e220de32c702150799740214baf2d2720a6ac`.

## What is admitted

Materials 198–234 are appended. The check compares the two complete catalogues: all 198
earlier descriptors, their capabilities, their appearance sources and all 56 pair rules are
equal. Reserved ID 10 and the unused tail are unchanged. One rule kernel, Expansion, is added
with one Water-phase accounting row. The eight-byte cell is unchanged. The catalogue schema
stays 5, because no field was added.

The predecessor is read from Git and passes every earlier gate with its own pins. None of
those pins, tests or records was edited to admit this source.

## What this does not claim

The descriptors of existing materials are unchanged, but some of their behaviour is not. The
[reaction quality pass](../operations/reaction-quality.md) changes how fuel catches, burns and
goes out, how Water wets, dissolves and sets solids, and how plants, gels and small life grow.
The [full material pass](../operations/full-material-pass.md) records the checks. A solid that
runs only to offer Water leaves that Water's mass alone, so the Water ledger still closes.
Pins identify reviewed bytes. They are not execution, performance or owner acceptance.

## Protected inputs

56 files; 33 differ from the predecessor.

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `00423789d0b6196a3d7ec0c29011ed1bbfe54f45a2ea1952ba1aef359dfd0276` | `ae1da2ce9a532b4ed49ee6ff87a9a1f8cae0d5880e647e82a34595ddc03ce22a` |
| `docs/reference/liquid-run-receipt-vectors.json` | `5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8` | `5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8` |
| `docs/reference/liquid-solver-capability-matrix.json` | `67e719b04eef3befd465e3272ec48a2cac5e625259a5116972d2f27470dc6c5f` | `bf50d2cbe39d0ff76fb392242848b2dc13072e8d62e78a5cdb4c968ac0707e7c` |
| `docs/reference/water-normalization-vectors.json` | `ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17` | `ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17` |
| `godot/scripts/cell_world.gd` | `7c7a94a51a25d5a06eaa7487e328b9df3e8a117db69c930c29881d50bc433f97` | `a2dfe0f0dc813421ac6868b9e8390d80c5121c8d81e446ab26d1f667e35f2343` |
| `godot/scripts/interaction_policy.gd` | `7f5da5e4f7f850c6899d1208a7d4d4ac1b53aa8fe63703970b6c2cbb3ee9bd47` | `6448ce26bad0d2312970be06a4a2a3d952ae23ba7a9e62a4e04dee6309da9e4e` |
| `godot/scripts/material_appearance_lut.gd` | `99f4fc315141d3fdf2767207ab54cae3380abee832f2cba284211ca883038cee` | `5fdb40b8ee37163ca143b0cf39ccbe5596cedde9e0cf152e1f7392a62f3bce9a` |
| `godot/scripts/material_finish.gd` | absent | `01212d2d1b701e044c354461f6cf9633714cccecedf442ba45f3363975ea6386` |
| `godot/scripts/transport_profiles.gd` | `ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21` | `ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21` |
| `godot/shaders/material_palette.gdshader` | `919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396` | `a8a48da3f14ab31a13be5e44eacbc31e73803eb172f37f1129553d62027a1939` |
| `materials/catalogue/catalogue.json` | `d5b359741232c6660858f254a26658545279b1c3f2473e895447a88711d6df0f` | `06336fdcbc8d25d442e07cfab4c24566ae84b077cc69c4cfb23014a960dbb1b9` |
| `native/include/cybersand/botanical_noop_cache.hpp` | `4c01cd94b23fee9f69a6f06aa606ea53a62f30e60b1a49e2bbb1d8b1513ee939` | `4c01cd94b23fee9f69a6f06aa606ea53a62f30e60b1a49e2bbb1d8b1513ee939` |
| `native/include/cybersand/interaction_rules.hpp` | `aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5` | `8ff3245a08d7ceea1b1f60026c5a6999fc62880174a3e2604108a00c74265d2e` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `643d682a17b33b3e698f4c75d037d111c07777109ad45e11bf57ece3293bfee5` | `8c97056a0aea1a3358c56448d47ec0f358b88112cc1d93a4448ef488b82da730` |
| `native/include/cybersand/liquid_solver_policy.hpp` | `c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e` | `c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e` |
| `native/include/cybersand/material.hpp` | `573ddc76efc087bdc589126870b8bc5e251b3dbe59690b9cb75460877ab77dfc` | `9898e4082df0194ac9ba9552b42f9b40bca041273c334eeac60272240ba9e322` |
| `native/include/cybersand/material_appearance.hpp` | `19fc28cfb6d3b3b613b0f969c32f6231f84654366e4847bc02c4dea6db63333e` | `2b1b0d9b6810e2175afc426a4d95e230ed682c92561233072cd97f04387d20c2` |
| `native/include/cybersand/material_audition.hpp` | `5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3` | `5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3` |
| `native/include/cybersand/material_capabilities.hpp` | `30b9a2feea79f1cce96763064c41111f7fafe2311647185d8ff7660949963797` | `d67d295c61795731a852c3e994b66cfdbbf9ae886d316953b2eb38042363dd22` |
| `native/include/cybersand/material_expansion.hpp` | absent | `4d226c2e2d886592b709ca38373d31bd8d3079a2af16bc90a27b5fb7eb95f10c` |
| `native/include/cybersand/material_finish.hpp` | absent | `d78ce0c3b05faa61182915b1d280e29e5d2aec3b5af59ee92c54fa53ee892ebd` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `e5a7bb9a1ca273e44c5b0afa5f2584438f0c3245131f36c9bd9e0e8e3296f0ff` | `a9c1b310c42663d0e42fe32f4aad68905be7ff479d95b8c519b1cd2979f65cd2` |
| `native/include/cybersand/material_rules.hpp` | `175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362` | `175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362` |
| `native/include/cybersand/megaflora.hpp` | `9320aa365363c8d3abb3b36da99f4496f077e17027afefd98f6cf7ccf3472be4` | `c190b1863b23a008c151064d9dc221358351fcb0b8ead9ff3a162ffb77e3dafc` |
| `native/include/cybersand/megaflora_colonies.hpp` | `4ec85227d49118dee5659be907062f0ebae6c61d5e85ac3bcadd0a63254e374b` | `4ec85227d49118dee5659be907062f0ebae6c61d5e85ac3bcadd0a63254e374b` |
| `native/include/cybersand/megaflora_fungal.hpp` | `e3cfbb8b2984504e535df343c815c7edf06b23290f14cf1d98afd8008bbae604` | `e3cfbb8b2984504e535df343c815c7edf06b23290f14cf1d98afd8008bbae604` |
| `native/include/cybersand/megaflora_woody.hpp` | `ba10bd1c14243b6cfaa59ddd562b6a7399bca52fa851303349c0ee6f8059f469` | `ba10bd1c14243b6cfaa59ddd562b6a7399bca52fa851303349c0ee6f8059f469` |
| `native/include/cybersand/megaflora_work_census.hpp` | `0161b028a47038e08b8c9300486459977dced1f122ea0d2adfe297a16b59a558` | `0161b028a47038e08b8c9300486459977dced1f122ea0d2adfe297a16b59a558` |
| `native/include/cybersand/native_work_profile.hpp` | `68257ed730aacf62a5fbab6b475ff2b1935db3c7b08ada173b609d8abfa24441` | `68257ed730aacf62a5fbab6b475ff2b1935db3c7b08ada173b609d8abfa24441` |
| `native/include/cybersand/precision_storage.hpp` | `7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266` | `3da2668e977d917603ab00cd3ba0bb41c832b6baafc93ae78f9a1faf73c3d0be` |
| `native/include/cybersand/quantity_ledger.hpp` | `d8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79` | `b0b7420fff4be27de929420db4ffb70032809a74b6026223c74945f9f911653d` |
| `native/include/cybersand/transport_policy.hpp` | `5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29` | `5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29` |
| `native/include/cybersand/water_experiment_policy.hpp` | `60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf` | `60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf` |
| `native/include/cybersand/world.hpp` | `ba4ee18c5224efdcadc0d5c65f5892c43792752183c1d33f00f9dbcfced864f2` | `95e810fe645c8390e8a34e382735810617b5db3b7ecb3db06829e3d1585709a2` |
| `native/src/material_renaissance002_artistic.inc` | `62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a` | `62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a` |
| `native/src/material_renaissance002_living.inc` | `a5d057be069d25e5659dd85ff5bac18e3234d980739bca64bf366704a6666f85` | `365451ddfdb3e3f80436ea9d523bb52f9f40ba7f921096fea46d32e816258b53` |
| `native/src/material_renaissance_exotic.inc` | `2b487d4e9ead80329773b452f09ef1d4b154a43d002fc3e614bcaeaa9ede1ac8` | `ce472c30b51fa0b0c0de031b4532e0a5240c662ef557cee786da8600689e61ef` |
| `native/src/material_rules.cpp` | `94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d` | `94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d` |
| `native/src/world.cpp` | `29e27b5e49eaca70a45ba0fc514a7e6cfcfcc7f9fa612fea44311d2dfbd7d1a8` | `f2a9a766af9f7b559dcddb58c084cb79b0a448575a0e4543b9bc252bdcbc184c` |
| `native/src/world_base_kernels.inc` | `3fe49a01d592148eccebb45f7bd3d67195c19e4484f258ee09387804631c9cbe` | `3b8883510d5c765eadc698c08f99f69a4b89a29a31afa6f79a31697d0893a1bd` |
| `native/src/world_expansion_kernels.inc` | absent | `20e5dca121f87cc2e8b14c2e71e03532f46bf346b39e0b1ad6b70f16ff1a11a7` |
| `native/src/world_inertial.inc` | `1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231` | `1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231` |
| `native/src/world_living_kernels.inc` | `1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a` | `be44a30c93ce89813d1f14624d9ff3267fd1e08904ed0762f4f8e646bcc841ea` |
| `native/src/world_megaflora.inc` | `e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12` | `e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12` |
| `native/src/world_pair_reaction.inc` | `ce8726dcfbbcef2cfdb39d8c3afad9ed14882be3ccb0abdae1aef2ac9f785bce` | `0e351adb636cc4b16870b67ea9f15170ea6354bc9287cbf4471c8c4e4643dd35` |
| `native/src/world_pressure.inc` | `7c856d51b1f52d239344f87dbd7ba5a3b157cba433ab3a40479abd2fa6a3a5fd` | `f04837f48a483ed6a52909af88fa264de29a7da9866b118b6d55f16978c7fa7f` |
| `native/src/world_quantity.inc` | `297657f95c80289890f8506145e64c862cb40e2e9a0190ef7a2665a9b88d03a1` | `e77b1fcfefbc6c75f6ede95dbeb05e3c86847120f2781f39f119fa89cd7e1b4c` |
| `native/src/world_rule_prelude.inc` | `efcb968581e98f669f159bf88a5f9b5c60015c41bae6756596a7b08dd34fc5e5` | `9b1b895f9461423341d7191a3a106cb96b45647b126f5668885e26adc080eb39` |
| `native/src/world_water_rule.inc` | `e47cd4e9c6afd995909f9cc3490e63020984ab6ba766defc98f930787fa2cd70` | `e47cd4e9c6afd995909f9cc3490e63020984ab6ba766defc98f930787fa2cd70` |
| `native/src/world_wave.inc` | `144ec69ebe78b25007b1de075e81d0b32c29b68adb6501b8fcaa45f70f8358a0` | `5b9e681a41debafea48fdef628d06ccd93b51ba95466a8221c3c2844b3de8d29` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `e699cff5c72b83fb71560b441a029093365d6836af759c9ec787754947c1269d` | `6283714dce3e15cc1f6133a32fb93487a89b13fa1545091778c80e8cb043e469` |
| `tools/lcb/derive_capability_matrix.py` | `8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea` | `8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea` |
| `tools/lcb/native_policy_artifacts.py` | `1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230` | `1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230` |
| `tools/lcb/policy_contract.py` | `8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98` | `8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98` |
| `tools/material_catalogue/compiler.py` | `0ecf5db60ace5d1793315be317760bab89ca7cfb6a42b322b1ded72da821b748` | `b74b5a069af17a0f8634c487142ffa5252f76e03f4d1be2817a6b8d5c4fc6480` |
| `tools/material_catalogue/native_capabilities.py` | `1b20bd467e62e5f64c293ee7cb3f087c3d386a577a62a3bd669fbf857d8a3ccf` | `1b20bd467e62e5f64c293ee7cb3f087c3d386a577a62a3bd669fbf857d8a3ccf` |
