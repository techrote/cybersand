"""PERF-ENGINE-001C candidate W4v2 (applies after W1, W2v2, W3; replaces W4).

Same shortcuts as W4 (all-dry half: flux row-fill of zeros; apply skips rows
whose incoming boundary face is 0). W4v2 makes CYBERSAND_WAVE_VERIFY_NOWET
cover them: in verify builds neither shortcut is taken. The original per-face
flux loop runs and every face of a claimed half must end at 0; the original
apply row runs and a claimed row must produce no delta. Either violation
terminates. (W1 inert faces are claims too: in verify builds they never set
dry_face, so the W4 claim there is computed from dry_face OR inert_face.)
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
    // W4, tick-local: the flux pass stored 0 into every face of this half.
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
        for (auto lx = start_x; lx < last_x && all_dry; ++lx) all_dry = dry_face[lx] || inert_face[lx];
        wave.flux_zeroed[task.half] = all_dry;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
        if (all_dry) {
            for (std::int32_t ly = 0; ly < size; ++ly)
                std::fill_n(wave.flux.data() + static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(start_x),
                            last_x - start_x, 0);
            continue;
        }
#endif
        const auto origin_x = state.sorted[task.first + c].coord.x * size;
        const auto origin_y = state.sorted[task.first + c].coord.y * size;
        for (std::int32_t ly = 0; ly < size; ++ly) {
            if (ly < wave.min_y || ly >= wave.max_y) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
            for (auto lx = start_x; lx < last_x; ++lx) {""")
# Verify: after the original loop, a claimed half must hold only zero faces.
rep("""    for (std::uint32_t c = 0; c < task.count; ++c) {
        auto& chunk = *state.sorted[task.first + c].chunk;
        auto& wave = *chunk.wave;
        const auto* right = wave.right;""",
    """#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
    const auto verify_zeroed = [&](const WaveChunk& w, std::int32_t from) {
        if (!w.flux_zeroed[task.half]) return;
        for (std::int32_t ly = 0; ly < size; ++ly)
            for (auto lx = from; lx < last_x; ++lx)
                if (w.flux[static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx)] != 0) std::terminate();
    };
#endif
    for (std::uint32_t c = 0; c < task.count; ++c) {
        auto& chunk = *state.sorted[task.first + c].chunk;
        auto& wave = *chunk.wave;
        const auto* right = wave.right;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        if (c > 0) verify_zeroed(*state.sorted[task.first + c - 1].chunk->wave,
                                 state.sorted[task.first + c - 1].chunk->wave->clean[task.half] ? last_x - 1 : first_x);
#endif""")
rep("""                    ? wave_transfer(left->wave->flux[row + stride - 1U], origin_x - 1, y, round) : 0;
            const bool clean = wave.clean[task.half];""",
    """                    ? wave_transfer(left->wave->flux[row + stride - 1U], origin_x - 1, y, round) : 0;
            // W4: every outgoing face of this half is 0; only boundary inflow can change a cell.
            [[maybe_unused]] const bool apply_claim = wave.flux_zeroed[task.half] && incoming == 0;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            if (apply_claim) continue;
#endif
            const bool clean = wave.clean[task.half];""")
rep("""                const auto magnitude = std::max(std::abs(incoming), std::abs(outgoing));
                incoming = outgoing;
                if (delta == 0) continue;""",
    """                const auto magnitude = std::max(std::abs(incoming), std::abs(outgoing));
                incoming = outgoing;
                if (delta == 0) continue;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (apply_claim) std::terminate();
#endif""")
rep("""            }
        }
    }
}

void World::wave_apply_task(std::size_t task_index) noexcept {""",
    """            }
        }
    }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
    if (task.count > 0) {
        const auto& w = *state.sorted[task.first + task.count - 1].chunk->wave;
        verify_zeroed(w, w.clean[task.half] ? last_x - 1 : first_x);
    }
#endif
}

void World::wave_apply_task(std::size_t task_index) noexcept {""")
p.write_bytes(s.encode())
print("W4v2 flux/apply patched", p)
