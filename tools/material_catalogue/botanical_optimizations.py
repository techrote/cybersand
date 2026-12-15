"""Explicit exact-source optimisation transitions over frozen MEGAFLORA-002.

The schema-5 identity checkpoint and its original byte-level law tests remain
frozen. This separate owner-authorised route admits only reviewed source bytes
in botanical computation and World scheduling. It cannot change material rows,
cell carriers, liquid laws, generated capabilities or historical evidence.
The separately named cumulative routes below also authenticate the native
performance join and coherent-material ownership hooks. Their explicit source
scopes do not broaden any earlier mission. Runtime equivalence and performance
still require independent execution; source admission is not scientific closure.
"""
from __future__ import annotations

from pathlib import Path
import re

BASE_SOURCE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
MISSION = "MEGAFLORA-PERFORMANCE-001"
CONVERGENCE_MISSION = "MATERIAL-RENAISSANCE-CONVERGENCE-002"
PERFORMANCE_CLOSURE_MISSION = "MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004"
NATIVE_CONVERGENCE_MISSION = "CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002"
MECHANICAL_CONVERGENCE_MISSION = "CUMULATIVE-MECHANICAL-RECONCILIATION-001"
ADMISSION_CLOSURE_MISSION = "CUMULATIVE-PRODUCTION-ADMISSION-CLOSURE-001"
LIQUID_PREFLIGHT_MISSION = "CUMULATIVE-LIQUID-NATIVE-RECONCILIATION-PREFLIGHT-001"
FOUNDATION_PERFORMANCE_CLOSURE_MISSION = "CUMULATIVE-FOUNDATION-PERFORMANCE-CLOSURE-002"
FOUNDATION_DEFINITIVE_ADMISSION_MISSION = "CUMULATIVE-FOUNDATION-DEFINITIVE-ADMISSION-003"
ASTRA_COMPLETION_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-003"
ASTRA_COLUMN_SUCCESSOR_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-003-EXACT-COLUMN-SUCCESSOR"
ASTRA_PALETTE_COMPLETION_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-004"
ASTRA_PALETTE_BACKEND_COMPLETION_MISSION = "ADMISSION-003-ASTRA-PRO-COMPLETION-005"
STABILITY_CLOSURE_MISSION = "CUMULATIVE-STABILITY-AND-MERGE-CLOSURE-008"
FEATURE_RECONCILIATION_MISSION = "CUMULATIVE-FEATURE-RECONCILIATION-009"
OBJECTSHARD_RECONCILIATION_MISSION = "CUMULATIVE-FEATURE-RECONCILIATION-009-OBJECTSHARD-M5"
DEVELOPMENT_BASELINE_MISSION = "CUMULATIVE-DEVELOPMENT-BASELINE-010A"
WAVE_HYBRID_MISSION = "WAVE-HYBRID-INDEPENDENT-ADMISSION-005"
WAVE_HYBRID_LEGACY_REFUSAL_MISSION = "WAVE-HYBRID-LEGACY-SAVE-REFUSAL-006"
WAVE_DISCHARGE_MISSION = "WAVE-DISCHARGE-005-SOURCE-ADMISSION-001"
WAVE_DISCHARGE_HASH_MISSION = "WAVE-DISCHARGE-005-PHYSICAL-HASH-SOURCE-ADMISSION-002"
# This single new path belongs exclusively to the accepted-liquid source join.
LIQUID_PREFLIGHT_ONLY_PATHS = frozenset(("native/src/world_inertial.inc",))
# Renderer source admission is exclusive to this later programme. It cannot
# reopen any earlier botanical, native-law or descriptor scope.
PALETTE_ADMISSION_PATHS = frozenset(("godot/shaders/material_palette.gdshader",))
CUMULATIVE_ONLY_PATHS = frozenset(("native/src/world_pressure.inc", "native/src/world_quantity.inc"))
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
)) | ORDINARY_DISPATCH_PATHS | CUMULATIVE_ONLY_PATHS | PALETTE_ADMISSION_PATHS | LIQUID_PREFLIGHT_ONLY_PATHS
ADDED_PATHS = frozenset(("native/include/cybersand/megaflora_work_census.hpp",
                         "native/include/cybersand/native_work_profile.hpp",
                         "native/include/cybersand/botanical_noop_cache.hpp")) | ORDINARY_DISPATCH_PATHS
