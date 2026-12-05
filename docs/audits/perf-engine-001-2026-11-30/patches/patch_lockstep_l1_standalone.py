"""PERF-ENGINE-001D production candidate L1 (standalone): timer-resolution-independent worker polls.

Applies to a clean tree of accepted main 2e8d81dd9 (no scratch instrumentation):
  godot/native_extension/cyber_native_cell_world.{hpp,cpp}
  godot/scripts/simulation_worker.gd

Mechanism (PERF-ENGINE-001C): the worker's sample-fenced waits poll with
OS.delay_usec(250|100) = Sleep(1) on Windows. When the process's effective timer
resolution lapses (trigger not identified), each poll sleeps 7-15 ms and a
published body sample waits for the pacing deadline: 30-45 Rapier steps/s.

L1: CyberNativeCellWorld.precise_delay_usec(usec), a per-thread
high-resolution waitable timer (CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, Windows
10 1803+) owned by a thread_local RAII object (CloseHandle at thread exit), with
the duration clamped to [0, 1 s] before conversion to 100 ns units. Any failure
(creation, SetWaitableTimer, wait) and every non-Windows platform use
std::this_thread::sleep_for. The worker's three short poll sleeps call it;
predicates, deadlines, one native tick per sample, coupling-only rules and all
ownership are unchanged.

Usage: patch_lockstep_l1_standalone.py <tree-root>
"""
from pathlib import Path
import sys

root = Path(sys.argv[1])


def patch(rel, pairs):
    p = root / rel
    s = p.read_text(encoding="utf-8")
    for old, new in pairs:
        assert s.count(old) == 1, (rel, s.count(old), old[:70])
        s = s.replace(old, new)
    p.write_bytes(s.encode("utf-8"))


patch("godot/native_extension/cyber_native_cell_world.hpp", [
    ("    static void _bind_methods();",
     "    static void _bind_methods();\npublic:\n"
     "    // Worker poll wait independent of the process timer resolution (PERF-ENGINE-001 L1).\n"
     "    static void precise_delay_usec(int64_t usec);\nprotected:"),
])
patch("godot/native_extension/cyber_native_cell_world.cpp", [
    ('#include "cyber_native_cell_world.hpp"\n',
     '#include "cyber_native_cell_world.hpp"\n#if defined(_WIN32)\n#ifndef NOMINMAX\n#define NOMINMAX\n#endif\n'
     '#include <windows.h>\n#undef near\n#undef far\n#endif\n#include <thread>\n'),
    ("void CyberNativeCellWorld::_bind_methods() {\n",
     """namespace {
constexpr int64_t kMaximumPreciseDelayUsec = 1000000;
#if defined(_WIN32)
// One high-resolution waitable timer per calling thread, closed when the thread
// exits. A failed creation is remembered so the thread falls back permanently.
struct PreciseWaitTimer {
    HANDLE handle = nullptr;
    PreciseWaitTimer() noexcept
        : handle(CreateWaitableTimerExW(nullptr, nullptr, 0x00000002U /*CREATE_WAITABLE_TIMER_HIGH_RESOLUTION*/,
                                        TIMER_ALL_ACCESS)) {}
    ~PreciseWaitTimer() { if (handle != nullptr) CloseHandle(handle); }
    PreciseWaitTimer(const PreciseWaitTimer&) = delete;
    PreciseWaitTimer& operator=(const PreciseWaitTimer&) = delete;
};
#endif
}  // namespace

void CyberNativeCellWorld::precise_delay_usec(int64_t usec) {
    if (usec <= 0) return;
    usec = std::min<int64_t>(usec, kMaximumPreciseDelayUsec);
#if defined(_WIN32)
    thread_local PreciseWaitTimer timer;
    if (timer.handle != nullptr) {
        LARGE_INTEGER due;
        due.QuadPart = -static_cast<LONGLONG>(usec) * 10;  // relative, 100 ns units; |usec| <= 1e6
        if (SetWaitableTimer(timer.handle, &due, 0, nullptr, nullptr, FALSE) &&
            WaitForSingleObject(timer.handle, INFINITE) == WAIT_OBJECT_0)
            return;
    }
#endif
    std::this_thread::sleep_for(std::chrono::microseconds(usec));
}

void CyberNativeCellWorld::_bind_methods() {
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("precise_delay_usec", "usec"),
                                &CyberNativeCellWorld::precise_delay_usec);
"""),
])
patch("godot/scripts/simulation_worker.gd", [
    ("\t\tOS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\tvar completed_usec: int = Time.get_ticks_usec()",
     "\t\tCyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\tvar completed_usec: int = Time.get_ticks_usec()"),
    ("\t\t\tOS.delay_usec(LOCKSTEP_POLL_USEC)\n", "\t\t\tCyberNativeCellWorld.precise_delay_usec(LOCKSTEP_POLL_USEC)\n"),
    ("\t\t\t\tOS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\t\t\t\tnow_usec = Time.get_ticks_usec()",
     "\t\t\t\tCyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\t\t\t\tnow_usec = Time.get_ticks_usec()"),
])
print("L1 standalone patched", root)
