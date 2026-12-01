#pragma once

// WEB-PERFORMANCE-LAB-001 apparatus. Normal runtime builds do not define this
// macro and acquire neither these clocks nor the extra storage. All translation
// units in a measured executable must use the same definition. Timings are never
// consulted by a material kernel, persisted, or included in a physical hash.
#if defined(CYBERSAND_PERFORMANCE_LAB)

#include <array>
#include <chrono>
#include <cstdint>

namespace cybersand {

inline std::uint64_t performance_lab_now_ns() noexcept {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count());
}

struct PerformanceLabPoolTiming {
    // Cumulative, serialized owner readback after dispatch completion. Elapsed
    // task spans include host preemption. They are NOT sampled CPU utilization.
    std::uint64_t dispatches = 0;
    std::uint64_t tasks = 0;
    std::uint64_t dispatch_ns = 0;
    std::uint64_t owner_wait_ns = 0;
    std::uint64_t task_wall_ns = 0;
    std::uint64_t first_task_delay_ns = 0;
    std::uint64_t completion_tail_ns = 0;
    std::uint64_t reduction_ns = 0;
    std::uint64_t maximum_task_ns = 0;
    std::uint32_t maximum_open_tasks = 0;
    std::uint32_t configured_workers = 0;
};

struct PerformanceLabTickTiming {
    // These stages are disjoint. Whole World::tick includes timer/reduction
    // overhead and is therefore at least their sum up to clock resolution.
    std::uint64_t total_ns = 0;
    std::uint64_t begin_metadata_ns = 0;
    std::uint64_t boundary_events_ns = 0;
    std::uint64_t pressure_ns = 0;
    std::uint64_t wave_ns = 0;
    std::uint64_t active_chunks_ns = 0;
    std::uint64_t gather_cores_ns = 0;
    std::uint64_t prepare_jobs_ns = 0;
    std::uint64_t material_dispatch_ns = 0;
    std::uint64_t merge_jobs_ns = 0;
    std::uint64_t finish_activity_ns = 0;
    std::uint64_t post_tick_ns = 0;
};

}  // namespace cybersand

#endif
