---
status: Current
authority: Historical
scope: Material workshop identities and source admission
---

# MATERIAL-WORKSHOP-27 source transition

The [district checkpoint](2026-12-27-material-district-source-transition.md)
`d45fac6f61da1d3a2acc720bb920fcbb5503ddd3` retains its own gate and receipt.
The final 238-slot predecessor is `f2d3b4a9e05e8ab3f50208b3fb6817a74a7b6b4b`.
Workshop sources at `b3112cd67cd237c7aa0ba9dc99f00b7c24b8ac37` keep those rows and add 64
separately named stocks. The temporary compound experiment at b2721b950e
has no release or save contract. Each new stock has an independent material ID.

## Identity and storage

The original 8-byte cell already reserved 16 bits for material. Native
dispatch, neighbour lookups, capabilities, counts, rendering and authored values
now use that field without aliasing 256 to Empty. The lookup tables cover two
pages. The last assigned ID is 301 and isolated synthetic powder uses 302.
ID 10 is reserved. All 56 pair slots, kernels, old descriptor rows and aliases
are retained. The 12 new plant IDs are non-structural. All other additions
are stationary hard surfaces. Felt Board and Pitch Pine use the combustion
kernel, with moisture transfer and distinct fuel profiles. The new controls
in the Expansion kernel remain within one cell of the source.

A legacy paint plane can only be widened at its format boundary. The new
baseline carries two ID bytes followed by one independent finish byte.
The quantity ledger retains its original 256 counters where possible. Bit 15
of its wire schema marks both 512-counter lists for a world with high stocks.
Prepared payload hashes use reserved 10 as an escape before a full wide ID.
The old liquid set and default policy choices remain intact. New policy
identity follows the expanded catalogue. Prior policy-bound physical snapshots
are distinct from authored level saves.

The Vulkan packet carries ID low byte, condition, ID high byte and alpha.
The Godot owner automatically requests four channels for high IDs. A two-channel
native request refuses before consuming dirty updates. R8 occupancy uses the
reserved 10 only as a nonempty marker for high IDs. Growth anchors, sky masks
and placement tests inspect occupancy. Material Lab and track friction read the
full projected identity through get_cells16 or workbench_track_surface_crop16.
M5 motion still admits only ambient IDs 7, 43 and 62, using full-width comparisons.

Windows x64 MSVC 17.14.42 /O2 measured World at 67,744 bytes before the
inline table change and 62,280 after it (8afb4c4c92). All 24 tables remain
inline with one entry per allocated row. In a 192×128 default World, Flood
Patch at both sides and row 120 held Sand at y=87..119, Boiler Scale on two
columns of three at y=86, Pitch Pine on six of seven at y=72 and either Oil or
Water at y=41..59. Median of five 96-tick runs on the same desktop went from
81.44 to 81.97 ms for Oil and 114.28 to 114.27 ms for Water. Physical hashes
remained e0c3948f4b7e5279 and a26aa9608b14a673 respectively. This checks
simulation cost only, without rendering or a timing threshold.

