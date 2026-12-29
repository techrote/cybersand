---
status: Current
authority: Historical
scope: Material District building envelopes
---

# ENVELOPE-STOCK-27 source transition

The [kiln checkpoint](2026-12-27-kiln-source-transition.md)
`9e24039d2cef3038988c1a757f4c75ca01c20a7e` retains the 310-slot gate. Starting from
`bc6fda26caeb8a199f8fb8ba1d59a41336abee71`, the [envelope kit](../systems/material-appearance-and-rendering.md#building-envelopes-in-material-district-27-december-2026)
at `8fe9a4352f845cd14d6c2d896694defacb753c61` appends eight hard surfaces and 27 finish records.
All prior descriptors, 56 pair slots and 16 liquid assignments remain
unchanged. ID 10 stays reserved. The Material Lab synthetic powder moves
to 318. Older presets require explicit reconciliation.

In Linux WSL on 27 December 2026, GCC 13.3.0, C++20, -O1 -DNDEBUG,
`test_material_expansion` passed 2,441 checks and
`test_material_mechanical_descriptor` passed 137,129. A focused call to
`layered_blast_retains_load_paths` in the coordinator fixture confirmed
first versus second blast products and population balance. The original
one-cell trapped Brine case failed because the rest table skipped an
enclosed liquid. Brine beside the new lining now runs its kernel.

Regenerating the source-bound Wave hashes with the existing
[successor tool](../../tools/material_catalogue/rebind_successor.py)
changed only the three source digests and ten policy-bound Wave hashes.
All 16 chemistry accounting and normalized continuation rows matched the
previous values. With the observation flag off, the Wave fixture passed
47 tests and ObjectShard chemistry passed 7,788 checks. The test sources
exercise native rules independently of the Workbench.

## Changed inputs

The source gate protects 57 inputs. The 19 changes follow.

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `f61385dff4a0d2d8f5db4de826cf5a67cef85587032cc5ba6a8194be5fdf078a` | `7fdead3ed71168a6b415016db16eaa3c1d5c5c17a7b6bcf6271bc4a07ca15eec` |
| `docs/reference/liquid-solver-capability-matrix.json` | `5d6bbdad9876beda4a24a5ed3a7eef9991c216e2867e8f09371d1ef6a87680e4` | `a555f328e1685912c926ef86a1dcbfce0345c763f0d3722083d9e190e9f0dfdb` |
| `godot/scripts/cell_world.gd` | `292fea3ca161225600abf56a56f48a48668f054488dd5036462890ebcd31d90a` | `047fb72fc7e23f44d486920498d1ba4dbd8d1fbcef80ccad933c539ded7b85da` |
| `godot/scripts/material_appearance_lut.gd` | `c4e7a2b62af8d60e0fe4b1248f54ac558e699e3cd7528daf1c2e43d97f5c4f08` | `e987fb682fe6b6577c3c41da3f4793eff28fbcfad19d77d90edcf937fc22347a` |
| `godot/scripts/material_finish.gd` | `01347c7faa85ca33570674d163bb9351eb8c5d7f9687abb0450395a507cde39c` | `4c792c536941172dd9096d0111bdafd9b9693b672e266ba1a171ff5167394f99` |
| `godot/shaders/material_palette.gdshader` | `0e88704ac48d67117b6729de5ce113bdd08d3df89fc17d788a22902bf1a935d7` | `05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1` |
| `materials/catalogue/catalogue.json` | `24fb5a04c2499dd25695521e2962d811798b42225be943827f6f7080afe3b4f6` | `d8623ab015c6b4cddd8caae8a6d2654fb22db3a085b5e372230e7f8ecd727586` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `01d1ba4c3dcc80ed50c372ee8dfe0c3d33be5aeeb19139283901f62296adaa68` | `3e6b4bc895d2961396a22844e1ca6d620b0d0591997857f40f3ffbab975362d4` |
| `native/include/cybersand/material.hpp` | `0c58372b33315b97b0f837b2cc4b16b5037c5c3ad5ec12a9b1866b71207f3f62` | `345fce1596bbf4bf87cd78fa756755cb1f5aa88f08747d304815af2c7a6aa6a2` |
| `native/include/cybersand/material_appearance.hpp` | `dbddeb399d78181eb088494942d12b959fe5f0560aa3e07fe85ab4fd4fb9ea5d` | `f37676e0cb3c7f81ec7051f932ae9a4f0441e6692b8642a54363ef20a13d5a53` |
| `native/include/cybersand/material_capabilities.hpp` | `3e6916df5f338820fbc484f459bc22642cb9cda47103297a1b4ea0bcd80c64b9` | `ece42d0e6bcf5ab423982c97d5e9a4947e45cb5e6abb2ee1be1ce7fc69440c24` |
| `native/include/cybersand/material_expansion.hpp` | `ac8adfe1e4089fc1e9650cc26f955b637f7ca60169ca63a7ea59157416073d04` | `1855286dc6c24f5707ae5799f7e5c5bc161ffb0724601bac1a4e90553bbbfecb` |
| `native/include/cybersand/material_finish.hpp` | `e00a0e3a2873f4402acb22f227be19e9962787eae58742483ed7baac1a3c7c27` | `4c78a3ceda2f1889bc77ab13613dcfaa8985fbd1cc907a17eeab413f36e4df09` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `6ae17ffb61b0fe8cc4d99a2b90e16194b01da1d127f039fedca3cc5bbb0603b4` | `63b181c86258cbdb59b625e893ff36b6c1e049c3be3c855f43ebe219a15e823c` |
| `native/src/world.cpp` | `52e4ec181c09c723a1ade719d7eb12b3327a1c94a751ed608c02f46b4bf1a2b2` | `e8364ed467e7c740b85ce1f47f5f3fafcdc50f06e26a7269b7b17a16b4dfab73` |
| `native/src/world_base_kernels.inc` | `885204f0df571afc98f028f74f337685cc8267bed792532c50eb46e3c18cee5f` | `cd0c5c4452ef51bdf9d9d981e5ffd7ee96def6102de7007e479a58c648de5795` |
| `native/src/world_expansion_kernels.inc` | `e8f05da7c78b4e3badb44e068f26461f7e2d55d312432684c701c530a79c6c5b` | `a13c18ff8c57f73a82efdac26d6898d6b06035cf0fca842f6ce1e8fa3df24abe` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `854052c3491a68975a7cf932dfea265e80dae1c08f415ff09379a5d910dc9620` | `a9ea4991267b63de68a7bd8e21a97b1c0a4cf659bafd5e1f66515478dd2af61f` |
| `tools/material_catalogue/compiler.py` | `f313cf6464b3a606010c3a00dc3fb61d6cd804208e8cee829af0146d70d80cc2` | `1442d21e719c3efe64966ac1e18c4e74fe20083a0f756457959a37341ecf0214` |
