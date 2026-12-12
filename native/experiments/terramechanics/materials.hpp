#pragma once

// TERRAMECHANICS-LAB-001: opt-in laboratory metadata over existing native cells.
// All coefficients are authored, dimensionless gameplay proxies, not measured
// soil constants. This file changes no native descriptor, material ID, state
// byte, Water quantity, flora rule, or ordinary World default.

#include "cybersand/material.hpp"

#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <optional>

namespace cybersand::terramechanics {

enum class TerrainClass : std::uint8_t {
    Rock, Gravel, Sand, Mud, Snow, Clay, WetSediment, Vegetation, Ice,
};

inline constexpr std::size_t kTerrainClassCount = 9;
inline constexpr std::uint16_t kMaximumHistoryCompactionQ8 = 255U * 256U;
inline constexpr std::uint32_t kMaximumRecoveryTicks = 64;

struct SoilProfile {
    const char* name;
    std::uint16_t base_bearing;
    std::uint16_t stiffness_per_cell;
    std::uint16_t compaction_strength;
    std::uint8_t max_sinkage_cells;
    std::uint8_t compaction_rate;
    std::uint16_t friction_q8;
    // Whole pressure units; the shear adapter converts to its Q8 cohesion.
    std::uint16_t cohesion;
    std::uint16_t shear_scale_q8;
    std::uint16_t erosion_threshold;
    std::uint16_t slip_softening_q8;
    // Eligible unloaded recovery cadence in abstract laboratory ticks. Zero
    // disables recovery. No processing of sleeping/unregistered terrain.
    std::uint16_t recovery_interval;
    std::uint8_t repose_drop;
    // Q8 compaction loss per recovery interval while adjacent to native Water.
    std::uint16_t relaxation_q8;
};

inline constexpr std::array<SoilProfile, kTerrainClassCount> kSoilProfiles{{
    // name           bearing stiff compact depth rate friction cohesion shear erosion soften interval repose relax
    {"rock",           65535, 65535,   0,  0,  0, 230, 255, 256, 65535,   0,  0, 0,   0},
    {"gravel",            48,    24,  96,  6,  2, 220,   4, 512,    10,  80,  8, 2,   0},
    {"sand",              24,    12, 144, 16,  4, 184,   0, 384,     5, 160,  4, 1,   0},
    {"mud",                8,     4,  48, 24,  2,  70,  12, 512,     4, 208,  4, 1, 128},
    {"snow",               4,     2, 224, 32, 12, 120,   6, 256,     3, 160, 16, 2,   0},
    {"clay",              28,     8, 160, 16,  3, 144,  40, 768,    16, 112, 64, 4,   0},
    {"wet-sediment",      12,     6,  64, 24,  3, 100,   4, 384,     3, 192,  4, 1,  64},
    {"vegetation",        32,    10, 128, 16,  4, 200,  32, 512,     8, 160, 16, 2,   0},
    // Existing native Ice: rigid bearing and roughly0.08 finite friction.
    // Melting/fracture belong to native materials, never track soil erosion.
    {"ice",            65535, 65535,   0,  0,  0,  20,   0, 256, 65535,   0,  0, 0,   0},
}};

[[nodiscard]] constexpr bool valid_terrain_class(TerrainClass terrain) noexcept {
    return static_cast<std::size_t>(terrain) < kTerrainClassCount;
}

[[nodiscard]] constexpr bool rigid_terrain(TerrainClass terrain) noexcept {
    return terrain == TerrainClass::Rock || terrain == TerrainClass::Ice;
}

[[nodiscard]] constexpr const SoilProfile& soil_profile(TerrainClass terrain) noexcept {
    // Invalid external enum values cannot index outside the table. Admission
    // still checks valid_terrain_class; fallback Rock cannot authorize erosion.
    return kSoilProfiles[valid_terrain_class(terrain)
        ? static_cast<std::size_t>(terrain) : 0U];
}

// This interpretation exists only for an explicitly enabled lab. In particular,
// PackedSnow/RawClay remain hard construction materials in ordinary World. Mud
// uses existing Paste; wet sediment is existing Sand beside existing Water.
// No native Water cell itself is terrain and no new water/soil mass is created.
[[nodiscard]] constexpr std::optional<TerrainClass> classify_terrain(
    Material material, bool lab_enabled, bool water_adjacent = false,
    bool granular_stone = false) noexcept {
    if (!lab_enabled) return std::nullopt;
    switch (material) {
    case Material::Stone:
        return granular_stone ? TerrainClass::Gravel : TerrainClass::Rock;
    case Material::Wall:
    case Material::Concrete:
    case Material::ReinforcedConcrete:
    case Material::RedBrick:
    case Material::IndustrialBrick:
    case Material::GraniteBlock:
    case Material::BasaltColumns:
    case Material::LimestoneBlock:
    case Material::SandstoneBlock:
    case Material::Cobblestone:
    case Material::Slate:
        return TerrainClass::Rock;
    case Material::Sand:
        return water_adjacent ? TerrainClass::WetSediment : TerrainClass::Sand;
    case Material::Ice:
        return TerrainClass::Ice;
    case Material::Paste:
        return TerrainClass::Mud;
    case Material::PackedSnow:
        return TerrainClass::Snow;
    case Material::RawClay:
    case Material::PackedEarth:
    case Material::RammedEarth:
        return TerrainClass::Clay;
    case Material::Plant:
    case Material::Fungus:
        return TerrainClass::Vegetation;
    default:
        return std::nullopt;
    }
}

[[nodiscard]] constexpr std::optional<TerrainClass> classify_native_cell(
    Material material, std::uint8_t native_state_b, bool lab_enabled,
    bool water_adjacent = false) noexcept {
    // The actual Stone kernel treats state_b==0 as brace-aware and nonzero as
    // granular. Only the latter can enter the gravel profile.
    return classify_terrain(material, lab_enabled, water_adjacent,
                            material == Material::Stone && native_state_b != 0U);
}

[[nodiscard]] constexpr bool terrain_accepts_material(
    TerrainClass terrain, Material material) noexcept {
    if (!valid_terrain_class(terrain)) return false;
    const auto dry = classify_terrain(material, true, false,
                                      terrain == TerrainClass::Gravel);
    const auto wet = classify_terrain(material, true, true,
                                      terrain == TerrainClass::Gravel);
    return (dry && *dry == terrain) || (wet && *wet == terrain);
}

// Root owns a finite sparse map of columns and their lifetime. This is location
// history, not a hidden particle identity. Native cell payloads remain in World.
// The material fingerprint rejects replaced/converted surfaces of another type.
// A same-material external edit requires explicit owner invalidation; no type
// fingerprint can distinguish an old grain from a newly painted identical one.
struct SoilHistory {
    std::int64_t reference_y = 0;
    std::uint16_t compaction_q8 = 0;
    std::uint16_t recovery_phase = 0;
    std::uint8_t compaction_residual = 0;
    // Environmental saturation indicator, never a conserved Water quantity.
    std::uint8_t moisture = 0;
    // Existing vegetation's intact-cover proxy; no spontaneous regrowth here.
    std::uint8_t cover = 0;
    Material native_material = Material::Empty;
    TerrainClass terrain = TerrainClass::Rock;
    bool valid = false;

