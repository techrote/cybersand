"""Scratch diagnostic: per-task thread cycles (QueryThreadCycleTime) and per-tick page faults (Windows)."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
p = root / "native/src/persistent_worker_pool.hpp"
s = p.read_bytes().decode()
s = s.replace("#include <chrono>\nnamespace cybersand {", "#include <chrono>\n#if defined(_WIN32)\n#include <windows.h>\n#endif\nnamespace cybersand {", 1)
s = s.replace(" g_pool_participant_sum{0}, g_pool_first_task_delay_ns{0}; }",
              " g_pool_participant_sum{0}, g_pool_first_task_delay_ns{0}, g_pool_cycles{0}; }", 1)
old = """                function(context, task);
                cybersand::g_pool_busy_ns"""
assert s.count(old) == 1
s = s.replace(old, """#if defined(_WIN32)
                ULONG64 diag_c0 = 0, diag_c1 = 0;
                QueryThreadCycleTime(GetCurrentThread(), &diag_c0);
#endif
                function(context, task);
#if defined(_WIN32)
                QueryThreadCycleTime(GetCurrentThread(), &diag_c1);
                cybersand::g_pool_cycles += diag_c1 - diag_c0;
#endif
                cybersand::g_pool_busy_ns""")
p.write_bytes(s.encode())

c = root / "godot/native_extension/cyber_native_cell_world.cpp"
t = c.read_bytes().decode()
old = """                pw = w; pb = b; pd = d; pp = q; pf = f;
            }"""
assert t.count(old) == 1
t = t.replace(old, old + """
            {
                static unsigned long long pc = 0, ppf = 0;
                const unsigned long long cyc = cybersand::g_pool_cycles;
                unsigned long long faults = 0;
#if defined(_WIN32)
                PROCESS_MEMORY_COUNTERS pmc{};
                if (GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof pmc)) faults = pmc.PageFaultCount;
#endif
                std::fprintf(log, " C %.0f %llu", (cyc - pc) / 1e6, faults - ppf);
                pc = cyc; ppf = faults;
            }""")
t = t.replace('#include "../../native/src/persistent_worker_pool.hpp"', '#include "../../native/src/persistent_worker_pool.hpp"\n#if defined(_WIN32)\n#include <psapi.h>\n#endif', 1)
c.write_bytes(t.encode())
print("cycles patched")
