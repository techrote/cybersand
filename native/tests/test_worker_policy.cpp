// The automatic worker count is a rule over reported processors. It is checked
// here without Godot; godot/tests/test_auto_worker_policy.gd checks the binding.
#include "../../godot/native_extension/worker_policy.hpp"

#include <cstdio>
#include <thread>

int main() {
    using cybersand::host::auto_worker_threads;
    using cybersand::host::physical_core_count;
    int failures = 0;
    const auto expect = [&failures](bool ok, const char* what, std::uint32_t logical, std::uint32_t physical, std::uint32_t got) {
        if (ok) return;
        ++failures;
        std::printf("FAIL %s: logical=%u physical=%u workers=%u\n", what, logical, physical, got);
    };
    struct Row { std::uint32_t logical, physical, workers; };
    constexpr Row rows[] = {
        {0, 0, 2}, {1, 1, 2}, {2, 1, 2}, {3, 3, 2}, {4, 2, 4}, {4, 4, 4}, {8, 4, 4}, {8, 8, 4}, {11, 0, 4},
        {12, 6, 6}, {12, 0, 6}, {12, 12, 10}, {16, 8, 10}, {20, 12, 16}, {24, 12, 16}, {32, 16, 21},
        {36, 18, 24}, {48, 24, 24}, {64, 32, 24}, {256, 128, 24},
    };
    for (const auto& row : rows) {
        const auto got = auto_worker_threads(row.logical, row.physical);
        expect(got == row.workers, "table", row.logical, row.physical, got);
    }
    // More processors never mean fewer workers, and never more than the ceiling
    // or than the host can run beside the game.
    for (std::uint32_t logical = 0; logical <= 512; ++logical)
        for (std::uint32_t physical = 0; physical <= logical; ++physical) {
            const auto got = auto_worker_threads(logical, physical);
            expect(got >= 2 && got <= 24, "bounds", logical, physical, got);
            expect(logical < 4 || got <= logical, "host", logical, physical, got);
            expect(got <= auto_worker_threads(logical + 1, physical), "more threads", logical, physical, got);
            if (physical != 0) expect(got <= auto_worker_threads(logical + 1, physical + 1), "more cores", logical, physical, got);
        }
    const auto logical = std::max(1U, std::thread::hardware_concurrency());
    const auto physical = physical_core_count();
#if defined(_WIN32) || (defined(__linux__) && !defined(__EMSCRIPTEN__))
    expect(physical != 0, "this platform reports its cores", logical, physical, 0);
#endif
    std::printf("WORKER_POLICY logical=%u physical=%u auto=%u failures=%d\n", logical, physical,
                auto_worker_threads(logical, physical), failures);
    return failures == 0 ? 0 : 1;
}
