#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <limits>

namespace cybersand::m5_support_wake {

// Conservative world-space bounds of authenticated, installed rectangles.
// An unavailable bound cannot prove separation.
struct Bounds {
    double min_x{}, min_y{}, max_x{}, max_y{};
    bool valid{};

    bool include(double x, double y) noexcept {
        if (!std::isfinite(x) || !std::isfinite(y)) return false;
        if (!valid) {
            min_x = max_x = x;
            min_y = max_y = y;
            valid = true;
        } else {
            min_x = std::min(min_x, x); max_x = std::max(max_x, x);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
        }
        return true;
    }
};

inline bool possibly_adjacent(const Bounds& a, const Bounds& b, double gap) noexcept {
    if (!a.valid || !b.valid || !std::isfinite(gap) || gap < 0.) return true;
    return !(a.max_x + gap < b.min_x || b.max_x + gap < a.min_x ||
             a.max_y + gap < b.min_y || b.max_y + gap < a.min_y);
}

// The pinned Rapier addon supplies its startup integration settings in
// world-cell units (length_unit * normalized distance). The additional
// linear-error and one-cell allowance only broaden uncertain adjacency.
inline double conservative_gap(double length, double prediction, double allowance, double error) noexcept {
    if (!std::isfinite(length) || length <= 0. || !std::isfinite(prediction) || prediction < 0. ||
        !std::isfinite(allowance) || allowance < 0. || !std::isfinite(error) || error < 0.)
        return std::numeric_limits<double>::quiet_NaN();
    return length * (std::max(prediction, allowance) + 2. * error) + 1.;
}

template<std::size_t N> struct Selection {
    std::array<bool, N> connected{};
    bool conservative{};
};

// Keep all reported contact edges, including edges outside the spatial bound.
// Only an incomplete report may require inferred edges. In that case expand
// through physically plausible neighbours, not through unrelated sleepers.
// Without a certified gap retain the previous complete-cohort fallback.
template<std::size_t N>
Selection<N> select(std::size_t count, std::size_t source,
        std::array<std::array<bool, N>, N> edges,
        const std::array<bool, N>& sleeping,
        const std::array<bool, N>& incomplete,
        const std::array<Bounds, N>& bounds, double gap) noexcept {
    Selection<N> result;
    if (count > N || source >= count) return result;
    result.connected[source] = true;
    auto expand = [&] {
        for (std::size_t pass = 0; pass < count; ++pass)
            for (std::size_t i = 0; i < count; ++i)
                if (result.connected[i])
                    for (std::size_t j = 0; j < count; ++j)
                        if (edges[i][j]) result.connected[j] = true;
    };
    expand();
    for (std::size_t i = 0; i < count; ++i)
        if (incomplete[i] && (result.connected[i] || sleeping[i]))
            result.conservative = true;
    if (!result.conservative) return result;
    if (!std::isfinite(gap) || gap < 0.) {
        std::fill_n(result.connected.begin(), count, true);
        return result;
    }
    for (std::size_t i = 0; i < count; ++i)
        for (std::size_t j = 0; j < i; ++j)
            if ((incomplete[i] || incomplete[j]) && possibly_adjacent(bounds[i], bounds[j], gap))
                edges[i][j] = edges[j][i] = true;
    expand();
    return result;
}

} // namespace cybersand::m5_support_wake
