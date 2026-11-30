// Bounded World construction, resident bookkeeping and synchronous retirement.
// Run identical arguments in fresh baseline/candidate processes. RSS is process
// working set, distinct from the native owned-allocation estimate.
#include "cybersand/world.hpp"

#include <algorithm>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <psapi.h>
#endif

#ifndef CYBERSAND_BENCH_SOURCE
#define CYBERSAND_BENCH_SOURCE "unspecified"
#endif

namespace {
using Clock = std::chrono::steady_clock;
using cybersand::Material;
using cybersand::World;

struct Options {
    std::int64_t side = 2048;
    std::uint32_t workers = 4;
    std::uint32_t ticks = 32;
    std::size_t cores = 1024;
    bool temperature = false;
    bool diagnostics = false;
    bool active = false;
};

std::uint64_t number(std::string_view text) {
    std::uint64_t value = 0;
    const auto parsed = std::from_chars(text.data(), text.data() + text.size(), value);
    if (parsed.ec != std::errc{} || parsed.ptr != text.data() + text.size())
        throw std::invalid_argument("expected a non-negative integer option value");
    return value;
}

Options options(int argc, char** argv) {
    Options out;
    for (int index = 1; index < argc; ++index) {
        const std::string_view key(argv[index]);
        if (key == "--temp") out.temperature = true;
        else if (key == "--diag") out.diagnostics = true;
        else if (key == "--active") out.active = true;
        else {
            if (key != "--side" && key != "--workers" && key != "--ticks" && key != "--cores")
                throw std::invalid_argument("unknown option; use --side --workers --ticks --cores --temp --diag --active");
            if (++index == argc) throw std::invalid_argument("missing option value");
            const auto value = number(argv[index]);
            if (key == "--side") {
                if (value < 128 || value > 24576 || value % 128 != 0)
                    throw std::invalid_argument("side must be a multiple of 128 in [128, 24576]");
                out.side = static_cast<std::int64_t>(value);
            } else if (key == "--workers") {
                if (value == 0 || value > 256) throw std::invalid_argument("workers must be in [1, 256]");
                out.workers = static_cast<std::uint32_t>(value);
            } else if (key == "--ticks") {
                if (value > 100000) throw std::invalid_argument("ticks must be in [0, 100000]");
                out.ticks = static_cast<std::uint32_t>(value);
            } else {
                if (value == 0 || value > 65536) throw std::invalid_argument("cores must be in [1, 65536]");
                out.cores = static_cast<std::size_t>(value);
            }
        }
    }
    if (out.active && out.side < 1024)
        throw std::invalid_argument("the bounded active island requires side >= 1024");
    return out;
}

struct Memory {
    std::uint64_t rss = 0;
    std::uint64_t peak = 0;
    bool available = false;
};

Memory memory() {
    Memory result;
#if defined(_WIN32)
    PROCESS_MEMORY_COUNTERS counters{};
    if (GetProcessMemoryInfo(GetCurrentProcess(), &counters, static_cast<DWORD>(sizeof(counters)))) {
        result.rss = static_cast<std::uint64_t>(counters.WorkingSetSize);
        result.peak = static_cast<std::uint64_t>(counters.PeakWorkingSetSize);
        result.available = true;
    }
#elif defined(__linux__)
    std::ifstream status("/proc/self/status");
    std::string line;
    while (std::getline(status, line)) {
        const auto value = [&line] {
            const auto first = line.find_first_of("0123456789");
            const auto last = line.find_first_not_of("0123456789", first);
            return number(std::string_view(line).substr(first, last - first)) * 1024U;
        };
        if (line.starts_with("VmRSS:")) { result.rss = value(); result.available = true; }
        if (line.starts_with("VmHWM:")) result.peak = value();
    }
#endif
    return result;
}

double milliseconds(Clock::time_point first, Clock::time_point last) {
    return std::chrono::duration<double, std::milli>(last - first).count();
}

void island(World& world, std::int64_t side) {
    const auto left = side / 2 - 256;
    const auto top = side - 640;
    const auto fill = [&world](std::int64_t x, std::int64_t y,
                               std::int64_t width, std::int64_t height, Material material) {
        for (auto row = y; row < y + height; ++row)
            for (auto column = x; column < x + width; ++column)
                world.set(column, row, material);
    };
    fill(left, top + 504, 512, 8, Material::Wall);
    fill(left, top, 8, 512, Material::Wall);
    fill(left + 504, top, 8, 512, Material::Wall);
    fill(left + 32, top + 100, 64, 200, Material::Sand);
    fill(left + 220, top + 240, 200, 200, Material::Water);
}
}

