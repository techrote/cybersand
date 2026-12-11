#pragma once

// Experimental 006B synchronization primitive. Its application integration is
// default-OFF until separately selected. It owns no World or tick policy.
// One owner may wait; callers keep the signal alive until that owner has joined.
#include "worker_poll_wait.hpp"

#include <array>
#include <atomic>
#include <condition_variable>
#include <memory>
#include <mutex>
#include <system_error>

namespace cybersand::host::experiment {

class WorkerDeadlineSignal final {
    using Clock = std::chrono::steady_clock;
    struct WaitOwner final {
        std::atomic_flag& flag;
        bool release;
        ~WaitOwner() { if (release) flag.clear(std::memory_order_release); }
    };

public:
    enum class Result : std::int64_t {
        deadline = 0,
        notification = 1,
        spurious = 2,
        fallback_poll = 3,
        concurrent_wait_refused = 4,
    };
    enum class FallbackReason : std::uint64_t {
        none = 0,
        event_unavailable = 1,
        timer_unavailable = 2,
        notification_failure = 3,
        timer_arm_failure = 4,
        native_wait_failure = 5,
        portable_unavailable = 6,
        portable_wait_failure = 7,
        concurrent_waiter = 8,
    };
    enum class Counter : std::size_t {
        calls,
        completed_calls,
        requested_total_usec,
        requested_max_usec,
        returned_deadline,
        returned_notification,
        returned_spurious,
        returned_fallback,
        concurrent_wait_refusals,
        call_duration_total_nsec,
        call_duration_max_nsec,
        last_call_started_nsec,
        last_call_completed_nsec,
        last_request_usec,
        last_result,
        event_create_calls,
        event_create_failures,
        event_create_duration_nsec,
        event_create_error,
        timer_create_calls,
        timer_create_failures,
        timer_create_duration_nsec,
        timer_create_error,
        timer_requested_flags,
        notify_calls,
        event_set_calls,
        event_set_failures,
        event_set_duration_total_nsec,
        event_set_duration_max_nsec,
        last_event_set_error,
        arm_calls,
        arm_failures,
        arm_duration_total_nsec,
        arm_duration_max_nsec,
        last_arm_error,
        last_armed_usec,
        wait_multiple_calls,
        wait_multiple_failures,
        wait_duration_total_nsec,
        wait_duration_max_nsec,
        last_wait_started_nsec,
        last_wait_completed_nsec,
        last_wait_result,
        last_wait_error,
        cancel_calls,
        cancel_failures,
        last_cancel_error,
        fallback_calls,
        fallback_requested_total_usec,
        fallback_duration_total_nsec,
        fallback_duration_max_nsec,
        last_fallback_reason,
        portable_create_calls,
        portable_create_failures,
        portable_create_error,
        portable_wait_calls,
        portable_wait_failures,
        portable_notify_failures,
        last_portable_error,
        retained_poll_calls,
        retained_poll_requested_total_usec,
        retained_poll_duration_total_nsec,
        retained_poll_duration_max_nsec,
        count,
    };
    static constexpr std::size_t kCounterCount = static_cast<std::size_t>(Counter::count);
    static constexpr std::array<const char*, kCounterCount> counter_names = {
        "calls",
        "completed_calls",
        "requested_total_usec",
        "requested_max_usec",
        "returned_deadline",
        "returned_notification",
        "returned_spurious",
        "returned_fallback",
        "concurrent_wait_refusals",
        "call_duration_total_nsec",
        "call_duration_max_nsec",
        "last_call_started_nsec",
        "last_call_completed_nsec",
        "last_request_usec",
        "last_result",
        "event_create_calls",
        "event_create_failures",
        "event_create_duration_nsec",
        "event_create_error",
        "timer_create_calls",
        "timer_create_failures",
        "timer_create_duration_nsec",
        "timer_create_error",
        "timer_requested_flags",
        "notify_calls",
        "event_set_calls",
        "event_set_failures",
        "event_set_duration_total_nsec",
        "event_set_duration_max_nsec",
        "last_event_set_error",
        "arm_calls",
        "arm_failures",
        "arm_duration_total_nsec",
        "arm_duration_max_nsec",
        "last_arm_error",
        "last_armed_usec",
        "wait_multiple_calls",
        "wait_multiple_failures",
        "wait_duration_total_nsec",
        "wait_duration_max_nsec",
        "last_wait_started_nsec",
        "last_wait_completed_nsec",
        "last_wait_result",
        "last_wait_error",
        "cancel_calls",
        "cancel_failures",
        "last_cancel_error",
        "fallback_calls",
        "fallback_requested_total_usec",
        "fallback_duration_total_nsec",
        "fallback_duration_max_nsec",
        "last_fallback_reason",
        "portable_create_calls",
        "portable_create_failures",
        "portable_create_error",
        "portable_wait_calls",
        "portable_wait_failures",
        "portable_notify_failures",
        "last_portable_error",
        "retained_poll_calls",
        "retained_poll_requested_total_usec",
        "retained_poll_duration_total_nsec",
        "retained_poll_duration_max_nsec",
    };
    struct Statistics final {
        std::uint64_t sequence = 0;
        bool deadline_wait_available = false;
        bool wait_active = false;
        std::array<std::uint64_t, kCounterCount> counters{};

