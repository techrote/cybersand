// Epoch-wrap regression: dense directory, sparse directory with holes, small
// serial-fallback directory, and no directory. Includes resident chunks near
// signed coordinate limits and emits every tick for baseline/candidate parity.
// Usage: test_epoch_wrap [ticks=800] [workers=4] [dense|sparse|small|none]
#include "cybersand/world.hpp"

#include <charconv>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <string_view>

using namespace cybersand;

int main(int argc, char** argv) {
    const auto number = [](const char* text) {
        unsigned value = 0;
        const std::string_view argument{text};
        const auto [end, error] = std::from_chars(argument.data(), argument.data() + argument.size(), value);
        return error == std::errc{} && end == argument.data() + argument.size() ? value : 0U;
    };
    const unsigned ticks = argc > 1 ? number(argv[1]) : 800U;
    const unsigned workers = argc > 2 ? number(argv[2]) : 4U;
    const std::string_view mode = argc > 3 ? argv[3] : "dense";
    if (argc > 4 || ticks == 0U || ticks > 4096U ||
        (workers != 1U && workers != 4U && workers != 12U) ||
        (mode != "dense" && mode != "sparse" && mode != "small" && mode != "none")) {
        std::fprintf(stderr, "usage: test_epoch_wrap [ticks=1..4096] [workers=1|4|12] [dense|sparse|small|none]\n");
        return 2;
    }
    WorldConfig c;
    c.chunk_size = 128;
    c.worker_threads = workers;
    World w(c);
    if (mode == "dense" || mode == "sparse") w.reserve_region({0, 0, 1280, 1280});
    if (mode == "sparse") w.clear(); // retains the large directory, with null slots
    if (mode == "small") w.reserve_region({0, 0, 128, 128}); // below parallel clear threshold
    for (std::int64_t y = 100; y < 400; ++y)
        for (std::int64_t x = 100; x < 160; ++x) w.set(x, y, Material::Sand);
    for (std::int64_t x = 0; x < 1280; ++x) w.set(x, 1279, Material::Wall);
    // Sparse resident chunks outside the window, some near the signed limits.
    constexpr auto kMax = std::numeric_limits<std::int64_t>::max();
    constexpr auto kMin = std::numeric_limits<std::int64_t>::min();
    const std::int64_t far[][2] = {{100000, 100000}, {-50000, 7}, {kMax - 4096, 3000}, {kMin + 4096, -3000},
                                   {7, kMax - 4096}, {-9, kMin + 4096}};
    for (const auto& f : far) {
        for (std::int64_t y = f[1]; y < f[1] + 40; ++y)
            for (std::int64_t x = f[0]; x < f[0] + 10; ++x) w.set(x, y, Material::Sand);
        for (std::int64_t x = f[0] - 20; x < f[0] + 30; ++x) w.set(x, f[1] + 60, Material::Wall);
    }
    for (unsigned t = 1; t <= ticks; ++t) {
        (void)w.tick();
        std::printf("%u %016llx\n", t, static_cast<unsigned long long>(w.physical_state_hash()));
    }
    std::fprintf(stderr, "failed=%d\n", w.has_failed() ? 1 : 0);
    return w.has_failed() ? 1 : 0;
}
