// Separate diagnostic apparatus. Never included by an acceptance build.
#pragma once
#if !defined(__linux__)
#error This observer requires actual Linux process/thread resource clocks.
#endif
#include <array>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <iostream>
#include <stdexcept>
#include <string>
#include <sys/resource.h>
#include <sched.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
#include <vector>

namespace ordinary_cpu_probe {
using Clock = std::chrono::steady_clock;
inline std::uint64_t wall_ns() {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        Clock::now().time_since_epoch()).count());
}
inline std::uint64_t cpu_ns(clockid_t clock) {
    timespec value{};
    if (::clock_gettime(clock, &value) != 0)
        throw std::runtime_error(std::string("diagnostic clock_gettime: ") + std::strerror(errno));
    return static_cast<std::uint64_t>(value.tv_sec) * 1000000000ULL +
        static_cast<std::uint64_t>(value.tv_nsec);
}
struct Snapshot {
    std::uint64_t begin_ns{}, end_ns{}, process_cpu_ns{}, caller_thread_cpu_ns{};
    std::array<std::int64_t, 8> counters{};
};
inline constexpr std::array<const char*, 8> kCounters{
    "process_voluntary_switches", "process_involuntary_switches", "process_minor_faults", "process_major_faults",
    "caller_voluntary_switches", "caller_involuntary_switches", "caller_minor_faults", "caller_major_faults"};
