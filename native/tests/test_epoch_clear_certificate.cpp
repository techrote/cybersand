// Exact epoch-reset regression for MEGAFLORA-PERFORMANCE-001. The certificate
// build additionally checks every cell after every wrap against literal zero.
// --trace emits source-comparable full-state/hash/save observations; compile
// this same fixture against the unchanged predecessor for the control stream.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
namespace mf = megaflora;
unsigned checks = 0;
void require(bool condition, const char* reason) {
    ++checks;
    if (!condition) throw std::runtime_error(reason);
}
void add(std::uint64_t& hash, std::uint64_t value) {
    for (unsigned byte = 0; byte != 8; ++byte) {
        hash ^= value & 255U;
        hash *= 1099511628211ULL;
        value >>= 8U;
    }
}
std::uint64_t bytes_hash(const std::vector<std::uint8_t>& bytes) {
    std::uint64_t result = 1469598103934665603ULL;
    for (const auto byte : bytes) { result ^= byte; result *= 1099511628211ULL; }
    return result;
}
WorldConfig config(unsigned workers, const std::string& family) {
    WorldConfig result;
    result.chunk_size = 32;
    result.activity_block_size = 16;
    result.scheduling_core_size = 16;
    result.worker_threads = workers;
    result.parallel_job_threshold = 1;
    result.active_chunk_capacity = result.maximum_chunk_count = 128;
    result.active_core_capacity = 512;
    if (family == "serial") result.backend = SimulationBackend::SerialInPlace;
    if (family == "wave") result.wave_flow.enabled = true;
    if (family == "pressure") {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = 3;
        const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        require(decoded.accepted(), "pressure test policy must be admitted");
        result.liquid_solver_policy = *decoded.policy;
    }
    return result;
}
void rectangle(World& world, int x, int y, int width, int height, Material material) {
    for (int row = y; row < y + height; ++row)
        for (int col = x; col < x + width; ++col) world.set(col, row, material);
}
void fixture(World& world, const std::string& family) {
    world.reserve_region({-32, -32, 128, 96});
    world.set_simulation_region(RectI64{-32, -32, 128, 96});
    rectangle(world, -32, -32, 128, 1, Material::Wall);
    rectangle(world, -32, 63, 128, 1, Material::Wall);
    rectangle(world, -32, -32, 1, 96, Material::Wall);
    rectangle(world, 95, -32, 1, 96, Material::Wall);
    if (family == "quiet") return;
    if (family == "flora" || family == "serial") {
        rectangle(world, -31, 40, 126, 16, Material::PackedEarth);
        for (int x = -16; x <= 80; x += 32) {
            world.set(x, 39, x == -16 ? Material::BroadOak : x == 16 ?
                Material::MycoNetwork : x == 48 ? Material::GiantRedwood : Material::BanyanTree);
            world.set(x + 1, 41, Material::NutrientVein);
        }
        return;
    }
    rectangle(world, -31, 24, 63, 24, Material::Water);
    rectangle(world, 32, 24, 3, 39, Material::Wall);
    rectangle(world, 42, -8, 22, 4, Material::Sand);
    rectangle(world, 68, 18, 12, 2, Material::Oil);
}
void edit(World& world, const std::string& family, unsigned step) {
    // Includes changes immediately before and after wraps, a delayed static
    // write after the previous sweep, ordinary removal, and a new chunk.
    if (step == 255 || step == 256 || step == 510 || step == 511 || step == 600)
        world.set(-20 + static_cast<int>(step % 17), -20 + static_cast<int>(step % 13), Material::Copper);
    if (step == 520) world.set(17, -16, Material::Wall);
    if (step == 521) world.set(17, -16, Material::Empty);
    if (step == 700) world.set(111, 12, Material::Wall);
    if (step == 740) world.set(111, 12, Material::Empty);
    if (step == 760) world.set_simulation_region(RectI64{-32, -32, 64, 96});
    if (step == 767) world.set(78, 20, Material::Copper);
    if (step == 800) world.set_simulation_region(RectI64{-32, -32, 128, 96});
    if (family == "flora" || family == "serial") {
        if (step == 512) rectangle(world, 14, 29, 7, 3, Material::Empty);
        if (step == 513) world.set(16, 38, Material::NanoFeed);
        if (step == 770) world.set(16, 39, Material::Acid);
    } else if (family != "quiet") {
        if (step == 512) rectangle(world, 32, 32, 3, 8, Material::Empty);
        if (step == 770) world.set(-16, 0, Material::Water);
    }
}
struct Observation { std::uint64_t stream, content, physical; };
Observation run(const std::string& family, unsigned workers, bool trace) {
    const auto settings = config(workers, family);
    auto world = std::make_unique<World>(settings);
    fixture(*world, family);
    std::unique_ptr<World> restored;
    std::uint64_t stream = 1469598103934665603ULL;
    const std::array<unsigned, 20> checkpoints{1, 254, 255, 256, 257, 509, 510,
        511, 512, 513, 520, 521, 600, 700, 765, 766, 767, 800, 1021, 1024};
    for (unsigned step = 1; step <= 1024; ++step) {
        edit(*world, family, step);
        if (restored) edit(*restored, family, step);
        const auto stats = world->tick();
        require(stats.tick == step && !world->has_failed(), "fixture tick must complete");
        add(stream, world->state_hash());
        add(stream, world->physical_state_hash());
        add(stream, stats.visited_cells);
        add(stream, stats.moved_cells);
        add(stream, stats.active_blocks_after);
        if (restored) {
            (void)restored->tick();
            require(world->physical_state_hash() == restored->physical_state_hash(),
                "restored tuple/epoch/activity continuation differs");
        }
        if (std::find(checkpoints.begin(), checkpoints.end(), step) != checkpoints.end()) {
            std::uint64_t snapshot = 0;
            if (world->physical_state_format_version() != 0U) {
                const auto bytes = world->save_physical_state();
                snapshot = bytes_hash(bytes);
                if (step == 511 || step == 765) {
                    restored = World::restore_physical_state(settings, bytes);
                    require(restored->physical_state_hash() == world->physical_state_hash(),
                        "restore must preserve exact physical state");
                    require(restored->save_physical_state() == bytes,
                        "restore must preserve canonical serialization bytes");
                }
            }
            if (trace) std::cout << family << ',' << workers << ',' << step << ','
                << world->state_hash() << ',' << world->physical_state_hash() << ','
                << snapshot << ',' << stats.visited_cells << ',' << stats.moved_cells
                << ',' << stats.active_blocks_after << '\n';
        }
    }
    return {stream, world->content_hash(), world->physical_state_hash()};
}

