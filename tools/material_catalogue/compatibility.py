#!/usr/bin/env python3
"""Read-only #353-A guards for the immutable legacy consumers.

This is a compatibility checkpoint, not a migration or a generic GDScript
interpreter. The retained source commit independently authenticates the lock.
Source changes need an explicitly reviewed new checkpoint; there is deliberately
no --accept, --refresh or automatic baseline update mode. A reviewed edit to one
protected consumer is admitted only by a code-pinned REVIEWED_TRANSITIONS entry,
authenticated against retained Git history; the lock itself never changes.
"""
from __future__ import annotations

import argparse
import contextlib
import contextvars
import copy
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASELINE = "0fd4af5987e77db4da3e37c757cf2c0917ae9e15"
LOCK = Path("materials/catalogue/compatibility-lock.json")
CATALOGUE_SOURCES = (
    "native/include/cybersand/material.hpp",
    "native/include/cybersand/interaction_rules.hpp",
)
# Lock narrowly identified legacy owners, not every unrelated source file.
LEGACY_SOURCE_ROLES = {
    "native/include/cybersand/material.hpp": "stable IDs and descriptor bytes",
    "native/include/cybersand/interaction_rules.hpp": "reaction, family and ordinal identity",
    "native/include/cybersand/material_rules.hpp": "material query interface",
    "native/src/material_rules.cpp": "capability and pair-query semantics",
    "native/include/cybersand/material_appearance.hpp": "visual state projection",
    "native/include/cybersand/precision_storage.hpp": "Cell layout and state widths",
    "native/include/cybersand/quantity_ledger.hpp": "quantity schema and positional slots",
    "native/src/world_quantity.inc": "quantity codec, endpoints and specialized ordinal mapping",
    "native/src/world.cpp": "legacy movement, chemistry, thermal and scheduling authority",
    "native/src/world_pressure.inc": "policy admission, physical hash and CYPS restoration",
    "native/src/world_inertial.inc": "IN sidecar and state authority",
    "native/include/cybersand/transport_policy.hpp": "transport v1 dimensions and wire contract",
    "native/include/cybersand/liquid_solver_policy.hpp": "native stale-identity refusal",
    "native/include/cybersand/liquid_policy_catalogue.hpp": "generated native policy identities",
    "native/include/cybersand/water_experiment_policy.hpp": "Water quantity defaults and bounds",
    "godot/scripts/cell_world.gd": "fallback identity, capabilities and separate physics",
    "godot/scripts/interaction_policy.gd": "fallback granular support",
    "godot/scripts/material_appearance_lut.gd": "palette bytes and Godot appearance calculations",
    "godot/scripts/transport_profiles.gd": "transport ownership, precedence and validation",
    "godot/shaders/material_palette.gdshader": "hand-coded appearance programme",
    "tools/lcb/derive_capability_matrix.py": "literal-source parser contract",
    "tools/lcb/policy_contract.py": "catalogue, capability and policy digest contract",
    "tools/lcb/native_policy_artifacts.py": "existing native identity generator",
    "docs/reference/liquid-solver-capability-matrix.json": "capability identity bytes",
    "docs/reference/liquid-policy-wire-vectors.json": "retained policy wire oracle",
    "docs/reference/water-normalization-vectors.json": "retained normalization oracle",
    "docs/reference/liquid-run-receipt-vectors.json": "retained receipt oracle",
}
# The immutable #353-A lock continues to describe exactly its original 27
# sources. The successor closes additional material laws for source custody
# (including Materials Lab), without pretending they existed at BASELINE.
SOURCE_ROLES = {
    **LEGACY_SOURCE_ROLES,
    "native/src/material_renaissance_exotic.inc": "bounded Renaissance chemistry and programmable material laws",
    "native/src/world_living_kernels.inc": "bounded living-material growth, energy and lifecycle laws",
    "native/include/cybersand/material_audition.hpp": "live material profile validation and effective viscosity admission",
}
# Files whose bytes are a retained identity: the inputs of the catalogue digest,
# capability digest and fallback facts, plus the policy identity generators,
# digest contract and retained oracles. Changing one is a cutover or identity
# transition, never a reviewed per-file transition.
IDENTITY_INPUTS = frozenset((
    *CATALOGUE_SOURCES,
    "docs/reference/liquid-solver-capability-matrix.json",
    "godot/scripts/cell_world.gd",
    "godot/scripts/interaction_policy.gd",
    "godot/scripts/material_appearance_lut.gd",
    "native/include/cybersand/liquid_policy_catalogue.hpp",
    "tools/lcb/policy_contract.py",
    "tools/lcb/native_policy_artifacts.py",
    "docs/reference/liquid-policy-wire-vectors.json",
    "docs/reference/water-normalization-vectors.json",
    "docs/reference/liquid-run-receipt-vectors.json",
))
TRANSITION_FIELDS = frozenset(("path", "from_lf_sha256", "to_lf_sha256", "source_commit",
                               "record", "issue", "pr"))
# #353-B authenticates this generated route separately from the frozen lock.
# The entry is completed only after the source commit and native proof exist.
NATIVE_CAPABILITY_ROUTE: dict | None = {'source_commit': 'b432d52d0d9acaa22f93eeb8d1fad48c64b4c087',
 'inputs_lf_sha256': {'materials/catalogue/catalogue.json': '3a5250a07912dc9530172cb2fccecd526606e242209d666cb2da202e1cfc9f14',
                      'tools/material_catalogue/compiler.py': '81a0658655574ee5e65ecc144db9750b9128380595d51af70c2b04d0a209a098',
                      'tools/material_catalogue/native_capabilities.py': 'a72f20047ac1619d0149ee3da29e97477c53815f79d79f6b2981542c8ae7e2d5',
                      'native/include/cybersand/material_capabilities.hpp': '564c15e56a7bbed737d5a495e24d311e3522bd57bcdff9a2d2752500532492c8'},
 'consumer_lf_sha256': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
 'record': 'docs/audits/2026-11-11-material-native-capability-cutover.md',
 'issue': 353,
 'pr': 563}
NATIVE_CAPABILITY_INPUTS = frozenset((
    "materials/catalogue/catalogue.json",
    "tools/material_catalogue/compiler.py",
    "tools/material_catalogue/native_capabilities.py",
    "native/include/cybersand/material_capabilities.hpp",
))
NATIVE_CAPABILITY_CONSUMER = "native/src/material_rules.cpp"
NATIVE_CAPABILITY_HEADER = "native/include/cybersand/material_capabilities.hpp"
# #807 is an explicit append-only identity successor, not a rewrite of #353-A
# or a per-file exception to IDENTITY_INPUTS. Complete this code-pinned record
# only after the integrated source commit exists. None deliberately fails
# closed for schema 2, including coherent authored/generated edits.
RENAISSANCE_PREDECESSOR = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
RENAISSANCE_NAMES = tuple("""
fuel-gas flammable-vapour ash resin cured-resin aerogel conductive-granules
nano-feed nano-waste nano-seed morph-gel branchite repair-gel scar-tissue
synaptech pulse-cell inhibitor-cell grey-goo
branch-vine tide-kelp shore-creeper bloom-climber lumen-coral mycelium
living-spore nibblebyte bloomboing lanternsnail coilviper
""".split())
RENAISSANCE_INPUTS = frozenset((*SOURCE_ROLES, *NATIVE_CAPABILITY_INPUTS))
CATALOGUE_SUCCESSOR: dict | None = {'disposition': 'Draft/HOLD',
 'inputs_lf_sha256': {'docs/reference/liquid-policy-wire-vectors.json': '31857225f30a99bb886c267fd62731dde55477f65038bbd1120e71f17a168d1b',
                      'docs/reference/liquid-run-receipt-vectors.json': '5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8',
                      'docs/reference/liquid-solver-capability-matrix.json': '77fa9b7ae98176d73da11a2ee0d699ff0172be43fd3a2a601adff32853fba4b4',
                      'docs/reference/water-normalization-vectors.json': 'ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17',
                      'godot/scripts/cell_world.gd': '3dfa2a4a466812f3c1e0296b4a4638aaecd78580ba9ad62d27ed3de064bf1ebd',
                      'godot/scripts/interaction_policy.gd': 'ba4acd7587b044ca412caaa75c740a6487f59ed6cae09c4d9d271a7342d06742',
                      'godot/scripts/material_appearance_lut.gd': 'e7ddc61d278f9a59df34e0dcdd4c439ae809c1c79b15dbf1f048f238ba08028e',
                      'godot/scripts/transport_profiles.gd': 'ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21',
                      'godot/shaders/material_palette.gdshader': 'ed1df9f96115193291b42d31e175f76ea25aecd20dc4b6b36bc515d5dbb2eb1b',
                      'materials/catalogue/catalogue.json': '00eb6d443280f36e1dab08c8113bef1a7651f847f7ec2cd4c60ab76b86c8659d',
                      'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5',
                      'native/include/cybersand/liquid_policy_catalogue.hpp': 'cf47e660e121275c2e37d709a0c0ecfa5a82292fada25a05ce79c3b3cf568757',
                      'native/include/cybersand/liquid_solver_policy.hpp': 'c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e',
                      'native/include/cybersand/material.hpp': 'a4b6a985894d54806cf4354eadbb410dfe8c2abbe7188d961d3764e93f7c00f5',
                      'native/include/cybersand/material_appearance.hpp': '4cfb8becc41b283b3bf33e5d200a0eb60736c8e5e30ab89290bbbcbb26492ab9',
                      'native/include/cybersand/material_audition.hpp': 'b78f19ea58bc99cf4902f1d67326cac654e045a999d37433e9ddc2f96ba1bbcb',
                      'native/include/cybersand/material_capabilities.hpp': '3ad4ad756373ca7fbca8533c3aea94f1b693e05e818c6891c5d957e9801c3948',
                      'native/include/cybersand/material_rules.hpp': '175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362',
                      'native/include/cybersand/precision_storage.hpp': '7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266',
                      'native/include/cybersand/quantity_ledger.hpp': 'd8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79',
                      'native/include/cybersand/transport_policy.hpp': '5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29',
                      'native/include/cybersand/water_experiment_policy.hpp': '60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf',
                      'native/src/material_renaissance_exotic.inc': 'ab99cdc968bce6c446d91a231c0c8dde316689e21c45b01bbe1f15d8a76ab498',
                      'native/src/material_rules.cpp': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
                      'native/src/world.cpp': 'a60a17cac3e77a50fd6414707e2d02d07dd8d6966ef6fa7fcd98bd734b4189f4',
                      'native/src/world_inertial.inc': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
                      'native/src/world_living_kernels.inc': '1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a',
                      'native/src/world_pressure.inc': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817',
                      'native/src/world_quantity.inc': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
                      'tools/lcb/derive_capability_matrix.py': '8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea',
                      'tools/lcb/native_policy_artifacts.py': '1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230',
                      'tools/lcb/policy_contract.py': '8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98',
                      'tools/material_catalogue/compiler.py': '6abf04fdb0db4a28afbb07eff5188b71d1ac686650c1cb8354078e564ce5994a',
                      'tools/material_catalogue/native_capabilities.py': '4f7f475a87c59d14611c51b903bd430f1cd5951613c9cf5e7acd255db19badb5'},
 'issue': 807,
 'predecessor_commit': '2e8d81dd9510657e537e52a6e9e493e9576bf89c',
 'record': 'docs/audits/2026-11-30-material-renaissance-source-transition.md',
 'source_commit': '6daaf1f3b9680778d0af2f5fff8c25318d6a2a96'}
# MATERIAL-RENAISSANCE-002 is a separate exact successor. The original #807
# checkpoint above remains unchanged and is reauthenticated from retained
# history before the schema-3 source can be admitted. A pending pin fails closed.
LABORATORY_PREDECESSOR = "b9f3e0f579a63b286a9cbf77968578debb0988c0"
LABORATORY_NAMES = ("crystal-solution", "wick-fibre", "reactive-foam",
                    "edge-weaver", "memory-mesh", "nutrient-vein")
LABORATORY_SOURCE_ROLES = {
    **SOURCE_ROLES,
    "native/src/material_renaissance002_artistic.inc": "bounded crystallisation, capillary and foam laws",
    "native/src/material_renaissance002_living.inc": "bounded construction, memory and resource-transport laws",
}
LABORATORY_INPUTS = frozenset((*LABORATORY_SOURCE_ROLES, *NATIVE_CAPABILITY_INPUTS))
LABORATORY_SUCCESSOR: dict | None = {'disposition': 'Draft/HOLD',
 'inputs_lf_sha256': {'docs/reference/liquid-policy-wire-vectors.json': '7d5b5a9e4b70f2055f5215d3ee4b71e81f7132305c197decf64695637cdf02e7',
                      'docs/reference/liquid-run-receipt-vectors.json': '5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8',
                      'docs/reference/liquid-solver-capability-matrix.json': 'ebd4657b54f42f56b8a25da6c6da6b53644ebb161583a53dc1100057b5ca8e58',
                      'docs/reference/water-normalization-vectors.json': 'ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17',
                      'godot/scripts/cell_world.gd': '6bf28975e83385f9e7ae1b4b73614127100e8f8c0b34f6343b5bd34bd890843c',
                      'godot/scripts/interaction_policy.gd': '7f5da5e4f7f850c6899d1208a7d4d4ac1b53aa8fe63703970b6c2cbb3ee9bd47',
                      'godot/scripts/material_appearance_lut.gd': 'a3264e2051a120081f92e107f5b5664a4c63e0b9c96324106afa5ed974407086',
                      'godot/scripts/transport_profiles.gd': 'ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21',
                      'godot/shaders/material_palette.gdshader': '19f2bcfd16bb208d732564125fdc2a0e511422624c90994d90cf8e09b8a24f31',
                      'materials/catalogue/catalogue.json': 'cb382be618318356005381103f3837b347b661beb62c3bf8471a132289df3e06',
                      'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5',
                      'native/include/cybersand/liquid_policy_catalogue.hpp': '049d552a429f2527a45cfafe56a70144783b127d297ec2916887a3c462ddd1c8',
                      'native/include/cybersand/liquid_solver_policy.hpp': 'c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e',
                      'native/include/cybersand/material.hpp': '58f073bc0d4c654c7e9945002534720086090f0ac48f4cb7cfa6473ffe873fd4',
                      'native/include/cybersand/material_appearance.hpp': 'ce3a3e16e542f0b1c6ef8b513eb7a6e29d024860030130fbc61f57288997b840',
                      'native/include/cybersand/material_audition.hpp': '5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3',
                      'native/include/cybersand/material_capabilities.hpp': '3bab341441a7c492700ba23cff3c9cebfb99765cba56418b790893d3580c5760',
                      'native/include/cybersand/material_rules.hpp': '175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362',
                      'native/include/cybersand/precision_storage.hpp': '7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266',
                      'native/include/cybersand/quantity_ledger.hpp': 'd8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79',
                      'native/include/cybersand/transport_policy.hpp': '5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29',
                      'native/include/cybersand/water_experiment_policy.hpp': '60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf',
                      'native/src/material_renaissance002_artistic.inc': '62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a',
                      'native/src/material_renaissance002_living.inc': 'a5d057be069d25e5659dd85ff5bac18e3234d980739bca64bf366704a6666f85',
                      'native/src/material_renaissance_exotic.inc': '2b487d4e9ead80329773b452f09ef1d4b154a43d002fc3e614bcaeaa9ede1ac8',
                      'native/src/material_rules.cpp': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
                      'native/src/world.cpp': '0558839ec26abf4b26bba77c5a32563ac0bc7bc66107601a7b09383f850971a4',
                      'native/src/world_inertial.inc': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
                      'native/src/world_living_kernels.inc': '1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a',
                      'native/src/world_pressure.inc': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817',
                      'native/src/world_quantity.inc': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
                      'tools/lcb/derive_capability_matrix.py': '8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea',
                      'tools/lcb/native_policy_artifacts.py': '1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230',
                      'tools/lcb/policy_contract.py': '8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98',
                      'tools/material_catalogue/compiler.py': 'e6c32670a45182f65af2e2a6bef5ef897f9331f74061cf34a524128b255d4862',
                      'tools/material_catalogue/native_capabilities.py': 'e8ef9784c2c52958e1e6b5e6bcf36c306774af3c501e021643d2be05606813a5'},
 'mission': 'MATERIAL-RENAISSANCE-002',
 'predecessor_commit': 'b9f3e0f579a63b286a9cbf77968578debb0988c0',
 'record': 'docs/audits/2026-12-01-material-renaissance002-capability-fallback-correction.md',
 'source_commit': '31d704d494ff0d777bda25e210c0cec2d2749467'}

