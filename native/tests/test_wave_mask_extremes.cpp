// Wave transient masks at signed coordinate limits, including occupied cells
// at INT64_MIN/MAX and accepted masks whose mathematical endpoints exceed the
// signed range. Emit each tick for comparison against the accepted baseline.
// Usage: test_wave_mask_extremes [ticks=120] [workers=4]
#include "cybersand/world.hpp"

#include <charconv>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <string_view>

using namespace cybersand;

namespace {
WorldConfig config(unsigned workers) {
    WorldConfig c;
    c.chunk_size = 128;
    c.worker_threads = workers;
    auto& wave = c.wave_flow;
    wave.enabled = true; wave.substeps = 2; wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
    wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2; wave.damp_shift = 16;
    wave.calm_damp_shift = 8; wave.calm = 128; wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
    wave.spill.enabled = true; wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4; wave.spill.full_face = 1;
    wave.spill.fall = 3; wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
    wave.spill.launch_budget = 128;
    c.ballistic_water.enabled = true;
    return c;
}

void scene(World& w, std::int64_t x0, std::int64_t y0, std::int64_t mask_y, std::int64_t mask_height, std::int64_t body_x,
           std::int64_t body_y0, std::int64_t body_y1) {
    w.reserve_region({x0, y0, 256, 256});
    for (std::int64_t y = y0 + 200; y < y0 + 256; ++y)
        for (std::int64_t x = x0 + 8; x < x0 + 120; ++x) w.set(x, y, Material::Water);
    for (std::int64_t x = x0; x < x0 + 256; ++x) w.set(x, y0 + 255, Material::Wall);
    for (std::int64_t y = y0 + 20; y < y0 + 40; ++y) w.set(x0 + 60, y, Material::Water); // falling slab
    w.configure_transient_obstacles({x0, mask_y, 256, mask_height}, true);
    for (std::int64_t y = y0 + 150; y < y0 + 170; ++y) (void)w.set_transient_obstacle(x0 + 40, y, 2); // in-world body
    for (std::int64_t y = body_y0;; ++y) {
        (void)w.set_transient_obstacle(body_x, y, 1);
        (void)w.set_transient_obstacle(body_x + 1, y, 1);
        if (y == body_y1) break;
    }
}
}  // namespace

int main(int argc, char** argv) {
    const auto number = [](const char* text) {
        unsigned value = 0;
        const std::string_view argument{text};
        const auto [end, error] = std::from_chars(argument.data(), argument.data() + argument.size(), value);
        return error == std::errc{} && end == argument.data() + argument.size() ? value : 0U;
    };
    const unsigned ticks = argc > 1 ? number(argv[1]) : 120U;
    const unsigned workers = argc > 2 ? number(argv[2]) : 4U;
    if (argc > 3 || ticks == 0U || ticks > 4096U ||
        (workers != 1U && workers != 4U && workers != 12U)) {
        std::fprintf(stderr, "usage: test_wave_mask_extremes [ticks=1..4096] [workers=1|4|12]\n");
        return 2;
    }
    constexpr auto kMax = std::numeric_limits<std::int64_t>::max();
    constexpr auto kMin = std::numeric_limits<std::int64_t>::min();
    // Wave refuses chunks without signed halo headroom, so the reserved Wave
    // block sits 8 chunks inside each limit. The mask still reaches the exact
    // limit row, and body cells occupy INT64_MAX / INT64_MIN rows of its column.
    const std::int64_t hx = (kMax / 128 - 10) * 128, hy = hx;
    World high(config(workers));
    scene(high, hx, hy, hy, kMax - hy + 1, hx + 100, kMax - 30, kMax);
    const std::int64_t lx = kMin + 1024, ly = kMin + 1024;
    World low(config(workers));
    scene(low, lx, ly, kMin, 1024 + 256, lx + 100, kMin, kMin + 30);
    for (unsigned t = 1; t <= ticks; ++t) {
        (void)high.tick();
        (void)low.tick();
        std::printf("%u %016llx %016llx\n", t, static_cast<unsigned long long>(high.physical_state_hash()),
                    static_cast<unsigned long long>(low.physical_state_hash()));
    }
    std::fprintf(stderr, "failed high=%d low=%d\n", high.has_failed() ? 1 : 0, low.has_failed() ? 1 : 0);
    return high.has_failed() || low.has_failed() ? 1 : 0;
}