        [[nodiscard]] std::uint64_t get(Counter field) const noexcept {
            return counters[static_cast<std::size_t>(field)];
        }
    };

    static constexpr std::int64_t kFallbackPollUsec = 250;
    static constexpr std::int64_t clock_period_numerator = Clock::period::num;
    static constexpr std::int64_t clock_period_denominator = Clock::period::den;

    WorkerDeadlineSignal() noexcept {
#if defined(_WIN32)
        add(Counter::event_create_calls);
        auto started = clock_nsec();
        event_ = CreateEventW(nullptr, FALSE, FALSE, nullptr);
        const DWORD event_error = event_ == nullptr ? GetLastError() : 0;
        set(Counter::event_create_duration_nsec, clock_nsec() - started);
        set(Counter::event_create_error, event_error);
        if (event_ == nullptr) add(Counter::event_create_failures);

        add(Counter::timer_create_calls);
        set(Counter::timer_requested_flags, detail::kHighResolutionTimerFlag);
        started = clock_nsec();
        timer_ = CreateWaitableTimerExW(nullptr, nullptr,
            detail::kHighResolutionTimerFlag, TIMER_ALL_ACCESS);
        const DWORD timer_error = timer_ == nullptr ? GetLastError() : 0;
        set(Counter::timer_create_duration_nsec, clock_nsec() - started);
        set(Counter::timer_create_error, timer_error);
        if (timer_ == nullptr) add(Counter::timer_create_failures);
#else
        // One bounded allocation during object construction, never per wait.
        // Failure must leave the original polling path usable instead of
        // throwing through an eventual GDExtension construction boundary.
        add(Counter::portable_create_calls);
        try {
            portable_ = std::make_unique<PortableWaitState>();
        } catch (const std::system_error& error) {
            add(Counter::portable_create_failures);
            set(Counter::portable_create_error, error.code().value());
        } catch (const std::bad_alloc&) {
            add(Counter::portable_create_failures);
            set(Counter::portable_create_error, static_cast<int>(std::errc::not_enough_memory));
        } catch (...) {
            add(Counter::portable_create_failures);
            set(Counter::portable_create_error, ~std::uint64_t{0});
        }
#endif
    }

    ~WorkerDeadlineSignal() noexcept {
        // Lifetime contract: the sole waiting thread has already joined.
        // A live object cannot report its own destruction. Close/lifetime
        // evidence must come from independent API/handle-count controls.
#if defined(_WIN32)
        if (timer_ != nullptr) {
            cancel_timer();
            CloseHandle(timer_);
        }
        if (event_ != nullptr) CloseHandle(event_);
#endif
    }

    WorkerDeadlineSignal(const WorkerDeadlineSignal&) = delete;
    WorkerDeadlineSignal& operator=(const WorkerDeadlineSignal&) = delete;

    [[nodiscard]] std::uint64_t sequence() const noexcept {
        return sequence_.load(std::memory_order_acquire);
    }

