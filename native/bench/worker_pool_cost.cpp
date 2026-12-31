// What a dispatch of PersistentWorkerPool costs beyond the work it carries.
//
// Every task spins for a fixed time, so the ideal wall time is known. A row
// gives the wall time of one dispatch and the processor time of the whole
// process for it, the pause before it included. Not part of engine builds.
//
// usage: worker_pool_cost [workers=2,6,12,24] [tasks=3,10,24] [task_us=3,25,200]
//                         [pause_us=5,100,2000] [rounds=300] [barrier=0|1]
#include "../src/persistent_worker_pool.hpp"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

#if defined(_WIN32)
#define NOMINMAX
#include <windows.h>
#include <intrin.h>
#else
#include <ctime>
#endif

using cybersand::detail::PersistentWorkerPool;
using Clock = std::chrono::steady_clock;

namespace {
double cpu_us() {
#if defined(_WIN32)
    // Scheduler ticks are far too coarse here; count cycles of all threads.
    static const double per_us = [] {
        LARGE_INTEGER rate, from, now; QueryPerformanceFrequency(&rate); QueryPerformanceCounter(&from);
        const auto start = __rdtsc();
        do QueryPerformanceCounter(&now); while (now.QuadPart - from.QuadPart < rate.QuadPart / 50);
        return static_cast<double>(__rdtsc() - start) / (static_cast<double>(now.QuadPart - from.QuadPart) * 1e6 / static_cast<double>(rate.QuadPart));
    }();
    ULONG64 cycles = 0; QueryProcessCycleTime(GetCurrentProcess(), &cycles);
    return static_cast<double>(cycles) / per_us;
#else
    timespec t{}; clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
    return static_cast<double>(t.tv_sec) * 1e6 + static_cast<double>(t.tv_nsec) / 1e3;
#endif
}
double us(Clock::duration d) { return std::chrono::duration<double, std::micro>(d).count(); }
void spin(double microseconds) { const auto from = Clock::now(); while (us(Clock::now() - from) < microseconds) {} }
std::vector<double> list(int argc, char** argv, const std::string& key, const char* fallback) {
    std::string text = fallback;
    for (int i = 1; i < argc; ++i) if (std::string(argv[i]).rfind(key + "=", 0) == 0) text = argv[i] + key.size() + 1;
    std::vector<double> out;
    for (std::size_t at = 0; at < text.size();) {
        out.push_back(std::atof(text.c_str() + at));
        const auto comma = text.find(',', at);
        at = comma == std::string::npos ? text.size() : comma + 1;
    }
    return out;
}
}

int main(int argc, char** argv) {
    const auto rounds = static_cast<int>(list(argc, argv, "rounds", "300")[0]);
    const bool barrier = list(argc, argv, "barrier", "0")[0] != 0.0;
    std::printf("workers tasks task_us pause_us | wall p50 mean p95 | serial ideal | cpu per dispatch, work | mean participants\n");
    for (const auto pause : list(argc, argv, "pause_us", "5,100,2000"))
        for (const auto task_us : list(argc, argv, "task_us", "3,25,200"))
            for (const auto tasks : list(argc, argv, "tasks", "3,10,24"))
                for (const auto workers : list(argc, argv, "workers", "2,6,12,24")) {
                    PersistentWorkerPool pool(static_cast<std::uint32_t>(workers), barrier);
                    double work = task_us;
                    std::vector<double> wall;
                    double participants = 0, cpu = 0;
                    for (int round = -20; round < rounds; ++round) {
                        if (round == 0) cpu = cpu_us();
                        if (pause >= 500.0) std::this_thread::sleep_for(std::chrono::microseconds(static_cast<int>(pause)));
                        else spin(pause);
                        const auto from = Clock::now();
                        pool.dispatch(static_cast<std::size_t>(tasks), &work, [](void* p, std::size_t) noexcept { spin(*static_cast<double*>(p)); });
                        if (round < 0) continue;
                        wall.push_back(us(Clock::now() - from));
                        participants += pool.participating_workers();
                    }
                    cpu = (cpu_us() - cpu) / rounds;
                    double sum = 0; for (const auto w : wall) sum += w;
                    std::sort(wall.begin(), wall.end());
                    const auto turns = std::max(1.0, std::ceil(tasks / workers));
                    std::printf("%3.0f %4.0f %6.0f %6.0f | %7.1f %7.1f %7.1f | %7.0f %6.0f | %8.1f %7.0f | %4.1f\n", workers, tasks, task_us, pause,
                                wall[wall.size() / 2], sum / rounds, wall[wall.size() * 95 / 100], tasks * task_us, turns * task_us, cpu, tasks * task_us, participants / rounds);
                }
    return 0;
}