# The cumulative programme continues the reviewed chain; it does not reopen
# the old descriptor, species, Wave, or carrier contracts. New computation
# paths still require a deliberate, separately reviewed scope change here.
MISSION_PATHS = {
    MISSION: ALLOWED_PATHS - {"native/include/cybersand/botanical_noop_cache.hpp"} - ORDINARY_DISPATCH_PATHS - CUMULATIVE_ONLY_PATHS - PALETTE_ADMISSION_PATHS - LIQUID_PREFLIGHT_ONLY_PATHS,
    CONVERGENCE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                  "native/src/world_megaflora.inc",
                                  "native/include/cybersand/botanical_noop_cache.hpp")),
    # This mission may refine the World execution boundary and its optional
    # observer counters. Species/planner, carrier, Wave and cache-representation
    # inputs remain outside this new scope. Exact committed transitions and
    # independent final-source execution are still mandatory for every byte.
    PERFORMANCE_CLOSURE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                         "native/include/cybersand/megaflora_work_census.hpp")) | ORDINARY_DISPATCH_PATHS,
    NATIVE_CONVERGENCE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                          "native/src/world_wave.inc")) | CUMULATIVE_ONLY_PATHS,
    MECHANICAL_CONVERGENCE_MISSION: frozenset(("native/src/world.cpp", "native/include/cybersand/world.hpp",
                                              "native/src/world_base_kernels.inc", "native/src/world_quantity.inc")),
    ADMISSION_CLOSURE_MISSION: PALETTE_ADMISSION_PATHS,
    LIQUID_PREFLIGHT_MISSION: frozenset((
        "native/include/cybersand/world.hpp",
        "native/src/world.cpp",
        "native/src/world_pressure.inc",
        "native/src/world_quantity.inc",
        "native/src/world_wave.inc",
        "native/src/world_inertial.inc",
    )),
    FOUNDATION_PERFORMANCE_CLOSURE_MISSION: PALETTE_ADMISSION_PATHS,
    FOUNDATION_DEFINITIVE_ADMISSION_MISSION: PALETTE_ADMISSION_PATHS,
    # This successor explicitly owns the reviewed render-copy and fresh-gather
    # Wave computations. It does not broaden any earlier palette-only scope.
    ASTRA_COMPLETION_MISSION: frozenset(("native/src/world.cpp", "native/src/world_wave.inc")),
    # Preserve the accepted copy/fresh-gather entries above as their own epoch.
    # Later retained-column invalidation still owns only these two exact files.
    ASTRA_COLUMN_SUCCESSOR_MISSION: frozenset(("native/src/world.cpp", "native/src/world_wave.inc")),
    # The later palette correction owns only the exact reviewed palette bytes.
    # It cannot reopen the preceding native, botanical or scientific scopes.
    ASTRA_PALETTE_COMPLETION_MISSION: PALETTE_ADMISSION_PATHS,
    # Native GL endpoint arithmetic is restored only in the exact palette.
    # This does not admit native compiled inputs or change scientific authority.
    ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: PALETTE_ADMISSION_PATHS,
    # Recover the two retained 007 optional-renderer implementations. This
    # source-custody closure neither changes defaults nor admits native laws.
    STABILITY_CLOSURE_MISSION: PALETTE_ADMISSION_PATHS,
    # Exact native-authoring/material-primitives join. Earlier scopes stay
    # frozen; no Cell, catalogue, Wave law or botanical-law path is added.
    FEATURE_RECONCILIATION_MISSION: frozenset((
        'godot/shaders/material_palette.gdshader',
        'native/include/cybersand/world.hpp',
        'native/src/world.cpp',
        'native/src/world_base_kernels.inc',
        'native/src/world_pair_reaction.inc',
        'native/src/world_pressure.inc',
        'native/src/world_rule_prelude.inc',
    )),
    # The actual M5 product checkpoint adds copied stored-payload observation
    # and mutation-watch witnesses. It does not reopen rules or shader inputs.
    OBJECTSHARD_RECONCILIATION_MISSION: frozenset((
        "native/include/cybersand/world.hpp", "native/src/world.cpp")),
    # Explicit 010A integration of bounded vehicle Water APIs and versioned
    # continuation custody. No earlier mission gains another path. Ordinary
    # botanical/liquid kernels, material identities and historical pins remain
    # frozen; this route records exact source, never runtime/scientific closure.
    DEVELOPMENT_BASELINE_MISSION: frozenset((
        "native/include/cybersand/world.hpp", "native/src/world.cpp",
        "native/src/world_wave.inc", "native/src/world_pressure.inc")),
    # Separately reviewed opt-in Wave transport; no new botanical or material scope.
    WAVE_HYBRID_MISSION: frozenset((
        "native/include/cybersand/world.hpp", "native/src/world.cpp",
        "native/src/world_wave.inc")),
    # Exact refusal of the legacy save API for effective Hybrid Worlds only.
    # The prior three-path Hybrid transport admission remains unchanged.
    WAVE_HYBRID_LEGACY_REFUSAL_MISSION: frozenset(("native/src/world_pressure.inc",)),
    # Exact opt-in drain-slot source; earlier Wave scopes stay frozen.
    WAVE_DISCHARGE_MISSION: frozenset(("native/include/cybersand/world.hpp", "native/src/world_wave.inc")),
    WAVE_DISCHARGE_HASH_MISSION: frozenset(("native/src/world_pressure.inc",)),
}
MISSION_ORDER = {MISSION: 0, CONVERGENCE_MISSION: 1, PERFORMANCE_CLOSURE_MISSION: 2,
                 NATIVE_CONVERGENCE_MISSION: 3, MECHANICAL_CONVERGENCE_MISSION: 4,
                 ADMISSION_CLOSURE_MISSION: 5, LIQUID_PREFLIGHT_MISSION: 6,
                 FOUNDATION_PERFORMANCE_CLOSURE_MISSION: 7,
                 FOUNDATION_DEFINITIVE_ADMISSION_MISSION: 8,
                 ASTRA_COMPLETION_MISSION: 9,
                 ASTRA_COLUMN_SUCCESSOR_MISSION: 10,
                 ASTRA_PALETTE_COMPLETION_MISSION: 11,
                 ASTRA_PALETTE_BACKEND_COMPLETION_MISSION: 12,
                 STABILITY_CLOSURE_MISSION: 13,
                 FEATURE_RECONCILIATION_MISSION: 14,
                 OBJECTSHARD_RECONCILIATION_MISSION: 15,
                 DEVELOPMENT_BASELINE_MISSION: 16,
                 WAVE_HYBRID_MISSION: 17,
                 WAVE_HYBRID_LEGACY_REFUSAL_MISSION: 18,
                 WAVE_DISCHARGE_MISSION: 19,
                 WAVE_DISCHARGE_HASH_MISSION: 20}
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
)

