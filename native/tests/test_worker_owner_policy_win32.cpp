// Exercise the real Windows production branch through deterministic API stubs
// on Linux. These controls do not observe Windows scheduling or kernel timing.
#include <algorithm>
#include <atomic>
#include <barrier>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <latch>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#if defined(_WIN32)
#error This API-contract control is Linux-only.
#endif
#define _WIN32 1
#include "worker_owner_priority_scope.hpp"
#undef _WIN32

struct ThreadState {
    DWORD tid = 0;
    std::uint64_t creation = 0;
    int priority = 0;
    bool boost_disabled = false;
    DWORD exit_code = STILL_ACTIVE;
};
struct QualificationOwnerHandle { std::shared_ptr<ThreadState> thread; };
namespace stub {
enum class Api { duplicate, pid, tid, times, frequency, qpc, priority, process_class,
                 boost, set_priority, exit_code, close };
struct Call { Api api; DWORD caller; DWORD target; int value; bool success; };
struct Fault { std::uint64_t ordinal; DWORD error; };
struct State {
    std::mutex mutex;
    DWORD next_tid = 100;
    std::uint64_t next_creation = 0x100000001ULL;
    std::map<Api, std::uint64_t> counts;
    std::map<Api, std::vector<Fault>> faults;
    std::vector<Call> history;
    std::set<HANDLE> handles;
    DWORD process_class = NORMAL_PRIORITY_CLASS;
    DWORD override_pid = 0, override_tid = 0;
    bool zero_creation = false;
    std::int64_t frequency = 10000000, clock = 1000000;
    std::map<std::uint64_t, std::int64_t> clock_override;
    std::set<std::uint64_t> no_effect_sets;
    bool failed_set_has_effect = false;
    DWORD class_after_apply = 0;
    bool change_boost_after_apply = false;
    int bad_arguments = 0;
} state;
thread_local std::shared_ptr<ThreadState> current;
thread_local DWORD last_error = 0;

std::shared_ptr<ThreadState> current_locked() {
    if (!current) current = std::make_shared<ThreadState>(ThreadState{state.next_tid++, state.next_creation++});
    return current;
}
bool call_locked(Api api, std::shared_ptr<ThreadState> target = {}, int value = 0) {
    const auto ordinal = ++state.counts[api];
    const auto caller = current_locked();
    bool success = true;
    for (const auto& fault : state.faults[api]) if (fault.ordinal == ordinal) {
        last_error = fault.error; success = false;
    }
    state.history.push_back(Call{api, caller->tid, target ? target->tid : 0, value, success});
    return success;
}
void reset() {
    const std::lock_guard lock(state.mutex);
    if (!state.handles.empty()) std::abort();
    state.counts.clear(); state.faults.clear(); state.history.clear();
    state.process_class = NORMAL_PRIORITY_CLASS;
    state.override_pid = state.override_tid = 0; state.zero_creation = false;
    state.frequency = 10000000; state.clock = 1000000; state.clock_override.clear();
    state.no_effect_sets.clear(); state.failed_set_has_effect = false;
    state.class_after_apply = 0; state.change_boost_after_apply = false; state.bad_arguments = 0;
    current.reset(); current_locked(); last_error = 0;
}
void fail(Api api, std::uint64_t ordinal, DWORD error = 1234) {
    const std::lock_guard lock(state.mutex); state.faults[api].push_back({ordinal, error});
}
std::uint64_t calls(Api api) { const std::lock_guard lock(state.mutex); return state.counts[api]; }
std::size_t live() { const std::lock_guard lock(state.mutex); return state.handles.size(); }
std::shared_ptr<ThreadState> owner() { const std::lock_guard lock(state.mutex); return current_locked(); }
int priority(const std::shared_ptr<ThreadState>& thread) { const std::lock_guard lock(state.mutex); return thread->priority; }
void set_priority(const std::shared_ptr<ThreadState>& thread, int value) {
    const std::lock_guard lock(state.mutex); thread->priority = value;
}
void terminate(const std::shared_ptr<ThreadState>& thread) {
    const std::lock_guard lock(state.mutex); thread->exit_code = 0;
}
std::vector<Call> writes() {
    const std::lock_guard lock(state.mutex); std::vector<Call> result;
    for (const auto& c : state.history) if (c.api == Api::set_priority) result.push_back(c);
    return result;
}
}

