---
status: Current
authority: Historical
scope: Reviewed material identity and source only
---

# MATERIAL-DISTRICT-27 source transition — 2026-12-27

The One Workbench source `c0ed236f13f2a3c8a82919b768d1503ab98529d8` retains the
[resting Water checkpoint](2026-12-26-resting-water-26-source-transition.md)
`115f0d78a57780ea04aae047dae4d7e9b70b8385`. This transition binds
`d45fac6f61da1d3a2acc720bb920fcbb5503ddd3` (tree
`4d70a2d6df233bbe7c3fb8af0406de68aabafa13`) over that prerequisite.
The earlier gates run against their own files from Git.

## Identity and compatibility

22 of 56 protected inputs change. All 235 existing descriptor rows, aliases, the
reserved ID 10, 8-byte cells, capabilities, kernels and pair table stay intact.
ID 235 is Alloy Filings, a dense granular material. IDs 236 and 237 are Trellis
Bud and Latch Relay, hard surfaces using the existing Expansion kernel. The
condition byte now carries the cooling stage of Lava and the parent stock
of Rust, Ash and Cullet. Crumbled Stone projects its stock when B is 2 and A exceeds 2.
Dust keeps its absorption state. Filings project A. Relay combines the two registers into a visible trip
state and Bud projects B. Authoring finishes remain independent of simulation identity.

The cumulative liquid policy binds a new catalogue digest. The liquid roster
and solvers stay unchanged. Frozen checkpoint vectors and the old palette
prefix remain comparison controls. Saved levels keep their material IDs.
A policy-bound physical snapshot from an older binary is a separate contract.

Read [reaction quality](../operations/reaction-quality.md) for the behavior
and tested limits. The pins below identify bytes only.

## Changed inputs

