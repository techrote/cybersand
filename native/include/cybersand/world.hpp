#pragma once

// Selected exact botanical certificate. Keep this definition in the public
// World header so the library and every caller use the same private layout.
// The explicit opt-out is a matched-control build, not a different cell format.
#if defined(CYBERSAND_DISABLE_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
#error Conflicting botanical cache enable and disable definitions.
#endif
#if !defined(CYBERSAND_DISABLE_BOTANICAL_NOOP_CACHE) && !defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
#define CYBERSAND_BOTANICAL_NOOP_CACHE 1
#endif
#if !defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && \
    (defined(CYBERSAND_BOTANICAL_NOOP_CENSUS) || defined(CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE))
#error Botanical cache diagnostics require the botanical cache to be enabled.
#endif

#include "cybersand/behaviours.hpp"
#include "cybersand/material.hpp"
#include "cybersand/material_finish.hpp"
#include "cybersand/native_work_profile.hpp"
#include "cybersand/physics_diagnostics.hpp"
#include "cybersand/interaction_policy.hpp"
#include "cybersand/liquid_solver_policy.hpp"
#include "cybersand/liquid_comparison.hpp"
#include "cybersand/pressure_flow.hpp"
#include "cybersand/inertial_cellular.hpp"
#include "cybersand/ballistic_water.hpp"
#include "cybersand/pressure_optimization.hpp"
#include "cybersand/quantity_ledger.hpp"
#include "cybersand/transport_policy.hpp"
#include "cybersand/scheduler_geometry.hpp"
#include "cybersand/settled_world_discovery.hpp"
#include "cybersand/water_experiment_policy.hpp"
#include "cybersand/water_cellular_yield.hpp"
#include "cybersand/wave_flow.hpp"
#include "cybersand/material_audition.hpp"

#include <array>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <span>
#include <unordered_map>
#include <vector>

namespace cybersand {
namespace detail { struct PrecisionStorage; }

class RenderSnapshotExchange;
class PreparedWorldBuilder;
namespace object_shard { class Coordinator; class MutationJournal; }

enum class SimulationBackend : std::uint8_t {
    SerialInPlace = 0,
    PhasedInPlace = 1,
    Buffered = 2,
};

struct WorldConfig {
    std::int32_t chunk_size = 128;
    std::uint32_t sleep_after_quiet_ticks = 3;
    std::int16_t ambient_temperature = 200;
    std::size_t initial_chunk_reserve = 64;
    SimulationBackend backend = SimulationBackend::PhasedInPlace;
    std::int32_t activity_block_size = 32;
    std::int32_t scheduling_core_size = 64;
    std::int32_t maximum_rule_radius = 2;
    std::uint32_t worker_threads = 1;
    std::size_t parallel_job_threshold = 8;
    // PUBPRES recovery: execution-only, default-off actual-task completion.
    // Does not alter physical laws, task geometry, saves or physical hashes.
    bool pubpres_task_completion_barrier = false;
    // Experimental configuration has one immutable shared owner. Construction,
    // prepared replacement and clear retain it; CYPS explicitly refuses it.
    bool sand_wetting_enabled = false;
    // Wet state survives disabling; its owner cannot silently become ordinary CYPS.
    bool absorption_state_owned = false;
    std::uint8_t absorption_mechanisms = 0U;
    std::shared_ptr<const std::vector<BehaviourProfile>> behaviour_profiles;
    std::size_t active_core_capacity = 4'096;
    std::size_t active_chunk_capacity = 4'096;
    std::size_t maximum_chunk_count = 4'096;
    std::size_t deferred_event_capacity = 1'024;
    std::int32_t maximum_explosion_radius = 64;
    bool settled_discovery_enabled = false;
    std::size_t settled_discovery_tile_capacity = 4'096;
    std::size_t settled_discovery_tick_budget = 0;
    bool settled_region_connectivity_enabled = false;
    std::size_t settled_region_tick_budget = 0;
    PhysicsDiagnosticConfig physics_diagnostics{};
    InteractionPolicy interaction_policy{};
    TransportPolicy transport_policy{};
    WaterExperimentPolicy water_experiment_policy{};
    // Immutable per-World/per-material liquid solver policy (LCB-001 #200).
    // Defaults and source-qualified candidate cells are admitted; every other
    // assignment is refused at construction and never reaches a kernel.
    LiquidSolverPolicy liquid_solver_policy{};
    PressureOptimizationConfig pressure_optimization{};
    // Explicit native C2048 opt-in; 1024 is the unchanged ordinary default.
    // There is no implicit growth or live resize.
    std::uint16_t pressure_gas_compartment_capacity = PressureFlowParameters::kCompartmentCapacity;
    // PF renaissance (experimental, opt-in, NOT exact): run the complete gas
    // topology pass only on ticks where tick_index % cadence == 0 (1..16).
    // Between passes labels and compartment gauges persist; kernel-vacated
    // cells stay vacuum (gauge 0) until the next pass. Sealed-pocket pressure
    // therefore lags by at most cadence-1 ticks. 1 is the unchanged default.
    // A cadence other than 1 enters the physical hash domain; it is an
    // execution choice and is not serialized (restore with the same value).
    std::uint8_t pressure_gas_cadence = 1;
    // PF renaissance G3 (experimental, opt-in, NOT exact; owner idea
    // 2026-12-03): an Empty region larger than this many cells is open
    // atmosphere (gauge 0, ~STP) rather than a trapped pocket. Discovery stops
    // exploring a region once it exceeds the limit, so a smaller limit bounds
    // the per-pass open-air flood. 256..16384; 16384 is the unchanged default.
    // Non-default values enter the physical hash domain; not serialized.
    std::uint32_t pressure_gas_atmosphere_cells = PressureFlowParameters::kCompartmentVolumeLimit;
    // PF renaissance G4 (experimental, opt-in, NOT exact; owner idea
    // 2026-12-03): open air keeps its atmosphere label between passes, and a
    // huge open area does not suddenly become a pocket. With a value N >= 2,
    // discovery treats a region that reaches a cell still labelled atmosphere
    // as atmosphere at once, instead of re-flooding up to the volume limit.
    // Every N-th gas pass (by tick index) floods completely, so a region that
    // sealed while labelled atmosphere becomes a pocket within N passes.
    // 0 or 1 = complete flood on every pass (unchanged default). 0..64.
    std::uint8_t pressure_gas_atmosphere_recheck = 0;
    // Execution-only, opt-in for the finite desktop workbench. Each job owns
    // complete x-columns of the reference head field before row interpolation.
    bool workbench_parallel_pressure_heads = false;
    // BW-001 ballistic_water_v1: opt-in, bounded parcel owner for Water in
    // flight. Disabled leaves every Current hash, format and ledger unchanged.
    BallisticWaterConfig ballistic_water{};
    // IN-B1 (experimental): signed-vertical inertial law for every IN material.
    // Requires an applied IN assignment; false keeps inertial_cellular_v1 exact.
    bool inertial_signed_vertical = false;
    // WAVE-MT-001 wave_flow_v1 (experimental): opt-in bulk strip-parallel Water
    // law. Disabled leaves every Current kernel, hash and format unchanged.
    WaveFlowConfig wave_flow{};
    // PF renaissance B1 "bulk pressure" (experimental, opt-in, NOT a
    // PressureFlow-exact mode): the wave_flow_v1 strip-parallel engine moves
    // Water while PressureFlow's gas topology keeps trapped air pockets and
    // their gauges. A pocket's gauge is added to the head of the Water stack
    // directly below it, so sealed air pushes Water back and suction pulls it
    // up. Requires wave_flow.enabled and a gas-enabled PressureFlow Water
    // policy; PressureFlow heads, certificates and the per-cell PF kernel do
    // not run. Gas cadence/atmosphere options apply. Hash domain, not saved.
    bool bulk_pressure_pockets = false;
    // PF renaissance B2 "pressure bulk transport" (experimental, opt-in, NOT
    // PressureFlow-exact): PressureFlow's prepared head field (hydrostatic
    // runs, lids and gas gauges) drives a bulk, conservative, strip-parallel
    // Water transport (column gravity pass, row momentum/levelling pass) that
    // replaces the per-cell PressureFlow kernel. Requires a PressureFlow Water
    // policy and no wave_flow; at most 16 activity blocks per chunk. Hash
    // domain, not serialized.
    bool pressure_bulk_transport = false;
    // B2 ballistic pour (experimental, 0 = off, 1..32): per 16-row band and
    // tick, up to this many falling-stream Water cells that move sideways
    // leave as Ballistic Water (their velocity, then gravity), and Ballistic
    // Water passes through falling streams. Needs pressure_bulk_transport;
    // inert without ballistic_water. Hash domain, not serialized.
    std::uint8_t pressure_bulk_ballistic_pour = 0;
    // B2 inertia (experimental): sideways velocity up to
    // PressureFlowParameters::kBulkFlowCells cells per tick (extra transport
    // sweeps for Water that fast), body pressure gradient smoothed over 8
    // cells inside Water, open faces launched (with ballistic pour) at their
    // Bernoulli speed, four tapered edge-zone sweeps instead of six. Needs
    // pressure_bulk_transport. Hash domain, not serialized.
    bool pressure_bulk_inertia = false;
};

struct WorkerPoolDiagnostics {
    bool task_completion_barrier = false;
    std::uint64_t completed_dispatches = 0;
    std::uint64_t completed_tasks = 0;
};

struct ChunkCoord {
    std::int64_t x = 0;
    std::int64_t y = 0;

