#pragma once
// Diagnostic-only fixed POD mapping. No Godot APIs or per-poll file I/O.
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <new>
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#undef near
#undef far
#else
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>
#endif
namespace cybersand::poll_diagnostic {
inline constexpr char kIdentity[] = "CYBERSAND_POLL_OBSERVATION_V1_DIAGNOSTIC_ONLY";
inline constexpr std::uint64_t kMagic = 0x314c4c4f50534243ULL;
inline constexpr std::uint64_t kSlots = 8, kCapacity = 2048, kEvery = 2048;
struct Header { std::uint64_t magic, version, bytes, slots, capacity, every,
    next_slot, dropped_threads, ticks_per_second, process_id, start_tick, reserved[5]; };
struct Row { std::uint64_t committed, call, start_tick, end_tick, requested_usec,
    mechanism, create_error, arm_error, wait_result, wait_error; };
struct Slot { std::uint64_t thread_id, start_tick, end_tick, calls, creates,
    create_failures, last_create_error, arms, arm_failures, last_arm_error,
    waits, wait_failures, last_wait_result, last_wait_error, fallback_calls,
    closes, close_failures, last_close_error, samples, dropped_samples,
    observer_ticks, retired, reserved[10]; Row rows[kCapacity]; };
struct File { Header header; Slot slots[kSlots]; };
static_assert(sizeof(Header) == 128 && sizeof(Row) == 80);
static_assert(sizeof(Slot) == 256 + 80 * kCapacity);
static_assert(std::atomic_ref<std::uint64_t>::is_always_lock_free);
static_assert(alignof(Header) >= std::atomic_ref<std::uint64_t>::required_alignment);
inline std::uint64_t clock_tick() noexcept {
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
    LARGE_INTEGER v; return QueryPerformanceCounter(&v) ? static_cast<std::uint64_t>(v.QuadPart) : 0;
#else
    return std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
#endif
}
class Mapping final {
public:
    File* data = nullptr;
    Mapping() noexcept {
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
        wchar_t path[32768];
        const DWORD length = GetEnvironmentVariableW(L"CYBERSAND_POLL_DIAGNOSTIC_FILE", path, 32768);
        if (length == 0 || length >= 32768) return;
        file_ = CreateFileW(path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ,
            nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
        if (file_ == INVALID_HANDLE_VALUE) return;
        mapping_ = CreateFileMappingW(file_, nullptr, PAGE_READWRITE, 0, sizeof(File), nullptr);
        if (!mapping_) return;
        void* memory = MapViewOfFile(mapping_, FILE_MAP_ALL_ACCESS, 0, 0, sizeof(File));
        if (!memory) return;
        data = ::new (memory) File{};
        LARGE_INTEGER frequency;
        if (!QueryPerformanceFrequency(&frequency) || frequency.QuadPart <= 0) return;
        data->header.ticks_per_second = frequency.QuadPart;
        data->header.process_id = GetCurrentProcessId();
#else
        const char* path = std::getenv("CYBERSAND_POLL_DIAGNOSTIC_FILE");
        if (!path || !*path) return;
        file_ = ::open(path, O_RDWR | O_CREAT | O_EXCL, 0600);
        if (file_ < 0 || ftruncate(file_, sizeof(File)) != 0) return;
        void* memory = mmap(nullptr, sizeof(File), PROT_READ | PROT_WRITE, MAP_SHARED, file_, 0);
        if (memory == MAP_FAILED) return;
        data = ::new (memory) File{};
        data->header.ticks_per_second = 1'000'000'000; data->header.process_id = getpid();
#endif
        data->header.magic = kMagic; data->header.version = 1; data->header.bytes = sizeof(File);
        data->header.slots = kSlots; data->header.capacity = kCapacity; data->header.every = kEvery;
        data->header.start_tick = clock_tick();
    }
    ~Mapping() noexcept {
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
        if (data) { FlushViewOfFile(data, sizeof(File)); UnmapViewOfFile(data); }
        if (mapping_) CloseHandle(mapping_);
        if (file_ != INVALID_HANDLE_VALUE) CloseHandle(file_);
#else
        if (data) munmap(data, sizeof(File));
        if (file_ >= 0) ::close(file_);
#endif
    }
private:
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
    HANDLE file_ = INVALID_HANDLE_VALUE, mapping_ = nullptr;
#else
    int file_ = -1;
#endif
};
inline Mapping& mapping() { static Mapping state; return state; }
struct Thread final {
    Slot* slot = nullptr;
    std::uint64_t mechanism = 0, arm_error = 0, wait_result = ~std::uint64_t{0}, wait_error = 0;
    Thread() noexcept {
        auto* f = mapping().data;
        if (!f || f->header.magic != kMagic) return;
        const auto i = std::atomic_ref<std::uint64_t>(f->header.next_slot).fetch_add(1, std::memory_order_relaxed);
        if (i >= kSlots) { std::atomic_ref<std::uint64_t>(f->header.dropped_threads).fetch_add(1, std::memory_order_relaxed); return; }
        slot = &f->slots[i];
#if defined(_WIN32) && !defined(CYBERSAND_POLL_OBSERVER_TEST_PORTABLE)
        slot->thread_id = GetCurrentThreadId();
#else
        slot->thread_id = syscall(SYS_gettid);
#endif
        slot->start_tick = clock_tick();
    }
    ~Thread() noexcept { if (slot) { slot->end_tick = clock_tick(); slot->retired = 1; } }
};
inline Thread& thread() { thread_local Thread state; return state; }
inline void created(bool ok, std::uint64_t error) noexcept {
    if (auto* s = thread().slot) { ++s->creates; s->create_failures += !ok; s->last_create_error = error; }
}
inline void armed(bool ok, std::uint64_t error) noexcept {
    auto& t = thread(); t.arm_error = error;
    if (auto* s = t.slot) { ++s->arms; s->arm_failures += !ok; s->last_arm_error = error; }
}
inline void waited(std::uint64_t result, std::uint64_t error, bool ok) noexcept {
    auto& t = thread(); t.wait_result = result; t.wait_error = error;
    if (auto* s = t.slot) { ++s->waits; s->wait_failures += !ok; s->last_wait_result = result; s->last_wait_error = error; }
}
inline void closed(bool ok, std::uint64_t error) noexcept {
    if (auto* s = thread().slot) { ++s->closes; s->close_failures += !ok; s->last_close_error = error; }
}
inline void fallback() noexcept { auto& t = thread(); t.mechanism = 2; if (t.slot) ++t.slot->fallback_calls; }
inline void high_resolution() noexcept { thread().mechanism = 1; }
class Observation final {
public:
    explicit Observation(std::int64_t bounded_usec) noexcept : t_(thread()), requested_(bounded_usec) {
        auto* s = t_.slot; if (!s) return;
        const auto begin = clock_tick(); call_ = ++s->calls;
        t_.mechanism = t_.arm_error = t_.wait_error = 0; t_.wait_result = ~std::uint64_t{0};
        selected_ = call_ <= 16 || (call_ - 16) % kEvery == 0;
        if (selected_ && s->samples >= kCapacity) { ++s->dropped_samples; selected_ = false; }
        start_ = selected_ ? clock_tick() : 0;
        s->observer_ticks += clock_tick() - begin;
    }
    ~Observation() noexcept {
        auto* s = t_.slot; if (!s) return;
        const auto end = clock_tick();
        if (selected_) {
            const auto index = s->samples; auto& row = s->rows[index];
            row.call = call_; row.start_tick = start_; row.end_tick = end; row.requested_usec = requested_;
            row.mechanism = t_.mechanism; row.create_error = s->last_create_error;
            row.arm_error = t_.arm_error; row.wait_result = t_.wait_result; row.wait_error = t_.wait_error;
            std::atomic_ref<std::uint64_t>(row.committed).store(index + 1, std::memory_order_release);
            s->samples = index + 1;
        }
        // Recorder elapsed wall calls, not ownCPU. Same-binary OFF/ON ABBA
        // separately accounts for counters, API hooks and clock-reading cost.
        s->observer_ticks += clock_tick() - end;
    }
private:
    Thread& t_; std::uint64_t requested_ = 0, call_ = 0, start_ = 0; bool selected_ = false;
};
} // namespace cybersand::poll_diagnostic
