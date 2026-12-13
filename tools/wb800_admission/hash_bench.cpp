// WB800-06A throughput: production physical_state_hash() against the retained
// per-byte oracle in the same build, plus cross-build digests (build against the
// pre-change tree with -DNO_ORACLE to time the original implementation itself).
#include "cybersand/prepared_world.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <tuple>
#include <vector>

namespace cybersand {
class PhysicalStateHashOracle {
public:
#ifndef NO_ORACLE
    static std::uint64_t oracle(const World& w, std::optional<LiquidStateProjection> p) { return w.physical_state_hash_oracle(p); }
#endif
};
}
using namespace cybersand;
using Clock = std::chrono::steady_clock;
static double ms(Clock::time_point a, Clock::time_point b) { return std::chrono::duration<double, std::milli>(b - a).count(); }

static std::unique_ptr<World> build(bool mixed, bool wave) {
    constexpr std::int64_t side = 2048;
    WorldConfig config;
    config.maximum_chunk_count = (side / config.chunk_size + 2) * (side / config.chunk_size + 2);
    config.active_chunk_capacity = config.maximum_chunk_count;
    config.wave_flow.enabled = wave;
    config.worker_threads = 6;
    normalization::FinalSetupInput input;
    input.mass_bits = config.water_experiment_policy.mass_bits();
    input.ambient_temperature = config.ambient_temperature;
    input.setup.kind = setup::SetupKind::MicroScenario;
    input.setup.definition_schema = 2;
    input.setup.definition_digest.emplace();
    input.setup.domain = {0, 0, side, side};
    input.setup.coverage = setup::SetupCoverage::RegisteredDefinitionAndPayload;
    std::vector<std::uint8_t> map(side * side, 0);
    const auto box = [&](int x, int y, int w, int h, int m) { for (int yy = y; yy < y + h; ++yy) for (int xx = x; xx < x + w; ++xx) map[yy * side + xx] = static_cast<std::uint8_t>(m); };
    const auto disc = [&](int x, int y, int r, int m) { for (int dy = -r; dy <= r; ++dy) { int half = (int)std::floor(std::sqrt(double(r * r - dy * dy))); for (int xx = std::max(0, x - half); xx < std::min<int>(side, x + half + 1); ++xx) if (y + dy >= 0 && y + dy < side) map[(y + dy) * side + xx] = static_cast<std::uint8_t>(m); } };
    if (mixed) {
        const int s = side; const int sand = static_cast<int>(Material::Sand);
        box(0, s - 16, s, 16, 58); box(0, 0, 16, s, 58); box(s - 16, 0, 16, s, 58);
        box(32, s - 240, 112, 224, 3); box(160, s - 80, 144, 64, 3); box(320, s - 48, s - 336, 32, 3);
        box(256, s - 112, 8, 96, 58); box(112, s - 272, 112, 8, 58);
        box(768, s - 192, 192, 176, sand); box(1104, s - 256, 16, 240, 58); box(1120, s - 224, 224, 208, 3);
        disc(600, 900, 40, 3);
    } else {
        const Material mats[] = {Material::Stone, Material::Sand, Material::Wall, Material::Water};
        for (std::int64_t y = 0; y < side; ++y) for (std::int64_t x = 0; x < side; ++x)
            if (((x / 97) + (y / 61)) % 5 == 0 || y > 1700 || x < 40 || x > side - 40) map[y * side + x] = (std::uint8_t)mats[(x / 53 + y / 41) % 4];
    }
    for (std::int64_t y = 0; y < side; ++y) for (std::int64_t x = 0; x < side; ++x) {
        const auto m = static_cast<Material>(map[y * side + x]);
        if (m == Material::Empty) continue;
        const auto& d = MaterialRules::descriptor(m);
        input.cells.push_back({x, y, m, m == Material::Water ? config.water_experiment_policy.maximum() : d.initial_state_a, d.initial_state_b, config.ambient_temperature});
    }
    normalization::PreparationLimits limits; limits.maximum_side = side; limits.maximum_cells = side * side;
    auto result = PreparedWorldBuilder::prepare(config, input, normalization::NormalizationOptIn::None, limits);
    auto world = std::get<PreparedWorld>(result).take_world();
    std::printf("%s%s: %zu cells\n", mixed ? "mixed2048-fixture" : "synthetic-1.5M", wave ? " +wave" : "", input.cells.size());
    return world;
}

template <class F> static double median_ms(F&& f, std::uint64_t& value) {
    std::vector<double> times;
    for (int i = 0; i < 11; ++i) { auto a = Clock::now(); value = f(); auto b = Clock::now(); times.push_back(ms(a, b)); }
    std::sort(times.begin(), times.end());
    return times[5];
}

int main() {
    for (const auto [mixed, wave, ticks] : {std::tuple{true, true, 0}, std::tuple{true, true, 20}, std::tuple{true, false, 0},
                                            std::tuple{false, false, 0}, std::tuple{false, true, 0}}) {
        auto world = build(mixed, wave);
        for (int t = 0; t < ticks; ++t) (void)world->tick();
        if (ticks) std::printf("  after %d ticks\n", ticks);
        std::uint64_t fast = 0, q = 0;
        const double t_fast = median_ms([&] { return world->physical_state_hash(); }, fast);
        const double t_q = median_ms([&] { return world->liquid_comparison_hash(LiquidStateProjection::QuiescentPhysicalContentV1); }, q);
        std::printf("  production physical %016llx %.1f ms | quiescent %016llx %.1f ms\n",
                    (unsigned long long)fast, t_fast, (unsigned long long)q, t_q);
#ifndef NO_ORACLE
        std::uint64_t ref = 0, ref_q = 0;
        const double t_ref = median_ms([&] { return PhysicalStateHashOracle::oracle(*world, std::nullopt); }, ref);
        const double t_ref_q = median_ms([&] { return PhysicalStateHashOracle::oracle(*world, LiquidStateProjection::QuiescentPhysicalContentV1); }, ref_q);
        std::printf("  oracle     physical %016llx %.1f ms | quiescent %016llx %.1f ms | %s\n",
                    (unsigned long long)ref, t_ref, (unsigned long long)ref_q, t_ref_q,
                    ref == fast && ref_q == q ? "IDENTICAL" : "MISMATCH");
        if (ref != fast || ref_q != q) return 1;
#endif
    }
}
