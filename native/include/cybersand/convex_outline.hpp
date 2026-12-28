#pragma once
// A loose piece's collision outline, simplified. The exact cells, their rectangles, mass and
// occupancy stay what they are; this is only what the solver is given to collide with.
//
// Corroded and torn edges are staircases a cell high. Covered by rectangles, every step is a
// collider and every bite makes more. Here the piece is cut into bands along one axis and each
// band becomes a convex quad whose two sides follow the edge as straight lines, never further
// from it than `tolerance` cells. Quads cannot cross each other or themselves, holes need no
// special case, and a bite moves only the bands beside it. A plain box stays one box.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <span>
#include <vector>

namespace cybersand::convex_outline {

struct Point { float x{}, y{}; friend bool operator==(const Point&, const Point&) = default; };
using Quad = std::array<Point, 4>;   // clockwise on a y-down canvas; a corner may repeat
struct Settings {
    float tolerance = 1.0F;          // cells an edge may be off
    int bridge = 2;                  // pits and slits up to this wide are closed over
    int crumb = 6;                   // bands of fewer cells are left out of a large piece
    int large = 256;                 // and this is large
};

namespace detail {
struct Run { std::int32_t first{}, end{}; };   // half open

inline void bands(const std::vector<std::vector<Run>>& rows, const Settings& how, bool drop, bool turned, std::vector<Quad>& out) {
    // One open band for each run of the row above that goes on into exactly one run below.
    struct Band {
        std::int32_t start{}, last{}; Run now{};
        float left{}, right{}, left_low{}, left_high{}, right_low{}, right_high{}; int cells{};
    };
    std::vector<Band> open, next;
    const auto close = [&](const Band& band) {
        if (drop && band.cells < how.crumb) return;
        const float rows_ = static_cast<float>(band.last - band.start);
        const auto slope = [](float low, float high) { return low > 0.0F ? low : high < 0.0F ? high : 0.0F; };
        const float ls = rows_ > 0.0F ? slope(band.left_low, band.left_high) : 0.0F, rs = rows_ > 0.0F ? slope(band.right_low, band.right_high) : 0.0F;
        const float top = static_cast<float>(band.start), bottom = static_cast<float>(band.last + 1);
        float l0 = band.left - ls * 0.5F, l1 = band.left + ls * (rows_ + 0.5F), r0 = band.right - rs * 0.5F, r1 = band.right + rs * (rows_ + 0.5F);
        // Two sides that would meet inside the band meet in a point instead of crossing.
        if (l0 > r0) l0 = r0 = (l0 + r0) * 0.5F;
        if (l1 > r1) l1 = r1 = (l1 + r1) * 0.5F;
        Quad quad{{{l0, top}, {r0, top}, {r1, bottom}, {l1, bottom}}};
        if (turned) { for (auto& p : quad) std::swap(p.x, p.y); std::swap(quad[1], quad[3]); }
        out.push_back(quad);
    };
    for (std::size_t y = 0; y <= rows.size(); ++y) {
        static const std::vector<Run> none;
        const auto& runs = y < rows.size() ? rows[y] : none;
        next.clear();
        const auto meets = [](const Run& a, const Run& b) { return a.first < b.end && b.first < a.end; };
        for (const auto& run : runs) {
            Band* above = nullptr; int parents = 0;
            for (auto& band : open) if (meets(band.now, run)) { above = &band; ++parents; }
            int children = 0;
            if (parents == 1) for (const auto& other : runs) children += meets(above->now, other) ? 1 : 0;
            const auto left = static_cast<float>(run.first), right = static_cast<float>(run.end);
            if (parents == 1 && children == 1) {
                // The slopes that still keep every row so far within reach of both lines.
                Band grown = *above;
                const float n = static_cast<float>(static_cast<std::int32_t>(y) - grown.start);
                grown.left_low = std::max(grown.left_low, (left - how.tolerance - grown.left) / n);
                grown.left_high = std::min(grown.left_high, (left + how.tolerance - grown.left) / n);
                grown.right_low = std::max(grown.right_low, (right - how.tolerance - grown.right) / n);
                grown.right_high = std::min(grown.right_high, (right + how.tolerance - grown.right) / n);
                if (grown.left_low <= grown.left_high && grown.right_low <= grown.right_high) {
                    grown.last = static_cast<std::int32_t>(y); grown.now = run; grown.cells += run.end - run.first;
                    next.push_back(grown); above->cells = -1; continue;
                }
            }
            constexpr float kAny = 1.0e6F;
            next.push_back({static_cast<std::int32_t>(y), static_cast<std::int32_t>(y), run, left, right, -kAny, kAny, -kAny, kAny, run.end - run.first});
        }
        for (const auto& band : open) if (band.cells >= 0) close(band);
        open.swap(next);
    }
}

inline void bridge_runs(std::vector<Run>& runs, int gap) {
    std::size_t kept = 0;
    for (const auto& run : runs) {
        if (kept != 0 && run.first - runs[kept - 1].end <= gap) runs[kept - 1].end = std::max(runs[kept - 1].end, run.end);
        else runs[kept++] = run;
    }
    runs.resize(kept);
}
}  // namespace detail

// `rectangles`: x, y, width, height of an exact cover whose rectangles do not overlap.
inline std::vector<Quad> cover(std::span<const std::int32_t> rectangles, const Settings& how = {}) {
    std::vector<Quad> best, other;
    std::int32_t width = 0, height = 0; std::int64_t cells = 0;
    for (std::size_t i = 0; i + 3 < rectangles.size(); i += 4) {
        width = std::max(width, rectangles[i] + rectangles[i + 2]); height = std::max(height, rectangles[i + 1] + rectangles[i + 3]);
        cells += std::int64_t{rectangles[i + 2]} * rectangles[i + 3];
    }
    if (width <= 0 || height <= 0) return best;
    const bool drop = cells >= how.large;
    Settings used = how;
    if (cells < how.large / 4) used.tolerance = std::min(how.tolerance, 0.35F);   // a scrap keeps its shape
    for (const bool turned : {false, true}) {
        std::vector<std::vector<detail::Run>> rows(static_cast<std::size_t>(turned ? width : height));
        for (std::size_t i = 0; i + 3 < rectangles.size(); i += 4) {
            const auto along = turned ? rectangles[i + 1] : rectangles[i], reach = turned ? rectangles[i + 3] : rectangles[i + 2];
            const auto from = turned ? rectangles[i] : rectangles[i + 1], rows_ = turned ? rectangles[i + 2] : rectangles[i + 3];
            for (std::int32_t y = from; y < from + rows_; ++y) rows[static_cast<std::size_t>(y)].push_back({along, along + reach});
        }
        for (auto& row : rows) {
            std::sort(row.begin(), row.end(), [](const auto& a, const auto& b) { return a.first < b.first; });
            detail::bridge_runs(row, drop ? how.bridge : 0);
        }
        auto& out = turned ? other : best; out.clear();
        detail::bands(rows, used, drop, turned, out);
        if (out.empty()) detail::bands(rows, used, false, turned, out);   // all crumbs: keep them
    }
    return other.size() < best.size() ? other : best;
}

}  // namespace cybersand::convex_outline
