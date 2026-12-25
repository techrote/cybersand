// Moving slabs through PressureFlow water. The coordinator's composition renews
// the pressure proofs of only the cells whose cover changed. The World it leaves
// must be the one that renewing every masked cell leaves, turn after turn.
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
std::uint64_t checks = 0;
void check(bool value, const std::string& label) { ++checks; if (!value) throw std::runtime_error(label); }

struct Dice {
    std::uint64_t state;
    std::uint32_t operator()(std::uint32_t below) noexcept {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17;
        return static_cast<std::uint32_t>((state >> 11) % below);
    }
};
struct Setting { int variant; bool gas, bulk; std::uint8_t cadence; std::uint32_t workers; std::uint64_t seed; };

std::unique_ptr<World> flooded(const Setting& s) {
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 3; request[22] = s.variant;
    const auto at = request.size() - 2U;
    request[at] = 1;
    request.insert(request.begin() + static_cast<std::ptrdiff_t>(at) + 1, {3, 1, 2, s.gas ? 1 : 0, 32});
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    check(decoded.accepted(), "PressureFlow policy refused");
    WorldConfig config;
    config.liquid_solver_policy = *decoded.policy;
    config.worker_threads = s.workers;
    config.chunk_size = 32; config.activity_block_size = 16; config.scheduling_core_size = 32;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = 256; config.active_chunk_capacity = 256; config.active_core_capacity = 1024;
    config.sleep_after_quiet_ticks = 3;
    config.pressure_bulk_transport = s.bulk;
    config.pressure_gas_cadence = s.cadence;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 256, 192};
    w->reserve_region(extent); w->set_simulation_region(extent); w->configure_transient_obstacles(extent, true);
    const auto fill = [&](int x, int y, int width, int height, Material m) { for (int j = y; j < y + height; ++j) for (int i = x; i < x + width; ++i) w->set(i, j, m); };
    fill(0, 184, 256, 8, Material::Wall); fill(0, 0, 3, 192, Material::Wall); fill(253, 0, 3, 192, Material::Wall);
    fill(3, 110, 160, 74, Material::Water); fill(60, 20, 40, 30, Material::Water);
    fill(40, 130, 40, 3, Material::Wall); fill(40, 130, 3, 40, Material::Wall); fill(77, 130, 3, 40, Material::Wall);
    fill(43, 133, 34, 20, Material::Empty); // A pocket of trapped air.
    return w;
}

void same_water(const Setting& s) {
    auto edges = flooded(s), whole = flooded(s);
    Dice dice{s.seed};
    struct Slab { int x, y, w, h, vx, vy, rest; };
    std::array<Slab, 6> slabs{};
    for (auto& b : slabs) b = {static_cast<int>(dice(190)) + 5, static_cast<int>(dice(90)), 12 + static_cast<int>(dice(38)), 5 + static_cast<int>(dice(14)), static_cast<int>(dice(3)) - 1, 1 + static_cast<int>(dice(2)), 0};
    const auto water = whole->water_quantity({0, 0, 256, 192});
    std::uint64_t moved = 0, history = 0;
    for (int tick = 1; tick <= 260; ++tick) {
        for (int part = 0; part < 2; ++part) {
            std::vector<World::TransientCompositionCell> cells;
            std::vector<std::uint8_t> taken(256U * 192U, 0U);
            for (std::size_t n = 0; n < slabs.size(); ++n) {
                auto& b = slabs[n];
                if (b.rest > 0) --b.rest; // Some lie still for a while, then go on.
                else {
                    b.x += b.vx; b.y += b.vy; ++moved;
                    if (b.x < 4 || b.x + b.w > 252) { b.vx = -b.vx; b.x += 2 * b.vx; }
                    if (b.y < 1 || b.y + b.h > 183) { b.vy = -b.vy; b.y += 2 * b.vy; }
                    if (dice(40) == 0) b.rest = 20;
                }
                for (int j = b.y; j < b.y + b.h; ++j) for (int i = b.x; i < b.x + b.w; ++i) {
                    const auto at = static_cast<std::size_t>(j) * 256U + static_cast<std::size_t>(i);
                    if (taken[at] || whole->stored_material(i, j) != Material::Empty) continue;
                    taken[at] = 1; cells.push_back({i, j, static_cast<std::uint16_t>(10U + n)});
                }
            }
            std::sort(cells.begin(), cells.end(), [](const auto& a, const auto& b) { return a.y != b.y ? a.y < b.y : a.x < b.x; });
            const auto a = edges->compose_transient_obstacles({}, cells, 2, true), b = whole->compose_transient_obstacles({}, cells, 2, false);
            check(a.outcome == World::TransientCompositionOutcome::Applied && b.outcome == a.outcome, "mask composed");
        }
        (void)edges->tick(); (void)whole->tick();
        history = (history ^ whole->physical_state_hash()) * 1099511628211ULL;
        check(edges->state_hash() == whole->state_hash() && edges->physical_state_hash() == whole->physical_state_hash(),
              "turn " + std::to_string(tick) + " differs, seed " + std::to_string(s.seed) + " variant " + std::to_string(s.variant));
    }
    check(whole->water_quantity({0, 0, 256, 192}) == water, "Water is conserved");
    std::cout << "variant " << s.variant << " gas " << s.gas << " bulk " << s.bulk << " seed " << s.seed << " state " << history << '\n'; // For a differential run.
    check(moved > 1000, "slabs moved");
}
}

int main() try {
    for (const std::uint64_t seed : {11ULL, 29ULL, 47ULL})
        for (const int variant : {0, 1, 2})
            for (const bool gas : {false, true}) {
                same_water({variant, gas, false, 1, 1, seed});
                same_water({variant, gas, true, 4, 4, seed});
            }
    std::cout << "pressure mask composition: " << checks << " checks passed\n";
    return 0;
} catch (const std::exception& error) { std::cerr << "FAIL " << error.what() << '\n'; return 1; }
