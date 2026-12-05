#pragma once

#include <algorithm>
#include <array>
#include <cstdint>
#include <utility>
#include <vector>

namespace cybersand::salva_boundary {
constexpr int extent = 64;
using Rows = std::array<std::uint64_t, extent>;
struct Rectangle { int x, y, width, height; };

inline bool occupied(const Rows& rows, int x, int y) {
    return ((rows[y] >> x) & 1U) != 0U;
}
inline void set(Rows& rows, int x, int y) { rows[y] |= std::uint64_t{1} << x; }

// Hard cells retain exact occupancy. Only dense powder blocks may expand,
// using the established >= 50% threshold and optional top trim.
inline Rows packed_mask(const Rows& hard, const Rows& powder, bool trim_tops) {
    Rows result = hard;
    constexpr int block = 4;
    for (int y = 0; y < extent; y += block) {
        for (int x = 0; x < extent; x += block) {
            int count = 0, top = block;
            for (int dy = 0; dy < block; ++dy) {
                for (int dx = 0; dx < block; ++dx) {
                    if (occupied(powder, x + dx, y + dy)) {
                        ++count;
                        top = std::min(top, dy);
                    }
                }
            }
            if (count < block * block / 2) continue;
            for (int dy = trim_tops ? top : 0; dy < block; ++dy)
                result[y + dy] |= std::uint64_t{15} << x;
        }
    }
    return result;
}

// Non-overlapping exact run partition. The previous run is retired unless
// this row actually extends it. Transposing gives a second valid partition.
inline std::vector<Rectangle> partition(const Rows& rows, bool transpose) {
    std::vector<Rectangle> done, active, next;
    const auto solid = [&](int x, int y) {
        return transpose ? occupied(rows, y, x) : occupied(rows, x, y);
    };
    for (int y = 0; y < extent; ++y) {
        next.clear();
        std::size_t cursor = 0;
        for (int x = 0; x < extent;) {
            if (!solid(x, y)) { ++x; continue; }
            int end = x + 1;
            while (end < extent && solid(end, y)) ++end;
            const int width = end - x;
            while (cursor < active.size() && active[cursor].x < x)
                done.push_back(active[cursor++]);
            if (cursor < active.size() && active[cursor].x == x) {
                auto previous = active[cursor++];
                if (previous.width == width) {
                    ++previous.height;
                    next.push_back(previous);
                } else {
                    done.push_back(previous);
                    next.push_back({x, y, width, 1});
                }
            } else next.push_back({x, y, width, 1});
            x = end;
        }
        while (cursor < active.size()) done.push_back(active[cursor++]);
        active.swap(next);
    }
    done.insert(done.end(), active.begin(), active.end());
    if (transpose) for (auto& r : done) {
        std::swap(r.x, r.y);
        std::swap(r.width, r.height);
    }
    return done;
}

inline std::vector<Rectangle> rectangles(const Rows& rows) {
    auto horizontal = partition(rows, false);
    if (horizontal.size() <= 1) return horizontal;
    auto vertical = partition(rows, true);
    auto result = vertical.size() < horizontal.size() ? std::move(vertical) : std::move(horizontal);
    std::sort(result.begin(), result.end(), [](const Rectangle& a, const Rectangle& b) {
        if (a.y != b.y) return a.y < b.y;
        if (a.x != b.x) return a.x < b.x;
        if (a.height != b.height) return a.height < b.height;
        return a.width < b.width;
    });
    return result;
}
} // namespace cybersand::salva_boundary