void idle_pool_completion() {
    auto settings = config(4, "quiet");
    World world(settings);
    // The 8x8 resident directory reaches the existing parallel clear boundary.
    world.reserve_region({0, 0, 256, 256});
    world.set_simulation_region(RectI64{0, 0, 256, 256});
    world.set(16, 16, Material::Wall);
    for (unsigned tick = 1; tick <= 300; ++tick) (void)world.tick();
    const auto completed = world.worker_pool_diagnostics();
    for (unsigned tick = 301; tick <= 600; ++tick) {
        const auto stats = world.tick();
        require(!world.has_failed() && stats.visited_cells == 0 && stats.moved_cells == 0 &&
                stats.active_blocks_after == 0 && stats.scheduled_cores == 0,
                "clean epoch fixture must remain at literal native rest");
    }
    const auto rested = world.worker_pool_diagnostics();
    require(rested.completed_dispatches == completed.completed_dispatches &&
            rested.completed_tasks == completed.completed_tasks,
            "clean epoch rest must not wake workers for empty clearing tasks");
    // Sparse excluded authoring still invalidates its certificate. The existing
    // verification define checks every stored cell after the following wrap.
    world.set(1'000'000, 16, Material::Copper);
    for (unsigned tick = 601; tick <= 800; ++tick) {
        const auto stats = world.tick();
        require(!world.has_failed() && stats.tick == tick, "sparse epoch continuation failed");
    }
    const auto saved = world.save_physical_state();
    auto restored = World::restore_physical_state(settings, saved);
    require(restored && restored->save_physical_state() == saved &&
            restored->physical_state_hash() == world.physical_state_hash(),
            "clean epoch dispatch guard changed sparse canonical state");
}
}
int main(int argc, char** argv) {
    try {
        const bool trace = argc > 1 && std::string(argv[1]) == "--trace";
        for (const std::string family : {"quiet", "flora", "freemass", "pressure", "wave", "serial"}) {
            const auto one = run(family, 1, trace);
            if (family != "serial") {
                const auto four = run(family, 4, trace);
                require(one.stream == four.stream && one.content == four.content &&
                    one.physical == four.physical, "one/four-worker complete epoch trajectory differs");
            }
            std::cout << "EPOCH_CERTIFICATE " << family << " stream=" << one.stream
                << " content=" << one.content << " physical=" << one.physical << '\n';
        }
        idle_pool_completion();
        std::cout << "EPOCH_CERTIFICATE PASS checks=" << checks << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "EPOCH_CERTIFICATE FAIL checks=" << checks << " reason=" << error.what() << '\n';
        return 1;
    }
}
