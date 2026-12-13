// Development observer for the unchanged ordinary-material fixture. Its timing
// includes diagnostic counters and is never production admission evidence.
#if !defined(CYBERSAND_NATIVE_WORK_PROFILE)
#error Build every native translation unit with CYBERSAND_NATIVE_WORK_PROFILE
#endif
#define main registered_material_benchmark_main
#include "material_renaissance.cpp"
#undef main

int main(int argc, char** argv) {
    try {
        const auto options = parse(argc, argv);
        WorldConfig config;
        config.worker_threads = static_cast<std::uint32_t>(options.workers);
        config.parallel_job_threshold = 1;
        World world(config);
        fill(world, options);
        const auto setup = tuple_digest(world, options.side);
        for (int tick = 0; tick < options.warmup; ++tick) (void)world.tick();
        const auto first_tick = world.completed_tick_index();
        struct Observation { TickStats stats; std::uint64_t elapsed_ns; };
        std::vector<Observation> observations;
        observations.reserve(static_cast<std::size_t>(options.ticks));
        for (int tick = 0; tick < options.ticks; ++tick) {
            const auto begin = Clock::now();
            const auto stats = world.tick();
            const auto elapsed = static_cast<std::uint64_t>(
                std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now() - begin).count());
            observations.push_back({stats, elapsed});
        }
        if (world.has_failed() || world.completed_tick_index() - first_tick !=
                static_cast<std::uint64_t>(options.ticks))
            throw std::runtime_error("diagnostic did not complete the original interval");
        std::cout << "{\"schema\":\"cybersand.material-closure-004.ordinary-phase.v1\","
                  << "\"production_timing\":false,\"scene\":\"" << options.scene
                  << "\",\"side\":" << options.side << ",\"workers\":" << options.workers
                  << ",\"seed\":" << options.seed << ",\"warmup_ticks\":" << options.warmup
                  << ",\"semantic_ticks\":" << options.ticks << ",\"setup_tuple_digest\":\""
                  << setup << "\",\"final_tuple_digest\":\"" << tuple_digest(world, options.side)
                  << "\",\"rows\":[";
        for (std::size_t i = 0; i < observations.size(); ++i) {
            const auto& row = observations[i];
            const auto& work = row.stats.native_work;
            std::cout << (i ? "," : "") << "{\"tick\":" << row.stats.tick
                      << ",\"elapsed_ns\":" << row.elapsed_ns
                      << ",\"visited_cells\":" << row.stats.visited_cells
                      << ",\"moved_cells\":" << row.stats.moved_cells
                      << ",\"scheduled_cores\":" << row.stats.scheduled_cores
                      << ",\"active_blocks\":" << row.stats.active_blocks_after
                      << ",\"observed_workers\":" << row.stats.worker_threads_observed;
            const auto values = work.values();
            for (std::size_t field = 0; field < values.size(); ++field)
                std::cout << ",\"" << kNativeWorkProfileColumns[field] << "\":" << values[field];
            std::cout << ",\"phase_execute_ns\":[";
            for (std::size_t phase = 0; phase < work.phase_execute_ns.size(); ++phase)
                std::cout << (phase ? "," : "") << work.phase_execute_ns[phase];
            std::cout << "]}";
        }
        std::cout << "]}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "MATERIAL_DISPATCH_PROFILE_FAIL " << error.what() << '\n';
        return 1;
    }
}
