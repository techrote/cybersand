#include "cybersand/object_shard_strain.hpp"
#include "cybersand/material_mechanical_compat.hpp"
#include "cybersand/world.hpp"
#include "cybersand/absorption.hpp"
#include "cybersand/bit_rows.hpp"
#include "cybersand/fnv_zero_run.hpp"
#include "cybersand/precision_storage.hpp"
#include "cybersand/botanical_noop_cache.hpp"
#include "cybersand/water_normalization.hpp"
#include <exception>

#include "cybersand/material_rules.hpp"
#include "cybersand/material_lifecycle.hpp"
#include "cybersand/material_expansion.hpp"
#include "cybersand/object_shard_mutation.hpp"
#include "cybersand/interaction_rules.hpp"
#include "cybersand/material_appearance.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/megaflora_woody.hpp"
#include "cybersand/megaflora_colonies.hpp"
#include "cybersand/megaflora_fungal.hpp"
#include "cybersand/render_snapshot.hpp"

#include "render_snapshot_internal.hpp"
#include "persistent_worker_pool.hpp"
#include "wave_rows.hpp"

#include <algorithm>
#include <functional>
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
#include <condition_variable>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <mutex>
#include <numeric>
#include <stdexcept>
#include <thread>
#include <type_traits>
#include <utility>

namespace cybersand {
namespace {

#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
using NativeProfileClock = std::chrono::steady_clock;
[[nodiscard]] std::uint64_t native_profile_elapsed(NativeProfileClock::time_point started) noexcept {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        NativeProfileClock::now() - started).count());
}
struct NativePhaseTimer {
    std::uint64_t& total;
    NativeProfileClock::time_point started = NativeProfileClock::now();
    explicit NativePhaseTimer(std::uint64_t& destination) noexcept : total(destination) {}
    ~NativePhaseTimer() { total += native_profile_elapsed(started); }
};
#endif

std::uint16_t quantity_kernel_rule(RuleKernel kernel) noexcept;
std::uint64_t allocate_material_audition_world_id();

std::atomic<std::uint64_t> next_discovery_incarnation{1};

// Hard-surface collider publication uses a fixed 64x64 tile grid. Storage
// chunks up to the supported 1024-cell maximum need at most 16x16 tile bits
// when aligned to that grid. Non-aligned storage geometry falls back to an
// explicit full refresh rather than creating ambiguous/overlapping ownership.
constexpr std::int32_t kHardSurfaceTileSize = 64;
constexpr std::size_t kHardSurfaceTilesPerChunkAxisMax = 16;
constexpr std::size_t kHardSurfaceDirtyWordCount =
    (kHardSurfaceTilesPerChunkAxisMax * kHardSurfaceTilesPerChunkAxisMax + 63U) / 64U;

std::uint64_t allocate_discovery_incarnation() {
    auto current = next_discovery_incarnation.load(std::memory_order_relaxed);
    for (;;) {
        if (current == 0 || current == std::numeric_limits<std::uint64_t>::max())
            throw std::overflow_error("settled discovery incarnation space exhausted");
        if (next_discovery_incarnation.compare_exchange_weak(
                current, current + 1U, std::memory_order_relaxed)) return current;
    }
}

[[nodiscard]] constexpr std::int64_t floor_div(std::int64_t value, std::int64_t divisor) noexcept {
    const auto quotient = value / divisor;
    const auto remainder = value % divisor;
    return remainder < 0 ? quotient - 1 : quotient;
}

[[nodiscard]] constexpr std::int32_t positive_mod(std::int64_t value, std::int32_t divisor) noexcept {
    const auto remainder = value % divisor;
    return static_cast<std::int32_t>(remainder < 0 ? remainder + divisor : remainder);
}

// Namespace-scope copy of the derived pair partner sets: an inline rejection of
// non-reacting neighbours before MaterialRules::pair_reaction (same answer as
// its own first test; interaction_rules.hpp is unchanged).
constexpr auto kPairPartners = cybersand::InteractionRules::build_partner_sets();

// MaterialRules::descriptor delegates to the same immutable definition. Keep
// only its kernel byte in this shared projection so every source-cell dispatch
// avoids an out-of-line descriptor call and a larger descriptor-table read.
// All allocated pages, including reserved and out-of-range identities, retain
// material_definition's exact kernel selection. No World or cell state is added.
constexpr auto kMaterialKernels = [] {
    std::array<RuleKernel, kMaterialCapacity> result{};
    for (std::size_t value = 0; value < result.size(); ++value)
        result[value] = material_definition(static_cast<Material>(value)).kernel;
    return result;
}();
[[nodiscard]] inline bool may_pair_react(cybersand::Material source, cybersand::Material target) noexcept {
    const auto s = static_cast<std::uint16_t>(source);
    const auto t = static_cast<std::uint16_t>(target);
    return ((kPairPartners[s][t >> 6U] >> (t & 63U)) & 1U) != 0U;
}

// A Spark's charge in Metal, and how far a heat source keeps Molten Glass liquid
// and how much later each deeper layer sets (REACTION-QUALITY-22).
constexpr std::uint8_t kSparkCharge = 96;
// A flame touching something it can still light leaves it on one tick in this many.
constexpr unsigned kFlameHold = 32;
constexpr std::uint8_t kMeltHeatReach = 22;
constexpr std::uint16_t kMeltLayerLag = 10;

// Solids without a kernel of their own whose only partner rule needs Water. When a
// bulk solver moves Water, no Water cell runs contact chemistry, so these solids
// offer that one authored rule from their side. Never both sides at once.
constexpr auto kWaterReactiveSolid = [] {
    std::array<bool, kMaterialCapacity> result{};
    for (const auto& rule : cybersand::InteractionRules::pair_rules())
        if (rule.first == cybersand::Material::Water &&
            cybersand::material_definition(rule.second).kernel == RuleKernel::None)
            result[static_cast<std::size_t>(rule.second)] = true;
    return result;
}();

[[nodiscard]] constexpr std::uint64_t mix64(std::uint64_t value) noexcept {
    value ^= value >> 30U;
    value *= 0xbf58476d1ce4e5b9ULL;
    value ^= value >> 27U;
    value *= 0x94d049bb133111ebULL;
    return value ^ (value >> 31U);
}

[[nodiscard]] constexpr std::uint64_t temporal_lane_phase(
    std::int64_t x, std::int64_t y, std::uint64_t period,
    std::uint32_t stream) noexcept {
    return material_lifecycle::lane_phase(x, y, period, stream);
}

void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {
    hash ^= byte;
    hash *= 1099511628211ULL;
}

template <typename Integer>
void hash_integer(std::uint64_t& hash, Integer value) noexcept {
    using Unsigned = std::make_unsigned_t<Integer>;
    auto bits = static_cast<Unsigned>(value);
    for (std::size_t index = 0; index < sizeof(Integer); ++index) {
        hash_byte(hash, static_cast<std::uint8_t>(bits & static_cast<Unsigned>(0xffU)));
        bits = static_cast<Unsigned>(bits >> 8U);
    }
}

// The physical-state stream (World::physical_state_hash_impl) is written once
// against either sink: std::uint64_t, the original serial per-byte evaluation
// retained as the regression oracle, or ZeroRunFnv1a, the exact batched
// evaluation used in production. Both consume the identical byte stream.
void hash_byte(ZeroRunFnv1a& hash, std::uint8_t byte) noexcept { hash.byte(byte); }

template <typename Integer>
void hash_integer(ZeroRunFnv1a& hash, Integer value) noexcept {
    hash.integer(value);
}

[[nodiscard]] std::uint64_t hash_value(std::uint64_t hash) noexcept { return hash; }
[[nodiscard]] std::uint64_t hash_value(ZeroRunFnv1a& hash) noexcept { return hash.value(); }

struct RelativeCell {
    std::int8_t x;
    std::int8_t y;
};

inline constexpr std::array<RelativeCell, 8> kMooreNeighbours{{
    {-1, -1}, {0, -1}, {1, -1}, {-1, 0},
    {1, 0},   {-1, 1}, {0, 1},  {1, 1},
}};

[[nodiscard]] constexpr bool is_combustible(Material material) noexcept {
    return material_definition(material).kernel == RuleKernel::Combustible ||
           material == Material::Plant ||
           material == Material::Fungus || material == Material::Oil ||
           material == Material::Coal;
}

[[nodiscard]] constexpr bool is_timber(Material material) noexcept {
    return material == Material::Wood || material == Material::OakTimber;
}

// The building envelopes in world_expansion_kernels.inc share one no-op:
// no wear or charge, no heat source, and no reacting pair. Water and Brine
// suppress heat and cannot shock a cold envelope.
[[nodiscard]] constexpr bool is_building_envelope(Material material) noexcept {
    switch (material) {
        case Material::BlastLaminate: case Material::RetainedGlass: case Material::MeshConcrete:
        case Material::AblativeTile: case Material::CladdingPanel: case Material::LaggedPipe:
        case Material::JacketCable: return true;
        default: return false;
    }
}

[[nodiscard]] constexpr bool is_hot(Material material) noexcept {
    return material == Material::Fire || material == Material::Lava ||
           material == Material::Spark || material == Material::MoltenGlass;
}

// What a flame lingers on: fuel, and solids whose authored Fire rule yields more fire,
// Lava or fuel. Clay, gypsum, sandbags, snow and Water never hold a flame in place.
constexpr auto kFeedsFlame = [] {
    std::array<bool, kMaterialCapacity> result{};
    for (std::size_t id = 0; id < result.size(); ++id)
        result[id] = is_combustible(static_cast<cybersand::Material>(id));
    for (const auto& rule : cybersand::InteractionRules::pair_rules())
        if (rule.first == cybersand::Material::Fire &&
            (is_hot(rule.second_product) || is_combustible(rule.second_product)))
            result[static_cast<std::size_t>(rule.second)] = true;
    for (const auto cord : {Material::SlowMatch, Material::QuickMatch, Material::PeatBlock, Material::Silk, Material::ThirstMoss,
                            Material::FireDoor, Material::KilnBrick, Material::TemperedPane, Material::QuenchTile,
                            Material::Fireclay, Material::CharBoard, Material::KilnShelf,
                            Material::AblativeTile, Material::JacketCable, Material::BlastLaminate, Material::RetainedGlass})
        result[static_cast<std::size_t>(cord)] = true;
    return result;
}();

struct CopyLayout {
    std::size_t row_bytes = 0;
    std::size_t required_bytes = 0;
};

[[nodiscard]] CopyLayout validate_copy_layout(RectI64 region, std::size_t bytes_per_cell,
                                              std::size_t stride_bytes,
                                              std::size_t destination_size) {
    if (region.width < 0 || region.height < 0) {
        throw std::invalid_argument("region dimensions must not be negative");
    }
    const auto width = static_cast<std::uint64_t>(region.width);
    const auto height = static_cast<std::uint64_t>(region.height);
    if (width > std::numeric_limits<std::size_t>::max() / bytes_per_cell) {
        throw std::overflow_error("region row byte count exceeds addressable size");
    }
    const auto row_bytes = static_cast<std::size_t>(width) * bytes_per_cell;
    if (stride_bytes < row_bytes) {
        throw std::invalid_argument("destination stride is too small");
    }
    std::size_t required = 0;
    if (height != 0U) {
        if (stride_bytes != 0U && height - 1U >
                                         (std::numeric_limits<std::size_t>::max() - row_bytes) /
                                             stride_bytes) {
            throw std::overflow_error("region destination byte count exceeds addressable size");
        }
        required = static_cast<std::size_t>(height - 1U) * stride_bytes + row_bytes;
    }
    if (destination_size < required) {
        throw std::invalid_argument("destination buffer is too small");
    }
    return {row_bytes, required};
}

using detail::PersistentWorkerPool;

}  // namespace

// LCB-001 pressure_flow_v1 optional solver-owned storage (Gate B): one sidecar
// per cell, allocated with its chunk only in a pressure World. head and visit are
// derived scratch rebuilt serially before every tick's kernels.
struct InertialSlot {
    std::int16_t vx = 0, vy = 0;
    std::int8_t ax = 0, ay = 0;
};
static_assert(sizeof(InertialSlot) == 6, "IN slot ABI must be measured and admitted");

struct World::PressureChunk {
    struct Cell {
        std::uint16_t overfill = 0;
        std::int16_t flow = 0;
        std::uint32_t gas = 0;
    };
    static constexpr std::int32_t kNoHead = std::numeric_limits<std::int32_t>::min();
    static constexpr std::uint8_t kCertificateValid = 1;
    static constexpr std::uint8_t kCertificateWarmup = kPressureCertificateWarmupVisits + 1;
    static constexpr std::uint8_t kCertificateBackoff = kPressureCertificateBackoffVisits + 1;
    explicit PressureChunk(std::size_t count, bool cached = false, bool dormant = false)
        : cells(count), head(count, kNoHead), visit(count, 0U) {
        if (cached) base_head.assign(count, kNoHead);
        if (dormant) rest_certificate.resize(count);
    }
    std::vector<Cell> cells;

    std::vector<std::int32_t> head;
    std::vector<std::uint32_t> visit;
    std::vector<std::int32_t> base_head;
    std::vector<std::uint8_t> rest_certificate;
    // PF bulk (B2) only: downward speed of falling Water, 1/16 cell per tick
    // (0 = at rest); empty in every other World.
    std::vector<std::uint8_t> fall;
    std::size_t column_group = std::numeric_limits<std::size_t>::max();
    std::size_t row_group = std::numeric_limits<std::size_t>::max();
    ChunkCoord coordinate{};
    std::uint32_t gas_chunk_slot = std::numeric_limits<std::uint32_t>::max();
    bool gas_dirty_queued = false;
};

struct World::Chunk {
    using Cell = detail::PrecisionStorage;
    // Owner metadata for the optional bounded mutation observer; not cell state.
    ChunkCoord coordinate{};

    struct ActivityBlock {
        std::uint64_t next_interaction_tick = 0;
        std::uint32_t quiet_ticks = 0;
        bool active = false;
        bool changed_this_tick = false;
    };

    explicit Chunk(std::int32_t size, std::int32_t activity_block_size)
        : cells(static_cast<std::size_t>(size) * static_cast<std::size_t>(size),
                Cell::for_material(Material::Empty)),
          activity_blocks_per_axis((size + activity_block_size - 1) / activity_block_size),
          activity_blocks(static_cast<std::size_t>(activity_blocks_per_axis) *
                          static_cast<std::size_t>(activity_blocks_per_axis)) {}

    // Eight-byte PrecisionStorage hot cell: material ID, two material-specific
    // registers (including 16-bit state_a), and update epoch. Temperature remains an optional
    // structure-of-arrays field rather than consuming every resident cell.
    std::vector<Cell> cells;
    std::unique_ptr<std::vector<std::int16_t>> temperatures;
    std::unique_ptr<PressureChunk> pressure;
    std::unique_ptr<WaveChunk> wave;
    std::unique_ptr<std::vector<InertialSlot>> inertial;
    // Tick in high 60 bits, 3x3 transport direction in low four. Zero is no witness.
    std::unique_ptr<std::vector<std::uint64_t>> granular_arrivals;
    std::int32_t activity_blocks_per_axis = 0;
    std::vector<ActivityBlock> activity_blocks;
    std::size_t non_empty_cell_count = 0;
    bool active = false;
    bool may_have_finish = false;   // set once a look is painted here; never cleared
    std::uint8_t finish_changed = 1; // since the last refresh_finishes; workers may set it together
    bool may_have_growth = true;    // set by every write of something that grows; cleared by a look that finds none
    bool changed_this_tick = false;
    // Derived lower bound of nonzero block deadlines (zero means none). A
    // stale earlier bound only adds work; it must never hide a required wake.
    // Only the owner writes it, including the barrier merge of worker effects.
    std::uint64_t earliest_interaction_tick = 0;
    // Conservative derived certificate: false proves that every stored epoch
    // is zero. Fresh/restored chunks start uncertified. Owner-side tick entry
    // harvests the existing serialized mutation witness; workers never write
    // this shared header. The certificate changes no cell/hash/save bytes.
    bool epochs_may_be_nonzero = true;
    // Owner-only derived proof: all activity blocks are inactive, unchanged,
    // and have no pending deadline. Fresh/restored chunks start uncertified.
    bool resting_metadata_certified = false;
    std::uint32_t quiet_ticks = 0;
    bool dirty = false;
    std::int32_t dirty_min_x = 0;
    std::int32_t dirty_min_y = 0;
    std::int32_t dirty_max_x = 0;
    std::int32_t dirty_max_y = 0;
    // Independent from render dirty bounds. Bits name 64x64 collider tiles
    // within an aligned storage chunk using a fixed 16-wide local tile grid.
    std::array<std::uint64_t, kHardSurfaceDirtyWordCount> hard_surface_dirty_tiles{};
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // Keep optional botanical storage after the ordinary scheduling metadata:
    // dormant/ordinary Worlds should not fetch additional cache-header lines.
    // Packed source bytes are used only when source-core alignment proves
    // exclusive ownership; custom geometries retain one byte per source cell.
    detail::BotanicalNoopCache botanical_noop;
    bool botanical_cache_populated = false;
    bool botanical_cache_requested = false;

    // Coordinator-only best-effort preparation. A missing cache is always a
    // literal kernel evaluation, never a certificate. Do not allocate in the
    // noexcept worker task or turn optional acceleration into a failed World.
    bool prepare_botanical_cache(bool packed) noexcept {
        botanical_cache_requested = false;
        return botanical_noop.prepare(cells.size(), packed);
    }
#endif
};

struct World::Address {
    ChunkCoord chunk;
    std::int32_t local_x = 0;
    std::int32_t local_y = 0;
    std::size_t index = 0;
};

// Read-only per-cell view of the source chunk. Pointers stay stable across a
// phased job; cell values are deliberately NOT cached because kernels mutate them.
struct World::BotanicalEvaluation {
    bool write_attempted = false;
    bool temporal_safe = false;
};

struct World::KernelReadCursor {
    const World& world;
    const Chunk* chunk;
    Address source;
    std::int64_t source_x;
    std::int64_t source_y;

    [[nodiscard]] Material visible(std::int64_t x, std::int64_t y) const noexcept {
        // Preserve World::get's transient body-mask contact authority.
        if (world.obstacle_at(x, y) != 0U) return Material::Wall;

        // Avoid signed-overflow when checking the relative distance of arbitrary
        // int64 coordinates. All rule reads are within 3; larger jumps fall back.
        const auto delta_within = [](std::int64_t from, std::int64_t to,
                                     std::int32_t& delta) noexcept {
            if (to >= from) {
                const auto gap = static_cast<std::uint64_t>(to) - static_cast<std::uint64_t>(from);
                if (gap > 3U) return false;
                delta = static_cast<std::int32_t>(gap);
            } else {
                const auto gap = static_cast<std::uint64_t>(from) - static_cast<std::uint64_t>(to);
                if (gap > 3U) return false;
                delta = -static_cast<std::int32_t>(gap);
            }
            return true;
        };

        std::int32_t dx = 0, dy = 0;
        if (chunk != nullptr && delta_within(source_x, x, dx) &&
            delta_within(source_y, y, dy)) {
            const auto lx = static_cast<std::int64_t>(source.local_x) + dx;
            const auto ly = static_cast<std::int64_t>(source.local_y) + dy;
            const auto width = static_cast<std::int64_t>(world.config_.chunk_size);
            if (lx >= 0 && lx < width && ly >= 0 && ly < width) {
                const auto value = chunk->cells[static_cast<std::size_t>(ly) *
                                                static_cast<std::size_t>(width) +
                                                static_cast<std::size_t>(lx)].material_value();
#if defined(CYBERSAND_VERIFY_LOCAL_NEIGHBOUR)
                if (value != world.get(x, y)) std::terminate();
#endif
                return value;
            }
        }
        // Preserve missing-chunk Empty values, signed coordinates, non-pow2
        // chunk geometry and any rule read crossing a chunk boundary.
        return world.material_at(x, y);
    }
};

struct World::JobEffects {
    quantity_ledger_detail::JobDelta quantity{};
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    bool botanical_cache_created = false;
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    std::uint64_t botanical_cache_hits = 0, botanical_cache_certifications = 0;
#endif
    struct ChunkEffect {
        ChunkCoord chunk;
        std::int32_t minimum_x = 0;
        std::int32_t minimum_y = 0;
        std::int32_t maximum_x = 0;
        std::int32_t maximum_y = 0;
        std::int64_t non_empty_delta = 0;
        std::array<std::uint64_t, kHardSurfaceDirtyWordCount> hard_surface_dirty_tiles{};
    };
    struct DiscoveryMutationReport {
        ChunkCoord chunk{};
        std::int32_t activity_y = 0;
        std::int32_t activity_x = 0;
        std::int32_t subtile_y = 0;
        std::int32_t subtile_x = 0;
        std::uint64_t mutation_count = 0;
    };
    struct DiscoverySignalReport {
        ChunkCoord chunk{};
        std::int32_t activity_y = 0;
        std::int32_t activity_x = 0;
        std::uint64_t deadline_due = 0;
        bool activity_witness = false;
    };

    static constexpr std::size_t kMaximumTouchedChunks = 16;
    static constexpr std::size_t kMaximumDiscoveryMutationReports = 64;
    static constexpr std::size_t kMaximumDiscoverySignalReports = 64;
    std::array<ChunkEffect, kMaximumTouchedChunks> chunks{};
    std::array<DiscoveryMutationReport, kMaximumDiscoveryMutationReports>
        discovery_mutations{};
    std::array<DiscoverySignalReport, kMaximumDiscoverySignalReports>
        discovery_signals{};
    // Authoritative scheduling signals are independent of the optional bounded
    // discovery observer. Workers own these dense grids exclusively; only the
    // phase barrier publishes them to shared chunk/activity-block metadata.
    // A chunk-local block ordinal is monotone across positive and negative
    // chunk seams, including the single-worker unaligned geometry.
    std::span<std::uint8_t> activity_flags;
    std::span<std::uint64_t> activity_deadlines;
    std::int64_t activity_origin_x = 0;
    std::int64_t activity_origin_y = 0;
    std::int32_t activity_width = 0;
    std::int32_t activity_height = 0;
    std::int32_t activity_blocks_per_chunk = 0;
    bool activity_overflow = false;
    std::size_t chunk_count = 0;
    std::size_t discovery_mutation_count = 0;
    std::size_t discovery_signal_count = 0;
    bool overflow = false;
    bool discovery_mutation_overflow = false;
    bool discovery_signal_overflow = false;
    bool hard_surface_changed = false;
    bool hard_surface_full_refresh_required = false;
    bool pressure_gas_changed = false;
    PhysicsJobHistogram* physics = nullptr;
    PressureKernelWork* pressure_work = nullptr;
    // pressure_flow_v1 per-job accounting, merged after the phase barrier.
    std::uint64_t pf_overfill_converted = 0;
    std::int64_t pf_flow_remainder = 0;
    std::uint64_t pf_contact_loss = 0;
    std::uint64_t pf_relief_cells = 0;
    InertialLedger inertial{};
    std::vector<SwiftStep> swift; // Bounded: past its reserve a cell keeps its one ordinary step.

    static std::size_t activity_slot_capacity(const WorldConfig& config) {
        const auto span = static_cast<std::size_t>(config.scheduling_core_size) +
                          2U * static_cast<std::size_t>(config.maximum_rule_radius);
        const auto block = static_cast<std::size_t>(config.activity_block_size);
        // Aligned chunk boundaries introduce no extra partial blocks. In the
        // general single-worker geometry every cell could start a block, so
        // span is a conservative bound on the number of chunk-local blocks.
        // span >= 2. This equivalent ceiling avoids span+block overflow on
        // wasm32, so extreme geometry reaches the checked setup refusal below.
        const auto axis = config.chunk_size % config.activity_block_size == 0
            ? (span - 2U) / block + 2U : span;
        if (axis > std::numeric_limits<std::size_t>::max() / axis)
            throw std::length_error("per-job activity geometry capacity overflow");
        return axis * axis;
    }

    void bind_activity(const WorldConfig& config,
                       std::span<std::uint8_t> flags,
                       std::span<std::uint64_t> deadlines) noexcept {
        activity_flags = flags;
        activity_deadlines = deadlines;
        activity_blocks_per_chunk =
            (config.chunk_size + config.activity_block_size - 1) /
            config.activity_block_size;
    }

    void prepare_activity(CellRect core, const WorldConfig& config) noexcept {
        const auto ordinal = [&](std::int64_t cell) {
            const auto chunk = floor_div(cell, config.chunk_size);
            return chunk * activity_blocks_per_chunk +
                   positive_mod(cell, config.chunk_size) / config.activity_block_size;
        };
        const auto radius = config.maximum_rule_radius;
        activity_origin_x = ordinal(core.x - radius);
        activity_origin_y = ordinal(core.y - radius);
        activity_width = static_cast<std::int32_t>(
            ordinal(core.x + core.width - 1 + radius) - activity_origin_x + 1);
        activity_height = static_cast<std::int32_t>(
            ordinal(core.y + core.height - 1 + radius) - activity_origin_y + 1);
        activity_overflow = activity_width <= 0 || activity_height <= 0 ||
            static_cast<std::size_t>(activity_width) *
                static_cast<std::size_t>(activity_height) > activity_flags.size();
        std::fill(activity_flags.begin(), activity_flags.end(), 0);
    }

    void record_activity(const Address& target, std::int32_t block_size,
                         bool keep_awake, std::uint64_t due = 0) noexcept {
        const auto x = target.chunk.x * activity_blocks_per_chunk +
                       target.local_x / block_size - activity_origin_x;
        const auto y = target.chunk.y * activity_blocks_per_chunk +
                       target.local_y / block_size - activity_origin_y;
        if (x < 0 || y < 0 || x >= activity_width || y >= activity_height) {
            activity_overflow = true;
            return;
        }
        const auto index = static_cast<std::size_t>(y) *
                               static_cast<std::size_t>(activity_width) +
                           static_cast<std::size_t>(x);
        if (index >= activity_flags.size()) {
            activity_overflow = true;
            return;
        }
        auto& flags = activity_flags[index];
        auto& deadline = activity_deadlines[index];
        if (flags == 0) deadline = 0;
        flags |= static_cast<std::uint8_t>(keep_awake ? 3U : 1U);
        if (due != 0 && (deadline == 0 || due < deadline)) deadline = due;
    }

    void reset() noexcept {
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        botanical_cache_created = false;
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
        botanical_cache_hits = botanical_cache_certifications = 0;
#endif
        quantity = {};
        inertial = {};
        pf_overfill_converted = 0;
        pf_flow_remainder = 0;
        pf_contact_loss = 0;
        pf_relief_cells = 0;
        chunk_count = 0;
        discovery_mutation_count = 0;
        discovery_signal_count = 0;
        overflow = false;
        discovery_mutation_overflow = false;
        discovery_signal_overflow = false;
        hard_surface_changed = false;
        hard_surface_full_refresh_required = false;
        pressure_gas_changed = false;
        if (physics != nullptr) *physics = {};
        if (pressure_work != nullptr) *pressure_work = {};
    }

    void record(const Address& address_value, std::int64_t non_empty_delta = 0) noexcept {
        for (std::size_t index = 0; index < chunk_count; ++index) {
            auto& effect = chunks[index];
            if (effect.chunk != address_value.chunk) continue;
            effect.minimum_x = std::min(effect.minimum_x, address_value.local_x);
            effect.minimum_y = std::min(effect.minimum_y, address_value.local_y);
            effect.maximum_x = std::max(effect.maximum_x, address_value.local_x);
            effect.maximum_y = std::max(effect.maximum_y, address_value.local_y);
            effect.non_empty_delta += non_empty_delta;
            return;
        }
        if (chunk_count == chunks.size()) {
            overflow = true;
            return;
        }
        chunks[chunk_count++] = {
            address_value.chunk,
            address_value.local_x,
            address_value.local_y,
            address_value.local_x,
            address_value.local_y,
            non_empty_delta,
        };
    }

    void record_hard_surface(const Address& address_value,
                             std::int32_t chunk_size) noexcept {
        hard_surface_changed = true;
        if (chunk_size <= 0 || chunk_size % kHardSurfaceTileSize != 0) {
            hard_surface_full_refresh_required = true;
            return;
        }
        const auto tile_x = address_value.local_x / kHardSurfaceTileSize;
        const auto tile_y = address_value.local_y / kHardSurfaceTileSize;
        if (tile_x < 0 || tile_y < 0 ||
            tile_x >= static_cast<std::int32_t>(kHardSurfaceTilesPerChunkAxisMax) ||
            tile_y >= static_cast<std::int32_t>(kHardSurfaceTilesPerChunkAxisMax)) {
            hard_surface_full_refresh_required = true;
            return;
        }
        const auto bit = static_cast<std::size_t>(tile_y) *
                             kHardSurfaceTilesPerChunkAxisMax +
                         static_cast<std::size_t>(tile_x);
        for (std::size_t index = 0; index < chunk_count; ++index) {
            auto& effect = chunks[index];
            if (effect.chunk != address_value.chunk) continue;
            effect.hard_surface_dirty_tiles[bit / 64U] |=
                std::uint64_t{1} << (bit % 64U);
            return;
        }
        // record() precedes this call. If it could not retain the chunk, the
        // ordinary overflow path will abort the tick; keep recovery conservative.
        hard_surface_full_refresh_required = true;
    }

    void record_discovery_signal(const Address& address_value,
                                 std::int32_t activity_block_size,
                                 bool activity_witness,
                                 std::uint64_t deadline_due = 0) noexcept {
        const auto activity_x = address_value.local_x / activity_block_size;
        const auto activity_y = address_value.local_y / activity_block_size;
        for (std::size_t index = 0; index < discovery_signal_count; ++index) {
            auto& report = discovery_signals[index];
            if (report.chunk != address_value.chunk ||
                report.activity_y != activity_y ||
                report.activity_x != activity_x) continue;
            report.activity_witness = report.activity_witness || activity_witness;
            if (deadline_due != 0 &&
                (report.deadline_due == 0 || deadline_due < report.deadline_due))
                report.deadline_due = deadline_due;
            return;
        }
        if (discovery_signal_count == discovery_signals.size()) {
            discovery_signal_overflow = true;
            return;
        }
        discovery_signals[discovery_signal_count++] = {
            address_value.chunk, activity_y, activity_x, deadline_due, activity_witness};
    }

    void record_discovery_mutation(const Address& address_value,
                                   std::int32_t activity_block_size) noexcept {
        const auto activity_x = address_value.local_x / activity_block_size;
        const auto activity_y = address_value.local_y / activity_block_size;
        const auto within_x =
            address_value.local_x - activity_x * activity_block_size;
        const auto within_y =
            address_value.local_y - activity_y * activity_block_size;
        const auto subtile_x = within_x / 32;
        const auto subtile_y = within_y / 32;
        for (std::size_t index = 0; index < discovery_mutation_count; ++index) {
            auto& report = discovery_mutations[index];
            if (report.chunk != address_value.chunk ||
                report.activity_y != activity_y ||
                report.activity_x != activity_x ||
                report.subtile_y != subtile_y ||
                report.subtile_x != subtile_x) continue;
            if (report.mutation_count == std::numeric_limits<std::uint64_t>::max()) {
                discovery_mutation_overflow = true;
                return;
            }
            ++report.mutation_count;
            return;
        }
        if (discovery_mutation_count == discovery_mutations.size()) {
            discovery_mutation_overflow = true;
            return;
        }
        discovery_mutations[discovery_mutation_count++] = {
            address_value.chunk, activity_y, activity_x, subtile_y, subtile_x, 1};
    }
};

struct World::ParallelState {
    struct JobResult {
        TickStats stats;
        JobEffects effects;
    };

    explicit ParallelState(const WorldConfig& config) {
        const auto slots_per_job = JobEffects::activity_slot_capacity(config);
        if (config.active_core_capacity >
            std::numeric_limits<std::size_t>::max() / slots_per_job)
            throw std::length_error("world activity geometry capacity overflow");
        const auto total_slots = config.active_core_capacity * slots_per_job;
        results.resize(config.active_core_capacity);
        // Two owning allocations per World, rather than two per scheduling
        // slot. Every job receives a fixed disjoint span; the owners never
        // resize after binding, and outlive both the pool and these spans.
        activity_flags.resize(total_slots);
        activity_deadlines.resize(total_slots);
        for (std::size_t i = 0; i < results.size(); ++i) {
            const auto offset = i * slots_per_job;
            results[i].effects.bind_activity(config,
                std::span(activity_flags).subspan(offset, slots_per_job),
                std::span(activity_deadlines).subspan(offset, slots_per_job));
        }
        if (config.physics_diagnostics.enabled) {
            physics.resize(config.active_core_capacity);
            for (std::size_t i = 0; i < results.size(); ++i)
                results[i].effects.physics = &physics[i];
        }
        phase_job_indices.reserve(config.active_core_capacity);
        if (config.worker_threads > 1)
            pool = std::make_unique<PersistentWorkerPool>(config.worker_threads, config.pubpres_task_completion_barrier);
    }

    std::vector<std::uint8_t> activity_flags;
    std::vector<std::uint64_t> activity_deadlines;
    std::vector<JobResult> results;
    std::vector<PhysicsJobHistogram> physics;
    std::vector<std::size_t> phase_job_indices;
    // Retire/join pool threads before releasing any job or signal storage.
    std::unique_ptr<PersistentWorkerPool> pool;
};

struct World::TransientObstacleState {
    // During a single clear or a single compose pass, adjacent x positions
    // inside the same activity block repeat a subset of the first cell's
    // wakes. Never cross the right face (it can wake another block), row or
    // chunk. Both y faces, including corners, are covered by the first wake.
    struct WakeRun {
        std::int64_t x{}, y{};
        std::uint64_t span{};
        bool covers(std::int64_t cx, std::int64_t cy) const noexcept {
            return cy == y && cx >= x &&
                static_cast<std::uint64_t>(cx) - static_cast<std::uint64_t>(x) < span;
        }
        void remember(std::int64_t cx, std::int64_t cy, int local_x, int block, int size) noexcept {
            x = cx;
            y = cy;
            span = static_cast<std::uint64_t>(std::min(block - local_x % block, size - local_x) - 1);
        }
    };
    WakeRun compose_run;
    // Immutable lifetime token shared by moves of this World, never derived
    // from an address that may be recycled by a later World replacement.
    TransientObstacleState() noexcept {
        static std::atomic<std::uint64_t> next_token{1};
        world_token = next_token.fetch_add(1, std::memory_order_relaxed);
    }
    std::uint64_t world_token{};
    RectI64 region{};
    std::vector<std::uint16_t> body_ids;
    std::vector<std::size_t> occupied_indices;
    std::vector<std::size_t> cleared_indices; // The last list, while an ordered one replaces it.
    // Derived mask-local occupied rows [first, last) for each Wave column.
    // Sized before mask reconfiguration; rebuilt by the exclusive Wave owner.
    // Keeping offsets avoids forming an unrepresentable global end coordinate.
    std::vector<std::uint64_t> wave_column_first_row, wave_column_last_row;
    // A successfully composed mask is one source-bound occupancy publication.
    // Legacy clear/set calls deliberately do not impersonate this receipt.
    std::uint64_t composition_revision{};
    bool composition_live{}, composing{};
    std::uint16_t body_high_water = 0;
    std::array<std::atomic<std::uint64_t>, kMaximumTransientBodies + 1U> contacts{};
    std::array<std::atomic<std::int64_t>, kMaximumTransientBodies + 1U> impulse_x{};
    std::array<std::atomic<std::int64_t>, kMaximumTransientBodies + 1U> impulse_y{};
    std::array<std::atomic<std::int64_t>, kMaximumTransientBodies + 1U> water_impulse_x{}, water_impulse_y{};

    bool granular_wrenches = false;
    std::array<std::atomic<std::int64_t>, kMaximumTransientBodies + 1U> granular_x{}, granular_y{}, granular_moment2{};
    std::array<std::atomic<std::uint64_t>, kMaximumTransientBodies + 1U> granular_events{};
    std::array<std::atomic<bool>, kMaximumTransientBodies + 1U> granular_refused{};
    std::array<std::atomic<std::int64_t>, kMaximumTransientBodies + 1U> arrival_x{}, arrival_y{}, arrival_moment2{};
    std::array<std::atomic<std::uint64_t>, kMaximumTransientBodies + 1U> arrival_count{}, arrival_missing{}, arrival_misaligned{};

    void reset_contacts() noexcept {
        for (std::size_t index = 0; index <= body_high_water; ++index) {
            contacts[index].store(0, std::memory_order_relaxed);
            impulse_x[index].store(0, std::memory_order_relaxed);
            impulse_y[index].store(0, std::memory_order_relaxed);
            water_impulse_x[index].store(0, std::memory_order_relaxed);
            water_impulse_y[index].store(0, std::memory_order_relaxed);
            if (!granular_wrenches) continue;
            granular_x[index].store(0, std::memory_order_relaxed);
            granular_y[index].store(0, std::memory_order_relaxed);
            granular_moment2[index].store(0, std::memory_order_relaxed);
            granular_events[index].store(0, std::memory_order_relaxed);
            granular_refused[index].store(false, std::memory_order_relaxed);
            arrival_x[index].store(0, std::memory_order_relaxed);
            arrival_y[index].store(0, std::memory_order_relaxed);
            arrival_moment2[index].store(0, std::memory_order_relaxed);
            arrival_count[index].store(0, std::memory_order_relaxed);
            arrival_missing[index].store(0, std::memory_order_relaxed);
            arrival_misaligned[index].store(0, std::memory_order_relaxed);
        }
    }
};

#include "world_pressure_cache_state.inc"
#include "world_pressure_state.inc"
#include "world_wave.inc"

World::World(WorldConfig config)
    : config_(config),
      material_audition_world_id_(allocate_material_audition_world_id()),
      scheduler_geometry_(config.scheduling_core_size, config.maximum_rule_radius) {
    const auto* ledger = std::getenv("LEDGER");
    trace_shard_wakes_ = ledger && ledger[0] == '1' && ledger[1] == 0;
    reset_quantity_ledger();
    config_.water_experiment_policy.validate();
    // Refuse before any World-owned storage is allocated (validation itself
    // builds temporary policy data); no other family or fallback runs.
    if (auto refusal = config_.liquid_solver_policy.admission_refusal())
        throw LiquidPolicyRefused(std::move(*refusal));
    inertial_parameters_ = inertial_parameters_for_policy(config_.liquid_solver_policy);
    inertial_parameters_.signed_vertical = config_.inertial_signed_vertical;
    const bool pressure_requested = policy_selects_pressure(config_.liquid_solver_policy);
    if (config_.pressure_gas_compartment_capacity != PressureFlowParameters::kCompartmentCapacity &&
        config_.pressure_gas_compartment_capacity != PressureFlowParameters::kAdmittedCompartmentCapacity)
        throw std::invalid_argument("unsupported pressure gas compartment capacity (1024 or 2048)");
    if (config_.pressure_gas_compartment_capacity != PressureFlowParameters::kCompartmentCapacity &&
        (!pressure_requested || !pressure_parameters_from(config_.liquid_solver_policy).gas_enabled))
        throw std::invalid_argument("C2048 requires an applied gas-enabled PressureFlow Water policy");
    if (config_.pressure_gas_cadence < 1 || config_.pressure_gas_cadence > 16)
        throw std::invalid_argument("pressure gas cadence outside 1..16");
    if (config_.pressure_gas_atmosphere_cells < 256U ||
        config_.pressure_gas_atmosphere_cells > PressureFlowParameters::kCompartmentVolumeLimit)
        throw std::invalid_argument("pressure gas atmosphere threshold outside 256..16384 cells");
    if (config_.pressure_gas_atmosphere_recheck > 64U)
        throw std::invalid_argument("pressure gas atmosphere recheck outside 0..64 passes");
    if (config_.bulk_pressure_pockets &&
        (!config_.wave_flow.enabled || !pressure_requested ||
         !pressure_parameters_from(config_.liquid_solver_policy).gas_enabled))
        throw std::invalid_argument("bulk pressure pockets require wave_flow and gas-enabled PressureFlow Water");
    if (config_.pressure_bulk_transport &&
        (!pressure_requested || config_.wave_flow.enabled || config_.bulk_pressure_pockets ||
         config_.activity_block_size <= 0 ||
         (config_.chunk_size + config_.activity_block_size - 1) / config_.activity_block_size > 4))
        throw std::invalid_argument("pressure bulk transport requires PressureFlow Water, no wave_flow and <= 4x4 activity blocks per chunk");
    if (config_.pressure_bulk_ballistic_pour > 32U ||
        (config_.pressure_bulk_ballistic_pour != 0U && !config_.pressure_bulk_transport))
        throw std::invalid_argument("pressure bulk ballistic pour requires pressure bulk transport and 0..32 cells per band");
    if (config_.pressure_bulk_inertia && !config_.pressure_bulk_transport)
        throw std::invalid_argument("pressure bulk inertia requires pressure bulk transport");
    for (const auto& item : config_.liquid_solver_policy.assignments()) {
        if (item.family != LiquidSolverFamily::InertialCellularV1) continue;
        inertial_materials_[item.material] = true;
        inertial_enabled_ = true;
    }
    if (config_.inertial_signed_vertical && !inertial_enabled_)
        throw std::invalid_argument("IN-B1 signed-vertical law requires an applied inertial assignment");
    if (inertial_enabled_ && config_.maximum_rule_radius < InertialParameters::kExecutionRadius)
        throw std::invalid_argument("inertial_cellular_v1 requires complete execution radius three");
    const auto water_assignment = config_.liquid_solver_policy.assignment(static_cast<std::uint16_t>(Material::Water));
    water_cellular_yield_ = water_assignment && water_assignment->family == LiquidSolverFamily::CellularYieldV1;
    if (water_cellular_yield_) {
        for (const auto& block : config_.liquid_solver_policy.material_blocks())
            if (block.owner == static_cast<std::uint16_t>(Material::Water) &&
                block.version == WaterCellularYieldParameters::kMaterialBlockVersion && block.values.size() == 1U)
                water_cellular_yield_parameters_.viscosity_index = static_cast<std::uint8_t>(block.values[0]);
    }
    config.transport_policy.validate();
    if(config.transport_policy.configured)for(const auto& p:config.transport_policy.pairs) {
        flow_mixing_enabled_ = flow_mixing_enabled_ || p.mixing!=0;
        flow_carrying_enabled_ = flow_carrying_enabled_ || p.carrying!=0;
    }
    if (config.interaction_policy.downward_support_cells < 1 ||
        config.interaction_policy.downward_support_cells > 9 ||
        config.interaction_policy.side_support_cells < 1 ||
        config.interaction_policy.side_support_cells > 9 ||
        config.interaction_policy.mercury_exchange_period < 1 ||
        config.interaction_policy.mercury_exchange_period > 60) {
        throw std::invalid_argument("interaction policy: support 1..9, Mercury period 1..60");
    }
    if (config.physics_diagnostics.mercury_viscosity < -1 ||
        config.physics_diagnostics.mercury_viscosity > 255) {
        throw std::invalid_argument("diagnostic Mercury viscosity must be -1 or 0..255");
    }
    if (config.physics_diagnostics.enabled) physics_totals_ = std::make_unique<PhysicsTotals>();
    if (config_.chunk_size < 8 || config_.chunk_size > 1'024) {
        throw std::invalid_argument("chunk_size must be between 8 and 1024");
    }
    if (std::has_single_bit(static_cast<std::uint32_t>(config_.chunk_size)))
        chunk_shift_ = std::countr_zero(static_cast<std::uint32_t>(config_.chunk_size));
    if (config_.sleep_after_quiet_ticks == 0) {
        throw std::invalid_argument("sleep_after_quiet_ticks must be greater than zero");
    }
    if (config_.initial_chunk_reserve == 0) {
        throw std::invalid_argument("initial_chunk_reserve must be greater than zero");
    }
    if (config_.activity_block_size <= 0 || config_.activity_block_size > 1'024) {
        throw std::invalid_argument("activity_block_size must be between one and 1024");
    }
    if (config_.worker_threads == 0) {
        throw std::invalid_argument("worker_threads must be greater than zero");
    }
    if (config_.worker_threads > 256) {
        throw std::invalid_argument("worker_threads must not exceed 256");
    }
    if (config_.active_core_capacity == 0) {
        throw std::invalid_argument("active_core_capacity must be greater than zero");
    }
    if (config_.active_chunk_capacity == 0) {
        throw std::invalid_argument("active_chunk_capacity must be greater than zero");
    }
    if (config_.maximum_chunk_count == 0) {
        throw std::invalid_argument("maximum_chunk_count must be greater than zero");
    }
    if (config_.deferred_event_capacity == 0) {
        throw std::invalid_argument("deferred_event_capacity must be greater than zero");
    }
    if (config_.maximum_explosion_radius <= 0 || config_.maximum_explosion_radius > 256) {
        throw std::invalid_argument("maximum_explosion_radius must be between one and 256");
    }
    if (config_.initial_chunk_reserve > config_.maximum_chunk_count) {
        throw std::invalid_argument("initial_chunk_reserve must not exceed maximum_chunk_count");
    }
    if (config_.parallel_job_threshold == 0) {
        throw std::invalid_argument("parallel_job_threshold must be greater than zero");
    }
    if (config_.settled_discovery_enabled &&
        (config_.settled_discovery_tile_capacity == 0 ||
         config_.settled_discovery_tile_capacity > soliding::kMaximumWorldDiscoveryTiles)) {
        throw std::invalid_argument("settled discovery tile capacity is unsupported");
    }
    if (config_.settled_region_connectivity_enabled &&
        (!config_.settled_discovery_enabled ||
         config_.settled_discovery_tile_capacity > soliding::kMaximumIntegratedRegionTiles)) {
        throw std::invalid_argument(
            "settled region connectivity requires discovery with at most 4096 tiles");
    }
    for (const auto& definition : MaterialRules::descriptors()) {
        if (definition.current_rule_available &&
            definition.maximum_write_radius >
                static_cast<std::uint8_t>(config_.maximum_rule_radius)) {
            throw std::invalid_argument("maximum_rule_radius is smaller than an active material rule");
        }
    }
    // The default bucket table stays cache-friendly. reserve_region() expands
    // it to the exact planned interest region before inserting chunk payloads.
    chunks_.reserve(config_.initial_chunk_reserve);
    resident_order_.reserve(config_.initial_chunk_reserve);
    active_chunk_scratch_.reserve(config_.active_chunk_capacity);
    active_core_scratch_.reserve(config_.active_core_capacity);
    pending_explosions_.reserve(config_.deferred_event_capacity);
    if (config_.worker_threads > 1) {
        if (config_.backend != SimulationBackend::PhasedInPlace) {
            throw std::invalid_argument("multiple workers currently require the phased backend");
        }
        if (config_.chunk_size < config_.scheduling_core_size ||
            config_.chunk_size % config_.scheduling_core_size != 0 ||
            config_.chunk_size % config_.activity_block_size != 0 ||
            config_.scheduling_core_size % config_.activity_block_size != 0) {
            throw std::invalid_argument(
                "parallel phased geometry requires aligned chunk, core, and activity sizes");
        }
    }
    if (config_.backend == SimulationBackend::PhasedInPlace) {
        parallel_ = std::make_unique<ParallelState>(config_);
    }
    transient_obstacles_ = std::make_unique<TransientObstacleState>();
    validate_ballistic_config();
    if (config_.ballistic_water.enabled) ballistic_parcels_.reserve(config_.ballistic_water.capacity);
    if (config_.ballistic_water.face_release) {
        ballistic_face_chunks_.reserve(config_.maximum_chunk_count);
        ballistic_face_water_.resize(config_.maximum_chunk_count);
    }
    if (pressure_requested) {
        auto parameters = pressure_parameters_from(config_.liquid_solver_policy);
        parameters.gas_compartment_capacity = config_.pressure_gas_compartment_capacity;
        pressure_ = std::make_unique<PressureState>(parameters);
        pressure_->sorted_coordinates.reserve(config_.maximum_chunk_count);
        if (parallel_ != nullptr) {
            pressure_->job_optimization.resize(parallel_->results.size());
            for (std::size_t i = 0; i < parallel_->results.size(); ++i)
                parallel_->results[i].effects.pressure_work = &pressure_->job_optimization[i];
        }
        const auto selection = config_.liquid_solver_policy.assignment(3U);
        if (config_.workbench_parallel_pressure_heads && parallel_ && parallel_->pool) {
            pressure_->column_tasks.reserve(config_.maximum_chunk_count);
            const auto blocks_per_axis = static_cast<std::size_t>(
                (config_.chunk_size + config_.activity_block_size - 1) / config_.activity_block_size);
            pressure_->row_tasks.reserve(config_.maximum_chunk_count * blocks_per_axis);
            pressure_->row_wakes.resize(config_.maximum_chunk_count * blocks_per_axis * blocks_per_axis);
            pressure_->gas_tasks.reserve(config_.maximum_chunk_count);
            pressure_->gas_seed_words = (static_cast<std::size_t>(config_.chunk_size) *
                                         static_cast<std::size_t>(config_.chunk_size) + 63U) / 64U;
            pressure_->gas_seed_bits.resize(config_.maximum_chunk_count * pressure_->gas_seed_words);
        }
        if (selection->variant != LiquidSolverVariant::Reference) {
            if (config_.pressure_optimization.index_chunk_capacity == 0U)
                throw std::invalid_argument("pressure index capacity must be positive");
            pressure_->cache = std::make_unique<PressureCache>(config_.maximum_chunk_count,
                static_cast<std::size_t>(config_.chunk_size) * static_cast<std::size_t>(config_.chunk_size),
                pressure_->parameters.gas_enabled, config_.pressure_optimization,
                config_.pressure_gas_compartment_capacity);
            pressure_->cache->dormant = selection->variant == LiquidSolverVariant::CachedDormant;
        }
    }
    if (config_.wave_flow.enabled) {
        validate_wave_flow_config();
        wave_ = std::make_unique<WaveState>();
        wave_->maximum = config_.water_experiment_policy.maximum();
        wave_->film = config_.water_experiment_policy.film() / 2;
        wave_->sorted.reserve(config_.maximum_chunk_count);
        wave_->grow.reserve(config_.maximum_chunk_count * 4U);
        wave_->tasks.reserve(config_.maximum_chunk_count * 2U);
        wave_->scratch.reserve(config_.maximum_chunk_count * 2U);
    }
    if (config_.pressure_bulk_transport) reserve_pressure_bulk();
    const auto requested_profiles = config_.behaviour_profiles;
    if (!set_sand_wetting_enabled(config_.sand_wetting_enabled) ||
        !set_absorption_mechanisms(config_.absorption_mechanisms) ||
        (requested_profiles && !set_behaviour_profiles(requested_profiles->data(), requested_profiles->size())))
        throw std::invalid_argument("incompatible experimental material configuration");
    initialize_settled_discovery();
}

World::~World() {
    // Large resident Worlds free much faster on the Windows heap when chunk
    // storage is released in descending address order. Chunk destruction only
    // releases owned arrays; no remaining member dereferences these pointers
    // during destruction, and all pool work has completed before tick returns.
    std::vector<std::unique_ptr<Chunk>*> release_order;
    try {
        release_order.reserve(chunks_.size());
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            release_order.push_back(&chunk);
        }
        std::sort(release_order.begin(), release_order.end(),
                  [](const std::unique_ptr<Chunk>* left, const std::unique_ptr<Chunk>* right) noexcept {
            return std::greater<const Chunk*>{}(left->get(), right->get());
        });
    } catch (...) {
        // Preparation has released nothing. Ordinary member destruction is a
        // complete, synchronous fallback if scratch allocation cannot succeed.
        return;
    }
    for (auto* chunk : release_order) chunk->reset();
}
World::World(World&&) noexcept = default;
World& World::operator=(World&&) noexcept = default;

void World::enable_object_shard_mutation_watch(RectI64 bounds) {
    require_healthy();
    if (has_material_primitives()) throw std::logic_error("experimental material profiles cannot transfer compact state into ObjectShard");
    if (tick_in_progress_ || object_shard_mutations_ != nullptr ||
        object_shard_mutation_watch_generation_ == std::numeric_limits<std::uint64_t>::max() ||
        bounds.width <= 0 || bounds.height <= 0 || bounds.width > object_shard::kMaximumAttachedSide || bounds.height > object_shard::kMaximumAttachedSide ||
        bounds.x < std::numeric_limits<std::int64_t>::min() + 1024 ||
        bounds.y < std::numeric_limits<std::int64_t>::min() + 1024 ||
        bounds.x > std::numeric_limits<std::int64_t>::max() - bounds.width - 1024 ||
        bounds.y > std::numeric_limits<std::int64_t>::max() - bounds.height - 1024)
        throw std::invalid_argument("invalid ObjectShard mutation-watch admission");
    auto journal = std::make_unique<object_shard::MutationJournal>(bounds.x, bounds.y,
        static_cast<std::uint32_t>(bounds.width), static_cast<std::uint32_t>(bounds.height));
    for (auto& [coordinate, chunk] : chunks_) chunk->coordinate = coordinate;
    for (auto y = bounds.y; y < bounds.y + bounds.height; ++y)
        for (auto x = bounds.x; x < bounds.x + bounds.width; ++x)
            journal->observe(x, y, stored_material(x, y));
    object_shard_mutations_ = std::move(journal);
    ++object_shard_mutation_watch_generation_;
}

World::StoredMutationWitness World::stored_mutation_frontier() const noexcept {
    if (!object_shard_mutations_ || object_shard_mutations_->exhausted()) return {};
    return {object_shard_mutation_watch_generation_, object_shard_mutations_->incarnation(),
        object_shard_mutations_->revision()};
}

World::StoredMutationWitness World::stored_mutation_witness(
        std::int64_t x, std::int64_t y) const noexcept {
    if (!object_shard_mutations_ || object_shard_mutations_->exhausted()) return {};
    const auto revision = object_shard_mutations_->witness(x, y);
    if (revision == 0) return {};
    return {object_shard_mutation_watch_generation_, object_shard_mutations_->incarnation(), revision};
}

void World::initialize_settled_discovery() {
    // Replacement is retire-first: construction below may allocate or exhaust the
    // global incarnation space, so no old coordinator may survive such a failure.
    settled_discovery_.reset();
    if (!config_.settled_discovery_enabled) return;
    settled_discovery_ = std::make_unique<soliding::SettledWorldDiscoveryCoordinator>(
        allocate_discovery_incarnation(), config_.settled_discovery_tile_capacity,
        config_.settled_region_connectivity_enabled);
}

soliding::DiscoveryTileKey World::discovery_tile_key(const Address& target) const noexcept {
    const auto activity_x = target.local_x / config_.activity_block_size;
    const auto activity_y = target.local_y / config_.activity_block_size;
    const auto within_x = target.local_x - activity_x * config_.activity_block_size;
    const auto within_y = target.local_y - activity_y * config_.activity_block_size;
    return {
        settled_discovery_ == nullptr ? 0 : settled_discovery_->incarnation(),
        target.chunk.y,
        target.chunk.x,
        activity_y,
        activity_x,
        within_y / 32,
        within_x / 32,
    };
}

soliding::DiscoveryParentKey World::discovery_parent_key(
    ChunkCoord coord, std::size_t activity_index) const noexcept {
    const auto* chunk = find_chunk(coord);
    if (chunk == nullptr || chunk->activity_blocks_per_axis <= 0) return {};
    const auto blocks = static_cast<std::size_t>(chunk->activity_blocks_per_axis);
    return {
        settled_discovery_ == nullptr ? 0 : settled_discovery_->incarnation(),
        coord.y,
        coord.x,
        static_cast<std::int32_t>(activity_index / blocks),
        static_cast<std::int32_t>(activity_index % blocks),
    };
}

bool World::discovery_tile_fully_covered(
    soliding::DiscoveryBounds bounds,
    const std::optional<CoreRange>& coverage) const noexcept {
    if (!coverage.has_value()) return true;
    const auto radius = static_cast<std::int64_t>(config_.maximum_rule_radius);
    if (radius < 0 ||
        bounds.x < std::numeric_limits<std::int64_t>::min() + radius ||
        bounds.y < std::numeric_limits<std::int64_t>::min() + radius ||
        bounds.x > std::numeric_limits<std::int64_t>::max() -
                       static_cast<std::int64_t>(bounds.width - 1U) - radius ||
        bounds.y > std::numeric_limits<std::int64_t>::max() -
                       static_cast<std::int64_t>(bounds.height - 1U) - radius) {
        return false;
    }
    const auto first =
        scheduler_geometry_.core_for_cell(bounds.x - radius, bounds.y - radius);
    const auto last = scheduler_geometry_.core_for_cell(
        bounds.x + static_cast<std::int64_t>(bounds.width - 1U) + radius,
        bounds.y + static_cast<std::int64_t>(bounds.height - 1U) + radius);
    return first.x >= coverage->min_x && first.y >= coverage->min_y &&
           last.x <= coverage->max_x && last.y <= coverage->max_y;
}

std::optional<RectI64> World::checked_discovery_event_observation_rect(
    std::int64_t x, std::int64_t y, std::int32_t radius,
    std::int32_t rule_radius) noexcept {
    if (radius <= 0 || rule_radius < 0) return std::nullopt;
    const auto effect = static_cast<std::int64_t>(radius) + 2;
    const auto halo = static_cast<std::int64_t>(rule_radius);
    if (halo > std::numeric_limits<std::int64_t>::max() - effect)
        return std::nullopt;
    const auto pending = effect + halo;
    if (x < std::numeric_limits<std::int64_t>::min() + pending ||
        x > std::numeric_limits<std::int64_t>::max() - pending ||
        y < std::numeric_limits<std::int64_t>::min() + pending ||
        y > std::numeric_limits<std::int64_t>::max() - pending ||
        pending > (std::numeric_limits<std::int64_t>::max() - 1) / 2) {
        return std::nullopt;
    }
    return RectI64{x - pending, y - pending, pending * 2 + 1, pending * 2 + 1};
}

std::optional<RectI64> World::discovery_event_observation_rect(
    std::int64_t x, std::int64_t y, std::int32_t radius) const noexcept {
    return checked_discovery_event_observation_rect(
        x, y, radius, config_.maximum_rule_radius);
}

std::optional<std::uint64_t> World::discovery_pending_event_count(
    soliding::DiscoveryBounds bounds) const noexcept {
    const auto maximum_x =
        bounds.x + static_cast<std::int64_t>(bounds.width - 1U);
    const auto maximum_y =
        bounds.y + static_cast<std::int64_t>(bounds.height - 1U);
    std::uint64_t count = 0;
    for (const auto& event : pending_explosions_) {
        const auto region =
            discovery_event_observation_rect(event.x, event.y, event.radius);
        if (!region.has_value()) return std::nullopt;
        const auto event_maximum_x = region->x + region->width - 1;
        const auto event_maximum_y = region->y + region->height - 1;
        if (event_maximum_x < bounds.x || maximum_x < region->x ||
            event_maximum_y < bounds.y || maximum_y < region->y) {
            continue;
        }
        if (count == std::numeric_limits<std::uint64_t>::max())
            return std::nullopt;
        ++count;
    }
    return count;
}

std::uint64_t World::discovery_mask_occupancy_count(
    soliding::DiscoveryBounds bounds) const noexcept {
    std::uint64_t count = 0;
    for (std::uint32_t local_y = 0; local_y < bounds.height; ++local_y) {
        for (std::uint32_t local_x = 0; local_x < bounds.width; ++local_x) {
            if (obstacle_at(
                    bounds.x + static_cast<std::int64_t>(local_x),
                    bounds.y + static_cast<std::int64_t>(local_y)) != 0U) {
                ++count;
            }
        }
    }
    return count;
}

soliding::DiscoverySignals World::discovery_signals(
    ChunkCoord coord, std::size_t activity_index,
    soliding::DiscoveryBounds bounds) const noexcept {
    soliding::DiscoverySignals result{};
    const auto* chunk = find_chunk(coord);
    if (chunk == nullptr || activity_index >= chunk->activity_blocks.size()) return result;
    const auto& block = chunk->activity_blocks[activity_index];
    result.witness_complete = true;
    result.healthy = !tick_failed_;
    result.included =
        discovery_tile_fully_covered(bounds, selected_core_region_) &&
        discovery_tile_fully_covered(bounds, applied_core_region_);
    result.active = block.active || block.next_interaction_tick != 0;
    // #63 owns pending-event and transient-mask state through exact bounded
    // witnesses. Do not rediscover either producer by scanning World state here.
    result.pending_event = false;
    result.occupied = false;
    return result;
}

void World::observe_discovery_activity_parent(
    ChunkCoord coord, std::size_t activity_index) noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    const auto* chunk = find_chunk(coord);
    if (chunk == nullptr || activity_index >= chunk->activity_blocks.size()) {
        settled_discovery_->fail();
        return;
    }
    const auto blocks = static_cast<std::size_t>(chunk->activity_blocks_per_axis);
    const auto activity_y = static_cast<std::int32_t>(activity_index / blocks);
    const auto activity_x = static_cast<std::int32_t>(activity_index % blocks);
    const auto block_x = activity_x * config_.activity_block_size;
    const auto block_y = activity_y * config_.activity_block_size;
    const auto block_width = std::min(config_.activity_block_size, config_.chunk_size - block_x);
    const auto block_height = std::min(config_.activity_block_size, config_.chunk_size - block_y);
    for (std::int32_t subtile_y = 0; subtile_y < block_height; subtile_y += 32) {
        for (std::int32_t subtile_x = 0; subtile_x < block_width; subtile_x += 32) {
            const soliding::DiscoveryTileKey key{
                settled_discovery_->incarnation(), coord.y, coord.x,
                activity_y, activity_x, subtile_y / 32, subtile_x / 32};
            const auto handle = settled_discovery_->find_handle(key);
            if (!handle.has_value()) continue;
            const auto previous = settled_discovery_->tile(*handle);
            if (!previous.has_value()) continue;
            auto signals = previous->signals;
            // #62 owns only activity/deadline state. Preserve #58/#63-owned
            // witness/health/inclusion/event/mask signals exactly as last observed;
            // a parent-local activity update must not become a second producer for them.
            signals.active =
                chunk->activity_blocks[activity_index].active ||
                chunk->activity_blocks[activity_index].next_interaction_tick != 0;
            (void)settled_discovery_->observe(
                *handle, signals, soliding::ProducerReason::ActivityOrDeadline, tick_index_);
        }
    }
}

void World::witness_discovery_activity(
    ChunkCoord coord, std::size_t activity_index) noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    const auto* chunk = find_chunk(coord);
    if (chunk == nullptr || activity_index >= chunk->activity_blocks.size()) {
        settled_discovery_->fail();
        return;
    }
    const auto outcome = settled_discovery_->witness_activity(
        discovery_parent_key(coord, activity_index),
        chunk->activity_blocks[activity_index].active);
    if (outcome == soliding::DiscoveryOutcome::Accepted)
        observe_discovery_activity_parent(coord, activity_index);
}

void World::service_discovery_deadlines() noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    for (;;) {
        const auto next = settled_discovery_->next_deadline();
        if (!next.has_value() || next->due_tick > tick_index_) return;
        if (next->parent.world_incarnation != settled_discovery_->incarnation()) {
            settled_discovery_->fail();
            return;
        }
        const ChunkCoord coord{next->parent.chunk_x, next->parent.chunk_y};
        const auto* chunk = find_chunk(coord);
        if (chunk == nullptr ||
            next->parent.activity_x < 0 || next->parent.activity_y < 0 ||
            next->parent.activity_x >= chunk->activity_blocks_per_axis ||
            next->parent.activity_y >= chunk->activity_blocks_per_axis) {
            settled_discovery_->fail();
            return;
        }
        const auto index =
            static_cast<std::size_t>(next->parent.activity_y) *
                static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
            static_cast<std::size_t>(next->parent.activity_x);
        const auto& block = chunk->activity_blocks[index];
        if (block.next_interaction_tick != next->due_tick) {
            settled_discovery_->fail();
            return;
        }
        const auto included = clip_core_range(block_core_range(coord, index), selected_core_region_);
        const bool runnable =
            config_.backend == SimulationBackend::SerialInPlace ||
            (included.min_x <= included.max_x && included.min_y <= included.max_y);
        const auto outcome = runnable
            ? settled_discovery_->mark_deadline_ready(next->parent)
            : settled_discovery_->park_deadline(next->parent);
        if (outcome == soliding::DiscoveryOutcome::Halted ||
            outcome == soliding::DiscoveryOutcome::Invalid) return;
    }
}

void World::register_discovery_chunk(ChunkCoord coord, const Chunk& chunk) noexcept {
    if (settled_discovery_ == nullptr || settled_discovery_->capacity_blocked() ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    const auto chunk_origin_x = coord.x * config_.chunk_size;
    const auto chunk_origin_y = coord.y * config_.chunk_size;
    for (std::int32_t activity_y = 0; activity_y < chunk.activity_blocks_per_axis; ++activity_y) {
        const auto block_y = activity_y * config_.activity_block_size;
        const auto block_height = std::min(config_.activity_block_size,
                                           config_.chunk_size - block_y);
        for (std::int32_t activity_x = 0; activity_x < chunk.activity_blocks_per_axis; ++activity_x) {
            const auto block_x = activity_x * config_.activity_block_size;
            const auto block_width = std::min(config_.activity_block_size,
                                              config_.chunk_size - block_x);
            const auto activity_index = static_cast<std::size_t>(activity_y) *
                static_cast<std::size_t>(chunk.activity_blocks_per_axis) +
                static_cast<std::size_t>(activity_x);
            bool parent_registered = false;
            for (std::int32_t subtile_y = 0; subtile_y < block_height; subtile_y += 32) {
                for (std::int32_t subtile_x = 0; subtile_x < block_width; subtile_x += 32) {
                    const soliding::DiscoveryBounds bounds{
                        chunk_origin_x + block_x + subtile_x,
                        chunk_origin_y + block_y + subtile_y,
                        static_cast<std::uint32_t>(std::min(32, block_width - subtile_x)),
                        static_cast<std::uint32_t>(std::min(32, block_height - subtile_y)),
                    };
                    const soliding::DiscoveryTileKey key{
                        settled_discovery_->incarnation(), coord.y, coord.x,
                        activity_y, activity_x, subtile_y / 32, subtile_x / 32,
                    };
                    auto signals = discovery_signals(coord, activity_index, bounds);
                    const auto requested_included =
                        discovery_tile_fully_covered(bounds, selected_core_region_);
                    const auto applied_included =
                        discovery_tile_fully_covered(bounds, applied_core_region_);
                    const auto mask_occupancy =
                        discovery_mask_occupancy_count(bounds);
                    const auto pending_events =
                        discovery_pending_event_count(bounds);
                    if (!pending_events.has_value()) {
                        settled_discovery_->note_global_fence();
                        settled_discovery_->fail();
                        return;
                    }
                    const auto outcome = settled_discovery_->register_tile(
                        key, bounds, config_.ambient_temperature, signals, tick_index_,
                        mask_occupancy, *pending_events,
                        requested_included, applied_included);
                    if (outcome == soliding::DiscoveryOutcome::Capacity ||
                        outcome == soliding::DiscoveryOutcome::Halted) return;
                    if (!parent_registered) {
                        const auto& block = chunk.activity_blocks[activity_index];
                        const auto parent_outcome = settled_discovery_->register_activity_parent(
                            discovery_parent_key(coord, activity_index),
                            block.active, block.next_interaction_tick);
                        if (parent_outcome == soliding::DiscoveryOutcome::Capacity ||
                            parent_outcome == soliding::DiscoveryOutcome::Halted ||
                            parent_outcome == soliding::DiscoveryOutcome::Invalid) return;
                        parent_registered = true;
                    }
                }
            }
        }
    }
}

soliding::DiscoveryCell World::read_discovery_cell(
    const void* context, std::int64_t x, std::int64_t y) {
    const auto& world = *static_cast<const World*>(context);
    const auto target = world.address(x, y);
    const auto* chunk = world.find_chunk(target.chunk);
    if (chunk == nullptr) return {0, 0, 0, world.config_.ambient_temperature, false};
    const auto& cell = chunk->cells[target.index];
    const auto temperature = chunk->temperatures == nullptr
        ? world.config_.ambient_temperature : (*chunk->temperatures)[target.index];
    return {
        static_cast<std::uint16_t>(cell.material_value()),
        cell.state_a_value(),
        cell.state_b_value(),
        temperature,
        world.obstacle_at(x, y) != 0U,
    };
}

soliding::DiscoverySignals World::read_discovery_signals(
    const void* context, soliding::DiscoveryTileKey key,
    soliding::DiscoveryBounds bounds, soliding::DiscoverySignals previous) {
    (void)bounds;
    const auto& world = *static_cast<const World*>(context);
    const ChunkCoord coord{key.chunk_x, key.chunk_y};
    const auto* chunk = world.find_chunk(coord);
    if (chunk == nullptr) return {};
    const auto activity_index =
        static_cast<std::size_t>(key.activity_y) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
        static_cast<std::size_t>(key.activity_x);
    if (activity_index >= chunk->activity_blocks.size()) return {};

    // #61 payload service may refresh the affected tile's health/activity only.
    // #63 owns mask/event/inclusion state and those exact witnesses must never be
    // recomputed here from resident World containers.
    auto signals = previous;
    signals.witness_complete = true;
    signals.healthy = !world.tick_failed_;
    const auto& block = chunk->activity_blocks[activity_index];
    signals.active = block.active || block.next_interaction_tick != 0;
    return signals;
}

bool World::settled_discovery_enabled() const noexcept { return settled_discovery_ != nullptr; }
std::uint64_t World::settled_discovery_incarnation() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->incarnation();
}
std::size_t World::settled_discovery_tile_count() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->size();
}
std::size_t World::settled_discovery_pending() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->pending();
}
std::optional<soliding::WorldDiscoveryTileSnapshot> World::settled_discovery_tile(
    std::size_t index) const noexcept {
    return settled_discovery_ == nullptr ? std::nullopt : settled_discovery_->tile(index);
}
soliding::WorldDiscoveryMetrics World::settled_discovery_producer_metrics() const noexcept {
    return settled_discovery_ == nullptr ? soliding::WorldDiscoveryMetrics{}
                                         : settled_discovery_->producer_metrics();
}
soliding::DiscoveryMetrics World::settled_discovery_journal_metrics() const noexcept {
    return settled_discovery_ == nullptr ? soliding::DiscoveryMetrics{}
                                         : settled_discovery_->journal_metrics();
}
soliding::DiscoveryCoverageState World::settled_discovery_coverage_state(
    std::int64_t x, std::int64_t y) const noexcept {
    if (tick_failed_) return soliding::DiscoveryCoverageState::Failed;
    const auto target = address(x, y);
    if (find_chunk(target.chunk) == nullptr)
        return soliding::DiscoveryCoverageState::NotResident;
    if (settled_discovery_ == nullptr)
        return soliding::DiscoveryCoverageState::ResidentUntracked;
    if (settled_discovery_->capacity_blocked())
        return soliding::DiscoveryCoverageState::CapacityRefused;
    if (settled_discovery_->halted() != soliding::DiscoveryHalt::None)
        return soliding::DiscoveryCoverageState::Failed;
    const auto handle =
        settled_discovery_->find_handle(discovery_tile_key(target));
    if (!handle.has_value())
        return soliding::DiscoveryCoverageState::ResidentUntracked;
    return settled_discovery_->coverage_state(*handle);
}
soliding::DiscoveryHalt World::settled_discovery_halted() const noexcept {
    return settled_discovery_ == nullptr ? soliding::DiscoveryHalt::None
                                         : settled_discovery_->halted();
}
bool World::settled_discovery_capacity_blocked() const noexcept {
    return settled_discovery_ != nullptr && settled_discovery_->capacity_blocked();
}
std::size_t World::settled_discovery_storage_bytes() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->storage_bytes();
}
std::size_t World::advance_settled_discovery(std::size_t budget) {
    if (settled_discovery_ == nullptr) return 0;
    return settled_discovery_->advance(
        tick_index_, budget, this, &World::read_discovery_cell,
        &World::read_discovery_signals);
}
std::size_t World::advance_settled_regions(std::size_t budget) noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->advance_regions(budget);
}
std::size_t World::settled_region_count() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->region_count();
}
std::optional<soliding::SettledRegionSnapshot> World::settled_region(
    std::size_t slot) const noexcept {
    return settled_discovery_ == nullptr ? std::nullopt : settled_discovery_->region(slot);
}
soliding::SettledRegionMetrics World::settled_region_metrics() const noexcept {
    return settled_discovery_ == nullptr ? soliding::SettledRegionMetrics{}
                                         : settled_discovery_->region_metrics();
}
soliding::RegionRefusal World::settled_region_refusal() const noexcept {
    return settled_discovery_ == nullptr ? soliding::RegionRefusal::None
                                         : settled_discovery_->region_refusal();
}
std::size_t World::settled_region_storage_bytes() const noexcept {
    return settled_discovery_ == nullptr ? 0 : settled_discovery_->region_storage_bytes();
}

void World::dirty_discovery_cell(std::int64_t x, std::int64_t y,
                                 soliding::ProducerReason reason) noexcept {
    if (settled_discovery_ == nullptr) return;
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) return;
    const auto activity_index =
        static_cast<std::size_t>(target.local_y / config_.activity_block_size) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
        static_cast<std::size_t>(target.local_x / config_.activity_block_size);
    const auto handle = settled_discovery_->find_handle(discovery_tile_key(target));
    if (handle.has_value())
        (void)settled_discovery_->notify_payload(*handle, reason, tick_index_);
    witness_discovery_activity(target.chunk, activity_index);
}

void World::fence_discovery(soliding::ProducerReason reason) noexcept {
    if (settled_discovery_ == nullptr) return;
    settled_discovery_->note_global_fence();
    const auto count = settled_discovery_->size();
    for (std::size_t index = 0; index < count; ++index) {
        const auto handle = settled_discovery_->handle_at(index);
        if (!handle.has_value()) return;
        (void)settled_discovery_->dirty(*handle, reason, tick_index_);
    }
}

void World::witness_discovery_mask_cell(
    std::int64_t x, std::int64_t y, bool add_occupancy) noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) {
        return;
    }
    const auto handle =
        settled_discovery_->find_handle(discovery_tile_key(address(x, y)));
    if (!handle.has_value()) return;
    (void)settled_discovery_->witness_mask(
        *handle, add_occupancy, tick_index_);
}

bool World::witness_discovery_rect(
    RectI64 region, soliding::ProducerReason reason, int delta) noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None ||
        region.width <= 0 || region.height <= 0) {
        return settled_discovery_ == nullptr ||
               settled_discovery_->halted() == soliding::DiscoveryHalt::None;
    }
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1)) {
        settled_discovery_->note_global_fence();
        settled_discovery_->fail();
        return false;
    }

    const auto maximum_x = region.x + region.width - 1;
    const auto maximum_y = region.y + region.height - 1;
    const auto logical_position_limit =
        std::max<std::size_t>(64U, settled_discovery_->capacity() * 64U);
    std::size_t logical_positions = 0;

    auto axis_end = [this](std::int64_t coordinate, std::int32_t local) noexcept {
        const auto block_start =
            (local / config_.activity_block_size) * config_.activity_block_size;
        const auto within = local - block_start;
        const auto subtile_start = block_start + (within / 32) * 32;
        const auto local_end = std::min({
            subtile_start + 31,
            block_start + config_.activity_block_size - 1,
            config_.chunk_size - 1,
        });
        const auto delta_to_end =
            static_cast<std::int64_t>(local_end - local);
        if (coordinate > std::numeric_limits<std::int64_t>::max() - delta_to_end)
            return std::numeric_limits<std::int64_t>::max();
        return coordinate + delta_to_end;
    };

    auto current_y = region.y;
    for (;;) {
        auto current_x = region.x;
        for (;;) {
            if (++logical_positions > logical_position_limit) {
                // A huge sparse rectangle could otherwise make observation work
                // proportional to absent address space. Fail-close the observer
                // rather than inventing an unbounded overflow structure or scan.
                settled_discovery_->note_global_fence();
                settled_discovery_->fail();
                return false;
            }

            const auto target = address(current_x, current_y);
            const auto handle =
                settled_discovery_->find_handle(discovery_tile_key(target));
            if (handle.has_value()) {
                soliding::DiscoveryOutcome outcome = soliding::DiscoveryOutcome::Invalid;
                if (reason == soliding::ProducerReason::TransientMask && delta == 0) {
                    outcome = settled_discovery_->witness_mask_reconfiguration(
                        *handle, tick_index_);
                } else if (reason == soliding::ProducerReason::PendingEvent &&
                           (delta == 1 || delta == -1)) {
                    outcome = settled_discovery_->witness_event(
                        *handle, delta > 0, tick_index_);
                } else {
                    settled_discovery_->note_global_fence();
                    settled_discovery_->fail();
                    return false;
                }
                if (outcome == soliding::DiscoveryOutcome::Halted ||
                    outcome == soliding::DiscoveryOutcome::Invalid) {
                    return false;
                }
            }

            const auto x_end = axis_end(current_x, target.local_x);
            if (x_end >= maximum_x) break;
            current_x = x_end + 1;
        }

        const auto row = address(region.x, current_y);
        const auto y_end = axis_end(current_y, row.local_y);
        if (y_end >= maximum_y) break;
        current_y = y_end + 1;
    }
    return true;
}

void World::reconcile_discovery_inclusion() noexcept {
    if (settled_discovery_ == nullptr ||
        settled_discovery_->halted() != soliding::DiscoveryHalt::None) {
        return;
    }
    const auto count = settled_discovery_->size();
    for (std::size_t index = 0; index < count; ++index) {
        const auto handle = settled_discovery_->handle_at(index);
        if (!handle.has_value()) {
            settled_discovery_->fail();
            return;
        }
        const auto current = settled_discovery_->tile(*handle);
        if (!current.has_value()) return;
        const auto requested =
            discovery_tile_fully_covered(current->summary.bounds, selected_core_region_);
        const auto applied =
            discovery_tile_fully_covered(current->summary.bounds, applied_core_region_);
        const auto outcome = settled_discovery_->witness_inclusion(
            *handle, requested, applied, tick_index_);
        if (outcome == soliding::DiscoveryOutcome::Halted ||
            outcome == soliding::DiscoveryOutcome::Invalid) {
            return;
        }
    }
}

const PhysicsTotals* World::physics_diagnostics() const noexcept { return physics_totals_.get(); }

void World::record_physics(PhysicsEvent kind, Material source, Material target,
    std::int64_t dx, std::int64_t dy, JobEffects* effects, std::uint64_t count) noexcept {
    if (physics_totals_ == nullptr || !physics_counting_) return;
    static_assert(kMaterialCapacity <= 1024U);
    const auto key = physics_event_key(kind, static_cast<std::uint16_t>(source),
                                     static_cast<std::uint16_t>(target), dx, dy);
    if (effects != nullptr) effects->physics->add(key, count);
    else physics_totals_->add(key, count);
}

RenderPublishResult RenderSnapshotExchange::publish(World& world, bool wide) {
    const std::size_t channels = wide ? 4U : 2U;
    world.require_healthy();
    if (!wide && world.needs_wide_snapshot())
        throw std::invalid_argument("wide materials require a four-channel render snapshot");
    auto& state = *state_;
    std::scoped_lock lock(state.mutex);

    std::size_t required_patches = 0;
    std::size_t required_bytes = 0;
    bool byte_count_overflow = false;
    for (const auto& [coord, chunk] : world.chunks_) {
        (void)coord;
        if (!chunk->dirty) continue;
        ++required_patches;
        const auto width = static_cast<std::size_t>(chunk->dirty_max_x -
                                                    chunk->dirty_min_x + 1);
        const auto height = static_cast<std::size_t>(chunk->dirty_max_y -
                                                     chunk->dirty_min_y + 1);
        if (width > std::numeric_limits<std::size_t>::max() / channels) {
            byte_count_overflow = true;
            continue;
        }
        const auto stride = width * channels;
        if (height > std::numeric_limits<std::size_t>::max() / stride) {
            byte_count_overflow = true;
            continue;
        }
        const auto patch_bytes = height * stride;
        if (required_bytes > std::numeric_limits<std::size_t>::max() - patch_bytes) {
            byte_count_overflow = true;
            continue;
        }
        required_bytes += patch_bytes;
    }

    if (required_patches == 0) {
        return {RenderPublishStatus::NoChanges, state.next_serial, 0, 0};
    }
    if (byte_count_overflow ||
        required_patches > state.patch_capacity_per_slot ||
        required_bytes > state.byte_capacity_per_slot) {
        ++state.capacity_failure_count;
        return {RenderPublishStatus::CapacityExceeded, state.next_serial, required_patches,
                byte_count_overflow ? std::numeric_limits<std::size_t>::max()
                                    : required_bytes};
    }

    std::optional<std::size_t> selected_slot;
    for (std::size_t index = 0; index < state.slots.size(); ++index) {
        const auto& candidate = state.slots[index];
        if (candidate.lease_count != 0) continue;
        if (!selected_slot.has_value() ||
            candidate.serial < state.slots[*selected_slot].serial) {
            selected_slot = index;
        }
    }
    if (!selected_slot.has_value()) {
        ++state.backpressure_count;
        return {RenderPublishStatus::Backpressure, state.next_serial, required_patches,
                required_bytes};
    }

    state.dirty_coordinate_scratch.clear();
    for (const auto& [coord, chunk] : world.chunks_) {
        if (chunk->dirty) state.dirty_coordinate_scratch.push_back(coord);
    }
    std::sort(state.dirty_coordinate_scratch.begin(),
              state.dirty_coordinate_scratch.end());

    auto& slot = state.slots[*selected_slot];
    std::size_t byte_offset = 0;
    for (std::size_t patch_index = 0;
         patch_index < state.dirty_coordinate_scratch.size(); ++patch_index) {
        const auto coord = state.dirty_coordinate_scratch[patch_index];
        auto* chunk = world.find_chunk(coord);
        if (chunk == nullptr || !chunk->dirty) {
            throw std::logic_error("dirty snapshot source changed during publication");
        }
        const auto width = static_cast<std::size_t>(chunk->dirty_max_x -
                                                    chunk->dirty_min_x + 1);
        const auto height = static_cast<std::size_t>(chunk->dirty_max_y -
                                                     chunk->dirty_min_y + 1);
        const auto stride = width * channels;
        slot.patches[patch_index] = RenderSnapshotPatch{
            {coord.x * world.config_.chunk_size + chunk->dirty_min_x,
             coord.y * world.config_.chunk_size + chunk->dirty_min_y,
             static_cast<std::int64_t>(width),
             static_cast<std::int64_t>(height)},
            byte_offset,
            stride,
        };

        byte_offset += height * stride;
    }
    // Every patch has its own bytes, so the World's workers, idle between ticks, may take
    // one each. A few small ones are not worth waking them for.
    using Slot = std::remove_reference_t<decltype(slot)>;
    struct Copy { const World& world; const std::vector<ChunkCoord>& chunks; Slot& slot; } copy{world, state.dirty_coordinate_scratch, slot};
    const auto take = [](void* context, std::size_t patch_index) noexcept {
        const auto& [world, chunks, slot] = *static_cast<Copy*>(context);
        const auto* chunk = world.find_chunk(chunks[patch_index]);
        const auto& patch = slot.patches[patch_index];
        const auto width = static_cast<std::size_t>(patch.world_rect.width), height = static_cast<std::size_t>(patch.world_rect.height);
        const auto size = static_cast<std::size_t>(world.config_.chunk_size);
        const auto bytes = patch.stride_bytes / width;
        for (std::size_t row = 0; row < height; ++row) {
            const auto* cell = chunk->cells.data() + (static_cast<std::size_t>(chunk->dirty_min_y) + row) * size + static_cast<std::size_t>(chunk->dirty_min_x);
            auto* output = slot.cells.data() + patch.data_offset + row * patch.stride_bytes;
            for (std::size_t column = 0; column < width; ++column, ++cell) {
                if (bytes == 4U) {
                    output[column * bytes + 2U] = static_cast<std::uint8_t>(static_cast<std::uint16_t>(cell->material_value()) >> 8U);
                    // Erasing a cell must restore the exact bytes of a sparse full refresh.
                    output[column * bytes + 3U] = cell->material_value() == Material::Empty ? 0U : 255U;
                }
                output[column * bytes] = static_cast<std::uint8_t>(cell->material_value());
                output[column * bytes + 1U] = world.render_visual_state(cell->material_value(), cell->state_a_value(), cell->state_b_value());
            }
        }
        // BW-001: in-flight parcels are presentation-only overlays of owned state.
        world.overlay_ballistic_render(patch.world_rect,
            std::span<std::uint8_t>(slot.cells.data() + patch.data_offset, height * patch.stride_bytes), patch.stride_bytes, bytes);
    };
    if (required_bytes < 262'144U || required_patches < 4U || !world.run_owner_tasks(required_patches, &copy, take))
        for (std::size_t patch_index = 0; patch_index < required_patches; ++patch_index) take(&copy, patch_index);

    // Dirty state is acknowledged only after every byte has been captured.
    for (const auto coord : state.dirty_coordinate_scratch) {
        auto* chunk = world.find_chunk(coord);
        if (chunk != nullptr) chunk->dirty = false;
    }

    slot.patch_count = required_patches;
    slot.byte_count = required_bytes;
    slot.tick = world.tick_index_;
    slot.serial = ++state.next_serial;
    state.latest_slot = selected_slot;
    state.patch_high_water = std::max(state.patch_high_water, required_patches);
    state.byte_high_water = std::max(state.byte_high_water, required_bytes);
    return {RenderPublishStatus::Published, slot.serial, required_patches, required_bytes};
}

std::size_t ChunkCoordHash::operator()(const ChunkCoord& coord) const noexcept {
    const auto x = mix64(static_cast<std::uint64_t>(coord.x));
    const auto y = mix64(static_cast<std::uint64_t>(coord.y));
    return static_cast<std::size_t>(x ^ std::rotl(y, 29));
}

const WorldConfig& World::config() const noexcept { return config_; }

WorkerPoolDiagnostics World::worker_pool_diagnostics() const noexcept {
    WorkerPoolDiagnostics result;
    result.task_completion_barrier = config_.pubpres_task_completion_barrier;
    if (parallel_ && parallel_->pool) {
        result.completed_dispatches = parallel_->pool->completed_dispatches();
        result.completed_tasks = parallel_->pool->completed_tasks();
    }
    return result;
}
SimulationBackend World::backend() const noexcept { return config_.backend; }

inline World::Address World::address(std::int64_t x, std::int64_t y) const noexcept {
    if (chunk_shift_ >= 0) {
        // Power-of-two chunks: C++20 arithmetic shift is floor division and
        // the mask is the non-negative remainder, for every int64 coordinate.
        const auto mask = static_cast<std::int64_t>(config_.chunk_size) - 1;
        const auto local_x = static_cast<std::int32_t>(x & mask);
        const auto local_y = static_cast<std::int32_t>(y & mask);
        return {
            {x >> chunk_shift_, y >> chunk_shift_},
            local_x,
            local_y,
            (static_cast<std::size_t>(local_y) << static_cast<unsigned>(chunk_shift_)) +
                static_cast<std::size_t>(local_x),
        };
    }
    const auto chunk_x = floor_div(x, config_.chunk_size);
    const auto chunk_y = floor_div(y, config_.chunk_size);
    const auto local_x = positive_mod(x, config_.chunk_size);
    const auto local_y = positive_mod(y, config_.chunk_size);
    return {
        {chunk_x, chunk_y},
        local_x,
        local_y,
        static_cast<std::size_t>(local_y) * static_cast<std::size_t>(config_.chunk_size) +
            static_cast<std::size_t>(local_x),
    };
}

inline World::Chunk* World::find_chunk(ChunkCoord coord) noexcept {
    return const_cast<Chunk*>(static_cast<const World*>(this)->find_chunk(coord));
}

inline const World::Chunk* World::find_chunk(ChunkCoord coord) const noexcept {
    // Unsigned offsets reject both sides of the window in one comparison.
    const auto dx = static_cast<std::uint64_t>(coord.x - chunk_directory_x_);
    const auto dy = static_cast<std::uint64_t>(coord.y - chunk_directory_y_);
    if (dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
        dy < static_cast<std::uint64_t>(chunk_directory_height_)) [[likely]]
        return chunk_directory_[dy * static_cast<std::uint64_t>(chunk_directory_width_) + dx];
    return find_chunk_outside_directory(coord);
}

const World::Chunk* World::find_chunk_outside_directory(ChunkCoord coord) const noexcept {
    const auto found = chunks_.find(coord);
    return found == chunks_.end() ? nullptr : found->second.get();
}

inline Material World::material_at(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? Material::Empty : chunk->cells[target.index].material_value();
}

void World::cover_chunk_directory(ChunkCoord first, ChunkCoord last) {
    // Grow the window to the union of the current window and [first, last]
    // plus a one-chunk halo, then rebuild it from chunks_. Setup-time only
    // (reserve_region); a window larger than the bounded slot budget is
    // simply not installed and the hash map keeps serving every lookup.
    auto min_x = first.x - 1, min_y = first.y - 1, max_x = last.x + 1, max_y = last.y + 1;
    if (chunk_directory_width_ > 0) {
        min_x = std::min(min_x, chunk_directory_x_);
        min_y = std::min(min_y, chunk_directory_y_);
        max_x = std::max(max_x, chunk_directory_x_ + chunk_directory_width_ - 1);
        max_y = std::max(max_y, chunk_directory_y_ + chunk_directory_height_ - 1);
    }
    const auto width = max_x - min_x + 1, height = max_y - min_y + 1;
    const auto budget = static_cast<std::int64_t>(
        std::max<std::size_t>(4096U, 4U * config_.maximum_chunk_count));
    if (width <= 0 || height <= 0 || width > budget || height > budget / width) return;
    if (width == chunk_directory_width_ && height == chunk_directory_height_ &&
        min_x == chunk_directory_x_ && min_y == chunk_directory_y_) return;
    std::vector<Chunk*> directory(static_cast<std::size_t>(width * height), nullptr);
    for (const auto& [coord, chunk] : chunks_) {
        if (coord.x < min_x || coord.x > max_x || coord.y < min_y || coord.y > max_y) continue;
        directory[static_cast<std::size_t>((coord.y - min_y) * width + (coord.x - min_x))] = chunk.get();
    }
    chunk_directory_ = std::move(directory);
    chunk_directory_x_ = min_x;
    chunk_directory_y_ = min_y;
    chunk_directory_width_ = width;
    chunk_directory_height_ = height;
}

World::Chunk& World::ensure_chunk(ChunkCoord coord) {
    if (wave_ != nullptr && !wave_chunk_coordinate_fits(coord, config_.chunk_size))
        throw std::overflow_error("wave_flow chunk leaves no signed-coordinate halo headroom");
    if (auto* existing = find_chunk(coord); existing != nullptr) return *existing;
    if (chunks_.size() >= config_.maximum_chunk_count) {
        throw std::runtime_error("maximum chunk capacity exhausted");
    }
    // Admit traversal capacity before publishing another resident chunk. This
    // grows geometrically for direct edits; reserve_region admits it in bulk.
    reserve_resident_order(chunks_.size() + 1U);
    auto chunk = std::make_unique<Chunk>(config_.chunk_size, config_.activity_block_size);
    chunk->coordinate = coord;
    if (pressure_ != nullptr) {
        chunk->pressure = std::make_unique<PressureChunk>(chunk->cells.size(), pressure_->cache != nullptr,
            pressure_->cache != nullptr && pressure_->cache->dormant);
        chunk->pressure->coordinate = coord;
        if (config_.pressure_bulk_transport) chunk->pressure->fall.assign(chunk->cells.size(), 0U);
        if (pressure_->cache != nullptr) pressure_->cache->cold();
    }
    if (inertial_enabled_) chunk->inertial = std::make_unique<std::vector<InertialSlot>>(chunk->cells.size());
    if (wave_ != nullptr) chunk->wave = std::make_unique<WaveChunk>(chunk->cells.size(), static_cast<std::size_t>(config_.chunk_size),
        config_.wave_flow.flux_smoothing != 0, config_.wave_flow.hybrid.enabled != 0);
    if (granular_arrival_enabled_) {
        if (chunk->cells.size() > (std::numeric_limits<std::size_t>::max()-granular_arrival_storage_bytes_)/sizeof(std::uint64_t))
            throw std::runtime_error("arrival witness storage capacity overflow");
        chunk->granular_arrivals = std::make_unique<std::vector<std::uint64_t>>(chunk->cells.size(), 0);
    }
    const auto [iterator, inserted] = chunks_.try_emplace(coord, std::move(chunk));
    if (inserted) {
        resident_order_stale_ = true;
        const auto dx = static_cast<std::uint64_t>(coord.x - chunk_directory_x_);
        const auto dy = static_cast<std::uint64_t>(coord.y - chunk_directory_y_);
        if (dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
            dy < static_cast<std::uint64_t>(chunk_directory_height_))
            chunk_directory_[dy * static_cast<std::uint64_t>(chunk_directory_width_) + dx] =
                iterator->second.get();
    }
    if (inserted && iterator->second->granular_arrivals)
        granular_arrival_storage_bytes_ += iterator->second->granular_arrivals->size()*sizeof(std::uint64_t);
    if (inserted) register_discovery_chunk(coord, *iterator->second);
    if (tick_in_progress_) ++tick_chunk_allocations_;
    return *iterator->second;
}

void World::ensure_temperature_field(Chunk& chunk) {
    if (chunk.temperatures != nullptr) return;
    chunk.temperatures = std::make_unique<std::vector<std::int16_t>>(
        chunk.cells.size(), config_.ambient_temperature);
    if (tick_in_progress_) ++tick_temperature_field_allocations_;
}

Material World::get(std::int64_t x, std::int64_t y) const noexcept {
    if (obstacle_at(x, y) != 0U) return Material::Wall;
    return material_at(x, y);
}

bool World::granular_sample_stable(std::int64_t sx, std::int64_t sy,
                                    bool include_transient_obstacles) const noexcept {
    const auto material_at = [this, include_transient_obstacles](std::int64_t x, std::int64_t y) {
        return include_transient_obstacles ? get(x, y) : this->material_at(x, y);
    };
    const auto material = material_at(sx, sy);
    if (MaterialRules::is_hard_surface(material)) return true;
    if (!MaterialRules::supports_granular_load(material)) return false;
    const auto a = address(sx, sy);
    const auto* chunk = find_chunk(a.chunk);
    if (chunk && config_.backend == SimulationBackend::PhasedInPlace &&
        selected_core_region_) {
        const auto block_x = a.local_x / config_.activity_block_size;
        const auto block_y = a.local_y / config_.activity_block_size;
        const auto block_index = static_cast<std::size_t>(block_y) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
            static_cast<std::size_t>(block_x);
        const auto core = scheduler_geometry_.core_for_cell(sx, sy);
        // Active work outside the selected region is paused work, not a
        // settled structure. Sleeping blocks remain eligible support.
        if (chunk->activity_blocks[block_index].active && !selected_core(core)) {
            return false;
        }
    }
    // A transported/newly transformed grain cannot immediately bear a
    // sampled owner. This reads the most recently completed tick.
    return chunk && (tick_index_ == 0 ||
        chunk->cells[a.index].epoch_value() != update_epoch_);
}

bool World::granular_support_at(std::int64_t x, std::int64_t y, bool side,
                                bool include_transient_obstacles) const noexcept {
    const auto material_at = [this, include_transient_obstacles](std::int64_t sx,
                                                                 std::int64_t sy) {
        return include_transient_obstacles ? get(sx, sy) : this->material_at(sx, sy);
    };
    const auto stable = [this, include_transient_obstacles](std::int64_t sx, std::int64_t sy) {
        return granular_sample_stable(sx, sy, include_transient_obstacles);
    };
    if (!MaterialRules::supports_granular_load(material_at(x, y)) || !stable(x, y)) return false;
    int below = 0;
    for (int dy = 0; dy <= 2; ++dy)
        for (int dx = -1; dx <= 1; ++dx) below += stable(x + dx, y + dy);
    if (below < config_.interaction_policy.downward_support_cells) return false;
    if (!side) return true;
    int around = 0;
    for (int dy = -1; dy <= 1; ++dy)
        for (int dx = -1; dx <= 1; ++dx) around += stable(x + dx, y + dy);
    return around >= config_.interaction_policy.side_support_cells;
}

World::GranularContactAdmission World::granular_contact_admission_at(
    std::int64_t source_x, std::int64_t source_y,
    double outward_x, double outward_y) const noexcept {
    GranularContactAdmission result;
    using Refusal = GranularAdmissionRefusal;
    if (has_failed()) { result.refusal_reason=Refusal::FailedWorld; return result; }
    constexpr auto minimum=std::numeric_limits<std::int64_t>::min()+4;
    constexpr auto maximum=std::numeric_limits<std::int64_t>::max()-4;
    const double extent=std::max(std::abs(outward_x),std::abs(outward_y));
    if (!std::isfinite(outward_x) || !std::isfinite(outward_y) || extent==0 ||
        source_x<minimum || source_x>maximum || source_y<minimum || source_y>maximum) {
        result.refusal_reason=Refusal::Invalid; return result;
    }
    const double ray_x=outward_x/extent,ray_y=outward_y/extent;
    for (std::uint8_t depth=1;depth<=2;++depth) {
        const auto dx=static_cast<std::int8_t>(std::round(depth*ray_x));
        const auto dy=static_cast<std::int8_t>(std::round(depth*ray_y));
        bool free=true;
        for (int y=-1;y<=2 && free;++y) for (int x=-1;x<=1;++x) {
            ++result.geometry_mask_checks; ++result.mask_checks;
            if (obstacle_at(source_x+dx+x,source_y+dy+y)!=0) { free=false; break; }
        }
        if (free) { result.selected_depth=depth; result.witness_dx=dx; result.witness_dy=dy; break; }
    }
    if (!result.selected_depth) { result.refusal_reason=Refusal::NoMaskFreeWitness; return result; }
    // Check one straight closed-square supercover, including corner-only
    // touches. Integer crossing comparisons are exact for the bounded offsets.
    const auto check=[&](int dx,int dy) {
        ++result.path_checks; ++result.mask_checks;
        const bool source=dx==0 && dy==0;
        const auto x=source_x+dx,y=source_y+dy;
        if (obstacle_at(x,y)!=0) {
            result.refusal_reason=source ? Refusal::SourceMasked:Refusal::PathMasked; return false;
        }
        if (!MaterialRules::supports_granular_load(material_at(x,y))) {
            result.refusal_reason=source ? Refusal::SourceNonCapable:Refusal::PathNonCapable; return false;
        }
        if (!granular_sample_stable(x,y,false)) {
            result.refusal_reason=source ? Refusal::SourceUnstable:Refusal::PathUnstable; return false;
        }
        return true;
    };
    if (!check(0,0)) return result;
    const int ax=std::abs(static_cast<int>(result.witness_dx)),ay=std::abs(static_cast<int>(result.witness_dy));
    const int sx=result.witness_dx<0 ? -1:1,sy=result.witness_dy<0 ? -1:1;
    int ix=0,iy=0,x=0,y=0;
    while(ix<ax || iy<ay) {
        const int tx=(2*ix+1)*ay,ty=(2*iy+1)*ax;
        if (ix==ax || (iy<ay && tx>ty)) {
            y+=sy; ++iy; if(!check(x,y)) return result;
        } else if (iy==ay || tx<ty) {
            x+=sx; ++ix; if(!check(x,y)) return result;
        } else {
            if (!check(x+sx,y) || !check(x,y+sy)) return result;
            x+=sx; y+=sy; ++ix; ++iy; if(!check(x,y)) return result;
        }
    }
    ++result.shared_witness_calls;
    result.admitted=granular_support_at(source_x+result.witness_dx,source_y+result.witness_dy,true,false);
    if (!result.admitted) result.refusal_reason=Refusal::Packing;
    return result;
}

World::MaterialBlock World::stored_block(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return {chunk ? chunk->cells.data() : nullptr, x - target.local_x, y - target.local_y,
            static_cast<std::uint32_t>(config_.chunk_size)};
}

Material World::stored_material(std::int64_t x, std::int64_t y) const noexcept {
    return material_at(x, y);
}

World::StoredPayload World::stored_payload(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) return {Material::Empty, 0, 0, config_.ambient_temperature};
    const auto& cell = chunk->cells[target.index];
    return {cell.material_value(), cell.state_a_value(), cell.state_b_value(),
            chunk->temperatures == nullptr ? config_.ambient_temperature : (*chunk->temperatures)[target.index]};
}

bool World::copy_stored_authoring_row(std::int64_t x, std::int64_t y,
    std::span<Material> materials, std::span<std::uint16_t> bodies) const noexcept {
    const auto count = materials.size();
    if (tick_failed_ || tick_in_progress_ || count == 0 || count > 4096U ||
        bodies.size() != count ||
        x > std::numeric_limits<std::int64_t>::max() - static_cast<std::int64_t>(count - 1U))
        return false;

    // Walk resident chunk-row runs, including the same Empty value as
    // stored_material for missing chunks. Chunk storage may have state/epoch
    // bits, so copy decoded material values, not the raw cell bytes.
    std::size_t processed = 0;
    while (processed < count) {
        const auto first = address(x + static_cast<std::int64_t>(processed), y);
        const auto* chunk = find_chunk(first.chunk);
        const auto run = std::min(count - processed,
            static_cast<std::size_t>(config_.chunk_size - first.local_x));
        auto* out = materials.data() + processed;
        if (chunk == nullptr) {
            std::fill_n(out, run, Material::Empty);
        } else {
            for (std::size_t i = 0; i < run; ++i)
                out[i] = chunk->cells[first.index + i].material_value();
        }
        processed += run;
    }

    // Intersect the requested row with the authoritative dense actor mask.
    // Unsigned subtraction is well-defined even for opposite int64 extremes;
    // only narrow a distance after proving it fits the bounded row/domain.
    std::fill(bodies.begin(), bodies.end(), std::uint16_t{0});
    const auto& mask = *transient_obstacles_;
    if (mask.region.width <= 0 || mask.region.height <= 0 ||
        y < mask.region.y) return true;
    const auto local_y = static_cast<std::uint64_t>(y) -
                         static_cast<std::uint64_t>(mask.region.y);
    if (local_y >= static_cast<std::uint64_t>(mask.region.height)) return true;
    std::size_t leading = 0;
    if (x < mask.region.x) {
        const auto gap = static_cast<std::uint64_t>(mask.region.x) -
                         static_cast<std::uint64_t>(x);
        if (gap >= count) return true;
        leading = static_cast<std::size_t>(gap);
    }
    const auto first_x = x + static_cast<std::int64_t>(leading);
    const auto local_x = static_cast<std::uint64_t>(first_x) -
                         static_cast<std::uint64_t>(mask.region.x);
    const auto width = static_cast<std::uint64_t>(mask.region.width);
    if (local_x >= width) return true;
    // configure_transient_obstacles already checks width*height against
    // size_t and provisions body_ids. Retain the scalar query's bounds guard.
    const auto first_index = static_cast<std::size_t>(local_y * width + local_x);
    if (first_index >= mask.body_ids.size()) return true;
    const auto run = std::min({count - leading,
        static_cast<std::size_t>(width - local_x), mask.body_ids.size() - first_index});
    std::copy_n(mask.body_ids.data() + first_index, run, bodies.data() + leading);
    return true;
}

std::uint16_t World::stored_state_a(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? 0 : chunk->cells[target.index].state_a_value();
}

std::uint8_t World::stored_state_b(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? 0 : chunk->cells[target.index].state_b_value();
}

std::uint16_t World::liquid_mass(std::int64_t x, std::int64_t y) const noexcept {
    if (obstacle_at(x, y) != 0U) return 0;
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) return 0;
    const auto& cell = chunk->cells[target.index];
    return cell.material_value() == Material::Water ? cell.state_a_value() : 0;
}

std::int16_t World::temperature(std::int64_t x, std::int64_t y) const noexcept {
    if (obstacle_at(x, y) != 0U) return config_.ambient_temperature;
    return stored_temperature(x, y);
}

std::int16_t World::stored_temperature(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr || chunk->temperatures == nullptr
               ? config_.ambient_temperature
               : (*chunk->temperatures)[target.index];
}

std::uint16_t World::carried_water(std::int64_t x, std::int64_t y) const noexcept {
    const std::uint32_t full = config_.water_experiment_policy.maximum();
    const auto water = material_lifecycle::steam_water(state_b(x, y), full);
    // A solver whose Water is whole cells cannot take back a part of one.
    return whole_cell_water_enabled() && water != full ? std::uint16_t{0} : water;
}

std::uint16_t World::state_a(std::int64_t x, std::int64_t y) const noexcept {
    if (obstacle_at(x, y) != 0U) return 0;
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? 0 : chunk->cells[target.index].state_a_value();
}

std::uint8_t World::state_b(std::int64_t x, std::int64_t y) const noexcept {
    if (obstacle_at(x, y) != 0U) return 0;
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? 0 : chunk->cells[target.index].state_b_value();
}

std::uint8_t World::deterministic_random(std::int64_t x, std::int64_t y,
                                         std::uint32_t stream) const noexcept {
    return material_lifecycle::random(tick_index_, x, y, stream);
}

bool World::rule_is_active(Material material, std::uint16_t state_a_value,
                           std::uint8_t state_b_value) const noexcept {
    // Behaviour-profiled materials always run their primitives.
    if (behaviour_profile_count_ != 0U &&
        behaviour_slots_[static_cast<std::size_t>(material)] != kNoBehaviour) return true;
    if ((wave_ != nullptr || pressure_bulk_ != nullptr) &&
        kWaterReactiveSolid[static_cast<std::uint16_t>(material)]) return true;
    const auto& definition = MaterialRules::descriptor(material);
    if (!definition.current_rule_available) return false;
    const auto kernel = definition.kernel;
    // wave_flow_v1 owns Water motion in bulk; the per-cell kernel never runs.
    if (kernel == RuleKernel::Water && (wave_ != nullptr || pressure_bulk_ != nullptr)) return false;
    switch (kernel) {
        case RuleKernel::None:
            return false;
        case RuleKernel::Combustible:
            // A dry face must see water before ignition. These cells sleep
            // immediately when dry and undisturbed, like other reactive solids.
            return true;
        case RuleKernel::Metal:
            return state_b_value != 0;
        case RuleKernel::Plant:
        case RuleKernel::Fungus:
            return state_a_value != 0 || state_b_value != 0;
        case RuleKernel::Sand:
        case RuleKernel::Water:
        case RuleKernel::Gas:
        case RuleKernel::Cloner:
        case RuleKernel::Fire:
        case RuleKernel::Lava:
        case RuleKernel::Ice:
        case RuleKernel::Acid:
        case RuleKernel::Stone:
        case RuleKernel::Dust:
        case RuleKernel::Mite:
        case RuleKernel::Oil:
        case RuleKernel::Rocket:
        case RuleKernel::Seed:
        case RuleKernel::YieldingLiquid:
        case RuleKernel::Steam:
        case RuleKernel::Gunpowder:
        case RuleKernel::Coal:
        case RuleKernel::Cement:
        case RuleKernel::Spark:
        case RuleKernel::MoltenGlass:
        case RuleKernel::Foam:
        case RuleKernel::RenaissanceExotic:
        case RuleKernel::LivingPlant:
        case RuleKernel::LivingSpore:
        case RuleKernel::LivingCritter:
        case RuleKernel::ArtisticMatter:
        case RuleKernel::LivingLaboratory:
        case RuleKernel::Megaflora:
        case RuleKernel::Expansion:
            return true;
    }
    return false;
}

bool World::write_shard_debit(std::int64_t x, std::int64_t y,
                              std::span<detail::PrecisionStorage> destination) {
    // The generic writer also handles pressure, inertial state, settled
    // discovery and in-tick producers. Preserve its full path in those modes.
    while (!destination.empty()) {
        auto at = address(x, y);
        auto* chunk = find_chunk(at.chunk);
        if (!chunk || tick_in_progress_ || pressure_ || settled_discovery_ || chunk->pressure || chunk->inertial) {
            for (std::size_t i = 0; i < destination.size(); ++i) {
                const auto here = x + static_cast<std::int64_t>(i);
                destination[i].set_finish(stored_finish(here, y));
                if (!write_cell(here, y, Material::Empty, 0, 0, nullptr, false)) return false;
            }
            return true;
        }
        const auto count = std::min(destination.size(),
            static_cast<std::size_t>(config_.chunk_size - at.local_x));
        // reset_wave_cell also clears the face to the left. For all later
        // cells of this run that face was cleared by the preceding write.
        // Each chunk boundary must still wake the external left neighbour.
        if (chunk->wave) reset_wave_cell(x, y);
        std::int32_t marked_tile = -1;
        for (std::size_t i = 0; i < count; ++i, ++at.index, ++at.local_x) {
            auto& cell = chunk->cells[at.index];
            const auto before = cell.material_value();
            if (before == Material::Empty || before == Material::Water || before == Material::Acid) return false;
            if (chunk->granular_arrivals) (*chunk->granular_arrivals)[at.index] = 0;
            if (i && chunk->wave) chunk->wave->reset(at.index);
            record_quantity_transition(before, cell.state_a_value(), 0, Material::Empty, 0, 0, nullptr, {});
            const auto finish = cell.finish_value();
            destination[i].set_finish(finish);
            cell = Chunk::Cell::for_material(Material::Empty);
            cell.set_epoch(update_epoch_);
            if (finish) {
                finish_revision_.bump();
                std::atomic_ref<std::uint8_t>(chunk->finish_changed).store(1, std::memory_order_relaxed);
            }
            --chunk->non_empty_cell_count;
            chunk->changed_this_tick = true;
            // Retain every address's mutation witness, including ABA changes.
            mark_cell_dirty(*chunk, at.local_x, at.local_y);
            const auto here = x + static_cast<std::int64_t>(i);
            const auto local = at.local_x % config_.activity_block_size;
            // Inside a block the only possible neighbours are vertical.
            // The first write in this block already woke them. Its ends
            // still require the adjacent blocks and their diagonal corners.
            if (i == 0 || local == 0 || local + 1 == config_.activity_block_size ||
                at.local_x + 1 == config_.chunk_size) wake_cell_neighborhood(here, y);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
            else invalidate_botanical_noops(here, y, here, y);
#endif
            if (MaterialRules::is_hard_surface(before)) {
                const auto tile = at.local_x / kHardSurfaceTileSize;
                if (tile != marked_tile) {
                    mark_hard_surface_dirty(at);
                    marked_tile = tile;
                }
                ++hard_surface_revision_;
            }
        }
        destination = destination.subspan(count);
        if (!destination.empty()) x += static_cast<std::int64_t>(count);
    }
    return true;
}

bool World::write_cell(std::int64_t x, std::int64_t y, Material material,
                       std::uint16_t state_a_value, std::uint8_t state_b_value,
                       JobEffects* effects, bool external, bool reaction_product,
                       QuantityCause quantity_cause) {
    if (material == Material::Water &&
        (state_a_value == 0U ||
         (wave_ == nullptr && state_a_value > config_.water_experiment_policy.maximum()) ||
         (whole_cell_water_enabled() && state_a_value != config_.water_experiment_policy.maximum()) ||
         state_b_value > config_.water_experiment_policy.coherence_ticks())) {
        throw std::logic_error("internal Water state outside experiment policy");
    }
    if (wave_ != nullptr && material == Material::Water && state_b_value != 0U)
        throw std::invalid_argument("wave_flow does not support coherent Water emission");
    if (material != Material::Empty && obstacle_at(x, y) != 0U) return false;
    if (external && quantity_cause.kind == QuantityKind::KernelConversion &&
        quantity_cause.rule == kQuantityNoRule)
        quantity_cause.kind = QuantityKind::ExternalEdit;
    const auto target = address(x, y);
    auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) {
        if (effects != nullptr) {
            effects->overflow = true;
            return false;
        }
        preflight_absent_quantity(material, state_a_value, quantity_cause);
        chunk = &ensure_chunk(target.chunk);
    }
    auto& cell = chunk->cells[target.index];
    // Any admitted non-transport write retires provenance, including no-op paint.
    if (chunk->granular_arrivals) (*chunk->granular_arrivals)[target.index] = 0;
    const auto before = cell.material_value();
    if (object_shard_mutations_ && (before==Material::Acid || material==Material::Acid))
        object_shard_mutations_->invalidate_acid(x,y);
    if (effects == nullptr && (external || reaction_product || before != material)) reset_wave_cell(x, y);
    const auto old_overfill = chunk->pressure == nullptr ? std::uint16_t{0}
        : chunk->pressure->cells[target.index].overfill;
    const auto new_overfill = external || reaction_product || before != material
        ? std::uint16_t{0} : old_overfill;
    record_quantity_transition(before, cell.state_a_value(), old_overfill,
        material, state_a_value, new_overfill, effects, quantity_cause, true, reaction_product);
    // Steam carries roughly the Water that went into it, never more. Nobody keeps an account of it.
    if (material == Material::Steam && before != material && !external) {
        if (before == Material::Water)
            state_b_value = material_lifecycle::steam_charge(cell.state_a_value(), config_.water_experiment_policy.maximum());
        else if (state_b_value == 0U && material_lifecycle::holds_water(before)) state_b_value = 255U;
    }
    // Paint and reaction products start at family defaults even when their
    // material is unchanged. Ordinary same-material state updates retain state.
    bool family_changed = false;
    if (chunk->pressure != nullptr && (external || reaction_product || before != material)) {
        const auto previous = chunk->pressure->cells[target.index];
        reset_pressure_cell(*chunk, target.index, before, material, external, effects);
        const auto& current = chunk->pressure->cells[target.index];
        family_changed = previous.overfill != current.overfill || previous.flow != current.flow ||
                         previous.gas != current.gas;
    }
    if (chunk->inertial != nullptr && (external || reaction_product || before != material)) {
        const auto previous = (*chunk->inertial)[target.index];
        retire_inertial_cell(*chunk, target.index, effects);
        family_changed = family_changed || previous.vx != 0 || previous.vy != 0 || previous.ax != 0 || previous.ay != 0;
    }
    // A look belongs to one placement. Rules that only change this material's state keep it;
    // any new identity, product or authored edit starts again from the default look.
    const auto finish = cell.finish_value();
    const auto kept_finish = external || reaction_product || before != material ? std::uint8_t{0} : finish;
    if (!family_changed && cell.material_value() == material && cell.state_a_value() == state_a_value &&
        cell.state_b_value() == state_b_value && kept_finish == finish) {
        return false;
    }
    if (tick_in_progress_ && before != material)
        record_physics(PhysicsEvent::Conversion, before, material, 0, 0, effects);
    const bool hard_surface_changed =
        MaterialRules::is_hard_surface(before) != MaterialRules::is_hard_surface(material);
    const auto delta = before == Material::Empty && material != Material::Empty
                           ? std::int64_t{1}
                       : before != Material::Empty && material == Material::Empty
                           ? std::int64_t{-1}
                           : std::int64_t{0};
    cell = Chunk::Cell::for_material(material);
    cell.set_state_a(state_a_value);
    cell.set_state_b(state_b_value);
    cell.set_epoch(update_epoch_);
    if (finish != 0U) {
        cell.set_finish(kept_finish);
        if (kept_finish == 0U) {
            finish_revision_.bump();
            std::atomic_ref<std::uint8_t>(chunk->finish_changed).store(1, std::memory_order_relaxed);
        }
    }

    if (effects != nullptr) {
        effects->record(target, delta);
        effects->pressure_gas_changed = effects->pressure_gas_changed || before != material;
        if (settled_discovery_ != nullptr)
            effects->record_discovery_mutation(target, config_.activity_block_size);
        if (hard_surface_changed)
            effects->record_hard_surface(target, config_.chunk_size);
    } else {
        invalidate_pressure_input(target.chunk, target.local_x, target.local_y,
                                  target.local_x, target.local_y, before != material);
        chunk->non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(chunk->non_empty_cell_count) + delta);
        chunk->changed_this_tick = true;
    mark_cell_dirty(*chunk, target.local_x, target.local_y);
    wake_cell_neighborhood(x, y);
    if (hard_surface_changed) {
        mark_hard_surface_dirty(target);
        ++hard_surface_revision_;
    }
    dirty_discovery_cell(x, y, soliding::ProducerReason::DirectMutation);
    }
    return true;
}

void World::mark_hard_surface_dirty(const Address& target) noexcept {
    if (config_.chunk_size <= 0 || config_.chunk_size % kHardSurfaceTileSize != 0) {
        hard_surface_full_refresh_required_ = true;
        return;
    }
    auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) {
        hard_surface_full_refresh_required_ = true;
        return;
    }
    const auto tile_x = target.local_x / kHardSurfaceTileSize;
    const auto tile_y = target.local_y / kHardSurfaceTileSize;
    if (tile_x < 0 || tile_y < 0 ||
        tile_x >= static_cast<std::int32_t>(kHardSurfaceTilesPerChunkAxisMax) ||
        tile_y >= static_cast<std::int32_t>(kHardSurfaceTilesPerChunkAxisMax)) {
        hard_surface_full_refresh_required_ = true;
        return;
    }
    const auto bit = static_cast<std::size_t>(tile_y) *
                         kHardSurfaceTilesPerChunkAxisMax +
                     static_cast<std::size_t>(tile_x);
    chunk->hard_surface_dirty_tiles[bit / 64U] |=
        std::uint64_t{1} << (bit % 64U);
}

// What grows and gives way under a load: the only matter that lets go of its hold and falls.
const std::array<std::uint8_t, kMaterialCapacity>& World::soft_growth() noexcept {
    static const auto soft = [] {
        std::array<std::uint8_t, kMaterialCapacity> kinds{};
        for (std::size_t m = 1; m < kMaterialDefinitions.size(); ++m) {
            const auto& d = kMaterialDefinitions[m];
            const bool grows = d.kernel == RuleKernel::Plant || d.kernel == RuleKernel::Fungus ||
                d.kernel == RuleKernel::LivingPlant || d.kernel == RuleKernel::Megaflora;
            kinds[m] = d.valid && grows && d.state == MaterialState::Solid && !d.movable &&
                !MaterialRules::is_hard_surface(static_cast<Material>(m));
        }
        return kinds;
    }();
    return soft;
}

void World::mark_cell_dirty(Chunk& chunk, std::int32_t local_x, std::int32_t local_y) {
    chunk.may_have_growth = chunk.may_have_growth || soft_growth()[static_cast<std::uint16_t>(chunk.cells[static_cast<std::size_t>(local_y) *
        static_cast<std::size_t>(config_.chunk_size) + static_cast<std::size_t>(local_x)].material_value())] != 0U;
    if (object_shard_mutations_ != nullptr) {
        const auto x = chunk.coordinate.x * config_.chunk_size + local_x;
        const auto y = chunk.coordinate.y * config_.chunk_size + local_y;
        const auto at = static_cast<std::size_t>(local_y) * static_cast<std::size_t>(config_.chunk_size) +
            static_cast<std::size_t>(local_x);
        object_shard_mutations_->observe(x, y, chunk.cells[at].material_value());
    }
    if (chunk.wave != nullptr) { chunk.wave->wake_cells(local_x, local_y, local_x, local_y, false); chunk.wave->written(local_x, local_y, local_x, local_y); }
    if (chunk.pressure != nullptr)
        invalidate_pressure_input(chunk.pressure->coordinate, local_x, local_y, local_x, local_y, false);
    const auto block_x = local_x / config_.activity_block_size;
    const auto block_y = local_y / config_.activity_block_size;
    const auto block_index =
        static_cast<std::size_t>(block_y) *
            static_cast<std::size_t>(chunk.activity_blocks_per_axis) +
        static_cast<std::size_t>(block_x);
    auto& block = chunk.activity_blocks[block_index];
    if (!block.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
    block.active = true;
    block.changed_this_tick = true;
    block.quiet_ticks = 0;
    chunk.active = true;

    if (!chunk.dirty) {
        chunk.dirty = true;
        chunk.dirty_min_x = local_x;
        chunk.dirty_max_x = local_x;
        chunk.dirty_min_y = local_y;
        chunk.dirty_max_y = local_y;
        return;
    }
    chunk.dirty_min_x = std::min(chunk.dirty_min_x, local_x);
    chunk.dirty_max_x = std::max(chunk.dirty_max_x, local_x);
    chunk.dirty_min_y = std::min(chunk.dirty_min_y, local_y);
    chunk.dirty_max_y = std::max(chunk.dirty_max_y, local_y);
}

void World::wake_cell_neighborhood(std::int64_t x, std::int64_t y,
                                   bool reconcile_discovery) {
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // Direct authoring, state/temperature edits, serial moves and mask changes
    // already publish here. Phased effects are invalidated in their merge.
    invalidate_botanical_noops(x, y, x, y);
#endif
    const auto centre = address(x, y);
    const auto block_x = centre.local_x / config_.activity_block_size;
    const auto block_y = centre.local_y / config_.activity_block_size;
    const auto block_right =
        std::min((block_x + 1) * config_.activity_block_size, config_.chunk_size) - 1;
    const auto block_bottom =
        std::min((block_y + 1) * config_.activity_block_size, config_.chunk_size) - 1;

    std::array<std::int64_t, 3> x_offsets{0, 0, 0};
    std::array<std::int64_t, 3> y_offsets{0, 0, 0};
    std::size_t x_count = 1;
    std::size_t y_count = 1;
    if (centre.local_x == block_x * config_.activity_block_size) x_offsets[x_count++] = -1;
    if (centre.local_x == block_right) x_offsets[x_count++] = 1;
    if (centre.local_y == block_y * config_.activity_block_size) y_offsets[y_count++] = -1;
    if (centre.local_y == block_bottom) y_offsets[y_count++] = 1;

    for (std::size_t y_index = 0; y_index < y_count; ++y_index) {
        for (std::size_t x_index = 0; x_index < x_count; ++x_index) {
            const auto offset_x = x_offsets[x_index];
            const auto offset_y = y_offsets[y_index];
            if (offset_x == 0 && offset_y == 0) continue;
            if ((offset_x < 0 && x == std::numeric_limits<std::int64_t>::min()) ||
                (offset_x > 0 && x == std::numeric_limits<std::int64_t>::max()) ||
                (offset_y < 0 && y == std::numeric_limits<std::int64_t>::min()) ||
                (offset_y > 0 && y == std::numeric_limits<std::int64_t>::max())) continue;
            const auto target = address(x + offset_x, y + offset_y);
            auto* chunk = find_chunk(target.chunk);
            if (chunk == nullptr || chunk->non_empty_cell_count == 0) continue;
            const auto neighbour_block_x = target.local_x / config_.activity_block_size;
            const auto neighbour_block_y = target.local_y / config_.activity_block_size;
            const auto block_index =
                static_cast<std::size_t>(neighbour_block_y) *
                    static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
                static_cast<std::size_t>(neighbour_block_x);
            auto& block = chunk->activity_blocks[block_index];
            if (!block.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
            block.active = true;
            block.quiet_ticks = 0;
            chunk->active = true;
            if (reconcile_discovery)
                witness_discovery_activity(target.chunk, block_index);
        }
    }
}

void World::keep_cell_active(std::int64_t x, std::int64_t y, JobEffects* effects) noexcept {
    const auto source = address(x, y);
    auto* chunk = find_chunk(source.chunk);
    if (chunk == nullptr) return;
    if (effects != nullptr) {
        effects->record_activity(source, config_.activity_block_size, true);
        if (settled_discovery_ != nullptr)
            effects->record_discovery_signal(source, config_.activity_block_size, true);
        return;
    }
    const auto block_x = source.local_x / config_.activity_block_size;
    const auto block_y = source.local_y / config_.activity_block_size;
    const auto block_index =
        static_cast<std::size_t>(block_y) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
        static_cast<std::size_t>(block_x);
    auto& block = chunk->activity_blocks[block_index];
    // Temporal fidelity lanes may intentionally perform no authoritative write
    // for several ticks. Keep their source block scheduled without creating a
    // dirty render patch or pretending the cell changed.
    if (!block.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
    block.active = true;
    block.changed_this_tick = true;
    block.quiet_ticks = 0;
    chunk->active = true;
    if (settled_discovery_ != nullptr)
        witness_discovery_activity(source.chunk, block_index);
}

void World::schedule_interaction_wake(std::int64_t x, std::int64_t y, std::uint64_t due,
                                      JobEffects* effects) noexcept {
    const auto a = address(x,y);
    auto* chunk = find_chunk(a.chunk);
    if (!chunk) return;
    const auto index = static_cast<std::size_t>(a.local_y / config_.activity_block_size) *
        static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
        static_cast<std::size_t>(a.local_x / config_.activity_block_size);
    auto& next = chunk->activity_blocks[index].next_interaction_tick;
    if (next == 0 || due < next) {
        if (effects != nullptr) {
            effects->record_activity(a, config_.activity_block_size, false, due);
            if (settled_discovery_ != nullptr)
                effects->record_discovery_signal(a, config_.activity_block_size, false, due);
            return;
        }
        next = due;
        if (due != 0 && (chunk->earliest_interaction_tick == 0 ||
                         due < chunk->earliest_interaction_tick))
            chunk->earliest_interaction_tick = due;
        chunk->resting_metadata_certified = false;
        if (settled_discovery_ != nullptr) {
            (void)settled_discovery_->schedule_deadline(
                discovery_parent_key(a.chunk, index), due);
            observe_discovery_activity_parent(a.chunk, index);
        }
    }
}

void World::set(std::int64_t x, std::int64_t y, Material material) {
    set_with_quantity_kind(x, y, material, QuantityKind::ExternalEdit);
}

void World::set_with_quantity_kind(std::int64_t x, std::int64_t y, Material material,
                                    QuantityKind kind) {
    require_healthy();
    if (!valid_material(static_cast<std::uint16_t>(material))) {
        throw std::invalid_argument("invalid material identifier");
    }
    if (material != Material::Empty && obstacle_at(x, y) != 0U) return;
    const auto target = address(x, y);
    if (material == Material::Empty && find_chunk(target.chunk) == nullptr) {
        return;
    }
    if (find_chunk(target.chunk) == nullptr)
        preflight_absent_quantity(material, material == Material::Water
            ? config_.water_experiment_policy.maximum() : std::uint16_t{0}, {kind, kQuantityNoRule});
    auto& chunk = ensure_chunk(target.chunk);
    reset_wave_cell(x, y);
    if (chunk.granular_arrivals) (*chunk.granular_arrivals)[target.index] = 0;
    const auto previous_material = chunk.cells[target.index].material_value();
    if (object_shard_mutations_ && (previous_material==Material::Acid || material==Material::Acid))
        object_shard_mutations_->invalidate_acid(x,y);
    const auto previous_overfill = chunk.pressure == nullptr ? std::uint16_t{0}
        : chunk.pressure->cells[target.index].overfill;
    const auto new_visible = previous_material == material ? chunk.cells[target.index].state_a_value()
        : material == Material::Water ? config_.water_experiment_policy.maximum() : std::uint16_t{0};
    record_quantity_transition(previous_material, chunk.cells[target.index].state_a_value(),
        previous_overfill, material, new_visible, 0, nullptr, {kind, kQuantityNoRule});
    bool family_changed = false;
    if (chunk.pressure != nullptr) {
        const auto previous = chunk.pressure->cells[target.index];
        reset_pressure_cell(chunk, target.index, previous_material, material, true, nullptr);
        const auto& current = chunk.pressure->cells[target.index];
        family_changed = previous.overfill != current.overfill || previous.flow != current.flow ||
                         previous.gas != current.gas;
    }
    if (chunk.inertial != nullptr) {
        const auto previous = (*chunk.inertial)[target.index];
        retire_inertial_cell(chunk, target.index, nullptr);
        family_changed = family_changed || previous.vx != 0 || previous.vy != 0 || previous.ax != 0 || previous.ay != 0;
    }
    if (previous_material == material && !family_changed) {
        // Painting the plain material over a finished cell restores the default look.
        (void)clear_finish(chunk, target);
        return;
    }
    (void)clear_finish(chunk, target);
    const bool hard_surface_changed =
        MaterialRules::is_hard_surface(previous_material) !=
        MaterialRules::is_hard_surface(material);
    if (previous_material == Material::Empty && material != Material::Empty) {
        ++chunk.non_empty_cell_count;
    } else if (previous_material != Material::Empty && material == Material::Empty) {
        --chunk.non_empty_cell_count;
    }
    if (previous_material != material) {
        chunk.cells[target.index] = Chunk::Cell::for_material(material);
        if (behaviour_slots_[static_cast<std::uint16_t>(material)] != kNoBehaviour) {
            chunk.cells[target.index].set_state_a(behaviour_initial_a(material));
            chunk.cells[target.index].set_state_b(behaviour_initial_b(material));
        }
        if (material == Material::Water) {
            chunk.cells[target.index].set_state_a(config_.water_experiment_policy.maximum());
        }
    }
    chunk.cells[target.index].set_epoch(update_epoch_);
    chunk.changed_this_tick = true;
    invalidate_pressure_input(target.chunk, target.local_x, target.local_y,
                              target.local_x, target.local_y, previous_material != material);
    mark_cell_dirty(chunk, target.local_x, target.local_y);
    wake_cell_neighborhood(x, y);
    if (hard_surface_changed) {
        mark_hard_surface_dirty(target);
        ++hard_surface_revision_;
    }
    dirty_discovery_cell(x, y, soliding::ProducerReason::DirectMutation);
}

bool World::set_cell_state(std::int64_t x, std::int64_t y, Material material,
                           std::uint16_t state_a_value,
                           std::uint8_t state_b_value) {
    if (!valid_material(static_cast<std::uint16_t>(material)))
        throw std::invalid_argument("invalid material identifier");
    // Validate the requested Water tuple before zero mass can normalize it to
    // Empty and bypass write_cell's coherent-Water refusal.
    if (wave_ != nullptr && material == Material::Water && state_b_value != 0U)
        throw std::invalid_argument("wave_flow does not support coherent Water emission");
    // Setup normalization is an explicit pre-construction operation. A live
    // partial write never rounds, allocates a chunk or mutates the prior cell.
    if (material == Material::Water && whole_cell_water_enabled() && state_a_value != 0U &&
        state_a_value != config_.water_experiment_policy.maximum()) return false;
    if (material == Material::Water &&
        ((wave_ == nullptr && state_a_value > config_.water_experiment_policy.maximum()) ||
         state_b_value > config_.water_experiment_policy.coherence_ticks()))
        throw std::invalid_argument("experimental Water state out of domain");
    if (material != Material::Water && !megaflora::is_flora(material) && state_a_value > 255 &&
        !carries_wide_identity(material, state_a_value) &&
        !(config_.absorption_state_owned && absorbs_anything(material)) &&
        behaviour_slots_[static_cast<std::uint16_t>(material)] == kNoBehaviour)
        throw std::invalid_argument("non-Water byte state out of domain");
    if (config_.absorption_state_owned && absorbs_anything(material) &&
        behaviour_slots_[static_cast<std::uint16_t>(material)] == kNoBehaviour && absorption_wetness(state_a_value) != 0U &&
        absorption_profile_for_slot(material, absorption_slot(state_a_value)) == nullptr) return false;
    if (tick_failed_) return false;
    if (material != Material::Empty && obstacle_at(x, y) != 0U) return false;
    if (material == Material::Water && state_a_value == 0U) {
        if (find_chunk(address(x, y).chunk) == nullptr) return false;
        return write_cell(x, y, Material::Empty, 0U, 0U, nullptr, true);
    }
    return write_cell(x, y, material, state_a_value, state_b_value, nullptr, true);
}

std::uint32_t World::withdraw_water_quantity(std::int64_t x, std::int64_t y,
                                             std::uint32_t budget) {
    return exchange_water_quantity(x,y,budget,false,0);
}

std::uint32_t World::deposit_water_quantity(std::int64_t x, std::int64_t y,
        std::uint32_t budget, std::int16_t pressure_flow) {
    return exchange_water_quantity(x,y,budget,true,pressure_flow);
}

std::uint32_t World::exchange_water_quantity(std::int64_t x, std::int64_t y,
        std::uint32_t budget, bool deposit, std::int16_t incoming_flow) {
    require_healthy();
    if (tick_in_progress_) throw std::logic_error("Water reservoir exchange during native tick");
    // Preserve the cumulative carrier's existing saved-flow domain. Refuse an
    // incompatible inlet before moving any quantity or recording an exchange.
    if (deposit && pressure_) {
        const auto limit = PressureFlowParameters::kFlowScale *
            (config_.pressure_bulk_transport ? PressureFlowParameters::kBulkFlowCells : 1);
        if (incoming_flow < -limit || incoming_flow > limit) return 0;
    }
    if (!budget || transient_obstacle_at(x,y)) return 0;
    if (has_simulation_regions() && !simulation_includes_cell(x, y)) return 0;
    if (simulation_region_ && (x < simulation_region_->x || y < simulation_region_->y ||
        x > simulation_region_->x + (simulation_region_->width-1) ||
        y > simulation_region_->y + (simulation_region_->height-1))) return 0;
    const auto target = address(x,y);
    auto* chunk = find_chunk(target.chunk);
    // All finite vessel worlds reserve their domain before admission. External
    // machinery never grows native storage or treats an unreserved hole as tank.
    if (!chunk) return 0;
    auto& cell = chunk->cells[target.index];
    const auto before = cell.material_value();
    if (before != Material::Water && (!deposit || before != Material::Empty)) return 0;
    const auto quantum = config_.water_experiment_policy.maximum();
    const auto visible = before == Material::Water ? cell.state_a_value() : std::uint16_t{0};
    const auto overfill = pressure_ && chunk->pressure && before == Material::Water
        ? chunk->pressure->cells[target.index].overfill : std::uint16_t{0};
    const std::uint32_t old_quantity = static_cast<std::uint32_t>(visible) + overfill;
    const std::uint32_t limit = wave_ ? config_.wave_flow.maximum_mass : quantum;
    std::uint32_t amount = deposit ? std::min(budget,old_quantity >= limit ? 0U : limit-old_quantity)
                                  : std::min(budget,old_quantity);
    if (whole_cell_water_enabled())
        amount = deposit ? (old_quantity == 0 && amount >= quantum ? quantum : 0U)
                         : (amount == old_quantity ? amount : 0U);
    if (!amount) return 0;
    const std::uint32_t next_quantity = deposit ? old_quantity+amount : old_quantity-amount;
    const auto after = next_quantity ? Material::Water : Material::Empty;
    const auto coherence = next_quantity && before == Material::Water ? cell.state_b_value() : std::uint8_t{0};
    if (!pressure_) {
        // Retain the admitted Wave/Current/IN external-write law exactly.
        return set_cell_state(x,y,after,static_cast<std::uint16_t>(next_quantity),coherence) ? amount : 0U;
    }
    const auto next_visible = static_cast<std::uint16_t>(std::min<std::uint32_t>(next_quantity,quantum));
    const auto next_overfill = static_cast<std::uint16_t>(next_quantity-next_visible);
    auto& carrier = chunk->pressure->cells[target.index];
    const auto old_flow = before == Material::Water ? carrier.flow : std::int16_t{0};
    const std::int64_t momentum = static_cast<std::int64_t>(old_quantity)*old_flow +
        (deposit ? static_cast<std::int64_t>(amount)*incoming_flow : 0);
    const auto next_flow = next_quantity ? (deposit
        ? static_cast<std::int16_t>(momentum/next_quantity) : old_flow) : std::int16_t{0};
    // Book the complete visible+overfill transition once before mutation. The
    // existing external ledger is the World side of the vessel custody ledger.
    record_quantity_transition(before,visible,overfill,after,next_visible,next_overfill,
        nullptr,{QuantityKind::ExternalEdit,kQuantityNoRule});
    pressure_->flow.overfill_external += static_cast<std::uint64_t>(overfill-next_overfill);
    if (deposit) pressure_->flow.flow_remainder += momentum-
        static_cast<std::int64_t>(next_quantity)*next_flow;
    carrier.overfill = next_overfill;
    carrier.flow = next_flow;
    carrier.gas = 0;
    if (!chunk->pressure->fall.empty()) {
        auto& fall=chunk->pressure->fall[target.index];
        // Pump inflow has zero vertical carrier velocity. Quantity-weighted
        // mixing rounds down, a bounded sub-quantum damping loss.
        fall=next_quantity ? (deposit ? static_cast<std::uint8_t>(
            static_cast<std::uint64_t>(fall)*old_quantity/next_quantity) : fall) : 0;
    }
    if (chunk->granular_arrivals) (*chunk->granular_arrivals)[target.index] = 0;
    cell = Chunk::Cell::for_material(after);
    cell.set_state_a(next_visible);
    cell.set_state_b(coherence);
    cell.set_epoch(update_epoch_);
    if (before == Material::Empty && after == Material::Water) ++chunk->non_empty_cell_count;
    if (before == Material::Water && after == Material::Empty) --chunk->non_empty_cell_count;
    chunk->changed_this_tick = true;
    invalidate_pressure_input(target.chunk,target.local_x,target.local_y,target.local_x,target.local_y,before!=after);
    mark_cell_dirty(*chunk,target.local_x,target.local_y);
    wake_cell_neighborhood(x,y);
    dirty_discovery_cell(x,y,soliding::ProducerReason::DirectMutation);
    return amount;
}

void World::set_simulation_region(std::optional<RectI64> region) {
    if (region.has_value() && (region->width <= 0 || region->height <= 0)) {
        throw std::invalid_argument("simulation region dimensions must be positive");
    }
    std::optional<CoreRange> selected;
    if (region) {
        if (region->x > std::numeric_limits<std::int64_t>::max() - (region->width - 1) ||
            region->y > std::numeric_limits<std::int64_t>::max() - (region->height - 1)) {
            throw std::overflow_error("simulation region endpoint overflow");
        }
        const auto first = scheduler_geometry_.core_for_cell(region->x, region->y);
        const auto last = scheduler_geometry_.core_for_cell(
            region->x + (region->width - 1), region->y + (region->height - 1));
        selected = CoreRange{first.x, first.y, last.x, last.y};
    }
    const auto previous_selected = selected_core_region_;
    if (interest_masks_) interest_masks_->selected.count = 0;
    simulation_region_ = region;
    selected_core_region_ = selected;
    if (settled_discovery_ != nullptr && selected_core_region_ != previous_selected) {
        const auto outcome = settled_discovery_->begin_inclusion_request();
        if (outcome == soliding::DiscoveryOutcome::Accepted)
            reconcile_discovery_inclusion();
    }
}

void World::set_simulation_regions(std::span<const RectI64> regions) {
    constexpr std::int64_t core = 64;
    constexpr std::int64_t edge = 128 * core;
    if (regions.empty() || regions.size() > kMaxSimulationRegions)
        throw std::invalid_argument("simulation interest requires 1..16 rectangles");
    if (!wave_ || config_.bulk_pressure_pockets || config_.backend != SimulationBackend::PhasedInPlace ||
        config_.chunk_size != 128 || config_.scheduling_core_size != core ||
        core % config_.activity_block_size != 0 || settled_discovery_)
        throw std::invalid_argument("simulation interest requires phased WaveFlow, 128 chunks, 64 cores and aligned blocks without discovery");
    CoreMask next;
    std::int64_t x0 = edge, y0 = edge, x1 = 0, y1 = 0;
    for (const auto& r : regions) {
        if (r.x < 0 || r.y < 0 || r.width <= 0 || r.height <= 0 ||
            r.x > edge - r.width || r.y > edge - r.height ||
            r.x % core || r.y % core || r.width % core || r.height % core)
            throw std::invalid_argument("simulation interest must be 64-cell aligned inside the 8192-square canvas envelope");
        x0 = std::min(x0, r.x);
        y0 = std::min(y0, r.y);
        x1 = std::max(x1, r.x + r.width);
        y1 = std::max(y1, r.y + r.height);
        for (auto y = r.y / core; y < (r.y + r.height) / core; ++y) {
            for (auto x = r.x / core; x < (r.x + r.width) / core; ++x) {
                const auto i = static_cast<std::size_t>(y * 128 + x);
                auto& word = next.words[i / 64];
                const auto bit = std::uint64_t{1} << (i % 64);
                next.count += (word & bit) == 0;
                word |= bit;
            }
        }
    }
    // Validate, canonicalise and reserve before mutating the previous selection.
    // A filled envelope has exactly the ordinary rectangular identity and cost.
    const bool disjoint = next.count != static_cast<std::size_t>((x1 - x0) * (y1 - y0) / (core * core));
    if (disjoint && !interest_masks_) interest_masks_ = std::make_unique<InterestMasks>();
    set_simulation_region(RectI64{x0, y0, x1 - x0, y1 - y0});
    if (disjoint) interest_masks_->selected = next;
}

bool World::has_simulation_regions(bool applied) const noexcept {
    return interest_masks_ && (applied ? interest_masks_->applied : interest_masks_->selected).count != 0;
}

bool World::selected_core(SchedulingCoreCoord core) const noexcept {
    return !selected_core_region_ || (core.x >= selected_core_region_->min_x && core.x <= selected_core_region_->max_x &&
        core.y >= selected_core_region_->min_y && core.y <= selected_core_region_->max_y &&
        (!has_simulation_regions() || interest_masks_->selected.contains(core.x, core.y)));
}

bool World::simulation_includes_cell(std::int64_t x, std::int64_t y, bool applied) const noexcept {
    const auto core = scheduler_geometry_.core_for_cell(x, y);
    if (!applied) return selected_core(core);
    return !applied_core_region_ || (core.x >= applied_core_region_->min_x && core.x <= applied_core_region_->max_x &&
        core.y >= applied_core_region_->min_y && core.y <= applied_core_region_->max_y &&
        (!has_simulation_regions(true) || interest_masks_->applied.contains(core.x, core.y)));
}

std::size_t World::simulation_region_core_count(bool applied) const noexcept {
    const auto& range = applied ? applied_core_region_ : selected_core_region_;
    if (!range) return 0;
    if (has_simulation_regions(applied)) return (applied ? interest_masks_->applied : interest_masks_->selected).count;
    const auto width = static_cast<std::uint64_t>(range->max_x) - static_cast<std::uint64_t>(range->min_x) + 1;
    const auto height = static_cast<std::uint64_t>(range->max_y) - static_cast<std::uint64_t>(range->min_y) + 1;
    constexpr auto limit = std::numeric_limits<std::size_t>::max();
    return !width || !height || width > limit / height ? limit : static_cast<std::size_t>(width * height);
}

World::CoreRange World::clip_activity_block(CoreRange block, bool applied) const noexcept {
    // In mask mode an activity block is guaranteed to fit within one core.
    if (has_simulation_regions(applied)) {
        const auto& mask = applied ? interest_masks_->applied : interest_masks_->selected;
        return mask.contains(block.min_x, block.min_y) ? block : CoreRange{0, 0, -1, -1};
    }
    return clip_core_range(block, applied ? applied_core_region_ : selected_core_region_);
}

void World::set_liquid_surface_adhesion_enabled(bool enabled) noexcept {
    if (liquid_surface_adhesion_enabled_ == enabled) return;
    liquid_surface_adhesion_enabled_ = enabled;
    if (wave_ != nullptr) for (auto& entry : chunks_) wake_wave_chunk(*entry.second);
    if (pressure_ != nullptr && pressure_->cache != nullptr) pressure_->cache->cold();
    fence_discovery(soliding::ProducerReason::SemanticFence);
}

std::optional<RectI64> World::simulation_region() const noexcept { return simulation_region_; }

bool World::liquid_surface_adhesion_enabled() const noexcept {
    return liquid_surface_adhesion_enabled_;
}

void World::invalidate_material_configuration() noexcept {
    for (auto& [coord, chunk] : chunks_) {
        (void)coord;
        chunk->active = true;
        chunk->quiet_ticks = 0;
        for (auto& block : chunk->activity_blocks) { block.active = true; block.quiet_ticks = 0; }
        chunk->dirty = true;
        chunk->dirty_min_x = chunk->dirty_min_y = 0;
        chunk->dirty_max_x = chunk->dirty_max_y = config_.chunk_size - 1;
    }
    fence_discovery(soliding::ProducerReason::SemanticFence);
}

bool World::set_sand_wetting_enabled(bool enabled) noexcept {
    if (tick_failed_ || tick_in_progress_) return false;
    if (enabled && object_shard_mutations_ != nullptr) return false;
    if (enabled && behaviour_profiles_) for (const auto& p : *behaviour_profiles_)
        if (absorbs_anything(p.material)) return false;
    if (enabled) config_.absorption_state_owned = true;
    if (sand_wetting_enabled_ == enabled) return true;
    sand_wetting_enabled_ = config_.sand_wetting_enabled = enabled;
    invalidate_material_configuration();
    return true;
}

bool World::sand_wetting_enabled() const noexcept { return sand_wetting_enabled_; }

bool World::set_absorption_mechanisms(std::uint8_t mechanisms) noexcept {
    if (tick_failed_ || tick_in_progress_ || (mechanisms & ~kAbsorbAllMechanisms) != 0U) return false;
    if (absorption_mechanisms_ == mechanisms) return true;
    absorption_mechanisms_ = config_.absorption_mechanisms = mechanisms;
    invalidate_material_configuration();
    return true;
}

std::uint8_t World::absorption_mechanisms() const noexcept { return absorption_mechanisms_; }

std::uint8_t World::render_visual_state(Material material, std::uint16_t a, std::uint8_t b) const noexcept {
    // Profiles own compact state; legacy appearance programs must not interpret
    // energy/heading/support as the original kernel's burn/charge state.
    if (behaviour_slots_[static_cast<std::uint16_t>(material)] != kNoBehaviour) return 0U;
    if (absorbs_anything(material)) return sand_wetting_enabled_ ? absorption_visual(a) : 0U;
    return project_visual_state(material, a, b, config_.water_experiment_policy);
}

std::size_t World::transient_occupancy_capacity() const noexcept {
    return transient_obstacles_->occupied_indices.capacity();
}

World::TransientObstacleCheckpoint World::capture_transient_obstacles_checkpoint() const {
    require_healthy();
    if (tick_in_progress_ || tick_index_!=completed_tick_index_)
        throw std::invalid_argument("Mask checkpoint requires a completed native tick");
    const auto& masks=*transient_obstacles_;
    TransientObstacleCheckpoint result{masks.region,masks.granular_wrenches,{}};
    result.occupied.reserve(masks.occupied_indices.size());
    for (const auto index : masks.occupied_indices) {
        if (index>=masks.body_ids.size() || masks.body_ids[index]==0)
            throw std::logic_error("Mask checkpoint has inconsistent occupied custody");
        result.occupied.emplace_back(index,masks.body_ids[index]);
    }
    std::sort(result.occupied.begin(),result.occupied.end());
    if (std::adjacent_find(result.occupied.begin(),result.occupied.end())!=result.occupied.end())
        throw std::logic_error("Mask checkpoint has duplicated occupied custody");
    return result;
}

void World::restore_transient_obstacles_checkpoint(const TransientObstacleCheckpoint& saved) {
    require_healthy();
    auto& masks=*transient_obstacles_;
    if (tick_in_progress_ || tick_index_!=completed_tick_index_ || !pressure_flow_enabled() || wave_ ||
        config_.pressure_gas_compartment_capacity!=1024 || !masks.body_ids.empty() ||
        !masks.occupied_indices.empty() || masks.region.width!=0 || masks.region.height!=0)
        throw std::invalid_argument("Mask restore requires a private restored C1024 PressureFlow World");
    const auto& r=saved.region;
    if (r.width<=0 || r.height<=0 || r.width>8192 || r.height>8192 || r.height>8388608/r.width ||
        r.x>std::numeric_limits<std::int64_t>::max()-(r.width-1) ||
        r.y>std::numeric_limits<std::int64_t>::max()-(r.height-1))
        throw std::invalid_argument("Mask checkpoint extent exceeds bounded custody");
    const auto area=static_cast<std::size_t>(r.width*r.height);
    if (saved.occupied.size()>area) throw std::invalid_argument("Mask checkpoint occupancy exceeds area");
    std::uint64_t previous=0;
    for (std::size_t i=0;i<saved.occupied.size();++i) {
        const auto [index,id]=saved.occupied[i];
        if (index>=area || id==0 || id>kMaximumTransientBodies || (i!=0 && index<=previous))
            throw std::invalid_argument("Mask checkpoint identity or canonical ordering is invalid");
        previous=index;
    }
    // Allocate and validate before touching even the private destination.
    std::vector<std::uint16_t> body_ids(area,0);
    std::vector<std::size_t> occupied;
    occupied.reserve(area);
    for (const auto& [index,id] : saved.occupied) {
        body_ids[static_cast<std::size_t>(index)]=id;
        occupied.push_back(static_cast<std::size_t>(index));
    }
    masks.region=r;
    masks.body_ids=std::move(body_ids);
    masks.occupied_indices=std::move(occupied);
    masks.granular_wrenches=saved.granular_wrenches;
    for (const auto& [index,id] : saved.occupied) {
        (void)index;
        masks.body_high_water=std::max(masks.body_high_water,id);
    }
}

void World::configure_transient_obstacles(RectI64 region, bool reserve_full_occupancy) {
    if (object_shard_mutations_) object_shard_mutations_->end_owner_chemistry_tick();
    require_healthy();
    if (region.width <= 0 || region.height <= 0) {
        throw std::invalid_argument("transient obstacle dimensions must be positive");
    }
    const auto width = static_cast<std::uint64_t>(region.width);
    const auto height = static_cast<std::uint64_t>(region.height);
    if (width > std::numeric_limits<std::size_t>::max() / height) {
        throw std::overflow_error("transient obstacle field exceeds addressable size");
    }
    // Prepare the derived column bounds before mutating the mask. Only Wave
    // Worlds use this storage, bounded by the already admitted dense field.
    // The solver retains its conservative occupied-rectangle fallback.
#if defined(CYBERSAND_WAVE_FORCE_RECTANGULAR_MASK)
    // Diagnostic build: exercise the conservative fallback with actual bodies.
    constexpr std::size_t columns = 0;
#else
    const auto columns = wave_ != nullptr ? static_cast<std::size_t>(width) : std::size_t{0};
#endif
    std::vector<std::uint64_t> wave_column_first_row(columns, std::numeric_limits<std::uint64_t>::max());
    std::vector<std::uint64_t> wave_column_last_row(columns, 0U);
    (void)witness_discovery_rect(
        transient_obstacles_->region, soliding::ProducerReason::TransientMask, 0);
    clear_transient_obstacles();
    transient_obstacles_->region = region;
    const auto required = static_cast<std::size_t>(width * height);
    if (transient_obstacles_->body_ids.size() != required) {
        transient_obstacles_->body_ids.assign(required, 0U);
    }
    transient_obstacles_->occupied_indices.reserve(
        reserve_full_occupancy ? required : std::min<std::size_t>(required, 64U * 256U));
    transient_obstacles_->wave_column_first_row.swap(wave_column_first_row);
    transient_obstacles_->wave_column_last_row.swap(wave_column_last_row);
    (void)witness_discovery_rect(
        region, soliding::ProducerReason::TransientMask, 0);
}

World::TransientCompositionReceipt World::compose_transient_obstacles(
    std::span<const TransientCompositionCell> immutable_gcr,
    std::span<const TransientCompositionCell> mutable_shards,
    std::uint16_t first_shard_body_id, bool ordered_by_owner, std::span<const std::uint8_t> still) {
    TransientCompositionReceipt receipt{};
    // The one World owner must call this only between ticks, after collecting
    // *both* sources. Nothing is written during admission, including on overlap.
    if (object_shard_mutations_) object_shard_mutations_->end_owner_chemistry_tick();
    auto& state = *transient_obstacles_;
    receipt.world_token = state.world_token;
    receipt.revision = state.composition_revision;
    receipt.completed_tick = completed_tick_index();
    if (tick_failed_ || tick_in_progress_) {
        receipt.outcome = TransientCompositionOutcome::Held;
        return receipt;
    }
    // A rejected attempted update is not a licence to consume an old contact
    // mask. Leave its cells untouched, but fence the prior successful receipt.
    state.composition_live = false;
    if (state.world_token == 0 || first_shard_body_id < 2 || first_shard_body_id > kMaximumTransientBodies ||
        state.region.width <= 0 || state.region.height <= 0 ||
        state.composition_revision == std::numeric_limits<std::uint64_t>::max())
        return receipt;
    const auto count = immutable_gcr.size() + mutable_shards.size();
    if (count < immutable_gcr.size() || count > state.occupied_indices.capacity()) {
        receipt.outcome = TransientCompositionOutcome::Capacity;
        return receipt;
    }
    // Every input is row-major strictly increasing. This admits a streaming
    // merge and detects cross-domain overlap with no heap allocation or full
    // canvas scan on the ordinary owner thread.
    const auto index_of = [&](const TransientCompositionCell& cell) -> std::size_t {
        return (static_cast<std::size_t>(static_cast<std::uint64_t>(cell.y) -
                static_cast<std::uint64_t>(state.region.y)) *
                static_cast<std::size_t>(state.region.width)) +
               static_cast<std::size_t>(static_cast<std::uint64_t>(cell.x) -
                static_cast<std::uint64_t>(state.region.x));
    };
    const auto valid_cell = [&](const TransientCompositionCell& cell, bool shard) {
        if (cell.body_id == 0 || cell.body_id > kMaximumTransientBodies ||
            (shard ? cell.body_id < first_shard_body_id
                   : cell.body_id >= first_shard_body_id) ||
            cell.x < state.region.x || cell.y < state.region.y) return false;
        const auto dx = static_cast<std::uint64_t>(cell.x) - static_cast<std::uint64_t>(state.region.x);
        const auto dy = static_cast<std::uint64_t>(cell.y) - static_cast<std::uint64_t>(state.region.y);
        return dx < static_cast<std::uint64_t>(state.region.width) &&
               dy < static_cast<std::uint64_t>(state.region.height);
    };
    const auto valid_list = [&](std::span<const TransientCompositionCell> cells, bool shard) {
        std::size_t previous{};
        bool first = true;
        for (const auto& cell : cells) {
            if (!valid_cell(cell, shard)) return false;
            const auto index = index_of(cell);
            if (!first && index <= previous) return false;
            previous = index;
            first = false;
        }
        return true;
    };
    // Both lists come from the one coordinator that sorted and separated them,
    // so the pass that writes them can also be the pass that checks them.
    // The fast sweep uses one global lattice of complete activity blocks.
    // A single-worker World can instead end each chunk with a partial block.
    if (ordered_by_owner && !settled_discovery_ && config_.chunk_size % config_.activity_block_size == 0 &&
        state.body_ids.size()==static_cast<std::size_t>(state.region.width)*static_cast<std::size_t>(state.region.height)) {
        if (!compose_ordered(immutable_gcr, mutable_shards, first_shard_body_id, still)) return receipt;
        state.composition_live = true;
        receipt.revision = ++state.composition_revision;
        receipt.gcr_cells = immutable_gcr.size();
        receipt.shard_cells = mutable_shards.size();
        receipt.outcome = TransientCompositionOutcome::Applied;
        return receipt;
    }
    if (!valid_list(immutable_gcr, false) || !valid_list(mutable_shards, true))
        return receipt;
    std::size_t g = 0, s = 0;
    while (g < immutable_gcr.size() && s < mutable_shards.size()) {
        const auto gi = index_of(immutable_gcr[g]);
        const auto si = index_of(mutable_shards[s]);
        if (gi == si) {
            receipt.outcome = TransientCompositionOutcome::Overlap;
            return receipt;
        }
        gi < si ? ++g : ++s;
    }
    state.composing = true;
    try {
        clear_transient_obstacles();
        state.compose_run = {};
        for (const auto& cell : immutable_gcr)
            if (!set_transient_obstacle(cell.x, cell.y, cell.body_id)) {
                state.composing = false;
                quarantine_external_coupling();
                receipt.outcome = TransientCompositionOutcome::Quarantined;
                return receipt;
            }
        for (const auto& cell : mutable_shards)
            if (!set_transient_obstacle(cell.x, cell.y, cell.body_id)) {
                state.composing = false;
                quarantine_external_coupling();
                receipt.outcome = TransientCompositionOutcome::Quarantined;
                return receipt;
            }
    } catch (...) {
        state.composing = false;
        quarantine_external_coupling();
        receipt.outcome = TransientCompositionOutcome::Quarantined;
        return receipt;
    }
    state.composing = false;
    state.composition_live = true;
    receipt.revision = ++state.composition_revision;
    receipt.gcr_cells = immutable_gcr.size();
    receipt.shard_cells = mutable_shards.size();
    receipt.outcome = TransientCompositionOutcome::Applied;
    return receipt;
}

bool World::run_owner_tasks(std::size_t count, void* context, void (*task)(void*, std::size_t) noexcept) const {
    if (tick_failed_ || tick_in_progress_ || parallel_ == nullptr || parallel_->pool == nullptr) return false;
    parallel_->pool->dispatch(count, context, task);
    return true;
}

// Same final mask, contact reset and wake set as clear + set of every cell.
// Wakes are idempotent inside one owner call, so each touched activity block is
// woken once: "own" blocks hold a masked cell, "near" blocks touch one.
bool World::compose_ordered(std::span<const TransientCompositionCell> immutable_gcr,
                         std::span<const TransientCompositionCell> mutable_shards,
                         std::uint16_t first_shard_body_id, std::span<const std::uint8_t> still) {
    if (config_.chunk_size % config_.activity_block_size != 0) return false;
    const auto at_rest = [still, first_shard_body_id](std::uint16_t id) {
        return id >= first_shard_body_id && static_cast<std::size_t>(id - first_shard_body_id) < still.size() &&
            still[static_cast<std::size_t>(id - first_shard_body_id)] != 0U;
    };
    auto& state = *transient_obstacles_;
    const auto width = static_cast<std::size_t>(state.region.width);
    const auto block = static_cast<std::int64_t>(config_.activity_block_size);
    wake_cover_ = wake_overlap_ = wake_unchanged_ = wake_sweep_ = wake_contact_ = 0;
    if (trace_shard_wakes_) {
        // Symmetric difference counts both vacated and newly covered carriers.
        wake_cover_ = state.occupied_indices.size() + immutable_gcr.size() + mutable_shards.size();
        for (const auto cells : {immutable_gcr, mutable_shards}) for (const auto& cell : cells) {
            const auto x = static_cast<std::uint64_t>(cell.x - state.region.x);
            const auto y = static_cast<std::uint64_t>(cell.y - state.region.y);
            if (x >= width || y >= static_cast<std::uint64_t>(state.region.height)) continue;
            const auto old = state.body_ids[static_cast<std::size_t>(y) * width + static_cast<std::size_t>(x)];
            if (old == 0) continue;
            wake_cover_ -= 2U;
            if (old == cell.body_id) ++wake_unchanged_;
            else ++wake_overlap_;
        }
    }
    const auto rx = state.region.x, ry = state.region.y;
    const auto bx0 = floor_div(rx - 1, block), by0 = floor_div(ry - 1, block);
    const auto bw = static_cast<std::size_t>(floor_div(rx + state.region.width, block) - bx0 + 1);
    const auto bh = static_cast<std::size_t>(floor_div(ry + state.region.height, block) - by0 + 1);
    static thread_local std::vector<std::uint8_t> marks;
    marks.assign(bw * bh, 0U);
    // The row belongs to exactly one band until the spill merge. Bound each
    // sweep to the span containing marks instead of rereading the whole grid.
    struct Span { std::size_t first, end; };
    static thread_local std::vector<Span> spans;
    spans.assign(bh, Span{bw, 0});
    auto* const rows = spans.data();
    const auto extend = [rows](std::size_t r, std::size_t a, std::size_t b) {
        rows[r].first = std::min(rows[r].first, a);
        rows[r].end = std::max(rows[r].end, b + 1);
    };
    const bool columns = width == state.wave_column_first_row.size() && width == state.wave_column_last_row.size();
    if (columns && state.occupied_indices.size() > width) {
        std::fill(state.wave_column_first_row.begin(), state.wave_column_first_row.end(), std::numeric_limits<std::uint64_t>::max());
        std::fill(state.wave_column_last_row.begin(), state.wave_column_last_row.end(), 0U);
    } else if (columns) for (const auto index : state.occupied_indices) {
        state.wave_column_first_row[index % width] = std::numeric_limits<std::uint64_t>::max();
        state.wave_column_last_row[index % width] = 0U;
    }
    // Pressure keeps proofs about single cells. Only a cell that another body, or
    // none, now covers can break one, so a slab that slides by a cell renews its
    // edges and not its whole area.
    static thread_local std::vector<std::uint16_t> covered;
    static thread_local std::vector<std::size_t> uncovered;
    if (pressure_ != nullptr) {
        covered.resize(state.body_ids.size(), 0U);
        uncovered.assign(state.occupied_indices.begin(), state.occupied_indices.end());
        for (const auto index : uncovered) covered[index] = state.body_ids[index];
    }
    // Bands of whole block rows share the work with the idle workers. A band writes
    // its own cells and marks; what it marks in the rows next to it is kept aside.
    constexpr std::size_t kBands = 24, kWorthBands = 16384;
    struct Band { std::size_t row = 0, end = 0; std::uint16_t high = 0; bool fine = true; };
    std::array<Band, kBands> bands{};
    std::size_t band_count = 1;
    bands[0].end = bh;
    const auto old_split = static_cast<std::size_t>(std::is_sorted_until(state.occupied_indices.begin(), state.occupied_indices.end()) - state.occupied_indices.begin());
    const bool in_order = std::is_sorted(state.occupied_indices.begin() + static_cast<std::ptrdiff_t>(old_split), state.occupied_indices.end());
    if (in_order && mutable_shards.size() >= kWorthBands && parallel_ != nullptr && parallel_->pool != nullptr) {
        band_count = 0;
        std::size_t row = 0;
        for (std::size_t i = 1; i < kBands; ++i) {
            const auto next = static_cast<std::size_t>(floor_div(mutable_shards[mutable_shards.size() * i / kBands].y, block) - by0);
            if (next <= row || next >= bh) continue;
            bands[band_count++] = {row, next}; row = next;
        }
        bands[band_count++] = {row, bh};
    }
    static thread_local std::vector<std::uint8_t> spills;
    spills.assign(band_count * 2U * bw, 0U);
    auto& cleared = state.cleared_indices;
    cleared.reserve(state.occupied_indices.capacity());
    cleared.swap(state.occupied_indices);
    state.occupied_indices.resize(immutable_gcr.size() + mutable_shards.size());
    auto* const mark_rows = marks.data(); auto* const spill_rows = spills.data();
    const std::span<const std::size_t> old(cleared);
    const auto work = [&](std::size_t job) noexcept {
        auto& band = bands[job];
        const auto row_of = [&](std::size_t r) {
            return r < band.row ? spill_rows + job * 2U * bw : r >= band.end ? spill_rows + (job * 2U + 1U) * bw : mark_rows + r * bw;
        };
        // What a still body covers only marks where something may be eating or burning it.
        const auto run = [&](std::int64_t x0, std::int64_t x1, std::int64_t y, bool rest = false) {
            const std::uint8_t touched = rest ? 0U : 1U, beside = rest ? 4U : 2U;
            auto* own = row_of(static_cast<std::size_t>(floor_div(y, block) - by0));
            const auto a = static_cast<std::size_t>(floor_div(x0, block) - bx0), b = static_cast<std::size_t>(floor_div(x1, block) - bx0);
            for (auto i = a; i <= b; ++i) own[i] |= touched;
            const auto na = static_cast<std::size_t>(floor_div(x0 - 1, block) - bx0), nb = static_cast<std::size_t>(floor_div(x1 + 1, block) - bx0);
            const auto r0 = static_cast<std::size_t>(floor_div(y - 1, block) - by0), r1 = static_cast<std::size_t>(floor_div(y + 1, block) - by0);
            for (auto r = r0; r <= r1; ++r) {
                if (r >= band.row && r < band.end) extend(r, na, nb);
                auto* near = row_of(r);
                for (auto i = na; i <= nb; ++i) near[i] |= beside;
            }
        };
        const bool whole = band_count == 1;
        const auto first_y = std::max(ry, (by0 + static_cast<std::int64_t>(band.row)) * block);
        const auto end_y = std::min(ry + state.region.height, (by0 + static_cast<std::int64_t>(band.end)) * block);
        const auto first_index = static_cast<std::size_t>(first_y - ry) * width, end_index = static_cast<std::size_t>(end_y - ry) * width;
        const auto wipe = [&](std::span<const std::size_t> cells) {
            if (!whole) cells = cells.subspan(static_cast<std::size_t>(std::lower_bound(cells.begin(), cells.end(), first_index) - cells.begin()));
            std::size_t start = 0, last = 0; bool open = false;
            const auto close = [&] { if (open) run(rx + static_cast<std::int64_t>(start % width), rx + static_cast<std::int64_t>(last % width), ry + static_cast<std::int64_t>(start / width)); };
            for (const auto index : cells) {
                if (!whole && index >= end_index) break;
                const bool rest = at_rest(state.body_ids[index]);
                state.body_ids[index] = 0U;
                if (rest) continue;
                if (open && index == last + 1 && index % width != 0) { last = index; continue; }
                close(); start = last = index; open = true;
            }
            close();
        };
        if (whole) wipe(old);
        else { wipe(old.first(old_split)); wipe(old.subspan(old_split)); }
        const auto put = [&](std::span<const TransientCompositionCell> cells, std::size_t offset) {
            const auto from = whole ? std::size_t{0} : static_cast<std::size_t>(std::lower_bound(cells.begin(), cells.end(), first_y, [](const auto& c, std::int64_t y) { return c.y < y; }) - cells.begin());
            const auto to = whole ? cells.size() : static_cast<std::size_t>(std::lower_bound(cells.begin(), cells.end(), end_y, [](const auto& c, std::int64_t y) { return c.y < y; }) - cells.begin());
            auto* out = state.occupied_indices.data() + offset + from;
            // Kept here, not in the band: the workers' bands share cache lines.
            std::uint16_t high = 0;
            std::int64_t sx = 0, ex = 0, sy = 0; bool live = false, rest = false;
            for (auto i = from; i < to; ++i) {
                const auto& cell = cells[i];
                const auto lx = static_cast<std::uint64_t>(cell.x - rx), ly = static_cast<std::uint64_t>(cell.y - ry);
                const auto index = static_cast<std::size_t>(ly) * width + static_cast<std::size_t>(lx);
                if (lx >= width || index >= state.body_ids.size() || state.body_ids[index] != 0U) { band.fine = false; return; }
                state.body_ids[index] = cell.body_id; *out++ = index; high = std::max(high, cell.body_id);
                const bool still_cell = at_rest(cell.body_id);
                if (live && cell.y == sy && cell.x == ex + 1 && still_cell == rest) { ex = cell.x; continue; }
                if (live) run(sx, ex, sy, rest);
                sx = ex = cell.x; sy = cell.y; live = true; rest = still_cell;
            }
            if (live) run(sx, ex, sy, rest);
            band.high = std::max(band.high, high);
        };
        put(immutable_gcr, 0); if (band.fine) put(mutable_shards, immutable_gcr.size());
    };
    using Work = std::remove_const_t<decltype(work)>;
    if (band_count > 1) parallel_->pool->dispatch(band_count, const_cast<Work*>(&work), [](void* self, std::size_t job) noexcept { (*static_cast<const Work*>(self))(job); });
    else work(0);
    state.reset_contacts();
    reset_ballistic_body_impulses();
    bool fine = true;
    for (std::size_t job = 0; job < band_count; ++job) {
        const auto& band = bands[job];
        fine = fine && band.fine;
        state.body_high_water = std::max(state.body_high_water, band.high);
        const auto merge = [&](std::size_t r, std::size_t spill) {
            for (std::size_t i = 0; i < bw; ++i) if (const auto mark = spills[spill * bw + i]) {
                marks[r * bw + i] |= mark;
                extend(r, i, i);
            }
        };
        if (band.row > 0) merge(band.row - 1, job * 2U);
        if (band.end < bh) merge(band.end, job * 2U + 1U);
    }
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // Every cell beside a mask that came or went lies in a marked block.
    if (botanical_cache_ever_populated_) for (std::size_t r = 0; r < bh; ++r) for (auto c = rows[r].first; c < rows[r].end; ++c) {
        if ((marks[r * bw + c] & 2U) == 0U) continue;
        auto end = c + 1;
        while (end < bw && (marks[r * bw + end] & 2U) != 0U) ++end;
        const auto x = (bx0 + static_cast<std::int64_t>(c)) * block, y = (by0 + static_cast<std::int64_t>(r)) * block;
        invalidate_botanical_noops(x + 1, y + 1, x + static_cast<std::int64_t>(end - c) * block - 2, y + block - 2);
        c = end;
    }
#endif
    if (pressure_ != nullptr) {
        const auto renew = [&](std::span<const std::size_t> cells) {
            std::size_t first = 0, end = 0; // [first, end) is one row's run of changed cells.
            const auto flush = [&] {
                while (first < end) {
                    const auto at = address(rx + static_cast<std::int64_t>(first % width), ry + static_cast<std::int64_t>(first / width));
                    const auto room = std::min<std::size_t>(end - first, static_cast<std::size_t>(config_.chunk_size - at.local_x));
                    invalidate_pressure_input(at.chunk, at.local_x, at.local_y, at.local_x + static_cast<std::int32_t>(room) - 1, at.local_y, true);
                    first += room;
                }
            };
            for (const auto index : cells) {
                if (state.body_ids[index] == covered[index]) continue;
                if (index == end && first < end && index % width != 0) { ++end; continue; }
                flush();
                first = index; end = index + 1;
            }
            flush();
        };
        renew(uncovered);
        if (fine) renew(state.occupied_indices);
        for (const auto index : uncovered) covered[index] = 0U;
    }
    if (!fine) { quarantine_external_coupling(); return false; }
    // Lava, Acid and Fire act on a piece only while they are awake, and beside one that lies
    // still nothing else keeps them so.
    const auto bites = [](Material m) { return m == Material::Lava || m == Material::Acid || m == Material::Fire; };
    const bool biting = quantity_.material_cells[static_cast<std::size_t>(Material::Lava)] != 0U ||
        quantity_.material_cells[static_cast<std::size_t>(Material::Acid)] != 0U || quantity_.material_cells[static_cast<std::size_t>(Material::Fire)] != 0U;
    for (std::size_t r = 0; r < bh; ++r) for (auto c = rows[r].first; c < rows[r].end; ++c) {
        auto mark = marks[r * bw + c];
        if (mark == 0U || (mark == 4U && !biting)) continue;
        const auto x = (bx0 + static_cast<std::int64_t>(c)) * block, y = (by0 + static_cast<std::int64_t>(r)) * block;
        const auto at = address(x, y);
        auto* chunk = find_chunk(at.chunk);
        if (chunk == nullptr) continue;
        if ((mark & 1U) != 0U) { wake_wave_chunk_for_body(*chunk); keep_cell_active(x, y, nullptr); }
        if ((mark & 2U) != 0U) ++wake_sweep_;
        if ((mark & 6U) == 4U && biting && chunk->non_empty_cell_count != 0) {
            const auto side = std::min(config_.activity_block_size, config_.chunk_size);
            for (std::int32_t dy = 0; dy < side && (mark & 2U) == 0U; ++dy) {
                const auto* row = chunk->cells.data() + at.index + static_cast<std::size_t>(dy) * static_cast<std::size_t>(config_.chunk_size);
                if (std::any_of(row, row + side, [&](const auto& cell) { return bites(cell.material_value()); })) { mark |= 2U; ++wake_contact_; }
            }
        }
        if ((mark & 2U) == 0U || chunk->non_empty_cell_count == 0) continue;
        auto& b = chunk->activity_blocks[static_cast<std::size_t>(at.local_y / config_.activity_block_size) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) + static_cast<std::size_t>(at.local_x / config_.activity_block_size)];
        if (!b.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
        b.active = true; b.quiet_ticks = 0; chunk->active = true;
    }
    return true;
}

void World::hard_rows(std::int64_t x, std::int64_t y, std::array<std::uint64_t, 64>& out) const {
    static const auto hard = [] { std::array<std::uint8_t, kMaterialCapacity> t{}; for (std::size_t m = 0; m < kMaterialDefinitions.size(); ++m) t[m] = MaterialRules::is_hard_surface(static_cast<Material>(m)) ? 1U : 0U; return t; }();
    for (std::int64_t row = 0; row < 64; ++row) {
        std::uint64_t word = 0;
        for (std::int64_t done = 0; done < 64;) {
            const auto at = address(x + done, y + row);
            const auto run = std::min<std::int64_t>(64 - done, config_.chunk_size - at.local_x);
            const auto* chunk = find_chunk(at.chunk);
            if (chunk != nullptr && chunk->non_empty_cell_count != 0U) {
                const auto* cells = chunk->cells.data() + at.index;
                for (std::int64_t i = 0; i < run; ++i) word |= static_cast<std::uint64_t>(hard[static_cast<std::uint16_t>(cells[i].material_value())]) << (done + i);
            }
            done += run;
        }
        out[static_cast<std::size_t>(row)] = word;
    }
}

float World::strain_block(std::int64_t x, std::int64_t y, std::array<Material, 64>& cells) const {
    const auto& masks = *transient_obstacles_;
    const bool masked = !masks.occupied_indices.empty() && x >= masks.region.x && y >= masks.region.y &&
        x + 8 <= masks.region.x + masks.region.width && y + 8 <= masks.region.y + masks.region.height;
    float loose = 0.F;
    // Strain uses the attachment origin. An offset region or a custom chunk
    // size can place this block over up to four independent storage chunks.
    const auto first = address(x, y);
    const auto* chunk = find_chunk(first.chunk);
    if (first.local_x + 8 > config_.chunk_size || first.local_y + 8 > config_.chunk_size) {
        for (std::int64_t j = 0; j < 8; ++j) for (std::int64_t i = 0; i < 8; ++i) {
            const auto m = stored_material(x + i, y + j);
            cells[static_cast<std::size_t>(j * 8 + i)] = m;
            loose += object_shard::kStrain.loose[static_cast<std::uint16_t>(m)];
        }
    } else if (chunk == nullptr || chunk->non_empty_cell_count == 0U) cells.fill(Material::Empty);
    else for (std::size_t j = 0; j < 8; ++j) {
        const auto* row = chunk->cells.data() + first.index + j * static_cast<std::size_t>(config_.chunk_size);
        for (std::size_t i = 0; i < 8; ++i) {
            const auto m = row[i].material_value();
            cells[j * 8 + i] = m; loose += object_shard::kStrain.loose[static_cast<std::uint16_t>(m)];
        }
    }
    if (masked) for (std::int64_t j = 0; j < 8; ++j) {
        const auto* mask = masks.body_ids.data() + static_cast<std::size_t>(y + j - masks.region.y) * static_cast<std::size_t>(masks.region.width) + static_cast<std::size_t>(x - masks.region.x);
        for (int i = 0; i < 8; ++i) if (mask[i] != 0U) loose += 1.F;
    }
    return loose;
}

void World::awake_blocks(const std::function<void(std::int64_t, std::int64_t)>& each) const {
    const auto size = static_cast<std::int64_t>(config_.chunk_size);
    for (const auto& [at, chunk] : chunks_) if (chunk->active)
        for (std::int64_t y = 0; y < size; y += 8) for (std::int64_t x = 0; x < size; x += 8) each(at.x * size + x, at.y * size + y);
}

void World::masked_blocks(RectI64 region, std::vector<std::uint32_t>& out, std::span<std::uint8_t> counts) const {
    const auto& masks = *transient_obstacles_;
    const auto width = static_cast<std::uint32_t>(masks.region.width);
    const auto columns = static_cast<std::uint32_t>((region.width+7)/8);
    out.clear();
    if (region.x!=masks.region.x || region.y!=masks.region.y || region.width!=masks.region.width ||
        region.height!=masks.region.height) {
        for (const auto at : masks.occupied_indices) {
            const auto x=masks.region.x+static_cast<std::int64_t>(at%width)-region.x;
            const auto y=masks.region.y+static_cast<std::int64_t>(at/width)-region.y;
            if (x<0 || x>=region.width || y<0 || y>=region.height) continue;
            const auto id=static_cast<std::uint32_t>((y/8)*columns+x/8);
            if (counts[id]++==0) out.push_back(id);
            if ((at%width&7U)==0U || (at/width&7U)==0U) counts[id]|=0x80U;
        }
        return;
    }
    // The only body term in strain_block is one per occupied cell. Group
    // contiguous row runs and retain their exact count, including tiny pieces
    // between grid lines. The two ordered domains may share a block.
    // Preserve the original legacy wake witness (an occupied cell at a
    // multiple of eight on either axis) separately from actual load.
    std::uint32_t start=0, end=0, base=0, row_witness=0;
    for (const auto index : masks.occupied_indices) {
        const auto at=static_cast<std::uint32_t>(index);
        if (at<start || at>=end) {
            const auto row=at/width;
            start=row*width; end=start+width; base=(row>>3U)*columns;
            row_witness=(row&7U)==0U ? 0x80U : 0U;
        }
        const auto block=base+((at-start)>>3U);
        if (counts[block]++==0) out.push_back(block);
        counts[block]|=static_cast<std::uint8_t>(row_witness | (((at-start)&7U)==0U ? 0x80U : 0U));
    }
}

std::int64_t World::next_in_row(std::int64_t x, std::int64_t last, std::int64_t y, Material material) const {
    while (x <= last) {
        const auto at = address(x, y);
        const auto run = std::min<std::int64_t>(last - x + 1, config_.chunk_size - at.local_x);
        const auto* chunk = find_chunk(at.chunk);
        if (chunk != nullptr && chunk->non_empty_cell_count != 0U) {
            const auto* cells = chunk->cells.data() + at.index;
            for (std::int64_t i = 0; i < run; ++i) if (cells[i].material_value() == material) return x + i;
        }
        x += run;
    }
    return last + 1;
}

void World::read_materials(std::span<const std::uint32_t> indices, RectI64 region, std::uint16_t* out,
                           std::size_t* read, std::size_t* skipped) const noexcept {
    const auto width = static_cast<std::uint32_t>(region.width);
    std::size_t i = 0;
    while (i < indices.size()) {
        const auto first = indices[i];
        const auto x = region.x + static_cast<std::int64_t>(first % width), y = region.y + static_cast<std::int64_t>(first / width);
        const auto at = address(x, y);
        const auto* chunk = find_chunk(at.chunk);
        const auto room = std::min<std::uint32_t>(static_cast<std::uint32_t>(config_.chunk_size - at.local_x), width - first % width);
        const auto* cells = chunk == nullptr || chunk->non_empty_cell_count == 0U ? nullptr : chunk->cells.data() + at.index;
        if (read) ++*read;
        if (skipped && !cells) ++*skipped;
        for (; i < indices.size() && indices[i] - first < room; ++i)
            out[i] = cells == nullptr ? std::uint8_t{0} : static_cast<std::uint16_t>(cells[indices[i] - first].material_value());
    }
}

bool World::transient_mask_stands(const TransientCompositionReceipt& receipt) const noexcept {
    const auto& state = *transient_obstacles_;
    return !tick_failed_ && state.composition_live && receipt.outcome == TransientCompositionOutcome::Applied &&
        receipt.world_token != 0 && receipt.world_token == state.world_token &&
        receipt.revision != 0 && receipt.revision == state.composition_revision;
}

bool World::transient_composition_current(
    const TransientCompositionReceipt& receipt) const noexcept {
    const auto& state = *transient_obstacles_;
    return !tick_failed_ && state.composition_live &&
        receipt.outcome == TransientCompositionOutcome::Applied &&
        receipt.world_token != 0 && receipt.world_token == state.world_token &&
        receipt.completed_tick == completed_tick_index() && receipt.revision != 0 &&
        receipt.revision == state.composition_revision;
}

void World::clear_transient_obstacles() {
    require_healthy();
    if (object_shard_mutations_) object_shard_mutations_->end_owner_chemistry_tick();
    auto& state = *transient_obstacles_;
    state.composition_live = false;
    const auto width = state.region.width;
    TransientObstacleState::WakeRun run;
    if (width > 0) {
        for (const auto index : state.occupied_indices) {
            if (index >= state.body_ids.size()) continue;
            state.body_ids[index] = 0U;
            if (static_cast<std::size_t>(width) == state.wave_column_first_row.size() &&
                static_cast<std::size_t>(width) == state.wave_column_last_row.size()) {
                state.wave_column_first_row[index % static_cast<std::size_t>(width)] = std::numeric_limits<std::uint64_t>::max();
                state.wave_column_last_row[index % static_cast<std::size_t>(width)] = 0U;
            }
            const auto local_x = static_cast<std::int64_t>(index % static_cast<std::size_t>(width));
            const auto local_y = static_cast<std::int64_t>(index / static_cast<std::size_t>(width));
            // IDs and per-column coverage were still cleared for every cell.
            if (run.covers(state.region.x + local_x, state.region.y + local_y)) {
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
                invalidate_botanical_noops(state.region.x + local_x, state.region.y + local_y,
                                           state.region.x + local_x, state.region.y + local_y);
#endif
                continue;
            }
            const auto at = address(state.region.x + local_x, state.region.y + local_y);
            // Pressure invalidations and discovery witnesses are per cell.
            if (!pressure_ && !settled_discovery_)
                run.remember(state.region.x + local_x, state.region.y + local_y,
                             at.local_x, config_.activity_block_size, config_.chunk_size);
            invalidate_pressure_input(at.chunk, at.local_x, at.local_y, at.local_x, at.local_y, true);
            // A mask change has no material write to wake its own block.
            if (auto* masked = find_chunk(at.chunk); masked != nullptr) wake_wave_chunk_for_body(*masked);
            keep_cell_active(state.region.x + local_x, state.region.y + local_y, nullptr);
            wake_cell_neighborhood(state.region.x + local_x, state.region.y + local_y);
            witness_discovery_mask_cell(
                state.region.x + local_x, state.region.y + local_y, false);
        }
    }
    state.occupied_indices.clear();
    state.reset_contacts();
    reset_ballistic_body_impulses();
}

std::uint16_t World::transient_obstacle_at(std::int64_t x, std::int64_t y) const noexcept {
    return obstacle_at(x, y);
}

inline std::uint16_t World::obstacle_at(std::int64_t x, std::int64_t y) const noexcept {
    const auto& state = *transient_obstacles_;
    if (state.region.width <= 0 || state.region.height <= 0 ||
        x < state.region.x || y < state.region.y) {
        return 0U;
    }
    // x/y are already >= the mask origin. Unsigned subtraction represents the
    // full non-negative distance without signed overflow for distant chunks.
    const auto local_x = static_cast<std::uint64_t>(x) - static_cast<std::uint64_t>(state.region.x);
    const auto local_y = static_cast<std::uint64_t>(y) - static_cast<std::uint64_t>(state.region.y);
    if (local_x >= static_cast<std::uint64_t>(state.region.width) ||
        local_y >= static_cast<std::uint64_t>(state.region.height)) return 0U;
    const auto index = static_cast<std::size_t>(local_y) *
                           static_cast<std::size_t>(state.region.width) +
                       static_cast<std::size_t>(local_x);
    return index < state.body_ids.size() ? state.body_ids[index] : 0U;
}

bool World::set_transient_obstacle(std::int64_t x, std::int64_t y,
                                   std::uint16_t body_id) {
    if (tick_failed_) return false;
    auto& state = *transient_obstacles_;
    if (!state.composing) {
        state.composition_live = false;
        if (object_shard_mutations_) object_shard_mutations_->end_owner_chemistry_tick();
    }
    if (body_id == 0U || body_id > kMaximumTransientBodies ||
        state.region.width <= 0 || state.region.height <= 0 ||
        x < state.region.x || y < state.region.y) {
        return false;
    }
    const auto local_x = static_cast<std::uint64_t>(x) - static_cast<std::uint64_t>(state.region.x);
    const auto local_y = static_cast<std::uint64_t>(y) - static_cast<std::uint64_t>(state.region.y);
    if (local_x >= static_cast<std::uint64_t>(state.region.width) ||
        local_y >= static_cast<std::uint64_t>(state.region.height)) return false;
    const auto index = static_cast<std::size_t>(local_y) *
                           static_cast<std::size_t>(state.region.width) +
                       static_cast<std::size_t>(local_x);
    auto& slot = state.body_ids[index];
    if (slot != 0U) return false;
    slot = body_id;
    state.body_high_water = std::max(state.body_high_water, body_id);
    if (state.composing && state.compose_run.covers(x, y)) {
        state.occupied_indices.push_back(index);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        invalidate_botanical_noops(x, y, x, y);
#endif
        return true;
    }
    const auto at = address(x, y);
    if (state.composing && !pressure_ && !settled_discovery_)
        state.compose_run.remember(x, y, at.local_x, config_.activity_block_size, config_.chunk_size);
    invalidate_pressure_input(at.chunk, at.local_x, at.local_y, at.local_x, at.local_y, true);
    state.occupied_indices.push_back(index);
    if (auto* masked = find_chunk(at.chunk); masked != nullptr) wake_wave_chunk_for_body(*masked);
    keep_cell_active(x, y, nullptr);
    wake_cell_neighborhood(x, y);
    witness_discovery_mask_cell(x, y, true);
    return true;
}

bool World::relocate_stored_cell(std::int64_t from_x, std::int64_t from_y,
                                 std::int64_t to_x, std::int64_t to_y) {
    if (tick_failed_) return false;
    if (material_at(from_x, from_y) == Material::Empty ||
        material_at(to_x, to_y) != Material::Empty ||
        obstacle_at(to_x, to_y) != 0U) {
        return false;
    }
    move_cell(from_x, from_y, to_x, to_y, false, nullptr);
    return true;
}

PlayerMaterialFieldResult World::apply_player_material_field(
    const PlayerMaterialFieldCommand& command) {
    PlayerMaterialFieldResult result;
    if (tick_failed_) {
        result.outcome = PlayerMaterialFieldOutcome::WorldFailed;
        return result;
    }
    if (tick_in_progress_) {
        result.outcome = PlayerMaterialFieldOutcome::TickInProgress;
        return result;
    }
    // Deliberately finite gameplay envelope, with ample room for signed/core/
    // chunk-seam fixtures. Validation precedes all mutations and narrowing.
    constexpr std::int64_t coordinate_limit = 1'000'000'000;
    const auto& bounds = command.bounds;
    if ((command.material != Material::Sand && command.material != Material::Water) ||
        command.mode > 3U || command.phase > 2'147'483'647ULL ||
        !std::isfinite(command.move_x) || !std::isfinite(command.move_y) ||
        std::abs(command.move_x) > 1.0 || std::abs(command.move_y) > 1.0 ||
        command.move_x * command.move_x + command.move_y * command.move_y > 1.000001 ||
        bounds.width < 1 || bounds.height < 1 || bounds.width > 4096 || bounds.height > 4096 ||
        bounds.x < -coordinate_limit || bounds.x > coordinate_limit ||
        bounds.y < -coordinate_limit || bounds.y > coordinate_limit ||
        command.center_x < bounds.x || command.center_x >= bounds.x + bounds.width ||
        command.center_y < bounds.y || command.center_y >= bounds.y + bounds.height) {
        return result;
    }
    constexpr auto radius = PlayerMaterialFieldCommand::kRadius;
    constexpr auto side = radius * 2 + 1;
    constexpr auto scan_limit = static_cast<std::uint32_t>(side * side);
    struct Parcel {
        std::int64_t x = 0;
        std::int64_t y = 0;
        std::uint16_t quantity = 0;
        double priority = 0.0;
    };
    std::array<Parcel, PlayerMaterialFieldCommand::kMaximumParcels> parcels{};
    std::size_t parcel_count = 0;
    double weighted_x = 0.0;
    double weighted_y = 0.0;
    const bool water = command.material == Material::Water;
    const auto inside = [&bounds](std::int64_t x, std::int64_t y) {
        return x >= bounds.x && y >= bounds.y &&
               x < bounds.x + bounds.width && y < bounds.y + bounds.height;
    };
    // Rotate the bounded snapshot scan so saturation does not permanently
    // favour one corner. Original nonempty source coordinates are captured once;
    // a moved parcel can never occupy an unprocessed, still-nonempty source.
    const auto start = static_cast<std::uint32_t>((command.phase * 997U) % scan_limit);
    for (std::uint32_t index = 0; index < scan_limit; ++index) {
        const auto offset = (start + index) % scan_limit;
        const auto dx = static_cast<std::int32_t>(offset % side) - radius;
        const auto dy = static_cast<std::int32_t>(offset / side) - radius;
        ++result.scanned_cells;
        if (dx * dx + dy * dy > radius * radius) continue;
        const auto x = command.center_x + dx;
        const auto y = command.center_y + dy;
        if (!inside(x, y) || material_at(x, y) != command.material) continue;
        const auto quantity = water ? liquid_mass(x, y) : std::uint16_t{1};
        ++result.observed_cells;
        result.quantity += quantity;
        weighted_x += static_cast<double>(x) * quantity;
        weighted_y += static_cast<double>(y) * quantity;
        if (parcel_count == parcels.size()) continue;
        // Front-first translation opens vacancies for the following cells.
        // Radial spread similarly moves its outer boundary first.
        const double priority = command.mode == 2U && !water
            ? static_cast<double>(dx * dx + dy * dy)
            : command.move_x * dx + (command.move_y - 0.75) * dy;
        parcels[parcel_count++] = {x, y, quantity, priority};
    }
    result.controlled_cells = static_cast<std::uint32_t>(parcel_count);
    result.truncated = result.observed_cells > parcels.size();
    std::sort(parcels.begin(), parcels.begin() + static_cast<std::ptrdiff_t>(parcel_count),
              [](const Parcel& a, const Parcel& b) {
                  if (a.priority != b.priority) return a.priority > b.priority;
                  if (a.y != b.y) return a.y < b.y;
                  return a.x < b.x;
              });
    for (std::size_t index = 0; index < parcel_count; ++index) {
        const auto& parcel = parcels[index];
        if (material_at(parcel.x, parcel.y) != command.material ||
            obstacle_at(parcel.x, parcel.y) != 0U) {
            ++result.blocked_steps;
            continue;
        }
        const double dx = static_cast<double>(parcel.x - command.center_x);
        const double dy = static_cast<double>(parcel.y - command.center_y);
        const double distance = std::sqrt(dx * dx + dy * dy);
        const double normal_x = distance > 0.01 ? dx / distance : 0.0;
        const double normal_y = distance > 0.01 ? dy / distance : -1.0;
        double drive_x = command.move_x;
        double drive_y = command.move_y;
        if (command.mode == 1U && drive_x * drive_x + drive_y * drive_y < 0.01) {
            drive_y = -1.0;
        }
        const double speed = command.mode == 1U ? 2.6 : 1.35;
        double vx = drive_x * speed;
        double vy = drive_y * speed - 1.0; // authored loft counters ordinary gravity
        if (command.mode == 2U && !water) {
            const double spread = distance < 23.0 ? 1.4 : -1.3;
            vx += normal_x * spread;
            vy += normal_y * spread;
        } else if (command.mode == 2U && water) {
            // Squeeze across travel: a low stream for horizontal passage, a
            // narrow column for vertical passage. Actual walls still block it.
            const bool vertical = std::abs(drive_y) > std::abs(drive_x);
            vx -= std::clamp(dx * (vertical ? 0.35 : 0.045), -1.7, 1.7);
            vy -= std::clamp(dy * (vertical ? 0.045 : 0.35), -1.7, 1.7);
        } else {
            const double core = water ? 4.0 : 8.0;
            const double pull = command.mode == 3U ? 1.6
                : std::clamp((distance - core) * (water ? 0.12 : 0.09), -0.25, 1.2);
            vx -= normal_x * pull;
            vy -= normal_y * pull;
        }
        // Fixed-point dithering keeps subcell steering alive without storing
        // per-cell velocity or attaching any hidden actor ownership to cells.
        const auto random = mix64(static_cast<std::uint64_t>(parcel.x) * 0x9e3779b185ebca87ULL ^
                                  std::rotl(static_cast<std::uint64_t>(parcel.y), 23) ^
                                  command.phase * 0xd6e8feb86659fd93ULL);
        const auto quantize = [](double value, std::uint16_t sample) {
            const double magnitude = std::min(4.0, std::abs(value));
            auto amount = static_cast<std::int32_t>(magnitude);
            if (static_cast<double>(sample) / 65536.0 < magnitude - amount) ++amount;
            return value < 0.0 ? -amount : amount;
        };
        auto remaining_x = quantize(vx, static_cast<std::uint16_t>(random));
        auto remaining_y = quantize(vy, static_cast<std::uint16_t>(random >> 16U));
        auto x = parcel.x;
        auto y = parcel.y;
        bool moved = false;
        for (std::uint32_t step = 0;
             step < PlayerMaterialFieldCommand::kMaximumStepsPerParcel &&
             (remaining_x != 0 || remaining_y != 0); ++step) {
            const bool horizontal = remaining_x != 0 &&
                (remaining_y == 0 || std::abs(remaining_x) > std::abs(remaining_y) ||
                 (std::abs(remaining_x) == std::abs(remaining_y) && ((random + step) & 1U) != 0U));
            const auto sx = horizontal ? (remaining_x > 0 ? 1 : -1) : 0;
            const auto sy = horizontal ? 0 : (remaining_y > 0 ? 1 : -1);
            if (horizontal) remaining_x -= sx; else remaining_y -= sy;
            const auto target_x = x + sx;
            const auto target_y = y + sy;
            if (!inside(target_x, target_y) ||
                material_at(target_x, target_y) != Material::Empty ||
                obstacle_at(target_x, target_y) != 0U) {
                ++result.blocked_steps;
                continue;
            }
            const auto target_address = address(target_x, target_y);
            const auto* destination = find_chunk(target_address.chunk);
            if (destination == nullptr ||
                (temperature(x, y) != config_.ambient_temperature && destination->temperatures == nullptr)) {
                ++result.storage_refusals;
                continue;
            }
            if (relocate_stored_cell(x, y, target_x, target_y)) {
                weighted_x += static_cast<double>(sx) * parcel.quantity;
                weighted_y += static_cast<double>(sy) * parcel.quantity;
                x = target_x;
                y = target_y;
                moved = true;
                ++result.movement_steps;
            }
        }
        if (moved) ++result.moved_cells;
    }
    result.centroid_x = result.quantity == 0U ? static_cast<double>(command.center_x)
        : weighted_x / static_cast<double>(result.quantity);
    result.centroid_y = result.quantity == 0U ? static_cast<double>(command.center_y)
        : weighted_y / static_cast<double>(result.quantity);
    result.outcome = PlayerMaterialFieldOutcome::Applied;
    return result;
}

std::uint64_t World::transient_contact_count(std::uint16_t body_id) const noexcept {
    if (body_id > kMaximumTransientBodies) return 0U;
    return transient_obstacles_->contacts[body_id].load(std::memory_order_relaxed);
}

std::int64_t World::transient_contact_impulse_x(std::uint16_t body_id) const noexcept {
    if (body_id > kMaximumTransientBodies) return 0;
    return transient_obstacles_->impulse_x[body_id].load(std::memory_order_relaxed);
}

std::int64_t World::transient_contact_impulse_y(std::uint16_t body_id) const noexcept {
    if (body_id > kMaximumTransientBodies) return 0;
    return transient_obstacles_->impulse_y[body_id].load(std::memory_order_relaxed);
}

std::int64_t World::transient_water_contact_impulse_x(std::uint16_t body_id) const noexcept {
    return body_id <= kMaximumTransientBodies ? transient_obstacles_->water_impulse_x[body_id].load(std::memory_order_relaxed) : 0;
}

std::int64_t World::transient_water_contact_impulse_y(std::uint16_t body_id) const noexcept {
    return body_id <= kMaximumTransientBodies ? transient_obstacles_->water_impulse_y[body_id].load(std::memory_order_relaxed) : 0;
}

void World::clear_transient_contact_observations() noexcept {
    if (has_failed()) return;
    transient_obstacles_->reset_contacts();
    reset_ballistic_body_impulses();
}
void World::enable_transient_granular_wrenches(bool enabled) noexcept {
    if (has_failed()) return;
    if (enabled != transient_obstacles_->granular_wrenches) {
        transient_obstacles_->granular_wrenches = true;
        transient_obstacles_->reset_contacts();
        transient_obstacles_->granular_wrenches = enabled;
    }
}
std::int64_t World::transient_granular_impulse_x(std::uint16_t id) const noexcept {
    return id <= kMaximumTransientBodies ? transient_obstacles_->granular_x[id].load(std::memory_order_relaxed) : 0;
}
std::int64_t World::transient_granular_impulse_y(std::uint16_t id) const noexcept {
    return id <= kMaximumTransientBodies ? transient_obstacles_->granular_y[id].load(std::memory_order_relaxed) : 0;
}
std::int64_t World::transient_granular_moment2(std::uint16_t id) const noexcept {
    return id <= kMaximumTransientBodies ? transient_obstacles_->granular_moment2[id].load(std::memory_order_relaxed) : 0;
}
bool World::transient_granular_wrench_refused(std::uint16_t id) const noexcept {
    return id > kMaximumTransientBodies || transient_obstacles_->granular_refused[id].load(std::memory_order_relaxed);
}

void World::enable_granular_arrival_witness(bool enabled) {
    require_healthy();
    if (tick_in_progress_ || tick_index_ != 0) throw std::logic_error("arrival witness must be configured before ticks");
    // Allocation is serialized construction work. If it fails, no witness is enabled.
    granular_arrival_enabled_ = false;
    granular_arrival_storage_bytes_ = 0;
    try {
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            if (enabled) {
                if (chunk->cells.size() > (std::numeric_limits<std::size_t>::max()-granular_arrival_storage_bytes_)/sizeof(std::uint64_t))
                    throw std::runtime_error("arrival witness storage capacity overflow");
                chunk->granular_arrivals = std::make_unique<std::vector<std::uint64_t>>(chunk->cells.size(), 0);
            }
            else chunk->granular_arrivals.reset();
            if (chunk->granular_arrivals) granular_arrival_storage_bytes_ += chunk->granular_arrivals->size()*sizeof(std::uint64_t);
        }
    } catch (...) {
        for (auto& [coord, chunk] : chunks_) { (void)coord; chunk->granular_arrivals.reset(); }
        granular_arrival_storage_bytes_ = 0;
        throw;
    }
    granular_arrival_enabled_ = enabled;
}

std::size_t World::granular_arrival_storage_bytes() const noexcept {
    return granular_arrival_storage_bytes_;
}
std::int64_t World::transient_arrival_impulse_x(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_x[id].load(std::memory_order_relaxed) : 0;
}
std::int64_t World::transient_arrival_impulse_y(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_y[id].load(std::memory_order_relaxed) : 0;
}
std::int64_t World::transient_arrival_moment2(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_moment2[id].load(std::memory_order_relaxed) : 0;
}
std::uint64_t World::transient_arrival_count(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_count[id].load(std::memory_order_relaxed) : 0;
}
std::uint64_t World::transient_arrival_missing(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_missing[id].load(std::memory_order_relaxed) : 0;
}
std::uint64_t World::transient_arrival_misaligned(std::uint16_t id) const noexcept {
    return id<=kMaximumTransientBodies ? transient_obstacles_->arrival_misaligned[id].load(std::memory_order_relaxed) : 0;
}

void World::record_transient_contact(std::uint16_t body_id, Material material,
                                     std::int64_t delta_x,
                                     std::int64_t delta_y, std::int64_t source_x,
                                     std::int64_t source_y) noexcept {
    if (body_id == 0U || body_id > kMaximumTransientBodies) return;
    const auto density = std::clamp<std::int64_t>(
        static_cast<std::int64_t>(MaterialRules::descriptor(material).density), 50, 1'600);
    const auto direction_x = delta_x == 0 ? 0 : (delta_x > 0 ? 1 : -1);
    const auto direction_y = delta_y == 0 ? 0 : (delta_y > 0 ? 1 : -1);
    transient_obstacles_->contacts[body_id].fetch_add(1U, std::memory_order_relaxed);
    transient_obstacles_->impulse_x[body_id].fetch_add(direction_x * density,
                                                        std::memory_order_relaxed);
    transient_obstacles_->impulse_y[body_id].fetch_add(direction_y * density,
                                                        std::memory_order_relaxed);
    if (material == Material::Water) {
        transient_obstacles_->water_impulse_x[body_id].fetch_add(direction_x * density, std::memory_order_relaxed);
        transient_obstacles_->water_impulse_y[body_id].fetch_add(direction_y * density, std::memory_order_relaxed);
    }
    if (transient_obstacles_->granular_wrenches && MaterialRules::supports_granular_load(material)) {
        const auto events=transient_obstacles_->granular_events[body_id].fetch_add(1U,std::memory_order_relaxed);
        // 1e8 * (2 * 2^20 + 1) * 3200 stays below int64. An unsupported
        // coordinate/count refuses the new wrench atomically at consumption.
        if (events>=100'000'000U || source_x < -1'048'576 || source_x > 1'048'576 ||
            source_y < -1'048'576 || source_y > 1'048'576) {
            transient_obstacles_->granular_refused[body_id].store(true,std::memory_order_relaxed);
            return;
        }
        const auto jx=direction_x*density,jy=direction_y*density;
        transient_obstacles_->granular_x[body_id].fetch_add(jx,std::memory_order_relaxed);
        transient_obstacles_->granular_y[body_id].fetch_add(jy,std::memory_order_relaxed);
        transient_obstacles_->granular_moment2[body_id].fetch_add(
            (source_x*2+1)*jy-(source_y*2+1)*jx,std::memory_order_relaxed);
        if (granular_arrival_enabled_) {
            if (tick_index_ > (std::numeric_limits<std::uint64_t>::max() >> 4)) {
                transient_obstacles_->granular_refused[body_id].store(true,std::memory_order_relaxed);
                return;
            }
            const auto at=address(source_x,source_y);
            auto* chunk=find_chunk(at.chunk);
            auto* stamp=chunk && chunk->granular_arrivals ? &(*chunk->granular_arrivals)[at.index] : nullptr;
            if (!stamp || *stamp==0 || (*stamp >> 4)!=tick_index_-1) {
                transient_obstacles_->arrival_missing[body_id].fetch_add(1,std::memory_order_relaxed);
                return;
            }
            const auto code=static_cast<int>(*stamp & 15U)-1;
            const auto dx=code/3-1,dy=code%3-1;
            if (dx*delta_x+dy*delta_y<=0) {
                transient_obstacles_->arrival_misaligned[body_id].fetch_add(1,std::memory_order_relaxed);
                return;
            }
            *stamp=0; // One arrival may supply only one of the kernel's alternatives.
            transient_obstacles_->arrival_count[body_id].fetch_add(1,std::memory_order_relaxed);
            transient_obstacles_->arrival_x[body_id].fetch_add(jx,std::memory_order_relaxed);
            transient_obstacles_->arrival_y[body_id].fetch_add(jy,std::memory_order_relaxed);
            transient_obstacles_->arrival_moment2[body_id].fetch_add((source_x*2+1)*jy-(source_y*2+1)*jx,std::memory_order_relaxed);
        }
    }
}

void World::set_temperature(std::int64_t x, std::int64_t y, std::int16_t value) {
    require_healthy();
    const auto target = address(x, y);
    if (value == config_.ambient_temperature) {
        auto* existing = find_chunk(target.chunk);
        if (existing == nullptr || existing->temperatures == nullptr ||
            (*existing->temperatures)[target.index] == value) {
            return;
        }
    }
    auto& chunk = ensure_chunk(target.chunk);
    ensure_temperature_field(chunk);
    if ((*chunk.temperatures)[target.index] == value) {
        return;
    }
    (*chunk.temperatures)[target.index] = value;
    chunk.changed_this_tick = true;
    mark_cell_dirty(chunk, target.local_x, target.local_y);
    wake_cell_neighborhood(x, y);
    dirty_discovery_cell(x, y, soliding::ProducerReason::DirectMutation);
}

bool World::clear_finish(Chunk& chunk, const Address& target) noexcept {
    auto& cell = chunk.cells[target.index];
    if (cell.finish_value() == 0U) return false;
    cell.set_finish(0U);
    finish_revision_.bump();
    std::atomic_ref<std::uint8_t>(chunk.finish_changed).store(1, std::memory_order_relaxed);
    mark_cell_dirty(chunk, target.local_x, target.local_y);
    return true;
}

std::uint8_t World::stored_finish(std::int64_t x, std::int64_t y) const noexcept {
    const auto target = address(x, y);
    const auto* chunk = find_chunk(target.chunk);
    return chunk == nullptr ? std::uint8_t{0} : chunk->cells[target.index].finish_value();
}

bool World::set_finish(std::int64_t x, std::int64_t y, std::uint8_t finish) {
    require_healthy();
    const auto target = address(x, y);
    auto* chunk = find_chunk(target.chunk);
    if (chunk == nullptr) return false;
    if (finish == 0U) { (void)clear_finish(*chunk, target); return true; }
    auto& cell = chunk->cells[target.index];
    if (!material_finish::fits(cell.material_value(), finish)) return false;
    if (cell.finish_value() == finish) return true;
    cell.set_finish(finish);
    chunk->may_have_finish = true;
    chunk->finish_changed = 1;
    finish_revision_.bump();
    mark_cell_dirty(*chunk, target.local_x, target.local_y);
    return true;
}

void World::copy_finishes(RectI64 region, std::span<std::uint8_t> out) const {
    const auto layout = validate_copy_layout(region, 1U, static_cast<std::size_t>(region.width), out.size());
    (void)layout;
    std::fill(out.begin(), out.end(), std::uint8_t{0});
    for (const auto& [coord, chunk] : chunks_) {
        if (!chunk->may_have_finish) continue;
        const auto cx = coord.x * config_.chunk_size, cy = coord.y * config_.chunk_size;
        const auto x0 = std::max(cx, region.x), x1 = std::min(cx + config_.chunk_size, region.x + region.width);
        const auto y0 = std::max(cy, region.y), y1 = std::min(cy + config_.chunk_size, region.y + region.height);
        for (auto y = y0; y < y1; ++y) for (auto x = x0; x < x1; ++x)
            out[static_cast<std::size_t>((y - region.y) * region.width + (x - region.x))] =
                chunk->cells[static_cast<std::size_t>((y - cy) * config_.chunk_size + (x - cx))].finish_value();
    }
}

bool World::refresh_finishes(RectI64 region, std::span<std::uint8_t> kept, bool fresh) {
    if (!fresh && !finishes_kept_) return false;
    (void)validate_copy_layout(region, 1U, static_cast<std::size_t>(region.width), kept.size());
    ++finishes_turn_;
    for (auto& [coord, chunk] : chunks_) {
        if (!chunk->may_have_finish) continue;
        const bool its_turn = (static_cast<std::size_t>(coord.x * 7 + coord.y) + finishes_turn_) % 32U == 0U;
        if (!fresh && chunk->finish_changed == 0U && !its_turn) continue;
        chunk->finish_changed = 0U;
        const auto cx = coord.x * config_.chunk_size, cy = coord.y * config_.chunk_size;
        const auto x0 = std::max(cx, region.x), x1 = std::min(cx + config_.chunk_size, region.x + region.width);
        const auto y0 = std::max(cy, region.y), y1 = std::min(cy + config_.chunk_size, region.y + region.height);
        for (auto y = y0; y < y1; ++y) for (auto x = x0; x < x1; ++x)
            kept[static_cast<std::size_t>((y - region.y) * region.width + (x - region.x))] =
                chunk->cells[static_cast<std::size_t>((y - cy) * config_.chunk_size + (x - cx))].finish_value();
    }
    finishes_kept_ = true;
    return true;
}

void World::paint_disc(std::int64_t centre_x, std::int64_t centre_y, std::int32_t radius, Material material) {
    require_healthy();
    if (radius < 0) {
        throw std::invalid_argument("radius must not be negative");
    }
    const auto radius_squared = static_cast<std::int64_t>(radius) * radius;
    for (std::int32_t offset_y = -radius; offset_y <= radius; ++offset_y) {
        for (std::int32_t offset_x = -radius; offset_x <= radius; ++offset_x) {
            const auto distance_squared = static_cast<std::int64_t>(offset_x) * offset_x +
                                          static_cast<std::int64_t>(offset_y) * offset_y;
            if (distance_squared <= radius_squared) {
                set(centre_x + offset_x, centre_y + offset_y, material);
            }
        }
    }
}

void World::reserve_region(RectI64 region) {
    require_healthy();
    if (region.width <= 0 || region.height <= 0) {
        throw std::invalid_argument("reserve region dimensions must be positive");
    }
    const auto maximum = std::numeric_limits<std::int64_t>::max();
    if (region.x > maximum - (region.width - 1) ||
        region.y > maximum - (region.height - 1)) {
        throw std::overflow_error("reserve region exceeds coordinate range");
    }
    const auto minimum_address = address(region.x, region.y);
    const auto maximum_address =
        address(region.x + (region.width - 1), region.y + (region.height - 1));
    const auto chunks_wide = maximum_address.chunk.x - minimum_address.chunk.x + 1;
    const auto chunks_high = maximum_address.chunk.y - minimum_address.chunk.y + 1;
    if (chunks_wide <= 0 || chunks_high <= 0 ||
        static_cast<std::uint64_t>(chunks_wide) > config_.maximum_chunk_count ||
        static_cast<std::uint64_t>(chunks_high) >
            config_.maximum_chunk_count / static_cast<std::uint64_t>(chunks_wide)) {
        throw std::runtime_error("reserve region exceeds maximum chunk capacity");
    }

    std::size_t missing = 0;
    for (auto chunk_y = minimum_address.chunk.y; chunk_y <= maximum_address.chunk.y; ++chunk_y) {
        for (auto chunk_x = minimum_address.chunk.x; chunk_x <= maximum_address.chunk.x; ++chunk_x) {
            if (find_chunk({chunk_x, chunk_y}) == nullptr) ++missing;
        }
    }
    if (missing > config_.maximum_chunk_count - chunks_.size()) {
        throw std::runtime_error("reserve region exceeds remaining chunk capacity");
    }
    resident_order_.reserve(chunks_.size() + missing);
    chunks_.reserve(chunks_.size() + missing);
    resident_order_stale_ = true;  // reserve may rehash even without insertion.
    cover_chunk_directory(minimum_address.chunk, maximum_address.chunk);
    for (auto chunk_y = minimum_address.chunk.y; chunk_y <= maximum_address.chunk.y; ++chunk_y) {
        for (auto chunk_x = minimum_address.chunk.x; chunk_x <= maximum_address.chunk.x; ++chunk_x) {
            (void)ensure_chunk({chunk_x, chunk_y});
        }
    }
}

void World::reserve_temperature_region(RectI64 region) {
    require_healthy();
    reserve_region(region);
    const auto minimum_address = address(region.x, region.y);
    const auto maximum_address =
        address(region.x + (region.width - 1), region.y + (region.height - 1));
    for (auto chunk_y = minimum_address.chunk.y; chunk_y <= maximum_address.chunk.y; ++chunk_y) {
        for (auto chunk_x = minimum_address.chunk.x; chunk_x <= maximum_address.chunk.x; ++chunk_x) {
            ensure_temperature_field(ensure_chunk({chunk_x, chunk_y}));
        }
    }
}

ChunkInstallOutcome World::install_generated_chunk(
    ChunkCoord coord, std::span<const Material> row_major_materials) {
    if (tick_failed_) return ChunkInstallOutcome::WorldFailed;
    if (tick_in_progress_) return ChunkInstallOutcome::TickInProgress;
    const auto size = static_cast<std::int64_t>(config_.chunk_size);
    const auto cell_count = static_cast<std::size_t>(size) *
                            static_cast<std::size_t>(size);
    if (row_major_materials.size() != cell_count)
        return ChunkInstallOutcome::InvalidPayload;

    constexpr auto minimum = std::numeric_limits<std::int64_t>::min();
    constexpr auto maximum = std::numeric_limits<std::int64_t>::max();
    // Check multiplication first, then reserve the rule's arithmetic reach at
    // either endpoint. No wrapped coordinate can select a different chunk.
    if (coord.x < minimum / size || coord.y < minimum / size ||
        coord.x > maximum / size || coord.y > maximum / size)
        return ChunkInstallOutcome::CoordinateOverflow;
    const auto origin_x = coord.x * size;
    const auto origin_y = coord.y * size;
    const auto radius = static_cast<std::int64_t>(config_.maximum_rule_radius);
    if (origin_x < minimum + radius || origin_y < minimum + radius ||
        origin_x > maximum - (size - 1) - radius ||
        origin_y > maximum - (size - 1) - radius)
        return ChunkInstallOutcome::CoordinateOverflow;
    if (find_chunk(coord) != nullptr) return ChunkInstallOutcome::AlreadyResident;
    if (chunks_.size() >= config_.maximum_chunk_count)
        return ChunkInstallOutcome::CapacityFull;

    for (std::size_t index = 0; index < cell_count; ++index) {
        if (!valid_material(static_cast<std::uint16_t>(row_major_materials[index])))
            return ChunkInstallOutcome::InvalidPayload;
        const auto x = origin_x + static_cast<std::int64_t>(index %
            static_cast<std::size_t>(size));
        const auto y = origin_y + static_cast<std::int64_t>(index /
            static_cast<std::size_t>(size));
        if (obstacle_at(x, y) != 0U)
            return ChunkInstallOutcome::TransientOccupancy;
    }

    // Chunk construction and unordered-map insertion complete before any
    // material is written. The following setters need no storage allocation:
    // one owner has validated every material and the complete body-mask domain.
    // They preserve Water defaults, activity, dirtiness, hard-surface revision
    // and discovery semantics instead of introducing a second cell writer.
    preflight_generated_quantity(row_major_materials);
    (void)ensure_chunk(coord);
    for (std::size_t index = 0; index < cell_count; ++index) {
        if (row_major_materials[index] == Material::Empty) continue;
        const auto x = origin_x + static_cast<std::int64_t>(index %
            static_cast<std::size_t>(size));
        const auto y = origin_y + static_cast<std::int64_t>(index /
            static_cast<std::size_t>(size));
        set_with_quantity_kind(x, y, row_major_materials[index], QuantityKind::GeneratedChunk);
    }
    return ChunkInstallOutcome::Installed;
}

bool World::queue_explosion(std::int64_t x, std::int64_t y, std::int32_t radius,
                            std::uint8_t collapse_strength) {
    if (tick_failed_) return false;
    if (radius <= 0 || radius > config_.maximum_explosion_radius ||
        pending_explosions_.size() >= config_.deferred_event_capacity) {
        return false;
    }
    const auto margin = static_cast<std::int64_t>(radius) + 2;
    if (x < std::numeric_limits<std::int64_t>::min() + margin ||
        x > std::numeric_limits<std::int64_t>::max() - margin ||
        y < std::numeric_limits<std::int64_t>::min() + margin ||
        y > std::numeric_limits<std::int64_t>::max() - margin) {
        return false;
    }
    pending_explosions_.push_back({x, y, radius, collapse_strength});
    if (settled_discovery_ != nullptr &&
        settled_discovery_->halted() == soliding::DiscoveryHalt::None) {
        const auto observation = discovery_event_observation_rect(x, y, radius);
        if (!observation.has_value()) {
            // The authoritative R+2 event was already accepted. #57 requires
            // observation to fail closed rather than narrowing or rejecting it.
            settled_discovery_->note_global_fence();
            settled_discovery_->fail();
        } else {
            (void)witness_discovery_rect(
                *observation, soliding::ProducerReason::PendingEvent, 1);
        }
    }
    return true;
}

void World::apply_pending_explosions(TickStats& stats) {
    for (std::size_t event_index = 0; event_index < pending_explosions_.size();
         ++event_index) {
        const auto event = pending_explosions_[event_index];
        const auto inner_radius = static_cast<std::int64_t>(event.radius);
        const auto outer_radius = inner_radius + 2;
        const auto inner_squared = inner_radius * inner_radius;
        const auto outer_squared = outer_radius * outer_radius;
        for (auto offset_y = -outer_radius; offset_y <= outer_radius; ++offset_y) {
            for (auto offset_x = -outer_radius; offset_x <= outer_radius; ++offset_x) {
                const auto distance_squared = offset_x * offset_x + offset_y * offset_y;
                if (distance_squared > outer_squared) continue;
                const auto target_x = event.x + offset_x;
                const auto target_y = event.y + offset_y;
                const auto target = get(target_x, target_y);
                if (distance_squared <= inner_squared) {
                    if (target != Material::Empty)
                        set_with_quantity_kind(target_x, target_y, Material::Empty, QuantityKind::DeferredEvent);
                    continue;
                }
                if (target != Material::Wall || event.collapse_strength == 0U) continue;
                const auto stream = static_cast<std::uint32_t>(100U + event_index);
                if (deterministic_random(target_x, target_y, stream) <=
                    event.collapse_strength) {
                    // state_b=1 marks event-created Stone as granular. This is
                    // distinct from cooled/static Stone, which may remain
                    // braced by neighboring Stone.
                    (void)write_cell(target_x, target_y, Material::Stone, 0, 1, nullptr, true, false,
                                     {QuantityKind::DeferredEvent, kQuantityNoRule});
                }
            }
        }
        if (find_chunk(address(event.x, event.y).chunk) != nullptr) {
            set_with_quantity_kind(event.x, event.y, Material::Fire, QuantityKind::DeferredEvent);
        }
        ++stats.deferred_events;
    }
    if (settled_discovery_ == nullptr) {
        pending_explosions_.clear();
    } else {
        while (!pending_explosions_.empty()) {
            const auto event = pending_explosions_.back();
            pending_explosions_.pop_back();
            if (settled_discovery_->halted() != soliding::DiscoveryHalt::None)
                continue;
            const auto observation =
                discovery_event_observation_rect(event.x, event.y, event.radius);
            if (!observation.has_value()) {
                settled_discovery_->note_global_fence();
                settled_discovery_->fail();
                continue;
            }
            (void)witness_discovery_rect(
                *observation, soliding::ProducerReason::PendingEvent, -1);
        }
    }
}

void World::clear() {
    if (physics_totals_ != nullptr) *physics_totals_ = {};
    if (tick_in_progress_) throw std::logic_error("cannot clear during a world tick");
    // Acquire a fresh token before destructive work. Pending transactions from
    // the previous scene can never configure this cleared World.
    const auto new_material_world_id = allocate_material_audition_world_id();
    material_audition_.reset();
    material_audition_revision_ = 0;
    material_audition_world_id_.value = new_material_world_id;
    if (object_shard_mutations_ != nullptr) object_shard_mutations_->reset_empty();

    // Retire every observation before destructive World reset begins. reset() is
    // allocation-free; if replacement construction later throws, discovery stays
    // unavailable rather than exposing the old incarnation over cleared authority.
    settled_discovery_.reset();
    tick_failed_ = false;
    clear_transient_obstacles();
    chunks_.clear();
    finishes_kept_ = false;
    head_scans_.clear();
    resident_order_.clear();
    resident_order_stale_ = true;
    std::fill(chunk_directory_.begin(), chunk_directory_.end(), nullptr);
    granular_arrival_storage_bytes_ = 0;
    reset_quantity_ledger();
    reset_ballistic_water();
    active_chunk_scratch_.clear();
    active_core_scratch_.clear();
    pending_explosions_.clear();
    tick_index_ = 0;
    completed_tick_index_ = 0;
    applied_core_region_.reset();
    if (interest_masks_) interest_masks_->applied.count = 0;
    update_epoch_ = 0;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    botanical_cache_ever_populated_ = false;
    botanical_serial_cache_requested_ = false;
#endif
    tick_in_progress_ = false;
    tick_chunk_allocations_ = 0;
    tick_temperature_field_allocations_ = 0;
    ++hard_surface_revision_;
    hard_surface_full_refresh_required_ = true;
    if (pressure_ != nullptr) pressure_->reset();
    if (wave_ != nullptr) { wave_->round = 0; wave_->crumb_units = 0; wave_->diagnostics = {}; wave_->launch_backoff = false; }
    inertial_ledger_ = {};
    initialize_settled_discovery();
}

std::int32_t World::deterministic_direction(std::int64_t x, std::int64_t y) const noexcept {
    const auto value = mix64(static_cast<std::uint64_t>(x) * 0x9e3779b185ebca87ULL ^
                             std::rotl(static_cast<std::uint64_t>(y), 23) ^
                             tick_index_ * 0xd6e8feb86659fd93ULL);
    return (value & 1ULL) == 0 ? -1 : 1;
}

void World::move_cell(std::int64_t from_x, std::int64_t from_y, std::int64_t to_x, std::int64_t to_y,
                      bool swap, JobEffects* effects, PhysicsEvent swap_event) {
    const auto source_address = address(from_x, from_y);
    const auto destination_address = address(to_x, to_y);
    auto* source_pointer = effects == nullptr ? &ensure_chunk(source_address.chunk)
                                             : find_chunk(source_address.chunk);
    auto* destination_pointer = effects == nullptr ? &ensure_chunk(destination_address.chunk)
                                                  : find_chunk(destination_address.chunk);
    if (source_pointer == nullptr || destination_pointer == nullptr) {
        throw std::logic_error("parallel write domain was not prepared");
    }
    auto& source = *source_pointer;
    auto& destination = *destination_pointer;
    // External displacement owns both endpoints exclusively. Ordinary phased
    // material jobs leave face retirement to the next barriered Wave pass.
    if (effects == nullptr) {
        reset_wave_cell(from_x, from_y);
        reset_wave_cell(to_x, to_y);
    }

    const auto source_cell = source.cells[source_address.index];
    const auto destination_cell = destination.cells[destination_address.index];
    const auto source_material = source_cell.material_value();
    const auto destination_material = destination_cell.material_value();
    const auto source_temperature =
        source.temperatures == nullptr ? config_.ambient_temperature
                                       : (*source.temperatures)[source_address.index];
    const auto destination_temperature =
        destination.temperatures == nullptr ? config_.ambient_temperature
                                            : (*destination.temperatures)[destination_address.index];
    const auto source_replacement = swap ? destination_material : Material::Empty;
    const auto source_replacement_temperature =
        swap ? destination_temperature : config_.ambient_temperature;

    if (effects != nullptr &&
        ((source_temperature != config_.ambient_temperature && destination.temperatures == nullptr) ||
         (source_replacement_temperature != config_.ambient_temperature &&
          source.temperatures == nullptr))) {
        effects->overflow = true;
        return;
    }

    const auto non_empty_delta = [](Material before, Material after) -> std::int64_t {
        if (before == Material::Empty && after != Material::Empty) return 1;
        if (before != Material::Empty && after == Material::Empty) return -1;
        return 0;
    };
    const auto destination_delta = non_empty_delta(destination_material, source_material);
    const auto source_delta = non_empty_delta(source_material, source_replacement);
    const bool source_hard_surface_changed =
        MaterialRules::is_hard_surface(source_material) !=
        MaterialRules::is_hard_surface(source_replacement);
    const bool destination_hard_surface_changed =
        MaterialRules::is_hard_surface(destination_material) !=
        MaterialRules::is_hard_surface(source_material);
    const bool hard_surface_changed =
        source_hard_surface_changed || destination_hard_surface_changed;
    if (effects == nullptr) {
        destination.non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(destination.non_empty_cell_count) + destination_delta);
        source.non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(source.non_empty_cell_count) + source_delta);
    }

    if (source.pressure != nullptr && destination.pressure != nullptr) {
        // Optional state moves atomically with its tuple (R1). A vacated source
        // inherits the destination's gas label: the displaced gas keeps identity.
        auto& source_state = source.pressure->cells[source_address.index];
        auto& destination_state = destination.pressure->cells[destination_address.index];
        std::swap(source_state, destination_state);
        const auto source_after = swap ? destination_material : Material::Empty;
        if (source_material != Material::Water) destination_state.overfill = 0, destination_state.flow = 0;
        if (source_material != Material::Empty) destination_state.gas = 0;
        if (source_after != Material::Water) source_state.overfill = 0, source_state.flow = 0;
        if (source_after != Material::Empty) source_state.gas = 0;
    }
    if (source.inertial != nullptr && destination.inertial != nullptr) {
        auto& a = (*source.inertial)[source_address.index];
        auto& b = (*destination.inertial)[destination_address.index];
        std::swap(a,b);
        if (!inertial_family(source_material)) b = {};
        if (!inertial_family(swap ? destination_material : Material::Empty)) a = {};
    }
    if (object_shard_mutations_ && (source_material==Material::Acid || destination_material==Material::Acid)) {
        object_shard_mutations_->invalidate_acid(from_x,from_y);
        object_shard_mutations_->invalidate_acid(to_x,to_y);
    }
    destination.cells[destination_address.index] = source_cell;
    record_physics(!tick_in_progress_ ? PhysicsEvent::BodyDisplacement :
                   swap ? swap_event : PhysicsEvent::EmptyMove,
                   source_material, destination_material, to_x - from_x, to_y - from_y, effects);
    destination.cells[destination_address.index].set_epoch(update_epoch_);
    source.cells[source_address.index] =
        swap ? destination_cell : Chunk::Cell::for_material(Material::Empty);
    source.cells[source_address.index].set_epoch(update_epoch_);

    if (granular_arrival_enabled_) {
        const auto dx=to_x-from_x,dy=to_y-from_y;
        const bool transport=tick_in_progress_ && tick_index_<=(std::numeric_limits<std::uint64_t>::max() >> 4) &&
            dx>=-1 && dx<=1 && dy>=-1 && dy<=1 && (dx!=0 || dy!=0);
        const auto stamp=[&](Material material,std::int64_t vx,std::int64_t vy) -> std::uint64_t {
            return transport && MaterialRules::supports_granular_load(material)
                ? (tick_index_<<4) | static_cast<std::uint64_t>((vx+1)*3+(vy+1)+1) : 0;
        };
        if (destination.granular_arrivals) (*destination.granular_arrivals)[destination_address.index]=stamp(source_material,dx,dy);
        if (source.granular_arrivals) (*source.granular_arrivals)[source_address.index]=swap ? stamp(destination_material,-dx,-dy):0;
    }

    const auto write_temperature = [this](Chunk& chunk, std::size_t index, std::int16_t value) {
        if (chunk.temperatures == nullptr && value != config_.ambient_temperature) {
            ensure_temperature_field(chunk);
        }
        if (chunk.temperatures != nullptr) (*chunk.temperatures)[index] = value;
    };
    write_temperature(destination, destination_address.index, source_temperature);
    write_temperature(source, source_address.index, source_replacement_temperature);

    if (effects != nullptr) {
        effects->record(source_address, source_delta);
        effects->record(destination_address, destination_delta);
        effects->pressure_gas_changed = effects->pressure_gas_changed ||
            source_material != source_replacement || destination_material != source_material;
        if (settled_discovery_ != nullptr) {
            effects->record_discovery_mutation(source_address, config_.activity_block_size);
            effects->record_discovery_mutation(destination_address, config_.activity_block_size);
        }
        if (source_hard_surface_changed)
            effects->record_hard_surface(source_address, config_.chunk_size);
        if (destination_hard_surface_changed)
            effects->record_hard_surface(destination_address, config_.chunk_size);
    } else {
        invalidate_pressure_input(source_address.chunk, source_address.local_x, source_address.local_y,
            source_address.local_x, source_address.local_y, true);
        invalidate_pressure_input(destination_address.chunk, destination_address.local_x, destination_address.local_y,
            destination_address.local_x, destination_address.local_y, true);
        source.changed_this_tick = true;
        destination.changed_this_tick = true;
        mark_cell_dirty(source, source_address.local_x, source_address.local_y);
        mark_cell_dirty(destination, destination_address.local_x, destination_address.local_y);
        wake_cell_neighborhood(from_x, from_y);
        wake_cell_neighborhood(to_x, to_y);
        if (hard_surface_changed) {
            if (source_hard_surface_changed) mark_hard_surface_dirty(source_address);
            if (destination_hard_surface_changed) mark_hard_surface_dirty(destination_address);
            ++hard_surface_revision_;
        }
        dirty_discovery_cell(from_x, from_y, soliding::ProducerReason::DirectMutation);
        dirty_discovery_cell(to_x, to_y, soliding::ProducerReason::DirectMutation);
    }
}

// Stack-owned complete-motion witness. Optional helpers retain their existing
// non-IN behavior; IN supplies one origin for every submove and callback.
struct World::MotionFootprint {
    std::int64_t x, y;
    std::uint64_t reads = 0, writes = 0;
    void read(std::int64_t rx, std::int64_t ry) {
        const auto reach = static_cast<std::uint64_t>(std::max(std::abs(rx-x), std::abs(ry-y)));
        if (reach > InertialParameters::kExecutionRadius)
            throw std::logic_error("IN complete helper read outside original-owner radius three");
        reads = std::max(reads, reach);
    }
    void write(std::int64_t wx, std::int64_t wy) {
        const auto reach = static_cast<std::uint64_t>(std::max(std::abs(wx-x), std::abs(wy-y)));
        if (reach > 2U)
            throw std::logic_error("IN complete helper write outside original-owner radius two");
        writes = std::max(writes, reach);
    }
};

bool World::exchange_permitted(Material source, Material target, std::int64_t x,
    std::int64_t y, std::int64_t target_x, std::int64_t target_y, JobEffects* effects,
    MotionFootprint* footprint) {
    const bool powder_source = MaterialRules::supports_granular_load(source);
    const bool powder_target = MaterialRules::supports_granular_load(target);
    if (!powder_source && !powder_target) return true; // gas/liquid behavior unchanged
    const auto liquid = powder_source ? target : source;
    if (MaterialRules::descriptor(liquid).state != MaterialState::Liquid) return true;
    const auto braced_stone = [this, footprint](Material m, std::int64_t sx, std::int64_t sy) {
        if (m != Material::Stone) return false;
        if (footprint) footprint->read(sx,sy);
        if (state_b(sx,sy) != 0) return false;
        if (footprint) footprint->read(sx-1,sy-1);
        if (get(sx-1,sy-1) != Material::Stone) return false;
        if (footprint) footprint->read(sx+1,sy-1);
        return get(sx+1,sy-1) == Material::Stone;
    };
    if (braced_stone(source,x,y) || braced_stone(target,target_x,target_y)) return false;
    {
        const auto period = config_.transport_policy.configured
            ? config_.transport_policy.pair(static_cast<std::uint16_t>(source),static_cast<std::uint16_t>(target)).permeability
            : liquid == Material::Mercury ? config_.interaction_policy.mercury_exchange_period : 1U;
        if (tick_index_ % period != 0) {
            schedule_interaction_wake(x,y,tick_index_ + period - tick_index_ % period, effects);
            return false;
        }
    }
    // All alternatives/initiators share a lane, and each endpoint may take part
    // once on it. A displaced grain/liquid cannot be reused by another attempt.
    const auto a = address(target_x,target_y);
    if (footprint) footprint->read(target_x,target_y);
    const auto* chunk = find_chunk(a.chunk);
    return chunk && chunk->cells[a.index].epoch_value() != update_epoch_;
}

bool World::try_move(Material material, std::int64_t x, std::int64_t y, std::int64_t target_x,
                     std::int64_t target_y, bool allow_swap, JobEffects* effects) {
    const auto obstacle = obstacle_at(target_x, target_y);
    if (obstacle != 0U) {
        record_physics(PhysicsEvent::BodyContact, material, Material::Empty,
                       target_x - x, target_y - y, effects);
        record_transient_contact(obstacle, material, target_x - x, target_y - y, x, y);
        return false;
    }
    const auto target = get(target_x, target_y);
    if (target == Material::Empty) {
        if (effects != nullptr && find_chunk(address(target_x, target_y).chunk) == nullptr) {
            effects->overflow = true;
            return false;
        }
        const auto moved_mass = material == Material::Water ? state_a(x,y) : 255;
        move_cell(x, y, target_x, target_y, false, effects);
        // Only a completed physical move can supply disturbance. Epoch/activity
        // changes from reactions or lifecycle writes never enter this hook.
        if (swift_enabled_ && swift_fall_[static_cast<std::size_t>(material)] != 0U) {
            auto& steps = effects != nullptr ? effects->swift : swift_serial_;
            if (effects == nullptr || steps.size() < steps.capacity())
                steps.push_back({target_x, target_y, material, static_cast<std::int8_t>(target_y == y ? target_x - x : 0)});
        }
        if(get(target_x,target_y)==material && get(x,y)==Material::Empty)
            mix_after_motion(material,x,y,target_x,target_y,moved_mass,effects);
        return true;
    }
    if (allow_swap && !(config_.physics_diagnostics.disable_powder_exchange_targets &&
        MaterialRules::descriptor(target).state == MaterialState::Powder) &&
        material_audition_can_density_exchange(material, target, target_y - y) &&
        exchange_permitted(material,target,x,y,target_x,target_y,effects)) {
        move_cell(x, y, target_x, target_y, true, effects);
        return true;
    }
    record_physics(PhysicsEvent::RejectedMove, material, target,
                   target_x - x, target_y - y, effects);
    return false;
}

std::uint16_t World::transfer_water(std::int64_t from_x, std::int64_t from_y,
                                    std::int64_t to_x, std::int64_t to_y,
                                    std::uint16_t requested, JobEffects* effects) {
    if (requested == 0 || (from_x == to_x && from_y == to_y)) return 0;
    if (pressure_ != nullptr || whole_cell_water_enabled())
        throw std::logic_error("FreeMass transfer reached a non-FreeMass Water family");
    const auto obstacle = obstacle_at(to_x, to_y);
    if (obstacle != 0U) {
        record_transient_contact(obstacle, Material::Water, to_x - from_x, to_y - from_y, from_x, from_y);
        return 0;
    }
    const auto source_address = address(from_x, from_y);
    const auto destination_address = address(to_x, to_y);
    auto* source = find_chunk(source_address.chunk);
    if (source == nullptr || source->cells[source_address.index].material_value() != Material::Water) return 0;

    auto* destination = find_chunk(destination_address.chunk);
    if (destination == nullptr) {
        if (effects != nullptr) {
            effects->overflow = true;
            return 0;
        }
        destination = &ensure_chunk(destination_address.chunk);
    }

    auto& source_cell = source->cells[source_address.index];
    auto& destination_cell = destination->cells[destination_address.index];
    if (destination_cell.material_value() != Material::Empty &&
        destination_cell.material_value() != Material::Water) {
        return 0;
    }

    const auto source_mass = static_cast<std::uint16_t>(source_cell.state_a_value());
    const auto source_coherence = source_cell.state_b_value();
    const auto destination_mass =
        destination_cell.material_value() == Material::Water
            ? static_cast<std::uint16_t>(destination_cell.state_a_value())
            : std::uint16_t{0};
    const auto capacity = destination_mass >= config_.water_experiment_policy.maximum()
        ? std::uint16_t{0} : static_cast<std::uint16_t>(
            config_.water_experiment_policy.maximum() - destination_mass);
    const auto amount = std::min({requested, source_mass, capacity});
    if (amount == 0) return 0;

    record_physics(PhysicsEvent::TransferCount, Material::Water, Material::Empty, to_x-from_x, to_y-from_y, effects);
    const auto source_after = static_cast<std::uint16_t>(source_mass - amount);
    record_physics(PhysicsEvent::WaterTransfer, Material::Water, destination_cell.material_value(),
                   to_x - from_x, to_y - from_y, effects, amount);
    const auto destination_after = static_cast<std::uint16_t>(destination_mass + amount);
    const bool source_becomes_empty = source_after == 0;
    const bool destination_was_empty = destination_cell.material_value() == Material::Empty;

    record_quantity_transition(Material::Water, source_mass, 0,
        source_becomes_empty ? Material::Empty : Material::Water, source_after, 0,
        effects, {}, false);
    record_quantity_transition(destination_cell.material_value(), destination_mass, 0,
        Material::Water, destination_after, 0, effects, {}, false);

    if (destination_was_empty) destination_cell = Chunk::Cell::for_material(Material::Water);
    destination_cell.set_state_a(destination_after);
    destination_cell.set_state_b(std::max(destination_cell.state_b_value(), source_coherence));
    destination_cell.set_epoch(update_epoch_);
    // FreeMass transfer is not whole granular tuple transport.
    if (destination->granular_arrivals) (*destination->granular_arrivals)[destination_address.index]=0;
    if (source->granular_arrivals) (*source->granular_arrivals)[source_address.index]=0;
    if (source_becomes_empty) {
        source_cell = Chunk::Cell::for_material(Material::Empty);
    } else {
        source_cell.set_state_a(source_after);
    }
    source_cell.set_epoch(update_epoch_);

    const auto source_delta = source_becomes_empty ? std::int64_t{-1} : std::int64_t{0};
    const auto destination_delta = destination_was_empty ? std::int64_t{1} : std::int64_t{0};
    if (effects != nullptr) {
        effects->record(source_address, source_delta);
        effects->record(destination_address, destination_delta);
        if (settled_discovery_ != nullptr) {
            effects->record_discovery_mutation(source_address, config_.activity_block_size);
            effects->record_discovery_mutation(destination_address, config_.activity_block_size);
        }
    } else {
        source->non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(source->non_empty_cell_count) + source_delta);
        destination->non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(destination->non_empty_cell_count) + destination_delta);
        source->changed_this_tick = true;
        destination->changed_this_tick = true;
        mark_cell_dirty(*source, source_address.local_x, source_address.local_y);
        mark_cell_dirty(*destination, destination_address.local_x, destination_address.local_y);
        wake_cell_neighborhood(from_x, from_y);
        wake_cell_neighborhood(to_x, to_y);
        dirty_discovery_cell(from_x, from_y, soliding::ProducerReason::DirectMutation);
        dirty_discovery_cell(to_x, to_y, soliding::ProducerReason::DirectMutation);
    }
    mix_after_motion(Material::Water,from_x,from_y,to_x,to_y,amount,effects);
    return amount;
}

std::pair<std::int64_t, std::int64_t> World::mix_after_motion(Material carrier, std::int64_t x, std::int64_t y,
    std::int64_t to_x, std::int64_t to_y, std::uint16_t mass, JobEffects* effects,
    MotionFootprint* footprint) {
    const auto unchanged = std::pair{to_x,to_y};
    if(!config_.transport_policy.configured) return unchanged;
    const bool powder = MaterialRules::supports_granular_load(carrier);
    if(powder ? !flow_mixing_enabled_ : !flow_carrying_enabled_) return unchanged;
    // Initial entrainment is lateral Water transport. Gravity and minor film
    // equalization are not interpreted as strong shear. No stored disturbance.
    const auto normalized_mass = carrier == Material::Water
        ? config_.water_experiment_policy.normalized_mass(mass) : mass;
    if(!powder && (carrier!=Material::Water || to_y!=y || normalized_mass<64)) return unchanged;
    if(powder && (to_y!=y+1 || to_x!=x)) return unchanged;
    const auto grain_x = powder ? x+deterministic_direction(x,y) : x;
    const auto grain_y = powder ? y : y+1;
    const auto read = [&](std::int64_t rx,std::int64_t ry) {
        // Every new read and write fits the calling cell's declared radius 2.
        if(rx<x-2||rx>x+2||ry<y-2||ry>y+2) throw std::logic_error("flow read outside rule radius");
        if (footprint) footprint->read(rx,ry);
        const auto m=get(rx,ry);
        record_physics(PhysicsEvent::FlowProbe,carrier,m,rx-x,ry-y,effects);
        return m;
    };
    const auto grain=read(grain_x,grain_y);
    if(!MaterialRules::supports_granular_load(grain) || grain==carrier) return unchanged;
    const auto& p=config_.transport_policy.pair(static_cast<std::uint16_t>(carrier),static_cast<std::uint16_t>(grain));
    if((powder && p.mixing==0) || (!powder && p.carrying==0)) return unchanged;
    if (footprint) { footprint->read(x,y); footprint->read(grain_x,grain_y); footprint->read(to_x,to_y); }
    if(obstacle_at(x,y) || obstacle_at(grain_x,grain_y) || obstacle_at(to_x,to_y)) return unchanged;
    if(read(to_x,to_y)!=carrier) return unchanged;
    const auto a=address(grain_x,grain_y);const auto* chunk=find_chunk(a.chunk);
    if(!chunk || chunk->cells[a.index].epoch_value()==update_epoch_) return unchanged;
    // The route above the grain must be clear. This tests the intermediate
    // cell of the diagonal carry, so a destination alone cannot bypass a wall.
    const auto above=read(grain_x,grain_y-1);
    if(powder) {
        // A coflowing column can be exposed underneath while another grain
        // still lies above it. A real downward void is evidence of looseness.
        if(above!=Material::Empty && read(grain_x,grain_y+1)!=Material::Empty) return unchanged;
    } else if(above!=Material::Empty && above!=Material::Water) return unchanged;
    if(grain==Material::Stone && state_b(grain_x,grain_y)==0 &&
        read(grain_x-1,grain_y-1)==Material::Stone && read(grain_x+1,grain_y-1)==Material::Stone) return unchanged;
    unsigned packing=0;
    for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx) {
        if(dx==0&&dy==0)continue;
        const auto m=read(grain_x+dx,grain_y+dy);
        packing+=MaterialRules::supports_granular_load(m)||MaterialRules::is_hard_surface(m);
    }
    if(powder) {
        // A falling/avalanching grain may interleave with an exposed loose
        // unlike grain. No density sorting and no rearrangement at rest.
        if(packing>5 || deterministic_random(x,y,211U)>=p.mixing) return unchanged;
    } else {
        if(packing>=4 && !p.erosion) return unchanged;
        const unsigned disturbance=static_cast<unsigned>(normalized_mass)*p.carrying/255U;
        if(disturbance<64U || disturbance<static_cast<unsigned>(p.pickup)+packing*p.packing) return unchanged;
        // At most one pickup per source per four-tick lane, with no retained
        // debt or wakeup: cessation of actual flow immediately removes pickup.
        if(tick_index_%4U != (mix64(static_cast<std::uint64_t>(x)^std::rotl(static_cast<std::uint64_t>(y),23))%4U)) return unchanged;
    }
    // Whole identity, both compact bytes and optional temperature travel via
    // the existing conservative swap. Water fill is never recreated or lost.
    if (footprint) { footprint->write(grain_x,grain_y); footprint->write(to_x,to_y); }
    move_cell(grain_x,grain_y,to_x,to_y,true,effects,
        powder ? PhysicsEvent::PowderMix : PhysicsEvent::GrainTransport);
    return {grain_x,grain_y};
}

bool World::lateral_due(Material material, std::int64_t x, std::int64_t y,
                        JobEffects* effects, bool retain_wake) noexcept {
    const auto period = config_.transport_policy.configured
        ? config_.transport_policy.cadence_for(static_cast<std::uint16_t>(material)) : 1U;
    if (period == 1U) return true;
    const auto phase = mix64(static_cast<std::uint64_t>(x) ^
        std::rotl(static_cast<std::uint64_t>(y),23)) % period;
    const auto remaining = (phase + period - tick_index_ % period) % period;
    if (remaining == 0U) return true;
    // One existing bounded block deadline, no catch-up and no new queue.
    if (retain_wake) schedule_interaction_wake(x,y,tick_index_+remaining,effects);
    return false;
}

bool World::try_lateral(Material material, std::int64_t x, std::int64_t y,
    std::int32_t direction, bool swap, JobEffects* effects) {
    record_physics(PhysicsEvent::LateralProbe,material,Material::Empty,direction,0,effects);
    return try_move(material,x,y,x+direction,y,swap,effects);
}

bool World::update_water(std::int64_t x, std::int64_t y, JobEffects* effects) {
    record_physics(PhysicsEvent::WaterUpdate, Material::Water, Material::Empty, 0, 0, effects);
    bool changed = false;
    const auto direction = deterministic_direction(x, y);
    const auto coherence_delay = state_b(x, y);
    if (coherence_delay != 0U) {
        changed = write_cell(x, y, Material::Water, state_a(x, y),
                             static_cast<std::uint8_t>(coherence_delay - 1U), effects);
    }

    // Gravity first merges conserved mass into Water, moves the complete
    // fixed-point cell into Empty, or exchanges it with a lighter material
    // such as Smoke or Oil. The same directional descriptor rule also lets a
    // rising gas initiate the inverse exchange when it is scheduled first.
    const auto fall_or_exchange = [this, x, y, effects, &changed](
                                      std::int64_t target_x, std::int64_t target_y) {
        if (liquid_mass(x, y) == 0U) return false;
        if (get(target_x, target_y) == Material::Water) {
            const auto moved = transfer_water(
                x, y, target_x, target_y, config_.water_experiment_policy.maximum(), effects);
            changed = changed || moved != 0;
            return moved != 0;
        }
        const auto moved = try_move(Material::Water, x, y, target_x, target_y, true, effects);
        changed = changed || moved;
        return moved;
    };

    (void)fall_or_exchange(x, y + 1);
    if (liquid_mass(x, y) == 0) return changed;
    (void)fall_or_exchange(x + direction, y + 1);
    if (liquid_mass(x, y) == 0) return changed;
    (void)fall_or_exchange(x - direction, y + 1);
    if (liquid_mass(x, y) == 0) return changed;

    // Calm/coherent emission suppresses only source-time lateral spray. The
    // countdown travels with the conserved mass and expires quickly, so water
    // later falling from a ledge regains the emergent spray behaviour.
    if (coherence_delay != 0U) return changed;

    // Retain a small supported film when adhesion is enabled. Disabling the
    // toggle removes this threshold for active/dangerous liquids.
    const auto support = get(x, y + 1);
    if (liquid_surface_adhesion_enabled_ &&
        liquid_mass(x, y) <= config_.water_experiment_policy.film() &&
        support != Material::Empty && support != Material::Water) {
        return changed;
    }

    if (!lateral_due(Material::Water,x,y,effects)) return changed;
    const auto level_with = [this, x, y, effects, &changed](
                                std::int64_t target_x, std::int64_t target_y) {
        const auto source_mass = static_cast<std::uint16_t>(liquid_mass(x, y));
        if (source_mass == 0) return;
        record_physics(PhysicsEvent::LateralProbe,Material::Water,Material::Empty,target_x-x,0,effects);
        const auto target_material = get(target_x, target_y);
        if (target_material != Material::Empty && target_material != Material::Water) return;
        const auto target_mass = static_cast<std::uint16_t>(liquid_mass(target_x, target_y));
        if (source_mass <= target_mass + config_.water_experiment_policy.tolerance()) return;
        // Move three quarters of the imbalance instead of stopping at the
        // midpoint. Each isolated pair's imbalance still contracts; the
        // existing tolerance prevents perpetual one-unit swapping at rest.
        const auto requested = MaterialRules::apply_lateral_viscosity(
            Material::Water,
            static_cast<std::uint16_t>((source_mass - target_mass) * 3U / 4U));
        record_physics(PhysicsEvent::LateralRequest, Material::Water, Material::Empty, target_x-x, 0, effects);
        if (!requested) record_physics(PhysicsEvent::ZeroRequest, Material::Water, Material::Empty, target_x-x, 0, effects);
        changed = transfer_water(x, y, target_x, target_y, requested, effects) != 0 || changed;
    };
    level_with(x + direction, y);
    if (!config_.transport_policy.configured || config_.transport_policy.horizontal[3] == 2)
        level_with(x - direction, y);
    return changed;
}

bool World::update_water_cellular_yield(std::int64_t x, std::int64_t y, JobEffects* effects) {
    record_physics(PhysicsEvent::WaterUpdate, Material::Water, Material::Empty, 0, 0, effects);
    bool changed = false;
    const auto coherence_delay = state_b(x, y);
    if (coherence_delay != 0U)
        changed = write_cell(x, y, Material::Water, config_.water_experiment_policy.maximum(),
                             static_cast<std::uint8_t>(coherence_delay - 1U), effects);
    const auto direction = deterministic_direction(x, y);
    // Whole tuples only: no same-Water merge or FreeMass relaxation. try_move
    // retains body contacts, density exchange, temperature and moved-mass hooks.
    if (try_move(Material::Water, x, y, x, y + 1, true, effects)) return true;
    if (try_move(Material::Water, x, y, x + direction, y + 1, true, effects)) return true;
    if (try_move(Material::Water, x, y, x - direction, y + 1, true, effects)) return true;
    if (coherence_delay != 0U) return changed;
    // Water's own versioned material parameter supplies the yield probability;
    // neither Paste/Slush descriptors nor fractional adhesion apply here.
    const bool potential_lateral =
        (obstacle_at(x - 1, y) == 0U && get(x - 1, y) == Material::Empty) ||
        (obstacle_at(x + 1, y) == 0U && get(x + 1, y) == Material::Empty);
    // Cadence owns its deadline independently of a random yield. Permanently
    // blocked pools may sleep; a legal future sampled side must retain work.
    if (!lateral_due(Material::Water, x, y, effects, potential_lateral)) return changed;
    const auto mobility = static_cast<std::uint16_t>(256U - water_cellular_yield_parameters_.viscosity_index);
    if (deterministic_random(x, y, 91U) >= mobility) {
        if (potential_lateral) schedule_interaction_wake(x, y, tick_index_ + 1U, effects);
        return changed;
    }
    if (try_lateral(Material::Water, x, y, direction, false, effects)) return true;
    if (config_.transport_policy.configured && config_.transport_policy.horizontal_for(3U) == 1U) {
        if (potential_lateral) schedule_interaction_wake(x, y, tick_index_ + 1U, effects);
        return changed;
    }
    return try_lateral(Material::Water, x, y, -direction, false, effects) || changed;
}

// update_cell's constant-time range test must cover exactly the case labels
// shared by the two dispatchers below. Keep this manifest explicit: inserting
// an enum value into the ordinary range must fail compilation until its rule
// and admission are reviewed, rather than reaching the base default false.
static_assert([] {
    constexpr std::array kernels{
        RuleKernel::None, RuleKernel::Sand, RuleKernel::Water, RuleKernel::Gas,
        RuleKernel::Cloner, RuleKernel::Fire, RuleKernel::Combustible,
        RuleKernel::Lava, RuleKernel::Ice, RuleKernel::Plant, RuleKernel::Acid,
        RuleKernel::Stone, RuleKernel::Dust, RuleKernel::Mite, RuleKernel::Oil,
        RuleKernel::Rocket, RuleKernel::Fungus, RuleKernel::Seed,
        RuleKernel::YieldingLiquid, RuleKernel::Steam, RuleKernel::Gunpowder,
        RuleKernel::Coal, RuleKernel::Metal, RuleKernel::Cement, RuleKernel::Spark,
        RuleKernel::MoltenGlass, RuleKernel::Foam,
    };
    for (std::size_t index = 0; index < kernels.size(); ++index)
        if (static_cast<std::size_t>(kernels[index]) != index) return false;
    return static_cast<std::size_t>(RuleKernel::Foam) + 1U == kernels.size() &&
        static_cast<std::size_t>(RuleKernel::RenaissanceExotic) == kernels.size();
}(), "ordinary kernel boundary changed: review the shared cases and dispatch range");

// Original material kernels use a separate function in this translation unit.
// The general dispatcher still owns extended material kernels
// and explicit recursive entries. Shared literal fragments preserve every rule,
// pair ordering, stateless random input, solver selection and quantity event.
bool World::update_base_rule_kernel(RuleKernel kernel, Material source_material,
                                    std::int64_t x, std::int64_t y,
                                    JobEffects* effects, const KernelReadCursor& cursor) {
#include "world_rule_prelude.inc"
    switch (kernel) {
#include "world_base_kernels.inc"
        default:
            return false;
    }
    return false;
}

bool World::update_rule_kernel(RuleKernel kernel, Material source_material,
                               std::int64_t x, std::int64_t y,
                               JobEffects* effects, const KernelReadCursor& cursor
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
                               , BotanicalEvaluation* botanical_evaluation
#endif
                               ) {
#include "world_rule_prelude.inc"

    switch (kernel) {
#include "material_renaissance_exotic.inc"
#include "world_living_kernels.inc"
#include "material_renaissance002_artistic.inc"
#include "material_renaissance002_living.inc"
#include "world_megaflora.inc"
#include "world_expansion_kernels.inc"
#include "world_base_kernels.inc"
    }
    return false;
}

void World::schedule_pending_reaction_wake(Material material, std::int64_t x,
                                           std::int64_t y, JobEffects* effects, const KernelReadCursor& cursor) noexcept {
    const bool has_pair_reactions = MaterialRules::has_pair_reactions(material);
    const bool is_ice = material == Material::Ice;
    const bool is_molten_glass = material == Material::MoltenGlass;
    const bool is_acid = material == Material::Acid;
    if (!has_pair_reactions && !is_ice && !is_molten_glass && !is_acid) return;

    bool pair_pending = false;
    bool melt_pending = false;
    bool freeze_pending = false;
    std::uint8_t heat = 0;
    bool acid_pending = false;
    for (const auto offset : kMooreNeighbours) {
        // The visible neighbour is the contact authority, including body masks.
        const auto target = cursor.visible(x + offset.x, y + offset.y);
        if (has_pair_reactions && !pair_pending) {
            // A failed probability roll must retain its next opportunity too.
            pair_pending = may_pair_react(material, target) &&
                           (target == Material::Water ||
                            !kWaterReactiveSolid[static_cast<std::uint16_t>(material)]) &&
                           MaterialRules::pair_reaction(material, target, 0U).has_value();
        }
        if (is_molten_glass) {
            // Match the existing MoltenGlass law exactly: Spark and stored
            // temperature are not heat sources for this countdown.
            if (target == Material::Fire || target == Material::Lava)
                heat = kMeltHeatReach;
            else if (target == Material::MoltenGlass)
                heat = std::max<std::uint8_t>(heat, static_cast<std::uint8_t>(
                    std::max<int>(state_b(x + offset.x, y + offset.y), 1) - 1));
        }
        if (is_acid && !acid_pending) {
            // A trapped source can miss several deterministic samples before
            // selecting its susceptible neighbour. Keep the ordinary lifecycle
            // deadline, not the whole block awake forever. Mutable shard masks
            // may hide such a target; immutable actor masks/true World Wall do not.
            acid_pending = material_lifecycle::acid_susceptible(target) ||
                (target==Material::Wall && object_shard_mutations_ &&
                 object_shard_mutations_->acid_mask_candidate(
                     transient_obstacle_at(x+offset.x,y+offset.y),tick_index_));
        }
        if (is_ice) {
            melt_pending = melt_pending || is_hot(target);
            freeze_pending = freeze_pending || target == Material::Water;
        } else if (pair_pending && !is_molten_glass && (!is_acid || acid_pending)) {
            break;
        }
    }

    const auto schedule_next_lane = [this, x, y, effects](std::uint64_t period,
                                                         std::uint32_t stream) {
        const auto phase = temporal_lane_phase(x, y, period, stream);
        const auto elapsed = (tick_index_ % period + period - phase) % period;
        // Strictly future even when this tick's eligible attempt missed.
        schedule_interaction_wake(x, y, tick_index_ + period - elapsed, effects);
    };
    if (pair_pending) schedule_next_lane(4U, 190U);
    if (acid_pending) schedule_next_lane(2U, 191U);
    if (melt_pending) {
        schedule_next_lane(4U, 192U);
    } else if (freeze_pending) {
        schedule_next_lane(16U, 192U);
    }
    // A cold countdown (including zero awaiting conversion), or a hot value
    // not yet reset to 180, has a pending semantic change. Retain only its
    // existing four-tick lane using the coalesced block deadline. Hot-180 fixed
    // points still rest; ordinary edits/unmasking/re-entry already wake them.
    if (is_molten_glass && (heat == 0U || heat != state_b(x, y) || state_a(x, y) != 180U)) {
        schedule_next_lane(4U, 192U);
    }
}

#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
void World::invalidate_botanical_noops(std::int64_t min_x, std::int64_t min_y,
                                      std::int64_t max_x, std::int64_t max_y) noexcept {
    if (!botanical_cache_ever_populated_) return;
    // Expand the published mutation by the botanical read radius, including
    // neighbouring storage chunks. No worker calls this shared invalidation.
    if (min_x != std::numeric_limits<std::int64_t>::min()) --min_x;
    if (min_y != std::numeric_limits<std::int64_t>::min()) --min_y;
    if (max_x != std::numeric_limits<std::int64_t>::max()) ++max_x;
    if (max_y != std::numeric_limits<std::int64_t>::max()) ++max_y;
    const auto first = address(min_x, min_y), last = address(max_x, max_y);
    for (auto cy = first.chunk.y; cy <= last.chunk.y; ++cy) {
        for (auto cx = first.chunk.x; cx <= last.chunk.x; ++cx) {
            auto* chunk = find_chunk({cx, cy});
            if (chunk == nullptr || !chunk->botanical_cache_populated) continue;
            const auto left = cx == first.chunk.x ? first.local_x : 0;
            const auto right = cx == last.chunk.x ? last.local_x : config_.chunk_size - 1;
            const auto top = cy == first.chunk.y ? first.local_y : 0;
            const auto bottom = cy == last.chunk.y ? last.local_y : config_.chunk_size - 1;
            for (auto y = top; y <= bottom; ++y) {
                const auto begin = static_cast<std::size_t>(y) * static_cast<std::size_t>(config_.chunk_size) +
                    static_cast<std::size_t>(left);
                const auto count = static_cast<std::size_t>(right - left + 1);
                chunk->botanical_noop.invalidate(begin, count);
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
                botanical_cache_invalidated_slots_ += count;
#endif
            }
        }
    }
}

bool World::botanical_cache_clean(const Address& source, const JobEffects* effects) const noexcept {
    if (effects == nullptr) return true; // Serial writes invalidate immediately.
    if (effects->overflow || effects->activity_overflow) return false;
    // Earlier writes in THIS job have not reached the coordinator. They must
    // veto a hit now, not only at the later phase barrier. Bounding boxes can
    // conservatively veto untouched cells; they cannot miss a recorded write.
    for (std::size_t i = 0; i < effects->chunk_count; ++i) {
        const auto& dirty = effects->chunks[i];
        const auto dx = dirty.chunk.x - source.chunk.x;
        const auto dy = dirty.chunk.y - source.chunk.y;
        if (dx < -1 || dx > 1 || dy < -1 || dy > 1) continue;
        const auto left = dx * config_.chunk_size + dirty.minimum_x;
        const auto right = dx * config_.chunk_size + dirty.maximum_x;
        const auto top = dy * config_.chunk_size + dirty.minimum_y;
        const auto bottom = dy * config_.chunk_size + dirty.maximum_y;
        if (source.local_x + 1 < left || source.local_x - 1 > right ||
            source.local_y + 1 < top || source.local_y - 1 > bottom) continue;
        CYBERSAND_BOTANICAL_COUNT(CertificateBoxOverlaps, 1);
#if !defined(CYBERSAND_DISABLE_BOTANICAL_EPOCH_VETO)
        // A job's bounding box can span many unchanged botanical sources.
        // Ordinary cell writes and transport stamp both changed endpoints with
        // the current epoch. Check that existing radius-one witness only after
        // a conservative box intersects. This does not alter visitation, rules,
        // mutation recording or the coordinator's complete invalidation.
        // Optional pressure/inertial sidecars can publish mutations without a
        // cell stamp; retain the original box veto for either backend.
        if (pressure_ == nullptr && !inertial_enabled_) {
            CYBERSAND_BOTANICAL_COUNT(CertificateEpochScans, 1);
            const auto* chunk = find_chunk(source.chunk);
            if (chunk == nullptr) return false;
            const auto width = config_.chunk_size;
            const bool interior = source.local_x > 0 && source.local_y > 0 &&
                source.local_x < width - 1 && source.local_y < width - 1;
            if (interior) {
                const auto* cell = &chunk->cells[source.index];
                for (const auto offset : kMooreNeighbours)
                    if ((cell + static_cast<std::ptrdiff_t>(offset.y) * width + offset.x)->
                        epoch_value() == update_epoch_) return false;
            } else {
                const auto x = source.chunk.x * width + source.local_x;
                const auto y = source.chunk.y * width + source.local_y;
                for (const auto offset : kMooreNeighbours) {
                    const auto target = address(x + offset.x, y + offset.y);
                    const auto* neighbour = find_chunk(target.chunk);
                    if (neighbour != nullptr && neighbour->cells[target.index].epoch_value() ==
                        update_epoch_) return false;
                }
            }
            CYBERSAND_BOTANICAL_COUNT(CertificateEpochReleases, 1);
            return true;
        }
#endif
        return false;
    }
    return true;
}

bool World::botanical_cacheable(const KernelReadCursor& cursor, Material material) const noexcept {
    // Aquatic displacement also depends on prepared destination/temperature
    // storage. Leave that family on the literal kernel in this first experiment.
    if (megaflora::is_aquatic(material) || material == Material::MarshReed ||
        MaterialRules::has_pair_reactions(material)) return false;
    for (const auto offset : kMooreNeighbours) {
        const auto neighbour = cursor.visible(cursor.source_x + offset.x, cursor.source_y + offset.y);
        if (is_hot(neighbour) || neighbour == Material::Acid || neighbour == Material::ToxicSludge)
            return false; // Hot/chemical no-ops retain a future temporal opportunity.
    }
    return true;
}
#endif
#include "world_behaviours.inc"

bool World::update_cell(std::int64_t x, std::int64_t y, JobEffects* effects) {
    const auto source_address = address(x, y);
    auto* source_chunk = find_chunk(source_address.chunk);
    if (source_chunk == nullptr ||
        source_chunk->cells[source_address.index].epoch_value() == update_epoch_) {
        return false;
    }

    const auto material = source_chunk->cells[source_address.index].material_value();
    // A retained authoritative cell under a transient body mask is reconciled by
    // the bounded body/cell overlap path. It must not execute a cellular kernel
    // using the body occupancy proxy as source or contact authority.
    if (obstacle_at(x, y) != 0U) {
        // One exception, which only ever removes: a slat whose shutter has let go of it must not
        // stay behind, unseen and solid, for as long as something leans on it.
        if (material == Material::ShutterSlat) {
            const auto above = stored_material(x, y - 1);
            if (above != material && !(above == Material::ShutterCell && stored_state_b(x, y - 1) == 1U))
                return write_cell(x, y, Material::Empty, 0U, 0U, effects, false, false,
                    {QuantityKind::KernelConversion, quantity_kernel_rule(kMaterialKernels[static_cast<std::uint16_t>(material)])});
        }
        return false;
    }
    const auto kernel = kMaterialKernels[static_cast<std::uint16_t>(material)];
    const KernelReadCursor cursor{*this, source_chunk, source_address, x, y};
    if (behaviour_profile_count_ != 0U) {
        const auto slot = behaviour_slots_[static_cast<std::size_t>(material)];
        if (slot != kNoBehaviour)
            return update_behaviours((*behaviour_profiles_)[slot], material, x, y, effects, cursor);
    }
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    const bool botanical = kernel == RuleKernel::Megaflora;
    const bool cache_resident = botanical && !source_chunk->botanical_noop.empty();
    if (cache_resident && source_chunk->botanical_noop.contains(source_address.index) &&
        botanical_cache_clean(source_address, effects)) {
#if defined(CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE)
        BotanicalEvaluation observed;
        if (update_rule_kernel(kernel, material, x, y, effects, cursor, &observed) ||
            observed.write_attempted || !botanical_cacheable(cursor, material)) std::terminate();
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
        if (effects != nullptr) ++effects->botanical_cache_hits;
        else ++botanical_serial_cache_hits_;
#endif
        return false;
    }
    if (cache_resident) source_chunk->botanical_noop.reset(source_address.index);
    BotanicalEvaluation observed;
#endif
    const bool changed =
#if !defined(CYBERSAND_DISABLE_ORDINARY_DISPATCH)
        kernel <= RuleKernel::Foam ?
            update_base_rule_kernel(kernel, material, x, y, effects, cursor) :
#endif
        update_rule_kernel(kernel, material, x, y, effects, cursor
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        , botanical ? &observed : nullptr
#endif
        );
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // The kernel has already classified every radius-one contact. Its result
    // remains fresh only when no botanical write was even attempted. Temporal
    // and aquatic exclusions retain the original literal eligibility rule.
    const bool cacheable = botanical && !changed && !observed.write_attempted &&
        observed.temporal_safe && !megaflora::is_aquatic(material) &&
        material != Material::MarshReed && !MaterialRules::has_pair_reactions(material);
#if defined(CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE)
    if (botanical && !changed && !observed.write_attempted &&
        cacheable != botanical_cacheable(cursor, material)) std::terminate();
#endif
    if (cacheable && !source_chunk->botanical_noop.allocation_refused()) {
        if (cache_resident) source_chunk->botanical_noop.set(source_address.index);
        if (effects != nullptr) {
            effects->botanical_cache_created = true;
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
            if (cache_resident) ++effects->botanical_cache_certifications;
#endif
        } else {
            if (cache_resident) {
                botanical_cache_ever_populated_ = true;
                source_chunk->botanical_cache_populated = true;
            } else {
                source_chunk->botanical_cache_requested = true;
                botanical_serial_cache_requested_ = true;
            }
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
            if (cache_resident) ++botanical_serial_cache_certifications_;
#endif
        }
    }
#endif
    // Source writes/motion already keep their block active. A neighbour-only
    // success can leave this source unchanged, so the kernel result alone is
    // insufficient to decide whether its next opportunity survives sleep.
    if (source_chunk->cells[source_address.index].epoch_value() != update_epoch_) {
        schedule_pending_reaction_wake(material, x, y, effects, cursor);
    }
    return changed;
}

void World::begin_tick(TickStats& stats) {
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    botanical_serial_cache_hits_ = botanical_serial_cache_certifications_ = 0;
    botanical_cache_invalidated_slots_ = 0;
#endif
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    NativePhaseTimer begin_timer(stats.native_work.begin_ns);
#endif
    ++tick_index_;
    // Whether a cell of each material could have a rule to run, whatever its state is.
    bool same_rules = true;
    for (std::size_t m = 0; m < may_run_.size(); ++m) {
        const auto material = static_cast<Material>(m);
        const auto runs = static_cast<std::uint8_t>(rule_is_active(material, 1U, 1U) || rule_is_active(material, 0U, 0U) ? 1U : 0U);
        same_rules = same_rules && may_run_[m] == runs;
        may_run_[m] = runs;
    }
    // Wave Worlds remember which rows hold nothing that could run (WaveChunk::plain_rows).
    plain_rows_kept_ = wave_ != nullptr && !wave_->full_solve && config_.chunk_size == 128 && config_.scheduling_core_size == 64 &&
        may_run_[static_cast<std::size_t>(Material::Water)] == 0U && may_run_[static_cast<std::size_t>(Material::Empty)] == 0U;
    if (wave_ != nullptr && !same_rules) for (auto& entry : chunks_) entry.second->wave->plain_rows = {};
    renew_rest_tables();
    update_epoch_ = static_cast<std::uint8_t>(update_epoch_ + 1U);
    const bool epoch_wrapped = update_epoch_ == 0;
    if (epoch_wrapped) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer epoch_timer(stats.native_work.epoch_clear_ns);
#endif
        const auto in_directory = [this](ChunkCoord coord) noexcept {
            // Convert before subtracting: legal sparse coordinates can be
            // farther apart than the signed range. Match find_chunk membership.
            const auto dx = static_cast<std::uint64_t>(coord.x) - static_cast<std::uint64_t>(chunk_directory_x_);
            const auto dy = static_cast<std::uint64_t>(coord.y) - static_cast<std::uint64_t>(chunk_directory_y_);
            return dx < static_cast<std::uint64_t>(chunk_directory_width_) &&
                   dy < static_cast<std::uint64_t>(chunk_directory_height_);
        };
        // Fixed bounded fan-out amortizes dispatch over at least four slots
        // per task. The directory owns no chunks and lists each in-window
        // resident exactly once; dispatch returns before its borrowed context
        // or World storage can change. Sparse outliers are cleared by the owner.
        constexpr std::size_t epoch_clear_tasks = 16U;
        constexpr std::size_t minimum_parallel_directory = 4U * epoch_clear_tasks;
        const auto directory_size = chunk_directory_.size();
        if (parallel_ != nullptr && parallel_->pool != nullptr &&
            directory_size >= minimum_parallel_directory) {
            struct EpochContext {
                Chunk* const* directory;
                std::size_t size;
                std::size_t tasks;
            } context{chunk_directory_.data(), directory_size, epoch_clear_tasks};
            const auto clear_slice = +[](void* raw, std::size_t task) noexcept {
                const auto& c = *static_cast<EpochContext*>(raw);
                const auto first = c.size * task / c.tasks, last = c.size * (task + 1U) / c.tasks;
                for (auto i = first; i < last; ++i)
                    if (auto* chunk = c.directory[i]; chunk != nullptr &&
                        (chunk->epochs_may_be_nonzero || chunk->changed_this_tick))
                        for (auto& cell : chunk->cells) cell.set_epoch(0);
            };
            parallel_->pool->dispatch(context.tasks, &context, clear_slice);
            for (auto& [coord, chunk] : chunks_) {
                if (in_directory(coord)) continue;
                if (chunk->epochs_may_be_nonzero || chunk->changed_this_tick)
                    for (auto& cell : chunk->cells) cell.set_epoch(0);
            }
#if defined(CYBERSAND_EPOCH_CLEAR_VERIFY)
            std::size_t in_window = 0, listed = 0;
            for (const auto* entry : chunk_directory_) listed += entry != nullptr ? 1U : 0U;
            for (const auto& [coord, chunk] : chunks_) {
                if (in_directory(coord)) {
                    ++in_window;
                    if (find_chunk(coord) != chunk.get()) std::terminate();
                }
                for (const auto& cell : chunk->cells) if (cell.epoch_value() != 0) std::terminate();
            }
            if (in_window != listed) std::terminate();  // each in-window chunk listed exactly once
#endif
        } else {
            for (auto& [coord, chunk] : chunks_) {
                (void)coord;
                if (chunk->epochs_may_be_nonzero || chunk->changed_this_tick)
                    for (auto& cell : chunk->cells) cell.set_epoch(0);
            }
        }
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            if (chunk->epochs_may_be_nonzero || chunk->changed_this_tick) {
                chunk->epochs_may_be_nonzero = false;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                ++stats.native_work.epoch_clear_chunks;
                stats.native_work.epoch_clear_cells += chunk->cells.size();
#endif
            }
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            else ++stats.native_work.epoch_skip_chunks;
#endif
#if defined(CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE)
            for (const auto& cell : chunk->cells)
                if (cell.epoch_value() != 0U) std::terminate();
#endif
        }
        update_epoch_ = 1;
    }
    stats.tick = tick_index_;
    service_discovery_deadlines();

    active_chunk_scratch_.clear();
    const auto previous_core_region = applied_core_region_;
    const bool mask_transition = interest_masks_ &&
        (interest_masks_->selected.count != interest_masks_->applied.count ||
         (has_simulation_regions() && interest_masks_->selected.words != interest_masks_->applied.words));
    const bool coverage_transition = selected_core_region_ != applied_core_region_ || mask_transition;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    if (coverage_transition) {
        botanical_cache_ever_populated_ = false;
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            if (!chunk->botanical_cache_populated) continue;
            chunk->botanical_noop.invalidate_all();
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
            botanical_cache_invalidated_slots_ += chunk->cells.size();
#endif
            chunk->botanical_cache_populated = false;
        }
    }
#endif
    const bool transition =
        config_.backend == SimulationBackend::PhasedInPlace && coverage_transition;
    // Requested and applied inclusion are independently generation-witnessed.
    // Applying a request never asks #62's activity/deadline path to recompute
    // unrelated signal state.
    applied_core_region_ = selected_core_region_;
    if (settled_discovery_ != nullptr &&
        settled_discovery_->requested_inclusion_epoch() !=
            settled_discovery_->applied_inclusion_epoch()) {
        const auto outcome = settled_discovery_->apply_inclusion_request();
        if (outcome == soliding::DiscoveryOutcome::Accepted)
            reconcile_discovery_inclusion();
    }
    // Preserve ordered resident traversal and deadline skipping. Harvest the
    // previous epoch-write witness before any resting-chunk fast path.
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    stats.native_work.metadata_chunks += chunks_.size();
#endif
    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {
        if (!epoch_wrapped && chunk->changed_this_tick)
            chunk->epochs_may_be_nonzero = true;
        if (!transition && !chunk->active && !chunk->changed_this_tick &&
            (chunk->earliest_interaction_tick == 0 ||
             chunk->earliest_interaction_tick > tick_index_)) {
#if defined(CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE)
            if (chunk->resting_metadata_certified)
                for (const auto& block : chunk->activity_blocks)
                    if (block.active || block.changed_this_tick || block.next_interaction_tick != 0)
                        std::terminate();
#endif
#if defined(CYBERSAND_VERIFY_ACTIVITY_SUMMARIES)
            for (const auto& block : chunk->activity_blocks) {
                if (block.changed_this_tick || block.active ||
                    (block.next_interaction_tick != 0 && block.next_interaction_tick <= tick_index_))
                    std::terminate();
            }
#endif
            continue;
        }
        chunk->changed_this_tick = false;
        std::uint64_t earliest = 0;
        for (std::size_t index = 0; index < chunk->activity_blocks.size(); ++index) {
            auto& block = chunk->activity_blocks[index];
            block.changed_this_tick = false;
            if (block.next_interaction_tick != 0 && block.next_interaction_tick <= tick_index_) {
                const auto included = clip_activity_block(block_core_range(coord,index));
                if (config_.backend == SimulationBackend::SerialInPlace ||
                    (included.min_x <= included.max_x && included.min_y <= included.max_y)) {
                    if (!block.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
                    block.active = true;
                    block.quiet_ticks = 0;
                    chunk->active = true;
                    block.next_interaction_tick = 0;
                    if (settled_discovery_ != nullptr) {
                        const auto parent = discovery_parent_key(coord, index);
                        (void)settled_discovery_->consume_deadline(parent);
                        (void)settled_discovery_->witness_activity(parent, true);
                        observe_discovery_activity_parent(coord, index);
                    }
                }
            }
            // Excluded due blocks keep their deadline. Leaving the summary
            // overdue is conservative: region pause can never suppress re-entry.
            if (block.next_interaction_tick != 0 &&
                (earliest == 0 || block.next_interaction_tick < earliest))
                earliest = block.next_interaction_tick;
            if (!transition) continue;
            const auto bounds = block_core_range(coord, index);
            const auto included = clip_activity_block(bounds);
            const auto previous = has_simulation_regions(true)
                ? clip_activity_block(included, true)
                : clip_core_range(included, previous_core_region);
            if (included.min_x <= included.max_x && included.min_y <= included.max_y &&
                included != previous) {
                wake_wave_chunk(*chunk);
                if (!block.active) record_physics(PhysicsEvent::BlockWake, Material::Empty, Material::Empty, 0, 0, nullptr);
                block.active = true;
                block.quiet_ticks = 0;
                chunk->active = true;
                if (settled_discovery_ != nullptr) {
                    const auto parent = discovery_parent_key(coord, index);
                    (void)settled_discovery_->witness_activity(parent, true);
                    observe_discovery_activity_parent(coord, index);
                }
            }
        }
        chunk->earliest_interaction_tick = earliest;
    }

    if (mask_transition) interest_masks_->applied = interest_masks_->selected;

    // Gameplay events are committed only at a tick boundary. Applying them
    // after resetting change flags makes their edits visible to activity,
    // dirty-region, and sleep accounting for this tick. Event-written cells
    // carry the current epoch and therefore begin material simulation on the
    // following tick instead of receiving an accidental double update.
    {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer event_timer(stats.native_work.events_ns);
#endif
        apply_pending_explosions(stats);
        // BW-001 parcels advance serially at the same boundary: deposits are
        // visible to pressure preparation and simulate from the next tick.
        advance_ballistic_water();
    }
    // Serial, deterministic gas topology and head preparation. It may wake
    // sleeping blocks, so it precedes the active-chunk list for this tick.
    if (pressure_ != nullptr) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer pressure_timer(stats.native_work.pressure_ns);
#endif
        prepare_pressure_tick();
    }
    // PF renaissance B2: bulk Water transport from the just-prepared heads.
    if (pressure_bulk_ != nullptr) advance_pressure_bulk(stats);
    // Bulk strip-parallel Water rounds; they may wake blocks for other materials.
    if (wave_ != nullptr) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer wave_timer(stats.native_work.wave_ns);
#endif
        advance_wave_flow(stats);
    }

#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    stats.native_work.metadata_chunks += chunks_.size();
#endif
    // Events and Wave growth above may have admitted chunks since the metadata
    // pass. Rebuild the same-order view before collecting active residents.
    refresh_resident_order();
    for (const auto& [coord, chunk] : resident_order_) {
        if (chunk->active) {
            if (active_chunk_scratch_.size() >= config_.active_chunk_capacity) {
                throw std::runtime_error("active chunk capacity exhausted");
            }
            active_chunk_scratch_.push_back(coord);
        }
    }
    stats.active_chunks_before = active_chunk_scratch_.size();
}

World::CoreRange World::block_core_range(ChunkCoord coord, std::size_t index) const noexcept {
    const auto blocks_per_axis = static_cast<std::size_t>(
        (config_.chunk_size + config_.activity_block_size - 1) / config_.activity_block_size);
    const auto x = static_cast<std::int32_t>(index % blocks_per_axis) * config_.activity_block_size;
    const auto y = static_cast<std::int32_t>(index / blocks_per_axis) * config_.activity_block_size;
    const auto first = scheduler_geometry_.core_for_cell(
        coord.x * config_.chunk_size + x, coord.y * config_.chunk_size + y);
    const auto last = scheduler_geometry_.core_for_cell(
        coord.x * config_.chunk_size + std::min(x + config_.activity_block_size, config_.chunk_size) - 1,
        coord.y * config_.chunk_size + std::min(y + config_.activity_block_size, config_.chunk_size) - 1);
    return {first.x, first.y, last.x, last.y};
}

World::CoreRange World::clip_core_range(CoreRange block, std::optional<CoreRange> region) noexcept {
    if (!region) return block;
    return {std::max(block.min_x, region->min_x), std::max(block.min_y, region->min_y),
            std::min(block.max_x, region->max_x), std::min(block.max_y, region->max_y)};
}

void World::reserve_resident_order(std::size_t required) {
    const auto capacity = resident_order_.capacity();
    if (required <= capacity) return;
    const auto growth = std::min(capacity, config_.maximum_chunk_count - capacity);
    resident_order_.reserve(std::max(required, capacity + growth));
}

void World::refresh_resident_order() {
    if (resident_order_stale_) {
#if defined(CYBERSAND_VERIFY_RESIDENT_ORDER)
        if (chunks_.size() > resident_order_.capacity()) std::terminate();
#endif
        resident_order_.clear();
        // Every membership admission reserves this space before insertion.
        // Keep the traversal view non-authoritative and preserve map order.
        for (auto& [coord, chunk] : chunks_)
            resident_order_.emplace_back(coord, chunk.get());
        resident_order_stale_ = false;
    }
#if defined(CYBERSAND_VERIFY_RESIDENT_ORDER)
    std::size_t index = 0;
    for (const auto& [coord, chunk] : chunks_) {
        if (index >= resident_order_.size() || resident_order_[index].first != coord ||
            resident_order_[index].second != chunk.get())
            std::terminate();
        ++index;
    }
    if (index != resident_order_.size()) std::terminate();
#endif
}

bool World::set_swift_fall(Material material, std::uint8_t fall, std::uint8_t level) {
    const auto index = static_cast<std::size_t>(material);
    if (tick_in_progress_ || index >= swift_fall_.size() || fall > kSwiftReach || level > kSwiftReach) return false;
    swift_fall_[index] = fall > 1U || level > 1U ? std::max<std::uint8_t>(fall, 1U) : 0U;
    swift_level_[index] = level;
    swift_enabled_ = std::any_of(swift_fall_.begin(), swift_fall_.end(), [](auto speed) { return speed != 0U; });
    return true;
}

// The cell rules move matter one cell a tick, which is slower than anything heavy
// falls. A swift material that its own rule has just moved goes on in the same
// direction: down through open space, a little unevenly so that a sheet breaks up
// into drops, or along the surface that carries it until it finds an edge. Nothing
// is swapped or pushed, so every step is one the ordinary rule could have taken.
void World::advance_swift() {
    swift_scratch_.clear();
    if (parallel_ != nullptr)
        for (std::size_t i = 0; i < active_core_scratch_.size() && i < parallel_->results.size(); ++i) {
            const auto& steps = parallel_->results[i].effects.swift;
            swift_scratch_.insert(swift_scratch_.end(), steps.begin(), steps.end());
        }
    swift_scratch_.insert(swift_scratch_.end(), swift_serial_.begin(), swift_serial_.end());
    swift_serial_.clear();
    // The lowest first, so a column falls as one and does not queue behind itself.
    std::sort(swift_scratch_.begin(), swift_scratch_.end(), [](const SwiftStep& a, const SwiftStep& b) {
        return a.y != b.y ? a.y > b.y : a.x != b.x ? a.x < b.x : a.along < b.along;
    });
    for (const auto& step : swift_scratch_) {
        if (stored_material(step.x, step.y) != step.material) continue;
        const auto index = static_cast<std::size_t>(step.material);
        auto x = step.x, y = step.y;
        if (step.along != 0) {
            for (int left = static_cast<int>(swift_level_[index]) - 1; left > 0 && get(x, y + 1) != Material::Empty &&
                    get(x + step.along, y) == Material::Empty; --left) x += step.along;
        } else {
            const auto speed = static_cast<std::uint64_t>(swift_fall_[index]);
            auto mixed = static_cast<std::uint64_t>(x) * 0x9e3779b97f4a7c15ULL ^ (tick_index_ + static_cast<std::uint64_t>(y)) * 0xbf58476d1ce4e5b9ULL;
            mixed ^= mixed >> 29U; mixed *= 0x94d049bb133111ebULL; mixed ^= mixed >> 32U;
            for (auto left = speed - 1U - mixed % ((speed + 1U) / 2U); left > 0U && left < speed && get(x, y + 1) == Material::Empty; --left) ++y;
        }
        if (x != step.x || y != step.y) move_cell(step.x, step.y, x, y, false, nullptr);
    }
}

bool World::set_head_flow(Material material, std::uint8_t readiness) {
    const auto index = static_cast<std::size_t>(material);
    if (tick_in_progress_ || index >= head_flow_.size() || readiness > kHeadFlowMaximum ||
        (material == Material::Water && wave_ == nullptr) ||
        (readiness != 0U && kMaterialDefinitions[index].state != MaterialState::Liquid)) return false;
    // A liquid that keeps its own momentum would be carried twice.
    if (const auto law = config_.liquid_solver_policy.assignment(static_cast<std::uint16_t>(material));
        readiness != 0U && law && law->family == LiquidSolverFamily::InertialCellularV1) return false;
    head_flow_[index] = readiness;
    head_scans_.clear();
    head_flow_enabled_ = std::any_of(head_flow_.begin(), head_flow_.end(), [](auto each) { return each != 0U; });
    return true;
}

void World::scan_head_runs(HeadScan& scan) const {
    if (scan.current) {
        scan.awake = false;
#if defined(CYBERSAND_HEAD_FLOW_VERIFY_KEPT)
        HeadScan again; again.chunk = scan.chunk; again.coord = scan.coord;
        scan_head_runs(again);
        if (again.runs.size() != scan.runs.size() || !std::equal(again.runs.begin(), again.runs.end(), scan.runs.begin(),
                [](const HeadRun& a, const HeadRun& b) { return a.y == b.y && a.x0 == b.x0 && a.x1 == b.x1 && a.material == b.material; })) std::terminate();
#endif
        return;
    }
    scan.runs.clear();
    scan.awake = scan.chunk->active;
    if (head_water_rows_) { scan_head_rows(scan); return; }
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto origin_x = scan.coord.x * size, origin_y = scan.coord.y * size;
    const auto* below = find_chunk({scan.coord.x, scan.coord.y + 1});
    const bool masks = !transient_obstacles_->occupied_indices.empty();
    for (std::int32_t ly = 0; ly < size; ++ly) {
        const auto* row = scan.chunk->cells.data() + static_cast<std::size_t>(ly) * stride;
        unsigned any = 0;
        for (std::int32_t lx = 0; lx < size; ++lx) any |= head_flow_[static_cast<std::uint16_t>(row[lx].material_value())];
        if (any == 0U) continue;
        const auto* under = ly + 1 < size ? row + stride : below != nullptr ? below->cells.data() : nullptr;
        const auto y = origin_y + ly;
        bool open = false;
        for (std::int32_t lx = 0; lx < size; ++lx) {
            const auto material = row[lx].material_value();
            // What is falling presses on nothing, so it neither feeds nor fills.
            const bool rests = head_flow_[static_cast<std::uint16_t>(material)] != 0U && under != nullptr &&
                (under[lx].material_value() != Material::Empty || (masks && obstacle_at(origin_x + lx, y + 1) != 0U)) &&
                !(masks && obstacle_at(origin_x + lx, y) != 0U);
            if (rests && open && scan.runs.back().material == material) { scan.runs.back().x1 = origin_x + lx; continue; }
            open = rests;
            if (rests) scan.runs.push_back({y, origin_x + lx, origin_x + lx, 0U, material});
        }
    }
}

// The same where Water is the only such liquid and Wave Flow keeps its row facts: half a
// row at a time, and without reading the cells of rows Wave knows to be untouched.
void World::scan_head_rows(HeadScan& scan) const {
    struct Row { std::uint64_t water = 0, empty = 0; bool bodies = false; };
    constexpr std::int32_t size = 128;
    const auto& kernels = wave_->kernels;
    const auto& masks = *transient_obstacles_;
    const bool any_bodies = !masks.occupied_indices.empty();
    const auto* const below = find_chunk({scan.coord.x, scan.coord.y + 1});
    const auto origin_x = scan.coord.x * size, origin_y = scan.coord.y * size;
    const auto read = [&](const Chunk& chunk, std::size_t half, std::int32_t ly) -> Row {
        const auto& wave = *chunk.wave;
        const auto solid = [&] { return wave.rest_solid[half * size + static_cast<std::size_t>(ly)]; };
        if (WaveChunk::has(wave.calm_rows, half, ly)) return {~solid(), 0U, false};
        if (wave.row_rests(half, ly)) return {0U, ~solid(), false};
        const auto found = kernels.contents(chunk.cells.data() + static_cast<std::size_t>(ly) * size + half * 64U, static_cast<std::uint32_t>(Material::Water));
        return {found.water, found.empty, any_bodies};
    };
    // The cells of half a row that bodies cover.
    const auto covered = [&](std::size_t half, std::int64_t y) -> std::uint64_t {
        const auto x = origin_x + static_cast<std::int64_t>(half) * 64;
        if (x >= masks.region.x && y >= masks.region.y && x - masks.region.x <= masks.region.width - 64 && y - masks.region.y < masks.region.height)
            return kernels.covered(masks.body_ids.data() + static_cast<std::size_t>(y - masks.region.y) * static_cast<std::size_t>(masks.region.width) +
                                   static_cast<std::size_t>(x - masks.region.x));
        std::uint64_t bits = 0;
        for (std::int32_t k = 0; k < 64; ++k) bits |= static_cast<std::uint64_t>(obstacle_at(x + k, y) != 0U) << k;
        return bits;
    };
    std::array<Row, 2> next{};
    std::array<std::int32_t, 2> next_row{-1, -1};
    for (std::int32_t ly = 0; ly < size; ++ly) {
        const auto y = origin_y + ly;
        bool open = false; // the last run reaches this half
        for (std::size_t half = 0; half < 2U; ++half) {
            const auto row = next_row[half] == ly ? next[half] : read(*scan.chunk, half, ly);
            auto rests = row.water;
            if (rests != 0U && ly + 1 == size && below == nullptr) rests = 0U;
            if (rests != 0U) {
                const auto under = ly + 1 < size ? read(*scan.chunk, half, ly + 1) : read(*below, half, 0);
                if (ly + 1 < size) { next[half] = under; next_row[half] = ly + 1; }
                // What is falling presses on nothing, so it neither feeds nor fills.
                if (const auto gaps = rests & under.empty; gaps != 0U) rests &= ~(gaps & ~(under.bodies ? covered(half, y + 1) : 0U));
                if (rests != 0U && row.bodies) rests &= ~covered(half, y);
            }
            const auto first_x = origin_x + static_cast<std::int64_t>(half) * 64;
            if (open && (rests & 1U) != 0U) {
                const auto count = std::countr_one(rests);
                scan.runs.back().x1 += count;
                open = count == 64;
                rests = open ? 0U : rests & (rests + 1U);
            } else open = false;
            while (rests != 0U) {
                const auto start = std::countr_zero(rests);
                const auto count = std::countr_one(rests >> start);
                scan.runs.push_back({y, first_x + start, first_x + start + count - 1, 0U, Material::Water});
                open = start + count == 64;
                rests &= rests + (std::uint64_t{1} << start);
            }
        }
    }
}

// Hints only: nothing is read, and a cell that is not there is left out.
inline void World::fetch_cell(std::int64_t x, std::int64_t y) const noexcept {
    const auto at = address(x, y);
    if (const auto* chunk = find_chunk(at.chunk); chunk != nullptr) CYBERSAND_PREFETCH(chunk->cells.data() + at.index);
}

inline void World::fetch_head_end(const HeadEnd& end) const noexcept {
    const auto at = address(end.x, end.y);
    const auto* chunk = find_chunk(at.chunk);
    if (chunk == nullptr) return;
    CYBERSAND_PREFETCH(chunk->cells.data() + at.index);
    if (chunk->temperatures != nullptr) CYBERSAND_PREFETCH(chunk->temperatures->data() + at.index);
    if (chunk->granular_arrivals) CYBERSAND_PREFETCH(chunk->granular_arrivals->data() + at.index);
    if (chunk->wave == nullptr) return;
    CYBERSAND_PREFETCH(chunk->wave->flux.data() + at.index);
    CYBERSAND_PREFETCH(chunk->wave->weight.data() + at.index);
    CYBERSAND_PREFETCH(chunk->wave->meta.data() + at.index);
}

// Within one liquid the parcels are interchangeable, so what flows through a body
// need not be moved through it: a cell off its highest surface goes straight to its
// lowest opening. Bodies are found afresh each tick, from runs of cells joined row
// to row, and only while some part of one is awake.
void World::advance_head_flow() {
    if (!simulation_region_) return;
    bool present = false;
    for (std::size_t m = 1; m < head_flow_.size(); ++m) present = present || (head_flow_[m] != 0U && quantity_.material_cells[m] != 0U);
    if (!present) return;
    head_water_rows_ = plain_rows_kept_;
    for (std::size_t m = 1; m < head_flow_.size(); ++m)
        head_water_rows_ = head_water_rows_ && (m == static_cast<std::size_t>(Material::Water) || head_flow_[m] == 0U || quantity_.material_cells[m] == 0U);
    const auto area = *simulation_region_;
    const auto size = static_cast<std::int64_t>(config_.chunk_size);
    // Nothing was written in a chunk that sleeps, so what it held last tick it still holds.
    const bool kept = head_scan_tick_ + 1U == tick_index_;
    head_scan_tick_ = tick_index_;
    std::size_t used = 0;
    for (auto cy = floor_div(area.y, size); cy <= floor_div(area.y + area.height - 1, size); ++cy)
        for (auto cx = floor_div(area.x, size); cx <= floor_div(area.x + area.width - 1, size); ++cx) {
            const auto* chunk = find_chunk({cx, cy});
            if (chunk == nullptr || chunk->non_empty_cell_count == 0U) continue;
            if (used == head_scans_.size()) head_scans_.emplace_back();
            auto& scan = head_scans_[used++];
            const auto still = [](const Chunk* c) { return c == nullptr || (!c->active && !c->changed_this_tick); };
            // Its lowest row rests on the chunk below; pieces that come or go wake what they cover.
            scan.current = kept && scan.chunk == chunk && scan.coord == ChunkCoord{cx, cy} && still(chunk) && still(find_chunk({cx, cy + 1}));
            scan.chunk = chunk;
            scan.coord = {cx, cy};
        }
    struct Batch { const World* world; HeadScan* scans; } batch{this, head_scans_.data()};
    if (parallel_ != nullptr && parallel_->pool != nullptr && used >= config_.parallel_job_threshold)
        parallel_->pool->dispatch(used, &batch, [](void* ptr, std::size_t i) noexcept { auto& b = *static_cast<Batch*>(ptr); b.world->scan_head_runs(b.scans[i]); });
    else for (std::size_t i = 0; i < used; ++i) scan_head_runs(head_scans_[i]);
    bool awake = false;
    for (std::size_t i = 0; i < used; ++i) awake = awake || (head_scans_[i].awake && !head_scans_[i].runs.empty());
    if (!awake) return;

    // Row by row across the chunks, joined where one chunk's run goes on in the next.
    auto& runs = head_runs_;
    runs.clear();
    const auto root = [&](std::uint32_t i) { while (runs[i].parent != i) { runs[i].parent = runs[runs[i].parent].parent; i = runs[i].parent; } return i; };
    std::size_t previous = 0, current = 0; // First runs of the row above and of this one.
    std::vector<std::size_t>& at = head_cursor_;
    for (std::size_t first = 0; first < used;) {
        auto last = first;
        while (last < used && head_scans_[last].coord.y == head_scans_[first].coord.y) ++last;
        at.assign(last - first, 0U);
        for (std::int64_t y = head_scans_[first].coord.y * size; y < (head_scans_[first].coord.y + 1) * size; ++y) {
            previous = current; current = runs.size();
            for (std::size_t s = first; s < last; ++s)
                for (auto& next = at[s - first]; next < head_scans_[s].runs.size() && head_scans_[s].runs[next].y == y; ++next) {
                    const auto& run = head_scans_[s].runs[next];
                    if (runs.size() > current && runs.back().x1 + 1 == run.x0 && runs.back().material == run.material) runs.back().x1 = run.x1;
                    else { runs.push_back(run); runs.back().parent = static_cast<std::uint32_t>(runs.size() - 1U); }
                }
            for (std::size_t a = previous, b = current; a < current && b < runs.size();) {
                if (runs[a].y + 1 == y && runs[a].material == runs[b].material && runs[a].x0 <= runs[b].x1 && runs[b].x0 <= runs[a].x1) {
                    const auto p = root(static_cast<std::uint32_t>(a)), q = root(static_cast<std::uint32_t>(b));
                    runs[std::max(p, q)].parent = std::min(p, q);
                }
                runs[a].x1 < runs[b].x1 ? ++a : ++b;
            }
        }
        first = last;
    }

    const auto inside = [&](std::int64_t x, std::int64_t y) { return x >= area.x && y >= area.y && x < area.x + area.width && y < area.y + area.height; };
    head_sources_.clear(); head_outlets_.clear();
    // Resting runs already certify the cells they cover are nonempty. Follow
    // the row above once, still reading gaps (walls, falling liquid or air)
    // in exactly the original order. No flow move occurs until after sorting.
    std::size_t above = 0;
    for (std::uint32_t i = 0; i < runs.size(); ++i) {
        const auto& run = runs[i];
        const auto body = root(i);
        // These cells lie all over the World: ask for them a few runs ahead.
        if (i + 8U < runs.size()) {
            const auto& later = runs[i + 8U];
            fetch_cell(later.x0, later.y - 1);
            fetch_cell(later.x0 - 1, later.y);
            fetch_cell(later.x1 + 1, later.y);
        }
        for (auto x = run.x0; x <= run.x1;) {
            while (above < i && (runs[above].y < run.y - 1 ||
                   (runs[above].y == run.y - 1 && runs[above].x1 < x))) ++above;
            if (above < i && runs[above].y == run.y - 1 && runs[above].x0 <= x) {
                x = runs[above].x1 + 1;
                continue;
            }
            const auto last = above < i && runs[above].y == run.y - 1 ? std::min(run.x1, runs[above].x0 - 1) : run.x1;
            for (; x <= last; ++x) if (inside(x, run.y - 1) && get(x, run.y - 1) == Material::Empty) {
                head_sources_.push_back({body, run.y, x});
                head_outlets_.push_back({body, run.y - 1, x});
            }
        }
        for (const auto x : {run.x0 - 1, run.x1 + 1}) if (inside(x, run.y) && get(x, run.y) == Material::Empty) head_outlets_.push_back({body, run.y, x});
    }
    // By body, sources from the top and outlets from the bottom, each row from the left.
    // Counting keeps the order within a key, and sources were found in theirs.
    const auto order = [&](std::vector<HeadEnd>& ends, std::size_t keys, const auto& key) {
        head_counts_.assign(keys + 1U, 0U);
        for (const auto& end : ends) ++head_counts_[key(end) + 1U];
        for (std::size_t k = 1; k <= keys; ++k) head_counts_[k] += head_counts_[k - 1U];
        head_sorted_.resize(ends.size());
        for (const auto& end : ends) head_sorted_[head_counts_[key(end)]++] = end;
        ends.swap(head_sorted_);
    };
    std::int64_t x0 = 0, x1 = -1, y0 = 0, y1 = -1; // what the outlets span
    if (!head_outlets_.empty()) { x0 = x1 = head_outlets_[0].x; y0 = y1 = head_outlets_[0].y; }
    for (const auto& end : head_outlets_) {
        x0 = std::min(x0, end.x); x1 = std::max(x1, end.x);
        y0 = std::min(y0, end.y); y1 = std::max(y1, end.y);
    }
    constexpr std::int64_t kCounted = 1 << 16; // a World may be sparse and far wider than what it holds
    if (x1 - x0 < kCounted && y1 - y0 < kCounted) {
        order(head_outlets_, static_cast<std::size_t>(x1 - x0 + 1), [&](const HeadEnd& end) { return static_cast<std::size_t>(end.x - x0); });
        order(head_outlets_, static_cast<std::size_t>(y1 - y0 + 1), [&](const HeadEnd& end) { return static_cast<std::size_t>(y1 - end.y); });
        order(head_outlets_, runs.size(), [](const HeadEnd& end) { return static_cast<std::size_t>(end.body); });
    } else std::sort(head_outlets_.begin(), head_outlets_.end(), [](const auto& a, const auto& b) { return a.body != b.body ? a.body < b.body : a.y != b.y ? a.y > b.y : a.x < b.x; });
    order(head_sources_, runs.size(), [](const HeadEnd& end) { return static_cast<std::size_t>(end.body); });
    std::size_t s = 0;
    for (std::size_t o = 0; o < head_outlets_.size(); ++o) {
        const auto& to = head_outlets_[o];
        while (s < head_sources_.size() && head_sources_[s].body < to.body) ++s;
        if (s == head_sources_.size()) break;
        const auto& from = head_sources_[s];
        const auto drop = to.y - from.y;
        if (from.body != to.body) continue;
        if (drop < 2) { // and so for every outlet above this one
            while (o + 1U < head_outlets_.size() && head_outlets_[o + 1U].body == to.body) ++o;
            continue;
        }
        // What the next moves touch is scattered as well.
        if (o + 6U < head_outlets_.size()) fetch_head_end(head_outlets_[o + 6U]);
        if (s + 4U < head_sources_.size()) fetch_head_end(head_sources_[s + 4U]);
        const auto material = runs[from.body].material;
        keep_cell_active(from.x, from.y, nullptr);
        // As from a hole in a tank, the speed goes with the root of the drop.
        auto mixed = static_cast<std::uint64_t>(to.x) * 0x9e3779b97f4a7c15ULL ^ (tick_index_ + static_cast<std::uint64_t>(to.y) * 977U) * 0xbf58476d1ce4e5b9ULL;
        mixed ^= mixed >> 29U; mixed *= 0x94d049bb133111ebULL; mixed ^= mixed >> 32U;
        const auto speed = static_cast<std::uint64_t>(head_flow_[static_cast<std::size_t>(material)]);
        if (speed * speed * static_cast<std::uint64_t>(drop) < (mixed % 64U) * (mixed % 64U)) continue;
        if (stored_material(from.x, from.y) != material || get(to.x, to.y) != Material::Empty) { ++s; continue; }
        move_cell(from.x, from.y, to.x, to.y, false, nullptr);
        ++head_moves_;
        ++s;
    }
}

bool World::holds_growth(const Chunk& chunk, std::int32_t y, std::int32_t first_x, std::int32_t last_x) const noexcept {
    const auto& soft = soft_growth();
    const auto* row = chunk.cells.data() + static_cast<std::size_t>(y) * static_cast<std::size_t>(config_.chunk_size);
    std::uint8_t any = 0;
    for (auto x = first_x; x <= last_x; ++x) any |= soft[static_cast<std::uint16_t>(row[x].material_value())];
    return any != 0U;
}

bool World::set_growth_fall(std::uint32_t every_ticks) {
    if (tick_in_progress_) return false;
    for (auto& [at, chunk] : chunks_) chunk->may_have_growth = true;
    growth_marked_.clear(); growth_seen_.clear();
    growth_pace_ = every_ticks;
    falling_growth_.clear();
    return true;
}

bool World::set_growth_anchor(RectI64 region, std::span<const std::uint8_t> cells) {
    if (tick_in_progress_) return false;
    if (cells.empty()) { growth_anchor_.clear(); growth_anchor_region_ = {}; return true; }
    if (region.width <= 0 || region.height <= 0 || region.width > 16384 || region.height > 16384 ||
        cells.size() != static_cast<std::size_t>(region.width) * static_cast<std::size_t>(region.height)) return false;
    growth_anchor_.assign(cells.begin(), cells.end());
    growth_anchor_region_ = region;
    return true;
}

// Soft growth holds on to walls, floors and soil, to whatever it lies on and to the
// anchor layer behind it, never to air. Every so many ticks each patch is followed
// from cell to cell, and one that has lost every hold lets go. Until the next look
// its cells fall together, so it keeps its shape until it lands. growth_seen_ then
// holds 1 for what falls and 2 for what is held.
void World::drop_growth() {
    const auto& soft = soft_growth();
    const bool look = tick_index_ % growth_pace_ == 0;
    if (!look && falling_growth_.empty()) return;
    std::uint64_t population = 0;
    for (std::size_t m = 1; m < kMaterialDefinitions.size(); ++m) if (soft[m]) population += quantity_.material_cells[m];
    if (population == 0 || !simulation_region_) { falling_growth_.clear(); return; }
    const auto area = *simulation_region_;
    const auto width = area.width;
    if (look) {
        falling_growth_.clear();
        if (growth_seen_.size() != static_cast<std::size_t>(width) * static_cast<std::size_t>(area.height))
            growth_seen_.assign(static_cast<std::size_t>(width) * static_cast<std::size_t>(area.height), 0U);
        else for (const auto at : growth_marked_) growth_seen_[at] = 0U;
        growth_marked_.clear();
        // Only chunks that may hold growth are read; most of a World never does.
        for (auto& [at, chunk] : chunks_) {
            const auto x0 = at.x * config_.chunk_size, y0 = at.y * config_.chunk_size;
            if (x0 + config_.chunk_size <= area.x || y0 + config_.chunk_size <= area.y || x0 >= area.x + width || y0 >= area.y + area.height) continue;
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN)
            for (std::int32_t y = 0; y < config_.chunk_size && !chunk->may_have_growth; ++y)
                if (holds_growth(*chunk, y, 0, config_.chunk_size - 1)) throw std::logic_error("growth in a chunk marked barren");
#endif
            if (!chunk->may_have_growth) continue;
            bool any = false;
            for (std::int32_t y = 0; y < config_.chunk_size; ++y) {
                if (!holds_growth(*chunk, y, 0, config_.chunk_size - 1)) continue;
                any = true;
                if (y0 + y < area.y || y0 + y >= area.y + area.height) continue;
                const auto* row = chunk->cells.data() + static_cast<std::size_t>(y) * static_cast<std::size_t>(config_.chunk_size);
                for (std::int32_t x = 0; x < config_.chunk_size; ++x)
                    if (soft[static_cast<std::uint16_t>(row[x].material_value())] != 0U && x0 + x >= area.x && x0 + x < area.x + width)
                        growth_marked_.push_back(static_cast<std::uint32_t>((y0 + y - area.y) * width + x0 + x - area.x));
            }
            chunk->may_have_growth = any;
        }
        const auto found_growth = growth_marked_.size();
        const auto anchored = [&](std::int64_t x, std::int64_t y) {
            const auto ax = area.x + x - growth_anchor_region_.x, ay = area.y + y - growth_anchor_region_.y;
            return !growth_anchor_.empty() && ax >= 0 && ay >= 0 && ax < growth_anchor_region_.width && ay < growth_anchor_region_.height &&
                growth_anchor_[static_cast<std::size_t>(ay * growth_anchor_region_.width + ax)] != 0;
        };
        for (std::size_t listed = 0; listed < found_growth; ++listed) {
            const auto start = growth_marked_[listed];
            if (growth_seen_[start]) continue;
            const auto first = falling_growth_.size();
            falling_growth_.push_back(start);
            growth_seen_[start] = 1;
            bool held = false;
            for (auto next = first; next < falling_growth_.size(); ++next) {
                const auto at = falling_growth_[next];
                const auto x = static_cast<std::int64_t>(at) % width, y = static_cast<std::int64_t>(at) / width;
                held = held || anchored(x, y);
                for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx) {
                    const auto nx = x + dx, ny = y + dy;
                    if (nx < 0 || ny < 0 || nx >= width || ny >= area.height) { held = true; continue; }
                    const auto beside = static_cast<std::uint32_t>(ny * width + nx);
                    const auto material = static_cast<std::uint16_t>(stored_material(area.x + nx, area.y + ny));
                    if (soft[material]) {
                        if (!growth_seen_[beside]) { growth_seen_[beside] = 1; falling_growth_.push_back(beside); }
                    } else if (!held) {
                        const auto state = kMaterialDefinitions[material].state;
                        held = material == 0 ? transient_obstacle_at(area.x + nx, area.y + ny) != 0 :
                            MaterialRules::is_hard_surface(static_cast<Material>(material)) ||
                            (dy == 1 && (state == MaterialState::Solid || state == MaterialState::Powder || state == MaterialState::Liquid));
                    }
                }
            }
            if (held) {
                for (auto next = first; next < falling_growth_.size(); ++next) growth_seen_[falling_growth_[next]] = 2;
                falling_growth_.resize(first);
            }
        }
    }
    // It goes on growing as it falls. What it has just put out goes with it, or it
    // would leave a stem standing in the air all the way down.
    for (std::size_t next = 0; next < falling_growth_.size(); ++next) {
        const auto at = falling_growth_[next];
        const auto x = static_cast<std::int64_t>(at) % width, y = static_cast<std::int64_t>(at) / width;
        for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx) {
            const auto nx = x + dx, ny = y + dy;
            if (nx < 0 || ny < 0 || nx >= width || ny >= area.height) continue;
            const auto beside = static_cast<std::uint32_t>(ny * width + nx);
            if (growth_seen_[beside] || !soft[static_cast<std::uint16_t>(stored_material(area.x + nx, area.y + ny))]) continue;
            growth_seen_[beside] = 1;
            falling_growth_.push_back(beside); growth_marked_.push_back(beside);
        }
    }
    // The lowest first, so that a patch moves as one.
    std::sort(falling_growth_.begin(), falling_growth_.end(), std::greater<>{});
    constexpr int kGrowthFall = 4;
    for (int step = 0; step < kGrowthFall; ++step) for (auto& at : falling_growth_) {
        const auto x = area.x + static_cast<std::int64_t>(at) % width, y = area.y + static_cast<std::int64_t>(at) / width;
        if (y + 1 >= area.y + area.height || !soft[static_cast<std::uint16_t>(stored_material(x, y))] || get(x, y + 1) != Material::Empty) continue;
        move_cell(x, y, x, y + 1, false, nullptr);
        growth_seen_[at] = 0;
        at += static_cast<std::uint32_t>(width);
        growth_seen_[at] = 1; growth_marked_.push_back(at);
    }
}

void World::finish_tick(TickStats& stats) {
    // The existing finish timer begins after these services.
    using Clock = std::chrono::steady_clock;
    auto since = Clock::now();
    const auto interval = [&] {
        const auto next = Clock::now();
        const auto ns = std::chrono::duration_cast<std::chrono::nanoseconds>(next - since).count();
        since = next;
        return static_cast<std::uint64_t>(ns);
    };
    if (swift_enabled_) advance_swift();
    swift_ns_ = swift_enabled_ ? interval() : 0;
    if (head_flow_enabled_) advance_head_flow();
    head_flow_ns_ = head_flow_enabled_ ? interval() : 0;
    if (growth_pace_ != 0) drop_growth();
    growth_ns_ = growth_pace_ != 0 ? interval() : 0;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // Serial requests alone need this cold-header walk. In particular, ordinary
    // and phased dormant Worlds do not read every chunk's optional cache tail.
    if (botanical_serial_cache_requested_) {
        const bool packed = detail::BotanicalNoopCache::packed_geometry(
            config_.chunk_size, config_.scheduling_core_size, config_.worker_threads);
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            if (chunk->botanical_cache_requested) (void)chunk->prepare_botanical_cache(packed);
        }
        botanical_serial_cache_requested_ = false;
    }
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    stats.botanical_cache_hits += botanical_serial_cache_hits_;
    stats.botanical_cache_certifications += botanical_serial_cache_certifications_;
    stats.botanical_cache_invalidated_slots = botanical_cache_invalidated_slots_;
#endif
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    NativePhaseTimer finish_timer(stats.native_work.finish_ns);
    stats.native_work.metadata_chunks += chunks_.size();
#endif
    refresh_resident_order();
    for (auto& [coord, chunk] : resident_order_) {
#if defined(CYBERSAND_VERIFY_ACTIVITY_SUMMARIES)
        if (!chunk->active)
            for (const auto& block : chunk->activity_blocks)
                if (block.active) std::terminate();
#endif
        if (!chunk->active) {
            // Native's inactive fast path is valid even with a future deadline.
            // That lower-bound summary is not the stronger material certificate.
            // Only establish the latter after a complete inactive metadata check.
            if (chunk->changed_this_tick || chunk->earliest_interaction_tick != 0) {
                chunk->resting_metadata_certified = false;
            } else if (!chunk->resting_metadata_certified) {
                chunk->resting_metadata_certified =
                    std::all_of(chunk->activity_blocks.begin(), chunk->activity_blocks.end(),
                        [](const Chunk::ActivityBlock& block) {
                            return !block.active && !block.changed_this_tick && block.next_interaction_tick == 0;
                        });
            }
            chunk->quiet_ticks = config_.sleep_after_quiet_ticks;
#if defined(CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE)
            if (chunk->resting_metadata_certified) {
                for (const auto& block : chunk->activity_blocks)
                    if (block.active || block.changed_this_tick || block.next_interaction_tick != 0)
                        std::terminate();
                if (chunk->quiet_ticks != config_.sleep_after_quiet_ticks) std::terminate();
            }
#endif
            if (chunk->dirty) ++stats.dirty_chunks;
            continue;
        }
        bool any_active_block = false;
        for (std::size_t index = 0; index < chunk->activity_blocks.size(); ++index) {
            auto& block = chunk->activity_blocks[index];
            if (!block.active) continue;
            // Quiet time belongs to simulated work. For custom single-worker
            // geometry, retain a straddling block until all its cores are eligible.
            const auto bounds = block_core_range(coord, index);
            const bool age = config_.backend == SimulationBackend::SerialInPlace ||
                             clip_activity_block(bounds) == bounds;
            if (block.changed_this_tick) {
                block.quiet_ticks = 0;
            } else if (age && ++block.quiet_ticks >= config_.sleep_after_quiet_ticks) {
                record_physics(PhysicsEvent::BlockSleep, Material::Empty, Material::Empty, 0, 0, nullptr);
                block.active = false;
                if (settled_discovery_ != nullptr) {
                    const auto parent = discovery_parent_key(coord, index);
                    (void)settled_discovery_->witness_activity(parent, false);
                    observe_discovery_activity_parent(coord, index);
                }
            }
            any_active_block = any_active_block || block.active;
            if (block.active) ++stats.active_blocks_after;
        }
        chunk->active = any_active_block;
        chunk->quiet_ticks = any_active_block ? 0 : config_.sleep_after_quiet_ticks;
        chunk->resting_metadata_certified = !any_active_block &&
            chunk->earliest_interaction_tick == 0 &&
            std::all_of(chunk->activity_blocks.begin(), chunk->activity_blocks.end(),
                [](const Chunk::ActivityBlock& block) {
                    return !block.active && !block.changed_this_tick && block.next_interaction_tick == 0;
                });
        if (chunk->active) ++stats.active_chunks_after;
        if (chunk->dirty) ++stats.dirty_chunks;
    }
}

TickStats World::tick_serial() {
    TickStats stats{};
    begin_tick(stats);
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    const auto execute_started = NativeProfileClock::now();
#endif
    std::sort(active_chunk_scratch_.begin(), active_chunk_scratch_.end(),
              [this](const ChunkCoord& left, const ChunkCoord& right) {
        if (left.y != right.y) return left.y > right.y;
        return (tick_index_ & 1ULL) == 0 ? left.x < right.x : left.x > right.x;
    });

    for (const auto coord : active_chunk_scratch_) {
        auto* chunk = find_chunk(coord);
        if (chunk == nullptr || !chunk->active) continue;

        for (std::int32_t local_y = config_.chunk_size - 1; local_y >= 0; --local_y) {
            const bool left_to_right = ((static_cast<std::uint64_t>(local_y) + tick_index_) & 1ULL) == 0;
            for (std::int32_t step = 0; step < config_.chunk_size; ++step) {
                const auto local_x = left_to_right ? step : config_.chunk_size - 1 - step;
                const auto index = static_cast<std::size_t>(local_y) * static_cast<std::size_t>(config_.chunk_size) +
                                   static_cast<std::size_t>(local_x);
                const auto& cell = chunk->cells[index];
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                ++stats.native_work.scanned_cells;
#endif
                if (cell.epoch_value() == update_epoch_ ||
                    !rule_is_active(cell.material_value(), cell.state_a_value(), cell.state_b_value())) {
                    continue;
                }
                ++stats.visited_cells;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                stats.native_work.botanical_visits += megaflora::is_flora(cell.material_value());
#endif
                const auto world_x = coord.x * config_.chunk_size + local_x;
                const auto world_y = coord.y * config_.chunk_size + local_y;
                if (update_cell(world_x, world_y)) {
                    ++stats.moved_cells;
                }
            }
        }
    }

#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    stats.native_work.execute_ns = native_profile_elapsed(execute_started);
    stats.native_work.job_sum_ns = stats.native_work.execute_ns;
    stats.native_work.job_max_ns = stats.native_work.execute_ns;
#endif
    finish_tick(stats);
    return stats;
}

void World::gather_active_cores() {
    active_core_scratch_.clear();
    for (const auto chunk_coord : active_chunk_scratch_) {
        const auto* chunk = find_chunk(chunk_coord);
        if (chunk == nullptr) continue;
        // Several activity blocks share one core. Entries recorded for this
        // chunk are checked first, so the capacity bounds distinct cores (as
        // named) rather than active blocks; the final sort/unique below still
        // removes any duplicate across chunks. The resulting set is unchanged.
        const auto chunk_first_core = active_core_scratch_.size();
        const auto chunk_origin_x = chunk_coord.x * config_.chunk_size;
        const auto chunk_origin_y = chunk_coord.y * config_.chunk_size;
        for (std::int32_t block_y = 0; block_y < chunk->activity_blocks_per_axis; ++block_y) {
            for (std::int32_t block_x = 0; block_x < chunk->activity_blocks_per_axis; ++block_x) {
                const auto block_index =
                    static_cast<std::size_t>(block_y) *
                        static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
                    static_cast<std::size_t>(block_x);
                if (!chunk->activity_blocks[block_index].active) continue;

                const auto local_minimum_x = block_x * config_.activity_block_size;
                const auto local_minimum_y = block_y * config_.activity_block_size;
                const auto local_maximum_x =
                    std::min(local_minimum_x + config_.activity_block_size, config_.chunk_size) - 1;
                const auto local_maximum_y =
                    std::min(local_minimum_y + config_.activity_block_size, config_.chunk_size) - 1;
                const auto minimum_core = scheduler_geometry_.core_for_cell(
                    chunk_origin_x + local_minimum_x, chunk_origin_y + local_minimum_y);
                const auto maximum_core = scheduler_geometry_.core_for_cell(
                    chunk_origin_x + local_maximum_x, chunk_origin_y + local_maximum_y);

                for (auto core_y = minimum_core.y; core_y <= maximum_core.y; ++core_y) {
                    for (auto core_x = minimum_core.x; core_x <= maximum_core.x; ++core_x) {
                        const SchedulingCoreCoord core{core_x, core_y};
                        if (!selected_core(core)) continue;
                        if (std::find(active_core_scratch_.begin() +
                                          static_cast<std::ptrdiff_t>(chunk_first_core),
                                      active_core_scratch_.end(), core) != active_core_scratch_.end())
                            continue;
                        if (active_core_scratch_.size() >= config_.active_core_capacity) {
                            throw std::runtime_error("active scheduling-core capacity exhausted");
                        }
                        active_core_scratch_.push_back(core);
                    }
                }
            }
        }
    }
    std::sort(active_core_scratch_.begin(), active_core_scratch_.end());
    active_core_scratch_.erase(
        std::unique(active_core_scratch_.begin(), active_core_scratch_.end()),
        active_core_scratch_.end());
}

void World::renew_rest_tables() noexcept {
    rest_slot_.fill(0U);
    // Whoever counts events wants every visit.
    if (physics_totals_ != nullptr && physics_counting_) return;
    std::size_t used = 0;
    for (std::size_t m = 1; m < kMaterialDefinitions.size() && used < kRestTables; ++m) {
        if (quantity_.material_cells[m] == 0U) continue;
        const auto material = static_cast<Material>(m);
        if (behaviour_profile_count_ != 0U && behaviour_slots_[m] != kNoBehaviour) continue;
        const bool steady = !config_.transport_policy.configured || config_.transport_policy.cadence_for(static_cast<std::uint16_t>(m)) == 1U;
        constexpr std::uint8_t kQuiet = 1, kHolds = 2, kLids = 4, kThere = 8;
        std::uint8_t above = kQuiet, side = kQuiet, below = kQuiet | kHolds;
        std::int16_t state_b = -1;
        switch (kMaterialKernels[m]) {
            case RuleKernel::Coal: state_b = 0; [[fallthrough]];
            case RuleKernel::Sand: case RuleKernel::Stone: case RuleKernel::Dust: case RuleKernel::Gunpowder: break;
            case RuleKernel::Expansion:
                if (is_building_envelope(material)) {
                    below = kQuiet;
                } else if (material != Material::Cullet) continue;
                break;
            case RuleKernel::ArtisticMatter: if (material != Material::CrystalSolution) continue; [[fallthrough]];
            case RuleKernel::YieldingLiquid:
                if (!steady || inertial_family(material)) continue;
                side = kQuiet | kThere; break;
            case RuleKernel::RenaissanceExotic:
                if (material != Material::FuelGas) continue;
                above = kQuiet | kLids; side = kQuiet | kThere; below = kQuiet; break;
            case RuleKernel::Water: // The cell law, and not the bulk ones: its mass is looked at in at_rest.
                if (!steady || wave_ != nullptr || pressure_ != nullptr || pressure_bulk_ != nullptr || water_cellular_yield_ ||
                    whole_cell_water_enabled() || inertial_family(material)) continue;
                state_b = 0; side = kQuiet | kThere; break;
            default: continue;
        }
        if (pressure_ != nullptr && MaterialRules::descriptor(material).state == MaterialState::Liquid) continue; // It counts them.
        if (sand_wetting_enabled_ && absorbs_anything(material)) continue;
        auto& table = rest_tables_[used];
        table.above = above; table.side = side; table.below = below; table.state_b = state_b;
        for (std::size_t n = 0; n < table.beside.size(); ++n) {
            const auto other = static_cast<Material>(n);
            const bool empty = other == Material::Empty;
            const bool quiet = !is_hot(other) && other != Material::MoltenGlass && other != Material::Hearthstone &&
                other != Material::QuartzCrystal && !(material == Material::Brine && other == Material::BrineSeal) &&
                // workshop_heat also sees burning fuel. Leave its state read
                // and any thermal deadline to the ordinary kernel.
                !(is_building_envelope(material) && is_combustible(other)) &&
                !may_pair_react(material, other);
            table.beside[n] = static_cast<std::uint8_t>((quiet ? kQuiet : 0U) | (empty ? 0U : kThere) |
                (!empty && !material_audition_can_density_exchange(material, other, 1) ? kHolds : 0U) |
                (!empty && !material_audition_can_density_exchange(material, other, -1) ? kLids : 0U));
        }
        rest_slot_[m] = static_cast<std::uint8_t>(++used);
    }
}

// Whether a visit to this cell would find nothing to do, read from the rules themselves:
// nothing around it is hot or reacts with it, nothing it could move into gives way, and no
// body touches it. Cells on the edge of their chunk take the ordinary way.
bool World::at_rest(const RestTable& table, const Chunk& chunk, std::int32_t local_x, std::int32_t local_y,
        std::int64_t world_x, std::int64_t world_y) const noexcept {
    const auto size = config_.chunk_size;
    if (local_x == 0 || local_y == 0 || local_x + 1 == size || local_y + 1 == size) return false;
    const auto* const cell = chunk.cells.data() + static_cast<std::size_t>(local_y) * static_cast<std::size_t>(size) + local_x;
    if (table.state_b >= 0 && cell->state_b_value() != table.state_b) return false;
    if (cell->state_a_value() != 0U && is_building_envelope(cell->material_value())) return false;
    const auto beside = [&table](const auto& other) noexcept { return table.beside[static_cast<std::uint16_t>(other.material_value())]; };
    const auto below = static_cast<std::uint8_t>(beside(cell[size - 1]) & beside(cell[size]) & beside(cell[size + 1]));
    const auto above = static_cast<std::uint8_t>(beside(cell[-size - 1]) & beside(cell[-size]) & beside(cell[-size + 1]));
    const auto side = static_cast<std::uint8_t>(beside(cell[-1]) & beside(cell[1]));
    if ((below & table.below) != table.below || (above & table.above) != table.above || (side & table.side) != table.side) return false;
    if (cell->material_value() == Material::Water) {
        const auto full = config_.water_experiment_policy.maximum();
        for (std::int32_t dx = -1; dx <= 1; ++dx)
            if (cell[size + dx].material_value() == Material::Water && cell[size + dx].state_a_value() < full) return false;
        const auto level = static_cast<std::uint32_t>(cell->state_a_value());
        const auto tolerance = static_cast<std::uint32_t>(config_.water_experiment_policy.tolerance());
        for (const std::int32_t dx : {-1, 1})
            if (cell[dx].material_value() == Material::Water && level > cell[dx].state_a_value() + tolerance) return false;
    }
    const auto& mask = *transient_obstacles_;
    if (mask.region.width <= 0 || mask.region.height <= 0) return true;
    // Unsigned, as in obstacle_at: a cell left of or above the mask comes out beyond its size.
    const auto x = static_cast<std::uint64_t>(world_x) - static_cast<std::uint64_t>(mask.region.x) - 1U;
    const auto y = static_cast<std::uint64_t>(world_y) - static_cast<std::uint64_t>(mask.region.y) - 1U;
    const auto width = static_cast<std::uint64_t>(mask.region.width);
    if (width > 2U && mask.region.height > 2 && x < width - 2U && y < static_cast<std::uint64_t>(mask.region.height) - 2U &&
        (y + 3U) * width <= mask.body_ids.size()) {
        const auto* const id = mask.body_ids.data() + (y + 1U) * width + x + 1U;
        const auto wide = static_cast<std::ptrdiff_t>(mask.region.width);
        return (id[-wide - 1] | id[-wide] | id[-wide + 1] | id[-1] | id[0] | id[1] | id[wide - 1] | id[wide] | id[wide + 1]) == 0;
    }
    for (std::int64_t dy = -1; dy <= 1; ++dy) for (std::int64_t dx = -1; dx <= 1; ++dx)
        if (obstacle_at(world_x + dx, world_y + dy) != 0U) return false;
    return true;
}

void World::scan_rect(CellRect rect, TickStats& stats, JobEffects* effects) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    NativePhaseTimer job_timer(stats.native_work.job_sum_ns);
#endif
    const auto end_x = rect.x + rect.width;
    const auto end_y = rect.y + rect.height;
    const auto first_address = address(rect.x, rect.y);
    const auto last_address = address(end_x - 1, end_y - 1);
    if (first_address.chunk == last_address.chunk) {
        auto* chunk = find_chunk(first_address.chunk);
        if (chunk == nullptr || !chunk->active) return;
        // One job owns the 64 rows of one half, so it owns this word. What it writes
        // itself is published at the barrier; until then its own rows are read again.
        auto* const plain = plain_rows_kept_ && effects != nullptr && rect.width == 64 && rect.height == 64 &&
                first_address.local_x % 64 == 0 && first_address.local_y % 64 == 0
            ? &chunk->wave->plain_rows[static_cast<std::size_t>(first_address.local_x / 64)][static_cast<std::size_t>(first_address.local_y / 64)] : nullptr;
        for (auto local_y = last_address.local_y + 1; local_y-- > first_address.local_y;) {
            const auto row_bit = std::uint64_t{1} << (local_y & 63);
#if !defined(CYBERSAND_WORLD_VERIFY_REST)
            if (plain != nullptr && (*plain & row_bit) != 0U && effects->chunk_count == 0U) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                stats.native_work.scanned_cells += static_cast<std::uint64_t>(rect.width);
#endif
                continue;
            }
#endif
            const auto world_y = first_address.chunk.y * config_.chunk_size + local_y;
            const bool left_to_right =
                ((static_cast<std::uint64_t>(world_y) + tick_index_) & 1ULL) == 0;
            // Only this job writes here, so a row that starts with nothing to run stays so.
            const auto* const row = chunk->cells.data() + static_cast<std::size_t>(local_y) * static_cast<std::size_t>(config_.chunk_size);
            std::uint8_t any = 0;
            for (auto x = first_address.local_x; x <= last_address.local_x; ++x) any |= may_run_[static_cast<std::uint16_t>(row[x].material_value())];
#if defined(CYBERSAND_WORLD_VERIFY_REST)
            if (plain != nullptr && (*plain & row_bit) != 0U && effects->chunk_count == 0U && any != 0U) std::terminate();
#endif
            if (plain != nullptr) *plain = any == 0U ? *plain | row_bit : *plain & ~row_bit;
            if (any == 0U) {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                stats.native_work.scanned_cells += static_cast<std::uint64_t>(rect.width);
#endif
                continue;
            }
            for (std::int32_t step = 0; step < static_cast<std::int32_t>(rect.width); ++step) {
                const auto local_x = left_to_right ? first_address.local_x + step
                                                  : last_address.local_x - step;
                const auto index =
                    static_cast<std::size_t>(local_y) * static_cast<std::size_t>(config_.chunk_size) +
                    static_cast<std::size_t>(local_x);
                const auto& cell = chunk->cells[index];
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                ++stats.native_work.scanned_cells;
#endif
                if (may_run_[static_cast<std::uint16_t>(cell.material_value())] == 0U || cell.epoch_value() == update_epoch_ ||
                    !rule_is_active(cell.material_value(), cell.state_a_value(), cell.state_b_value())) {
                    continue;
                }
                ++stats.visited_cells;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
                stats.native_work.botanical_visits += megaflora::is_flora(cell.material_value());
#endif
                const auto world_x = first_address.chunk.x * config_.chunk_size + local_x;
                if (const auto slot = rest_slot_[static_cast<std::uint16_t>(cell.material_value())]; slot != 0U &&
                    at_rest(rest_tables_[slot - 1U], *chunk, local_x, local_y, world_x, world_y)) {
#if defined(CYBERSAND_WORLD_VERIFY_REST)
                    std::array<Chunk::Cell, 9> before;
                    const auto look = [&](auto&& visit) {
                        for (std::size_t k = 0; k < 9; ++k) visit(k, chunk->cells[index + (k / 3 - 1) * static_cast<std::size_t>(config_.chunk_size) + k % 3 - 1]);
                    };
                    look([&](std::size_t k, const Chunk::Cell& at) { before[k] = at; });
                    bool same = !update_cell(world_x, world_y, effects);
                    look([&](std::size_t k, const Chunk::Cell& at) {
                        same = same && at.material_value() == before[k].material_value() && at.state_a_value() == before[k].state_a_value() &&
                            at.state_b_value() == before[k].state_b_value() && at.epoch_value() == before[k].epoch_value();
                    });
                    if (!same) std::terminate();
#endif
                    continue;
                }
                if (update_cell(world_x, world_y, effects)) ++stats.moved_cells;
            }
        }
        return;
    }

    for (auto world_y = end_y; world_y-- > rect.y;) {
        const bool left_to_right =
            ((static_cast<std::uint64_t>(world_y) + tick_index_) & 1ULL) == 0;
        for (std::int64_t step = 0; step < rect.width; ++step) {
            const auto world_x = left_to_right ? rect.x + step : end_x - 1 - step;
            const auto source = address(world_x, world_y);
            auto* chunk = find_chunk(source.chunk);
            if (chunk == nullptr || !chunk->active) continue;
            const auto& cell = chunk->cells[source.index];
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            ++stats.native_work.scanned_cells;
#endif
            if (cell.epoch_value() == update_epoch_ ||
                !rule_is_active(cell.material_value(), cell.state_a_value(), cell.state_b_value())) {
                continue;
            }
            ++stats.visited_cells;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            stats.native_work.botanical_visits += megaflora::is_flora(cell.material_value());
#endif
            if (update_cell(world_x, world_y, effects)) ++stats.moved_cells;
        }
    }
}

void World::prepare_write_domain(CellRect core_rect) {
    const auto core_minimum = address(core_rect.x, core_rect.y);
    const auto core_maximum =
        address(core_rect.x + (core_rect.width - 1), core_rect.y + (core_rect.height - 1));
    for (auto chunk_y = core_minimum.chunk.y; chunk_y <= core_maximum.chunk.y; ++chunk_y) {
        for (auto chunk_x = core_minimum.chunk.x; chunk_x <= core_maximum.chunk.x; ++chunk_x) {
            (void)ensure_chunk({chunk_x, chunk_y});
        }
    }

    const auto radius = static_cast<std::int64_t>(scheduler_geometry_.write_radius());
    const CellRect expanded{
        core_rect.x - radius,
        core_rect.y - radius,
        core_rect.width + radius * 2,
        core_rect.height + radius * 2,
    };
    const auto expanded_minimum = address(expanded.x, expanded.y);
    const auto expanded_maximum =
        address(expanded.x + (expanded.width - 1), expanded.y + (expanded.height - 1));
    for (auto chunk_y = expanded_minimum.chunk.y; chunk_y <= expanded_maximum.chunk.y; ++chunk_y) {
        for (auto chunk_x = expanded_minimum.chunk.x; chunk_x <= expanded_maximum.chunk.x; ++chunk_x) {
            const ChunkCoord candidate{chunk_x, chunk_y};
            if (find_chunk(candidate) != nullptr) continue;

            const CellRect candidate_rect{
                chunk_x * config_.chunk_size,
                chunk_y * config_.chunk_size,
                config_.chunk_size,
                config_.chunk_size,
            };
            const auto source_minimum_x =
                std::max(core_rect.x, candidate_rect.x - radius);
            const auto source_minimum_y =
                std::max(core_rect.y, candidate_rect.y - radius);
            const auto source_maximum_x =
                std::min(core_rect.x + core_rect.width,
                         candidate_rect.x + candidate_rect.width + radius);
            const auto source_maximum_y =
                std::min(core_rect.y + core_rect.height,
                         candidate_rect.y + candidate_rect.height + radius);

            bool needs_destination = false;
            for (auto y = source_minimum_y; y < source_maximum_y && !needs_destination; ++y) {
                for (auto x = source_minimum_x; x < source_maximum_x; ++x) {
                    const auto material = get(x, y);
                    if (rule_is_active(material, state_a(x, y), state_b(x, y))) {
                        needs_destination = true;
                        break;
                    }
                }
            }
            if (needs_destination) (void)ensure_chunk(candidate);
        }
    }

    bool temperature_field_required = false;
    for (auto chunk_y = core_minimum.chunk.y; chunk_y <= core_maximum.chunk.y; ++chunk_y) {
        for (auto chunk_x = core_minimum.chunk.x; chunk_x <= core_maximum.chunk.x; ++chunk_x) {
            const auto* chunk = find_chunk({chunk_x, chunk_y});
            temperature_field_required =
                temperature_field_required || (chunk != nullptr && chunk->temperatures != nullptr);
        }
    }
    // Oil can pull warm Water in from the row above this core. If that
    // row belongs to another chunk, prepare the cold destination on the
    // owner before its worker can exchange the pair.
    if (wave_ && !temperature_field_required && core_minimum.local_y == 0) {
        const auto water_y = core_rect.y - 1;
        for (auto cx = core_minimum.chunk.x; cx <= core_maximum.chunk.x; ++cx) {
            const auto* upper = find_chunk({cx, core_minimum.chunk.y - 1});
            if (!upper || !upper->temperatures) continue;
            const auto first_x = std::max(core_rect.x, cx * config_.chunk_size);
            const auto end_x = std::min(core_rect.x + core_rect.width, (cx + 1) * config_.chunk_size);
            for (auto x = first_x; x < end_x; ++x) {
                if (get(x, core_rect.y) == Material::Oil && get(x, water_y) == Material::Water &&
                    stored_temperature(x, water_y) != config_.ambient_temperature) {
                    ensure_temperature_field(*find_chunk({cx, core_minimum.chunk.y}));
                    break;
                }
            }
        }
    }
    if (temperature_field_required) {
        for (auto chunk_y = expanded_minimum.chunk.y; chunk_y <= expanded_maximum.chunk.y; ++chunk_y) {
            for (auto chunk_x = expanded_minimum.chunk.x; chunk_x <= expanded_maximum.chunk.x; ++chunk_x) {
                auto* chunk = find_chunk({chunk_x, chunk_y});
                if (chunk != nullptr && chunk->temperatures == nullptr) {
                    ensure_temperature_field(*chunk);
                }
            }
        }
    }
}

void World::merge_job_effects(const JobEffects& effects) {
    if (effects.overflow) {
        throw std::runtime_error("per-job touched-chunk capacity exhausted");
    }
    if (effects.activity_overflow)
        throw std::runtime_error("per-job authoritative activity capacity exhausted");
    merge_quantity_effects(effects);
    if (effects.physics != nullptr) {
        for (const auto& entry : effects.physics->entries)
            if (entry.key != 0) physics_totals_->add(entry.key, entry.count);
        physics_totals_->overflow += effects.physics->overflow;
    }
    if (effects.hard_surface_changed) ++hard_surface_revision_;
    if (effects.hard_surface_full_refresh_required)
        hard_surface_full_refresh_required_ = true;
    if (pressure_ != nullptr) merge_pressure_effects(effects);
    if (inertial_enabled_) {
        auto& a=inertial_ledger_; const auto& b=effects.inertial;
        a.gravity_y+=b.gravity_y; a.gravity_speed+=b.gravity_speed; a.impulse_x+=b.impulse_x; a.impulse_y+=b.impulse_y;
        a.loss+=b.loss; a.support+=b.support; a.remainder+=b.remainder;
        a.updates+=b.updates; a.unit_moves+=b.unit_moves; a.density_swaps+=b.density_swaps;
        a.contacts+=b.contacts; a.rests+=b.rests; a.velocity_retired+=b.velocity_retired;
        a.retired_x+=b.retired_x; a.retired_y+=b.retired_y;
        a.maximum_read_reach=std::max(a.maximum_read_reach,b.maximum_read_reach);
        a.maximum_write_reach=std::max(a.maximum_write_reach,b.maximum_write_reach);
    }

    // Merge authoritative block/chunk state first. Discovery reconciliation is
    // deliberately deferred until the exact #61 payload records are invalidated,
    // so an activity wake cannot create a second revision for the same mutation.
    for (std::size_t effect_index = 0; effect_index < effects.chunk_count; ++effect_index) {
        const auto& effect = effects.chunks[effect_index];
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        const auto botanical_x = effect.chunk.x * config_.chunk_size;
        const auto botanical_y = effect.chunk.y * config_.chunk_size;
        invalidate_botanical_noops(botanical_x + effect.minimum_x, botanical_y + effect.minimum_y,
            botanical_x + effect.maximum_x, botanical_y + effect.maximum_y);
#endif
        invalidate_pressure_input(effect.chunk, effect.minimum_x, effect.minimum_y,
                                  effect.maximum_x, effect.maximum_y, effects.pressure_gas_changed);
        auto* chunk = find_chunk(effect.chunk);
        if (chunk == nullptr) {
            throw std::logic_error("job effect references missing chunk");
        }
        if (growth_pace_ != 0U && !chunk->may_have_growth) {
            for (auto y = effect.minimum_y; y <= effect.maximum_y && !chunk->may_have_growth; ++y)
                chunk->may_have_growth = holds_growth(*chunk, y, effect.minimum_x, effect.maximum_x);
        } else chunk->may_have_growth = true;
        if (object_shard_mutations_ != nullptr) {
            for (auto y = effect.minimum_y; y <= effect.maximum_y; ++y) {
                const auto* const row = chunk->cells.data() + static_cast<std::size_t>(y) * static_cast<std::size_t>(config_.chunk_size) + effect.minimum_x;
                object_shard_mutations_->observe_row(effect.chunk.x * config_.chunk_size + effect.minimum_x, effect.chunk.y * config_.chunk_size + y,
                    effect.maximum_x - effect.minimum_x + 1, [row](std::int64_t i) noexcept { return row[i].material_value(); });
            }
        }
        if (chunk->wave != nullptr) {
            chunk->wave->wake_cells(effect.minimum_x, effect.minimum_y, effect.maximum_x, effect.maximum_y, true);
            chunk->wave->written(effect.minimum_x, effect.minimum_y, effect.maximum_x, effect.maximum_y);
        }
        if (!hard_surface_full_refresh_required_) {
            for (std::size_t word = 0; word < kHardSurfaceDirtyWordCount; ++word)
                chunk->hard_surface_dirty_tiles[word] |=
                    effect.hard_surface_dirty_tiles[word];
        }
        const auto updated_non_empty =
            static_cast<std::int64_t>(chunk->non_empty_cell_count) + effect.non_empty_delta;
        if (updated_non_empty < 0 ||
            updated_non_empty > static_cast<std::int64_t>(chunk->cells.size())) {
            throw std::logic_error("job effect produced an invalid non-empty-cell count");
        }
        chunk->non_empty_cell_count = static_cast<std::size_t>(updated_non_empty);

        chunk->changed_this_tick = true;
        if (!chunk->dirty) {
            chunk->dirty = true;
            chunk->dirty_min_x = effect.minimum_x;
            chunk->dirty_min_y = effect.minimum_y;
            chunk->dirty_max_x = effect.maximum_x;
            chunk->dirty_max_y = effect.maximum_y;
        } else {
            chunk->dirty_min_x = std::min(chunk->dirty_min_x, effect.minimum_x);
            chunk->dirty_min_y = std::min(chunk->dirty_min_y, effect.minimum_y);
            chunk->dirty_max_x = std::max(chunk->dirty_max_x, effect.maximum_x);
            chunk->dirty_max_y = std::max(chunk->dirty_max_y, effect.maximum_y);
        }

        const auto minimum_block_x = effect.minimum_x / config_.activity_block_size;
        const auto minimum_block_y = effect.minimum_y / config_.activity_block_size;
        const auto maximum_block_x = effect.maximum_x / config_.activity_block_size;
        const auto maximum_block_y = effect.maximum_y / config_.activity_block_size;
        for (auto block_y = minimum_block_y; block_y <= maximum_block_y; ++block_y) {
            for (auto block_x = minimum_block_x; block_x <= maximum_block_x; ++block_x) {
                const auto block_index =
                    static_cast<std::size_t>(block_y) *
                        static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
                    static_cast<std::size_t>(block_x);
                auto& block = chunk->activity_blocks[block_index];
                if (!block.active)
                    record_physics(PhysicsEvent::BlockWake, Material::Empty,
                                   Material::Empty, 0, 0, nullptr);
                block.active = true;
                block.changed_this_tick = true;
                block.quiet_ticks = 0;
                chunk->active = true;

                const auto local_left = block_x * config_.activity_block_size;
                const auto local_top = block_y * config_.activity_block_size;
                const auto local_right =
                    std::min(local_left + config_.activity_block_size, config_.chunk_size) - 1;
                const auto local_bottom =
                    std::min(local_top + config_.activity_block_size, config_.chunk_size) - 1;
                const auto world_origin_x = effect.chunk.x * config_.chunk_size;
                const auto world_origin_y = effect.chunk.y * config_.chunk_size;
                wake_cell_neighborhood(
                    world_origin_x + local_left, world_origin_y + local_top, false);
                wake_cell_neighborhood(
                    world_origin_x + local_right, world_origin_y + local_top, false);
                wake_cell_neighborhood(
                    world_origin_x + local_left, world_origin_y + local_bottom, false);
                wake_cell_neighborhood(
                    world_origin_x + local_right, world_origin_y + local_bottom, false);
            }
        }
    }

    // Workers cannot publish even an idempotent true store: another core may
    // read the same chunk, or two disjoint cell halos may share an activity
    // block. Reduce each keepalive/deadline here, regardless of observer state.
    // This also records each actual BlockWake transition exactly once.
    const auto signal_count = static_cast<std::size_t>(effects.activity_width) *
                              static_cast<std::size_t>(effects.activity_height);
    for (std::size_t index = 0; index < signal_count; ++index) {
        const auto flags = effects.activity_flags[index];
        if (flags == 0) continue;
        const auto ordinal_x = effects.activity_origin_x +
            static_cast<std::int64_t>(index % effects.activity_width);
        const auto ordinal_y = effects.activity_origin_y +
            static_cast<std::int64_t>(index / effects.activity_width);
        const ChunkCoord coord{
            floor_div(ordinal_x, effects.activity_blocks_per_chunk),
            floor_div(ordinal_y, effects.activity_blocks_per_chunk)};
        auto* chunk = find_chunk(coord);
        if (chunk == nullptr)
            throw std::logic_error("activity job effect references missing chunk");
        const auto block_index =
            static_cast<std::size_t>(positive_mod(
                ordinal_y, effects.activity_blocks_per_chunk)) *
                static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
            static_cast<std::size_t>(positive_mod(
                ordinal_x, effects.activity_blocks_per_chunk));
        auto& block = chunk->activity_blocks[block_index];
        if ((flags & 2U) != 0U) {
            if (!block.active)
                record_physics(PhysicsEvent::BlockWake, Material::Empty,
                               Material::Empty, 0, 0, nullptr);
            block.active = true;
            block.changed_this_tick = true;
            block.quiet_ticks = 0;
            chunk->active = true;
        }
        const auto due = effects.activity_deadlines[index];
        if (due != 0 &&
            (block.next_interaction_tick == 0 || due < block.next_interaction_tick)) {
            block.next_interaction_tick = due;
            chunk->resting_metadata_certified = false;
        }
        if (due != 0 && (chunk->earliest_interaction_tick == 0 ||
                         due < chunk->earliest_interaction_tick))
            chunk->earliest_interaction_tick = due;
    }

    if (settled_discovery_ == nullptr) return;
    settled_discovery_->note_worker_report_records(effects.discovery_mutation_count);
    settled_discovery_->note_signal_report_records(effects.discovery_signal_count);
    if (effects.discovery_mutation_overflow || effects.discovery_signal_overflow) {
        if (effects.discovery_mutation_overflow)
            settled_discovery_->fence_lost_payload_report();
        if (effects.discovery_signal_overflow)
            settled_discovery_->fence_lost_signal_report();
        return;
    }
    if (settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;

    // #61 exact payload invalidation is serialized first. Parent-local #62
    // activity/deadline signals may then coalesce into that already-invalid
    // queued record without manufacturing a second payload revision.
    for (std::size_t index = 0; index < effects.discovery_mutation_count; ++index) {
        const auto& report = effects.discovery_mutations[index];
        const soliding::DiscoveryTileKey key{
            settled_discovery_->incarnation(),
            report.chunk.y, report.chunk.x,
            report.activity_y, report.activity_x,
            report.subtile_y, report.subtile_x,
        };
        const auto handle = settled_discovery_->find_handle(key);
        if (!handle.has_value()) continue;
        (void)settled_discovery_->notify_payload(
            *handle, soliding::ProducerReason::WorkerMutation, tick_index_,
            report.mutation_count);
        if (settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    }

    // Reconcile every block/neighbor wake caused by the merged writes. The
    // authoritative wake already occurred above; this second deterministic pass
    // only supplies the sparse observer witness after payload invalidation.
    for (std::size_t effect_index = 0; effect_index < effects.chunk_count; ++effect_index) {
        const auto& effect = effects.chunks[effect_index];
        auto* chunk = find_chunk(effect.chunk);
        if (chunk == nullptr) {
            settled_discovery_->fence_lost_signal_report();
            return;
        }
        const auto minimum_block_x = effect.minimum_x / config_.activity_block_size;
        const auto minimum_block_y = effect.minimum_y / config_.activity_block_size;
        const auto maximum_block_x = effect.maximum_x / config_.activity_block_size;
        const auto maximum_block_y = effect.maximum_y / config_.activity_block_size;
        for (auto block_y = minimum_block_y; block_y <= maximum_block_y; ++block_y) {
            for (auto block_x = minimum_block_x; block_x <= maximum_block_x; ++block_x) {
                const auto block_index =
                    static_cast<std::size_t>(block_y) *
                        static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
                    static_cast<std::size_t>(block_x);
                witness_discovery_activity(effect.chunk, block_index);

                const auto local_left = block_x * config_.activity_block_size;
                const auto local_top = block_y * config_.activity_block_size;
                const auto local_right =
                    std::min(local_left + config_.activity_block_size, config_.chunk_size) - 1;
                const auto local_bottom =
                    std::min(local_top + config_.activity_block_size, config_.chunk_size) - 1;
                const auto world_origin_x = effect.chunk.x * config_.chunk_size;
                const auto world_origin_y = effect.chunk.y * config_.chunk_size;
                wake_cell_neighborhood(
                    world_origin_x + local_left, world_origin_y + local_top);
                wake_cell_neighborhood(
                    world_origin_x + local_right, world_origin_y + local_top);
                wake_cell_neighborhood(
                    world_origin_x + local_left, world_origin_y + local_bottom);
                wake_cell_neighborhood(
                    world_origin_x + local_right, world_origin_y + local_bottom);
            }
        }
    }

    for (std::size_t index = 0; index < effects.discovery_signal_count; ++index) {
        const auto& report = effects.discovery_signals[index];
        const auto* chunk = find_chunk(report.chunk);
        if (chunk == nullptr ||
            report.activity_x < 0 || report.activity_y < 0 ||
            report.activity_x >= chunk->activity_blocks_per_axis ||
            report.activity_y >= chunk->activity_blocks_per_axis) {
            settled_discovery_->fence_lost_signal_report();
            return;
        }
        const auto block_index =
            static_cast<std::size_t>(report.activity_y) *
                static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
            static_cast<std::size_t>(report.activity_x);
        const auto parent = discovery_parent_key(report.chunk, block_index);
        if (report.activity_witness)
            (void)settled_discovery_->witness_activity(
                parent, chunk->activity_blocks[block_index].active);
        if (report.deadline_due != 0) {
            const auto authoritative_due =
                chunk->activity_blocks[block_index].next_interaction_tick;
            if (authoritative_due == 0) {
                settled_discovery_->fence_lost_signal_report();
                return;
            }
            (void)settled_discovery_->schedule_deadline(parent, authoritative_due);
        }
        observe_discovery_activity_parent(report.chunk, block_index);
        if (settled_discovery_->halted() != soliding::DiscoveryHalt::None) return;
    }
}

TickStats World::tick_phased() {
    TickStats stats{};
    begin_tick(stats);
    {
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        NativePhaseTimer gather_timer(stats.native_work.gather_ns);
#endif
        gather_active_cores();
    }
    stats.scheduled_cores = active_core_scratch_.size();
    if (parallel_ == nullptr || parallel_->results.size() < active_core_scratch_.size()) {
        throw std::logic_error("phased scheduler scratch capacity is unavailable");
    }

    const auto first_phase = static_cast<std::uint8_t>(tick_index_ % SchedulerGeometry::kPhaseCount);
    for (std::uint8_t pass = 0; pass < SchedulerGeometry::kPhaseCount; ++pass) {
        const auto phase = static_cast<std::uint8_t>(
            (first_phase + pass) % SchedulerGeometry::kPhaseCount);
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        const auto prepare_started = NativeProfileClock::now();
#endif
        parallel_->phase_job_indices.clear();
        for (std::size_t core_index = 0; core_index < active_core_scratch_.size(); ++core_index) {
            const auto core = active_core_scratch_[core_index];
            if (scheduler_geometry_.phase(core) != phase) continue;
            prepare_write_domain(scheduler_geometry_.core_rect(core));
            auto& result = parallel_->results[core_index];
            result.stats = {};
            result.effects.physics = physics_totals_ != nullptr && physics_counting_ ? &parallel_->physics[core_index] : nullptr;
            result.effects.reset();
            result.effects.swift.clear();
            if (swift_enabled_ && result.effects.swift.capacity() == 0U) result.effects.swift.reserve(kSwiftStepsPerJob);
            ++stats.phase_jobs[phase];
#if !defined(CYBERSAND_WORLD_VERIFY_REST)
            // A core known to hold nothing that could run needs no worker.
            if (plain_rows_kept_) {
                const auto rect = scheduler_geometry_.core_rect(core);
                const auto at = address(rect.x, rect.y);
                const auto* chunk = find_chunk(at.chunk);
                if (rect.width == 64 && rect.height == 64 && at.local_x % 64 == 0 && at.local_y % 64 == 0 && chunk != nullptr &&
                    chunk->wave->plain_rows[static_cast<std::size_t>(at.local_x / 64)][static_cast<std::size_t>(at.local_y / 64)] == ~std::uint64_t{0}) continue;
            }
#endif
            parallel_->phase_job_indices.push_back(core_index);
            result.effects.prepare_activity(scheduler_geometry_.core_rect(core), config_);
        }

#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        stats.native_work.prepare_ns += native_profile_elapsed(prepare_started);
        const auto execute_started = NativeProfileClock::now();
#endif
        struct DispatchContext {
            World* world;
            ParallelState* parallel;
        } context{this, parallel_.get()};
        const auto execute_task = +[](void* raw_context, std::size_t task_index) noexcept {
            auto& dispatch = *static_cast<DispatchContext*>(raw_context);
            const auto core_index = dispatch.parallel->phase_job_indices[task_index];
            auto& result = dispatch.parallel->results[core_index];
            dispatch.world->scan_rect(
                dispatch.world->scheduler_geometry_.core_rect(
                    dispatch.world->active_core_scratch_[core_index]),
                result.stats, &result.effects);
        };

        if (parallel_->pool != nullptr &&
            parallel_->phase_job_indices.size() >= config_.parallel_job_threshold) {
            parallel_->pool->dispatch(parallel_->phase_job_indices.size(), &context, execute_task);
            stats.worker_threads_observed=std::max(stats.worker_threads_observed,parallel_->pool->participating_workers());
        } else {
            if (!parallel_->phase_job_indices.empty()) stats.worker_threads_observed=std::max(stats.worker_threads_observed,1U);
            for (std::size_t task_index = 0;
                 task_index < parallel_->phase_job_indices.size(); ++task_index) {
                execute_task(&context, task_index);
            }
        }

#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        const auto phase_elapsed = native_profile_elapsed(execute_started);
        stats.native_work.execute_ns += phase_elapsed;
        stats.native_work.phase_execute_ns[phase] += phase_elapsed;
        const auto merge_started = NativeProfileClock::now();
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        const bool packed = detail::BotanicalNoopCache::packed_geometry(
            config_.chunk_size, config_.scheduling_core_size, config_.worker_threads);
        // Prepare and publish EVERY source chunk with new flags or storage
        // requests before any job's invalidation. Workers own existing source
        // bytes, never vector allocation or these shared summaries. A missing
        // cache remains a literal evaluation until this owner barrier.
        for (const auto core_index : parallel_->phase_job_indices) {
            if (!parallel_->results[core_index].effects.botanical_cache_created) continue;
            const auto core_rect = scheduler_geometry_.core_rect(active_core_scratch_[core_index]);
            const auto first = address(core_rect.x, core_rect.y);
            const auto last = address(core_rect.x + core_rect.width - 1, core_rect.y + core_rect.height - 1);
            for (auto cy = first.chunk.y; cy <= last.chunk.y; ++cy)
                for (auto cx = first.chunk.x; cx <= last.chunk.x; ++cx)
                    if (auto* chunk = find_chunk({cx, cy});
                        chunk != nullptr && chunk->prepare_botanical_cache(packed)) {
                        botanical_cache_ever_populated_ = true;
                        chunk->botanical_cache_populated = true;
                    }
        }
#endif
        for (const auto core_index : parallel_->phase_job_indices) {
            const auto& result = parallel_->results[core_index];
            stats.visited_cells += result.stats.visited_cells;
            stats.moved_cells += result.stats.moved_cells;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
            stats.botanical_cache_hits += result.effects.botanical_cache_hits;
            stats.botanical_cache_certifications += result.effects.botanical_cache_certifications;
#endif
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
            stats.native_work.scanned_cells += result.stats.native_work.scanned_cells;
            stats.native_work.botanical_visits += result.stats.native_work.botanical_visits;
            stats.native_work.job_sum_ns += result.stats.native_work.job_sum_ns;
            stats.native_work.job_max_ns = std::max(stats.native_work.job_max_ns,
                result.stats.native_work.job_sum_ns);
#endif
            merge_job_effects(result.effects);
        }
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        stats.native_work.merge_ns += native_profile_elapsed(merge_started);
#endif
    }

    finish_tick(stats);
    return stats;
}

TickStats World::tick() {
    require_healthy();
    if (tick_in_progress_) throw std::logic_error("world tick is not reentrant");
    tick_in_progress_ = true;
    tick_chunk_allocations_ = 0;
    tick_temperature_field_allocations_ = 0;
    try {
        TickStats stats{};
        switch (config_.backend) {
            case SimulationBackend::SerialInPlace:
                stats = tick_serial();
                break;
            case SimulationBackend::PhasedInPlace:
                stats = tick_phased();
                break;
            case SimulationBackend::Buffered:
                throw std::logic_error("buffered simulation backend is not implemented");
        }
        stats.chunk_allocations = tick_chunk_allocations_;
        stats.temperature_field_allocations = tick_temperature_field_allocations_;
        completed_tick_index_ = tick_index_;
        tick_in_progress_ = false;
        if (settled_discovery_ != nullptr && config_.settled_discovery_tick_budget != 0)
            (void)advance_settled_discovery(config_.settled_discovery_tick_budget);
        if (settled_discovery_ != nullptr && config_.settled_region_tick_budget != 0)
            (void)advance_settled_regions(config_.settled_region_tick_budget);
        finish_pressure_certificate_tick();
        return stats;
    } catch (...) {
        // Partial cell/event/epoch/metadata progress is diagnostic only. Workers
        // have drained at the phase barrier; never resume this in-place state.
        tick_failed_ = true;
        if (settled_discovery_ != nullptr) settled_discovery_->fail();
        tick_in_progress_ = false;
        throw;
    }
}

void World::require_healthy() const {
    if (tick_failed_) throw std::logic_error("world is failed; clear or replace it before continuing");
}

bool World::has_failed() const noexcept { return tick_failed_; }
void World::quarantine_external_coupling() noexcept {
    tick_failed_ = true;
    if (settled_discovery_) settled_discovery_->fail();
}
std::uint64_t World::completed_tick_index() const noexcept { return completed_tick_index_; }
std::uint64_t World::tick_index() const noexcept { return tick_index_; }
std::size_t World::chunk_count() const noexcept { return chunks_.size(); }

std::size_t World::active_chunk_count() const noexcept {
    return static_cast<std::size_t>(std::count_if(chunks_.begin(), chunks_.end(), [](const auto& entry) {
        return entry.second->active;
    }));
}

std::size_t World::resident_cell_bytes() const noexcept {
    std::size_t result = 0;
    for (const auto& [coord, chunk] : chunks_) {
        (void)coord;
        result += chunk->cells.capacity() * sizeof(Chunk::Cell);
        if (chunk->temperatures != nullptr) {
            result += chunk->temperatures->capacity() * sizeof(std::int16_t);
        }
        result += chunk->activity_blocks.capacity() * sizeof(Chunk::ActivityBlock);
    }
    return result;
}

std::size_t World::current_resident_storage_bytes() const noexcept {
    // std::unordered_map does not expose node allocation sizes. Count its
    // stored value and two pointers per node, plus the actual bucket array;
    // report this as an estimate, never as measured process RSS.
    std::size_t result = sizeof(*this) + chunks_.bucket_count() * sizeof(void*);
    if (interest_masks_) result += sizeof(*interest_masks_);

    result += chunks_.size() * (sizeof(decltype(chunks_)::value_type) + 2 * sizeof(void*));
    result += resident_order_.capacity() * sizeof(decltype(resident_order_)::value_type);
    result += chunk_directory_.capacity() * sizeof(Chunk*);
    result += active_chunk_scratch_.capacity() * sizeof(ChunkCoord);
    result += active_core_scratch_.capacity() * sizeof(SchedulingCoreCoord);
    result += pending_explosions_.capacity() * sizeof(ExplosionCommand);
    result += ballistic_parcels_.capacity() * sizeof(BallisticParcel);
    result += ballistic_face_chunks_.capacity() * sizeof(ChunkCoord);
    result += ballistic_face_water_.capacity() * sizeof(std::uint64_t);
    for (const auto& [coord, chunk] : chunks_) {
        (void)coord;
        result += sizeof(Chunk) + chunk->cells.capacity() * sizeof(Chunk::Cell);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        result += chunk->botanical_noop.capacity();
#endif
        result += chunk->activity_blocks.capacity() * sizeof(Chunk::ActivityBlock);
        if (chunk->temperatures)
            result += sizeof(*chunk->temperatures) + chunk->temperatures->capacity() * sizeof(std::int16_t);
        if (chunk->granular_arrivals)
            result += sizeof(*chunk->granular_arrivals) + chunk->granular_arrivals->capacity() * sizeof(std::uint64_t);
    }
    if (parallel_) {
        result += sizeof(ParallelState);
        result += parallel_->activity_flags.capacity();
        result += parallel_->activity_deadlines.capacity() * sizeof(std::uint64_t);
        result += parallel_->results.capacity() * sizeof(ParallelState::JobResult);
        result += parallel_->physics.capacity() * sizeof(PhysicsJobHistogram);
        result += parallel_->phase_job_indices.capacity() * sizeof(std::size_t);
        if (parallel_->pool) result += parallel_->pool->resident_storage_bytes();
    }
    if (transient_obstacles_) {
        result += sizeof(TransientObstacleState);
        result += transient_obstacles_->body_ids.capacity() * sizeof(std::uint16_t);
        result += transient_obstacles_->occupied_indices.capacity() * sizeof(std::size_t);
        result += (transient_obstacles_->wave_column_first_row.capacity() +
                   transient_obstacles_->wave_column_last_row.capacity()) * sizeof(std::uint64_t);
    }
    if (physics_totals_) result += sizeof(PhysicsTotals);
    return result;
}

std::size_t World::current_resident_reservation_bytes() const noexcept {
    std::size_t result=current_resident_storage_bytes();
    const auto cells=static_cast<std::size_t>(config_.chunk_size)*static_cast<std::size_t>(config_.chunk_size);
    const auto activity_axis=(config_.chunk_size+config_.activity_block_size-1)/config_.activity_block_size;
    const auto activity=static_cast<std::size_t>(activity_axis)*static_cast<std::size_t>(activity_axis);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    const auto botanical_bytes = detail::BotanicalNoopCache::reservation_bytes(cells,
        detail::BotanicalNoopCache::packed_geometry(
            config_.chunk_size, config_.scheduling_core_size, config_.worker_threads));
#endif
    // Reserve all optional admitted cell arrays even when a particular area's
    // initial temperature field or granular witness has not allocated them.
    for (const auto& [coord,chunk]:chunks_) {
        (void)coord;
        if (!chunk->temperatures) result+=sizeof(std::vector<std::int16_t>)+cells*sizeof(std::int16_t);
        if (!chunk->granular_arrivals) result+=sizeof(std::vector<std::uint64_t>)+cells*sizeof(std::uint64_t);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        // Lazy residency changes actual owned bytes, not worst-case admission.
        // Account for a future botanical cache in every currently empty slot.
        if (chunk->botanical_noop.empty()) result += botanical_bytes;
#endif
    }
    const auto missing=config_.maximum_chunk_count>chunks_.size()?config_.maximum_chunk_count-chunks_.size():0;
    const auto order_missing = config_.maximum_chunk_count > resident_order_.capacity()
        ? config_.maximum_chunk_count - resident_order_.capacity() : 0U;
    result += order_missing * sizeof(decltype(resident_order_)::value_type);
    result+=missing*(sizeof(Chunk)+cells*(sizeof(Chunk::Cell)+sizeof(std::int16_t)+sizeof(std::uint64_t))+
        activity*sizeof(Chunk::ActivityBlock)+2*sizeof(std::vector<std::uint8_t>)+
        sizeof(decltype(chunks_)::value_type)+6*sizeof(void*));
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
    // Include the same bounded representation for every missing chunk.
    result += missing * botanical_bytes;
#endif
    // Growth headroom for finite-area coordinate/hash indexing and allocator
    // size rounding is explicit. Thread stacks and host values remain separate.
    result+=1024U*1024U;
    return result;
}

std::uint64_t World::state_hash() const noexcept {
    std::uint64_t hash = 1469598103934665603ULL;
    if (has_material_primitives()) {
        hash_integer(hash, std::uint32_t{0x4D505231U});
        hash_integer(hash, static_cast<std::uint8_t>(sand_wetting_enabled_));
        hash_integer(hash, static_cast<std::uint8_t>(config_.absorption_state_owned));
        hash_integer(hash, absorption_mechanisms_);
        hash_integer(hash, static_cast<std::uint64_t>(behaviour_profile_count_));
        if (behaviour_profiles_) for (const auto& p : *behaviour_profiles_)
            hash_integer(hash, behaviour_profile_fingerprint(p));
    }
    hash_integer(hash, tick_index_);
    hash_integer(hash, completed_tick_index_);
    hash_integer(hash, static_cast<std::uint8_t>(tick_failed_));
    hash_integer(hash, update_epoch_);
    for (const auto& region : {selected_core_region_, applied_core_region_}) {
        hash_integer(hash, static_cast<std::uint8_t>(region.has_value()));
        if (region) {
            hash_integer(hash, region->min_x);
            hash_integer(hash, region->min_y);
            hash_integer(hash, region->max_x);
            hash_integer(hash, region->max_y);
        }
    }
    if (has_simulation_regions() || has_simulation_regions(true)) {
        hash_integer(hash, std::uint32_t{0x49554e31U}); // IUN1, canonical coverage
        for (const auto* mask : {&interest_masks_->selected, &interest_masks_->applied}) {
            hash_integer(hash, static_cast<std::uint32_t>(mask->count));
            if (mask->count) for (const auto word : mask->words) hash_integer(hash, word);
        }
    }
    hash_integer(hash, config_.chunk_size);
    hash_integer(hash, static_cast<std::uint8_t>(config_.backend));
    hash_integer(hash, config_.sleep_after_quiet_ticks);
    hash_integer(hash, config_.ambient_temperature);
    hash_integer(hash, config_.activity_block_size);
    hash_integer(hash, config_.scheduling_core_size);
    hash_integer(hash, config_.maximum_rule_radius);
    hash_integer(hash, config_.maximum_explosion_radius);
    hash_integer(hash, InteractionPolicy::version);
    hash_integer(hash, config_.interaction_policy.downward_support_cells);
    hash_integer(hash, config_.interaction_policy.side_support_cells);
    hash_integer(hash, config_.interaction_policy.mercury_exchange_period);
    // Absence of the marker is the version-1 mass8/coherence12 default, which
    // preserves existing fixture hashes. Every non-default semantic policy is
    // explicit and cannot collide with that authoritative reference identity.
    constexpr WaterExperimentPolicy default_water_policy{};
    if (config_.water_experiment_policy != default_water_policy) {
        hash_integer(hash, std::uint8_t{0x57U});
        hash_integer(hash, config_.water_experiment_policy.version());
        hash_integer(hash, config_.water_experiment_policy.mass_bits());
        hash_integer(hash, config_.water_experiment_policy.coherence_ticks());
        hash_integer(hash, static_cast<std::uint8_t>(
            config_.water_experiment_policy.rest_policy()));
    }
    hash_integer(hash, static_cast<std::uint8_t>(config_.transport_policy.configured));
    if(config_.transport_policy.configured) {
        hash_integer(hash,TransportPolicy::version);
        for(auto n:config_.transport_policy.horizontal)hash_integer(hash,n);
        for(auto n:config_.transport_policy.cadence)hash_integer(hash,n);
        for(const auto& p:config_.transport_policy.pairs) {
            hash_integer(hash,p.mixing);hash_integer(hash,p.carrying);
            hash_integer(hash,p.pickup);hash_integer(hash,p.packing);
            hash_integer(hash,p.erosion);hash_integer(hash,p.permeability);
        }
    }
    hash_integer(hash, static_cast<std::uint64_t>(config_.active_core_capacity));
    hash_integer(hash, static_cast<std::uint64_t>(config_.active_chunk_capacity));
    hash_integer(hash, static_cast<std::uint64_t>(config_.maximum_chunk_count));
    hash_integer(hash, static_cast<std::uint64_t>(config_.deferred_event_capacity));
    hash_integer(hash, static_cast<std::uint64_t>(pending_explosions_.size()));
    for (const auto& event : pending_explosions_) {
        hash_integer(hash, event.x);
        hash_integer(hash, event.y);
        hash_integer(hash, event.radius);
        hash_integer(hash, event.collapse_strength);
    }
    std::vector<ChunkCoord> coordinates;
    coordinates.reserve(chunks_.size());
    for (const auto& [coord, chunk] : chunks_) {
        (void)chunk;
        coordinates.push_back(coord);
    }
    std::sort(coordinates.begin(), coordinates.end());
    for (const auto coord : coordinates) {
        const auto* chunk = find_chunk(coord);
        if (chunk == nullptr) continue;
        hash_integer(hash, coord.x);
        hash_integer(hash, coord.y);
        hash_integer(hash, static_cast<std::uint8_t>(chunk->active ? 1U : 0U));
        hash_integer(hash, chunk->quiet_ticks);
        hash_integer(hash, chunk->non_empty_cell_count);
        for (const auto& block : chunk->activity_blocks) {
            hash_integer(hash, static_cast<std::uint8_t>(block.active ? 1U : 0U));
            hash_integer(hash, block.quiet_ticks);
            hash_integer(hash, block.next_interaction_tick);
        }
        for (std::size_t index = 0; index < chunk->cells.size(); ++index) {
            const auto& cell = chunk->cells[index];
            hash_integer(hash, static_cast<std::uint16_t>(cell.material_value()));
            hash_integer(hash, cell.state_a_value());
            hash_integer(hash, cell.state_b_value());
            hash_integer(hash, cell.epoch_value());
            hash_integer(hash, chunk->temperatures == nullptr
                                   ? config_.ambient_temperature
                                   : (*chunk->temperatures)[index]);
        }
    }
    // wave_flow_v1 retained flux is authoritative: equal cells with different
    // momentum are different states. Absent for every other World.
    hash_wave_state(hash);
    return hash;
}

std::uint64_t World::content_hash() const noexcept {
    std::uint64_t hash = 1469598103934665603ULL;
    hash_integer(hash, config_.chunk_size);
    hash_integer(hash, config_.ambient_temperature);
    std::vector<ChunkCoord> coordinates;
    coordinates.reserve(chunks_.size());
    for (const auto& [coord, chunk] : chunks_) {
        (void)chunk;
        coordinates.push_back(coord);
    }
    std::sort(coordinates.begin(), coordinates.end());
    for (const auto coord : coordinates) {
        const auto* chunk = find_chunk(coord);
        if (chunk == nullptr) continue;
        for (std::size_t index = 0; index < chunk->cells.size(); ++index) {
            const auto& cell = chunk->cells[index];
            const auto temperature_value =
                chunk->temperatures == nullptr ? config_.ambient_temperature
                                               : (*chunk->temperatures)[index];
            if (cell.material_value() == Material::Empty &&
                temperature_value == config_.ambient_temperature) {
                continue;
            }
            const auto local_x =
                static_cast<std::int64_t>(index % static_cast<std::size_t>(config_.chunk_size));
            const auto local_y =
                static_cast<std::int64_t>(index / static_cast<std::size_t>(config_.chunk_size));
            hash_integer(hash, coord.x * config_.chunk_size + local_x);
            hash_integer(hash, coord.y * config_.chunk_size + local_y);
            hash_integer(hash, static_cast<std::uint16_t>(cell.material_value()));
            hash_integer(hash, cell.state_a_value());
            hash_integer(hash, cell.state_b_value());
            hash_integer(hash, temperature_value);
        }
    }
    return hash;
}

std::uint64_t World::hard_surface_revision() const noexcept {
    return hard_surface_revision_;
}

std::size_t World::dirty_chunk_count() const noexcept {
    return static_cast<std::size_t>(
        std::count_if(chunks_.begin(), chunks_.end(), [](const auto& entry) {
            return entry.second->dirty;
        }));
}

std::vector<DirtyChunk> World::take_dirty_chunks() {
    require_healthy();
    std::vector<DirtyChunk> result;
    for (auto& [coord, chunk] : chunks_) {
        if (!chunk->dirty) continue;
        result.push_back({coord,
                          {chunk->dirty_min_x,
                           chunk->dirty_min_y,
                           static_cast<std::int64_t>(chunk->dirty_max_x - chunk->dirty_min_x + 1),
                           static_cast<std::int64_t>(chunk->dirty_max_y - chunk->dirty_min_y + 1)}});
        chunk->dirty = false;
    }
    std::sort(result.begin(), result.end(), [](const DirtyChunk& left, const DirtyChunk& right) {
        return left.chunk < right.chunk;
    });
    return result;
}

HardSurfaceInvalidation World::take_hard_surface_invalidation() {
    require_healthy();
    HardSurfaceInvalidation result;
    if (hard_surface_full_refresh_required_ ||
        config_.chunk_size <= 0 ||
        config_.chunk_size % kHardSurfaceTileSize != 0) {
        result.full_refresh = true;
        hard_surface_full_refresh_required_ = false;
        for (auto& [coord, chunk] : chunks_) {
            (void)coord;
            chunk->hard_surface_dirty_tiles.fill(0);
        }
        return result;
    }

    const auto tiles_per_chunk =
        static_cast<std::int64_t>(config_.chunk_size / kHardSurfaceTileSize);
    for (auto& [coord, chunk] : chunks_) {
        for (std::size_t word = 0; word < kHardSurfaceDirtyWordCount; ++word) {
            auto bits = chunk->hard_surface_dirty_tiles[word];
            while (bits != 0U) {
                const auto bit_in_word =
                    static_cast<std::size_t>(std::countr_zero(bits));
                const auto bit = word * 64U + bit_in_word;
                const auto local_y = bit / kHardSurfaceTilesPerChunkAxisMax;
                const auto local_x = bit % kHardSurfaceTilesPerChunkAxisMax;
                if (local_x < static_cast<std::size_t>(tiles_per_chunk) &&
                    local_y < static_cast<std::size_t>(tiles_per_chunk)) {
                    result.tiles.push_back({
                        coord.x * tiles_per_chunk + static_cast<std::int64_t>(local_x),
                        coord.y * tiles_per_chunk + static_cast<std::int64_t>(local_y),
                    });
                } else {
                    result.full_refresh = true;
                }
                bits &= bits - 1U;
            }
        }
        // Do not retire any stamp until collection and vector growth have
        // succeeded for every chunk. An allocation failure leaves the entire
        // invalidation stream intact for an owner retry or full recovery.
    }
    std::sort(result.tiles.begin(), result.tiles.end());
    result.tiles.erase(std::unique(result.tiles.begin(), result.tiles.end()),
                       result.tiles.end());
    if (result.full_refresh) result.tiles.clear();
    // Transactional acknowledgement: no operation below this point allocates
    // or throws. Render dirty state remains completely independent.
    for (auto& [coord, chunk] : chunks_) {
        (void)coord;
        chunk->hard_surface_dirty_tiles.fill(0);
    }
    return result;
}

bool World::needs_wide_snapshot() const noexcept {
    for (std::size_t id = 256; id < kMaterialDefinitions.size(); ++id)
        if (quantity_.material_cells[id] != 0U) return true;
    return false;
}

void World::copy_render_cells(RectI64 region, std::span<std::uint8_t> destination,
                              std::size_t stride_bytes, bool wide) const {
    const std::size_t channels = wide ? 4U : 2U;
    (void)validate_copy_layout(region, channels, stride_bytes, destination.size());
    if (region.width == 0 || region.height == 0) return;
    // The last *included* coordinate must be representable, but the
    // exclusive endpoint need not be (e.g. {INT64_MAX, 0, 1, 1}).
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1)) {
        throw std::overflow_error("render region exceeds signed coordinate range");
    }
    if (!wide && needs_wide_snapshot())
        throw std::invalid_argument("wide materials require a four-channel render snapshot");
    // Empty always projects to all-zero bytes, including the reserved alpha
    // channel in wide snapshots. Its bytes must not depend on neighbours
    // sharing the chunk or whether we take the full or dirty path.
    // The owner-maintained count is
    // authoritative only outside a tick and after a successful effect merge.
    // Failed/in-progress diagnostic reads keep the literal resident-cell path.
    static_assert(static_cast<std::uint8_t>(Material::Empty) == 0U);
    static_assert(kVisualStateSources[static_cast<std::size_t>(Material::Empty)] ==
                  VisualStateSource::Zero);
    const bool empty_count_authoritative = !tick_in_progress_ && !tick_failed_;
    // One chunk lookup per row run; no chunk is allocated by this observation.
    for (std::int64_t row = 0; row < region.height; ++row) {
        auto* output = destination.data() + static_cast<std::size_t>(row) * stride_bytes;
        const auto world_y = region.y + row;
        std::int64_t processed = 0;
        while (processed < region.width) {
            const auto world_x = region.x + processed;
            const auto first = address(world_x, world_y);
            const auto* chunk = find_chunk(first.chunk);
            const auto run = std::min<std::int64_t>(
                region.width - processed,
                static_cast<std::int64_t>(config_.chunk_size - first.local_x));
            auto* out = output + static_cast<std::size_t>(processed) * channels;
            if (chunk == nullptr ||
                (empty_count_authoritative && chunk->non_empty_cell_count == 0U)) {
                std::fill_n(out, static_cast<std::size_t>(run) * channels, std::uint8_t{0});
                processed += run;
                continue;
            }
            for (std::int64_t offset = 0; offset < run; ++offset) {
                const auto byte = static_cast<std::size_t>(offset) * channels;
                const auto& cell = chunk->cells[first.index + static_cast<std::size_t>(offset)];
                const auto material = cell.material_value();
                if (wide) {
                    out[byte+2U] = static_cast<std::uint8_t>(static_cast<std::uint16_t>(material) >> 8U);
                    out[byte+3U] = material == Material::Empty ? 0U : 255U;
                }
                out[byte] = static_cast<std::uint8_t>(material);
                out[byte + 1U] = render_visual_state(material, cell.state_a_value(), cell.state_b_value());
            }
            processed += run;
        }
    }
    overlay_ballistic_render(region, destination, stride_bytes, channels);
}

void World::copy_material_cells(RectI64 region, std::span<std::uint8_t> destination,
                                std::size_t stride_bytes) const {
    (void)validate_copy_layout(region, 1U, stride_bytes, destination.size());
    if (region.width == 0 || region.height == 0) return;
    // The last included cell must fit int64; the exclusive end need not.
    // Complete preflight before writing any byte, including a later row.
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1)) {
        throw std::overflow_error("material copy region exceeds signed coordinate range");
    }
    for (std::int64_t row = 0; row < region.height; ++row) {
        auto* output = destination.data() + static_cast<std::size_t>(row) * stride_bytes;
        const auto world_y = region.y + row;
        std::int64_t processed = 0;
        while (processed < region.width) {
            const auto world_x = region.x + processed;
            const auto first = address(world_x, world_y);
            const auto* chunk = find_chunk(first.chunk);
            const auto run = std::min<std::int64_t>(
                region.width - processed,
                static_cast<std::int64_t>(config_.chunk_size - first.local_x));
            for (std::int64_t offset = 0; offset < run; ++offset) {
                const auto output_index = static_cast<std::size_t>(processed + offset);
                if (chunk == nullptr) {
                    output[output_index] = static_cast<std::uint8_t>(Material::Empty);
                    continue;
                }
                const auto cell_index = first.index + static_cast<std::size_t>(offset);
                auto material = chunk->cells[cell_index].material_value();
                if (material == Material::Water) {
                    const auto mass = config_.water_experiment_policy.normalized_mass(
                        chunk->cells[cell_index].state_a_value());
                    const auto sample_x = world_x + offset;
                    const auto threshold = static_cast<std::uint8_t>(
                        mix64(static_cast<std::uint64_t>(sample_x) *
                                  0x9e3779b185ebca87ULL ^
                              std::rotl(static_cast<std::uint64_t>(world_y), 17)) &
                        0xffU);
                    if (threshold >= mass) material = Material::Empty;
                }
                output[output_index] = legacy_occupancy(material);
            }
            processed += run;
        }
    }
    overlay_ballistic_render(region, destination, stride_bytes, 1U);
}

void World::copy_hard_surface_bits(RectI64 region, std::span<std::uint64_t> destination) const {
    if (region.width <= 0 || region.height <= 0 || region.width % 64 != 0)
        throw std::invalid_argument("Hard-surface bit region must be a positive multiple of 64 wide");
    // As for the other copies, the last included coordinate must be
    // representable; the exclusive endpoint need not be (bounded traversal).
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1))
        throw std::overflow_error("Hard-surface bit region exceeds signed coordinate range");
    // Word count and height must be exact size_t values (32-bit/WASM hosts),
    // and their product must fit the destination, before any word is written.
    constexpr auto kSizeMaximum = static_cast<std::uint64_t>(std::numeric_limits<std::size_t>::max());
    if (static_cast<std::uint64_t>(region.width / 64) > kSizeMaximum ||
        static_cast<std::uint64_t>(region.height) > kSizeMaximum)
        throw std::length_error("Hard-surface bit region is not representable on this host");
    const auto words = static_cast<std::size_t>(region.width / 64);
    const auto height = static_cast<std::size_t>(region.height);
    if (destination.size() / words < height)
        throw std::invalid_argument("Hard-surface bit destination is too small");
    static const auto hard = [] {
        std::array<bool, kMaterialCapacity> table{};
        for (std::size_t id = 0; id < table.size(); ++id)
            table[id] = MaterialRules::is_hard_surface(static_cast<Material>(id));
        return table;
    }();
    for (std::size_t row = 0; row < height; ++row) {
        auto* output = destination.data() + row * words;
        std::fill(output, output + words, std::uint64_t{0});
        const auto world_y = region.y + static_cast<std::int64_t>(row);
        std::int64_t processed = 0;
        while (processed < region.width) {
            const auto first = address(region.x + processed, world_y);
            const auto* chunk = find_chunk(first.chunk);
            const auto run = std::min<std::int64_t>(
                region.width - processed, static_cast<std::int64_t>(config_.chunk_size - first.local_x));
            if (chunk != nullptr) {
                for (std::int64_t offset = 0; offset < run; ++offset) {
                    const auto material = chunk->cells[first.index + static_cast<std::size_t>(offset)].material_value();
                    if (!hard[static_cast<std::uint16_t>(material)]) continue;
                    const auto at = bit_rows::position(processed + offset);
                    output[at.word] |= std::uint64_t{1} << at.bit;
                }
            }
            processed += run;
        }
    }
}

void World::copy_stored_cells(RectI64 region, std::span<StoredCellValue> destination) const {
    if (region.width < 0 || region.height < 0)
        throw std::invalid_argument("stored cell region must be non-negative");
    if (region.width == 0 || region.height == 0) return;
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1))
        throw std::overflow_error("stored cell region exceeds signed coordinate range");
    // Both positive extents must be exact size_t values (32-bit/WASM hosts)
    // and their product must fit the destination, before any cell is written.
    constexpr auto kSizeMaximum = static_cast<std::uint64_t>(std::numeric_limits<std::size_t>::max());
    if (static_cast<std::uint64_t>(region.width) > kSizeMaximum ||
        static_cast<std::uint64_t>(region.height) > kSizeMaximum)
        throw std::length_error("stored cell region is not representable on this host");
    const auto width = static_cast<std::size_t>(region.width);
    const auto height = static_cast<std::size_t>(region.height);
    if (destination.size() / width < height)
        throw std::invalid_argument("stored cell destination is too small");
    for (std::size_t row = 0; row < height; ++row) {
        auto* output = destination.data() + row * width;
        const auto world_y = region.y + static_cast<std::int64_t>(row);
        std::int64_t processed = 0;
        while (processed < region.width) {
            const auto first = address(region.x + processed, world_y);
            const auto* chunk = find_chunk(first.chunk);
            const auto run = std::min<std::int64_t>(
                region.width - processed, static_cast<std::int64_t>(config_.chunk_size - first.local_x));
            auto* out = output + static_cast<std::size_t>(processed);
            for (std::int64_t offset = 0; offset < run; ++offset) {
                if (chunk == nullptr) {
                    out[offset] = {Material::Empty, 0, 0, config_.ambient_temperature};
                    continue;
                }
                const auto index = first.index + static_cast<std::size_t>(offset);
                const auto& cell = chunk->cells[index];
                out[offset] = {cell.material_value(), cell.state_a_value(), cell.state_b_value(),
                               chunk->temperatures == nullptr ? config_.ambient_temperature : (*chunk->temperatures)[index]};
            }
            processed += run;
        }
    }
}

void World::copy_rgba(RectI64 region, std::span<std::uint8_t> destination, std::size_t stride_bytes) const {
    (void)validate_copy_layout(region, 4U, stride_bytes, destination.size());
    if (region.width == 0 || region.height == 0) return;
    // Preflight both axes before touching output; an invalid later column/row
    // must never leave a partially written buffer or overflow signed int64.
    if (region.x > std::numeric_limits<std::int64_t>::max() - (region.width - 1) ||
        region.y > std::numeric_limits<std::int64_t>::max() - (region.height - 1)) {
        throw std::overflow_error("RGBA copy region exceeds signed coordinate range");
    }

    for (std::int64_t row = 0; row < region.height; ++row) {
        auto* output = destination.data() + static_cast<std::size_t>(row) * stride_bytes;
        for (std::int64_t column = 0; column < region.width; ++column) {
            const auto world_x = region.x + column;
            const auto world_y = region.y + row;
            auto material = material_at(world_x, world_y);
            if (material == Material::Water) {
                const auto mass = config_.water_experiment_policy.normalized_mass(
                    stored_state_a(world_x, world_y));
                const auto threshold = static_cast<std::uint8_t>(
                    mix64(static_cast<std::uint64_t>(world_x) * 0x9e3779b185ebca87ULL ^
                          std::rotl(static_cast<std::uint64_t>(world_y), 17)) &
                    0xffU);
                if (threshold >= mass) material = Material::Empty;
            }
            auto colour = MaterialRules::descriptor(material).rgba;
            if (megaflora::is_flora(material)) {
                const auto a=static_cast<std::uint8_t>(stored_state_a(world_x,world_y));
                const auto b=stored_state_b(world_x,world_y);
                if(megaflora::is_woody(material)) colour=megaflora::woody_color(material,a,b,static_cast<int>(world_x),static_cast<int>(world_y));
                else if(megaflora::is_colony(material)) colour=megaflora::colony_color(material,a,b,static_cast<int>(world_x),static_cast<int>(world_y));
                else colour=megaflora::fungal_color(material,a,b,static_cast<int>(world_x),static_cast<int>(world_y));
            }
            const auto offset = static_cast<std::size_t>(column) * 4U;
            std::copy(colour.begin(), colour.end(), output + offset);
        }
    }
}


#include "world_quantity.inc"
#include "world_material_audition.inc"
#include "world_pressure_cache.inc"
#include "world_pressure_gas_cache.inc"
#include "world_pressure.inc"
#include "world_pressure_bulk.inc"
#include "world_inertial.inc"
#include "world_ballistic.inc"

}  // namespace cybersand
