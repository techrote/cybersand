#pragma once

#include <array>
#include <atomic>
#include <bit>
#include <condition_variable>
#include <cstddef>
#include <cstdint>
#include <mutex>
#include <stdexcept>
#include <thread>
#include <vector>
#include "cybersand/performance_lab.hpp"

namespace cybersand::detail {

#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
// Standalone lifetime tests can delay a thread before it takes any pool lock
// or borrows dispatch storage. Production builds contain no hook or callback.
struct WorkerPoolTestHooks {
    void* context = nullptr;
    void (*before_first_wait)(void*, std::uint32_t) noexcept = nullptr;
};
#endif

// Exclusive external owner. Each dispatch borrows its caller's context only
// until this function returns; pool workers never call engine APIs.
class PersistentWorkerPool final {
public:
    using TaskFunction = void (*)(void*, std::size_t) noexcept;

    explicit PersistentWorkerPool(std::uint32_t worker_count,
                                  bool task_completion_barrier = false
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                                  , WorkerPoolTestHooks hooks = {}
#endif
                                  ) : task_completion_barrier_(task_completion_barrier)
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                                    , test_hooks_(hooks)
#endif
    {
        if (worker_count == 0 || worker_count > 256)
            throw std::invalid_argument("persistent pool worker count must be within 1..256");
        try {
            workers_.reserve(worker_count);
            for (std::uint32_t index = 0; index < worker_count; ++index) {
                workers_.emplace_back([this,index] {
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
                    if (test_hooks_.before_first_wait != nullptr)
                        test_hooks_.before_first_wait(test_hooks_.context, index);
#endif
                    if (task_completion_barrier_) worker_loop_actual_tasks(index);
                    else worker_loop_all_workers(index);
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
#if defined(CYBERSAND_PERFORMANCE_LAB)
        const auto lab_started = performance_lab_now_ns();
#endif
        {
            std::lock_guard lock(mutex_);
#if defined(CYBERSAND_PERFORMANCE_LAB)
            for (std::size_t i = 0; i < workers_.size(); ++i) lab_workers_[i] = {};
            lab_open_tasks_.store(0, std::memory_order_relaxed);
            lab_peak_tasks_.store(0, std::memory_order_relaxed);
#endif
            context_ = context;
            function_ = function;
            task_count_ = task_count;
            next_task_.store(0, std::memory_order_relaxed);
            workers_remaining_ = workers_.size();
            tasks_remaining_ = task_count;
            next_claim_ = 0;
            for (auto& mask:participants_) mask.store(0,std::memory_order_relaxed);
            ++generation_;
        }
        start_condition_.notify_all();

        std::unique_lock lock(mutex_);
#if defined(CYBERSAND_PERFORMANCE_LAB)
        const auto lab_wait_started = performance_lab_now_ns();
#endif
        done_condition_.wait(lock, [this] {
            return task_completion_barrier_ ? tasks_remaining_ == 0 : workers_remaining_ == 0;
        });
#if defined(CYBERSAND_PERFORMANCE_LAB)
        const auto lab_completed = performance_lab_now_ns();
        ++lab_totals_.dispatches;
        lab_totals_.tasks += task_count;
        lab_totals_.dispatch_ns += lab_completed - lab_started;
        lab_totals_.owner_wait_ns += lab_completed - lab_wait_started;
        lab_totals_.configured_workers = static_cast<std::uint32_t>(workers_.size());
        const auto peak = lab_peak_tasks_.load(std::memory_order_relaxed);
        if (peak > lab_totals_.maximum_open_tasks) lab_totals_.maximum_open_tasks = peak;
        auto first = lab_completed;
        auto last = lab_started;
        for (std::size_t i = 0; i < workers_.size(); ++i) {
            const auto& worker = lab_workers_[i];
            lab_totals_.task_wall_ns += worker.task_ns;
            if (worker.maximum_task_ns > lab_totals_.maximum_task_ns)
                lab_totals_.maximum_task_ns = worker.maximum_task_ns;
            if (worker.first_ns != 0 && worker.first_ns < first) first = worker.first_ns;
            if (worker.last_ns > last) last = worker.last_ns;
        }
        lab_totals_.first_task_delay_ns += first - lab_started;
        lab_totals_.completion_tail_ns += lab_completed - last;
        lab_totals_.reduction_ns += performance_lab_now_ns() - lab_completed;
#endif
        // Both modes report completed real tasks only. These owner-only
        // counters are observation, never admission or physical authority.
        ++completed_dispatches_;
        completed_tasks_ += task_count;
    }

    [[nodiscard]] std::uint32_t participating_workers() const noexcept {
        std::uint32_t count=0;
        for (const auto& mask:participants_)
            count+=static_cast<std::uint32_t>(std::popcount(mask.load(std::memory_order_relaxed)));
        return count;
    }

    // RAMCACHE's owner-side residency estimate includes the selected pool's
    // actual object and allocated thread handles; thread stacks stay separate.
    [[nodiscard]] std::size_t resident_storage_bytes() const noexcept {
        return sizeof(*this) + workers_.capacity() * sizeof(std::jthread);
    }

    [[nodiscard]] std::uint64_t completed_dispatches() const noexcept { return completed_dispatches_; }
    [[nodiscard]] std::uint64_t completed_tasks() const noexcept { return completed_tasks_; }
#if defined(CYBERSAND_PERFORMANCE_LAB)
    [[nodiscard]] PerformanceLabPoolTiming performance_lab_timing() const noexcept {
        return lab_totals_;
    }
#endif

private:
#if defined(CYBERSAND_PERFORMANCE_LAB)
    struct LabWorkerTiming {
        std::uint64_t task_ns = 0, first_ns = 0, last_ns = 0, maximum_task_ns = 0;
    };
    void lab_execute(std::uint32_t worker, TaskFunction function,
                     void* context, std::size_t task) noexcept {
        const auto start = performance_lab_now_ns();
        const auto open = lab_open_tasks_.fetch_add(1, std::memory_order_relaxed) + 1;
        auto peak = lab_peak_tasks_.load(std::memory_order_relaxed);
        while (open > peak && !lab_peak_tasks_.compare_exchange_weak(
                   peak, open, std::memory_order_relaxed)) {}
        function(context, task);
        const auto end = performance_lab_now_ns();
        lab_open_tasks_.fetch_sub(1, std::memory_order_relaxed);
        auto& row = lab_workers_[worker];
        row.task_ns += end - start;
        if (row.first_ns == 0) row.first_ns = start;
        row.last_ns = end;
        if (end - start > row.maximum_task_ns) row.maximum_task_ns = end - start;
        // Every write precedes the existing completion edge in BOTH modes.
        // Open task spans can overlap while threads are preempted; that is not
        // proof of simultaneous CPU execution, nor sampled CPU utilization.
    }
    std::array<LabWorkerTiming, 256> lab_workers_{};
    std::atomic<std::uint32_t> lab_open_tasks_{0}, lab_peak_tasks_{0};
    PerformanceLabPoolTiming lab_totals_{};
#endif
    void stop_and_join() noexcept {
        {
            std::lock_guard lock(mutex_);
            stopping_ = true;
            ++generation_;
        }
        start_condition_.notify_all();
        workers_.clear();
    }

    // Frozen control: every awakened worker borrows the dispatch's context,
    // so even an idle worker must acknowledge before that context can retire.
    void worker_loop_all_workers(std::uint32_t worker_index) noexcept {
        std::uint64_t observed_generation = 0;
        for (;;) {
            TaskFunction function = nullptr;
            void* context = nullptr;
            std::size_t task_count = 0;
            {
                std::unique_lock lock(mutex_);
                start_condition_.wait(lock, [this, &observed_generation] {
                    return stopping_ || generation_ != observed_generation;
                });
                if (stopping_) return;
                observed_generation = generation_;
                function = function_;
                context = context_;
                task_count = task_count_;
            }

            bool participated=false;
            for (;;) {
                const auto task = next_task_.fetch_add(1, std::memory_order_relaxed);
                if (task >= task_count) break;
                if (!participated) {
                    participants_[worker_index/64U].fetch_or(std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
                    participated=true;
                }
#if defined(CYBERSAND_PERFORMANCE_LAB)
                lab_execute(worker_index, function, context, task);
#else
                function(context, task);
#endif
            }
            {
                std::lock_guard lock(mutex_);
                if (--workers_remaining_ == 0) done_condition_.notify_one();
            }
        }
    }

    // A worker can borrow context only while atomically claiming one real
    // task from the CURRENT dispatch under this mutex. It holds no context
    // across an idle wait and cannot claim retired work after a late wake.
    void worker_loop_actual_tasks(std::uint32_t worker_index) noexcept {
        std::unique_lock lock(mutex_);
        for (;;) {
            start_condition_.wait(lock, [this] {
                return stopping_ || next_claim_ < task_count_;
            });
            if (stopping_) return;
            const auto task = next_claim_++;
            const auto function = function_;
            void* const context = context_;
            participants_[worker_index/64U].fetch_or(
                std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
            lock.unlock();
#if defined(CYBERSAND_PERFORMANCE_LAB)
            lab_execute(worker_index, function, context, task);
#else
            function(context, task);
#endif
            // No task/context access, destructor or statistics write may be
            // moved after this completion edge. The caller acquires the SAME
            // mutex after every task returned before reusing its storage.
            lock.lock();
            if (--tasks_remaining_ == 0) done_condition_.notify_one();
        }
    }

    const bool task_completion_barrier_;
#if defined(CYBERSAND_WORKER_POOL_TEST_HOOKS)
    const WorkerPoolTestHooks test_hooks_;
#endif
    std::vector<std::jthread> workers_;
    std::mutex mutex_;
    std::condition_variable start_condition_;
    std::condition_variable done_condition_;
    std::atomic<std::size_t> next_task_{0};
    std::atomic_flag dispatching_ = ATOMIC_FLAG_INIT;
    std::array<std::atomic<std::uint64_t>,4> participants_{};
    std::uint64_t generation_ = 0;
    std::uint64_t completed_dispatches_ = 0, completed_tasks_ = 0;
    std::size_t task_count_ = 0;
    std::size_t workers_remaining_ = 0;
    std::size_t tasks_remaining_ = 0, next_claim_ = 0;
    void* context_ = nullptr;
    TaskFunction function_ = nullptr;
    bool stopping_ = false;
};

}  // namespace cybersand::detail