# Exact cumulative implementation checkpoints; original transitions above remain frozen.
TRANSITIONS += (
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': '7794b15d44966b255e98065a5b36f49c29bd1f88', 'from_lf_sha256': '9944741399fab74528e3165bfff6672ad26226b3e75d1d6e1fccd7ca2e3e2af3', 'to_lf_sha256': '9e0041ef3d8afa74aa3cefe0c7b3c3729dfa64a8ca7b19828d11016434c145b8', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002'},
    {'path': 'native/src/world.cpp', 'source_commit': '7794b15d44966b255e98065a5b36f49c29bd1f88', 'from_lf_sha256': '360505adfb17e2c665076008872df7770befae647fddf9c382ae070206a3cb8a', 'to_lf_sha256': '5bbd171ed83498bf97ba991a1a68a95a7464e1a01686578a5fe6dd64e3a7c93a', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002'},
    {'path': 'native/src/world_pressure.inc', 'source_commit': '7794b15d44966b255e98065a5b36f49c29bd1f88', 'from_lf_sha256': 'afebf3acd88b43405e3ab0f858beeb3d31dbc453c6c20a6f3dc86aad075caf04', 'to_lf_sha256': 'e7c7980c490ccf1bbc9019b2be45dbff3bcf16e3670412d458710438c4c58ec6', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002'},
    {'path': 'native/src/world_quantity.inc', 'source_commit': '7794b15d44966b255e98065a5b36f49c29bd1f88', 'from_lf_sha256': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489', 'to_lf_sha256': '7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002'},
    {'path': 'native/src/world_wave.inc', 'source_commit': '7794b15d44966b255e98065a5b36f49c29bd1f88', 'from_lf_sha256': '9443422d31887449fa69a3f4a2a3c43c4971f892a533642b69e5ebbb5529661f', 'to_lf_sha256': 'b76e05837703c5d1977ad0dcfe7105e938db3974fdda5c551a7e4beffdc408dd', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-PRODUCTION-CONVERGENCE-COMPLETION-002'},
    {'path': 'native/include/cybersand/world.hpp', 'source_commit': '625f3d9fdc9421049db720d60a33baa0157efcfd', 'from_lf_sha256': '9e0041ef3d8afa74aa3cefe0c7b3c3729dfa64a8ca7b19828d11016434c145b8', 'to_lf_sha256': 'c1eb17e7bbc4bad3b9491057bbea486013f524d5afa7879b229a29937f8d59d2', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-MECHANICAL-RECONCILIATION-001'},
    {'path': 'native/src/world.cpp', 'source_commit': '625f3d9fdc9421049db720d60a33baa0157efcfd', 'from_lf_sha256': '5bbd171ed83498bf97ba991a1a68a95a7464e1a01686578a5fe6dd64e3a7c93a', 'to_lf_sha256': '41b910937856bc42692bc4d126f372078cc8d7e38c4b5b213b3faee1b04ae488', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-MECHANICAL-RECONCILIATION-001'},
    {'path': 'native/src/world_base_kernels.inc', 'source_commit': '625f3d9fdc9421049db720d60a33baa0157efcfd', 'from_lf_sha256': '27791b071532d55026a5ba647238e8b1e103ecacf215a0b3d90983abeedaf8d0', 'to_lf_sha256': 'a840189039f4700b5781d0701347b4f177842be0c90ce119b016e41334f841df', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-MECHANICAL-RECONCILIATION-001'},
    {'path': 'native/src/world_quantity.inc', 'source_commit': '625f3d9fdc9421049db720d60a33baa0157efcfd', 'from_lf_sha256': '7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97', 'to_lf_sha256': '1c8e5742eafd6540a8d31521ac1d4c3ce9531c08e062d1bb63a9a7fb102cc027', 'record': 'docs/audits/cumulative-mechanical-reconciliation-001/exact-material-source-admission.md', 'mission': 'CUMULATIVE-MECHANICAL-RECONCILIATION-001'},
)


# The pre-existing e5 shader change is reviewed here without rewriting its
# original failed qualification. Exact hash custody is not graphical acceptance.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "e5a3cd523fac560fc42b2d56e0c3beac807309e7",
     "from_lf_sha256": "fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425",
     "to_lf_sha256": "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32",
     "record": "docs/audits/cumulative-production-admission-closure-001/palette-source-admission.md",
     "mission": ADMISSION_CLOSURE_MISSION},
)


TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "b79e4bb0bf02d1d8900d8ae7288cf69e45a7aed0",
     "from_lf_sha256": "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32",
     "to_lf_sha256": "305282c4f54ce80267eb8cf233c30badab5b32455c992b7aca3cc5c92a3f7afc",
     "record": "docs/audits/cumulative-production-admission-closure-001/palette-source-admission.md",
     "mission": ADMISSION_CLOSURE_MISSION},
)


# Restore the original selected dispatch after the retained Windows experiments.
# This inverse route authenticates exact existing bytes, not the unselected
# runtime-loop or noise specimens and not a new graphical performance claim.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "f6a7291d4c2fd398867ea0b30e60ebfe71884061",
     "from_lf_sha256": "305282c4f54ce80267eb8cf233c30badab5b32455c992b7aca3cc5c92a3f7afc",
     "to_lf_sha256": "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32",
     "record": "docs/audits/cumulative-production-admission-closure-001/palette-source-admission.md",
     "mission": ADMISSION_CLOSURE_MISSION},
)