    // A signal is permission to recheck the copied owner predicate, not to tick.
    // Publish the changed copied owner state before calling this method.
    void notify() noexcept {
        add(Counter::notify_calls);
#if defined(_WIN32)
        sequence_.fetch_add(1, std::memory_order_release);
        if (event_ != nullptr) {
            add(Counter::event_set_calls);
            const auto started = clock_nsec();
            const bool succeeded = SetEvent(event_) != 0;
            const DWORD error = succeeded ? 0 : GetLastError();
            duration(Counter::event_set_duration_total_nsec, Counter::event_set_duration_max_nsec,
                     clock_nsec() - started);
            set(Counter::last_event_set_error, error);
            if (!succeeded) {
                add(Counter::event_set_failures);
                notification_failed_.store(true, std::memory_order_release);
            }
        }
#else
        if (portable_ == nullptr) {
            sequence_.fetch_add(1, std::memory_order_release);
            return;
        }
        // Modifying the condition under the same mutex closes the interval
        // between a predicate check and CV's atomic unlock-and-wait operation.
        try {
            std::lock_guard<std::mutex> lock(portable_->mutex);
            sequence_.fetch_add(1, std::memory_order_release);
        } catch (const std::system_error& error) {
            sequence_.fetch_add(1, std::memory_order_release);
            add(Counter::portable_notify_failures);
            set(Counter::last_portable_error, error.code().value());
            notification_failed_.store(true, std::memory_order_release);
        }
        portable_->condition.notify_one();
#endif
    }

    // Capture sequence BEFORE evaluating the authoritative copied predicate.
    // Pass only the remaining duration to its existing deadline. On every
    // return the caller reevaluates that predicate and recomputes remaining
    // time; this helper must never advance, rebase, or authorize a native tick.
    [[nodiscard]] Result wait_usec(std::int64_t usec, std::uint64_t expected) {
        return wait_slice_usec(usec, expected, false);
    }

    // Unselected native inner-poll experiment. Retain the same short OS waits
    // while removing repeated host-language dispatch and unchanged predicates.
    // The relative wrapper starts its budget at native entry. A bridge that
    // receives an absolute Godot deadline must calculate the remaining duration
    // using Godot's clock AT native entry, never renew a stale pre-entry budget.
    [[nodiscard]] Result wait_until_usec(std::int64_t usec, std::uint64_t expected,
                                         std::int64_t slice_usec = kFallbackPollUsec,
                                         bool clip_final_slice = false) {
        const auto bounded = std::max<std::int64_t>(0, std::min(usec, kMaximumWorkerPollDelayUsec));
        return wait_until(Clock::now() + std::chrono::microseconds(bounded),
                          expected, slice_usec, clip_final_slice);
    }

    // This overload accepts ONLY this native steady-clock domain. It enables a
    // delayed-entry control without equating Godot and native clock epochs.
    // The outer target is capped one second ahead. Exact-slice mode deliberately
    // retains a complete final slice, just like B's 250us poll; clipped mode is
    // a separate experiment. Actual OS resumption can exceed either deadline.
    // Existing statistics count inner slice calls, not outer calls; an already
    // expired deadline or retained sequence returns without inventing a wait.
    [[nodiscard]] Result wait_until(Clock::time_point deadline, std::uint64_t expected,
                                    std::int64_t slice_usec = kFallbackPollUsec,
                                    bool clip_final_slice = false) {
        return wait_until_impl(deadline, expected, slice_usec, clip_final_slice, false);
    }

    // Matched API-path ablation: each inner call is the exact retained helper,
    // with its TLS timer/WaitForSingleObject on Windows and sleep_for fallback.
    // No new event or CV wait participates. Notifications are observed between
    // slices, so a blocked short wait has B's original resumption limitation.
    [[nodiscard]] Result wait_until_poll_usec(std::int64_t usec, std::uint64_t expected,
                                              std::int64_t slice_usec = kFallbackPollUsec,
                                              bool clip_final_slice = false) {
        const auto bounded = std::max<std::int64_t>(0, std::min(usec, kMaximumWorkerPollDelayUsec));
        return wait_until_poll(Clock::now() + std::chrono::microseconds(bounded),
                               expected, slice_usec, clip_final_slice);
    }

