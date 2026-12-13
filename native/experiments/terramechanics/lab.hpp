#pragma once

#include "contact.hpp"
#include "materials.hpp"
#include "pressure.hpp"
#include "shear.hpp"
#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <span>
#include <string>
#include <vector>

namespace cybersand::terramechanics {



struct LabConfig {
    RectI64 world_bounds{0, 0, 256, 160};
    // Construct/reserve once, outside the contact path. No implicit expansion.
    RectI64 prepared_region{0, 0, 256, 160};
    // Fixed sparse capacity, allocated at construction; never grows/evicts.
    std::uint32_t history_capacity = 4096;
    // The application reconstructs transient occupancy semantically; CYPS
    // does not serialize that overlay. Laboratory default retains its stricter
    // live-state binding, while the application binds actual CYPS bytes.
    bool bind_native_continuation = false;
    std::uint32_t examination_budget = 32768;
    std::uint16_t move_budget = 64;
    std::uint8_t scan_up = 32;
    std::uint8_t scan_down = 48;
    std::uint8_t berm_margin = 24;
    std::uint8_t lift_height = 32;
    // Explicit construction-time experiment; false retains exact v3 behavior.
    bool consolidated_shear = false;
    // Independent pressure-only experiment; no change to legacy or shear-only profiles.
    bool pressure_consolidation = false;
    // Experimental one-pressure-dose-per-surface fleet snapshot.
    bool distributed_pressure = false;
    // Experimental material-dependent gravitational limit on new berm height.
    bool gravity_bounded_berms = false;
    // Prefer conservative downhill redistribution into measured existing ruts
    // across the actual assembly footprint. Keep prior profiles selectable.
    bool bearing_redistribution = false;
};

enum class ContactOutcome : std::uint8_t {
    Applied, InvalidContact, OutsidePreparedRegion, NoSupport, WorldUnavailable
};

struct CellMove {
    std::int64_t sx = 0, sy = 0, dx = 0, dy = 0;
    Material material = Material::Empty;
    bool shear = false;
};

struct Response {
    ContactOutcome outcome = ContactOutcome::InvalidContact;
    std::uint32_t supported_columns = 0, examined_cells = 0, history_probes = 0;
    std::uint32_t removed_cells = 0, deposited_cells = 0;
    std::uint32_t transformed_cells = 0, lost_cells = 0;
    std::uint32_t pressure_moves = 0, shear_moves = 0, refused_moves = 0;
    std::uint32_t pressure_requested_cells = 0;
    std::uint32_t pressure_stale_samples = 0;
    std::uint32_t bearing_redistribution_moves = 0;
    std::uint32_t pressure_q8 = 0, support_q8 = 0;
    // Mobilized shear and available cohesive/friction capacity are distinct.
    std::uint32_t traction_q8 = 0, traction_capacity_q8 = 0, resistance_q8 = 0;
    std::uint32_t mean_sinkage_q8 = 0, max_sinkage_q8 = 0, mean_compaction_q8 = 0;
    std::uint32_t saturated_requests = 0, cover_crushed = 0;
    bool work_limited = false, history_limited = false, metrics_complete = true;
    bool constitutive_clamped = false, depth_limited = false;
    std::array<CellMove, 128> moves{};
    std::uint32_t move_count = 0;
};

// Transient side-view envelope of actual contacts of one assembly/generation.
// It is transport geometry only; gaps never contribute bearing area or load.
struct TransportFootprint { std::int64_t left=0, right=0; };

struct StepBudget {
    std::uint32_t examinations = 32768, moves = 64;
};

// Fixed, transient fleet scratch. Entries describe actual pre-mutation native
// surface observations, not another terrain owner or persistent cell plane.
// Same-x distinct surfaces cannot share the existing column history safely;
// mark those columns ambiguous and retain per-contact behavior explicitly.
struct PressureFrame {
    static constexpr std::size_t kContacts=24, kWidth=128, kEntries=kContacts*kWidth;
    static constexpr std::uint16_t kMissing=65535;
    struct Entry {
        std::int64_t x=0, y=0;
        std::uint64_t load_q8=0;
        std::uint16_t width=0, duration=0, slot=0;
        Material material=Material::Empty;
        TerrainClass terrain=TerrainClass::Rock;
        bool claimed=false, ambiguous=false;
    };
    std::array<Entry,kEntries> entries{};
    std::array<std::uint16_t,kEntries> group_for{};
    std::array<std::uint32_t,kContacts> examinations{};
    std::size_t count=0;
    std::uint32_t total_examinations=0, merged_contributions=0, ambiguous_columns=0;
    std::uint64_t supported_load_q8=0, distributed_load_q8=0;
    bool complete=false;
    [[nodiscard]] Entry* lookup(std::size_t contact, std::size_t offset) noexcept {
        if (contact>=kContacts || offset>=kWidth) return nullptr;
        const auto index=group_for[contact*kWidth+offset];
        return index<count ? &entries[index] : nullptr;
    }
};

struct RecoveryReport {
    std::uint32_t loaded_columns = 0;
    std::uint32_t columns_visited = 0, examined_cells = 0, moved_cells = 0;
    std::uint32_t removed_cells = 0, deposited_cells = 0, lost_cells = 0;
    std::uint64_t deferred_ticks = 0;
    bool work_limited = false;
    std::array<CellMove,128> moves{};
    std::uint32_t move_count = 0;
};

class TerrainLab {
public:
    static constexpr std::size_t kHistoryCapacity = 16384;
    static constexpr std::size_t kHistoryProbeLimit = 16;
    explicit TerrainLab(World& world, LabConfig config = {});
    TerrainLab(const TerrainLab&) = delete;
    TerrainLab& operator=(const TerrainLab&) = delete;
    TerrainLab(TerrainLab&&) = delete;
    TerrainLab& operator=(TerrainLab&&) = delete;
    [[nodiscard]] Response apply(const Contact& contact);
    // A shared fleet transaction can give each contact a smaller fair quota.
    // Zero moves permits observation only; no implicit work credit carries over.
    [[nodiscard]] Response apply(const Contact& contact, StepBudget budget);
    // Whole fleet pressure sampling occurs before any material mutation. All
    // examinations are charged to the same shared and per-contact budgets.
    bool prepare_pressure_frame(std::span<const Contact> contacts, StepBudget budget,
                                PressureFrame& frame);
    [[nodiscard]] Response apply(const Contact& contact, StepBudget budget,
                                 PressureFrame* frame, std::size_t frame_contact,
                                 const TransportFootprint* footprint=nullptr);
    // Explicit unloaded interval. Release the load before calling; this is not
    // an automatic native-tick hook and never runs on sleeping terrain alone.
    [[nodiscard]] RecoveryReport recover(std::uint32_t elapsed_ticks,
                                         std::uint32_t column_budget = 64);
    // Footprints are protected both as sources and as destinations. Skipped
    // loaded columns receive no unloaded-time credit. Cost stays roster-local.
    [[nodiscard]] RecoveryReport recover_unloaded(std::uint32_t elapsed_ticks,
        std::uint32_t column_budget, std::span<const RectI64> loaded, StepBudget budget);
    // Called by an external editor after replacing ground, even with the same
    // identity. Reset/clear of the World automatically invalidates the owner.
    void invalidate_history(RectI64 region);
    [[nodiscard]] std::size_t history_count() const noexcept { return history_count_; }
    [[nodiscard]] std::size_t history_storage_bytes() const noexcept;
    [[nodiscard]] const LabConfig& config() const noexcept { return config_; }
    [[nodiscard]] std::uint64_t state_hash() const noexcept;
    [[nodiscard]] std::size_t hash_columns_last_call() const noexcept { return hash_columns_last_call_; }
    [[nodiscard]] std::vector<std::uint8_t> save_state() const;
    // Exact companion of a restored World physical checkpoint; wrong world,
    // config, version, malformed state or checksum is refused atomically.
    bool restore_state(std::span<const std::uint8_t> bytes, std::string& error);

private:
    struct History {
        std::int64_t x = 0;
        SoilHistory soil{};
        ShearState shear{};
        std::uint16_t pressure_residual_q8 = 0;
        std::uint64_t last_contact = 0;
        bool occupied = false;
        // Derived diagnostic cache; never serialized as authority.
        mutable std::uint64_t digest = 0;
        mutable bool digest_dirty = false;
    };
    World& world_;
    LabConfig config_;
    std::uint64_t world_identity_ = 0, sequence_ = 0;
    std::vector<History> histories_;
    std::vector<std::uint16_t> active_;
    mutable std::vector<std::uint16_t> dirty_;
    mutable std::uint64_t content_digest_ = 0;
    std::uint64_t roster_digest_ = 14695981039346656037ULL;
    mutable std::size_t hash_columns_last_call_ = 0;
    void mark_dirty(History& entry);
    std::size_t history_count_ = 0, recovery_cursor_ = 0;
    [[nodiscard]] History* history(std::int64_t x, Response& result);
    [[nodiscard]] const History* existing_history(std::int64_t x) const noexcept;
    [[nodiscard]] bool ready() const noexcept;
};

[[nodiscard]] const char* outcome_name(ContactOutcome outcome) noexcept;

}  // namespace cybersand::terramechanics