# Authenticate the exact accepted-liquid/cumulative join, not any future edits.
# This is source custody only; all resulting-source execution remains open.
TRANSITIONS += (
    {"path": "native/include/cybersand/world.hpp",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "c1eb17e7bbc4bad3b9491057bbea486013f524d5afa7879b229a29937f8d59d2",
     "to_lf_sha256": "177ec06e2255911945f6a7c2d63cf725d7bb9443c6cc91175e63d5b06847dde6",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
    {"path": "native/src/world.cpp",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "41b910937856bc42692bc4d126f372078cc8d7e38c4b5b213b3faee1b04ae488",
     "to_lf_sha256": "434b12147abf565cbc11ff36b517944e7d58a2510f8c579de2626e4fafc35841",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
    {"path": "native/src/world_pressure.inc",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "e7c7980c490ccf1bbc9019b2be45dbff3bcf16e3670412d458710438c4c58ec6",
     "to_lf_sha256": "0ffe9af55532fde62d45f6c994be72a3ccaaec211c125c92beb67bbaefa12a33",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
    {"path": "native/src/world_quantity.inc",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "1c8e5742eafd6540a8d31521ac1d4c3ce9531c08e062d1bb63a9a7fb102cc027",
     "to_lf_sha256": "297657f95c80289890f8506145e64c862cb40e2e9a0190ef7a2665a9b88d03a1",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "b76e05837703c5d1977ad0dcfe7105e938db3974fdda5c551a7e4beffdc408dd",
     "to_lf_sha256": "5d6939f3b8a6c4a8fcf520e610bc379168439ac79371f67c29d1795bbf16c6f7",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
    {"path": "native/src/world_inertial.inc",
     "source_commit": "a93d504eed5130909cbe634ad9aff144fe4522cc",
     "from_lf_sha256": "51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491",
     "to_lf_sha256": "1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231",
     "record": "docs/audits/cumulative-liquid-native-reconciliation-preflight-001/C2B-PROTECTED-SOURCE.md",
     "mission": LIQUID_PREFLIGHT_MISSION},
)


# Exact retained presentation correction; this does not admit runtime results,
# earlier rejected experiments, other shader paths, or future working-tree bytes.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "fdcf4f6ae761a148efed41cd722ab8d75d6922cd",
     "from_lf_sha256": "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32",
     "to_lf_sha256": "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/palette-source-admission.md",
     "mission": FOUNDATION_PERFORMANCE_CLOSURE_MISSION},
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "dacc837fe4a6d1b6a67661764c028ad91f24fd4f",
     "from_lf_sha256": "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b",
     "to_lf_sha256": "03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/palette-source-admission.md",
     "mission": FOUNDATION_PERFORMANCE_CLOSURE_MISSION},
)


# Source-only admission of the retained corrective palette. This separate
# ordered mission cannot resume or expand any earlier computation scope.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "02ce8dbbd5996c22be295660efce4f3036aa6ea0",
     "from_lf_sha256": "03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f",
     "to_lf_sha256": "67ace26cc55a8840b6d38b1325efac5798a0dba2ea68c9076921d31fd9f08ed1",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/palette-source-admission.md",
     "mission": FOUNDATION_DEFINITIVE_ADMISSION_MISSION},
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "2172c95cf27d8d9cbbca37f42f9e21c4f3dc583e",
     "from_lf_sha256": "67ace26cc55a8840b6d38b1325efac5798a0dba2ea68c9076921d31fd9f08ed1",
     "to_lf_sha256": "28d5947e26b2169465c9cc1472888b5496737b06cbe5a82140fba5b5f1eb1472",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/palette-exact-noise-source-admission.md",
     "mission": FOUNDATION_DEFINITIVE_ADMISSION_MISSION},
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "63a18c96e1697f992c32024f7e471489bd5b305a",
     "from_lf_sha256": "28d5947e26b2169465c9cc1472888b5496737b06cbe5a82140fba5b5f1eb1472",
     "to_lf_sha256": "7dafec1f96e39a7bf7a47555c1cf6f9523bfb5655f73a78dea079065b5faf94f",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/palette-transport-source-admission.md",
     "mission": FOUNDATION_DEFINITIVE_ADMISSION_MISSION},
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "881bcf2405a2c7f1fb9b2a924c2b2011ade6d2e1",
     "from_lf_sha256": "7dafec1f96e39a7bf7a47555c1cf6f9523bfb5655f73a78dea079065b5faf94f",
     "to_lf_sha256": "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/palette-source-seam-admission.md",
     "mission": FOUNDATION_DEFINITIVE_ADMISSION_MISSION},
)