HANDLE GetCurrentProcess() { return reinterpret_cast<HANDLE>(std::uintptr_t{1}); }
HANDLE GetCurrentThread() { return reinterpret_cast<HANDLE>(std::uintptr_t{2}); }
DWORD GetCurrentProcessId() { return 51; }
DWORD GetCurrentThreadId() { const std::lock_guard lock(stub::state.mutex); return stub::current_locked()->tid; }
DWORD GetLastError() { return stub::last_error; }
BOOL DuplicateHandle(HANDLE source_process, HANDLE source_thread, HANDLE target_process,
                     HANDLE* output, DWORD access, BOOL inherit, DWORD options) {
    const std::lock_guard lock(stub::state.mutex); auto owner = stub::current_locked();
    if (source_process != GetCurrentProcess() || source_thread != GetCurrentThread() ||
        target_process != GetCurrentProcess() || access != 0x0c00 || inherit != FALSE || options != 0)
        ++stub::state.bad_arguments;
    if (!stub::call_locked(stub::Api::duplicate, owner)) return FALSE;
    *output = new QualificationOwnerHandle{owner}; stub::state.handles.insert(*output); return TRUE;
}
DWORD GetProcessIdOfThread(HANDLE handle) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::pid, handle->thread)) return 0;
    return stub::state.override_pid ? stub::state.override_pid : 51;
}
DWORD GetThreadId(HANDLE handle) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::tid, handle->thread)) return 0;
    return stub::state.override_tid ? stub::state.override_tid : handle->thread->tid;
}
BOOL GetThreadTimes(HANDLE handle, FILETIME* created, FILETIME* ended, FILETIME* kernel, FILETIME* user) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::times, handle->thread)) return FALSE;
    const auto value = stub::state.zero_creation ? 0 : handle->thread->creation;
    *created = FILETIME{static_cast<DWORD>(value), static_cast<DWORD>(value >> 32)};
    *ended = *kernel = *user = FILETIME{0, 0}; return TRUE;
}
BOOL QueryPerformanceFrequency(LARGE_INTEGER* result) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::frequency)) return FALSE;
    result->QuadPart = stub::state.frequency; return TRUE;
}
BOOL QueryPerformanceCounter(LARGE_INTEGER* result) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::qpc)) return FALSE;
    const auto ordinal = stub::state.counts[stub::Api::qpc];
    const auto found = stub::state.clock_override.find(ordinal);
    result->QuadPart = found == stub::state.clock_override.end() ? ++stub::state.clock : found->second;
    return TRUE;
}
int GetThreadPriority(HANDLE handle) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::priority, handle->thread)) return THREAD_PRIORITY_ERROR_RETURN;
    return handle->thread->priority;
}
DWORD GetPriorityClass(HANDLE handle) {
    const std::lock_guard lock(stub::state.mutex);
    if (handle != GetCurrentProcess()) ++stub::state.bad_arguments;
    if (!stub::call_locked(stub::Api::process_class)) return 0;
    return stub::state.process_class;
}
BOOL GetThreadPriorityBoost(HANDLE handle, BOOL* disabled) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::boost, handle->thread)) return FALSE;
    *disabled = handle->thread->boost_disabled ? TRUE : FALSE; return TRUE;
}
BOOL SetThreadPriority(HANDLE handle, int value) {
    const std::lock_guard lock(stub::state.mutex);
    const bool result = stub::call_locked(stub::Api::set_priority, handle->thread, value);
    const auto ordinal = stub::state.counts[stub::Api::set_priority];
    if ((result || stub::state.failed_set_has_effect) && !stub::state.no_effect_sets.count(ordinal))
        handle->thread->priority = value;
    if (value == THREAD_PRIORITY_ABOVE_NORMAL) {
        if (stub::state.class_after_apply) stub::state.process_class = stub::state.class_after_apply;
        if (stub::state.change_boost_after_apply) handle->thread->boost_disabled = !handle->thread->boost_disabled;
    }
    return result ? TRUE : FALSE;
}
BOOL GetExitCodeThread(HANDLE handle, DWORD* result) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::exit_code, handle->thread)) return FALSE;
    *result = handle->thread->exit_code; return TRUE;
}
BOOL CloseHandle(HANDLE handle) {
    const std::lock_guard lock(stub::state.mutex);
    if (!stub::call_locked(stub::Api::close, handle->thread)) return FALSE;
    if (stub::state.handles.erase(handle) != 1) ++stub::state.bad_arguments;
    delete handle; return TRUE;
}

