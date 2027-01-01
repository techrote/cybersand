#pragma once

#include <algorithm>
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstddef>
#include <cstdint>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <system_error>
#include <thread>
#include <vector>

#if defined(_MSC_VER) && (defined(_M_X64) || defined(_M_IX86))
#include <intrin.h>
#endif

namespace cybersand::detail {

#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
// Standalone lifetime tests can delay a thread before it takes any pool lock
// or borrows dispatch storage. Production builds contain no hook or callback.
struct WorkerPoolTestHooks {
    void* context = nullptr;
    void (*before_first_wait)(void*, std::uint32_t) noexcept = nullptr;
    // A called worker has left its seat but has not yet asked to join.
    void (*before_join)(void*, std::uint32_t) noexcept = nullptr;
    // The host refuses to start this worker's thread (0: refuses none).
    std::uint32_t refused_thread = 0;
};
#endif

// How many threads a dispatch is worth, and how long an idle one stays awake.
// These decide who runs a task, never what it computes.
struct WorkerTeamTuning {
    // After its work a worker watches for the next pass this long, then sleeps.
    // Passes of one tick are mostly closer than this; ticks are not.
    std::uint32_t linger_ns = 50'000;
    // The caller watches this long for the last tasks before it sleeps.
    std::uint32_t caller_linger_ns = 100'000;
    // Another worker joins only if each would still get this much work.
    std::uint32_t awake_share_ns = 3'000, asleep_share_ns = 30'000;
    // Each thread that joins wakes at most this many sleepers.
    std::uint32_t wake_fan = 4;
    // Threads beyond the host's own can only take turns.
    std::uint32_t team_limit = 0;
    // In a dispatch expected to last this long the caller sleeps and leaves
    // its place to a pool thread (0: never).
    std::uint32_t stand_aside_ns = 100'000;
};

// Tasks are always claimed in index order, whatever the options.
struct WorkerDispatchOptions {
    // Choose the team by TeamTrial, from how long the whole dispatch takes. For
    // tasks that wait for one another or differ too much for a mean to say what
    // one more worker is worth.
    bool trial = false;
    // Never more participants than this (0: no limit of its own).
    std::uint32_t most = 0;
};

// Finds the team that finishes one kind of dispatch soonest by trying a
// slightly different one now and then, both in turn so that a changing load
// reaches them alike. Single times scatter widely beside a running game, so a
// trial goes on until the pairs agree well enough, and an unclear one changes
// nothing. A larger team must be clearly faster to be kept; a smaller one only
// as fast. Decides who runs tasks, never what they compute.
class TeamTrial {
public:
    // The team for the next dispatch, at most `most`.
    [[nodiscard]] std::uint32_t next(std::uint32_t most) noexcept {
        most = std::max(most, 1U);
        // Never the whole of a large pool before it has shown that it helps. Also
        // where a small limit held the team down until now: a pool that bursts
        // should not climb from two.
        if (team_ == 0U || (team_ == most_ && most > most_)) {
            team_ = std::max(team_, std::min(most, std::max(kFirstTeam, most / 2U)));
            stop();
        }
        most_ = most;
        if (team_ > most) { team_ = most; stop(); }
        if (other_ > most) stop();
        if (other_ == 0U && rest_ == 0U && most > kLeastTeam) {
            other_ = step(most);
            // At the end of the range there is only one way to go.
            if (other_ == team_) { grow_ = !grow_; other_ = step(most); ++refused_; }
            taken_ = 0U;
            sum_ = squares_ = 0.0;
            least_ = 1.0;
        }
        return other_ != 0U && others_turn(taken_) ? other_ : team_;
    }

