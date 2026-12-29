"""Independent full-byte oracle for native LCB run and construction receipts.

Only struct/hashlib and explicit fixture inputs construct expected bytes. The
four physical hashes per source generation are measured native facts, not independent physics proof.
No C++ parsing, native invocation or native receipt decoding supplies encoding
expectations. --native-dir compares independently constructed complete bytes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[2]
VECTORS = ROOT / "docs/reference/liquid-run-receipt-vectors.json"
NATIVE = ROOT / "native/tests/liquid_run_receipt_vectors.inc"
RENAISSANCE_VECTORS = ROOT / "docs/reference/liquid-run-receipt-renaissance-vectors.json"
LABORATORY_VECTORS = ROOT / "docs/reference/liquid-run-receipt-renaissance002-vectors.json"
MEGAFLORA_VECTORS = ROOT / "docs/reference/liquid-run-receipt-megaflora-vectors.json"
MEGAFLORA2_VECTORS = ROOT / "docs/reference/liquid-run-receipt-megaflora002-vectors.json"
EXPANSION23_VECTORS = ROOT / "docs/reference/liquid-run-receipt-expansion23-vectors.json"
DISTRICT27_VECTORS = ROOT / "docs/reference/liquid-run-receipt-district27-vectors.json"
KILN27_VECTORS = ROOT / "docs/reference/liquid-run-receipt-kiln27-vectors.json"
ENVELOPE27_VECTORS = ROOT / "docs/reference/liquid-run-receipt-envelope27-vectors.json"
CURRENT_VECTORS = ROOT / "docs/reference/liquid-run-receipt-reaction28-vectors.json"
RENAISSANCE_NATIVE = ROOT / "native/tests/liquid_run_receipt_renaissance_vectors.inc"
LABORATORY_NATIVE = ROOT / "native/tests/liquid_run_receipt_renaissance002_vectors.inc"
MEGAFLORA_NATIVE = ROOT / "native/tests/liquid_run_receipt_megaflora_vectors.inc"
MEGAFLORA2_NATIVE = ROOT / "native/tests/liquid_run_receipt_megaflora002_vectors.inc"
EXPANSION23_NATIVE = ROOT / "native/tests/liquid_run_receipt_expansion23_vectors.inc"
DISTRICT27_NATIVE = ROOT / "native/tests/liquid_run_receipt_district27_vectors.inc"
KILN27_NATIVE = ROOT / "native/tests/liquid_run_receipt_kiln27_vectors.inc"
ENVELOPE27_NATIVE = ROOT / "native/tests/liquid_run_receipt_envelope27_vectors.inc"
CURRENT_NATIVE = ROOT / "native/tests/liquid_run_receipt_reaction28_vectors.inc"
CASES = ("controlled_native_scope", "exploratory", "caller_claims", "selected_region",
         "pressure_state_extension", "normalized_bound", "refused_attempt")
LIQUIDS = ((3, 1), (8, 2), (12, 2), (16, 2), (20, 2), (21, 2), (24, 2),
           (30, 2), (32, 2), (33, 2), (36, 2))
SETUP = {"kind": 1, "definition_schema": 1, "definition_digest": None, "seed": 7,
         "domain": [0, 0, 8, 8], "coverage": 1, "gaps": 63}
# Measured fixture facts from the combined-source native capture below.
# Parent captures remain historical and are never reattested as this source.
PHYSICAL_FACTS = {'captured_date': '2026-10-25',
 'platform': 'Windows x86_64',
 'compiler': 'LLVM-MinGW 20260826 UCRT, clang++23.1.0 -O1 C++20',
 'reserve_bytes': 1048576,
 'commit_bytes': 4096,
 'binary_sha256': 'ddc8ba937535b3071b124d78b167c8ac413cc3bde4acf27b21d612d98cdc64b0',
 'capture_receipt_sha256': 'a4360754d6ba76647f72efc1fc0e54e7f570cdadb122e190d95a7911c26e0a94',
 'source_base': 'dfa6d742bbeef75a9a8d927467f5b6c5d5aba1bb',
 'native_input_manifest_sha256': '76b842845d99f30b2513083a1415048d303af8aa59f02acaf22cc13a9275b8e1',
 'qualification': 'Four measured fixture physical hashes only; no receipt decoding or native bytes '
                  'supply Python encoding expectations. Historical parent facts retained '
                  'separately. Not published-runtime or independent physics proof.',
 'hash_version': 2,
 'hashes': {'empty': 5616549901072788646,
            'selected': 3978184822077514841,
            'pressure': 1353700890374999180,
            'normalized': 8248698509232541560}}

DEFAULT_CONFIG = {
    "water_semantics": [1, 8, 12, 0], "interaction": [1, 8, 9, 30],
    "geometry": [128, 32, 64, 2], "sleep_after_quiet_ticks": 3,
    "ambient_temperature": 200, "backend": 1, "workers": 1,
    "capacities": [64, 8, 4096, 4096, 4096, 1024],
    "maximum_explosion_radius": 64, "settled_discovery": [False, 4096, 0, False, 0],
    "diagnostics": [False, False, -1], "adhesion": True,
    "transport": {"version": 1, "configured": False, "materials": 81,
                  "horizontal": 2, "cadence": 1, "pair": [0, 0, 64, 8, 0, 1]},
}

# Frozen archive identity. The dated Windows facts and both historical artifacts
# remain byte-identical; they are not regenerated against a later catalogue.
HISTORICAL_IDENTITY = {'catalogue_digest': '82b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad3',
 'capability_matrix_digest': '33c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e237',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '3e40f970e3205853a43643b4163041935ccd64d8a018d35a7473c3f95a1d0375',
                             'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5'},
 'matrix_file_sha256': '3d7a471391ffa551d8580fd83625bdf3b40954adfa8f683045dd1e168abdcddb'}
HISTORICAL_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-vectors.json': '5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8',
 'native/tests/liquid_run_receipt_vectors.inc': 'e0b7c9ccedb6ae299cf1ec50090075722f48b750b2351c653b14f62a13dde538'}

# Explicit append-only successor inputs; this independent encoder does not parse
# the native descriptors to discover them. Transport schema v1 remains 81 entries.
RENAISSANCE_LIQUIDS = LIQUIDS + ((135, 2), (142, 2), (144, 2), (149, 2))
RENAISSANCE_PHYSICAL_FACTS = {'captured_date': '2026-11-30',
 'platform': 'Linux x86_64',
 'compiler': 'GCC 14.2.0 (Debian 14.2.0-19), -O1 C++20',
 'binary_sha256': 'aec2d24512b3f06f24a5f705b93d3a853533a66d6f5ad10d34cce0515054b9f3',
 'capture_receipt_sha256': '4dd2886c4904054440dfd0eecfba59836e72a8317a3dcfea9f18fa16a5003b18',
 'capture_facts_sha256': '5d242a094c86d92be075d169263a251431fdb82f3e4f73c7e6cd7a1ec5d14804',
 'source_base': '40cdf8e5fa12a57cd729460798ee4f44710a6c00',
 'local_integration_head': '8e73501872a4a6edbf8c6217441ec17f14c09a43',
 'native_input_manifest_sha256': '0426e24cbd7c691e2a239d9d2ed4553d9900e1f566c61f4c5e110eb8e379659f',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'f63b41909babf1eb95e248762e1af93d8883774b2a50eac2ed4e3db610e84482',
 'qualification': 'Four freshly measured native physical hashes; source-qualified Linux capture, not Windows '
                  'or published-runtime proof. Explicit cell/a/b/temperature and quantity tuple assertions '
                  'passed. Native receipt bytes do not supply Python encoding expectations.',
 'hash_version': 2,
 'hashes': {'empty': 13301273069652934230,
            'selected': 13033569700842941085,
            'pressure': 11846805113611583107,
            'normalized': 7776153657418781720}}


# The #813 successor is now a second frozen generation; preserve its measured facts.
RENAISSANCE_IDENTITY = {'catalogue_digest': 'e841ef5cf527d3069711b6931473833451502383dc2524c036b49022ecb263d6',
 'capability_matrix_digest': '9b2ad93f8963b43e788004c6161db8795f624d9eba56bca75d93e75f0ddca9f6',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': 'a4b6a985894d54806cf4354eadbb410dfe8c2abbe7188d961d3764e93f7c00f5',
                             'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5'},
 'matrix_file_sha256': '77fa9b7ae98176d73da11a2ee0d699ff0172be43fd3a2a601adff32853fba4b4'}
RENAISSANCE_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-renaissance-vectors.json': '4674cdfe1b0edd8739d3296655816a1c1e3235699f88ff378299c67d67285ef4',
 'native/tests/liquid_run_receipt_renaissance_vectors.inc': '5cd8a6fbb09a9e1b642dfe795959267aa44048b90138d30ca9518803455c1980'}
LABORATORY_LIQUIDS = RENAISSANCE_LIQUIDS + ((161, 2),)
LABORATORY_PHYSICAL_FACTS = {'binary_sha256': '967c37753f398c88d1b841f1164bee0ca50e4a966da44fb1535d743dbbfc709e',
 'capture_facts_sha256': 'a9b6342d061d35cf7b6044daf956fc71d4c0a7f2b74b3a65ad7358a51cb4f38c',
 'captured_date': '2026-11-30',
 'compiler': 'GCC 14.2.0 (Debian 14.2.0-19), -O1 C++20',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'hash_version': 2,
 'hashes': {'empty': 9384576763624273445,
            'selected': 15618307262190297306,
            'pressure': 8973545096021508751,
            'normalized': 10402616346237542173},
 'native_input_manifest_sha256': '969c6c9a084e5396e1c955f0c685a935edd7ad8396fbfdf91a1bc2d409b3220e',
 'platform': 'Linux x86_64',
 'qualification': 'Four freshly measured native physical hashes only, with '
                  'explicit cell/a/b/temperature, quantity, transport and '
                  'liquid-count assertions. Linux source capture, not Windows '
                  'or published-runtime proof. Native receipt bytes do not '
                  'supply Python encoding expectations.',
 'source_base': 'b9f3e0f579a63b286a9cbf77968578debb0988c0',
 'source_status': 'MATERIAL-RENAISSANCE-002 working-source capture; exact '
                  'inputs authenticated by native_input_manifest_sha256'}


# The #823 generation remains frozen; landscape flora adds no liquid identity.
LABORATORY_IDENTITY = {'catalogue_digest': '762f1f670e865afb14fbe1bb3d39a6d2a3935b66c4748f5845ee124d576de9b8',
 'capability_matrix_digest': 'ed3dfdf861a2ab721bb329851eac2dbd1a9f88b0d2097b87beeaeab2e7368c14',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '58f073bc0d4c654c7e9945002534720086090f0ac48f4cb7cfa6473ffe873fd4',
                             'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5'},
 'matrix_file_sha256': 'ebd4657b54f42f56b8a25da6c6da6b53644ebb161583a53dc1100057b5ca8e58'}
LABORATORY_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-renaissance002-vectors.json': '100828667411ac1beec44d6925ff7565df09074d241ab4e4552949e45ff3eec6',
 'native/tests/liquid_run_receipt_renaissance002_vectors.inc': '9dbe47456c8b565c048b74d8f619b6d6c78c2627811b9d82c8b6323ad89914df'}
MEGAFLORA_LIQUIDS = LABORATORY_LIQUIDS
MEGAFLORA_PHYSICAL_FACTS = {'captured_date': '2026-12-01',
 'platform': 'Linux x86_64',
 'compiler': 'g++ (Debian 14.2.0-19) 14.2.0, -O2 C++20; source-matched final World and support objects',
 'binary_sha256': '1592cb07df2acddac9dc3a783fe607bd2281abd92c053bfcce96ca4ae85b8de1',
 'capture_facts_sha256': '016028804d115f84c93f1ab48d763e8d68ac7d3851407b241a1e50f69965308f',
 'native_input_manifest_sha256': '6309f6cbdd9a0b753ae5ddb15089a16a9b8e527a57c9b1a06bc5cddeb8d485fb',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'source_commit': '3fe916bd53f6bb1dd14254d8f9583be878498e06',
 'hash_version': 2,
 'hashes': {'empty': 9135981191628452532,
            'selected': 18089295322736675543,
            'pressure': 15641646826887013458,
            'normalized': 15626805855661448898},
 'qualification': 'Four freshly measured native physical hashes with unchanged explicit cell/a/b/temperature, '
                  'quantity, transport and sixteen-liquid assertions. Local cloud Linux source capture, not '
                  'Windows, owner physical acceptance, or published-runtime proof. Native receipt bytes do not '
                  'supply Python encoding expectations.'}

# MEGAFLORA-001 remains frozen; the second generation adds no liquid identity.
MEGAFLORA_IDENTITY = {'catalogue_digest': '44002c6d34f00228158d7b20bf39b7770c460d1ece62ab598a2fc085ff746cfa',
 'capability_matrix_digest': '3b25b913130802fa005eb33db1cd9c8a15d1cddb7d14f995886b3bbf5f9c0216',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '5f0de8fa930ff70fc5fd8bf80c35156b23657ae4ba5fd123e2e90f61e53b24f3',
                             'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5'},
 'matrix_file_sha256': '4982f8058cc36b18d20ce55b7c39da904c392e87af35c6c8ec55f8533fc8ab89'}
MEGAFLORA_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-megaflora-vectors.json': 'd277645d06e33fd90cc25e8116a7b75b1652d3a05070151bf603929c8f75bcb6',
 'native/tests/liquid_run_receipt_megaflora_vectors.inc': 'f8914706f4dfcb90fe4c7d51475a81c4880004b63a210e158ed7859c62cccfbf'}
MEGAFLORA2_LIQUIDS = MEGAFLORA_LIQUIDS
MEGAFLORA2_PHYSICAL_FACTS = {'captured_date': '2026-12-02',
 'platform': 'Linux x86_64',
 'compiler': 'g++ (Debian 14.2.0-19) 14.2.0, -O2 C++20; source-matched World and support objects',
 'binary_sha256': '956d94a291afbc0762d339d4816e4a0ec53d5c797bf9ec2a6ea2d4433bfdefc4',
 'capture_facts_sha256': '5d7e9c6498d103c7dabc658ed77b9e808d5b412edff43a76f6ad3a37843231b0',
 'native_input_manifest_sha256': 'fae5a84bf10962261286446223fdf2c09383704b18557b9f8b9e15f01900540a',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'source_commit': 'f15bf6dd008192678fbba2e34576e7acba4f19ab',
 'source_status': 'MEGAFLORA-002 committed native source; every native input matched source_commit before '
                  'capture; receipt-generator and test changes are outside the measured native inputs',
 'hash_version': 2,
 'hashes': {'empty': 10701034715063548882,
            'selected': 1238953197023182457,
            'pressure': 921041759269793297,
            'normalized': 5927652809069489044},
 'qualification': 'Four freshly measured native physical hashes with unchanged explicit '
                  'cell/a/b/temperature, quantity, transport and sixteen-liquid assertions. Local cloud '
                  'Linux source capture, not Windows, owner physical acceptance, or published-runtime proof. '
                  'Native receipt bytes do not supply Python encoding expectations.'}

# MEGAFLORA-002 is frozen too. MATERIAL-EXPANSION-23 appends 37 materials, no liquid among them, and
# one kernel rule row in the quantity ledger.
MEGAFLORA2_IDENTITY = {'catalogue_digest': 'ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257d',
 'capability_matrix_digest': 'c957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '573ddc76efc087bdc589126870b8bc5e251b3dbe59690b9cb75460877ab77dfc',
                             'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5'},
 'matrix_file_sha256': '67e719b04eef3befd465e3272ec48a2cac5e625259a5116972d2f27470dc6c5f'}
MEGAFLORA2_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-megaflora002-vectors.json': '22a4f42c3da4959e4c6a0cf1e68e70c1dab73611ba2cfbaa769a784182e325f2',
 'native/tests/liquid_run_receipt_megaflora002_vectors.inc': '89e8750af363dd72cb76676cafe1f136e1e281cbe3e73f33aeb449872ff41e28'}
EXPANSION23_LIQUIDS = MEGAFLORA2_LIQUIDS
EXPANSION23_PHYSICAL_FACTS = {'captured_date': '2026-12-23',
 'platform': 'Linux x86_64',
 'compiler': 'g++ (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0, -O2 C++20',
 'binary_sha256': '2ce170deedff5c37223b3669b2e3f578360b695bdeb82ec3b42ff678c405d864',
 'capture_facts_sha256': 'f3543f772fe9b0727f43c7d4cbc98f0b675b21ce5ec4fb30e948728ea7d981a1',
 'native_input_manifest_sha256': 'c52b15cee21f70f0eb041a1d7f5dcac0ea04daa5991d4dc17b851ee6490e2b52',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'source_status': 'MATERIAL-EXPANSION-23 working source on a local branch; the manifest hash is over the '
                  'sorted native/src and native/include/cybersand bytes',
 'rule_slots': 20,
 'hash_version': 2,
 'hashes': {'empty': 18391531917039996471,
            'selected': 17673589983453703160,
            'pressure': 2742514151884322870,
            'normalized': 12196138475499753495},
 'qualification': 'Four freshly measured native physical hashes with the unchanged cell, quantity, transport '
                  'and sixteen-liquid assertions. Local WSL source capture, not Windows, owner acceptance or '
                  'published-runtime proof. Native receipt bytes do not supply Python encoding expectations.'}

EXPANSION23_IDENTITY = {'catalogue_digest': '008bbca36b6a1276b3835f2ce86786931c811ccd8f227cabe7c130960e2f335d',
 'capability_matrix_digest': '8954ae3b85006c07509ba7caa6f264bb62449e5c0865f920da17d2e2265f1d43',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '9898e4082df0194ac9ba9552b42f9b40bca041273c334eeac60272240ba9e322',
                             'native/include/cybersand/interaction_rules.hpp': '8ff3245a08d7ceea1b1f60026c5a6999fc62880174a3e2604108a00c74265d2e'},
 'matrix_file_sha256': 'bf50d2cbe39d0ff76fb392242848b2dc13072e8d62e78a5cdb4c968ac0707e7c'}
EXPANSION23_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-expansion23-vectors.json': 'ddb266d9a76fc2c8387361206a8efc5bf490ba19c9d2f49776e7a8d4bdaec42a',
 'native/tests/liquid_run_receipt_expansion23_vectors.inc': '6106dcc1942b130d3cbe7c5c5b8b4287063245ebfdefa10f4c151a06d6729b8d'}
DISTRICT27_LIQUIDS = EXPANSION23_LIQUIDS
DISTRICT27_PHYSICAL_FACTS = {'captured_date': '2026-12-27',
 'platform': 'Windows x86_64',
 'compiler': 'MSVC 19.44, /O2 /MT C++20',
 'binary_sha256': 'd715bbfa05c2418ec385ad47a829695fccf0705dec7c8656ada62db6e0ae78cb',
 'corroborating_compiler': 'MinGW GCC 14.2.0, -O2 C++20',
 'corroborating_binary_sha256': '298325fe2004890f835946ad12faf2fea3dfeb65c18c1fcd277b31b30e3236b7',
 'capture_facts_sha256': 'd38e09b3a319d9cbb6e5c6f34279da0f22e3ef89bacabd6a9770c75b3426d3bf',
 'capture_line_endings': 'CRLF',
 'source_commit': 'ffe9ac007772a5d7c8c25fb58527cc8df1282e94',
 'native_source_tree': '3245ce443dddac5f102d960400cbd70c524ffb49',
 'native_include_tree': '1fbc3c9163e236701a55ad05c3e38f1e78ffcf5e',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'rule_slots': 20,
 'hash_version': 2,
 'default_policy_sha256': 'd1ca57504e841aadba6323e549430c95c60b495f88c8ecc11d7a0b174ac0a65d',
 'pressure_policy_sha256': '9aee1655596a60a24e5f74f6b50ac1f5ee14f8746284adbbdaef7b071e3ec99a',
 'hashes': {'empty': 10141558055821231911,
            'selected': 13909699376870806260,
            'pressure': 12944481160357486218,
            'normalized': 12205550284855967619},
 'qualification': 'Four tick-zero World observations with identical probe output across the two Windows compilers. The '
                  'independent codec receives no native receipt bytes.'}

DISTRICT27_IDENTITY = {'catalogue_digest': '12b73b66d44dfd357e94b12575279341b16d1d778026c84702c5524a3697d633',
 'capability_matrix_digest': 'd691892f5608600b276b21d26ccd279b12b1e8a2db4a4782df65d7f134a7602f',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': 'de65278aaed8b6849388f272b2768b8e77b0298af0da08efc83751b4c78da422',
                             'native/include/cybersand/interaction_rules.hpp': '8ff3245a08d7ceea1b1f60026c5a6999fc62880174a3e2604108a00c74265d2e'},
 'matrix_file_sha256': 'f3aa588221433ce7999824047ce75a61e417a06ec351c17a8844c7ad2ac85225'}
DISTRICT27_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-district27-vectors.json': 'd0decd4abff99fae1728606b3c432372449d306041a1e325b3ee324884fdebe2',
 'native/tests/liquid_run_receipt_district27_vectors.inc': '70fe2699b1a0191fd5b0d81773c92cc989ad17efa3c362e5bbf03cf0789d2845'}
KILN27_LIQUIDS = DISTRICT27_LIQUIDS
KILN27_PHYSICAL_FACTS = {'captured_date': '2026-12-27',
 'platform': 'Windows x86_64',
 'compiler': 'MSVC 19.44, /O2 /MT C++20',
 'binary_sha256': '59d981e630f5507e00e711e30435f4eb03b43a8a736ae1ce6934ae0413e5af59',
 'corroborating_compiler': 'MinGW GCC 14.2.0, -O2 C++20',
 'corroborating_binary_sha256': 'bd39a650bb7f1c2d2549bd315e37d800280952f67d506c7be6604bc9823a3898',
 'capture_facts_sha256': '4be5a1f3c6231b2bc71e1b17648b22e0537dbb22087d57335e33b4992743d9c7',
 'capture_line_endings': 'CRLF',
 'linux_capture_lf_sha256': '49d54bcd236bd9b25043c3d8a9caddeda666932a3bda6a600092b58f0e85e003',
 'source_commit': '03ac349da243b78ef6247c4ca0e66a0179a98255',
 'native_source_tree': '9970745adb182409287e98211982076f5ceeeb9f',
 'native_include_tree': '7cad5115662ae7b2b1d54628669331190dcafe10',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'rule_slots': 20,
 'material_slots': 512,
 'hash_version': 2,
 'default_policy_sha256': '4869ff58100fa1667b34b6214de8fb6293c9c3d47eb10373e807718e70516d38',
 'pressure_policy_sha256': '1181ca94c8fe5762beb01cd6b87ad4f80b88b050634872262cfd17a9ee8f2299',
 'hashes': {'empty': 11549782230002269368,
            'selected': 5971033837854877439,
            'pressure': 4472787911710935548,
            'normalized': 5889141630023430434},
 'qualification': 'Four fresh tick-zero World fixtures agree across the two Windows compilers and Linux GCC '
                  '13.3.0 after line-ending normalization. Only the measured physical hashes enter the '
                  'independent codec.'}


KILN27_IDENTITY = {'catalogue_digest': '1923708b3f19322650cc3786108a0329da35e7c387a25253052775d3608d4e26',
 'capability_matrix_digest': 'f9492991b9feb9fa523d9c9508b892faa8d25fce344acb533581745c5f15d976',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '0c58372b33315b97b0f837b2cc4b16b5037c5c3ad5ec12a9b1866b71207f3f62',
                             'native/include/cybersand/interaction_rules.hpp': 'd62aef5ea7d9dd06b74e90a009d50a6f9a882e13067d13723d875c349ac690e7'},
 'matrix_file_sha256': '5d6bbdad9876beda4a24a5ed3a7eef9991c216e2867e8f09371d1ef6a87680e4'}
KILN27_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-kiln27-vectors.json': '0fb82367e66a0841f792e42bb8e4dce2a11e1736514bac470c3b7c77181de48e',
 'native/tests/liquid_run_receipt_kiln27_vectors.inc': 'f8f62736a1bc878ee55d2e8e173e8ca98aae2197d676d7d447cdb7e0cd69dda5'}
ENVELOPE27_LIQUIDS = KILN27_LIQUIDS
ENVELOPE27_PHYSICAL_FACTS = {'captured_date': '2026-12-27',
 'platform': 'Windows x86_64',
 'compiler': 'MSVC 19.44, /O2 /MT C++20',
 'binary_sha256': 'a4672746df2e4ef8898429ace55aae11b369d7a05c19762e1b89c2efe38cec0d',
 'corroborating_compiler': 'Linux WSL GCC 13.3.0, -O1 C++20',
 'corroborating_binary_sha256': '803d92d82843914b59b0776eaac5f82b397df091dfc583ec22a54b34974c892f',
 'capture_facts_sha256': '475dd135dd95530681f699cbb88f1b742c2b5578fac1367fa3ddea0190572ee5',
 'linux_capture_lf_sha256': '1c81c95b8c0567c24e1eb506b7f9e5876cc1bbc76e8ec9eee2f2c99e048fb29e',
 'source_commit': '8fe9a4352f845cd14d6c2d896694defacb753c61',
 'native_source_tree': '809eb50b143190b8dc1892e02641f4977b5ef2bc',
 'native_include_tree': 'c567f0547dd3d1762ea2fdbb99753425255e8e5b',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'rule_slots': 20,
 'material_slots': 512,
 'hash_version': 2,
 'default_policy_sha256': '2bcd099d9edf8b9524f384b5e99e4da7489385c9bad9a0a1fa49667690db1e2c',
 'pressure_policy_sha256': '152c78d783d9e82084366e87eca0bffa2afaa6dbd8cf85670232ff8bece3cbb9',
 'hashes': {'empty': 3885949870585771233,
            'selected': 11487483614250989186,
            'pressure': 4963347608618589293,
            'normalized': 13289120522639118573},
 'qualification': 'Four measured tick-zero Worlds agreed across Windows MSVC and Linux GCC after '
                  'LF normalization. Only the four physical hashes enter the independent byte '
                  'encoder.'}


ENVELOPE27_IDENTITY = {'catalogue_digest': '8d4ae215da885faf9c0ddefad1d2ec37d90112945b59b0331e294bb00e8c3e6b',
 'capability_matrix_digest': '37d296a3f35adc86a1b8dcea179024a6b0440126b54e0a7ffff85820e8cc51b2',
 'catalogue_source_sha256': {'native/include/cybersand/material.hpp': '345fce1596bbf4bf87cd78fa756755cb1f5aa88f08747d304815af2c7a6aa6a2',
                             'native/include/cybersand/interaction_rules.hpp': 'd62aef5ea7d9dd06b74e90a009d50a6f9a882e13067d13723d875c349ac690e7'},
 'matrix_file_sha256': 'a555f328e1685912c926ef86a1dcbfce0345c763f0d3722083d9e190e9f0dfdb'}
ENVELOPE27_ARTIFACT_SHA256 = {'docs/reference/liquid-run-receipt-envelope27-vectors.json': 'b35413db2863d14679d295c59b5bcca152e434f10e8fcd0e40db9fae8bfa78fe',
 'native/tests/liquid_run_receipt_envelope27_vectors.inc': '691e7e9e5b3c4e8d0fae371e718bdc2526c9c29496ec58be95f672e956042689'}
CURRENT_LIQUIDS = ENVELOPE27_LIQUIDS
CURRENT_PHYSICAL_FACTS = {'captured_date': '2026-12-28',
 'platform': 'Windows x86_64',
 'compiler': 'MSVC 19.44, /O2 /MT C++20',
 'binary_sha256': '3639f9e7c3bb700d09c87692d5fa60cc029ba9668e70ed4b7b850c8db2d63659',
 'corroborating_compiler': 'Linux WSL GCC 13.3.0, -O1 C++20',
 'corroborating_binary_sha256': 'a93181d4e9a49ec381ae6e8604fedd965a822561430e84d95d13c3c99b39777f',
 'capture_facts_sha256': '2e46cb371edbd1b576506368d7b12f42f94318e0a2ba07ab12a9a6858f711791',
 'linux_capture_lf_sha256': '87e56f35059ec9f86d0f6de0fd257f4fdc7c36b1b563ede69542024c27e2e6d4',
 'source_commit': '7318f9b5c98c4df4a1c02ba3f6d24851d5903c5c',
 'native_source_tree': '534a8ae6ae4fc870fcd0358c5737035df77b116c',
 'native_include_tree': 'ca7de0274cdda6031cdb0fc4efc0ec9e58236f3c',
 'fixture_source_path': 'native/tests/liquid_run_receipt_facts_probe.cpp',
 'fixture_source_sha256': 'd866b116365590d32b7751b33438a3392225f23efcf1b2dae2d4e871fdce5ea9',
 'rule_slots': 20,
 'material_slots': 512,
 'hash_version': 2,
 'default_policy_sha256': 'cab58e0450f9c51c299000370f6ef3d4558a8f454ef84defaa3d218eaf50eeda',
 'pressure_policy_sha256': 'c0293a5ebbe5236b8f2abfe790252044c5a2d400c582a87fa4bda244c3dc9f16',
 'hashes': {'empty': 4955693696234540033,
            'selected': 17944990760333943938,
            'pressure': 18414452311000613927,
            'normalized': 16641045828089265633},
 'qualification': 'Four measured tick-zero Worlds agreed across Windows MSVC and Linux GCC after '
                  'LF normalization. Only the four physical hashes enter the independent byte '
                  'encoder.'}


def p(fmt, *values):
    return struct.pack("<" + fmt, *values)


def sha(value):
    return hashlib.sha256(value).digest()


def text(value):
    encoded = value.encode("ascii")
    if len(encoded) > 4096:
        raise ValueError("text capacity")
    return p("I", len(encoded)) + encoded


def words(values):
    if len(values) > 4096:
        raise ValueError("policy capacity")
    return p("I", len(values)) + b"".join(p("i", item) for item in values)


def current_identities():
    # Hash the documented source identities as raw LF-normalized bytes; no C++
    # encoding/defaults are parsed or imported into this independent codec.
    catalogue = hashlib.sha256(b"lcb-material-catalogue-v1\0")
    source_hashes = {}
    for relative in ("native/include/cybersand/material.hpp", "native/include/cybersand/interaction_rules.hpp"):
        data = (ROOT / relative).read_bytes().replace(b"\r\n", b"\n")
        source_hashes[relative] = hashlib.sha256(data).hexdigest()
        catalogue.update(p("I", len(relative)) + relative.encode("ascii") + p("I", len(data)) + data)
    matrix = (ROOT / "docs/reference/liquid-solver-capability-matrix.json").read_bytes().replace(b"\r\n", b"\n")
    return {"catalogue_digest": catalogue.hexdigest(),
            "capability_matrix_digest": hashlib.sha256(b"lcb-capability-matrix-v1\0" + matrix).hexdigest(),
            "catalogue_source_sha256": source_hashes, "matrix_file_sha256": hashlib.sha256(matrix).hexdigest()}


def assignments(pressure=False, liquids=LIQUIDS):
    return [(material, 3 if pressure and material == 3 else family, 0) for material, family in liquids]


def policy_hash(identity, pressure=False, liquids=LIQUIDS):
    result = b"lcb-liquid-policy\0" + p("H", 1)
    result += bytes.fromhex(identity["catalogue_digest"]) + bytes.fromhex(identity["capability_matrix_digest"])
    applied = assignments(pressure, liquids)
    result += p("H", len(applied)) + b"".join(p("HBB", *item) for item in applied)
    return sha(result + p("BH", 0, 0))


def policy_request(identity, pressure=False, liquids=LIQUIDS):
    result = [0x4C435057, 1, 1]
    for name in ("catalogue_digest", "capability_matrix_digest"):
        for value in struct.unpack(">8I", bytes.fromhex(identity[name])):
            result.append(value if value < 2**31 else value - 2**32)
    result.append(len(liquids))
    for item in assignments(pressure, liquids):
        result.extend(item)
    return result + [0, 0]


def descriptor(value=SETUP):
    kind, schema, definition = value["kind"], value["definition_schema"], value["definition_digest"]
    x, y, width, height = value["domain"]
    coverage, gaps = value["coverage"], value["gaps"]
    if kind not in (1, 2) or schema != (2 if kind == 2 else 1):
        raise ValueError("setup kind/schema")
    if not 1 <= width <= 1024 or not 1 <= height <= 1024 or x + width - 1 >= 2**63 or y + height - 1 >= 2**63:
        raise ValueError("setup domain")
    if coverage not in (1, 2) or (coverage == 2 and definition is None) or gaps & ~63:
        raise ValueError("setup coverage")
    if coverage == 1 and gaps & 31 != 31:
        raise ValueError("payload cannot cover non-cell setup")
    if (kind == 2 or coverage == 2) and not gaps & 32:
        raise ValueError("registered collection remains unverified")
    return p("BHB", kind, schema, definition is not None) + (bytes.fromhex(definition) if definition else b"") + \
        p("QqqIIBI", value["seed"], x, y, width, height, coverage, gaps)


def payload_bytes(cells):
    return text("cybersand-lcb-final-cell-payload-v1") + p("HBhqqIIQ", 1, 8, 200, 0, 0, 8, 8, len(cells)) + \
        b"".join(p("qqBHBh", *cell) for cell in cells)


def setup_hash(payload, setup=SETUP):
    return sha(text("cybersand-prepared-setup-v1") + p("H", 1) + descriptor(setup) + payload)


def normalization_values():
    before_cells = [(1, 1, 3, 127, 0, 200), (2, 1, 3, 128, 0, 200)]
    after_cells = [(2, 1, 3, 255, 0, 200)]
    before, after = sha(payload_bytes(before_cells)), sha(payload_bytes(after_cells))
    setup_before, setup_after = setup_hash(before), setup_hash(after)
    totals = [1, 1, 0, 127, 127, 0, 255, 255]
    receipt = text("cybersand-water-normalization-receipt-v1") + p("H", 1) + text("water-normalize-v1")
    receipt += p("HBQQ", 1, 8, 7, 7) + setup_before + setup_after + before + after + p("QQQQQqQQ", *totals)
    return {"before_cells": before_cells, "after_cells": after_cells, "before": before, "after": after,
            "setup_before": setup_before, "setup_after": setup_after, "totals": totals, "hash": sha(receipt),
            "canonical": receipt}


def transport_hash():
    value = DEFAULT_CONFIG["transport"]
    result = text("cybersand-transport-receipt-v1") + p("HB", value["version"], value["configured"])
    result += bytes([value["horizontal"]]) * value["materials"] + bytes([value["cadence"]]) * value["materials"]
    return sha(result + bytes(value["pair"]) * value["materials"]**2)


def quantity_facts(normalized=False, rule_slots=19, material_slots=256):
    result = p("HBQQQ", 1, 8, 255 if normalized else 0, 255 if normalized else 0, 0)
    result += p("H", 6)
    result += p("QQ", 127, 127) if normalized else p("QQ", 0, 0)
    result += p("QQ", 0, 0) * 5
    result += p("H", 56) + p("QQQ", 0, 0, 0) * 56
    result += p("H", rule_slots) + p("QQ", 0, 0) * rule_slots
    # Receipt quantities always enumerate both complete counter arrays.
    # The sparse physical-state save format is a separate codec.
    result += p("H", material_slots)
    counts = [int(normalized and material == 3) for material in range(material_slots)]
    result += b"".join(p("Q", count) for count in counts) * 2
    result += p("B", normalized)
    if normalized:
        n = normalization_values()
        result += p("BQQQQ", 8, 255, 127, 127, 255)
        result += n["setup_before"] + n["setup_after"] + n["before"] + n["after"] + p("B", 1) + n["hash"]
    return result


def native(case, identity, liquids=LIQUIDS, physical_facts=PHYSICAL_FACTS):
    selected = case == "selected_region"
    normalized = case == "normalized_bound"
    pressure = case == "pressure_state_extension"
    config = DEFAULT_CONFIG
    result = p("B", 1) + policy_hash(identity, pressure, liquids)
    result += bytes.fromhex(identity["catalogue_digest"]) + bytes.fromhex(identity["capability_matrix_digest"])
    result += words(policy_request(identity, pressure, liquids)) + p("BBBB", *config["water_semantics"]) + transport_hash()
    result += p("IBBI", *config["interaction"])
    result += p("iiiiIhBI", *config["geometry"], config["sleep_after_quiet_ticks"], config["ambient_temperature"],
                config["backend"], config["workers"])
    result += p("QQQQQQ", *config["capacities"])
    result += p("iBQQBQBBhB", config["maximum_explosion_radius"], *config["settled_discovery"],
                *config["diagnostics"], config["adhesion"])
    result += p("B", 2 if selected else 1)
    if selected:
        result += p("qqqqqqqq", 0, 0, 8, 8, 0, 0, 0, 0)
    result += p("B", 2 if selected else 1)  # native selected core range
    if selected:
        result += p("qqqq", 0, 0, 0, 0)
    result += p("B", 1)  # no applied range latched before first tick
    measured = physical_facts["hashes"]["pressure" if pressure else "selected" if selected else
                                         "normalized" if normalized else "empty"]
    result += p("QQBIQB", 0, 0, 1, physical_facts["hash_version"], measured, pressure)
    if pressure:
        result += p("BHHB", 3, 1, 0, 0)
    result += p("B", pressure)
    if pressure:
        result += p("HBi", 1, 1, 32)
    return result + quantity_facts(normalized, physical_facts.get("rule_slots", 19),
                                   physical_facts.get("material_slots", 256))


def normalization_binding():
    n = normalization_values()
    return p("H", 1) + text("water-normalize-v1") + p("H", 1) + n["hash"] + n["before"] + n["after"] + \
        n["setup_before"] + n["setup_after"] + p("QQB", 7, 7, 8) + p("QQQQQqQQ", *n["totals"])


def claims(case):
    if case != "caller_claims":
        return p("BB", 0, 0)
    return p("BB", 1, 1) + text("1" * 40) + p("B", 1) + text("2" * 40) + p("B", 0) + \
        p("BB", 1, 1) + bytes([0x33]) * 32 + p("BB", 2, 1) + text("4.7.stable.official.5b4e0cb0f")


def canonical(case, identity, liquids=LIQUIDS, physical_facts=PHYSICAL_FACTS):
    if case == "refused_attempt":
        request = policy_request(identity, liquids=liquids)
        request[21] = 4
        request[22] = 1
        request_hash = sha(text("cybersand-construction-request-v1") + p("HB", 1, 1) + words(request))
        payload = sha(payload_bytes([]))
        return text("cybersand-construction-attempt-v1") + p("HQBB", 1, 5, 1, 1) + request_hash + words(request) + \
            p("BBBH", 1, 7, 1, 3) + text("cached for inertial_cellular_v1") + text("") + \
            native(case, identity, liquids, physical_facts) + descriptor() + payload + setup_hash(payload)
    normalized = case == "normalized_bound"
    payload = sha(payload_bytes(normalization_values()["after_cells"] if normalized else []))
    result = text("cybersand-run-receipt-v1") + p("HBBIQQ", 1, 2 if case == "exploratory" else 1, 1, 15, 1, 0)
    result += words(policy_request(identity, case == "pressure_state_extension", liquids)) + native(case, identity, liquids, physical_facts)
    result += descriptor() + payload + setup_hash(payload) + p("B", normalized)
    if normalized:
        result += normalization_binding()
    return result + p("BBBII", 1, case == "selected_region", 0, 60, 1) + claims(case)


def render(identity, liquids=LIQUIDS, physical_facts=PHYSICAL_FACTS):
    vectors = []
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py; do not edit.\n"
    native_text += "// Complete independent bytes/inputs: docs/reference/liquid-run-receipt-vectors.json\n"
    for name in CASES:
        value = canonical(name, identity, liquids, physical_facts)
        digest = hashlib.sha256(value).hexdigest()
        vectors.append({"name": name, "byte_length": len(value), "sha256": digest, "canonical_hex": value.hex()})
        native_text += "{" + json.dumps(name) + ", " + json.dumps(digest) + "},\n"
    document = {"schema": 1, "status": "Native value receipts; host setup/execution and source/runtime provenance remain unverified",
                "oracle": "Independent Python struct/hashlib expected bytes; native tests compare frozen SHA256 identities",
                "current_identity_facts": identity, "measured_physical_facts": physical_facts,
                "fixture_inputs": {"liquids": liquids, "setup": SETUP, "config": DEFAULT_CONFIG,
                                   "normalization_before_cells": normalization_values()["before_cells"],
                                   "normalization_after_cells": normalization_values()["after_cells"],
                                   "normalization_totals": normalization_values()["totals"],
                                   "selected_region": [0, 0, 8, 8], "selected_cores": [0, 0, 0, 0],
                                   "applied_cores_at_tick0": None, "run_generation": 1,
                                   "attempt_generation": 5, "pressure_parameters": [1, True, 32],
                                   "source_claim": ["1" * 40, "2" * 40, None],
                                   "runtime_claim": ["33" * 32, 2, 1, "4.7.stable.official.5b4e0cb0f"],
                                   "execution": [1, False, False, 60, 1], "quantity_shape": [1, 6, 56, physical_facts.get("rule_slots", 19),
                                       physical_facts.get("material_slots", 256)]},
                "vectors": vectors}
    return json.dumps(document, indent=1) + "\n", native_text


def render_renaissance(identity):
    document_text, pairs = render(identity, RENAISSANCE_LIQUIDS, RENAISSANCE_PHYSICAL_FACTS)
    document = json.loads(document_text)
    document["schema"] = 2  # Oracle envelope only; native receipt encoding stays v1.
    document["generation"] = "MATERIAL-RENAISSANCE-001"
    document["historical_artifact_sha256"] = HISTORICAL_ARTIFACT_SHA256
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py --write; do not edit.\n"
    native_text += "// Current-source oracle: docs/reference/liquid-run-receipt-renaissance-vectors.json\n"
    native_text += "static constexpr std::pair<std::string_view,std::string_view> kRenaissanceReceiptVectors[]{\n"
    native_text += "\n".join(pairs.splitlines()[2:]) + "\n};\n"
    native_text += "// Historical source request is a refusal control, not a current default.\n"
    native_text += "static constexpr std::int32_t kHistoricalReceiptDefaultRequest[]{\n"
    request = policy_request(HISTORICAL_IDENTITY)
    for start in range(0, len(request), 8):
        native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
    native_text += "};\n"
    return json.dumps(document, indent=1) + "\n", native_text


def render_laboratory(identity):
    document_text, pairs = render(identity, LABORATORY_LIQUIDS, LABORATORY_PHYSICAL_FACTS)
    document = json.loads(document_text)
    document["schema"] = 3  # Oracle envelope only; native receipt encoding stays v1.
    document["generation"] = "MATERIAL-RENAISSANCE-002"
    document["historical_artifact_sha256"] = HISTORICAL_ARTIFACT_SHA256
    document["renaissance_artifact_sha256"] = RENAISSANCE_ARTIFACT_SHA256
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py --write; do not edit.\n"
    native_text += "// Current-source oracle: docs/reference/liquid-run-receipt-renaissance002-vectors.json\n"
    native_text += "static constexpr std::pair<std::string_view,std::string_view> kLaboratoryReceiptVectors[]{\n"
    native_text += "\n".join(pairs.splitlines()[2:]) + "\n};\n"
    native_text += "// Historical source request is a refusal control, not a current default.\n"
    native_text += "static constexpr std::int32_t kHistoricalReceiptDefaultRequest[]{\n"
    request = policy_request(HISTORICAL_IDENTITY)
    for start in range(0, len(request), 8):
        native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
    native_text += "};\n"
    native_text += "static constexpr std::int32_t kRenaissanceReceiptDefaultRequest[]{\n"
    request = policy_request(RENAISSANCE_IDENTITY, liquids=RENAISSANCE_LIQUIDS)
    for start in range(0, len(request), 8):
        native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
    native_text += "};\n"
    return json.dumps(document, indent=1) + "\n", native_text

def render_megaflora(identity):
    document_text, pairs = render(identity, MEGAFLORA_LIQUIDS, MEGAFLORA_PHYSICAL_FACTS)
    document = json.loads(document_text)
    document["schema"] = 4  # Oracle envelope only; native receipt encoding stays v1.
    document["generation"] = "MEGAFLORA-001"
    document["historical_artifact_sha256"] = HISTORICAL_ARTIFACT_SHA256
    document["renaissance_artifact_sha256"] = RENAISSANCE_ARTIFACT_SHA256
    document["laboratory_artifact_sha256"] = LABORATORY_ARTIFACT_SHA256
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py --write; do not edit.\n"
    native_text += "// Current-source oracle: docs/reference/liquid-run-receipt-megaflora-vectors.json\n"
    native_text += "static constexpr std::pair<std::string_view,std::string_view> kMegafloraReceiptVectors[]{\n"
    native_text += "\n".join(pairs.splitlines()[2:]) + "\n};\n"
    native_text += "// Historical source requests are refusal controls, not current defaults.\n"
    for name, prior, liquids in (
            ("Historical", HISTORICAL_IDENTITY, LIQUIDS),
            ("Renaissance", RENAISSANCE_IDENTITY, RENAISSANCE_LIQUIDS),
            ("Laboratory", LABORATORY_IDENTITY, LABORATORY_LIQUIDS)):
        native_text += f"static constexpr std::int32_t k{name}ReceiptDefaultRequest[]{{\n"
        request = policy_request(prior, liquids=liquids)
        for start in range(0, len(request), 8):
            native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
        native_text += "};\n"
    return json.dumps(document, indent=1) + "\n", native_text


def render_megaflora2(identity):
    document_text, pairs = render(identity, MEGAFLORA2_LIQUIDS, MEGAFLORA2_PHYSICAL_FACTS)
    document = json.loads(document_text)
    document["schema"] = 5  # Oracle envelope only; native receipt encoding stays v1.
    document["generation"] = "MEGAFLORA-002"
    document["historical_artifact_sha256"] = HISTORICAL_ARTIFACT_SHA256
    document["renaissance_artifact_sha256"] = RENAISSANCE_ARTIFACT_SHA256
    document["laboratory_artifact_sha256"] = LABORATORY_ARTIFACT_SHA256
    document["megaflora_artifact_sha256"] = MEGAFLORA_ARTIFACT_SHA256
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py --write; do not edit.\n"
    native_text += "// Current-source oracle: docs/reference/liquid-run-receipt-megaflora002-vectors.json\n"
    native_text += "static constexpr std::pair<std::string_view,std::string_view> kMegaflora002ReceiptVectors[]{\n"
    native_text += "\n".join(pairs.splitlines()[2:]) + "\n};\n"
    native_text += "// Historical source requests are refusal controls, not current defaults.\n"
    for name, prior, liquids in (
            ("Historical", HISTORICAL_IDENTITY, LIQUIDS),
            ("Renaissance", RENAISSANCE_IDENTITY, RENAISSANCE_LIQUIDS),
            ("Laboratory", LABORATORY_IDENTITY, LABORATORY_LIQUIDS),
            ("Megaflora", MEGAFLORA_IDENTITY, MEGAFLORA_LIQUIDS)):
        native_text += f"static constexpr std::int32_t k{name}ReceiptDefaultRequest[]{{\n"
        request = policy_request(prior, liquids=liquids)
        for start in range(0, len(request), 8):
            native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
        native_text += "};\n"
    return json.dumps(document, indent=1) + "\n", native_text



def render_expansion23(identity):
    return _render_district_line(identity, EXPANSION23_PHYSICAL_FACTS, EXPANSION23_LIQUIDS, "Expansion23")


def render_district27(identity):
    return _render_district_line(identity, DISTRICT27_PHYSICAL_FACTS, DISTRICT27_LIQUIDS, "District27")


def render_kiln27(identity):
    return _render_district_line(identity, KILN27_PHYSICAL_FACTS, KILN27_LIQUIDS, "Kiln27")


def render_envelope27(identity):
    return _render_district_line(identity, ENVELOPE27_PHYSICAL_FACTS, ENVELOPE27_LIQUIDS, "Envelope27")


def render_current(identity):
    # Physical state includes the applied policy. Regenerating the wire
    # digest alone must never publish an old observation as current.
    for pressure, field in ((False, "default_policy_sha256"), (True, "pressure_policy_sha256")):
        if policy_hash(identity, pressure, CURRENT_LIQUIDS).hex() != CURRENT_PHYSICAL_FACTS[field]:
            raise ValueError("policy changed since the native receipt facts probe, measure the current fixtures again")
    return _render_district_line(identity, CURRENT_PHYSICAL_FACTS, CURRENT_LIQUIDS, "Reaction28")


def _render_district_line(identity, facts, assignments, stem):
    document_text, pairs = render(identity, assignments, facts)
    document = json.loads(document_text)
    # Increment only the oracle envelope. Native receipts stay v1.
    document["schema"], document["generation"] = {
        "Expansion23": (6, "MATERIAL-EXPANSION-23"),
        "District27": (7, "MATERIAL-DISTRICT-27"),
        "Kiln27": (8, "KILN-STOCK-27"),
        "Envelope27": (9, "ENVELOPE-STOCK-27"),
        "Reaction28": (10, "REACTION-STOCK-28"),
    }[stem]
    document["historical_artifact_sha256"] = HISTORICAL_ARTIFACT_SHA256
    document["renaissance_artifact_sha256"] = RENAISSANCE_ARTIFACT_SHA256
    document["laboratory_artifact_sha256"] = LABORATORY_ARTIFACT_SHA256
    document["megaflora_artifact_sha256"] = MEGAFLORA_ARTIFACT_SHA256
    document["megaflora2_artifact_sha256"] = MEGAFLORA2_ARTIFACT_SHA256
    controls = [("Historical", HISTORICAL_IDENTITY, LIQUIDS),
                ("Renaissance", RENAISSANCE_IDENTITY, RENAISSANCE_LIQUIDS),
                ("Laboratory", LABORATORY_IDENTITY, LABORATORY_LIQUIDS),
                ("Megaflora", MEGAFLORA_IDENTITY, MEGAFLORA_LIQUIDS),
                ("Megaflora2", MEGAFLORA2_IDENTITY, MEGAFLORA2_LIQUIDS)]
    if stem != "Expansion23":
        document["expansion23_artifact_sha256"] = EXPANSION23_ARTIFACT_SHA256
        controls.append(("Expansion23", EXPANSION23_IDENTITY, EXPANSION23_LIQUIDS))
    if stem in ("Kiln27", "Envelope27", "Reaction28"):
        document["district27_artifact_sha256"] = DISTRICT27_ARTIFACT_SHA256
        controls.append(("District27", DISTRICT27_IDENTITY, DISTRICT27_LIQUIDS))
    if stem in ("Envelope27", "Reaction28"):
        document["kiln27_artifact_sha256"] = KILN27_ARTIFACT_SHA256
        controls.append(("Kiln27", KILN27_IDENTITY, KILN27_LIQUIDS))
    if stem == "Reaction28":
        document["envelope27_artifact_sha256"] = ENVELOPE27_ARTIFACT_SHA256
        controls.append(("Envelope27", ENVELOPE27_IDENTITY, ENVELOPE27_LIQUIDS))
    native_text = "// Generated by tools/lcb/liquid_run_receipt_contract.py --write; do not edit.\n"
    native_text += f"// Current-source oracle: docs/reference/liquid-run-receipt-{stem.lower()}-vectors.json\n"
    native_text += f"static constexpr std::pair<std::string_view,std::string_view> k{stem}ReceiptVectors[]{{\n"
    native_text += "\n".join(pairs.splitlines()[2:]) + "\n};\n"
    native_text += "// Historical source requests are refusal controls, not current defaults.\n"
    for name, prior, liquids in controls:
        native_text += f"static constexpr std::int32_t k{name}ReceiptDefaultRequest[]{{\n"
        request = policy_request(prior, liquids=liquids)
        for start in range(0, len(request), 8):
            native_text += "    " + ", ".join(str(value) for value in request[start:start + 8]) + ",\n"
        native_text += "};\n"
    return json.dumps(document, indent=1) + "\n", native_text


def historical_errors():
    errors = []
    for relative, digest in HISTORICAL_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen historical receipt artifact changed: {relative}")
    for path, expected in zip((VECTORS, NATIVE), render(HISTORICAL_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"historical independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in RENAISSANCE_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen #813 receipt artifact changed: {relative}")
    for path, expected in zip((RENAISSANCE_VECTORS, RENAISSANCE_NATIVE), render_renaissance(RENAISSANCE_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"#813 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in LABORATORY_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen #823 receipt artifact changed: {relative}")
    for path, expected in zip((LABORATORY_VECTORS, LABORATORY_NATIVE), render_laboratory(LABORATORY_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"#823 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in MEGAFLORA_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen MEGAFLORA-001 receipt artifact changed: {relative}")
    for path, expected in zip((MEGAFLORA_VECTORS, MEGAFLORA_NATIVE), render_megaflora(MEGAFLORA_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"MEGAFLORA-001 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in MEGAFLORA2_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen MEGAFLORA-002 receipt artifact changed: {relative}")
    for path, expected in zip((MEGAFLORA2_VECTORS, MEGAFLORA2_NATIVE), render_megaflora2(MEGAFLORA2_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"MEGAFLORA-002 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in EXPANSION23_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen MATERIAL-EXPANSION-23 receipt artifact changed: {relative}")
    for path, expected in zip((EXPANSION23_VECTORS, EXPANSION23_NATIVE), render_expansion23(EXPANSION23_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"MATERIAL-EXPANSION-23 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in DISTRICT27_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen MATERIAL-DISTRICT-27 receipt artifact changed: {relative}")
    for path, expected in zip((DISTRICT27_VECTORS, DISTRICT27_NATIVE), render_district27(DISTRICT27_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"MATERIAL-DISTRICT-27 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in KILN27_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen KILN-STOCK-27 receipt artifact changed: {relative}")
    for path, expected in zip((KILN27_VECTORS, KILN27_NATIVE), render_kiln27(KILN27_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"KILN-STOCK-27 independent encoding differs: {path.relative_to(ROOT)}")
    for relative, digest in ENVELOPE27_ARTIFACT_SHA256.items():
        path = ROOT / relative
        if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            errors.append(f"frozen ENVELOPE-STOCK-27 receipt artifact changed: {relative}")
    for path, expected in zip((ENVELOPE27_VECTORS, ENVELOPE27_NATIVE), render_envelope27(ENVELOPE27_IDENTITY)):
        if not path.exists() or path.read_text(encoding="utf-8") != expected:
            errors.append(f"ENVELOPE-STOCK-27 independent encoding differs: {path.relative_to(ROOT)}")
    return errors


def native_directory_error(directory, identity, liquids, physical_facts):
    actual_names = {path.stem for path in directory.glob("*.bin")}
    if actual_names != set(CASES):
        return "native receipt fixture inventory mismatch"
    for name in CASES:
        expected = canonical(name, identity, liquids, physical_facts)
        actual = (directory / (name + ".bin")).read_bytes()
        if expected != actual:
            first = next((i for i, (left, right) in enumerate(zip(expected, actual)) if left != right),
                         min(len(expected), len(actual)))
            return f"{name}: complete bytes differ at {first}; expected {len(expected)}, actual {len(actual)}"
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true")
    mode.add_argument("--check", action="store_true")
    parser.add_argument("--scope", choices=("both", "historical", "current"), default="both",
                        help="default checks the frozen archive and explicit current successor")
    parser.add_argument("--native-dir", type=Path,
                        help="compare seven current native fixture files; --scope historical selects the archive")
    args = parser.parse_args()
    if args.write and args.scope == "historical":
        parser.error("historical receipt artifacts are frozen; --write only publishes the explicit current successor")
    errors = historical_errors()
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    identity = current_identities()
    if args.native_dir:
        selected = (HISTORICAL_IDENTITY, LIQUIDS, PHYSICAL_FACTS) if args.scope == "historical" else \
                   (identity, CURRENT_LIQUIDS, CURRENT_PHYSICAL_FACTS)
        error = native_directory_error(args.native_dir, *selected)
        if error:
            print(error, file=sys.stderr)
            return 1
    if args.scope != "historical":
        try:
            current = render_current(identity)
        except ValueError as error:
            print(error, file=sys.stderr)
            return 1
        for path, value in zip((CURRENT_VECTORS, CURRENT_NATIVE), current):
            if args.write:
                path.write_text(value, encoding="utf-8", newline="\n")
            elif not path.exists() or path.read_text(encoding="utf-8") != value:
                print(f"stale current receipt artifact: {path.relative_to(ROOT)}", file=sys.stderr)
                return 1
    print(f"liquid run receipts: {9 * len(CASES)} frozen historical vectors match" +
          (f"; {len(CASES)} current vectors {'written' if args.write else 'match'}" if args.scope != "historical" else "") +
          ("; native bytes match" if args.native_dir else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
