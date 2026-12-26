// PERF-ENGINE-001B: Windows sleep-granularity probe (no machine-wide changes).
// Reports the current global timer resolution (NtQueryTimerResolution) and the
// wall duration of Sleep(1) / Sleep(0) and of a high-resolution waitable timer
// (CREATE_WAITABLE_TIMER_HIGH_RESOLUTION) waiting 250 us, as OS.delay_usec(250)
// would request. Optional arg "period" brackets the run with timeBeginPeriod(1)
// for this process only (released on exit).
// Build: x86_64-w64-mingw32-g++ -O2 -static sleep_probe.cpp -lwinmm -o sleep_probe.exe
#include <windows.h>
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <vector>

extern "C" LONG NTAPI NtQueryTimerResolution(PULONG, PULONG, PULONG);

static void report(const char* name, std::vector<double>& v) {
    std::sort(v.begin(), v.end());
    std::printf("%-26s p50 %7.3f p95 %7.3f max %7.3f ms\n", name, v[v.size() / 2], v[v.size() * 95 / 100], v.back());
}

int main(int argc, char** argv) {
    const bool period = argc > 1 && !std::strcmp(argv[1], "period");
    if (period) timeBeginPeriod(1);
    ULONG lo = 0, hi = 0, cur = 0;
    using F = LONG(NTAPI*)(PULONG, PULONG, PULONG);
    auto q = reinterpret_cast<F>(GetProcAddress(GetModuleHandleA("ntdll.dll"), "NtQueryTimerResolution"));
    if (q) q(&lo, &hi, &cur);
    std::printf("timer resolution (100ns units): coarsest %lu finest %lu current %lu (%.3f ms)%s\n", lo, hi, cur,
                cur / 10000.0, period ? " [timeBeginPeriod(1) held]" : "");
    using C = std::chrono::steady_clock;
    const auto measure = [&](auto wait) {
        std::vector<double> v;
        for (int i = 0; i < 200; ++i) {
            const auto a = C::now();
            wait();
            v.push_back(std::chrono::duration<double, std::milli>(C::now() - a).count());
        }
        return v;
    };
    auto s1 = measure([] { Sleep(1); });
    report("Sleep(1)", s1);
    HANDLE t = CreateWaitableTimerExW(nullptr, nullptr, 0x00000002 /*HIGH_RESOLUTION*/, TIMER_ALL_ACCESS);
    if (t) {
        auto w = measure([&] {
            LARGE_INTEGER due; due.QuadPart = -2500;  // 250 us relative
            SetWaitableTimer(t, &due, 0, nullptr, nullptr, FALSE);
            WaitForSingleObject(t, INFINITE);
        });
        report("high-res timer 250us", w);
        CloseHandle(t);
    } else {
        std::printf("high-res waitable timer unavailable\n");
    }
    if (period) timeEndPeriod(1);
    return 0;
}