# This current mission follows the complete historical source chain.
# Admission authenticates exact retained bytes; it never grants runtime credit.
TRANSITIONS += (
    {"path": "native/src/world.cpp",
     "source_commit": "c877383205797aab4408250f6c942867d93e702b",
     "from_lf_sha256": "434b12147abf565cbc11ff36b517944e7d58a2510f8c579de2626e4fafc35841",
     "to_lf_sha256": "df7959f047b6c3cd08e5c6adc29f98ea14714c4e5603a02b74f78cd950936462",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/2026-12-08-native-copy-wave-source-admission.md",
     "mission": ASTRA_COMPLETION_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "c877383205797aab4408250f6c942867d93e702b",
     "from_lf_sha256": "5d6939f3b8a6c4a8fcf520e610bc379168439ac79371f67c29d1795bbf16c6f7",
     "to_lf_sha256": "a85d4e3e969c8e3900038b53b530e172c4573269ef778cc23608eec3b585677b",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/2026-12-08-native-copy-wave-source-admission.md",
     "mission": ASTRA_COMPLETION_MISSION},
)


# The later exact-column proof has its own ordered source-only scope. The
# earlier E copy/gather entries above remain immutable historical obligations.
TRANSITIONS += (
    {"path": "native/src/world.cpp",
     "source_commit": "1957805834dbd07361e5f68b9ee78f3041d9aa9e",
     "from_lf_sha256": "df7959f047b6c3cd08e5c6adc29f98ea14714c4e5603a02b74f78cd950936462",
     "to_lf_sha256": "3288381112cd4ca8e9d89a560e1727935f1b6c08b3960390a4dae40b730f5d58",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/2026-12-08-wave-column-source-admission.md",
     "mission": ASTRA_COLUMN_SUCCESSOR_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "1957805834dbd07361e5f68b9ee78f3041d9aa9e",
     "from_lf_sha256": "a85d4e3e969c8e3900038b53b530e172c4573269ef778cc23608eec3b585677b",
     "to_lf_sha256": "29122ed96b1c0d263ae69f8482ca1155175bdee5190a51d9108fa3ef1343e1e1",
     "record": "docs/audits/cumulative-foundation-performance-closure-002/2026-12-08-wave-column-source-admission.md",
     "mission": ASTRA_COLUMN_SUCCESSOR_MISSION},
)


