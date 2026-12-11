#pragma once

#include <cstdint>
#include <mutex>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

namespace cybersand::host::experiment {

// An opt-in policy scope for the calling native owner, independent of every
// World, Godot/Rapier object, timer and publication. Construction has no policy
// effect. The binding supplies its independently checked Main-thread identity.
// Only entry elevates; finish/destruction restore the retained actual thread,
// including when final release occurs on another thread. No TID lookup writes.
class WorkerOwnerPriorityScope final {
public:
    struct PolicySnapshot {
        bool valid = false;
        bool priority_valid = false;
        bool process_class_valid = false;
        bool boost_valid = false;
        bool clock_valid = false;
        std::int32_t relative_priority = 0;
        std::uint32_t process_priority_class = 0;
        bool dynamic_boost_disabled = false;
        std::uint32_t priority_error = 0;
        std::uint32_t process_class_error = 0;
        std::uint32_t boost_error = 0;
        std::int64_t begin_qpc = 0;
        std::int64_t end_qpc = 0;
    };

    struct Status {
        const char* schema = "cybersand.native-owner-policy.v1";
        const char* phase = "not_entered";
        const char* reason = "";
#if defined(_WIN32)
        bool supported = true;
#else
        bool supported = false;
#endif
        bool enter_attempted = false;
        bool main_thread_refused = false;
        bool reenter_refused = false;
        bool entered = false;
        bool active = false;
        bool restore_required = false;
        bool relative_priority_restored = false;
        bool restore_verified = false;
        bool handle_open = false;
        bool handle_closed = false;
        bool thread_terminated = false;
        bool policy_interference = false;
        bool finish_on_other_thread = false;
        bool apply_called = false;
        bool apply_succeeded = false;
        bool restore_called = false;
        bool restore_succeeded = false;
        bool qpc_frequency_valid = false;
        std::uint64_t enter_calls = 0;
        std::uint64_t finish_calls = 0;
        std::uint64_t restore_attempts = 0;
        std::uint64_t restore_failures = 0;
        std::uint64_t close_attempts = 0;
        std::uint64_t close_failures = 0;
        std::uint64_t destructor_restore_attempts = 0;
        std::uint32_t process_id = 0;
        std::uint32_t thread_id = 0;
        std::uint32_t finish_thread_id = 0;
        std::uint64_t thread_creation_filetime = 0;
        std::int64_t qpc_frequency = 0;
        std::int64_t apply_begin_qpc = 0;
        std::int64_t apply_end_qpc = 0;
        std::int64_t restore_begin_qpc = 0;
        std::int64_t restore_end_qpc = 0;
        std::uint32_t duplicate_error = 0;
        std::uint32_t identity_error = 0;
        const char* identity_operation = "";
        std::uint32_t clock_error = 0;
        std::uint32_t apply_error = 0;
        std::uint32_t restore_error = 0;
        std::uint32_t last_restore_failure_error = 0;
        std::uint32_t exit_code_error = 0;
        std::uint32_t close_error = 0;
        std::uint32_t last_close_failure_error = 0;
        std::uint32_t exit_code = 0;
        PolicySnapshot before{};
        PolicySnapshot applied{};
        PolicySnapshot before_restore{};
        PolicySnapshot restored{};
        PolicySnapshot last_restore_failure{};
    };

    WorkerOwnerPriorityScope() noexcept = default;
    WorkerOwnerPriorityScope(const WorkerOwnerPriorityScope&) = delete;
    WorkerOwnerPriorityScope& operator=(const WorkerOwnerPriorityScope&) = delete;

    ~WorkerOwnerPriorityScope() noexcept {
        // As for any C++ object, destruction requires all calls to have ended.
        // The production wrapper holds its sole reference until body return.
#if defined(_WIN32)
        finish_locked(true);
        // One bounded fallback attempt, followed by bounded handle cleanup.
        // Persistent OS refusal cannot guarantee restoration or close; explicit
        // finish preserves that unresolved outcome before final release.
        if (thread_handle_ != nullptr) close_handle();
#endif
    }