    // What the dispatch given by next() took.
    void took(std::uint64_t ns) noexcept {
        const auto sample = static_cast<std::uint32_t>(std::min<std::uint64_t>(ns, 0xFFFFFFFFU));
        if (other_ == 0U || !others_turn(taken_)) watch_load(sample);
        if (other_ == 0U) {
            if (rest_ != 0U) --rest_;
            return;
        }
        (others_turn(taken_) ? pair_other_ : pair_team_) = sample;
        if (++taken_ % 2U != 0U) return;
        // How much longer the other team took, bounded so that one stall of the
        // machine cannot decide a trial.
        const double a = pair_team_, b = pair_other_;
        const double longer = std::clamp(2.0 * (b - a) / std::max(a + b, 1.0), -0.5, 0.5);
        sum_ += longer;
        squares_ += longer * longer;
        least_ = std::min(least_, longer);
        const auto pairs = taken_ / 2U;
        // A team that loses every pair by far is not tried to the end.
        const bool hopeless = pairs >= 2U && least_ > kFarLonger;
        if (pairs < kFewestPairs && !hopeless) return;
        const double mean = sum_ / pairs;
        const double spread = std::sqrt(std::max(squares_ / pairs - mean * mean, 0.0) / (pairs - 1U));
        const double worth = other_ > team_ ? -kGain : kLoss;
        const bool clearly = !hopeless && mean + kSure * spread < worth;
        const bool clearly_not = hopeless || mean - kSure * spread > worth;
        if (!clearly && !clearly_not && pairs < kMostPairs) return;
        if (clearly) {
            team_ = other_;
            refused_ = 0U;
            patience_ = kShortRest;
            expected_ = judged_ = 0U; // measured afresh with the new team
        } else {
            grow_ = !grow_;
            // Neither more nor fewer: look again later, and ever less often.
            if (++refused_ >= 2U) { refused_ = 0U; rest_ = patience_; patience_ = std::min(patience_ * 2U, kLongRest); }
        }
        other_ = 0U;
    }

    [[nodiscard]] std::uint32_t team() const noexcept { return team_; }
    [[nodiscard]] std::uint32_t expected_ns() const noexcept { return expected_; }

private:
    // Two workers always share the work: trying one costs more than it can save.
    static constexpr std::uint32_t kLeastTeam = 2, kFirstTeam = 8, kFewestPairs = 6, kMostPairs = 32, kShortRest = 32, kLongRest = 1024;
    // More workers must save this share of the time, fewer may cost this much.
    static constexpr double kGain = 0.03, kLoss = 0.01, kSure = 1.5, kFarLonger = 0.1;

    // One of each in every pair, but in the order ABBA BAAB: strict alternation
    // would compare the odd phases of a tick with the even ones.
    static bool others_turn(std::uint32_t turn) noexcept { return (std::popcount(turn) & 1) != 0; }
    [[nodiscard]] std::uint32_t step(std::uint32_t most) const noexcept {
        const auto by = std::max(1U, team_ / 4U);
        return grow_ ? std::min(team_ + by, most) : std::max(team_ - by, std::min(team_, kLeastTeam));
    }
    void stop() noexcept { other_ = 0U; rest_ = 0U; }

    // A different load may want a different team, so look again at once.
    void watch_load(std::uint32_t sample) noexcept {
        // One stall of the machine is not a change of load, two long ones are.
        const auto believed = std::min<std::uint64_t>(sample, std::uint64_t{expected_} * 2U);
        expected_ = expected_ == 0U ? sample : static_cast<std::uint32_t>((std::uint64_t{expected_} * 7U + believed) / 8U);
        if (judged_ == 0U) judged_ = expected_;
        if (expected_ / 3U <= judged_ / 2U && judged_ / 3U <= expected_ / 2U) return;
        judged_ = expected_;
        patience_ = kShortRest;
        rest_ = 0U;
    }

    std::uint32_t most_ = 0, team_ = 0, other_ = 0, taken_ = 0, rest_ = 0, patience_ = kShortRest, refused_ = 0;
    std::uint32_t expected_ = 0, judged_ = 0, pair_team_ = 0, pair_other_ = 0;
    double sum_ = 0.0, squares_ = 0.0, least_ = 1.0;
    bool grow_ = false;
};

// Exclusive external owner. Each dispatch borrows its caller's context only
// until this function returns; pool workers never call engine APIs.
//
// N configured workers never mean more than N busy threads. In a short dispatch
// the caller is the first worker and starts at once; in a long one it sleeps
// and a pool thread takes its place. A dispatch calls only as many threads as
// its work is worth, and a thread borrows the context only by joining an open
// dispatch. The caller closes the dispatch once no task is left, so a thread
// that wakes late finds nothing to join and is never waited for.
//
// task_completion_barrier selects the PUBPRES experiment unchanged: N pool
// threads, a sleeping caller, and every task claimed under one mutex.
class PersistentWorkerPool final {
public:
    using TaskFunction = void (*)(void*, std::size_t) noexcept;