using Scope = cybersand::host::experiment::WorkerOwnerPriorityScope;
using Api = stub::Api;
static int checks = 0;
static void check(bool value, const char* label) {
    ++checks; if (!value) { std::fprintf(stderr, "FAIL %s (check %d)\n", label, checks); std::abort(); }
}
static bool phase(const Scope::Status& value, const char* expected) { return std::strcmp(value.phase, expected) == 0; }
static void no_write_refusal(const Scope::Status& value, const char* reason) {
    check(phase(value, "refused") && !value.entered && !value.active && !value.restore_required,
          "refusal does not claim active policy");
    check(std::strcmp(value.reason, reason) == 0, "refusal reason exact");
    check(stub::calls(Api::set_priority) == 0 && stub::live() == 0, "refusal writes no priority and closes handle");
}
static void restored(const Scope::Status& value, bool interference_allowed = false) {
    check(value.relative_priority_restored && value.restore_verified && !value.restore_required &&
          !value.active && value.handle_closed && !value.handle_open &&
          (phase(value, "restored") || (interference_allowed && phase(value, "restored_with_interference"))),
          "explicit finish verifies restoration and closure");
    check(value.restore_begin_qpc >= value.before_restore.end_qpc &&
          value.restored.begin_qpc >= value.restore_begin_qpc &&
          value.restore_end_qpc >= value.restored.end_qpc, "restoration QPC bracket ordered");
}

static void basic_controls() {
    stub::reset();
    { Scope scope; const auto value = scope.snapshot();
      check(value.supported && !value.enter_attempted && !value.active && !value.handle_open, "constructor inert"); }
    check(stub::state.history.empty(), "constructor/snapshot/destructor before entry make no Win32 calls");
    { Scope scope; const auto value = scope.enter(true); no_write_refusal(value, "main_thread");
      check(value.main_thread_refused && stub::state.history.empty(), "Main rejection precedes every Win32 call");
      check(scope.enter(false).reenter_refused, "refused Main cannot later enter"); }
    for (DWORD cls : {NORMAL_PRIORITY_CLASS, BELOW_NORMAL_PRIORITY_CLASS, ABOVE_NORMAL_PRIORITY_CLASS}) {
        for (bool disabled : {false, true}) {
            stub::reset(); stub::state.process_class = cls; stub::owner()->boost_disabled = disabled;
            Scope scope; const auto value = scope.enter(false);
            check(phase(value, "active") && value.entered && value.active && value.restore_required, "eligible scope enters");
            check(value.before.relative_priority == 0 && value.applied.relative_priority == 1 &&
                  value.before.process_priority_class == cls && value.applied.process_priority_class == cls &&
                  value.before.dynamic_boost_disabled == disabled && value.applied.dynamic_boost_disabled == disabled,
                  "only relative owner priority changes");
            check(value.process_id == 51 && value.thread_id == stub::owner()->tid &&
                  value.thread_creation_filetime == stub::owner()->creation && value.qpc_frequency == 10000000,
                  "retained current-thread identity and clock joined");
            check(value.apply_begin_qpc >= value.before.end_qpc && value.applied.begin_qpc >= value.apply_begin_qpc &&
                  value.apply_end_qpc >= value.applied.end_qpc, "application QPC bracket ordered");
            check(scope.enter(false).reenter_refused && stub::calls(Api::set_priority) == 1, "reentry cannot elevate again");
            restored(scope.finish());
            const auto again = scope.finish();
            check(again.finish_calls == 2 && stub::calls(Api::set_priority) == 2 && stub::calls(Api::close) == 1,
                  "repeated finish is idempotent");
            check(scope.enter(false).reenter_refused && stub::calls(Api::set_priority) == 2, "finished scope cannot reenter");
            check(stub::state.bad_arguments == 0 && stub::live() == 0, "private duplicate access exactly limited query plus set");
        }
    }
    for (int priority : {-15, -2, -1, 1, 2, 15}) {
        stub::reset(); stub::set_priority(stub::owner(), priority); Scope scope;
        no_write_refusal(scope.enter(false), "original_policy_ineligible");
    }
    for (DWORD cls : {DWORD{0x40}, DWORD{0x80}, DWORD{0x100}}) {
        stub::reset(); stub::state.process_class = cls; Scope scope;
        no_write_refusal(scope.enter(false), "original_policy_ineligible");
    }
}