    [[nodiscard]] Status enter(bool caller_is_main) noexcept {
        try {
            const std::lock_guard lock(mutex_);
            ++status_.enter_calls;
            if (status_.enter_attempted) {
                status_.reenter_refused = true;
                return status_;
            }
            status_.enter_attempted = true;
            if (caller_is_main) {
                status_.main_thread_refused = true;
                status_.phase = "refused";
                status_.reason = "main_thread";
                return status_;
            }
#if defined(_WIN32)
            enter_windows();
#else
            status_.phase = "inapplicable";
            status_.reason = "windows_only";
#endif
            return status_;
        } catch (...) {
            return synchronization_failure();
        }
    }

    [[nodiscard]] Status finish() noexcept {
        try {
            const std::lock_guard lock(mutex_);
            ++status_.finish_calls;
#if defined(_WIN32)
            status_.finish_thread_id = GetCurrentThreadId();
            status_.finish_on_other_thread = status_.thread_id != 0 &&
                status_.finish_thread_id != status_.thread_id;
            finish_locked(false);
#endif
            return status_;
        } catch (...) {
            return synchronization_failure();
        }
    }

    [[nodiscard]] Status snapshot() const noexcept {
        try {
            const std::lock_guard lock(mutex_);
            return status_;
        } catch (...) {
            return synchronization_failure();
        }
    }

private:
    static Status synchronization_failure() noexcept {
        Status result;
        // A failed lock cannot safely reveal whether an earlier call changed
        // policy. Never turn that unknown state into a claimed normal policy.
        result.phase = "unresolved";
        result.reason = "synchronization_failure";
        result.restore_required = true;
        return result;
    }

    mutable std::mutex mutex_;
    Status status_{};

#if defined(_WIN32)
    HANDLE thread_handle_ = nullptr;

    static std::uint64_t filetime_value(FILETIME value) noexcept {
        return (static_cast<std::uint64_t>(value.dwHighDateTime) << 32U) |
            static_cast<std::uint64_t>(value.dwLowDateTime);
    }

    bool qpc(std::int64_t& target) noexcept {
        LARGE_INTEGER value{};
        if (!QueryPerformanceCounter(&value)) {
            status_.clock_error = GetLastError();
            target = 0;
            return false;
        }
        target = value.QuadPart;
        if (target <= 0) {
            status_.clock_error = ERROR_INVALID_DATA;
            return false;
        }
        return true;
    }

    PolicySnapshot read_policy() noexcept {
        PolicySnapshot result;
        const bool begin_valid = qpc(result.begin_qpc);
        const int priority = GetThreadPriority(thread_handle_);
        if (priority == THREAD_PRIORITY_ERROR_RETURN) {
            result.priority_error = GetLastError();
        } else {
            result.priority_valid = true;
            result.relative_priority = priority;
        }
        const DWORD process_class = GetPriorityClass(GetCurrentProcess());
        if (process_class == 0) {
            result.process_class_error = GetLastError();
        } else {
            result.process_class_valid = true;
            result.process_priority_class = process_class;
        }
        BOOL disabled = FALSE;
        if (!GetThreadPriorityBoost(thread_handle_, &disabled)) {
            result.boost_error = GetLastError();
        } else {
            result.boost_valid = true;
            result.dynamic_boost_disabled = disabled != FALSE;
        }
        const bool end_valid = qpc(result.end_qpc);
        result.clock_valid = begin_valid && end_valid &&
            result.end_qpc >= result.begin_qpc;
        result.valid = result.priority_valid && result.process_class_valid &&
            result.boost_valid && result.clock_valid;
        return result;
    }

    bool unchanged_context(const PolicySnapshot& value) const noexcept {
        return value.process_class_valid && value.boost_valid &&
            value.process_priority_class == status_.before.process_priority_class &&
            value.dynamic_boost_disabled == status_.before.dynamic_boost_disabled;
    }