int main(int argc, char** argv) {
    try {
        const auto input = options(argc, argv);
        auto config = std::make_unique<cybersand::WorldConfig>();
        config->worker_threads = input.workers;
        config->parallel_job_threshold = 2;  // Match the graphical application's actual setting.
        config->physics_diagnostics.enabled = input.diagnostics;
        const auto axis = static_cast<std::size_t>(input.side / config->chunk_size + 2);
        config->maximum_chunk_count = std::max<std::size_t>(128, axis * axis);
        config->active_chunk_capacity = config->maximum_chunk_count;
        // Activity capacity is independent of resident area, avoiding the old
        // canvas-sized scratch artefact in large-World memory measurements.
        config->active_core_capacity = input.cores;
        const auto before = memory();
        const auto start = Clock::now();
        auto world = std::make_unique<World>(*config);
        const auto constructed = Clock::now();
        world->reserve_region({0, 0, input.side, input.side});
        const auto reserved = Clock::now();
        const auto reserved_memory = memory();
        const auto preparation = Clock::now();
        if (input.temperature) world->reserve_temperature_region({0, 0, input.side, input.side});
        const auto prepared = Clock::now();
        const auto prepared_memory = memory();
        const auto painting = Clock::now();
        if (input.active) island(*world, input.side);
        const auto painted = Clock::now();
        std::vector<double> samples;
        samples.reserve(input.ticks);
        double tick_total = 0;
        for (std::uint32_t tick = 0; tick < input.ticks; ++tick) {
            const auto from = Clock::now();
            (void)world->tick();
            const auto elapsed = milliseconds(from, Clock::now());
            samples.push_back(elapsed);
            tick_total += elapsed;
        }
        const auto completed_ticks = world->completed_tick_index();
        const bool failed = world->has_failed() || completed_ticks != input.ticks;
        const auto chunks = world->chunk_count();
        const auto owned = world->current_resident_storage_bytes();
        const auto live = memory();
        // Exclude RSS collection, accounting and sample reduction from teardown.
        const auto retirement = Clock::now();
        world.reset();
        const auto retired = Clock::now();
        const auto after = memory();
        // Preserve the raw OS high-water sample separately: proc/working-set
        // observations need not be taken from a single atomic memory snapshot.
        const auto peak = std::max({before.peak, reserved_memory.peak, prepared_memory.peak,
            live.peak, after.peak, before.rss, reserved_memory.rss,
            prepared_memory.rss, live.rss, after.rss});
        std::sort(samples.begin(), samples.end());
        const auto percentile = [&samples](std::size_t percent) {
            return samples.empty() ? 0.0 : samples[(samples.size() - 1U) * percent / 100U];
        };
        std::printf("{\"schema\":1,\"source_commit\":\"%s\",\"side\":%lld,\"workers\":%u,"
                    "\"temperature\":%s,\"diagnostics\":%s,\"active_island\":%s,"
                    "\"parallel_job_threshold\":2,\"core_capacity\":%llu,\"chunks\":%llu,"
                    "\"owned_estimate_bytes\":%llu,\"requested_ticks\":%u,\"completed_ticks\":%llu,"
                    "\"construct_ms\":%.3f,\"reserve_ms\":%.3f,\"temperature_ms\":%.3f,\"paint_ms\":%.3f,"
                    "\"tick_mean_ms\":%.6f,\"tick_p50_ms\":%.6f,\"tick_p95_ms\":%.6f,\"tick_max_ms\":%.6f,"
                    "\"destroy_ms\":%.6f,\"rss_available\":%s,\"rss_before_bytes\":%llu,"
                    "\"rss_reserved_bytes\":%llu,\"rss_temperature_bytes\":%llu,"
                    "\"rss_live_bytes\":%llu,\"rss_retired_bytes\":%llu,\"rss_peak_bytes\":%llu,"
                    "\"rss_reported_peak_bytes\":%llu,\"rss_peak_method\":\"max_reported_hwm_and_observed_rss\"}\n",
                    CYBERSAND_BENCH_SOURCE, static_cast<long long>(input.side), input.workers,
                    input.temperature ? "true" : "false", input.diagnostics ? "true" : "false",
                    input.active ? "true" : "false", static_cast<unsigned long long>(input.cores),
                    static_cast<unsigned long long>(chunks), static_cast<unsigned long long>(owned),
                    input.ticks, static_cast<unsigned long long>(completed_ticks),
                    milliseconds(start, constructed), milliseconds(constructed, reserved),
                    milliseconds(preparation, prepared), milliseconds(painting, painted),
                    samples.empty() ? 0.0 : tick_total / static_cast<double>(samples.size()),
                    percentile(50), percentile(95), percentile(100), milliseconds(retirement, retired),
                    before.available && live.available && after.available ? "true" : "false",
                    static_cast<unsigned long long>(before.rss), static_cast<unsigned long long>(reserved_memory.rss),
                    static_cast<unsigned long long>(prepared_memory.rss), static_cast<unsigned long long>(live.rss),
                    static_cast<unsigned long long>(after.rss), static_cast<unsigned long long>(peak),
                    static_cast<unsigned long long>(after.peak));
        if (failed) std::fprintf(stderr, "world_lifecycle: World failed or did not complete every requested tick\n");
        return failed ? 1 : 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "world_lifecycle: %s\n", error.what());
        return 1;
    }
}
