"""PERF-ENGINE-001D candidate LW1: skip per-block finish_tick work for inactive chunks.

Applies to native/src/world.cpp of accepted main 2e8d81dd9.

finish_tick visits every resident chunk and every activity block on the owner
thread each tick. For a chunk whose `active` flag is false no block is active:
every activation site also sets chunk->active (world.cpp wake paths, pressure
row wakes merged on the owner, deserialization recomputes it), so the block loop
would only `continue` for each block, and the epilogue would store
active=false, quiet_ticks=sleep_after and count dirtiness. LW1 performs exactly
that epilogue without the block loop. CYBERSAND_LW1_VERIFY checks the invariant
(no active block in a chunk marked inactive) and terminates otherwise.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world.cpp"
s = p.read_text()
old = """void World::finish_tick(TickStats& stats) {
    for (auto& [coord, chunk] : chunks_) {
        bool any_active_block = false;"""
new = """void World::finish_tick(TickStats& stats) {
    for (auto& [coord, chunk] : chunks_) {
        if (!chunk->active) {
            // LW1: every activation also marks its chunk, so no block here is active.
#if defined(CYBERSAND_LW1_VERIFY)
            for (const auto& block : chunk->activity_blocks) if (block.active) std::terminate();
#endif
            chunk->quiet_ticks = config_.sleep_after_quiet_ticks;
            if (chunk->dirty) ++stats.dirty_chunks;
            continue;
        }
        bool any_active_block = false;"""
assert s.count(old) == 1
s = s.replace(old, new)
p.write_bytes(s.encode())
print("LW1 finish_tick skip patched")