    bool context_changed(const PolicySnapshot& value) const noexcept {
        return (value.process_class_valid &&
                value.process_priority_class != status_.before.process_priority_class) ||
            (value.boost_valid &&
             value.dynamic_boost_disabled != status_.before.dynamic_boost_disabled);
    }

    void refuse(const char* reason) noexcept {
        status_.phase = "refused";
        status_.reason = reason;
        close_handle();
    }

    void close_handle() noexcept {
        if (thread_handle_ == nullptr) return;
        ++status_.close_attempts;
        if (!CloseHandle(thread_handle_)) {
            status_.close_error = GetLastError();
            ++status_.close_failures;
            status_.last_close_failure_error = status_.close_error;
            return;
        }
        thread_handle_ = nullptr;
        status_.handle_open = false;
        status_.handle_closed = true;
        status_.close_error = 0;
    }

    void enter_windows() noexcept {
        constexpr DWORD access = THREAD_QUERY_LIMITED_INFORMATION |
            THREAD_SET_LIMITED_INFORMATION;
        if (!DuplicateHandle(GetCurrentProcess(), GetCurrentThread(),
                GetCurrentProcess(), &thread_handle_, access, FALSE, 0)) {
            status_.duplicate_error = GetLastError();
            status_.phase = "refused";
            status_.reason = "duplicate_current_thread_failed";
            return;
        }
        status_.handle_open = true;
        status_.process_id = GetProcessIdOfThread(thread_handle_);
        if (status_.process_id == 0) {
            status_.identity_error = GetLastError();
            status_.identity_operation = "GetProcessIdOfThread";
            refuse("thread_identity_failed");
            return;
        }
        status_.thread_id = GetThreadId(thread_handle_);
        if (status_.thread_id == 0) {
            status_.identity_error = GetLastError();
            status_.identity_operation = "GetThreadId";
            refuse("thread_identity_failed");
            return;
        }
        if (status_.process_id != GetCurrentProcessId() ||
                status_.thread_id != GetCurrentThreadId()) {
            status_.identity_error = ERROR_INVALID_DATA;
            status_.identity_operation = "retained_current_thread_identity";
            refuse("thread_identity_mismatch");
            return;
        }
        FILETIME created{}, ended{}, kernel{}, user{};
        if (!GetThreadTimes(thread_handle_, &created, &ended, &kernel, &user)) {
            status_.identity_error = GetLastError();
            status_.identity_operation = "GetThreadTimes";
            refuse("thread_creation_identity_failed");
            return;
        }
        status_.thread_creation_filetime = filetime_value(created);
        if (status_.thread_creation_filetime == 0) {
            status_.identity_error = ERROR_INVALID_DATA;
            status_.identity_operation = "thread_creation_filetime";
            refuse("thread_creation_identity_invalid");
            return;
        }
        LARGE_INTEGER frequency{};
        if (!QueryPerformanceFrequency(&frequency)) {
            status_.clock_error = GetLastError();
            refuse("qpc_frequency_failed");
            return;
        }
        if (frequency.QuadPart <= 0) {
            status_.clock_error = ERROR_INVALID_DATA;
            refuse("qpc_frequency_invalid");
            return;
        }
        status_.qpc_frequency = frequency.QuadPart;
        status_.qpc_frequency_valid = true;
        status_.before = read_policy();
        if (!status_.before.valid) {
            refuse("original_policy_query_failed");
            return;
        }
        const DWORD process_class = status_.before.process_priority_class;
        if (status_.before.relative_priority != THREAD_PRIORITY_NORMAL ||
                (process_class != NORMAL_PRIORITY_CLASS &&
                 process_class != BELOW_NORMAL_PRIORITY_CLASS &&
                 process_class != ABOVE_NORMAL_PRIORITY_CLASS)) {
            refuse("original_policy_ineligible");
            return;
        }
        if (!qpc(status_.apply_begin_qpc) ||
                status_.apply_begin_qpc < status_.before.end_qpc) {
            refuse("apply_clock_failed");
            return;
        }
        // Mark before the first write: even a failed or ambiguous request
        // must be followed by an attempted restoration through this handle.
        status_.restore_required = true;
        status_.apply_called = true;
        const BOOL applied = SetThreadPriority(thread_handle_, THREAD_PRIORITY_ABOVE_NORMAL);
        status_.apply_error = applied ? 0 : GetLastError();
        status_.apply_succeeded = applied != FALSE;
        status_.applied = read_policy();
        const bool end_valid = qpc(status_.apply_end_qpc);
        if (context_changed(status_.applied)) status_.policy_interference = true;
        if (!applied || !status_.applied.valid || !end_valid ||
                status_.apply_end_qpc < status_.apply_begin_qpc ||
                status_.applied.begin_qpc < status_.apply_begin_qpc ||
                status_.apply_end_qpc < status_.applied.end_qpc ||
                status_.applied.relative_priority != THREAD_PRIORITY_ABOVE_NORMAL ||
                status_.policy_interference) {
            status_.reason = !applied ? "apply_failed" : "apply_verification_failed";
            finish_locked(false);
            return;
        }
        status_.entered = true;
        status_.active = true;
        status_.phase = "active";
    }