# The reviewed implementation is already committed in this source ancestry.
# This source registration preserves every earlier transition and qualification.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "3daa5b2993968993e28444d5d9c4184f08205140",
     "from_lf_sha256": "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349",
     "to_lf_sha256": "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion004-eight-id-source-admission.md",
     "mission": ASTRA_PALETTE_COMPLETION_MISSION},
)


# The original native-GL atlas requires its literal endpoint mix. The actual
# implementation is a public ancestor; original scientific goldens stay frozen.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "00f95fbca36142fdedd47ffdde1ee645edf73626",
     "from_lf_sha256": "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf",
     "to_lf_sha256": "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673",
     "record": "docs/audits/cumulative-foundation-definitive-admission-003/2026-12-09-completion005-native-gl-endpoint-source-admission.md",
     "mission": ASTRA_PALETTE_BACKEND_COMPLETION_MISSION},
)


# The cumulative 007 application already carries both reviewed optional shader
# mechanisms, but omitted this independent catalogue-source registration. Bind
# their exact retained commits without altering the earlier lock or any oracle.
TRANSITIONS += (
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "dea8c13bedfd2fc8c58e1303ee634b5aa2b6ef80",
     "from_lf_sha256": "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673",
     "to_lf_sha256": "5c9235de94958dfd1e9d806fff9362892873a91d9ddfc371071a2a0ffaf954c5",
     "record": "docs/audits/cumulative-stability-and-merge-closure-008/2026-12-11-retained-007-palette-source-admission.md",
     "mission": STABILITY_CLOSURE_MISSION},
    {"path": "godot/shaders/material_palette.gdshader",
     "source_commit": "5d0cf68a91ceae671802b2a01ed488e8e09d7577",
     "from_lf_sha256": "5c9235de94958dfd1e9d806fff9362892873a91d9ddfc371071a2a0ffaf954c5",
     "to_lf_sha256": "250f59c5bfe619f701d3c2b0c1ff985ba15c6dbbd0e9dc58a2912ac8b377e840",
     "record": "docs/audits/cumulative-stability-and-merge-closure-008/2026-12-11-retained-007-palette-source-admission.md",
     "mission": STABILITY_CLOSURE_MISSION},
)


