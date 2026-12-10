// Independent API/lifetime controls for the UNSELECTED 006B signal specimen.
// Compile with -Itools/admission_003/native_cadence_006b. No World, Godot, native
// tick, publication or physical acceptance is represented by these controls.
#include "scheduler_deadline_wait.hpp"

#include <atomic>
#include <chrono>
#include <cstdio>
#include <future>
#include <memory>
#include <thread>
#include <vector>

namespace {
using Signal = cybersand::host::experiment::WorkerDeadlineSignal;
using Result = Signal::Result;
using Counter = Signal::Counter;
using Clock = std::chrono::steady_clock;
using namespace std::chrono_literals;
int checks = 0;
int failures = 0;

void expect(bool ok, const char* message) {
    ++checks;
    if (!ok) { ++failures; std::fprintf(stderr, "FAIL: %s\n", message); }
}

long long elapsed_us(Clock::time_point began) {
    return std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - began).count();
}

void no_wait_and_retained_signal() {
    Signal signal;
    const auto initial = signal.sequence();
    expect(signal.wait_usec(0, initial) == Result::deadline, "zero remaining deadline does not block");
    expect(signal.wait_usec(-1, initial) == Result::deadline, "expired deadline does not block");
    signal.notify();
    expect(signal.sequence() != initial, "notification changes its retained sequence");
    expect(signal.wait_usec(1'000'000, initial) == Result::notification,
           "signal before wait is retained without consuming the deadline");
    expect(signal.wait_usec(0, signal.sequence()) == Result::deadline,
           "an observed old notification is not another owner operation");
}

void signal_between_predicate_and_wait() {
    Signal signal;
    std::promise<void> checked, may_wait;
    auto release = may_wait.get_future();
    Result result = Result::deadline;
    std::thread owner([&] {
        const auto before_check = signal.sequence();
        checked.set_value(); // The copied predicate was false at this boundary.
        release.wait();
        result = signal.wait_usec(1'000'000, before_check);
    });
    checked.get_future().wait();
    signal.notify();
    may_wait.set_value();
    owner.join();
    expect(result == Result::notification, "signal after false predicate but before wait cannot be lost");
}

void signal_during_wait() {
    Signal signal;
    for (int round = 0; round < 64; ++round) {
        std::promise<void> entering;
        Result result = Result::deadline;
        std::thread owner([&] {
            const auto observed = signal.sequence();
            entering.set_value();
            result = signal.wait_usec(1'000'000, observed);
        });
        entering.get_future().wait();
        std::this_thread::sleep_for(1ms);
        signal.notify();
        owner.join();
        expect(result == Result::notification, "notification during a bounded wait wakes its sole owner");
    }
}

void false_notifications_preserve_deadline() {
    Signal signal;
    std::atomic<bool> done{false};
    const auto began = Clock::now();
    const auto deadline = began + 25ms;
    std::thread producer([&] {
        while (!done.load(std::memory_order_acquire)) {
            signal.notify(); // No authoritative permission accompanies these signals.
            std::this_thread::sleep_for(200us);
        }
    });
    int tick_permissions = 0;
    while (true) {
        const auto sequence = signal.sequence();
        const auto now = Clock::now();
        if (now >= deadline) { ++tick_permissions; break; }
        // Recheck a false owner predicate after every return. Notification alone
        // never grants permission; this models the documented API consumer rule.
        const auto remaining = std::chrono::duration_cast<std::chrono::microseconds>(deadline - now).count();
        (void)signal.wait_usec(remaining, sequence);
    }
    done.store(true, std::memory_order_release);
    producer.join();
    expect(tick_permissions == 1 && elapsed_us(began) >= 25'000,
           "stale/spurious notifications cannot authorize an early modeled tick");
}