    void finish_locked(bool destructor) noexcept {
        if (thread_handle_ == nullptr) return;
        if (status_.restore_required) {
            DWORD exit_code = 0;
            if (!GetExitCodeThread(thread_handle_, &exit_code)) {
                status_.exit_code_error = GetLastError();
            } else {
                status_.exit_code = exit_code;
                status_.exit_code_error = 0;
                if (exit_code != STILL_ACTIVE) {
                    status_.thread_terminated = true;
                    status_.restore_required = false;
                    status_.active = false;
                    status_.phase = "retired_after_thread_exit";
                    if (status_.reason[0] == '\0') status_.reason = "owner_thread_terminated";
                }
            }
        }
        if (status_.restore_required) {
            status_.before_restore = read_policy();
            if (context_changed(status_.before_restore) ||
                    (status_.before_restore.priority_valid && status_.apply_succeeded &&
                     status_.before_restore.relative_priority != THREAD_PRIORITY_ABOVE_NORMAL)) {
                status_.policy_interference = true;
            }
            ++status_.restore_attempts;
            if (destructor) ++status_.destructor_restore_attempts;
            const bool begin_valid = qpc(status_.restore_begin_qpc);
            status_.restore_called = true;
            const BOOL restored = SetThreadPriority(thread_handle_, status_.before.relative_priority);
            status_.restore_error = restored ? 0 : GetLastError();
            status_.restore_succeeded = restored != FALSE;
            status_.restored = read_policy();
            const bool end_valid = qpc(status_.restore_end_qpc);
            if (context_changed(status_.restored)) status_.policy_interference = true;
            status_.active = false;
            if (restored && status_.restored.priority_valid &&
                    status_.restored.relative_priority == status_.before.relative_priority) {
                status_.restore_required = false;
                status_.relative_priority_restored = true;
                status_.restore_verified = status_.restored.valid &&
                    unchanged_context(status_.restored) && begin_valid && end_valid &&
                    status_.restore_end_qpc >= status_.restore_begin_qpc &&
                    status_.restore_begin_qpc >= status_.before_restore.end_qpc &&
                    status_.restored.begin_qpc >= status_.restore_begin_qpc &&
                    status_.restore_end_qpc >= status_.restored.end_qpc;
                status_.phase = status_.policy_interference ? "restored_with_interference" :
                    (status_.restore_verified ? "restored" : "restored_unqualified");
                if (!status_.restore_verified && status_.reason[0] == '\0')
                    status_.reason = "restore_witness_incomplete";
            } else {
                ++status_.restore_failures;
                status_.last_restore_failure_error = status_.restore_error;
                status_.last_restore_failure = status_.restored;
                status_.phase = "restore_failed";
                if (status_.reason[0] == '\0') status_.reason = "restore_not_verified";
            }
        }
        if (!status_.restore_required) close_handle();
    }
#endif
};

} // namespace cybersand::host::experiment