    explicit PersistentWorkerPool(std::uint32_t worker_count,
                                  bool task_completion_barrier = false
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                                  , WorkerPoolTestHooks hooks = {}
#endif
                                  , WorkerTeamTuning tuning = {}) : task_completion_barrier_(task_completion_barrier), tuning_(tuning)
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                                    , test_hooks_(hooks)
#endif
    {
        if (worker_count == 0 || worker_count > 256)
            throw std::invalid_argument("persistent pool worker count must be within 1..256");
        const auto host = std::thread::hardware_concurrency();
        const auto limit = tuning_.team_limit != 0U ? tuning_.team_limit : host != 0U ? host : worker_count;
        team_limit_ = std::min(worker_count, limit);
        seats_ = std::make_unique<Seat[]>(worker_count);
        seat_count_ = worker_count;
        try {
            workers_.reserve(worker_count);
            for (std::uint32_t index = 0; index < worker_count; ++index) {
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                if (index != 0 && index == test_hooks_.refused_thread)
                    throw std::system_error(std::make_error_code(std::errc::resource_unavailable_try_again));
#endif
                workers_.emplace_back([this,index] {
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                    if (test_hooks_.before_first_wait != nullptr)
                        test_hooks_.before_first_wait(test_hooks_.context, index);
#endif
                    if (task_completion_barrier_) worker_loop_actual_tasks(index);
                    else worker_loop_team(index);
                });
            }
        } catch (...) {
            // A throwing constructor does not run our destructor. Wake/join
            // the already-started prefix while mutex/CVs and state still live;
            // jthread's stop token alone cannot wake this predicate-based wait.
            stop_and_join();
            throw;
        }
    }

    ~PersistentWorkerPool() { stop_and_join(); }

    PersistentWorkerPool(const PersistentWorkerPool&) = delete;
    PersistentWorkerPool& operator=(const PersistentWorkerPool&) = delete;

    void dispatch(std::size_t task_count, void* context, TaskFunction function, WorkerDispatchOptions options = {}) {
        if (task_count == 0) return;
        if (function == nullptr)
            throw std::invalid_argument("persistent pool task function must be present");
        // The World owns one dispatch at a time. Refuse accidental overlap or
        // callback re-entry BEFORE replacing storage still borrowed by tasks.
        // Waiting here would deadlock a task which re-enters its own pool.
        if (dispatching_.test_and_set(std::memory_order_acquire))
            throw std::logic_error("persistent pool already has an active dispatch");
        struct DispatchOwnership {
            std::atomic_flag& flag;
            ~DispatchOwnership() { flag.clear(std::memory_order_release); }
        } ownership{dispatching_};
        for (auto& mask:participants_) mask.store(0,std::memory_order_relaxed);
        if (task_completion_barrier_) dispatch_actual_tasks(task_count, context, function, options);
        else dispatch_team(task_count, context, function, options);
        // Both modes report completed real tasks only. These owner-only
        // counters are observation, never admission or physical authority.
        ++completed_dispatches_;
        completed_tasks_ += task_count;
    }

    // Distinct threads, the caller included, that ran a task of the last dispatch.
    [[nodiscard]] std::uint32_t participating_workers() const noexcept {
        std::uint32_t count=0;
        for (const auto& mask:participants_)
            count+=static_cast<std::uint32_t>(std::popcount(mask.load(std::memory_order_relaxed)));
        return count;
    }

    // RAMCACHE's owner-side residency estimate includes the selected pool's
    // actual object and allocated thread handles; thread stacks stay separate.
    [[nodiscard]] std::size_t resident_storage_bytes() const noexcept {
        return sizeof(*this) + workers_.capacity() * sizeof(std::jthread) + seat_count_ * sizeof(Seat);
    }

