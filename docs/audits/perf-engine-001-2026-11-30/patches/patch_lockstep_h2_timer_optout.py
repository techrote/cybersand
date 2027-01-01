"""PERF-ENGINE-001B candidate H2: process-local opt-out of Windows timer-resolution throttling.

Windows 11 may stop honouring a process's 1 ms timer request (Godot's
timeBeginPeriod) while its windows are occluded or minimised, so Sleep(1) -
OS.delay_usec(250) in the simulation worker's lockstep polls - takes ~15.6 ms
and the native tick starts a whole physics frame late. At GDExtension load,
H2 asks Windows to keep honouring the resolution for this process only
(SetProcessInformation ProcessPowerThrottling, IGNORE_TIMER_RESOLUTION
cleared-state). No machine-wide setting changes; no elevation.
Applies to godot/native_extension/register_types.cpp of main 2e8d81dd9.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "godot/native_extension/register_types.cpp"
s = p.read_text()
old = "void initialize_cybersand_native(ModuleInitializationLevel level) {\n    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;\n"
assert s.count(old) == 1
s = s.replace(old, old + """#if defined(_WIN32)
    {
        // H2: keep this process's timer resolution while occluded/minimised.
        struct { ULONG version, control_mask, state_mask; } state{1U, 0x4U, 0U}; // IGNORE_TIMER_RESOLUTION, not ignored
        using SetInfo = BOOL(WINAPI*)(HANDLE, int, LPVOID, DWORD);
        if (auto set = reinterpret_cast<SetInfo>(GetProcAddress(GetModuleHandleW(L"kernel32.dll"), "SetProcessInformation")))
            (void)set(GetCurrentProcess(), 4 /* ProcessPowerThrottling */, &state, sizeof state);
    }
#endif
""")
s = s.replace("#include <gdextension_interface.h>", "#if defined(_WIN32)\n#define NOMINMAX\n#include <windows.h>\n#undef near\n#undef far\n#endif\n#include <gdextension_interface.h>", 1)
p.write_bytes(s.encode())
print("H2 patched", p)
