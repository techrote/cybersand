"""Append per-tick Wave Flow pass deltas (us) and participants to the diagnostic tick log line 2."""
from pathlib import Path
import sys

f = Path(sys.argv[1]) / "godot/native_extension/cyber_native_cell_world.cpp"
s = f.read_bytes().decode()
old = """            for (int k = 0; k < 15; ++k) std::fprintf(log, " %.0f", cybersand::g_diag[k]);"""
assert s.count(old) == 1
new = old + """
            {
                static cybersand::WaveFlowDiagnostics previous{};
                const auto now = world_->wave_flow_diagnostics();
                std::fprintf(log, " W %.0f %.0f %.0f %.0f %.0f %u %u",
                    (now.prepare_nanoseconds - previous.prepare_nanoseconds) / 1e3,
                    (now.column_nanoseconds - previous.column_nanoseconds) / 1e3,
                    (now.flux_nanoseconds - previous.flux_nanoseconds) / 1e3,
                    (now.apply_nanoseconds - previous.apply_nanoseconds) / 1e3,
                    (now.launch_nanoseconds - previous.launch_nanoseconds) / 1e3,
                    now.last_tasks, now.maximum_participants);
                previous = now;
            }"""
f.write_bytes(s.replace(old, new).encode())
print("wave log patched")