static void refusal_controls() {
    for (auto entry : std::vector<std::pair<Api, const char*>>{{Api::duplicate,"duplicate_current_thread_failed"},
            {Api::pid,"thread_identity_failed"},{Api::tid,"thread_identity_failed"},
            {Api::times,"thread_creation_identity_failed"},{Api::frequency,"qpc_frequency_failed"},
            {Api::priority,"original_policy_query_failed"},{Api::process_class,"original_policy_query_failed"},
            {Api::boost,"original_policy_query_failed"},{Api::qpc,"original_policy_query_failed"}}) {
        stub::reset(); stub::fail(entry.first, 1, 4321); Scope scope; const auto value = scope.enter(false);
        no_write_refusal(value, entry.second);
        const auto error = entry.first == Api::duplicate ? value.duplicate_error :
            entry.first == Api::pid || entry.first == Api::tid || entry.first == Api::times ? value.identity_error :
            entry.first == Api::priority ? value.before.priority_error :
            entry.first == Api::process_class ? value.before.process_class_error :
            entry.first == Api::boost ? value.before.boost_error : value.clock_error;
        check(error == 4321, "first API failure retained before later calls");
    }
    for (bool pid : {false, true}) {
        stub::reset(); if (pid) stub::state.override_pid = 52; else stub::state.override_tid = 999;
        Scope scope; const auto value = scope.enter(false); no_write_refusal(value, "thread_identity_mismatch");
        check(value.identity_error == ERROR_INVALID_DATA, "wrong retained identity refuses");
    }
    stub::reset(); stub::state.zero_creation = true;
    { Scope scope; no_write_refusal(scope.enter(false), "thread_creation_identity_invalid"); }
    for (auto frequency : {std::int64_t{0}, std::int64_t{-1}}) {
        stub::reset(); stub::state.frequency = frequency; Scope scope;
        no_write_refusal(scope.enter(false), "qpc_frequency_invalid");
    }
    for (std::uint64_t ordinal : {1ULL, 2ULL, 3ULL}) {
        for (bool api_failure : {false, true}) {
            stub::reset(); if (api_failure) stub::fail(Api::qpc, ordinal, 777);
            else stub::state.clock_override[ordinal] = 0;
            Scope scope; no_write_refusal(scope.enter(false), ordinal == 3 ? "apply_clock_failed" : "original_policy_query_failed");
        }
    }
    stub::reset(); stub::state.clock_override[2] = 900000;
    { Scope scope; no_write_refusal(scope.enter(false), "original_policy_query_failed"); }
    stub::reset(); stub::state.clock_override[3] = 900000;
    { Scope scope; no_write_refusal(scope.enter(false), "apply_clock_failed"); }
}

