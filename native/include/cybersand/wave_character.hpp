#pragma once

// WAVEFLOW RENAISSANCE II: a few understandable directions through the Wave law.
//
// Pure functions from one law to another; no World, no state. A World takes the result
// through World::retune_wave, which keeps its Water and its motion. Nothing here is
// saved: the law itself is. Every direction at 0 returns the base law unchanged, bit for
// bit, so the shipped profile stays an exact reference.
//
// The evidence behind each direction is in docs/audits/2026-12-31-waveflow-renaissance-2.md.

#include "cybersand/wave_flow.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>

namespace cybersand {

// Each from -100 to 100. 0 is the base law.
struct WaveCharacter {
    std::int32_t life = 0;    // waves: soon calm .. long and lively
    std::int32_t flow = 0;    // throughput at brinks and drains: sedate .. rushing
    std::int32_t spray = 0;   // falls: one coherent sheet .. thrown apart
    std::int32_t glug = 0;    // narrow drains: smooth jet .. separate packets
    std::int32_t rest = 0;    // pools: move for ever (-) .. sleep early; only 0..100 acts
    [[nodiscard]] bool operator==(const WaveCharacter&) const = default;
};

namespace wave_character_detail {

// Towards `end` by n of 100 steps: evenly, or in equal ratios for what is felt that way.
[[nodiscard]] inline std::int32_t even(std::int32_t from, std::int32_t end, std::int32_t n) noexcept {
    const auto span = static_cast<std::int64_t>(end) - from;
    const auto moved = span * std::clamp(n, 0, 1000);
    return from + static_cast<std::int32_t>((moved + (moved >= 0 ? 500 : -500)) / 1000);
}
[[nodiscard]] inline std::int32_t ratio(std::int32_t from, std::int32_t end, std::int32_t n) noexcept {
    if (from <= 0 || end <= 0) return even(from, end, n);
    if (n <= 0) return from;
    if (n >= 1000) return end;
    return static_cast<std::int32_t>(std::lround(from * std::pow(static_cast<double>(end) / from, n / 1000.0)));
}
// A value moves only away from the base: towards `up` for n > 0, `down` for n < 0, and
// never back over a base that already lies beyond.
template <class Way>
[[nodiscard]] std::int32_t steer(Way way, std::int32_t base, std::int32_t down, std::int32_t up, std::int32_t direction) noexcept {
    const auto end = direction > 0 ? up : down;
    const bool rising = (direction > 0) == (up >= down);
    if (direction == 0 || (rising ? base >= end : base <= end)) return base;
    return way(base, end, std::min(std::abs(direction), 100) * 10);
}

} // namespace wave_character_detail

// The base law bent in the given directions. Spray and glug act through thrown Water,
// so they need spill and ballistic release; without them they change nothing visible.
[[nodiscard]] inline WaveFlowConfig shape_wave(const WaveFlowConfig& base, const WaveCharacter& character) {
    using namespace wave_character_detail;
    auto law = base;
    // Waves. Damping is a shift: 16 loses almost nothing a round, 7 a hundred-and-
    // twenty-eighth. Smoothing takes the shortest ripples first, so lively Water has less.
    law.damp_shift = steer(even, base.damp_shift, 7, 16, character.life);
    law.calm_damp_shift = steer(even, base.calm_damp_shift, 3, 8, character.life);
    law.calm = steer(ratio, base.calm, 512, 64, character.life);
    law.stick = steer(ratio, base.stick, 512, 64, character.life);
    law.flux_smoothing = steer(even, base.flux_smoothing, 48, 8, character.life);
    law.gain = steer(ratio, base.gain, 20, 48, character.life);
    if (base.deep_gain != 0) law.deep_gain = steer(ratio, base.deep_gain, 20, 48, character.life);
    // Throughput. What a face may carry towards a brink, and what the brink sheds.
    law.coast = steer(ratio, base.coast, 12, 256, character.flow);
    law.spill.draw = steer(even, base.spill.draw, 32, 127, character.flow);
    if (base.spill.deep_draw != 0) law.spill.deep_draw = steer(even, base.spill.deep_draw, 24, 127, character.flow);
    law.spill.sheet_rate = steer(even, base.spill.sheet_rate, 24, 127, character.flow);
    // Spray: how much is thrown, how fast, and how readily a dense fall spreads.
    law.spill.launch_budget = steer(ratio, base.spill.launch_budget, 16, 1024, character.spray);
    law.spill.launch_speed = steer(even, base.spill.launch_speed, 96, 448, character.spray);
    law.spill.coyote_ticks = steer(even, base.spill.coyote_ticks, 0, 8, character.spray);
    law.spill.stream = steer(even, base.spill.stream, 224, 64, character.spray);
    // Glug: packets are thrown Water caught by the falling stream. Fewer, larger throws
    // and a faster fall set them apart; many small ones run together into a jet.
    law.spill.launch_min = steer(ratio, base.spill.launch_min, 4, 72, character.glug);
    law.spill.fall = steer(even, base.spill.fall, 2, 5, character.glug);
    // Rest only ever adds: a law without it is the one to return to.
    if (character.rest > 0) {
        law.rest_ripple = steer(ratio, std::max(base.rest_ripple, 24), 24, 256, character.rest);
        law.rest_ripple_ticks = steer(ratio, base.rest_ripple_ticks, base.rest_ripple_ticks, 45, character.rest);
    }
    return law;
}

// A law between two others, `n` thousandths of the way from `a` to `b`. The ends are
// exactly `a` and `b`. Switches change over in the middle; what only one side has in
// storage (Wave itself, Hybrid) stays with `a`, because a running World cannot change it.
[[nodiscard]] inline WaveFlowConfig blend_waves(const WaveFlowConfig& a, const WaveFlowConfig& b, std::int32_t n) {
    using namespace wave_character_detail;
    n = std::clamp(n, 0, 1000);
    const auto keep_storage = [&](WaveFlowConfig law) {
        law.enabled = a.enabled;
        if ((law.hybrid.enabled != 0) != (a.hybrid.enabled != 0)) law.hybrid = a.hybrid;
        return law;
    };
    if (n == 0) return a;
    if (n == 1000) return keep_storage(b);
    auto law = keep_storage(n < 500 ? a : b); // every switch, and anything not named below
    law.substeps = static_cast<std::uint8_t>(even(a.substeps, b.substeps, n));
    for (const auto field : {&WaveFlowConfig::active_rows, &WaveFlowConfig::damp_shift, &WaveFlowConfig::calm_damp_shift, &WaveFlowConfig::level_shift,
                             &WaveFlowConfig::rest_head, &WaveFlowConfig::empty_pour_shift, &WaveFlowConfig::flow_share_shift,
                             &WaveFlowConfig::adhesion_shift, &WaveFlowConfig::flux_smoothing, &WaveFlowConfig::body_push,
                             &WaveFlowConfig::sleep_after, &WaveFlowConfig::wake_peak, &WaveFlowConfig::maximum_mass})
        law.*field = even(a.*field, b.*field, n);
    for (const auto field : {&WaveFlowConfig::gain, &WaveFlowConfig::deep_gain, &WaveFlowConfig::gain_confined, &WaveFlowConfig::stiffness,
                             &WaveFlowConfig::floor_gain, &WaveFlowConfig::coast, &WaveFlowConfig::stick, &WaveFlowConfig::calm,
                             &WaveFlowConfig::rest_ripple, &WaveFlowConfig::rest_ripple_ticks, &WaveFlowConfig::lod_near, &WaveFlowConfig::lod_far})
        law.*field = ratio(a.*field, b.*field, n);
    for (const auto field : {&WaveSpillConfig::fall, &WaveSpillConfig::share_shift, &WaveSpillConfig::draw, &WaveSpillConfig::deep_draw,
                             &WaveSpillConfig::stream, &WaveSpillConfig::launch_speed, &WaveSpillConfig::stream_share,
                             &WaveSpillConfig::stream_draw, &WaveSpillConfig::sheet_rate, &WaveSpillConfig::coyote_ticks})
        law.spill.*field = even(a.spill.*field, b.spill.*field, n);
    for (const auto field : {&WaveSpillConfig::draw_head, &WaveSpillConfig::launch_min, &WaveSpillConfig::launch_budget})
        law.spill.*field = ratio(a.spill.*field, b.spill.*field, n);
    return law;
}

} // namespace cybersand
