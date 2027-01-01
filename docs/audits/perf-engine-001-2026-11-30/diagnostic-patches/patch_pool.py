"""Scratch diagnostic: pool dispatch wall, task busy time, per-dispatch participants (cumulative globals)."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
p = root / "native/src/persistent_worker_pool.hpp"
s = p.read_bytes().decode()


def rep(old, new):
    global s
    assert s.count(old) == 1, old[:60]
    s = s.replace(old, new)


rep("#include <condition_variable>\n", "#include <condition_variable>\n#include <chrono>\n"
    "namespace cybersand { inline std::atomic<unsigned long long> g_pool_wall_ns{0}, g_pool_busy_ns{0}, g_pool_dispatches{0},"
    " g_pool_participant_sum{0}, g_pool_first_task_delay_ns{0}; }\n")
rep("""        start_condition_.notify_all();

        std::unique_lock lock(mutex_);
        done_condition_.wait(lock, [this] {""", """        const auto diag_start = std::chrono::steady_clock::now();
        diag_dispatch_start_ns_.store(static_cast<unsigned long long>(diag_start.time_since_epoch().count()), std::memory_order_relaxed);
        diag_first_task_.store(0, std::memory_order_relaxed);
        start_condition_.notify_all();

        std::unique_lock lock(mutex_);
        done_condition_.wait(lock, [this] {""")
rep("""        ++completed_dispatches_;
        completed_tasks_ += task_count;""", """        ++completed_dispatches_;
        completed_tasks_ += task_count;
        cybersand::g_pool_wall_ns += static_cast<unsigned long long>(
            std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now() - diag_start).count());
        cybersand::g_pool_dispatches += 1;
        cybersand::g_pool_participant_sum += participating_workers();""")
rep("""                if (!participated) {
                    participants_[worker_index/64U].fetch_or(std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
                    participated=true;
                }
                function(context, task);""", """                if (!participated) {
                    participants_[worker_index/64U].fetch_or(std::uint64_t{1}<<(worker_index%64U),std::memory_order_relaxed);
                    participated=true;
                }
                const auto diag_a = std::chrono::steady_clock::now();
                if (task == 0) {
                    const auto started = diag_dispatch_start_ns_.load(std::memory_order_relaxed);
                    cybersand::g_pool_first_task_delay_ns += static_cast<unsigned long long>(diag_a.time_since_epoch().count()) - started;
                }
                function(context, task);
                cybersand::g_pool_busy_ns += static_cast<unsigned long long>(
                    std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now() - diag_a).count());""")
rep("    std::atomic<std::size_t> next_task_{0};", "    std::atomic<std::size_t> next_task_{0};\n"
    "    std::atomic<unsigned long long> diag_dispatch_start_ns_{0};\n    std::atomic<int> diag_first_task_{0};")
p.write_bytes(s.encode())

c = root / "godot/native_extension/cyber_native_cell_world.cpp"
t = c.read_bytes().decode()
old = """                previous = now;
            }"""
assert t.count(old) == 1
t = t.replace(old, old + """
            {
                static unsigned long long pw = 0, pb = 0, pd = 0, pp = 0, pf = 0;
                const unsigned long long w = cybersand::g_pool_wall_ns, b = cybersand::g_pool_busy_ns,
                    d = cybersand::g_pool_dispatches, q = cybersand::g_pool_participant_sum, f = cybersand::g_pool_first_task_delay_ns;
                std::fprintf(log, " P %llu %.0f %.0f %.2f %.0f", d - pd, (w - pw) / 1e3, (b - pb) / 1e3,
                    d > pd ? double(q - pp) / double(d - pd) : 0.0, d > pd ? (f - pf) / 1e3 / double(d - pd) : 0.0);
                pw = w; pb = b; pd = d; pp = q; pf = f;
            }""")
c.write_bytes(t.encode())
print("pool patched")
