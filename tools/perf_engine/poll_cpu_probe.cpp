// PERF-ENGINE-001E: CPU cost and handle lifetime of the L1 worker poll wait (Windows).
// Reproduces the lockstep worker's idle poll loop natively, comparing:
//   sleep   std::this_thread::sleep_for(usec)  (what OS.delay_usec does: Sleep(ms))
//   l1      the L1 standalone wait: thread_local RAII high-resolution waitable timer
// For each, a thread polls for <seconds> and the probe reports wakeups per second,
// mean wait, and process CPU (user+kernel) as a percentage of one core, measured
// with GetProcessTimes around the run (the main thread blocks in join).
// "churn N" creates and joins N short-lived threads that each perform L1 waits,
// reporting the process handle count before and after (RAII CloseHandle check).
// Machine-wide state is never changed (no timeBeginPeriod).
// Build: x86_64-w64-mingw32-g++ -std=c++20 -O2 -static poll_cpu_probe.cpp -o poll_cpu_probe.exe
// Usage: poll_cpu_probe <sleep|l1> <usec> <seconds> | poll_cpu_probe churn <threads>
#include <windows.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <thread>

namespace {
struct PreciseWaitTimer {
    HANDLE handle = nullptr;
    PreciseWaitTimer() noexcept
        : handle(CreateWaitableTimerExW(nullptr, nullptr, 0x00000002U, TIMER_ALL_ACCESS)) {}
    ~PreciseWaitTimer() { if (handle != nullptr) CloseHandle(handle); }
    PreciseWaitTimer(const PreciseWaitTimer&) = delete;
    PreciseWaitTimer& operator=(const PreciseWaitTimer&) = delete;
};

// Identical to CyberNativeCellWorld::precise_delay_usec in patch_lockstep_l1_standalone.py.
void precise_delay_usec(long long usec) {
    if (usec <= 0) return;
    usec = std::min<long long>(usec, 1000000);
    thread_local PreciseWaitTimer timer;
    if (timer.handle != nullptr) {
        LARGE_INTEGER due;
        due.QuadPart = -static_cast<LONGLONG>(usec) * 10;
        if (SetWaitableTimer(timer.handle, &due, 0, nullptr, nullptr, FALSE) &&
            WaitForSingleObject(timer.handle, INFINITE) == WAIT_OBJECT_0)
            return;
    }
    std::this_thread::sleep_for(std::chrono::microseconds(usec));
}

double process_cpu_seconds() {
    FILETIME c, e, k, u;
    GetProcessTimes(GetCurrentProcess(), &c, &e, &k, &u);
    const auto v = [](FILETIME f) { return (static_cast<unsigned long long>(f.dwHighDateTime) << 32 | f.dwLowDateTime) / 1e7; };
    return v(k) + v(u);
}
}  // namespace

int main(int argc, char** argv) {
    if (argc >= 3 && !std::strcmp(argv[1], "churn")) {
        const int n = std::atoi(argv[2]);
        DWORD before = 0, after = 0;
        GetProcessHandleCount(GetCurrentProcess(), &before);
        for (int i = 0; i < n; ++i) {
            std::thread t([] { for (int k = 0; k < 4; ++k) precise_delay_usec(100); });
            t.join();
        }
        GetProcessHandleCount(GetCurrentProcess(), &after);
        std::printf("{\"mode\":\"churn\",\"threads\":%d,\"handles_before\":%lu,\"handles_after\":%lu}\n", n, before, after);
        return after > before + 4 ? 1 : 0;
    }
    if (argc < 4) { std::fprintf(stderr, "usage: poll_cpu_probe <sleep|l1> <usec> <seconds> | churn <threads>\n"); return 2; }
    const bool l1 = !std::strcmp(argv[1], "l1");
    const long long usec = std::atoll(argv[2]);
    const double seconds = std::atof(argv[3]);
    std::atomic<long long> wakeups{0};
    const double cpu0 = process_cpu_seconds();
    const auto t0 = std::chrono::steady_clock::now();
    std::thread poller([&] {
        const auto end = t0 + std::chrono::duration<double>(seconds);
        while (std::chrono::steady_clock::now() < end) {
            if (l1) precise_delay_usec(usec);
            else std::this_thread::sleep_for(std::chrono::microseconds(usec));
            wakeups.fetch_add(1, std::memory_order_relaxed);
        }
    });
    poller.join();
    const double wall = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    const double cpu = process_cpu_seconds() - cpu0;
    std::printf("{\"mode\":\"%s\",\"usec\":%lld,\"seconds\":%.2f,\"wakeups_per_s\":%.0f,\"mean_wait_us\":%.1f,\"cpu_percent_of_core\":%.3f}\n",
                l1 ? "l1" : "sleep", usec, wall, wakeups.load() / wall, wall * 1e6 / std::max<long long>(1, wakeups.load()), 100.0 * cpu / wall);
    return 0;
}
