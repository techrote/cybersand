"""PERF-ENGINE-001E candidate LW3 (after LW1 + LW2): dense resident-chunk order.

Applies to native/ of accepted main 2e8d81dd9 + LW1 + LW2.

Three owner loops visit every resident chunk each tick: begin_tick's LW2
metadata pass, begin_tick's active-chunk collection, and finish_tick. Each
walks the std::unordered_map node list (a dependent cache miss per node) before
reading the chunk. LW3 keeps a dense vector of (coord, Chunk*) in exactly the
map's iteration order and walks that instead.

Exactness: the vector is rebuilt from chunks_ (same iteration, same order)
whenever membership or bucket layout may have changed: every successful
insertion, every chunks_.reserve (may rehash) and chunks_.clear. The map's
iteration order cannot change otherwise. Loop bodies are unchanged; no loop
body inserts or erases chunks (that would already invalidate the original map
iteration). CYBERSAND_LW3_VERIFY re-walks chunks_ at each use and terminates
on any difference. The rebuild allocates only when membership changed, which
already allocates the chunk itself.
"""
from pathlib import Path
import sys

root = Path(sys.argv[1])
h = root / "native/include/cybersand/world.hpp"
t = h.read_text()
old = "    std::unordered_map<ChunkCoord, std::unique_ptr<Chunk>, ChunkCoordHash> chunks_;\n"
assert t.count(old) == 1
t = t.replace(old, old + """    // LW3: chunks_ in its iteration order, rebuilt whenever membership or buckets may change.
    std::vector<std::pair<ChunkCoord, Chunk*>> resident_order_;
    bool resident_order_stale_ = true;
    void refresh_resident_order();
""")
h.write_bytes(t.encode())

p = root / "native/src/world.cpp"
s = p.read_text()


def rep(a, b, count=1):
    global s
    assert s.count(a) == count, (s.count(a), a[:80])
    s = s.replace(a, b)


rep("    chunks_.reserve(config_.initial_chunk_reserve);\n",
    "    chunks_.reserve(config_.initial_chunk_reserve);\n    resident_order_stale_ = true;\n")
rep("    chunks_.reserve(chunks_.size() + missing);\n",
    "    chunks_.reserve(chunks_.size() + missing);\n    resident_order_stale_ = true;\n")
rep("    chunks_.clear();\n", "    chunks_.clear();\n    resident_order_stale_ = true;\n")
rep("    const auto [iterator, inserted] = chunks_.try_emplace(coord, std::move(chunk));\n",
    "    const auto [iterator, inserted] = chunks_.try_emplace(coord, std::move(chunk));\n"
    "    if (inserted) resident_order_stale_ = true;\n")
# The three per-resident-chunk owner loops.
rep("""    for (auto& [coord, chunk] : chunks_) {
        if (!transition && !chunk->active && !chunk->changed_this_tick &&""",
    """    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {
        if (!transition && !chunk->active && !chunk->changed_this_tick &&""")
rep("""    for (const auto& [coord, chunk] : chunks_) {
        if (chunk->active) {
            if (active_chunk_scratch_.size() >= config_.active_chunk_capacity) {""",
    """    refresh_resident_order();
    for (const auto& [coord, chunk] : resident_order_) {
        if (chunk->active) {
            if (active_chunk_scratch_.size() >= config_.active_chunk_capacity) {""")
rep("""void World::finish_tick(TickStats& stats) {
    for (auto& [coord, chunk] : chunks_) {""",
    """void World::refresh_resident_order() {
    if (resident_order_stale_) {
        resident_order_.clear();
        resident_order_.reserve(chunks_.size());
        for (auto& [coord, chunk] : chunks_) resident_order_.emplace_back(coord, chunk.get());
        resident_order_stale_ = false;
    }
#if defined(CYBERSAND_LW3_VERIFY)
    std::size_t i = 0;
    for (auto& [coord, chunk] : chunks_) {
        if (i >= resident_order_.size() || resident_order_[i].first != coord ||
            resident_order_[i].second != chunk.get())
            std::terminate();
        ++i;
    }
    if (i != resident_order_.size()) std::terminate();
#endif
}

void World::finish_tick(TickStats& stats) {
    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {""")
p.write_bytes(s.encode())
print("LW3 resident order patched")
