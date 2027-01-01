// What a worker count costs the rest of the game, not only the simulation.
//
// One World ticks at 60 Hz on its own thread while `frames` other threads each
// do a fixed amount of arithmetic per frame, as the main and render threads
// would. A row gives the tick, how long that frame work took beside it, and the
// processor time of the whole process. Not part of engine builds.
//
// usage: worker_paced SCENE [workers=1,2,4,6,8,12] [ticks=300] [warm=60]
//                     [frames=2] [frame_ms=4] [repeat=2] and the scene options
//                     of wave_renaissance
#if defined(_WIN32)
#define NOMINMAX
#include <windows.h>
#include <intrin.h>
#include <timeapi.h>
#pragma comment(lib, "winmm")
#else
#include <ctime>
#endif

#define main wave_renaissance_main
#include "wave_renaissance.cpp"
#undef main

#include <atomic>
#include <thread>

namespace {
double process_cpu_ms() {
#if defined(_WIN32)
    static const double per_ms = [] {
        const auto from = Clock::now(); const auto start = __rdtsc();
        while (Clock::now() - from < std::chrono::milliseconds(20)) {}
        return static_cast<double>(__rdtsc() - start) / std::chrono::duration<double, std::milli>(Clock::now() - from).count();
    }();
    ULONG64 cycles = 0; QueryProcessCycleTime(GetCurrentProcess(), &cycles);
    return static_cast<double>(cycles) / per_ms;
#else
    timespec t{}; clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
    return static_cast<double>(t.tv_sec) * 1e3 + static_cast<double>(t.tv_nsec) / 1e6;
#endif
}

std::atomic<std::uint64_t> sink{0};
void arithmetic(std::uint64_t turns) {
    std::uint64_t x = 88172645463325252ULL;
    for (std::uint64_t i = 0; i < turns; ++i) { x ^= x << 13U; x ^= x >> 7U; x ^= x << 17U; }
    sink.fetch_add(x, std::memory_order_relaxed);
}
double ms_since(Clock::time_point from) { return std::chrono::duration<double, std::milli>(Clock::now() - from).count(); }

// A plain sleep may end milliseconds late, which would move the start of a frame.
void wait_until(Clock::time_point when) {
    std::this_thread::sleep_until(when - std::chrono::milliseconds(2));
    while (Clock::now() < when) std::this_thread::yield();
}

struct Paced { std::vector<double> tick, frame; double cpu = 0; std::uint32_t used = 0; std::uint64_t hash = 0; long long late = 0; };

void paced(const Scene& s, const std::string& profile, int workers, long long warm, long long ticks, int frames, std::uint64_t turns, Paced& out) {
    World w(make_config(profile, s, workers));
    w.reserve_region({0, 0, s.width, s.height});
    for (const auto* list : {&s.rects, &s.gate}) for (const auto& r : *list)
        for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, r.m);
    constexpr auto period = std::chrono::microseconds(16667);
    const auto start = Clock::now() + std::chrono::milliseconds(20);
    std::vector<std::vector<double>> took(static_cast<std::size_t>(frames));
    double cpu = 0;
    {
        std::vector<std::jthread> others;
        for (int f = 0; f < frames; ++f) others.emplace_back([&, f] {
            for (long long t = 0; t < warm + ticks; ++t) {
                wait_until(start + t * period);
                const auto from = Clock::now();
                arithmetic(turns);
                if (t >= warm) took[static_cast<std::size_t>(f)].push_back(ms_since(from));
            }
        });
        for (long long t = 0; t < warm + ticks; ++t) {
            wait_until(start + t * period);
            if (t == s.open) for (const auto& r : s.gate)
                for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, Material::Empty);
            if (t == warm) cpu = process_cpu_ms();
            const auto from = Clock::now();
            const auto stats = w.tick();
            if (t < warm) continue;
            out.tick.push_back(ms_since(from));
            out.late += Clock::now() > start + (t + 1) * period;
            out.used = std::max(out.used, stats.worker_threads_observed);
        }
    }
    out.cpu += (process_cpu_ms() - cpu) / static_cast<double>(ticks);
    for (const auto& list : took) out.frame.insert(out.frame.end(), list.begin(), list.end());
    out.hash = w.physical_state_hash();
}
}

int main(int argc, char** argv) {
    try {
        require(argc >= 2, "usage: worker_paced SCENE [key=value ...]");
        const std::string name = argv[1];
        for (int i = 2; i < argc; ++i) {
            const std::string a = argv[i];
            const auto eq = a.find('=');
            require(eq != std::string::npos, "bad argument " + a);
            g[a.substr(0, eq)] = a.substr(eq + 1);
        }
#if defined(_WIN32)
        timeBeginPeriod(1);
#endif
        const auto s = make_scene(name);
        const auto profile = str("profile", "game");
        const auto ticks = num("ticks", 300), warm = num("warm", 60), repeat = num("repeat", 2);
        const auto frames = static_cast<int>(num("frames", 2));
        // Fixed work, sized once while nothing else of this process runs.
        double best = 1e9;
        for (int i = 0; i < 20; ++i) { const auto from = Clock::now(); arithmetic(1'000'000); best = std::min(best, ms_since(from)); }
        const auto turns = static_cast<std::uint64_t>(static_cast<double>(num("frame_ms", 4)) / best * 1e6);
        std::vector<int> workers;
        for (std::string list = str("workers", "1,2,4,6,8,12"); !list.empty();) {
            const auto comma = list.find(',');
            workers.push_back(std::stoi(list.substr(0, comma)));
            list = comma == std::string::npos ? "" : list.substr(comma + 1);
        }
        std::vector<Paced> runs(workers.size());
        for (long long r = 0; r < repeat; ++r)
            for (std::size_t k = 0; k < workers.size(); ++k) {
                const auto at = r % 2 == 0 ? k : workers.size() - 1 - k;
                paced(s, profile, workers[at], warm, ticks, frames, turns, runs[at]);
            }
        bool same = true;
        for (std::size_t k = 0; k < workers.size(); ++k) {
            const auto& r = runs[k];
            same = same && r.hash == runs[0].hash;
            std::printf("%-8s w=%-2d used=%-2u tick mean=%7.3f p95=%7.3f p99=%7.3f late=%lld | frame work mean=%6.3f p95=%6.3f p99=%6.3f | cpu per tick=%7.2f ms hash=%016llx\n",
                        name.c_str(), workers[k], r.used, mean(r.tick), pct(r.tick, 0.95), pct(r.tick, 0.99), r.late,
                        mean(r.frame), pct(r.frame, 0.95), pct(r.frame, 0.99), r.cpu / static_cast<double>(repeat), static_cast<unsigned long long>(r.hash));
        }
        if (!same) { std::printf("FAIL: worker counts disagree\n"); return 2; }
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "error: %s\n", error.what());
        return 1;
    }
}
