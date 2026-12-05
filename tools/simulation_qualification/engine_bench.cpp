// Native simulation qualification harness.
// Fixture provenance: PERF-ENGINE-001, c87b18e870c2428c1216dc3d5ba8f721c97fb833.
//
// engine_bench <workload> <side> <workers> <warmup> <ticks> [options]
//   --fine            32-cell scheduling cores (Workbench option)
//   --serial          SerialInPlace backend
//   --diag            enable the physics diagnostic observer (prepared Workbench default)
//   --spikes          list ticks slower than 2x median + 0.5 ms (stderr)
//   --gap-us <n>      sleep n microseconds between measured ticks (lockstep-like idle)
//   --task-barrier    pubpres_task_completion_barrier (actual-task completion)
//   --bodies <n>      configure the full transient mask and stamp n spread 16x16 bodies
//   --hash            print physical_state_hash at the end (parity checks)
//   --hash-trace f    write the tick index and eight independent channels after every tick
//   --move-bodies     shift every body one cell right per tick (moving-mask adversary)
//   --relocate        every 50 ticks (at 25) re-configure the mask region shifted by 16k cells and restamp
//   --drip            owner edit before every 7th tick: a 6x6 Water blob high in a dry column
//   --region x0 y0 x1 y1  set_simulation_region (selected-core clipping / paused faces)
//   env ENGINE_BENCH_SLEEP_AFTER / _WAKE_PEAK / _SUBSTEPS override Wave tunables; ENGINE_BENCH_PJT parallel_job_threshold
// Prints one JSON line: tick-duration distribution, TickStats counters, World
// shape and memory. Workloads build state through the public World API only.
#include "cybersand/world.hpp"
#include "cybersand/liquid_comparison.hpp"
#include "cybersand/liquid_solver_policy.hpp"
#include "cybersand/material_rules.hpp"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <ctime>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <span>
#include <stdexcept>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <psapi.h>
#endif

using namespace cybersand;
using Clock = std::chrono::steady_clock;

namespace {

double process_cpu_seconds() {
#if defined(_WIN32)
    FILETIME creation{}, exit{}, kernel{}, user{};
    if (!GetProcessTimes(GetCurrentProcess(), &creation, &exit, &kernel, &user))
        throw std::runtime_error("cannot read process CPU time");
    const auto ticks = [](const FILETIME& time) {
        return (static_cast<std::uint64_t>(time.dwHighDateTime) << 32U) | time.dwLowDateTime;
    };
    return static_cast<double>(ticks(kernel) + ticks(user)) / 10000000.0;
#else
    const auto value = std::clock();
    if (value == static_cast<std::clock_t>(-1)) throw std::runtime_error("cannot read process CPU time");
    return static_cast<double>(value) / CLOCKS_PER_SEC;
#endif
}

struct Memory { double rss_mb = -1, peak_mb = -1; };
Memory memory() {
    Memory m;
#if defined(__linux__)
    if (FILE* f = std::fopen("/proc/self/status", "r")) {
        char line[256];
        while (std::fgets(line, sizeof line, f)) {
            long kb = 0;
            if (std::sscanf(line, "VmRSS: %ld kB", &kb) == 1) m.rss_mb = kb / 1024.0;
            if (std::sscanf(line, "VmHWM: %ld kB", &kb) == 1) m.peak_mb = kb / 1024.0;
        }
        std::fclose(f);
    }
#elif defined(_WIN32)
    PROCESS_MEMORY_COUNTERS pmc{};
    if (GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof pmc)) {
        m.rss_mb = static_cast<double>(pmc.WorkingSetSize) / 1048576.0;
        m.peak_mb = static_cast<double>(pmc.PeakWorkingSetSize) / 1048576.0;
    }
#endif
    return m;
}


LiquidSolverPolicy policy(bool water_pressure, bool brine_inertial) {
    auto words = LiquidSolverPolicy::default_request();
    if (water_pressure) {
        words[21] = 3;
        // ENGINE_BENCH_PF_VARIANT (0 reference, 1 cached, 2 cached_dormant) and
        // ENGINE_BENCH_PF_GAS=0|1 (pressure_flow_v1 family block, atmospheric 32 rows),
        // encoded as native/tests/test_lcb_pressure.cpp pressure_request does.
        if (const char* v = std::getenv("ENGINE_BENCH_PF_VARIANT")) words[22] = std::atoi(v);
        if (const char* g = std::getenv("ENGINE_BENCH_PF_GAS")) {
            const auto family_count_at = words.size() - 2U;
            words[family_count_at] = 1;
            words.insert(words.begin() + static_cast<std::ptrdiff_t>(family_count_at) + 1,
                         {3, 1, 2, std::atoi(g) != 0 ? 1 : 0, 32});
        }
    }
    if (brine_inertial) words[20U + 6U * 3U + 1U] = 4;
    auto result = LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
    if (!result.accepted()) throw std::runtime_error("policy refused: " + result.refusal.message());
    return *result.policy;
}

struct Builder {
    World& w;
    std::int64_t side;
    void rect(std::int64_t x, std::int64_t y, std::int64_t width, std::int64_t height, Material m) {
        for (auto yy = std::max<std::int64_t>(0, y); yy < std::min(side, y + height); ++yy)
            for (auto xx = std::max<std::int64_t>(0, x); xx < std::min(side, x + width); ++xx) w.set(xx, yy, m);
    }
    void walls() {
        rect(0, side - 8, side, 8, Material::Wall);
        rect(0, 0, 8, side, Material::Wall);
        rect(side - 8, 0, 8, side, Material::Wall);
    }
    void disc(std::int64_t cx, std::int64_t cy, std::int64_t r, Material m) {
        for (auto dy = -r; dy <= r; ++dy) {
            const auto half = static_cast<std::int64_t>(std::sqrt(static_cast<double>(r * r - dy * dy)));
            rect(cx - half, cy + dy, 2 * half + 1, 1, m);
        }
    }
};

