// PERF-ENGINE-001D: EP1 epoch-wrap regression with sparse and out-of-directory chunks.
// A dense reserved block (directory) plus resident chunks far outside it, including
// near the signed coordinate limits; active sand/water in both. Runs past three
// epoch wraps and prints one physical hash per tick for baseline/candidate parity.
// Usage: epoch_wrap_sparse <ticks> <workers>
#include "cybersand/world.hpp"

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>

using namespace cybersand;

int main(int argc, char** argv) {
    const int ticks = argc > 1 ? std::atoi(argv[1]) : 800;
    WorldConfig c;
    c.chunk_size = 128;
    c.worker_threads = argc > 2 ? static_cast<unsigned>(std::atoi(argv[2])) : 4U;
    World w(c);
    w.reserve_region({0, 0, 1280, 1280});  // directory window (>= 64 slots with halo)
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
    for (int t = 1; t <= ticks; ++t) {
        (void)w.tick();
        std::printf("%d %016llx\n", t, static_cast<unsigned long long>(w.physical_state_hash()));
    }
    std::fprintf(stderr, "failed=%d\n", w.has_failed() ? 1 : 0);
    return w.has_failed() ? 1 : 0;
}