static void application_failure_controls() {
    for (bool mutated : {false, true}) {
        stub::reset(); stub::fail(Api::set_priority, 1, 431); stub::state.failed_set_has_effect = mutated;
        Scope scope; const auto value = scope.enter(false);
        check(!value.entered && value.apply_called && !value.apply_succeeded && value.apply_error == 431,
              "failed priority write never claims entry");
        check(value.restore_called && value.restore_attempts == 1 && value.relative_priority_restored &&
              !value.restore_required && stub::priority(stub::owner()) == 0 && stub::live() == 0,
              "even ambiguous failed write is restored");
        check(stub::writes().size() == 2 && stub::writes()[1].value == 0, "restoration intent precedes failed apply");
    }
    for (auto api : {Api::priority, Api::process_class, Api::boost}) {
        stub::reset(); stub::fail(api, 2, 456); Scope scope; const auto value = scope.enter(false);
        check(!value.entered && value.apply_succeeded && value.restore_called && value.restore_verified,
              "failed applied-policy query restores rather than accepting entry");
        check(std::strcmp(value.reason, "apply_verification_failed") == 0, "failed applied witness explicit");
    }
    for (std::uint64_t ordinal : {4ULL, 5ULL, 6ULL}) {
        stub::reset(); stub::fail(Api::qpc, ordinal, 567); Scope scope; const auto value = scope.enter(false);
        check(!value.entered && value.restore_called && value.relative_priority_restored && value.clock_error == 567,
              "failed applied clock returns original priority");
    }
    stub::reset(); stub::state.no_effect_sets.insert(1);
    { Scope scope; const auto value = scope.enter(false);
      check(!value.entered && value.apply_succeeded && value.restore_called && stub::priority(stub::owner()) == 0,
            "success without requested priority effect is refused"); }
    for (bool boost : {false, true}) {
        stub::reset(); if (boost) stub::state.change_boost_after_apply = true;
        else stub::state.class_after_apply = ABOVE_NORMAL_PRIORITY_CLASS;
        Scope scope; const auto value = scope.enter(false);
        check(!value.entered && value.policy_interference && value.relative_priority_restored &&
              !value.restore_verified && phase(value, "restored_with_interference"),
              "external class/boost interference never gets qualified restoration credit");
    }
}