# MEGAFLORA-001 is a third explicit, append-only successor. Both earlier
# admission routes execute unchanged against their exact retained source views.
# A source checkpoint is filled only after the integrated source is published;
# pending closure deliberately refuses schema4, including coherent source edits.
MEGAFLORA_PREDECESSOR = "f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4"
MEGAFLORA_NAMES = (
    "broad-oak", "spire-tree", "blue-conifer", "drywood-tree", "mangrove-tree", "lattice-tree",
    "meadow-grass", "marsh-reed", "bramble-shrub", "climbing-vine", "carpet-moss", "giant-kelp",
    "floating-fern", "myco-network", "tower-fungus", "fan-coral", "prism-flora", "weave-flora",
    "lantern-bloom",
)
MEGAFLORA_HARD_IDS = frozenset((167, 168, 169, 170, 171, 172, 175, 176, 181, 182, 183, 184))
MEGAFLORA_SOURCE_ROLES = {
    **LABORATORY_SOURCE_ROLES,
    "native/include/cybersand/megaflora.hpp": "compact cellular morphology and resource contract",
    "native/include/cybersand/megaflora_woody.hpp": "bounded woody morphology plans",
    "native/include/cybersand/megaflora_colonies.hpp": "bounded landscape colony morphology plans",
    "native/include/cybersand/megaflora_fungal.hpp": "bounded fungal and alien morphology plans",
    "native/src/world_megaflora.inc": "local resource, support, damage and growth authority",
}
MEGAFLORA_INPUTS = frozenset((*MEGAFLORA_SOURCE_ROLES, *NATIVE_CAPABILITY_INPUTS))
MEGAFLORA_SUCCESSOR: dict | None = {'disposition': 'Draft/HOLD',
 'inputs_lf_sha256': {'docs/reference/liquid-policy-wire-vectors.json': '8cd4582fa9a2f36838cc3ffdeba8fb8dd449b0bf125d50b5b941e87095042e4a',
                      'docs/reference/liquid-run-receipt-vectors.json': '5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8',
                      'docs/reference/liquid-solver-capability-matrix.json': '4982f8058cc36b18d20ce55b7c39da904c392e87af35c6c8ec55f8533fc8ab89',
                      'docs/reference/water-normalization-vectors.json': 'ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17',
                      'godot/scripts/cell_world.gd': '930673e6f89d994ed6d1e1700384866278c64912f106bcf254c75aba6cfd7fdc',
                      'godot/scripts/interaction_policy.gd': '7f5da5e4f7f850c6899d1208a7d4d4ac1b53aa8fe63703970b6c2cbb3ee9bd47',
                      'godot/scripts/material_appearance_lut.gd': '8041dfc96051b683c511a04e7f7c483220e08bc113f19d923a1b428639cda2c2',
                      'godot/scripts/transport_profiles.gd': 'ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21',
                      'godot/shaders/material_palette.gdshader': '94609ee65d43013daac1e2fdee7112c2c36fafb706c6d8cdba615eed76a76fd0',
                      'materials/catalogue/catalogue.json': '061841b962bc01b2c454014f678c1975bf6d18e92da254d901377ba038744c4c',
                      'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5',
                      'native/include/cybersand/liquid_policy_catalogue.hpp': '3c40a44516e4edb890d5df9aa2a6fe7cde40ceb02fc41ee5b261ef16e4591e48',
                      'native/include/cybersand/liquid_solver_policy.hpp': 'c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e',
                      'native/include/cybersand/material.hpp': '5f0de8fa930ff70fc5fd8bf80c35156b23657ae4ba5fd123e2e90f61e53b24f3',
                      'native/include/cybersand/material_appearance.hpp': 'e5c3da57b36e51a97c23324d549a0c0cef5f66ec1306db31d6e8e2c7ae3df697',
                      'native/include/cybersand/material_audition.hpp': '5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3',
                      'native/include/cybersand/material_capabilities.hpp': 'd08f9d3da90bd2e9dbf903ee6409264aa3bad0f4d2ffdcd89587541be5e3aef4',
                      'native/include/cybersand/material_rules.hpp': '175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362',
                      'native/include/cybersand/megaflora.hpp': '2e6ead9d3e929c9b68c72321af65fd7e8a26d397d912c68f11ea4e8d523dad33',
                      'native/include/cybersand/megaflora_colonies.hpp': 'ed561c221bbeb0773adf618333620b81b61c6fdea5463887074ce8971fc99153',
                      'native/include/cybersand/megaflora_fungal.hpp': '67d751363274e44e67df482e9ca396613139b503c783b1dc2005ec3d1e1b87a0',
                      'native/include/cybersand/megaflora_woody.hpp': 'cbd186948d80dcaaf694792123685a07fe53d3b89543d2595b92f5fd3038568b',
                      'native/include/cybersand/precision_storage.hpp': '7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266',
                      'native/include/cybersand/quantity_ledger.hpp': 'd8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79',
                      'native/include/cybersand/transport_policy.hpp': '5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29',
                      'native/include/cybersand/water_experiment_policy.hpp': '60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf',
                      'native/src/material_renaissance002_artistic.inc': '62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a',
                      'native/src/material_renaissance002_living.inc': 'a5d057be069d25e5659dd85ff5bac18e3234d980739bca64bf366704a6666f85',
                      'native/src/material_renaissance_exotic.inc': '2b487d4e9ead80329773b452f09ef1d4b154a43d002fc3e614bcaeaa9ede1ac8',
                      'native/src/material_rules.cpp': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
                      'native/src/world.cpp': '8852947a8894a3df5c09807229a45bdf03e7d2c6ee46bee33641c6538c1cdcb6',
                      'native/src/world_inertial.inc': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
                      'native/src/world_living_kernels.inc': '1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a',
                      'native/src/world_megaflora.inc': '1507b42b0895e0e016a3553f2f2457a4da89112d819b0e054f9c4e2823f07a1d',
                      'native/src/world_pressure.inc': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817',
                      'native/src/world_quantity.inc': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
                      'tools/lcb/derive_capability_matrix.py': '8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea',
                      'tools/lcb/native_policy_artifacts.py': '1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230',
                      'tools/lcb/policy_contract.py': '8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98',
                      'tools/material_catalogue/compiler.py': '8b4763eac3cc8d6de1f45a2d965dc3f181b0683ad3dab91201222f11e413d9ba',
                      'tools/material_catalogue/native_capabilities.py': '18d4853268653a6fb5cb1e86e275c5e1276c0bd34ca9677bd7aeb8076bbefdaf'},
 'mission': 'MEGAFLORA-001',
 'predecessor_commit': 'f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4',
 'record': 'docs/audits/2026-12-01-megaflora-001-catalogue-transition.md',
 'source_commit': '3fe916bd53f6bb1dd14254d8f9583be878498e06'}

# Git variables that would redirect `git -C <repository>` to another repository
# or index (they are exported inside hooks and `git rebase -x`).
GIT_LOCATION_VARIABLES = frozenset(("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
                                    "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES",
                                    "GIT_NAMESPACE"))
# Owner-approved reviewed per-file transitions, in order. This is code, not lock
# data, so editing the lock alone can never admit one. Each step moves one
# protected, non-identity consumer from the hash it is currently admitted at (its
# baseline lock entry, or the previous step for that path) to the LF bytes of
# `path` at `source_commit`. That commit must descend from BASELINE (or from the
# previous step's commit) and stay reachable from HEAD, so a PR adding an entry
# must merge with a merge commit, not a squash or rebase. `record` is a Markdown
# record under docs/audits/, committed at HEAD, naming the path, both hashes and
# the commit. Working bytes must equal the final target after LF normalization; a
# further edit needs its own reviewed step. The table starts empty; each reviewed
# PR adds its own entry together with its source change.
REVIEWED_TRANSITIONS: tuple[dict, ...] = ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'c8cb11512e935d05e099d8f155c1659473a7f61aa301e2e4900e55bdcfe4024b',
  'to_lf_sha256': 'd766e808e88287f3f9ef1b833d790106e56eb512654a350716c8573beb30a874',
  'source_commit': 'e5416b81bebf7ce79ac9894f7f9edf88f63b58da',
  'record': 'docs/audits/2026-11-04-lcb201-world-pressure-transition.md',
  'issue': 201,
  'pr': 382},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'b7a129f44eccc7c33dbd2f0d84802ab096140dcaa9b5b3a83d45dd3bf85fbad1',
  'to_lf_sha256': 'a47955f79ed5fbc8bc0ca8e2892ed4eb0ddbd728b841bc08ccee14a4c239e4a7',
  'source_commit': '1ca90de5181953f9ebd95ef19c920d8dee7e17e2',
  'record': 'docs/audits/2026-11-04-workbench394-material-source-transition.md',
  'issue': 391,
  'pr': 394},
 {'path': 'native/src/world_inertial.inc',
  'from_lf_sha256': 'f9e891dafa9c61e76460b5b3a720e3e522e7b63c381e81539e5e508b2719a0dd',
  'to_lf_sha256': '8a5d3680e96ca47a3f496be5a8b953084d2c6d2e0bd723c3214b87bdbc3580b5',
  'source_commit': '1ca90de5181953f9ebd95ef19c920d8dee7e17e2',
  'record': 'docs/audits/2026-11-04-workbench394-material-source-transition.md',
  'issue': 391,
  'pr': 394},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'd766e808e88287f3f9ef1b833d790106e56eb512654a350716c8573beb30a874',
  'to_lf_sha256': '9977b8c49bfb523acf2f0abcedfc6cc99e2348c60e2bbbfeb29d1fc53738c1a8',
  'source_commit': 'd04fe009c2d5ab45f49a1d02cd36bb377f5d9873',
  'record': 'docs/audits/2026-11-04-workbench394-ready-validation.md',
  'issue': 391,
  'pr': 394},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '9977b8c49bfb523acf2f0abcedfc6cc99e2348c60e2bbbfeb29d1fc53738c1a8',
  'to_lf_sha256': '7b28bf216bf70af7059267cae31117f1f01e88d0e5f276f61d67280ab5c6d2e5',
  'source_commit': 'acce570e667c7e2cc3ef83ab451e7dff262006a9',
  'record': 'docs/audits/2026-11-04-workbench394-ready-validation.md',
  'issue': 391,
  'pr': 394},
 {'path': 'native/include/cybersand/quantity_ledger.hpp',
  'from_lf_sha256': '4345032e718b601a33ac3ffb69a456cd91bcf05ee3ab503650dcb7c06a59c6ad',
  'to_lf_sha256': 'd8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79',
  'source_commit': '30419bdac24902b47bab3756d3116008bec8f0ca',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_quantity.inc',
  'from_lf_sha256': '627936a33c9ed58b6841f04466bf83aefe83b451ceb0da22baa19269ed5ef074',
  'to_lf_sha256': 'd9e6835d092193e4976c728d90121c6dee4b421337e056b5fc3c74975491af6e',
  'source_commit': '30419bdac24902b47bab3756d3116008bec8f0ca',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'a47955f79ed5fbc8bc0ca8e2892ed4eb0ddbd728b841bc08ccee14a4c239e4a7',
  'to_lf_sha256': '93ab7874e913bf696ffcdb85724d01f860bbd53c160dd9b7ea3f8daf28026b85',
  'source_commit': '30419bdac24902b47bab3756d3116008bec8f0ca',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '7b28bf216bf70af7059267cae31117f1f01e88d0e5f276f61d67280ab5c6d2e5',
  'to_lf_sha256': '21fade10be70387a41438586a3ca88c022af078e5ea11bc016ee20e7a9792573',
  'source_commit': '30419bdac24902b47bab3756d3116008bec8f0ca',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_inertial.inc',
  'from_lf_sha256': '8a5d3680e96ca47a3f496be5a8b953084d2c6d2e0bd723c3214b87bdbc3580b5',
  'to_lf_sha256': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
  'source_commit': '30419bdac24902b47bab3756d3116008bec8f0ca',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '21fade10be70387a41438586a3ca88c022af078e5ea11bc016ee20e7a9792573',
  'to_lf_sha256': '8f7649cda6561eb6d44ebca5b11cfeec41210105bf7e0d20435ede4b03077012',
  'source_commit': 'f666a6c6e4a4e5fd4091129df463b59ef79acebd',
  'record': 'docs/audits/2026-11-05-wcx-ballistic-water.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '93ab7874e913bf696ffcdb85724d01f860bbd53c160dd9b7ea3f8daf28026b85',
  'to_lf_sha256': '09685e01cdd7e2bb898f46ce3c9ab97b7427ac34e7568875a3bdfd7866190ac5',
  'source_commit': '6c69ba072f0507a3f6ee5966186fecb5070a45b2',
  'record': 'docs/audits/2026-11-06-workbench-pf-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '8f7649cda6561eb6d44ebca5b11cfeec41210105bf7e0d20435ede4b03077012',
  'to_lf_sha256': 'f89c9d6b6bcb1f4c76e2432ab4bc99ae22c45f0587aea0de33c06b21e13cac27',
  'source_commit': '6c69ba072f0507a3f6ee5966186fecb5070a45b2',
  'record': 'docs/audits/2026-11-06-workbench-pf-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'f89c9d6b6bcb1f4c76e2432ab4bc99ae22c45f0587aea0de33c06b21e13cac27',
  'to_lf_sha256': 'af5bcaf27e4e7bd17d65279aaddb074359db20ff9c06cb5dfabf1a573e02be18',
  'source_commit': 'b4e78e5d425023156f1b8ca4b2ca4e2f81a2505a',
  'record': 'docs/audits/2026-11-06-workbench-pf-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '09685e01cdd7e2bb898f46ce3c9ab97b7427ac34e7568875a3bdfd7866190ac5',
  'to_lf_sha256': 'a69a70332450ed246753457f85fcedfa0e3a36e848486e12c441a059c3574d1e',
  'source_commit': '35c1373ef31c8ed96fd9752eecbc3f129b34c5ba',
  'record': 'docs/audits/2026-11-06-whole-engine-bench.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/material_rules.cpp',
  'from_lf_sha256': '8fd1509bfcef162c5cb6028e9af38c563ad651822b9fcfcc2e79a569d185afa3',
  'to_lf_sha256': '3afda824571842e387b0cac70218ee5f1f96005d07aaaafcf95c146c3eee3254',
  'source_commit': '35c1373ef31c8ed96fd9752eecbc3f129b34c5ba',
  'record': 'docs/audits/2026-11-06-whole-engine-bench.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'a69a70332450ed246753457f85fcedfa0e3a36e848486e12c441a059c3574d1e',
  'to_lf_sha256': '3c90c5887800f75936a3e75c57030dcf4c7809640652ea2fc03f3e6b597ab654',
  'source_commit': '5fbf0a39c43a234fec2c092d52ea43066bf49335',
  'record': 'docs/audits/2026-11-06-stress-canvas.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '3c90c5887800f75936a3e75c57030dcf4c7809640652ea2fc03f3e6b597ab654',
  'to_lf_sha256': '97e605b556c178f6169c1c89fff49041d5640b8fb0f728a6fc3d6c43506f4f00',
  'source_commit': 'fd061dd098d2e4b277141b76ada7f4b340e02e97',
  'record': 'docs/audits/2026-11-06-pf-ballistic-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'af5bcaf27e4e7bd17d65279aaddb074359db20ff9c06cb5dfabf1a573e02be18',
  'to_lf_sha256': '894068b587b17b215c993d0eea5c5f14a8a818d4c1430c246f13bdec66653738',
  'source_commit': 'fd061dd098d2e4b277141b76ada7f4b340e02e97',
  'record': 'docs/audits/2026-11-06-pf-ballistic-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '97e605b556c178f6169c1c89fff49041d5640b8fb0f728a6fc3d6c43506f4f00',
  'to_lf_sha256': '5f510058ae43c8dcf6adc2df62b7fde580d5f509012c8c7a358a54f2a7dc2129',
  'source_commit': '481011090a9a56fb06311144b5bfb26f8f1028a4',
  'record': 'docs/audits/2026-11-06-pf-ballistic-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '5f510058ae43c8dcf6adc2df62b7fde580d5f509012c8c7a358a54f2a7dc2129',
  'to_lf_sha256': '5a9de5e09a8665392677902ab501696aafefb5bbd2d2800e3dc1059b87a6f17d',
  'source_commit': '0b408ae97c061d7263a3322022429aa32a0385a6',
  'record': 'docs/audits/2026-11-06-pf-ballistic-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '894068b587b17b215c993d0eea5c5f14a8a818d4c1430c246f13bdec66653738',
  'to_lf_sha256': '26051b0d10ab10d65db822c993742e0a0bf13711f3bd56158e95d77735737aca',
  'source_commit': 'a2373e12fb87d8d5b28efcc6037316fb6f605a14',
  'record': 'docs/audits/2026-11-06-pf-ballistic-tick-cost.md',
  'issue': 362,
  'pr': 406},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '5a9de5e09a8665392677902ab501696aafefb5bbd2d2800e3dc1059b87a6f17d',
  'to_lf_sha256': 'd743ca60406fc8f220206e005b37996f1d182005b1b86e0ed6591f050608fe1c',
  'source_commit': '51d462537480324a4c11b3bf92f1ecb1882d8685',
  'record': 'docs/audits/2026-11-06-hard-surface-packet-incremental.md',
  'issue': 362,
  'pr': 470},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'd743ca60406fc8f220206e005b37996f1d182005b1b86e0ed6591f050608fe1c',
  'to_lf_sha256': '8bf0cb0058b139c32c030f5bbbc7e7e4555814c601598e1d6c7abecf7397d7fb',
  'source_commit': '9ad76b21854b3e44fc9444f8293d3c36c619746b',
  'record': 'docs/audits/2026-11-06-hard-surface-packet-incremental.md',
  'issue': 362,
  'pr': 470},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '8bf0cb0058b139c32c030f5bbbc7e7e4555814c601598e1d6c7abecf7397d7fb',
  'to_lf_sha256': 'e23935738a1424b6e0009ae935e6f79fdc0d56c4162766061acb0ae2ec3de6ee',
  'source_commit': '484b48f67ba4db68b1b4c73cd63f1a187594523d',
  'record': 'docs/audits/2026-11-07-pf471-world-transition-proposal.md',
  'issue': 492,
  'pr': 471},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'e23935738a1424b6e0009ae935e6f79fdc0d56c4162766061acb0ae2ec3de6ee',
  'to_lf_sha256': '8a40c7dff894a121a234fbd18de6fa21a43c0c5330ccdc9e12b200af14a4f37d',
  'source_commit': '5f107db52a2c002e19f5f8ff284cf8f4ebeeb421',
  'record': 'docs/audits/2026-11-07-pf-c2048-mat-auth-transition.md',
  'issue': 200,
  'pr': 491},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '26051b0d10ab10d65db822c993742e0a0bf13711f3bd56158e95d77735737aca',
  'to_lf_sha256': '71723fa32bbd29aafe93f1a8dd233cece1eec7ed295da81c1e021f635085c17a',
  'source_commit': '5f107db52a2c002e19f5f8ff284cf8f4ebeeb421',
  'record': 'docs/audits/2026-11-07-pf-c2048-mat-auth-transition.md',
  'issue': 200,
  'pr': 491},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '8a40c7dff894a121a234fbd18de6fa21a43c0c5330ccdc9e12b200af14a4f37d',
  'to_lf_sha256': 'b6cedf52e795073630f12f77668a461b6f9c3bb5fe02c64e7b6649bee4a6239a',
  'source_commit': 'e77ca8475bbe5333d1af520e44b400e70ba8570c',
  'record': 'docs/audits/2026-11-07-pr405-current-main-reconciliation.md',
  'issue': 201,
  'pr': 405},
  {'path': 'native/src/world_pressure.inc',
   'from_lf_sha256': '71723fa32bbd29aafe93f1a8dd233cece1eec7ed295da81c1e021f635085c17a',
   'to_lf_sha256': '899ada71b89d30ba063e047bdd5b02346948008f1b7c0bec9fa0f2272e4d86ec',
   'source_commit': 'd8b314deb8164f9641117a13fce286d23340936b',
   'record': 'docs/audits/2026-11-07-pf-gas-c2048-merge-transition.md',
   'issue': 504,
   'pr': 504},
  {'path': 'native/src/world.cpp',
   'from_lf_sha256': 'b6cedf52e795073630f12f77668a461b6f9c3bb5fe02c64e7b6649bee4a6239a',
   'to_lf_sha256': '36f928740f554cde7542bc16e8ef897317ea51f3897af665ff6bb7f9e1ca812b',
   'source_commit': '7a2bab58bfb193b3f10e55bf63cdeec2a17f549f',
   'record': 'docs/audits/2026-11-07-native-copy292-mat-auth-transition.md',
   'issue': 292,
   'pr': 538})

