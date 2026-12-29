#pragma once

#include "cybersand/material.hpp"

#include <algorithm>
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
    // Enamelled steel holds for as long as its enamel does; see retained_after_blast.
    return target != Material::Empty && target != Material::Wall && target != Material::Acid &&
        target != Material::GlazedLining && target != Material::ChemicalGlass && target != Material::EnamelSteel &&
        target != Material::GoldLeaf;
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
    case Material::WroughtIron: case Material::LadleLining: case Material::CondenserFin:
    case Material::SentryPlate: case Material::SentryTripped: case Material::PoweredLouvre:
        return {23, 128};
    case Material::LavaCrust: case Material::CladdingPanel: case Material::ShadeGlass: return {63, 72};
    default: return {255, 24};
    }
}
[[nodiscard]] constexpr std::uint8_t acid_remaining(std::uint16_t strength, Material target) noexcept {
    const auto cost = corrosion(target).cost;
    return strength > cost ? static_cast<std::uint8_t>(strength - cost) : std::uint8_t{0};
}

// ---- What an accepted bite leaves (MATERIALS-REACTIONS-LIGHT-28). One law for ground and
// for loose pieces; only the owner that has reserved the bite may apply it.
//
// Masonry, glass and steel take a bite in two stages: the first etches the face and the
// second takes the cell. Each stage is twice as likely and costs half as much, so a wall
// lasts as long and spends as much Acid as it did. The etch lives in state_a, which stock
// without a rule of its own never used.
inline constexpr std::uint8_t kEtched = 192;
[[nodiscard]] constexpr bool etches(Material target) noexcept {
    return material_definition(target).kernel == RuleKernel::None && corrosion(target).threshold < 255U;
}
// Coated and corroding metal gives off a wisp, from the Acid it uses up and from nothing else.
[[nodiscard]] constexpr bool fumes(Material target) noexcept {
    switch (target) {
    case Material::SteelPlate: case Material::PaintedSteel: case Material::SteelPipe: case Material::CorrugatedSteel:
    case Material::WroughtIron: case Material::RustedSteel: case Material::SteelGrating: case Material::Chainlink:
    case Material::StitchPlate: case Material::TripBolt: case Material::FireDoor: case Material::BareMesh:
    case Material::Copper: case Material::VerdigrisCopper: case Material::CopperPipe: case Material::Bronze:
    case Material::BrassPanel: case Material::LeadSheet: case Material::AluminiumPanel:
    case Material::Rubber: case Material::PolymerPanel: case Material::CableBundle: case Material::JacketCable:
    case Material::CladdingPanel: case Material::CladdingCore: case Material::LaggedPipe: return true;
    default: return false;
    }
}
// These take fire when Acid opens them. Everything else only goes.
[[nodiscard]] constexpr bool flares(Material target) noexcept {
    return target == Material::MagnesiumPlate || target == Material::ThermiteBrick || target == Material::Sodium ||
        target == Material::SulfurBlock || target == Material::PhosphorPanel;
}
struct AcidBite {
    bool accepted = false;
    Material target = Material::Empty;      // what stands where the target stood
    std::uint8_t target_a = 0, target_b = 0;
    Material acid = Material::Empty;        // what is left of the Acid
    std::uint8_t acid_a = 0;
};
[[nodiscard]] constexpr AcidBite acid_bite(Material target, std::uint16_t target_a, std::uint8_t target_b,
                                           std::uint16_t strength, std::uint8_t roll, std::uint8_t product) noexcept {
    if (!acid_susceptible(target)) return {};
    const auto law = corrosion(target);
    const bool staged = etches(target);
    const unsigned chance = staged ? std::min(255U, 2U * law.threshold + 1U) : law.threshold;
    if (roll > chance) return {};
    const unsigned cost = staged ? (law.cost + 1U) / 2U : law.cost;
    AcidBite bite{true};
    if (staged && target_a < kEtched) {
        bite.target = target; bite.target_a = kEtched; bite.target_b = target_b;
    } else if (flares(target) && product < 112U) {
        bite.target = Material::Fire; bite.target_a = 72;
    }
    if (strength > cost) { bite.acid = Material::Acid; bite.acid_a = static_cast<std::uint8_t>(strength - cost); }
    else if (fumes(target) && product < 160U) { bite.acid = Material::Smoke; bite.acid_a = 72; }
    return bite;
}