# Exact three-lineage implementation already published at the 009 foundation.
# These source-only entries do not qualify future M5 edits or runtime promotion.
TRANSITIONS += (
    {"path": 'godot/shaders/material_palette.gdshader',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": '250f59c5bfe619f701d3c2b0c1ff985ba15c6dbbd0e9dc58a2912ac8b377e840',
     "to_lf_sha256": '919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/include/cybersand/world.hpp',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": '177ec06e2255911945f6a7c2d63cf725d7bb9443c6cc91175e63d5b06847dde6',
     "to_lf_sha256": '32ca48821998716f94f35a0c8d10712e23a3809f43d1079fdecdf34d2a44caad',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/src/world.cpp',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": '3288381112cd4ca8e9d89a560e1727935f1b6c08b3960390a4dae40b730f5d58',
     "to_lf_sha256": 'ffa06ab159d6a3cf4f89c9c8e4f4ec3efd53e0e407d248c5730f2c21d253d320',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/src/world_base_kernels.inc',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": 'a840189039f4700b5781d0701347b4f177842be0c90ce119b016e41334f841df',
     "to_lf_sha256": '3fe49a01d592148eccebb45f7bd3d67195c19e4484f258ee09387804631c9cbe',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/src/world_pair_reaction.inc',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": '0aef8af2eb4ae09c1aea80fb2c0ac2102f3cca5ab2a887c1aa6ba9604128c9d5',
     "to_lf_sha256": 'ce8726dcfbbcef2cfdb39d8c3afad9ed14882be3ccb0abdae1aef2ac9f785bce',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/src/world_pressure.inc',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": '0ffe9af55532fde62d45f6c994be72a3ccaaec211c125c92beb67bbaefa12a33',
     "to_lf_sha256": 'e2570fdb4e48b12e8c30bac625072b20dc13e042f72fde0271468ce0727e3379',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": 'native/src/world_rule_prelude.inc',
     "source_commit": '58d5ef00c211ce5b9fc08747721571b8f65929cd',
     "from_lf_sha256": 'd3ddfa25d15377239c8ac8bfc7ab90f668a4728badfa9704ee110a3e1b588478',
     "to_lf_sha256": 'efcb968581e98f669f159bf88a5f9b5c60015c41bae6756596a7b08dd34fc5e5',
     "record": 'docs/audits/cumulative-feature-reconciliation-009/material-source-admission.md',
     "mission": FEATURE_RECONCILIATION_MISSION},
    {"path": "native/include/cybersand/world.hpp",
     "source_commit": "743d80e1392d35f6c55c4155daf37fc72afe3ce5",
     "from_lf_sha256": "32ca48821998716f94f35a0c8d10712e23a3809f43d1079fdecdf34d2a44caad",
     "to_lf_sha256": "37e30b77c709e9e8cb6115a6857e997d5d314b3e24101b5b7a166e2169623546",
     "record": "docs/audits/cumulative-feature-reconciliation-009/objectshard-world-source-admission.md",
     "mission": OBJECTSHARD_RECONCILIATION_MISSION},
    {"path": "native/src/world.cpp",
     "source_commit": "743d80e1392d35f6c55c4155daf37fc72afe3ce5",
     "from_lf_sha256": "ffa06ab159d6a3cf4f89c9c8e4f4ec3efd53e0e407d248c5730f2c21d253d320",
     "to_lf_sha256": "3eec4000882a1a069b9452327e76d08ca64d3eda6b4490ed3a93ea299dd3ce74",
     "record": "docs/audits/cumulative-feature-reconciliation-009/objectshard-world-source-admission.md",
     "mission": OBJECTSHARD_RECONCILIATION_MISSION},
    {"path": "native/include/cybersand/world.hpp",
     "source_commit": "83608c95362ca6bd174b482b0ef62c6ccf25acbb",
     "from_lf_sha256": "37e30b77c709e9e8cb6115a6857e997d5d314b3e24101b5b7a166e2169623546",
     "to_lf_sha256": "0601dd4969181e73124f68f08631fc44aab54b57c3a665d574d668d30e694703",
     "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-source-admission.md",
     "mission": DEVELOPMENT_BASELINE_MISSION},
    {"path": "native/src/world.cpp",
     "source_commit": "83608c95362ca6bd174b482b0ef62c6ccf25acbb",
     "from_lf_sha256": "3eec4000882a1a069b9452327e76d08ca64d3eda6b4490ed3a93ea299dd3ce74",
     "to_lf_sha256": "0fc7f7d50468eb50f4c9142118897eea3ee6b9a5cf5f1c764304445f04d70572",
     "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-source-admission.md",
     "mission": DEVELOPMENT_BASELINE_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "83608c95362ca6bd174b482b0ef62c6ccf25acbb",
     "from_lf_sha256": "29122ed96b1c0d263ae69f8482ca1155175bdee5190a51d9108fa3ef1343e1e1",
     "to_lf_sha256": "fdc4cae0dd85011eb8846db17fd1cb3af88875b0e30828eddfa8f490319ed0e4",
     "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-source-admission.md",
     "mission": DEVELOPMENT_BASELINE_MISSION},
    {"path": "native/src/world_pressure.inc",
     "source_commit": "83608c95362ca6bd174b482b0ef62c6ccf25acbb",
     "from_lf_sha256": "e2570fdb4e48b12e8c30bac625072b20dc13e042f72fde0271468ce0727e3379",
     "to_lf_sha256": "3d39f927e183c73cde70e1f379cf99615015573c901ecc74c03cd55f3e1b87f5",
     "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-source-admission.md",
     "mission": DEVELOPMENT_BASELINE_MISSION},
    {"path": "native/src/world.cpp",
     "source_commit": "ae8c4270592be3157af1d0d78b543e71eb26a4e8",
     "from_lf_sha256": "0fc7f7d50468eb50f4c9142118897eea3ee6b9a5cf5f1c764304445f04d70572",
     "to_lf_sha256": "b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889",
     "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-strict-loop-source-admission.md",
     "mission": DEVELOPMENT_BASELINE_MISSION},
)


# Append-only source registration. This authenticates the exact experimental
# implementation, not runtime admission or permission to change defaults.
TRANSITIONS += (
    {"path": "native/include/cybersand/world.hpp",
     "source_commit": "18acc5f91fa041535a58c5791b6ab36c5a58158e",
     "from_lf_sha256": "0601dd4969181e73124f68f08631fc44aab54b57c3a665d574d668d30e694703",
     "to_lf_sha256": "c35ca9241051ed2df7dbb7b24f6e2a67b128900aabba3a260a9b6260659c565c",
     "record": "docs/audits/2026-12-13-wave-hybrid-005-source-admission.md",
     "mission": WAVE_HYBRID_MISSION},
    {"path": "native/src/world.cpp",
     "source_commit": "18acc5f91fa041535a58c5791b6ab36c5a58158e",
     "from_lf_sha256": "b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889",
     "to_lf_sha256": "29e27b5e49eaca70a45ba0fc514a7e6cfcfcc7f9fa612fea44311d2dfbd7d1a8",
     "record": "docs/audits/2026-12-13-wave-hybrid-005-source-admission.md",
     "mission": WAVE_HYBRID_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "18acc5f91fa041535a58c5791b6ab36c5a58158e",
     "from_lf_sha256": "fdc4cae0dd85011eb8846db17fd1cb3af88875b0e30828eddfa8f490319ed0e4",
     "to_lf_sha256": "e21fa25a0a1e7fbe1005d6077e81a38711c24d5d64183544b792986f2b844746",
     "record": "docs/audits/2026-12-13-wave-hybrid-005-source-admission.md",
     "mission": WAVE_HYBRID_MISSION},
)


