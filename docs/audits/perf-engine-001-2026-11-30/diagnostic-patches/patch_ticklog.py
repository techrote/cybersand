"""PERF-ENGINE-001 scratch diagnostic: per-tick log from CyberNativeCellWorld::simulation_tick.

Patches a copied source tree (argv[1]). When CYBERSAND_TICK_LOG names a file, every
simulation_tick appends: tick, duration_usec, scheduled_cores, phase_jobs x4,
visited, moved, active_chunks_after, workers_observed, worker_threads config,
simulation region (x y w h or -), transient obstacle region width.
Diagnostic only; never a production change.
"""
from pathlib import Path
import sys

root = Path(sys.argv[1])
p = root / "godot/native_extension/cyber_native_cell_world.cpp"
s = p.read_bytes().decode()
old = """    simulation_time_ms_ = std::chrono::duration<double, std::milli>(
                              std::chrono::steady_clock::now() - start)
                              .count();
    return succeeded;
}"""
assert s.count(old) == 1
new = """    simulation_time_ms_ = std::chrono::duration<double, std::milli>(
                              std::chrono::steady_clock::now() - start)
                              .count();
    {
        static std::FILE* log = [] {
            const char* path = std::getenv("CYBERSAND_TICK_LOG");
            return std::fopen(path ? path : "C:/Users/_/AppData/Local/Temp/claude/9d83260a2c78eefd/fe15b3cd-c5a1-407f-a5a0-9eca666932f1/scratchpad/pe/ticklog-live.txt", "a");
        }();
        if (log && succeeded) {
            const auto region = world_->simulation_region();
            std::fprintf(log, "%llu %.0f %llu %llu %llu %llu %llu %llu %llu %llu %u %u %lld %lld %lld %lld\\n",
                (unsigned long long)last_stats_.tick, simulation_time_ms_ * 1000.0,
                (unsigned long long)last_stats_.scheduled_cores,
                (unsigned long long)last_stats_.phase_jobs[0], (unsigned long long)last_stats_.phase_jobs[1],
                (unsigned long long)last_stats_.phase_jobs[2], (unsigned long long)last_stats_.phase_jobs[3],
                (unsigned long long)last_stats_.visited_cells, (unsigned long long)last_stats_.moved_cells,
                (unsigned long long)last_stats_.active_chunks_after, last_stats_.worker_threads_observed,
                world_->config().worker_threads,
                region ? (long long)region->x : -1LL, region ? (long long)region->y : -1LL,
                region ? (long long)region->width : -1LL, region ? (long long)region->height : -1LL);
            std::fflush(log);
        }
    }
    return succeeded;
}"""
s = s.replace(old, new)
if "#include <cstdio>" not in s:
    s = s.replace('#include "cyber_native_cell_world.hpp"\n', '#include "cyber_native_cell_world.hpp"\n#include <cstdio>\n#include <cstdlib>\n', 1)
p.write_bytes(s.encode())
print("patched")
