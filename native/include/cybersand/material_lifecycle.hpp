#pragma once

#include "cybersand/material.hpp"

#include <array>
#include <bit>
#include <cstdint>

namespace cybersand::material_lifecycle {

// OBJECTSHARD-001 shares only these existing decisions. Callers still own
// admission, neighbourhood reads, pair-reaction precedence, transport,
// accounting, activity and traversal. This is not a second material engine.
inline constexpr std::uint16_t kPolicyVersion = 2;
inline constexpr std::uint64_t kCombustionPeriod = 2;
inline constexpr std::uint32_t kCombustionStream = 191;
inline constexpr std::uint64_t kSmokePeriod = 8;
inline constexpr std::uint32_t kSmokeStream = 193;
inline constexpr std::uint16_t kWoodFireLifetime = 48;

// Shared broad Acid kernel (explicit pair reactions retain precedence).
[[nodiscard]] constexpr bool acid_susceptible(Material target) noexcept {
    // Laboratory glass is deliberately different from ordinary window glass.
    return target != Material::Empty && target != Material::Wall && target != Material::Acid &&
        target != Material::GlazedLining && target != Material::ChemicalGlass;
}
// An admitted bite has both a contact chance and a cost. The remaining fraction
// can eat one last cell. Ordinary soft matter retains the original 24-unit law.
// This is the same compact transaction for grounded and detached material.
struct Corrosion { std::uint8_t threshold, cost; };
[[nodiscard]] constexpr Corrosion corrosion(Material target) noexcept {
    switch (target) {
    case Material::Fireclay: case Material::KilnShelf: case Material::AshCement:
    case Material::KilnBrick: case Material::RedBrick: case Material::IndustrialBrick: case Material::Cobblestone:
    case Material::MossyCobblestone: case Material::WetCobblestone: case Material::TerracottaTile:
        return {127, 44};
    case Material::BlastLaminate: case Material::RetainedGlass:
    case Material::Concrete: case Material::GraniteBlock: case Material::Slate:
    case Material::TemperedPane: case Material::QuenchTile:
    case Material::CeramicTile: case Material::Glass: case Material::GlassBlock:
    case Material::FrostedGlass: case Material::StainedGlass: case Material::DarkGlass:
        return {63, 72};
    case Material::MeshConcrete: case Material::AblativeTile:
    case Material::StitchPlate: case Material::TripBolt: case Material::FireDoor:
    case Material::ReinforcedConcrete: case Material::Firebrick: case Material::SteelPlate:
    case Material::PaintedSteel: case Material::SteelPipe: case Material::CorrugatedSteel:
    case Material::WroughtIron: case Material::GoldLeaf:
        return {23, 128};
    default: return {255, 24};
    }
}
[[nodiscard]] constexpr std::uint8_t acid_remaining(std::uint16_t strength, Material target) noexcept {
    const auto cost = corrosion(target).cost;
    return strength > cost ? static_cast<std::uint8_t>(strength - cost) : std::uint8_t{0};
}

// An exposed shallow spill vitrifies where it rests. A deep pool or a
// refractory crucible remains a heat source. Water and authored pairs go first.
[[nodiscard]] constexpr unsigned cooling_rate(Material floor) noexcept {
    switch (floor) {
    case Material::Concrete: case Material::ReinforcedConcrete: case Material::GraniteBlock:
    case Material::Slate: case Material::Cobblestone: return 2;
    case Material::RedBrick: case Material::IndustrialBrick: case Material::Sand:
    case Material::RammedEarth: case Material::PackedEarth: return 1;
    default: return 0;
    }
}

// How each fuel takes, holds and passes on fire (REACTION-QUALITY-22). One lit cell
// burns for `burn` lifecycle steps (two ticks each) and is then gone, or Ash. Every
// kFuelSpreadSteps it offers fire to one random neighbour, which accepts with chance
// (catches + 1)/256; loose Fire uses the same acceptance. Lava and Spark always light
// what they touch. Contact never restarts a burn: that kept fuel on Lava for ever.
inline constexpr std::uint64_t kFireContactPeriod = 8;
inline constexpr std::uint8_t kFuelSpreadSteps = 4;
inline constexpr std::uint8_t kCoalSpreadSteps = 32;
// Doused fuel holds this many refused offers in state_a. Damp reaches onwards
// through burning fuel, losing kDouseFade a cell, so a pour stops a few cells deep.
inline constexpr std::uint16_t kDouse = 24;
inline constexpr std::uint16_t kDouseFade = 6;
// Fuel had no meaning for state_a before. Larger values are older opaque payloads:
// they count as dry and are carried through unchanged.
[[nodiscard]] constexpr std::uint16_t damp_of(std::uint16_t state_a) noexcept {
    return state_a <= kDouse ? state_a : std::uint16_t{0};
}
[[nodiscard]] constexpr std::uint16_t with_damp(std::uint16_t state_a, std::uint16_t damp) noexcept {
    return state_a <= kDouse ? damp : state_a;
}

struct FuelProfile {
    std::uint8_t catches = 199;
    std::uint8_t burn = 200;
    std::uint8_t flame = 48;    // lifetime of the flames it gives off
    std::uint8_t ash = 32;      // chance/256 that a consumed cell leaves Ash
};
[[nodiscard]] constexpr FuelProfile fuel_profile(Material material) noexcept {
    switch (material) {
        // Kindling: catches at once, races, leaves little.
        case Material::Thatch: case Material::PaperScreen: case Material::Cardboard:
        case Material::Wicker: case Material::CedarShingles: case Material::Bamboo:
            return {255, 72, 32, 16};
        // Dense timber: slow to take, long to finish.
        case Material::OakLog: case Material::WalnutPanel: case Material::MahoganyPanel:
            return {96, 240, 48, 48};
        // Smoulderers: hard to light, creep, and may go out by themselves.
        case Material::CharredTimber: case Material::Cork: case Material::MossWall:
            return {40, 120, 16, 96};
        // Tar and plastics: slow to take, then long tall flames and no ash.
        case Material::TarBlock: case Material::AcrylicSheet: case Material::CuredResin:
            return {96, 240, 120, 0};
        case Material::Plant: case Material::Fungus: return {255, 48, 32, 0};
        case Material::FeltBoard: return {255, 56, 28, 52};
        case Material::PitchPine: return {255, 240, 112, 64};
        case Material::Oil: return {255, 64, 32, 0};
        case Material::Coal: return {255, 160, 240, 0};
        default: return {};     // Wood, Oak Timber, Pine, Birch, Plywood, Driftwood
    }
}
static_assert(fuel_profile(Material::Wood).burn == 200 && fuel_profile(Material::OakTimber).burn == 200);

// Timber that is put out after burning for a while stays behind as Charred Timber.
[[nodiscard]] constexpr bool chars(Material material, std::uint8_t burn_left) noexcept {
    return (material == Material::Wood || material == Material::OakTimber || material == Material::PitchPine ||
            (material >= Material::PinePlanks && material <= Material::CedarShingles)) &&
           // Thin or resinous faces leave a permanent scorch earlier.
           (material == Material::PitchPine || material == Material::Plywood || material == Material::PinePlanks
                ? burn_left * 8U <= fuel_profile(material).burn * 7U
                : burn_left * 4U <= fuel_profile(material).burn * 3U);
}

struct FireOffer { bool lights = false; bool dries = false; };
// Shared by loose Fire, Spark, burning neighbours and ObjectShard wood.
[[nodiscard]] constexpr FireOffer offer_fire(Material fuel, std::uint16_t state_a, std::uint8_t burn,
                                             std::uint8_t roll, bool strong = false) noexcept {
    if (burn != 0U) return {};
    if (damp_of(state_a) != 0U && material_definition(fuel).kernel == RuleKernel::Combustible) return {false, true};
    return {strong || roll <= fuel_profile(fuel).catches, false};
}

struct NeighbourOffset {
    std::int8_t x = 0;
    std::int8_t y = 0;
};
inline constexpr std::array<NeighbourOffset, 8> kNeighbours{{
    {-1, -1}, {0, -1}, {1, -1}, {-1, 0},
    {1, 0}, {-1, 1}, {0, 1}, {1, 1},
}};

[[nodiscard]] constexpr std::uint64_t mix(std::uint64_t value) noexcept {
    value ^= value >> 30U;
    value *= 0xbf58476d1ce4e5b9ULL;
    value ^= value >> 27U;
    value *= 0x94d049bb133111ebULL;
    return value ^ (value >> 31U);
}

// Coordinates are immutable logical material coordinates. Rotating/translating
// a shard must not reseed its chemistry. These are World's existing streams.
[[nodiscard]] constexpr std::uint64_t lane_phase(
    std::int64_t x, std::int64_t y, std::uint64_t period,
    std::uint32_t stream) noexcept {
    return mix(static_cast<std::uint64_t>(x) * 0x9e3779b185ebca87ULL ^
               std::rotl(static_cast<std::uint64_t>(y), 23) ^
               static_cast<std::uint64_t>(stream) * 0xa0761d6478bd642fULL) % period;
}

[[nodiscard]] constexpr bool lane_due(std::uint64_t tick, std::int64_t x,
    std::int64_t y, std::uint64_t period, std::uint32_t stream) noexcept {
    return tick % period == lane_phase(x, y, period, stream);
}

[[nodiscard]] constexpr std::uint8_t random(std::uint64_t tick, std::int64_t x,
    std::int64_t y, std::uint32_t stream) noexcept {
    return static_cast<std::uint8_t>(mix(
        static_cast<std::uint64_t>(x) * 0x9e3779b185ebca87ULL ^
        std::rotl(static_cast<std::uint64_t>(y), 23) ^
        tick * 0xd6e8feb86659fd93ULL ^
        static_cast<std::uint64_t>(stream) * 0xa0761d6478bd642fULL) & 0xffU);
}

struct Transition {
    Material material = Material::Empty;
    std::uint16_t state_a = 0;
    std::uint8_t state_b = 0;
    bool write = false;
    bool keep_active = false;
    // A potential emission: the caller samples stream 12 after the source
    // decision and creates Fire only in an admitted Empty neighbour/carrier.
    bool sample_fire_emission = false;
};

[[nodiscard]] constexpr Transition combustible(Material material,
    std::uint16_t state_a, std::uint8_t burn, bool due,
    bool water_neighbour) noexcept {
    Transition step{material, state_a, burn};
    if (burn == 0U) return step;
    if (!due) {
        step.keep_active = true;
        return step;
    }
    step.write = true;
    if (water_neighbour) {
        step.state_b = 0;
    } else if (burn <= 1U) {
        step.material = Material::Empty;
        step.state_a = 0;
        step.state_b = 0;
    } else {
        step.state_b = static_cast<std::uint8_t>(burn - 1U);
        step.sample_fire_emission = (burn & 7U) == 0U;
    }
    return step;
}

[[nodiscard]] constexpr Transition fire_lifetime(std::uint16_t lifetime) noexcept {
    if (lifetime <= 1U) {
        const auto& smoke = material_definition(Material::Smoke);
        return {Material::Smoke, smoke.initial_state_a, smoke.initial_state_b, true};
    }
    // Preserve the existing kernel's byte narrowing for authored wide tuples.
    return {Material::Fire, static_cast<std::uint8_t>(lifetime - 1U), 0, true};
}

[[nodiscard]] constexpr Transition smoke_lifetime(Material material,
    std::uint16_t lifetime, std::uint8_t smoke_neighbours, bool due) noexcept {
    if (!due) return {material, lifetime, 0, false, true};
    if (lifetime == 0U) lifetime = material_definition(material).initial_state_a;
    const auto decay = static_cast<std::uint8_t>(smoke_neighbours >= 5U ? 2U : 1U);
    if (lifetime <= decay) return {Material::Empty, 0, 0, true};
    return {material, static_cast<std::uint8_t>(lifetime - decay), 0, true};
}

} // namespace cybersand::material_lifecycle
