"""PERF-ENGINE-001D candidate LW2 (after LW1): skip sleeping chunks in begin_tick.

Applies to native/src/world.cpp of accepted main 2e8d81dd9 (+ LW1).

begin_tick visits every resident chunk and activity block each tick to reset
change flags, service scheduled block wakes (next_interaction_tick) and handle
selected-region transitions. For a chunk that is inactive, unchanged, has no
due scheduled wake and no region transition this tick, that loop only stores
false into flags that are already false.

LW2 adds Chunk::earliest_due, a conservative lower bound of its blocks'
next_interaction_tick (0 = none):
* lowered wherever a block wake is scheduled (merge of job activity deadlines);
* recomputed from the blocks whenever the chunk is processed in full;
* set to 1 (forces processing, then recompute) when blocks are restored.
A stale low value only causes an unnecessary full pass, never a skip.
A chunk is skipped when !transition && !active && !changed_this_tick &&
(earliest_due == 0 || earliest_due > tick). CYBERSAND_LW2_VERIFY checks for a
skipped chunk that no block is changed, active or due; otherwise terminate.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world.cpp"
s = p.read_text()


def rep(a, b, count=1):
    global s
    assert s.count(a) == count, (s.count(a), a[:70])
    s = s.replace(a, b)


rep("""    bool active = false;
    bool changed_this_tick = false;
    std::uint32_t quiet_ticks = 0;
    bool dirty = false;""", """    bool active = false;
    bool changed_this_tick = false;
    // LW2: conservative lower bound of blocks' next_interaction_tick (0 = none).
    std::uint64_t earliest_due = 0;
    std::uint32_t quiet_ticks = 0;
    bool dirty = false;""")
rep("""    for (auto& [coord, chunk] : chunks_) {
        chunk->changed_this_tick = false;
        for (std::size_t index = 0; index < chunk->activity_blocks.size(); ++index) {
            auto& block = chunk->activity_blocks[index];
            block.changed_this_tick = false;""", """    for (auto& [coord, chunk] : chunks_) {
        if (!transition && !chunk->active && !chunk->changed_this_tick &&
            (chunk->earliest_due == 0 || chunk->earliest_due > tick_index_)) {
#if defined(CYBERSAND_LW2_VERIFY)
            for (const auto& block : chunk->activity_blocks)
                if (block.changed_this_tick || block.active ||
                    (block.next_interaction_tick != 0 && block.next_interaction_tick <= tick_index_))
                    std::terminate();
#endif
            continue;
        }
        chunk->changed_this_tick = false;
        std::uint64_t earliest = 0;
        for (std::size_t index = 0; index < chunk->activity_blocks.size(); ++index) {
            auto& block = chunk->activity_blocks[index];
            block.changed_this_tick = false;""")
# Recompute the bound at the end of the per-block loop body of a processed chunk.
rep("""            if (!transition) continue;
            const auto bounds = block_core_range(coord, index);
            const auto included = clip_core_range(bounds, selected_core_region_);
            const auto previous = clip_core_range(included, previous_core_region);""",
    """            if (block.next_interaction_tick != 0 && (earliest == 0 || block.next_interaction_tick < earliest))
                earliest = block.next_interaction_tick;
            if (!transition) continue;
            const auto bounds = block_core_range(coord, index);
            const auto included = clip_core_range(bounds, selected_core_region_);
            const auto previous = clip_core_range(included, previous_core_region);""")
p.write_bytes(s.encode())
s = p.read_text()
# Store the recomputed bound after the block loop: find the end of that loop.
anchor = """                if (settled_discovery_ != nullptr) {
                    const auto parent = discovery_parent_key(coord, index);
                    (void)settled_discovery_->witness_activity(parent, true);
                    observe_discovery_activity_parent(coord, index);
                }
            }
        }
    }
"""
assert s.count(anchor) == 1, s.count(anchor)
s = s.replace(anchor, """                if (settled_discovery_ != nullptr) {
                    const auto parent = discovery_parent_key(coord, index);
                    (void)settled_discovery_->witness_activity(parent, true);
                    observe_discovery_activity_parent(coord, index);
                }
            }
        }
        chunk->earliest_due = earliest;
    }
""")
# Scheduling a block wake lowers the bound.
old = """        const auto due = effects.activity_deadlines[index];
        if (due != 0 &&
            (block.next_interaction_tick == 0 || due < block.next_interaction_tick))
            block.next_interaction_tick = due;"""
assert s.count(old) == 1
s = s.replace(old, old + """
        if (due != 0 && (chunk->earliest_due == 0 || due < chunk->earliest_due)) chunk->earliest_due = due;""")
p.write_bytes(s.encode())

# Serial (owner) wake scheduling writes the block directly.
s = p.read_text()
old = "        next = due;\n"
assert s.count(old) == 1
s = s.replace(old, "        next = due;\n"
              "        if (chunk->earliest_due == 0 || due < chunk->earliest_due) chunk->earliest_due = due;  // LW2\n")
p.write_bytes(s.encode())

# Restored blocks: force one full pass.
q = Path(sys.argv[1]) / "native/src/world_pressure.inc"
t = q.read_text()
old = "        chunk.active = any_active;"
assert t.count(old) == 1
t = t.replace(old, old + "\n        chunk.earliest_due = 1;  // LW2: force a full begin_tick pass, which recomputes it")
q.write_bytes(t.encode())
print("LW2 begin_tick skip patched")