    [[nodiscard]] Result wait_until_poll(Clock::time_point deadline, std::uint64_t expected,
                                         std::int64_t slice_usec = kFallbackPollUsec,
                                         bool clip_final_slice = false) {
        return wait_until_impl(deadline, expected, slice_usec, clip_final_slice, true);
    }

private:
    [[nodiscard]] Result wait_until_impl(Clock::time_point deadline, std::uint64_t expected,
                                         std::int64_t slice_usec, bool clip_final_slice,
                                         bool retained_poll) {
        if (sequence() != expected) return Result::notification;
        const auto started = Clock::now();
        deadline = std::min(deadline, started + std::chrono::microseconds(kMaximumWorkerPollDelayUsec));
        if (deadline <= started) return Result::deadline;
        slice_usec = std::max<std::int64_t>(1, std::min(slice_usec, kMaximumWorkerPollDelayUsec));
        if (waiting_.test_and_set(std::memory_order_acquire)) {
            return wait_slice_usec(slice_usec, expected, false, true);
        }
        WaitOwner owner{waiting_, true};
        while (true) {
            if (sequence() != expected) return Result::notification;
            const auto now = Clock::now();
            if (now >= deadline) return Result::deadline;
            const auto remaining_nsec = std::chrono::duration_cast<std::chrono::nanoseconds>(deadline - now).count();
            const std::int64_t remaining_usec = (remaining_nsec + 999) / 1000;
            const auto requested = clip_final_slice ? std::min(slice_usec, remaining_usec) : slice_usec;
            const auto result = wait_slice_usec(requested, expected, true, false, retained_poll);
            // Every non-deadline result returns to the authoritative predicate.
            // In particular, do not spin through spurious event returns or
            // repeat event-helper failure indefinitely inside this helper.
            // The retained helper owns its existing internal fallback policy;
            // without the original API observer its return does not reveal
            // whether its timer or sleep_for path completed this slice.
            if (result != Result::deadline) return result;
        }
    }