    [[nodiscard]] std::uint64_t completed_dispatches() const noexcept { return completed_dispatches_; }
    [[nodiscard]] std::uint64_t completed_tasks() const noexcept { return completed_tasks_; }

private:
    using Clock = std::chrono::steady_clock;
    static constexpr std::uint32_t kAwake = 0, kCalled = 1, kAsleep = 2;
    // The gate: who may join, and how many have. The team stands in it, so a
    // thread called for an earlier dispatch cannot enlarge a smaller later one.
    static constexpr std::uint32_t kOpen = 1U << 31U, kCallerAsleep = 1U << 30U, kTeamShift = 12U, kJoined = (1U << kTeamShift) - 1U;

    // Keeps what different threads write apart by a full cache line. Padding, not
    // alignas: over-aligned allocation imports CXXABI_1.3.11, above this
    // project's Linux runtime floor.
    struct Separation { std::array<std::byte, 64> line; };

    // One per worker, so waking a few never disturbs the rest.
    struct Seat {
        std::atomic<std::uint32_t> state{kAwake};
        std::mutex mutex;
        std::condition_variable called;
        [[maybe_unused]] Separation after{};
    };
    // What earlier dispatches of one function say about the next.
    struct TaskCost {
        TaskFunction function = nullptr;
        std::uint64_t ns = 0; // mean per task
        TeamTrial trial;
    };

    static void relax() noexcept {
#if defined(_MSC_VER) && (defined(_M_X64) || defined(_M_IX86))
        _mm_pause();
#elif defined(__x86_64__) || defined(__i386__)
        __builtin_ia32_pause();
#elif defined(__aarch64__)
        __asm__ __volatile__("yield");
#endif
    }

    // Watch for a bounded time. Reads the clock only now and then.
    template <typename Ready>
    static bool linger(std::uint32_t nanoseconds, Ready ready) noexcept {
        if (ready()) return true;
        if (nanoseconds == 0U) return false;
        const auto until = Clock::now() + std::chrono::nanoseconds(nanoseconds);
        do {
            for (unsigned turn = 0; turn < 16U; ++turn) {
                relax();
                if (ready()) return true;
            }
        } while (Clock::now() < until);
        return false;
    }

    void stop_and_join() noexcept {
        {
            std::lock_guard lock(mutex_);
            stopping_.store(true, std::memory_order_release);
        }
        start_condition_.notify_all();
        for (std::uint32_t index = 0; index < seat_count_; ++index) call(seats_[index]);
        workers_.clear();
    }

    // Returns whether the worker had to be woken.
    static bool call(Seat& seat) noexcept {
        if (seat.state.exchange(kCalled, std::memory_order_acq_rel) != kAsleep) return false;
        // It announced its sleep under this mutex and has it until it waits.
        { std::lock_guard lock(seat.mutex); }
        seat.called.notify_one();
        return true;
    }

    static void await_call(Seat& seat, std::uint32_t linger_ns) noexcept {
        const auto called = [&seat] { return seat.state.load(std::memory_order_relaxed) == kCalled; };
        if (!linger(linger_ns, called)) {
            std::unique_lock lock(seat.mutex);
            auto awake = kAwake;
            if (seat.state.compare_exchange_strong(awake, kAsleep, std::memory_order_acq_rel))
                seat.called.wait(lock, called);
        }
        seat.state.exchange(kAwake, std::memory_order_acq_rel);
    }

    // Call the next seats of this team. An awake one costs a store, a sleeper
    // a system call, so whoever joins shares the waking.
    void call_more() noexcept {
        for (std::uint32_t woken = 0; woken < tuning_.wake_fan;) {
            if (next_task_.load(std::memory_order_relaxed) >= task_count_) return;
            const auto seat = next_seat_.fetch_add(1, std::memory_order_relaxed);
            if (seat >= team_) return;
            if (call(seats_[seat])) ++woken;
        }
    }

    std::size_t run_tasks(std::uint32_t worker_index) noexcept {
        std::size_t ran = 0;
        for (;;) {
            const auto task = next_task_.fetch_add(1, std::memory_order_relaxed);
            if (task >= task_count_) return ran;
            if (ran++ == 0) participate(worker_index);
            function_(context_, task);
        }
    }

