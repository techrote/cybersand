"""PERF-ENGINE-001 candidate W3 (applies after W1+W2): exact inert-prefix trim.

A cold World solves every chunk, so each strip is a full-height group and any
Water in a column sends every row of every chunk through the column kernel.
Most of those rows belong to the leading run of chunks above the Water whose
column segment holds neither Water nor Oil with current derived state (W1's
`nowet` certificate) and no body cell. For such a prefix:

* settle (bottom-up) cannot change it when the carried overfill reaching its
  bottom boundary is zero; that is checked at run time and otherwise the prefix
  is loaded and settled exactly as before (fallback);
* heads (top-down) leave a state after any inert row that depends only on that
  row: Empty -> ceiling false, Solid -> ceiling true, carried/index 0. The two
  boundary rows are always loaded so Oil-lid look-behind sees true values;
* support and depth passes produce nothing in rows without Water;
* scatter writes for the prefix are no-ops except the dry/nowet marks and the
  clean/empty certificates, which are reproduced from the certificate.

The logical topology (groups, tasks, rounds, faces) is unchanged; only per-row
work proven to be a no-op is elided. With CYBERSAND_WAVE_VERIFY_NOWET the
prefix is still computed in full and the claim is checked (terminate on a
change in any prefix weight/meta/mass when the boundary carry was zero).
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_wave.inc"
s = p.read_text()


def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (s.count(old), old[:80])
    s = s.replace(old, new)


# 1. Prefix selection + lazy read.
rep("""        constexpr std::int32_t oil_lid = -2;
        for (std::uint32_t c = 0; c < task.count; ++c) {
            const auto& chunk = *entries[c].chunk;
            if (c < kMaximumGroup && (skip[c] || (WithEmptyDerived && reuse_empty[c]))) {
                // Both certificates prove Empty cells and zero derived flags.
                // All column physics still runs, so inflow from above may
                // invalidate the certificate before scatter.
                const auto base = static_cast<std::size_t>(c) * static_cast<std::size_t>(size);
                std::fill_n(mass + base, size, 0);
                std::fill_n(flags + base, size, std::uint8_t{0});
                continue;
            }
            const auto* cells = chunk.cells.data() + lx;
            const auto* meta = chunk.wave->meta.data() + lx;
            const auto base = static_cast<std::int32_t>(c) * size;
            for (std::int32_t ly = 0; ly < size; ++ly) {""",
    """        constexpr std::int32_t oil_lid = -2;
        // W3: leading inert chunks (no Water/Oil, current derived state, no body rows).
        std::uint32_t inert_top = 0;
        while (inert_top + 1 < task.count && inert_top < kMaximumGroup) {
            const auto& w = *entries[inert_top].chunk->wave;
            if (!(w.min_y == 0 && w.max_y == size && w.min_x <= first_x && w.max_x >= last_x &&
                  w.nowet[static_cast<std::size_t>(lx)] != 0U)) break;
            if (body_column && body_first < static_cast<std::int32_t>(inert_top + 1) * size) break;
            ++inert_top;
        }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        std::int32_t trim = 0;
        const std::int32_t claim = static_cast<std::int32_t>(inert_top) * size;
#else
        std::int32_t trim = static_cast<std::int32_t>(inert_top) * size;
        constexpr std::int32_t claim = 0;
#endif
        const auto read_chunk = [&](std::uint32_t c, std::int32_t ly0, std::int32_t ly1) {
            const auto& chunk = *entries[c].chunk;
            if (c < kMaximumGroup && (skip[c] || (WithEmptyDerived && reuse_empty[c]))) {
                // Both certificates prove Empty cells and zero derived flags.
                // All column physics still runs, so inflow from above may
                // invalidate the certificate before scatter.
                const auto base = static_cast<std::size_t>(c) * static_cast<std::size_t>(size);
                std::fill_n(mass + base + ly0, ly1 - ly0, 0);
                std::fill_n(flags + base + ly0, ly1 - ly0, std::uint8_t{0});
                return;
            }
            const auto* cells = chunk.cells.data() + lx;
            const auto* meta = chunk.wave->meta.data() + lx;
            const auto base = static_cast<std::int32_t>(c) * size;
            for (std::int32_t ly = ly0; ly < ly1; ++ly) {""")
rep("""                flags[base + ly] = meta[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size)] & WaveChunk::kFull;
            }
        }
        if (body_column) {""",
    """                flags[base + ly] = meta[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size)] & WaveChunk::kFull;
            }
        };
        for (std::uint32_t c = 0; c < task.count; ++c) {
            const auto first_row = static_cast<std::int32_t>(c) * size;
            // The two rows above the trim are always loaded (Oil look-behind, heads state).
            if (first_row + size <= trim - 2) continue;
            read_chunk(c, std::max(0, trim - 2 - first_row), size);
        }
        if (body_column) {""")

# 2. Settle: runtime carry check with exact fallback.
rep("""        for (auto r = rows - 1; r >= 0; --r) {
            if (mass[r] < 0) {
                retain_overfill(r + 1, segment_bottom);
                segment_bottom = r - 1;
                dst = -1;
                chain = false;
                continue;
            }
            auto amount = static_cast<std::int64_t>(mass[r]) + carry;
            carry = 0;
            // Spill lets loose liquid fall `fall` cells per round: `dst` then
            // stays the lowest free cell of the open run instead of the nearest.
            if (amount == 0) { if (fall == 1 || dst <= r) dst = r; chain = false; continue; }""",
    """        const auto settle_row = [&](std::int32_t r) {
            if (mass[r] < 0) {
                retain_overfill(r + 1, segment_bottom);
                segment_bottom = r - 1;
                dst = -1;
                chain = false;
                return;
            }
            auto amount = static_cast<std::int64_t>(mass[r]) + carry;
            carry = 0;
            // Spill lets loose liquid fall `fall` cells per round: `dst` then
            // stays the lowest free cell of the open run instead of the nearest.
            if (amount == 0) { if (fall == 1 || dst <= r) dst = r; chain = false; return; }""")
rep("""            if (dst <= r || mass[dst] >= maximum) dst = mass[r] < maximum ? r : -1;
        }
        retain_overfill(0, segment_bottom);""",
    """            if (dst <= r || mass[dst] >= maximum) dst = mass[r] < maximum ? r : -1;
        };
        const auto boundary = trim > 0 ? trim : claim;
        for (auto r = rows - 1; r >= boundary; --r) settle_row(r);
        // With no carried overfill an inert row neither gives nor receives.
        [[maybe_unused]] const bool claim_holds = claim > 0 && carry == 0;
        if (trim > 0 && carry != 0) {
            // Fallback: overfill rises into the prefix. Load and settle it exactly.
            for (std::uint32_t c = 0; c < inert_top; ++c) read_chunk(c, 0, c + 1 == inert_top ? size - 2 : size);
            trim = 0;
        }
        if (trim == 0) for (auto r = boundary - 1; r >= 0; --r) settle_row(r);
        retain_overfill(0, segment_bottom);""")

# 3. Support pass.
rep("""            bool support = true;
            for (auto r = rows - 1; r >= 0; --r) {""",
    """            bool support = true;
            for (auto r = rows - 1; r >= trim; --r) {""")

# 4. Heads: state after the last inert prefix row.
rep("""        bool ceiling = index < 0;
        if (ceiling) index = 0;
        for (std::int32_t r = 0; r < rows; ++r) {""",
    """        bool ceiling = index < 0;
        if (ceiling) index = 0;
        if (trim > 0) {
            // Exactly what the heads pass leaves after an inert (Empty or Solid) row.
            weight[trim - 1] = 0;
            flags[trim - 1] = mass[trim - 1] < 0 ? WaveChunk::kSolid : std::uint8_t{0};
            ceiling = mass[trim - 1] < 0;
            carried = 0;
            index = 0;
        }
        for (std::int32_t r = trim; r < rows; ++r) {""")

# 5. Depth pass.
rep("""        for (std::int32_t r = 0; r < rows;) {
            if ((flags[r] & WaveChunk::kWet) == 0U""",
    """        for (std::int32_t r = trim; r < rows;) {
            if ((flags[r] & WaveChunk::kWet) == 0U""")

# 6. Scatter: reproduce prefix bookkeeping from the certificate; per-chunk body test.
rep("""            bool any = false, wet = false, oil = false;
            for (std::int32_t ly = 0; ly < size; ++ly) {
                any = any || mass[base + ly] != 0;
                wet = wet || mass[base + ly] > 0;
                oil = oil || mass[base + ly] == oil_lid;
            }""",
    """            bool any = false, wet = false, oil = false;
            if (base < trim) {
                any = wave.nowet[static_cast<std::size_t>(lx)] == 1U;
            } else for (std::int32_t ly = 0; ly < size; ++ly) {
                any = any || mass[base + ly] != 0;
                wet = wet || mass[base + ly] > 0;
                oil = oil || mass[base + ly] == oil_lid;
            }
            const bool body_chunk = body_column && body_first < base + size && body_last > base;""")
rep("""                !wet && !oil && !body_column && wave.min_y == 0""", """                !wet && !oil && !body_chunk && wave.min_y == 0""")
rep("""            for (std::int32_t ly = 0; ly < size; ++ly) {
                const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx);
                const auto r = base + ly;
                if (!wave.included(lx, ly)) continue;""",
    """            if (base < trim) continue;
            [[maybe_unused]] const bool prefix_claim = claim_holds && base < claim;
            for (std::int32_t ly = 0; ly < size; ++ly) {
                const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx);
                const auto r = base + ly;
                if (!wave.included(lx, ly)) continue;""")
rep("""                if (inert_claim && (wave.weight[at] != weight[r] || wave.meta[at] != flags[r])) std::terminate();""",
    """                if ((inert_claim || prefix_claim) && (wave.weight[at] != weight[r] || wave.meta[at] != flags[r])) std::terminate();""")
rep("""                if (inert_claim && before != mass[r]) std::terminate();""",
    """                if ((inert_claim || prefix_claim) && before != mass[r]) std::terminate();""")
p.write_bytes(s.encode())
print("W3 trim patched", p)