void stop_and_generation_revalidation() {
    Signal signal;
    std::atomic<bool> running{true};
    std::atomic<int> generation{7};
    std::atomic<int> offered_generation{6};
    std::atomic<int> permissions{0};
    std::promise<void> entered;
    std::thread owner([&] {
        entered.set_value();
        while (true) {
            const auto before_check = signal.sequence();
            if (!running.load(std::memory_order_acquire)) break;
            if (offered_generation.load(std::memory_order_acquire) == generation.load(std::memory_order_acquire)) {
                permissions.fetch_add(1, std::memory_order_relaxed);
                break;
            }
            (void)signal.wait_usec(1'000'000, before_check);
        }
    });
    entered.get_future().wait();
    for (int i = 0; i < 16; ++i) signal.notify();
    running.store(false, std::memory_order_release);
    signal.notify();
    owner.join();
    expect(permissions.load(std::memory_order_relaxed) == 0,
           "old-generation notifications and stop grant no modeled native work");

    // The signal may be reused after the previous owner has actually joined.
    running.store(true, std::memory_order_release);
    offered_generation.store(7, std::memory_order_release);
    signal.notify();
    const auto observed = signal.sequence();
    expect(offered_generation.load(std::memory_order_acquire) == generation.load(std::memory_order_acquire),
           "generation acceptance remains an external copied predicate");
    expect(signal.wait_usec(0, observed) == Result::deadline, "retired owner leaves no wait claim behind");
}

void concurrent_owner_refusal() {
    Signal signal;
    std::promise<void> entering;
    std::atomic<bool> leave{false};
    std::thread owner([&] {
        entering.set_value();
        while (!leave.load(std::memory_order_acquire)) {
            const auto sequence = signal.sequence();
            if (leave.load(std::memory_order_acquire)) break;
            (void)signal.wait_usec(1'000'000, sequence);
        }
    });
    entering.get_future().wait();
    bool refused = false;
    const auto limit = Clock::now() + 1s;
    while (!refused && Clock::now() < limit) {
        const auto result = signal.wait_usec(250, signal.sequence());
        refused = result == Result::concurrent_wait_refused;
        std::this_thread::sleep_for(200us);
    }
    leave.store(true, std::memory_order_release);
    signal.notify();
    owner.join();
    expect(refused, "a second concurrent waiter is refused without sharing the owner's timer");
    expect(signal.wait_usec(0, signal.sequence()) == Result::deadline,
           "concurrent refusal does not strand the owner claim");
}

void worker_populations_and_retirement() {
    for (int population : {1, 2, 4, 6, 8, 12, 16}) {
        std::vector<std::unique_ptr<Signal>> signals;
        std::vector<std::thread> owners;
        std::vector<std::future<void>> completions;
        std::vector<std::promise<void>> entered(static_cast<std::size_t>(population));
        std::atomic<int> returned{0};
        for (int i = 0; i < population; ++i) {
            signals.push_back(std::make_unique<Signal>());
            completions.push_back(entered[static_cast<std::size_t>(i)].get_future());
        }
        for (int i = 0; i < population; ++i) owners.emplace_back([&, i] {
            auto& signal = *signals[static_cast<std::size_t>(i)];
            const auto observed = signal.sequence();
            entered[static_cast<std::size_t>(i)].set_value();
            if (signal.wait_usec(1'000'000, observed) == Result::notification)
                returned.fetch_add(1, std::memory_order_relaxed);
        });
        for (auto& ready : completions) ready.wait();
        for (auto& signal : signals) signal->notify();
        for (auto& owner : owners) owner.join();
        expect(returned.load(std::memory_order_relaxed) == population,
               "every independent signal/owner completes in the declared worker population");
        // Only now do owning signals and any Windows event/timer handles retire.
    }
    for (int lifetime = 0; lifetime < 256; ++lifetime) {
        auto signal = std::make_unique<Signal>();
        auto* retained = signal.get();
        const auto observed = signal->sequence();
        std::thread owner([=] { (void)retained->wait_usec(50, observed); });
        signal->notify();
        owner.join();
    }
    expect(true, "256 short-lived owners joined before signal destruction");
}

