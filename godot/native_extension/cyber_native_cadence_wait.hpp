#pragma once

#include "scheduler_deadline_wait.hpp"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <limits>
#if defined(__linux__)
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
#endif

namespace godot {

// Copied-state notification and bounded waiting only. No native World, scene,
// physics object, publication or acknowledgement authority crosses this API.
// The application retains this RefCounted until its native owner has joined.
class CyberNativeCadenceWait final : public RefCounted {
    GDCLASS(CyberNativeCadenceWait, RefCounted)
    using Signal = cybersand::host::experiment::WorkerDeadlineSignal;
    Signal signal_;
    std::atomic<std::uint64_t> bridge_calls_{0};
    std::atomic<std::int64_t> last_entry_usec_{0};
    std::atomic<std::int64_t> last_deadline_usec_{0};
    std::atomic<std::int64_t> last_remaining_usec_{0};

    static std::int64_t bounded_counter(std::uint64_t value) noexcept {
        return static_cast<std::int64_t>(std::min<std::uint64_t>(value,
            static_cast<std::uint64_t>(std::numeric_limits<std::int64_t>::max())));
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("sequence"), &CyberNativeCadenceWait::sequence);
        ClassDB::bind_method(D_METHOD("notify"), &CyberNativeCadenceWait::notify);
        ClassDB::bind_method(D_METHOD("available"), &CyberNativeCadenceWait::available);
        ClassDB::bind_method(D_METHOD("wait_until_usec", "absolute_godot_deadline", "expected_sequence", "slice_usec", "retained_poll"),
            &CyberNativeCadenceWait::wait_until_usec);
        ClassDB::bind_method(D_METHOD("wait_until_remaining_usec", "absolute_godot_deadline", "expected_sequence"),
            &CyberNativeCadenceWait::wait_until_remaining_usec);
        ClassDB::bind_method(D_METHOD("statistics"), &CyberNativeCadenceWait::statistics);
        ClassDB::bind_static_method("CyberNativeCadenceWait", D_METHOD("observe_thread"),
            &CyberNativeCadenceWait::observe_thread);
    }

public:
    std::int64_t sequence() const { return bounded_counter(signal_.sequence()); }
    void notify() { signal_.notify(); }
    bool available() const { return signal_.deadline_wait_available(); }

    std::int64_t wait_until_usec(std::int64_t absolute_godot_deadline,
                                 std::int64_t expected_sequence,
                                 std::int64_t slice_usec, bool retained_poll) {
        // Read Godot's monotonic clock after native entry. A delayed bridge call
        // must not restart an obsolete relative budget. Only the remaining
        // duration is mapped into the native steady-clock domain; epochs are
        // never equated. The original application retains deadline advancement.
        const auto native_anchor = std::chrono::steady_clock::now();
        auto* time = Time::get_singleton();
        const auto now = time ? static_cast<std::int64_t>(time->get_ticks_usec()) : 0;
        const auto remaining = time && absolute_godot_deadline > now
            ? std::min<std::int64_t>(absolute_godot_deadline-now, 1'000'000) : 0;
        bridge_calls_.fetch_add(1, std::memory_order_relaxed);
        last_entry_usec_.store(now, std::memory_order_relaxed);
        last_deadline_usec_.store(absolute_godot_deadline, std::memory_order_relaxed);
        last_remaining_usec_.store(remaining, std::memory_order_release);
        if (expected_sequence < 0) return static_cast<std::int64_t>(Signal::Result::notification);
        const auto slice = std::max<std::int64_t>(1, std::min<std::int64_t>(slice_usec, 16667));
        const auto expected = static_cast<std::uint64_t>(expected_sequence);
        // Anchoring BEFORE the fresh Godot read also prevents a deschedule
        // after that read or during telemetry from renewing the duration.
        // Any clock-read skew is conservative: an early return is rechecked by
        // the existing absolute Godot deadline and owner predicate in GDScript.
        const auto native_deadline = native_anchor+std::chrono::microseconds(remaining);
        const auto result = retained_poll
            ? signal_.wait_until_poll(native_deadline, expected, slice, false)
            : signal_.wait_until(native_deadline, expected, slice, false);
        return static_cast<std::int64_t>(result);
    }