// Falling, piling granular: most cells active for a long time.
void build_sand_rain(Builder& b) {
    b.walls();
    const auto s = b.side;
    for (std::int64_t i = 0; i < 6; ++i) b.rect(s / 8 + i * s / 8, s / 10, s / 16, s / 3, Material::Sand);
    b.rect(s / 6, s / 2, s / 3, s / 50, Material::Stone);
}
// Ordinary liquid released from a dam through a bottom gate.
void build_dam(Builder& b) {
    b.walls();
    const auto s = b.side;
    b.rect(8, s / 3, s / 3, s - s / 3 - 8, Material::Water);
    b.rect(s / 3 + 8, s / 4, 8, s - s / 4 - 8, Material::Wall);
    b.rect(s / 3 + 8, s - s / 6, 8, s / 6 - 8, Material::Empty);
    b.rect(s / 2, s - s / 10, s / 3, 8, Material::Stone);
}
// PressureFlow gas stress (gas topology): sealed rooms whose Water slab starts high and
// falls through trapped air (compartments split, merge and compress), inverted
// cups trapping air under a tank, and a U-tube; one vented room as control.
void build_pf_sealed(Builder& b) {
    b.walls();
    const auto s = b.side;
    const auto room = std::max<std::int64_t>(96, s / 8);
    for (std::int64_t ry = 16; ry + room < s / 2; ry += room + 24) {
        for (std::int64_t rx = 16; rx + room < s - 16; rx += room + 24) {
            b.rect(rx, ry, room, 6, Material::Wall);
            b.rect(rx, ry + room - 6, room, 6, Material::Wall);
            b.rect(rx, ry, 6, room, Material::Wall);
            b.rect(rx + room - 6, ry, 6, room, Material::Wall);
            b.rect(rx + 6, ry + 10, room - 12, room / 3, Material::Water);
            b.rect(rx + room / 2, ry + room / 2, room / 4, 6, Material::Wall);  // a shelf splits the falling sheet
        }
    }
    b.rect(16 + 6, 16, 12, 6, Material::Empty);  // vent the first room (control)
    const auto tank_y = s / 2 + 32;
    b.rect(16, tank_y, s - 32, s - tank_y - 8, Material::Water);
    for (std::int64_t cx = 64; cx + 80 < s - 64; cx += 160) {  // inverted cups: air trapped under Wall
        b.rect(cx, tank_y + 40, 80, 6, Material::Wall);
        b.rect(cx, tank_y + 40, 6, 60, Material::Wall);
        b.rect(cx + 74, tank_y + 40, 6, 60, Material::Wall);
        b.rect(cx + 6, tank_y + 46, 68, 40, Material::Empty);
    }
    const auto u = s - s / 4;  // U-tube with unequal arms
    b.rect(u, tank_y - 200, 6, 200, Material::Wall);
    b.rect(u + 60, tank_y - 120, 6, 120, Material::Wall);
}
// Owner Mixed2048 stamps (godot/tests/test_workbench_rectangles_memo.gd) scaled to side.
void build_mixed_owner(Builder& b) {
    const auto s = b.side;
    const auto k = [&](std::int64_t v) { return v * s / 2048; };
    b.rect(0, s - k(16), s, k(16), Material::Wall); b.rect(0, 0, k(16), s, Material::Wall);
    b.rect(s - k(16), 0, k(16), s, Material::Wall);
    b.rect(k(32), s - k(240), k(112), k(224), Material::Water); b.rect(k(160), s - k(80), k(144), k(64), Material::Water);
    b.rect(k(320), s - k(48), s - k(336), k(32), Material::Water);
    b.rect(k(256), s - k(112), k(8), k(96), Material::Wall); b.rect(k(112), s - k(272), k(112), k(8), Material::Wall);
    b.rect(k(768), s - k(192), k(192), k(176), Material::Sand); b.rect(k(1104), s - k(256), k(16), k(240), Material::Wall);
    b.rect(k(1120), s - k(224), k(224), k(208), Material::Water);
    b.disc(k(600), k(900), k(40), Material::Water);
}
// Dense synthetic population (WB800 1.5M-cell class at 2048).
void build_dense_mixed(Builder& b) {
    const auto s = b.side;
    const Material mats[] = {Material::Stone, Material::Sand, Material::Wall, Material::Water};
    for (std::int64_t y = 0; y < s; ++y)
        for (std::int64_t x = 0; x < s; ++x)
            if (((x / 97) + (y / 61)) % 5 == 0 || y > s * 1700 / 2048 || x < 40 || x > s - 40)
                b.w.set(x, y, mats[(x / 53 + y / 41) % 4]);
}
// Combustion and thermal: wood/coal/oil with fire, lava and ice.
void build_fire(Builder& b) {
    b.walls();
    const auto s = b.side;
    for (std::int64_t i = 0; i < 5; ++i) b.rect(s / 12 + i * s / 6, s / 2, s / 12, s / 2 - 8, Material::Wood);
    b.rect(s / 10, s - s / 6, s / 2, s / 12, Material::Coal);
    b.rect(s / 2, s / 3, s / 4, s / 8, Material::Oil);
    b.rect(s / 12, s / 2 - 6, s * 5 / 6, 3, Material::Fire);
    b.rect(s * 3 / 4, s - s / 5, s / 8, s / 10, Material::Lava);
    b.rect(s * 3 / 4, s - s / 3, s / 8, s / 12, Material::Ice);
}
// Large settled landscape: stone terrain with a sand crust, no liquid.
void build_settled(Builder& b) {
    const auto s = b.side;
    for (std::int64_t x = 0; x < s; ++x) {
        const auto h = static_cast<std::int64_t>(static_cast<double>(s) * (0.55 + 0.12 * std::sin(static_cast<double>(x) * 0.01) +
                                                                         0.05 * std::sin(static_cast<double>(x) * 0.037)));
        b.rect(x, h, 1, s - h, Material::Stone);
        b.rect(x, h - 6, 1, 6, Material::Sand);
    }
    b.rect(0, s - 4, s, 4, Material::Wall);
}
// Inertial Brine released into a basin.
void build_brine(Builder& b) {
    b.walls();
    const auto s = b.side;
    b.rect(8, s / 4, s / 3, s * 3 / 4 - 8, Material::Brine);
    b.rect(s / 2, s - s / 8, s / 3, s / 16, Material::Stone);
}