    [[nodiscard]] Result wait_slice_usec(std::int64_t usec, std::uint64_t expected,
                                         bool already_owned, bool force_refusal = false,
                                         bool retained_poll = false) {
        const auto call_started = clock_nsec();
        usec = std::max<std::int64_t>(0, std::min(usec, kMaximumWorkerPollDelayUsec));
        add(Counter::calls);
        add(Counter::requested_total_usec, static_cast<std::uint64_t>(usec));
        maximum(Counter::requested_max_usec, static_cast<std::uint64_t>(usec));
        const auto complete = [&](Result result) {
            switch (result) {
                case Result::deadline: add(Counter::returned_deadline); break;
                case Result::notification: add(Counter::returned_notification); break;
                case Result::spurious: add(Counter::returned_spurious); break;
                case Result::fallback_poll: add(Counter::returned_fallback); break;
                case Result::concurrent_wait_refused: add(Counter::concurrent_wait_refusals); break;
            }
            const auto ended = clock_nsec();
            duration(Counter::call_duration_total_nsec, Counter::call_duration_max_nsec, ended - call_started);
            set(Counter::last_call_started_nsec, call_started);
            set(Counter::last_call_completed_nsec, ended);
            set(Counter::last_request_usec, static_cast<std::uint64_t>(usec));
            set(Counter::last_result, static_cast<std::uint64_t>(result));
            counters_[static_cast<std::size_t>(Counter::completed_calls)].fetch_add(1, std::memory_order_release);
            return result;
        };
        if (sequence() != expected) return complete(Result::notification);
        if (usec <= 0) return complete(Result::deadline);
        if (force_refusal || (!already_owned && waiting_.test_and_set(std::memory_order_acquire))) {
            static_cast<void>(fallback(usec, expected, FallbackReason::concurrent_waiter));
            return complete(Result::concurrent_wait_refused);
        }
        WaitOwner owner{waiting_, !already_owned};
        if (sequence() != expected) return complete(Result::notification);

        if (retained_poll) {
            add(Counter::retained_poll_calls);
            add(Counter::retained_poll_requested_total_usec, static_cast<std::uint64_t>(usec));
            const auto started = clock_nsec();
            precise_delay_usec(usec);
            duration(Counter::retained_poll_duration_total_nsec,
                     Counter::retained_poll_duration_max_nsec, clock_nsec() - started);
            // These counters prove a retained-helper call, not its internal
            // success/fallback path. The original API observer owns that proof.
            return complete(sequence() != expected ? Result::notification : Result::deadline);
        }

#if defined(_WIN32)
        if (event_ == nullptr) return complete(fallback(usec, expected, FallbackReason::event_unavailable));
        if (timer_ == nullptr) return complete(fallback(usec, expected, FallbackReason::timer_unavailable));
        if (notification_failed_.load(std::memory_order_acquire)) {
            return complete(fallback(usec, expected, FallbackReason::notification_failure));
        }
        LARGE_INTEGER due;
        due.QuadPart = -static_cast<LONGLONG>(usec) * 10;
        add(Counter::arm_calls);
        const auto arm_started = clock_nsec();
        const bool armed = SetWaitableTimer(timer_, &due, 0, nullptr, nullptr, FALSE) != 0;
        const DWORD arm_error = armed ? 0 : GetLastError();
        duration(Counter::arm_duration_total_nsec, Counter::arm_duration_max_nsec, clock_nsec() - arm_started);
        set(Counter::last_arm_error, arm_error);
        set(Counter::last_armed_usec, static_cast<std::uint64_t>(usec));
        if (!armed) {
            add(Counter::arm_failures);
            return complete(fallback(usec, expected, FallbackReason::timer_arm_failure));
        }
        // Auto-reset event retains a signal between predicate and wait. It is
        // deliberately NOT reset here, which would erase a concurrent signal.
        const HANDLE handles[] = {event_, timer_};
        add(Counter::wait_multiple_calls);
        const auto wait_started = clock_nsec();
        const DWORD result = WaitForMultipleObjects(2, handles, FALSE, INFINITE);
        const DWORD wait_error = result == WAIT_FAILED ? GetLastError() : 0;
        const auto wait_completed = clock_nsec();
        record_wait(wait_started, wait_completed, result, wait_error);
        if (result != WAIT_OBJECT_0 && result != WAIT_OBJECT_0 + 1) add(Counter::wait_multiple_failures);
        if (result != WAIT_OBJECT_0 + 1) cancel_timer();
        if (sequence() != expected) return complete(Result::notification);
        if (result == WAIT_OBJECT_0 + 1) return complete(Result::deadline);
        if (result == WAIT_OBJECT_0) return complete(Result::spurious);
        return complete(fallback(usec, expected, FallbackReason::native_wait_failure));
#else
        if (portable_ == nullptr) return complete(fallback(usec, expected, FallbackReason::portable_unavailable));
        if (notification_failed_.load(std::memory_order_acquire)) {
            return complete(fallback(usec, expected, FallbackReason::notification_failure));
        }
        const auto deadline = Clock::now() + std::chrono::microseconds(usec);
        add(Counter::portable_wait_calls);
        const auto wait_started = clock_nsec();
        try {
            std::unique_lock<std::mutex> lock(portable_->mutex);
            const bool changed = portable_->condition.wait_until(lock, deadline, [&] {
                return sequence() != expected;
            });
            record_wait(wait_started, clock_nsec(), changed ? 1 : 0, 0);
            return complete(changed ? Result::notification : Result::deadline);
        } catch (const std::system_error& error) {
            add(Counter::portable_wait_failures);
            set(Counter::last_portable_error, error.code().value());
            record_wait(wait_started, clock_nsec(), ~std::uint64_t{0}, error.code().value());
            notification_failed_.store(true, std::memory_order_release);
            return complete(fallback(usec, expected, FallbackReason::portable_wait_failure));
        }
#endif
    }

public:
    [[nodiscard]] bool deadline_wait_available() const noexcept {
#if defined(_WIN32)
        return event_ != nullptr && timer_ != nullptr &&
               !notification_failed_.load(std::memory_order_acquire);
#else
        return portable_ != nullptr && !notification_failed_.load(std::memory_order_acquire);
#endif
    }