    std::int64_t wait_until_remaining_usec(std::int64_t absolute_godot_deadline,
                                           std::int64_t expected_sequence) {
        // Distinct opt-in experiment: retain the same absolute application
        // deadline and predicate notifications, but arm the remaining duration
        // instead of repeatedly arming 250 us. Every slice is capped at one
        // nominal 60 Hz interval and the final slice is clipped to remaining.
        // This changes no tick rate, debt reset, catch-up limit or tick work.
        const auto native_anchor = std::chrono::steady_clock::now();
        auto* time = Time::get_singleton();
        const auto now = time ? static_cast<std::int64_t>(time->get_ticks_usec()) : 0;
        const auto remaining = time && absolute_godot_deadline > now
            ? std::min<std::int64_t>(absolute_godot_deadline-now, 1'000'000) : 0;
        bridge_calls_.fetch_add(1, std::memory_order_relaxed);
        last_entry_usec_.store(now, std::memory_order_relaxed);
        last_deadline_usec_.store(absolute_godot_deadline, std::memory_order_relaxed);
        last_remaining_usec_.store(remaining, std::memory_order_release);
        if (expected_sequence < 0) return static_cast<std::int64_t>(Signal::Result::notification);
        const auto deadline = native_anchor+std::chrono::microseconds(remaining);
        return static_cast<std::int64_t>(signal_.wait_until(deadline,
            static_cast<std::uint64_t>(expected_sequence), 16667, true));
    }

    Dictionary statistics() const {
        const auto snapshot = signal_.statistics();
        Dictionary result;
        result["schema"] = "cybersand.native-cadence-wait.v1";
        result["sequence"] = bounded_counter(snapshot.sequence);
        result["available"] = snapshot.deadline_wait_available;
        result["wait_active"] = snapshot.wait_active;
        result["native_clock_period_numerator"] = static_cast<std::int64_t>(std::chrono::steady_clock::period::num);
        result["native_clock_period_denominator"] = static_cast<std::int64_t>(std::chrono::steady_clock::period::den);
        result["bridge_calls"] = bounded_counter(bridge_calls_.load(std::memory_order_acquire));
        result["last_entry_godot_usec"] = last_entry_usec_.load(std::memory_order_acquire);
        result["last_deadline_godot_usec"] = last_deadline_usec_.load(std::memory_order_acquire);
        result["last_remaining_usec"] = last_remaining_usec_.load(std::memory_order_acquire);
        for (std::size_t i = 0; i < Signal::kCounterCount; ++i)
            result[Signal::counter_names[i]] = bounded_counter(snapshot.counters[i]);
        return result;
    }

