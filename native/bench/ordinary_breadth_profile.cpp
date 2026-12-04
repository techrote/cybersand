// Development-only tick-boundary observer for the unchanged legacy benchmark.
// The original setup, native configuration, loop and output remain included.
#include "cybersand/world.hpp"
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <vector>

namespace {
struct BreadthObservation { cybersand::TickStats stats; std::uint64_t native_ns; };
std::vector<BreadthObservation> breadth_observations;
std::vector<std::uint8_t> breadth_final_state;
bool breadth_capture_failed = false;
}
namespace cybersand {
class ObservedWorld final : public World {
public:
    using World::World;
    TickStats tick() {
        const auto begin = std::chrono::steady_clock::now();
        const auto stats = World::tick();
        const auto elapsed = std::chrono::duration_cast<std::chrono::nanoseconds>(
            std::chrono::steady_clock::now() - begin).count();
        breadth_observations.push_back({stats, static_cast<std::uint64_t>(elapsed)});
        return stats;
    }
    ~ObservedWorld() noexcept {
        // The original benchmark has already stopped its aggregate stopwatch.
        try { breadth_final_state = save_physical_state(); }
        catch (...) { breadth_capture_failed = true; }
    }
};
}
#define World ObservedWorld
#define main original_breadth_benchmark_main
#include "benchmark.cpp"
#undef main
#undef World

int main(int argc, char** argv) {
    if (argc != 10) return 2;
    const std::filesystem::path output(argv[9]);
    if (std::filesystem::exists(output)) return 2;
    std::filesystem::create_directories(output);
    breadth_observations.reserve(1024);
    const auto status = original_breadth_benchmark_main(argc, argv);
    if (status || breadth_capture_failed || breadth_final_state.empty()) return status ? status : 3;
    std::ofstream trace(output / "trace.csv");
    trace << "tick,native_ns,visited,moved,cores,active_chunks_before,active_blocks_after,observed_workers,phase0,phase1,phase2,phase3\n";
    for (const auto& row : breadth_observations) {
        const auto& stats = row.stats;
        trace << stats.tick << ',' << row.native_ns << ',' << stats.visited_cells << ','
              << stats.moved_cells << ',' << stats.scheduled_cores << ',' << stats.active_chunks_before
              << ',' << stats.active_blocks_after << ',' << stats.worker_threads_observed;
        for (auto count : stats.phase_jobs) trace << ',' << count;
        trace << '\n';
    }
    std::ofstream state(output / "final.cyps", std::ios::binary);
    state.write(reinterpret_cast<const char*>(breadth_final_state.data()),
                static_cast<std::streamsize>(breadth_final_state.size()));
    return trace && state ? 0 : 4;
}
