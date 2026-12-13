// Optional diagnostic accounting, not a performance threshold or clock test.
#include "cybersand/world.hpp"

#include <cstdint>
#include <iostream>
#include <numeric>
#include <stdexcept>

#if !defined(CYBERSAND_NATIVE_WORK_PROFILE)
#error This fixture requires the same native profile define in every translation unit.
#endif

namespace {
using namespace cybersand;
unsigned checks = 0;
void require(bool pass, const char* reason) {
    ++checks;
    if (!pass) throw std::runtime_error(reason);
}
WorldConfig settings(unsigned workers) {
    WorldConfig config;
    config.chunk_size = 32;
    config.activity_block_size = 16;
    config.scheduling_core_size = 16;
    config.worker_threads = workers;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = config.active_chunk_capacity = 64;
    config.active_core_capacity = 256;
    return config;
}
void check(const TickStats& stats, bool serial = false) {
    const auto& profile = stats.native_work;
    require(profile.scanned_cells >= stats.visited_cells, "visits exceed admitted scans");
    require(profile.botanical_visits <= stats.visited_cells, "botanical visits exceed all visits");
    require(profile.job_sum_ns >= profile.job_max_ns, "job maximum exceeds job sum");
    require(profile.begin_ns >= profile.epoch_clear_ns, "epoch interval exceeds enclosing begin");
    require(profile.begin_ns >= profile.events_ns + profile.pressure_ns + profile.wave_ns,
        "sequential begin subintervals exceed enclosing begin");
    if (!serial) require(profile.execute_ns == std::accumulate(profile.phase_execute_ns.begin(),
        profile.phase_execute_ns.end(), std::uint64_t{0}), "phase times do not sum to execution");
    else require(profile.job_sum_ns == profile.execute_ns &&
        profile.job_max_ns == profile.execute_ns, "serial interval accounting differs");
}
void quiet(unsigned workers) {
    World world(settings(workers));
    world.reserve_region({0, 0, 96, 96});
    world.set_simulation_region(RectI64{0, 0, 96, 96});
    world.set(16, 16, Material::Wall);
    for (unsigned tick = 1; tick <= 800; ++tick) {
        if (tick == 600) world.set(17, 17, Material::Copper);
        const auto stats = world.tick();
        check(stats);
        const auto& profile = stats.native_work;
        require(profile.metadata_chunks == 3U * world.chunk_count(),
            "quiet begin/finish metadata census differs");
        require(profile.epoch_clear_cells == profile.epoch_clear_chunks * 1024U,
            "cleared-cell census differs from chunk extent");
        if (tick == 256) require(profile.epoch_clear_chunks == world.chunk_count() &&
            profile.epoch_skip_chunks == 0, "first wrap must certify all fresh chunks");
        else if (tick == 511) require(profile.epoch_clear_chunks == 0 &&
            profile.epoch_skip_chunks == world.chunk_count(), "quiet second wrap must skip all chunks");
        else if (tick == 766) require(profile.epoch_clear_chunks == 1 &&
            profile.epoch_skip_chunks + 1 == world.chunk_count(), "authoring must invalidate its chunk");
        else require(profile.epoch_clear_chunks == 0 && profile.epoch_skip_chunks == 0,
            "non-wrap tick reports epoch work");
        require(profile.botanical_visits == 0, "quiet static scene reports botanical work");
    }
}
void active(unsigned workers, bool serial) {
    auto config = settings(workers);
    if (serial) config.backend = SimulationBackend::SerialInPlace;
    World world(config);
    world.reserve_region({0, 0, 96, 96});
    world.set_simulation_region(RectI64{0, 0, 96, 96});
    for (int x = 0; x < 96; ++x) {
        world.set(x, 95, Material::Wall);
        world.set(x, 64, Material::PackedEarth);
    }
    world.set(32, 63, Material::BroadOak);
    world.set(33, 64, Material::NutrientVein);
    world.set(48, 20, Material::Sand);
    std::uint64_t flora = 0, changes = 0;
    for (unsigned tick = 1; tick <= 200; ++tick) {
        const auto stats = world.tick();
        check(stats, serial);
        flora += stats.native_work.botanical_visits;
        changes += stats.moved_cells;
    }
    require(flora != 0 && changes != 0, "active fixture did not exercise botanical and material work");
}
}
int main() {
    try {
        quiet(1); quiet(4); active(1, false); active(4, false); active(1, true);
        std::cout << "NATIVE_WORK_PROFILE PASS checks=" << checks
            << " profile_bytes=" << sizeof(NativeWorkProfile) << '\n';
    } catch (const std::exception& error) {
        std::cerr << "NATIVE_WORK_PROFILE FAIL checks=" << checks << " reason=" << error.what() << '\n';
        return 1;
    }
}
