// Independently exercise the UNSELECTED signal's real Windows source branch
// through API stubs on Linux. This does not observe Windows kernel/timer timing.
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <limits>
#include <memory>
#include <mutex>
#include <system_error>
#include <thread>
#include <vector>

#if defined(_WIN32)
#error This API-stub control is Linux-only.
#endif
#define _WIN32 1
#include "scheduler_deadline_wait.hpp"
#undef _WIN32

struct Report {
    bool fail_event_create = false;
    bool fail_timer_create = false;
    bool fail_timer_set = false;
    bool fail_event_set = false;
    bool fail_multiple_wait = false;
    bool emulate_elapsed_wait = false;
    int event_creates = 0;
    int timer_creates = 0;
    int event_sets = 0;
    int primary_timer_sets = 0;
    int fallback_timer_sets = 0;
    int single_waits = 0;
    int multiple_waits = 0;
    int cancels = 0;
    int closes = 0;
    int bad_arguments = 0;
    std::int64_t primary_due = 0;
    std::int64_t fallback_due = 0;
    std::vector<std::int64_t> primary_requests;
    std::vector<std::int64_t> helper_requests;
    std::function<void()> during_wait;
};
struct QualificationWaitHandle {
    Report* report;
    bool event;
    bool primary;
    bool signaled = false;
};
thread_local Report* current_report = nullptr;
thread_local DWORD last_error = 0;
std::atomic<int> live_handles{0};

HANDLE CreateEventW(void* attributes, BOOL manual, BOOL initial, const wchar_t* name) {
    auto& r = *current_report;
    ++r.event_creates;
    if (attributes != nullptr || manual != FALSE || initial != FALSE || name != nullptr) ++r.bad_arguments;
    if (r.fail_event_create) { last_error = 5; return nullptr; }
    live_handles.fetch_add(1);
    return new QualificationWaitHandle{&r, true, false};
}
BOOL SetEvent(HANDLE event) {
    auto& r = *event->report;
    ++r.event_sets;
    if (!event->event) ++r.bad_arguments;
    if (r.fail_event_set) { last_error = 6; return 0; }
    event->signaled = true;
    return 1;
}
DWORD GetLastError() { return last_error; }
HANDLE CreateWaitableTimerExW(void* attributes, const wchar_t* name, DWORD flags, DWORD access) {
    auto& r = *current_report;
    ++r.timer_creates;
    if (attributes != nullptr || name != nullptr || flags != 2 || access != TIMER_ALL_ACCESS) ++r.bad_arguments;
    const bool primary = r.timer_creates == 1;
    if (primary && r.fail_timer_create) { last_error = 50; return nullptr; }
    live_handles.fetch_add(1);
    return new QualificationWaitHandle{&r, false, primary};
}
BOOL SetWaitableTimer(HANDLE timer, const LARGE_INTEGER* due, long period, void* callback, void* argument, BOOL resume) {
    auto& r = *timer->report;
    if (timer->event || period != 0 || callback != nullptr || argument != nullptr || resume != FALSE) ++r.bad_arguments;
    if (timer->primary) { ++r.primary_timer_sets; r.primary_due = due->QuadPart; r.primary_requests.push_back(-due->QuadPart/10); }
    else { ++r.fallback_timer_sets; r.fallback_due = due->QuadPart; r.helper_requests.push_back(-due->QuadPart/10); }
    if (timer->primary && r.fail_timer_set) { last_error = 87; return 0; }
    return 1;
}
DWORD WaitForSingleObject(HANDLE timer, DWORD timeout) {
    auto& r = *timer->report;
    ++r.single_waits;
    if (timer->event || timer->primary || timeout != INFINITE) ++r.bad_arguments;
    if (r.during_wait) r.during_wait();
    if (r.emulate_elapsed_wait) std::this_thread::sleep_for(std::chrono::microseconds(-r.fallback_due/10));
    return WAIT_OBJECT_0;
}
DWORD WaitForMultipleObjects(DWORD count, const HANDLE* handles, BOOL all, DWORD timeout) {
    auto& r = *current_report;
    ++r.multiple_waits;
    if (count != 2 || !handles[0]->event || handles[1]->event || !handles[1]->primary ||
        all != FALSE || timeout != INFINITE || handles[0]->report != &r || handles[1]->report != &r) ++r.bad_arguments;
    if (r.during_wait) r.during_wait();
    if (r.fail_multiple_wait) { last_error = 6; return WAIT_FAILED; }
    if (handles[0]->signaled) { handles[0]->signaled = false; return WAIT_OBJECT_0; }
    if (r.emulate_elapsed_wait) std::this_thread::sleep_for(std::chrono::microseconds(-r.primary_due/10));
    return WAIT_OBJECT_0 + 1;
}
BOOL CancelWaitableTimer(HANDLE timer) {
    auto& r = *timer->report;
    ++r.cancels;
    if (timer->event || !timer->primary) ++r.bad_arguments;
    return 1;
}
BOOL CloseHandle(HANDLE handle) {
    ++handle->report->closes;
    live_handles.fetch_sub(1);
    delete handle;
    return 1;
}

