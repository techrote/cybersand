#pragma once

// Powder/liquid absorption (opt-in, `World::set_sand_wetting_enabled`).
//
// A small table of (powder, liquid) profiles. A powder cell touching a profile's
// liquid becomes fully damp; dampness then wicks through the same powder with a
// per-direction distance cost and dries away from the liquid. Damp powder slides
// sideways less and, when soaked, sinks more slowly. Absorption is visual and
// behavioural only: no liquid quantity is consumed, density is unchanged and no
// reaction reads wetness.
//
// Storage (only for powders listed here, whose `state_a` is otherwise unused):
//   state_a bits 0-7  wetness, 0 = dry, 255 = touching the liquid
//   state_a bits 8-9  profile slot (which liquid), so the renderer can tint it
// The visual byte packs slot (bits 6-7) and wetness / 4 (bits 0-5); see
// `project_visual_state` and `absorption_tint` in material_palette.gdshader.
//
// To add a pair: append a row (unique slot 0-3 per powder) and a tint for that
// slot in the shader. A powder may join only if its `state_a` is otherwise
// unused and its rule kernel calls the absorption step (currently the Sand
// kernel). Wetness from different liquids does not mix: a cell holds one slot.

#include <array>
#include <cstdint>

#include "cybersand/material.hpp"

namespace cybersand {

// Optional mechanisms ("ENDAMPEN"). A row lists the ones that apply to its pair;
// each is also switched on or off for the whole World with
// `World::set_absorption_mechanisms`, so every one is opt-in.
enum AbsorptionMechanism : std::uint8_t {
    kAbsorbCohesion = 1U << 0U,   // damp band holds overhangs (sandcastles)
    kAbsorbHeatDrying = 1U << 1U, // Fire/Lava/Spark/MoltenGlass dry it fast
    kAbsorbQuench = 1U << 2U,     // damp enough: will not ignite
    kAbsorbSlurry = 1U << 3U,     // soaked: flows sideways like mud
    kAbsorbAllMechanisms = 0x0FU,
};

struct AbsorptionProfile {
    Material powder;
    Material liquid;
    std::uint8_t slot;           // 0-3, unique per powder; selects the tint
    std::uint8_t cost_down;      // wetness lost wicking down one cell
    std::uint8_t cost_side;      // ... sideways
    std::uint8_t cost_up;        // ... up (capillary rise is weakest)
    std::uint8_t wet_chance_log2;   // non-contact wetting: 1 update in 2^n
    std::uint8_t dry_chance_log2;   // drying: 1 update in 2^n ...
    std::uint8_t dry_step;          // ... lowers wetness by this much
    std::uint8_t slide_chance_log2; // damp powder slides sideways 1 in 2^n
    std::uint8_t soaked_threshold;  // at or above: slow sinking, or slurry flow
    std::uint8_t mechanisms = 0U;   // AbsorptionMechanism bits for this pair
    std::uint8_t cohesion_min = 0U; // cohesion holds within [min, max]
    std::uint8_t cohesion_max = 0U;
    std::uint8_t quench_threshold = 0U; // at or above: refuses ignition
};

inline constexpr std::array<AbsorptionProfile, 4> kAbsorptionProfiles{{
    // Wet Sand: the owner-approved round-3 behaviour, plus sandcastle cohesion
    // for moderately damp Sand (soaked Sand is too wet to hold).
    {Material::Sand, Material::Water, 0, 12, 16, 40, 2, 6, 8, 4, 200,
     kAbsorbCohesion | kAbsorbHeatDrying, 48, 230, 0},
    // Brine-soaked Sand: proves the table is general. Wicks less far.
    {Material::Sand, Material::Brine, 1, 20, 28, 64, 2, 6, 8, 4, 200,
     kAbsorbHeatDrying, 0, 0, 0},
    // Damp Gunpowder will not ignite until it dries (heat dries it first).
    {Material::Gunpowder, Material::Water, 0, 14, 20, 48, 2, 6, 8, 4, 200,
     kAbsorbQuench | kAbsorbHeatDrying, 0, 0, 96},
    // Mud: soaked Dust slumps and flows sideways; damp Dust will not ignite.
    {Material::Dust, Material::Water, 0, 10, 14, 32, 2, 6, 8, 2, 160,
     kAbsorbSlurry | kAbsorbQuench | kAbsorbHeatDrying, 0, 0, 96},
}};

inline constexpr std::uint16_t kAbsorptionWetnessMask = 0x00FFU;
inline constexpr unsigned kAbsorptionSlotShift = 8U;

[[nodiscard]] constexpr bool absorbs_anything(Material powder) noexcept {
    for (const auto& profile : kAbsorptionProfiles)
        if (profile.powder == powder) return true;
    return false;
}

[[nodiscard]] constexpr const AbsorptionProfile* absorption_profile(
    Material powder, Material liquid) noexcept {
    for (const auto& profile : kAbsorptionProfiles)
        if (profile.powder == powder && profile.liquid == liquid) return &profile;
    return nullptr;
}

[[nodiscard]] constexpr const AbsorptionProfile* absorption_profile_for_slot(
    Material powder, std::uint8_t slot) noexcept {
    for (const auto& profile : kAbsorptionProfiles)
        if (profile.powder == powder && profile.slot == slot) return &profile;
    return nullptr;
}

[[nodiscard]] constexpr bool absorption_mechanism_on(const AbsorptionProfile* profile,
                                                    std::uint8_t world_mechanisms,
                                                    AbsorptionMechanism mechanism) noexcept {
    return profile != nullptr && (profile->mechanisms & world_mechanisms & mechanism) != 0U;
}

[[nodiscard]] constexpr std::uint8_t absorption_wetness(std::uint16_t state_a) noexcept {
    return static_cast<std::uint8_t>(state_a & kAbsorptionWetnessMask);
}

[[nodiscard]] constexpr std::uint8_t absorption_slot(std::uint16_t state_a) noexcept {
    return static_cast<std::uint8_t>((state_a >> kAbsorptionSlotShift) & 3U);
}

[[nodiscard]] constexpr std::uint16_t absorption_state(std::uint8_t slot,
                                                       std::uint8_t wetness) noexcept {
    return wetness == 0U ? 0U
                         : static_cast<std::uint16_t>((static_cast<std::uint16_t>(slot & 3U)
                                                       << kAbsorptionSlotShift) |
                                                      wetness);
}

[[nodiscard]] constexpr std::uint8_t absorption_visual(std::uint16_t state_a) noexcept {
    const auto wetness = absorption_wetness(state_a);
    if (wetness == 0U) return 0U;
    const auto level = static_cast<std::uint8_t>(wetness >> 2U);
    return static_cast<std::uint8_t>((static_cast<std::uint32_t>(absorption_slot(state_a)) << 6U) |
                                     (level == 0U ? 1U : level));
}

}  // namespace cybersand
