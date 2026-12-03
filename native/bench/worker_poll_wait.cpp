// Bounded CPU/wakeup measurement of the same helper used by the desktop owner.
// Usage: worker_poll_wait <sleep|precise> <poll-usec> <seconds> [work-usec]
//        worker_poll_wait churn <lifetimes:1..10000>
// work-usec adds synthetic active work between polls; it is not an application
// benchmark. No machine/process timer-resolution policy is changed.
#include "../../godot/native_extension/worker_poll_wait.hpp"

#include <charconv>
#include <cstdio>
#include <ctime>
#include <string_view>

namespace {
bool parse_bounded(const char* text, std::int64_t minimum, std::int64_t maximum,
                   std::int64_t& value) {
    const std::string_view input(text);
    const auto result = std::from_chars(input.data(), input.data() + input.size(), value);
    return result.ec == std::errc{} && result.ptr == input.data() + input.size() &&
           value >= minimum && value <= maximum;
}

struct CpuSample {
    std::uint64_t ticks = 0;
    std::uint64_t ticks_per_second = 0;
    bool valid = false;
};

CpuSample process_cpu() {
#if defined(_WIN32)
    FILETIME creation_time, exit_time, kernel_time, user_time;
    if (!GetProcessTimes(GetCurrentProcess(), &creation_time, &exit_time, &kernel_time, &user_time)) return {};
    const auto ticks = [](FILETIME value) {
        return (static_cast<std::uint64_t>(value.dwHighDateTime) << 32U) |
                static_cast<std::uint64_t>(value.dwLowDateTime);
    };
    return {ticks(kernel_time) + ticks(user_time), 10'000'000, true};
#else
    const auto ticks = std::clock();
    return ticks == static_cast<std::clock_t>(-1) ? CpuSample{} :
           CpuSample{static_cast<std::uint64_t>(ticks), static_cast<std::uint64_t>(CLOCKS_PER_SEC), true};
#endif
}

bool print_timing(CpuSample before, CpuSample after, std::chrono::steady_clock::duration wall) {
    if (!before.valid || !after.valid || before.ticks_per_second != after.ticks_per_second ||
        after.ticks < before.ticks) return false;
    const auto nanos = std::chrono::duration_cast<std::chrono::nanoseconds>(wall).count();
    const auto elapsed = static_cast<double>(nanos) / 1e9;
    const auto cpu_seconds = static_cast<double>(after.ticks - before.ticks) /
                             static_cast<double>(before.ticks_per_second);
    std::printf("\"wall_nanoseconds\":%lld,\"seconds\":%.9f,"
                "\"process_cpu_ticks_before\":%llu,\"process_cpu_ticks_after\":%llu,"
                "\"cpu_ticks_per_second\":%llu,\"process_cpu_seconds\":%.9f,"
                "\"cpu_percent_of_core\":%.6f",
                static_cast<long long>(nanos), elapsed, static_cast<unsigned long long>(before.ticks),
                static_cast<unsigned long long>(after.ticks),
                static_cast<unsigned long long>(before.ticks_per_second), cpu_seconds,
                100 * cpu_seconds / elapsed);
    return true;
}

void print_timer_availability() {
#if defined(_WIN32)
    cybersand::host::detail::WorkerPollTimer timer;
    std::printf(",\"high_resolution_timer_available\":%s", timer.wait(100) ? "true" : "false");
#else
    std::printf(",\"high_resolution_timer_available\":null");
#endif
}

int churn(std::int64_t count) {
    const auto poll = [] {
        for (int i = 0; i < 4; ++i) cybersand::host::precise_delay_usec(100);
    };
    std::thread warmup(poll);
    warmup.join();
#if defined(_WIN32)
    DWORD handles_before = 0, handles_after = 0;
    if (!GetProcessHandleCount(GetCurrentProcess(), &handles_before)) return 1;
#endif
    const auto cpu_before = process_cpu();
    const auto start = std::chrono::steady_clock::now();
    for (std::int64_t i = 0; i < count; ++i) {
        std::thread worker(poll);
        worker.join();
    }
    const auto wall = std::chrono::steady_clock::now() - start;
    const auto cpu_after = process_cpu();
    bool handle_check_passed = true;
#if defined(_WIN32)
    if (!GetProcessHandleCount(GetCurrentProcess(), &handles_after)) return 1;
    handle_check_passed = handles_after <= handles_before;
#endif
    std::printf("{\"mode\":\"churn\",\"lifetimes\":%lld,", static_cast<long long>(count));
    if (!print_timing(cpu_before, cpu_after, wall)) return 1;
#if defined(_WIN32)
    std::printf(",\"handles_before\":%lu,\"handles_after\":%lu,\"handle_check_passed\":%s",
                static_cast<unsigned long>(handles_before), static_cast<unsigned long>(handles_after),
                handle_check_passed ? "true" : "false");
#else
    std::printf(",\"handles_before\":null,\"handles_after\":null,\"handle_check_passed\":null");
#endif
    print_timer_availability();
    std::printf("}\n");
    return handle_check_passed ? 0 : 1;
}
}  // namespace

int main(int argc, char** argv) {
    std::int64_t usec = 0, seconds = 0, work_usec = 0;
    if (argc == 3 && std::string_view(argv[1]) == "churn" &&
        parse_bounded(argv[2], 1, 10'000, usec)) return churn(usec);
    if ((argc != 4 && argc != 5) ||
        (std::string_view(argv[1]) != "sleep" && std::string_view(argv[1]) != "precise") ||
        !parse_bounded(argv[2], 1, 1'000'000, usec) ||
        !parse_bounded(argv[3], 1, 60, seconds) ||
        (argc == 5 && !parse_bounded(argv[4], 0, 1'000'000, work_usec))) {
        std::fprintf(stderr, "usage: worker_poll_wait <sleep|precise> <poll-usec:1..1000000> "
                             "<seconds:1..60> [work-usec:0..1000000]\n"
                             "       worker_poll_wait churn <lifetimes:1..10000>\n");
        return 2;
    }
    const bool precise = std::string_view(argv[1]) == "precise";
    std::uint64_t wakeups = 0;
    const auto cpu_before = process_cpu();
    const auto start = std::chrono::steady_clock::now();
    std::thread poller([&] {
        const auto end = start + std::chrono::seconds(seconds);
        while (std::chrono::steady_clock::now() < end) {
            if (precise) cybersand::host::precise_delay_usec(usec);
            else std::this_thread::sleep_for(std::chrono::microseconds(usec));
            ++wakeups;
            if (work_usec > 0) {
                const auto work_end = std::chrono::steady_clock::now() +
                                      std::chrono::microseconds(work_usec);
                while (std::chrono::steady_clock::now() < work_end) {}
            }
        }
    });
    poller.join();
    const auto wall = std::chrono::steady_clock::now() - start;
    const double elapsed = std::chrono::duration<double>(wall).count();
    const auto cpu_after = process_cpu();
    if (wakeups == 0) return 1;
    std::printf("{\"mode\":\"%s\",\"poll_usec\":%lld,\"synthetic_work_usec\":%lld,"
                "\"wakeups\":%llu,\"wakeups_per_second\":%.3f,\"mean_iteration_usec\":%.3f,",
                precise ? "precise" : "sleep", static_cast<long long>(usec),
                static_cast<long long>(work_usec), static_cast<unsigned long long>(wakeups),
                static_cast<double>(wakeups) / elapsed, elapsed * 1e6 / static_cast<double>(wakeups));
    if (!print_timing(cpu_before, cpu_after, wall)) return 1;
    print_timer_availability();
    std::printf("}\n");
    return 0;
}