    // Every field is atomic: a live read has no C++ data race. A live read may
    // span an in-flight call or notification; exact accounting requires the
    // waiter joined and all notifiers quiescent. These are diagnostic values,
    // never native authority. Nanosecond timestamps are converted steady-clock
    // values, not proof of 1ns resolution or a shared Godot/QPC epoch.
    [[nodiscard]] Statistics statistics() const noexcept {
        Statistics value;
        value.sequence = sequence();
        value.deadline_wait_available = deadline_wait_available();
        value.wait_active = waiting_.test(std::memory_order_acquire);
        for (std::size_t i = 0; i < kCounterCount; ++i) {
            value.counters[i] = counters_[i].load(std::memory_order_acquire);
        }
        return value;
    }

#if defined(_WIN32)
    [[nodiscard]] DWORD event_create_error() const noexcept {
        return static_cast<DWORD>(get(Counter::event_create_error));
    }
    [[nodiscard]] DWORD timer_create_error() const noexcept {
        return static_cast<DWORD>(get(Counter::timer_create_error));
    }
#endif

private:
    [[nodiscard]] static std::uint64_t clock_nsec() noexcept {
        return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
            Clock::now().time_since_epoch()).count());
    }
    void add(Counter field, std::uint64_t amount = 1) noexcept {
        counters_[static_cast<std::size_t>(field)].fetch_add(amount, std::memory_order_relaxed);
    }
    void set(Counter field, std::uint64_t value) noexcept {
        counters_[static_cast<std::size_t>(field)].store(value, std::memory_order_relaxed);
    }
    [[nodiscard]] std::uint64_t get(Counter field) const noexcept {
        return counters_[static_cast<std::size_t>(field)].load(std::memory_order_relaxed);
    }
    void maximum(Counter field, std::uint64_t value) noexcept {
        auto& counter = counters_[static_cast<std::size_t>(field)];
        auto observed = counter.load(std::memory_order_relaxed);
        while (observed < value && !counter.compare_exchange_weak(observed, value, std::memory_order_relaxed)) {}
    }
    void duration(Counter total, Counter greatest, std::uint64_t elapsed) noexcept {
        add(total, elapsed);
        maximum(greatest, elapsed);
    }
    void record_wait(std::uint64_t started, std::uint64_t completed,
                     std::uint64_t result, std::uint64_t error) noexcept {
        duration(Counter::wait_duration_total_nsec, Counter::wait_duration_max_nsec, completed - started);
        set(Counter::last_wait_started_nsec, started);
        set(Counter::last_wait_completed_nsec, completed);
        set(Counter::last_wait_result, result);
        set(Counter::last_wait_error, error);
    }
#if defined(_WIN32)
    void cancel_timer() noexcept {
        add(Counter::cancel_calls);
        const bool succeeded = CancelWaitableTimer(timer_) != 0;
        const DWORD error = succeeded ? 0 : GetLastError();
        set(Counter::last_cancel_error, error);
        if (!succeeded) add(Counter::cancel_failures);
    }
#endif
    [[nodiscard]] Result fallback(std::int64_t usec, std::uint64_t expected, FallbackReason reason) {
        set(Counter::last_fallback_reason, static_cast<std::uint64_t>(reason));
        if (sequence() != expected) return Result::notification;
        const auto requested = std::min(usec, kFallbackPollUsec);
        add(Counter::fallback_calls);
        add(Counter::fallback_requested_total_usec, static_cast<std::uint64_t>(requested));
        const auto started = clock_nsec();
        precise_delay_usec(requested);
        duration(Counter::fallback_duration_total_nsec, Counter::fallback_duration_max_nsec, clock_nsec() - started);
        return sequence() != expected ? Result::notification : Result::fallback_poll;
    }

    std::array<std::atomic<std::uint64_t>, kCounterCount> counters_{};
    std::atomic<std::uint64_t> sequence_{0};
    std::atomic_flag waiting_ = ATOMIC_FLAG_INIT;
    std::atomic<bool> notification_failed_{false};
#if defined(_WIN32)
    HANDLE event_ = nullptr;
    HANDLE timer_ = nullptr;
#else
    struct PortableWaitState final {
        std::mutex mutex;
        std::condition_variable condition;
    };
    std::unique_ptr<PortableWaitState> portable_;
#endif
};

}  // namespace cybersand::host::experiment
