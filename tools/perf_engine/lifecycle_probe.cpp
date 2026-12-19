// PERF-ENGINE-001E: World lifecycle probe (construction, residency, destruction).
// Usage: lifecycle_probe <side> <workers> <ticks> [--temp] [--diag] [--floor] [--sparse N]
//   --temp   reserve_temperature_region over the whole canvas (as react/island fixtures do)
//   --diag   physics diagnostics observer on (Workbench prepared path)
//   --floor  paint a 64-row Stone floor and a 512x512 Sand/Water island
//   --sparse N  reserve only every Nth chunk row band instead of the whole canvas
//   --cores N   active_core_capacity (default: every scheduling core of the canvas, as engine_bench)
// Prints one JSON line with per-phase wall time and RSS after each phase.
#include "cybersand/world.hpp"

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <string>
#if defined(_WIN32)
#define NOMINMAX
#include <windows.h>
#include <psapi.h>
#else
#include <fstream>
#endif

using namespace cybersand;
using Clock = std::chrono::steady_clock;

static double rss_mb() {
#if defined(_WIN32)
    PROCESS_MEMORY_COUNTERS pmc{};
    GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof(pmc));
    return static_cast<double>(pmc.WorkingSetSize) / 1048576.0;
#else
    std::ifstream f("/proc/self/status");
    std::string k;
    while (f >> k) {
        if (k == "VmRSS:") { double kb; f >> kb; return kb / 1024.0; }
    }
    return 0;
#endif
}

int main(int argc, char** argv) {
    if (argc < 4) { std::fprintf(stderr, "usage: lifecycle_probe <side> <workers> <ticks> [--temp] [--diag] [--floor] [--sparse N]\n"); return 2; }
    const std::int64_t side = std::atoll(argv[1]);
    const auto workers = static_cast<std::uint32_t>(std::atoi(argv[2]));
    const int ticks = std::atoi(argv[3]);
    bool temp = false, diag = false, floor = false;
    int sparse = 0;
    long long cores = 0;
    for (int i = 4; i < argc; ++i) {
        if (!std::strcmp(argv[i], "--temp")) temp = true;
        else if (!std::strcmp(argv[i], "--diag")) diag = true;
        else if (!std::strcmp(argv[i], "--floor")) floor = true;
        else if (!std::strcmp(argv[i], "--sparse") && i + 1 < argc) sparse = std::atoi(argv[++i]);
        else if (!std::strcmp(argv[i], "--cores") && i + 1 < argc) cores = std::atoll(argv[++i]);
    }
    WorldConfig c;
    c.physics_diagnostics.enabled = diag;
    const auto per_axis = static_cast<std::size_t>(side / c.chunk_size + 2);
    c.maximum_chunk_count = std::max<std::size_t>(128, per_axis * per_axis);
    c.active_chunk_capacity = c.maximum_chunk_count;
    c.active_core_capacity = std::max<std::size_t>(c.active_core_capacity, per_axis * per_axis * 16);
    if (cores > 0) c.active_core_capacity = static_cast<std::size_t>(cores);
    c.worker_threads = workers;
    const auto ms = [](Clock::time_point a, Clock::time_point b) { return std::chrono::duration<double, std::milli>(b - a).count(); };
    const double r0 = rss_mb();
    const auto t0 = Clock::now();
    auto world = std::make_unique<World>(c);
    const auto t1 = Clock::now();
    if (sparse > 0) {
        for (std::int64_t y = 0; y < side; y += c.chunk_size * sparse)
            world->reserve_region({0, y, side, c.chunk_size});
    } else {
        world->reserve_region({0, 0, side, side});
    }
    const auto t2 = Clock::now();
    const double r2 = rss_mb();
    if (temp) world->reserve_temperature_region({0, 0, side, side});
    const auto t3 = Clock::now();
    const double r3 = rss_mb();
    if (floor) {
        const auto fill = [&](std::int64_t x0, std::int64_t y0, std::int64_t w, std::int64_t h, Material m) {
            for (std::int64_t y = y0; y < y0 + h; ++y) for (std::int64_t x = x0; x < x0 + w; ++x) world->set(x, y, m);
        };
        fill(0, side - 64, side, 64, Material::Stone);
        fill(side / 2, side - 64 - 512, 8, 512, Material::Wall);
        fill(side / 2 + 40, side - 64 - 400, 64, 200, Material::Sand);
        fill(side / 2 + 200, side - 64 - 300, 200, 300, Material::Water);
    }
    const auto t4 = Clock::now();
    const double r4 = rss_mb();
    double tick_ms = 0, tick_max = 0;
    for (int i = 0; i < ticks; ++i) {
        const auto a = Clock::now();
        (void)world->tick();
        const auto d = ms(a, Clock::now());
        tick_ms += d;
        tick_max = std::max(tick_max, d);
    }
    const auto t5 = Clock::now();
    const double r5 = rss_mb();
    const auto chunks = world->chunk_count();
    const auto accounted = world->current_resident_storage_bytes();
    world.reset();
    const auto t6 = Clock::now();
    const double r6 = rss_mb();
    std::printf("{\"side\":%lld,\"workers\":%u,\"temp\":%d,\"diag\":%d,\"floor\":%d,\"sparse\":%d,\"core_capacity\":%llu,\"chunks\":%llu,\"accounted_mb\":%.1f,"
                "\"construct_ms\":%.1f,\"reserve_ms\":%.1f,\"temp_ms\":%.1f,\"paint_ms\":%.1f,\"ticks\":%d,\"tick_mean_ms\":%.3f,\"tick_max_ms\":%.3f,\"destroy_ms\":%.1f,"
                "\"rss0_mb\":%.1f,\"rss_reserved_mb\":%.1f,\"rss_temp_mb\":%.1f,\"rss_painted_mb\":%.1f,\"rss_ticked_mb\":%.1f,\"rss_destroyed_mb\":%.1f}\n",
                static_cast<long long>(side), workers, temp, diag, floor, sparse, static_cast<unsigned long long>(c.active_core_capacity), static_cast<unsigned long long>(chunks), static_cast<double>(accounted) / 1048576.0,
                ms(t0, t1), ms(t1, t2), ms(t2, t3), ms(t3, t4), ticks, ticks ? tick_ms / ticks : 0.0, tick_max, ms(t5, t6),
                r0, r2, r3, r4, r5, r6);
    return 0;
}
