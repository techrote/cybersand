// Invariant checks on actual completed pool work and laboratory timing bounds.
// Compile with -DCYBERSAND_PERFORMANCE_LAB; no timing-speed threshold is used.
#include "../../native/src/persistent_worker_pool.hpp"

#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>

#if !defined(CYBERSAND_PERFORMANCE_LAB)
#error "This regression requires the laboratory instrumentation definition"
#endif

namespace {
unsigned checks = 0;
void require(bool condition, const char* message) {
    ++checks;
    if (!condition) throw std::runtime_error(message);
}
struct Work {
    std::array<std::uint64_t, 257> values{};
    std::uint64_t epoch = 0;
};
std::uint64_t expected(std::size_t task, std::uint64_t epoch) noexcept {
    auto value = static_cast<std::uint64_t>(task + 1) ^ epoch;
    for (int i = 0; i < 100; ++i) value = value * 6364136223846793005ULL + 1;
    return value;
}
void task(void* raw, std::size_t index) noexcept {
    auto& work = *static_cast<Work*>(raw);
    work.values[index] = expected(index, work.epoch);
}
void run(bool completion, unsigned workers) {
    cybersand::detail::PersistentWorkerPool pool(workers, completion);
    const auto initial = pool.performance_lab_timing();
    require(initial.tasks == 0 && initial.dispatches == 0, "fresh counters nonzero");
    Work work;
    std::uint64_t tasks = 0;
    for (unsigned epoch = 0; epoch < 24; ++epoch) {
        const auto count = static_cast<std::size_t>(epoch % 2 ? 257 : 1 + epoch % 7);
        work.epoch = epoch;
        const auto before = pool.performance_lab_timing();
        pool.dispatch(count, &work, &task);
        tasks += count;
        for (std::size_t index = 0; index < count; ++index)
            require(work.values[index] == expected(index, epoch), "completed work changed");
        const auto after = pool.performance_lab_timing();
        require(after.dispatches == epoch + 1 && after.tasks == tasks, "completion counts disagree");
        require(after.configured_workers == workers, "worker capacity readback disagrees");
        require(after.dispatch_ns >= before.dispatch_ns && after.task_wall_ns >= before.task_wall_ns,
                "elapsed cumulative counters regressed");
        require(after.owner_wait_ns <= after.dispatch_ns, "owner wait escaped dispatch envelope");
        require(after.first_task_delay_ns + after.completion_tail_ns <= after.dispatch_ns,
                "first-task delay and completion tail exceed dispatch envelope");
        require(after.task_wall_ns <= static_cast<std::uint64_t>(workers) * after.dispatch_ns,
                "elapsed task spans exceed available worker envelopes");
        require(after.maximum_task_ns <= after.task_wall_ns, "maximum task exceeds total task time");
        require(after.maximum_open_tasks >= 1 && after.maximum_open_tasks <= workers,
                "open task span count exceeds actual worker capacity");
    }
    const auto before_empty = pool.performance_lab_timing();
    pool.dispatch(0, nullptr, nullptr);
    const auto after_empty = pool.performance_lab_timing();
    require(before_empty.dispatches == after_empty.dispatches && before_empty.tasks == after_empty.tasks,
            "empty dispatch fabricated completed work");
}
}  // namespace

int main() {
    try {
        for (bool completion : {false, true})
            for (unsigned workers : {1U, 2U, 4U}) run(completion, workers);
        std::cout << "{\"schema\":\"cybersand-performance-lab-pool-test-v1\",\"checks\":"
                  << checks << ",\"failures\":[]}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "performance lab pool invariant failed: " << error.what() << '\n';
        return 1;
    }
}
