// Exercise the production class, including deterministic delayed idle workers.
// This tests lifetime/completion, not physical simulation or performance.
#define CYBERSAND_WORKER_POOL_TEST_HOOKS
#include "../src/persistent_worker_pool.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdio>
#include <memory>
#include <stdexcept>
#include <string>
#include <system_error>

namespace {
using cybersand::detail::PersistentWorkerPool;
using cybersand::detail::TeamTrial;
using cybersand::detail::WorkerPoolTestHooks;
using cybersand::detail::WorkerTeamTuning;
using namespace std::chrono_literals;
unsigned checks = 0;

void require(bool condition, const char* message) {
    ++checks;
    if (!condition) throw std::runtime_error(message);
}

struct Signal {
    std::mutex mutex;
    std::condition_variable condition;
    bool value = false;
    void set() {
        { std::lock_guard lock(mutex); value = true; }
        condition.notify_all();
    }
    bool wait(std::chrono::milliseconds timeout = 5000ms) {
        std::unique_lock lock(mutex);
        return condition.wait_for(lock, timeout, [this] { return value; });
    }
};

struct DelayedWorkers {
    std::mutex mutex;
    std::condition_variable condition;
    std::uint32_t arrived = 0;
    bool released = false;
    static void before_wait(void* raw, std::uint32_t worker) noexcept {
        if (worker == 0) return;
        auto& state = *static_cast<DelayedWorkers*>(raw);
        std::unique_lock lock(state.mutex);
        ++state.arrived;
        state.condition.notify_all();
        state.condition.wait(lock, [&state] { return state.released; });
    }
    bool ready(std::uint32_t count) {
        std::unique_lock lock(mutex);
        return condition.wait_for(lock, 5000ms, [this,count] { return arrived == count; });
    }
    void release() {
        { std::lock_guard lock(mutex); released = true; }
        condition.notify_all();
    }
    ~DelayedWorkers() { release(); }
    WorkerPoolTestHooks hooks() { return {this, before_wait, nullptr, 0}; }
};

constexpr std::size_t kCapacity = 257;
struct Batch {
    std::array<std::atomic<std::uint32_t>,kCapacity> visits{};
    std::array<std::uint64_t,kCapacity> outputs{};
    std::atomic<bool> error{false};
    std::size_t count = 0;
    std::uint64_t generation = 0;
    static void run(void* raw, std::size_t task) noexcept {
        auto& batch = *static_cast<Batch*>(raw);
        if (task >= batch.count || task >= kCapacity) {
            batch.error.store(true, std::memory_order_relaxed);
            return;
        }
        if (batch.visits[task].fetch_add(1, std::memory_order_relaxed) != 0) {
            batch.error.store(true, std::memory_order_relaxed);
            return;
        }
        batch.outputs[task] = (batch.generation << 32U) ^ (task * 101U + 7U);
    }
};

bool exact(const Batch& batch) {
    if (batch.error.load(std::memory_order_relaxed)) return false;
    for (std::size_t index = 0; index < kCapacity; ++index) {
        if (batch.visits[index].load(std::memory_order_relaxed) != (index < batch.count ? 1U : 0U)) return false;
        if (index < batch.count && batch.outputs[index] != ((batch.generation << 32U) ^ (index * 101U + 7U))) return false;
    }
    return true;
}

void late_idle_worker_context_retirement(bool actual_tasks) {
    DelayedWorkers delayed;
    PersistentWorkerPool pool(4, actual_tasks, delayed.hooks());
    if (!delayed.ready(3)) { delayed.release(); require(false, "idle workers did not enter the controlled pre-claim delay"); }
    Signal finished;
    bool valid = true;
    std::uint64_t expected_tasks = 0;
    std::jthread owner([&] {
        for (std::uint64_t generation = 1; generation <= 192; ++generation) {
            auto batch = std::make_unique<Batch>();
            batch->count = std::array<std::size_t,6>{1,3,17,129,257,0}[generation % 6U];
            batch->generation = generation;
            const auto dispatches_before = pool.completed_dispatches();
            const auto tasks_before = pool.completed_tasks();
            pool.dispatch(batch->count, batch.get(), Batch::run);
            valid = valid && exact(*batch);
            if (batch->count != 0) {
                valid = valid && pool.participating_workers() == 1;
                valid = valid && pool.completed_dispatches() == dispatches_before + 1;
            } else valid = valid && pool.completed_dispatches() == dispatches_before;
            valid = valid && pool.completed_tasks() == tasks_before + batch->count;
            expected_tasks += batch->count;
            // The delayed threads have still not taken a pool lock. The
            // caller may destroy each old borrowed context RIGHT HERE.
            batch.reset();
        }
        finished.set();
    });
    const bool returned_without_idle_ack = finished.wait();
    delayed.release();
    owner.join();
    require(returned_without_idle_ack, "actual-task completion waited for a thread that borrowed no task");
    require(valid, "context reuse/task counts/participant identity failed before late workers arrived");
    require(pool.completed_tasks() == expected_tasks, "actual task counter is not the completed work count");
    // Late workers now observe only the currently published dispatch, never
    // one of the192 retired heap contexts. ASan checks those freed contexts.
    for (std::uint64_t generation = 193; generation <= 320; ++generation) {
        auto batch = std::make_unique<Batch>();
        batch->count = 257;
        batch->generation = generation;
        pool.dispatch(batch->count, batch.get(), Batch::run);
        require(exact(*batch), "late worker claimed stale or duplicate work after retirement");
        require(pool.participating_workers() > 0 && pool.participating_workers() <= 4,
                "participant mask counts anything other than actual task workers");
    }
}

// A called thread that has not joined yet is not waited for and may only join
// a dispatch that is still open; a joined one is always waited for.
void late_call_joins_only_an_open_dispatch() {
    struct Held {
        std::mutex mutex;
        std::condition_variable condition;
        unsigned waiting = 0;
        bool released = false;
        static void before_join(void* raw, std::uint32_t) noexcept {
            auto& held = *static_cast<Held*>(raw);
            std::unique_lock lock(held.mutex);
            ++held.waiting;
            held.condition.notify_all();
            held.condition.wait(lock, [&held] { return held.released; });
        }
        bool arrived() {
            std::unique_lock lock(mutex);
            return condition.wait_for(lock, 5000ms, [this] { return waiting != 0; });
        }
        void release() {
            { std::lock_guard lock(mutex); released = true; }
            condition.notify_all();
        }
        ~Held() { release(); }
    } held;
    WorkerTeamTuning tuning;
    tuning.stand_aside_ns = 0; // a sleeping caller would need the held threads
    PersistentWorkerPool pool(4, false, {&held, nullptr, Held::before_join, 0}, tuning);
    bool valid = true;
    for (std::uint64_t generation = 1; generation <= 64; ++generation) {
        auto batch = std::make_unique<Batch>();
        batch->count = 17;
        batch->generation = generation;
        pool.dispatch(batch->count, batch.get(), Batch::run);
        valid = valid && exact(*batch) && pool.participating_workers() == 1;
    }
    const bool arrived = held.arrived();
    held.release();
    require(arrived && valid, "a called thread that never joined was waited for or counted");
    // The same threads now arrive late, with every earlier context destroyed.
    for (std::uint64_t generation = 65; generation <= 512; ++generation) {
        auto batch = std::make_unique<Batch>();
        batch->count = generation % 2U == 0U ? 257 : 2;
        batch->generation = generation;
        pool.dispatch(batch->count, batch.get(), Batch::run);
        require(exact(*batch), "a late thread ran a retired or repeated task");
    }
}

void joined_worker_is_waited_for(std::uint32_t caller_linger_ns) {
    WorkerTeamTuning tuning;
    tuning.caller_linger_ns = caller_linger_ns;
    tuning.team_limit = 2;
    tuning.stand_aside_ns = 0;
    PersistentWorkerPool pool(2, false, {}, tuning);
    struct Context {
        std::thread::id caller;
        Signal entered, release;
        std::uint64_t final_write = 0;
        static void run(void* raw, std::size_t) noexcept {
            auto& context = *static_cast<Context*>(raw);
            // The caller keeps its own task until the other thread has one.
            if (std::this_thread::get_id() == context.caller) { (void)context.entered.wait(); return; }
            context.entered.set();
            if (context.release.wait()) context.final_write = 0x501D1E5U;
        }
    } context;
    Signal finished;
    std::jthread owner([&] {
        context.caller = std::this_thread::get_id();
        pool.dispatch(2, &context, Context::run);
        finished.set();
    });
    const bool entered = context.entered.wait();
    const bool premature_return = finished.wait(30ms);
    context.release.set();
    const bool completed = finished.wait();
    owner.join();
    require(entered && !premature_return && completed && context.final_write == 0x501D1E5U,
            "dispatch returned while a joined thread still held its context");
    require(pool.participating_workers() == 2, "the calling thread and its helper are the two workers");
}

// Capacity is not participation: seats a dispatch cannot use stay asleep.
void capacity_costs_only_the_seats_in_use() {
    struct Calls {
        std::array<std::atomic<std::uint32_t>,24> seats{};
        static void before_join(void* raw, std::uint32_t worker) noexcept {
            static_cast<Calls*>(raw)->seats[worker].fetch_add(1, std::memory_order_relaxed);
        }
    } calls;
    WorkerTeamTuning tuning;
    tuning.team_limit = 6;
    {
        PersistentWorkerPool pool(24, false, {&calls, nullptr, Calls::before_join, 0}, tuning);
        std::uint32_t most = 0;
        for (std::uint64_t generation = 1; generation <= 256; ++generation) {
            Batch batch;
            batch.count = 3;
            batch.generation = generation;
            pool.dispatch(batch.count, &batch, Batch::run);
            require(exact(batch), "three tasks on a large pool");
            most = std::max(most, pool.participating_workers());
        }
        require(most >= 1 && most <= 3, "more participants than tasks");
        for (std::size_t seat = 3; seat < 24; ++seat)
            require(calls.seats[seat].load(std::memory_order_relaxed) == 0, "a thread was called that no task could use");
        for (std::uint64_t generation = 1; generation <= 256; ++generation) {
            Batch batch;
            batch.count = 257;
            batch.generation = generation;
            pool.dispatch(batch.count, &batch, Batch::run);
            require(exact(batch) && pool.participating_workers() <= 6, "team limit exceeded");
        }
    }
    for (std::size_t seat = 6; seat < 24; ++seat)
        require(calls.seats[seat].load(std::memory_order_relaxed) == 0, "a thread beyond the team limit was called");
}

// No lingering, long lingering, every thread woken by one, and more threads
// than this host has: a lost wake-up would hang here.
void sleeping_and_waking_extremes() {
    for (const std::uint32_t linger : {0U, 200'000U}) {
        for (const std::uint32_t caller_linger : {0U, 200'000U}) {
            for (const std::uint32_t fan : {1U, 64U}) for (const std::uint32_t aside : {0U, 1U}) {
                WorkerTeamTuning tuning;
                tuning.linger_ns = linger;
                tuning.caller_linger_ns = caller_linger;
                tuning.awake_share_ns = tuning.asleep_share_ns = 0;
                tuning.wake_fan = fan;
                tuning.stand_aside_ns = aside;
                tuning.team_limit = 24;
                PersistentWorkerPool pool(24, false, {}, tuning);
                for (std::uint64_t generation = 1; generation <= 400; ++generation) {
                    auto batch = std::make_unique<Batch>();
                    batch->count = std::array<std::size_t,5>{2,257,1,24,5}[generation % 5U];
                    batch->generation = generation;
                    pool.dispatch(batch->count, batch.get(), Batch::run);
                    require(exact(*batch), "tasks lost or repeated while threads slept and woke");
                    require(pool.participating_workers() >= 1 && pool.participating_workers() <= std::min<std::size_t>(24, batch->count),
                            "participants exceed the tasks or the configured workers");
                    if (generation % 100U == 0U) std::this_thread::sleep_for(1ms);
                }
            }
        }
    }
}

// In long work the caller sleeps, runs nothing and still waits for all of it.
void caller_stands_aside_for_long_work() {
    WorkerTeamTuning tuning;
    tuning.stand_aside_ns = 1;
    tuning.team_limit = 4;
    PersistentWorkerPool pool(4, false, {}, tuning);
    struct Context {
        std::thread::id caller;
        std::atomic<unsigned> by_caller{0}, ran{0};
        static void run(void* raw, std::size_t) noexcept {
            auto& context = *static_cast<Context*>(raw);
            if (std::this_thread::get_id() == context.caller) context.by_caller.fetch_add(1, std::memory_order_relaxed);
            std::this_thread::sleep_for(20us);
            context.ran.fetch_add(1, std::memory_order_relaxed);
        }
    };
    for (unsigned round = 0; round < 200; ++round) {
        auto context = std::make_unique<Context>();
        context->caller = std::this_thread::get_id();
        pool.dispatch(9, context.get(), Context::run);
        require(context->ran.load() == 9, "a sleeping caller returned before the work was done");
        require(round == 0 || context->by_caller.load() == 0, "the caller worked beside a full team");
        require(pool.participating_workers() >= 1 && pool.participating_workers() <= 4, "standing aside added a worker");
    }
}

// Tasks that wait for earlier tasks: strips by stages, each after its own strip
// and both neighbours of the stage before. Only claims in index order keep this
// from locking up. Every second round chooses its team by trial.
void dependent_tasks_and_limits(bool actual_tasks) {
    constexpr std::size_t kStages = 6, kStrips = 24;
    struct Context {
        std::array<std::atomic<std::uint32_t>, kStages * kStrips> done{};
        std::atomic<std::uint32_t> newest{0};
        std::atomic<bool> broken{false};
        static void run(void* raw, std::size_t job) noexcept {
            auto& context = *static_cast<Context*>(raw);
            const auto stage = job / kStrips, strip = job % kStrips;
            if (stage != 0) for (const std::size_t beside : {strip - std::min<std::size_t>(strip, 1), strip, std::min(strip + 1, kStrips - 1)})
                while (context.done[(stage - 1) * kStrips + beside].load(std::memory_order_acquire) == 0) std::this_thread::yield();
            if (context.done[job].fetch_add(1, std::memory_order_release) != 0) context.broken.store(true, std::memory_order_relaxed);
        }
    };
    for (const std::uint32_t workers : {1U, 2U, 4U, 8U, 24U}) {
        WorkerTeamTuning tuning;
        tuning.team_limit = 24;
        PersistentWorkerPool pool(workers, actual_tasks, {}, tuning);
        for (unsigned round = 0; round < 250; ++round) {
            // A wide dispatch first, so that late threads try to enter the narrow one.
            if (round % 3U == 0U) {
                Batch batch;
                batch.count = 257;
                batch.generation = round;
                pool.dispatch(batch.count, &batch, Batch::run);
                require(exact(batch), "wide dispatch between dependent ones");
            }
            auto context = std::make_unique<Context>();
            const std::uint32_t most = round % 4U; // 0: no limit of its own
            pool.dispatch(context->done.size(), context.get(), Context::run, {.trial = round % 2U == 0U, .most = most});
            for (const auto& job : context->done) require(job.load() == 1, "a dependent task was lost or repeated");
            require(!context->broken.load(), "a dependent task ran twice");
            require(pool.participating_workers() >= 1 && pool.participating_workers() <= (most == 0 ? workers : std::min(workers, most)),
                    "more participants than this dispatch allows");
        }
    }
    // One claimant at a time sees the claims themselves: strictly by index.
    PersistentWorkerPool pool(8, actual_tasks);
    struct Sequence {
        std::size_t next = 0;
        bool in_order = true;
        static void run(void* raw, std::size_t job) noexcept {
            auto& sequence = *static_cast<Sequence*>(raw);
            sequence.in_order = sequence.in_order && job == sequence.next++;
        }
    } sequence;
    pool.dispatch(500, &sequence, Sequence::run, {.trial = true, .most = 1});
    require(sequence.in_order && sequence.next == 500 && pool.participating_workers() == 1, "claims left the index order");
}

// The trial against made-up costs, so no clock decides whether this passes.
void team_trial_settles_on_the_fastest_team() {
    struct Shape { const char* name; std::uint32_t most, low, high; double (*cost)(double); };
    const Shape shapes[] = {
        {"small pool", 12, 3, 5, [](double n) { return 300.0 / std::min(n, 4.0) + 25.0 * std::max(0.0, n - 4.0); }},
        {"few long strips", 12, 5, 7, [](double n) { return 7500.0 / std::min(n, 6.0) * (n > 6.0 ? 1.0 + (n - 6.0) / 6.0 : 1.0); }},
        {"many strips", 12, 7, 9, [](double n) { return 9000.0 / std::min(n, 8.0) * (n > 8.0 ? 1.0 + (n - 8.0) / 8.0 : 1.0); }},
        {"scales without end", 24, 20, 24, [](double n) { return 40000.0 / n; }},
        {"never scales", 24, 2, 2, [](double) { return 500.0; }},
        {"two workers allowed", 2, 2, 2, [](double n) { return 1000.0 / n; }},
        {"one worker allowed", 1, 1, 1, [](double n) { return 1000.0 / n; }},
    };
    for (const auto& shape : shapes) {
        TeamTrial trial;
        std::uint64_t noise = 88172645463325252ULL;
        std::uint32_t tried = 0;
        for (unsigned tick = 0; tick < 2000; ++tick) {
            const auto team = trial.next(shape.most);
            require(team >= 1 && team <= shape.most, "a trial left its bounds");
            require(team >= std::min(shape.most, 2U), "a trial gave up the second worker");
            noise ^= noise << 13U; noise ^= noise >> 7U; noise ^= noise << 17U;
            // One percent of jitter, a slow drift of the load and a rare long stall.
            const double jitter = 1.0 + static_cast<double>(noise % 200U) / 10000.0;
            const double drift = 1.0 + 0.2 * static_cast<double>(tick % 400U) / 400.0;
            trial.took(static_cast<std::uint64_t>(1000.0 * shape.cost(team) * jitter * drift) + (tick % 97U == 0U ? 5'000'000U : 0U));
            if (tick >= 1000 && team != trial.team()) ++tried;
        }
        if (trial.team() < shape.low || trial.team() > shape.high)
            std::fprintf(stderr, "%s: settled on %u, expected %u to %u\n", shape.name, trial.team(), shape.low, shape.high);
        require(trial.team() >= shape.low && trial.team() <= shape.high, "a trial settled on a slow team");
        require(tried <= 200, "a settled trial keeps experimenting");
    }
    // A pool that bursts wants more workers soon, and fewer once it is calm again.
    TeamTrial trial;
    const auto run = [&trial](unsigned ticks, double work, double best) {
        for (unsigned tick = 0; tick < ticks; ++tick) {
            const double n = trial.next(12);
            trial.took(static_cast<std::uint64_t>(1000.0 * (work / std::min(n, best) + 20.0 * std::max(0.0, n - best))));
        }
        return trial.team();
    };
    require(run(400, 200.0, 2.0) <= 3, "a small load kept a large team");
    require(run(120, 9000.0, 8.0) >= 7, "a burst did not find more workers within two seconds");
    require(run(400, 200.0, 2.0) <= 3, "a calm pool kept its burst team");
    // The limit follows the work at hand. Once it rises the team is a fresh guess.
    TeamTrial limited;
    for (unsigned tick = 0; tick < 100; ++tick) { require(limited.next(2) <= 2, "the limit holds"); limited.took(50'000); }
    require(limited.next(24) >= 8, "a pool that burst had to climb from two workers");
}

// A host that refuses a thread leaves no thread, no wait and no pool behind.
void refused_thread_unwinds(bool actual_tasks) {
    for (const std::uint32_t refused : {1U, 2U, 7U}) {
        bool reported = false;
        try { PersistentWorkerPool pool(8, actual_tasks, {nullptr, nullptr, nullptr, refused}); }
        catch (const std::system_error&) { reported = true; }
        require(reported, "a refused worker thread must refuse the pool");
    }
}

void final_task_and_destructor_are_part_of_completion(bool actual_tasks) {
    PersistentWorkerPool pool(4, actual_tasks);
    struct Context {
        Signal entered, release;
        std::array<std::uint64_t,17> result{};
        std::uint64_t destructor_write = 0;
        static void run(void* raw, std::size_t index) noexcept {
            auto& context = *static_cast<Context*>(raw);
            if (index == 16) {
                context.entered.set();
                if (!context.release.wait()) return;
                struct FinalWrite {
                    Context& context;
                    ~FinalWrite() { context.destructor_write = 0xAC7A11U; }
                } final_write{context};
                context.result[index] = index + 1U;
            } else context.result[index] = index + 1U;
        }
    } context;
    Signal finished;
    std::jthread owner([&] { pool.dispatch(17, &context, Context::run); finished.set(); });
    const bool held_task_entered = context.entered.wait();
    const bool premature_return = finished.wait(30ms);
    context.release.set();
    const bool completed = finished.wait();
    owner.join();
    require(held_task_entered && !premature_return, "dispatch returned before its last actual task");
    require(completed && context.destructor_write == 0xAC7A11U,
            "dispatch lifetime ended before final task destructor/write");
    for (std::size_t index = 0; index < context.result.size(); ++index)
        require(context.result[index] == index + 1U, "task write not visible at caller completion");
    require(pool.completed_tasks() == 17 && pool.completed_dispatches() == 1,
            "completion counters advance without all real task returns");
}

void construction_retirement_and_zero_work() {
    for (const bool actual_tasks : {false,true}) {
        for (const std::uint32_t workers : {1U,2U,4U,8U,24U}) {
            for (unsigned round = 0; round < 12; ++round) {
                PersistentWorkerPool pool(workers, actual_tasks);
                Batch batch;
                pool.dispatch(0, nullptr, nullptr);
                require(pool.completed_tasks() == 0 && pool.completed_dispatches() == 0,
                        "zero work created completion credit or used a null context");
                batch.count = 257;
                batch.generation = round + 1U;
                pool.dispatch(batch.count, &batch, Batch::run);
                require(exact(batch), "construction/retirement loses tasks");
            }
        }
    }
}

void invalid_admission_and_overlapping_callers(bool actual_tasks) {
    for (const auto workers : {0U, 257U}) {
        bool refused = false;
        try { PersistentWorkerPool invalid(workers, actual_tasks); }
        catch (const std::invalid_argument&) { refused = true; }
        require(refused, "invalid pool capacity must refuse before worker creation");
    }
    PersistentWorkerPool pool(4, actual_tasks);
    bool null_refused = false;
    try { pool.dispatch(1, nullptr, nullptr); }
    catch (const std::invalid_argument&) { null_refused = true; }
    require(null_refused && pool.completed_tasks() == 0 && pool.completed_dispatches() == 0,
            "missing task function must refuse without completion credit");
    struct HeldContext {
        PersistentWorkerPool& pool;
        Signal entered, release;
        std::uint64_t final_write = 0;
        bool nested_refused = false;
        static void run(void* raw, std::size_t) noexcept {
            auto& context = *static_cast<HeldContext*>(raw);
            try { context.pool.dispatch(1, nullptr, [](void*, std::size_t) noexcept {}); }
            catch (const std::logic_error&) { context.nested_refused = true; }
            context.entered.set();
            if (context.release.wait()) context.final_write = 0xC011EC7U;
        }
    } held{pool};
    Signal finished;
    std::jthread owner([&] { pool.dispatch(1, &held, HeldContext::run); finished.set(); });
    const bool entered = held.entered.wait();
    bool overlap_refused = false;
    try { pool.dispatch(1, nullptr, [](void*, std::size_t) noexcept {}); }
    catch (const std::logic_error&) { overlap_refused = true; }
    // A zero-work request owns no storage and creates no completion credit.
    pool.dispatch(0, nullptr, nullptr);
    const bool premature_return = finished.wait(30ms);
    held.release.set();
    const bool completed = finished.wait();
    owner.join();
    require(entered && held.nested_refused && overlap_refused,
            "nested or concurrent dispatch overwrote borrowed context");
    require(!premature_return && completed && held.final_write == 0xC011EC7U,
            "refused overlap damaged the active task's completion edge");
    require(pool.completed_tasks() == 1 && pool.completed_dispatches() == 1,
            "refused overlap or zero work received completion credit");
    Batch followup;
    followup.count = kCapacity;
    followup.generation = 99;
    pool.dispatch(followup.count, &followup, Batch::run);
    require(exact(followup) && pool.completed_tasks() == 258 && pool.completed_dispatches() == 2,
            "refusal leaked dispatch ownership or poisoned later work");
}
}  // namespace

int main() {
    try {
        late_idle_worker_context_retirement(false);
        late_idle_worker_context_retirement(true);
        late_call_joins_only_an_open_dispatch();
        joined_worker_is_waited_for(0);
        joined_worker_is_waited_for(100'000);
        capacity_costs_only_the_seats_in_use();
        sleeping_and_waking_extremes();
        caller_stands_aside_for_long_work();
        dependent_tasks_and_limits(false);
        dependent_tasks_and_limits(true);
        team_trial_settles_on_the_fastest_team();
        refused_thread_unwinds(false);
        refused_thread_unwinds(true);
        final_task_and_destructor_are_part_of_completion(false);
        final_task_and_destructor_are_part_of_completion(true);
        construction_retirement_and_zero_work();
        invalid_admission_and_overlapping_callers(false);
        invalid_admission_and_overlapping_callers(true);
        std::printf("PUBPRES_POOL_LIFETIME_RESULT {\"checks\":%u,\"failures\":[]}\n", checks);
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "PUBPRES pool lifetime failed after%u checks: %s\n", checks, error.what());
        return 1;
    }
}
