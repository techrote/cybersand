"""PERF-ENGINE-001 candidate W2 (applies after W1): per-column occupied body rows.

`occupied_mask_bounds` is one rectangle around every occupied mask cell, so a
few bodies spread across the canvas make almost every full-height strip column
a "body column": W1 cannot certify it and the column pass probes
transient_obstacle_at over the whole rectangle height. W2 records, per mask
column, the conservative occupied row interval (from the same occupied_indices
the rectangle is built from) and uses it both for W1's body test and for the
probe loop. Rows outside the interval return body 0 by construction, so the
probe loop elides only lookups known to return zero.

Prototype note: the per-column arrays are resized when the mask width changes
(the first prepared tick after configure_transient_obstacles); a production
version would size them in configure_transient_obstacles.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_wave.inc"
s = p.read_text()


def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (s.count(old), old[:80])
    s = s.replace(old, new)


rep("""    RectI64 occupied_mask_bounds{};
""", """    RectI64 occupied_mask_bounds{};
    // PERF-ENGINE-001 W2: per mask column, global occupied rows [first, last).
    std::vector<std::int64_t> column_first, column_last;
""")
rep("""        for (const auto index : transient_obstacles_->occupied_indices) {
            const auto x = index % mask_width, y = index / mask_width;
            min_x = std::min(min_x, x); max_x = std::max(max_x, x);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
        }""", """        if (state.column_first.size() != mask_width) {
            state.column_first.assign(mask_width, 0);
            state.column_last.assign(mask_width, 0);
        }
        std::fill(state.column_first.begin(), state.column_first.end(), std::numeric_limits<std::int64_t>::max());
        std::fill(state.column_last.begin(), state.column_last.end(), std::numeric_limits<std::int64_t>::min());
        for (const auto index : transient_obstacles_->occupied_indices) {
            const auto x = index % mask_width, y = index / mask_width;
            min_x = std::min(min_x, x); max_x = std::max(max_x, x);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
            const auto gy = mask.y + static_cast<std::int64_t>(y);
            state.column_first[x] = std::min(state.column_first[x], gy);
            state.column_last[x] = std::max(state.column_last[x], gy + 1);
        }""")
rep("""        const bool body_column = masked_column && occupied_last > occupied_first &&
                                 lx >= occupied_first_x && lx < occupied_last_x;""",
    """        // Strip rows [body_first, body_last) that can hold a body cell in this column.
        std::int32_t body_first = 0, body_last = 0;
        if (masked_column && occupied_last > occupied_first && lx >= occupied_first_x && lx < occupied_last_x) {
            const auto mx = static_cast<std::size_t>(static_cast<std::uint64_t>(origin_x + lx) -
                                                     static_cast<std::uint64_t>(mask.x));
            if (mx < state.column_first.size() && state.column_first[mx] < state.column_last[mx]) {
                body_first = static_cast<std::int32_t>(std::clamp<std::int64_t>(state.column_first[mx] - origin_y, 0, rows));
                body_last = static_cast<std::int32_t>(std::clamp<std::int64_t>(state.column_last[mx] - origin_y, 0, rows));
            }
        }
        const bool body_column = body_last > body_first;""")
rep("""        if (masked_column && lx >= occupied_first_x && lx < occupied_last_x) {
            for (auto r = occupied_first; r < occupied_last; ++r) {""",
    """        if (body_column) {
            for (auto r = body_first; r < body_last; ++r) {""")
p.write_bytes(s.encode())
print("W2 colmask patched", p)
