"""Explicit exact-source optimisation transitions over frozen MEGAFLORA-002.

The schema-5 identity checkpoint and its original byte-level law tests remain
frozen. This separate owner-authorised route admits only reviewed source bytes
in botanical computation and World scheduling. It cannot change material rows,
cell carriers, liquid laws, generated capabilities or historical evidence.
Runtime equivalence and performance still require independent execution.
"""
from __future__ import annotations

from pathlib import Path
import re

BASE_SOURCE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
MISSION = "MEGAFLORA-PERFORMANCE-001"
CONVERGENCE_MISSION = "MATERIAL-RENAISSANCE-CONVERGENCE-002"
PERFORMANCE_CLOSURE_MISSION = "MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004"
LIVING_LANDSCAPES_MISSION = "MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006"
DEFINITIVE_COMPLETION_MISSION = "MEGAFLORA-DEFINITIVE-COMPLETION-008"
ORDINARY_HOTPATH_CLOSURE_MISSION = "MEGAFLORA-ORDINARY-HOTPATH-CLOSURE-009"
# Literal rule fragments introduced by the 004 computational boundary. Their
# admission remains exclusive to that mission; historical scopes stay frozen.
ORDINARY_DISPATCH_PATHS = frozenset((
    "native/src/world_pair_reaction.inc",
    "native/src/world_water_rule.inc",
    "native/src/world_rule_prelude.inc",
    "native/src/world_base_kernels.inc",
))
ALLOWED_PATHS = frozenset((
    "native/src/world.cpp",
    "native/src/world_megaflora.inc",
    "native/src/world_wave.inc",
    "native/include/cybersand/world.hpp",
    "native/include/cybersand/megaflora.hpp",
    "native/include/cybersand/megaflora_woody.hpp",
    "native/include/cybersand/megaflora_colonies.hpp",
    "native/include/cybersand/megaflora_fungal.hpp",
    "native/include/cybersand/megaflora_work_census.hpp",
    "native/include/cybersand/native_work_profile.hpp",
    "native/include/cybersand/botanical_noop_cache.hpp",
)) | ORDINARY_DISPATCH_PATHS
ADDED_PATHS = frozenset(("native/include/cybersand/megaflora_work_census.hpp",
                         "native/include/cybersand/native_work_profile.hpp",
                         "native/include/cybersand/botanical_noop_cache.hpp")) | ORDINARY_DISPATCH_PATHS
# The cumulative programme continues the reviewed chain; it does not reopen
# the old descriptor, species, Wave, or carrier contracts. New computation
# paths still require a deliberate, separately reviewed scope change here.
MISSION_PATHS = {
    MISSION: ALLOWED_PATHS - {"native/include/cybersand/botanical_noop_cache.hpp"} - ORDINARY_DISPATCH_PATHS,
    CONVERGENCE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                  "native/src/world_megaflora.inc",
                                  "native/include/cybersand/botanical_noop_cache.hpp")),
    # This mission may refine the World execution boundary and its optional
    # observer counters. Species/planner, carrier, Wave and cache-representation
    # inputs remain outside this new scope. Exact committed transitions and
    # independent final-source execution are still mandatory for every byte.
    PERFORMANCE_CLOSURE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                         "native/include/cybersand/megaflora_work_census.hpp")) | ORDINARY_DISPATCH_PATHS,
    # Exact original #945 tuple-reuse/publication-elision inputs only.
    LIVING_LANDSCAPES_MISSION: frozenset(("native/src/world.cpp", "native/src/world_megaflora.inc")),
    # Reviewed ordinary-path experiment and exact restoration only. No planner, rule fragment,
    # carrier, certificate representation or liquid source is reopened.
    DEFINITIVE_COMPLETION_MISSION: frozenset(("native/src/world.cpp",)),
    # Owner-authorized exact C activity projection and certified resting path only.
    ORDINARY_HOTPATH_CLOSURE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp")),
}
MISSION_ORDER = {MISSION: 0, CONVERGENCE_MISSION: 1, PERFORMANCE_CLOSURE_MISSION: 2,
                 LIVING_LANDSCAPES_MISSION: 3, DEFINITIVE_COMPLETION_MISSION: 4,
                 ORDINARY_HOTPATH_CLOSURE_MISSION: 5}
