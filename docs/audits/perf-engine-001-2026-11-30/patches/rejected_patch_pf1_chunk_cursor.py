"""PERF-ENGINE-001C candidate PF1: per-cell chunk cursor in update_water_pressure.

PressureFlow's per-Water-cell kernel resolves about 17 neighbour cells, each
through address() + find_chunk() (find_chunk alone was 12% of PF2048 samples).
Almost every neighbour lies in the centre cell's chunk. PF1 resolves the centre
chunk once per call; `ref` and a local `local_material` (exactly
stored_material's contract: Empty when the chunk is absent) reuse it whenever
the neighbour's chunk coordinate equals the centre's and fall back to
find_chunk otherwise. Chunk storage is not created or destroyed during the
kernel, so the cached pointer equals find_chunk's result by construction.
Applies to native/src/world_pressure.inc of main 2e8d81dd9.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_pressure.inc"
s = p.read_text()
start = s.index("bool World::update_water_pressure(std::int64_t x, std::int64_t y, JobEffects* effects) {")
end = s.index("\n}\n", start) + 3
body = s[start:end]
old_ref = """    const auto ref = [this, effects](std::int64_t rx, std::int64_t ry) -> Ref {
        Ref out;
        out.at = address(rx, ry);
        out.chunk = find_chunk(out.at.chunk);
        if (out.chunk == nullptr && effects != nullptr) effects->overflow = true;
        return out;
    };"""
assert body.count(old_ref) == 1
new_ref = """    // PF1: the centre chunk is resolved once; same-chunk neighbours reuse it.
    const auto centre_at = address(x, y);
    Chunk* const centre_chunk = find_chunk(centre_at.chunk);
    const auto chunk_of = [this, &centre_at, centre_chunk](const Address& at) -> Chunk* {
        return at.chunk == centre_at.chunk ? centre_chunk : find_chunk(at.chunk);
    };
    const auto local_material = [this, &chunk_of](std::int64_t mx, std::int64_t my) -> Material {
        const auto at = address(mx, my);
        const auto* chunk = chunk_of(at);
        return chunk == nullptr ? Material::Empty : chunk->cells[at.index].material_value();
    };
    const auto ref = [this, effects, &chunk_of](std::int64_t rx, std::int64_t ry) -> Ref {
        Ref out;
        out.at = address(rx, ry);
        out.chunk = chunk_of(out.at);
        if (out.chunk == nullptr && effects != nullptr) effects->overflow = true;
        return out;
    };"""
head, tail = body.split(old_ref)
tail = tail.replace("stored_material(", "local_material(")
body = head + new_ref + tail
s = s[:start] + body + s[end:]
p.write_bytes(s.encode())
print("PF1 cursor patched; stored_material calls replaced after ref:", tail.count("local_material("))
