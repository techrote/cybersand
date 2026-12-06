#include "../../godot/native_extension/presentation_particle_bounds.hpp"

#include <array>
#include <chrono>
#include <cstdio>
#include <limits>
#include <vector>

int main() {
    using cybersand::presentation::particle_bounds;
    using cybersand::presentation::particle_source;
    int checks = 0, failures = 0;
    const auto expect = [&](bool ok, const char* message) {
        ++checks;
        if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
    };
    // Shader-side scalar predicates evaluated independently for every RG8
    // identity/condition pair, including the exact normalized thresholds.
    for (int id = 0; id < 256; ++id) {
        for (int state = 0; state < 256; ++state) {
            const float g = float(state) / 255.0f;
            const bool hot = id == 6 || id == 8 || id == 34 || id == 36 ||
                ((id == 7 || id == 16 || id == 27 || id == 46 || id == 47 ||
                  (id >= 81 && id <= 97)) && g > 0.02f);
            const bool reference = hot || id == 11 || id == 18 || id == 97 ||
                (id == 17 && g > 0.0005f) || id == 68 || id == 69 ||
                id == 12 || id == 32 || id >= 198;
            expect(particle_source(id, state) == reference, "all UNORM8 source predicates");
            const std::array<std::uint8_t, 2> pixel{std::uint8_t(id), std::uint8_t(state)};
            const auto bounds = particle_bounds(pixel, 1, 1, 2);
            expect(bounds.valid && bounds.left == 0 && bounds.top == 0 &&
                bounds.right == int(reference) && bounds.bottom == int(reference),
                "one-pixel extent certifies the same source");
        }
    }
    std::vector<std::uint8_t> cells(8 * 5 * 2, 0);
    cells[(1 * 8 + 6) * 2] = 6;
    cells[(4 * 8 + 2) * 2] = 18;
    const auto original = cells;
    const auto bounds = particle_bounds(cells, 8, 5, 2);
    expect(bounds.valid && bounds.left == 2 && bounds.top == 1 &&
        bounds.right == 7 && bounds.bottom == 5, "minimal half-open bounds include boundary sources");
    expect(cells == original, "published bytes remain immutable");
    expect(!particle_bounds(cells, 8, 5, 1).valid, "channel/byte mismatch has no certificate");
    expect(!particle_bounds(cells, 8, 5, 3).valid, "unknown channel format has no certificate");
    expect(!particle_bounds(cells, -8, 5, 2).valid, "negative dimensions have no certificate");
    expect(!particle_bounds({}, 0, 5, 2).valid, "empty dimensions have no certificate");
    expect(!particle_bounds({}, std::numeric_limits<int>::max(),
        std::numeric_limits<int>::max(), 2).valid, "size multiplication cannot wrap into valid bytes");
    const std::array<std::uint8_t, 4> single{7, 17, 165, 197};
    const auto r8 = particle_bounds(single, 2, 2, 1);
    expect(r8.valid && r8.right == 0 && r8.bottom == 0, "R8 missing condition is zero");
    std::vector<std::uint8_t> landscape(2048 * 1024 * 2, 0);
    for (std::size_t i = 0; i < landscape.size(); i += 2) landscape[i] = 167 + (i % 31);
    std::vector<double> timings;
    for (int i = 0; i < 33; ++i) {
        const auto began = std::chrono::steady_clock::now();
        const auto result = particle_bounds(landscape, 2048, 1024, 2);
        timings.push_back(std::chrono::duration<double, std::milli>(
            std::chrono::steady_clock::now() - began).count());
        expect(result.valid && result.right == 0, "large botanical plane has no particle sources");
    }
    std::sort(timings.begin(), timings.end());
    std::printf("PARTICLE_BOUNDS checks=%d failures=%d full_2048x1024_scan_p50_ms=%.6f p95_ms=%.6f\n",
        checks, failures, timings[16], timings[31]);
    return failures == 0 ? 0 : 1;
}
