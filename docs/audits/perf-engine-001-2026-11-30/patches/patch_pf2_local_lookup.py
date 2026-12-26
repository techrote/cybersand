"""PERF-ENGINE-001E candidate PF2: same-chunk lookups in the PressureFlow Water kernel.

Applies to native/src/world_pressure.inc of accepted main 2e8d81dd9 (independent
of the other candidates).

World::update_water_pressure re-resolves world coordinates for the source cell and
its neighbours many times per call: stored_material(x, y) alone is evaluated up
to four times, and every ref() goes through find_chunk. Profiled on pf_dam 2048,
find_chunk is 12.6% of all samples, most of it from this kernel.

PF2 resolves the source cell's chunk once. Lookups whose chunk coordinate equals
the source's reuse that pointer; others still call find_chunk. Chunk objects
never move or disappear during a kernel (the map holds unique_ptr and no
kernel erases chunks), and find_chunk is a pure lookup, so every lookup returns
the same pointer as before and every read sees the same live cell. A null
source chunk falls back to find_chunk. Nothing else changes.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_pressure.inc"
s = p.read_text()
start = s.index("bool World::update_water_pressure(std::int64_t x, std::int64_t y, JobEffects* effects) {")
end = s.index("\n}\n", start) + 3
body = s[start:end]

anchor = "    const auto direction = deterministic_direction(x, y);\n"
assert body.count(anchor) == 1
head, tail = body.split(anchor)
assert tail.count("stored_material(") == 13, tail.count("stored_material(")
tail = tail.replace("stored_material(", "pf2_stored(")
old_ref = """    const auto ref = [this, effects](std::int64_t rx, std::int64_t ry) -> Ref {
        Ref out;
        out.at = address(rx, ry);
        out.chunk = find_chunk(out.at.chunk);"""
assert tail.count(old_ref) == 1
tail = tail.replace(old_ref, """    const auto ref = [this, effects, &pf2_find](std::int64_t rx, std::int64_t ry) -> Ref {
        Ref out;
        out.at = address(rx, ry);
        out.chunk = pf2_find(out.at.chunk);""")
inserted = anchor + """    // PF2: resolve the source cell's chunk once; same-chunk lookups reuse it.
    const auto pf2_self = address(x, y);
    Chunk* const pf2_chunk = find_chunk(pf2_self.chunk);
    const auto pf2_find = [this, &pf2_self, pf2_chunk](ChunkCoord c) -> Chunk* {
        return pf2_chunk != nullptr && c == pf2_self.chunk ? pf2_chunk : find_chunk(c);
    };
    const auto pf2_stored = [this, &pf2_find](std::int64_t rx, std::int64_t ry) -> Material {
        const auto at = address(rx, ry);
        const auto* chunk = pf2_find(at.chunk);
#if defined(CYBERSAND_PF2_VERIFY)
        if (chunk != find_chunk(at.chunk)) std::terminate();
#endif
        return chunk == nullptr ? Material::Empty : chunk->cells[at.index].material_value();
    };
"""
s = s[:start] + head + inserted + tail + s[end:]
p.write_bytes(s.encode())

# Part 2: World::pressure_lateral_gradient samples x-2..x+2 on the source row and
# called find_chunk for each; same-chunk samples reuse the source chunk (`self`).
q = Path(sys.argv[1]) / "native/src/world_pressure_cache.inc"
t = q.read_text()
old = "        const auto target = address(nx,y); const auto* chunk = find_chunk(target.chunk);\n"
assert t.count(old) == 1
t = t.replace(old, """        const auto target = address(nx,y);
        const auto* chunk = target.chunk == at.chunk ? &self : find_chunk(target.chunk);  // PF2
#if defined(CYBERSAND_PF2_VERIFY)
        if (chunk != find_chunk(target.chunk)) std::terminate();
#endif
""")
q.write_bytes(t.encode())
print("PF2 local lookup patched")
