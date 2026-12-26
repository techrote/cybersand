"""PERF-ENGINE-001 candidate W1: exact masked-column inert skip for Wave Flow.

Applies to native/src/world_wave.inc of accepted main 2e8d81dd9.

The allocated body-mask region forces every masked column through the full
column computation and disables the flux pass's dry-face shortcut, even when no
body occupies the column. W1 adds a derived, never-hashed, never-serialized
per-column certificate `nowet` (0 unknown, 1 no Water/Oil but some non-Empty,
2 all Empty). It is set only from a full column computation of a fully
included column outside the occupied body bounds, and cleared exactly where the
existing `dry` mark is cleared (dry_reset processing and wave_write_mass).
For a column with no Water and no Oil the recomputed derived state is purely
local (weight 0, meta kSolid for non-Empty, 0 for Empty), so a column inert in
every chunk of its group is skipped with exactly the authoritative writes the
full path would make (dry mark 0 and the any-material clean/empty bookkeeping).

Define CYBERSAND_WAVE_VERIFY_NOWET to run the full path anyway and terminate
if a claimed-inert column or face would change any state.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_wave.inc"
s = p.read_text()


def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (s.count(old), old[:80])
    s = s.replace(old, new)


# A. Storage.
rep("""    std::vector<std::uint8_t> dry;
    std::array<bool, 2> dry_reset{true, true};""",
    """    std::vector<std::uint8_t> dry;
    // PERF-ENGINE-001 W1, derived cache only (never hashed or serialized):
    // per column 0 unknown, 1 holds neither Water nor Oil (weight 0, meta
    // kSolid/0 current), 2 additionally all Empty. Cleared with `dry`.
    std::vector<std::uint8_t> nowet;
    std::array<bool, 2> dry_reset{true, true};""")
rep("dry(columns, 0) {}", "dry(columns, 0), nowet(columns, 0) {}")

# B. dry_reset processing.
rep("""        std::fill_n(wave.dry.data() + first_x, last_x - first_x, std::uint8_t{0});
        wave.dry_reset[task.half] = false;""",
    """        std::fill_n(wave.dry.data() + first_x, last_x - first_x, std::uint8_t{0});
        std::fill_n(wave.nowet.data() + first_x, last_x - first_x, std::uint8_t{0});
        wave.dry_reset[task.half] = false;""")

# C. Water written into a column.
rep("    chunk.wave->dry[column] = 0;\n", "    chunk.wave->dry[column] = 0;\n    chunk.wave->nowet[column] = 0;\n")

# D. Masked inert-column skip.
rep("""        const bool masked_column = mask_last > mask_first && lx >= mask_first_x && lx < mask_last_x;
        if (!masked_column) {""",
    """        const bool masked_column = mask_last > mask_first && lx >= mask_first_x && lx < mask_last_x;
        const bool body_column = masked_column && occupied_last > occupied_first &&
                                 lx >= occupied_first_x && lx < occupied_last_x;
        [[maybe_unused]] bool inert_claim = false;
        if (masked_column && !body_column) {
            bool inert = true;
            for (std::uint32_t c = 0; c < task.count && inert; ++c) {
                const auto& w = *entries[c].chunk->wave;
                inert = w.min_y == 0 && w.max_y == size && w.min_x <= first_x && w.max_x >= last_x &&
                        w.nowet[static_cast<std::size_t>(lx)] != 0U;
            }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            inert_claim = inert;
#else
            if (inert) {
                // Exactly the authoritative writes of the full masked path for a
                // column holding no Water/Oil with current derived state: the
                // masked dry mark 0, and any non-Empty material retires the
                // clean/empty certificates. Weight/meta/cells are unchanged.
                for (std::uint32_t c = 0; c < task.count; ++c) {
                    auto& w = *entries[c].chunk->wave;
                    w.dry[static_cast<std::size_t>(lx)] = 0;
                    if (c < kMaximumGroup && w.nowet[static_cast<std::size_t>(lx)] == 1U) {
                        empty[c] = false;
                        w.clean[task.half] = false;
                        skip[c] = false;
                        if constexpr (WithEmptyDerived) {
                            if (w.empty_derived[task.half]) w.empty_derived[task.half] = false;
                            reuse_empty[c] = false;
                        }
                    }
                }
                continue;
            }
#endif
        }
        if (!masked_column) {""")

# E. Certificate maintenance in the scatter.
rep("""            bool any = false, wet = false;
            for (std::int32_t ly = 0; ly < size; ++ly) {
                any = any || mass[base + ly] != 0;
                wet = wet || mass[base + ly] > 0;
            }""",
    """            bool any = false, wet = false, oil = false;
            for (std::int32_t ly = 0; ly < size; ++ly) {
                any = any || mass[base + ly] != 0;
                wet = wet || mass[base + ly] > 0;
                oil = oil || mass[base + ly] == oil_lid;
            }""")
rep("""            wave.dry[static_cast<std::size_t>(lx)] = mark;
            if (c < kMaximumGroup) {""",
    """            wave.dry[static_cast<std::size_t>(lx)] = mark;
            wave.nowet[static_cast<std::size_t>(lx)] =
                !wet && !oil && !body_column && wave.min_y == 0 && wave.max_y == size &&
                wave.min_x <= first_x && wave.max_x >= last_x ? (any ? std::uint8_t{1} : std::uint8_t{2}) : std::uint8_t{0};
            if (c < kMaximumGroup) {""")
# Verify: a claimed-inert column must not change derived state or cells.
rep("""                if (!wave.included(lx, ly)) continue;
                wave.weight[at] = weight[r];
                wave.meta[at] = flags[r];
                if (mass[r] < 0) continue;
                auto& cell = chunk.cells[at];
                const auto before = cell.material_value() == Material::Water
                                        ? static_cast<std::int32_t>(cell.state_a_value()) : 0;""",
    """                if (!wave.included(lx, ly)) continue;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (inert_claim && (wave.weight[at] != weight[r] || wave.meta[at] != flags[r])) std::terminate();
#endif
                wave.weight[at] = weight[r];
                wave.meta[at] = flags[r];
                if (mass[r] < 0) continue;
                auto& cell = chunk.cells[at];
                const auto before = cell.material_value() == Material::Water
                                        ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (inert_claim && before != mass[r]) std::terminate();
#endif""")

# F. Flux pass dry faces under a mask.
rep("""                dry_face[lx] = mine && theirs;
            }
        }""",
    """                dry_face[lx] = mine && theirs;
            }
        }
        [[maybe_unused]] bool inert_face[1024] = {};
        if (state.mask_present && size <= 1024 && !wave.dry_reset[0] && !wave.dry_reset[1]) {
            for (auto lx = start_x; lx < last_x; ++lx) {
                const auto mine = wave.nowet[static_cast<std::size_t>(lx)] != 0U;
                const auto theirs = lx + 1 < size ? wave.nowet[static_cast<std::size_t>(lx) + 1U] != 0U
                    : right != nullptr && !right->wave->dry_reset[0] && right->wave->nowet[0] != 0U;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                inert_face[lx] = mine && theirs;
#else
                dry_face[lx] = mine && theirs;
#endif
            }
        }""")
rep("""                const auto meta_a = wave.meta[i], meta_b = other->wave->meta[j];
""", """                const auto meta_a = wave.meta[i], meta_b = other->wave->meta[j];
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (inert_face[lx] && ((meta_a | meta_b) & WaveChunk::kWet) != 0U) std::terminate();
#endif
""")
# Memory accounting includes the certificate storage.
rep("chunk->wave->meta.capacity() + chunk->wave->dry.capacity() + sizeof(WaveChunk);",
    "chunk->wave->meta.capacity() + chunk->wave->dry.capacity() + chunk->wave->nowet.capacity() + sizeof(WaveChunk);")
p.write_bytes(s.encode())
print("W1 nowet patched", p)
