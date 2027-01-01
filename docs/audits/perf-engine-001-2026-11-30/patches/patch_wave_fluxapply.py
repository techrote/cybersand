"""PERF-ENGINE-001 candidate W4 (applies after W1-W3): all-dry half fast path.

Flux: when a fully included chunk half has every face dry (existing dry marks,
or W1's nowet faces under a mask) and its right boundary face is solved and
unpaused, the per-face loop would only store 0 into each face. Do exactly that
with a row fill, and record a tick-local `flux_zeroed[half]` (derived, never
hashed). Apply: in such a half every outgoing face is 0, so a row changes
nothing unless its incoming boundary face is non-zero; such rows run the
original loop.
"""
from pathlib import Path
import sys

p = Path(sys.argv[1]) / "native/src/world_wave.inc"
s = p.read_text()


def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (s.count(old), old[:80])
    s = s.replace(old, new)


rep("""    std::vector<std::uint8_t> nowet;
""", """    std::vector<std::uint8_t> nowet;
    // W4, tick-local: the flux pass just stored 0 into every face of this half.
    std::array<bool, 2> flux_zeroed{};
""")
rep("""        const auto origin_x = state.sorted[task.first + c].coord.x * size;
        const auto origin_y = state.sorted[task.first + c].coord.y * size;
        for (std::int32_t ly = 0; ly < size; ++ly) {
            if (ly < wave.min_y || ly >= wave.max_y) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
            for (auto lx = start_x; lx < last_x; ++lx) {""",
    """        bool all_dry = size <= 1024 && wave.min_x == 0 && wave.min_y == 0 && wave.max_x == size && wave.max_y == size;
        if (all_dry && last_x == size)
            all_dry = !wave.right_paused && right != nullptr && right->wave->min_x == 0 && right->wave->max_x > 0 &&
                      right->wave->min_y == 0 && right->wave->max_y == size;
        for (auto lx = start_x; lx < last_x && all_dry; ++lx) all_dry = dry_face[lx];
        wave.flux_zeroed[task.half] = all_dry;
        if (all_dry) {
            for (std::int32_t ly = 0; ly < size; ++ly)
                std::fill_n(wave.flux.data() + static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(start_x),
                            last_x - start_x, 0);
            continue;
        }
        const auto origin_x = state.sorted[task.first + c].coord.x * size;
        const auto origin_y = state.sorted[task.first + c].coord.y * size;
        for (std::int32_t ly = 0; ly < size; ++ly) {
            if (ly < wave.min_y || ly >= wave.max_y) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
            for (auto lx = start_x; lx < last_x; ++lx) {""")
rep("""                    ? wave_transfer(left->wave->flux[row + stride - 1U], origin_x - 1, y, round) : 0;
            const bool clean = wave.clean[task.half];""",
    """                    ? wave_transfer(left->wave->flux[row + stride - 1U], origin_x - 1, y, round) : 0;
            // W4: every outgoing face of this half is 0; only boundary inflow can change a cell.
            if (wave.flux_zeroed[task.half] && incoming == 0) continue;
            const bool clean = wave.clean[task.half];""")
p.write_bytes(s.encode())
print("W4 flux/apply patched", p)
