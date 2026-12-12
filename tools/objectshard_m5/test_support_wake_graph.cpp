#include "../../godot/native_extension/object_shard_support_wake_graph.hpp"
#include <cstdlib>
#include <iostream>
#include <limits>

using namespace cybersand::m5_support_wake;

namespace {
constexpr std::size_t N = 20;
using Edges = std::array<std::array<bool, N>, N>;
using Flags = std::array<bool, N>;
using Cohort = std::array<Bounds, N>;
unsigned checks = 0;
void require(bool value, const char* message) {
    ++checks;
    if (!value) { std::cerr << message << '\n'; std::exit(1); }
}
Bounds rect(double x, double y, double w, double h) {
    Bounds b;
    if (!b.include(x, y) || !b.include(x + w, y + h)) std::abort();
    return b;
}
}

int main() {
    Edges edges{}; Flags sleeping{}, incomplete{}; Cohort bounds{};
    bounds[0] = rect(75, 39, 9, 5);
    bounds[1] = rect(52, 217, 3, 3);
    sleeping[1] = incomplete[1] = true;
    auto r = select(2, 0, edges, sleeping, incomplete, bounds, 3.);
    require(r.conservative && r.connected[0] && !r.connected[1], "remote sleeping compact must not wake");
    bounds[0] = rect(18, 212, 16, 6);
    bounds[1] = rect(24, 211, 3, 1);
    r = select(2, 0, edges, sleeping, incomplete, bounds, 3.);
    require(r.connected[1], "missing support contact at the actual boundary must wake");
    bounds[2] = rect(24, 205, 3, 3);
    bounds[3] = rect(500, 500, 3, 3);
    sleeping[2] = incomplete[2] = sleeping[3] = incomplete[3] = true;
    r = select(4, 0, edges, sleeping, incomplete, bounds, 3.);
    require(r.connected[1] && r.connected[2] && !r.connected[3], "uncertain transitive support chain remains local");
    edges[0][3] = edges[3][0] = true;
    r = select(4, 0, edges, sleeping, incomplete, bounds, 3.);
    require(r.connected[3], "reported contact takes precedence over bounds");
    edges = {};
    r = select(4, 0, edges, sleeping, incomplete, bounds, std::numeric_limits<double>::quiet_NaN());
    require(r.connected[1] && r.connected[2] && r.connected[3], "unknown gap preserves global conservative fallback");
    bounds[3] = {};
    r = select(4, 0, edges, sleeping, incomplete, bounds, 3.);
    require(r.connected[3], "unknown bound cannot prove separation");
    sleeping = {}; incomplete = {}; bounds[3] = rect(18, 213, 3, 3);
    r = select(4, 0, edges, sleeping, incomplete, bounds, 3.);
    require(!r.conservative && !r.connected[1] && !r.connected[3], "complete reports retain exact contact graph");
    for (std::size_t i = 0; i < N; ++i) {
        bounds[i] = rect(4. * i, 0, 3, 3);
        sleeping[i] = incomplete[i] = true;
    }
    r = select(N, 0, edges, sleeping, incomplete, bounds, 1.);
    require(std::all_of(r.connected.begin(), r.connected.end(), [](bool v) { return v; }), "full bounded cohort and inclusive contact distance");
    bounds[19] = rect(1000, 0, 3, 3);
    r = select(N, 0, edges, sleeping, incomplete, bounds, 1.);
    require(!r.connected[19], "remote slot excluded at maximum population");
    r = select(N+1, 0, edges, sleeping, incomplete, bounds, 1.);
    require(std::none_of(r.connected.begin(), r.connected.end(), [](bool v) { return v; }), "out of range input does not index beyond bounds");
    // Retained 005-C mixed checkpoint: sixteen stationary full owners near
    // y=40..43, the surviving compact near y=217..220. Use a conservative
    // enclosing rectangle for every full body and assume all reports incomplete.
    for (std::size_t i = 0; i < 16; ++i) bounds[i] = rect(20. + 28. * i, 40., 7., 3.);
    bounds[16] = rect(52., 217.0009, 3., 3.);
    const double gap = conservative_gap(100., 0.02, 0.02, 0.005);
    require(std::abs(gap-4.) < 1e-12, "pinned default conservative gap");
    require(!std::isfinite(conservative_gap(100., -1., 0.02, 0.005)), "invalid startup setting cannot prove separation");
    r = select(17, 2, edges, sleeping, incomplete, bounds, gap);
    require(r.conservative && r.connected[2] && !r.connected[16] &&
            std::count(r.connected.begin(), r.connected.end(), true) == 1,
            "retained mixed checkpoint separation even with every report incomplete");
    std::cout << "M5_SUPPORT_WAKE_GRAPH " << checks << " checks PASS\n";
}
