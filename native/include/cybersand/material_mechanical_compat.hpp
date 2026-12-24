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

// The historical ObjectShard structural list, independent of phase and hard
// surface capability. No appended species is granted rigid ownership here.
[[nodiscard]] constexpr bool structural_supported(Material material) noexcept {
    switch (material) {
    case Material::Wood: case Material::CharredTimber: case Material::Wall: case Material::RedBrick:
    case Material::Concrete: case Material::GraniteBlock:
    case Material::IndustrialBrick: case Material::ReinforcedConcrete:
    case Material::SteelPlate: case Material::PaintedSteel:
    case Material::CorrugatedSteel: case Material::SteelGrating:
    case Material::CeramicTile: case Material::ChemicalGlass: case Material::DarkGlass:
        return true;
    default: return false;
    }
}
// What a detached body may give back to the World: flame, smoke and the ash of its own wood.
[[nodiscard]] constexpr bool shard_product(Material m) noexcept {
    return m == Material::Fire || m == Material::Smoke || m == Material::Ash ||
        m == Material::Stone || m == Material::Rust || m == Material::Cullet; // Rubble of a shed island.
}
// What a scrap too small to matter as a body crumbles into, one cell for one:
// masonry to stone rubble, steel to rust, glass to cullet, timber to ash. These
// are ordinary falling powders; from then on the World's own laws move them.
[[nodiscard]] constexpr Material crumb(Material m) noexcept {
    switch (m) {
    case Material::Wood: case Material::CharredTimber: return Material::Ash;
    case Material::SteelPlate: case Material::PaintedSteel: case Material::CorrugatedSteel:
    case Material::SteelGrating: return Material::Rust;
    case Material::ChemicalGlass: case Material::DarkGlass: case Material::Glass: return Material::Cullet;
    case Material::Insulation: return Material::Ash;
    default: return structural_supported(m) ? Material::Stone : Material::Empty;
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
    return m == Material::Wood || m == Material::CharredTimber;
}
struct DescriptorView {
    const MaterialDefinition* definition{};
    const policy::LiquidRow* liquid{};
    bool hard_surface{}, granular_support{}, structural{}, cargo{}, product{}, compact_material{};
};
[[nodiscard]] constexpr DescriptorView descriptor(std::uint16_t id) noexcept {
    if (!valid_material(id)) return {};
    const auto m = static_cast<Material>(id);
    const auto byte = static_cast<std::uint8_t>(m);
    return {&material_definition(m), liquid_row(id),
        material_capability_catalogue::hard_surface(byte),
        material_capability_catalogue::granular_support(byte), structural_supported(m),
        m == Material::Sand, shard_product(m), m == Material::RedBrick};
}

// World authoring width, NOT shard storage capacity or state-law validation.
// Megaflora uses both bytes of state_a; preserve its developmental high byte.
// Water's actual policy/domain is checked separately. Native storage retains
// 16 bits even for non-Water historical Registry-only experiments.
template<class Kernel = RuleKernel>
[[nodiscard]] constexpr bool native_state_width(Material m, std::uint16_t a) noexcept {
    if (!valid_material(static_cast<std::uint16_t>(m))) return false;
    if (m == Material::Water || a <= 255) return true;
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
        shard_product(p.material)) && p.state_a <= 255;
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