// PERF-ENGINE-001 Wave adversary: features that invalidate inert-skip claims.
// Chunk-aligned surfaces (y = 384 is the top row of chunk 3 at 128-cell chunks),
// a U-tube pushing overfill up into an empty prefix, Oil floating on Water and
// Oil on the chunk boundary rows, a Water slab falling through empty chunks
// into a dry Sand/Stone chunk, and Sand piles in otherwise dry columns.
void build_adversary(Builder& b) {
    b.walls();
    const auto s = b.side;
    // U-tube: left arm level at 200, right arm level at 384, joined at the bottom.
    b.rect(8, 200, 120, s - 208, Material::Water);
    b.rect(128, 160, 16, s - 260, Material::Wall);
    b.rect(144, 384, 112, s - 392, Material::Water);
    b.rect(256, 160, 16, s - 168, Material::Wall);
    // Oil on chunk-boundary rows (383/384/385) over Water on a shelf.
    b.rect(272, 383, 96, 3, Material::Oil);
    b.rect(272, 386, 96, 240, Material::Water);
    b.rect(272, 626, 96, 8, Material::Stone);
    // Oil floating on an open basin.
    b.rect(400, s / 2 - 24, s / 4, 24, Material::Oil);
    b.rect(400, s / 2, s / 4, s / 2 - 8, Material::Water);
    // Falling slab over a dry Sand/Stone chunk.
    b.rect(400 + s / 4 + 32, 16, 48, 96, Material::Water);
    b.rect(400 + s / 4, s - 200, 160, 64, Material::Sand);
    b.rect(400 + s / 4, s - 136, 160, 128, Material::Stone);
    // Sand piles in dry columns.
    for (std::int64_t i = 0; i < 4; ++i) b.rect(s / 2 + 200 + i * 80, s - 300 + i * 30, 40, 40, Material::Sand);
}

