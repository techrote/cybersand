#pragma once

// Optional native diagnostic build. All translation units sharing TickStats
// must use the same define. Normal builds contain no fields, timers or counters.
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
#include <array>
#include <cstdint>
#include <string_view>

namespace cybersand {
struct NativeWorkProfile {
    std::uint64_t begin_ns = 0, epoch_clear_ns = 0, events_ns = 0;
    std::uint64_t pressure_ns = 0, wave_ns = 0, gather_ns = 0;
    std::uint64_t prepare_ns = 0, execute_ns = 0, merge_ns = 0, finish_ns = 0;
    // Worker job intervals overlap; their sum is not elapsed tick time or CPU
    // utilization. The coordinator reduces job-local fields after each barrier.
    std::uint64_t job_sum_ns = 0, job_max_ns = 0;
    std::uint64_t scanned_cells = 0, botanical_visits = 0;
    std::uint64_t epoch_clear_cells = 0, epoch_clear_chunks = 0, epoch_skip_chunks = 0;
    std::uint64_t metadata_chunks = 0;
    std::array<std::uint64_t, 4> phase_execute_ns{};

    [[nodiscard]] std::array<std::uint64_t, 18> values() const noexcept {
        return {begin_ns, epoch_clear_ns, events_ns, pressure_ns, wave_ns,
            gather_ns, prepare_ns, execute_ns, merge_ns, finish_ns, job_sum_ns,
            job_max_ns, scanned_cells, botanical_visits, epoch_clear_cells,
            epoch_clear_chunks, epoch_skip_chunks, metadata_chunks};
    }
};
inline constexpr std::array<std::string_view, 18> kNativeWorkProfileColumns{
    "begin_ns", "epoch_clear_ns", "events_ns", "pressure_ns", "wave_ns",
    "gather_ns", "prepare_ns", "execute_ns", "merge_ns", "finish_ns",
    "job_sum_ns", "job_max_ns", "scanned_cells", "botanical_visits",
    "epoch_clear_cells", "epoch_clear_chunks", "epoch_skip_chunks", "metadata_chunks"};
} // namespace cybersand
#endif