    [[nodiscard]] friend constexpr bool operator==(const ChunkCoord&, const ChunkCoord&) = default;
    [[nodiscard]] friend constexpr auto operator<=>(const ChunkCoord&, const ChunkCoord&) = default;
};

struct ChunkCoordHash {
    [[nodiscard]] std::size_t operator()(const ChunkCoord& coord) const noexcept;
};

enum class ChunkInstallOutcome : std::uint8_t {
    Installed,
    AlreadyResident,
    InvalidPayload,
    CoordinateOverflow,
    CapacityFull,
    TransientOccupancy,
    WorldFailed,
    TickInProgress,
};

struct RectI64 {
    std::int64_t x = 0;
    std::int64_t y = 0;
    std::int64_t width = 0;
    std::int64_t height = 0;
};

// Inclusive scheduling-core coordinates. Null coverage means unrestricted;
// requested coverage is immediate, while applied coverage latches at tick entry.
struct SimulationCoreRange {
    std::int64_t min_x, min_y, max_x, max_y;
    friend bool operator==(const SimulationCoreRange&, const SimulationCoreRange&) = default;
};

struct TickStats {
    std::uint64_t tick = 0;
    std::uint64_t visited_cells = 0;
    std::uint64_t moved_cells = 0;
    std::uint64_t active_chunks_before = 0;
    std::uint64_t active_chunks_after = 0;
    std::uint64_t active_blocks_after = 0; // resident active 32-cell activity blocks, including excluded work
    std::uint64_t dirty_chunks = 0;
    std::uint64_t scheduled_cores = 0;
    std::array<std::uint64_t, SchedulerGeometry::kPhaseCount> phase_jobs{};
    std::uint64_t chunk_allocations = 0;
    std::uint64_t temperature_field_allocations = 0;
    std::uint64_t deferred_events = 0;
    // Maximum distinct pool workers that executed tasks in one tick dispatch;
    // configured workers and actual participation are separate observations.
    std::uint32_t worker_threads_observed = 0;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    NativeWorkProfile native_work{};
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    std::uint64_t botanical_cache_hits = 0, botanical_cache_certifications = 0;
    std::uint64_t botanical_cache_invalidated_slots = 0;
#endif
};

struct DirtyChunk {
    ChunkCoord chunk;
    RectI64 local_rect;
};

// Collider invalidation is deliberately independent from render dirty chunks.
// Each coordinate names a fixed 64x64 hard-surface tile in world tile space.
// full_refresh is the explicit recovery/reset path; consumers must rebuild all
// tiles in their finite viewport and may ignore the coordinate list.
struct HardSurfaceInvalidation {
    bool full_refresh = false;
    std::vector<ChunkCoord> tiles;
};

// Optional, serialized player control over ordinary native Sand/Water cells.
// A field selects material by location/type, not by a hidden particle identity.
// It never creates material, exchanges with occupied cells or changes a kernel.
struct PlayerMaterialFieldCommand {
    static constexpr std::int32_t kRadius = 32;
    static constexpr std::size_t kMaximumParcels = 512;
    static constexpr std::uint32_t kMaximumStepsPerParcel = 4;
    std::int64_t center_x = 0;
    std::int64_t center_y = 0;
    double move_x = 0.0;
    double move_y = 0.0;
    Material material = Material::Sand;
    // 0: cohere/hover; 1: surge; 2: dry spread/liquid squeeze; 3: gather.
    std::uint32_t mode = 0;
    std::uint64_t phase = 0;
    RectI64 bounds{0, 0, 1024, 1024};
};

enum class PlayerMaterialFieldOutcome : std::uint8_t {
    Applied,
    InvalidCommand,
    WorldFailed,
    TickInProgress,
};

struct PlayerMaterialFieldResult {
    PlayerMaterialFieldOutcome outcome = PlayerMaterialFieldOutcome::InvalidCommand;
    std::uint32_t scanned_cells = 0;
    std::uint32_t observed_cells = 0;
    std::uint32_t controlled_cells = 0;
    std::uint32_t moved_cells = 0;
    std::uint32_t movement_steps = 0;
    std::uint32_t blocked_steps = 0;
    std::uint32_t storage_refusals = 0;
    std::uint64_t quantity = 0;
    double centroid_x = 0.0;
    double centroid_y = 0.0;
    bool truncated = false;
};

struct StoredMaterialCensus {
    bool complete = false;
    std::uint64_t resident_chunks = 0;
    std::uint64_t scanned_cells = 0;
    std::array<std::uint64_t, kQuantityMaterialSlots> material_cells{};
    std::array<std::uint64_t, kQuantityMaterialSlots> outside_region_cells{};
};

class PrecisionProbe;
class PhysicalStateHashOracle;

#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE
// Test builds only: count of production physical/liquid comparison hashes that
// were compared with the per-byte oracle (any difference aborts).
[[nodiscard]] std::uint64_t physical_state_hash_oracle_checks() noexcept;
#endif

class World {
    friend class PrecisionProbe;
public:
    // ACT-004 admits eight actors with at most eight rectangular parts each.
    // These are transient occupancy identities, never authoritative cell IDs.
    // Bounded response workspace: IDs stay uint16 and float32-exact. Authored
    // Workbench budgets retain 8 actors / 64 bodies unless explicitly expanded.
    static constexpr std::uint16_t kMaximumTransientBodies = 4096;

    explicit World(WorldConfig config = {});
    ~World();

    World(const World&) = delete;
    World& operator=(const World&) = delete;
    World(World&&) noexcept;
    World& operator=(World&&) noexcept;

    [[nodiscard]] const WorldConfig& config() const noexcept;
    // Exclusive owner readback after dispatch completion; no timing or fake
    // progress credit. A selected one-worker World can legitimately report0.
    [[nodiscard]] WorkerPoolDiagnostics worker_pool_diagnostics() const noexcept;

    // All audition calls require the same exclusive external-owner boundary as
    // tick/set. Pool workers do not call them and cannot race a transition.
    // A host session token is checked by the owning desktop adapter; this native
    // identity is generated by World and changes on destructive clear().
    [[nodiscard]] std::uint64_t material_audition_world_id() const noexcept {
        return material_audition_world_id_.value;
    }
    [[nodiscard]] std::uint64_t material_audition_revision() const noexcept {
        return material_audition_revision_;
    }
    [[nodiscard]] MaterialAuditionProfile material_audition_profile() const;
    [[nodiscard]] std::uint64_t material_audition_behavior_hash() const noexcept;
    [[nodiscard]] bool material_audition_changes_behavior() const noexcept {
        return material_audition_ != nullptr && material_audition_->changes_behavior();
    }
    [[nodiscard]] std::uint16_t material_audition_effective_density(Material material) const noexcept;
    [[nodiscard]] std::uint8_t material_audition_effective_viscosity(Material material) const noexcept;
    [[nodiscard]] std::uint8_t material_audition_effective_probability(std::size_t slot) const noexcept;
    [[nodiscard]] bool material_audition_probability_available(std::size_t slot) const noexcept;
    [[nodiscard]] bool material_audition_viscosity_available(Material material) const noexcept {
        const auto id = static_cast<std::size_t>(material);
        return material_audition_supports_viscosity(material) &&
               !(material == Material::Mercury && config_.physics_diagnostics.mercury_viscosity >= 0) &&
               id < inertial_materials_.size() && !inertial_materials_[id];
    }
    [[nodiscard]] MaterialAuditionResult apply_material_audition(
        std::uint64_t expected_world_id, std::uint64_t expected_revision,
        const MaterialAuditionProfile& profile) noexcept;
    [[nodiscard]] const LiquidSolverPolicy& liquid_solver_policy() const noexcept {
        return config_.liquid_solver_policy;
    }
    [[nodiscard]] SimulationBackend backend() const noexcept;
    [[nodiscard]] Material get(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] Material stored_material(std::int64_t x, std::int64_t y) const noexcept;
    // Authored looks (material_finish.hpp). Presentation only and never part of a hash.
    // set_finish refuses a look that does not belong to the stored material. The revision
    // moves when a look is set or lost, so a presenter copies only when it has changed.
    [[nodiscard]] std::uint8_t stored_finish(std::int64_t x, std::int64_t y) const noexcept;
    bool set_finish(std::int64_t x, std::int64_t y, std::uint8_t finish);
    void copy_finishes(RectI64 region, std::span<std::uint8_t> out) const;
    // The same for a caller that keeps its copy of `region`: only chunks whose looks changed
    // since its last call are written, and a few others in turn. One such caller a World;
    // false asks it for a zeroed plane first.
    [[nodiscard]] bool refresh_finishes(RectI64 region, std::span<std::uint8_t> kept, bool fresh);
    [[nodiscard]] std::uint64_t finish_revision() const noexcept {
        return finish_revision_.value.load(std::memory_order_relaxed);
    }
    struct StoredPayload {
        Material material{};
        std::uint16_t state_a{};
        std::uint8_t state_b{};
        std::int16_t temperature{};
        bool operator==(const StoredPayload&) const = default;
    };
    // Exclusive external-owner copied observation. Exactly the four stored_*
    // queries, including masked cells and ambient fallback, with one lookup.
    // Does not expose mutable Cell/thermal storage or transfer authority.
    [[nodiscard]] StoredPayload stored_payload(std::int64_t x, std::int64_t y) const noexcept;
    // Exclusive owner, between ticks. Read one bounded contiguous row of the
    // actual stored IDs and separate transient occupancy. No visual projection,
    // lazy allocation, mutation, or pointer into World storage escapes.
    // Invalid spans/faulted Worlds return false without touching output.
    [[nodiscard]] bool copy_stored_authoring_row(std::int64_t x, std::int64_t y,
        std::span<Material> materials, std::span<std::uint16_t> bodies) const noexcept;
    // Serialized external-owner query. Never called from a rule kernel: its
    // bounded read neighbourhood extends beyond the kernel write domain.
    [[nodiscard]] bool granular_support_at(std::int64_t x, std::int64_t y,
                                           bool side = false,
                                           bool include_transient_obstacles = true) const noexcept;
    enum class GranularAdmissionRefusal : std::uint8_t {
        None, Invalid, FailedWorld, NoMaskFreeWitness, SourceMasked,
        SourceNonCapable, SourceUnstable, PathMasked, PathNonCapable,
        PathUnstable, Packing, Count
    };
    struct GranularContactAdmission {
        bool admitted = false;
        std::uint8_t selected_depth = 0;
        std::int8_t witness_dx = 0, witness_dy = 0;
        std::uint32_t source_candidates = 1, geometry_mask_checks = 0;
        std::uint32_t mask_checks = 0, path_checks = 0, shared_witness_calls = 0;
        GranularAdmissionRefusal refusal_reason = GranularAdmissionRefusal::None;
    };
    // GCR-A1 side/up-only serialized-owner query. Source/force geometry stays
    // external; this copied witness carries no material or response ownership.
    [[nodiscard]] GranularContactAdmission granular_contact_admission_at(
        std::int64_t source_x, std::int64_t source_y,
        double outward_x, double outward_y) const noexcept;
    [[nodiscard]] std::uint16_t stored_state_a(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] std::uint8_t stored_state_b(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] std::uint16_t liquid_mass(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] std::int16_t temperature(std::int64_t x, std::int64_t y) const noexcept;
    // Exclusive owner readback of authoritative thermal storage, including
    // cells hidden by a transient body mask. Does not expose mutable storage.
    [[nodiscard]] std::int16_t stored_temperature(std::int64_t x, std::int64_t y) const noexcept;

    // Read-only identities from the existing opt-in ObjectShard journal. These
    // witness actual writes (including equal-payload ABA), not material custody
    // or permission to mutate. Ordinary Worlds return an unavailable witness.
    // watch_generation also fences disposal/re-attachment of a Coordinator in
    // the same World; the journal's internal incarnation alone cannot do so.
    struct StoredMutationWitness {
        std::uint64_t watch_generation{}, incarnation{}, revision{};
        [[nodiscard]] bool available() const noexcept {
            return watch_generation != 0 && incarnation != 0 && revision != 0;
        }
        bool operator==(const StoredMutationWitness&) const = default;
    };
    [[nodiscard]] StoredMutationWitness stored_mutation_frontier() const noexcept;
    [[nodiscard]] StoredMutationWitness stored_mutation_witness(
        std::int64_t x, std::int64_t y) const noexcept;