# The #566 native-pixel sampler is retained unchanged in the integrated Workbench.
REVIEWED_TRANSITIONS += ({'path': 'godot/shaders/material_palette.gdshader',
  'from_lf_sha256': 'f686ca416b5b011751ddd5d38a24824742d01cb8d489b46710ee1f1fbb2a09c1',
  'to_lf_sha256': 'b8e5542dae2c36fd6fbef0170a7b537bce5c853fc10920174cefe13dbec78d4f',
  'source_commit': '6a7069cc67167661497c319b4a73e8d381ea2564',
  'record': 'docs/audits/2026-11-20-pubpres-sampler-transition.md',
  'issue': 353,
  'pr': 682},)

REVIEWED_TRANSITIONS += ({
    'path': 'godot/shaders/material_palette.gdshader',
    'from_lf_sha256': 'b8e5542dae2c36fd6fbef0170a7b537bce5c853fc10920174cefe13dbec78d4f',
    'to_lf_sha256': 'c63cc54c572a1c5a3cd26cc3480057f6fcbb4a0280764cafa27cea06ed706057',
    'source_commit': '1d4b6756b1ef245ecd9c9aeba88733fdce513a19',
    'record': 'docs/audits/2026-11-27-pubpres-definitive.md',
    'issue': 717,
    'pr': 767,
},)

# Bounded #353-B native capability consumer; retained values and identities are unchanged.
REVIEWED_TRANSITIONS += ({'path': 'native/src/material_rules.cpp',
 'from_lf_sha256': '3afda824571842e387b0cac70218ee5f1f96005d07aaaafcf95c146c3eee3254',
 'to_lf_sha256': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
 'source_commit': 'b432d52d0d9acaa22f93eeb8d1fad48c64b4c087',
 'record': 'docs/audits/2026-11-11-material-native-capability-cutover.md',
 'issue': 353,
 'pr': 563},)


# Reviewed default-off WAVE-MT-001 source; original catalogue lock stays immutable.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '36f928740f554cde7542bc16e8ef897317ea51f3897af665ff6bb7f9e1ca812b',
  'to_lf_sha256': '9600f625792929db95481f45cca2233716df921ff5001a052d0839de043ff384',
  'source_commit': '1e7fac9eb909b982c961f34eefe7859430728de8',
  'record': 'docs/audits/2026-11-15-wave-mt-001-completion.md',
  'issue': 618,
  'pr': 618},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '899ada71b89d30ba063e047bdd5b02346948008f1b7c0bec9fa0f2272e4d86ec',
  'to_lf_sha256': 'a545d153f0f68c930837c59be449ac455b3fd35f36e268f21cffbfc940cb6da9',
  'source_commit': '1e7fac9eb909b982c961f34eefe7859430728de8',
  'record': 'docs/audits/2026-11-15-wave-mt-001-completion.md',
  'issue': 618,
  'pr': 618},
 {'path': 'native/src/world_quantity.inc',
  'from_lf_sha256': 'd9e6835d092193e4976c728d90121c6dee4b421337e056b5fc3c74975491af6e',
  'to_lf_sha256': '1dc5ac99aacb1bac6a41edb0aa7479ed4dbef2b493e1d26b02e185aaff9c3e1d',
  'source_commit': '1e7fac9eb909b982c961f34eefe7859430728de8',
  'record': 'docs/audits/2026-11-15-wave-mt-001-completion.md',
  'issue': 618,
  'pr': 618})

# WAVE-MT-001 review repair: one conditional call that adds Wave solver state to
# state_hash() for Wave Worlds only. Every other World keeps its hash stream.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '9600f625792929db95481f45cca2233716df921ff5001a052d0839de043ff384',
  'to_lf_sha256': '09a34956642a203ae9b725875f0773001ab70bc22b478a904588604c7de866c1',
  'source_commit': 'd3c2cacdf1c083b1c1bf0bfd0ed0e14690a48fe2',
  'record': 'docs/audits/2026-11-15-wave-mt-001-completion.md',
  'issue': 618,
  'pr': 618},)

# PR631 admission repair: reject unsupported coherent Water before zero-mass
# normalization. Wave numerical law and all default-off writes are unchanged.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '09a34956642a203ae9b725875f0773001ab70bc22b478a904588604c7de866c1',
  'to_lf_sha256': '911ac9df96c34f7bbc24e9de8b53099ba779ff6cc999c6ff349b61e4379ee143',
  'source_commit': '66b7107dca129b85f5bcb1099b4d60149f87f429',
  'record': 'docs/audits/2026-11-15-wave-mt-001-astra-takeover.md',
  'issue': 631,
  'pr': 631},)

# PR631 Shared Workbench tuning: non-default Wave authoring parameters alter
# future evolution, so complete physical identity now binds that tuning domain.
# The qualified-v2/default parameter point retains its exact historical stream.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'a545d153f0f68c930837c59be449ac455b3fd35f36e268f21cffbfc940cb6da9',
  'to_lf_sha256': 'ccd3c773992560a22989a3009c5dc383e4a16cc83d6dd21be0ca4b5111a842b4',
  'source_commit': '9bf39e70df4fbfdee87222cc8fa208a932729f72',
  'record': 'docs/audits/2026-11-16-pr631-wave-workbench-transition.md',
  'issue': 631,
  'pr': 631},)

# PR631 Workbench finisher: Wave-only construction bounds preserve uint16
# inventory and refuse conversion to a law that cannot represent retained cells.
# Catalogue IDs, payload/hash encodings, legacy bounds and numerical laws stay fixed.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'ccd3c773992560a22989a3009c5dc383e4a16cc83d6dd21be0ca4b5111a842b4',
  'to_lf_sha256': '9ee31ffc4ea89b50f78e39eecc8f5c9be5944bcbc2f6ead48698c714564b7067',
  'source_commit': '1ca6da11427291a87409f7583df8cb4831a03bca',
  'record': 'docs/audits/2026-11-16-wave-workbench-631-finisher.md',
  'issue': 631,
  'pr': 631},
 {'path': 'native/src/world_quantity.inc',
  'from_lf_sha256': '1dc5ac99aacb1bac6a41edb0aa7479ed4dbef2b493e1d26b02e185aaff9c3e1d',
  'to_lf_sha256': '75f9743ee614fd6e5ee6ae96d3f35445b3162e19c9f7686b9eefc29f97e52dae',
  'source_commit': '1ca6da11427291a87409f7583df8cb4831a03bca',
  'record': 'docs/audits/2026-11-16-wave-workbench-631-finisher.md',
  'issue': 631,
  'pr': 631},)

class CompatibilityError(ValueError):
    """An actionable source or baseline mismatch; never repairs the source."""


# WAVE-WATERWALL-001 (Draft/HOLD, stacked on PR661): opt-in Wave spill. world.cpp
# only resets the new carried launch back-off flag in clear(); world_pressure.inc
# binds spill configuration into physical identity only while spill is enabled.
# Spill-disabled Wave and every other World keep their exact hash streams.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '911ac9df96c34f7bbc24e9de8b53099ba779ff6cc999c6ff349b61e4379ee143',
  'to_lf_sha256': '80e05f673b3d6ba35daa7c741805aa272f149e7742d162c94c8c0bd9bdbc1e83',
  'source_commit': '751c1a951a8f76c397dd3f903f378208119d29f1',
  'record': 'docs/audits/2026-11-17-wave-waterwall-001.md',
  'issue': 661,
  'pr': 661},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '9ee31ffc4ea89b50f78e39eecc8f5c9be5944bcbc2f6ead48698c714564b7067',
  'to_lf_sha256': '64c3afbe1e368d24d3ac4d484a78fa8cd3fc380c80fe54bfeb8661738048254f',
  'source_commit': '26d032f14820d6d46272d487d56cacaee4544368',
  'record': 'docs/audits/2026-11-17-wave-waterwall-001.md',
  'issue': 661,
  'pr': 661})


# WAVE-WATERWALL-001 follow-up: bind the blobs/stream-share look controls into
# Wave physical identity, only while spill is enabled.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '64c3afbe1e368d24d3ac4d484a78fa8cd3fc380c80fe54bfeb8661738048254f',
  'to_lf_sha256': 'df6558560b4bfe946a86826c83559138d279f94d77d0a7309a3551e671386fe8',
  'source_commit': '1d71202a35a7945e496b0cb83a2d639b2ad2b5bc',
  'record': 'docs/audits/2026-11-17-wave-waterwall-001.md',
  'issue': 661,
  'pr': 661},)


# WAVE-WATERWALL-001 stream draw (2026-11-18): bind stream_draw into Wave
# physical identity only while spill is enabled and stream_draw is non-zero, so
# every earlier spill World keeps its exact hash (pinned in test_wave_spill.cpp).
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'df6558560b4bfe946a86826c83559138d279f94d77d0a7309a3551e671386fe8',
  'to_lf_sha256': 'c5d639212290c9a4faee47f86a3cfe5bf664a5a51d241d4b5c9c1cdb985b6105',
  'source_commit': 'd07f24c89b88a95803602d4187bd71e7f8933ec6',
  'record': 'docs/audits/2026-11-17-wave-waterwall-001.md',
  'issue': 661,
  'pr': 661},)

# Waterwall 002 opts into Wave scratch storage and configuration/flight identity.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '80e05f673b3d6ba35daa7c741805aa272f149e7742d162c94c8c0bd9bdbc1e83',
  'to_lf_sha256': 'fef05d7f0318f0a54948144ee22f30721555a567ac3963309c927b60fbfb0cf0',
  'source_commit': 'd876bd57897dd421b720e73d15d7c89a830b4896',
  'record': 'docs/audits/2026-11-19-wave-waterwall-002.md',
  'issue': 672,
  'pr': 676},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'c5d639212290c9a4faee47f86a3cfe5bf664a5a51d241d4b5c9c1cdb985b6105',
  'to_lf_sha256': 'bce02406c837967e95206ea6f6e93145b2b327a1d42e3e6e29da9d3507603d03',
  'source_commit': 'd876bd57897dd421b720e73d15d7c89a830b4896',
  'record': 'docs/audits/2026-11-19-wave-waterwall-002.md',
  'issue': 672,
  'pr': 676})

# Apply bounds live crest grace to the destination's flight law.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'bce02406c837967e95206ea6f6e93145b2b327a1d42e3e6e29da9d3507603d03',
  'to_lf_sha256': '0e012c7f2944cf8d5f9d8aa383e8635bbbd313d26fc5079160a02d5f4e1e3a0f',
  'source_commit': 'd4df71fc6bc1bf6267270a4c1445207a02716317',
  'record': 'docs/audits/2026-11-19-wave-waterwall-002.md',
  'issue': 672,
  'pr': 676},)

# Bind the optional level-floor Wave gain to physical identity on the ramp branch.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '0e012c7f2944cf8d5f9d8aa383e8635bbbd313d26fc5079160a02d5f4e1e3a0f',
  'to_lf_sha256': 'fca639dfbf6274c590fb38283207aa838d6aa659e3ed0e95b397f6a7d8ab5be1',
  'source_commit': '1604b66b19705d79d2704e5119a25823caee0973',
  'record': 'docs/audits/2026-11-19-wave-water-ramp-003.md',
  'issue': 676,
  'pr': 677},)

# Wave Water uses the catalogue's existing Water/Oil density ordering.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': 'fef05d7f0318f0a54948144ee22f30721555a567ac3963309c927b60fbfb0cf0',
  'to_lf_sha256': 'fd8052ee6630ee5c9a664ff30611eddcbf9d74ac88203ac5143bbc9a2bcb52fc',
  'source_commit': 'b8db73ce7d0f37c1a38690ea34749d1ccba3474b',
  'record': 'docs/audits/2026-11-19-wave-oil-buoyancy.md',
  'issue': 678,
  'pr': 679},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'fd8052ee6630ee5c9a664ff30611eddcbf9d74ac88203ac5143bbc9a2bcb52fc',
  'to_lf_sha256': 'c5b768aa5b2f80782f2c70327f8e267936bd0bc862f7fdcc72117d364e84bd0b',
  'source_commit': '0b2a46cee3598ae8e6ce481167ff3f482f83580f',
  'record': 'docs/audits/2026-11-19-wave-oil-buoyancy.md',
  'issue': 678,
  'pr': 679},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': 'c5b768aa5b2f80782f2c70327f8e267936bd0bc862f7fdcc72117d364e84bd0b',
  'to_lf_sha256': '9969471e50b6f462dcd62dd66c9986d453b037f71d84d21f14a50859c86bebaf',
  'source_commit': '932a811c474de7f2720719f258a9fd38d8aecdfd',
  'record': 'docs/audits/2026-11-19-wave-oil-buoyancy.md',
  'issue': 678,
  'pr': 679},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '9969471e50b6f462dcd62dd66c9986d453b037f71d84d21f14a50859c86bebaf',
  'to_lf_sha256': 'ec3034850af97e790dfc3855411bba5be60c820cb623a6df62ca09c70aeb761a',
  'source_commit': '461b1c1485418bcd8f83f29efe1cccf7ef4a9928',
  'record': 'docs/audits/2026-11-19-wave-oil-buoyancy.md',
  'issue': 678,
  'pr': 679},
 {'path': 'native/src/world_quantity.inc',
  'from_lf_sha256': '75f9743ee614fd6e5ee6ae96d3f35445b3162e19c9f7686b9eefc29f97e52dae',
  'to_lf_sha256': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
  'source_commit': 'baa5699083f5f668f9c03309aceaccd0f1fb80d9',
  'record': 'docs/audits/2026-11-19-wave-oil-lava.md',
  'issue': 679,
  'pr': 679},)