static void restoration_controls() {
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before exit-query refusal"); stub::fail(Api::exit_code, 1, 812);
      const auto value = scope.finish(); restored(value); check(value.exit_code_error == 812, "exit query failure retained while restoring handle"); }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before real exit"); stub::terminate(stub::owner()); const auto value = scope.finish();
      check(value.thread_terminated && phase(value, "retired_after_thread_exit") && !value.restore_required &&
            !value.restore_verified && !value.relative_priority_restored && value.handle_closed,
            "terminated thread is retirement, not fabricated restoration");
      check(stub::calls(Api::set_priority) == 1, "terminated owner receives no restoration write"); }
    for (bool mutate : {false, true}) {
        stub::reset(); auto owner = stub::owner();
        { Scope scope; check(scope.enter(false).active, "entry before failed restore");
          stub::fail(Api::set_priority, 2, 654); stub::state.failed_set_has_effect = mutate;
          const auto value = scope.finish();
          check(value.restore_required && !value.restore_verified && !value.relative_priority_restored &&
                value.restore_failures == 1 && value.restore_error == 654 && value.last_restore_failure_error == 654 &&
                value.handle_open && phase(value, "restore_failed"), "failed restoration remains unresolved and retryable"); }
        check(stub::priority(owner) == 0 && stub::calls(Api::set_priority) == 3 && stub::live() == 0,
              "destructor retries failed explicit restoration once");
    }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before silent restore failure"); stub::state.no_effect_sets.insert(2);
      const auto failed = scope.finish(); check(failed.restore_required && !failed.restore_verified && failed.restore_failures == 1,
            "success without restored value remains unresolved");
      restored(scope.finish()); check(scope.snapshot().restore_failures == 1, "failure history survives later success"); }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before restored query failure"); stub::fail(Api::priority, 4, 733);
      check(scope.finish().restore_required, "unreadable restored priority cannot be claimed"); restored(scope.finish(), true); }
    for (auto api : {Api::process_class, Api::boost}) {
        stub::reset(); Scope scope; check(scope.enter(false).active, "entry before context verification refusal"); stub::fail(api, 4, 734);
        const auto value = scope.finish();
        check(value.relative_priority_restored && !value.restore_verified && !value.restore_required &&
              phase(value, "restored_unqualified") && value.handle_closed, "restored priority distinct from full context verification");
    }
    for (std::uint64_t ordinal : {9ULL, 10ULL, 11ULL, 12ULL}) {
        stub::reset(); Scope scope; check(scope.enter(false).active, "entry before restore clock refusal"); stub::fail(Api::qpc, ordinal, 735);
        const auto value = scope.finish();
        check(value.relative_priority_restored && !value.restore_verified && phase(value, "restored_unqualified"),
              "incomplete restore clock never claims verified restoration");
    }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before foreign priority write"); stub::set_priority(stub::owner(), 2);
      const auto value = scope.finish();
      check(value.policy_interference && value.restore_verified && value.relative_priority_restored &&
            phase(value, "restored_with_interference"), "intervening priority write retained despite final restoration"); }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before close failure"); stub::fail(Api::close, 1, 998);
      const auto value = scope.finish();
      check(value.restore_verified && value.handle_open && value.close_failures == 1 && value.close_error == 998,
            "failed close retains private handle and exact error");
      const auto retried = scope.finish();
      check(retried.handle_closed && retried.close_attempts == 2 && retried.close_failures == 1 &&
            retried.close_error == 0 && retried.last_close_failure_error == 998, "close retry retains historical failure"); }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before bounded destructor close retry");
      stub::fail(Api::close, 1, 991); stub::fail(Api::close, 2, 992); (void)scope.finish(); }
    check(stub::calls(Api::close) == 3 && stub::live() == 0, "explicit plus destructor close attempts are bounded");
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before persistent close refusal");
      stub::fail(Api::close, 1, 991); stub::fail(Api::close, 2, 992); stub::fail(Api::close, 3, 993);
      const auto value = scope.finish();
      check(value.restore_verified && value.handle_open && !value.handle_closed && value.close_error == 991,
            "priority restoration does not conceal unsuccessful handle cleanup"); }
    check(stub::calls(Api::close) == 3 && stub::live() == 1,
          "persistent OS close refusal remains a bounded adverse outcome, not a leak-free claim");
    // Release the deliberately refused simulated resource after the assertion.
    // This harness cleanup is not credited to the production scope.
    { const std::lock_guard lock(stub::state.mutex);
      for (auto handle : stub::state.handles) delete handle;
      stub::state.handles.clear(); }
    stub::reset(); auto owner = stub::owner();
    { Scope scope; check(scope.enter(false).active, "entry before persistent restore failure");
      stub::fail(Api::set_priority, 2, 801); stub::fail(Api::set_priority, 3, 802);
      const auto failed = scope.finish(); check(failed.restore_required && !failed.restore_verified, "persistent OS refusal explicitly unresolved"); }
    check(stub::calls(Api::set_priority) == 3 && stub::live() == 0 && stub::priority(owner) == 1,
          "persistent OS refusal is not disguised as restored; fallback closes handle with bounded attempts");
    stub::set_priority(owner, 0); // Reset the simulated external state, not a production cleanup claim.
}

