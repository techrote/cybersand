#pragma once

#include <algorithm>
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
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
    // Start the tasks that took longest last time first, once each worker has
    // this much work (0: never). A long task begun last keeps all others idle.
    std::uint32_t longest_first_ns = 100'000;
    // With this much work for each worker the caller sleeps and leaves its
    // place to a pool thread (0: never). See dispatch_long.
    std::uint32_t stand_aside_ns = 100'000;
};

// Exclusive external owner. Each dispatch borrows its caller's context only
// until this function returns; pool workers never call engine APIs.
//
// N configured workers are the calling thread and N-1 pool threads. A dispatch
// calls only as many threads as its work is worth, and a thread borrows the
// context only by joining an open dispatch. The caller closes the dispatch
// once no task is left, so a thread that wakes late finds nothing to join and
// is never waited for.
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

    void dispatch(std::size_t task_count, void* context, TaskFunction function) {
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
        if (task_completion_barrier_) dispatch_actual_tasks(task_count, context, function);
        else dispatch_team(task_count, context, function);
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
    static constexpr std::uint32_t kOpen = 1U << 31U, kCallerAsleep = 1U << 30U, kJoined = kCallerAsleep - 1U;

    // One per worker, so waking a few never disturbs the rest.
    struct alignas(64) Seat {
        std::atomic<std::uint32_t> state{kAwake};
        std::mutex mutex;
        std::condition_variable called;
    };
    // What a kind of dispatch took last time: a mean per task, and each task.
    static constexpr std::size_t kTimedTasks = 512;
    struct TaskCost {
        TaskFunction function = nullptr;
        std::uint64_t ns = 0;
        std::size_t timed = 0;
        std::array<std::uint32_t,kTimedTasks> each{};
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
        auto from = timed_ != nullptr ? Clock::now() : Clock::time_point{};
        for (;;) {
            const auto claim = next_task_.fetch_add(1, std::memory_order_relaxed);
            if (claim >= task_count_) return ran;
            if (ran++ == 0) participate(worker_index);
            const auto task = ordered_ ? std::size_t{order_[claim]} : claim;
            function_(context_, task);
            if (timed_ == nullptr) continue;
            const auto now = Clock::now();
            timed_[task] = static_cast<std::uint32_t>(std::min<std::int64_t>(
                std::chrono::duration_cast<std::chrono::nanoseconds>(now - from).count(), 0xFFFFFFFF));
            from = now;
        }
    }

    void participate(std::uint32_t worker_index) noexcept {
        participants_[worker_index/64U].fetch_or(
            std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
    }

    TaskCost& cost_of(TaskFunction function) noexcept {
        for (auto& cost : costs_) if (cost.function == function) return cost;
        auto& cost = costs_[next_cost_++ % costs_.size()];
        cost.function = function;
        cost.ns = 0;
        cost.timed = 0;
        return cost;
    }

    // The caller and one more always share a dispatch of several tasks. Each
    // further thread must be worth calling. An unknown task may be a large one.
    std::uint32_t team_for(std::size_t task_count, std::uint64_t task_ns) const noexcept {
        const auto most = static_cast<std::uint32_t>(std::min<std::size_t>(task_count, team_limit_));
        if (most <= 2U || task_ns == 0U) return most;
        const auto work = task_ns * task_count;
        std::uint32_t team = 2;
        for (; team < most; ++team) {
            const bool asleep = seats_[team].state.load(std::memory_order_relaxed) == kAsleep;
            if (work / (team + 1U) < (asleep ? tuning_.asleep_share_ns : tuning_.awake_share_ns)) break;
        }
        return team;
    }

    // Any order gives the same results; this one shortens the wait at the end.
    void order_tasks(TaskCost& cost) noexcept {
        const bool worth = tuning_.longest_first_ns != 0U && task_count_ > team_ && task_count_ <= kTimedTasks &&
                           team_ > 1U && cost.ns * task_count_ / team_ >= tuning_.longest_first_ns;
        ordered_ = worth && cost.timed == task_count_;
        if (ordered_) {
            for (std::size_t i = 0; i < task_count_; ++i) order_[i] = static_cast<std::uint16_t>(i);
            std::sort(order_.begin(), order_.begin() + static_cast<std::ptrdiff_t>(task_count_),
                      [&each = cost.each](std::uint16_t a, std::uint16_t b) { return each[a] != each[b] ? each[a] > each[b] : a < b; });
        }
        timed_ = worth ? cost.each.data() : nullptr;
        cost.timed = worth ? task_count_ : 0U;
    }

    void dispatch_team(std::size_t task_count, void* context, TaskFunction function) noexcept {
        auto& cost = cost_of(function);
        // Closed and empty: no thread reads these until the gate opens.
        context_ = context;
        function_ = function;
        task_count_ = task_count;
        team_ = team_for(task_count, cost.ns);
        order_tasks(cost);
        next_task_.store(0, std::memory_order_relaxed);
        const bool aside = tuning_.stand_aside_ns != 0U && team_ > 1U && timed_ != nullptr &&
                           cost.ns * task_count / team_ >= tuning_.stand_aside_ns;
        next_seat_.store(aside ? 0U : 1U, std::memory_order_relaxed);
        if (aside) {
            gate_.store(kOpen | kCallerAsleep, std::memory_order_release);
            call_more();
            {
                std::unique_lock lock(mutex_);
                done_condition_.wait(lock, [this] {
                    return next_task_.load(std::memory_order_relaxed) >= task_count_ &&
                           (gate_.load(std::memory_order_acquire) & kJoined) == 0U;
                });
            }
            close_and_wait(0U);
            std::uint64_t sum = 0;
            for (std::size_t i = 0; i < task_count; ++i) sum += cost.each[i];
            cost.ns = sum / task_count + 1U;
            return;
        }
        if (team_ > 1U) {
            gate_.store(kOpen, std::memory_order_release);
            call_more();
        }
        const auto begin = Clock::now();
        const auto ran = run_tasks(0);
        if (ran != 0) {
            const auto ns = static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
                Clock::now() - begin).count()) / ran + 1U;
            cost.ns = cost.ns == 0U ? ns : (cost.ns * 3U + ns) / 4U;
        }
        if (team_ > 1U) close_and_wait(tuning_.caller_linger_ns);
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
            while ((gate & kOpen) != 0U &&
                   !gate_.compare_exchange_weak(gate, gate + 1U, std::memory_order_acq_rel, std::memory_order_relaxed)) {}
            if ((gate & kOpen) == 0U) continue;
            call_more();
            (void)run_tasks(worker_index);
            // No task, context or statistics access may follow this edge.
            if ((gate_.fetch_sub(1U, std::memory_order_acq_rel) & ~kOpen) == (kCallerAsleep | 1U)) {
                { std::lock_guard lock(mutex_); }
                done_condition_.notify_one();
            }
        }
    }

    void dispatch_actual_tasks(std::size_t task_count, void* context, TaskFunction function) {
        {
            std::lock_guard lock(mutex_);
            context_ = context;
            function_ = function;
            task_count_ = task_count;
            tasks_remaining_ = task_count;
            next_claim_ = 0;
        }
        start_condition_.notify_all();
        std::unique_lock lock(mutex_);
        done_condition_.wait(lock, [this] { return tasks_remaining_ == 0; });
    }

    // A worker can borrow context only while atomically claiming one real
    // task from the CURRENT dispatch under this mutex. It holds no context
    // across an idle wait and cannot claim retired work after a late wake.
    void worker_loop_actual_tasks(std::uint32_t worker_index) noexcept {
        std::unique_lock lock(mutex_);
        for (;;) {
            start_condition_.wait(lock, [this] {
                return stopping_.load(std::memory_order_relaxed) || next_claim_ < task_count_;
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
    bool ordered_ = false;
    std::uint32_t* timed_ = nullptr;
    std::array<std::uint16_t,kTimedTasks> order_{};
    // Each on its own line: all three change under many threads at once.
    alignas(64) std::atomic<std::size_t> next_task_{0};
    alignas(64) std::atomic<std::uint32_t> gate_{0};
    std::atomic<std::uint32_t> next_seat_{0};
    std::array<std::atomic<std::uint64_t>,4> participants_{};
    alignas(64) std::mutex mutex_;
    std::condition_variable start_condition_;
    std::condition_variable done_condition_;
    std::atomic<bool> stopping_{false};
    std::atomic_flag dispatching_ = ATOMIC_FLAG_INIT;
    std::array<TaskCost,16> costs_{};
    std::size_t next_cost_ = 0;
    std::uint64_t completed_dispatches_ = 0, completed_tasks_ = 0;
    std::size_t tasks_remaining_ = 0, next_claim_ = 0;
};

}  // namespace cybersand::detail