void concurrent_statistics_and_terminal_accounting() {
    Signal signal;
    std::atomic<bool> complete{false};
    std::atomic<std::uint64_t> observations{0};
    std::thread observer([&] {
        while (!complete.load(std::memory_order_acquire)) {
            const auto live = signal.statistics();
            // A live snapshot is intentionally not a coherent transaction.
            // Reading every field under TSan checks the documented race-free
            // observation contract without asserting false live equalities.
            for (const auto counter : live.counters) {
                observations.fetch_xor(counter, std::memory_order_relaxed);
            }
            std::this_thread::sleep_for(50us);
        }
    });
    std::thread notifier([&] {
        while (!complete.load(std::memory_order_acquire)) {
            signal.notify();
            std::this_thread::sleep_for(75us);
        }
    });
    std::thread owner([&] {
        for (int turn = 0; turn < 2000; ++turn) {
            const auto observed = signal.sequence();
            (void)signal.wait_usec(100, observed);
        }
    });
    owner.join();
    complete.store(true, std::memory_order_release);
    notifier.join();
    observer.join();
    const auto terminal = signal.statistics();
    const auto total_results = terminal.get(Counter::returned_deadline) + terminal.get(Counter::returned_notification) +
                               terminal.get(Counter::returned_spurious) + terminal.get(Counter::returned_fallback) +
                               terminal.get(Counter::concurrent_wait_refusals);
    expect(terminal.get(Counter::calls) == 2000 && terminal.get(Counter::completed_calls) == 2000 && total_results == 2000,
           "joined owner and quiescent notifiers account for every completed wait and return kind");
    expect(!terminal.wait_active && terminal.deadline_wait_available,
           "quiescent terminal statistics have no lingering wait claim");
    expect(terminal.get(Counter::requested_total_usec) == 200'000 && terminal.get(Counter::requested_max_usec) == 100,
           "terminal requested wait total and bound are exact");
    expect(terminal.get(Counter::last_call_started_nsec) <= terminal.get(Counter::last_call_completed_nsec) &&
           terminal.get(Counter::call_duration_max_nsec) <= terminal.get(Counter::call_duration_total_nsec),
           "terminal monotonic call duration fields retain their documented ordering");
    expect(terminal.get(Counter::last_wait_started_nsec) <= terminal.get(Counter::last_wait_completed_nsec) &&
           terminal.get(Counter::wait_duration_max_nsec) <= terminal.get(Counter::wait_duration_total_nsec),
           "terminal monotonic API wait duration fields retain their documented ordering");
    expect(terminal.get(Counter::notify_calls) > 0 && terminal.sequence == terminal.get(Counter::notify_calls),
           "quiescent notification sequence matches the actual notification population");
    (void)observations.load(std::memory_order_relaxed);
}