// PERF-ENGINE-001D reactive fixtures. Fronts are placed across 128-cell chunk and
// 64-cell core boundaries on purpose. All use the authored material laws as-is.
// Acid corrosion and ignition: Acid pools over Metal/Wood/Stone with Gunpowder pockets.
void build_react_acid(Builder& b) {
    b.walls();
    const auto s = b.side;
    for (std::int64_t i = 0; i < 6; ++i) {
        const auto x = s / 12 + i * s / 7;
        b.rect(x, s / 2, s / 10, s / 4, i % 3 == 0 ? Material::Metal : i % 3 == 1 ? Material::Wood : Material::Stone);
        b.rect(x + 8, s / 2 + s / 12, s / 30, s / 30, Material::Gunpowder);
        b.rect(x - 4, s / 2 - s / 10, s / 10 + 8, s / 12, Material::Acid);
    }
    b.rect(s / 12, s / 2 - s / 8, 12, 12, Material::Lava);  // Lava ignites (owner: Fire is weak)
}
// Lava meets Water: steam generation, condensation against Ice ceilings.
void build_react_lava_water(Builder& b) {
    b.walls();
    const auto s = b.side;
    b.rect(8, s - s / 4, s / 2, s / 4 - 8, Material::Water);
    b.rect(s / 2 + 16, s / 3, s / 6, s / 3, Material::Lava);
    b.rect(s / 2 + 8, s / 3 + s / 3, 8, s - s / 3 - s / 3 - 8, Material::Stone);
    b.rect(8, s / 10, s - 16, s / 40, Material::Ice);
    b.rect(s / 2 + 8, s / 3 + s / 6, 8, s / 12, Material::Empty);  // breach lets Lava reach Water
}
// Heterogeneous combustion front crossing chunk/core boundaries.
void build_react_combustion(Builder& b) {
    b.walls();
    const auto s = b.side;
    // Owner: Wood barely burns today; Coal/Oil/Gas/Plant/Gunpowder carry the front, Wood stays as inert fill.
    const Material fuels[] = {Material::Coal, Material::Oil, Material::Plant, Material::Gas, Material::Gunpowder, Material::Wood};
    for (std::int64_t y = s / 3; y < s - 8; y += 32)
        for (std::int64_t x = 8; x < s - 8; x += 48)
            b.rect(x, y, 40, 24, fuels[((x / 48) + (y / 32)) % 6]);
    b.rect(120, s / 3 - 16, 24, 16, Material::Lava);
    b.rect(s - 140, s - 60, 10, 10, Material::Lava);
}
// Layered and blended reactives: Sodium over Water, Gunpowder/Rocket stacks, Sparks.
void build_react_layered(Builder& b) {
    b.walls();
    const auto s = b.side;
    b.rect(8, s - s / 5, s / 3, s / 5 - 8, Material::Water);
    b.rect(40, s - s / 5 - 40, s / 4, 24, Material::Sodium);
    for (std::int64_t i = 0; i < 5; ++i) {
        const auto x = s / 3 + 40 + i * s / 9;
        b.rect(x, s / 2, s / 20, s / 6, Material::Gunpowder);
        b.rect(x + 4, s / 2 - 24, s / 40, 24, Material::Rocket);
        for (std::int64_t y = s / 2 + s / 6; y < s - 8; y += 12) b.rect(x, y, s / 20, 6, i % 2 ? Material::Sand : Material::Coal);
    }
    b.rect(s / 3 + 40, s / 2 - 40, 16, 16, Material::Lava);  // Lava ignites the stacks
}
// Deferred-event stress (gas topology): a destructible scene for host-queued explosions
// (World::queue_explosion, the only producer of TickStats::deferred_events).
// Wall lattice (collapses into granular Stone), Sand and Coal bands, a Water
// basin and Gunpowder pockets; --blasts N queues N explosions per tick.
void build_react_blast(Builder& b) {
    b.walls();
    const auto s = b.side;
    for (std::int64_t y = s / 4; y < s - s / 4; y += 48)
        for (std::int64_t x = 16; x < s - 16; x += 48) b.rect(x, y, 40, 6, Material::Wall);
    for (std::int64_t y = s / 4 + 8; y < s - s / 4; y += 96) b.rect(16, y, s - 32, 12, (y / 96) % 2 ? Material::Sand : Material::Coal);
    b.rect(s / 2, s - s / 6, s / 3, s / 6 - 8, Material::Water);
    for (std::int64_t i = 0; i < 6; ++i) b.rect(s / 8 + i * s / 8, s / 2 + 20, 24, 24, Material::Gunpowder);
}
// Compound: thermal, chemical, liquid, gaseous and explosive activity together.
void build_react_compound(Builder& b) {
    const auto s = b.side;
    const auto quarter = s / 2;
    Builder q{b.w, s};
    q.walls();
    // Four quadrants of the other fixtures, interacting across their shared edges.
    for (std::int64_t y = s / 2; y < s - 8; y += 40) q.rect(8, y, quarter - 16, 20, y % 80 ? Material::Oil : Material::Coal);
    q.rect(quarter, s / 2, quarter / 2, s / 4, Material::Water);
    q.rect(quarter + quarter / 2, s / 2 - s / 8, quarter / 3, s / 8, Material::Lava);
    q.rect(quarter / 4, s / 4, quarter / 2, s / 16, Material::Acid);
    q.rect(quarter / 4, s / 4 + s / 16, quarter / 2, s / 16, Material::Metal);
    q.rect(quarter + 64, s / 4, quarter / 4, s / 12, Material::Gunpowder);
    q.rect(quarter + 64, s / 4 - 20, 12, 20, Material::Rocket);
    q.rect(quarter + quarter / 3, s / 2 - 40, quarter / 5, 30, Material::Sodium);
    q.rect(40, s / 2 - 20, 20, 20, Material::Lava);
}

// Fixed-activity islands in an otherwise static World: a Stone floor across the
// canvas plus ENGINE_BENCH_ISLANDS (default 1) identical 512x512 active islands
// (Sand rain, ordinary Water dam, Lava/Coal fire) spread along a diagonal. Active
// work is constant per island regardless of canvas size.
// Island origin: up to 4 islands along a diagonal (001D layout); more than 4 on a
// square grid (001E activity-density sweep), one per grid cell.
int island_count() { return std::max(1, std::getenv("ENGINE_BENCH_ISLANDS") ? std::atoi(std::getenv("ENGINE_BENCH_ISLANDS")) : 1); }
std::pair<std::int64_t, std::int64_t> island_origin(int i, int islands, std::int64_t s) {
    if (islands <= 4)
        return {(s - 512) * (i + 1) / (islands + 1), std::max<std::int64_t>(0, s - 64 - 512 - (s / 3) * i / std::max(1, islands))};
    int g = 1;
    while (g * g < islands) ++g;
    const auto pitch = (s - 64) / g;
    return {(i % g) * pitch + std::max<std::int64_t>(0, (pitch - 512) / 2), (i / g) * pitch + std::max<std::int64_t>(0, (pitch - 512) / 2)};
}
void build_island(Builder& b) {
    const auto s = b.side;
    const int islands = island_count();
    b.rect(0, s - 64, s, 64, Material::Stone);
    for (int i = 0; i < islands; ++i) {
        const auto [ox, oy] = island_origin(i, islands, s);
        b.rect(ox, oy + 504, 512, 8, Material::Wall);
        b.rect(ox, oy, 8, 512, Material::Wall);
        b.rect(ox + 504, oy, 8, 512, Material::Wall);
        for (std::int64_t k = 0; k < 4; ++k) b.rect(ox + 40 + k * 60, oy + 40, 24, 160, Material::Sand);
        b.rect(ox + 300, oy + 200, 190, 300, Material::Water);
        b.rect(ox + 290, oy + 150, 8, 354, Material::Wall);
        b.rect(ox + 20, oy + 440, 240, 30, Material::Coal);
        b.rect(ox + 20, oy + 420, 16, 16, Material::Lava);
    }
}

