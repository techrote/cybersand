#pragma once

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <thread>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
// Windows compatibility macros must not rewrite Godot's near/far identifiers.
#undef near
#undef far
#endif

namespace cybersand::host {

// This is a short polling primitive, not a simulation deadline or pacing policy.
// Clamp before converting to either chrono durations or Windows' 100 ns units.
inline constexpr std::int64_t kMaximumWorkerPollDelayUsec = 1'000'000;

namespace detail {
#if defined(_WIN32)
// Older SDKs may omit the name even when the running Windows version supports
// high-resolution waitable timers (Windows 10 version 1803 and later).
#if defined(CREATE_WAITABLE_TIMER_HIGH_RESOLUTION)
inline constexpr DWORD kHighResolutionTimerFlag = CREATE_WAITABLE_TIMER_HIGH_RESOLUTION;
#else
inline constexpr DWORD kHighResolutionTimerFlag = 0x00000002U;
#endif

class WorkerPollTimer final {
public:
    WorkerPollTimer() noexcept
        : handle_(CreateWaitableTimerExW(nullptr, nullptr, kHighResolutionTimerFlag,
                                        TIMER_ALL_ACCESS)) {}
    ~WorkerPollTimer() noexcept {
        if (handle_ != nullptr) CloseHandle(handle_);
    }
    WorkerPollTimer(const WorkerPollTimer&) = delete;
    WorkerPollTimer& operator=(const WorkerPollTimer&) = delete;

    [[nodiscard]] bool wait(std::int64_t bounded_usec) noexcept {
        if (handle_ == nullptr) return false;
        LARGE_INTEGER due;
        // Negative means relative to now; the caller has bounded multiplication.
        due.QuadPart = -static_cast<LONGLONG>(bounded_usec) * 10;
        return SetWaitableTimer(handle_, &due, 0, nullptr, nullptr, FALSE) != 0 &&
               WaitForSingleObject(handle_, INFINITE) == WAIT_OBJECT_0;
    }

private:
    HANDLE handle_ = nullptr;
};
#endif
}  // namespace detail

inline void precise_delay_usec(std::int64_t usec) {
    if (usec <= 0) return;
    usec = std::min(usec, kMaximumWorkerPollDelayUsec);
#if defined(_WIN32)
    // Each calling thread owns at most one handle. Failed creation is remembered
    // for that thread; successful ownership ends at thread exit, including churn
    // during scene/World replacement. No process-wide timer policy is changed.
    thread_local detail::WorkerPollTimer timer;
    if (timer.wait(usec)) return;
#endif
    // Portable path and safe fallback after timer creation, arming or wait failure.
    std::this_thread::sleep_for(std::chrono::microseconds(usec));
}

}  // namespace cybersand::host