    void set(std::int64_t x, std::int64_t y, Material material);
    [[nodiscard]] bool set_cell_state(std::int64_t x, std::int64_t y, Material material,
                                      std::uint16_t state_a_value,
                                      std::uint8_t state_b_value);
    // Exclusive serialized owner, between ticks: finite World/reservoir Water
    // exchange. Only the returned quantity changes custody. Refuses foreign,
    // masked, nonresident and out-of-region cells. PF overfill is included in
    // withdrawal; discharge fills visible capacity without creating overfill.
    // pressure_flow is incoming horizontal velocity in PF's 1/1024 cell/tick
    // units. Other solvers retain their existing external-write momentum law.
    [[nodiscard]] std::uint32_t withdraw_water_quantity(std::int64_t x, std::int64_t y,
                                                        std::uint32_t budget);
    [[nodiscard]] std::uint32_t deposit_water_quantity(std::int64_t x, std::int64_t y,
        std::uint32_t budget, std::int16_t pressure_flow = 0);
    void set_temperature(std::int64_t x, std::int64_t y, std::int16_t temperature);
    void paint_disc(std::int64_t centre_x, std::int64_t centre_y, std::int32_t radius, Material material);
    void reserve_region(RectI64 region);
    void reserve_temperature_region(RectI64 region);
    // Exclusive external owner only, between ticks. Accept exactly one absent
    // storage chunk; even a resident empty chunk is protected from regeneration.
    // Validate the entire immutable material payload before allocating/writing.
    // Allocation failures throw before cell authority changes. Caller owns the
    // generator/session revision check; this material-only API is not a receipt.
    [[nodiscard]] ChunkInstallOutcome install_generated_chunk(
        ChunkCoord coord, std::span<const Material> row_major_materials);
    void set_simulation_region(std::optional<RectI64> region);
    // Experimental WaveFlow Workbench contract. Supply a nonempty list of
    // aligned source rectangles. The legacy rectangle/range views return
    // envelopes only. Query actual requested/applied core membership below.
    static constexpr std::size_t kMaxSimulationRegions = 16;
    void set_simulation_regions(std::span<const RectI64> regions);
    [[nodiscard]] bool has_simulation_regions(bool applied = false) const noexcept;
    [[nodiscard]] bool simulation_includes_cell(std::int64_t x, std::int64_t y,
                                                bool applied = false) const noexcept;
    // 0 denotes Whole (unbounded). This is coverage, not work performed.
    [[nodiscard]] std::size_t simulation_region_core_count(bool applied = false) const noexcept;
    [[nodiscard]] std::optional<RectI64> simulation_region() const noexcept;
    [[nodiscard]] std::optional<SimulationCoreRange> selected_simulation_cores() const noexcept {
        return selected_core_region_;
    }
    [[nodiscard]] std::optional<SimulationCoreRange> applied_simulation_cores() const noexcept {
        return applied_core_region_;
    }
    void set_liquid_surface_adhesion_enabled(bool enabled) noexcept;
    [[nodiscard]] bool liquid_surface_adhesion_enabled() const noexcept;
    // Wet Sand (opt-in, default off; 2026-12-05). Sand touching Water becomes
    // soaked (state_a 255): it falls on alternate ticks (sinks slowly through
    // liquid) and, while wet, slides sideways only 1 time in 16 (holds steep
    // banks). Away from Water it dries in steps while its chunk is awake.
    // Solver-agnostic: it reads neighbouring cells, whichever law moves Water.
    bool set_sand_wetting_enabled(bool enabled) noexcept;
    [[nodiscard]] bool sand_wetting_enabled() const noexcept;
    // Optional absorption mechanisms (AbsorptionMechanism bits in
    // cybersand/absorption.hpp); default none. They act only while
    // absorption itself (set_sand_wetting_enabled) is on.
    bool set_absorption_mechanisms(std::uint8_t mechanisms) noexcept;
    [[nodiscard]] std::uint8_t absorption_mechanisms() const noexcept;

    // M4 opt-in value-only composition. Both sources supply a complete, strictly
    // increasing row-major list; the two body-ID namespaces must not overlap.
    // Validation finishes before the existing mask is modified. A failed
    // installation quarantines this World rather than publishing partial contact.
    // Legacy GCR calls remain unchanged until their owner wires this transaction.
    struct TransientCompositionCell {
        std::int64_t x{}, y{};
        std::uint16_t body_id{};
    };
    enum class TransientCompositionOutcome : std::uint8_t {
        Applied, Invalid, Overlap, Capacity, Held, Quarantined
    };
    struct TransientCompositionReceipt {
        TransientCompositionOutcome outcome{TransientCompositionOutcome::Invalid};
        // A native World token prevents same-revision ABA after replacement.
        std::uint64_t world_token{}, revision{}, completed_tick{};
        std::size_t gcr_cells{}, shard_cells{};
    };
    // Lends the workers to the exclusive owner between ticks. The tasks may read
    // this World and must write nothing in it. False, with nothing run, when there
    // are no workers or a tick holds them.
    // Cells a tick a falling cell of this material may cover, and cells along a
    // surface when it levels. 0 or 1 leaves the ordinary single step. A choice of
    // this running World only: it is neither hashed nor saved, so whoever restores
    // one makes it again.
    static constexpr std::uint8_t kSwiftReach = 8;
    bool set_swift_fall(Material material, std::uint8_t fall, std::uint8_t level);
    [[nodiscard]] std::uint8_t swift_fall(Material material) const noexcept { return swift_fall_[static_cast<std::size_t>(material) % swift_fall_.size()]; }
    // How readily a whole-cell liquid finds its own level, 0 to 32: 0, the default,
    // leaves it to creep. Otherwise the highest surface of a connected body feeds its
    // lowest open side or surface, faster the greater the drop between them, so that
    // it levels, fills the other arm of a pipe and pours from a hole under pressure.
    // Water has laws of its own for this. Neither hashed nor saved.
    static constexpr std::uint8_t kHeadFlowMaximum = 32;
    bool set_head_flow(Material material, std::uint8_t readiness);
    [[nodiscard]] std::uint8_t head_flow(Material material) const noexcept { return head_flow_[static_cast<std::size_t>(material) % head_flow_.size()]; }
    [[nodiscard]] std::uint64_t head_flow_moves() const noexcept { return head_moves_; }
    // Soft growth (plants, fungi, moss, kelp) that touches nothing firm falls, looked
    // for every so many ticks. 0, the default, leaves it where it grew. A choice of
    // this running World, like the one above: neither hashed nor saved.
    bool set_growth_fall(std::uint32_t every_ticks);
    // Water that no body has moved through for this many ticks loses its waves; 0 keeps
    // them for as long as its own damping does. A setting of a running World, like the rest.
    bool set_wave_settling(std::uint32_t after_ticks);
    // Water at exact rest is left out of the solve. True solves it all the same, which
    // costs time and changes nothing: it is what the tests hold the ordinary way against.
    bool set_wave_full_solve(bool on);
    // Change the Wave law of a running World between ticks and keep everything else:
    // Water, retained motion, parcels, clock. Refused, with nothing changed and the
    // reason in `refusal`, when the new law is invalid or needs storage this World was
    // built without (turning Wave or Hybrid on or off). Every chunk is solved again.
    // Deterministic: the same change before the same tick gives the same future.
    [[nodiscard]] bool retune_wave(const WaveFlowConfig& next, std::string* refusal = nullptr);
    // What distance detail measures from: the camera's view, players, whatever matters.
    // Set between ticks; the last set stays until replaced. With none, all Water is near.
    static constexpr std::size_t kMaximumWaveInterests = 32;
    bool set_wave_interests(std::span<const RectI64> interests);
    // The law a chunk of Water is under: 0 near, 1 coarse, 2 far; -1 without Water or
    // asleep. For displays; changes nothing.
    [[nodiscard]] int wave_tier(std::int64_t x, std::int64_t y) const noexcept;
    // Owner-only, before dispatch. Per-strip clocks are off in ordinary play.
    void set_wave_task_timings(bool enabled) noexcept;
    [[nodiscard]] std::uint32_t growth_fall() const noexcept { return growth_pace_; }
    // Cells of another layer that growth in front of them holds on to: one byte a
    // cell, row by row, nonzero to hold. An empty span takes the layer away.
    bool set_growth_anchor(RectI64 region, std::span<const std::uint8_t> cells);
    [[nodiscard]] bool run_owner_tasks(std::size_t count, void* context, void (*task)(void*, std::size_t) noexcept) const;
    // The same mask, contact reset and wake set as clear followed by set, in one
    // pass, for a caller whose two lists are already sorted and disjoint. A body it
    // names still (by its place after the first shard id) covers exactly the cells it
    // covered before: they are written again but wake nothing.
    [[nodiscard]] bool compose_ordered(std::span<const TransientCompositionCell> immutable_gcr,
        std::span<const TransientCompositionCell> mutable_shards,
        std::uint16_t first_shard_body_id, std::span<const std::uint8_t> still);
    // One bit a cell for a 64x64 tile: is it hard surface?
    void hard_rows(std::int64_t x,std::int64_t y,std::array<std::uint64_t,64>& out) const;
    // For general strength: the 64 materials of an 8 by 8 block, and the weight of what is
    // loose in it. Then every block of an awake chunk, and the cells moving pieces lie on.
    [[nodiscard]] float strain_block(std::int64_t x, std::int64_t y, std::array<Material, 64>& cells) const;
    void awake_blocks(const std::function<void(std::int64_t, std::int64_t)>& each) const;
    void masked_blocks(RectI64 region, std::vector<std::uint32_t>& out, std::span<std::uint8_t> counts) const;
    // First x in [x,last] of row y holding `material`; last+1 when there is none.
    [[nodiscard]] std::int64_t next_in_row(std::int64_t x,std::int64_t last,std::int64_t y,Material material) const;
    // Materials of ascending row-major cells of `region`.
    void read_materials(std::span<const std::uint32_t> indices,RectI64 region,std::uint16_t* out,
                        std::size_t* read = nullptr, std::size_t* skipped = nullptr) const noexcept;
    [[nodiscard]] TransientCompositionReceipt compose_transient_obstacles(
        std::span<const TransientCompositionCell> immutable_gcr,
        std::span<const TransientCompositionCell> mutable_shards,
        std::uint16_t first_shard_body_id, bool ordered_by_owner = false,
        std::span<const std::uint8_t> still = {});
    // A legacy GCR or Lab clear/set invalidates even an earlier successful
    // composition receipt. Does not borrow the mask or its scratch storage.
    // Whether the mask is still cell for cell what this receipt put there, however many
    // ticks ago. It says nothing about contacts, which every tick renews.
    [[nodiscard]] bool transient_mask_stands(const TransientCompositionReceipt& receipt) const noexcept;
    [[nodiscard]] bool transient_composition_current(
        const TransientCompositionReceipt& receipt) const noexcept;