    void participate(std::uint32_t worker_index) noexcept {
        participants_[worker_index/64U].fetch_or(
            std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
    }

    TaskCost& cost_of(TaskFunction function) noexcept {
        for (auto& cost : costs_) if (cost.function == function) return cost;
        auto& cost = costs_[next_cost_++ % costs_.size()];
        cost = {};
        cost.function = function;
        return cost;
    }

    // The caller and one more always share a dispatch of several tasks. Each
    // further thread must be worth calling. An unknown task may be a large one.
    std::uint32_t team_for(std::size_t task_count, std::uint64_t task_ns, std::uint32_t most) const noexcept {
        if (most <= 2U || task_ns == 0U) return most;
        const auto work = task_ns * task_count;
        std::uint32_t team = 2;
        for (; team < most; ++team) {
            const bool asleep = seats_[team].state.load(std::memory_order_relaxed) == kAsleep;
            if (work / (team + 1U) < (asleep ? tuning_.asleep_share_ns : tuning_.awake_share_ns)) break;
        }
        return team;
    }

    void dispatch_team(std::size_t task_count, void* context, TaskFunction function, WorkerDispatchOptions options) noexcept {
        auto& cost = cost_of(function);
        auto most = static_cast<std::uint32_t>(std::min<std::size_t>(task_count, team_limit_));
        if (options.most != 0U) most = std::min(most, options.most);
        // Closed and empty: no thread reads these until the gate opens.
        context_ = context;
        function_ = function;
        task_count_ = task_count;
        team_ = options.trial ? cost.trial.next(most) : team_for(task_count, cost.ns, most);
        const auto expected = options.trial ? cost.trial.expected_ns() : cost.ns * task_count / team_;
        const bool aside = team_ > 1U && tuning_.stand_aside_ns != 0U && expected >= tuning_.stand_aside_ns;
        next_task_.store(0, std::memory_order_relaxed);
        next_seat_.store(aside ? 0U : 1U, std::memory_order_relaxed);
        const auto begin = Clock::now();
        if (team_ > 1U) {
            gate_.store(kOpen | (aside ? kCallerAsleep : 0U) | team_ << kTeamShift, std::memory_order_release);
            call_more();
        }
        std::size_t ran = 0;
        if (aside) {
            std::unique_lock lock(mutex_);
            done_condition_.wait(lock, [this] {
                return next_task_.load(std::memory_order_relaxed) >= task_count_ &&
                       (gate_.load(std::memory_order_acquire) & kJoined) == 0U;
            });
        } else ran = run_tasks(0);
        const auto own = Clock::now();
        if (team_ > 1U) close_and_wait(aside ? 0U : tuning_.caller_linger_ns);
        const auto ns = [begin](Clock::time_point end) {
            return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(end - begin).count());
        };
        if (options.trial) cost.trial.took(ns(Clock::now()));
        else if (aside || ran != 0U) {
            const auto each = (aside ? ns(own) * team_ / task_count : ns(own) / ran) + 1U;
            cost.ns = cost.ns == 0U ? each : (cost.ns * 3U + each) / 4U;
        }
    }

    // Every task is claimed. Nobody else may join; wait for those who did.
    void close_and_wait(std::uint32_t linger_ns) noexcept {
        if ((gate_.fetch_and(~(kOpen | kCallerAsleep), std::memory_order_acq_rel) & kJoined) == 0U) return;
        const auto left = [this] { return (gate_.load(std::memory_order_acquire) & kJoined) == 0U; };
        if (linger(linger_ns, left)) return;
        std::unique_lock lock(mutex_);
        if ((gate_.fetch_or(kCallerAsleep, std::memory_order_acq_rel) & kJoined) != 0U)
            done_condition_.wait(lock, left);
    }

