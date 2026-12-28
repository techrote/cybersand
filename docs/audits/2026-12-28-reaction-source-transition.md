---
status: Current
authority: Historical
scope: Crust, clad and hot stock, and the acid marks of 28 December 2026
---

# REACTION-STOCK-28 source transition

From `8287268b6e340929f6e9ea5436d61ca5c0335ec4`, the main merge that carries the
[envelope checkpoint](2026-12-27-envelope-source-transition.md) at
`8fe9a4352f845cd14d6c2d896694defacb753c61`, the
[reaction stock](../operations/materials-reactions-light.md) at
`1b86e63cb6f4fe1278e17d024ed3e7fa47301675` appends eleven hard surfaces
and eighteen finish records. The 318 earlier descriptors and the 16 liquid assignments are unchanged. ID 10 stays
reserved.

Two retained facts change, and the gate asks for exactly these:

- The first compact pair keeps its slot, partners, chances and Steam. Its first product is Lava Crust instead of Stone, so
  it is named `int.pair.lava-water.crust.v2` and names `int.pair.lava-water.quench.v1` as the rule it supersedes.
- Twenty-two stocks without a rule of their own now show state A, where Acid leaves its mark before it takes the cell.

In Linux WSL on 28 December 2026, GCC 13.3.0, the native cases, the Wave fixture (47 tests), ObjectShard chemistry (7,748
checks), material compatibility (2,082) and the reaction measurements (70) passed. The [successor tool](../../tools/material_catalogue/rebind_successor.py)
moved the three source digests, the ten policy-bound Wave hashes and the chemistry rows with Fire or Smoke alight in
them. The fixtures without either, sealed Wood and Wood put out by Water, kept every value.

## Changed inputs