inline Snapshot snapshot() {
    Snapshot result;
    result.begin_ns = wall_ns();
    result.process_cpu_ns = cpu_ns(CLOCK_PROCESS_CPUTIME_ID);
    result.caller_thread_cpu_ns = cpu_ns(CLOCK_THREAD_CPUTIME_ID);
    rusage process{}, thread{};
    if (::getrusage(RUSAGE_SELF, &process) != 0 || ::getrusage(RUSAGE_THREAD, &thread) != 0)
        throw std::runtime_error(std::string("diagnostic getrusage: ") + std::strerror(errno));
    result.counters = {process.ru_nvcsw, process.ru_nivcsw, process.ru_minflt, process.ru_majflt,
                       thread.ru_nvcsw, thread.ru_nivcsw, thread.ru_minflt, thread.ru_majflt};
    result.end_ns = wall_ns();
    return result;
}
struct Sample {
    Snapshot before, after;
    std::uint64_t tick{}, native_ns{}, visited_cells{}, moved_cells{}, active_blocks{}, scheduled_cores{};
    std::uint32_t observed_workers{};
    std::array<std::uint64_t, 4> phase_jobs{};
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    std::array<std::uint64_t, 18> profile{};
    std::array<std::uint64_t, 4> phase_execute_ns{};
#endif
};
inline void validate(const Snapshot& before, const Snapshot& after) {
    if (!(before.begin_ns <= before.end_ns && before.end_ns <= after.begin_ns && after.begin_ns <= after.end_ns) ||
        after.process_cpu_ns < before.process_cpu_ns || after.caller_thread_cpu_ns < before.caller_thread_cpu_ns)
        throw std::runtime_error("diagnostic resource clocks did not advance monotonically");
    for (std::size_t index = 0; index < before.counters.size(); ++index)
        if (before.counters[index] < 0 || after.counters[index] < before.counters[index])
            throw std::runtime_error("diagnostic resource counter regressed");
}
inline Sample observe(const Snapshot& before, const Snapshot& after,
                      const cybersand::TickStats& stats, double native_ms) {
    validate(before, after);
    Sample result;
    result.before = before; result.after = after; result.tick = stats.tick;
    result.native_ns = static_cast<std::uint64_t>(native_ms * 1000000.0 + 0.5);
    result.visited_cells = stats.visited_cells; result.moved_cells = stats.moved_cells;
    result.active_blocks = stats.active_blocks_after; result.scheduled_cores = stats.scheduled_cores;
    result.observed_workers = stats.worker_threads_observed;
    for (std::size_t index = 0; index < result.phase_jobs.size(); ++index)
        result.phase_jobs[index] = stats.phase_jobs[index];
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    result.profile = stats.native_work.values();
    result.phase_execute_ns = stats.native_work.phase_execute_ns;
#endif
    return result;
}
inline std::vector<std::array<Snapshot, 2>> calibration() {
    std::vector<std::array<Snapshot, 2>> result;
    result.reserve(256);
    for (unsigned index = 0; index < 256; ++index) {
        const auto before = snapshot();
        std::atomic_signal_fence(std::memory_order_seq_cst);
        const auto after = snapshot();
        validate(before, after);
        result.push_back({before, after});
    }
    return result;
}
inline void print_snapshot(const Snapshot& value) {
    std::cout << "{\"begin_ns\":" << value.begin_ns << ",\"end_ns\":" << value.end_ns
              << ",\"process_cpu_ns\":" << value.process_cpu_ns
              << ",\"caller_thread_cpu_ns\":" << value.caller_thread_cpu_ns;
    for (std::size_t index = 0; index < value.counters.size(); ++index)
        std::cout << ",\"" << kCounters[index] << "\":" << value.counters[index];
    std::cout << '}';
}
inline void print_interval(const Snapshot& before, const Snapshot& after) {
    std::cout << "\"before\":"; print_snapshot(before);
    std::cout << ",\"after\":"; print_snapshot(after);
    std::cout << ",\"process_cpu_ns\":" << after.process_cpu_ns - before.process_cpu_ns
              << ",\"caller_thread_cpu_ns\":" << after.caller_thread_cpu_ns - before.caller_thread_cpu_ns
              << ",\"bracket_elapsed_ns\":" << after.end_ns - before.begin_ns;
    for (std::size_t index = 0; index < before.counters.size(); ++index)
        std::cout << ",\"" << kCounters[index] << "\":" << after.counters[index] - before.counters[index];
}
inline void print(const std::vector<std::array<Snapshot, 2>>& calibration_rows,
                  const std::vector<Sample>& rows) {
    cpu_set_t allowed;
    CPU_ZERO(&allowed);
    if (::sched_getaffinity(0, sizeof(allowed), &allowed) != 0)
        throw std::runtime_error("diagnostic process affinity unavailable");
    std::cout << "ORDINARY_CPU_DIAGNOSTIC {\"schema\":\"cybersand.material-closure.ordinary-cpu-probe.v1\","
              << "\"production_timing\":false,\"cpu_scope\":\"Resource-clock bracket contains probe calls outside the unchanged native elapsed timer\","
              << "\"worker_wait_time_available\":false,\"process_id\":" << ::getpid()
              << ",\"caller_thread_id\":" << ::syscall(SYS_gettid) << ",\"actual_cpu_affinity\":[";
    bool first_cpu = true;
    for (int cpu = 0; cpu < CPU_SETSIZE; ++cpu) if (CPU_ISSET(cpu, &allowed)) {
        std::cout << (first_cpu ? "" : ",") << cpu; first_cpu = false;
    }
    std::cout << "],\"calibration_before_world_construction\":[";
    for (std::size_t index = 0; index < calibration_rows.size(); ++index) {
        std::cout << (index ? ",{" : "{");
        print_interval(calibration_rows[index][0], calibration_rows[index][1]);
        std::cout << '}';
    }
    std::cout << "],\"rows\":[";
    for (std::size_t index = 0; index < rows.size(); ++index) {
        const auto& row = rows[index];
        std::cout << (index ? ",{" : "{") << "\"tick\":" << row.tick
                  << ",\"native_ns\":" << row.native_ns << ',';
        print_interval(row.before, row.after);
        std::cout << ",\"visited_cells\":" << row.visited_cells << ",\"moved_cells\":" << row.moved_cells
                  << ",\"active_blocks\":" << row.active_blocks << ",\"scheduled_cores\":" << row.scheduled_cores
                  << ",\"observed_workers\":" << row.observed_workers << ",\"phase_jobs\":[";
        for (std::size_t phase = 0; phase < row.phase_jobs.size(); ++phase)
            std::cout << (phase ? "," : "") << row.phase_jobs[phase];
        std::cout << "],\"native_work_profile\":";
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        std::cout << '{';
        for (std::size_t field = 0; field < row.profile.size(); ++field)
            std::cout << (field ? ",\"" : "\"") << cybersand::kNativeWorkProfileColumns[field] << "\":" << row.profile[field];
        std::cout << ",\"phase_execute_ns\":[";
        for (std::size_t phase = 0; phase < row.phase_execute_ns.size(); ++phase)
            std::cout << (phase ? "," : "") << row.phase_execute_ns[phase];
        std::cout << "]}";
#else
        std::cout << "null";
#endif
        std::cout << '}';
    }
    std::cout << "]}\n";
}
} // namespace ordinary_cpu_probe
