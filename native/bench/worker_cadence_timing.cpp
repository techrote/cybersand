// ADMISSION-003-NATIVE-CADENCE-006B: bounded path witness for the actual helper.
// The Win32 API wrappers below observe or deliberately refuse an API call. The
// production header is included unchanged. No process timer-resolution, thread
// priority, affinity, simulation, or publication policy is changed here.
//
// Usage: worker_cadence_timing OUTPUT.jsonl MODE COUNT USEC TIMERS LOAD FAULT WORK
// MODE: wait (COUNT calls of USEC) | poll | deadline | bounded (COUNT fixed
// synthetic ticks; USEC is the fixed poll or bounded remaining-time cap).
// FAULT: none | create | set | wait (Win32 only).
// A cadence model is not CyberSand application or physical-work qualification.
#include <algorithm>
#include <atomic>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <limits>
#include <string>
#include <string_view>
#include <thread>
#include <vector>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#undef near
#undef far
#else
#include <time.h>
#include <unistd.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif
#endif

namespace witness {
using u64 = std::uint64_t;
using i64 = std::int64_t;
constexpr i64 kIntervalUsec = 16'667;
constexpr i64 kBacklogTicks = 3;
constexpr std::size_t kRecordLimit = 1'000'000;
u64 frequency = 1'000'000'000;
std::string fault = "none";

u64 stamp() noexcept {
#if defined(_WIN32)
    LARGE_INTEGER value;
    QueryPerformanceCounter(&value);
    return static_cast<u64>(value.QuadPart);
#else
    timespec value{};
    clock_gettime(CLOCK_MONOTONIC, &value);
    return static_cast<u64>(value.tv_sec) * 1'000'000'000 + static_cast<u64>(value.tv_nsec);
#endif
}

u64 nanoseconds(u64 ticks) noexcept {
    return ticks / frequency * 1'000'000'000 +
           ticks % frequency * 1'000'000'000 / frequency;
}

u64 thread_id() noexcept {
#if defined(_WIN32)
    return GetCurrentThreadId();
#elif defined(__linux__)
    return static_cast<u64>(syscall(SYS_gettid));
#else
    return static_cast<u64>(std::hash<std::thread::id>{}(std::this_thread::get_id()));
#endif
}

struct Cpu { u64 ns = 0; bool valid = false; };

#if defined(_WIN32)
u64 file_ticks(FILETIME value) noexcept {
    return static_cast<u64>(value.dwHighDateTime) << 32U | value.dwLowDateTime;
}
#endif

Cpu cpu(bool process) noexcept {
#if defined(_WIN32)
    FILETIME creation{}, exit{}, kernel{}, user{};
    const BOOL ok = process ? GetProcessTimes(GetCurrentProcess(), &creation, &exit, &kernel, &user)
                            : GetThreadTimes(GetCurrentThread(), &creation, &exit, &kernel, &user);
    return {ok ? (file_ticks(kernel) + file_ticks(user)) * 100 : 0, ok != 0};
#else
    timespec value{};
    const bool ok = clock_gettime(process ? CLOCK_PROCESS_CPUTIME_ID : CLOCK_THREAD_CPUTIME_ID, &value) == 0;
    return {ok ? static_cast<u64>(value.tv_sec) * 1'000'000'000 + static_cast<u64>(value.tv_nsec) : 0, ok};
#endif
}

struct Sample {
    u64 begin = 0, end = 0, create_begin = 0, create_end = 0;
    u64 set_begin = 0, set_end = 0, wait_begin = 0, wait_end = 0;
    i64 requested_usec = 0, due_100ns = 0;
    u64 wait_status = 0, error = 0;
    bool create_called = false, create_ok = false, set_called = false, set_ok = false;
    bool wait_called = false, wait_ok = false;
    u64 tick_index = 0, decision_time = 0;
    i64 deadline_ns = 0;
};

struct Tick { u64 start = 0, post_wait_time = 0; i64 error_ns = 0; u64 digest = 0; bool reset = false; };
struct Run {
    std::vector<Sample> samples;
    std::vector<Tick> ticks;
    Sample* current = nullptr;
    u64 begin = 0, end = 0, tid = 0, creates = 0, closes = 0;
    u64 close_begin = 0, close_end = 0, close_failures = 0, close_error = 0;
    u64 create_flags = 0, create_access = 0, create_error = 0;
    Cpu cpu_before{}, cpu_after{};
    bool timer_created = false, truncated = false;
};
thread_local Run* current_run = nullptr;

#if defined(_WIN32)
HANDLE observed_create(LPSECURITY_ATTRIBUTES attributes, LPCWSTR name, DWORD flags, DWORD access) {
    Run& run = *current_run;
    Sample& s = *run.current;
    ++run.creates;
    run.create_flags = flags;
    run.create_access = access;
    s.create_called = true;
    s.create_begin = stamp();
    HANDLE result = nullptr;
    if (fault == "create") SetLastError(ERROR_NOT_SUPPORTED);
    else result = ::CreateWaitableTimerExW(attributes, name, flags, access);
    const DWORD error = result == nullptr ? GetLastError() : ERROR_SUCCESS;
    s.create_end = stamp();
    s.create_ok = result != nullptr;
    run.timer_created = result != nullptr;
    run.create_error = error;
    s.error = error;
    return result;
}

BOOL observed_set(HANDLE timer, const LARGE_INTEGER* due, LONG period,
                  PTIMERAPCROUTINE completion, LPVOID argument, BOOL resume) {
    Sample& s = *current_run->current;
    s.due_100ns = due->QuadPart;
    s.set_called = true;
    s.set_begin = stamp();
    BOOL result = FALSE;
    if (fault == "set") SetLastError(ERROR_INVALID_PARAMETER);
    else result = ::SetWaitableTimer(timer, due, period, completion, argument, resume);
    const DWORD error = result ? ERROR_SUCCESS : GetLastError();
    s.set_end = stamp();
    s.set_ok = result != FALSE;
    s.error = error;
    return result;
}

DWORD observed_wait(HANDLE handle, DWORD timeout) {
    Sample& s = *current_run->current;
    s.wait_called = true;
    s.wait_begin = stamp();
    DWORD result = WAIT_FAILED;
    if (fault == "wait") SetLastError(ERROR_INVALID_HANDLE);
    else result = ::WaitForSingleObject(handle, timeout);
    const DWORD error = result == WAIT_FAILED ? GetLastError() : ERROR_SUCCESS;
    s.wait_end = stamp();
    s.wait_status = result;
    s.wait_ok = result == WAIT_OBJECT_0;
    s.error = error;
    return result;
}

BOOL observed_close(HANDLE handle) {
    Run& run = *current_run;
    ++run.closes;
    run.close_begin = stamp();
    const BOOL result = ::CloseHandle(handle);
    const DWORD error = result ? ERROR_SUCCESS : GetLastError();
    run.close_end = stamp();
    run.close_failures += result == FALSE;
    run.close_error = error;
    return result;
}
#endif
}  // namespace witness

#if defined(_WIN32)
#define CreateWaitableTimerExW witness::observed_create
#define SetWaitableTimer witness::observed_set
#define WaitForSingleObject witness::observed_wait
#define CloseHandle witness::observed_close
#endif
#include "../../godot/native_extension/worker_poll_wait.hpp"
#if defined(_WIN32)
#undef CreateWaitableTimerExW
#undef SetWaitableTimer
#undef WaitForSingleObject
#undef CloseHandle
#endif

namespace witness {
bool parse(const char* text, i64 low, i64 high, i64& result) {
    const std::string_view value(text);
    const auto p = std::from_chars(value.data(), value.data() + value.size(), result);
    return p.ec == std::errc{} && p.ptr == value.data() + value.size() && result >= low && result <= high;
}

void delay(Run& run, i64 usec, u64 tick_index = 0, u64 decision_time = 0, i64 deadline_ns = 0) {
    if (run.samples.size() == run.samples.capacity()) {
        run.truncated = true;
        return;
    }
    run.samples.emplace_back();
    Sample& sample = run.samples.back();
    run.current = &sample;
    sample.requested_usec = usec;
    sample.tick_index = tick_index;
    sample.decision_time = decision_time;
    sample.deadline_ns = deadline_ns;
    sample.begin = stamp();
    cybersand::host::precise_delay_usec(usec);
    sample.end = stamp();
}

u64 work(u64 value, i64 iterations) noexcept {
    for (i64 i = 0; i < iterations; ++i) {
        value ^= value >> 12U;
        value ^= value << 25U;
        value ^= value >> 27U;
        value *= 0x2545f4914f6cdd1dULL;
    }
    return value;
}

const char* path(const Run& run, const Sample& s) noexcept {
#if defined(_WIN32)
    if (!run.timer_created) return "fallback_create";
    if (!s.set_ok) return "fallback_set";
    if (!s.wait_ok) return "fallback_wait";
    return "high_resolution_timer";
#else
    (void)run;
    (void)s;
    return "portable_sleep";
#endif
}

void print(std::ofstream& out, const Run& run, std::size_t id) {
    out << "{\"kind\":\"worker\",\"worker\":" << id << ",\"thread_id\":" << run.tid
        << ",\"begin\":" << run.begin << ",\"end\":" << run.end
        << ",\"cpu_before_ns\":" << run.cpu_before.ns << ",\"cpu_after_ns\":" << run.cpu_after.ns
        << ",\"cpu_valid\":" << (run.cpu_before.valid && run.cpu_after.valid ? "true" : "false")
        << ",\"creates\":" << run.creates << ",\"closes\":" << run.closes
        << ",\"close_begin\":" << run.close_begin << ",\"close_end\":" << run.close_end
        << ",\"close_failures\":" << run.close_failures << ",\"close_error\":" << run.close_error
        << ",\"create_flags\":" << run.create_flags << ",\"create_access\":" << run.create_access
        << ",\"create_error\":" << run.create_error
        << ",\"timer_created\":" << (run.timer_created ? "true" : "false")
        << ",\"samples\":" << run.samples.size() << ",\"ticks\":" << run.ticks.size()
        << ",\"truncated\":" << (run.truncated ? "true" : "false") << "}\n";
    for (std::size_t j = 0; j < run.samples.size(); ++j) {
        const Sample& s = run.samples[j];
        out << "{\"kind\":\"wait\",\"worker\":" << id << ",\"index\":" << j
            << ",\"requested_usec\":" << s.requested_usec << ",\"begin\":" << s.begin
            << ",\"end\":" << s.end << ",\"path\":\"" << path(run, s) << "\""
            << ",\"create_begin\":" << s.create_begin << ",\"create_end\":" << s.create_end
            << ",\"set_begin\":" << s.set_begin << ",\"set_end\":" << s.set_end
            << ",\"wait_begin\":" << s.wait_begin << ",\"wait_end\":" << s.wait_end
            << ",\"due_100ns\":" << s.due_100ns << ",\"wait_status\":" << s.wait_status
            << ",\"error\":" << s.error << ",\"create_called\":" << (s.create_called ? "true" : "false")
            << ",\"create_ok\":" << (s.create_ok ? "true" : "false")
            << ",\"set_called\":" << (s.set_called ? "true" : "false")
            << ",\"set_ok\":" << (s.set_ok ? "true" : "false")
            << ",\"wait_called\":" << (s.wait_called ? "true" : "false")
            << ",\"wait_ok\":" << (s.wait_ok ? "true" : "false")
            << ",\"tick_index\":" << s.tick_index << ",\"decision_time\":" << s.decision_time
            << ",\"deadline_ns\":" << s.deadline_ns << "}\n";
    }
    for (std::size_t j = 0; j < run.ticks.size(); ++j) {
        const Tick& t = run.ticks[j];
        out << "{\"kind\":\"tick\",\"worker\":" << id << ",\"index\":" << j
            << ",\"start\":" << t.start << ",\"deadline_error_ns\":" << t.error_ns
            << ",\"digest\":" << t.digest << ",\"backlog_reset\":" << (t.reset ? "true" : "false")
            << ",\"post_wait_time\":" << t.post_wait_time << "}\n";
    }
}
}  // namespace witness

int main(int argc, char** argv) {
    using namespace witness;
    i64 count = 0, usec = 0, timers = 0, loads = 0, iterations = 0;
    if (argc != 10 || (std::string_view(argv[2]) != "wait" && std::string_view(argv[2]) != "poll" &&
                       std::string_view(argv[2]) != "deadline" && std::string_view(argv[2]) != "bounded") ||
        !parse(argv[3], 1, 100'000, count) || !parse(argv[4], 1, 1'000'000, usec) ||
        !parse(argv[5], 1, 16, timers) || !parse(argv[6], 0, 64, loads) ||
        (std::string_view(argv[7]) != "none" && std::string_view(argv[7]) != "create" &&
         std::string_view(argv[7]) != "set" && std::string_view(argv[7]) != "wait") ||
        !parse(argv[8], 0, 1'000'000, iterations) || std::string_view(argv[9]) != "confirm-synthetic") {
        std::fprintf(stderr, "usage: worker_cadence_timing OUTPUT MODE COUNT USEC TIMERS LOAD FAULT WORK confirm-synthetic\n");
        return 2;
    }
    const std::string mode(argv[2]);
    fault = argv[7];
    if (mode != "wait" && (count < 2 || count > 3'600 || usec > kIntervalUsec)) return 2;
    if (mode != "wait" && count * timers * iterations > 16'000'000) return 2;
    const u64 capacity = mode == "wait" ? static_cast<u64>(count) :
        static_cast<u64>(count) * static_cast<u64>(kIntervalUsec / usec + 2);
    if (capacity > kRecordLimit / static_cast<u64>(timers)) return 2;
#if defined(_WIN32)
    LARGE_INTEGER qpc_frequency;
    if (!QueryPerformanceFrequency(&qpc_frequency) || qpc_frequency.QuadPart <= 0) return 1;
    frequency = static_cast<u64>(qpc_frequency.QuadPart);
#else
    if (fault != "none") { std::fprintf(stderr, "Win32 fault control unavailable on this platform\n"); return 2; }
#endif
    std::vector<Run> runs(static_cast<std::size_t>(timers));
    for (Run& run : runs) { run.samples.reserve(static_cast<std::size_t>(capacity)); run.ticks.reserve(static_cast<std::size_t>(count)); }
    std::atomic<bool> start{false}, stop_load{false};
    std::atomic<u64> load_checksum{0};
    std::vector<std::thread> load_threads, timer_threads;
    for (i64 j = 0; j < loads; ++j) load_threads.emplace_back([&, j] {
        while (!start.load(std::memory_order_acquire)) std::this_thread::yield();
        u64 value = static_cast<u64>(j) + 1;
        while (!stop_load.load(std::memory_order_relaxed)) value = work(value, 4'096);
        load_checksum.fetch_xor(value, std::memory_order_relaxed);
    });
    for (i64 j = 0; j < timers; ++j) timer_threads.emplace_back([&, j] {
        Run& run = runs[static_cast<std::size_t>(j)];
        current_run = &run;
        run.tid = thread_id();
        while (!start.load(std::memory_order_acquire)) std::this_thread::yield();
        run.cpu_before = cpu(false);
        run.begin = stamp();
        i64 deadline_ns = static_cast<i64>(nanoseconds(run.begin));
        u64 digest = 0x6a09e667f3bcc909ULL;
        for (i64 k = 0; k < count && !run.truncated; ++k) {
            if (mode == "wait") { delay(run, usec); continue; }
            Tick tick;
            tick.start = stamp();
            tick.error_ns = static_cast<i64>(nanoseconds(tick.start)) - deadline_ns;
            digest = work(digest ^ static_cast<u64>(k + 1), iterations);
            tick.digest = digest;
            deadline_ns += kIntervalUsec * 1'000;
            u64 now_stamp = stamp();
            i64 now_ns = static_cast<i64>(nanoseconds(now_stamp));
            while (k + 1 < count && now_ns < deadline_ns && !run.truncated) {
                const i64 remaining_usec = std::max<i64>(1, (deadline_ns - now_ns) / 1'000);
                // Published B always requests its full 250 us poll, including
                // the last fraction before a deadline. Keep that comparator.
                const i64 requested = mode == "poll" ? usec :
                    (mode == "bounded" ? std::min(usec, remaining_usec) : remaining_usec);
                delay(run, requested, static_cast<u64>(k), now_stamp, deadline_ns);
                now_stamp = stamp();
                now_ns = static_cast<i64>(nanoseconds(now_stamp));
            }
            tick.post_wait_time = now_stamp;
            // Published B tests debt after the wait, before the next tick.
            // Resetting it before waiting would admit a different catch-up turn.
            if (now_ns - deadline_ns > kIntervalUsec * kBacklogTicks * 1'000) {
                deadline_ns = now_ns;
                tick.reset = true;
            }
            run.ticks.push_back(tick);
        }
        run.end = stamp();
        run.cpu_after = cpu(false);
        // current_run remains valid for the production thread-local destructor.
    });
    const Cpu process_before = cpu(true);
    const u64 begin = stamp();
    start.store(true, std::memory_order_release);
    for (auto& thread : timer_threads) thread.join();
    stop_load.store(true, std::memory_order_relaxed);
    for (auto& thread : load_threads) thread.join();
    const u64 end = stamp();
    const Cpu process_after = cpu(true);
    std::ofstream out(argv[1]);
    if (!out) return 1;
    out << "{\"kind\":\"header\",\"schema\":3,\"purpose\":\"actual-helper-synthetic-path-witness\",\"platform\":\""
#if defined(_WIN32)
        << "windows\",\"clock\":\"QueryPerformanceCounter"
#else
        << "posix\",\"clock\":\"CLOCK_MONOTONIC"
#endif
        << "\",\"frequency\":" << frequency << ",\"mode\":\"" << mode
        << "\",\"fault\":\"" << fault << "\",\"count\":" << count
        << ",\"wait_policy\":\"" << (mode == "bounded" ? "min_remaining_cap" :
            (mode == "deadline" ? "remaining" : "fixed_request")) << "\""
        << ",\"wait_usec\":" << usec << ",\"timers\":" << timers
        << ",\"load_workers\":" << loads << ",\"work_iterations\":" << iterations
        << ",\"hardware_concurrency\":" << std::thread::hardware_concurrency()
        << ",\"interval_usec\":" << kIntervalUsec << ",\"backlog_ticks\":" << kBacklogTicks
        << ",\"begin\":" << begin << ",\"end\":" << end
        << ",\"process_cpu_before_ns\":" << process_before.ns
        << ",\"process_cpu_after_ns\":" << process_after.ns
        << ",\"process_cpu_valid\":" << (process_before.valid && process_after.valid ? "true" : "false")
        << ",\"load_checksum\":" << load_checksum.load()
        << ",\"timer_expiration_observed\":false,\"ready_to_running_observed\":false}\n";
    bool ok = true;
    for (std::size_t j = 0; j < runs.size(); ++j) { print(out, runs[j], j); ok &= !runs[j].truncated; }
    out.close();
    if (!out) return 1;
    std::printf("CADENCE_TIMING mode=%s count=%lld timers=%lld load=%lld status=%s\n", mode.c_str(),
                static_cast<long long>(count), static_cast<long long>(timers), static_cast<long long>(loads), ok ? "PASS" : "TRUNCATED");
    return ok ? 0 : 1;
}
