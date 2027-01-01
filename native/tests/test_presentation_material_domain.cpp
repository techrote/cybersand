#include "../../godot/native_extension/presentation_material_domain.hpp"

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <limits>
#include <random>
#include <set>
#include <thread>
#include <vector>

int main() {
    using cybersand::presentation::material_domain;
    using cybersand::presentation::material_domain_within_budget;
    int checks = 0, failures = 0;
    const auto expect = [&](bool ok, const char* message) {
        ++checks;
        if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
    };
    const auto contains = [](const auto& mask, unsigned id) {
        return (mask[id / 8] & (1U << (id % 8))) != 0;
    };
    // Independent set-valued oracle: condition bytes never enter the ID set.
    for (unsigned id = 0; id < 256; ++id) {
        for (unsigned state = 0; state < 256; ++state) {
            const std::array<std::uint8_t, 2> pixel{
                static_cast<std::uint8_t>(id), static_cast<std::uint8_t>(state)};
            const auto result = material_domain(pixel, 1, 1, 2);
            unsigned members = 0;
            for (unsigned bit = 0; bit < 256; ++bit) members += contains(result.present, bit);
            expect(result.valid && members == 1 && contains(result.present, id),
                "all ID/condition pairs classify only their first byte");
        }
        const std::array<std::uint8_t, 1> pixel{static_cast<std::uint8_t>(id)};
        const auto result = material_domain(pixel, 1, 1, 1);
        expect(result.valid && contains(result.present, id), "every R8 identity including 255");
    }
    // RGBA8 uses R + 256 * B. G and A include deliberate false matches for
    // all five shader families. Test every low and high byte combination.
    for (unsigned id = 0; id < 65536; ++id) {
        const std::array<std::uint8_t, 4> pixel{
            static_cast<std::uint8_t>(id), 132, static_cast<std::uint8_t>(id >> 8), 167};
        const auto result = material_domain(pixel, 1, 1, 4);
        const auto bucket = std::min(255U, id);
        unsigned members = 0;
        for (unsigned bit = 0; bit < 256; ++bit) members += contains(result.present, bit);
        expect(result.valid && members == 1 && contains(result.present, bucket),
            "all wide IDs saturate exactly without aliasing a low family");
    }
    std::mt19937 rng(0x96600302U);
    for (int trial = 0; trial < 512; ++trial) {
        const int width = 1 + static_cast<int>(rng() % 127);
        const int height = 1 + static_cast<int>(rng() % 67);
        const int channels = 1 + trial % 2;
        std::vector<std::uint8_t> data(static_cast<std::size_t>(width * height * channels));
        std::set<unsigned> expected;
        for (std::size_t i = 0; i < data.size(); ++i) {
            data[i] = static_cast<std::uint8_t>(rng() & 255U);
            if (i % static_cast<unsigned>(channels) == 0) expected.insert(data[i]);
        }
        const auto saved = data;
        const auto actual = material_domain(data, width, height, channels);
        bool same = actual.valid;
        for (unsigned id = 0; id < 256; ++id) {
            same = same && contains(actual.present, id) == expected.contains(id);
        }
        expect(same && data == saved, "random R8/RG8 complete planes match independent set oracle without mutation");
    }
    const std::array<std::uint8_t, 5> bytes{0, 198, 255, 7, 22};
    expect(!material_domain(bytes, 2, 1, 2).valid, "trailing bytes rejected");
    expect(!material_domain(bytes, 3, 1, 2).valid, "truncated bytes rejected");
    expect(!material_domain(bytes, 5, 1, 0).valid, "zero channels rejected");
    expect(!material_domain(bytes, 5, 1, 3).valid, "RGB transport rejected");
    expect(!material_domain(bytes, 5, 1, -1).valid, "negative channels rejected");
    expect(!material_domain({}, 0, 0, 1).valid, "empty plane rejected");
    expect(!material_domain(bytes, -1, 5, 1).valid, "negative width rejected");
    expect(!material_domain(bytes, 5, -1, 1).valid, "negative height rejected");
    expect(!material_domain({}, std::numeric_limits<std::int32_t>::max(),
        std::numeric_limits<std::int32_t>::max(), 2).valid, "hostile dimensions rejected before data access");
    expect(!material_domain({}, 1, 1, std::numeric_limits<std::int64_t>::max()).valid,
        "hostile channels rejected before multiplication");
    expect(material_domain_within_budget(2048, 2048, 2), "exact RG8 pixel/byte cap admitted");
    expect(material_domain_within_budget(4'194'304, 1, 1), "exact R8 pixel cap admitted");
    expect(!material_domain_within_budget(2048, 2049, 2), "over pixel budget rejected");
    expect(!material_domain_within_budget(4'194'305, 1, 1), "over single dimension budget rejected");
    expect(material_domain_within_budget(2048, 2048, 4), "exact wide byte cap admitted");
    expect(!material_domain_within_budget(2048, 2049, 4), "over wide byte cap refused");
    const std::array<std::uint8_t, 20> mixed{
        81, 132, 1, 255, 150, 1, 0, 0, 167, 4, 0, 0, 161, 255, 1, 4, 132, 0, 0, 0};
    const auto wide = material_domain(mixed, 5, 1, 4);
    expect(wide.valid && contains(wide.present, 150) && contains(wide.present, 167) &&
        contains(wide.present, 132) && contains(wide.present, 255) &&
        !contains(wide.present, 81) && !contains(wide.present, 161),
        "four-way scan and final pixel include low families and exclude high aliases");
    expect(!material_domain(mixed, 4, 1, 4).valid && !material_domain(mixed, 6, 1, 4).valid,
        "short and excess wide planes refused before reading");
    std::vector<std::uint8_t> maximum(8'388'608, 22);
    for (std::size_t i = 0; i < maximum.size(); i += 2) maximum[i] = 0;
    maximum.front() = 198;
    maximum[maximum.size() - 2] = 255;
    const auto capped = material_domain(maximum, 2048, 2048, 2);
    expect(capped.valid && contains(capped.present, 0) && contains(capped.present, 198) &&
        contains(capped.present, 255) && !contains(capped.present, 22),
        "first/final material bytes and unknown IDs survive the full cap scan");
    maximum.push_back(0);
    expect(!material_domain(maximum, 2048, 2048, 2).valid, "one excess byte at cap rejected");

    std::vector<std::uint8_t> landscape(2048 * 1024 * 2, 22);
    for (std::size_t i = 0; i < landscape.size(); i += 2) {
        landscape[i] = static_cast<std::uint8_t>(167 + (i / 2) % 31);
    }
    const auto reference = material_domain(landscape, 2048, 1024, 2);
    std::atomic<bool> concurrent_ok{true};
    std::vector<std::thread> callers;
    for (int i = 0; i < 4; ++i) {
        callers.emplace_back([&] {
            for (int run = 0; run < 8; ++run) {
                const auto result = material_domain(landscape, 2048, 1024, 2);
                if (!result.valid || result.present != reference.present) concurrent_ok.store(false);
            }
        });
    }
    for (auto& caller : callers) caller.join();
    expect(concurrent_ok.load(), "simultaneous read-only callers have no shared mutable state");
    std::vector<double> timings;
    for (int i = 0; i < 33; ++i) {
        const auto began = std::chrono::steady_clock::now();
        const auto result = material_domain(landscape, 2048, 1024, 2);
        timings.push_back(std::chrono::duration<double, std::milli>(
            std::chrono::steady_clock::now() - began).count());
        expect(result.valid && result.present == reference.present, "full botanical scan matches retained exact mask");
    }
    std::sort(timings.begin(), timings.end());
    std::printf("MATERIAL_DOMAIN checks=%d failures=%d full_2048x1024_scan_p50_ms=%.6f p95_ms=%.6f\n",
        checks, failures, timings[16], timings[31]);
    return failures == 0 ? 0 : 1;
}