| Protected input | Predecessor LF SHA-256 | Admitted LF SHA-256 |
| --- | --- | --- |
| `docs/reference/liquid-policy-wire-vectors.json` | `ae1da2ce9a532b4ed49ee6ff87a9a1f8cae0d5880e647e82a34595ddc03ce22a` | `dc6b5573c387d75c2499c8fc83664daa40a51fa1361d13eec26523a7818532a3` |
| `docs/reference/liquid-solver-capability-matrix.json` | `bf50d2cbe39d0ff76fb392242848b2dc13072e8d62e78a5cdb4c968ac0707e7c` | `f3aa588221433ce7999824047ce75a61e417a06ec351c17a8844c7ad2ac85225` |
| `godot/scripts/cell_world.gd` | `a2dfe0f0dc813421ac6868b9e8390d80c5121c8d81e446ab26d1f667e35f2343` | `f0f2c9ce888874df09d1df3d09c0563783131cd1d9e36ab7a0e7570517ff226f` |
| `godot/scripts/interaction_policy.gd` | `6448ce26bad0d2312970be06a4a2a3d952ae23ba7a9e62a4e04dee6309da9e4e` | `aa8593a15e8226ccfd6255f5026bb85499cd59b714794cac6036a2893aa50fa1` |
| `godot/scripts/material_appearance_lut.gd` | `5fdb40b8ee37163ca143b0cf39ccbe5596cedde9e0cf152e1f7392a62f3bce9a` | `18fa1c9cc1d59c8e382eb6bcb23c5bbffb8522ef922e939af287d32e5eb9d3cc` |
| `godot/scripts/material_finish.gd` | `37a7997144e2ab75879351a10c2dbe5f7640931928e0a2eb22146a12968ecce9` | `cbc1f2208d06e128bedbe26863757f90ef10b0d0957a51328b5d7dc35901a7d9` |
| `godot/shaders/material_palette.gdshader` | `a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63` | `1532068688ffbfa7a63a4d36eaac12db8a41a337d335f5f27b58806bafa38e95` |
| `materials/catalogue/catalogue.json` | `06336fdcbc8d25d442e07cfab4c24566ae84b077cc69c4cfb23014a960dbb1b9` | `a73c6643456f7a4581f6d13fa39c14ea2aaa153264ad3385b80703a6ae54feae` |
| `native/include/cybersand/liquid_policy_catalogue.hpp` | `8c97056a0aea1a3358c56448d47ec0f358b88112cc1d93a4448ef488b82da730` | `a554bf288d022e2ad81b696c50924f55afaece729ad1ae4ace5c24b0c56319df` |
| `native/include/cybersand/material.hpp` | `9898e4082df0194ac9ba9552b42f9b40bca041273c334eeac60272240ba9e322` | `de65278aaed8b6849388f272b2768b8e77b0298af0da08efc83751b4c78da422` |
| `native/include/cybersand/material_appearance.hpp` | `2b1b0d9b6810e2175afc426a4d95e230ed682c92561233072cd97f04387d20c2` | `eed7639cd0389a3925afcecb44c76647351eb97ffb1f1770000c05053c9d705d` |
| `native/include/cybersand/material_capabilities.hpp` | `d67d295c61795731a852c3e994b66cfdbbf9ae886d316953b2eb38042363dd22` | `6c313b66397318c6e7f128fabc961aad8432f374d4ac69bc8d9a55d8d20ec3ee` |
| `native/include/cybersand/material_expansion.hpp` | `4d226c2e2d886592b709ca38373d31bd8d3079a2af16bc90a27b5fb7eb95f10c` | `28dd68e10b8db58440b5c1e8387274de11d22352a7155c3c2ad0d16ea0540d8d` |
| `native/include/cybersand/material_finish.hpp` | `636ce971b935c34e88903b9de726f983332fd7249f5524eab46d2e30e12478e3` | `8187a61c7ac7d35b25c1dbdc639de1f282645143886031c33b3296f986a3db89` |
| `native/include/cybersand/material_mechanical_compat.hpp` | `0a71452598013b89f4632d5cc984184545b82132220908fa00808a1124606b66` | `e6f6d5e70a8c334fb7e95b1cfdfca9f41ae438ab543d6f88047992766d3e9429` |
| `native/src/material_renaissance_exotic.inc` | `ce472c30b51fa0b0c0de031b4532e0a5240c662ef557cee786da8600689e61ef` | `d690299e6cd60115ca3eb5e4b8eb7467e71ad4b0f0ebeab93f7d0a2a580c1077` |
| `native/src/world.cpp` | `91666346cf903f1fc5c9c1958e6c92a670bdc63b2210b9420f523aa912f9ad1e` | `5b01668c89cb0c84862d467e5b4238c8ab48a249530742cc2fa143f08be84578` |
| `native/src/world_base_kernels.inc` | `2fedfe1fee53eff676ee01b4fc1c51450d0659d2b8cf3e105ad99c163930520a` | `46bee7fc71aa3830ea8089ced6f5e6b65541a0d2f1d3050a523df060b5c888dd` |
| `native/src/world_expansion_kernels.inc` | `20e5dca121f87cc2e8b14c2e71e03532f46bf346b39e0b1ad6b70f16ff1a11a7` | `93108af573b0adf8828d8eb22aac8e74a09db7652706fe4a9852ad0c8aa0355a` |
| `native/src/world_living_kernels.inc` | `be44a30c93ce89813d1f14624d9ff3267fd1e08904ed0762f4f8e646bcc841ea` | `a264a46eb311e172710f26a068aec43ddebf83486a7a5b63efb639943158a70d` |
| `native/tests/test_material_mechanical_descriptor.cpp` | `5737a385101d1648b4e48b9c0f4277ec0269226310c7d986b35c010c2561c8d7` | `8070899404d416b1ec41b057cb99a54003ec5bd8a2dad27e0b30bfb73e3919d9` |
| `tools/material_catalogue/compiler.py` | `b74b5a069af17a0f8634c487142ffa5252f76e03f4d1be2817a6b8d5c4fc6480` | `2c38c018a56de24216449ecee2f87922b00c4d2c8a39997142776687c68e4de0` |