# Append-only: legacy continuation cannot silently omit the Hybrid sidecar.
TRANSITIONS += (
    {"path": "native/src/world_pressure.inc",
     "source_commit": "ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2",
     "from_lf_sha256": "3d39f927e183c73cde70e1f379cf99615015573c901ecc74c03cd55f3e1b87f5",
     "to_lf_sha256": "c1218019f11f9529784a4d8691bcb921bfb922f652288347011169646108f3a5",
     "record": "docs/audits/2026-12-15-wave-hybrid-legacy-save-refusal-source-admission.md",
     "mission": WAVE_HYBRID_LEGACY_REFUSAL_MISSION},
)


# Append-only: the opt-in drain slot does not broaden any earlier admission.
TRANSITIONS += (
    {"path": "native/include/cybersand/world.hpp",
     "source_commit": "76cd2ad747058091cce469d36d73ba3c72c64f9b",
     "from_lf_sha256": "c35ca9241051ed2df7dbb7b24f6e2a67b128900aabba3a260a9b6260659c565c",
     "to_lf_sha256": "ba4ee18c5224efdcadc0d5c65f5892c43792752183c1d33f00f9dbcfced864f2",
     "record": "docs/audits/2026-12-15-wave-discharge-005-source-admission.md",
     "mission": WAVE_DISCHARGE_MISSION},
    {"path": "native/src/world_wave.inc",
     "source_commit": "76cd2ad747058091cce469d36d73ba3c72c64f9b",
     "from_lf_sha256": "e21fa25a0a1e7fbe1005d6077e81a38711c24d5d64183544b792986f2b844746",
     "to_lf_sha256": "144ec69ebe78b25007b1de075e81d0b32c29b68adb6501b8fcaa45f70f8358a0",
     "record": "docs/audits/2026-12-15-wave-discharge-005-source-admission.md",
     "mission": WAVE_DISCHARGE_MISSION},
)


# Separate append-only correction: no earlier mission receives another path.
TRANSITIONS += (
    {"path": "native/src/world_pressure.inc",
     "source_commit": "b04e220de32c702150799740214baf2d2720a6ac",
     "from_lf_sha256": "c1218019f11f9529784a4d8691bcb921bfb922f652288347011169646108f3a5",
     "to_lf_sha256": "7c856d51b1f52d239344f87dbd7ba5a3b157cba433ab3a40479abd2fa6a3a5fd",
     "record": "docs/audits/2026-12-15-wave-discharge-005-source-admission.md",
     "mission": WAVE_DISCHARGE_HASH_MISSION},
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
    legacy_wave_source = BASE_SOURCE
    for index, entry in enumerate(records):
        where = f"transition {index}: "
        require(isinstance(entry, dict) and set(entry) == FIELDS, where + "exact fields required")
        name, commit, record = entry["path"], entry["source_commit"], entry["record"]
        require(isinstance(name, str) and name in ALLOWED_PATHS and name in expected,
                where + "path is outside explicitly reviewed computation")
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
        if name == "native/src/world_wave.inc" and MISSION_ORDER[mission] < MISSION_ORDER[NATIVE_CONVERGENCE_MISSION]:
            legacy_wave_source = commit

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
        legacy_wave = guard._retained_file(repository, legacy_wave_source, wave)
        require(guard.sha(legacy_wave) == guard.sha(original_wave) or wave_invalidation_only(original_wave, legacy_wave),
                "Wave source permits only the exact coordinator botanical invalidation seam")
        if MISSION_ORDER[latest_mission] < MISSION_ORDER[NATIVE_CONVERGENCE_MISSION]:
            require(guard.sha(current[wave]) == guard.sha(original_wave) or wave_invalidation_only(original_wave, current[wave]),
                    "Wave source permits only the exact coordinator botanical invalidation seam")
    return {"source_commit": latest, "base_source_commit": BASE_SOURCE,
            "mission": latest_mission, "disposition": "Draft/HOLD", "transitions": list(records),
            "input_count": len(current), "sources": current, "runtime_execution": False}