int main() {
    using Signal = cybersand::host::experiment::WorkerDeadlineSignal;
    using Result = Signal::Result;
    using Counter = Signal::Counter;
    int checks = 0, failures = 0;
    const auto expect = [&](bool ok, const char* message) {
        ++checks;
        if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
    };
    const auto run = [](Report& report, auto body) {
        std::thread owner([&] { current_report = &report; body(report); });
        owner.join(); // Includes the original helper's TLS timer destruction.
    };
    Report normal;
    run(normal, [&](Report& r) {
        Signal signal;
        expect(signal.deadline_wait_available(), "both resources make deadline waiting available");
        expect(signal.wait_usec(0, signal.sequence()) == Result::deadline && r.primary_timer_sets == 0,
               "expired deadline arms no timer");
        for (auto usec : {std::int64_t{1}, std::int64_t{250}, std::numeric_limits<std::int64_t>::max()}) {
            expect(signal.wait_usec(usec, signal.sequence()) == Result::deadline,
                   "timer completion returns deadline");
            expect(r.primary_due == -10 * std::min<std::int64_t>(usec, 1'000'000),
                   "relative conversion follows clamp before multiplication");
        }
        expect(r.cancels == 0, "expired one-shot timer needs no per-wait cancellation");
        const auto stats = signal.statistics();
        expect(stats.get(Counter::calls) == 4 && stats.get(Counter::completed_calls) == 4 &&
               stats.get(Counter::returned_deadline) == 4 && stats.get(Counter::arm_calls) == 3 &&
               stats.get(Counter::wait_multiple_calls) == 3 && stats.get(Counter::fallback_calls) == 0,
               "quiescent success counters match independent API observations");
        expect(stats.get(Counter::timer_requested_flags) == 2 && stats.get(Counter::event_create_calls) == 1 &&
               stats.get(Counter::timer_create_calls) == 1 && stats.get(Counter::event_create_failures) == 0 &&
               stats.get(Counter::timer_create_failures) == 0,
               "actual resource creation outcomes are preserved in terminal counters");
    });
    expect(normal.closes == 2 && normal.cancels == 1 && normal.bad_arguments == 0,
           "join retires exact event/timer resources and destructor cancels only its timer");

    Report retained;
    run(retained, [&](Report& r) {
        Signal signal;
        const auto prior = signal.sequence();
        signal.notify();
        expect(signal.wait_usec(1'000'000, prior) == Result::notification && r.multiple_waits == 0,
               "notification before wait remains in sequence without arming");
        expect(signal.wait_usec(250, signal.sequence()) == Result::spurious,
               "retained old auto-reset event is merely a spurious wake after predicate recheck");
        expect(r.cancels == 1, "old event return cancels only the newly armed timer");
        expect(signal.wait_usec(250, signal.sequence()) == Result::deadline,
               "consumed old event cannot create a repeated immediate wake");
    });
    expect(retained.closes == 2 && retained.bad_arguments == 0, "retained-event lifetime closes exactly once");

    Report during;
    run(during, [&](Report& r) {
        Signal signal;
        r.during_wait = [&] { signal.notify(); };
        expect(signal.wait_usec(1'000'000, signal.sequence()) == Result::notification,
               "notify between timer arm and wait return is not lost");
        r.during_wait = {};
        expect(r.cancels == 1, "notification cancels pending deadline timer");
    });

    Report failure_with_notification;
    failure_with_notification.fail_multiple_wait = true;
    run(failure_with_notification, [&](Report& r) {
        Signal signal;
        r.during_wait = [&] { signal.notify(); };
        expect(signal.wait_usec(1000, signal.sequence()) == Result::notification,
               "a concurrent notification still authorizes predicate recheck after API wait failure");
        r.during_wait = {};
        const auto stats = signal.statistics();
        expect(stats.get(Counter::wait_multiple_failures) == 1 && stats.get(Counter::last_wait_error) == 6 &&
               stats.get(Counter::last_wait_result) == WAIT_FAILED && stats.get(Counter::returned_notification) == 1 &&
               stats.get(Counter::fallback_calls) == 0,
               "notification return cannot conceal the observed API failure in diagnostic counters");
    });

    Report notification_failure_during_wait;
    notification_failure_during_wait.fail_event_set = true;
    run(notification_failure_during_wait, [&](Report& r) {
        Signal signal;
        r.during_wait = [&] { signal.notify(); };
        expect(signal.wait_usec(1000, signal.sequence()) == Result::notification,
               "failed event delivery still retains changed sequence when the armed timer returns");
        r.during_wait = {};
        auto stats = signal.statistics();
        expect(stats.get(Counter::event_set_failures) == 1 && stats.get(Counter::last_wait_result) == WAIT_OBJECT_0 + 1 &&
               stats.get(Counter::returned_notification) == 1 && stats.get(Counter::fallback_calls) == 0,
               "armed timer result and failed event delivery remain independently observable");
        expect(signal.wait_usec(1000, signal.sequence()) == Result::fallback_poll,
               "failed event delivery selects bounded fallback for the following wait");
    });

    for (int fault = 0; fault < 5; ++fault) {
        Report failure;
        failure.fail_event_create = fault == 0;
        failure.fail_timer_create = fault == 1;
        failure.fail_timer_set = fault == 2;
        failure.fail_multiple_wait = fault == 3;
        failure.fail_event_set = fault == 4;
        run(failure, [&](Report& r) {
            Signal signal;
            if (fault == 0) expect(signal.event_create_error() == 5, "event creation error retained");
            if (fault == 1) expect(signal.timer_create_error() == 50, "timer creation error retained");
            if (fault == 4) signal.notify();
            expect(signal.wait_usec(1'000'000, signal.sequence()) == Result::fallback_poll,
                   "resource, arm, wait or notification failure returns bounded fallback poll");
            expect(r.fallback_due == -2500 && r.single_waits == 1,
                   "fallback uses unchanged helper for no more than250 requested microseconds");
            const auto stats = signal.statistics();
            expect(stats.get(Counter::calls) == 1 && stats.get(Counter::completed_calls) == 1 &&
                   stats.get(Counter::returned_fallback) == 1 && stats.get(Counter::fallback_calls) == 1 &&
                   stats.get(Counter::fallback_requested_total_usec) == 250,
                   "failure return and bounded fallback counters match actual stub calls");
            const std::uint64_t expected_reason[] = {1, 2, 4, 5, 3};
            expect(stats.get(Counter::last_fallback_reason) == expected_reason[fault],
                   "fallback reason identifies the exact refused boundary");
            if (fault == 0) expect(stats.get(Counter::event_create_failures) == 1 && stats.get(Counter::event_create_error) == 5,
                                   "event refusal count/error agree with the injected failure");
            if (fault == 1) expect(stats.get(Counter::timer_create_failures) == 1 && stats.get(Counter::timer_create_error) == 50,
                                   "timer refusal count/error agree with the injected failure");
            if (fault == 2) expect(stats.get(Counter::arm_failures) == 1 && stats.get(Counter::last_arm_error) == 87,
                                   "arm refusal count/error agree with the injected failure");
            if (fault == 3) expect(stats.get(Counter::wait_multiple_failures) == 1 && stats.get(Counter::last_wait_error) == 6 &&
                                   stats.get(Counter::last_wait_result) == WAIT_FAILED && stats.get(Counter::cancel_calls) == 1,
                                   "wait refusal count/status/error and cancellation agree with the injected failure");
            if (fault == 4) expect(stats.get(Counter::event_set_failures) == 1 && stats.get(Counter::last_event_set_error) == 6,
                                   "notification refusal count/error agree with the injected failure");
            if (fault < 2 || fault == 4)
                expect(!signal.deadline_wait_available(), "unusable persistent resource reports unavailable");
            if (fault != 3) expect(r.multiple_waits == 0, "no API wait entered without viable resources/arm");
            r.fail_event_set = false;
            const auto before = signal.sequence();
            signal.notify();
            expect(signal.wait_usec(1'000'000, before) == Result::notification,
                   "notification sequence remains authoritative even after resource failure");
        });
        const int expected_handles = (fault == 0 || fault == 1) ? 2 : 3;
        expect(failure.closes == expected_handles && failure.bad_arguments == 0,
               "failed path closes only successfully acquired prototype and fallback resources");
    }

    // Clock advancement here is deliberately emulated on Linux. It enables
    // source-branch/lifetime tests of the native loop, never Windows timing.
    for (bool retained_poll : {false, true}) {
        const auto wait = [retained_poll](Signal& signal, std::int64_t usec, std::uint64_t sequence,
                                         std::int64_t slice = 250, bool clip = false) {
            return retained_poll ? signal.wait_until_poll_usec(usec, sequence, slice, clip)
                                 : signal.wait_until_usec(usec, sequence, slice, clip);
        };
        Report early;
        run(early, [&](Report& r) {
            Signal signal;
            const auto sequence = signal.sequence();
            const auto past = std::chrono::steady_clock::now()-std::chrono::milliseconds(1);
            const auto result = retained_poll ? signal.wait_until_poll(past, sequence) : signal.wait_until(past, sequence);
            expect(result == Result::deadline && wait(signal, 0, sequence) == Result::deadline,
                   "inner expired and zero native budgets enter no Windows wait");
            signal.notify();
            expect(wait(signal, 1000, sequence) == Result::notification && signal.statistics().get(Counter::calls) == 0 &&
                   r.multiple_waits == 0 && r.single_waits == 0,
                   "inner pre-entry signal returns without fabricated API calls");
        });
        expect(early.closes == 2 && early.bad_arguments == 0, "early inner return retires only owned event/timer resources");

        Report sliced;
        sliced.emulate_elapsed_wait = true;
        run(sliced, [&](Report& r) {
            Signal signal;
            expect(wait(signal, 5000, signal.sequence()) == Result::deadline, "native inner path completes at its bounded deadline");
            const auto stats = signal.statistics();
            const auto calls = stats.get(Counter::calls);
            expect(calls > 0 && stats.get(Counter::completed_calls) == calls &&
                   stats.get(Counter::requested_total_usec) == calls*250 && !stats.wait_active,
                   "inner terminal count and exact250us requested total match");
            const auto& requests = retained_poll ? r.helper_requests : r.primary_requests;
            expect(requests.size() == calls && std::all_of(requests.begin(), requests.end(), [](auto usec) { return usec == 250; }),
                   "every actual Windows timer arm retains the exact250us slice");
            expect(retained_poll ? (r.single_waits == static_cast<int>(calls) && r.multiple_waits == 0 &&
                                    stats.get(Counter::retained_poll_calls) == calls && stats.get(Counter::arm_calls) == 0)
                                 : (r.multiple_waits == static_cast<int>(calls) && r.single_waits == 0 &&
                                    stats.get(Counter::retained_poll_calls) == 0 && stats.get(Counter::arm_calls) == calls),
                   "retained WaitSingle and event WaitMultiple ablations remain distinct actual source paths");
        });
        expect(sliced.closes == (retained_poll ? 3 : 2) && sliced.bad_arguments == 0,
               "inner owner join includes genuine helper TLS destruction when applicable");

        Report clipped;
        clipped.emulate_elapsed_wait = true;
        run(clipped, [&](Report& r) {
            Signal signal;
            expect(wait(signal, 5000, signal.sequence(), 50'000, true) == Result::deadline,
                   "explicit clipped native slice completes its original deadline");
            const auto& requests = retained_poll ? r.helper_requests : r.primary_requests;
            expect(!requests.empty() && std::all_of(requests.begin(), requests.end(), [](auto usec) { return usec > 0 && usec <= 5000; }),
                   "clipped-final Windows due times preserve bounded ceil-rounded remainder");
        });

        Report notification;
        notification.emulate_elapsed_wait = true;
        run(notification, [&](Report& r) {
            Signal signal;
            r.during_wait = [&] { signal.notify(); };
            expect(wait(signal, 1'000'000, signal.sequence()) == Result::notification,
                   "notification during either inner API path returns to external owner predicate");
            r.during_wait = {};
            const auto stats = signal.statistics();
            expect(stats.get(Counter::calls) == 1 && stats.get(Counter::returned_notification) == 1 && !stats.wait_active,
                   "one notification cannot spin internally or retain the outer owner claim");
        });
    }

    Report inner_spurious;
    run(inner_spurious, [&](Report& r) {
        Signal signal;
        signal.notify();
        expect(signal.wait_until_usec(1'000'000, signal.sequence()) == Result::spurious && r.multiple_waits == 1,
               "stale auto-reset event exits the inner loop after one spurious return");
        expect(signal.statistics().get(Counter::calls) == 1 && !signal.statistics().wait_active,
               "spurious inner return does not internally spin or authorize native work");
    });
    for (int fault = 0; fault < 5; ++fault) {
        Report failure;
        failure.fail_event_create = fault == 0;
        failure.fail_timer_create = fault == 1;
        failure.fail_timer_set = fault == 2;
        failure.fail_multiple_wait = fault == 3;
        failure.fail_event_set = fault == 4;
        run(failure, [&](Report& r) {
            Signal signal;
            if (fault == 4) signal.notify();
            expect(signal.wait_until_usec(1'000'000, signal.sequence()) == Result::fallback_poll,
                   "inner event path returns immediately after one fallback result");
            const auto stats = signal.statistics();
            expect(stats.get(Counter::calls) == 1 && stats.get(Counter::fallback_calls) == 1 && r.single_waits == 1 &&
                   stats.get(Counter::fallback_requested_total_usec) == 250 && !stats.wait_active,
                   "failed inner event path cannot turn into an unbounded fallback loop");
        });
    }
    expect(live_handles.load() == 0, "all mocked event and timer resources have retired after owner joins");
    std::printf("WORKER_DEADLINE_WIN32_CONTRACT checks=%d failures=%d actual_windows_execution=false production_acceptance=false\n",
                checks, failures);
    return failures == 0 ? 0 : 1;
}
