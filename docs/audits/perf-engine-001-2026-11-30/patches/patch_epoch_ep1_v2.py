"""PERF-ENGINE-001D production candidate EP1v2: parallel 8-bit epoch-wrap clear.

Applies to native/src/world.cpp of accepted main 2e8d81dd9.

Every 256 ticks begin_tick clears the epoch byte of every resident cell on the
owner thread. EP1 splits the dense chunk directory into 16 pool tasks and then
clears, on the owner, every resident chunk outside the directory window.
v2 changes from EP1:
* Window membership uses unsigned conversion before subtraction (no signed
  overflow for any int64 chunk coordinate), matching find_chunk's comparison.
* CYBERSAND_EPOCH_CLEAR_VERIFY (diagnostic builds): after the clear, every
  resident chunk must be in-window exactly once in the directory or out of
  window, and every resident cell's epoch must be 0; otherwise std::terminate.
Without a pool, or with a directory smaller than 64 slots, the original serial
loop runs. No allocation; the result is a pure per-cell store of 0.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world.cpp"
s = p.read_text()
old = """    if (update_epoch_ == 0) {
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            for (auto& cell : chunk->cells) cell.set_epoch(0);
        }
        update_epoch_ = 1;
    }"""
new = """    if (update_epoch_ == 0) {
        const auto in_directory = [this](ChunkCoord coord) noexcept {
            const auto dx = static_cast<std::uint64_t>(coord.x) - static_cast<std::uint64_t>(chunk_directory_x_);
            const auto dy = static_cast<std::uint64_t>(coord.y) - static_cast<std::uint64_t>(chunk_directory_y_);
            return dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
                   dy < static_cast<std::uint64_t>(chunk_directory_height_);
        };
        const auto directory_size = chunk_directory_.size();
        if (parallel_ != nullptr && parallel_->pool != nullptr && directory_size >= 64U) {
            // EP1: the directory holds each in-window resident chunk exactly once.
            struct EpochContext { Chunk* const* directory; std::size_t size; std::size_t tasks; } context{
                chunk_directory_.data(), directory_size, 16U};
            const auto clear_slice = +[](void* raw, std::size_t task) noexcept {
                const auto& c = *static_cast<EpochContext*>(raw);
                const auto first = c.size * task / c.tasks, last = c.size * (task + 1U) / c.tasks;
                for (auto i = first; i < last; ++i)
                    if (c.directory[i] != nullptr)
                        for (auto& cell : c.directory[i]->cells) cell.set_epoch(0);
            };
            parallel_->pool->dispatch(context.tasks, &context, clear_slice);
            for (auto& [coord, chunk] : chunks_) {
                if (in_directory(coord)) continue;
                for (auto& cell : chunk->cells) cell.set_epoch(0);
            }
#if defined(CYBERSAND_EPOCH_CLEAR_VERIFY)
            std::size_t in_window = 0, listed = 0;
            for (const auto* entry : chunk_directory_) listed += entry != nullptr ? 1U : 0U;
            for (const auto& [coord, chunk] : chunks_) {
                if (in_directory(coord)) {
                    ++in_window;
                    if (find_chunk(coord) != chunk.get()) std::terminate();
                }
                for (const auto& cell : chunk->cells) if (cell.epoch_value() != 0) std::terminate();
            }
            if (in_window != listed) std::terminate();  // each in-window chunk listed exactly once
#endif
        } else {
            for (auto& [coord, chunk] : chunks_) {
                (void)coord;
                for (auto& cell : chunk->cells) cell.set_epoch(0);
            }
        }
        update_epoch_ = 1;
    }"""
assert s.count(old) == 1
s = s.replace(old, new)
p.write_bytes(s.encode())
print("EP1v2 parallel epoch clear patched")
