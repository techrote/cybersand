"""PERF-ENGINE-001 scratch diagnostic: per-tick phase timers inside World (scratch copy only).

Adds cybersand::g_diag[] (microseconds) filled by World::tick_phased:
 [0] begin_tick total  [1] advance_wave_flow  [2] gather_active_cores
 [3..6] phase pass dispatch wall (pass order)  [7..10] phase pass merge
 [11] finish_tick  [12] epoch wrap clear  [13] pressure prep  [14] ballistic
and extends the patch_ticklog.py line with them. Diagnostic only.
"""
from pathlib import Path
import sys

root = Path(sys.argv[1])
w = root / "native/src/world.cpp"
s = w.read_bytes().decode()


def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:70], s.count(old))
    s = s.replace(old, new)


rep("namespace cybersand {\nnamespace {", "namespace cybersand {\ndouble g_diag[16];\nnamespace {")
rep("""void World::begin_tick(TickStats& stats) {
    ++tick_index_;""", """void World::begin_tick(TickStats& stats) {
    const auto diag_begin = std::chrono::steady_clock::now();
    const auto diag_us = [](std::chrono::steady_clock::time_point a) {
        return std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - a).count(); };
    ++tick_index_;""")
rep("""    if (update_epoch_ == 0) {
        for (auto& [coord, chunk] : chunks_) {""", """    if (update_epoch_ == 0) {
        const auto diag_wrap = std::chrono::steady_clock::now();
        for (auto& [coord, chunk] : chunks_) {""")
rep("""            for (auto& cell : chunk->cells) cell.set_epoch(0);
        }
        update_epoch_ = 1;
    }""", """            for (auto& cell : chunk->cells) cell.set_epoch(0);
        }
        update_epoch_ = 1;
        g_diag[12] = diag_us(diag_wrap);
    } else g_diag[12] = 0;""")
rep("""    advance_ballistic_water();
    // Serial, deterministic gas topology and head preparation. It may wake
    // sleeping blocks, so it precedes the active-chunk list for this tick.
    if (pressure_ != nullptr) prepare_pressure_tick();
    // Bulk strip-parallel Water rounds; they may wake blocks for other materials.
    if (wave_ != nullptr) advance_wave_flow(stats);
""", """    { const auto t = std::chrono::steady_clock::now(); advance_ballistic_water(); g_diag[14] = diag_us(t); }
    { const auto t = std::chrono::steady_clock::now(); if (pressure_ != nullptr) prepare_pressure_tick(); g_diag[13] = diag_us(t); }
    { const auto t = std::chrono::steady_clock::now(); if (wave_ != nullptr) advance_wave_flow(stats); g_diag[1] = diag_us(t); }
""")
rep("""    stats.active_chunks_before = active_chunk_scratch_.size();
}""", """    stats.active_chunks_before = active_chunk_scratch_.size();
    g_diag[0] = diag_us(diag_begin);
}""")
rep("""TickStats World::tick_phased() {
    TickStats stats{};
    begin_tick(stats);
    gather_active_cores();""", """TickStats World::tick_phased() {
    TickStats stats{};
    begin_tick(stats);
    auto diag_t = std::chrono::steady_clock::now();
    const auto diag_lap = [&diag_t]() {
        const auto now = std::chrono::steady_clock::now();
        const auto v = std::chrono::duration<double, std::micro>(now - diag_t).count();
        diag_t = now; return v; };
    gather_active_cores();
    g_diag[2] = diag_lap();""")
rep("""        if (parallel_->pool != nullptr &&
            parallel_->phase_job_indices.size() >= config_.parallel_job_threshold) {""", """        (void)diag_lap();
        if (parallel_->pool != nullptr &&
            parallel_->phase_job_indices.size() >= config_.parallel_job_threshold) {""")
rep("""        for (const auto core_index : parallel_->phase_job_indices) {
            const auto& result = parallel_->results[core_index];
            stats.visited_cells += result.stats.visited_cells;
            stats.moved_cells += result.stats.moved_cells;
            merge_job_effects(result.effects);
        }
    }

    finish_tick(stats);""", """        g_diag[3 + pass] = diag_lap();
        for (const auto core_index : parallel_->phase_job_indices) {
            const auto& result = parallel_->results[core_index];
            stats.visited_cells += result.stats.visited_cells;
            stats.moved_cells += result.stats.moved_cells;
            merge_job_effects(result.effects);
        }
        g_diag[7 + pass] = diag_lap();
    }

    finish_tick(stats);
    g_diag[11] = diag_lap();""")
w.write_bytes(s.encode())

c = root / "godot/native_extension/cyber_native_cell_world.cpp"
t = c.read_bytes().decode()
old = """region ? (long long)region->width : -1LL, region ? (long long)region->height : -1LL);"""
assert t.count(old) == 1
t = t.replace(old, old + """
            for (int k = 0; k < 15; ++k) std::fprintf(log, " %.0f", cybersand::g_diag[k]);
            std::fprintf(log, "\\n");""")
t = t.replace('%lld %lld %lld %lld\\\\n",', '%lld %lld %lld %lld",')
t = t.replace('#include <cstdlib>\n', '#include <cstdlib>\nnamespace cybersand { extern double g_diag[16]; }\n', 1)
c.write_bytes(t.encode())
print("patched phases")
