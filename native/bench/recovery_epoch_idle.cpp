// Native diagnostic: distinguish zero-cell-work rest from worker dispatches.
// Every timing excludes hashes, serialization, CSV and the external process.
// This is not the original botanical/AMD performance acceptance population.
#include "cybersand/world.hpp"

#include <chrono>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string_view>

namespace {
using namespace cybersand;
using Clock = std::chrono::steady_clock;
void require(bool condition, const char* reason) {
    if (!condition) throw std::runtime_error(reason);
}
void run(unsigned workers, int width, int height, bool require_no_idle_dispatch) {
    WorldConfig configuration;
    configuration.worker_threads = workers;
    configuration.parallel_job_threshold = 2;
    configuration.maximum_chunk_count = configuration.active_chunk_capacity = 256;
    configuration.active_core_capacity = 1024;
    World world(configuration);
    world.reserve_region({0, 0, width, height});
    world.set_simulation_region(RectI64{0, 0, width, height});
    world.set(16, 16, Material::Wall);
    for (unsigned tick = 1; tick <= 300; ++tick) (void)world.tick();
    std::uint64_t elapsed_sum = 0, dispatches = 0, tasks = 0;
    constexpr unsigned measured_ticks = 255U * 32U;
    for (unsigned index = 0; index != measured_ticks; ++index) {
        const auto before = world.worker_pool_diagnostics();
        const auto start = Clock::now();
        const auto stats = world.tick();
        const auto nanos = static_cast<std::uint64_t>(std::chrono::duration_cast<
            std::chrono::nanoseconds>(Clock::now() - start).count());
        const auto after = world.worker_pool_diagnostics();
        require(!world.has_failed() && stats.visited_cells == 0 && stats.moved_cells == 0 &&
                stats.active_blocks_after == 0 && stats.scheduled_cores == 0,
                "rested native fixture did not retain literal zero work");
        const auto dispatched = after.completed_dispatches - before.completed_dispatches;
        const auto completed = after.completed_tasks - before.completed_tasks;
        elapsed_sum += nanos;
        dispatches += dispatched;
        tasks += completed;
        if (require_no_idle_dispatch) require(dispatched == 0 && completed == 0,
                                               "clean rest dispatched worker tasks");
        if (stats.tick % 255U == 1U) {
            std::cout << "WRAP," << workers << ',' << width << ',' << height << ','
                      << stats.tick << ',' << nanos << ',' << dispatched << ',' << completed
                      << ',' << world.physical_state_hash() << '\n';
        }
    }
    std::cout << "REST," << workers << ',' << width << ',' << height << ','
              << measured_ticks << ',' << elapsed_sum << ',' << dispatches << ',' << tasks
              << ',' << world.physical_state_hash() << '\n';
    // A new mutation must invalidate the clean certificate even when it sits
    // outside the selected simulation region and remains absent from scans.
    world.set(static_cast<std::int64_t>(width) * 8192, 16, Material::Copper);
    const auto start = world.tick_index();
    for (unsigned index = 0; index != 256; ++index) {
        const auto stats = world.tick();
        require(!world.has_failed() && stats.tick == start + index + 1,
                "sparse authoring continuation failed");
        if (stats.tick % 255U == 1U) {
            std::cout << "EDIT," << workers << ',' << width << ',' << height << ','
                      << stats.tick << ',' << stats.visited_cells << ',' << stats.moved_cells
                      << ',' << stats.scheduled_cores << ',' << world.physical_state_hash() << '\n';
        }
    }
    const auto saved = world.save_physical_state();
    auto restored = World::restore_physical_state(configuration, saved);
    require(restored && restored->physical_state_hash() == world.physical_state_hash() &&
            restored->save_physical_state() == saved, "canonical epoch state did not restore exactly");
    for (unsigned index = 0; index != 256; ++index) {
        (void)world.tick();
        (void)restored->tick();
    }
    require(world.physical_state_hash() == restored->physical_state_hash(),
            "restored next-wrap continuation differed");
    std::cout << "FINAL," << workers << ',' << width << ',' << height << ','
              << world.tick_index() << ',' << saved.size() << ',' << world.content_hash()
              << ',' << world.state_hash() << ',' << world.physical_state_hash() << '\n';
}
} // namespace

int main(int argc, char** argv) {
    try {
        require(argc == 1 || (argc == 2 && std::string_view(argv[1]) == "--expect-no-idle-dispatch"),
                "usage: recovery_epoch_idle [--expect-no-idle-dispatch]");
        for (const unsigned workers : {1U, 4U}) {
            run(workers, 512, 512, argc == 2);
            run(workers, 1024, 1024, argc == 2);
            run(workers, 2048, 1024, argc == 2);
        }
        std::cout << "RECOVERY_EPOCH_IDLE PASS\n";
    } catch (const std::exception& error) {
        std::cerr << "RECOVERY_EPOCH_IDLE FAIL " << error.what() << '\n';
        return 1;
    }
}
