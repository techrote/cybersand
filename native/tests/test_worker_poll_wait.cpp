// Executes the actual platform implementation, including Windows handle churn.
#include "../../godot/native_extension/worker_poll_wait.hpp"

#include <cstdio>
#include <limits>
#include <vector>

int main() {
    using cybersand::host::precise_delay_usec;
    int checks = 0;
    int failures = 0;
    const auto expect = [&](bool ok, const char* message) {
        ++checks;
        if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
    };
    precise_delay_usec(std::numeric_limits<std::int64_t>::min());
    precise_delay_usec(-1);
    precise_delay_usec(0);
    for (const auto usec : {100, 250, 1'000}) precise_delay_usec(usec);
    const auto short_start = std::chrono::steady_clock::now();
    precise_delay_usec(5'000);
    const auto short_elapsed = std::chrono::duration_cast<std::chrono::microseconds>(
        std::chrono::steady_clock::now() - short_start).count();
    // A generous lower bound distinguishes a timed wait from an accidental
    // no-op. Scheduler delays cannot produce a false failure by running slowly.
    expect(short_elapsed >= 2'000, "positive requests perform a timed wait");
    // Reaching the next statement exercises bounded conversion of a hostile
    // positive input. The caller's execution watchdog detects an unbounded wait.
    precise_delay_usec(std::numeric_limits<std::int64_t>::max());
    expect(true, "nonpositive, short and maximum signed delays return");

    const auto poll = [] { for (int j = 0; j < 4; ++j) precise_delay_usec(100); };
    std::thread warmup(poll);
    warmup.join();
#if defined(_WIN32)
    DWORD before = 0, after = 0;
    expect(GetProcessHandleCount(GetCurrentProcess(), &before) != 0, "initial handle count available");
#endif
    constexpr int kLifetimes = 2'000;
    for (int i = 0; i < kLifetimes; ++i) {
        std::thread worker(poll);
        worker.join();
    }
    std::vector<std::thread> simultaneous;
    for (int i = 0; i < 12; ++i) simultaneous.emplace_back(poll);
    for (auto& worker : simultaneous) worker.join();
#if defined(_WIN32)
    expect(GetProcessHandleCount(GetCurrentProcess(), &after) != 0, "final handle count available");
    expect(after <= before, "repeated and concurrent worker lifetimes leak no handles");
    std::printf("WORKER_POLL_HANDLES lifetimes=%d before=%lu after=%lu\n", kLifetimes,
                static_cast<unsigned long>(before), static_cast<unsigned long>(after));
#endif
    expect(true, "repeated and concurrent workers complete and join");
    std::printf("WORKER_POLL_PLATFORM checks=%d failures=%d lifetimes=%d\n", checks, failures, kLifetimes);
    return failures == 0 ? 0 : 1;
}