    // Composable behaviour primitives (cybersand/behaviours.hpp). Replaces the
    // whole profile set; none by default. A profiled material runs its
    // primitives instead of its rule kernel. Every ownership, bounds, Water,
    // threading and occupied-state refusal is atomic; see the canonical
    // material-behaviour-primitives contract for supported combinations.
    bool set_behaviour_profiles(const BehaviourProfile* profiles, std::size_t count) noexcept;
    [[nodiscard]] std::size_t behaviour_profile_count() const noexcept;
    [[nodiscard]] bool has_material_primitives() const noexcept {
        return config_.absorption_state_owned || sand_wetting_enabled_ ||
            absorption_mechanisms_ != 0U || behaviour_profile_count_ != 0U;
    }
    [[nodiscard]] std::uint8_t render_visual_state(Material material, std::uint16_t a, std::uint8_t b) const noexcept;

    // Dynamic rigid bodies are represented by a transient collision field,
    // separate from authoritative material storage. The field is immutable
    // during tick() and therefore safe for phased worker reads without locks.
    // Full reservation is a construction-time option for a bounded authored
    // workspace. A sweeping mask can touch each cell of its domain at most once.
    void configure_transient_obstacles(RectI64 region, bool reserve_full_occupancy = false);
    // Value-only adjunct for versioned host-owned PF voyages. Cumulative CYPS4
    // deliberately do not encode host masks. Capture is between completed
    // ticks; restore is restricted to an unexposed PF World with no mask domain.
    // Restoration installs exact custody without waking cells or invalidating
    // the restored pressure/gas state. Ordinary moving masks use set/clear.
    struct TransientObstacleCheckpoint {
        RectI64 region{};
        bool granular_wrenches = false;
        std::vector<std::pair<std::uint64_t,std::uint16_t>> occupied;
    };
    [[nodiscard]] TransientObstacleCheckpoint capture_transient_obstacles_checkpoint() const;
    void restore_transient_obstacles_checkpoint(const TransientObstacleCheckpoint& saved);
    [[nodiscard]] std::size_t transient_occupancy_capacity() const noexcept;
    void clear_transient_obstacles();
    [[nodiscard]] bool set_transient_obstacle(std::int64_t x, std::int64_t y,
                                               std::uint16_t body_id);
    [[nodiscard]] std::uint16_t transient_obstacle_at(std::int64_t x,
                                                       std::int64_t y) const noexcept;
    [[nodiscard]] bool relocate_stored_cell(std::int64_t from_x, std::int64_t from_y,
                                            std::int64_t to_x, std::int64_t to_y);
    // Exclusive external owner, between ticks. The caller fences input leases
    // and reset identity. Fixed scratch, resident destinations and preallocated
    // thermal fields keep this operation free of World-owned allocations.
    [[nodiscard]] PlayerMaterialFieldResult apply_player_material_field(
        const PlayerMaterialFieldCommand& command);
    [[nodiscard]] std::uint64_t transient_contact_count(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_contact_impulse_x(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_contact_impulse_y(std::uint16_t body_id) const noexcept;
    // Water's partition of the legacy direction/density contact heuristic.
    // This is not measured fluid momentum. Consumers may replace this force
    // without changing material motion, counts, or other material responses.
    [[nodiscard]] std::int64_t transient_water_contact_impulse_x(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_water_contact_impulse_y(std::uint16_t body_id) const noexcept;
    // BW-001: momentum (quantity * q256 velocity) parcels delivered to a body
    // since the last contact-observation reset. Serialized owner reads only.
    [[nodiscard]] std::int64_t transient_ballistic_impulse_x(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_ballistic_impulse_y(std::uint16_t body_id) const noexcept;
    // GCR-001 value-only moving-grain wrench. Moments use doubled world cell
    // centres and integer density weights; the consumer translates to its COM.
    void enable_transient_granular_wrenches(bool enabled) noexcept;
    void clear_transient_contact_observations() noexcept;
    [[nodiscard]] std::int64_t transient_granular_impulse_x(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_granular_impulse_y(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_granular_moment2(std::uint16_t body_id) const noexcept;
    [[nodiscard]] bool transient_granular_wrench_refused(std::uint16_t body_id) const noexcept;
    // GCR-SEL-001 optional, exact preceding-tick cellular transport witness.
    // Enable/disable only on the serialized healthy owner before its first tick.
    void enable_granular_arrival_witness(bool enabled);
    [[nodiscard]] std::size_t granular_arrival_storage_bytes() const noexcept;
    [[nodiscard]] std::int64_t transient_arrival_impulse_x(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_arrival_impulse_y(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::int64_t transient_arrival_moment2(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::uint64_t transient_arrival_count(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::uint64_t transient_arrival_missing(std::uint16_t body_id) const noexcept;
    [[nodiscard]] std::uint64_t transient_arrival_misaligned(std::uint16_t body_id) const noexcept;
    [[nodiscard]] bool queue_explosion(std::int64_t x, std::int64_t y,
                                       std::int32_t radius,
                                       std::uint8_t collapse_strength = 255);
    void clear();

    [[nodiscard]] TickStats tick();
    // tick_index identifies attempts; only completed_tick_index is successful.
    // A thrown tick quarantines this World until clear() or replacement. No
    // rollback, in-place retry, or replay of pending/partially applied events.
    [[nodiscard]] bool has_failed() const noexcept;
    // Exclusive-owner diagnostic only, not a concurrent synchronization probe.
    [[nodiscard]] bool is_tick_in_progress() const noexcept { return tick_in_progress_; }
    void quarantine_external_coupling() noexcept;
    [[nodiscard]] std::uint64_t completed_tick_index() const noexcept;
    [[nodiscard]] std::uint64_t tick_index() const noexcept;
    [[nodiscard]] std::size_t chunk_count() const noexcept;
    [[nodiscard]] std::size_t active_chunk_count() const noexcept;
    [[nodiscard]] std::size_t resident_cell_bytes() const noexcept;
    // Owned allocation estimate for the admitted Current/FreeMass residency
    // domain. Includes vector capacities, scheduling scratch and empty body
    // coupling; excludes allocator metadata and operating-system thread stacks.
    // Pressure/Wave/discovery extensions are deliberately outside this metric.
    [[nodiscard]] std::size_t current_resident_storage_bytes() const noexcept;
    // Reservation for bounded Current area growth. This is cache admission
    // accounting, not a guarantee on allocator/OS process-memory overhead.
    [[nodiscard]] std::size_t current_resident_reservation_bytes() const noexcept;
    [[nodiscard]] std::uint64_t state_hash() const noexcept;
    [[nodiscard]] std::uint64_t content_hash() const noexcept;
    [[nodiscard]] std::uint64_t hard_surface_revision() const noexcept;
    // Serialized owner query; nullptr when disabled. Never retain across reset.
    [[nodiscard]] const PhysicsTotals* physics_diagnostics() const noexcept;
    // Stops the event counts of a World that has them, or lets them go on. They cost a table
    // entry for every visit of every loose cell; what they said stays readable.
    void count_physics(bool on) noexcept { physics_counting_ = on; }

    // Opt-in Stage-3 read-only observations. These never authorize simulation
    // skipping and expose immutable values rather than live World storage.
    [[nodiscard]] bool settled_discovery_enabled() const noexcept;
    [[nodiscard]] std::uint64_t settled_discovery_incarnation() const noexcept;
    [[nodiscard]] std::size_t settled_discovery_tile_count() const noexcept;
    [[nodiscard]] std::size_t settled_discovery_pending() const noexcept;
    [[nodiscard]] std::optional<soliding::WorldDiscoveryTileSnapshot>
        settled_discovery_tile(std::size_t index) const noexcept;
    [[nodiscard]] soliding::WorldDiscoveryMetrics settled_discovery_producer_metrics() const noexcept;
    [[nodiscard]] soliding::DiscoveryMetrics settled_discovery_journal_metrics() const noexcept;
    [[nodiscard]] soliding::DiscoveryCoverageState settled_discovery_coverage_state(
        std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] soliding::DiscoveryHalt settled_discovery_halted() const noexcept;
    [[nodiscard]] bool settled_discovery_capacity_blocked() const noexcept;
    [[nodiscard]] std::size_t settled_discovery_storage_bytes() const noexcept;
    std::size_t advance_settled_discovery(std::size_t budget);
    std::size_t advance_settled_regions(std::size_t budget) noexcept;
    [[nodiscard]] std::size_t settled_region_count() const noexcept;
    [[nodiscard]] std::optional<soliding::SettledRegionSnapshot>
        settled_region(std::size_t slot) const noexcept;
    [[nodiscard]] soliding::SettledRegionMetrics settled_region_metrics() const noexcept;
    [[nodiscard]] soliding::RegionRefusal settled_region_refusal() const noexcept;
    [[nodiscard]] std::size_t settled_region_storage_bytes() const noexcept;

    // LCB-001 pressure_flow_v1/reference (#200), active only when the applied
    // liquid policy assigns Water to it. Serialized owner queries between ticks.
    [[nodiscard]] bool pressure_flow_enabled() const noexcept;
    [[nodiscard]] PressureFlowParameters pressure_flow_parameters() const noexcept;
    // Starting-setup reconstruction only, between healthy exclusive owners.
    // The destination is an unexposed, fresh prepared World with the final
    // cell tuples and new hull masks installed. No solver may call this in tick().
    struct WorkbenchLiquidTransfer {
        std::uint64_t preserved_overfill = 0, discarded_overfill = 0;
        std::uint64_t preserved_gas = 0, discarded_gas = 0, discarded_pressure_flow_cells = 0;
        std::uint64_t preserved_inertial_cells = 0, discarded_inertial_cells = 0;
        std::array<std::uint64_t,kQuantityMaterialSlots> preserved_halo_materials{}, clipped_materials{};
        std::uint64_t preserved_halo_visible_water = 0, clipped_visible_water = 0;
        std::uint64_t clipped_water_overfill = 0, clipped_gas_amount = 0, clipped_gas_labels = 0;
        std::uint64_t clipped_pressure_flow_cells = 0, clipped_inertial_cells = 0, clipped_thermal_cells = 0;
        std::uint64_t halo_normalization_produced = 0, halo_normalization_consumed = 0;
        // BW-001: in-flight parcel Water carried into (or refused by) the new owner.
        std::uint64_t preserved_in_flight_water = 0, discarded_in_flight_water = 0;
    };
    WorkbenchLiquidTransfer inherit_workbench_liquid_state(const World& source, RectI64 canvas,
        bool allow_conversion, bool normalize_water);
    [[nodiscard]] PressureCellState pressure_cell(std::int64_t x, std::int64_t y) const noexcept;
    // Copied existing downward carrier speed, in sixteenths of a cell per tick.
    [[nodiscard]] std::uint8_t pressure_bulk_fall_speed(std::int64_t x, std::int64_t y) const noexcept;
    // Copies the last pre-kernel derived head slot without preparing/allocating.
    // May be stale after transport/writes or unprepared after restore; no
    // freshness, authority or optimization-skip permission is implied.
    [[nodiscard]] PressureHeadSnapshot prepared_pressure_head(std::int64_t x, std::int64_t y) const noexcept;
    // Copies the actual resident chunk roster for head observations. Returns
    // the required count (zero without pressure); a short span is untouched.
    // Unordered copied coordinates may be sorted by the caller. No allocation,
    // preparation, storage exposure or freshness/skip authority is implied.
    [[nodiscard]] std::size_t copy_pressure_head_chunk_coordinates(std::span<ChunkCoord> output) const noexcept;
    [[nodiscard]] std::vector<GasCompartmentSnapshot> gas_compartments() const;
    [[nodiscard]] std::vector<GasHistoryRecord> gas_history() const;
    [[nodiscard]] GasLedger gas_ledger() const noexcept;
    [[nodiscard]] std::uint64_t gas_topology_revision() const noexcept;
    [[nodiscard]] std::uint32_t gas_next_id() const noexcept;
    [[nodiscard]] PressureFlowLedger pressure_flow_ledger() const noexcept;
    [[nodiscard]] QuantityLedgerSnapshot quantity_ledger() const;
    // Explicit serialized-owner diagnostic, independent of the quantity
    // ledger and viewport projection. Refuses before scanning if the complete
    // resident authority exceeds maximum_cells. No state mutation/allocation.
    [[nodiscard]] StoredMaterialCensus material_census(RectI64 region, std::size_t maximum_cells) const;
    [[nodiscard]] PressureFlowDiagnostics pressure_flow_diagnostics() const noexcept;
    // WAVE-MT-001 wave_flow_v1: whether this World runs it, and cumulative
    // diagnostic work/timing counters (all zero when disabled).
    [[nodiscard]] bool wave_flow_enabled() const noexcept;
    [[nodiscard]] WaveFlowDiagnostics wave_flow_diagnostics() const noexcept;
    // Copied retained right-face flux, in 1/4096 mass units per substep.
    // Includes frozen/excluded faces; zero when the solver/chunk is absent.
    [[nodiscard]] std::int32_t wave_flow_flux(std::int64_t x, std::int64_t y) const noexcept;
    // Exclusive owner, between ticks. Rect cells name their right-hand faces.
    // Only resident, selected, unmasked Water-to-Water faces accept an impulse;
    // skipped faces remain unchanged and are counted. No allocation or mass edit.
    [[nodiscard]] WaveFlowImpulseResult impart_wave_flow(RectI64 faces, std::int32_t delta_flux);
    // Opt-in W-CY owns only Water motion/quantity; material identity and hooks
    // remain Water. No sidecar is needed for its indivisible full-cell state.
    [[nodiscard]] bool water_cellular_yield_enabled() const noexcept { return water_cellular_yield_; }
    [[nodiscard]] bool whole_cell_water_enabled() const noexcept {
        return water_cellular_yield_ || inertial_family(Material::Water);
    }
    [[nodiscard]] WaterCellularYieldParameters water_cellular_yield_parameters() const noexcept {
        return water_cellular_yield_parameters_;
    }
    // Authoritative Water quantity (visible state_a plus pressure overfill) of
    // stored cells, including cells under a transient body mask.
    [[nodiscard]] std::uint64_t water_quantity(RectI64 region) const;
    [[nodiscard]] bool inertial_enabled() const noexcept { return inertial_enabled_; }
    [[nodiscard]] bool inertial_family(Material material) const noexcept;
    [[nodiscard]] InertialParameters inertial_parameters() const noexcept { return inertial_parameters_; }
    [[nodiscard]] InertialCellState inertial_cell(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] InertialLedger inertial_ledger() const noexcept;
    [[nodiscard]] InertialStorageUsage inertial_storage_usage() const noexcept;
    // Serialized diagnostic owner only; true no-op seeds retain all witnesses.
    // BW-001 ballistic_water_v1. Serialized external owner, between ticks.
    // launch moves the exact Water quantity of one source cell (at most
    // maximum_quantity; whole-cell families take the whole cell) into one
    // parcel spawned at an unmasked Empty/gas cell, in q256 units. A masked
    // source is admitted (the body overlap is the usual reason to launch).
    // inject creates a parcel from a booked ExternalEdit source. Refusals are
    // explicit outcomes and never mutate authority.
    [[nodiscard]] bool ballistic_water_enabled() const noexcept { return config_.ballistic_water.enabled; }
    [[nodiscard]] BallisticLaunchResult launch_ballistic_water(std::int64_t source_x, std::int64_t source_y,
        std::int64_t spawn_x_q, std::int64_t spawn_y_q, std::int32_t vx_q, std::int32_t vy_q,
        std::uint16_t source_body = 0, std::uint32_t maximum_quantity = 0xFFFF'FFFFU);
    [[nodiscard]] BallisticLaunchResult inject_ballistic_water(std::int64_t spawn_x_q, std::int64_t spawn_y_q,
        std::int32_t vx_q, std::int32_t vy_q, std::uint32_t quantity);
    [[nodiscard]] std::size_t ballistic_parcel_count() const noexcept { return ballistic_parcels_.size(); }
    // Copies at most output.size() live parcels in slot order; returns the live count.
    [[nodiscard]] std::size_t copy_ballistic_parcels(std::span<BallisticParcel> output) const noexcept;
    [[nodiscard]] BallisticWaterSnapshot ballistic_water_snapshot() const noexcept;
    // IN-B1: add a bounded external velocity impulse to an IN carrier (booked
    // as external). Upward components require the signed law; refused otherwise.
    [[nodiscard]] bool impart_inertial_velocity(std::int64_t x, std::int64_t y, std::int32_t dvx, std::int32_t dvy);
    [[nodiscard]] bool diagnostic_set_inertial_cell(std::int64_t x,std::int64_t y,
        std::int16_t vx,std::int16_t vy,std::int8_t ax,std::int8_t ay);

    // Versioned complete physical-state hash (LCB-001). Covers every
    // future-affecting value: cells, epochs, temperatures, activity/deadlines,
    // pending events, policies, pressure sidecars and the gas table. Independent
    // of whether all-Empty, inactive chunks are allocated. content_hash() and
    // state_hash() keep their historical definitions.
    // Legacy non-IN stream. IN instances report and emit version3.
    static constexpr std::uint32_t kPhysicalStateHashVersion = 2;
    // BW-001 ballistic Worlds report and emit version4 (IN or not).
    [[nodiscard]] std::uint32_t physical_state_hash_version() const noexcept {
        return has_material_primitives() ? 8U
             : material_audition_changes_behavior() ? 7U
             : config_.wave_flow.enabled ? 6U
             : config_.pressure_gas_compartment_capacity == PressureFlowParameters::kAdmittedCompartmentCapacity ? 5U
             : config_.ballistic_water.enabled || inertial_parameters_.signed_vertical ? 4U
             : inertial_enabled_ ? 3U : 2U;
    }
    // Exact FNV-1a with zero bytes batched (WB800-06A): the digest equals the
    // original serial per-byte evaluation of the same stream.
    [[nodiscard]] std::uint64_t physical_state_hash() const;

    // Explicit diagnostic domains. Same-tick equivalence normalizes only the
    // pressure implementation variant. Quiescent content additionally excludes
    // clocks, cell epochs, activity aging and cumulative accounting counters;
    // it retains pending events/deadlines, construction bindings and authority,
    // including actual IN parameters, velocity and subcell accumulators.
    // A constant quiescent hash does not establish future rest or justify skips.
    [[nodiscard]] std::uint64_t liquid_comparison_hash(LiquidStateProjection projection) const;
    [[nodiscard]] PressureOptimizationSnapshot pressure_optimization_snapshot() const;
    [[nodiscard]] std::optional<std::array<std::uint8_t,32>> pressure_optimization_identity() const noexcept;

    // Candidate-capable tick-boundary persistence (CYPS2, or IN-only CYPS3): exact
    // continuation of every physical value above. Transient body masks are
    // host-owned and not saved. restore validates everything before returning
    // a new World and throws std::invalid_argument for unknown, corrupt or
    // incompatible payloads; the caller's live World is never touched.
    static constexpr std::uint32_t kPhysicalStateFormatVersion = 2;
    [[nodiscard]] std::uint32_t physical_state_format_version() const noexcept {
        // Zero explicitly means that exact physical continuation is unsupported.
        // The #1015 hybrid Wave candidate keeps per-cell fall velocity that
        // CYPS6 cannot represent: its continuation is explicitly unsupported.
        return has_material_primitives() || material_audition_changes_behavior() ||
               (config_.wave_flow.enabled && config_.wave_flow.hybrid.enabled != 0) ? 0U
             : config_.wave_flow.enabled ? 6U
             : config_.pressure_gas_compartment_capacity == PressureFlowParameters::kAdmittedCompartmentCapacity ? 5U
             : config_.ballistic_water.enabled || inertial_parameters_.signed_vertical ? 4U
             : inertial_enabled_ ? 3U : 2U;
    }
    [[nodiscard]] std::vector<std::uint8_t> save_physical_state() const;
    // Legacy non-Wave streams may reconstruct cold external-body observers
    // before adopting the saved clock. Wave6 retains its serialized witnesses.
    [[nodiscard]] static std::unique_ptr<World> restore_physical_state(
        const WorldConfig& execution, std::span<const std::uint8_t> bytes,
        bool transient_granular_arrivals = false);

    [[nodiscard]] std::size_t dirty_chunk_count() const noexcept;
    [[nodiscard]] std::vector<DirtyChunk> take_dirty_chunks();
    // Serialized collider owner only. This consumes a separate hard-surface
    // invalidation stream and never acknowledges or mutates render dirtiness.
    // Normal 128x128 storage chunks map exactly to four 64x64 collider tiles.
    [[nodiscard]] HardSurfaceInvalidation take_hard_surface_invalidation();
    // A two-channel render snapshot cannot describe wide identities. Query once
    // per publication, before retiring any dirty regions.
    [[nodiscard]] bool needs_wide_snapshot() const noexcept;
    void copy_render_cells(RectI64 region, std::span<std::uint8_t> destination,
                           std::size_t stride_bytes, bool wide = false) const;
    // Legacy R8 occupancy. The reserved byte 10 marks a nonempty wide ID,
    // never a material. Use stored_material or a wide snapshot for identity.
    // Fractional Water uses stable render-only coverage dithering.
    static constexpr std::uint8_t legacy_occupancy(Material material) noexcept {
        static_assert(!valid_material(10U));
        return static_cast<std::uint16_t>(material) > 255U ? 10U : static_cast<std::uint8_t>(material);
    }
    void copy_material_cells(RectI64 region, std::span<std::uint8_t> destination,
                             std::size_t stride_bytes) const;
    void copy_rgba(RectI64 region, std::span<std::uint8_t> destination, std::size_t stride_bytes) const;
    // One bit per cell (bit x % 64 of word x / 64 in each row), set where the
    // stored material is a hard surface (MaterialRules::is_hard_surface).
    // region.width must be a positive multiple of 64; non-resident cells are
    // Empty. This mask uses full IDs, independent of the R8 occupancy marker.
    // Display dithering and parcel overlays only exchange Water and Empty. The
    // last included coordinate must be representable (the exclusive end need
    // not be); host-unrepresentable or undersized requests throw before any
    // destination word is written.
    void copy_hard_surface_bits(RectI64 region, std::span<std::uint64_t> destination) const;
    // Exact stored lanes, row-major, as stored_material/stored_state_a/
    // stored_state_b/stored_temperature return them cell by cell (non-resident
    // cells read Empty with zero state at ambient temperature), but with one
    // chunk lookup per row run. Construction-time capture only. Negative,
    // coordinate-overflowing, host-unrepresentable or undersized requests
    // throw before any destination cell is written.
    struct StoredCellValue {
        Material material = Material::Empty;
        std::uint16_t state_a = 0;
        std::uint8_t state_b = 0;
        std::int16_t temperature = 0;
    };
    void copy_stored_cells(RectI64 region, std::span<StoredCellValue> destination) const;

private:
    // Writes the canonical physical-state byte stream into Sink (see
    // world_pressure.inc). Production uses the exact zero-run accumulator.
    template <class Sink>
    [[nodiscard]] std::uint64_t physical_state_hash_impl(
        Sink hash, std::optional<LiquidStateProjection> projection) const;
    // Regression oracle only: the same stream evaluated by the original serial
    // per-byte FNV-1a. Never a production decision input.
    [[nodiscard]] std::uint64_t physical_state_hash_oracle(
        std::optional<LiquidStateProjection> projection) const;
    friend class PhysicalStateHashOracle;
    friend class PreparedWorldBuilder;
    friend class RenderSnapshotExchange;
    friend class object_shard::Coordinator;
    // Borrowed only by the owner during a read-only displacement plan. Never
    // retained across a World write, exposed to a worker, or published.
    struct MaterialBlock {
        const detail::PrecisionStorage* cells{};
        std::int64_t x{}, y{};
        std::uint32_t side{};
    };
    [[nodiscard]] MaterialBlock stored_block(std::int64_t x, std::int64_t y) const noexcept;
    // Owner-only work ledger. Cell-level old/new comparisons run only in diagnostic captures.
    bool trace_shard_wakes_{};
    std::uint64_t wake_cover_{}, wake_overlap_{}, wake_unchanged_{}, wake_sweep_{}, wake_contact_{};
    std::uint64_t swift_ns_{}, head_flow_ns_{}, growth_ns_{};

    // Optional standalone ObjectShard Lab witness. Disabled in ordinary Worlds.
    // It observes committed serial writes and owner-merged worker effects only;
    // it never grants a worker transfer or Godot authority.
    std::unique_ptr<object_shard::MutationJournal> object_shard_mutations_;
    std::uint64_t object_shard_mutation_watch_generation_{};
    void enable_object_shard_mutation_watch(RectI64 bounds);

    struct Chunk;
    struct PressureChunk;
    struct WaveChunk;
    struct WaveHalf;
    struct WaveStep;
    struct WaveState;
    struct PressureState;
    struct PressureCache;
    struct Address;
    struct KernelReadCursor;
    struct BotanicalEvaluation;
    struct JobEffects;
    struct ParallelState;
    struct TransientObstacleState;
    void wave_press_body(std::uint16_t body, int dx, int dy, std::int64_t x, std::int64_t y,
                         std::int32_t cell_mass) noexcept;
    struct ExplosionCommand {
        std::int64_t x = 0;
        std::int64_t y = 0;
        std::int32_t radius = 0;
        std::uint8_t collapse_strength = 0;
    };

    WorldConfig config_;
    std::unique_ptr<MaterialAuditionState> material_audition_;
    MaterialAuditionWorldToken material_audition_world_id_;
    std::uint64_t material_audition_revision_ = 0;
    [[nodiscard]] bool material_audition_can_density_exchange(
        Material source, Material target, std::int64_t vertical_delta) const noexcept;
    [[nodiscard]] std::optional<PairReactionResult> material_audition_pair_reaction(
        Material source, Material target, std::uint8_t probability_roll) const noexcept;
    bool water_cellular_yield_ = false;
    WaterCellularYieldParameters water_cellular_yield_parameters_{};
    bool flow_mixing_enabled_ = false;
    bool flow_carrying_enabled_ = false;
    std::unordered_map<ChunkCoord, std::unique_ptr<Chunk>, ChunkCoordHash> chunks_;
    // Owner-only traversal cache in exactly chunks_' iteration order. Membership
    // and rehash changes invalidate it; capacity is admitted with chunk storage,
    // so rebuilding the view at a tick boundary does not allocate.
    std::vector<std::pair<ChunkCoord, Chunk*>> resident_order_;
    bool resident_order_stale_ = true;
    void reserve_resident_order(std::size_t required);
    void refresh_resident_order();
    // Dense, authoritative mirror of chunks_ inside one reserved coordinate
    // window (owner-maintained; read-only during jobs). Coordinates outside it
    // use the hash map. Pointers are stable: chunks are only inserted or
    // cleared all together.
    std::vector<Chunk*> chunk_directory_;
    std::int64_t chunk_directory_x_ = 0, chunk_directory_y_ = 0;
    std::int64_t chunk_directory_width_ = 0, chunk_directory_height_ = 0;
    void cover_chunk_directory(ChunkCoord first, ChunkCoord last);
    // log2(chunk_size) for power-of-two chunk sizes, else -1 (exact division).
    std::int32_t chunk_shift_ = -1;
    std::vector<ChunkCoord> active_chunk_scratch_;
    std::vector<SchedulingCoreCoord> active_core_scratch_;
    std::vector<ExplosionCommand> pending_explosions_;
    SchedulerGeometry scheduler_geometry_;
    std::unique_ptr<ParallelState> parallel_;
    std::unique_ptr<TransientObstacleState> transient_obstacles_;
    std::unique_ptr<PhysicsTotals> physics_totals_;
    bool physics_counting_ = true;
    std::unique_ptr<soliding::SettledWorldDiscoveryCoordinator> settled_discovery_;
    std::unique_ptr<PressureState> pressure_;
    std::unique_ptr<WaveState> wave_;
    struct PressureBulkState;
    std::unique_ptr<PressureBulkState> pressure_bulk_;
    void reserve_pressure_bulk();
    void advance_pressure_bulk(TickStats& stats);
    // B2: whether (x, y) was Water in a falling run at the last bulk pass
    // (Ballistic Water passes through falling streams instead of landing).
    [[nodiscard]] bool pressure_bulk_falling(std::int64_t x, std::int64_t y) const noexcept;
    void validate_wave_flow_config() const;
    void advance_wave_flow(TickStats& stats);
    [[nodiscard]] bool rest_wave_columns();
    void choose_wave_tiers();
    void list_body_columns();
    [[nodiscard]] std::uint64_t wave_crumb_limit() const noexcept;
    void drop_wave_crumbs();
    void mark_water_moved(Chunk& chunk, std::int32_t local_x, std::int32_t local_y);
    void advance_floating_oil();
    void wave_column_task(std::size_t task_index, const WaveStep& step) noexcept;
    template <bool WithEmptyDerived>
    void wave_column_task_impl(std::size_t task_index, const WaveStep& step) noexcept;
    void wave_flux_task(std::size_t task_index, const WaveStep& step) noexcept;
    void wave_apply_task(std::size_t task_index, const WaveStep& step) noexcept;
    void wave_reconcile_task(std::size_t task_index, const WaveStep& step) noexcept;
    // DISCHARGE-005: whether the open run beyond a pour's receiver ends within
    // `hybrid.slot` cells (a drain rather than a brink over open air).
    [[nodiscard]] bool wave_hybrid_slot_confined(const Chunk& receiver, std::int32_t x, std::int32_t ly,
                                                 bool rightward) const noexcept;
    void wave_apply_hybrid_row(Chunk& chunk, std::uint8_t half_index, std::int32_t ly, std::int32_t begin_x,
                               std::int32_t end_x, std::int64_t origin_x, std::int64_t y, std::uint32_t round,
                               std::int64_t* through) noexcept;
    void wake_wave_cell(Chunk& chunk, std::int32_t local_x, std::int32_t local_y) noexcept;
    void wake_wave_chunk(Chunk& chunk) noexcept;
    void wake_wave_chunk_for_body(Chunk& chunk) noexcept;
    void reset_wave_cell(std::int64_t x, std::int64_t y) noexcept;
    void apply_wave_population(std::int64_t delta);
    void apply_pressure_bulk_quantity(std::int64_t population, std::int64_t visible_to_overfill);
    void hash_wave_state(std::uint64_t& hash) const;
    template <class Sink> void hash_wave_options(Sink& hash) const;
    void wave_write_mass(Chunk& chunk, std::size_t at, std::int32_t before, std::int32_t after,
                         WaveHalf& half) noexcept;
    bool inertial_enabled_ = false;
    bool granular_arrival_enabled_ = false;
    std::size_t granular_arrival_storage_bytes_ = 0;
    std::array<bool,kMaterialDefinitions.size()> inertial_materials_{};
    InertialLedger inertial_ledger_{};
    InertialParameters inertial_parameters_{};
    QuantityLedgerSnapshot quantity_{};
    std::vector<BallisticParcel> ballistic_parcels_;
    BallisticLedger ballistic_ledger_{};
    std::uint64_t ballistic_advance_nanoseconds_ = 0; // diagnostic only
    // Keep the bounded per-body ballistic impulse lanes on the World-owned heap.
    // Increasing transient identities to 4096 must not increase every stack-local
    // World by two 4097-element arrays (including Worlds with ballistic disabled).
    std::vector<std::int64_t> ballistic_body_px_ =
        std::vector<std::int64_t>(kMaximumTransientBodies + 1U, 0);
    std::vector<std::int64_t> ballistic_body_py_ =
        std::vector<std::int64_t>(kMaximumTransientBodies + 1U, 0);
    enum class BallisticCell : std::uint8_t { Free, Water, Solid, Body, Outside };
    void validate_ballistic_config() const;
    void validate_ballistic_ledger() const;
    void reset_ballistic_water() noexcept;
    void reset_ballistic_body_impulses() noexcept;
    void advance_ballistic_water();
    [[nodiscard]] bool step_ballistic_parcel(BallisticParcel& parcel);
    [[nodiscard]] bool deposit_ballistic_parcel(BallisticParcel& parcel, std::int64_t cx, std::int64_t cy,
                                                const std::pair<std::int64_t, std::int64_t>* merge);
    void write_transferred_water(std::int64_t x, std::int64_t y, std::uint16_t visible);
    [[nodiscard]] BallisticCell classify_ballistic_cell(std::int64_t x, std::int64_t y,
        const BallisticParcel& parcel, std::uint16_t& body) const noexcept;
    [[nodiscard]] BallisticLaunchResult admit_ballistic_spawn(std::int64_t spawn_x, std::int64_t spawn_y,
        std::int32_t vx, std::int32_t vy, bool internal = false) const noexcept;
    [[nodiscard]] BallisticLaunchResult launch_ballistic_water_internal(std::int64_t source_x, std::int64_t source_y,
        std::int64_t spawn_x, std::int64_t spawn_y, std::int32_t vx, std::int32_t vy,
        std::uint16_t source_body, std::uint32_t maximum_quantity, bool internal);
    void release_water_faces();
    std::vector<ChunkCoord> ballistic_face_chunks_;
    // Face-release pre-pass: per listed chunk, one bit per activity block that
    // holds any Water (pooled; reserved with face release when blocks <= 64).
    std::vector<std::uint64_t> ballistic_face_water_;
    void overlay_ballistic_render(RectI64 region, std::span<std::uint8_t> destination,
                                  std::size_t stride_bytes, std::size_t bytes_per_cell) const noexcept;
    // Extends only the render dirty rectangle (no activity, wake or pressure input).
    void mark_ballistic_render_dirty(std::int64_t x, std::int64_t y) noexcept;
    void record_physics(PhysicsEvent kind, Material source, Material target,
                        std::int64_t dx, std::int64_t dy, JobEffects* effects,
                        std::uint64_t count = 1) noexcept;
    using CoreRange = SimulationCoreRange;
    [[nodiscard]] CoreRange block_core_range(ChunkCoord coord, std::size_t index) const noexcept;
    [[nodiscard]] static CoreRange clip_core_range(CoreRange block, std::optional<CoreRange> region) noexcept;
    // Two 128x128-core maps allocated together on first disjoint request.
    // Empty maps delegate to the legacy bounded/unbounded range fast path.
    struct CoreMask {
        std::array<std::uint64_t, 256> words{};
        std::size_t count = 0;
        [[nodiscard]] bool contains(std::int64_t x, std::int64_t y) const noexcept {
            if (x < 0 || y < 0 || x >= 128 || y >= 128) return false;
            const auto i = static_cast<std::size_t>(y * 128 + x);
            return (words[i / 64] & (std::uint64_t{1} << (i % 64))) != 0;
        }
    };
    struct InterestMasks { CoreMask selected, applied; };
    std::unique_ptr<InterestMasks> interest_masks_;
    [[nodiscard]] bool selected_core(SchedulingCoreCoord core) const noexcept;
    [[nodiscard]] CoreRange clip_activity_block(CoreRange block, bool applied = false) const noexcept;
    std::optional<RectI64> simulation_region_;
    // Requested coverage is latched immediately; applied coverage changes only
    // at tick entry. Null means unbounded. Comparison uses whole selected cores.
    std::optional<CoreRange> selected_core_region_;
    std::optional<CoreRange> applied_core_region_;
    bool liquid_surface_adhesion_enabled_ = true;
    bool sand_wetting_enabled_ = false;
    std::uint8_t absorption_mechanisms_ = 0U;
    std::uint64_t tick_index_ = 0;
    // Heap-owned (allocated by set_behaviour_profiles, never during a tick):
    // inline storage pushed World past its 64 KiB stack-footprint budget.
    std::shared_ptr<const std::vector<BehaviourProfile>> behaviour_profiles_;
    std::size_t behaviour_profile_count_ = 0;
    std::array<std::uint8_t, kMaterialCapacity> behaviour_slots_ = [] {
        std::array<std::uint8_t, kMaterialCapacity> slots{};
        slots.fill(kNoBehaviour);
        return slots;
    }();
    std::uint64_t completed_tick_index_ = 0;
    std::uint8_t update_epoch_ = 0;
    bool tick_in_progress_ = false;
    // PF bulk (B2) face launch in progress: the resting face cell itself is the
    // spawn cell (it empties as it launches). Set only by advance_pressure_bulk.
    bool bulk_face_spawn_ = false;
    bool tick_failed_ = false;
    std::uint64_t tick_chunk_allocations_ = 0;
    std::uint64_t tick_temperature_field_allocations_ = 0;
    std::uint64_t hard_surface_revision_ = 0;
    // Workers may drop a look when they convert its cell; only the count is shared.
    struct FinishRevision {
        std::atomic<std::uint64_t> value{0};
        FinishRevision() = default;
        FinishRevision(FinishRevision&& other) noexcept : value(other.value.load()) {}
        FinishRevision& operator=(FinishRevision&& other) noexcept { value.store(other.value.load()); return *this; }
        void bump() noexcept { value.fetch_add(1U, std::memory_order_relaxed); }
    } finish_revision_;
    bool finishes_kept_ = false; // Somebody keeps a copy; see refresh_finishes.
    std::size_t finishes_turn_ = 0;
    bool clear_finish(Chunk& chunk, const Address& target) noexcept;
    // True for construction/destructive reset and as a conservative recovery
    // when storage geometry cannot be represented by aligned 64x64 tile bits.
    bool hard_surface_full_refresh_required_ = true;

#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    bool botanical_cache_ever_populated_ = false;
    bool botanical_serial_cache_requested_ = false;
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    std::uint64_t botanical_serial_cache_hits_ = 0, botanical_serial_cache_certifications_ = 0;
    std::uint64_t botanical_cache_invalidated_slots_ = 0;
#endif
    void invalidate_botanical_noops(std::int64_t min_x, std::int64_t min_y,
                                    std::int64_t max_x, std::int64_t max_y) noexcept;
    [[nodiscard]] bool botanical_cache_clean(const Address& source, const JobEffects* effects) const noexcept;
    [[nodiscard]] bool botanical_cacheable(const KernelReadCursor& cursor, Material material) const noexcept;
#endif

    // Hot cell-lookup path (PF renaissance O2): defined inline in world.cpp,
    // the only translation unit that uses them. The directory miss path and
    // the public stored_material/transient_obstacle_at stay out of line.
    [[nodiscard]] Address address(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] Chunk* find_chunk(ChunkCoord coord) noexcept;
    [[nodiscard]] const Chunk* find_chunk(ChunkCoord coord) const noexcept;
    [[nodiscard]] const Chunk* find_chunk_outside_directory(ChunkCoord coord) const noexcept;
    [[nodiscard]] Material material_at(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] std::uint16_t obstacle_at(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] Chunk& ensure_chunk(ChunkCoord coord);
    void ensure_temperature_field(Chunk& chunk);
    void apply_pending_explosions(TickStats& stats);
    void wake_cell_neighborhood(std::int64_t x, std::int64_t y,
                                bool reconcile_discovery = true);
    void keep_cell_active(std::int64_t x, std::int64_t y, JobEffects* effects) noexcept;
    struct SwiftStep { std::int64_t x = 0, y = 0; Material material{}; std::int8_t along = 0; };
    static constexpr std::size_t kSwiftStepsPerJob = 1024;
    std::array<std::uint8_t, kMaterialCapacity> swift_fall_{}, swift_level_{};
    std::vector<SwiftStep> swift_serial_, swift_scratch_;
    bool swift_enabled_ = false;
    void advance_swift();
    // One row's stretch of a liquid that rests on something. parent links a body.
    struct HeadRun { std::int64_t y = 0, x0 = 0, x1 = 0; std::uint32_t parent = 0; Material material{}; };
    struct HeadScan { const Chunk* chunk = nullptr; ChunkCoord coord{}; std::vector<HeadRun> runs; bool awake = false, current = false; };
    struct HeadEnd { std::uint32_t body = 0; std::int64_t y = 0, x = 0; };
    std::array<std::uint8_t, kMaterialCapacity> head_flow_{};
    std::vector<HeadScan> head_scans_;
    std::vector<HeadRun> head_runs_;
    std::vector<HeadEnd> head_sources_, head_outlets_, head_sorted_;
    std::vector<std::size_t> head_counts_;
    std::vector<std::size_t> head_cursor_;
    std::uint64_t head_moves_ = 0, head_scan_tick_ = 0;
    bool head_flow_enabled_ = false;
    void advance_head_flow();
    void scan_head_runs(HeadScan& scan) const;
    void scan_head_rows(HeadScan& scan) const;
    void fetch_cell(std::int64_t x, std::int64_t y) const noexcept;
    void fetch_head_end(const HeadEnd& end) const noexcept;
    bool head_water_rows_ = false; // this tick Water is the only liquid to level, and has row facts
    std::uint32_t growth_pace_ = 0;
    std::uint32_t wave_settle_after_ = 0;
    std::vector<RectI64> wave_interests_;
    static constexpr std::int32_t kSettleDampShift = 8, kSettleStick = 2048, kSettleHead = 8, kSettleLidShift = 4;
    // These inline tick tables are indexed only by admitted cell IDs. Unassigned
    // capacity needs neither stack space in each World nor a per-tick probe.
    std::array<std::uint8_t, kMaterialDefinitions.size()> may_run_{}; // By material, renewed every tick.
    bool plain_rows_kept_ = false; // Wave Worlds with ordinary geometry; see WaveChunk::plain_rows.
    // Most loose cells find nothing to do when they are visited. For the materials whose rule
    // is only to fall, rise, spread and answer what touches them, that can be read off the
    // cells around: see at_rest(). One table for each such material the World holds, renewed
    // every tick, says of every neighbour whether it is quiet (1), holds from below (2) or
    // from above (4), and is there at all (8). `rest_slot_`: which table, or none.
    struct RestTable {
        std::array<std::uint8_t, kMaterialDefinitions.size()> beside{};
        std::uint8_t above = 0, side = 0, below = 0; // what is needed of each
        std::int16_t state_b = -1;                   // the only one it may have, or any
    };
    static constexpr std::size_t kRestTables = 24;
    std::array<RestTable, kRestTables> rest_tables_{};
    std::array<std::uint8_t, kMaterialDefinitions.size()> rest_slot_{};
    void renew_rest_tables() noexcept;
    [[nodiscard]] bool at_rest(const RestTable& table, const Chunk& chunk, std::int32_t local_x, std::int32_t local_y,
        std::int64_t world_x, std::int64_t world_y) const noexcept;
    RectI64 growth_anchor_region_{};
    std::vector<std::uint8_t> growth_anchor_, growth_seen_;
    std::vector<std::uint32_t> growth_marked_; // Every cell whose growth_seen_ may not be zero.
    [[nodiscard]] static const std::array<std::uint8_t, kMaterialCapacity>& soft_growth() noexcept;
    [[nodiscard]] bool holds_growth(const Chunk& chunk, std::int32_t y, std::int32_t first_x, std::int32_t last_x) const noexcept;
    std::vector<std::uint32_t> falling_growth_;
    void drop_growth();
    void schedule_interaction_wake(std::int64_t x, std::int64_t y, std::uint64_t due,
                                   JobEffects* effects) noexcept;
    void schedule_pending_reaction_wake(Material material, std::int64_t x,
                                        std::int64_t y, JobEffects* effects,
                                        const KernelReadCursor& cursor) noexcept;
    struct MotionFootprint;
    [[nodiscard]] bool exchange_permitted(Material source, Material target,
        std::int64_t x, std::int64_t y, std::int64_t target_x, std::int64_t target_y,
        JobEffects* effects, MotionFootprint* footprint = nullptr);
    void mark_cell_dirty(Chunk& chunk, std::int32_t local_x, std::int32_t local_y);
    void mark_hard_surface_dirty(const Address& target) noexcept;
    void move_cell(std::int64_t from_x, std::int64_t from_y, std::int64_t to_x,
                   std::int64_t to_y, bool swap, JobEffects* effects,
                   PhysicsEvent swap_event = PhysicsEvent::DensitySwap);
    std::pair<std::int64_t, std::int64_t> mix_after_motion(Material carrier, std::int64_t x, std::int64_t y,
        std::int64_t to_x, std::int64_t to_y, std::uint16_t mass, JobEffects* effects,
        MotionFootprint* footprint = nullptr);
    [[nodiscard]] bool lateral_due(Material material, std::int64_t x, std::int64_t y,
                                  JobEffects* effects, bool retain_wake = true) noexcept;
    [[nodiscard]] bool try_lateral(Material material, std::int64_t x, std::int64_t y,
        std::int32_t direction, bool swap, JobEffects* effects);
    [[nodiscard]] bool try_move(Material material, std::int64_t x, std::int64_t y, std::int64_t target_x,
                                std::int64_t target_y, bool allow_swap, JobEffects* effects);
    [[nodiscard]] bool update_cell(std::int64_t x, std::int64_t y, JobEffects* effects = nullptr);
    [[nodiscard]] bool update_water(std::int64_t x, std::int64_t y, JobEffects* effects);
    [[nodiscard]] bool update_water_cellular_yield(std::int64_t x, std::int64_t y, JobEffects* effects);
    [[nodiscard]] bool update_water_pressure(std::int64_t x, std::int64_t y, JobEffects* effects);
    [[nodiscard]] bool update_inertial(Material,std::int64_t,std::int64_t,JobEffects*);
    void retire_inertial_cell(Chunk&,std::size_t,JobEffects*) noexcept;
    void validate_inertial_ledger() const;
    void prepare_pressure_tick();
    void account_pressure_certificate_work() noexcept;
    void prepare_pressure_certificates() noexcept;
    void finish_pressure_certificate_tick() noexcept;
    void resolve_gas_topology(bool allow_cache = true);
    void prepare_pressure_gas_cache();
    [[nodiscard]] bool replay_pressure_gas_region(std::int64_t x, std::int64_t y,
                                                 std::uint32_t current, std::uint32_t stamp,
                                                 bool& retry_requested);
    void rebuild_pressure_gas_cache(std::uint32_t stamp);
    void compute_pressure_heads();
    void rebuild_pressure_index();
    void invalidate_pressure_input(ChunkCoord coord, std::int32_t min_x, std::int32_t min_y,
                                   std::int32_t max_x, std::int32_t max_y, bool gas);
    void invalidate_pressure_certificates(ChunkCoord coord, std::int32_t min_x, std::int32_t min_y,
                                          std::int32_t max_x, std::int32_t max_y);
    [[nodiscard]] std::int64_t pressure_lateral_gradient(std::int64_t x, std::int64_t y) const;
    [[nodiscard]] bool pressure_motion_is_noop(std::int64_t x, std::int64_t y, JobEffects* effects);
    void reset_pressure_cell(Chunk& chunk, std::size_t index, Material before, Material after,
                             bool external, JobEffects* effects) noexcept;
    void wake_activity_block(ChunkCoord coord, Chunk& chunk, std::size_t block_index);
    [[nodiscard]] std::uint16_t transfer_water(std::int64_t from_x, std::int64_t from_y,
                                               std::int64_t to_x, std::int64_t to_y,
                                               std::uint16_t requested, JobEffects* effects);
    [[nodiscard]] std::uint16_t state_a(std::int64_t x, std::int64_t y) const noexcept;
    // The Water a Steam cell gives back if it condenses. See material_lifecycle::steam_water.
    [[nodiscard]] std::uint16_t carried_water(std::int64_t x, std::int64_t y) const noexcept;
    [[nodiscard]] std::uint8_t state_b(std::int64_t x, std::int64_t y) const noexcept;
    // Exclusive, freshly validated ObjectShard transfer. One contiguous row
    // of non-liquid structural witnesses in the same order as the journal.
    [[nodiscard]] bool write_shard_debit(std::int64_t x, std::int64_t y,
                                         std::span<detail::PrecisionStorage> destination);
    [[nodiscard]] bool write_cell(std::int64_t x, std::int64_t y, Material material,
                                  std::uint16_t state_a_value, std::uint8_t state_b_value,
                                 JobEffects* effects, bool external = false,
                                 bool reaction_product = false,
                                 QuantityCause quantity_cause = {});
    void initialize_quantity_ledger(const QuantityConstructionSeed& seed);
    void reset_quantity_ledger() noexcept;
    void record_quantity_transition(Material before, std::uint16_t before_visible,
        std::uint16_t before_overfill, Material after, std::uint16_t after_visible,
        std::uint16_t after_overfill, JobEffects* effects, QuantityCause cause,
        bool source_sink = true, bool reaction_product = false);
    void record_quantity_pair_event(std::uint16_t rule, JobEffects* effects);
    void merge_quantity_effects(const JobEffects& effects, bool commit = true);
    void preflight_generated_quantity(std::span<const Material> materials);
    void preflight_absent_quantity(Material material, std::uint16_t visible,
                                   QuantityCause cause);
    void validate_quantity_ledger(bool scan_authority) const;
    void set_with_quantity_kind(std::int64_t x, std::int64_t y, Material material,
                               QuantityKind kind);
    void merge_pressure_effects(const JobEffects& effects) noexcept;
    [[nodiscard]] bool rule_is_active(Material material, std::uint16_t state_a_value,
                                      std::uint8_t state_b_value) const noexcept;
    [[nodiscard]] bool update_base_rule_kernel(RuleKernel kernel, Material source_material,
                                               std::int64_t x, std::int64_t y,
                                               JobEffects* effects, const KernelReadCursor& cursor);
    void invalidate_material_configuration() noexcept;
    [[nodiscard]] std::uint16_t behaviour_initial_a(Material material) const noexcept;
    [[nodiscard]] std::uint8_t behaviour_initial_b(Material material) const noexcept;
    [[nodiscard]] bool update_behaviours(const BehaviourProfile& profile, Material material,
                                         std::int64_t x, std::int64_t y, JobEffects* effects,
                                         const KernelReadCursor& cursor);
    [[nodiscard]] bool update_rule_kernel(RuleKernel kernel, Material source_material,
                                          std::int64_t x, std::int64_t y,
                                          JobEffects* effects, const KernelReadCursor& cursor
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
                                           , BotanicalEvaluation* botanical_evaluation = nullptr
#endif
                                           );
    [[nodiscard]] std::uint8_t deterministic_random(std::int64_t x, std::int64_t y,
                                                    std::uint32_t stream) const noexcept;
    [[nodiscard]] bool granular_sample_stable(std::int64_t x, std::int64_t y,
                                               bool include_transient_obstacles) const noexcept;
    [[nodiscard]] std::uint32_t exchange_water_quantity(std::int64_t x, std::int64_t y,
        std::uint32_t budget, bool deposit, std::int16_t incoming_flow);
    void record_transient_contact(std::uint16_t body_id, Material material,
                                  std::int64_t delta_x, std::int64_t delta_y,
                                  std::int64_t source_x, std::int64_t source_y) noexcept;
    [[nodiscard]] std::int32_t deterministic_direction(std::int64_t x, std::int64_t y) const noexcept;
    void begin_tick(TickStats& stats);
    void require_healthy() const;
    void finish_tick(TickStats& stats);
    [[nodiscard]] TickStats tick_serial();
    [[nodiscard]] TickStats tick_phased();
    void gather_active_cores();
    void scan_rect(CellRect rect, TickStats& stats, JobEffects* effects = nullptr);
    void prepare_write_domain(CellRect rect);
    void merge_job_effects(const JobEffects& effects);
    void initialize_settled_discovery();
    void register_discovery_chunk(ChunkCoord coord, const Chunk& chunk) noexcept;
    [[nodiscard]] soliding::DiscoveryTileKey discovery_tile_key(
        const Address& address) const noexcept;
    [[nodiscard]] soliding::DiscoveryParentKey discovery_parent_key(
        ChunkCoord coord, std::size_t activity_index) const noexcept;
    [[nodiscard]] soliding::DiscoverySignals discovery_signals(
        ChunkCoord coord, std::size_t activity_index,
        soliding::DiscoveryBounds bounds) const noexcept;
    [[nodiscard]] bool discovery_tile_fully_covered(
        soliding::DiscoveryBounds bounds,
        const std::optional<CoreRange>& coverage) const noexcept;
    [[nodiscard]] static std::optional<RectI64> checked_discovery_event_observation_rect(
        std::int64_t x, std::int64_t y, std::int32_t radius,
        std::int32_t rule_radius) noexcept;
    [[nodiscard]] std::optional<RectI64> discovery_event_observation_rect(
        std::int64_t x, std::int64_t y, std::int32_t radius) const noexcept;
    [[nodiscard]] std::optional<std::uint64_t> discovery_pending_event_count(
        soliding::DiscoveryBounds bounds) const noexcept;
    [[nodiscard]] std::uint64_t discovery_mask_occupancy_count(
        soliding::DiscoveryBounds bounds) const noexcept;
    void observe_discovery_activity_parent(ChunkCoord coord,
                                           std::size_t activity_index) noexcept;
    void witness_discovery_activity(ChunkCoord coord, std::size_t activity_index) noexcept;
    void service_discovery_deadlines() noexcept;
    void dirty_discovery_cell(std::int64_t x, std::int64_t y,
                              soliding::ProducerReason reason) noexcept;
    void fence_discovery(soliding::ProducerReason reason) noexcept;
    void witness_discovery_mask_cell(std::int64_t x, std::int64_t y,
                                     bool add) noexcept;
    bool witness_discovery_rect(RectI64 region,
                                soliding::ProducerReason reason,
                                int delta) noexcept;
    void reconcile_discovery_inclusion() noexcept;
    [[nodiscard]] static soliding::DiscoveryCell read_discovery_cell(
        const void* context, std::int64_t x, std::int64_t y);
    [[nodiscard]] static soliding::DiscoverySignals read_discovery_signals(
        const void* context, soliding::DiscoveryTileKey key,
        soliding::DiscoveryBounds bounds, soliding::DiscoverySignals previous);
};

}  // namespace cybersand