# MAT-AUDITION-LIVE-001: exact reviewed scene-local consumer overlays and
# nondefault physical identity / save refusal. Canonical catalogue and frozen
# lock are unchanged; this does not authorize the concurrent engine branches.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': 'ec3034850af97e790dfc3855411bba5be60c820cb623a6df62ca09c70aeb761a',
  'to_lf_sha256': 'c5bd52b8827e5edef262ae2e9df2ec286abb9140d2e7ba6471b40d187e24ef14',
  'source_commit': 'f66e0949dfd5257bc926adc87988ddd0f4634761',
  'record': 'docs/audits/material-audition-live-20261124/independent-native-review.md',
  'issue': 587,
  'pr': 768},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': 'fca639dfbf6274c590fb38283207aa838d6aa659e3ed0e95b397f6a7d8ab5be1',
  'to_lf_sha256': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817',
  'source_commit': 'f66e0949dfd5257bc926adc87988ddd0f4634761',
  'record': 'docs/audits/material-audition-live-20261124/independent-native-review.md',
  'issue': 587,
  'pr': 768},)


# Actor Compose on the admitted Material Audition World (original actor record retained).
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': 'c5bd52b8827e5edef262ae2e9df2ec286abb9140d2e7ba6471b40d187e24ef14',
  'to_lf_sha256': '98254d531ca7ca8f8e76f6d963f15b26b772777dc5633718a92cc637217eb77c',
  'source_commit': '53b2202408fea7130fd354ae35540880e926ba5e',
  'record': 'docs/audits/2026-11-27-actor-material-world-transition.md',
  'issue': 737,
  'pr': 762},)


# RAMCACHE adds read-only resident-size estimates to the Actor/Material World.
REVIEWED_TRANSITIONS += ({'path': 'native/src/world.cpp',
  'from_lf_sha256': '98254d531ca7ca8f8e76f6d963f15b26b772777dc5633718a92cc637217eb77c',
  'to_lf_sha256': '54a727f6eb0543c2d9cdd868ed0486bf6e68d1b98c03c7a86a260891b49b1c24',
  'source_commit': '3ad6541a6211f85672789fcf9b8271ab02609d67',
  'record': 'docs/audits/2026-11-27-persistent-area-world-integration.md',
  'issue': 591,
  'pr': 745},)


# The reviewed mainline join retains RAMCACHE's World accounting and PUBPRES's
# selected scheduling/publication implementation. Both parent histories remain.
REVIEWED_TRANSITIONS += ({"path": "native/src/world.cpp",
    "from_lf_sha256": "54a727f6eb0543c2d9cdd868ed0486bf6e68d1b98c03c7a86a260891b49b1c24",
    "to_lf_sha256": "9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10",
    "source_commit": "378c478b800a87075f8f35fa24df9c3860720300",
    "record": "docs/audits/2026-11-28-pubpres-mainline/world-transition.md",
    "issue": 717, "pr": 767},)


# Complete the inherited owner-evaluated shader transition without altering it.
REVIEWED_TRANSITIONS += ({"path": "godot/shaders/material_palette.gdshader",
    "from_lf_sha256": "c63cc54c572a1c5a3cd26cc3480057f6fcbb4a0280764cafa27cea06ed706057",
    "to_lf_sha256": "57053b4c0aab9b9c7a811c017e0df752bfd1388319d5f7dfd49ff65677330f36",
    "source_commit": "910ac36d5804cb49d2d7d13c67a6ee42115a8bdc",
    "record": "docs/audits/2026-11-28-pubpres-mainline/shader-transition.md",
    "issue": 717, "pr": 767},)


# One immutable exact-input compiled value is reused; public validation,
# directed carrying constraints and all produced transport integers are retained.
REVIEWED_TRANSITIONS += ({"path": "godot/scripts/transport_profiles.gd",
    "from_lf_sha256": "5497757c0950082b57be0f95760680cb05c631422940a1d6efcbff010a42b6a0",
    "to_lf_sha256": "4e97c1d67ef87b8a610024c71837a506ff13d95181179bbc7bd8e17cd361241a",
    "source_commit": "d906d18d0c63b471b176f99a8e4f57e87b836c2c",
    "record": "docs/audits/2026-11-28-pubpres-mainline/transport-transition.md",
    "issue": 717, "pr": 767},)


# Mechanical consumer M4 join: opt-in material ownership hooks, equivalent
# extracted lifecycle formulas, and the separately demonstrated ordinary Acid
# pending-reaction wake correction. This is not a blanket trace-equivalence claim.
MECHANICAL_DONOR_TRANSITIONS = ({"path": "native/src/world.cpp",
    "from_lf_sha256": "9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10",
    "to_lf_sha256": "e1fb45acdacad861800e66efb2b37a6a10396823c99ad23fe80d5e13716938bf",
    "source_commit": "b13c59f570351268f42ed8d13c952d6d4fc101f4",
    "record": "docs/audits/rapier-mechanical-consumer-convergence-005/material-world-transition.md",
    "issue": 840, "pr": 886},)


# The same selected source adds a bounded, const stored-material census. Its
# original quantity code is byte-identical outside that single added function.
MECHANICAL_DONOR_TRANSITIONS += ({"path": "native/src/world_quantity.inc",
    "from_lf_sha256": "4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489",
    "to_lf_sha256": "2fdc75a0e4d03c5c2d0212a8c241cf6dca59ebc4b18f0900110a3b67ae3da6b5",
    "source_commit": "b13c59f570351268f42ed8d13c952d6d4fc101f4",
    "record": "docs/audits/rapier-mechanical-consumer-convergence-005/material-world-transition.md",
    "issue": 840, "pr": 886},)

# #886 and #815 fork from the same World checkpoint. Authenticate the complete
# donor branch separately; concatenating the branches invents an impossible
# from-hash chain. The actual cumulative source union is admitted by the exact
# schema-5 reconciliation route, not by pretending either fork was the other.
MECHANICAL_DONOR_REVIEW_CHAIN = (*REVIEWED_TRANSITIONS, *MECHANICAL_DONOR_TRANSITIONS)


# Keep unusual script-owned Object keys outside the pure value reuse lifetime.
REVIEWED_TRANSITIONS += ({"path": "godot/scripts/transport_profiles.gd",
    "from_lf_sha256": "4e97c1d67ef87b8a610024c71837a506ff13d95181179bbc7bd8e17cd361241a",
    "to_lf_sha256": "ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21",
    "source_commit": "7f9bc26c1c5e51de9497868f4604ea07458c870c",
    "record": "docs/audits/2026-11-28-pubpres-mainline/transport-transition.md",
    "issue": 717, "pr": 767},)


# PR #920: owner-authorized PF renaissance; reviewed after source commit.
PRESSUREFLOW_DONOR_TRANSITIONS = ({'path': 'native/src/world_quantity.inc',
  'from_lf_sha256': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
  'to_lf_sha256': 'c1e3666e8c84fdfe13e314a020f97188be86154a6a53134a5fe6833bb20e98d2',
  'source_commit': 'fac5e44a38f7f2dcef4794e362ba37478fd80e0b',
  'record': 'docs/audits/2026-12-04-pf-production-reconciliation-001.md',
  'issue': 920,
  'pr': 920},
 {'path': 'native/src/world.cpp',
  'from_lf_sha256': '9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10',
  'to_lf_sha256': '6027f44c6bf9b7ebbbe1df177d0711dbdb5f86128be3e436b10419e3e23e22b5',
  'source_commit': 'fac5e44a38f7f2dcef4794e362ba37478fd80e0b',
  'record': 'docs/audits/2026-12-04-pf-production-reconciliation-001.md',
  'issue': 920,
  'pr': 920},
 {'path': 'native/src/world_pressure.inc',
  'from_lf_sha256': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817',
  'to_lf_sha256': '86c420d8d8c06c5907a5373792eea6329513baba47be2f1ef7c603489a1208d2',
  'source_commit': 'fac5e44a38f7f2dcef4794e362ba37478fd80e0b',
  'record': 'docs/audits/2026-12-04-pf-production-reconciliation-001.md',
  'issue': 920,
  'pr': 920},
 {'path': 'native/src/world_inertial.inc',
  'from_lf_sha256': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
  'to_lf_sha256': '1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231',
  'source_commit': 'fac5e44a38f7f2dcef4794e362ba37478fd80e0b',
  'record': 'docs/audits/2026-12-04-pf-production-reconciliation-001.md',
  'issue': 920,
  'pr': 920})

# Independent accepted-main fork: do not concatenate its hashes with the
# divergent performance/material chain. The combined schema-5 source still
# requires its own explicit successor transitions.
PRESSUREFLOW_DONOR_REVIEW_CHAIN = (*REVIEWED_TRANSITIONS, *PRESSUREFLOW_DONOR_TRANSITIONS)


# Reviewed production performance union: derived Wave certificates, exact epoch
# clearing, conservative wake summaries, resident iteration and synchronous teardown.
REVIEWED_TRANSITIONS += (
    {'path': 'native/src/world.cpp', 'from_lf_sha256': '9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10', 'to_lf_sha256': '4f4cd03f8720d31b6c1dd7f989632664df7acb5e3c61acfebb87becc5441df97', 'source_commit': '06807a3a484738f612015458c3f61bd2a154814a', 'record': 'docs/audits/2026-11-30-production-convergence/protected-source.md', 'issue': 804, 'pr': 815},
    {'path': 'native/src/world_pressure.inc', 'from_lf_sha256': '70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817', 'to_lf_sha256': '1cb8628740938f4785cfbf41b184463dfab9c4cdba1a35a632664bdb0ea6d485', 'source_commit': '06807a3a484738f612015458c3f61bd2a154814a', 'record': 'docs/audits/2026-11-30-production-convergence/protected-source.md', 'issue': 804, 'pr': 815},
)


# Retain WB800's independent quantity-hash transition. Its divergent World and
# pressure histories remain in the donor ancestry; the cumulative successor
# reviews their join from the active #815 chain rather than concatenating forks.
REVIEWED_TRANSITIONS += ({"path": "native/src/world_quantity.inc",
    "from_lf_sha256": "4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489",
    "to_lf_sha256": "7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97",
    "source_commit": "6fedc4f448fa4bd11c0ff5a3ba445af3d133c2ab",
    "record": "docs/audits/2026-11-30-world-physical-hash-zero-run-transition.md",
    "issue": 717, "pr": 800},)


# MAINLINE-CONVERGENCE-002 joins the complete reviewed #815 and #800 histories.
# The existing linear checker follows #815 and independently reviews the exact
# cumulative World/pressure bytes; #800's quantity transition remains above.
REVIEWED_TRANSITIONS += (
    {"path": "native/src/world.cpp",
     "from_lf_sha256": "4f4cd03f8720d31b6c1dd7f989632664df7acb5e3c61acfebb87becc5441df97",
     "to_lf_sha256": "c64f2cd9c5925d65ce38b0dad94abab55477743dc6975b3a1d05c690a9e3af3b",
     "source_commit": "40df42bf1159aad9da480195b61028597c60f153",
     "record": "docs/audits/mainline-convergence-002/protected-source-union.md",
     "issue": 838, "pr": 878},
    {"path": "native/src/world_pressure.inc",
     "from_lf_sha256": "1cb8628740938f4785cfbf41b184463dfab9c4cdba1a35a632664bdb0ea6d485",
     "to_lf_sha256": "d1c7985bc310c2303afb5965939b209c91e3303524a957123d2bced9025f5c95",
     "source_commit": "40df42bf1159aad9da480195b61028597c60f153",
     "record": "docs/audits/mainline-convergence-002/protected-source-union.md",
     "issue": 838, "pr": 878},
)


def lf(data: bytes) -> bytes:
    return data.replace(b"\r\n", b"\n")


def sha(data: bytes) -> str:
    return hashlib.sha256(lf(data)).hexdigest()


def _unique_object(pairs: list[tuple[str, object]]) -> dict:
    result = {}
    for key, value in pairs:
        if key in result:
            raise CompatibilityError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def _canonical(value: object) -> str:
    # Distinguishes True from 1, which normal Python container equality does not.
    return json.dumps(value, sort_keys=True, ensure_ascii=True, allow_nan=False)


def read_lock(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"),
                           object_pairs_hook=_unique_object,
                           parse_constant=lambda token: (_ for _ in ()).throw(
                               CompatibilityError(f"non-finite JSON value {token}")))
    except (OSError, UnicodeError, ValueError) as exc:
        raise CompatibilityError(f"{path}: {exc}") from exc
    if not isinstance(value, dict):
        raise CompatibilityError(f"{path}: /: expected an object")
    expected = {"schema_version", "source_commit", "source_locks", "catalogue_digest",
                "capability_digest", "fallback_source_facts", "experimental_claims"}
    if set(value) != expected:
        raise CompatibilityError(f"{path}: /: expected exactly {sorted(expected)}")
    if type(value["schema_version"]) is not int or value["schema_version"] != 1:
        raise CompatibilityError(f"{path}: /schema_version: supported version is integer 1")
    if value["source_commit"] != BASELINE:
        raise CompatibilityError(f"{path}: /source_commit: expected retained {BASELINE}; "
                                 "an identity transition requires separate review")
    return value


def catalogue_digest(sources: dict[str, bytes]) -> str:
    digest = hashlib.sha256(b"lcb-material-catalogue-v1\0")
    for path in CATALOGUE_SOURCES:
        name, data = path.encode("utf-8"), lf(sources[path])
        digest.update(struct.pack("<I", len(name)) + name)
        digest.update(struct.pack("<I", len(data)) + data)
    return digest.hexdigest()


def capability_digest(data: bytes) -> str:
    return hashlib.sha256(b"lcb-capability-matrix-v1\0" + lf(data)).hexdigest()


def _function(text: str, name: str) -> str:
    pattern = rf"(?ms)^(?:static )?func {re.escape(name)}\([^\n]*\)[^\n]*:\n(.*?)(?=^(?:static )?func |\Z)"
    found = re.search(pattern, text)
    if not found:
        raise CompatibilityError(f"fallback function {name}: unsupported/missing literal source")
    # Fields between functions do not belong to the body.
    return found[1].split("\nvar ", 1)[0].rstrip()


def fallback_facts(sources: dict[str, bytes]) -> dict:
    """Extract a limited set of inspected literals; no Godot execution claim.

    Every complete input is authenticated before these facts are accepted.
    Unsupported expression forms fail instead of guessing their evaluation.
    """
    cell = lf(sources["godot/scripts/cell_world.gd"]).decode("utf-8")
    policy = lf(sources["godot/scripts/interaction_policy.gd"]).decode("utf-8")
    palette = lf(sources["godot/scripts/material_appearance_lut.gd"]).decode("utf-8")
    identities = dict((name, int(value)) for name, value in re.findall(
        r"^const ([A-Z][A-Z0-9_]*): int = ([0-9]+)\s*$",
        cell.split("const FIRST_BUILDING_MATERIAL:", 1)[0], re.M))
    identities = {key: value for key, value in identities.items()
                  if key not in {"WORLD_WIDTH", "WORLD_HEIGHT"}}
    if len(identities) != 131 or set(identities.values()) != set(range(132)) - {10}:
        raise CompatibilityError("fallback identity constants: expected 131 distinct IDs excluding invalid10")

    density = [0] * 256
    body = _function(cell, "_material_density")
    pending = None
    saw_default = False
    for line in body.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line or line == "match material_id:":
            continue
        case = re.fullmatch(r"([A-Z][A-Z0-9_]*|_):(?:\s*return ([0-9]+))?", line)
        returned = re.fullmatch(r"return ([0-9]+)", line)
        if case:
            if pending is not None:
                raise CompatibilityError("fallback density: incomplete match arm")
            pending = case[1]
            value = int(case[2]) if case[2] is not None else None
        elif returned and pending is not None:
            value = int(returned[1])
        else:
            raise CompatibilityError(f"fallback density: unsupported expression {line!r}")
        if value is not None:
            if pending == "_":
                if value != 0:
                    raise CompatibilityError("fallback density default changed")
                saw_default = True
            elif pending in identities:
                density[identities[pending]] = value
            else:
                raise CompatibilityError(f"fallback density: unknown ID {pending}")
            pending = None
    if pending is not None or not saw_default:
        raise CompatibilityError("fallback density: missing complete default arm")

    support = _function(policy, "supports_load")
    match = re.fullmatch(r"\tmatch material:\n\t\t([0-9, ]+):\n\t\t\treturn true\n\t\t_:\n\t\t\treturn false", support)
    if not match:
        raise CompatibilityError("fallback granular support: unsupported expression")
    granular = sorted(int(number.strip()) for number in match[1].split(","))
    hard_body = _function(cell, "_is_hard_surface_material")
    hard = re.fullmatch(
        r"\tif material_id >= LIMESTONE_BLOCK and material_id <= LAST_MATERIAL:\n\t\treturn true\n"
        r"\tmatch material_id:\n\t\t([A-Z_, ]+):\n\t\t\treturn true\n\t\t_:\n\t\t\treturn false", hard_body)
    last = re.search(r"^const LAST_MATERIAL: int = ([0-9]+)$", cell, re.M)
    if not hard or not last:
        raise CompatibilityError("fallback hard predicate: unsupported source")
    hard_ids = sorted(set(range(identities["LIMESTONE_BLOCK"], int(last[1]) + 1)) |
                      {identities[name.strip()] for name in hard[1].split(",")})
    rgba = re.search(r"const BASE_RGBA8: Array\[int\] = \[(.*?)\n\]", palette, re.S)
    if not rgba:
        raise CompatibilityError("fallback palette: missing BASE_RGBA8 literals")
    rgba_values = []
    for line in rgba[1].splitlines():
        code = line.split("#", 1)[0].strip()
        if not code:
            continue
        if not re.fullmatch(r"0x[0-9A-Fa-f]{8},", code):
            raise CompatibilityError(f"fallback palette: unsupported literal {code!r}")
        rgba_values.append(int(code[:-1], 16))
    if len(rgba_values) != 132:
        raise CompatibilityError("fallback palette: expected 132 literal RGBA8 entries")
    return {"qualification": "source literals only; fallback movement and Godot pixels are not native parity",
            "identity_constants": dict(sorted(identities.items())),
            "density_by_byte_id": density, "hard_surface_ids": hard_ids,
            "granular_support_ids": granular, "base_rgba8": rgba_values,
            "slush_density": density[identities["SLUSH"]]}