struct Workload { const char* name; void (*build)(Builder&); };
constexpr Workload kWorkloads[] = {
    {"sand_rain", build_sand_rain}, {"water_dam", build_dam}, {"wave_dam", build_dam}, {"pf_dam", build_dam}, {"pf_sealed", build_pf_sealed},
    {"waterwall", build_dam}, {"mixed_owner", build_mixed_owner}, {"mixed_owner_plain", build_mixed_owner},
    {"dense_mixed", build_dense_mixed}, {"fire", build_fire}, {"settled", build_settled},
    {"brine_inertial", build_brine},
    {"game_mixed", build_mixed_owner}, {"game_dam", build_dam}, {"game_adversary", build_adversary},
    {"wave_adversary", build_adversary}, {"react_blast", build_react_blast}, {"island", build_island},
    {"react_acid", build_react_acid}, {"react_lava_water", build_react_lava_water},
    {"react_combustion", build_react_combustion}, {"react_layered", build_react_layered},
    {"react_compound", build_react_compound}, {"game_react_compound", build_react_compound},
};

WorldConfig config_for(const std::string& name, std::int64_t side, std::uint32_t workers, bool fine, bool serial, bool diag) {
    WorldConfig c;
    // The prepared Workbench path enables the physics diagnostic observer.
    c.physics_diagnostics.enabled = diag;
    const auto per_axis = static_cast<std::size_t>(side / c.chunk_size + 2);
    c.maximum_chunk_count = std::max<std::size_t>(128, per_axis * per_axis);
    c.active_chunk_capacity = c.maximum_chunk_count;
    c.active_core_capacity = std::max<std::size_t>(c.active_core_capacity, per_axis * per_axis * (fine ? 16U : 4U));
    c.worker_threads = workers;
    // Match both graphical World constructors without changing the library default.
    c.parallel_job_threshold = 2;
    c.workbench_parallel_pressure_heads = true;
    if (serial) c.backend = SimulationBackend::SerialInPlace;
    if (fine) c.scheduling_core_size = 32;
    if (name == "wave_dam" || name == "mixed_owner" || name == "waterwall" || name == "wave_adversary") c.wave_flow.enabled = true;
    if (name == "waterwall") {
        c.wave_flow.substeps = 3;
        c.wave_flow.flux_smoothing = 16;
        c.wave_flow.spill.enabled = true;
        c.wave_flow.spill.full_face = 1;
        c.wave_flow.spill.fall = 3;
        c.ballistic_water.enabled = true;
    }
    if (name.rfind("game_", 0) == 0) {
        // Exactly CyberNativeCellWorld::select_gameplay_water(config, true): the
        // owner Workbench gameplay Water bundle (Wave + spill + ballistic).
        auto& wave = c.wave_flow;
        wave.enabled = true; wave.substeps = 2; wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
        wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2; wave.damp_shift = 16;
        wave.calm_damp_shift = 8; wave.calm = 128; wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
        wave.spill.enabled = true; wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4; wave.spill.full_face = 1;
        wave.spill.fall = 3; wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
        wave.spill.launch_budget = 128;
        c.ballistic_water.enabled = true;
    }
    if (name == "pf_dam" || name == "pf_sealed") c.liquid_solver_policy = policy(true, false);
    if (const char* v = std::getenv("ENGINE_BENCH_SLEEP_AFTER")) c.wave_flow.sleep_after = std::atoi(v);
    if (const char* v = std::getenv("ENGINE_BENCH_WAKE_PEAK")) c.wave_flow.wake_peak = std::atoi(v);
    if (const char* v = std::getenv("ENGINE_BENCH_SUBSTEPS")) c.wave_flow.substeps = std::atoi(v);
    if (const char* v = std::getenv("ENGINE_BENCH_PJT")) c.parallel_job_threshold = static_cast<std::uint32_t>(std::atoi(v));
    // bound the per-core job scratch (about 10 KB per slot) instead of
    // sizing it for every scheduling core of the canvas; a tick that exceeds it
    // fails explicitly ("active scheduling-core capacity exhausted").
    if (const char* v = std::getenv("ENGINE_BENCH_CORES")) c.active_core_capacity = static_cast<std::size_t>(std::atoll(v));
    if (name == "brine_inertial") {
        c.liquid_solver_policy = policy(false, true);
        c.maximum_rule_radius = InertialParameters::kExecutionRadius;
    }
    return c;
}

double pct(std::vector<double> v, double p) {
    if (v.empty()) return 0;
    std::sort(v.begin(), v.end());
    const auto at = static_cast<std::size_t>(std::floor(p * static_cast<double>(v.size() - 1) + 0.5));
    return v[std::min(at, v.size() - 1)];
}

}  // namespace

