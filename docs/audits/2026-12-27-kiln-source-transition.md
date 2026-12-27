---
status: Current
authority: Historical
scope: Kiln workshop source admission
---

# KILN-STOCK-27 source transition

The [material workshop checkpoint](2026-12-27-material-workshop-source-transition.md)
`b3112cd67cd237c7aa0ba9dc99f00b7c24b8ac37` retains its own gate and receipt.
The final 302-slot predecessor is `ce03dcca58ff126a5324865b70f36cecb2faac66`.
At `9e24039d2cef3038988c1a757f4c75ca01c20a7e`, 18 of 57 protected inputs change.
The previous 302 descriptors, 56 pair slots, all 16 liquid assignments and
their defaults remain unchanged. The catalogue and capability digests
in the policy wire advance with the source. Old admissions still check
the corresponding source and retained hashes.

## Kiln, fire and repair

Fireclay, Kiln Shelf, Char Board, Drench Pad, Drain Cord, Slip Grout,
Stitch Plate and Ash Cement append as IDs 302 through 309. They are
stationary hard surfaces with one-cell writes and visible physical condition.
Material remains a two-byte field in an eight-byte cell. No finish or flag
bits encode additional species. ID 10 stays reserved. Material Lab moves
the isolated synthetic powder to 310 and retains the workshop examples
at their old catalogue digest. A preset needs explicit reconciliation.

Windows MSVC native focused tests on 2026-12-27 exercised 2,405 expansion
and assembly checks and 136,977 mechanical checks. The kiln cases include
dry and wetted fuel, quench before spread, char, recovery, breach controls,
repair and missing inputs. The generated catalogue, Godot appearance
table and runtime all cover both lookup pages. This record authenticates
source and makes no claim about independent play.

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `91c3ecd8ec706804479fbfa1b3e01afc2baa6e3958f7323f2c99fd0b895fcc5f` | `f61385dff4a0d2d8f5db4de826cf5a67cef85587032cc5ba6a8194be5fdf078a` |
| `docs/reference/liquid-solver-capability-matrix.json` | `330c38fc4db61612f089271e9886fec9e7d2d7d636857c4514916cf24ba9a8af` | `5d6bbdad9876beda4a24a5ed3a7eef9991c216e2867e8f09371d1ef6a87680e4` |
| `godot/scripts/cell_world.gd` | `32ed8c262e76e471f41b653c2b401284936b6c751d58ac972121b96302815716` | `292fea3ca161225600abf56a56f48a48668f054488dd5036462890ebcd31d90a` |
| `godot/scripts/material_appearance_lut.gd` | `8c82f253390df16a57192e69529d5e8e3f8ba80699295890082c5f1183b6e828` | `c4e7a2b62af8d60e0fe4b1248f54ac558e699e3cd7528daf1c2e43d97f5c4f08` |
| `godot/shaders/material_palette.gdshader` | `ec2587867c5b3d59bd40b17a7acee39169228e65a442ec72fcd36421c11fd460` | `0e88704ac48d67117b6729de5ce113bdd08d3df89fc17d788a22902bf1a935d7` |
| `materials/catalogue/catalogue.json` | `6bae66ae6f051d26476caf64fef4018ea51ff6d6d3c477dd947fe7adb958be6d` | `24fb5a04c2499dd25695521e2962d811798b42225be943827f6f7080afe3b4f6` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `d097204545a770a4e572205ded8c9a95d9074d1e7322c6f6184891215df03a45` | `01d1ba4c3dcc80ed50c372ee8dfe0c3d33be5aeeb19139283901f62296adaa68` |
| `native/include/cybersand/material.hpp` | `b5515365e76e79101ad17fbfbd9077ad6f449c7acf157f03c90b6ecef1890acf` | `0c58372b33315b97b0f837b2cc4b16b5037c5c3ad5ec12a9b1866b71207f3f62` |
| `native/include/cybersand/material_appearance.hpp` | `77cc09e4532f8cb7c585a8dd2e5ffc7fd8f25a047cbc1053f862f933cdb11bd8` | `dbddeb399d78181eb088494942d12b959fe5f0560aa3e07fe85ab4fd4fb9ea5d` |
| `native/include/cybersand/material_capabilities.hpp` | `69006d5153acd29eb490e9a22a3a811f5df3e8dc202bd24e1d4811ada51a6e08` | `3e6916df5f338820fbc484f459bc22642cb9cda47103297a1b4ea0bcd80c64b9` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `1fd06d7ee863db3c3b84ad87a06e6389a6f7cb6a3da6ebe6df482a2b8ee5a36f` | `6ae17ffb61b0fe8cc4d99a2b90e16194b01da1d127f039fedca3cc5bbb0603b4` |
| `native/src/world.cpp` | `8eac921be42265764dc8950633e7cd8205ca5d0217da4157cd1ab6badc9f62a3` | `52e4ec181c09c723a1ade719d7eb12b3327a1c94a751ed608c02f46b4bf1a2b2` |
| `native/src/world_base_kernels.inc` | `0da7ee5431e386960914215ca0db691a0b65ec9d56f47171b60dfe0fe92f4944` | `885204f0df571afc98f028f74f337685cc8267bed792532c50eb46e3c18cee5f` |
| `native/src/world_compound_kernels.inc` | `04839157bc2596fe6242690877ae9fd95e176bbff83536dcd7dbdf24c4c02ad6` | `8a169e3c56385b81791c560c8155fa7faefc45e256df89c3b2943ec30aa4867f` |
| `native/src/world_expansion_kernels.inc` | `5068d71e01bfaba80136b0fad25c0b65ebd6df9d556ede0bb7c60dd352758fe6` | `e8f05da7c78b4e3badb44e068f26461f7e2d55d312432684c701c530a79c6c5b` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `988d97eee835b4717e73917b072160b343a8c79b23877415e6fd9b0d534d8db8` | `854052c3491a68975a7cf932dfea265e80dae1c08f415ff09379a5d910dc9620` |
| `tools/material_catalogue/compiler.py` | `2cc600f72d04e991056060b120e473f82e7bf3f5297f8d02e327e7d4177a00b1` | `f313cf6464b3a606010c3a00dc3fb61d6cd804208e8cee829af0146d70d80cc2` |
| `tools/material_catalogue/native_capabilities.py` | `68cff7c8911055d957d6fa8f7029ea077acdfe701cdcc375638e26712c1bee25` | `15755844228d7c724398b45288526448bf1646d1b977d1b3803381ad9b49ab45` |