def git_environment() -> dict[str, str]:
    """The caller's environment without variables that redirect `git -C`."""
    return {key: value for key, value in os.environ.items() if key not in GIT_LOCATION_VARIABLES}


def retained_sources(repository: Path = ROOT) -> dict[str, bytes]:
    sources = {}
    for path in LEGACY_SOURCE_ROLES:
        try:
            result = subprocess.run(["git", "-C", str(repository), "show", f"{BASELINE}:{path}"],
                                    check=True, capture_output=True, timeout=30, env=git_environment())
        except (OSError, subprocess.SubprocessError) as exc:
            raise CompatibilityError(f"cannot authenticate {BASELINE}:{path}; complete retained Git history required: {exc}") from exc
        sources[path] = result.stdout
    return sources


def expected_claims() -> dict:
    return {"pr": 358, "head": "ffee6cd0f052fbe9a44fed08d9d99b3565a19205",
            "status": "draft-experimental-not-production-reservations",
            "materials": {"StoneWall": 132, "SaltWall": 133, "CoalWall": 134,
                          "DryBinder": 135, "ActivatedBinder": 136, "BinderCrust": 137}}


def build_lock(sources: dict[str, bytes]) -> dict:
    """Pure bootstrap representation used by tests; the CLI never writes a lock."""
    return {"schema_version": 1, "source_commit": BASELINE,
            "source_locks": [{"path": path, "role": LEGACY_SOURCE_ROLES[path],
                              "lf_sha256": sha(sources[path])} for path in sorted(LEGACY_SOURCE_ROLES)],
            "catalogue_digest": catalogue_digest(sources),
            "capability_digest": capability_digest(sources["docs/reference/liquid-solver-capability-matrix.json"]),
            "fallback_source_facts": fallback_facts(sources),
            "experimental_claims": expected_claims()}


class _History:
    """One read-only view of a repository's history, for the length of one check.

    A check asks over 1,600 questions about retained commits. As one Git process each,
    that took a minute per Materials Lab action on Windows. Here a single `cat-file`
    serves file contents and one `rev-list` answers ancestry. HEAD is read once, so a
    check describes a single commit. Any question this view cannot answer exactly
    returns None, and the caller runs the original Git command.
    """

    def __init__(self, repository: Path):
        self.repository = repository
        self.head = self._read("rev-parse", "--verify", "HEAD^{commit}").decode().strip()
        self.parents: dict[str, list[str]] = {}
        for line in self._read("rev-list", "--parents", self.head).decode().splitlines():
            commit, *parents = line.split()
            self.parents[commit] = parents
        self.reachable: dict[str, frozenset[str]] = {}
        self.blobs: dict[str, bytes | None] = {}
        self.process = subprocess.Popen(
            ["git", "-C", str(repository), "cat-file", "--batch"], stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=git_environment())

    def _read(self, *arguments: str) -> bytes:
        return subprocess.run(["git", "-C", str(self.repository), *arguments], check=True,
                              capture_output=True, timeout=30, env=git_environment()).stdout

    def close(self) -> None:
        self.process.stdin.close()
        try:
            self.process.wait(timeout=30)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        self.process.stdout.close()

    def _commit(self, name: str) -> str | None:
        name = self.head if name == "HEAD" else name
        return name if name in self.parents else None

    def is_ancestor(self, older: str, newer: str) -> bool | None:
        older, newer = self._commit(older), self._commit(newer)
        if older is None or newer is None:
            return None
        if newer not in self.reachable:
            seen, pending = {newer}, [newer]
            while pending:
                for parent in self.parents.get(pending.pop(), ()):
                    if parent not in seen:
                        seen.add(parent)
                        pending.append(parent)
            self.reachable[newer] = frozenset(seen)
        return older in self.reachable[newer]

    def show(self, specification: str) -> bytes | None:
        commit, separator, name = specification.partition(":")
        commit = self._commit(commit)
        if commit is None or not separator or not name or "\n" in name:
            return None
        key = commit + ":" + name
        if key not in self.blobs:
            self.process.stdin.write(key.encode("utf-8") + b"\n")
            self.process.stdin.flush()
            header = self.process.stdout.readline().split()
            self.blobs[key] = None
            if len(header) == 3 and header[2].isdigit():
                data = self.process.stdout.read(int(header[2]))
                complete = len(data) == int(header[2]) and self.process.stdout.read(1) == b"\n"
                if complete and header[1] == b"blob":
                    self.blobs[key] = data
        return self.blobs[key]

    def answer(self, arguments: tuple[str, ...]) -> tuple[int, bytes] | None:
        if len(arguments) == 2 and arguments[0] == "show":
            data = self.show(arguments[1])
            return None if data is None else (0, data)
        if len(arguments) == 4 and arguments[:2] == ("merge-base", "--is-ancestor"):
            found = self.is_ancestor(*arguments[2:])
            return None if found is None else (0 if found else 1, b"")
        return None


_HISTORY: contextvars.ContextVar[_History | None] = contextvars.ContextVar("retained_history", default=None)


@contextlib.contextmanager
def _retained_history(repository: Path):
    """Share one history view inside a check; without it every question runs Git directly."""
    try:
        history = _History(repository)
    except (OSError, ValueError, subprocess.SubprocessError):
        yield  # An unusual repository keeps the original commands and their errors.
        return
    token = _HISTORY.set(history)
    try:
        yield
    finally:
        _HISTORY.reset(token)
        history.close()


def _git(repository: Path, *arguments: str) -> subprocess.CompletedProcess:
    history = _HISTORY.get()
    if history is not None and history.repository == repository:
        try:
            answered = history.answer(arguments)
        except (OSError, ValueError):
            answered = None
        if answered is not None:
            return subprocess.CompletedProcess(arguments, answered[0], answered[1], b"")
    try:
        return subprocess.run(["git", "-C", str(repository), *arguments],
                              capture_output=True, timeout=30, env=git_environment())
    except (OSError, subprocess.SubprocessError) as exc:
        raise CompatibilityError(f"git {' '.join(arguments)}: {exc}") from exc


def _stderr(result: subprocess.CompletedProcess) -> str:
    return result.stderr.decode("utf-8", errors="replace").strip()


def _is_ancestor(repository: Path, older: str, newer: str) -> bool:
    result = _git(repository, "merge-base", "--is-ancestor", older, newer)
    if result.returncode not in (0, 1):
        raise CompatibilityError(f"cannot resolve ancestry {older} -> {newer} in {repository}; "
                                 f"complete retained Git history required: {_stderr(result)}")
    return result.returncode == 0


def admitted_transitions(lock: dict, transitions, repository: Path = ROOT,
                         *, as_of: str | None = None) -> dict[str, str]:
    """Authenticate reviewed transitions; return each moved path's admitted LF hash.

    Every rule fails closed. Nothing here can change the lock, a baseline hash,
    an identity input or a path without a committed review record. A historical
    view still authenticates every later transition, but returns only targets
    already present at that exact retained checkpoint.
    """
    if not isinstance(transitions, (tuple, list)):
        raise CompatibilityError("REVIEWED_TRANSITIONS: expected an ordered sequence")
    admitted = {entry["path"]: entry["lf_sha256"] for entry in lock["source_locks"]}
    base_commit: dict[str, str] = {}
    targets: dict[str, str] = {}
    historical: dict[str, str] = {}
    if as_of is not None and (not isinstance(as_of, str)
            or not re.fullmatch(r"[0-9a-f]{40}", as_of)
            or not _is_ancestor(repository, BASELINE, as_of)
            or not _is_ancestor(repository, as_of, "HEAD")):
        raise CompatibilityError("reviewed historical view requires a full retained checkpoint")
    for index, entry in enumerate(transitions):
        where = f"REVIEWED_TRANSITIONS[{index}]"
        if not isinstance(entry, dict) or set(entry) != TRANSITION_FIELDS:
            raise CompatibilityError(f"{where}: expected exactly {sorted(TRANSITION_FIELDS)}")
        name, commit, record = entry["path"], entry["source_commit"], entry["record"]
        if type(name) is not str or name not in LEGACY_SOURCE_ROLES:
            raise CompatibilityError(f"{where}: {name!r} is not a protected consumer")
        if name in IDENTITY_INPUTS:
            raise CompatibilityError(f"{where}: {name} feeds a retained identity; "
                                     "changing it is a cutover, not a reviewed transition")
        for key in ("from_lf_sha256", "to_lf_sha256"):
            if type(entry[key]) is not str or not re.fullmatch(r"[0-9a-f]{64}", entry[key]):
                raise CompatibilityError(f"{where}: {key}: expected a lowercase SHA-256")
        if type(commit) is not str or not re.fullmatch(r"[0-9a-f]{40}", commit):
            raise CompatibilityError(f"{where}: source_commit: expected a full lowercase commit ID")
        for key in ("issue", "pr"):
            if type(entry[key]) is not int or entry[key] <= 0:
                raise CompatibilityError(f"{where}: {key}: expected a positive integer")
        if (type(record) is not str or not re.fullmatch(r"docs/audits/[A-Za-z0-9._/-]+\.md", record)
                or ".." in record.split("/")):
            raise CompatibilityError(f"{where}: record: expected a Markdown path under docs/audits/")
        if entry["from_lf_sha256"] != admitted[name]:
            raise CompatibilityError(f"{where}: {name}: from_lf_sha256 must equal the currently "
                                     f"admitted {admitted[name]}")
        if entry["to_lf_sha256"] == entry["from_lf_sha256"]:
            raise CompatibilityError(f"{where}: {name}: a transition must change the bytes")
        parent = base_commit.get(name, BASELINE)
        if not _is_ancestor(repository, parent, commit):
            raise CompatibilityError(f"{where}: source_commit {commit} does not descend from {parent}")
        if not _is_ancestor(repository, commit, "HEAD"):
            raise CompatibilityError(
                f"{where}: source_commit {commit} is not retained in HEAD's history. Merge a PR that adds "
                "an entry with a merge commit, not a squash or rebase. If one already landed that way, a "
                "reviewed follow-up must point source_commit at the merged commit that holds these bytes "
                "and update the record")
        shown = _git(repository, "show", f"{commit}:{name}")
        if shown.returncode:
            raise CompatibilityError(f"{where}: cannot read {commit}:{name}: {_stderr(shown)}")
        if sha(shown.stdout) != entry["to_lf_sha256"]:
            raise CompatibilityError(f"{where}: {name}: to_lf_sha256 is not the authenticated bytes at {commit}")
        written = _git(repository, "show", f"HEAD:{record}")
        if written.returncode:
            raise CompatibilityError(f"{where}: record {record} is not committed at HEAD")
        text = written.stdout.decode("utf-8", errors="replace")
        for fact in (name, entry["from_lf_sha256"], entry["to_lf_sha256"], commit):
            if fact not in text:
                raise CompatibilityError(f"{where}: record {record} does not name {fact}")
        admitted[name] = targets[name] = entry["to_lf_sha256"]
        base_commit[name] = commit
        if as_of is not None and _is_ancestor(repository, commit, as_of):
            historical[name] = entry["to_lf_sha256"]
    return historical if as_of is not None else targets


def native_capability_consumers(root: Path) -> list[str]:
    consumers = []
    for tree in ("native", "godot"):
        for source in sorted((root / tree).rglob("*")):
            if source.suffix not in {".h", ".hh", ".hpp", ".hxx", ".c", ".cc", ".cpp", ".cxx", ".inc", ".gd", ".gdshader"} or not source.is_file():
                continue
            name = source.relative_to(root).as_posix()
            if name == NATIVE_CAPABILITY_HEADER:
                continue
            if re.search(rb"material_capabilities\.hpp|material_capability_catalogue", source.read_bytes()):
                consumers.append(name)
    return consumers


def native_capability_route(root: Path, targets: dict[str, str],
                            repository: Path = ROOT) -> dict | None:
    """Authenticate one generated consumer without relaxing shadow imports.

    Coherent edits to authored JSON and generated output cannot rebaseline this
    route. It requires committed input pins and the ordinary native transition.
    """
    consumers = native_capability_consumers(root)
    if not consumers:
        return None
    if consumers != [NATIVE_CAPABILITY_CONSUMER]:
        raise CompatibilityError("native capability route: unadmitted consumer(s): " + ", ".join(consumers))
    route = NATIVE_CAPABILITY_ROUTE
    expected = {"source_commit", "inputs_lf_sha256", "consumer_lf_sha256", "record", "issue", "pr"}
    if not isinstance(route, dict) or set(route) != expected:
        raise CompatibilityError("native capability route: no complete code-pinned consumer transition")
    commit, record = route["source_commit"], route["record"]
    if type(commit) is not str or not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise CompatibilityError("native capability route: expected a full source commit")
    for key in ("issue", "pr"):
        if type(route[key]) is not int or route[key] <= 0:
            raise CompatibilityError(f"native capability route: {key} must be a positive integer")
    pins = route["inputs_lf_sha256"]
    if not isinstance(pins, dict) or set(pins) != NATIVE_CAPABILITY_INPUTS:
        raise CompatibilityError("native capability route: exact generated source inventory required")
    if (not isinstance(record, str) or not re.fullmatch(r"docs/audits/[A-Za-z0-9._/-]+\.md", record)
            or ".." in record.split("/")):
        raise CompatibilityError("native capability route: expected a committed audit record")
    if targets.get(NATIVE_CAPABILITY_CONSUMER) != route["consumer_lf_sha256"]:
        raise CompatibilityError("native capability route: consumer is not the reviewed transition target")
    if not _is_ancestor(repository, BASELINE, commit) or not _is_ancestor(repository, commit, "HEAD"):
        raise CompatibilityError("native capability route: source commit must remain in admitted ancestry")
    consumer = _git(repository, "show", f"{commit}:{NATIVE_CAPABILITY_CONSUMER}")
    if consumer.returncode or sha(consumer.stdout) != route["consumer_lf_sha256"]:
        raise CompatibilityError("native capability route: native consumer source commit mismatch")
    written = _git(repository, "show", f"HEAD:{record}")
    if written.returncode:
        raise CompatibilityError("native capability route: audit record is not committed at HEAD")
    text = written.stdout.decode("utf-8", errors="strict")
    for fact in (commit, NATIVE_CAPABILITY_CONSUMER, route["consumer_lf_sha256"]):
        if fact not in text:
            raise CompatibilityError(f"native capability route: audit record does not name {fact}")
    for name, expected_sha in pins.items():
        if type(expected_sha) is not str or not re.fullmatch(r"[0-9a-f]{64}", expected_sha):
            raise CompatibilityError(f"native capability route: invalid SHA-256 for {name}")
        retained = _git(repository, "show", f"{commit}:{name}")
        if retained.returncode or sha(retained.stdout) != expected_sha:
            raise CompatibilityError(f"native capability route: {name} pin differs from retained source")
        path = root / name
        if path.is_symlink() or not path.is_file() or sha(path.read_bytes()) != expected_sha:
            raise CompatibilityError(f"native capability route: {name} differs from reviewed source; a new consumer transition is required")
        if name not in text or expected_sha not in text:
            raise CompatibilityError(f"native capability route: audit record omits source pin {name}")
    return {"consumer": NATIVE_CAPABILITY_CONSUMER, "source_commit": commit,
            "fields": ["hard_surface", "granular_support"], "input_count": len(pins),
            "identity_transition": False, "record": record, "issue": route["issue"], "pr": route["pr"]}


def _catalogue_json(data: bytes) -> dict:
    try:
        value = json.loads(data.decode("utf-8"), object_pairs_hook=_unique_object,
                           parse_constant=lambda token: (_ for _ in ()).throw(
                               CompatibilityError(f"non-finite JSON value {token}")))
    except (UnicodeError, ValueError) as exc:
        raise CompatibilityError(f"catalogue successor: invalid authored JSON: {exc}") from exc
    if not isinstance(value, dict):
        raise CompatibilityError("catalogue successor: expected authored object")
    return value


def _retained_file(repository: Path, commit: str, name: str) -> bytes:
    result = _git(repository, "show", f"{commit}:{name}")
    if result.returncode:
        raise CompatibilityError(f"catalogue successor: cannot authenticate {commit}:{name}: {_stderr(result)}")
    return result.stdout