// ---- Vapour. A Steam cell carries roughly the Water it was boiled from, in one byte and by shifts alone.
// It is lossy on purpose: the remainder is dropped, never rounded up, so a boiler cannot feed itself.
// state_b 0 is painted Steam and stands for a full cell, 1 is dry and gives nothing back, 255 is a full cell.
inline constexpr std::uint8_t kDrySteam = 1;
[[nodiscard]] constexpr std::uint8_t steam_charge(std::uint32_t water, std::uint32_t full) noexcept {
    if (water >= full) return 255U;
    const auto held = full > 255U ? water >> 8U : water;
    return static_cast<std::uint8_t>(held < kDrySteam ? kDrySteam : held > 254U ? 254U : held);
}
[[nodiscard]] constexpr std::uint16_t steam_water(std::uint8_t charge, std::uint32_t full) noexcept {
    if (charge == 0U || charge == 255U) return static_cast<std::uint16_t>(full);
    return charge == kDrySteam ? std::uint16_t{0} : static_cast<std::uint16_t>(full > 255U ? charge << 8U : charge);
}
static_assert(steam_water(steam_charge(255, 255), 255) == 255 && steam_water(steam_charge(65535, 65535), 65535) == 65535);
static_assert(steam_water(steam_charge(100, 255), 255) <= 100 && steam_water(steam_charge(65534, 65535), 65535) <= 65534 && steam_water(kDrySteam, 255) == 0);
// What a Steam cell comes from when a reaction makes it, other than Water itself.
[[nodiscard]] constexpr bool holds_water(Material m) noexcept {
    return m == Material::Water || m == Material::Brine || m == Material::Ice || m == Material::PackedSnow || m == Material::Slush;
}
struct SteamAround { std::uint8_t cold = 0, open = 0; bool hot = false; };
// Two ticks a step. Beside heat it stays; on a cold face it goes twice as fast.
[[nodiscard]] constexpr unsigned steam_step(SteamAround around) noexcept {
    return around.hot ? 0U : around.cold >= 2U ? 2U : 1U;
}
// Chance out of 256 that a spent Steam cell comes down as the Water it carries. Sealed in, all
// of it does. A cold face gives five eighths. In the open nearly all of it is lost to the air.
[[nodiscard]] constexpr unsigned steam_return(SteamAround around) noexcept {
    return around.open == 0U && around.cold >= 5U ? 256U : around.cold >= 2U ? 160U : 16U;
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

// A flame that has burnt out leaves thinner smoke than one that was put out: a quench
// writes the full 240, and the renderer shows that as soot.
inline constexpr std::uint8_t kSpentFlameSmoke = 150;
[[nodiscard]] constexpr Transition fire_lifetime(std::uint16_t lifetime) noexcept {
    if (lifetime <= 1U)
        return {Material::Smoke, kSpentFlameSmoke, material_definition(Material::Smoke).initial_state_b, true};
    // Preserve the existing kernel's byte narrowing for authored wide tuples.
    return {Material::Fire, static_cast<std::uint8_t>(lifetime - 1U), 0, true};
}

[[nodiscard]] constexpr Transition smoke_lifetime(Material material,
    std::uint16_t lifetime, std::uint8_t open_neighbours, bool due, bool parting = false) noexcept {
    if (!due) return {material, lifetime, 0, false, true};
    if (lifetime == 0U) lifetime = material_definition(material).initial_state_a;
    // Open air takes it. The body of a cloud and a sealed room keep their smoke; a rim and
    // stray wisps go first. `parting` marks the patches where a cloud opens, so that it
    // breaks up instead of vanishing all at once.
    unsigned decay = open_neighbours == 0U ? 2U : open_neighbours <= 2U ? 3U : open_neighbours <= 4U ? 5U : 9U;
    if (parting && open_neighbours != 0U) decay *= 2U;
    if (lifetime <= decay) return {Material::Empty, 0, 0, true};
    return {material, static_cast<std::uint8_t>(lifetime - decay), 0, true};
}

// Slow, broad patches in space and time, the same for ground and for smoke in a piece.
[[nodiscard]] constexpr bool smoke_parts(std::uint64_t tick, std::int64_t x, std::int64_t y) noexcept {
    return (random(tick >> 6U, x >> 3, y >> 3, 222U) & 3U) == 0U;
}

} // namespace cybersand::material_lifecycle
