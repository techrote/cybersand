#pragma once

#include <algorithm>
#include <cstdint>

namespace cybersand::terramechanics {

// Authored, dimensionless gameplay proxies; not calibrated soil parameters.
inline constexpr std::uint32_t kPressureOneQ8 = 256;
inline constexpr std::uint32_t kMaximumPressureLoad = 1U << 24;
inline constexpr std::uint32_t kMaximumEffectiveArea = 4096;
inline constexpr std::uint32_t kMaximumDurationQ8 = 1024;
inline constexpr std::uint32_t kMaximumPressureQ8 = (1U << 24) - 1U;
inline constexpr std::uint32_t kMaximumSinkageQ8 = 32U * kPressureOneQ8;
inline constexpr std::uint32_t kMaximumCompactionQ8 = 255U * kPressureOneQ8;
inline constexpr std::uint32_t kMaximumSinkageCellsPerDuration = 4;

struct PressureLaw {
    std::uint16_t bearing = 24;
    std::uint16_t stiffness_per_cell = 12;
    std::uint16_t compaction_strength = 96;
    std::uint8_t max_sinkage_cells = 16;
    // Compaction byte units gained per duration unit at virgin bearing
    // pressure. The pressure multiplier is capped at four.
    std::uint8_t compaction_rate = 4;
    bool rigid = false;
};

struct PressureInput {
    std::uint32_t normal_load = 0;
    // Supported area, including explicit out-of-plane width if applicable.
    // The caller must bound/validate actual footprint geometry separately.
    std::uint32_t effective_area = 0;
    // Measured depth below a retained unloaded surface, not a per-call delta.
    std::uint32_t existing_sinkage_q8 = 0;
    // Retain compaction_next_q8 AND compaction_residual in compact history.
    std::uint32_t compaction_q8 = 0;
    std::uint32_t duration_q8 = kPressureOneQ8;
    std::uint16_t compaction_residual = 0;
    // Native fleet snapshot may supply an aggregated, already projected intensity.
    // Zero retains the original load/area calculation. No external wire override.
    std::uint32_t aggregate_pressure_q8 = 0;
};

struct PressureResponse {
    bool valid = true;
    bool clamped = false;
    bool sinkage_limited = false;
    std::uint32_t pressure_q8 = 0;
    std::uint32_t bearing_q8 = 0;
    std::uint16_t support_q8 = 0;
    std::uint16_t target_sinkage_q8 = 0;
    std::uint16_t additional_sinkage_q8 = 0;
    std::uint16_t compaction_next_q8 = 0;
    std::uint8_t compaction_residual = 0;
};

// O(1), allocation-free, deterministic integer constitutive proxy.
// Pressure = load / effective area, rounded upward at 1/256 resolution.
// Bearing = virgin bearing + compaction_strength * compaction / 255.
// Target depth = max(0, pressure - bearing) / stiffness, capped by the law.
// Support = current capacity / pressure, capped at one. Reaching the depth
// cap does not silently manufacture full support.
// No cells are changed here. The exclusive World owner performs conservative
// relocation and measures actual depth. Failed moves do not earn sinkage.
//
// Compaction uses a fixed pressure-dependent rate and caller-owned residual.
// At fixed load/area/law, subdividing duration preserves compaction exactly.
// This does not promise subdivision invariance for coupled material movement,
// changing contact area, or calls clipped by the duration limit. Bearing and
// target are sampled at entry; a zero-duration query after storing returned
// compaction gives the updated constitutive response.
[[nodiscard]] inline PressureResponse evaluate_pressure(
    const PressureLaw& law, const PressureInput& input) noexcept {
    PressureResponse result;
    const auto bounded = [&result](std::uint32_t value, std::uint32_t maximum) {
        if (value > maximum) result.clamped = true;
        return std::min(value, maximum);
    };
    const auto load = bounded(input.normal_load, kMaximumPressureLoad);
    const auto area = bounded(input.effective_area, kMaximumEffectiveArea);
    const auto duration = bounded(input.duration_q8, kMaximumDurationQ8);
    const auto depth = bounded(input.existing_sinkage_q8, kMaximumSinkageQ8);
    const auto compaction = bounded(input.compaction_q8, kMaximumCompactionQ8);
    const auto residual = bounded(input.compaction_residual, kPressureOneQ8 - 1U);
    const auto depth_limit = bounded(
        std::uint32_t{law.max_sinkage_cells} * kPressureOneQ8,
        kMaximumSinkageQ8);
    result.compaction_next_q8 = static_cast<std::uint16_t>(compaction);
    result.compaction_residual = static_cast<std::uint8_t>(
        compaction == kMaximumCompactionQ8 ? 0U : residual);

    if (law.bearing == 0 || (!law.rigid && law.stiffness_per_cell == 0)) {
        result.valid = false;
        return result;
    }
    result.bearing_q8 = std::uint32_t{law.bearing} * kPressureOneQ8 +
        static_cast<std::uint32_t>(
            std::uint64_t{law.compaction_strength} * compaction / 255U);
    // Absent contact never becomes one fictitious supported cell.
    if (area == 0 || load == 0) return result;

    const std::uint64_t raw_pressure = input.aggregate_pressure_q8 != 0
        ? input.aggregate_pressure_q8
        : (std::uint64_t{load} * kPressureOneQ8 + area - 1U) / area;
    if (raw_pressure > kMaximumPressureQ8) result.clamped = true;
    result.pressure_q8 = static_cast<std::uint32_t>(
        std::min(raw_pressure, std::uint64_t{kMaximumPressureQ8}));
    if (law.rigid) {
        result.support_q8 = static_cast<std::uint16_t>(kPressureOneQ8);
        return result;
    }

    const std::uint64_t current_capacity = result.bearing_q8 +
        std::uint64_t{law.stiffness_per_cell} * depth;
    result.support_q8 = static_cast<std::uint16_t>(std::min(
        std::uint64_t{kPressureOneQ8},
        current_capacity * kPressureOneQ8 / result.pressure_q8));
    const auto excess = result.pressure_q8 > result.bearing_q8
        ? result.pressure_q8 - result.bearing_q8 : 0U;
    const auto raw_target = excess / law.stiffness_per_cell;
    result.sinkage_limited = raw_target > depth_limit;
    result.target_sinkage_q8 = static_cast<std::uint16_t>(
        std::min(raw_target, depth_limit));
    const auto remaining_depth = result.target_sinkage_q8 > depth
        ? std::uint32_t{result.target_sinkage_q8} - depth : 0U;
    result.additional_sinkage_q8 = static_cast<std::uint16_t>(std::min(
        remaining_depth, duration * kMaximumSinkageCellsPerDuration));

    if (duration == 0 || compaction == kMaximumCompactionQ8) return result;
    const std::uint64_t virgin_bearing_q8 =
        std::uint32_t{law.bearing} * kPressureOneQ8;
    const auto compaction_pressure = std::min(
        std::uint64_t{result.pressure_q8}, virgin_bearing_q8 * 4U);
    const std::uint64_t rate_q8 =
        std::uint64_t{law.compaction_rate} * kPressureOneQ8 *
        compaction_pressure / virgin_bearing_q8;
    const std::uint64_t integrated = rate_q8 * duration + residual;
    const std::uint64_t next = compaction + integrated / kPressureOneQ8;
    result.compaction_next_q8 = static_cast<std::uint16_t>(
        std::min(next, std::uint64_t{kMaximumCompactionQ8}));
    result.compaction_residual = static_cast<std::uint8_t>(
        next >= kMaximumCompactionQ8 ? 0U : integrated % kPressureOneQ8);
    return result;
}

// Experimental finite-rate irreversible settlement. The existing equilibrium,
// bearing/support and compaction laws remain unchanged. Use the same authored
// compaction timescale (byte units per laboratory turn, normalized by 255) as
// a relaxation rate for the remaining settlement deficit. An impact is not
// an instantaneous excavation command. Persistent overload can still yield,
// including after compaction saturates. Q8 truncation is deliberate; the World
// owner retains fractional-cell settlement credit and only commits real moves.
[[nodiscard]] inline PressureResponse evaluate_consolidating_pressure(
    const PressureLaw& law, const PressureInput& input) noexcept {
    auto result = evaluate_pressure(law, input);
    if (!result.valid || law.rigid || result.additional_sinkage_q8 == 0) return result;
    const auto depth = std::min(input.existing_sinkage_q8, kMaximumSinkageQ8);
    const auto deficit = std::uint32_t{result.target_sinkage_q8} - depth;
    const auto virgin = std::uint32_t{law.bearing} * kPressureOneQ8;
    const auto pressure = std::min(result.pressure_q8, virgin * 4U);
    const auto rate_q8 = std::uint64_t{law.compaction_rate} * kPressureOneQ8 * pressure / virgin;
    const auto duration = std::min(input.duration_q8, kMaximumDurationQ8);
    const std::uint64_t settlement = std::uint64_t{deficit} * rate_q8 * duration /
        (255ULL * kPressureOneQ8 * kPressureOneQ8);
    result.additional_sinkage_q8 = static_cast<std::uint16_t>(std::min(
        std::uint64_t{result.additional_sinkage_q8}, settlement));
    return result;
}

}  // namespace cybersand::terramechanics