ABSENT = "0" * 64
FIELDS = frozenset(("path", "source_commit", "from_lf_sha256", "to_lf_sha256", "record", "mission"))


def wave_invalidation_only(original: bytes, candidate: bytes) -> bool:
    """Permit exactly one coordinator cache invalidation, preserving Wave laws."""
    before = (b"        if (bounds.max_x < bounds.min_x) continue;\n"
              b"        chunk.changed_this_tick = true;\n")
    after = (b"        if (bounds.max_x < bounds.min_x) continue;\n"
             b"#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)\n"
             b"        invalidate_botanical_noops(entry.coord.x * size + bounds.min_x, entry.coord.y * size + bounds.min_y,\n"
             b"            entry.coord.x * size + bounds.max_x, entry.coord.y * size + bounds.max_y);\n"
             b"#endif\n"
             b"        chunk.changed_this_tick = true;\n")
    original = original.replace(b"\r\n", b"\n")
    candidate = candidate.replace(b"\r\n", b"\n")
    return original.count(before) == 1 and candidate == original.replace(before, after, 1)

# Filled only after reviewed implementation commits exist in retained ancestry.
# There is deliberately no refresh, accept, wildcard or working-tree admission.
TRANSITIONS: tuple[dict, ...] = (
    {'path': 'native/src/world.cpp', 'source_commit': 'a52f9f16510283c35d332e6edab9024d47e6a6c0', 'from_lf_sha256': '72c02ca9174392daca812b4f521ae73fbaaac21d228fdea6bbbbc7589e24896b', 'to_lf_sha256': '919591b3243a245f3d4c136aaaaec633a5fddb8324dd2fa2809d7282ab166e5a', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'a45b299bfbcbb96b9bda9c5bdc15436b15e9b660', 'from_lf_sha256': '22a0fb3bbdd55782c7453043c4054711edc5dad6d6b46c0e070d299b23393ccb', 'to_lf_sha256': 'eac2c31a8570202055fe3c9b5963487b9895333c3cf90f64f6caeaa2af20bcf8', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora.hpp', 'source_commit': '44c5ae87ee123b4e1cff986619f1e48a66dd798f', 'from_lf_sha256': '65da81bcdba60cdbf0228b8c6836b4b31d0ec7edad913ecb35f1cde5833c5f0d', 'to_lf_sha256': '684c59de7646802a9f9e798075ba38970262b193d7e2b9e221e6cbfa95b58dda', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora_work_census.hpp', 'source_commit': '44c5ae87ee123b4e1cff986619f1e48a66dd798f', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': 'dc55edd7bc2a9a00a6b33b1e08ea3c2fa001c029020443f9023a241d71159f2d', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': '44c5ae87ee123b4e1cff986619f1e48a66dd798f', 'from_lf_sha256': 'eac2c31a8570202055fe3c9b5963487b9895333c3cf90f64f6caeaa2af20bcf8', 'to_lf_sha256': '053187d4f575c04195cfe42a136cda6d4d2989a63ed0367d76d830eefe19a157', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora.hpp', 'source_commit': 'efb048e2effb0c27667a7aa295dc187bd134c6a2', 'from_lf_sha256': '684c59de7646802a9f9e798075ba38970262b193d7e2b9e221e6cbfa95b58dda', 'to_lf_sha256': '1dca4d6f9d13c5f25b58615babc50523b07ae107c5f85608ea3c38e560cd5ab4', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora_fungal.hpp', 'source_commit': 'efb048e2effb0c27667a7aa295dc187bd134c6a2', 'from_lf_sha256': '09f088b458762dbf3e54d7d46d057809af275973e506b6a6d14f4c9ed93556a5', 'to_lf_sha256': 'e3cfbb8b2984504e535df343c815c7edf06b23290f14cf1d98afd8008bbae604', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora_woody.hpp', 'source_commit': 'efb048e2effb0c27667a7aa295dc187bd134c6a2', 'from_lf_sha256': 'e1caccd738a6d1fce7dd646164d4222bbd249d8d0a46fc7e3ec2aabbf6575085', 'to_lf_sha256': 'ba10bd1c14243b6cfaa59ddd562b6a7399bca52fa851303349c0ee6f8059f469', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'efb048e2effb0c27667a7aa295dc187bd134c6a2', 'from_lf_sha256': '053187d4f575c04195cfe42a136cda6d4d2989a63ed0367d76d830eefe19a157', 'to_lf_sha256': '84d79096683170d34a1a01b7cc2a0b8ba5ff9bffe8c3c4b9c83b97ac9fbf494e', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/native_work_profile.hpp', 'source_commit': 'a063bbd79a964b330daa2786d37764602b522701', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': '68257ed730aacf62a5fbab6b475ff2b1935db3c7b08ada173b609d8abfa24441', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': 'a063bbd79a964b330daa2786d37764602b522701', 'from_lf_sha256': 'e14e094d556d3cf04e1dead54cea856297b0c8a36c6b5867d7f6049c2338b16d', 'to_lf_sha256': '464a18114c585cd72efce43d05d8bae36f871b0e4005d1e3dc91eb4bcb1e2783', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world.cpp', 'source_commit': 'a063bbd79a964b330daa2786d37764602b522701', 'from_lf_sha256': '919591b3243a245f3d4c136aaaaec633a5fddb8324dd2fa2809d7282ab166e5a', 'to_lf_sha256': 'ab3df5b881a17c8e18bd923bf62073e72326eaedfa28c1f3359a1f0246d03846', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': '1643fb9188efd301d4a068c2cd5e643c5e81a0b5', 'from_lf_sha256': '84d79096683170d34a1a01b7cc2a0b8ba5ff9bffe8c3c4b9c83b97ac9fbf494e', 'to_lf_sha256': 'd0f7e2ea8bfc461f21b8366eb2917362736d0276051c50efb57c7d03d4294023', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora.hpp', 'source_commit': 'bd2aec0bdbf73f4cb377a2f7896986a81845b1bf', 'from_lf_sha256': '1dca4d6f9d13c5f25b58615babc50523b07ae107c5f85608ea3c38e560cd5ab4', 'to_lf_sha256': '61a8e7a88d5caac4b7cbaf4ea860ae0c58b6baba8e3433b13711449b6db195a0', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora_work_census.hpp', 'source_commit': 'bd2aec0bdbf73f4cb377a2f7896986a81845b1bf', 'from_lf_sha256': 'dc55edd7bc2a9a00a6b33b1e08ea3c2fa001c029020443f9023a241d71159f2d', 'to_lf_sha256': '560a2f7d7b1bb8df7a65d59baa8d935a6b621c87ea711b949124a0381ddb3843', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'bd2aec0bdbf73f4cb377a2f7896986a81845b1bf', 'from_lf_sha256': 'd0f7e2ea8bfc461f21b8366eb2917362736d0276051c50efb57c7d03d4294023', 'to_lf_sha256': 'b206792052c2769251d579ca6b606a2e05702a835b02406ee062c5620d9a4fa3', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/megaflora.hpp', 'source_commit': '09e0496158d21e97116f2c79c89bf12cc5c7b21d', 'from_lf_sha256': '61a8e7a88d5caac4b7cbaf4ea860ae0c58b6baba8e3433b13711449b6db195a0', 'to_lf_sha256': '9320aa365363c8d3abb3b36da99f4496f077e17027afefd98f6cf7ccf3472be4', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': '09e0496158d21e97116f2c79c89bf12cc5c7b21d', 'from_lf_sha256': 'b206792052c2769251d579ca6b606a2e05702a835b02406ee062c5620d9a4fa3', 'to_lf_sha256': '5ac149832d033ae08670e22950f3d6bd6648aaf20a9a6cc76700e84374585c09', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': '26ba0c255afd4d41de4c2cb9d94543e49ad6e3c1', 'from_lf_sha256': '464a18114c585cd72efce43d05d8bae36f871b0e4005d1e3dc91eb4bcb1e2783', 'to_lf_sha256': 'a1a5541773a3e3499c4bfbab5a08ae2a82eaec413471c43d059f367e77784e17', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world.cpp', 'source_commit': '26ba0c255afd4d41de4c2cb9d94543e49ad6e3c1', 'from_lf_sha256': 'ab3df5b881a17c8e18bd923bf62073e72326eaedfa28c1f3359a1f0246d03846', 'to_lf_sha256': '63715b8683ac0a343866b6db6d2960897ff352df3f9a6eedb2d0d5826b9a48ed', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_wave.inc', 'source_commit': '26ba0c255afd4d41de4c2cb9d94543e49ad6e3c1', 'from_lf_sha256': '9993b94ef76fcbab33dd332952b009fda29fdb3b7ae4ba6712aab1672f071585', 'to_lf_sha256': '9443422d31887449fa69a3f4a2a3c43c4971f892a533642b69e5ebbb5529661f', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': 'fcfc1a3df22c7b8f60a557648a6cac9903fe664b', 'from_lf_sha256': 'a1a5541773a3e3499c4bfbab5a08ae2a82eaec413471c43d059f367e77784e17', 'to_lf_sha256': '6d7f8aca6158c98cc84355309dcf4dc770764ca89421ee44cfebf9e818a4c6a0', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world.cpp', 'source_commit': 'fcfc1a3df22c7b8f60a557648a6cac9903fe664b', 'from_lf_sha256': '63715b8683ac0a343866b6db6d2960897ff352df3f9a6eedb2d0d5826b9a48ed', 'to_lf_sha256': 'b43fef382efd9a167336b853cdb821f1edc07ee2cc29aacf5516811351bdabc6', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'fcfc1a3df22c7b8f60a557648a6cac9903fe664b', 'from_lf_sha256': '5ac149832d033ae08670e22950f3d6bd6648aaf20a9a6cc76700e84374585c09', 'to_lf_sha256': '5aaf395caaf9e5c1b68074bec93f132a0b603116ff10d24d0eb921e43cb98f82', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': '6e4b6d7560f1cb7c8ed12b6de5558b8530e08cab', 'from_lf_sha256': '6d7f8aca6158c98cc84355309dcf4dc770764ca89421ee44cfebf9e818a4c6a0', 'to_lf_sha256': '226c5c329c49fc3c11c29cc3136998e78484c5530d18382a4419b7c0282bf3ba', 'record': 'docs/audits/megaflora-performance-001-exact-source-admission.md', 'mission': 'MEGAFLORA-PERFORMANCE-001'},
    {'path': 'native/src/world.cpp', 'source_commit': '0da79b4716889bd4916ddf0c59b30c9d6f646a30', 'from_lf_sha256': 'b43fef382efd9a167336b853cdb821f1edc07ee2cc29aacf5516811351bdabc6', 'to_lf_sha256': '976d7f776f773c3059866b754f6048bd346e2cfc75355be05131daa3ae93b6a5', 'record': 'docs/audits/material-renaissance-convergence-002/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': '0da79b4716889bd4916ddf0c59b30c9d6f646a30', 'from_lf_sha256': '226c5c329c49fc3c11c29cc3136998e78484c5530d18382a4419b7c0282bf3ba', 'to_lf_sha256': '579c341dc5b996eb638b63bf14b62327705623d50f7a5dee8665ab37fa7e8b14', 'record': 'docs/audits/material-renaissance-convergence-002/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/include/cybersand/botanical_noop_cache.hpp', 'source_commit': 'ec22e4db8f91354c8b65bee7975c1dd0246e5414', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': '4c01cd94b23fee9f69a6f06aa606ea53a62f30e60b1a49e2bbb1d8b1513ee939', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/src/world.cpp', 'source_commit': 'ec22e4db8f91354c8b65bee7975c1dd0246e5414', 'from_lf_sha256': '976d7f776f773c3059866b754f6048bd346e2cfc75355be05131daa3ae93b6a5', 'to_lf_sha256': '8061280136ee99db6a61abfa0ac23f5727542675099fd8fc9c459fe554587296', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/src/world.cpp', 'source_commit': '165e3cca1c7e7319f4c4e714b8931407c964e690', 'from_lf_sha256': '8061280136ee99db6a61abfa0ac23f5727542675099fd8fc9c459fe554587296', 'to_lf_sha256': 'd617add8f3912352b3cd7d0a16b7d22b0f9105347d558630cf9b87142091572c', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': 'd504f3811456e3748bf76a4e4f85edca7b32de17', 'from_lf_sha256': '579c341dc5b996eb638b63bf14b62327705623d50f7a5dee8665ab37fa7e8b14', 'to_lf_sha256': '6665dce0f5fbf6f5e5ab592cce6f47857ff37b5706446a7a3116c66a599b80be', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/src/world.cpp', 'source_commit': 'd504f3811456e3748bf76a4e4f85edca7b32de17', 'from_lf_sha256': 'd617add8f3912352b3cd7d0a16b7d22b0f9105347d558630cf9b87142091572c', 'to_lf_sha256': '23923b61749a263be5d3b55be7e5528299e8a80d901a3afa624138ecf7ba3bdd', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'd504f3811456e3748bf76a4e4f85edca7b32de17', 'from_lf_sha256': '5aaf395caaf9e5c1b68074bec93f132a0b603116ff10d24d0eb921e43cb98f82', 'to_lf_sha256': 'e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12', 'record': 'docs/audits/material-renaissance-convergence-002/compact-frontier-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/src/world.cpp', 'source_commit': 'e8d49d56440cbfc90f92df480559a403ac2ebcfd', 'from_lf_sha256': '23923b61749a263be5d3b55be7e5528299e8a80d901a3afa624138ecf7ba3bdd', 'to_lf_sha256': 'b2a0912d335acc717e1c17e016b6871e1b90257733850ffccd5927f9dd63d477', 'record': 'docs/audits/material-renaissance-convergence-002/kernel-projection-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-CONVERGENCE-002'},
    {'path': 'native/include/cybersand/megaflora_work_census.hpp', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '560a2f7d7b1bb8df7a65d59baa8d935a6b621c87ea711b949124a0381ddb3843', 'to_lf_sha256': '0161b028a47038e08b8c9300486459977dced1f122ea0d2adfe297a16b59a558', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '6665dce0f5fbf6f5e5ab592cce6f47857ff37b5706446a7a3116c66a599b80be', 'to_lf_sha256': '9944741399fab74528e3165bfff6672ad26226b3e75d1d6e1fccd7ca2e3e2af3', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world.cpp', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': 'b2a0912d335acc717e1c17e016b6871e1b90257733850ffccd5927f9dd63d477', 'to_lf_sha256': '360505adfb17e2c665076008872df7770befae647fddf9c382ae070206a3cb8a', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world_base_kernels.inc', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': '27791b071532d55026a5ba647238e8b1e103ecacf215a0b3d90983abeedaf8d0', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world_pair_reaction.inc', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': '0aef8af2eb4ae09c1aea80fb2c0ac2102f3cca5ab2a887c1aa6ba9604128c9d5', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world_rule_prelude.inc', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': 'd3ddfa25d15377239c8ac8bfc7ab90f668a4728badfa9704ee110a3e1b588478', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world_water_rule.inc', 'source_commit': 'abdc119f935d2a0f36bbd5cb9b28710cada12366', 'from_lf_sha256': '0000000000000000000000000000000000000000000000000000000000000000', 'to_lf_sha256': 'e47cd4e9c6afd995909f9cc3490e63020984ab6ba766defc98f930787fa2cd70', 'record': 'docs/audits/material-renaissance-performance-closure-004/exact-source-admission.md', 'mission': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004'},
    {'path': 'native/src/world.cpp', 'source_commit': 'a1aa5f6902ca32bbad5215862ee0f1a7a9681449', 'from_lf_sha256': '360505adfb17e2c665076008872df7770befae647fddf9c382ae070206a3cb8a', 'to_lf_sha256': 'c3db5f26d2b31a36a2da1993d33b415f94bd061e998616d98118f4a62608a49e', 'record': 'docs/audits/2026-12-06-megaflora-006-tuple-reuse-source-transition.md', 'mission': 'MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006'},
    {'path': 'native/src/world_megaflora.inc', 'source_commit': 'a1aa5f6902ca32bbad5215862ee0f1a7a9681449', 'from_lf_sha256': 'e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12', 'to_lf_sha256': '925d55b62c488091fb0828e03da6e770b7e3758b813525e8116e065c06b9a5de', 'record': 'docs/audits/2026-12-06-megaflora-006-tuple-reuse-source-transition.md', 'mission': 'MEGAFLORA-LIVING-LANDSCAPES-PERFORMANCE-006'},
    {'path': 'native/src/world.cpp', 'source_commit': '7552bae0908cddb8b9f4356c0107f200689d8b4b', 'from_lf_sha256': 'c3db5f26d2b31a36a2da1993d33b415f94bd061e998616d98118f4a62608a49e', 'to_lf_sha256': 'fd8b916ff3e73e703dac3c2898c430445142f76be801fd82a093bb583738a084', 'record': 'docs/audits/2026-12-06-megaflora-008-ordinary-bypass-source-transition.md', 'mission': 'MEGAFLORA-DEFINITIVE-COMPLETION-008'},
    {'path': 'native/src/world.cpp', 'source_commit': '0db67b88d675d4bf6b70853a65fdb4676806f456', 'from_lf_sha256': 'fd8b916ff3e73e703dac3c2898c430445142f76be801fd82a093bb583738a084', 'to_lf_sha256': 'c3db5f26d2b31a36a2da1993d33b415f94bd061e998616d98118f4a62608a49e', 'record': 'docs/audits/2026-12-06-megaflora-008-selected-native-restoration.md', 'mission': 'MEGAFLORA-DEFINITIVE-COMPLETION-008'},
    {"path":"native/src/world.cpp","source_commit":"5bc97d68d466b04d4f37a970859ef3190e3eb94e","from_lf_sha256":"c3db5f26d2b31a36a2da1993d33b415f94bd061e998616d98118f4a62608a49e","to_lf_sha256":"fe0afd3bd28b9f3f223fb73ca8106f41e443d54276061b587c739b014acc12f2","record":"docs/audits/2026-12-06-megaflora-009-certified-rest-source-transition.md","mission":"MEGAFLORA-ORDINARY-HOTPATH-CLOSURE-009"},
    {"path":"native/include/cybersand/world.hpp","source_commit":"5bc97d68d466b04d4f37a970859ef3190e3eb94e","from_lf_sha256":"9944741399fab74528e3165bfff6672ad26226b3e75d1d6e1fccd7ca2e3e2af3","to_lf_sha256":"636b4d39a24e3bc0a9bad75e94768c57f384bf86b8df4530e4fbd8511629e605","record":"docs/audits/2026-12-06-megaflora-009-certified-rest-source-transition.md","mission":"MEGAFLORA-ORDINARY-HOTPATH-CLOSURE-009"},
)


def admitted(root: Path, repository: Path, successor: dict, guard, *, transitions=None) -> dict:
    """Authenticate the complete frozen inventory, then a narrow exact chain."""
    def require(ok, why):
        if not ok:
            raise guard.CompatibilityError("botanical optimisation: " + why)

    records = TRANSITIONS if transitions is None else transitions
    require(isinstance(records, (tuple, list)), "transitions must be an ordered sequence")
    frozen = successor["inputs_lf_sha256"]
    require(guard._is_ancestor(repository, successor["source_commit"], BASE_SOURCE)
            and guard._is_ancestor(repository, BASE_SOURCE, "HEAD"),
            "frozen control must remain in retained ancestry")
    expected = dict(frozen)
    # These two inputs were outside the earlier descriptor-only inventory. Their
    # baselines come from the fixed complete control, never the current branch.
    # Wave additionally permits only the exact coordinator invalidation below.
    for name in ("native/include/cybersand/world.hpp", "native/src/world_wave.inc"):
        expected[name] = guard.sha(guard._retained_file(repository, BASE_SOURCE, name))
    for name in ADDED_PATHS:
        baseline = guard._git(repository, "ls-tree", BASE_SOURCE, "--", name)
        require(baseline.returncode == 0 and baseline.stdout == b"",
                "explicitly added input was not absent from frozen control: " + name)
        expected[name] = ABSENT
    for name, digest in frozen.items():
        require(guard.sha(guard._retained_file(repository, BASE_SOURCE, name)) == digest,
                "control differs from frozen schema-5 checkpoint: " + name)

    latest = BASE_SOURCE
    latest_mission = MISSION
    for index, entry in enumerate(records):
        where = f"transition {index}: "
        require(isinstance(entry, dict) and set(entry) == FIELDS, where + "exact fields required")
        name, commit, record = entry["path"], entry["source_commit"], entry["record"]
        require(isinstance(name, str) and name in ALLOWED_PATHS and name in expected,
                where + "path is outside reviewed botanical/scheduling computation")
        mission = entry["mission"]
        require(isinstance(mission, str) and mission in MISSION_PATHS, where + "wrong mission")
        require(name in MISSION_PATHS[mission], where + "path is outside this mission's reviewed scope")
        require(MISSION_ORDER[mission] >= MISSION_ORDER[latest_mission],
                where + "earlier mission cannot resume after a later cumulative programme")
        require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit),
                where + "full source commit required")
        require(isinstance(record, str) and re.fullmatch(r"docs/audits/[A-Za-z0-9._/-]+\.md", record)
                and ".." not in record.split("/"), where + "committed audit record required")
        for key in ("from_lf_sha256", "to_lf_sha256"):
            require(isinstance(entry[key], str) and re.fullmatch(r"[0-9a-f]{64}", entry[key]),
                    where + "full lowercase SHA-256 required")
        require(entry["from_lf_sha256"] == expected[name], where + "disconnected source chain")
        require(entry["to_lf_sha256"] != entry["from_lf_sha256"], where + "no-op transition")
        require(guard._is_ancestor(repository, latest, commit)
                and guard._is_ancestor(repository, commit, "HEAD"),
                where + "source commit is outside ordered retained ancestry")
        require(guard.sha(guard._retained_file(repository, commit, name)) == entry["to_lf_sha256"],
                where + "target bytes differ from committed implementation")
        guard._successor_record(repository, record,
            [mission, "Draft/HOLD", BASE_SOURCE, name, entry["from_lf_sha256"], entry["to_lf_sha256"], commit])
        expected[name] = entry["to_lf_sha256"]
        latest = commit
        latest_mission = mission

    current = {}
    for name, digest in sorted(expected.items()):
        path = root / name
        if digest == ABSENT:
            require(not path.exists() and not path.is_symlink(),
                    "new source input has no committed admission: " + name)
            continue
        require(path.is_file() and not path.is_symlink(), "required regular input missing: " + name)
        data = path.read_bytes()
        require(guard.sha(data) == digest, "unreviewed source-byte drift: " + name)
        current[name] = data
    wave = "native/src/world_wave.inc"
    if wave in current:
        original_wave = guard._retained_file(repository, BASE_SOURCE, wave)
        require(guard.sha(current[wave]) == guard.sha(original_wave) or wave_invalidation_only(original_wave, current[wave]),
                "Wave source permits only the exact coordinator botanical invalidation seam")
    return {"source_commit": latest, "base_source_commit": BASE_SOURCE,
            "mission": latest_mission, "disposition": "Draft/HOLD", "transitions": list(records),
            "input_count": len(current), "sources": current, "runtime_execution": False}