def _successor_record(repository: Path, record: object, facts: list[str]) -> None:
    if (type(record) is not str or not re.fullmatch(r"docs/audits/[A-Za-z0-9._/-]+\.md", record)
            or ".." in record.split("/")):
        raise CompatibilityError("catalogue successor: expected a Markdown record under docs/audits/")
    text = _retained_file(repository, "HEAD", record).decode("utf-8", errors="replace")
    for fact in facts:
        if fact not in text:
            raise CompatibilityError(f"catalogue successor: committed record omits {fact}")


def _material_enum(data: bytes, *, wide: bool = False) -> list[tuple[str, str]]:
    text = lf(data).decode("utf-8")
    carrier = "uint16_t" if wide else "uint8_t"
    found = re.search(r"enum class Material\s*:\s*std::" + carrier + r"\s*\{(.*?)\n\};", text, re.S)
    if not found:
        raise CompatibilityError(f"catalogue successor: expected Material carrier {carrier}")
    body = re.sub(r"//[^\n]*", "", found[1])
    result = []
    for statement in body.split(","):
        if not statement.strip():
            continue
        match = re.fullmatch(r"\s*([A-Za-z][A-Za-z0-9_]*)\s*=\s*([A-Za-z0-9_]+)\s*", statement)
        if not match:
            raise CompatibilityError("catalogue successor: unsupported material enum declaration")
        result.append((match[1], match[2]))
    return result


def successor_facts(before_sources: dict[str, bytes], current_sources: dict[str, bytes]) -> dict:
    """Verify the deliberately narrow identity change independently of its pins.

    This is source qualification. Compiled parity and physical execution remain
    separate gates, and are never inferred from a matching authored catalogue.
    """
    before = _catalogue_json(before_sources["materials/catalogue/catalogue.json"])
    after = _catalogue_json(current_sources["materials/catalogue/catalogue.json"])
    expected_top = {"schema_id", "schema_version", "scope", "native"}
    if (set(before) != expected_top or set(after) != expected_top
            or before["schema_id"] != "cybersand.material-catalogue.shadow"
            or after["schema_id"] != before["schema_id"]
            or type(before["schema_version"]) is not int or before["schema_version"] != 1
            or type(after["schema_version"]) is not int or after["schema_version"] != 2
            or before["scope"] != "current-shadow" or after["scope"] != before["scope"]):
        raise CompatibilityError("catalogue successor: only schema 1 to schema 2 current-shadow is admitted")
    old, new = before["native"], after["native"]
    expected_native = {"identity", "materials", "capabilities", "appearance", "interactions"}
    if (not isinstance(old, dict) or not isinstance(new, dict)
            or set(old) != expected_native or set(new) != expected_native):
        raise CompatibilityError("catalogue successor: exact native source sections required")
    old_identity = {"allocated_slots": 132, "reserved_ids": [10],
                    "aliases": [{"namespace": "native_enum", "name": "Gas", "target": 4}]}
    new_identity = dict(old_identity, allocated_slots=161)
    if _canonical(old["identity"]) != _canonical(old_identity) or _canonical(new["identity"]) != _canonical(new_identity):
        raise CompatibilityError("catalogue successor: only IDs 132..160 may be appended; Invalid10 and aliases are retained")
    if (not isinstance(old["materials"], list) or len(old["materials"]) != 132
            or not isinstance(new["materials"], list) or len(new["materials"]) != 161
            or _canonical(new["materials"][:132]) != _canonical(old["materials"])):
        raise CompatibilityError("catalogue successor: first 132 material IDs and complete descriptor rows must be unchanged")
    if (not isinstance(old["interactions"], dict)
            or len(old["interactions"].get("pairs", [])) != 56
            or len(old["interactions"].get("specialized", [])) != 19
            or _canonical(new["interactions"]) != _canonical(old["interactions"])):
        raise CompatibilityError("catalogue successor: all 56 compact pairs and 19 specialized records/ordinals must be unchanged")
    for index, (name, row) in enumerate(zip(RENAISSANCE_NAMES, new["materials"][132:]), 132):
        if (not isinstance(row, dict) or set(row) != set(old["materials"][0])
                or type(row["id"]) is not int or row["id"] != index or row["name"] != name
                or row["valid"] is not True or row["current_rule_available"] is not True):
            raise CompatibilityError(f"catalogue successor: unauthorized appended descriptor at ID {index}")
        for field, maximum in (("state", 5), ("density", 65535), ("kernel", 30),
                               ("initial_state_a", 255), ("initial_state_b", 255),
                               ("maximum_write_radius", 2), ("density_motion", 2),
                               ("lateral_flow", 2), ("viscosity_index", 255)):
            if type(row[field]) is not int or not 0 <= row[field] <= maximum:
                raise CompatibilityError(f"catalogue successor: ID {index} {field} exceeds its admitted carrier/radius")
        if (type(row["movable"]) is not bool or type(row["accepts_density_exchange"]) is not bool
                or not isinstance(row["rgba"], list) or len(row["rgba"]) != 4
                or any(type(value) is not int or not 0 <= value <= 255 for value in row["rgba"])
                or (row["kernel"] == 0) != (row["maximum_write_radius"] == 0)):
            raise CompatibilityError(f"catalogue successor: ID {index} has invalid bounded descriptor fields")
    for section in ("capabilities", "appearance"):
        rows, old_rows = new[section], old[section]
        if (not isinstance(rows, list) or not isinstance(old_rows, list)
                or len(rows) != 256 or len(old_rows) != 256
                or _canonical(rows[:132]) != _canonical(old_rows[:132])
                or _canonical(rows[161:]) != _canonical(old_rows[161:])):
            raise CompatibilityError(f"catalogue successor: {section} changes outside IDs 132..160 are not admitted")
        for index, row in enumerate(rows):
            if (not isinstance(row, dict) or set(row) != set(old_rows[index])
                    or type(row["id"]) is not int or row["id"] != index):
                raise CompatibilityError(f"catalogue successor: malformed {section} byte-ID row {index}")
            if section == "capabilities" and any(type(row[key]) is not bool for key in row if key != "id"):
                raise CompatibilityError(f"catalogue successor: {section} flags must be booleans")
            if section == "appearance" and (type(row["visual_state_source"]) is not int
                                             or row["visual_state_source"] not in (0, 1, 2)):
                raise CompatibilityError("catalogue successor: appearance must use existing compact state")
    header = "native/include/cybersand/material.hpp"
    old_enum, new_enum = _material_enum(before_sources[header]), _material_enum(current_sources[header])
    appended = [("".join(word.title() for word in name.split("-")), str(index))
                for index, name in enumerate(RENAISSANCE_NAMES, 132)]
    if new_enum != old_enum + appended:
        raise CompatibilityError("catalogue successor: native enum must preserve old assignments and append the authorized IDs")
    old_definitions = re.search(rb"kMaterialDefinitions\{\{(.*?)\n\}\};", lf(before_sources[header]), re.S)
    new_definitions = re.search(rb"kMaterialDefinitions\{\{(.*?)\n\}\};", lf(current_sources[header]), re.S)
    if (old_definitions is None or new_definitions is None
            or not new_definitions[1].startswith(old_definitions[1].rstrip())
            or not re.search(rb"std::array<MaterialDefinition, 161> kMaterialDefinitions", lf(current_sources[header]))
            or re.findall(rb'\{\s*"([^"]+)"', new_definitions[1])[132:] != [name.encode() for name in RENAISSANCE_NAMES]
            or not re.search(rb"kLastMaterial\s*=\s*Material::Coilviper;", lf(current_sources[header]))):
        raise CompatibilityError("catalogue successor: native descriptors must retain the first 132 rows and append exactly 29")
    old_kernels = re.search(rb"enum class RuleKernel\s*:\s*std::uint8_t\s*\{(.*?)\n\};", lf(before_sources[header]), re.S)
    new_kernels = re.search(rb"enum class RuleKernel\s*:\s*std::uint8_t\s*\{(.*?)\n\};", lf(current_sources[header]), re.S)
    if (old_kernels is None or new_kernels is None
            or re.sub(rb"\s+", b"", new_kernels[1]) != re.sub(rb"\s+", b"", old_kernels[1])
            + b"RenaissanceExotic,LivingPlant,LivingSpore,LivingCritter,"):
        raise CompatibilityError("catalogue successor: native kernel ordinals must preserve their prefix and append four bounded kernels")
    for declaration in (rb"struct MaterialDefinition\s*\{.*?\n\};",
                        rb"enum class MaterialState\s*:.*?\n\};",
                        rb"enum class DensityMotion\s*:.*?\n\};",
                        rb"enum class LateralFlowMode\s*:.*?\n\};"):
        old_decl = re.search(declaration, lf(before_sources[header]), re.S)
        new_decl = re.search(declaration, lf(current_sources[header]), re.S)
        if old_decl is None or new_decl is None or old_decl[0] != new_decl[0]:
            raise CompatibilityError("catalogue successor: descriptor/state carrier and transport enums must be unchanged")
    for name in ("native/include/cybersand/precision_storage.hpp", "native/include/cybersand/interaction_rules.hpp"):
        if lf(current_sources[name]) != lf(before_sources[name]):
            raise CompatibilityError(f"catalogue successor: retained storage/ordinal owner changed: {name}")
    return {"from_schema": 1, "to_schema": 2, "retained_material_rows": 132,
            "appended_ids": list(range(132, 161)), "invalid_id": 10,
            "retained_pair_rules": 56, "retained_specialized_rules": 19,
            "material_id_bits": 8, "maximum_write_radius": 2}


def catalogue_successor(root: Path, lock: dict, targets: dict[str, str],
                        repository: Path = ROOT) -> dict:
    route = CATALOGUE_SUCCESSOR
    expected = {"predecessor_commit", "source_commit", "inputs_lf_sha256", "record", "issue", "disposition"}
    if not isinstance(route, dict) or set(route) != expected:
        raise CompatibilityError("catalogue successor: no complete code-pinned identity checkpoint (Draft/HOLD)")
    predecessor, commit = route["predecessor_commit"], route["source_commit"]
    if predecessor != RENAISSANCE_PREDECESSOR:
        raise CompatibilityError("catalogue successor: predecessor must be the accepted main checkpoint")
    if type(commit) is not str or not re.fullmatch(r"[0-9a-f]{40}", commit) or commit == predecessor:
        raise CompatibilityError("catalogue successor: expected a full successor source commit")
    if type(route["issue"]) is not int or route["issue"] != 807 or route["disposition"] != "Draft/HOLD":
        raise CompatibilityError("catalogue successor: issue 807 Draft/HOLD is the only admitted disposition")
    pins = route["inputs_lf_sha256"]
    if not isinstance(pins, dict) or set(pins) != RENAISSANCE_INPUTS:
        raise CompatibilityError("catalogue successor: exact protected/generated source inventory required")
    if (not _is_ancestor(repository, BASELINE, predecessor)
            or not _is_ancestor(repository, predecessor, commit)
            or not _is_ancestor(repository, commit, "HEAD")):
        raise CompatibilityError("catalogue successor: baseline, accepted main and source commit must remain in HEAD ancestry")
    before = {}
    for entry in lock["source_locks"]:
        name = entry["path"]
        before[name] = _retained_file(repository, predecessor, name)
        if sha(before[name]) != targets.get(name, entry["lf_sha256"]):
            raise CompatibilityError(f"catalogue successor: predecessor is not the historically admitted source: {name}")
    old_route = NATIVE_CAPABILITY_ROUTE
    if (not isinstance(old_route, dict) or set(old_route.get("inputs_lf_sha256", {})) != NATIVE_CAPABILITY_INPUTS
            or targets.get(NATIVE_CAPABILITY_CONSUMER) != old_route.get("consumer_lf_sha256")
            or not _is_ancestor(repository, old_route["source_commit"], predecessor)):
        raise CompatibilityError("catalogue successor: retained native capability route is not authenticated")
    old_facts = [old_route["source_commit"], NATIVE_CAPABILITY_CONSUMER, old_route["consumer_lf_sha256"]]
    for name, expected_sha in old_route["inputs_lf_sha256"].items():
        before[name] = _retained_file(repository, predecessor, name)
        if (sha(before[name]) != expected_sha
                or sha(_retained_file(repository, old_route["source_commit"], name)) != expected_sha):
            raise CompatibilityError(f"catalogue successor: predecessor changed retained generated source: {name}")
        old_facts.extend((name, expected_sha))
    _successor_record(repository, old_route["record"], old_facts)
    current = {}
    facts = [predecessor, commit, "807", "Draft/HOLD"]
    for name, expected_sha in sorted(pins.items()):
        if type(expected_sha) is not str or not re.fullmatch(r"[0-9a-f]{64}", expected_sha):
            raise CompatibilityError(f"catalogue successor: invalid LF SHA-256 for {name}")
        if sha(_retained_file(repository, commit, name)) != expected_sha:
            raise CompatibilityError(f"catalogue successor: pin differs from retained source: {name}")
        path = root / name
        if path.is_symlink() or not path.is_file():
            raise CompatibilityError(f"catalogue successor: required regular source unavailable: {name}")
        current[name] = path.read_bytes()
        if sha(current[name]) != expected_sha:
            raise CompatibilityError(f"catalogue successor: LF source-byte drift: {name}; a further identity checkpoint is required")
        facts.extend((name, expected_sha))
        if name in before:
            facts.append(sha(before[name]))
    _successor_record(repository, route["record"], facts)
    identity = successor_facts(before, current)
    consumers = native_capability_consumers(root)
    if consumers != [NATIVE_CAPABILITY_CONSUMER]:
        raise CompatibilityError("catalogue successor: unadmitted native capability consumer(s): " + ", ".join(consumers))
    # The generated route still projects only these explicit masks. Neither a
    # new phase nor an ID range may silently grant a capability.
    catalogue = _catalogue_json(current["materials/catalogue/catalogue.json"])
    generated = lf(current[NATIVE_CAPABILITY_HEADER]).decode("utf-8")
    for field, symbol in (("hard_surface", "kHardSurface"), ("granular_support", "kGranularSupport")):
        words = [0] * 4
        for row in catalogue["native"]["capabilities"]:
            if row[field]:
                words[row["id"] >> 6] |= 1 << (row["id"] & 63)
        match = re.search(rf"\b{symbol}\s*\{{\{{(.*?)\}}\}};", generated, re.S)
        actual = [] if match is None else re.findall(r"0x([0-9a-fA-F]{16})ULL", match[1])
        if [int(word, 16) for word in actual] != words:
            raise CompatibilityError(f"catalogue successor: generated {field} mask is stale or inferred")
    return {**identity, "predecessor_commit": predecessor, "source_commit": commit,
            "input_count": len(pins), "record": route["record"], "issue": 807,
            "disposition": "Draft/HOLD", "runtime_execution": False}