int main(int argc, char** argv) {
    if (argc < 6) {
        std::fprintf(stderr, "usage: engine_bench <workload> <side> <workers> <warmup> <ticks> [--fine] [--serial] [--hash]\n");
        return 2;
    }
    const std::string name = argv[1];
    const std::int64_t side = std::atoll(argv[2]);
    const auto workers = static_cast<std::uint32_t>(std::atoi(argv[3]));
    const int warmup = std::atoi(argv[4]), ticks = std::atoi(argv[5]);
    bool fine = false, hash = false, serial = false, diag = false, spikes = false, task_barrier = false;
    int gap_us = 0, bodies = 0, blasts = 0;
    bool move_bodies = false, drip = false, relocate = false;
    const char* hash_trace = nullptr;
    long long region[4] = {0, 0, 0, 0};
    bool use_region = false;
    for (int i = 6; i < argc; ++i) {
        if (!std::strcmp(argv[i], "--fine")) fine = true;
        else if (!std::strcmp(argv[i], "--hash")) hash = true;
        else if (!std::strcmp(argv[i], "--serial")) serial = true;
        else if (!std::strcmp(argv[i], "--diag")) diag = true;
        else if (!std::strcmp(argv[i], "--spikes")) spikes = true;
        else if (!std::strcmp(argv[i], "--task-barrier")) task_barrier = true;
        else if (!std::strcmp(argv[i], "--bodies") && i + 1 < argc) bodies = std::atoi(argv[++i]);
        else if (!std::strcmp(argv[i], "--gap-us") && i + 1 < argc) gap_us = std::atoi(argv[++i]);
        else if (!std::strcmp(argv[i], "--blasts") && i + 1 < argc) blasts = std::atoi(argv[++i]);
        else if (!std::strcmp(argv[i], "--hash-trace") && i + 1 < argc) hash_trace = argv[++i];
        else if (!std::strcmp(argv[i], "--move-bodies")) move_bodies = true;
        else if (!std::strcmp(argv[i], "--drip")) drip = true;
        else if (!std::strcmp(argv[i], "--relocate")) relocate = true;
        else if (!std::strcmp(argv[i], "--region") && i + 4 < argc) {
            for (auto& r : region) r = std::atoll(argv[++i]);
            use_region = true;
        }
    }
    if (side < 128 || side > 32768 || workers < 1 || workers > 64 || warmup < 0 || ticks < 1 || bodies < 0 || bodies > 16) {
        std::fprintf(stderr, "invalid bounded benchmark dimensions, workers, ticks or bodies\n");
        return 2;
    }
    const Workload* found = nullptr;
    for (const auto& w : kWorkloads) if (name == w.name) found = &w;
    if (!found) { std::fprintf(stderr, "unknown workload %s\n", name.c_str()); return 2; }
    try {
        const auto before = memory();
        const auto t0 = Clock::now();
        auto cfg = config_for(name, side, workers, fine, serial, diag);
        cfg.pubpres_task_completion_barrier = task_barrier;
        auto world = std::make_unique<World>(cfg);
        world->reserve_region({0, 0, side, side});
        // ENGINE_BENCH_TEMP=islands: reserve temperature only where the island
        // fixtures burn (other chunks allocate on demand, counted in allocations).
        const char* temp_mode = std::getenv("ENGINE_BENCH_TEMP");
        if (name == "island" && temp_mode && !std::strcmp(temp_mode, "islands")) {
            const int islands = island_count();
            for (int i = 0; i < islands; ++i) {
                const auto [ox, oy] = island_origin(i, islands, side);
                world->reserve_temperature_region({std::max<std::int64_t>(0, ox - 128), std::max<std::int64_t>(0, oy - 128), 768, 768});
            }
        } else if (name.find("react") != std::string::npos || name == "island") world->reserve_temperature_region({0, 0, side, side});
        Builder builder{*world, side};
        found->build(builder);
        if (bodies >= 0 && (bodies > 0 || std::getenv("ENGINE_BENCH_MASK"))) {
            // Physical-owner obstacle mask as the Workbench configures it, with
            // N 16x16 bodies spread along a diagonal (like actors across a canvas).
            world->configure_transient_obstacles({0, 0, side, side}, true);
            for (int b = 0; b < bodies; ++b) {
                const auto cx = side / 8 + (side * 6 / 8) * b / std::max(1, bodies - 1);
                const auto cy = side / 10 + (side / 2) * b / std::max(1, bodies - 1);
                for (std::int64_t y = cy; y < cy + 16; ++y)
                    for (std::int64_t x = cx; x < cx + 16; ++x)
                        (void)world->set_transient_obstacle(x, y, static_cast<std::uint16_t>(b + 1));
            }
        }
        if (use_region) world->set_simulation_region(RectI64{region[0], region[1], region[2] - region[0], region[3] - region[1]});
        std::FILE* trace = hash_trace ? std::fopen(hash_trace, "w") : nullptr;
        if (hash_trace && !trace) throw std::runtime_error("cannot create trace");
        long long tick_index = 0;
        // Moving-mask adversary: every body slides one cell right per tick.
        long long blasts_refused = 0;
        const auto move = [&]() {
            // Deterministic explosion stream: positions from a per-tick LCG, a third
            // of them snapped onto chunk seams (x or y = 128k - 1 / 128k), radius 3..24.
            for (int e = 0; e < blasts; ++e) {
                std::uint64_t r = static_cast<std::uint64_t>(tick_index) * 6364136223846793005ULL + static_cast<std::uint64_t>(e) * 1442695040888963407ULL + 1ULL;
                r ^= r >> 29; r *= 0xbf58476d1ce4e5b9ULL; r ^= r >> 32;
                auto x = 32 + static_cast<std::int64_t>(r % static_cast<std::uint64_t>(side - 64));
                auto y = side / 4 + static_cast<std::int64_t>((r >> 20) % static_cast<std::uint64_t>(side / 2));
                if (e % 3 == 0) x = std::max<std::int64_t>(32, std::min<std::int64_t>(side - 32, (x / 128) * 128 - static_cast<std::int64_t>((r >> 40) & 1U)));
                if (e % 3 == 1) y = std::max<std::int64_t>(32, std::min<std::int64_t>(side - 32, (y / 128) * 128 - static_cast<std::int64_t>((r >> 41) & 1U)));
                const auto radius = static_cast<std::int32_t>(3 + (r >> 44) % 22);
                if (!world->queue_explosion(x, y, radius, static_cast<std::uint8_t>(64 + (r >> 50) % 128))) ++blasts_refused;
            }
            if (drip && tick_index % 7 == 0) {
                const auto x = 40 + (tick_index * 37) % (side - 80);
                for (std::int64_t y = 140; y < 146; ++y)
                    for (std::int64_t xx = x; xx < x + 6; ++xx) world->set(xx, y, Material::Water);
            }
            if (relocate && bodies > 0 && tick_index % 50 == 25) {
                const auto k = (tick_index / 50) % 4;
                world->configure_transient_obstacles({16 * k, 0, side - 64, side}, true);
                for (int b = 0; b < bodies; ++b) {
                    const auto cx = side / 8 + (side * 6 / 8) * b / std::max(1, bodies - 1) - 40 + 30 * static_cast<long long>(k);
                    const auto cy = side / 10 + (side / 2) * b / std::max(1, bodies - 1);
                    for (std::int64_t y = cy; y < cy + 16; ++y)
                        for (std::int64_t x = cx; x < cx + 16; ++x)
                            (void)world->set_transient_obstacle(x, y, static_cast<std::uint16_t>(b + 1));
                }
            }
            if (!move_bodies || bodies <= 0) return;
            for (int b = 0; b < bodies; ++b) {
                const auto cx = side / 8 + (side * 6 / 8) * b / std::max(1, bodies - 1) + tick_index;
                const auto cy = side / 10 + (side / 2) * b / std::max(1, bodies - 1);
                if (cx + 16 >= side) continue;
                for (std::int64_t y = cy; y < cy + 16; ++y) {
                    (void)world->set_transient_obstacle(cx, y, 0);
                    (void)world->set_transient_obstacle(cx + 16, y, static_cast<std::uint16_t>(b + 1));
                }
            }
        };
        // Channels: physical hash | state_hash | both liquid comparison projections |
        // Water quantity | body contact/impulse digest | render dirty-chunk digest |
        // activity (active chunks/blocks, scheduled cores, moved, visited).
        const auto fnv = [](std::uint64_t h, std::uint64_t v) {
            for (int i = 0; i < 8; ++i) { h ^= (v >> (8 * i)) & 0xffU; h *= 1099511628211ULL; }
            return h;
        };
        const auto projection = [&](LiquidStateProjection which) -> std::uint64_t {
            return world->liquid_comparison_hash(which);
        };
        const auto after_tick = [&](const TickStats& st) {
            ++tick_index;
            // Require one completed semantic tick per call, including warm-up,
            // before accepting timing or differential observations. Tick
            // exceptions are also refused by the process-level error handler.
            if (world->has_failed() ||
                world->completed_tick_index() != static_cast<std::uint64_t>(tick_index))
                throw std::runtime_error("World failed or did not complete the requested semantic tick");
            if (!trace) return;
            std::uint64_t bodies_digest = 14695981039346656037ULL;
            for (std::uint16_t b = 1; b <= 16; ++b) {
                bodies_digest = fnv(bodies_digest, world->transient_contact_count(b));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_contact_impulse_x(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_contact_impulse_y(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_ballistic_impulse_x(b)));
                bodies_digest = fnv(bodies_digest, static_cast<std::uint64_t>(world->transient_ballistic_impulse_y(b)));
            }
            std::uint64_t dirty_digest = 14695981039346656037ULL;
            for (const auto& d : world->take_dirty_chunks()) {
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.chunk.x));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.chunk.y));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.x));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.y));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.width));
                dirty_digest = fnv(dirty_digest, static_cast<std::uint64_t>(d.local_rect.height));
            }
            std::fprintf(trace, "%lld %016llx %016llx %016llx %016llx %llu %016llx %016llx %llu/%llu/%llu/%llu/%llu\n", tick_index,
                static_cast<unsigned long long>(world->physical_state_hash()),
                static_cast<unsigned long long>(world->state_hash()),
                static_cast<unsigned long long>(projection(LiquidStateProjection::PressureVariantEquivalenceV1)),
                static_cast<unsigned long long>(projection(LiquidStateProjection::QuiescentPhysicalContentV1)),
                static_cast<unsigned long long>(world->water_quantity({0, 0, side, side})),
                static_cast<unsigned long long>(bodies_digest), static_cast<unsigned long long>(dirty_digest),
                static_cast<unsigned long long>(st.active_chunks_after), static_cast<unsigned long long>(st.active_blocks_after),
                static_cast<unsigned long long>(st.scheduled_cores), static_cast<unsigned long long>(st.moved_cells),
                static_cast<unsigned long long>(st.visited_cells));
        };
        const auto t1 = Clock::now();
        for (int i = 0; i < warmup; ++i) { move(); after_tick(world->tick()); }
        const auto t2 = Clock::now();
        const auto wave0 = world->wave_flow_diagnostics();
        const auto cpu_start = process_cpu_seconds();
        std::vector<double> durations;
        durations.reserve(static_cast<std::size_t>(ticks));
        double visited = 0, moved = 0, cores = 0, chunks = 0, blocks = 0, seen = 0, deferred = 0, dirty = 0, allocations = 0;
        for (int i = 0; i < ticks; ++i) {
            if (gap_us > 0) std::this_thread::sleep_for(std::chrono::microseconds(gap_us));
            move();
            const auto a = Clock::now();
            const auto stats = world->tick();
            const auto b = Clock::now();
            durations.push_back(std::chrono::duration<double, std::milli>(b - a).count());
            after_tick(stats);
            visited += static_cast<double>(stats.visited_cells);
            moved += static_cast<double>(stats.moved_cells);
            cores += static_cast<double>(stats.scheduled_cores);
            chunks += static_cast<double>(stats.active_chunks_after);
            blocks += static_cast<double>(stats.active_blocks_after);
            deferred += static_cast<double>(stats.deferred_events);
            dirty += static_cast<double>(stats.dirty_chunks);
            allocations += static_cast<double>(stats.chunk_allocations + stats.temperature_field_allocations);
            seen = std::max<double>(seen, stats.worker_threads_observed);
        }
        if (spikes) {
            const auto median = pct(durations, 0.5);
            for (std::size_t i = 0; i < durations.size(); ++i)
                if (durations[i] > 2.0 * median + 0.5)
                    std::fprintf(stderr, "spike tick %llu %.3f ms (median %.3f)\n",
                                 static_cast<unsigned long long>(warmup + 1 + static_cast<long long>(i)), durations[i], median);
        }
        const auto cpu_end = process_cpu_seconds();
        const auto measured_end = Clock::now();
        if (trace && (std::ferror(trace) || std::fclose(trace) != 0))
            throw std::runtime_error("cannot complete trace");
        const auto wave1 = world->wave_flow_diagnostics();
        const auto wd = [&](std::uint64_t a, std::uint64_t b) { return static_cast<double>(b - a) / 1e6 / std::max(ticks, 1); };
        std::fprintf(stderr, "wave_ms_per_tick prepare %.3f column %.3f flux %.3f apply %.3f merge %.3f launch %.3f tasks_per_pass %u\n",
            wd(wave0.prepare_nanoseconds, wave1.prepare_nanoseconds), wd(wave0.column_nanoseconds, wave1.column_nanoseconds),
            wd(wave0.flux_nanoseconds, wave1.flux_nanoseconds), wd(wave0.apply_nanoseconds, wave1.apply_nanoseconds),
            wd(wave0.merge_nanoseconds, wave1.merge_nanoseconds), wd(wave0.launch_nanoseconds, wave1.launch_nanoseconds), wave1.last_tasks);
        const auto mem = memory();
        const auto completed_ticks = world->completed_tick_index();
        double total = 0;
        for (auto d : durations) total += d;
        const auto t4 = Clock::now();
        const std::uint64_t digest = hash ? world->physical_state_hash() : 0;
        const auto t5 = Clock::now();
        world.reset();
        const auto t6 = Clock::now();
        const auto after_destroy = memory();
        const double cpu_seconds = cpu_end - cpu_start;
        const double elapsed_seconds = std::chrono::duration<double>(measured_end - t2).count();
        const auto ms = [](Clock::time_point a, Clock::time_point b) { return std::chrono::duration<double, std::milli>(b - a).count(); };
        const auto n = static_cast<double>(std::max(ticks, 1));
        std::printf("{\"workload\":\"%s\",\"diag\":%d,\"gap_us\":%d,\"task_barrier\":%d,\"side\":%lld,\"workers\":%u,\"fine\":%d,\"serial\":%d,\"warmup\":%d,\"ticks\":%d,"
                    "\"ticks_per_s\":%.2f,\"tick_mean_ms\":%.3f,\"tick_p50_ms\":%.3f,\"tick_p95_ms\":%.3f,\"tick_p99_ms\":%.3f,\"tick_max_ms\":%.3f,"
                    "\"visited_per_tick\":%.0f,\"moved_per_tick\":%.0f,\"cores_per_tick\":%.1f,\"active_chunks\":%.1f,\"active_blocks\":%.1f,\"deferred_per_tick\":%.1f,\"dirty_chunks_per_tick\":%.1f,\"allocations\":%.0f,\"blasts_per_tick\":%d,\"blasts_refused\":%lld,"
                    "\"workers_observed\":%.0f,\"build_ms\":%.1f,\"warmup_ms\":%.1f,\"hash_ms\":%.1f,\"destroy_ms\":%.1f,"
                    "\"process_cpu_seconds\":%.6f,\"measured_elapsed_seconds\":%.6f,\"rss_after_destroy_mb\":%.1f,\"rss_mb\":%.1f,\"peak_mb\":%.1f,\"rss_before_mb\":%.1f,\"completed_ticks\":%llu,\"physical_hash\":\"%016llx\"}\n",
                    name.c_str(), diag ? 1 : 0, gap_us, task_barrier ? 1 : 0, static_cast<long long>(side), workers, fine ? 1 : 0, serial ? 1 : 0, warmup, ticks,
                    1000.0 * ticks / std::max(total, 1e-9), total / n, pct(durations, 0.5), pct(durations, 0.95),
                    pct(durations, 0.99), pct(durations, 1.0), visited / n, moved / n, cores / n, chunks / n, blocks / n, deferred / n, dirty / n, allocations, blasts, blasts_refused,
                    seen, ms(t0, t1), ms(t1, t2), ms(t4, t5), ms(t5, t6), cpu_seconds, elapsed_seconds, after_destroy.rss_mb, mem.rss_mb, mem.peak_mb, before.rss_mb,
                    static_cast<unsigned long long>(completed_ticks), static_cast<unsigned long long>(digest));
    } catch (const std::exception& error) {
        std::fprintf(stderr, "engine_bench %s failed: %s\n", name.c_str(), error.what());
        return 1;
    }
    return 0;
}
