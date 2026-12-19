"""PERF-ENGINE-001C candidate W2v2 (applies after W1; replaces W2): per-column body rows.

Compared to W2 (001B):
* Mask-local offsets only. Per mask column the conservative occupied row
  interval is kept as mask-local [first, last) (uint64; last <= height), so no
  global endpoint such as `gy + 1` is ever formed. The strip-relative interval is
  obtained with the existing overflow-safe wave_clip_mask_axis from the
  representable global row of an occupied cell and a non-negative extent.
* Storage lives in TransientObstacleState and is sized (Wave Worlds only) in
  configure_transient_obstacles (before any state is mutated), proportional to
  the already-dense body_ids field. The per-tick rebuild resets and refills only
  the columns of occupied cells: O(occupied), no tick-time allocation.
Touches native/src/world.cpp and native/src/world_wave.inc of main 2e8d81dd9.
"""
from pathlib import Path
import sys

root = Path(sys.argv[1])


def patch(rel, pairs):
    p = root / rel
    s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (rel, s.count(old), old[:80])
        s = s.replace(old, new)
    p.write_bytes(s.encode())


patch("native/src/world.cpp", [
    ("""    std::vector<std::size_t> occupied_indices;
    std::uint16_t body_high_water = 0;""",
     """    std::vector<std::size_t> occupied_indices;
    // PERF-ENGINE-001 W2v2: per mask column, mask-local occupied rows [first, last).
    // Sized at configuration; rebuilt by the Wave owner from occupied_indices.
    std::vector<std::uint64_t> column_first, column_last;
    std::uint16_t body_high_water = 0;"""),
    ("""    (void)witness_discovery_rect(
        transient_obstacles_->region, soliding::ProducerReason::TransientMask, 0);
    clear_transient_obstacles();
    transient_obstacles_->region = region;""",
     """    // W2v2: allocate before mutating any mask state (bounded by the dense field).
    // Only Wave Worlds read them; others allocate nothing (the Wave path also
    // falls back to the occupied rectangle when the arrays are absent).
    const auto columns = wave_ != nullptr ? static_cast<std::size_t>(width) : std::size_t{0};
    std::vector<std::uint64_t> column_first(columns, std::numeric_limits<std::uint64_t>::max());
    std::vector<std::uint64_t> column_last(columns, 0U);
    (void)witness_discovery_rect(
        transient_obstacles_->region, soliding::ProducerReason::TransientMask, 0);
    clear_transient_obstacles();
    transient_obstacles_->region = region;"""),
    ("""            if (index >= state.body_ids.size()) continue;
            state.body_ids[index] = 0U;""",
     """            if (index >= state.body_ids.size()) continue;
            state.body_ids[index] = 0U;
            if (static_cast<std::size_t>(width) == state.column_first.size() &&
                static_cast<std::size_t>(width) == state.column_last.size()) {
                state.column_first[index % static_cast<std::size_t>(width)] = std::numeric_limits<std::uint64_t>::max();
                state.column_last[index % static_cast<std::size_t>(width)] = 0U;
            }"""),
    ("""    transient_obstacles_->occupied_indices.reserve(
        reserve_full_occupancy ? required : std::min<std::size_t>(required, 64U * 256U));""",
     """    transient_obstacles_->occupied_indices.reserve(
        reserve_full_occupancy ? required : std::min<std::size_t>(required, 64U * 256U));
    transient_obstacles_->column_first.swap(column_first);
    transient_obstacles_->column_last.swap(column_last);"""),
])

patch("native/src/world_wave.inc", [
    ("""        for (const auto index : transient_obstacles_->occupied_indices) {
            const auto x = index % mask_width, y = index / mask_width;
            min_x = std::min(min_x, x); max_x = std::max(max_x, x);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
        }""",
     """        auto& column_first = transient_obstacles_->column_first;
        auto& column_last = transient_obstacles_->column_last;
        const bool columns = column_first.size() == mask_width && column_last.size() == mask_width;
        if (columns)
            for (const auto index : transient_obstacles_->occupied_indices) {
                column_first[index % mask_width] = std::numeric_limits<std::uint64_t>::max();
                column_last[index % mask_width] = 0U;
            }
        for (const auto index : transient_obstacles_->occupied_indices) {
            const auto x = index % mask_width, y = index / mask_width;
            min_x = std::min(min_x, x); max_x = std::max(max_x, x);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
            if (columns) {
                column_first[x] = std::min<std::uint64_t>(column_first[x], y);
                column_last[x] = std::max<std::uint64_t>(column_last[x], static_cast<std::uint64_t>(y) + 1U);
            }
        }"""),
    ("""        const bool body_column = masked_column && occupied_last > occupied_first &&
                                 lx >= occupied_first_x && lx < occupied_last_x;""",
     """        // Strip rows [body_first, body_last) that can hold a body cell in this column.
        // Without per-column data, fall back to the whole occupied rectangle.
        std::int32_t body_first = 0, body_last = 0;
        if (masked_column && occupied_last > occupied_first && lx >= occupied_first_x && lx < occupied_last_x) {
            const auto& column_first = transient_obstacles_->column_first;
            const auto& column_last = transient_obstacles_->column_last;
            // lx is inside the mask's clipped x-range, so this is the exact non-negative offset.
            const auto mx = static_cast<std::uint64_t>(origin_x + lx) - static_cast<std::uint64_t>(mask.x);
            if (mx < column_first.size() && mx < column_last.size()) {
                if (column_first[mx] < column_last[mx]) {
                    // An occupied cell's global row is representable; the extent is non-negative.
                    const auto rows_clip = wave_clip_mask_axis(origin_y, rows,
                        static_cast<std::int64_t>(static_cast<std::uint64_t>(mask.y) + column_first[mx]),
                        static_cast<std::int64_t>(column_last[mx] - column_first[mx]));
                    body_first = rows_clip[0];
                    body_last = rows_clip[1];
                }
            } else {
                body_first = occupied_first;
                body_last = occupied_last;
            }
        }
        const bool body_column = body_last > body_first;"""),
    ("""        if (masked_column && lx >= occupied_first_x && lx < occupied_last_x) {
            for (auto r = occupied_first; r < occupied_last; ++r) {""",
     """        if (body_column) {
            for (auto r = body_first; r < body_last; ++r) {"""),
])
print("W2v2 colmask patched", root)