The Windows MSVC focused runs of test_material_expansion and
test_material_mechanical_descriptor on 2026-12-27 exercised 2,332 and
136,825 checks respectively. These include material use, wet contact,
missing inputs, exact native save and restore, and debris identity.
The [reaction guide](../operations/reaction-quality.md) describes the earlier
controls. This record binds the source only.

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `dc6b5573c387d75c2499c8fc83664daa40a51fa1361d13eec26523a7818532a3` | `91c3ecd8ec706804479fbfa1b3e01afc2baa6e3958f7323f2c99fd0b895fcc5f` |
| `docs/reference/liquid-solver-capability-matrix.json` | `f3aa588221433ce7999824047ce75a61e417a06ec351c17a8844c7ad2ac85225` | `330c38fc4db61612f089271e9886fec9e7d2d7d636857c4514916cf24ba9a8af` |
| `godot/scripts/cell_world.gd` | `f0f2c9ce888874df09d1df3d09c0563783131cd1d9e36ab7a0e7570517ff226f` | `32ed8c262e76e471f41b653c2b401284936b6c751d58ac972121b96302815716` |
| `godot/scripts/material_appearance_lut.gd` | `18fa1c9cc1d59c8e382eb6bcb23c5bbffb8522ef922e939af287d32e5eb9d3cc` | `8c82f253390df16a57192e69529d5e8e3f8ba80699295890082c5f1183b6e828` |
| `godot/scripts/material_finish.gd` | `cbc1f2208d06e128bedbe26863757f90ef10b0d0957a51328b5d7dc35901a7d9` | `01347c7faa85ca33570674d163bb9351eb8c5d7f9687abb0450395a507cde39c` |
| `godot/shaders/material_palette.gdshader` | `1532068688ffbfa7a63a4d36eaac12db8a41a337d335f5f27b58806bafa38e95` | `ec2587867c5b3d59bd40b17a7acee39169228e65a442ec72fcd36421c11fd460` |
| `materials/catalogue/catalogue.json` | `a73c6643456f7a4581f6d13fa39c14ea2aaa153264ad3385b80703a6ae54feae` | `6bae66ae6f051d26476caf64fef4018ea51ff6d6d3c477dd947fe7adb958be6d` |
| `native/include/cybersand/interaction_rules.hpp` | `8ff3245a08d7ceea1b1f60026c5a6999fc62880174a3e2604108a00c74265d2e` | `d62aef5ea7d9dd06b74e90a009d50a6f9a882e13067d13723d875c349ac690e7` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `a554bf288d022e2ad81b696c50924f55afaece729ad1ae4ace5c24b0c56319df` | `d097204545a770a4e572205ded8c9a95d9074d1e7322c6f6184891215df03a45` |
| `native/include/cybersand/material.hpp` | `de65278aaed8b6849388f272b2768b8e77b0298af0da08efc83751b4c78da422` | `b5515365e76e79101ad17fbfbd9077ad6f449c7acf157f03c90b6ecef1890acf` |
| `native/include/cybersand/material_appearance.hpp` | `eed7639cd0389a3925afcecb44c76647351eb97ffb1f1770000c05053c9d705d` | `77cc09e4532f8cb7c585a8dd2e5ffc7fd8f25a047cbc1053f862f933cdb11bd8` |
| `native/include/cybersand/material_capabilities.hpp` | `6c313b66397318c6e7f128fabc961aad8432f374d4ac69bc8d9a55d8d20ec3ee` | `69006d5153acd29eb490e9a22a3a811f5df3e8dc202bd24e1d4811ada51a6e08` |
| `native/include/cybersand/material_expansion.hpp` | `28dd68e10b8db58440b5c1e8387274de11d22352a7155c3c2ad0d16ea0540d8d` | `ac8adfe1e4089fc1e9650cc26f955b637f7ca60169ca63a7ea59157416073d04` |
| `native/include/cybersand/material_finish.hpp` | `8187a61c7ac7d35b25c1dbdc639de1f282645143886031c33b3296f986a3db89` | `e00a0e3a2873f4402acb22f227be19e9962787eae58742483ed7baac1a3c7c27` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `e6f6d5e70a8c334fb7e95b1cfdfca9f41ae438ab543d6f88047992766d3e9429` | `1fd06d7ee863db3c3b84ad87a06e6389a6f7cb6a3da6ebe6df482a2b8ee5a36f` |
| `native/include/cybersand/megaflora.hpp` | `c190b1863b23a008c151064d9dc221358351fcb0b8ead9ff3a162ffb77e3dafc` | `39b1355cc3ceccef5489febeecd7cb132d846aa332b23d90f95dca857264144c` |
| `native/include/cybersand/quantity_ledger.hpp` | `b0b7420fff4be27de929420db4ffb70032809a74b6026223c74945f9f911653d` | `e4b41a60d067caff645d6c67cb4e979d347fc0fd3aae3de832e9d817569059ea` |
| `native/include/cybersand/transport_policy.hpp` | `5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29` | `6a3e1eeb01a98d1e6dc137676505e5d4522e7fc34192c416f6596964706bc69f` |
| `native/include/cybersand/world.hpp` | `18df7902445110a0b4ba3545fde8ded2afddbcfc84fb05e62c1b71299239825c` | `01d3237ca1152ad0beaa53bfc04bc7716362e35a7abb6772e5464a23f46ad1b4` |
| `native/src/material_renaissance002_living.inc` | `365451ddfdb3e3f80436ea9d523bb52f9f40ba7f921096fea46d32e816258b53` | `ee87d7dcacb44fcb7782173897f6f137d357989f665d6760401fade84dc20fcf` |
| `native/src/material_renaissance_exotic.inc` | `d690299e6cd60115ca3eb5e4b8eb7467e71ad4b0f0ebeab93f7d0a2a580c1077` | `6e331253336e3c4c22b89ac68fa8364c9ca197738299445418d26d13eac37f8d` |
| `native/src/material_rules.cpp` | `94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d` | `19f39bda60590d2dcc52ff8318da303ceab818f85d66ffe18b4b64f895e082b4` |
| `native/src/world.cpp` | `5b01668c89cb0c84862d467e5b4238c8ab48a249530742cc2fa143f08be84578` | `8eac921be42265764dc8950633e7cd8205ca5d0217da4157cd1ab6badc9f62a3` |
| `native/src/world_base_kernels.inc` | `46bee7fc71aa3830ea8089ced6f5e6b65541a0d2f1d3050a523df060b5c888dd` | `0da7ee5431e386960914215ca0db691a0b65ec9d56f47171b60dfe0fe92f4944` |
| `native/src/world_compound_kernels.inc` | `new input` | `04839157bc2596fe6242690877ae9fd95e176bbff83536dcd7dbdf24c4c02ad6` |
| `native/src/world_expansion_kernels.inc` | `93108af573b0adf8828d8eb22aac8e74a09db7652706fe4a9852ad0c8aa0355a` | `5068d71e01bfaba80136b0fad25c0b65ebd6df9d556ede0bb7c60dd352758fe6` |
| `native/src/world_pair_reaction.inc` | `0e351adb636cc4b16870b67ea9f15170ea6354bc9287cbf4471c8c4e4643dd35` | `6d4939e80348ec2a9fd1a40149e4434a85c3fb53deb67c4b5a9f63a9d04ad678` |
| `native/src/world_pressure.inc` | `f04837f48a483ed6a52909af88fa264de29a7da9866b118b6d55f16978c7fa7f` | `e096a62478bedf391db02604030c1f652a32fb4ef20b149372c050976e9e4199` |
| `native/src/world_quantity.inc` | `e77b1fcfefbc6c75f6ede95dbeb05e3c86847120f2781f39f119fa89cd7e1b4c` | `7009033531b003f8214e4ea6bbcb4d2083d722064bdf98451c3467349e8f8fed` |
| `native/src/world_rule_prelude.inc` | `9b1b895f9461423341d7191a3a106cb96b45647b126f5668885e26adc080eb39` | `2105edd9002d783ed1fcfdea05362c72d41f18e29d0e3549a8018280f0a70e62` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `8070899404d416b1ec41b057cb99a54003ec5bd8a2dad27e0b30bfb73e3919d9` | `988d97eee835b4717e73917b072160b343a8c79b23877415e6fd9b0d534d8db8` |
| `tools/lcb/derive_capability_matrix.py` | `8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea` | `d9a04448d43cf9de320bda66ace4410d614a1e327171ac1d42014ab1c0cb3bd1` |
| `tools/material_catalogue/compiler.py` | `2c38c018a56de24216449ecee2f87922b00c4d2c8a39997142776687c68e4de0` | `2cc600f72d04e991056060b120e473f82e7bf3f5297f8d02e327e7d4177a00b1` |
| `tools/material_catalogue/native_capabilities.py` | `1b20bd467e62e5f64c293ee7cb3f087c3d386a577a62a3bd669fbf857d8a3ccf` | `68cff7c8911055d957d6fa8f7029ea077acdfe701cdcc375638e26712c1bee25` |