    void worker_loop_team(std::uint32_t worker_index) noexcept {
        auto& seat = seats_[worker_index];
        for (;;) {
            await_call(seat, tuning_.linger_ns);
            if (stopping_.load(std::memory_order_acquire)) return;
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
            if (test_hooks_.before_join != nullptr) test_hooks_.before_join(test_hooks_.context, worker_index);
#endif
            // Joining is the only way to borrow the context. A late thread may
            // join a newer dispatch than the one that called it, never an old one.
            auto gate = gate_.load(std::memory_order_relaxed);
            // The first place is the caller's unless it stands aside.
            const auto place = [worker_index](std::uint32_t g) {
                return (g & kOpen) != 0U && worker_index < (g & ~(kOpen | kCallerAsleep)) >> kTeamShift &&
                       (worker_index != 0U || (g & kCallerAsleep) != 0U);
            };
            while (place(gate) &&
                   !gate_.compare_exchange_weak(gate, gate + 1U, std::memory_order_acq_rel, std::memory_order_relaxed)) {}
            if (!place(gate)) continue;
            call_more();
            (void)run_tasks(worker_index);
            // No task, context or statistics access may follow this edge.
            if ((gate_.fetch_sub(1U, std::memory_order_acq_rel) & (kCallerAsleep | kJoined)) == (kCallerAsleep | 1U)) {
                { std::lock_guard lock(mutex_); }
                done_condition_.notify_one();
            }
        }
    }

    void dispatch_actual_tasks(std::size_t task_count, void* context, TaskFunction function, WorkerDispatchOptions options) {
        {
            std::lock_guard lock(mutex_);
            context_ = context;
            function_ = function;
            task_count_ = task_count;
            tasks_remaining_ = task_count;
            next_claim_ = 0;
            most_claimants_ = options.most != 0U ? options.most : seat_count_;
        }
        start_condition_.notify_all();
        std::unique_lock lock(mutex_);
        done_condition_.wait(lock, [this] { return tasks_remaining_ == 0; });
    }

    // Under the mutex: this worker has claimed before, or there is room for one more.
    [[nodiscard]] bool may_claim(std::uint32_t worker_index) const noexcept {
        return participating_workers() < most_claimants_ ||
               (participants_[worker_index/64U].load(std::memory_order_relaxed) >> (worker_index%64U) & 1U) != 0U;
    }

    // A worker can borrow context only while atomically claiming one real
    // task from the CURRENT dispatch under this mutex. It holds no context
    // across an idle wait and cannot claim retired work after a late wake.
    void worker_loop_actual_tasks(std::uint32_t worker_index) noexcept {
        std::unique_lock lock(mutex_);
        for (;;) {
            start_condition_.wait(lock, [this, worker_index] {
                return stopping_.load(std::memory_order_relaxed) || (next_claim_ < task_count_ && may_claim(worker_index));
            });
            if (stopping_.load(std::memory_order_relaxed)) return;
            const auto task = next_claim_++;
            const auto function = function_;
            void* const context = context_;
            participate(worker_index);
            lock.unlock();
            function(context, task);
            // No task/context access, destructor or statistics write may be
            // moved after this completion edge. The caller acquires the SAME
            // mutex after every task returned before reusing its storage.
            lock.lock();
            if (--tasks_remaining_ == 0) done_condition_.notify_one();
        }
    }

    const bool task_completion_barrier_;
    const WorkerTeamTuning tuning_;
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
    const WorkerPoolTestHooks test_hooks_;
#endif
    std::uint32_t team_limit_ = 1, seat_count_ = 0;
    std::unique_ptr<Seat[]> seats_;
    std::vector<std::jthread> workers_;
    // Read by every joined worker, written only while the gate is shut.
    void* context_ = nullptr;
    TaskFunction function_ = nullptr;
    std::size_t task_count_ = 0;
    std::uint32_t team_ = 1;
    // Kept apart: all three change under many threads at once.
    [[maybe_unused]] Separation before_claims_{};
    std::atomic<std::size_t> next_task_{0};
    [[maybe_unused]] Separation before_gate_{};
    std::atomic<std::uint32_t> gate_{0};
    std::atomic<std::uint32_t> next_seat_{0};
    std::array<std::atomic<std::uint64_t>,4> participants_{};
    [[maybe_unused]] Separation before_mutex_{};
    std::mutex mutex_;
    std::condition_variable start_condition_;
    std::condition_variable done_condition_;
    std::atomic<bool> stopping_{false};
    std::atomic_flag dispatching_ = ATOMIC_FLAG_INIT;
    std::array<TaskCost,16> costs_{};
    std::size_t next_cost_ = 0;
    std::uint64_t completed_dispatches_ = 0, completed_tasks_ = 0;
    std::size_t tasks_remaining_ = 0, next_claim_ = 0;
    std::uint32_t most_claimants_ = 0;
};

}  // namespace cybersand::detail
