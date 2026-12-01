#pragma once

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

// Side-view contact: width along x, explicit out-of-plane width for area.
// Speeds are signed cells per simulation tick, Q8. Slip is belt/ground relative
// speed, so a stationary spinning fixture can have velocity=0 and slip!=0.
// The caller supplies each discrete contact; high speed never expands a scan.
struct Contact {
    std::int64_t left = 80;
    std::int64_t surface_y = 64;
    std::uint16_t width = 16;
    std::uint16_t out_of_plane_width = 1;
    std::uint32_t normal_load = 1024;
    std::int32_t velocity_q8 = 256;
    std::int32_t slip_q8 = 0;
    std::uint16_t duration_q8 = 256;
    bool pivot = false;
};

struct LabConfig {
    RectI64 world_bounds{0, 0, 256, 160};
    // Construct/reserve once, outside the contact path. No implicit expansion.
    RectI64 prepared_region{0, 0, 256, 160};
    std::uint32_t examination_budget = 32768;
    std::uint16_t move_budget = 64;
    std::uint8_t scan_up = 32;
    std::uint8_t scan_down = 48;
    std::uint8_t berm_margin = 24;
    std::uint8_t lift_height = 32;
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

struct RecoveryReport {
    std::uint32_t columns_visited = 0, examined_cells = 0, moved_cells = 0;
    std::uint32_t removed_cells = 0, deposited_cells = 0, lost_cells = 0;
    std::uint64_t deferred_ticks = 0;
    bool work_limited = false;
};

class TerrainLab {
public:
    static constexpr std::size_t kHistoryCapacity = 4096;
    static constexpr std::size_t kHistoryProbeLimit = 16;
    explicit TerrainLab(World& world, LabConfig config = {});
    TerrainLab(const TerrainLab&) = delete;
    TerrainLab& operator=(const TerrainLab&) = delete;
    TerrainLab(TerrainLab&&) = delete;
    TerrainLab& operator=(TerrainLab&&) = delete;
    [[nodiscard]] Response apply(const Contact& contact);
    // Explicit unloaded interval. Release the load before calling; this is not
    // an automatic native-tick hook and never runs on sleeping terrain alone.
    [[nodiscard]] RecoveryReport recover(std::uint32_t elapsed_ticks,
                                         std::uint32_t column_budget = 64);
    // Called by an external editor after replacing ground, even with the same
    // identity. Reset/clear of the World automatically invalidates the owner.
    void invalidate_history(RectI64 region);
    [[nodiscard]] std::size_t history_count() const noexcept { return history_count_; }
    [[nodiscard]] std::size_t history_storage_bytes() const noexcept;
    [[nodiscard]] const LabConfig& config() const noexcept { return config_; }
    [[nodiscard]] std::uint64_t state_hash() const noexcept;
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
    };
    World& world_;
    LabConfig config_;
    std::uint64_t world_identity_ = 0, sequence_ = 0;
    std::array<History, kHistoryCapacity> histories_{};
    std::array<std::uint16_t, kHistoryCapacity> active_{};
    std::size_t history_count_ = 0, recovery_cursor_ = 0;
    [[nodiscard]] History* history(std::int64_t x, Response& result);
    [[nodiscard]] bool ready() const noexcept;
};

[[nodiscard]] const char* outcome_name(ContactOutcome outcome) noexcept;

}  // namespace cybersand::terramechanics