def laboratory_successor_facts(before_sources: dict[str, bytes], current_sources: dict[str, bytes]) -> dict:
    """Narrow schema-2 to schema-3 identity transition; no runtime claim."""
    before = _catalogue_json(before_sources["materials/catalogue/catalogue.json"])
    after = _catalogue_json(current_sources["materials/catalogue/catalogue.json"])
    top = {"schema_id", "schema_version", "scope", "native"}
    if (set(before) != top or set(after) != top or type(before["schema_version"]) is not int
            or type(after["schema_version"]) is not int or before["schema_version"] != 2
            or after["schema_version"] != 3 or before["schema_id"] != "cybersand.material-catalogue.shadow"
            or after["schema_id"] != before["schema_id"] or before["scope"] != "current-shadow"
            or after["scope"] != before["scope"]):
        raise CompatibilityError("laboratory successor: only schema 2 to schema 3 current-shadow is admitted")
    old, new = before["native"], after["native"]
    sections = {"identity", "materials", "capabilities", "appearance", "interactions"}
    if not isinstance(old, dict) or not isinstance(new, dict) or set(old) != sections or set(new) != sections:
        raise CompatibilityError("laboratory successor: exact native source sections required")
    old_identity = {"allocated_slots": 161, "reserved_ids": [10],
                    "aliases": [{"namespace": "native_enum", "name": "Gas", "target": 4}]}
    if (_canonical(old["identity"]) != _canonical(old_identity)
            or _canonical(new["identity"]) != _canonical(dict(old_identity, allocated_slots=167))):
        raise CompatibilityError("laboratory successor: only IDs 161..166 may be appended; Invalid10 and aliases are retained")
    if (not isinstance(old["materials"], list) or len(old["materials"]) != 161
            or not isinstance(new["materials"], list) or len(new["materials"]) != 167
            or _canonical(new["materials"][:161]) != _canonical(old["materials"])):
        raise CompatibilityError("laboratory successor: first 161 material IDs and complete descriptor rows must be unchanged")
    if (not isinstance(old["interactions"], dict) or len(old["interactions"].get("pairs", [])) != 56
            or len(old["interactions"].get("specialized", [])) != 19
            or _canonical(new["interactions"]) != _canonical(old["interactions"])):
        raise CompatibilityError("laboratory successor: all 56 compact pairs and 19 specialized records/ordinals must be unchanged")
    for index, (name, row) in enumerate(zip(LABORATORY_NAMES, new["materials"][161:]), 161):
        if (not isinstance(row, dict) or set(row) != set(old["materials"][0])
                or type(row["id"]) is not int or row["id"] != index or row["name"] != name
                or row["valid"] is not True or row["current_rule_available"] is not True
                or row["kernel"] != (31 if index < 164 else 32) or row["maximum_write_radius"] != 1):
            raise CompatibilityError(f"laboratory successor: unauthorized appended descriptor at ID {index}")
        for field, maximum in (("state", 5), ("density", 65535), ("kernel", 32),
                               ("initial_state_a", 255), ("initial_state_b", 255),
                               ("maximum_write_radius", 1), ("density_motion", 2),
                               ("lateral_flow", 2), ("viscosity_index", 255)):
            if type(row[field]) is not int or not 0 <= row[field] <= maximum:
                raise CompatibilityError(f"laboratory successor: ID {index} {field} exceeds its admitted carrier/radius")
        if (type(row["movable"]) is not bool or type(row["accepts_density_exchange"]) is not bool
                or not isinstance(row["rgba"], list) or len(row["rgba"]) != 4
                or any(type(value) is not int or not 0 <= value <= 255 for value in row["rgba"])):
            raise CompatibilityError(f"laboratory successor: ID {index} has invalid bounded descriptor fields")
    for section in ("capabilities", "appearance"):
        rows, old_rows = new[section], old[section]
        if (not isinstance(rows, list) or not isinstance(old_rows, list)
                or len(rows) != 256 or len(old_rows) != 256
                or _canonical(rows[:161]) != _canonical(old_rows[:161])
                or _canonical(rows[167:]) != _canonical(old_rows[167:])):
            raise CompatibilityError(f"laboratory successor: {section} changes outside IDs 161..166 are not admitted")
        for index, row in enumerate(rows):
            if (not isinstance(row, dict) or set(row) != set(old_rows[index])
                    or type(row["id"]) is not int or row["id"] != index):
                raise CompatibilityError(f"laboratory successor: malformed {section} byte-ID row {index}")
            if section == "capabilities" and any(type(row[key]) is not bool for key in row if key != "id"):
                raise CompatibilityError("laboratory successor: capability flags must be booleans")
            if section == "appearance" and (type(row["visual_state_source"]) is not int
                                             or row["visual_state_source"] not in (0, 1, 2)):
                raise CompatibilityError("laboratory successor: appearance must use existing compact state")
    for row in new["capabilities"][161:167]:
        hard = row["id"] in (162, 165, 166)
        if (row["valid"] is not True or row["current_rule"] is not True
                or row["hard_surface"] is not hard or row["granular_support"] is not False
                or row["free_leveling_liquid"] is not False or row["pair_participant"] is not False):
            raise CompatibilityError("laboratory successor: new capability flags must match the explicit six-material allocation")
    header = "native/include/cybersand/material.hpp"
    old_header, new_header = lf(before_sources[header]), lf(current_sources[header])
    appended = [("".join(word.title() for word in name.split("-")), str(index))
                for index, name in enumerate(LABORATORY_NAMES, 161)]
    if _material_enum(new_header) != _material_enum(old_header) + appended:
        raise CompatibilityError("laboratory successor: native enum must preserve old assignments and append the authorized IDs")
    old_def = re.search(rb"kMaterialDefinitions\{\{(.*?)\n\}\};", old_header, re.S)
    new_def = re.search(rb"kMaterialDefinitions\{\{(.*?)\n\}\};", new_header, re.S)
    if (old_def is None or new_def is None or not new_def[1].startswith(old_def[1].rstrip())
            or not re.search(rb"std::array<MaterialDefinition, 167> kMaterialDefinitions", new_header)
            or re.findall(rb'\{\s*"([^"]+)"', new_def[1])[161:] != [name.encode() for name in LABORATORY_NAMES]
            or not re.search(rb"kLastMaterial\s*=\s*Material::NutrientVein;", new_header)):
        raise CompatibilityError("laboratory successor: native descriptors must retain the first 161 rows and append exactly six")
    pattern = rb"enum class RuleKernel\s*:\s*std::uint8_t\s*\{(.*?)\n\};"
    old_kernels, new_kernels = re.search(pattern, old_header, re.S), re.search(pattern, new_header, re.S)
    if (old_kernels is None or new_kernels is None
            or re.sub(rb"\s+", b"", new_kernels[1]) != re.sub(rb"\s+", b"", old_kernels[1])
            + b"ArtisticMatter,LivingLaboratory,"):
        raise CompatibilityError("laboratory successor: native kernel ordinals must preserve their prefix and append two bounded kernels")
    for declaration in (rb"struct MaterialDefinition\s*\{.*?\n\};", rb"enum class MaterialState\s*:.*?\n\};",
                        rb"enum class DensityMotion\s*:.*?\n\};", rb"enum class LateralFlowMode\s*:.*?\n\};"):
        old_decl, new_decl = re.search(declaration, old_header, re.S), re.search(declaration, new_header, re.S)
        if old_decl is None or new_decl is None or old_decl[0] != new_decl[0]:
            raise CompatibilityError("laboratory successor: descriptor/state carrier and transport enums must be unchanged")
    for name in ("native/include/cybersand/precision_storage.hpp", "native/include/cybersand/interaction_rules.hpp",
                 "native/src/world_living_kernels.inc"):
        if lf(current_sources[name]) != lf(before_sources[name]):
            raise CompatibilityError(f"laboratory successor: retained storage/ordinal/law owner changed: {name}")
    # One reviewed interaction extends the old receiver's charge predicate. The
    # receiver retains its own inhibitor, body-mask and refractory admission.
    # No existing-material scene can meet the newly appended MemoryMesh arm.
    exotic = "native/src/material_renaissance_exotic.inc"
    prior_law = lf(before_sources[exotic])
    old_arm = b"(candidate == Material::Synaptech && state_a(nx, ny) != 0U);"
    new_arm = (b"(candidate == Material::Synaptech && state_a(nx, ny) != 0U) ||\n"
               b"                (candidate == Material::MemoryMesh && state_a(nx, ny) != 0U);")
    admitted_laws = (prior_law, prior_law.replace(old_arm, new_arm, 1))
    if lf(current_sources[exotic]) not in admitted_laws:
        raise CompatibilityError("laboratory successor: old exotic laws may only add the reviewed MemoryMesh charge predicate")
    return {"from_schema": 2, "to_schema": 3, "retained_material_rows": 161,
            "appended_ids": list(range(161, 167)), "appended_kernels": [31, 32], "invalid_id": 10,
            "retained_pair_rules": 56, "retained_specialized_rules": 19,
            "material_id_bits": 8, "maximum_write_radius": 1}


def laboratory_catalogue_successor(root: Path, lock: dict, targets: dict[str, str],
                                   repository: Path = ROOT) -> dict:
    route = LABORATORY_SUCCESSOR
    expected = {"predecessor_commit", "source_commit", "inputs_lf_sha256", "record", "mission", "disposition"}
    if not isinstance(route, dict) or set(route) != expected:
        raise CompatibilityError("laboratory successor: no complete code-pinned identity checkpoint (Draft/HOLD)")
    predecessor, commit = route["predecessor_commit"], route["source_commit"]
    if predecessor != LABORATORY_PREDECESSOR:
        raise CompatibilityError("laboratory successor: predecessor must be the retained #813 closing checkpoint")
    if type(commit) is not str or not re.fullmatch(r"[0-9a-f]{40}", commit) or commit == predecessor:
        raise CompatibilityError("laboratory successor: expected a full successor source commit")
    if route["mission"] != "MATERIAL-RENAISSANCE-002" or route["disposition"] != "Draft/HOLD":
        raise CompatibilityError("laboratory successor: MATERIAL-RENAISSANCE-002 Draft/HOLD is the only admitted disposition")
    pins = route["inputs_lf_sha256"]
    if not isinstance(pins, dict) or set(pins) != LABORATORY_INPUTS:
        raise CompatibilityError("laboratory successor: exact protected/generated source inventory required")
    prior_source = CATALOGUE_SUCCESSOR.get("source_commit") if isinstance(CATALOGUE_SUCCESSOR, dict) else None
    if type(prior_source) is not str or not re.fullmatch(r"[0-9a-f]{40}", prior_source):
        raise CompatibilityError("laboratory successor: the earlier catalogue checkpoint is incomplete")
    if (not _is_ancestor(repository, prior_source, predecessor)
            or not _is_ancestor(repository, predecessor, commit)
            or not _is_ancestor(repository, commit, "HEAD")):
        raise CompatibilityError("laboratory successor: #813 checkpoint and source commit must remain in HEAD ancestry")
    before = {name: _retained_file(repository, predecessor, name) for name in RENAISSANCE_INPUTS}
    # Exercise the unchanged schema-1 to schema-2 guard against the exact
    # retained predecessor. This temporary view cannot admit current drift.
    with tempfile.TemporaryDirectory(prefix="catalogue-retained-813-") as directory:
        retained_root = Path(directory)
        for name, data in before.items():
            destination = retained_root / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(data)
        prior = catalogue_successor(retained_root, lock, targets, repository)
    current = {}
    facts = [predecessor, commit, route["mission"], "Draft/HOLD", prior["source_commit"]]
    for name, expected_sha in sorted(pins.items()):
        if type(expected_sha) is not str or not re.fullmatch(r"[0-9a-f]{64}", expected_sha):
            raise CompatibilityError(f"laboratory successor: invalid LF SHA-256 for {name}")
        if sha(_retained_file(repository, commit, name)) != expected_sha:
            raise CompatibilityError(f"laboratory successor: pin differs from retained source: {name}")
        path = root / name
        if path.is_symlink() or not path.is_file():
            raise CompatibilityError(f"laboratory successor: required regular source unavailable: {name}")
        current[name] = path.read_bytes()
        if sha(current[name]) != expected_sha:
            raise CompatibilityError(f"laboratory successor: LF source-byte drift: {name}; a further identity checkpoint is required")
        facts.extend((name, expected_sha))
        if name in before:
            facts.append(sha(before[name]))
    _successor_record(repository, route["record"], facts)
    identity = laboratory_successor_facts(before, current)
    consumers = native_capability_consumers(root)
    if consumers != [NATIVE_CAPABILITY_CONSUMER]:
        raise CompatibilityError("laboratory successor: unadmitted native capability consumer(s): " + ", ".join(consumers))
    catalogue = _catalogue_json(current["materials/catalogue/catalogue.json"])
    generated = lf(current[NATIVE_CAPABILITY_HEADER]).decode("utf-8")
    for field, symbol in (("hard_surface", "kHardSurface"), ("granular_support", "kGranularSupport")):
        words = [0] * 4
        for row in catalogue["native"]["capabilities"]:
            if row[field]:
                words[row["id"] >> 6] |= 1 << (row["id"] & 63)
        match = re.search(rf"\b{symbol}\s*\{{\{{(.*?)\}}\}};", generated, re.S)
        actual = [] if match is None else re.findall(r"0x([0-9a-fA-F]{16})ULL", match[1])
        if [int(word, 16) for word in actual] != words:
            raise CompatibilityError(f"laboratory successor: generated {field} mask is stale or inferred")
    return {**identity, "predecessor_commit": predecessor, "source_commit": commit,
            "input_count": len(pins), "record": route["record"], "mission": route["mission"],
            "disposition": "Draft/HOLD", "runtime_execution": False, "prior_identity_successor": prior}


def _megaflora_world_prefix(before: bytes, after: bytes) -> None:
    """Remove only the new-family dispatch/projection, then compare old World.

    New morphology lives in separately pinned files. An append-only catalogue
    cannot authorize an edit to an older movement, chemistry or scheduling law.
    The new renderer branch is entered only for the new-family predicate.
    """
    old, current = lf(before), lf(after)
    for header in ("megaflora.hpp", "megaflora_woody.hpp", "megaflora_colonies.hpp", "megaflora_fungal.hpp"):
        line = f'#include "cybersand/{header}"\n'.encode()
        if current.count(line) != 1:
            raise CompatibilityError("megaflora successor: exact new-family include set required")
        current = current.replace(line, b"", 1)
    for line in (b"        case RuleKernel::Megaflora:\n", b'#include "world_megaflora.inc"\n'):
        if current.count(line) != 1:
            raise CompatibilityError("megaflora successor: exact new-family dispatcher extension required")
        current = current.replace(line, b"", 1)
    projection = re.compile(
        rb"(?m)^            auto colour = MaterialRules::descriptor\(material\)\.rgba;\n"
        rb"            if \(megaflora::is_flora\(material\)\) \{\n"
        rb"(?:[^\n]*\n)*?            \}\n")
    current, matches = projection.subn(
        b"            const auto colour = MaterialRules::descriptor(material).rgba;\n", current)
    if matches != 1 or current != old:
        raise CompatibilityError("megaflora successor: old World kernels and scheduling must remain byte-identical")


