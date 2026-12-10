#pragma once

#include "worker_owner_priority_scope.hpp"

#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <algorithm>
#include <limits>
#include <mutex>

namespace godot {

// Experimental current-owner scope. Construction and status observation have
// no scheduling effect. The binding itself establishes Godot Main identity;
// scripts cannot supply a thread identifier, handle or Main-thread assertion.
// No World, scene, timer, publication or acknowledgement authority is exposed.
class CyberNativeOwnerPolicy final : public RefCounted {
    GDCLASS(CyberNativeOwnerPolicy, RefCounted)
    using Scope = cybersand::host::experiment::WorkerOwnerPriorityScope;
    mutable std::mutex binding_mutex_;
    Scope scope_;
    bool identity_checked_ = false;
    bool identity_valid_ = false;
    std::uint64_t godot_caller_id_ = 0;
    std::uint64_t godot_main_id_ = 0;

    static std::int64_t count(std::uint64_t value) noexcept {
        return static_cast<std::int64_t>(std::min<std::uint64_t>(value,
            static_cast<std::uint64_t>(std::numeric_limits<std::int64_t>::max())));
    }

    static Dictionary policy(const Scope::PolicySnapshot& p) {
        Dictionary d;
#define POLICY_BOOL(name) d[#name] = p.name
        POLICY_BOOL(valid); POLICY_BOOL(priority_valid); POLICY_BOOL(process_class_valid);
        POLICY_BOOL(boost_valid); POLICY_BOOL(clock_valid); POLICY_BOOL(dynamic_boost_disabled);
#undef POLICY_BOOL
        d["relative_priority"] = static_cast<std::int64_t>(p.relative_priority);
        d["process_priority_class"] = static_cast<std::int64_t>(p.process_priority_class);
        d["priority_error"] = static_cast<std::int64_t>(p.priority_error);
        d["process_class_error"] = static_cast<std::int64_t>(p.process_class_error);
        d["boost_error"] = static_cast<std::int64_t>(p.boost_error);
        d["begin_qpc"] = p.begin_qpc;
        d["end_qpc"] = p.end_qpc;
        return d;
    }

    Dictionary copied_status(const Scope::Status& s) const {
        Dictionary d;
        d["schema"] = s.schema;
        d["phase"] = s.phase;
        d["reason"] = s.reason;
        d["identity_operation"] = s.identity_operation;
        d["binding_identity_checked"] = identity_checked_;
        d["binding_identity_valid"] = identity_valid_;
        d["godot_caller_id"] = count(godot_caller_id_);
        d["godot_main_id"] = count(godot_main_id_);
        d["binding_refusal"] = identity_checked_ && !identity_valid_ ? "godot_thread_identity_unavailable" : "";
#define STATUS_BOOL(name) d[#name] = s.name
        STATUS_BOOL(supported); STATUS_BOOL(enter_attempted); STATUS_BOOL(main_thread_refused);
        STATUS_BOOL(reenter_refused); STATUS_BOOL(entered); STATUS_BOOL(active);
        STATUS_BOOL(restore_required); STATUS_BOOL(relative_priority_restored); STATUS_BOOL(restore_verified);
        STATUS_BOOL(handle_open); STATUS_BOOL(handle_closed); STATUS_BOOL(thread_terminated);
        STATUS_BOOL(policy_interference); STATUS_BOOL(finish_on_other_thread);
        STATUS_BOOL(apply_called); STATUS_BOOL(apply_succeeded); STATUS_BOOL(restore_called);
        STATUS_BOOL(restore_succeeded); STATUS_BOOL(qpc_frequency_valid);
#undef STATUS_BOOL
#define STATUS_COUNT(name) d[#name] = count(s.name)
        STATUS_COUNT(enter_calls); STATUS_COUNT(finish_calls); STATUS_COUNT(restore_attempts);
        STATUS_COUNT(restore_failures); STATUS_COUNT(close_attempts); STATUS_COUNT(close_failures);
        STATUS_COUNT(destructor_restore_attempts); STATUS_COUNT(process_id); STATUS_COUNT(thread_id);
        STATUS_COUNT(finish_thread_id); STATUS_COUNT(thread_creation_filetime);
        STATUS_COUNT(duplicate_error); STATUS_COUNT(identity_error); STATUS_COUNT(clock_error);
        STATUS_COUNT(apply_error); STATUS_COUNT(restore_error); STATUS_COUNT(last_restore_failure_error);
        STATUS_COUNT(exit_code_error); STATUS_COUNT(close_error); STATUS_COUNT(last_close_failure_error);
        STATUS_COUNT(exit_code);
#undef STATUS_COUNT
        d["qpc_frequency"] = s.qpc_frequency;
        d["apply_begin_qpc"] = s.apply_begin_qpc;
        d["apply_end_qpc"] = s.apply_end_qpc;
        d["restore_begin_qpc"] = s.restore_begin_qpc;
        d["restore_end_qpc"] = s.restore_end_qpc;
        d["before"] = policy(s.before);
        d["applied"] = policy(s.applied);
        d["before_restore"] = policy(s.before_restore);
        d["restored"] = policy(s.restored);
        d["last_restore_failure"] = policy(s.last_restore_failure);
        return d;
    }

    static Dictionary unresolved_binding() {
        // Do not read cached identity without its lock. A partial failure
        // receipt deliberately cannot be admitted as a verified native scope.
        Dictionary d;
        d["schema"] = "cybersand.native-owner-policy.v1";
        d["phase"] = "unresolved";
        d["reason"] = "binding_synchronization_failure";
        d["active"] = false;
        d["restore_required"] = true;
        return d;
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("enter_current_owner"), &CyberNativeOwnerPolicy::enter_current_owner);
        ClassDB::bind_method(D_METHOD("finish"), &CyberNativeOwnerPolicy::finish);
        ClassDB::bind_method(D_METHOD("status"), &CyberNativeOwnerPolicy::status);
    }

public:
    Dictionary enter_current_owner() {
        try {
        const std::lock_guard lock(binding_mutex_);
        if (!identity_checked_) {
            auto* os = OS::get_singleton();
            if (os) {
                godot_caller_id_ = os->get_thread_caller_id();
                godot_main_id_ = os->get_main_thread_id();
            }
            identity_valid_ = godot_caller_id_ != 0 && godot_main_id_ != 0;
            identity_checked_ = true;
        }
        const bool refuse = !identity_valid_ || godot_caller_id_ == godot_main_id_;
        return copied_status(scope_.enter(refuse));
        } catch (...) { return unresolved_binding(); }
    }

    Dictionary finish() {
        try {
            const std::lock_guard lock(binding_mutex_);
            return copied_status(scope_.finish());
        } catch (...) { return unresolved_binding(); }
    }

    Dictionary status() const {
        try {
            const std::lock_guard lock(binding_mutex_);
            return copied_status(scope_.snapshot());
        } catch (...) { return unresolved_binding(); }
    }
};

} // namespace godot
