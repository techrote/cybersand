#pragma once
// ObjectShard 004 adopts the value-only #961 material boundary.
// No appended material definitions or unrelated World policy are imported.

#include "cybersand/material.hpp"
#include "cybersand/material_capabilities.hpp"
#include "cybersand/liquid_policy_catalogue.hpp"
#include "cybersand/precision_storage.hpp"

// Value-only material boundary. World/Coordinator/Registry retain all custody,
// scheduling, geometry and generation authority; no mutation occurs here.
namespace cybersand::material_mechanical {
namespace policy = liquid_policy_catalogue;

struct DescriptorIdentity {
    std::uint16_t slots;
    std::array<std::uint8_t, 32> catalogue;
    std::array<std::uint8_t, 32> liquid_matrix;
    constexpr bool operator==(const DescriptorIdentity&) const noexcept = default;
};
inline constexpr DescriptorIdentity kDescriptorIdentity{
    policy::kMaterialDescriptorCount, policy::kCatalogueDigest, policy::kCapabilityMatrixDigest};

[[nodiscard]] constexpr bool current_descriptor(const DescriptorIdentity& identity) noexcept {
    return identity == kDescriptorIdentity;
}
[[nodiscard]] constexpr const policy::LiquidRow* liquid_row(std::uint16_t id) noexcept {
    for (const auto& row : policy::kLiquidRows)
        if (row.material_id == id) return &row;
    return nullptr;
}
[[nodiscard]] constexpr bool metadata_complete() noexcept {
    if (kMaterialDefinitions.size() != policy::kMaterialDescriptorCount || valid_material(10)) return false;
    for (std::size_t id = 0; id < kMaterialDefinitions.size(); ++id) {
        const auto& d = kMaterialDefinitions[id];
        unsigned count = 0;
        for (const auto& row : policy::kLiquidRows)
            if (row.material_id == id) {
                ++count;
                if (d.name != row.name || row.default_family < 1 || row.default_family > 4 ||
                    row.status[row.default_family - 1] != policy::CellStatus::CurrentDefault ||
                    (row.variant_mask[row.default_family - 1] & 1U) == 0) return false;
            }
        if (count != static_cast<unsigned>(d.valid && d.state == MaterialState::Liquid)) return false;
    }
    for (const auto& row : policy::kLiquidRows)
        if (!valid_material(row.material_id)) return false;
    return true;
}
static_assert(metadata_complete(), "Material/LCB metadata must be adopted as one source-bound unit");
static_assert(sizeof(detail::PrecisionStorage) == 8);

// What can be part of a loose piece: every solid that is hard and stays where it is
// put. It is a rule, not a list, so a material added tomorrow breaks loose as well.
// Two kinds stay behind. Megaflora keeps a developmental number in the high byte of
// its state that a piece has nowhere to carry, and a Cloner would go on making matter.
[[nodiscard]] constexpr bool structural_supported(Material material) noexcept {
    const auto id = static_cast<std::uint16_t>(material);
    if (!valid_material(id)) return false;
    const auto& d = material_definition(material);
    return d.state == MaterialState::Solid && !d.movable && d.kernel != RuleKernel::Megaflora &&
        d.kernel != RuleKernel::Cloner && material_capability_catalogue::hard_surface(id);
}
// What a detached body may give back to the World: flame, smoke, and what it crumbles into.
[[nodiscard]] constexpr bool shard_product(Material m) noexcept {
    return m == Material::Fire || m == Material::Smoke || m == Material::Ash || m == Material::Dust ||
        m == Material::Stone || m == Material::Rust || m == Material::Cullet || m == Material::AlloyFilings; // Rubble of a shed island.
}
// Fixed laminates can take one blast before crumbling. A deliberate saw
// cut still severs the whole section. Loose fragments have already torn
// free, so they use crumb() directly. A mesh follows world coordinates,
// independent of batch order, blast shape and the chosen surface finish.
[[nodiscard]] constexpr Material retained_after_blast(Material m, std::int64_t x, std::int64_t y) noexcept {
    if (m == Material::BlastLaminate) return Material::RetainedGlass;
    if (m == Material::MeshConcrete && (x % 5 == 0 || y % 6 == 0)) return Material::BareMesh;
    if (m == Material::JacketCable) return Material::CableCore;
    if (m == Material::CladdingPanel) return Material::CladdingCore;
    if (m == Material::LaggedPipe) return Material::SteelPipe;
    if (m == Material::EnamelSteel) return Material::SteelPlate;
    if (m == Material::SentryPlate) return Material::SentryTripped;
    return Material::Empty;
}
// What a scrap too small to matter as a body crumbles into, one cell for one:
// ferrous parts to Rust, nonferrous stock to filings, glass and crystal to Cullet,
// and organic fibres to Ash. As before, the explicit exceptions below send
// earth, plaster and ice to dust, and everything else to stone. These are ordinary
// falling powders; from then on the World's own laws move them.
[[nodiscard]] constexpr Material crumb(Material m) noexcept {
    switch (m) {
    case Material::CableCore: case Material::JacketCable: case Material::CondenserFin:
    case Material::StitchPlate:
    case Material::CopperLaminate: case Material::SaltScreen: case Material::CulletChute:
    case Material::OilFloat: case Material::BrineProbe: case Material::FrostStat:
    case Material::SteamBell: case Material::GlassCounter: case Material::OrePickup: case Material::RootTap:
    case Material::FlueStat: case Material::DiodePlate: case Material::ForkRelay:
    case Material::CoincidenceGate: case Material::OddGate: case Material::SealRelay: case Material::TickRelay:
    case Material::TripBolt: case Material::SparkFuse: case Material::FloatSwitch: case Material::SmokeEye:
    case Material::LeadSheet: case Material::Bronze: case Material::Copper: case Material::VerdigrisCopper:
    case Material::CopperPipe: case Material::CableBundle: case Material::ZincSheet: case Material::AluminiumPanel:
    case Material::MagnesiumPlate: case Material::GoldLeaf: case Material::BrassPanel: case Material::FusiblePlate:
        return Material::AlloyFilings;
    case Material::BareMesh: case Material::EnamelSteel: case Material::CladdingPanel: case Material::LaggedPipe:
    case Material::PoweredLouvre: case Material::SentryPlate: case Material::SentryTripped:
    case Material::SteelPlate: case Material::PaintedSteel: case Material::CorrugatedSteel: case Material::SteelGrating:
    case Material::BloomSteel: case Material::SmokeBaffle: case Material::SteamTrap:
    case Material::FilingsGrate: case Material::EmberScreen:
    case Material::Metal: case Material::WroughtIron: case Material::RustedSteel: case Material::BareIron:
    case Material::Chainlink: case Material::SteelPipe: case Material::LatchRelay:
    case Material::SolarPanel: case Material::PowderSieve: case Material::GasVent:
    case Material::ShutterCell: case Material::ShutterSlat: case Material::AugerHead: case Material::RustLichen:
        return Material::Rust;
    case Material::BlastLaminate: case Material::RetainedGlass: case Material::ShadeGlass:
    case Material::SlagGlass: case Material::DropGlass: case Material::ShockGrout:
    case Material::TemperedPane: case Material::ChemicalGlass: case Material::DarkGlass: case Material::Glass: case Material::StainedGlass:
    case Material::GlassBlock: case Material::FrostedGlass: case Material::QuartzCrystal: case Material::UraniumGlass:
    case Material::SugarGlass: case Material::Obsidian: case Material::NeonCyan: case Material::NeonMagenta:
    case Material::NeonAmber: case Material::LedWhite: case Material::PhosphorPanel: case Material::ShatterPanel:
    case Material::SignalLamp: case Material::GlowPlug: case Material::AcrylicSheet:
        return Material::Cullet;
    case Material::BrineSeal: case Material::CladdingCore:
    case Material::DrenchPad: case Material::DrainCord: case Material::CharBoard:
    case Material::OilWick: case Material::SootBed: case Material::StrawBale:
    case Material::Oilcloth: case Material::BitumenRoll: case Material::CastWax:
    case Material::Insulation: case Material::Rubber: case Material::PolymerPanel: case Material::CarbonFibre:
    case Material::WaxBlock: case Material::SlowMatch: case Material::QuickMatch: case Material::SwellBoard:
    case Material::FireChar: case Material::PeatBlock: case Material::Silk: case Material::TrellisBud:
        return Material::Ash;
    case Material::Ice: case Material::PackedSnow: case Material::PackedEarth: case Material::RammedEarth:
    case Material::RawClay: case Material::AdobeBrick: case Material::Sandbag: case Material::WattleAndDaub:
    case Material::LimePlaster: case Material::GypsumBoard: case Material::ChalkBlock: case Material::RichLoam:
    case Material::SpentLoam: case Material::SwollenClay: case Material::RockSaltBlock: case Material::SulfurBlock:
    case Material::LadleLining: case Material::SlipGrout: case Material::AshCement: case Material::Fireclay:
    case Material::FrostBlock: case Material::HydraulicLime: case Material::SandCast:
    case Material::SeaCement: case Material::TemperingClay: case Material::BoilerScale:
    case Material::LimeMortar: case Material::SaltPlaster: case Material::KilnBrick: case Material::Aerogel:
        return Material::Dust;
    default: break;
    }
    if (!structural_supported(m)) return Material::Empty;
    switch (material_definition(m).kernel) {
    case RuleKernel::Combustible: case RuleKernel::LivingPlant: case RuleKernel::ArtisticMatter:
    case RuleKernel::LivingLaboratory: return Material::Ash;
    default: return Material::Stone;
    }
}
// The otherwise unused A field follows the physical grain through movement,
// sorting and rest. Zero means ordinary paint or chemistry. Dust reserves A
// for absorption. A grain never carries a finish, heat source or charge.
[[nodiscard]] constexpr std::uint16_t crumb_origin(Material m) noexcept {
    switch (crumb(m)) {
    case Material::AlloyFilings: case Material::Rust: case Material::Ash:
    case Material::Cullet: case Material::Stone: return static_cast<std::uint16_t>(m);
    default: return 0;
    }
}
// Stone falls straight down and never sideways, so it stacks into columns: right
// for a bed of it, wrong for rubble. Rubble carries this state, and the Stone rule
// lets such a grain fall and slide like any other powder. Painted Stone (0) and
// Stone made by events (1) keep the rule they had.
inline constexpr std::uint8_t kStoneRubble = 2U;
[[nodiscard]] constexpr std::uint8_t crumb_state(Material m) noexcept { return crumb(m) == Material::Stone ? kStoneRubble : 0U; }
// Detached wood burns under the shared fuel law; doused wood stays as Charred Timber.
[[nodiscard]] constexpr bool shard_fuel(Material m) noexcept {
    return structural_supported(m) && material_definition(m).kernel == RuleKernel::Combustible;
}
struct DescriptorView {
    const MaterialDefinition* definition{};
    const policy::LiquidRow* liquid{};
    bool hard_surface{}, granular_support{}, structural{}, cargo{}, product{}, compact_material{};
};
[[nodiscard]] constexpr DescriptorView descriptor(std::uint16_t id) noexcept {
    if (!valid_material(id)) return {};
    const auto m = static_cast<Material>(id);
    const auto key = static_cast<std::uint16_t>(m);
    return {&material_definition(m), liquid_row(id),
        material_capability_catalogue::hard_surface(key),
        material_capability_catalogue::granular_support(key), structural_supported(m),
        m == Material::Sand, shard_product(m), m == Material::RedBrick};
}

// World authoring width, NOT shard storage capacity or state-law validation.
// Megaflora uses both bytes of state_a; preserve its developmental high byte.
// Water's actual policy/domain is checked separately. Native storage retains
// 16 bits even for non-Water historical Registry-only experiments.
template<class Kernel = RuleKernel>
[[nodiscard]] constexpr bool native_state_width(Material m, std::uint16_t a) noexcept {
    if (!valid_material(static_cast<std::uint16_t>(m))) return false;
    if (m == Material::Water || a <= 255 || carries_wide_identity(m, a)) return true;
    // The current catalogue predates this kernel. The cumulative catalogue
    // names it explicitly; do not infer wide state from an appended ID range.
    if constexpr (requires { Kernel::Megaflora; })
        return material_definition(m).kernel == Kernel::Megaflora;
    return false;
}
template<class Payload>
[[nodiscard]] constexpr bool native_edit_eligible(const Payload& p, std::uint16_t water_max,
        std::uint8_t coherence_ticks, bool whole_cell, bool wave) noexcept {
    if (!native_state_width(p.material, p.state_a)) return false;
    if (p.material != Material::Water) return true;
    return p.state_a != 0 && p.state_a <= water_max && p.state_b <= coherence_ticks &&
        (!whole_cell || p.state_a == water_max) && (!wave || p.state_b == 0);
}
template<class Payload>
[[nodiscard]] constexpr bool structural_capture_eligible(const Payload& p) noexcept {
    return structural_supported(p.material) && p.state_a <= 255;
}
template<class Payload>
[[nodiscard]] constexpr bool native_return_eligible(const Payload& p) noexcept {
    // Return has its own precommit authority; this is only a lossless tuple gate.
    return (structural_supported(p.material) || p.material == Material::Sand ||
        shard_product(p.material)) && (p.state_a <= 255 || carries_wide_identity(p.material, p.state_a));
}
template<class Payload>
[[nodiscard]] constexpr bool compact_atom_eligible(const Payload& p) noexcept {
    return p.material == Material::RedBrick && p.state_a == 0 && p.state_b == 0 && p.temperature == 200;
}
// No borrowed storage, visible mask value, or reconstructed default may cross
// this boundary. R5 can use its exact single-lookup optimization; cumulative
// pre-R5 World uses the existing four authoritative scalar accessors.
template<class Payload, class World>
[[nodiscard]] Payload inspect_stored(const World& world, std::int64_t x, std::int64_t y) noexcept {
    if constexpr (requires { world.stored_payload(x,y); }) {
        const auto p = world.stored_payload(x,y);
        return {p.material, p.state_a, p.state_b, p.temperature};
    } else {
        return {world.stored_material(x,y), world.stored_state_a(x,y),
            world.stored_state_b(x,y), world.stored_temperature(x,y)};
    }
}
} // namespace cybersand::material_mechanical