def megaflora_successor_facts(before_sources: dict[str, bytes], current_sources: dict[str, bytes]) -> dict:
    """Narrow schema-3 to schema-4 source transition; no execution claim."""
    before = _catalogue_json(before_sources["materials/catalogue/catalogue.json"])
    after = _catalogue_json(current_sources["materials/catalogue/catalogue.json"])
    top = {"schema_id", "schema_version", "scope", "native"}
    if (set(before) != top or set(after) != top or type(before["schema_version"]) is not int
            or type(after["schema_version"]) is not int or before["schema_version"] != 3
            or after["schema_version"] != 4 or before["schema_id"] != "cybersand.material-catalogue.shadow"
            or after["schema_id"] != before["schema_id"] or before["scope"] != "current-shadow"
            or after["scope"] != before["scope"]):
        raise CompatibilityError("megaflora successor: only schema 3 to schema 4 current-shadow is admitted")
    old, new = before["native"], after["native"]
    sections = {"identity", "materials", "capabilities", "appearance", "interactions"}
    if not isinstance(old, dict) or not isinstance(new, dict) or set(old) != sections or set(new) != sections:
        raise CompatibilityError("megaflora successor: exact native source sections required")
    old_identity = {"allocated_slots": 167, "reserved_ids": [10],
                    "aliases": [{"namespace": "native_enum", "name": "Gas", "target": 4}]}
    if (_canonical(old["identity"]) != _canonical(old_identity)
            or _canonical(new["identity"]) != _canonical(dict(old_identity, allocated_slots=186))):
        raise CompatibilityError("megaflora successor: only IDs 167..185 may be appended; Invalid10 and aliases are retained")
    if (not isinstance(old["materials"], list) or len(old["materials"]) != 167
            or not isinstance(new["materials"], list) or len(new["materials"]) != 186
            or _canonical(new["materials"][:167]) != _canonical(old["materials"])):
        raise CompatibilityError("megaflora successor: first 167 material IDs and complete descriptor rows must be unchanged")
    if (not isinstance(old["interactions"], dict) or len(old["interactions"].get("pairs", [])) != 56
            or len(old["interactions"].get("specialized", [])) != 19
            or _canonical(new["interactions"]) != _canonical(old["interactions"])):
        raise CompatibilityError("megaflora successor: all 56 compact pairs and 19 specialized records/ordinals must be unchanged")
    for index, (name, row) in enumerate(zip(MEGAFLORA_NAMES, new["materials"][167:]), 167):
        if (not isinstance(row, dict) or set(row) != set(old["materials"][0])
                or type(row["id"]) is not int or row["id"] != index or row["name"] != name
                or row["valid"] is not True or row["current_rule_available"] is not True
                or row["kernel"] != 33 or row["maximum_write_radius"] != 1
                or row["state"] != 1 or row["movable"] is not False
                or row["initial_state_b"] != 0 or row["density_motion"] != 0
                or row["accepts_density_exchange"] is not False or row["lateral_flow"] != 0
                or row["viscosity_index"] != 0):
            raise CompatibilityError(f"megaflora successor: unauthorized appended descriptor at ID {index}")
        for field, maximum in (("state", 5), ("density", 65535), ("kernel", 33),
                               ("initial_state_a", 255), ("initial_state_b", 255),
                               ("maximum_write_radius", 1), ("density_motion", 2),
                               ("lateral_flow", 2), ("viscosity_index", 255)):
            if type(row[field]) is not int or not 0 <= row[field] <= maximum:
                raise CompatibilityError(f"megaflora successor: ID {index} {field} exceeds its admitted carrier/radius")
        if (not isinstance(row["rgba"], list) or len(row["rgba"]) != 4
                or any(type(value) is not int or not 0 <= value <= 255 for value in row["rgba"])):
            raise CompatibilityError(f"megaflora successor: ID {index} has invalid byte color fields")
    for section in ("capabilities", "appearance"):
        rows, old_rows = new[section], old[section]
        if (not isinstance(rows, list) or not isinstance(old_rows, list)
                or len(rows) != 256 or len(old_rows) != 256
                or _canonical(rows[:167]) != _canonical(old_rows[:167])
                or _canonical(rows[186:]) != _canonical(old_rows[186:])):
            raise CompatibilityError(f"megaflora successor: {section} changes outside IDs 167..185 are not admitted")
        for index, row in enumerate(rows):
            if (not isinstance(row, dict) or set(row) != set(old_rows[index])
                    or type(row["id"]) is not int or row["id"] != index):
                raise CompatibilityError(f"megaflora successor: malformed {section} byte-ID row {index}")
            if section == "capabilities" and any(type(row[key]) is not bool for key in row if key != "id"):
                raise CompatibilityError("megaflora successor: capability flags must be booleans")
            if section == "appearance" and (type(row["visual_state_source"]) is not int
                                             or row["visual_state_source"] not in (0, 1, 2)):
                raise CompatibilityError("megaflora successor: appearance must use existing compact state")
    for row in new["capabilities"][167:186]:
        if (row["valid"] is not True or row["current_rule"] is not True
                or row["hard_surface"] is not (row["id"] in MEGAFLORA_HARD_IDS)
                or row["granular_support"] is not False or row["free_leveling_liquid"] is not False
                or row["pair_participant"] is not False):
            raise CompatibilityError("megaflora successor: new capabilities must match the explicit nineteen-material allocation")
    if any(row["visual_state_source"] != 2 for row in new["appearance"][167:186]):
        raise CompatibilityError("megaflora successor: structural role must use the existing StateB projection")

    header = "native/include/cybersand/material.hpp"
    old_header, new_header = lf(before_sources[header]), lf(current_sources[header])
    appended = [("".join(word.title() for word in name.split("-")), str(index))
                for index, name in enumerate(MEGAFLORA_NAMES, 167)]
    if _material_enum(new_header) != _material_enum(old_header) + appended:
        raise CompatibilityError("megaflora successor: native enum must preserve old assignments and append the authorized IDs")
    definitions = rb"kMaterialDefinitions\{\{(.*?)\n\}\};"
    old_def, new_def = re.search(definitions, old_header, re.S), re.search(definitions, new_header, re.S)
    if (old_def is None or new_def is None or not new_def[1].startswith(old_def[1].rstrip())
            or not re.search(rb"std::array<MaterialDefinition, 186> kMaterialDefinitions", new_header)
            or re.findall(rb'\{\s*"([^"]+)"', new_def[1])[167:] != [name.encode() for name in MEGAFLORA_NAMES]
            or not re.search(rb"kLastMaterial\s*=\s*Material::LanternBloom;", new_header)):
        raise CompatibilityError("megaflora successor: native descriptors must retain the first 167 rows and append exactly nineteen")
    # This route admits literal new descriptors only. A coherent source repin
    # must not claim kernel33/radius1 in JSON while dispatching another kernel
    # or initial carrier in C++. This is source parity, not compiled execution.
    appended_literals = "".join(
        '{"' + row["name"] + '",MaterialState::Solid,' + str(row["density"]) + ',{'
        + ",".join(str(channel) for channel in row["rgba"])
        + '},false,true,true,RuleKernel::Megaflora,' + str(row["initial_state_a"])
        + ',0,1,DensityMotion::None,false,LateralFlowMode::None,0},'
        for row in new["materials"][167:]).encode()
    native_append = new_def[1][len(old_def[1].rstrip()):]
    if re.sub(rb"\s+", b"", native_append) != appended_literals:
        raise CompatibilityError("megaflora successor: new native literal descriptors must match the nineteen authored rows")
    kernels = rb"enum class RuleKernel\s*:\s*std::uint8_t\s*\{(.*?)\n\};"
    old_kernels, new_kernels = re.search(kernels, old_header, re.S), re.search(kernels, new_header, re.S)
    if (old_kernels is None or new_kernels is None
            or re.sub(rb"\s+", b"", new_kernels[1]) != re.sub(rb"\s+", b"", old_kernels[1]) + b"Megaflora,"):
        raise CompatibilityError("megaflora successor: native kernel ordinals must preserve their prefix and append only Megaflora")
    # Everything outside the three admitted declarations and last-ID binding
    # remains exact, including descriptor carrier types and old lookup helpers.
    stripped = new_header
    for pattern in (rb"enum class Material\s*:\s*std::uint8_t\s*\{.*?\n\};", kernels, definitions):
        retained = re.search(pattern, old_header, re.S)
        if retained is None:
            raise CompatibilityError("megaflora successor: retained native declaration unavailable")
        stripped = re.sub(pattern, lambda _: retained[0], stripped, count=1, flags=re.S)
    stripped = stripped.replace(b"std::array<MaterialDefinition, 186>", b"std::array<MaterialDefinition, 167>")
    stripped = re.sub(rb"kLastMaterial\s*=\s*Material::LanternBloom;",
                      b"kLastMaterial = Material::NutrientVein;", stripped, count=1)
    if stripped != old_header:
        raise CompatibilityError("megaflora successor: old descriptor carriers and helpers must remain byte-identical")

    fixed = (
        "native/include/cybersand/precision_storage.hpp", "native/include/cybersand/interaction_rules.hpp",
        "native/include/cybersand/material_rules.hpp", "native/src/material_rules.cpp",
        "native/include/cybersand/quantity_ledger.hpp", "native/src/world_quantity.inc",
        "native/src/world_pressure.inc", "native/src/world_inertial.inc",
        "native/include/cybersand/transport_policy.hpp", "native/include/cybersand/water_experiment_policy.hpp",
        "native/include/cybersand/liquid_solver_policy.hpp", "native/src/world_living_kernels.inc",
        "native/src/material_renaissance_exotic.inc", "native/src/material_renaissance002_artistic.inc",
        "native/src/material_renaissance002_living.inc",
    )
    for name in fixed:
        if lf(current_sources[name]) != lf(before_sources[name]):
            raise CompatibilityError(f"megaflora successor: retained storage/ordinal/law owner changed: {name}")
    _megaflora_world_prefix(before_sources["native/src/world.cpp"], current_sources["native/src/world.cpp"])
    return {"from_schema": 3, "to_schema": 4, "retained_material_rows": 167,
            "appended_ids": list(range(167, 186)), "appended_kernels": [33], "invalid_id": 10,
            "retained_pair_rules": 56, "retained_specialized_rules": 19,
            "material_id_bits": 8, "maximum_write_radius": 1,
            "explicit_new_hard_surface_ids": sorted(MEGAFLORA_HARD_IDS)}


def megaflora_catalogue_successor(root: Path, lock: dict, targets: dict[str, str],
                                  repository: Path = ROOT) -> dict:
    route = MEGAFLORA_SUCCESSOR
    expected = {"predecessor_commit", "source_commit", "inputs_lf_sha256", "record", "mission", "disposition"}
    if not isinstance(route, dict) or set(route) != expected:
        raise CompatibilityError("megaflora successor: no complete code-pinned identity checkpoint (Draft/HOLD)")
    predecessor, commit = route["predecessor_commit"], route["source_commit"]
    if predecessor != MEGAFLORA_PREDECESSOR:
        raise CompatibilityError("megaflora successor: predecessor must be the retained #823 source checkpoint")
    if type(commit) is not str or not re.fullmatch(r"[0-9a-f]{40}", commit) or commit == predecessor:
        raise CompatibilityError("megaflora successor: expected a full successor source commit")
    if route["mission"] != "MEGAFLORA-001" or route["disposition"] != "Draft/HOLD":
        raise CompatibilityError("megaflora successor: MEGAFLORA-001 Draft/HOLD is the only admitted disposition")
    pins = route["inputs_lf_sha256"]
    if not isinstance(pins, dict) or set(pins) != MEGAFLORA_INPUTS:
        raise CompatibilityError("megaflora successor: exact protected/generated source inventory required")
    prior_source = LABORATORY_SUCCESSOR.get("source_commit") if isinstance(LABORATORY_SUCCESSOR, dict) else None
    if type(prior_source) is not str or not re.fullmatch(r"[0-9a-f]{40}", prior_source):
        raise CompatibilityError("megaflora successor: earlier laboratory checkpoint is incomplete")
    if (not _is_ancestor(repository, prior_source, predecessor)
            or not _is_ancestor(repository, predecessor, commit)
            or not _is_ancestor(repository, commit, "HEAD")):
        raise CompatibilityError("megaflora successor: #823 checkpoint and source commit must remain in HEAD ancestry")
    before = {name: _retained_file(repository, predecessor, name) for name in LABORATORY_INPUTS}
    # The existing guard executes unchanged against its exact old source view.
    # If #823's custody is broken, the new family cannot waive that failure.
    with tempfile.TemporaryDirectory(prefix="catalogue-retained-823-") as directory:
        retained_root = Path(directory)
        for name, data in before.items():
            destination = retained_root / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(data)
        prior = laboratory_catalogue_successor(retained_root, lock, targets, repository)
    current = {}
    facts = [predecessor, commit, route["mission"], "Draft/HOLD", prior["source_commit"]]
    for name, expected_sha in sorted(pins.items()):
        if type(expected_sha) is not str or not re.fullmatch(r"[0-9a-f]{64}", expected_sha):
            raise CompatibilityError(f"megaflora successor: invalid LF SHA-256 for {name}")
        if sha(_retained_file(repository, commit, name)) != expected_sha:
            raise CompatibilityError(f"megaflora successor: pin differs from retained source: {name}")
        path = root / name
        if path.is_symlink() or not path.is_file():
            raise CompatibilityError(f"megaflora successor: required regular source unavailable: {name}")
        current[name] = path.read_bytes()
        if sha(current[name]) != expected_sha:
            raise CompatibilityError(f"megaflora successor: LF source-byte drift: {name}; a further identity checkpoint is required")
        facts.extend((name, expected_sha))
        if name in before:
            facts.append(sha(before[name]))
    _successor_record(repository, route["record"], facts)
    identity = megaflora_successor_facts(before, current)
    consumers = native_capability_consumers(root)
    if consumers != [NATIVE_CAPABILITY_CONSUMER]:
        raise CompatibilityError("megaflora successor: unadmitted native capability consumer(s): " + ", ".join(consumers))
    catalogue = _catalogue_json(current["materials/catalogue/catalogue.json"])
    generated = lf(current[NATIVE_CAPABILITY_HEADER]).decode("utf-8")
    for field, symbol in (("hard_surface", "kHardSurface"), ("granular_support", "kGranularSupport")):
        words = [0] * 4
        for row in catalogue["native"]["capabilities"]:
            if row[field]:
                words[row["id"] >> 6] |= 1 << (row["id"] & 63)
        match = re.search(rf"\b{symbol}\s*\{{\{{(.*?)\}}\}};", generated, re.S)
        actual = [] if match is None else re.findall(r"0x([0-9a-fA-F]{16})ULL", match[1])
        if [int(word, 16) for word in actual] != words:
            raise CompatibilityError(f"megaflora successor: generated {field} mask is stale or inferred")
    return {**identity, "predecessor_commit": predecessor, "source_commit": commit,
            "input_count": len(pins), "record": route["record"], "mission": route["mission"],
            "disposition": "Draft/HOLD", "runtime_execution": False, "prior_identity_successor": prior}


def check(root: Path = ROOT, lock_path: Path | None = None,
          baseline_repository: Path = ROOT, transitions=None) -> dict:
    with _retained_history(baseline_repository):
        return _check(root, lock_path, baseline_repository, transitions)


def _check(root: Path, lock_path: Path | None, baseline_repository: Path, transitions) -> dict:
    path = lock_path or root / LOCK
    actual_lock = read_lock(path)
    baseline = retained_sources(baseline_repository)
    expected_lock = build_lock(baseline)
    for key in expected_lock:
        if _canonical(actual_lock[key]) != _canonical(expected_lock[key]):
            raise CompatibilityError(f"{path}: /{key}: differs from immutable {BASELINE}; "
                                     "do not refresh away a compatibility failure")
    reviewed = REVIEWED_TRANSITIONS if transitions is None else transitions
    successor = None
    authored = root / "materials/catalogue/catalogue.json"
    document = _catalogue_json(authored.read_bytes()) if authored.is_file() else {}
    schema = document.get("schema_version")
    slots = document.get("native", {}).get("identity", {}).get("allocated_slots")
    # The schema successors replay #807's frozen predecessor. Later valid
    # World transitions cannot retroactively become that predecessor's bytes.
    # Authenticate the entire chain before selecting its historical view.
    targets = admitted_transitions(actual_lock, reviewed, baseline_repository,
        as_of=RENAISSANCE_PREDECESSOR if schema in (2, 3, 4, 5) else None)
    if transitions is None:
        admitted_transitions(actual_lock, MECHANICAL_DONOR_REVIEW_CHAIN, baseline_repository)
        admitted_transitions(actual_lock, PRESSUREFLOW_DONOR_REVIEW_CHAIN, baseline_repository)
    if schema is not None:
        if schema == 5 and slots == 329:
            import reaction_successor
            successor = reaction_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5 and slots == 318:
            import envelope_successor
            successor = envelope_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5 and slots == 310:
            import kiln_successor
            successor = kiln_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5 and slots == 302:
            import workshop_successor
            successor = workshop_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5 and slots not in (198, 235):
            import district_successor
            successor = district_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5 and slots == 235:
            # Run the previous roster's gate on its own source, with all earlier pins retained.
            import rest_successor
            successor = rest_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 5:
            import botanical_successor
            successor = botanical_successor.check(root, actual_lock, targets, baseline_repository, sys.modules[__name__])
        elif schema == 4:
            successor = megaflora_catalogue_successor(root, actual_lock, targets, baseline_repository)
        elif schema == 3:
            successor = laboratory_catalogue_successor(root, actual_lock, targets, baseline_repository)
        elif schema == 2:
            successor = catalogue_successor(root, actual_lock, targets, baseline_repository)
    current = {}
    for source in actual_lock["source_locks"]:
        name = source["path"]
        try:
            current[name] = (root / name).read_bytes()
        except OSError as exc:
            raise CompatibilityError(f"{name}: required legacy consumer unavailable: {exc}") from exc
        actual = sha(current[name])
        if successor is not None:
            continue  # Every source was authenticated at the explicit successor above.
        if name in targets and actual != targets[name]:
            raise CompatibilityError(f"{name}: LF source-byte drift ({source['role']}); expected reviewed "
                                     f"transition target {targets[name]}, got {actual}. "
                                     "A further edit needs its own reviewed transition")
        if name not in targets and actual != source["lf_sha256"]:
            raise CompatibilityError(f"{name}: LF source-byte drift ({source['role']}); "
                                     f"expected {source['lf_sha256']}, got {actual}. "
                                     "#353-A preserves this consumer; cutover/identity transition needs separate review "
                                     "(a behaviour-preserving edit may use a reviewed REVIEWED_TRANSITIONS entry)")
    for tree in ("native", "godot"):
        for source in sorted((root / tree).rglob("*")):
            if source.suffix not in {".h", ".hh", ".hpp", ".hxx", ".c", ".cc", ".cpp", ".cxx", ".inc", ".gd", ".gdshader"}:
                continue
            if not source.is_file():
                continue
            if re.search(rb"catalogue_shadow|material_catalogue_shadow|catalogue\.shadow\.(?:hpp|gd|json)|materials/catalogue/generated",
                         source.read_bytes()):
                raise CompatibilityError(f"{source.relative_to(root)}: production/native test imports shadow output; "
                                         "#353-A permits tooling consumers only")
    if successor is None:
        capability_route = native_capability_route(root, targets, baseline_repository)
    else:
        capability_route = {"consumer": NATIVE_CAPABILITY_CONSUMER,
                            "source_commit": successor["source_commit"],
                            "fields": ["hard_surface", "granular_support"],
                            "input_count": len(NATIVE_CAPABILITY_INPUTS), "identity_transition": True,
                            "record": successor["record"], "issue": 807, "disposition": "Draft/HOLD"}
    return {"status": "PASS", "baseline": BASELINE,
            "protected_sources": (len(MEGAFLORA_SOURCE_ROLES) if successor and successor["to_schema"] in (4, 5)
                                  else len(LABORATORY_SOURCE_ROLES) if successor and successor["to_schema"] == 3
                                  else len(SOURCE_ROLES) if successor else len(LEGACY_SOURCE_ROLES)),
            "catalogue_digest": catalogue_digest(current),
            "capability_digest": capability_digest(current["docs/reference/liquid-solver-capability-matrix.json"]),
            "fallback_slush_density": actual_lock["fallback_source_facts"]["slush_density"],
            "reviewed_transitions": copy.deepcopy(list(reviewed)),
            "reviewed_donor_forks": (copy.deepcopy(list(MECHANICAL_DONOR_TRANSITIONS))
                                      if transitions is None else []),
            "production_cutover": capability_route is not None,
            "generated_native_consumer": capability_route, "identity_successor": successor,
            "runtime_execution": False}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="candidate source root to validate")
    parser.add_argument("--check", action="store_true", help="explicit read-only mode (also the default)")
    args = parser.parse_args(argv)
    try:
        result = check(args.root.resolve())
    except CompatibilityError as exc:
        print(f"compatibility: {exc}", file=sys.stderr)
        return 1
    print(json.dumps(result, sort_keys=True, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