static void retained_identity_controls() {
    stub::reset(); auto owner = stub::owner();
    { Scope scope; const auto entered = scope.enter(false); check(entered.active, "entry before foreign finish");
      Scope::Status result; int foreign_priority = -1; DWORD caller = 0;
      std::thread other([&] { const auto foreign = stub::owner(); caller = foreign->tid;
          result = scope.finish(); foreign_priority = stub::priority(foreign); }); other.join();
      restored(result);
      check(result.finish_on_other_thread && result.finish_thread_id == caller && caller != owner->tid && foreign_priority == 0,
            "foreign finish restores original retained owner without elevating caller");
      const auto writes = stub::writes();
      check(writes.size() == 2 && writes[1].caller == caller && writes[1].target == owner->tid && writes[1].value == 0,
            "foreign restoration targets retained handle, not caller pseudo-handle"); }
    stub::reset(); owner = stub::owner();
    { auto scope = std::make_unique<Scope>(); check(scope->enter(false).active, "entry before foreign destructor");
      std::thread other([owned = std::move(scope)]() mutable { owned.reset(); }); other.join(); }
    check(stub::priority(owner) == 0 && stub::calls(Api::set_priority) == 2 && stub::live() == 0,
          "foreign final release restores retained original owner");
    stub::reset(); owner = stub::owner();
    { Scope scope; check(scope.enter(false).active, "entry before reused numeric TID"); stub::terminate(owner);
      auto replacement = std::make_shared<ThreadState>(ThreadState{owner->tid, owner->creation + 999, 0, false, STILL_ACTIVE});
      stub::current = replacement; const auto value = scope.finish();
      check(value.thread_terminated && !value.restore_verified && replacement->priority == 0 && stub::calls(Api::set_priority) == 1,
            "reused TID cannot redirect retained-handle restoration to new lifetime"); }
    stub::reset();
    { Scope scope; check(scope.enter(false).active, "entry before concurrent finishes");
      std::vector<std::thread> finishers;
      for (int i = 0; i < 8; ++i) finishers.emplace_back([&] { for (int n = 0; n < 16; ++n) { (void)scope.snapshot(); (void)scope.finish(); } });
      for (auto& thread : finishers) thread.join();
      check(scope.snapshot().finish_calls == 128 && stub::calls(Api::set_priority) == 2 && stub::calls(Api::close) == 1,
            "concurrent snapshots/finishes cannot duplicate writes or close"); }
    for (int i = 0; i < 100; ++i) {
        stub::reset(); Scope scope; check(scope.enter(false).active, "rapid scope entry"); restored(scope.finish());
    }
}

static void population_controls() {
    for (int population = 1; population <= 32; ++population) {
        stub::reset();
        std::vector<std::unique_ptr<Scope>> scopes;
        std::vector<Scope::Status> entries(population), exits(population);
        for (int i = 0; i < population; ++i) scopes.push_back(std::make_unique<Scope>());
        std::barrier entered(population + 1), release(population + 1);
        std::atomic<bool> observing{true}; std::atomic<unsigned> snapshots{0};
        std::latch observer_started(1);
        std::thread observer([&] {
            (void)scopes.front()->snapshot(); snapshots.fetch_add(1); observer_started.count_down();
            while (observing.load(std::memory_order_acquire)) {
                for (auto& scope : scopes) {
                    const auto value = scope->snapshot();
                    if (value.restore_verified && (value.restore_required || value.active)) std::abort();
                    snapshots.fetch_add(1, std::memory_order_relaxed);
                }
                std::this_thread::yield();
            }
        });
        observer_started.wait();
        std::vector<std::thread> workers;
        for (int i = 0; i < population; ++i) workers.emplace_back([&, i] {
            entries[i] = scopes[i]->enter(false); entered.arrive_and_wait(); release.arrive_and_wait();
            exits[i] = scopes[i]->finish();
        });
        entered.arrive_and_wait();
        std::set<std::pair<DWORD, std::uint64_t>> identities;
        for (int i = 0; i < population; ++i) {
            check(entries[i].active && entries[i].entered, "every population member enters independently");
            identities.emplace(entries[i].thread_id, entries[i].thread_creation_filetime);
            check(scopes[i]->snapshot().active, "concurrent owner status observable while active");
        }
        release.arrive_and_wait(); for (auto& worker : workers) worker.join();
        observing.store(false, std::memory_order_release); observer.join();
        check(snapshots.load() > 0 && identities.size() == static_cast<std::size_t>(population),
              "population has live snapshots and distinct actual test-thread identities");
        for (const auto& result : exits) restored(result);
        check(stub::calls(Api::set_priority) == static_cast<std::uint64_t>(population * 2) &&
              stub::calls(Api::close) == static_cast<std::uint64_t>(population) &&
              stub::live() == 0 && stub::state.bad_arguments == 0, "population retires with exact writes and no retained handles");
    }
}

int main() {
    basic_controls(); refusal_controls(); application_failure_controls(); restoration_controls();
    retained_identity_controls(); population_controls();
    std::printf("PASS worker owner policy Windows API controls: %d checks; populations 1..32; Linux stubs, no Windows kernel claim\n", checks);
}
