#pragma once

#include "cybersand/material.hpp"
#include <array>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <optional>

namespace cybersand {

// Native accounting schema. Quantities use the World's Water mass quantum;
// material populations are separate cell counts, never mass estimates.
inline constexpr std::uint16_t kQuantityLedgerSchemaVersion = 1;
// BW-001: only a ballistic_water_v1 World uses schema 2, which adds the exact
// in-flight parcel quantity. Every other World keeps schema 1 bytes.
inline constexpr std::uint16_t kQuantityLedgerBallisticSchemaVersion = 2;
inline constexpr std::size_t kQuantityMaterialSlots = kMaterialCapacity;
inline constexpr std::size_t kQuantityPairRuleSlots = 56;
inline constexpr std::size_t kQuantityKernelRuleSlots = 20;
using QuantityDigest = std::array<std::uint8_t, 32>;

enum class QuantityKind : std::uint8_t {
    SetupNormalization = 0,
    ExternalEdit = 1,
    GeneratedChunk = 2,
    DeferredEvent = 3,
    PairReaction = 4,
    KernelConversion = 5,
    Count = 6,
};
inline constexpr std::size_t kQuantityKindCount = static_cast<std::size_t>(QuantityKind::Count);
inline constexpr std::uint16_t kQuantityNoRule = std::numeric_limits<std::uint16_t>::max();

struct WaterQuantityFlow {
    std::uint64_t produced = 0;
    std::uint64_t consumed = 0;
    friend bool operator==(const WaterQuantityFlow&, const WaterQuantityFlow&) = default;
};

struct QuantityCause {
    QuantityKind kind = QuantityKind::KernelConversion;
    std::uint16_t rule = kQuantityNoRule;
};

// Where boiled Water went, in Water quanta, since this World was opened. A reading for people,
// kept beside the ledger and not part of its schema, a save or a hash:
//   boiled + from_ice_and_brine = returned + lost + what Steam still carries.
// Painted Steam came from nobody's Water, so what it condenses to is counted by itself.
struct VapourTally {
    std::uint64_t boiled = 0;              // Water that became Steam
    std::uint64_t from_ice_and_brine = 0;  // carried by Steam made from Ice, snow, slush or Brine
    std::uint64_t returned = 0;            // carried Water that came down again
    std::uint64_t lost = 0;                // carried Water that left as vapour
    std::uint64_t painted_returned = 0;    // Water from Steam an author placed
    VapourTally& operator+=(const VapourTally& other) noexcept {
        boiled += other.boiled; from_ice_and_brine += other.from_ice_and_brine; returned += other.returned;
        lost += other.lost; painted_returned += other.painted_returned; return *this;
    }
    friend bool operator==(const VapourTally&, const VapourTally&) = default;
};

// Only the private World initializer accepts this value. PreparedWorldBuilder
// verifies its digests against the actual unexposed candidate before calling.
struct QuantityConstructionSeed {
    std::uint8_t mass_bits = 0;
    std::uint64_t baseline_water = 0;
    std::uint64_t normalization_produced = 0;
    std::uint64_t normalization_consumed = 0;
    std::uint64_t expected_final_water = 0;
    QuantityDigest original_setup_identity{};
    QuantityDigest prepared_setup_identity{};
    QuantityDigest original_payload_digest{};
    QuantityDigest prepared_payload_digest{};
    std::optional<QuantityDigest> normalization_receipt_digest;
    friend bool operator==(const QuantityConstructionSeed&, const QuantityConstructionSeed&) = default;
};

struct QuantityLedgerSnapshot {
    std::uint16_t schema_version = kQuantityLedgerSchemaVersion;
    std::uint8_t mass_bits = 0;
    std::uint64_t baseline_water = 0;
    std::uint64_t water_visible = 0;
    std::uint64_t water_overfill = 0;
    std::uint64_t water_ballistic = 0; // schema 2 only: Water owned by live parcels
    std::array<WaterQuantityFlow, kQuantityKindCount> kinds{};
    std::array<WaterQuantityFlow, kQuantityPairRuleSlots> pair_rules{};
    std::array<std::uint64_t, kQuantityPairRuleSlots> pair_events{};
    std::array<WaterQuantityFlow, kQuantityKernelRuleSlots> kernel_rules{};
    // Empty (0) and invalid catalogue slots remain zero. Stored cells under
    // transient body masks and outside the simulation region still count.
    std::array<std::uint64_t, kQuantityMaterialSlots> material_cells{};
    std::array<std::uint64_t, kQuantityMaterialSlots> prepared_material_cells{};
    std::optional<QuantityConstructionSeed> construction;
    friend bool operator==(const QuantityLedgerSnapshot&, const QuantityLedgerSnapshot&) = default;
};

namespace quantity_ledger_detail {
// Fixed scratch stored once per admitted scheduling slot, never allocated by a
// kernel. Only the owning job writes it; the owner merges after its barrier.
struct JobDelta {
    std::int64_t visible = 0;
    std::int64_t overfill = 0;
    std::array<std::int64_t, kQuantityMaterialSlots> material_cells{};
    std::array<WaterQuantityFlow, kQuantityKindCount> kinds{};
    std::array<WaterQuantityFlow, kQuantityPairRuleSlots> pair_rules{};
    std::array<std::uint64_t, kQuantityPairRuleSlots> pair_events{};
    std::array<WaterQuantityFlow, kQuantityKernelRuleSlots> kernel_rules{};
    VapourTally vapour{};
    bool overflow = false;
};
} // namespace quantity_ledger_detail

} // namespace cybersand