The source gate protects 57 inputs. The 24 changes follow.

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `7fdead3ed71168a6b415016db16eaa3c1d5c5c17a7b6bcf6271bc4a07ca15eec` | `4299a014f1fe56366f9564a9b9cb45a1f895838e2b50c495a31d4f55350fb62e` |
| `docs/reference/liquid-solver-capability-matrix.json` | `a555f328e1685912c926ef86a1dcbfce0345c763f0d3722083d9e190e9f0dfdb` | `f66b636d21619c03948b93687f81e63a5739d3bc0a1b96a87e66d4afebcf1fc8` |
| `godot/scripts/cell_world.gd` | `047fb72fc7e23f44d486920498d1ba4dbd8d1fbcef80ccad933c539ded7b85da` | `08fa9a9824551173d404fb26ed1dcb62541bae05eeef66349db64a9b26cba496` |
| `godot/scripts/material_appearance_lut.gd` | `e987fb682fe6b6577c3c41da3f4793eff28fbcfad19d77d90edcf937fc22347a` | `01f881b180a0f3733600a1b7ff352ae3a299d88a0be115b4a2319264905da84b` |
| `godot/scripts/material_finish.gd` | `4c792c536941172dd9096d0111bdafd9b9693b672e266ba1a171ff5167394f99` | `129ff38a11c0824a9e5ac4520a73a44111839711e11ba591bb7d334f352e7e74` |
| `godot/shaders/material_palette.gdshader` | `05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1` | `b642c0cad45649f5717975d4874ca3adb8eec50658f0b0d865b9208accfe8476` |
| `materials/catalogue/catalogue.json` | `d8623ab015c6b4cddd8caae8a6d2654fb22db3a085b5e372230e7f8ecd727586` | `1a3e82b934d95d62b20e950faf153fcb41e6715fea60d860b54f46b39334fb39` |
| `native/include/cybersand/interaction_rules.hpp` | `d62aef5ea7d9dd06b74e90a009d50a6f9a882e13067d13723d875c349ac690e7` | `2ed15859d4a97d8188d997551288968f41c8854bffc8f126a024f7fd791be0f5` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `3e6b4bc895d2961396a22844e1ca6d620b0d0591997857f40f3ffbab975362d4` | `390fd47163f29403ca04d902eccdd2b5b5c07afaa6be3cba61f7dc6826154983` |
| `native/include/cybersand/material.hpp` | `345fce1596bbf4bf87cd78fa756755cb1f5aa88f08747d304815af2c7a6aa6a2` | `e716ed3198672dcbecbe57e7bc24511b93cf609398c6c2cacb65c21eac2ee4a8` |
| `native/include/cybersand/material_appearance.hpp` | `f37676e0cb3c7f81ec7051f932ae9a4f0441e6692b8642a54363ef20a13d5a53` | `7468d266dc082450263ee9cc932f119cb523c85dbedc924f0607a5e2f42652b4` |
| `native/include/cybersand/material_capabilities.hpp` | `ece42d0e6bcf5ab423982c97d5e9a4947e45cb5e6abb2ee1be1ce7fc69440c24` | `7631d6f8f40d0684fe4b372d1fb8b07cabe7ab81aa9e66f0e94cc1ce756c4f10` |
| `native/include/cybersand/material_expansion.hpp` | `1855286dc6c24f5707ae5799f7e5c5bc161ffb0724601bac1a4e90553bbbfecb` | `8118faff358cf8668e25d9ed07edd939faadee812376fc479e6f72790b65a4e7` |
| `native/include/cybersand/material_finish.hpp` | `4c78a3ceda2f1889bc77ab13613dcfaa8985fbd1cc907a17eeab413f36e4df09` | `ea0e58f16dfbbf833218a06405253f5c8f775b51650f40bf6bd48169ea163303` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `63b181c86258cbdb59b625e893ff36b6c1e049c3be3c855f43ebe219a15e823c` | `9fbd0cebc1c77f60b3477f7b473c388d9930eaf7ecec1cdfd45ce82d11855ccb` |
| `native/include/cybersand/world.hpp` | `01d3237ca1152ad0beaa53bfc04bc7716362e35a7abb6772e5464a23f46ad1b4` | `b3c5ee7269fd6ad3c9370857cde9cb4fd86a7843e2305bf9cf81c6cccaa41896` |
| `native/src/world.cpp` | `2bae653b2b6322513981301fcd8208fa4a06ed554e2edb94214a71b6a680da9c` | `565291843ac2d5e024940bfbb6bb5c4a30a640d8c5b2ad402b1293a6fd319cd1` |
| `native/src/world_base_kernels.inc` | `cd0c5c4452ef51bdf9d9d981e5ffd7ee96def6102de7007e479a58c648de5795` | `ce0c89481c2f5dca90ec9bbfb07b938bff1a22e50520d5bbac3d6dec58aa5d8e` |
| `native/src/world_compound_kernels.inc` | `8a169e3c56385b81791c560c8155fa7faefc45e256df89c3b2943ec30aa4867f` | `ed00ad62610627140ca39ef74a401fcd61cf2de56e1797000136278dbdbf0885` |
| `native/src/world_expansion_kernels.inc` | `a13c18ff8c57f73a82efdac26d6898d6b06035cf0fca842f6ce1e8fa3df24abe` | `ddf5bdf992e1b153896eecb8c9472bfdf3d5c720ce273939d7d8c73291032693` |
| `native/src/world_pair_reaction.inc` | `6d4939e80348ec2a9fd1a40149e4434a85c3fb53deb67c4b5a9f63a9d04ad678` | `163aa09ce8604fabfb4097e2f4f94f116a8680aab254ebd2838d76052d2c40aa` |
| `native/src/world_quantity.inc` | `7009033531b003f8214e4ea6bbcb4d2083d722064bdf98451c3467349e8f8fed` | `c83c691ae83ee9b2a7a622d031430d2cd982c7bce75d130800d66767fb80be6d` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `a9ea4991267b63de68a7bd8e21a97b1c0a4cf659bafd5e1f66515478dd2af61f` | `35fa8fb7f3e9984fadf1938dbf09148bb1ab1dffc9c4191b31a8361ac96139bc` |
| `tools/material_catalogue/compiler.py` | `1442d21e719c3efe64966ac1e18c4e74fe20083a0f756457959a37341ecf0214` | `cb70e9f076a7169bdb3695739ab30af58e4daf8402eadbb3568970c17fb1b34c` |