    friend constexpr bool operator==(const SoilHistory&, const SoilHistory&) = default;
};

static_assert(sizeof(SoilHistory) <= 24);

[[nodiscard]] constexpr bool history_is_valid(const SoilHistory& state) noexcept {
    if (!state.valid || !terrain_accepts_material(state.terrain, state.native_material) ||
        state.compaction_q8 > kMaximumHistoryCompactionQ8) return false;
    const auto period = soil_profile(state.terrain).recovery_interval;
    return (period == 0U ? state.recovery_phase == 0U : state.recovery_phase < period) &&
           (state.terrain == TerrainClass::Vegetation || state.cover == 0U);
}

[[nodiscard]] constexpr SoilHistory initial_history(
    Material material, TerrainClass terrain, std::int64_t reference_y) noexcept {
    SoilHistory state{};
    if (!terrain_accepts_material(terrain, material)) return state;
    state.reference_y = reference_y;
    state.native_material = material;
    state.terrain = terrain;
    state.moisture = (terrain == TerrainClass::Mud || terrain == TerrainClass::WetSediment)
        ? 255U : 0U;
    state.cover = terrain == TerrainClass::Vegetation ? 255U : 0U;
    state.valid = true;
    return state;
}

// Returns true when history was reset, including an unsupported-material
// refusal (result.valid=false). Wetting/drying the same Sand preserves the road
// reference and compaction; changing its cadence discards only recovery phase.
constexpr bool refresh_history(SoilHistory& state, Material material,
                               TerrainClass terrain, std::int64_t reference_y) noexcept {
    if (!history_is_valid(state) || !terrain_accepts_material(terrain, material) ||
        state.native_material != material) {
        state = initial_history(material, terrain, reference_y);
        return true;
    }
    if (state.terrain == terrain) return false;
    const bool sand_pair =
        (state.terrain == TerrainClass::Sand && terrain == TerrainClass::WetSediment) ||
        (state.terrain == TerrainClass::WetSediment && terrain == TerrainClass::Sand);
    if (sand_pair) {
        state.terrain = terrain;
        state.recovery_phase = 0;
        if (terrain == TerrainClass::WetSediment) state.moisture = 255;
        return false;
    }
    state = initial_history(material, terrain, reference_y);
    return true;
}

struct RecoveryInput {
    std::uint32_t elapsed_ticks = 0;
    bool water_adjacent = false;
    bool loaded = false;
};

struct RecoveryResult {
    SoilHistory state{};
    std::uint32_t processed_ticks = 0;
    std::uint32_t deferred_ticks = 0;
    bool slump_due = false;
    bool changed = false;
};

[[nodiscard]] constexpr RecoveryResult recover_history(
    SoilHistory state, RecoveryInput input) noexcept {
    RecoveryResult result{};
    result.state = state;
    result.deferred_ticks = input.elapsed_ticks;
    if (!history_is_valid(state)) return result;
    const auto ticks = std::min(input.elapsed_ticks, kMaximumRecoveryTicks);
    result.processed_ticks = ticks;
    result.deferred_ticks -= ticks;
    if (ticks == 0U) return result;
    // A local wetness observation softens the metadata only. Drying is a linear
    // bounded proxy (one byte unit/tick), not evaporation or Water removal.
    result.state.moisture = input.water_adjacent ? 255U : static_cast<std::uint8_t>(
        state.moisture > ticks ? state.moisture - ticks : 0U);
    const auto& profile = soil_profile(state.terrain);
    if (input.loaded || profile.recovery_interval == 0U) {
        result.state.recovery_phase = 0;
    } else {
        const std::uint32_t elapsed = state.recovery_phase + ticks;
        const std::uint32_t intervals = elapsed / profile.recovery_interval;
        result.state.recovery_phase = static_cast<std::uint16_t>(
            elapsed % profile.recovery_interval);
        result.slump_due = intervals != 0U && profile.repose_drop != 0U;
        if (input.water_adjacent && profile.relaxation_q8 != 0U) {
            const auto loss = intervals * profile.relaxation_q8;
            result.state.compaction_q8 = static_cast<std::uint16_t>(
                state.compaction_q8 > loss ? state.compaction_q8 - loss : 0U);
            if (result.state.compaction_q8 == 0U) result.state.compaction_residual = 0;
        }
    }
    result.changed = result.state != state;
    return result;
}

// Applies an explicit cover-damage event after the owner has observed/crushed
// native vegetation. Each nonzero event rounds up to one metadata unit; callers
// must not reinterpret it as timestep integration or a biomass-cell count.
// Returns lost cover units, never removed native cells. No regrowth, ID change,
// native state write, or Water use occurs.
constexpr std::uint8_t crush_cover(SoilHistory& state, std::uint16_t damage_q8) noexcept {
    if (!history_is_valid(state) || state.terrain != TerrainClass::Vegetation ||
        damage_q8 == 0U) return 0;
    const auto damage = std::min<std::uint32_t>(state.cover,
        (static_cast<std::uint32_t>(damage_q8) + 255U) / 256U);
    state.cover = static_cast<std::uint8_t>(state.cover - damage);
    return static_cast<std::uint8_t>(damage);
}

enum class RecoveryMove : std::uint8_t { None, Down, Left, Right };

struct RecoveryNeighborhood {
    bool below_empty = false;
    bool left_diagonal_empty = false;
    bool right_diagonal_empty = false;
    std::uint8_t left_drop = 0;
    std::uint8_t right_drop = 0;
    bool prefer_right = false;
};

// At most one one-cell geometric proposal. The external owner must revalidate
// Empty/resident/unmasked endpoints and use the same conservative native move
// as contact excavation. This helper never moves soil or scans a world. Native
// gravity may instead own slumping; do not count a proposal as an executed move.
[[nodiscard]] constexpr RecoveryMove propose_recovery_move(
    TerrainClass terrain, bool due, RecoveryNeighborhood neighborhood) noexcept {
    if (!valid_terrain_class(terrain) || !due ||
        soil_profile(terrain).recovery_interval == 0U) return RecoveryMove::None;
    if (neighborhood.below_empty) return RecoveryMove::Down;
    const auto repose = soil_profile(terrain).repose_drop;
    const bool left = neighborhood.left_diagonal_empty && neighborhood.left_drop >= repose;
    const bool right = neighborhood.right_diagonal_empty && neighborhood.right_drop >= repose;
    if (!left && !right) return RecoveryMove::None;
    if (left && right) {
        if (neighborhood.left_drop != neighborhood.right_drop)
            return neighborhood.left_drop > neighborhood.right_drop
                ? RecoveryMove::Left : RecoveryMove::Right;
        return neighborhood.prefer_right ? RecoveryMove::Right : RecoveryMove::Left;
    }
    return left ? RecoveryMove::Left : RecoveryMove::Right;
}

} // namespace cybersand::terramechanics
