"""Scratch diagnostic (after W2): classify processed chunk-column segments.

For every fully processed column, counts chunk segments that are inert (nowet
!= 0 before the pass) in the top run (prefix), bottom run (suffix), the middle,
and non-inert. Printed at exit. Never production source.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_wave.inc"
s = p.read_text()
anchor = "void World::wake_wave_chunk(Chunk& chunk) noexcept {"
assert s.count(anchor) == 1
s = s.replace(anchor, """namespace seg_stats {
inline std::atomic<unsigned long long> prefix{0}, suffix{0}, middle{0}, live{0}, columns{0}, prefix_top_solid{0}, suffix_top_solid{0};
struct Printer { ~Printer() { std::fprintf(stderr, "seg_stats columns %llu prefix %llu suffix %llu middle %llu live %llu suffix_top_solid %llu\\n",
    columns.load(), prefix.load(), suffix.load(), middle.load(), live.load(), suffix_top_solid.load()); } };
inline Printer printer;
}
""" + anchor, 1)
old = """        if (!masked_column) {
            // A column that is dry in every chunk of the group cannot change:"""
assert s.count(old) == 1
s = s.replace(old, """        // seg_stats: classify after the W1 inert skip (columns reaching here may still dry-skip below).
        {
            bool dry_all = !masked_column;
            for (std::uint32_t c = 0; c < task.count && dry_all; ++c)
                dry_all = entries[c].chunk->wave->min_y == 0 && entries[c].chunk->wave->max_y == size &&
                          entries[c].chunk->wave->dry[static_cast<std::size_t>(lx)] != 0U;
            if (!dry_all) {
                std::uint32_t top = 0, bottom = task.count;
                while (top < task.count && entries[top].chunk->wave->nowet[static_cast<std::size_t>(lx)] != 0U) ++top;
                while (bottom > top && entries[bottom - 1].chunk->wave->nowet[static_cast<std::size_t>(lx)] != 0U) --bottom;
                unsigned long long mid = 0, live = 0;
                for (auto c = top; c < bottom; ++c) (entries[c].chunk->wave->nowet[static_cast<std::size_t>(lx)] != 0U ? mid : live) += 1;
                seg_stats::columns += 1; seg_stats::prefix += top; seg_stats::suffix += task.count - bottom;
                seg_stats::middle += mid; seg_stats::live += live;
                if (bottom < task.count && entries[bottom].chunk->cells[static_cast<std::size_t>(lx)].material_value() != Material::Empty)
                    seg_stats::suffix_top_solid += 1;
            }
        }
""" + old, 1)
p.write_text(s)
print("seg stats patched")