    static Dictionary observe_thread() {
        Dictionary result;
        result["schema"] = "cybersand.native-owner-thread-accounting.v3";
        result["valid"] = false;
        result["cycles_valid"] = false;
        result["effective_accounting_resolution_known"] = false;
        result["cpu_nanoseconds"] = static_cast<std::int64_t>(0);
        result["cycles"] = static_cast<std::int64_t>(0);
        result["qpc_valid"] = false;
        result["qpc_frequency"] = static_cast<std::int64_t>(0);
        result["qpc_before"] = static_cast<std::int64_t>(0);
        result["qpc_after"] = static_cast<std::int64_t>(0);
        result["clock_godot_usec"] = static_cast<std::int64_t>(0);
        result["priority_valid"] = false;
        result["relative_priority"] = static_cast<std::int64_t>(0);
        result["process_priority_class"] = static_cast<std::int64_t>(0);
        result["dynamic_boost_disabled"] = false;
        result["priority_query_error"] = static_cast<std::int64_t>(0);
        result["process_class_query_error"] = static_cast<std::int64_t>(0);
        result["boost_query_error"] = static_cast<std::int64_t>(0);
#if defined(_WIN32)
        LARGE_INTEGER clock_frequency{}, clock_before{}, clock_after{};
        const bool clock_started = QueryPerformanceFrequency(&clock_frequency)
            && clock_frequency.QuadPart > 0 && QueryPerformanceCounter(&clock_before)
            && clock_before.QuadPart > 0;
        FILETIME created{}, ended{}, kernel{}, user{};
        const auto convert = [](FILETIME value) -> std::uint64_t {
            return (static_cast<std::uint64_t>(value.dwHighDateTime)<<32U)|value.dwLowDateTime;
        };
        result["thread_id"] = static_cast<std::int64_t>(GetCurrentThreadId());
        result["process_id"] = static_cast<std::int64_t>(GetCurrentProcessId());
        result["method"] = "GetThreadTimes";
        if (GetThreadTimes(GetCurrentThread(), &created, &ended, &kernel, &user)) {
            result["valid"] = true;
            result["cpu_nanoseconds"] = bounded_counter((convert(kernel)+convert(user))*100U);
        }
        ULONG64 cycles = 0;
        if (QueryThreadCycleTime(GetCurrentThread(), &cycles)) {
            result["cycles_valid"] = true;
            result["cycles"] = bounded_counter(cycles);
        }
        const int relative_priority = GetThreadPriority(GetCurrentThread());
        const DWORD priority_error = relative_priority == THREAD_PRIORITY_ERROR_RETURN ? GetLastError() : 0;
        const DWORD process_class = GetPriorityClass(GetCurrentProcess());
        const DWORD process_class_error = process_class == 0 ? GetLastError() : 0;
        BOOL boost_disabled = FALSE;
        const BOOL boost_valid = GetThreadPriorityBoost(GetCurrentThread(), &boost_disabled);
        const DWORD boost_error = boost_valid ? 0 : GetLastError();
        result["priority_query_error"] = static_cast<std::int64_t>(priority_error);
        result["process_class_query_error"] = static_cast<std::int64_t>(process_class_error);
        result["boost_query_error"] = static_cast<std::int64_t>(boost_error);
        if (relative_priority != THREAD_PRIORITY_ERROR_RETURN && process_class != 0 && boost_valid) {
            result["priority_valid"] = true;
            result["relative_priority"] = static_cast<std::int64_t>(relative_priority);
            result["process_priority_class"] = static_cast<std::int64_t>(process_class);
            result["dynamic_boost_disabled"] = boost_disabled != FALSE;
        }
        // A genuine paired clock witness, not an assumed shared epoch. Godot's
        // pinned Windows clock is a microsecond-quantized QPC offset. The two
        // surrounding QPC reads bound its conversion and the CPU observation.
        auto* clock = Time::get_singleton();
        const auto godot_clock = clock ? clock->get_ticks_usec() : 0;
        if (clock_started && clock && godot_clock > 0
                && QueryPerformanceCounter(&clock_after)
                && clock_after.QuadPart >= clock_before.QuadPart) {
            result["qpc_valid"] = true;
            result["qpc_frequency"] = static_cast<std::int64_t>(clock_frequency.QuadPart);
            result["qpc_before"] = static_cast<std::int64_t>(clock_before.QuadPart);
            result["qpc_after"] = static_cast<std::int64_t>(clock_after.QuadPart);
            result["clock_godot_usec"] = bounded_counter(godot_clock);
        }
#elif defined(__linux__)
        result["thread_id"] = static_cast<std::int64_t>(syscall(SYS_gettid));
        result["process_id"] = static_cast<std::int64_t>(getpid());
        result["method"] = "CLOCK_THREAD_CPUTIME_ID";
        timespec value{};
        if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &value) == 0) {
            result["valid"] = true;
            result["cpu_nanoseconds"] = static_cast<std::int64_t>(
                static_cast<std::int64_t>(value.tv_sec)*1'000'000'000LL+value.tv_nsec);
        }
#else
        result["thread_id"] = static_cast<std::int64_t>(0);
        result["process_id"] = static_cast<std::int64_t>(0);
        result["method"] = "unavailable";
#endif
        return result;
    }
};

} // namespace godot
