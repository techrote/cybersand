"""PERF-ENGINE-001C candidate EP1: parallel 8-bit epoch-wrap clear.

Every 256 ticks begin_tick clears the epoch byte of every resident cell on the
owner thread (+2.8 ms on that tick at 2048^2). EP1 splits the dense chunk
directory into pool tasks (16 slices) and clears those chunks in parallel, then
clears serially any chunk outside the directory window. Each chunk is cleared
exactly once and the operation is a pure per-cell store of 0, so the result is
identical to the serial loop. Without a pool, or with few chunks, the original
serial loop runs. No allocation. Applies to native/src/world.cpp of 2e8d81dd9.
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
        const auto directory_size = chunk_directory_.size();
        if (parallel_ != nullptr && parallel_->pool != nullptr && directory_size >= 64U) {
            // EP1: the directory holds each in-window chunk exactly once.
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
                const auto dx = static_cast<std::uint64_t>(coord.x - chunk_directory_x_);
                const auto dy = static_cast<std::uint64_t>(coord.y - chunk_directory_y_);
                if (dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
                    dy < static_cast<std::uint64_t>(chunk_directory_height_)) continue;
                for (auto& cell : chunk->cells) cell.set_epoch(0);
            }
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
print("EP1 parallel epoch clear patched")
