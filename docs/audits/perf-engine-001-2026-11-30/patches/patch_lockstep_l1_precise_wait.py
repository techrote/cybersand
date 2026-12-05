"""PERF-ENGINE-001C candidate L1: timer-resolution-independent worker poll waits.

Root cause (traced): the simulation worker's sample-fenced pacing wait polls with
OS.delay_usec(250) = Sleep(1) on Windows. When the process's effective timer
resolution falls back to the default (observed in unattended graphical runs: 1-2
polls per ~15 ms wait), a body sample published early in the wait is not seen
until the timer deadline, so the native tick starts a frame late and lockstep
physics plateaus near 30-45 steps/s.

L1 adds CyberNativeCellWorld.precise_delay_usec(usec): a per-thread
high-resolution waitable timer (CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, Windows
10 1803+) whose waits do not depend on timer resolution; elsewhere, or if the
timer is unavailable, it falls back to std::this_thread::sleep_for. The worker's
three short poll sleeps call it. Predicates, deadlines, sample fencing, one tick
per sample and every ownership rule are unchanged: only the poll granularity is.

Usage: patch_precise_wait.py <native-tree-root> <app-tree-root>
(native root has godot/native_extension; app root has godot/scripts.)
"""
from pathlib import Path
import sys

native, app = Path(sys.argv[1]), Path(sys.argv[2])


def patch(p, pairs):
    s = p.read_text(encoding="utf-8")
    for old, new in pairs:
        assert s.count(old) == 1, (p.name, s.count(old), old[:70])
        s = s.replace(old, new)
    p.write_bytes(s.encode("utf-8"))


patch(native / "godot/native_extension/cyber_native_cell_world.hpp", [
    ("    static void _bind_methods();", "    static void _bind_methods();\npublic:\n    static void precise_delay_usec(int64_t usec);\nprotected:"),
])
patch(native / "godot/native_extension/cyber_native_cell_world.cpp", [
    ('#include "cyber_native_cell_world.hpp"\n',
     '#include "cyber_native_cell_world.hpp"\n#if defined(_WIN32)\n#ifndef NOMINMAX\n#define NOMINMAX\n#endif\n#include <windows.h>\n#undef near\n#undef far\n#endif\n#include <thread>\n'),
    ("void CyberNativeCellWorld::_bind_methods() {\n",
     """void CyberNativeCellWorld::precise_delay_usec(int64_t usec) {
    if (usec <= 0) return;
#if defined(_WIN32)
    // One high-resolution waitable timer per calling thread (prototype: the
    // handle lives for the thread). Independent of timeBeginPeriod state.
    thread_local HANDLE timer = CreateWaitableTimerExW(nullptr, nullptr, 0x00000002U /*HIGH_RESOLUTION*/,
                                                      TIMER_ALL_ACCESS);
    if (timer != nullptr) {
        LARGE_INTEGER due;
        due.QuadPart = -static_cast<LONGLONG>(usec) * 10;
        if (SetWaitableTimer(timer, &due, 0, nullptr, nullptr, FALSE) && WaitForSingleObject(timer, INFINITE) == WAIT_OBJECT_0)
            return;
    }
#endif
    std::this_thread::sleep_for(std::chrono::microseconds(usec));
}

void CyberNativeCellWorld::_bind_methods() {
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("precise_delay_usec", "usec"), &CyberNativeCellWorld::precise_delay_usec);
"""),
])
patch(app / "godot/scripts/simulation_worker.gd", [
    ("\t\tOS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\tvar completed_usec: int = Time.get_ticks_usec()",
     "\t\tCyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\tvar completed_usec: int = Time.get_ticks_usec()"),
    ("\t\t\tOS.delay_usec(LOCKSTEP_POLL_USEC)\n", "\t\t\tCyberNativeCellWorld.precise_delay_usec(LOCKSTEP_POLL_USEC)\n"),
    ("\t\t\t\tOS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\t\t\t\tperf_polls += 1",
     "\t\t\t\tCyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)\n\t\t\t\tperf_polls += 1"),
])
print("L1 precise wait patched")
