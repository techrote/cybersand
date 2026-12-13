// Deterministic failure/lifetime tests of the actual production Windows branch.
// Compile on Linux with -Inative/tests/support/worker_poll_win32. These are API
// contract tests, not evidence of Windows timing or kernel execution.
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <limits>
#include <thread>
#include <vector>

#if defined(_WIN32)
#error This API-stub fixture is Linux-only; run test_worker_poll_wait on Windows.
#endif
// Standard-library headers above use the real host. Only the production wait
// header below takes its Windows branch through the explicit stub include path.
#define _WIN32 1
#include "../../godot/native_extension/worker_poll_wait.hpp"
#undef _WIN32

struct Report {
    bool fail_create = false;
    bool fail_set = false;
    bool fail_wait = false;
    int creates = 0;
    int sets = 0;
    int waits = 0;
    int closes = 0;
    int bad_arguments = 0;
    std::int64_t last_due = 0;
    std::int64_t elapsed_usec = 0;
    bool conversions_exact = true;
};

struct FakeWorkerPollTimer { Report* report; };
thread_local Report* current_report = nullptr;
std::atomic<int> live_handles{0};

HANDLE CreateWaitableTimerExW(void* attributes, const wchar_t* name, DWORD flags, DWORD access) {
    Report& r = *current_report;
    ++r.creates;
    if (attributes != nullptr || name != nullptr || flags != 0x00000002U || access != TIMER_ALL_ACCESS)
        ++r.bad_arguments;
    if (r.fail_create) return nullptr;
    live_handles.fetch_add(1, std::memory_order_relaxed);
    return new FakeWorkerPollTimer{&r};
}

BOOL SetWaitableTimer(HANDLE timer, const LARGE_INTEGER* due, long period,
                     void* callback, void* argument, BOOL resume) {
    Report& r = *timer->report;
    ++r.sets;
    if (&r != current_report || period != 0 || callback != nullptr || argument != nullptr || resume != FALSE)
        ++r.bad_arguments;
    r.last_due = due->QuadPart;
    return !r.fail_set;
}

DWORD WaitForSingleObject(HANDLE timer, DWORD timeout) {
    Report& r = *timer->report;
    ++r.waits;
    if (&r != current_report || timeout != INFINITE) ++r.bad_arguments;
    return r.fail_wait ? WAIT_FAILED : WAIT_OBJECT_0;
}

BOOL CloseHandle(HANDLE timer) {
    ++timer->report->closes;
    live_handles.fetch_sub(1, std::memory_order_relaxed);
    delete timer;
    return 1;
}

int main() {
    using cybersand::host::precise_delay_usec;
    int checks = 0;
    int failures = 0;
    const auto expect = [&](bool ok, const char* message) {
        ++checks;
        if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
    };
    const auto run = [](Report& r, auto action) {
        std::thread thread([&] { current_report = &r; action(r); });
        thread.join();
    };

    Report no_wait;
    run(no_wait, [](Report&) {
        precise_delay_usec(std::numeric_limits<std::int64_t>::min());
        precise_delay_usec(-1);
        precise_delay_usec(0);
    });
    expect(no_wait.creates == 0, "nonpositive calls create no timer and do not wait");

    Report bounds;
    run(bounds, [](Report& r) {
        const std::array<std::int64_t, 7> inputs{1, 100, 250, 999'999, 1'000'000,
                                               1'000'001, std::numeric_limits<std::int64_t>::max()};
        for (const auto usec : inputs) {
            precise_delay_usec(usec);
            r.conversions_exact &= r.last_due == -10 * std::min<std::int64_t>(usec, 1'000'000);
        }
    });
    expect(bounds.conversions_exact, "positive durations clamp before relative 100 ns conversion");
    expect(bounds.creates == 1 && bounds.sets == 7 && bounds.waits == 7 && bounds.closes == 1,
           "one thread reuses one timer and closes it exactly once");
    expect(bounds.bad_arguments == 0, "timer is high resolution, relative, one-shot and non-APC");

    Report create_failure;
    create_failure.fail_create = true;
    run(create_failure, [](Report& r) {
        const auto start = std::chrono::steady_clock::now();
        precise_delay_usec(2'000);
        r.fail_create = false; // Failed creation stays cached for this thread.
        precise_delay_usec(2'000);
        r.elapsed_usec = std::chrono::duration_cast<std::chrono::microseconds>(
            std::chrono::steady_clock::now() - start).count();
    });
    expect(create_failure.creates == 1 && create_failure.sets == 0 && create_failure.waits == 0 &&
           create_failure.closes == 0, "creation failure is remembered without closing a null handle");
    expect(create_failure.elapsed_usec >= 4'000, "creation failure uses the portable timed sleep");

    Report set_failure;
    run(set_failure, [](Report& r) {
        r.fail_set = true;
        const auto start = std::chrono::steady_clock::now();
        precise_delay_usec(2'000);
        r.elapsed_usec = std::chrono::duration_cast<std::chrono::microseconds>(
            std::chrono::steady_clock::now() - start).count();
        r.fail_set = false;
        precise_delay_usec(100);
    });
    expect(set_failure.creates == 1 && set_failure.sets == 2 && set_failure.waits == 1 &&
           set_failure.closes == 1, "arming failure avoids wait and the owned timer remains reusable");
    expect(set_failure.elapsed_usec >= 2'000, "arming failure uses the portable timed sleep");

    Report wait_failure;
    run(wait_failure, [](Report& r) {
        r.fail_wait = true;
        const auto start = std::chrono::steady_clock::now();
        precise_delay_usec(2'000);
        r.elapsed_usec = std::chrono::duration_cast<std::chrono::microseconds>(
            std::chrono::steady_clock::now() - start).count();
        r.fail_wait = false;
        precise_delay_usec(100);
    });
    expect(wait_failure.creates == 1 && wait_failure.sets == 2 && wait_failure.waits == 2 &&
           wait_failure.closes == 1, "wait failure preserves timer ownership and later recovery");
    expect(wait_failure.elapsed_usec >= 2'000, "wait failure uses the portable timed sleep");

    std::array<Report, 12> concurrent;
    std::vector<std::thread> threads;
    for (auto& report : concurrent) {
        threads.emplace_back([&report] {
            current_report = &report;
            for (int i = 0; i < 100; ++i) precise_delay_usec(100);
        });
    }
    for (auto& thread : threads) thread.join();
    for (const auto& r : concurrent) {
        expect(r.creates == 1 && r.sets == 100 && r.waits == 100 && r.closes == 1 &&
               r.bad_arguments == 0, "concurrent callers never share a timer handle");
    }
    expect(live_handles.load(std::memory_order_relaxed) == 0, "all timer handles retire on thread exit");
    std::printf("WORKER_POLL_WIN32_CONTRACT checks=%d failures=%d\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