void native_inner_wait_contract(bool retained_poll) {
    const auto relative = [retained_poll](Signal& signal, std::int64_t usec, std::uint64_t sequence,
                                         std::int64_t slice = 250, bool clip = false) {
        return retained_poll ? signal.wait_until_poll_usec(usec, sequence, slice, clip)
                             : signal.wait_until_usec(usec, sequence, slice, clip);
    };
    const auto absolute = [retained_poll](Signal& signal, Clock::time_point deadline, std::uint64_t sequence) {
        return retained_poll ? signal.wait_until_poll(deadline, sequence)
                             : signal.wait_until(deadline, sequence);
    };
    {
        Signal signal;
        const auto sequence = signal.sequence();
        expect(absolute(signal, Clock::now()-1ms, sequence) == Result::deadline,
               "expired absolute inner deadline never renews a pre-entry budget");
        expect(relative(signal, 0, sequence) == Result::deadline && relative(signal, -1, sequence) == Result::deadline,
               "zero and negative native inner budgets do not wait");
        signal.notify();
        expect(relative(signal, 1'000'000, sequence) == Result::notification,
               "notification before native inner entry is retained");
        expect(signal.statistics().get(Counter::calls) == 0,
               "early absolute/sequence returns invent no inner calls or physical work");
    }
    {
        Signal signal;
        const auto began = Clock::now();
        expect(relative(signal, 5'000, signal.sequence()) == Result::deadline && elapsed_us(began) >= 5'000,
               "native inner waits retain the required wall-clock pacing interval");
        const auto stats = signal.statistics();
        const auto calls = stats.get(Counter::calls);
        expect(calls > 0 && stats.get(Counter::completed_calls) == calls &&
               stats.get(Counter::returned_deadline) == calls && !stats.wait_active,
               "quiescent native inner slices account exactly and release the outer claim");
        expect(stats.get(Counter::requested_total_usec) == calls*250 && stats.get(Counter::requested_max_usec) == 250,
               "default inner path requests complete250us slices including the final fraction");
        if (retained_poll) {
            expect(stats.get(Counter::retained_poll_calls) == calls &&
                   stats.get(Counter::retained_poll_requested_total_usec) == calls*250,
                   "retained-helper ablation records every exact production-helper call");
            expect(stats.get(Counter::portable_wait_calls) == 0 && stats.get(Counter::wait_multiple_calls) == 0 &&
                   stats.get(Counter::fallback_calls) == 0,
                   "retained-helper ablation uses no event/CV substitute or inferred fallback");
            expect(stats.get(Counter::retained_poll_duration_max_nsec) <= stats.get(Counter::retained_poll_duration_total_nsec),
                   "retained helper duration maximum is bounded by its total after join");
        } else {
            expect(stats.get(Counter::portable_wait_calls) == calls && stats.get(Counter::retained_poll_calls) == 0,
                   "event-mode portable inner path uses its distinct CV wait mechanism");
        }
    }
    {
        Signal signal;
        const auto began = Clock::now();
        expect(relative(signal, 5'000, signal.sequence(), 50'000, true) == Result::deadline && elapsed_us(began) >= 5'000,
               "explicit clipped-final mode still reaches the unchanged native deadline");
        const auto stats = signal.statistics();
        expect(stats.get(Counter::calls) > 0 && stats.get(Counter::requested_max_usec) <= 5'000 &&
               stats.get(Counter::requested_total_usec) <= stats.get(Counter::calls)*5'000,
               "clipped-final mode ceil-rounds remaining time within its original relative budget");
    }
    {
        Signal signal;
        const auto began = Clock::now();
        expect(relative(signal, 5'000, signal.sequence(), 50'000, false) == Result::deadline && elapsed_us(began) >= 50'000,
               "unclipped final request preserves the declared full slice rather than silently clipping it");
        const auto stats = signal.statistics();
        expect(stats.get(Counter::calls) == 1 && stats.get(Counter::requested_total_usec) == 50'000,
               "one deliberately oversized final slice is independently observable");
    }
    {
        Signal signal;
        const auto sequence = signal.sequence();
        Result result = Result::deadline;
        std::atomic<bool> stopped{false};
        std::thread owner([&] {
            result = relative(signal, 1'000'000, sequence);
            stopped.store(true, std::memory_order_release);
        });
        const auto limit = Clock::now()+500ms;
        while (!signal.statistics().wait_active && !stopped.load(std::memory_order_acquire) && Clock::now() < limit)
            std::this_thread::sleep_for(50us);
        expect(signal.statistics().wait_active, "native inner wait retains outer ownership while sleeping");
        const auto refused = relative(signal, 10'000, signal.sequence());
        expect(refused == Result::concurrent_wait_refused,
               "second native outer owner is refused across the first owner's inner intervals");
        signal.notify(); // Stop remains an external predicate, never a tick permit.
        owner.join();
        expect(result == Result::notification, "notification/stop returns from an active bounded native inner loop");
        expect(!signal.statistics().wait_active && signal.wait_usec(0, signal.sequence()) == Result::deadline,
               "stopped and joined inner owner releases all wait claims before retirement");
    }
}
} // namespace

int main() {
    no_wait_and_retained_signal();
    signal_between_predicate_and_wait();
    signal_during_wait();
    false_notifications_preserve_deadline();
    stop_and_generation_revalidation();
    concurrent_owner_refusal();
    worker_populations_and_retirement();
    concurrent_statistics_and_terminal_accounting();
    native_inner_wait_contract(false);
    native_inner_wait_contract(true);
    std::printf("WORKER_DEADLINE_SIGNAL checks=%d failures=%d production_acceptance=false\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
