#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/object_shard_microfragment.hpp"
#include "cybersand/object_shard_mutation.hpp"
#include "cybersand/precision_storage.hpp"
#include "cybersand/object_shard_contact.hpp"
#include "cybersand/object_shard_native_contact.hpp"
#include "cybersand/material_lifecycle.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/interaction_rules.hpp"

#include <algorithm>
#include <cstdio>
#include <atomic>
#include <bit>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <stdexcept>
#include <string_view>

namespace cybersand::object_shard {
namespace {
using Clock = std::chrono::steady_clock;
std::uint64_t now_ns() noexcept {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        Clock::now().time_since_epoch()).count());
}
// The cells a relief search has still to go on from, in order. They mostly come as straight
// lines: a column that moves sideways, two columns moving apart in turn, a row or a slope that
// moves down. A line is kept as its first cell, its step and its length, so that the search can
// take it on as a whole. Written out cell by cell the order is always that of the cells pushed.
// No entry takes more words than it has cells.
struct ReliefQueue {
    static constexpr std::uint32_t kSingle=0,kLine=1U<<30,kPair=2U<<30,kAt=(1U<<30)-1U,kLength=(1U<<28)-1U;
    static constexpr std::size_t kNone=SIZE_MAX;
    std::uint32_t* words{};
    const std::uint8_t* state{};
    const std::uint16_t* roots{};
    std::uint8_t way{},edge{}; // Which bits of a state say how a cell was reached, and that it lies at the edge.
    std::array<std::uint32_t,4> steps{}; // Up a column; along a row; down a slope to the right and to the left.
    std::size_t read{},end{};
    std::array<std::size_t,3> last{kNone,kNone,kNone}; // Where the latest entries start, the latest first.

    [[nodiscard]] static std::uint32_t tag(std::uint32_t word) noexcept {return word&~kAt;}
    [[nodiscard]] bool open(std::size_t n) const noexcept {return last[n]!=kNone && last[n]>=read;}
    // Reached the same way for the same source, away from the edge: what goes for one goes for both.
    [[nodiscard]] bool alike(std::uint32_t a,std::uint32_t b) const noexcept {
        return !((state[a]^state[b])&way) && !((state[a]|state[b])&edge) && roots[a]==roots[b];
    }
    void append(std::uint32_t word) noexcept {last={end,last[0],last[1]};words[end++]=word;}
    void push(std::uint32_t at) noexcept {
        if (open(0)) {
            const auto word=words[last[0]],from=word&kAt;
            if (tag(word)==kLine) {
                auto& length=words[last[0]+1U];
                if (at==from+steps[length>>28]*(length&kLength) && alike(from,at)) {++length;return;}
            } else if (tag(word)==kSingle) {
                for (std::uint32_t n=0;n<steps.size();++n) if (at==from+steps[n] && alike(from,at)) {
                    words[last[0]]=from|kLine;words[end++]=(n<<28)|2U;return;
                }
                if (open(1)) {
                    const auto earlier=words[last[1]],a=earlier&kAt;
                    if (tag(earlier)==kPair) {
                        const auto b=words[last[1]+1U];auto& length=words[last[1]+2U];
                        if (from==a-length && at==b-length && alike(a,from) && alike(b,at)) {++length;end=last[0];last={last[1],last[2],kNone};return;}
                    } else if (tag(earlier)==kSingle && open(2) && tag(words[last[2]])==kSingle) {
                        const auto first=words[last[2]];
                        if (from==first-1U && at==a-1U && alike(first,from) && alike(a,at) && roots[first]==roots[a]) {
                            pair(last[2],first,a,2U);return;
                        }
                    }
                }
            }
        }
        append(at);
    }
    void pair(std::size_t start,std::uint32_t a,std::uint32_t b,std::uint32_t length) noexcept {
        words[start]=a|kPair;words[start+1U]=b;words[start+2U]=length;end=start+3U;last={start,kNone,kNone};
    }
    void push_line(std::uint32_t at,std::uint32_t step,std::uint32_t length) noexcept {
        if (length==1U) {push(at);return;}
        if (open(0)) {
            const auto word=words[last[0]],from=word&kAt;
            if (tag(word)==kLine) {
                auto& known=words[last[0]+1U];
                if (known>>28==step && at==from+steps[step]*(known&kLength) && alike(from,at)) {known+=length;return;}
            } else if (tag(word)==kSingle && at==from+steps[step] && alike(from,at)) {
                words[last[0]]=from|kLine;words[end++]=(step<<28)|(length+1U);return;
            }
        }
        append(at|kLine);words[end++]=(step<<28)|length;
    }
    void push_pair(std::uint32_t a,std::uint32_t b,std::uint32_t length) noexcept { // Two columns, a cell of each in turn.
        if (open(0)) {
            const auto word=words[last[0]],from=word&kAt;
            if (tag(word)==kPair) {
                const auto other=words[last[0]+1U];auto& known=words[last[0]+2U];
                if (a==from-known && b==other-known && alike(from,a) && alike(other,b)) {known+=length;return;}
            } else if (tag(word)==kSingle && open(1) && tag(words[last[1]])==kSingle) {
                const auto first=words[last[1]];
                if (a==first-1U && b==from-1U && alike(first,a) && alike(from,b) && roots[first]==roots[from]) {pair(last[1],first,from,length+1U);return;}
            }
        }
        if (length==1U) {push(a);push(b);return;}
        const auto start=end;append(a|kPair);words[end++]=b;words[end++]=length;
        last={start,kNone,kNone};
    }
};

// How many of the `most` bytes that end at `at`, going down in memory, hold `value`.
std::uint32_t alike_below(const std::uint8_t* at,std::uint8_t value,std::uint32_t most) noexcept {
    std::uint32_t n=0;
    if constexpr (std::endian::native==std::endian::little) {
        const auto pattern=value*std::uint64_t{0x0101010101010101};
        for (;n+8U<=most;n+=8U) {
            std::uint64_t eight;std::memcpy(&eight,at-n-7,sizeof eight);
            if (eight!=pattern) return n+static_cast<std::uint32_t>(std::countl_zero(eight^pattern))/8U;
        }
    }
    while (n<most && *(at-n)==value) ++n;
    return n;
}
bool p1_dilation_trial() noexcept {
    static const bool enabled=[] {
        const auto* opt=std::getenv("CYBERSAND_P1_DILATE");
        return opt && std::string_view(opt)=="1";
    }();
    return enabled;
}
bool p1_seat_trial() noexcept {
    static const bool enabled=[] {
        const auto* opt=std::getenv("CYBERSAND_P1_SEAT");
        return opt && std::string_view(opt)=="1";
    }();
    return enabled;
}
bool p1_column_trial() noexcept {
    static const bool enabled=[] {
        const auto* opt=std::getenv("CYBERSAND_P1_COLUMN");
        return opt && std::string_view(opt)=="1";
    }();
    return enabled;
}
bool p1_rocking(const auto& pose, double width) noexcept {
    // Rocking support: one edge sweeps at least half the normal COM
    // speed and at least one chip position unit per 60 Hz reference frame.
    const auto tip=std::abs(pose.angular_velocity)*width*.5;
    return tip>=std::max(60./256,std::abs(double(pose.vy))*.5);
}
bool single_cell_wall_tangent_trial() noexcept {
    static const bool enabled=[] {
        const char* value=std::getenv("CYBERSAND_P1_TRIAL_STATIC_WALL_TANGENT");
        return value && std::string_view(value)=="1";
    }();
    return enabled;
}
struct ScopedTime {
    std::uint64_t& counter;
    std::uint64_t started{now_ns()};
    ~ScopedTime() {counter+=now_ns()-started;}
};
std::uint64_t new_session() {
    static std::atomic<std::uint64_t> next{1};
    auto value=next.load(std::memory_order_relaxed);
    for (;;) {
        if (value==0 || value==std::numeric_limits<std::uint64_t>::max())
            throw std::overflow_error("ObjectShard session identity exhausted");
        if (next.compare_exchange_weak(value,value+1,std::memory_order_relaxed)) return value;
    }
}
void hash_word(std::uint64_t& hash, std::uint64_t value) noexcept {
    for (unsigned i = 0; i < 8; ++i) { hash ^= value & 255U; hash *= 1099511628211ULL; value >>= 8U; }
}
std::uint64_t ack_fingerprint(const Acknowledgement& a) noexcept {
    std::uint64_t h = 1469598103934665603ULL;
    for (auto v : {a.shard.session, a.shard.id, a.shard.generation, a.transaction,
                   a.body_generation, a.payload_digest, a.geometry_revision, a.mask_digest, a.shape_digest}) hash_word(h, v);
    hash_word(h, static_cast<std::uint8_t>(a.kind));
    for (const auto& t : a.terrain) { hash_word(h, t.id); hash_word(h, t.revision); hash_word(h, t.digest); }
    return h;
}
bool coherent_payload(Payload p) noexcept {
    return material_mechanical::native_state_width(p.material,p.state_a);
}
constexpr std::array<std::pair<int, int>, 4> kCardinal{{{-1,0},{1,0},{0,-1},{0,1}}};
std::uint64_t transfer_fingerprint(const TransferRequest& r,bool incoming) noexcept {
    std::uint64_t hash=1469598103934665603ULL;
    for (auto value:{r.shard.session,r.shard.id,r.shard.generation,r.sequence,r.body_generation,
        r.geometry_revision,r.pose_serial,r.world_witness}) hash_word(hash,value);
    hash_word(hash,r.cell);hash_word(hash,r.incarnation);hash_word(hash,r.capability_version);
    hash_word(hash,static_cast<std::uint64_t>(r.world_x));hash_word(hash,static_cast<std::uint64_t>(r.world_y));
    hash_word(hash,static_cast<std::uint16_t>(r.expected.material));hash_word(hash,r.expected.state_a);
    hash_word(hash,r.expected.state_b);hash_word(hash,static_cast<std::uint16_t>(r.expected.temperature));
    hash_word(hash,incoming);return hash;
}
std::uint64_t edit_fingerprint(const ShardEditRequest& r, ShardAction action) noexcept {
    std::uint64_t hash=1469598103934665603ULL;
    hash_word(hash,0x4552415345ULL); // A distinct operation domain from transfers.
    hash_word(hash,static_cast<std::uint8_t>(action));
    for (const auto value:{r.shard.session,r.shard.id,r.shard.generation,r.sequence,r.body_generation,
        r.geometry_revision,r.pose_serial,r.material_revision}) hash_word(hash,value);
    hash_word(hash,r.cell);hash_word(hash,r.incarnation);hash_word(hash,r.capability_version);
    hash_word(hash,static_cast<std::uint16_t>(r.expected.material));hash_word(hash,r.expected.state_a);
    hash_word(hash,r.expected.state_b);hash_word(hash,static_cast<std::uint16_t>(r.expected.temperature));
    return hash;
}
bool valid_selection(EditSelection selection) noexcept {
    return selection.probability_ppm<=1'000'000 && (selection.material_filter==-1 ||
        (selection.material_filter>=0 && selection.material_filter<static_cast<std::int32_t>(kMaterialDefinitions.size()) &&
         material_definition(static_cast<Material>(selection.material_filter)).valid));
}
bool edit_selected(EditSelection selection, std::int64_t x, std::int64_t y) noexcept {
    if (selection.probability_ppm==1'000'000) return true;
    if (!selection.probability_ppm) return false;
    // Integer-only, session-independent sampling. A fragment preserves its
    // captured lattice coordinates, so splitting cannot change the pattern.
    std::uint64_t hash=1469598103934665603ULL;
    hash_word(hash,selection.seed);hash_word(hash,static_cast<std::uint64_t>(x));
    hash_word(hash,static_cast<std::uint64_t>(y));
    // Mix the FNV key before modulo; adjacent lattice cells remain decorrelated.
    hash^=hash>>30;hash*=0xbf58476d1ce4e5b9ULL;
    hash^=hash>>27;hash*=0x94d049bb133111ebULL;hash^=hash>>31;
    return hash%1'000'000<selection.probability_ppm;
}
void selection_fingerprint(std::uint64_t& hash, EditSelection selection) noexcept {
    hash_word(hash,selection.probability_ppm);hash_word(hash,selection.seed);
    hash_word(hash,static_cast<std::uint64_t>(selection.material_filter));
}
contact::Pose contact_pose(const PoseSample& p) noexcept {return {p.x,p.y,p.rotation};}
}

struct Coordinator::Pending {
    struct Captured { std::int64_t x{}, y{}; std::uint32_t local{}; Payload payload{}; std::uint64_t witness{}; bool lost{}; };
    bool present{};
    bool foreground{};
    bool reabsorption{}, world_committed{}, reabsorption_mask_removed{};
    Handle shard{};
    Handle source_parent{};
    std::uint64_t parent_material_revision{}, parent_geometry_revision{}, parent_pose_serial{}, parent_payload_digest{};
    std::uint64_t parent_topology_revision{}, parent_world_incarnation{};
    std::uint64_t source_mask_digest{}, source_shape_digest{}, source_body_generation{}, action_fingerprint{};
    std::uint64_t transaction{}, payload_digest{}, captured_tick{}, watch_incarnation{}, watch_revision{};
    std::vector<Captured> cells;
    // A settled piece laid back into the World. Movable material standing in
    // its cells moves into cells its own body raster leaves free.
    struct Displaced { std::int64_t from_x{},from_y{},to_x{},to_y{}; Payload payload{}; };
    std::vector<Displaced> displaced;
    bool laying{},crumbling{};
    std::vector<TerrainReceipt> terrain;
    std::vector<PocketFence> fragment_fences;
    std::array<std::uint64_t, 3> acknowledgements{};
};
struct Coordinator::Receipt {
    std::uint64_t sequence{}, fingerprint{};
    Result result{};
    std::array<std::uint64_t, 3> acknowledgements{};
    BatchEditStats batch_stats{};
    bool batch{};
};

Coordinator::Coordinator(Config config) : Coordinator(config, nullptr) {}

Coordinator::Coordinator(World& attached_world, Config config)
    : Coordinator(config, &attached_world) {}

Coordinator::Coordinator(Config config, World* owner_world)
    : config_(config), session_(new_session()), world_incarnation_(session_),
      registry_(config.limits, session_, world_incarnation_), pending_(std::make_unique<Pending>()) {
    attached_ = owner_world != nullptr;
    const auto area = config_.world_bounds.area();
    // Reject before halo arithmetic or floating point conversion. The Lab's
    // declared finite coordinate envelope also preserves exact cell centres.
    const auto bounds=config_.world_bounds;
    if (!valid_bounds(bounds) || bounds.x < -262144 || bounds.y < -262144 ||
        bounds.x > 262144-static_cast<std::int64_t>(bounds.width) ||
        bounds.y > 262144-static_cast<std::int64_t>(bounds.height) || bounds.width < 64 ||
        config_.world_bounds.height < 64 || area > (attached_ ? kMaximumAttachedCells : 262144U) || config_.scenario > 6 || config_.limits.max_shapes > 512 ||
        config_.limits.max_shards > World::kMaximumTransientBodies || config_.discovery_budget == 0 ||
        config_.exposure_capacity == 0 || config_.exposure_capacity > 65536 || config_.transfer_budget > 1024 ||
        config_.max_pause_calls == 0 || !std::isfinite(config_.max_translation_per_step) ||
        config_.max_translation_per_step <= 0 || config_.max_translation_per_step > 8 ||
        !std::isfinite(config_.max_rotation_per_step) || config_.max_rotation_per_step <= 0 ||
        config_.max_rotation_per_step > .25 || config_.relocation_probe_budget==0 ||
        config_.relocation_probe_budget>kMaximumRelocationProbes)
        throw std::invalid_argument("ObjectShard Lab configuration outside bounded M0-M2 envelope");
    if (config_.original_initial) {
        const auto& f=*config_.original_initial;
        if (!attached_ || owner_world->completed_tick_index()!=0 || config_.scenario!=0 ||
            bounds!=Bounds{0,0,192,128} || f.origin_x!=64 || f.origin_y!=32 ||
            f.indices.empty() || f.indices.size()>64 ||
            (static_cast<unsigned>(f.material)!=7 && static_cast<unsigned>(f.material)!=43 &&
             static_cast<unsigned>(f.material)!=62) ||
            !std::isfinite(f.angle) || !std::isfinite(f.vx) || !std::isfinite(f.vy) || !std::isfinite(f.omega) ||
            (f.angle!=0.0 && f.angle!=0.35) || std::abs(f.vx)>256 || std::abs(f.vy)>256 || std::abs(f.omega)>2.0)
            throw std::invalid_argument("Original scientific fixture outside authenticated v1 envelope");
        auto sorted=f.indices;
        std::sort(sorted.begin(),sorted.end());
        if (std::adjacent_find(sorted.begin(),sorted.end())!=sorted.end() ||
            std::any_of(sorted.begin(),sorted.end(),[&](std::uint32_t at){
                return at>=area || at%bounds.width<64 || at%bounds.width>=128 ||
                    at/bounds.width<32 || at/bounds.width>=96;
            }))
            throw std::invalid_argument("Original scientific fixture coordinates invalid");
    }
    discovery_ = std::make_unique<ComponentDiscovery>(config_.world_bounds, config_.limits, attached_, config_.every_solid);
    component_.reserve(config_.limits.max_area);
    proposed_mask_.resize(area); materials_.resize(area);
    accepted_edit_occupancy_.reserve(attached_
        ? std::min<std::size_t>(area, config_.limits.max_total_area * 4U) : area);
    reserved_destinations_.resize(area);ingress_exclusion_.resize(area);
    // Each occupied source index is visited once per mask transaction. A
    // finite World can therefore request at most one relocation per cell.
    relocations_.reserve(std::min<std::size_t>(area, config_.limits.max_total_area * 4U));
    exposures_.reserve(config_.exposure_capacity); receipts_.resize(64);
    fire_opportunities_.resize(area);
    ingress_fences_.reserve(config_.limits.max_total_area);
    ingress_fences_backup_.reserve(config_.limits.max_total_area);
    if (attached_) {
        motion_contacts_.exposures.reserve(config_.exposure_capacity);
        motion_contacts_.fences.reserve(config_.limits.max_total_area);
        motion_contacts_.actual.reserve(config_.limits.max_shards);
    }
    ingress_proposals_.reserve(config_.transfer_budget);
    bodies_.resize(config_.limits.max_shards); body_backup_.resize(config_.limits.max_shards);
    facts_.resize(bodies_.size());
    // A pocket needs its whole column open above it: at most one per column.
    for (auto& f:facts_) {const auto usual=std::min(config_.limits.max_area,kUsualPieceArea);f.openings.reserve(usual/6U+1U);f.pockets.reserve(usual/3U+1U);}
    pending_->cells.reserve(config_.limits.max_area);
    pending_->displaced.reserve(config_.limits.max_area);
    const auto tiles = ((config_.world_bounds.width + 63U) / 64U) * ((config_.world_bounds.height + 63U) / 64U);
    pending_->terrain.reserve(tiles); terrain_.resize(tiles);
    for (auto& tile : terrain_) tile.rectangles.reserve(4096);
    if (attached_) initialize_attached_world(*owner_world);
    else initialize_world();
}
Coordinator::~Coordinator() {
    // The owning facade destroys us before replacing its World. Remove the
    // synchronous span into our Fire field before freeing that field, including
    // an exceptional World tick that did not reach after_owner_world_tick().
    if (attached_ && world_ && world_->object_shard_mutations_)
        world_->object_shard_mutations_.reset();
}

void Coordinator::initialize_world() {
    if (attached_) throw std::logic_error("ordinary owner cannot initialize a second shard World");
    WorldConfig wc;
    wc.chunk_size = 32; wc.activity_block_size = 16; wc.scheduling_core_size = 32;
    wc.backend = SimulationBackend::SerialInPlace; wc.worker_threads = 1;
    wc.initial_chunk_reserve = 128; wc.maximum_chunk_count = 1024;
    wc.active_chunk_capacity = 1024; wc.active_core_capacity = 1024;
    wc.deferred_event_capacity = 32;
    owned_world_ = std::make_unique<World>(wc);
    world_ = owned_world_.get();
    terrain_source_revision_=UINT64_MAX;
    const auto b = config_.world_bounds;
    const RectI64 bounds{b.x, b.y, b.width, b.height};
    world_->reserve_region({b.x - 32, b.y - 32, b.width + 64, b.height + 64});
    world_->reserve_temperature_region({b.x - 32, b.y - 32, b.width + 64, b.height + 64});
    world_->set_simulation_region(bounds);
    world_->configure_transient_obstacles(bounds, true);
    world_->enable_object_shard_mutation_watch(bounds);
    author_scenario(config_.scenario);
    // A healthy returned tick, not the early completed index alone, is the
    // admission boundary. Initial fixtures are supported during this tick.
    (void)world_->tick();
    const auto baseline=world_->quantity_ledger();
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m) accounting_.setup_created[m]+=baseline.material_cells[m];
    rebuild_terrain();
}

void Coordinator::initialize_attached_world(World& owner) {
    // The host created, reserved, configured and ticked this same World. No
    // scenario authoring, tick, simulation-region change or private World.
    if (owner.has_failed() || owner.is_tick_in_progress() || owner.object_shard_mutations_ ||
        (owner.completed_tick_index() == 0 && !config_.original_initial) || owner.config().chunk_size < 1 ||
        !owner.simulation_region().has_value() ||
        config_.limits.max_shards > OwnerReadback::kBodySlots ||
        owner.transient_occupancy_capacity() < config_.limits.max_total_area)
        throw std::invalid_argument("ObjectShard attachment requires a prepared bounded owner World");
    const auto bounds = owner.simulation_region().value();
    const auto region = config_.world_bounds;
    if (region.x < bounds.x || region.y < bounds.y ||
        region.x + region.width > bounds.x + bounds.width ||
        region.y + region.height > bounds.y + bounds.height)
        throw std::invalid_argument("ObjectShard attachment region outside owner simulation");
    world_ = &owner;
    immutable_occupancy_.reserve(owner.transient_occupancy_capacity());
    immutable_occupancy_backup_.reserve(owner.transient_occupancy_capacity());
    shard_occupancy_.reserve(std::min<std::size_t>(region.area(), config_.limits.max_total_area * 4U));
    // Native motion has its own fixed4096 claim ceiling. Full-body storage
    // area is not a reason to reserve a larger contact sidecar.
    protected_contact_sweeps_.reserve(kProtectedMotionClaimCapacity);
    protected_motion_claims_.reserve(kProtectedMotionClaimCapacity);
    protected_motion_serial_scratch_.reserve(kProtectedMotionClaimCapacity);
    protected_motion_relocations_.reserve(kProtectedMotionClaimCapacity);
    proposed_indices_.reserve(shard_occupancy_.capacity());
    index_scratch_.reserve(shard_occupancy_.capacity()+kProtectedMotionClaimCapacity);
    body_rasters_.resize(bodies_.size());raster_verdicts_.resize(bodies_.size());raster_jobs_.reserve(bodies_.size());
    proposed_rasters_.assign(bodies_.size(),0);accepted_rasters_.assign(bodies_.size(),0);painted_rasters_.assign(bodies_.size(),0);still_.assign(bodies_.size(),0);painted_=false;
    // A slot starts with room for a usual piece. One born larger grows it once, at its birth.
    const auto usual=static_cast<std::size_t>(std::min(config_.limits.max_area,kUsualPieceArea));
    for (auto& raster:body_rasters_) raster.runs.reserve(usual);
    for (auto& f:facts_) {f.cells.reserve(usual*2U);f.runs.reserve(usual*2U);}
    entry_material_.reserve(shard_occupancy_.capacity());
    mask_words_.assign((static_cast<std::size_t>(region.area())+63U)/64U,0);accepted_words_.assign(mask_words_.size(),0);
    damaged_words_.resize(mask_words_.size());damaged_slots_.reserve(body_rasters_.size());
    free_.assign(((static_cast<std::size_t>(region.width)+63U)/64U)*static_cast<std::size_t>(region.height),{});
    room_.assign(((static_cast<std::size_t>(region.width)+15U)/16U)*((static_cast<std::size_t>(region.height)+15U)/16U),{});
    tile_rows_.assign(terrain_.size(),{});terrain_since_.assign(terrain_.size(),0);
    terrain_pending_.assign((terrain_.size()+63U)/64U,UINT64_MAX);
    terrain_claim_heads_.assign(terrain_.size(),0);
    terrain_claim_next_.resize(kProtectedMotionClaimCapacity);
    vacated_destinations_.reserve(shard_occupancy_.capacity());
    reserved_destination_indices_.reserve(relocations_.capacity());
    ingress_exclusion_indices_.reserve(shard_occupancy_.capacity());
    relief_step_.assign(region.area(),0);relief_root_.assign(region.area(),0);
    const auto relief=std::min<std::size_t>(region.area(),config_.relocation_probe_budget/4U+1U);
    relief_seen_.reserve(relief);relief_level_.resize(relief_seen_.capacity());relief_exits_.reserve(relief);
    relief_tiles_.reserve(((static_cast<std::size_t>(region.width)+kReliefWide-1U)/kReliefWide)*((static_cast<std::size_t>(region.height)+kReliefDeep-1U)/kReliefDeep));
    relief_sources_.reserve(std::min(relocations_.capacity(),kReliefSources));grain_sources_.reserve(relief_sources_.capacity());crowded_.reserve(2U*relief_sources_.capacity());overlap_centres_.reserve(kMaximumShapes);vented_.reserve(crowded_.capacity());
    // This watch listens to the *existing* World and its real native tick.
    owner.enable_object_shard_mutation_watch({region.x, region.y, region.width, region.height});
    last_owner_tick_ = owner.completed_tick_index();
    last_owner_population_ = owner.quantity_ledger().material_cells;
    // Existing World inventory predated this attached coordinator. Account
    // for it as the inherited setup baseline, never as new shard material.
    for (std::size_t m = 1; m < kQuantityMaterialSlots; ++m)
        accounting_.setup_created[m] += last_owner_population_[m];
    if (config_.drawing_stands) {
        std::array<Material,64> cells{};
        for (std::int64_t y=0;y+8<=region.height;y+=8) for (std::int64_t x=0;x+8<=region.width;x+=8) {
            (void)world_->strain_block(region.x+x,region.y+y,cells);
            for (std::size_t i=0;i<64;++i) if (kStrain.carries[static_cast<std::uint16_t>(cells[i])]!=0U)
                discovery_->lay(static_cast<std::uint32_t>((static_cast<std::size_t>(y)+i/8U)*region.width+static_cast<std::size_t>(x)+i%8U));
        }
    }
    rebuild_terrain();
}

void Coordinator::author_scenario(std::uint32_t scenario) {
    const auto b = config_.world_bounds;
    for (std::int64_t x = b.x; x < b.x + b.width; ++x) {
        world_->set(x, b.y, Material::Wall);
        world_->set(x, b.y + b.height - 1, Material::Wall);
        world_->set(x, b.y + b.height - 2, Material::Wall);
    }
    for (std::int64_t y = b.y; y < b.y + b.height; ++y) {
        world_->set(b.x, y, Material::Wall); world_->set(b.x + b.width - 1, y, Material::Wall);
    }
    if (scenario == 0) return;
    const auto floor = b.y + b.height - 18;
    for (std::int64_t x = b.x + 1; x < b.x + b.width - 1; ++x) world_->set(x, floor, Material::Wall);
    const unsigned count = scenario == 4 || scenario == 6 ? std::min(3U, config_.limits.max_shards) : 1U;
    for (unsigned body_index = 0; body_index < count; ++body_index) {
        const auto trunk_x = b.x + (count == 1 ? b.width / 2 : (body_index + 1U) * b.width / 4U);
        // Deliberately asymmetric native Wood crown, trunk and open lodging
        // pocket. These are ordinary cells; cutting uses the same edit API.
        for (auto y = floor - 42; y < floor; ++y)
            for (auto x = trunk_x - 2; x <= trunk_x + 1; ++x) world_->set(x, y, Material::Wood);
        for (auto y = floor - 49; y < floor - 31; ++y)
            for (auto x = trunk_x - 12; x < trunk_x + 16; ++x)
                if (!(y < floor - 45 && (x < trunk_x - 7 || x > trunk_x + 10))) world_->set(x, y, Material::Wood);
        // A real off-centre masonry ledge makes the falling trunk tip on
        // impact. No scripted impulse or authored body rotation is involved.
        if (scenario==1)
            for (auto y=floor-4;y<floor;++y) world_->set(trunk_x-2,y,Material::Wall);
        // The exchange scenario uses a real three-cell-wide aperture, giving
        // full World carriers room under the conservative rotated occupancy
        // mask. Other scenarios retain the original narrow crown recess.
        for (auto y = floor - 49; y <= floor - 36; ++y)
            for (auto dx=scenario==3 ? -1 : 0;dx<=(scenario==3 ? 1 : 0);++dx)
                world_->set(trunk_x+8+dx,y,Material::Empty);
        if (scenario == 5) {
            for (auto y = floor - 44; y < floor - 32; y += 2)
                for (auto x = trunk_x - 9; x < trunk_x + 14; x += 3) world_->set(x, y, Material::Empty);
        }
        if (scenario == 2 || scenario == 4) {
            (void)world_->set_cell_state(trunk_x + 15, floor - 40, Material::Wood, 0, 240);
            world_->set_temperature(trunk_x + 15, floor - 40, 650);
            // A separate, already-nearly-consumed surface cell demonstrates
            // erosion promptly even when native Fire re-ignites the longer
            // burning crown. Both are ordinary authored Wood burn states.
            (void)world_->set_cell_state(trunk_x - 12, floor - 40, Material::Wood, 0, 16);
            world_->set_temperature(trunk_x - 12, floor - 40, 650);
        }
        if (scenario == 3) {
            (void)world_->set_cell_state(trunk_x - 12, floor - 39, Material::Wood, 0, 240);
            for (auto y = floor - 60; y < floor - 55; ++y) world_->set(trunk_x + 8, y, Material::Sand);
        }
    }
}

bool Coordinator::resident(std::int64_t x, std::int64_t y) const noexcept {
    const auto b = config_.world_bounds;
    return x >= b.x && y >= b.y && x < b.x + b.width && y < b.y + b.height;
}
// An actor standing on a member covers its top cells with a conservative mask:
// a wheel is a full square. That is contact, not occupancy of the material, and
// the composer already lets a live body and an actor share such a cell. Only
// another owner's material may keep a cut member from coming loose.
bool Coordinator::capture_blocked(std::int64_t x, std::int64_t y) const noexcept {
    const auto id=world_->transient_obstacle_at(x,y);
    if (id==0) return false;
    if (!attached_ || id>=kFirstMutableBodyId) return true;
    return microfragment_active() && id<=kMicrofragmentBodyId && id>kMicrofragmentBodyId-kMicrofragmentSlots;
}
bool Coordinator::immutable_occupied(std::int64_t x, std::int64_t y) const noexcept {
    const auto cells=effective_immutable_occupancy();
    // In order of rows: almost every question is about a row no actor is in.
    if (cells.empty() || y<cells.front().y || y>cells.back().y) return false;
    const auto found=std::lower_bound(cells.begin(),cells.end(),
        std::pair{y,x},[](const auto& cell,const auto& key) {
            return std::pair{cell.y,cell.x}<key;
        });
    return found!=cells.end() && found->x==x && found->y==y;
}
bool Coordinator::protected_world_edit(std::int64_t x, std::int64_t y) const noexcept {
    if (world_->transient_obstacle_at(x,y)) return true;
    if (!resident(x,y)) return false;
    const auto bounds=config_.world_bounds;
    const auto index=static_cast<std::uint32_t>(
        static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x));
    return std::binary_search(accepted_edit_occupancy_.begin(),accepted_edit_occupancy_.end(),index);
}
Payload Coordinator::inspect_world(std::int64_t x, std::int64_t y) const noexcept {
    if (!world_) return {};
    return material_mechanical::inspect_stored<Payload>(*world_,x,y);
}
std::uint64_t Coordinator::world_witness(std::int64_t x,std::int64_t y) const noexcept {
    if (!world_ || !world_->object_shard_mutations_) return 0;
    return world_->object_shard_mutations_->witness(x,y);
}
std::uint64_t Coordinator::world_material_revision() const noexcept {
    return world_ && world_->object_shard_mutations_ ? world_->object_shard_mutations_->revision() : 0;
}
Result Coordinator::finish(Result r) noexcept {
    last_result_ = r;++answers_;
    if (r.outcome != Outcome::Accepted && r.outcome != Outcome::Anchored && r.outcome != Outcome::Busy) ++metrics_.refusals;
    return r;
}
Metrics Coordinator::lifetime_metrics() const noexcept {
    auto total=metrics_;
#define CS_ADD_METRIC(field) total.field+=historical_metrics_.field
    CS_ADD_METRIC(steps);CS_ADD_METRIC(paused_calls);CS_ADD_METRIC(discovered_cells);CS_ADD_METRIC(promotions);CS_ADD_METRIC(refusals);
    CS_ADD_METRIC(chemistry_cells);CS_ADD_METRIC(products_created);CS_ADD_METRIC(output_blocked);CS_ADD_METRIC(sand_ingested);
    CS_ADD_METRIC(exposure_overflows);CS_ADD_METRIC(stale_messages);CS_ADD_METRIC(mask_cells);CS_ADD_METRIC(sweep_samples);CS_ADD_METRIC(ingress_blocked);
    CS_ADD_METRIC(composed_overlap_cells);CS_ADD_METRIC(composed_reuses);CS_ADD_METRIC(fragments);CS_ADD_METRIC(fragment_refusals);CS_ADD_METRIC(reabsorptions);
    CS_ADD_METRIC(batch_edits);CS_ADD_METRIC(batch_requested_cells);CS_ADD_METRIC(batch_changed_cells);CS_ADD_METRIC(batch_geometry_rebuilds);
    CS_ADD_METRIC(batch_target_ns);CS_ADD_METRIC(batch_mutation_ns);CS_ADD_METRIC(batch_geometry_ns);
    CS_ADD_METRIC(relocation_probes);CS_ADD_METRIC(relocation_probe_limit_hits);
    CS_ADD_METRIC(overlap_scratch_cleared_cells);CS_ADD_METRIC(overlap_scratch_dense_fallbacks);
    CS_ADD_METRIC(relocated_cells);CS_ADD_METRIC(relocated_water_cells);CS_ADD_METRIC(relocated_sand_cells);
    CS_ADD_METRIC(relocated_vacated_cells);
    CS_ADD_METRIC(displacement_blocks);CS_ADD_METRIC(displacement_block_followers);CS_ADD_METRIC(displacement_block_persistent);CS_ADD_METRIC(displacement_block_fallbacks);CS_ADD_METRIC(displacement_block_latched);
    CS_ADD_METRIC(world_ns);CS_ADD_METRIC(chemistry_ns);CS_ADD_METRIC(contact_ns);CS_ADD_METRIC(occupancy_ns);CS_ADD_METRIC(geometry_ns);CS_ADD_METRIC(snapshot_ns);CS_ADD_METRIC(relief_searches);CS_ADD_METRIC(relief_cells);CS_ADD_METRIC(relief_relocations);CS_ADD_METRIC(sided_relocations);CS_ADD_METRIC(shed_islands);CS_ADD_METRIC(shed_cells);CS_ADD_METRIC(rubble_lost);CS_ADD_METRIC(shattered_specks);CS_ADD_METRIC(crowded_relocations);CS_ADD_METRIC(vented_cells);CS_ADD_METRIC(laid_bodies);CS_ADD_METRIC(laid_cells);CS_ADD_METRIC(laid_displaced);CS_ADD_METRIC(crumbled_bodies);CS_ADD_METRIC(crumbled_cells);CS_ADD_METRIC(geometry_deferrals);CS_ADD_METRIC(raster_replays);CS_ADD_METRIC(plan_reuses);
    CS_ADD_METRIC(discovery_ns);CS_ADD_METRIC(terrain_ns);
    CS_ADD_METRIC(terrain_scan_ns);CS_ADD_METRIC(terrain_build_ns);CS_ADD_METRIC(terrain_claim_ns);
    CS_ADD_METRIC(terrain_rebuilt);CS_ADD_METRIC(terrain_tiles_checked);CS_ADD_METRIC(terrain_deferred);
    CS_ADD_METRIC(frontier_finalized);CS_ADD_METRIC(frontier_work);
    CS_ADD_METRIC(capture_prepare_ns);CS_ADD_METRIC(capture_seed_ns);CS_ADD_METRIC(capture_geometry_ns);
    CS_ADD_METRIC(capture_validate_ns);CS_ADD_METRIC(capture_debit_ns);
    CS_ADD_METRIC(exchange_ns);CS_ADD_METRIC(relocation_ns);
    CS_ADD_METRIC(raster_generate_ns);CS_ADD_METRIC(raster_replay_ns);CS_ADD_METRIC(material_scan_ns);CS_ADD_METRIC(destination_ns);CS_ADD_METRIC(compose_ns);
    CS_ADD_METRIC(swift_ns);CS_ADD_METRIC(head_flow_ns);CS_ADD_METRIC(growth_ns);
    CS_ADD_METRIC(wake_cover);CS_ADD_METRIC(wake_overlap);CS_ADD_METRIC(wake_unchanged);CS_ADD_METRIC(wake_sweep);CS_ADD_METRIC(wake_contact);
    CS_ADD_METRIC(mask_blocks_read);CS_ADD_METRIC(mask_blocks_skipped);
    CS_ADD_METRIC(raster_patch_words);CS_ADD_METRIC(raster_patch_passes);CS_ADD_METRIC(raster_paint_cells);
#undef CS_ADD_METRIC
#define CS_MAX_METRIC(field) total.field=std::max(total.field,historical_metrics_.field)
    CS_MAX_METRIC(maximum_pause_ns);CS_MAX_METRIC(maximum_geometry_age);CS_MAX_METRIC(maximum_geometry_wait_ns);CS_MAX_METRIC(maximum_product_age);
    CS_MAX_METRIC(peak_bytes);
#undef CS_MAX_METRIC
    return total;
}
BodyView* Coordinator::body(Handle h) noexcept {
    for (auto& b : bodies_) if (b.shard == h) return &b;
    return nullptr;
}
const BodyView* Coordinator::body(Handle h) const noexcept {
    for (const auto& b : bodies_) if (b.shard == h) return &b;
    return nullptr;
}
void Coordinator::preserve_material_point_velocity(Handle handle, MassProperties previous) noexcept {
    auto* physical=body(handle);const auto* shard=registry_.find(handle);
    if (!physical || !physical->has_body || !shard || previous.mass<=0 || shard->geometry().mass.mass<=0) return;
    const auto& current=shard->geometry().mass;
    const auto dx=current.com_x-previous.com_x,dy=current.com_y-previous.com_y;
    const auto cs=std::cos(physical->pose.rotation),sn=std::sin(physical->pose.rotation);
    physical->pose.vx-=physical->pose.angular_velocity*(sn*dx+cs*dy);
    physical->pose.vy+=physical->pose.angular_velocity*(cs*dx-sn*dy);
    // Removing material removes that material's momentum. Preserve angular
    // velocity and every surviving point's velocity, matching the actual
    // Rapier mass/COM installer rather than amplifying spin after a small cut.
}
bool Coordinator::fragment_hold_pending() const noexcept {
    const auto stage=registry_.fragment_hold().stage;
    return (stage==FragmentHoldStage::Complete &&
            (registry_.fragment_hold().reservation.destination==FragmentDestination::Microfragment ||
             registry_.fragment_hold().reservation.destination==FragmentDestination::NativeDebris)) ||
        stage==FragmentHoldStage::Reserved || stage==FragmentHoldStage::CommittedHeld ||
        stage==FragmentHoldStage::Quarantined ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::Reserved ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::PartiallyCommitted ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::WorldCommitted ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::Quarantined;
}
bool Coordinator::non_fragment_barrier_pending() const noexcept {
    if (!world_ || quarantined_ || pending_->present || native_edit_pending() || microfragment_split_pending() ||
        (motion_contacts_.pending && !motion_contacts_.applying)) return true;
    for (const auto& micro:registry_.microfragments())
        if (micro.quarantined || micro.retirement_pending) return true;
    for (const auto& b : bodies_) if (b.geometry_pending) return true;
    return false;
}
bool Coordinator::paused() const noexcept {
    return non_fragment_barrier_pending() || fragment_hold_pending();
}
void Coordinator::clear_motion_contacts() noexcept {
    motion_contacts_.pending=false;motion_contacts_.applying=false;
    motion_contacts_.staged=false;motion_contacts_.blocked=false;
    motion_contacts_.segments=0;motion_contacts_.constrained_count=0;
    motion_contacts_.origin_pose_serial=0;motion_contacts_.responsible={};
    motion_contacts_.exposures.clear();motion_contacts_.fences.clear();motion_contacts_.actual.clear();
}
void Coordinator::describe_constrained_owners() noexcept {
    auto& d=motion_diagnostic_;
    d.contact_history_constrained_count=motion_contacts_.constrained_count;
    for (std::uint32_t at=0;at<motion_contacts_.constrained_count;++at)
        d.contact_history_constrained_owners[at]=motion_contacts_.constrained[at].id;
    std::sort(d.contact_history_constrained_owners.begin(),
        d.contact_history_constrained_owners.begin()+d.contact_history_constrained_count);
}
void Coordinator::describe_motion_contacts() noexcept {
    auto& d=motion_diagnostic_;
    d.contact_history_pending=motion_contacts_.pending;
    d.contact_history_blocked=motion_contacts_.blocked;
    d.contact_history_exposures=static_cast<std::uint32_t>(motion_contacts_.exposures.size());
    d.contact_history_fences=static_cast<std::uint32_t>(motion_contacts_.fences.size());
    d.contact_history_segments=motion_contacts_.segments;
    d.contact_history_origin_pose_serial=motion_contacts_.origin_pose_serial;
    describe_constrained_owners();
}
PoseSample Coordinator::contact_origin(const BodyView& physical) const noexcept {
    if (motion_contacts_.applying) for (const auto& actual:motion_contacts_.actual)
        if (actual.shard==physical.shard) return actual;
    return physical.previous_pose;
}
OwnerReadback Coordinator::m4_owner_readback() const noexcept {
    // Exclusive owner only. No full World presentation copy or discovery
    // refresh, and no borrowed coordinator memory escapes this value object.
    OwnerReadback readback{};
    readback.session = session_;
    readback.world_incarnation = world_incarnation_;
    readback.world_available = world_ != nullptr;
    readback.tick = world_ ? world_->completed_tick_index() : 0;
    readback.paused = paused();
    readback.quarantined = quarantined_;
    readback.promotion_pending = pending_->present;
    for (const auto& body : bodies_) {
        if (body.has_body) ++readback.active_count;
        if (body.shard.id == 0) continue;
        if (readback.copied_count < readback.bodies.size()) {
            readback.bodies[readback.copied_count] = body;
            ++readback.copied_count;
        } else {
            readback.truncated = true;
        }
    }
    return readback;
}

Result Coordinator::edit(std::int64_t x, std::int64_t y, Payload value) {
    strain_stands();
    if (paused() || microfragment_active()) return finish({Outcome::Fenced, {}, 0, Phase::Empty, "Lab promotion/geometry barrier"});
    if (!resident(x,y)) return finish({Outcome::NotResident});
    // Native authoring eligibility is distinct from fragment eligibility:
    // the cumulative World owns both developmental bytes of Megaflora.
    if (!material_mechanical::native_edit_eligible(value,
        world_->config().water_experiment_policy.maximum(),
        world_->config().water_experiment_policy.coherence_ticks(),
        world_->whole_cell_water_enabled(),world_->wave_flow_enabled()))
        return finish({Outcome::Unsupported});
    if (world_->has_failed()) return finish({Outcome::Fenced});
    if (protected_world_edit(x,y)) return finish({Outcome::DestinationUnavailable});
    return write_authored_world_cell(x,y,value);
}
Result Coordinator::write_authored_world_cell(std::int64_t x,std::int64_t y,Payload value) {
    if (inspect_world(x,y) == value) return finish({Outcome::Accepted,{},0,Phase::Empty,"unchanged World cell"});
    // All cell/temperature storage is reserved at construction.
    const auto before=world_->stored_material(x,y);
    if (discovery_->coheres(before)) survey_now_=true; // Only a loss can set something loose.
    const bool changed=world_->set_cell_state(x,y,value.material,value.state_a,value.state_b);
    if (!changed) {
        // False can mean an unchanged tuple (temperature-only edit), or a
        // refused write. A refusal must never create an authored ledger credit.
        const auto actual=inspect_world(x,y);
        if (actual.material!=value.material || actual.state_a!=value.state_a ||
            actual.state_b!=value.state_b) return finish({Outcome::Unsupported});
    }
    world_->set_temperature(x,y,value.temperature);
    if (before!=value.material) {
        check_joins();
        // Authored replacement is a new inventory identity. Same-Fire state
        // edits retain the existing opportunity; erase/recreate does not.
        fire_opportunities_[static_cast<std::size_t>(y-config_.world_bounds.y)*config_.world_bounds.width+
            static_cast<std::size_t>(x-config_.world_bounds.x)]=0;
        if (before!=Material::Empty) ++accounting_.authored_destroyed[static_cast<std::uint16_t>(before)];
        if (value.material!=Material::Empty) ++accounting_.authored_created[static_cast<std::uint16_t>(value.material)];
    }
    return finish({});
}
Result Coordinator::diagnostic_obstruction_edit_v3(const FragmentReservation& reservation,
        std::uint32_t source_index,World::StoredMutationWitness witness,Payload expected,Payload value) {
    if(!attached_ || !world_ || owner_tick_admitted_ || world_->is_tick_in_progress() ||
        non_fragment_barrier_pending() || microfragment_active() || !protected_motion_claims_.empty())
        return finish({Outcome::Fenced});
    if(world_->has_failed() || world_->object_shard_mutations_->exhausted()) return finish({Outcome::Quarantined});
    const auto& hold=registry_.fragment_hold();const auto& barrier=fragment_hold_barrier_;
    if(hold.stage!=FragmentHoldStage::Complete || hold.reservation!=reservation ||
        reservation.destination!=FragmentDestination::NativeDebris || reservation.world_incarnation!=world_incarnation_ ||
        world_->completed_tick_index()!=reservation.captured_tick || hold.world_credited_atoms ||
        hold.committed_atoms!=hold.capture.atoms.size() || !barrier.freeze_received || !barrier.geometry_received ||
        (fragment_placement_.stage!=FragmentPlacementBarrier::Stage::Empty &&
         fragment_placement_.stage!=FragmentPlacementBarrier::Stage::Retired)) return finish({Outcome::Stale});
    const auto* parent=registry_.find(reservation.source);const auto* physical=body(reservation.source);
    if(!parent || !physical || !physical->has_body || physical->geometry_pending || parent->geometry_dirty() ||
        physical->pose!=barrier.installed.pose || parent->payload_digest()!=barrier.installed.payload_digest ||
        parent->geometry().mask_digest!=barrier.installed.mask_digest ||
        parent->geometry().shape_digest!=barrier.installed.shape_digest) return finish({Outcome::Stale});
    const Payload empty{Material::Empty,0,0,200},brick{Material::RedBrick,0,0,200};
    const bool inserting=expected==empty&&value==brick,removing=expected==brick&&value==empty;
    if(!inserting&&!removing) return finish({Outcome::Unsupported});
    const auto atom=std::find_if(hold.capture.atoms.begin(),hold.capture.atoms.end(),
        [&](const auto& candidate){return candidate.source_index==source_index;});
    const auto& pose=barrier.source_pose;
    if(atom==hold.capture.atoms.end() || atom->payload!=brick || !hold.capture.source_bounds.width ||
        pose.rotation!=0 || pose.x!=std::floor(pose.x) || pose.y!=std::floor(pose.y)) return finish({Outcome::Stale});
    const auto x=static_cast<std::int64_t>(pose.x)+source_index%hold.capture.source_bounds.width;
    const auto y=static_cast<std::int64_t>(pose.y)+source_index/hold.capture.source_bounds.width;
    if(!resident(x,y) || world_->transient_obstacle_at(x,y) || inspect_world(x,y)!=expected ||
        !witness.available() || world_->stored_mutation_witness(x,y)!=witness) return finish({Outcome::Stale});
    if(inserting ? diagnostic_obstruction_.active :
        !diagnostic_obstruction_.active || diagnostic_obstruction_.transaction!=reservation.transaction ||
        diagnostic_obstruction_.generation!=reservation.generation || diagnostic_obstruction_.source_index!=source_index ||
        diagnostic_obstruction_.witness!=witness) return finish({Outcome::Stale});
    const auto result=write_authored_world_cell(x,y,value);
    if(result.outcome!=Outcome::Accepted) return result;
    if(inserting) diagnostic_obstruction_={true,reservation.transaction,reservation.generation,source_index,
        world_->stored_mutation_witness(x,y)};
    else diagnostic_obstruction_={};
    return result;
}
Result Coordinator::ignite(std::int64_t x, std::int64_t y) {
    auto p = inspect_world(x,y);
    if (!material_mechanical::shard_fuel(p.material)) return finish({Outcome::Unsupported});
    if (p.state_b!=0) return finish({Outcome::Accepted,{},0,Phase::Empty,"already burning; countdown preserved"});
    p.state_b = 240;
    return edit(x,y,p);
}
Result Coordinator::ignite_shard(Handle h, std::uint32_t cell) {
    if (paused()) return finish({Outcome::Fenced,h});
    auto* shard = registry_.find(h);
    if (!shard || !shard->chemistry_allowed() || cell >= shard->area()) return finish({Outcome::Stale,h});
    auto p = shard->payload(cell);
    if (!material_mechanical::shard_fuel(p.material)) return finish({Outcome::Unsupported,h});
    if (p.state_b!=0) return finish({Outcome::Accepted,h,0,shard->phase(),"already burning; countdown preserved"});
    p.state_b = 240;
    const auto result = shard->set_cell(cell,p,Role::Structural,world_->completed_tick_index());
    return finish({result,h});
}

Result Coordinator::erase_shard(const ShardEditRequest& r) {
    return act_on_shard(r, ShardAction::Erase);
}

Result Coordinator::act_on_shard(const ShardEditRequest& r, ShardAction action) {
    const auto fingerprint=edit_fingerprint(r, action);
    if (r.shard.session!=session_) return finish({Outcome::Retired,r.shard,r.sequence});
    if (const auto* previous=prior(r.sequence)) return previous->fingerprint==fingerprint ? previous->result
        : finish({Outcome::Stale,r.shard,r.sequence});
    if (r.sequence!=next_transaction_) return finish({r.sequence<next_transaction_ ? Outcome::Expired : Outcome::Stale,r.shard,r.sequence});
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return finish({Outcome::GenerationExhausted,r.shard,r.sequence});
    ++next_transaction_;
    const auto done=[&](Outcome result,const char* detail) {
        const auto* current=registry_.find(r.shard);
        return remember({result,r.shard,r.sequence,current ? current->phase() : Phase::Empty,detail},fingerprint);
    };
    if (paused() || (microfragment_active() && action!=ShardAction::Inspect)) return done(Outcome::Fenced,"material/physics installation barrier");
    auto* shard=registry_.find(r.shard);auto* b=body(r.shard);
    // Keep stale/refusal semantics; identify exactly which native witness
    // failed instead of misclassifying an uncertain material edit.
    if (!shard || !b || !b->has_body || shard->phase()!=Phase::Active)
        return done(Outcome::Stale, "no active installed shard body");
    if (r.cell>=shard->area())
        return done(Outcome::Stale, "shard cell outside owned inventory");
    if (r.body_generation!=b->body_generation)
        return done(Outcome::Stale, "body incarnation changed");
    if (r.geometry_revision!=shard->geometry().revision)
        return done(Outcome::Stale, "native geometry revision changed");
    if (r.geometry_revision!=shard->applied_physics_revision())
        return done(Outcome::Stale, "geometry not acknowledged by Rapier");
    if (r.pose_serial!=b->pose.pose_serial)
        return done(Outcome::Stale, "native applied pose serial changed");
    if (r.material_revision!=shard->material_revision())
        return done(Outcome::Stale, "native material revision changed");
    if (r.incarnation!=shard->schedule(r.cell).incarnation)
        return done(Outcome::Stale, "cell incarnation changed");
    if (r.expected!=shard->payload(r.cell))
        return done(Outcome::Stale, "exact cell material/state/temperature changed");
    if (r.capability_version!=kCapabilityVersion)
        return done(Outcome::Unsupported,"unsupported material capability version");
    if (action==ShardAction::Inspect)
        return done(Outcome::Accepted,"exact native owned-cell observation acknowledged; no mutation");
    if (action==ShardAction::Crumble && shard->counts().total()>crumble_cells_)
        return done(Outcome::Unsupported,"only a scrap crumbles; a larger piece stays a body or is laid");
    if (action==ShardAction::Lay || action==ShardAction::Crumble) {
        const auto prepared=prepare_reabsorption(r,true,action==ShardAction::Crumble);
        if (prepared==Outcome::Accepted) {
            pending_->action_fingerprint=fingerprint;
            return done(prepared,"settled body staged to be laid into the World; physical freeze acknowledgement required");
        }
        return done(prepared,"laying requires a body at rest on fixed ground with room for every one of its cells");
    }
    if (action==ShardAction::Reabsorb) {
        const auto prepared=prepare_reabsorption(r);
        if (prepared==Outcome::Accepted) {
            pending_->action_fingerprint=fingerprint;
            return done(prepared,"settled body staged for exact World handoff; physical freeze acknowledgement required");
        }
        return done(prepared,"settle requires a slow, lattice-aligned body and empty, fully resident destinations");
    }
    if (shard->role(r.cell)!=Role::Structural)
        return done(Outcome::Unsupported,"only explicitly owned structural cells admit erase");
    const auto tick=world_->completed_tick_index();
    if (action==ShardAction::Ignite) {
        auto payload=shard->payload(r.cell);
        if (!material_mechanical::shard_fuel(payload.material))
            return done(Outcome::Unsupported,"only witnessed Wood or its char can be ignited");
        if (payload.state_b!=0)
            return done(Outcome::Accepted,"already burning; countdown preserved");
        payload.state_b=240;
        return done(shard->set_cell(r.cell,payload,Role::Structural,tick),
            "exact native Wood ignition applied; inventory unchanged");
    }
    const auto previous_mass=shard->geometry().mass;
    const auto result=registry_.erase_structural(r.shard,r.cell,tick);
    if (result==Outcome::Capacity) return done(result,"ShapeLimit: exact post-cut geometry refused before material debit");
    if (result!=Outcome::Accepted) {
        if (result==Outcome::Quarantined) {
            if (shard->payload(r.cell).material==Material::Empty)
                ++accounting_.authored_destroyed[static_cast<std::uint16_t>(r.expected.material)];
            quarantined_=true;
        }
        return done(result,"structural erase preflight/commit refused");
    }
    ++accounting_.authored_destroyed[static_cast<std::uint16_t>(r.expected.material)];
    preserve_material_point_velocity(r.shard,previous_mass);
    b->geometry_pending=true;b->geometry_pending_tick=tick;b->geometry_pending_ns=now_ns();
    return done(Outcome::Accepted,"owned structural cell erased; exact geometry awaits physics acknowledgement");
}

BatchEditResult Coordinator::act_on_shard_batch(std::span<const ShardEditRequest> requests,
        ShardAction action, EditSelection selection) {
    BatchEditResult out;
    out.stats.requested_cells=static_cast<std::uint32_t>(std::min<std::size_t>(requests.size(),UINT32_MAX));
    if (requests.empty() || requests.size()>kMaximumEditCells || !valid_selection(selection) ||
        (action!=ShardAction::Erase && action!=ShardAction::Ignite)) {
        out.result=finish({requests.size()>kMaximumEditCells ? Outcome::Capacity : Outcome::Invalid,
            {},0,Phase::Empty,"bounded structural batch requires 1..4096 targets and a supported selection"});return out;
    }
    const auto& first=requests.front();
    std::uint64_t fingerprint=1469598103934665603ULL;
    hash_word(fingerprint,0x4241544348454449ULL);selection_fingerprint(fingerprint,selection);
    hash_word(fingerprint,requests.size());
    for (const auto& request:requests) hash_word(fingerprint,edit_fingerprint(request,action));
    if (first.shard.session!=session_) {out.result=finish({Outcome::Retired,first.shard,first.sequence});return out;}
    if (const auto* previous=prior(first.sequence)) {
        if (previous->fingerprint==fingerprint && previous->batch) {
            out.result=previous->result;out.stats=previous->batch_stats;out.replayed=true;return out;
        }
        out.result=finish({Outcome::Stale,first.shard,first.sequence});return out;
    }
    if (first.sequence!=next_transaction_) {
        out.result=finish({first.sequence<next_transaction_ ? Outcome::Expired : Outcome::Stale,first.shard,first.sequence});return out;
    }
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) {
        out.result=finish({Outcome::GenerationExhausted,first.shard,first.sequence});return out;
    }
    ++next_transaction_;
    strain_stands();++metrics_.batch_edits;metrics_.batch_requested_cells+=requests.size();
    const auto started=now_ns();
    const auto done=[&](Outcome outcome,const char* detail) {
        if (!out.stats.target_ns) out.stats.target_ns=now_ns()-started;
        const auto* current=registry_.find(first.shard);
        out.result=remember({outcome,first.shard,first.sequence,current ? current->phase() : Phase::Empty,detail},fingerprint);
        auto& slot=receipts_[first.sequence%receipts_.size()];slot.batch=true;slot.batch_stats=out.stats;
        metrics_.batch_changed_cells+=out.stats.changed_cells;metrics_.batch_geometry_rebuilds+=out.stats.geometry_rebuilds;
        metrics_.batch_target_ns+=out.stats.target_ns;metrics_.batch_mutation_ns+=out.stats.mutation_ns;
        metrics_.batch_geometry_ns+=out.stats.geometry_ns;
        return out;
    };
    if (paused() || (microfragment_active() && !micro_edit_dispatch_)) return done(Outcome::Fenced,"material/physics installation barrier");
    auto* shard=registry_.find(first.shard);auto* physical=body(first.shard);
    if (!shard || !physical || !physical->has_body || shard->phase()!=Phase::Active)
        return done(Outcome::Stale,"no active installed shard body");
    std::array<std::uint32_t,kMaximumEditCells> ordered{},selected{};
    for (std::size_t index=0;index<requests.size();++index) {
        const auto& r=requests[index];ordered[index]=static_cast<std::uint32_t>(index);
        if (r.shard!=first.shard || r.sequence!=first.sequence ||
            r.body_generation!=physical->body_generation ||
            r.geometry_revision!=shard->geometry().revision ||
            r.geometry_revision!=shard->applied_physics_revision() ||
            r.pose_serial!=physical->pose.pose_serial || r.material_revision!=shard->material_revision())
            return done(Outcome::Stale,"batch owner, body, geometry, material or pose witness changed");
        if (r.capability_version!=kCapabilityVersion)
            return done(Outcome::Unsupported,"unsupported material capability version");
        if (r.cell>=shard->area() || r.incarnation!=shard->schedule(r.cell).incarnation ||
            r.expected!=shard->payload(r.cell))
            return done(Outcome::Stale,"batch exact cell witness changed");
    }
    std::sort(ordered.begin(),ordered.begin()+requests.size(),[&](auto a,auto b) {return requests[a].cell<requests[b].cell;});
    std::uint32_t selected_count=0,last_cell=UINT32_MAX;
    const auto bounds=shard->bounds();
    for (std::size_t at=0;at<requests.size();++at) {
        const auto& r=requests[ordered[at]];
        if (r.cell==last_cell) continue;
        last_cell=r.cell;++out.stats.unique_cells;
        if (shard->role(r.cell)!=Role::Structural ||
            (selection.material_filter>=0 && static_cast<int>(r.expected.material)!=selection.material_filter) ||
            (action==ShardAction::Ignite && (!material_mechanical::shard_fuel(r.expected.material) || r.expected.state_b!=0))) continue;
        ++out.stats.eligible_cells;
        if (edit_selected(selection,bounds.x+r.cell%bounds.width,bounds.y+r.cell/bounds.width)) selected[selected_count++]=r.cell;
    }
    out.stats.islands_before=out.stats.islands_after=shard->geometry().islands;
    out.stats.target_ns=now_ns()-started;
    if (!selected_count) return done(Outcome::Accepted,"no eligible selected material; no geometry rebuild");
    const auto tick=world_->completed_tick_index();
    if (action==ShardAction::Ignite) {
        if (shard->material_revision()>UINT64_MAX-selected_count)
            return done(Outcome::GenerationExhausted,"batch material revision capacity");
        for (std::uint32_t at=0;at<selected_count;++at) {
            auto value=shard->payload(selected[at]);value.state_b=240;
            const auto admitted=shard->validate_cell_write(selected[at],value,Role::Structural,tick);
            if (admitted!=Outcome::Accepted) return done(admitted,"batch ignition preflight refused");
        }
        const auto mutation_start=now_ns();
        for (std::uint32_t at=0;at<selected_count;++at) {
            auto value=shard->payload(selected[at]);value.state_b=240;
            if (shard->set_cell(selected[at],value,Role::Structural,tick)!=Outcome::Accepted) {
                quarantined_=true;(void)registry_.quarantine(first.shard);
                out.stats.mutation_ns=now_ns()-mutation_start;
                return done(Outcome::Quarantined,"unexpected ignition commit failure; exact changed prefix retained");
            }
            ++out.stats.changed_cells;
        }
        out.stats.mutation_ns=now_ns()-mutation_start;
        return done(Outcome::Accepted,"bounded Wood ignition applied; existing combustion countdowns preserved");
    }
    const auto previous_mass=shard->geometry().mass;
    StructuralEditTiming timing;
    const auto outcome=registry_.erase_structural_batch(first.shard,
        std::span<const std::uint32_t>(selected.data(),selected_count),tick,&timing);
    out.stats.geometry_ns=timing.geometry_ns;out.stats.mutation_ns=timing.mutation_ns;
    if (outcome!=Outcome::Accepted && outcome!=Outcome::Quarantined)
        return done(outcome,"exact post-cut geometry or storage preflight refused before material debit");
    // Account only actual debits, including the defensive uncertain-commit path.
    for (std::size_t at=0;at<requests.size();++at) {
        const auto& r=requests[ordered[at]];
        if (at && r.cell==requests[ordered[at-1]].cell) continue;
        if (r.expected.material!=Material::Empty && shard->payload(r.cell).material==Material::Empty) {
            ++accounting_.authored_destroyed[static_cast<std::uint16_t>(r.expected.material)];
            ++out.stats.changed_cells;++out.stats.removed_cells;
        }
    }
    if (outcome==Outcome::Quarantined) {quarantined_=true;return done(outcome,"unexpected erase commit failure; exact debits retained");}
    out.stats.geometry_rebuilds=1;out.stats.islands_after=shard->geometry().islands;
    preserve_material_point_velocity(first.shard,previous_mass);
    physical->pose.sleeping=false;
    physical->geometry_pending=true;physical->geometry_pending_tick=tick;physical->geometry_pending_ns=now_ns();
    return done(Outcome::Accepted,"bounded structural edit applied; one exact geometry awaits physics acknowledgement");
}

BatchEditResult Coordinator::act_on_world_batch(std::uint64_t session,std::uint64_t sequence,
        std::uint64_t material_revision,std::span<const WorldEditTarget> targets,
        ShardAction action,EditSelection selection) {
    return act_on_world_batch_impl(session,sequence,material_revision,targets,action,selection,false);
}

BatchEditResult Coordinator::remove_world_supports(std::uint64_t session,std::uint64_t sequence,
        std::uint64_t material_revision,std::span<const WorldEditTarget> targets) {
    return act_on_world_batch_impl(session,sequence,material_revision,targets,ShardAction::Erase,{},true);
}

BatchEditResult Coordinator::act_on_world_batch_impl(std::uint64_t session,std::uint64_t sequence,
        std::uint64_t material_revision,std::span<const WorldEditTarget> targets,
        ShardAction action,EditSelection selection,bool support_withdrawal) {
    BatchEditResult out;
    out.stats.requested_cells=static_cast<std::uint32_t>(std::min<std::size_t>(targets.size(),UINT32_MAX));
    if (targets.empty() || targets.size()>kMaximumEditCells ||
        (support_withdrawal && targets.size()>256) || !valid_selection(selection) ||
        (action!=ShardAction::Erase && action!=ShardAction::Ignite && action!=ShardAction::Crumble)) {
        out.result=finish({targets.size()>kMaximumEditCells ? Outcome::Capacity : Outcome::Invalid,
            {},0,Phase::Empty,"bounded World batch requires 1..4096 targets and a supported selection"});return out;
    }
    std::uint64_t fingerprint=1469598103934665603ULL;
    hash_word(fingerprint,support_withdrawal ? 0x574f524c44535550ULL : 0x574f524c44424154ULL);
    hash_word(fingerprint,session);hash_word(fingerprint,sequence);
    hash_word(fingerprint,material_revision);hash_word(fingerprint,static_cast<std::uint8_t>(action));
    selection_fingerprint(fingerprint,selection);hash_word(fingerprint,targets.size());
    for (const auto& r:targets) {
        hash_word(fingerprint,static_cast<std::uint64_t>(r.x));hash_word(fingerprint,static_cast<std::uint64_t>(r.y));
        hash_word(fingerprint,r.witness);hash_word(fingerprint,static_cast<std::uint16_t>(r.expected.material));
        hash_word(fingerprint,r.expected.state_a);hash_word(fingerprint,r.expected.state_b);
        hash_word(fingerprint,static_cast<std::uint16_t>(r.expected.temperature));
    }
    if (session!=session_) {out.result=finish({Outcome::Retired,{},sequence});return out;}
    if (const auto* previous=prior(sequence)) {
        if (previous->fingerprint==fingerprint && previous->batch) {
            out.result=previous->result;out.stats=previous->batch_stats;out.replayed=true;return out;
        }
        out.result=finish({Outcome::Stale,{},sequence});return out;
    }
    if (sequence!=next_transaction_) {out.result=finish({sequence<next_transaction_ ? Outcome::Expired : Outcome::Stale,{},sequence});return out;}
    if (next_transaction_==UINT64_MAX) {out.result=finish({Outcome::GenerationExhausted,{},sequence});return out;}
    strain_stands();++next_transaction_;++metrics_.batch_edits;metrics_.batch_requested_cells+=targets.size();
    const auto started=now_ns();
    const auto done=[&](Outcome outcome,const char* detail) {
        if (!out.stats.target_ns) out.stats.target_ns=now_ns()-started;
        out.result=remember({outcome,{},sequence,Phase::Empty,detail},fingerprint);
        auto& slot=receipts_[sequence%receipts_.size()];slot.batch=true;slot.batch_stats=out.stats;
        metrics_.batch_changed_cells+=out.stats.changed_cells;metrics_.batch_target_ns+=out.stats.target_ns;
        metrics_.batch_mutation_ns+=out.stats.mutation_ns;
        return out;
    };
    if (paused() || microfragment_active() || owner_tick_admitted_ || world_->is_tick_in_progress() || world_->has_failed())
        return done(Outcome::Fenced,"material/physics installation barrier");
    if (world_->object_shard_mutations_->exhausted())
        return done(Outcome::GenerationExhausted,"World material witness generation exhausted");
    if (material_revision!=world_material_revision()) return done(Outcome::Stale,"World material revision changed");
    std::array<std::uint32_t,kMaximumEditCells> ordered{},selected{};
    for (std::size_t at=0;at<targets.size();++at) {
        const auto& r=targets[at];ordered[at]=static_cast<std::uint32_t>(at);
        if (!resident(r.x,r.y)) return done(Outcome::NotResident,"World batch crosses residency boundary");
        // A failing column is nearly always touched by something. A body's
        // conservative raster shares contact cells with hard terrain without
        // owning them, and the next plan moves the powder out of its way.
        const bool taken=action==ShardAction::Crumble ? immutable_occupied(r.x,r.y) : !support_withdrawal && protected_world_edit(r.x,r.y);
        if (owned_material_at(r.x,r.y) || taken)
            return done(Outcome::DestinationUnavailable,"World batch intersects protected physical or visible material ownership");
        if (support_withdrawal) {
            // This is removal of an actual inert World support, not permission
            // to paint through an accepted body or dispose another owner's cell.
            if (r.expected!=Payload{Material::Wall,0,0,config_.limits.ambient_temperature})
                return done(Outcome::Unsupported,"support withdrawal requires unchanged ambient World Wall");
            const auto claim=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                std::pair{r.y,r.x},[](const auto& c,const auto& key){return std::pair{c.y,c.x}<key;});
            if (immutable_occupied(r.x,r.y) ||
                (claim!=protected_motion_claims_.end() && claim->x==r.x && claim->y==r.y))
                return done(Outcome::DestinationUnavailable,"support withdrawal intersects another physical owner");
        }
        if (world_witness(r.x,r.y)!=r.witness || inspect_world(r.x,r.y)!=r.expected)
            return done(Outcome::Stale,"World cell witness changed");
    }
    std::sort(ordered.begin(),ordered.begin()+targets.size(),[&](auto a,auto b) {
        return targets[a].y<targets[b].y || (targets[a].y==targets[b].y && targets[a].x<targets[b].x);
    });
    std::uint32_t selected_count=0;
    for (std::size_t at=0;at<targets.size();++at) {
        const auto& r=targets[ordered[at]];
        if (at && r.x==targets[ordered[at-1]].x && r.y==targets[ordered[at-1]].y) continue;
        ++out.stats.unique_cells;
        if (r.expected.material==Material::Empty ||
            (selection.material_filter>=0 && static_cast<int>(r.expected.material)!=selection.material_filter) ||
            (action==ShardAction::Crumble && material_mechanical::crumb(r.expected.material)==Material::Empty) ||
            (action==ShardAction::Ignite && (!material_mechanical::shard_fuel(r.expected.material) || r.expected.state_b!=0))) continue;
        ++out.stats.eligible_cells;
        if (edit_selected(selection,r.x,r.y)) selected[selected_count++]=ordered[at];
    }
    out.stats.target_ns=now_ns()-started;
    if (!selected_count) return done(Outcome::Accepted,"no eligible selected World material");
    // edit() can dirty both the tuple and its temperature. Erasure changes at
    // most one topology class per selected coordinate; ignition changes none.
    // Every slot already resides in the fixed journal, so no queue allocation
    // or additional capacity is needed after this generation preflight.
    if (!world_->object_shard_mutations_->can_observe(2ULL*selected_count,
            action==ShardAction::Ignite ? 0 : selected_count))
        return done(Outcome::GenerationExhausted,"World batch would exhaust material witness generations");
    const auto mutation_start=now_ns();
    for (std::uint32_t at=0;at<selected_count;++at) {
        const auto& r=targets[selected[at]];
        auto value=action==ShardAction::Erase ? Payload{Material::Empty,0,0,config_.limits.ambient_temperature} : r.expected;
        if (action==ShardAction::Ignite) value.state_b=240;
        if (action==ShardAction::Crumble) {
            const auto at=static_cast<std::uint64_t>(r.y-config_.world_bounds.y)*config_.world_bounds.width+static_cast<std::uint64_t>(r.x-config_.world_bounds.x);
            const auto retained=material_mechanical::retained_after_blast(r.expected.material,r.x,r.y);
            if (retained!=Material::Empty) value={retained,0,0,r.expected.temperature};
            else if (survives(RubbleCause::Cut,at)) value={material_mechanical::crumb(r.expected.material),material_mechanical::crumb_origin(r.expected.material),material_mechanical::crumb_state(r.expected.material),r.expected.temperature};
            else {value={Material::Empty,0,0,config_.limits.ambient_temperature};++metrics_.rubble_lost;}
        }
        const auto material=static_cast<std::uint16_t>(r.expected.material);
        const auto accounted_before=accounting_.authored_destroyed[material];
        Outcome committed=Outcome::Quarantined;
        try {committed=support_withdrawal || action==ShardAction::Crumble ? write_authored_world_cell(r.x,r.y,value).outcome : edit(r.x,r.y,value).outcome;}
        catch (...) {
            // Even an unexpected exception after the tuple debit must retain
            // the actual prefix and cannot escape as a no-effect refusal.
        }
        const auto actual=inspect_world(r.x,r.y);
        if (actual!=r.expected) ++out.stats.changed_cells;
        if (action==ShardAction::Erase && actual.material==Material::Empty) {
            ++out.stats.removed_cells;
            // edit() normally books this debit itself. A failure between its
            // World write and ledger update must still account it exactly once.
            if (accounting_.authored_destroyed[material]==accounted_before)
                ++accounting_.authored_destroyed[material];
        }
        if (committed!=Outcome::Accepted || actual!=value) {
            quarantined_=true;out.stats.mutation_ns=now_ns()-mutation_start;
            return done(Outcome::Quarantined,"unexpected World commit failure; actual prefix accounted");
        }
    }
    out.stats.mutation_ns=now_ns()-mutation_start;
    return done(Outcome::Accepted,support_withdrawal ?
        "witnessed World supports removed; actual terrain installation and physical wake required" :
        "bounded World edit applied under one exclusive owner transaction");
}

bool Coordinator::owned_material_at(std::int64_t x,std::int64_t y) const noexcept {
    for (const auto& b:bodies_) {
        const auto* shard=registry_.find(b.shard);
        if (!shard || !shard->owns_inventory()) continue;
        const auto local=contact::to_local(contact::frame(contact_pose(b.pose)),
            {static_cast<double>(x)+.5,static_cast<double>(y)+.5});
        const auto bounds=shard->bounds();
        if (local.x<0 || local.y<0 || local.x>=bounds.width || local.y>=bounds.height) continue;
        const auto cell=static_cast<std::uint32_t>(std::floor(local.y))*bounds.width+
            static_cast<std::uint32_t>(std::floor(local.x));
        if (shard->occupied(cell)) return true;
    }
    return false;
}

bool Coordinator::pending_conflict(Bounds bounds) const noexcept {
    for (const auto& explosion:world_->pending_explosions_)
        if (explosion.x+explosion.radius>=bounds.x && explosion.x-explosion.radius<bounds.x+bounds.width &&
            explosion.y+explosion.radius>=bounds.y && explosion.y-explosion.radius<bounds.y+bounds.height) return true;
    return false;
}

// The same cell of the same piece always meets the same fate, on any machine.
bool Coordinator::survives(RubbleCause cause,std::uint64_t cell) const noexcept {
    const auto keep=rubble_keep_[static_cast<std::size_t>(cause)];
    if (keep>=100U) return true;
    auto mixed=cell+0x9e3779b97f4a7c15ULL*(static_cast<std::uint64_t>(cause)+1U);
    mixed=(mixed^(mixed>>30U))*0xbf58476d1ce4e5b9ULL;mixed=(mixed^(mixed>>27U))*0x94d049bb133111ebULL;
    return (mixed^(mixed>>31U))%100U<keep;
}

// An island too small to be worth a body never becomes one. Its cells turn to
// rubble in place, cell for cell, and are let go into the World like any other
// product of the piece, wherever each of them then is.
Outcome Coordinator::shed_island(Handle handle) {
    auto* shard=registry_.find(handle);auto* physical=body(handle);
    if (!shard || !physical || !physical->has_body || physical->geometry_pending || paused()) return Outcome::Busy;
    FragmentCapture island;
    const auto tick=world_->completed_tick_index();
    if (const auto captured=registry_.capture_fragment(handle,tick,island);captured!=Outcome::Accepted) return captured;
    const auto rubble=[](const Payload& before) {
        return Payload{material_mechanical::crumb(before.material),material_mechanical::crumb_origin(before.material),material_mechanical::crumb_state(before.material),before.temperature};
    };
    const auto own=[&](const FragmentAtom& atom) {
        return static_cast<std::size_t>(island.bounds.y-shard->bounds().y+atom.local_index/island.bounds.width)*shard->bounds().width+
            static_cast<std::size_t>(island.bounds.x-shard->bounds().x+atom.local_index%island.bounds.width);
    };
    std::uint32_t solid=0;
    for (const auto& atom:island.atoms) {
        if (atom.role==Role::Cargo) return Outcome::Unsupported; // Lodged material keeps its pocket.
        if (atom.role!=Role::Structural) continue;
        if (++solid>shed_cells_ || material_mechanical::crumb(atom.payload.material)==Material::Empty ||
            shard->validate_cell_write(own(atom),rubble(atom.payload),Role::Product,tick)!=Outcome::Accepted) return Outcome::Unsupported;
    }
    if (!solid) return Outcome::Unsupported;
    const auto mass=shard->geometry().mass;
    for (const auto& atom:island.atoms) if (atom.role==Role::Structural) {
        const bool kept=survives(RubbleCause::Shed,own(atom)+handle.id*0x100000000ULL);
        const auto after=kept ? rubble(atom.payload) : Payload{Material::Empty,0,0,atom.payload.temperature};
        if (!kept) ++metrics_.rubble_lost;
        if (shard->set_cell(own(atom),after,kept ? Role::Product : Role::Empty,tick)!=Outcome::Accepted) {quarantined_=true;(void)registry_.quarantine(handle);return Outcome::Quarantined;}
        record_transition(atom.payload,after,false);
    }
    if (registry_.rebuild_geometry(handle,tick)!=Outcome::Accepted) {quarantined_=true;(void)registry_.quarantine(handle);return Outcome::Quarantined;}
    preserve_material_point_velocity(handle,mass);
    physical->geometry_pending=true;physical->geometry_pending_tick=tick;physical->geometry_pending_ns=now_ns();
    ++metrics_.shed_islands;metrics_.shed_cells+=solid;
    return Outcome::Accepted;
}

std::uint32_t Coordinator::blast_pieces(double x,double y,double radius) {
    if (paused() || microfragment_active() || !(radius>0) || radius>256) return 0;
    const auto tick=world_->completed_tick_index();
    std::uint32_t broken=0;
    std::vector<std::uint32_t> cells;std::vector<Payload> before;
    for (auto& physical:bodies_) {
        auto* shard=registry_.find(physical.shard);
        if (!shard || !shard->owns_inventory() || !physical.has_body || physical.geometry_pending || shard->phase()!=Phase::Active) continue;
        const auto centre=contact::to_local(contact::frame(contact_pose(physical.pose)),{x,y});
        const auto bounds=shard->bounds();
        const auto low=[&](double at) {return static_cast<std::int64_t>(std::floor(std::max(0.0,at-radius)));};
        const auto high=[&](double at,std::int64_t size) {return std::min<std::int64_t>(size,static_cast<std::int64_t>(std::ceil(at+radius))+1);};
        cells.clear();before.clear();
        for (auto cy=low(centre.y);cy<high(centre.y,bounds.height);++cy) for (auto cx=low(centre.x);cx<high(centre.x,bounds.width);++cx) {
            const auto dx=static_cast<double>(cx)+.5-centre.x,dy=static_cast<double>(cy)+.5-centre.y;
            const auto cell=static_cast<std::uint32_t>(cy*bounds.width+cx);
            if (dx*dx+dy*dy>radius*radius || !shard->structural(cell) || cells.size()==kMaximumEditCells) continue;
            const auto was=shard->payload(cell);
            const Payload after{material_mechanical::crumb(was.material),material_mechanical::crumb_origin(was.material),material_mechanical::crumb_state(was.material),was.temperature};
            if (after.material==Material::Empty || shard->validate_cell_write(cell,after,Role::Product,tick)!=Outcome::Accepted) continue;
            cells.push_back(cell);before.push_back(was);
        }
        if (cells.empty()) continue;
        const auto mass=shard->geometry().mass;
        // Refused whole if what is left would be too intricate a shape.
        const auto erased=registry_.erase_structural_batch(physical.shard,cells,tick);
        if (erased==Outcome::Quarantined) {quarantined_=true;return broken;}
        if (erased!=Outcome::Accepted) continue;
        for (std::size_t at=0;at<cells.size();++at) {
            const auto& was=before[at];
            const bool kept=survives(RubbleCause::Cut,cells[at]+physical.shard.id*0x100000000ULL);
            const Payload after=kept ? Payload{material_mechanical::crumb(was.material),material_mechanical::crumb_origin(was.material),material_mechanical::crumb_state(was.material),was.temperature} :
                Payload{Material::Empty,0,0,config_.limits.ambient_temperature};
            if (!kept) ++metrics_.rubble_lost;
            else if (shard->set_cell(cells[at],after,Role::Product,tick)!=Outcome::Accepted) {
                quarantined_=true;(void)registry_.quarantine(physical.shard);return broken;
            }
            record_transition(was,after,false);
        }
        broken+=static_cast<std::uint32_t>(cells.size());
        preserve_material_point_velocity(physical.shard,mass);
        physical.pose.sleeping=false;
        physical.geometry_pending=true;physical.geometry_pending_tick=tick;physical.geometry_pending_ns=now_ns();
    }
    if (broken) strain_stands();
    return broken;
}

Outcome Coordinator::shed_component(std::uint32_t root) {
    const auto& candidate=discovery_->candidate(root);
    if (!candidate.valid || candidate.reason!=AdmissionReason::Ready) return Outcome::Stale;
    // A body-sized candidate will walk its bounds during capture.
    if (candidate.cells>shed_cells_) return Outcome::Unsupported;
    if (!discovery_->members(root,component_)) return Outcome::Stale;
    const auto b=config_.world_bounds;
    for (const auto at:component_) {
        const auto x=b.x+at%b.width,y=b.y+at/b.width;const auto p=inspect_world(x,y);
        if (!material_mechanical::structural_capture_eligible(p) || capture_blocked(x,y) ||
            material_mechanical::crumb(p.material)==Material::Empty) return Outcome::Unsupported;
    }
    for (const auto at:component_) {
        const auto x=b.x+at%b.width,y=b.y+at/b.width;const auto p=inspect_world(x,y);
        const bool kept=survives(RubbleCause::Shed,at);if (!kept) ++metrics_.rubble_lost;
        if (write_authored_world_cell(x,y,kept ? Payload{material_mechanical::crumb(p.material),material_mechanical::crumb_origin(p.material),material_mechanical::crumb_state(p.material),p.temperature} :
                Payload{Material::Empty,0,0,p.temperature}).outcome!=Outcome::Accepted) {
            quarantined_=true;return Outcome::Quarantined;
        }
    }
    ++metrics_.shed_islands;metrics_.shed_cells+=component_.size();
    return Outcome::Accepted;
}

Outcome Coordinator::capture_component(std::uint32_t root) {
    ScopedTime preparing{metrics_.capture_prepare_ns};
    const auto& candidate = discovery_->candidate(root);
    if (!candidate.valid || candidate.reason != AdmissionReason::Ready ||
        !discovery_->members(root,component_)) return Outcome::Stale;
    const auto w = config_.world_bounds.width;
    const auto b = config_.world_bounds;
    const bool original=config_.original_initial.has_value() && world_->completed_tick_index()==0;
    if (original) {
        const auto& fixture=*config_.original_initial;
        if (component_.size()!=fixture.indices.size() ||
            !std::is_permutation(component_.begin(),component_.end(),fixture.indices.begin()))
            return Outcome::Unsupported;
        for (auto at:component_) {
            if (inspect_world(b.x+at%w,b.y+at/w)!=Payload{fixture.material,0,0,200})
                return Outcome::Unsupported;
        }
    }
    // One Empty ring provides spatial product carriers without changing the
    // stable lattice origin as structural edges erode.
    Bounds bounds{b.x+candidate.min_x-1,b.y+candidate.min_y-1,
        static_cast<std::uint16_t>(candidate.max_x-candidate.min_x+3),
        static_cast<std::uint16_t>(candidate.max_y-candidate.min_y+3)};
    if (pending_conflict(bounds)) return Outcome::PendingEvent;
    // Transient occupancy and payload can change without a connectivity edit.
    // Refuse before acquiring staging so repeated live admission never churns
    // carrier allocations; other complete candidates remain selectable.
    // Use the existing max_area staging buffer for the preflight. Registry
    // reservation has no World callback. The later solver acknowledgement
    // still revalidates the live payload, obstruction and witness of every cell.
    pending_->cells.clear();
    for (const auto at:component_) {
        const auto x=b.x+at%w,y=b.y+at/w;const auto p=inspect_world(x,y);
        if (!material_mechanical::structural_capture_eligible(p) || capture_blocked(x,y))
            return Outcome::Unsupported;
        const auto local=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+x-bounds.x);
        pending_->cells.push_back({x,y,local,p,world_->object_shard_mutations_->witness(x,y)});
    }
    return prepare_capture(bounds,root,original,false);
}

Result Coordinator::prepare_foreground(Bounds footprint, Material material) {
    if (!attached_ || !world_ || owner_tick_admitted_ || world_->is_tick_in_progress() ||
        !world_->completed_tick_index() || microfragment_active()) return finish({Outcome::Fenced});
    if (quarantined_ || world_->has_failed() || world_->object_shard_mutations_->exhausted())
        return finish({Outcome::Quarantined});
    if (paused()) return finish({Outcome::Busy});
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return finish({Outcome::GenerationExhausted});
    if (!footprint.width || !footprint.height || footprint.area()>16384 ||
        !material_mechanical::structural_supported(material)) return finish({Outcome::Unsupported});
    const auto b=config_.world_bounds;
    if (!resident(footprint.x,footprint.y) || footprint.x<=b.x || footprint.y<=b.y ||
        footprint.x+footprint.width>=b.x+b.width || footprint.y+footprint.height>=b.y+b.height)
        return finish({Outcome::NotResident});
    // Retain the same one-cell product lattice as a Play member. Only the
    // authored interior has material or collision and must be completely clear.
    const Bounds bounds{footprint.x-1,footprint.y-1,static_cast<std::uint16_t>(footprint.width+2),
        static_cast<std::uint16_t>(footprint.height+2)};
    if (bounds.area()>config_.limits.max_area ||
        std::none_of(bodies_.begin(),bodies_.end(),[](const BodyView& slot){return !slot.shard.id;}))
        return finish({Outcome::Capacity});
    if (pending_conflict(bounds)) return finish({Outcome::PendingEvent});
    pending_->cells.clear();
    for (auto y=footprint.y;y<footprint.y+footprint.height;++y) {
        for (auto x=footprint.x;x<footprint.x+footprint.width;++x) {
            if (world_->stored_material(x,y)!=Material::Empty || protected_world_edit(x,y) || immutable_occupied(x,y))
                return finish({Outcome::DestinationUnavailable});
            const auto local=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+x-bounds.x);
            pending_->cells.push_back({x,y,local,{material},world_witness(x,y)});
        }
    }
    const auto outcome=prepare_capture(bounds,ComponentDiscovery::kNone,false,true);
    if (outcome!=Outcome::Accepted) return finish({outcome});
    return finish({outcome,pending_->shard,pending_->transaction,Phase::Prepared,"foreground awaiting body reservation"});
}

Outcome Coordinator::prepare_capture(Bounds bounds,std::uint32_t root,bool original,bool foreground) {
    Handle handle;
    const auto seeding=now_ns();
    const auto tick=world_->completed_tick_index();
    const auto prepared = registry_.prepare(bounds,tick,handle);
    if (prepared != Outcome::Accepted) return prepared;
    auto* shard = registry_.find(handle);
    pending_->terrain.clear(); pending_->acknowledgements = {};
    for (const auto& cell:pending_->cells) {
        const auto seeded=original ? registry_.seed_original_structural(handle,cell.local,cell.payload) :
            shard->write_cell(cell.local,cell.payload,Role::Structural,tick,false,false);
        if (seeded != Outcome::Accepted) {
            (void)registry_.cancel_precommit(handle); return Outcome::Capacity;
        }
    }
    const auto geometry=now_ns();
    metrics_.capture_seed_ns+=geometry-seeding;
    // Ready membership is one complete four-connected frontier. Only grounded
    // labels can be shared by unrelated parts and those cannot be admitted.
    // The one-cell padding adds no members. Subsequent edits invalidate this
    // certificate through the usual Shard::write_cell path.
    shard->known_islands_=1;
    // All inputs are immutable until the barrier. The three outputs are
    // disjoint: geometry and its private scratch, the payload digest cache,
    // and surface bits. World debit and solver activation still happen later.
    struct Preparation {
        Coordinator* owner;
        Shard* shard;
        Outcome ready{Outcome::Stale};
    } work{this,shard};
    const auto prepare=[](void* context,std::size_t job) noexcept {
        auto& part=*static_cast<Preparation*>(context);
        if (job==0) (void)part.shard->payload_digest();
        else if (job==1) part.ready=part.owner->registry_.finish_preparation(part.shard->handle());
        else for (const auto& cell:part.owner->pending_->cells) part.shard->refresh_surface(cell.local);
    };
    if (original || shard->area()<12288 || !world_->run_owner_tasks(3,&work,prepare)) {
        if (!original) prepare(&work,2);
        prepare(&work,1);
    }
    const auto ready=work.ready;
    if (ready==Outcome::Accepted && !structure_.empty() && !pending_->cells.empty()) {
        // Canonical row-major material cell, never the empty padding or the
        // reusable solver handle. A foreground box can override the region.
        const auto& first=pending_->cells.front();
        const auto rule=foreground ? structure_.foreground(first.x,first.y,first.payload.material)
                                   : structure_.body(first.x,first.y,first.payload.material);
        shard->tuning_={rule.mass,rule.com_x,rule.com_y,rule.inertia};
        shard->tuning_.apply(shard->geometry_.mass);
    }
    if (ready != Outcome::Accepted) {
        (void)registry_.cancel_precommit(handle);
        if (ready == Outcome::Capacity && !foreground) discovery_->refuse(root,AdmissionReason::ShapeLimit);
        return ready;
    }
    pending_->present = true; pending_->reabsorption=false;pending_->world_committed=false;
    pending_->foreground=foreground;
    pending_->shard = handle; pending_->source_parent={};
    pending_->transaction = next_transaction_++;
    pending_->payload_digest = shard->payload_digest(); pending_->captured_tick = tick;
    metrics_.capture_geometry_ns+=now_ns()-geometry;
    pending_->watch_incarnation = world_->object_shard_mutations_->incarnation();
    pending_->watch_revision = world_->object_shard_mutations_->revision();
    auto slot = std::find_if(bodies_.begin(), bodies_.end(), [](const auto& body) { return body.shard.id == 0; });
    if (slot == bodies_.end()) { (void)registry_.cancel_precommit(handle); pending_->present=false; return Outcome::Capacity; }
    *slot = {}; slot->shard=handle; slot->transaction=pending_->transaction; slot->body_generation=handle.generation;
    slot->pose={handle,handle.generation,shard->geometry().revision,0,static_cast<double>(bounds.x),static_cast<double>(bounds.y)};
    if (original) {
        const auto& f=*config_.original_initial;
        const auto dx=static_cast<double>(bounds.x-f.origin_x),dy=static_cast<double>(bounds.y-f.origin_y);
        const auto c=std::cos(f.angle),s=std::sin(f.angle);
        slot->pose.x=static_cast<double>(f.origin_x)+c*dx-s*dy;
        slot->pose.y=static_cast<double>(f.origin_y)+s*dx+c*dy;
        slot->pose.rotation=f.angle; slot->pose.vx=f.vx; slot->pose.vy=f.vy;
        slot->pose.angular_velocity=f.omega;
    }
    slot->previous_pose=slot->pose;
    pause_started_ns_=now_ns(); pause_calls_=0;
    return Outcome::Accepted;
}

Outcome Coordinator::inspect_fragment(Handle parent_handle, FragmentCandidate& result) {
    result={};
    if (!attached_ || !world_) return Outcome::Unsupported;
    if (paused() || owner_tick_admitted_ || world_->is_tick_in_progress()) return Outcome::Busy;
    if (world_->has_failed() || world_->completed_tick_index()==0 ||
        world_->object_shard_mutations_->exhausted()) return Outcome::Quarantined;
    const auto* parent=registry_.find(parent_handle); const auto* physical=body(parent_handle);
    if (!parent || !physical || !physical->has_body ||
        physical->pose.shard!=parent_handle || physical->pose.body_generation!=physical->body_generation ||
        physical->pose.geometry_revision!=parent->geometry().revision) return Outcome::Stale;
    FragmentCandidate candidate;
    const auto ready=registry_.capture_fragment(parent_handle,world_->completed_tick_index(),candidate.capture);
    if (ready!=Outcome::Accepted) return ready;
    candidate.watch_incarnation=world_->object_shard_mutations_->incarnation();
    candidate.watch_revision=world_->object_shard_mutations_->revision();
    candidate.composition=accepted_composition_;
    candidate.parent_pose=physical->pose; candidate.parent_mass=parent->geometry().mass;
    candidate.proposed_pose=physical->pose;
    candidate.proposed_pose.shard={}; candidate.proposed_pose.body_generation=0;
    candidate.proposed_pose.geometry_revision=0; candidate.proposed_pose.pose_serial=0;
    const auto dx=static_cast<double>(candidate.capture.bounds.x-parent->bounds().x);
    const auto dy=static_cast<double>(candidate.capture.bounds.y-parent->bounds().y);
    const auto cs=std::cos(physical->pose.rotation),sn=std::sin(physical->pose.rotation);
    candidate.proposed_pose.x+=cs*dx-sn*dy; candidate.proposed_pose.y+=sn*dx+cs*dy;
    const auto com_dx=dx+candidate.capture.mass.com_x-candidate.parent_mass.com_x;
    const auto com_dy=dy+candidate.capture.mass.com_y-candidate.parent_mass.com_y;
    const auto world_dx=cs*com_dx-sn*com_dy,world_dy=sn*com_dx+cs*com_dy;
    candidate.proposed_pose.vx-=physical->pose.angular_velocity*world_dy;
    candidate.proposed_pose.vy+=physical->pose.angular_velocity*world_dx;
    result=std::move(candidate);
    return Outcome::Accepted;
}

Outcome Coordinator::prepare_original_compact(Handle source,FragmentCandidate& candidate,FragmentReservation& result) {
    result={};candidate={};
    if (!attached_ || !world_ || !config_.original_initial || world_->completed_tick_index()!=0 ||
        world_->is_tick_in_progress() || world_->has_failed() || paused() || owner_tick_admitted_ ||
        microfragment_active() || m4_owner_readback().active_count!=1 || next_transaction_==UINT64_MAX)
        return Outcome::Fenced;
    const auto* physical=body(source);
    if (!physical || !physical->has_body || physical->geometry_pending || physical->pose.pose_serial!=0)
        return Outcome::Stale;
    const auto captured=registry_.capture_original_whole(source,candidate.capture);
    if (captured!=Outcome::Accepted) return captured;
    const auto& fixture=*config_.original_initial;
    if (candidate.capture.atoms.size()!=fixture.indices.size()) return Outcome::Stale;
    for (const auto& a:candidate.capture.atoms) {
        const auto x=candidate.capture.bounds.x+a.local_index%candidate.capture.bounds.width;
        const auto y=candidate.capture.bounds.y+a.local_index/candidate.capture.bounds.width;
        const auto at=static_cast<std::uint32_t>(y*config_.world_bounds.width+x);
        if (std::find(fixture.indices.begin(),fixture.indices.end(),at)==fixture.indices.end() ||
            a.payload!=Payload{fixture.material,0,0,200}) return Outcome::Stale;
    }
    const auto domain=microfragment_domain();
    if (domain!=Outcome::Accepted) return domain;
    std::array<Rect,kMicrofragmentShapes> cover{};std::uint32_t count{};
    // Exact-original compact qualification must preserve the canonical
    // full-body row decomposition, not merely the same occupied cell set.
    // Production compact preparation uses the same restriction. Transposed
    // exact-union covers remain historical geometry controls; their changed
    // contact manifolds have no coherent-body physical admission.
    const auto geometry=microfragment_detail::row_run_cover(candidate.capture,cover,count);
    if (geometry!=Outcome::Accepted) return geometry;
    if (pending_conflict(config_.world_bounds) || !ingress_fences_.empty() || !exposures_.empty() ||
        !world_->transient_composition_current(accepted_composition_)) return Outcome::Fenced;
    candidate.parent_pose=physical->pose;candidate.proposed_pose=physical->pose;
    candidate.parent_mass=candidate.capture.mass;
    candidate.watch_incarnation=world_->object_shard_mutations_->incarnation();
    candidate.watch_revision=world_->object_shard_mutations_->revision();
    candidate.composition=accepted_composition_;
    micro_slot_occupancy_[0].reserve(kMicrofragmentAtoms*9U);
    micro_occupancy_.reserve(kMicrofragmentTotalAtoms*9U);
    micro_composed_immutable_.reserve(immutable_occupancy_.capacity());
    const auto reserved=registry_.reserve_fragment_hold(FragmentCapture(candidate.capture),next_transaction_,
        candidate.composition.revision,candidate.composition.world_token,result,FragmentDestination::Microfragment);
    if (reserved!=Outcome::Accepted) return reserved;
    ++next_transaction_;
    fragment_hold_barrier_={};fragment_hold_barrier_.source_pose=physical->pose;
    fragment_hold_barrier_.destination_pose=physical->pose;fragment_hold_barrier_.composition=candidate.composition;
    fragment_hold_barrier_.watch_incarnation=candidate.watch_incarnation;
    fragment_hold_barrier_.watch_revision=candidate.watch_revision;
    return Outcome::Accepted;
}

Outcome Coordinator::admit_original_compact(const MicrofragmentInstallation& installation,const FragmentPhysicalReceipt& frozen) {
    const auto& hold=registry_.fragment_hold_;
    const auto& barrier=fragment_hold_barrier_;
    const auto& o=installation.observation;
    const auto& r=installation.reservation;
    if (!config_.original_initial || !attached_ || !world_ || quarantined_ || world_->has_failed() ||
        world_->is_tick_in_progress() || world_->completed_tick_index()!=0 || owner_tick_admitted_ ||
        hold.stage!=FragmentHoldStage::Reserved || hold.reservation!=r || r.micro_slot!=0 ||
        r.destination!=FragmentDestination::Microfragment || frozen.reservation!=r ||
        frozen.kind!=FragmentPhysicalKind::SourceFrozen || frozen.completed_tick!=0 || !frozen.resource_id ||
        frozen.pose!=barrier.source_pose || o.completed_tick!=0 || o.physics_step!=0 ||
        world_->object_shard_mutations_->incarnation()!=barrier.watch_incarnation ||
        world_->object_shard_mutations_->revision()!=barrier.watch_revision ||
        !world_->transient_composition_current(barrier.composition)) return Outcome::Stale;
    auto* physical=body(r.source);const auto* parent=registry_.find(r.source);
    if (!physical || !physical->has_body || physical->geometry_pending || physical->pose!=frozen.pose ||
        !parent || parent->payload_digest()!=frozen.payload_digest ||
        parent->geometry().mask_digest!=frozen.mask_digest || parent->geometry().shape_digest!=frozen.shape_digest ||
        registry_.validate_fragment_capture(hold.capture,0)!=Outcome::Accepted) return Outcome::Stale;
    if (!o.resource.resource_id || !o.resource.space_id || !o.resource.owner_generation ||
        o.resource.resource_id==frozen.resource_id || o.resource.destination_generation!=r.generation ||
        o.transaction!=r.transaction || o.reservation_generation!=r.generation ||
        o.component_digest!=hold.capture.component_digest || o.geometry_revision!=kMicrofragmentGeometryRevision ||
        !o.pose_serial || !microfragment_detail::finite(o) ||
        !microfragment_detail::exact_geometry(hold.capture,installation)) return Outcome::Invalid;
    const auto& pose=barrier.destination_pose;
    if (!microfragment_detail::close(o.x,pose.x) || !microfragment_detail::close(o.y,pose.y) ||
        !microfragment_detail::close(std::remainder(o.rotation-pose.rotation,6.283185307179586),0.) ||
        !microfragment_detail::close(o.vx,pose.vx) || !microfragment_detail::close(o.vy,pose.vy) ||
        !microfragment_detail::close(o.angular_velocity,pose.angular_velocity)) return Outcome::Stale;
    const auto domain=microfragment_domain();if (domain!=Outcome::Accepted) return domain;
    const auto projected=build_microfragment_mask(hold.capture,o,0);
    if (projected!=Outcome::Accepted) return projected;
    // The source has been independently observed detached; the replacement
    // raw RID is installed but not authoritative. Recompose once, not a tick.
    physical->has_body=false;
    const auto mask=rebuild_mask(false);
    if (mask!=Outcome::Accepted) {
        physical->has_body=true;
        if (mask==Outcome::Quarantined) {quarantined_=true;return mask;}
        micro_slot_occupancy_[0].clear();(void)merge_microfragment_occupancy();
        return mask;
    }
    const auto credited=registry_.credit_original_compact(installation);
    if (credited!=Outcome::Accepted) {
        // A mask has committed: hold the real source inventory and destination
        // resource, never replay or manufacture a successful transfer.
        quarantined_=true;return Outcome::Quarantined;
    }
    *physical={};fragment_hold_barrier_={};
    return Outcome::Accepted;
}

Outcome Coordinator::prepare_fragment_hold(Handle parent_handle,FragmentReservation& result) {
    return prepare_grid_fragment_hold(parent_handle,result,FragmentDestination::ReferenceHold);
}

Outcome Coordinator::prepare_native_debris_hold(Handle parent_handle,FragmentReservation& result) {
    return prepare_grid_fragment_hold(parent_handle,result,FragmentDestination::NativeDebris);
}

Outcome Coordinator::prepare_grid_fragment_hold(Handle parent_handle,FragmentReservation& result,
        FragmentDestination destination) {
    result={};
    const bool native_debris=destination==FragmentDestination::NativeDebris;
    if (!native_debris && destination!=FragmentDestination::ReferenceHold) return Outcome::Unsupported;
    if (registry_.fragment_hold().stage!=FragmentHoldStage::Empty) return Outcome::Capacity;
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return Outcome::GenerationExhausted;
    FragmentCandidate candidate;
    const auto captured=inspect_fragment(parent_handle,candidate);
    if (captured!=Outcome::Accepted) return captured;
    // The original reference holder remains stationary. The separately typed
    // native destination accepts finite translation at exact release cells;
    // no rotation, projection repair or implicit motion discard is admitted.
    const auto& source_pose=candidate.parent_pose;
    if ((!native_debris && (source_pose.vx!=0. || source_pose.vy!=0.)) ||
        !std::isfinite(source_pose.vx) || !std::isfinite(source_pose.vy) || source_pose.angular_velocity!=0. ||
        source_pose.rotation!=0. || !std::isfinite(source_pose.x) || !std::isfinite(source_pose.y) ||
        source_pose.x!=std::floor(source_pose.x) || source_pose.y!=std::floor(source_pose.y))
        return Outcome::Unsupported;
    const auto source_bounds=candidate.capture.source_bounds;
    if (native_debris) {
        // Leave a complete maximum storage extent before integer conversion.
        // This also avoids overflow while adding an authenticated local index.
        constexpr double margin=65536.;
        constexpr double low=static_cast<double>(std::numeric_limits<std::int64_t>::min())+margin;
        constexpr double high=static_cast<double>(std::numeric_limits<std::int64_t>::max())-margin;
        if (source_pose.x<low || source_pose.x>high || source_pose.y<low || source_pose.y>high)
            return Outcome::NotResident;
    }
    if (pending_conflict({static_cast<std::int64_t>(source_pose.x),static_cast<std::int64_t>(source_pose.y),
            source_bounds.width,source_bounds.height})) return Outcome::PendingEvent;
    // This is not a production material/size selection rule.
    for (const auto& atom:candidate.capture.atoms) {
        if (atom.role!=Role::Structural ||
            (atom.payload.material!=Material::RedBrick &&
             (!native_debris || (atom.payload.material!=Material::Wood && atom.payload.material!=Material::SteelPlate))))
            return Outcome::Unsupported;
        if (native_debris) {
            if (atom.payload.state_a || atom.payload.state_b || atom.payload.temperature!=200)
                return Outcome::Unsupported;
            const auto x=static_cast<std::int64_t>(source_pose.x)+atom.source_index%source_bounds.width;
            const auto y=static_cast<std::int64_t>(source_pose.y)+atom.source_index/source_bounds.width;
            if (!resident(x,y)) return Outcome::NotResident;
        }
    }
    for (const auto& fence:ingress_fences_)
        if (fence.shard_id==parent_handle.id) return Outcome::PendingEvent;
    for (const auto& exposure:exposures_)
        if (exposure.shard==parent_handle && !exposure.consumed &&
            exposure.expiry_tick>=candidate.capture.captured_tick) return Outcome::PendingEvent;
    if (!world_->transient_composition_current(candidate.composition)) return Outcome::Stale;
    const auto reserved=registry_.reserve_fragment_hold(std::move(candidate.capture),next_transaction_,
        candidate.composition.revision,candidate.composition.world_token,result,destination);
    if (reserved!=Outcome::Accepted) return reserved;
    ++next_transaction_;
    fragment_hold_barrier_={};
    fragment_hold_barrier_.source_pose=candidate.parent_pose;
    fragment_hold_barrier_.composition=candidate.composition;
    fragment_hold_barrier_.watch_incarnation=candidate.watch_incarnation;
    fragment_hold_barrier_.watch_revision=candidate.watch_revision;
    return Outcome::Accepted;
}

Outcome Coordinator::cancel_fragment_hold(const FragmentReservation& reservation) noexcept {
    const auto outcome=registry_.cancel_fragment_hold(reservation);
    if (outcome==Outcome::Cancelled) {
        fragment_hold_barrier_={};
        if (reservation.destination==FragmentDestination::Microfragment) {
            if (reservation.micro_slot<kMicrofragmentSlots) micro_slot_occupancy_[reservation.micro_slot].clear();
        }
    }
    return outcome;
}

Outcome Coordinator::acknowledge_fragment_hold(const FragmentPhysicalReceipt& receipt) {
    const auto& hold=registry_.fragment_hold();
    auto& barrier=fragment_hold_barrier_;
    if (receipt.reservation!=hold.reservation || hold.stage==FragmentHoldStage::Empty ||
        !receipt.resource_id) return Outcome::Stale;
    if (receipt.kind==FragmentPhysicalKind::SourceFrozen && barrier.freeze_received)
        return receipt==barrier.frozen ? Outcome::Accepted : Outcome::Stale;
    if (receipt.kind==FragmentPhysicalKind::SourceGeometryInstalled && barrier.geometry_received)
        return receipt==barrier.installed ? Outcome::Accepted : Outcome::Stale;
    if (hold.stage==FragmentHoldStage::Quarantined || quarantined_) return Outcome::Quarantined;
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=hold.reservation.captured_tick ||
        receipt.completed_tick!=hold.reservation.captured_tick ||
        world_->object_shard_mutations_->incarnation()!=barrier.watch_incarnation ||
        world_->object_shard_mutations_->revision()!=barrier.watch_revision ||
        world_->object_shard_mutations_->exhausted() ||
        !world_->transient_composition_current(barrier.composition)) return Outcome::Stale;
    auto* parent=registry_.find(hold.reservation.source);auto* physical=body(hold.reservation.source);
    if (!parent || !physical || !physical->has_body || physical->body_generation!=receipt.pose.body_generation ||
        parent->world_incarnation()!=hold.reservation.world_incarnation ||
        receipt.payload_digest!=parent->payload_digest() ||
        receipt.mask_digest!=parent->geometry().mask_digest ||
        receipt.shape_digest!=parent->geometry().shape_digest) return Outcome::Stale;
    if (receipt.kind==FragmentPhysicalKind::SourceFrozen) {
        if (hold.stage!=FragmentHoldStage::Reserved || physical->geometry_pending ||
            physical->pose!=barrier.source_pose || receipt.pose!=barrier.source_pose)
            return Outcome::Stale;
        const auto bounds=hold.capture.source_bounds;
        if (pending_conflict({static_cast<std::int64_t>(receipt.pose.x),static_cast<std::int64_t>(receipt.pose.y),
                bounds.width,bounds.height})) return Outcome::PendingEvent;
        const auto old_mass=parent->geometry().mass;
        const auto committed=registry_.commit_fragment_hold(receipt.reservation,receipt.completed_tick);
        if (committed!=Outcome::Accepted) {
            if (committed==Outcome::Quarantined) quarantined_=true;
            return committed;
        }
        preserve_material_point_velocity(parent->handle(),old_mass);
        physical->geometry_pending=true;physical->geometry_pending_tick=receipt.completed_tick;
        physical->geometry_pending_ns=now_ns();physical->fragment_deferred=false;
        barrier.frozen=receipt;barrier.freeze_received=true;
        return Outcome::Accepted;
    }
    if (receipt.kind!=FragmentPhysicalKind::SourceGeometryInstalled ||
        hold.stage!=FragmentHoldStage::CommittedHeld || !barrier.freeze_received ||
        receipt.resource_id!=barrier.frozen.resource_id || !physical->geometry_pending)
        return Outcome::Stale;
    auto expected=physical->pose;
    expected.geometry_revision=parent->geometry().revision;
    if (receipt.pose!=expected) return Outcome::Stale;
    const Acknowledgement installed{parent->handle(),receipt.reservation.transaction,
        receipt.pose.body_generation,receipt.payload_digest,receipt.pose.geometry_revision,
        receipt.mask_digest,receipt.shape_digest,AckKind::GeometryInstalled,{}};
    const auto applied=apply_geometry_ack(installed);
    if (applied.outcome!=Outcome::Accepted ||
        registry_.complete_fragment_hold(receipt.reservation)!=Outcome::Accepted) {
        registry_.fragment_hold_.stage=FragmentHoldStage::Quarantined;
        (void)registry_.quarantine(parent->handle());quarantined_=true;
        return Outcome::Quarantined;
    }
    barrier.installed=receipt;barrier.geometry_received=true;
    return Outcome::Accepted;
}

Outcome Coordinator::prepare_fragment_placement(const FragmentReservation& source,FragmentPlacementReservation& result) {
    result={};
    if (!attached_ || !world_) return Outcome::Unsupported;
    const auto& hold=registry_.fragment_hold();
    const bool native_completion=source.destination==FragmentDestination::NativeDebris &&
        hold.stage==FragmentHoldStage::Complete && hold.reservation==source;
    const bool placement_pending=fragment_placement_.stage==FragmentPlacementBarrier::Stage::Reserved ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::PartiallyCommitted ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::WorldCommitted ||
        fragment_placement_.stage==FragmentPlacementBarrier::Stage::Quarantined;
    // A translating destination keeps every ordinary owner operation paused
    // after geometry acknowledgement. Only this exact forward credit may
    // cross that hold barrier; unrelated barriers remain closed.
    if ((native_completion ? non_fragment_barrier_pending() || placement_pending : paused()) ||
        owner_tick_admitted_ || world_->is_tick_in_progress()) return Outcome::Busy;
    if (hold.stage!=FragmentHoldStage::Complete || hold.reservation!=source ||
        source.world_incarnation!=world_incarnation_ || !fragment_hold_barrier_.geometry_received ||
        hold.inventory().empty()) return Outcome::Stale;
    if (source.destination!=FragmentDestination::ReferenceHold && !native_completion) return Outcome::Unsupported;
    if (native_completion && world_->completed_tick_index()!=source.captured_tick) return Outcome::Stale;
    const auto* parent=registry_.find(source.source);const auto* physical=body(source.source);
    if (!parent || !physical || !physical->has_body || physical->geometry_pending ||
        parent->geometry_dirty() || parent->applied_physics_revision()!=parent->geometry().revision ||
        physical->pose.geometry_revision!=parent->geometry().revision) return Outcome::Stale;
    if (world_->has_failed() || world_->object_shard_mutations_->exhausted()) return Outcome::Quarantined;
    if (next_transaction_==UINT64_MAX) return Outcome::GenerationExhausted;
    if (!world_->transient_composition_current(accepted_composition_)) return Outcome::Stale;
    // Exactly grid-aligned release cells retain the source mapping. A native
    // debris destination carries finite translation into its reserved motion
    // adapter; the original reference destination remains nonmoving.
    // Preserve the captured schedule as lineage, not a new World clock.
    const auto& pose=fragment_hold_barrier_.source_pose;
    if ((!native_completion && (pose.vx!=0. || pose.vy!=0.)) ||
        !std::isfinite(pose.vx) || !std::isfinite(pose.vy) || pose.angular_velocity!=0. || pose.rotation!=0. ||
        !std::isfinite(pose.x) || !std::isfinite(pose.y) ||
        pose.x!=std::floor(pose.x) || pose.y!=std::floor(pose.y)) return Outcome::Unsupported;
    // A conservative research-only upper bound: even one rectangle per hard
    // cell must fit. Never admit a placement that can exceed the global cap.
    const auto& ledger=world_->quantity_ledger();
    std::uint64_t hard=0;
    for (std::size_t i=1;i<kQuantityMaterialSlots;++i)
        if (MaterialRules::is_hard_surface(static_cast<Material>(i))) hard+=ledger.material_cells[i];
    if (hard>32768 || hold.inventory().size()>32768-hard) return Outcome::Capacity;
    FragmentPlacementBarrier staged;
    staged.reservation={source,next_transaction_,world_->completed_tick_index(),
        world_->object_shard_mutations_->incarnation(),world_material_revision(),
        accepted_composition_.revision,accepted_composition_.world_token};
    staged.composition=accepted_composition_;
    staged.credited_watch_revision=staged.reservation.watch_revision;
    // Reference custody may legitimately outlive a native tick before placing.
    // Bind the currently applied source here; resuming any prefix must preserve
    // this exact material/geometry frontier without freezing an old due clock.
    staged.source_payload_digest=parent->payload_digest();
    staged.source_material_revision=parent->material_revision();
    staged.source_topology_revision=parent->topology_revision();
    staged.source_mask_digest=parent->geometry().mask_digest;
    staged.source_shape_digest=parent->geometry().shape_digest;
    staged.source_pose=physical->pose;
    try {
        staged.targets.reserve(hold.inventory().size());
        staged.terrain.reserve(terrain_.size());
        for (const auto& atom:hold.inventory()) {
            if (atom.role!=Role::Structural ||
                (atom.payload.material!=Material::RedBrick &&
                 (!native_completion || (atom.payload.material!=Material::Wood && atom.payload.material!=Material::SteelPlate))))
                return Outcome::Unsupported;
            if (native_completion && (atom.payload.state_a || atom.payload.state_b || atom.payload.temperature!=200))
                return Outcome::Unsupported;
            const auto x=static_cast<std::int64_t>(pose.x)+atom.source_index%hold.capture.source_bounds.width;
            const auto y=static_cast<std::int64_t>(pose.y)+atom.source_index/hold.capture.source_bounds.width;
            if (!resident(x,y)) return Outcome::NotResident;
            if (pending_conflict({x,y,1,1})) return Outcome::PendingEvent;
            if (inspect_world(x,y).material!=Material::Empty || immutable_occupied(x,y) ||
                world_->transient_obstacle_at(x,y) || owned_material_at(x,y)) return Outcome::DestinationUnavailable;
            staged.targets.push_back({x,y,world_witness(x,y)});
        }
    } catch (const std::bad_alloc&) {return Outcome::Capacity;}
    staged.stage=FragmentPlacementBarrier::Stage::Reserved;
    result=staged.reservation;fragment_placement_=std::move(staged);++next_transaction_;
    return Outcome::Accepted;
}

Outcome Coordinator::cancel_fragment_placement(const FragmentPlacementReservation& reservation) noexcept {
    auto& placement=fragment_placement_;
    if (placement.reservation!=reservation) return Outcome::Stale;
    if (placement.stage!=FragmentPlacementBarrier::Stage::Reserved) return Outcome::Fenced;
    placement={};return Outcome::Cancelled;
}

std::span<const TerrainReceipt> Coordinator::fragment_placement_terrain() const noexcept {
    return fragment_placement_.terrain;
}

Outcome Coordinator::commit_fragment_placement(const FragmentPlacementReservation& reservation) {
    // Preserve the original whole-known-suffix operation and its idempotent
    // completed receipt. Explicit bounded callers use their observed cursor.
    FragmentPlacementProgress progress;
    const auto credited=fragment_placement_.stage==FragmentPlacementBarrier::Stage::Retired
        ? static_cast<std::uint32_t>(fragment_placement_.targets.size())
        : registry_.fragment_hold_.world_credited_atoms;
    return advance_fragment_placement(reservation,credited,UINT32_MAX,progress);
}

Outcome Coordinator::advance_fragment_placement(const FragmentPlacementReservation& reservation,
        std::uint32_t expected_credited,std::uint32_t max_additional,FragmentPlacementProgress& progress) {
    progress={};
    auto& placement=fragment_placement_;auto& hold=registry_.fragment_hold_;
    using Stage=FragmentPlacementBarrier::Stage;
    if (placement.reservation!=reservation || !reservation.transaction) return Outcome::Stale;
    const auto total=static_cast<std::uint32_t>(placement.targets.size());
    const auto observed_prefix=[&]() {
        return placement.stage==Stage::Retired ? total : hold.world_credited_atoms;
    };
    progress.placement_transaction=reservation.transaction;
    progress.completed_tick=reservation.completed_tick;
    progress.credited_before=observed_prefix();progress.total_atoms=total;
    const auto report=[&](Outcome outcome) {
        progress.credited_after=observed_prefix();
        // Expose the actual return frontier even on a refused foreign edit.
        // The separate stored credited_watch_revision remains the resume fence.
        progress.watch_revision=world_ ? world_material_revision() : placement.credited_watch_revision;
        progress.world_committed=placement.stage==Stage::WorldCommitted || placement.stage==Stage::Retired;
        return outcome;
    };
    if (placement.stage==Stage::Quarantined || quarantined_) return report(Outcome::Quarantined);
    // A repeated/late bounded request cannot silently consume another budget.
    if (expected_credited!=observed_prefix()) return report(Outcome::Stale);
    if (!max_additional) return report(Outcome::Invalid);
    if (placement.stage==Stage::WorldCommitted || placement.stage==Stage::Retired) return report(Outcome::Accepted);
    if ((placement.stage!=Stage::Reserved && placement.stage!=Stage::PartiallyCommitted) ||
        hold.stage!=FragmentHoldStage::Complete ||
        hold.reservation!=reservation.source || !world_ || world_->has_failed() ||
        world_->is_tick_in_progress() || owner_tick_admitted_ ||
        reservation.source.world_incarnation!=world_incarnation_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=placement.credited_watch_revision ||
        !world_->transient_composition_current(placement.composition) ||
        total!=hold.committed_atoms || total!=hold.capture.atoms.size() ||
        hold.world_credited_atoms>total) return report(Outcome::Stale);
    const auto* parent=registry_.find(reservation.source.source);
    const auto* physical=body(reservation.source.source);
    if (!parent || !physical || !physical->has_body || physical->geometry_pending ||
        parent->geometry_dirty() || parent->applied_physics_revision()!=parent->geometry().revision ||
        parent->payload_digest()!=placement.source_payload_digest ||
        parent->material_revision()!=placement.source_material_revision ||
        parent->topology_revision()!=placement.source_topology_revision ||
        parent->geometry().revision!=placement.source_pose.geometry_revision ||
        parent->geometry().mask_digest!=placement.source_mask_digest ||
        parent->geometry().shape_digest!=placement.source_shape_digest ||
        physical->pose!=placement.source_pose) return report(Outcome::Stale);
    for (std::size_t i=0;i<placement.targets.size();++i) {
        const auto& target=placement.targets[i];
        if (world_witness(target.x,target.y)!=target.witness) return report(Outcome::Stale);
        const auto actual=inspect_world(target.x,target.y);
        if (i<hold.world_credited_atoms) {
            if (actual!=hold.capture.atoms[i].payload) return report(Outcome::Stale);
        } else if (actual.material!=Material::Empty) return report(Outcome::DestinationUnavailable);
        if (immutable_occupied(target.x,target.y) ||
            world_->transient_obstacle_at(target.x,target.y) || owned_material_at(target.x,target.y))
            return report(Outcome::DestinationUnavailable);
        if (pending_conflict({target.x,target.y,1,1})) return report(Outcome::PendingEvent);
    }
    // Exact material credit and its numerical temperature can each publish a
    // witness. Reserve headroom for the whole remaining suffix before writing
    // even a bounded prefix; do not intentionally create an unfinishable hold.
    const auto remaining=total-hold.world_credited_atoms;
    if (!world_->object_shard_mutations_->can_observe(2ULL*remaining,remaining))
        return report(Outcome::GenerationExhausted);
    const auto fault=[&]() {
        placement.stage=Stage::Quarantined;hold.stage=FragmentHoldStage::Quarantined;
        placement.credited_watch_revision=world_material_revision();
        quarantined_=true;return report(Outcome::Quarantined);
    };
    const auto stop=hold.world_credited_atoms+std::min(max_additional,remaining);
    for (auto index=hold.world_credited_atoms;index<stop;++index) {
        auto& target=placement.targets[index];
        const auto payload=hold.capture.atoms[index].payload;
        // Same exclusive World write/temperature contract as reabsorption.
        // The destination is verified empty first; no external paint or erase.
        bool returned=false;
        try {
            returned=world_->write_cell(target.x,target.y,payload.material,payload.state_a,payload.state_b,nullptr,false);
        } catch (...) {
            const auto actual=inspect_world(target.x,target.y);
            if (actual.material==payload.material && actual.state_a==payload.state_a && actual.state_b==payload.state_b) {
                ++hold.world_credited_atoms;
                ++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
            }
            return fault();
        }
        if (!returned) {
            const auto actual=inspect_world(target.x,target.y);
            if (actual.material==payload.material && actual.state_a==payload.state_a && actual.state_b==payload.state_b) {
                ++hold.world_credited_atoms;
                ++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
            }
            return fault();
        }
        // Material authority changes once the actual credit succeeds, BEFORE
        // temperature or geometry operations that could fail. No rollback.
        ++hold.world_credited_atoms;
        ++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
        placement.stage=Stage::PartiallyCommitted;
        try {world_->set_temperature(target.x,target.y,payload.temperature);}
        catch (...) {return fault();}
        if (inspect_world(target.x,target.y)!=payload) return fault();
        target.witness=world_witness(target.x,target.y);
        placement.credited_watch_revision=world_material_revision();
    }
    // World owns this exact prefix; Registry still owns the held suffix. No
    // terrain installation, motion claim or native interval is admitted yet.
    if (hold.world_credited_atoms<total) return report(Outcome::Accepted);
    try {
        rebuild_terrain();
        const auto bounds=config_.world_bounds;const auto columns=(bounds.width+63U)/64U;
        for (const auto& target:placement.targets) {
            const auto tile=static_cast<std::uint32_t>((target.y-bounds.y)/64)*columns+
                static_cast<std::uint32_t>((target.x-bounds.x)/64);
            const auto receipt=terrain_[tile].identity;
            if (std::find(placement.terrain.begin(),placement.terrain.end(),receipt)==placement.terrain.end())
                placement.terrain.push_back(receipt);
        }
        std::sort(placement.terrain.begin(),placement.terrain.end(),[](const auto& a,const auto& b){return a.id<b.id;});
    } catch (...) {return fault();}
    placement.credited_watch_revision=world_material_revision();
    placement.stage=Stage::WorldCommitted;
    return report(Outcome::Accepted);
}

Outcome Coordinator::acknowledge_fragment_placement(const FragmentPlacementReservation& reservation,
        std::span<const TerrainReceipt> installed) {
    auto& placement=fragment_placement_;using Stage=FragmentPlacementBarrier::Stage;
    if (placement.reservation!=reservation || !reservation.transaction ||
        installed.size()!=placement.terrain.size() ||
        !std::equal(installed.begin(),installed.end(),placement.terrain.begin())) return Outcome::Stale;
    if (placement.stage==Stage::Retired) return Outcome::Accepted;
    if (placement.stage!=Stage::WorldCommitted || !world_ || world_->has_failed() ||
        world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=placement.credited_watch_revision ||
        registry_.fragment_hold().reservation!=reservation.source ||
        !registry_.fragment_hold().inventory().empty()) return Outcome::Stale;
    // Adapter must supply installed physical terrain identities. The native
    // unit test only exercises this validation with synthetic receipts.
    registry_.fragment_hold_={};fragment_hold_barrier_={};placement.stage=Stage::Retired;
    return Outcome::Accepted;
}

Outcome Coordinator::capture_fragment(Handle parent_handle) {
    FragmentCandidate candidate;
    const auto captured=inspect_fragment(parent_handle,candidate);
    if (captured!=Outcome::Accepted) return captured;
    // The actual common extraction has already succeeded. Rigid admission is
    // only one possible consumer; this checkpoint still defers other carriers.
    auto slot=std::find_if(bodies_.begin(),bodies_.end(),[](const auto& value){return value.shard.id==0;});
    if (slot==bodies_.end()) return Outcome::Capacity;
    auto* parent=registry_.find(parent_handle);auto* parent_body=body(parent_handle);
    Handle child_handle;
    const auto ready=registry_.stage_fragment(candidate.capture,world_->completed_tick_index(),child_handle);
    if (ready!=Outcome::Accepted) return ready;
    const auto* child=registry_.find(child_handle);
    pending_->fragment_fences.clear();
    const auto fence_count=static_cast<std::size_t>(std::count_if(ingress_fences_.begin(),ingress_fences_.end(),
        [&](const auto& fence){return fence.shard_id==parent_handle.id;}));
    if (fence_count>config_.limits.max_area) {(void)registry_.cancel_precommit(child_handle);return Outcome::Capacity;}
    try {pending_->fragment_fences.reserve(fence_count);}
    catch (const std::bad_alloc&) {(void)registry_.cancel_precommit(child_handle);return Outcome::Capacity;}
    const auto child_dx=child->bounds().x-parent->bounds().x,child_dy=child->bounds().y-parent->bounds().y;
    for (const auto& fence:ingress_fences_) if (fence.shard_id==parent_handle.id) {
        const auto minimum=std::max<std::int64_t>(0,static_cast<std::int64_t>(fence.min_x)-child_dx);
        const auto maximum=std::min<std::int64_t>(child->bounds().width,static_cast<std::int64_t>(fence.max_x)-child_dx);
        if (minimum>=maximum) continue;
        if (pending_->fragment_fences.size()==pending_->fragment_fences.capacity() ||
            ingress_fences_.size()+pending_->fragment_fences.size()==ingress_fences_.capacity()) {
            (void)registry_.cancel_precommit(child_handle);return Outcome::Capacity;
        }
        pending_->fragment_fences.push_back({child_handle.id,static_cast<std::uint16_t>(minimum),
            static_cast<std::uint16_t>(maximum),static_cast<std::uint16_t>(std::clamp<std::int64_t>(
                static_cast<std::int64_t>(fence.row)-child_dy,0,child->bounds().height-1))});
    }
    pending_->present=true;pending_->reabsorption=false;pending_->world_committed=false;
    pending_->shard=child_handle;pending_->source_parent=parent_handle;
    pending_->transaction=next_transaction_++;pending_->payload_digest=child->payload_digest();
    pending_->captured_tick=world_->completed_tick_index();
    pending_->watch_incarnation=world_->object_shard_mutations_->incarnation();
    pending_->watch_revision=world_->object_shard_mutations_->revision();
    pending_->parent_material_revision=parent->material_revision();
    pending_->parent_geometry_revision=parent->geometry().revision;
    pending_->parent_pose_serial=parent_body->pose.pose_serial;
    pending_->parent_payload_digest=candidate.capture.payload_digest;
    pending_->parent_topology_revision=candidate.capture.topology_revision;
    pending_->parent_world_incarnation=candidate.capture.world_incarnation;
    pending_->source_mask_digest=candidate.capture.mask_digest;
    pending_->source_shape_digest=candidate.capture.shape_digest;
    pending_->source_body_generation=candidate.parent_pose.body_generation;
    pending_->cells.clear();pending_->terrain.clear();pending_->acknowledgements={};
    *slot={};slot->shard=child_handle;slot->source_parent=parent_handle;
    slot->transaction=pending_->transaction;slot->body_generation=child_handle.generation;
    slot->pose=candidate.proposed_pose;slot->pose.shard=child_handle;
    slot->pose.body_generation=child_handle.generation;slot->pose.pose_serial=0;
    slot->pose.geometry_revision=child->geometry().revision;
    slot->previous_pose=slot->pose;
    pause_started_ns_=now_ns();pause_calls_=0;
    return Outcome::Accepted;
}

// Laying a piece into the World at any angle. A turn is three shears by whole
// cells, which sends every cell of the lattice to exactly one other: nothing is
// lost, doubled or resampled, and no cell ends more than about one from where
// the body showed it. The piece may shift by up to two cells to find a place
// where every cell is free, and it has to stand on fixed ground there.
// Crumbling is the same exchange for a scrap in any motion: its cells become
// loose powder where they are and need no ground.
Outcome Coordinator::prepare_reabsorption(const ShardEditRequest& request,bool lay,bool crumble) {
    // Scratch marks shared with the relief search never outlive this call.
    struct Marks {Coordinator& owner;Marks(Coordinator& o) noexcept:owner(o) {o.clear_relief();}~Marks() {owner.clear_relief();}} marks(*this);
    if (!attached_) return Outcome::Unsupported;
    auto* shard=registry_.find(request.shard);auto* physical=body(request.shard);
    if (!shard || !physical || !physical->has_body || shard->phase()!=Phase::Active)
        return Outcome::Stale;
    const auto& pose=physical->pose;
    // Explicit authoring conversion to the cellular grid, never automatic
    // disposal of a moving body. No arbitrary-angle many-to-one rasterization.
    if (!crumble && (contact::magnitude(pose.vx,pose.vy)>.25 || std::abs(pose.angular_velocity)>.01))
        return Outcome::Busy;
    constexpr double half_pi=1.57079632679489661923;
    const auto angle=std::remainder(pose.rotation,4.*half_pi);
    const auto quadrant=static_cast<int>(std::llround(angle/half_pi));
    const auto lean=angle-quadrant*half_pi;
    if (!lay && std::abs(lean)>.001) return Outcome::Unsupported;
    const auto origin_x=static_cast<std::int64_t>(std::llround(pose.x));
    const auto origin_y=static_cast<std::int64_t>(std::llround(pose.y));
    const auto turn=(quadrant+4)%4;
    // Shears act about a lattice corner near the middle of the piece.
    const auto pivot_x=static_cast<std::int64_t>(shard->bounds().width/2),pivot_y=static_cast<std::int64_t>(shard->bounds().height/2);
    const auto cosine=std::cos(pose.rotation),sine=std::sin(pose.rotation);
    const auto centre_x=std::llround(pose.x+cosine*static_cast<double>(pivot_x)-sine*static_cast<double>(pivot_y));
    const auto centre_y=std::llround(pose.y+sine*static_cast<double>(pivot_x)+cosine*static_cast<double>(pivot_y));
    const auto across=-std::tan(lean*.5),down=std::sin(lean);
    std::int64_t shift_x=0,shift_y=0;
    const auto place=[&](std::int64_t lx,std::int64_t ly) -> std::pair<std::int64_t,std::int64_t> {
        if (!lay) return {origin_x+(turn==0 ? lx : turn==1 ? -ly-1 : turn==2 ? -lx-1 : ly),
            origin_y+(turn==0 ? ly : turn==1 ? lx : turn==2 ? -ly-1 : -lx-1)};
        const auto u=lx-pivot_x,v=ly-pivot_y;
        auto x=turn==0 ? u : turn==1 ? -v-1 : turn==2 ? -u-1 : v;
        auto y=turn==0 ? v : turn==1 ? u : turn==2 ? -v-1 : -u-1;
        // Cell centres sit half a cell past their corner on both axes.
        x+=std::llround(across*(static_cast<double>(y)+.5));
        y+=std::llround(down*(static_cast<double>(x)+.5));
        x+=std::llround(across*(static_cast<double>(y)+.5));
        return {static_cast<std::int64_t>(centre_x)+x+shift_x,static_cast<std::int64_t>(centre_y)+y+shift_y};
    };
    const auto tick=world_->completed_tick_index();
    for (const auto& exposure:exposures_) if (exposure.shard==request.shard &&
        !exposure.consumed && exposure.expiry_tick>=tick) return Outcome::PendingEvent;
    const auto count=shard->counts().total();
    if (shard->material_revision()>UINT64_MAX-count || shard->topology_revision()>UINT64_MAX-count)
        return Outcome::GenerationExhausted;
    pending_->cells.clear();pending_->terrain.clear();pending_->fragment_fences.clear();pending_->displaced.clear();pending_->laying=lay;pending_->crumbling=crumble;
    // Authoring shares this scratch but does not append sparse touched indices.
    // Fence the next reset before any marks or early refusal can escape here.
    reserved_destinations_dense_=true;
    std::fill(reserved_destinations_.begin(),reserved_destinations_.end(),std::uint8_t{0});
    const auto own_id=static_cast<std::uint16_t>(kFirstMutableBodyId+(physical-bodies_.data()));
    const auto width=static_cast<std::int64_t>(shard->bounds().width);
    const auto standing=[&](std::int64_t x,std::int64_t y) {
        // What may stand in a cell until the piece takes it: nothing, or loose
        // material that has somewhere to go.
        const auto material=inspect_world(x,y).material;
        return material==Material::Empty || (lay && !MaterialRules::is_hard_surface(material));
    };
    if (lay) {
        if (!shard->owns_inventory() || shard->counts().total()!=shard->counts().structural) return Outcome::Unsupported;
        if (shard->geometry_dirty() && !crumble) return Outcome::Busy; // Still losing cells: not at rest.
        // The composed mask names one owner a cell, but two rasters may share
        // it. Once this body's mask is withdrawn the other one's still stands
        // there, so none of its cells can be promised to anything.
        for (std::size_t slot=0;slot<bodies_.size();++slot) {
            const auto& other=bodies_[slot];
            if (!other.has_body || other.shard==request.shard) continue;
            if (slot>=body_rasters_.size() || !body_rasters_[slot].valid || body_rasters_[slot].shard!=other.shard) return Outcome::Busy;
            for (const auto& run:body_rasters_[slot].runs) for (auto index=run.at;index<run.at+run.count;++index) {
                if (relief_step_[index]) continue;
                if (relief_seen_.size()==relief_seen_.capacity()) return Outcome::Capacity;
                relief_step_[index]=6;relief_seen_.push_back(index);
            }
        }
        const auto fits=[&] {
            for (std::uint32_t at=0;at<shard->area();++at) if (shard->occupied(at)) {
                const auto [x,y]=place(at%width,at/width);
                if (!resident(x,y) || immutable_occupied(x,y) || !standing(x,y)) return false;
                if (relief_step_[static_cast<std::size_t>(y-config_.world_bounds.y)*config_.world_bounds.width+
                    static_cast<std::size_t>(x-config_.world_bounds.x)]) return false;
                const auto obstacle=world_->transient_obstacle_at(x,y);
                if (obstacle && obstacle!=own_id) return false;
            }
            return true;
        };
        // It has to stand: hard ground directly below cells on both sides of
        // its centre of mass, or the World would hold up a piece in mid-air.
        const auto stands=[&] {
            const auto& mass=shard->geometry().mass;
            const auto middle=pose.x+cosine*mass.com_x-sine*mass.com_y+static_cast<double>(shift_x);
            double low=1e9,high=-1e9;
            for (std::uint32_t at=0;at<shard->area();++at) if (shard->occupied(at)) {
                const auto [x,y]=place(at%width,at/width);
                if (!resident(x,y+1) || world_->transient_obstacle_at(x,y+1)==own_id) continue;
                if (!MaterialRules::is_hard_surface(world_->stored_material(x,y+1))) continue;
                low=std::min(low,static_cast<double>(x));high=std::max(high,static_cast<double>(x)+1.);
            }
            return low<=middle+1. && high>=middle-1. && high>low;
        };
        bool found=false;
        for (const std::int64_t reach:{0,1,2,3}) {
            for (const std::int64_t dy:{std::int64_t{0},std::int64_t{1},std::int64_t{2},std::int64_t{-1},std::int64_t{-2}}) {
                for (const std::int64_t dx:{std::int64_t{0},std::int64_t{1},std::int64_t{-1},std::int64_t{2},std::int64_t{-2}}) {
                    if (std::abs(dx)+std::abs(dy)!=reach) continue;
                    shift_x=dx;shift_y=dy;
                    if (fits() && (crumble || stands())) {found=true;break;}
                }
                if (found) break;
            }
            if (found) break;
        }
        if (!found && !crumble) return Outcome::DestinationUnavailable;
        if (!found) shift_x=shift_y=0;
    }
    // A piece crushed between others shares its outermost carriers with them.
    // Those grains come down beside where they were, never further than the reach.
    const auto free_for=[&](std::int64_t x,std::int64_t y) {
        if (!resident(x,y)) return false;
        const auto index=static_cast<std::size_t>(y-config_.world_bounds.y)*config_.world_bounds.width+static_cast<std::size_t>(x-config_.world_bounds.x);
        const auto obstacle=world_->transient_obstacle_at(x,y);
        return !reserved_destinations_[index] && !relief_step_[index] && !immutable_occupied(x,y) && (!obstacle || obstacle==own_id) && standing(x,y);
    };
    const auto beside=[&](std::int64_t& x,std::int64_t& y) {
        for (std::int64_t reach=1;reach<=kCrumbleReach;++reach)
            for (std::int64_t dy=reach;dy>=-reach;--dy) for (std::int64_t dx=-reach;dx<=reach;++dx) {
                if (std::max(std::abs(dx),std::abs(dy))!=reach || !free_for(x+dx,y+dy) || inspect_world(x+dx,y+dy).material!=Material::Empty) continue;
                x+=dx;y+=dy;return true;
            }
        return false;
    };
    for (std::uint32_t at=0;at<shard->area();++at) if (shard->occupied(at)) {
        if (crumble && !survives(RubbleCause::Crushed,at+shard->handle().id*0x100000000ULL)) {
            // Ground too fine to matter: it needs no place in the World.
            const auto value=shard->payload(at);
            const auto admitted=shard->validate_cell_write(at,{Material::Empty,0,0,value.temperature},Role::Empty,tick);
            if (admitted!=Outcome::Accepted) return admitted;
            pending_->cells.push_back({0,0,at,value,0,true});
            continue;
        }
        auto [x,y]=place(static_cast<std::int64_t>(at%shard->bounds().width),static_cast<std::int64_t>(at/shard->bounds().width));
        if (crumble && !free_for(x,y) && !beside(x,y)) return Outcome::DestinationUnavailable;
        if (!resident(x,y)) return Outcome::NotResident;
        const auto index=static_cast<std::size_t>(y-config_.world_bounds.y)*config_.world_bounds.width+
            static_cast<std::size_t>(x-config_.world_bounds.x);
        const auto obstacle=world_->transient_obstacle_at(x,y);
        if (reserved_destinations_[index] || immutable_occupied(x,y) ||
            (obstacle && obstacle!=own_id) || !standing(x,y))
            return Outcome::DestinationUnavailable;
        if (lay && inspect_world(x,y).material!=Material::Empty) {
            if (pending_->displaced.size()==pending_->displaced.capacity()) return Outcome::Capacity;
            pending_->displaced.push_back({x,y,0,0,inspect_world(x,y)});
        }
        const auto value=shard->payload(at);
        // Registry capacity is wider than the World authoring domain. Refuse
        // before committing any native credit or retiring source inventory.
        if (!material_mechanical::native_return_eligible(value)) return Outcome::Unsupported;
        const auto admitted=shard->validate_cell_write(at,{Material::Empty,0,0,value.temperature},Role::Empty,tick);
        if (admitted!=Outcome::Accepted) return admitted;
        reserved_destinations_[index]=1;
        pending_->cells.push_back({x,y,at,value,world_witness(x,y)});
    }
    if (!pending_->displaced.empty()) {
        // The body's raster always covers more cells than the body has, so the
        // cells it gives up can take what stands in the way.
        const auto slot=static_cast<std::size_t>(physical-bodies_.data());
        std::size_t next=0;
        index_scratch_.clear();
        if (slot<body_rasters_.size() && body_rasters_[slot].valid && body_rasters_[slot].shard==request.shard &&
            body_rasters_[slot].cells<=index_scratch_.capacity())
            for (const auto& run:body_rasters_[slot].runs) for (auto index=run.at;index<run.at+run.count;++index) index_scratch_.push_back(index);
        // Row order: which cell takes which drop must not follow how it was drawn.
        std::sort(index_scratch_.begin(),index_scratch_.end());
        for (const auto index:index_scratch_) {
            if (next==pending_->displaced.size()) break;
            const auto x=config_.world_bounds.x+static_cast<std::int64_t>(index%config_.world_bounds.width);
            const auto y=config_.world_bounds.y+static_cast<std::int64_t>(index/config_.world_bounds.width);
            if (reserved_destinations_[index] || relief_step_[index] || immutable_occupied(x,y) || world_->transient_obstacle_at(x,y)!=own_id ||
                world_->stored_material(x,y)!=Material::Empty) continue;
            auto& move=pending_->displaced[next++];move.to_x=x;move.to_y=y;
        }
        if (next!=pending_->displaced.size()) return Outcome::DestinationUnavailable;
    }
    // Shared conservative cells can hide a second shard behind a lower slot
    // in the derived union. Check every other physical carrier's actual square
    // against the destination set before permitting a static terrain credit.
    for (const auto& other:bodies_) {
        if (!other.has_body || other.shard==request.shard) continue;
        const auto* retained=registry_.find(other.shard);
        if (!retained || !retained->owns_inventory()) continue;
        const auto cs=std::cos(other.pose.rotation),sn=std::sin(other.pose.rotation);
        const auto half=(std::abs(cs)+std::abs(sn))*.5;
        for (std::size_t at=0;at<retained->area();++at) if (retained->structural(at) || retained->role(at)==Role::Cargo) {
            const auto lx=static_cast<double>(at%retained->bounds().width)+.5;
            const auto ly=static_cast<double>(at/retained->bounds().width)+.5;
            const auto cx=other.pose.x+cs*lx-sn*ly,cy=other.pose.y+sn*lx+cs*ly;
            for (auto y=static_cast<std::int64_t>(std::floor(cy-half));y<=static_cast<std::int64_t>(std::floor(cy+half));++y)
                for (auto x=static_cast<std::int64_t>(std::floor(cx-half));x<=static_cast<std::int64_t>(std::floor(cx+half));++x) {
                    if (!resident(x,y)) continue;
                    const auto index=static_cast<std::size_t>(y-config_.world_bounds.y)*config_.world_bounds.width+
                        static_cast<std::size_t>(x-config_.world_bounds.x);
                    if (!reserved_destinations_[index]) continue;
                    const auto dx=static_cast<double>(x)+.5-cx,dy=static_cast<double>(y)+.5-cy;
                    if (std::abs(dx)<half+.5 && std::abs(dy)<half+.5 &&
                        std::abs(dx*cs+dy*sn)<half+.5 && std::abs(-dx*sn+dy*cs)<half+.5)
                        return Outcome::DestinationUnavailable;
                }
        }
    }
    pending_->present=true;pending_->reabsorption=true;pending_->world_committed=false;pending_->reabsorption_mask_removed=false;
    pending_->shard=request.shard;pending_->source_parent={};pending_->transaction=request.sequence;
    pending_->payload_digest=shard->payload_digest();pending_->captured_tick=tick;
    pending_->watch_incarnation=world_->object_shard_mutations_->incarnation();
    pending_->watch_revision=world_->object_shard_mutations_->revision();
    pending_->parent_material_revision=shard->material_revision();
    pending_->parent_geometry_revision=shard->geometry().revision;pending_->parent_pose_serial=pose.pose_serial;
    pending_->source_mask_digest=shard->geometry().mask_digest;pending_->source_shape_digest=shard->geometry().shape_digest;
    pending_->source_body_generation=physical->body_generation;pending_->acknowledgements={};
    pause_started_ns_=now_ns();pause_calls_=0;
    return Outcome::Accepted;
}

bool Coordinator::validate_reabsorption() const noexcept {
    if (!pending_->present || !pending_->reabsorption || pending_->world_committed ||
        world_->has_failed() || world_->is_tick_in_progress() || world_->completed_tick_index()!=pending_->captured_tick ||
        world_->object_shard_mutations_->incarnation()!=pending_->watch_incarnation ||
        world_->object_shard_mutations_->revision()!=pending_->watch_revision) return false;
    const auto* shard=registry_.find(pending_->shard);const auto* physical=body(pending_->shard);
    if (!shard || !physical || !physical->has_body || shard->phase()!=Phase::Active ||
        shard->payload_digest()!=pending_->payload_digest || shard->material_revision()!=pending_->parent_material_revision ||
        shard->geometry().revision!=pending_->parent_geometry_revision ||
        physical->pose.pose_serial!=pending_->parent_pose_serial) return false;
    for (const auto& move:pending_->displaced)
        if (inspect_world(move.from_x,move.from_y)!=move.payload || inspect_world(move.to_x,move.to_y).material!=Material::Empty) return false;
    for (const auto& cell:pending_->cells) if (cell.lost ? shard->payload(cell.local)!=cell.payload :
            (!pending_->laying && inspect_world(cell.x,cell.y).material!=Material::Empty) ||
            world_witness(cell.x,cell.y)!=cell.witness || shard->payload(cell.local)!=cell.payload)
            return false;
    return true;
}

Outcome Coordinator::commit_reabsorption() {
    if (!validate_reabsorption()) return Outcome::Stale;
    auto* shard=registry_.find(pending_->shard);auto* physical=body(pending_->shard);
    const auto tick=world_->completed_tick_index();
    // A genuine physical freeze receipt has arrived. Withdraw only this body's
    // derived occupancy while both simulations remain fenced, so ordinary
    // World writes retain their obstacle checks. Material custody stays with
    // the shard until each corresponding World credit succeeds.
    pending_->reabsorption_mask_removed=true;
    const auto released=rebuild_mask(false);
    if (released!=Outcome::Accepted) {
        pending_->reabsorption_mask_removed=false;
        if (released==Outcome::Quarantined) quarantined_=true;
        return released;
    }
    for (const auto& move:pending_->displaced)
        if (!world_->relocate_stored_cell(move.from_x,move.from_y,move.to_x,move.to_y) ||
            inspect_world(move.to_x,move.to_y)!=move.payload) {
            (void)registry_.quarantine(pending_->shard);quarantined_=true;
            return Outcome::Quarantined;
        }
    metrics_.laid_displaced+=pending_->displaced.size();
    for (const auto& cell:pending_->cells) {
        if (cell.lost) {
            if (shard->set_cell(cell.local,{Material::Empty,0,0,cell.payload.temperature},Role::Empty,tick)!=Outcome::Accepted) {
                (void)registry_.quarantine(pending_->shard);quarantined_=true;return Outcome::Quarantined;
            }
            ++accounting_.destroyed[static_cast<std::uint16_t>(cell.payload.material)];++metrics_.rubble_lost;
            continue;
        }
        bool credited=false,debited=false;
        try {
            // A crumb keeps its cell and its heat; what the solid was is gone.
            credited=pending_->crumbling ? world_->write_cell(cell.x,cell.y,material_mechanical::crumb(cell.payload.material),material_mechanical::crumb_origin(cell.payload.material),material_mechanical::crumb_state(cell.payload.material),nullptr,false) :
                world_->write_cell(cell.x,cell.y,cell.payload.material,cell.payload.state_a,cell.payload.state_b,nullptr,false);
            if (!credited) throw std::logic_error("reserved reabsorption destination changed");
            // Follow the exact admitted placement, including rotated/repacked
            // cells. A converted crumb only carries its substrate provenance.
            const auto finish=shard->cells_[cell.local].finish_value();
            if (!pending_->crumbling && finish!=0U && !world_->set_finish(cell.x,cell.y,finish))
                throw std::logic_error("reabsorbed face no longer matches its substrate");
            world_->set_temperature(cell.x,cell.y,cell.payload.temperature);
            debited=shard->set_cell(cell.local,{Material::Empty,0,0,cell.payload.temperature},Role::Empty,tick)==Outcome::Accepted;
            if (!debited) throw std::logic_error("reserved reabsorption source changed");
        } catch (...) {
            const auto actual=inspect_world(cell.x,cell.y);
            credited=!pending_->crumbling && actual.material==cell.payload.material && actual.state_a==cell.payload.state_a && actual.state_b==cell.payload.state_b;
            if (credited) {
                world_->set_temperature(cell.x,cell.y,cell.payload.temperature);
                if (!debited) debited=shard->set_cell(cell.local,{Material::Empty,0,0,cell.payload.temperature},Role::Empty,tick)==Outcome::Accepted;
                if (debited) ++accounting_.emitted[static_cast<std::uint16_t>(cell.payload.material)];
            }
            (void)registry_.quarantine(pending_->shard);quarantined_=true;
            return Outcome::Quarantined;
        }
        const auto returned=pending_->crumbling ? material_mechanical::crumb(cell.payload.material) : cell.payload.material;
        ++accounting_.emitted[static_cast<std::uint16_t>(returned)];
        if (pending_->crumbling) {
            ++accounting_.destroyed[static_cast<std::uint16_t>(cell.payload.material)];
            ++accounting_.created[static_cast<std::uint16_t>(returned)];
        }
    }
    if (pending_->crumbling) {
        ++metrics_.crumbled_bodies;metrics_.crumbled_cells+=pending_->cells.size();
    } else if (pending_->laying) {
        ++metrics_.laid_bodies;metrics_.laid_cells+=pending_->cells.size();
        for (const auto& cell:pending_->cells) discovery_->lay(static_cast<std::uint32_t>(
            static_cast<std::size_t>(cell.y-config_.world_bounds.y)*config_.world_bounds.width+
            static_cast<std::size_t>(cell.x-config_.world_bounds.x)));
    }
    pending_->world_committed=true;physical->geometry_pending=false;
    rebuild_terrain();pending_->terrain.clear();
    const auto bounds=config_.world_bounds;const auto columns=(bounds.width+63U)/64U;
    for (const auto& cell:pending_->cells) {
        if (cell.lost) continue;
        const auto tile=static_cast<std::uint32_t>((cell.y-bounds.y)/64)*columns+
            static_cast<std::uint32_t>((cell.x-bounds.x)/64);
        if (std::find_if(pending_->terrain.begin(),pending_->terrain.end(),[&](const auto& value){return value.id==tile;})==pending_->terrain.end())
            pending_->terrain.push_back(terrain_[tile].identity);
    }
    std::sort(pending_->terrain.begin(),pending_->terrain.end(),[](const auto& a,const auto& b){return a.id<b.id;});
    return Outcome::Accepted;
}

Result Coordinator::acknowledge_reabsorption(const Acknowledgement& receipt) {
    const auto fingerprint=ack_fingerprint(receipt);
    const auto kind=receipt.kind==AckKind::ReabsorptionFrozen ? 0U : 1U;
    if (receipt.shard.session!=session_) return finish({Outcome::Retired,receipt.shard,receipt.transaction});
    if (!pending_->present || !pending_->reabsorption || receipt.shard!=pending_->shard ||
        receipt.transaction!=pending_->transaction) {
        if (const auto* previous=prior(receipt.transaction);previous && previous->acknowledgements[kind]==fingerprint)
            return previous->result;
        return finish({Outcome::Stale,receipt.shard,receipt.transaction});
    }
    if (pending_->acknowledgements[kind]) return pending_->acknowledgements[kind]==fingerprint
        ? finish({Outcome::Accepted,receipt.shard,receipt.transaction,Phase::Draining,"duplicate reabsorption receipt"})
        : finish({Outcome::Stale,receipt.shard,receipt.transaction});
    if (receipt.body_generation!=pending_->source_body_generation || receipt.payload_digest!=pending_->payload_digest ||
        receipt.geometry_revision!=pending_->parent_geometry_revision || receipt.mask_digest!=pending_->source_mask_digest ||
        receipt.shape_digest!=pending_->source_shape_digest) return finish({Outcome::Stale,receipt.shard,receipt.transaction});
    if (receipt.kind==AckKind::ReabsorptionFrozen) {
        if (!receipt.terrain.empty()) return finish({Outcome::Invalid,receipt.shard,receipt.transaction});
        const auto committed=commit_reabsorption();
        if (committed!=Outcome::Accepted) return finish({committed,receipt.shard,receipt.transaction});
        pending_->acknowledgements[0]=fingerprint;
        return finish({Outcome::Accepted,receipt.shard,receipt.transaction,Phase::Draining,
            "World owns every credited cell; frozen body awaits physical removal and exact terrain installation"});
    }
    if (!pending_->world_committed || receipt.terrain.size()!=pending_->terrain.size())
        return finish({Outcome::Stale,receipt.shard,receipt.transaction});
    for (std::size_t i=0;i<receipt.terrain.size();++i)
        if (receipt.terrain[i]!=pending_->terrain[i]) return finish({Outcome::Stale,receipt.shard,receipt.transaction});
    auto* physical=body(receipt.shard);auto* shard=registry_.find(receipt.shard);
    if (!physical || !shard || shard->counts().total()!=0 || registry_.retire(receipt.shard)!=Outcome::Accepted)
        return quarantine(receipt.shard,"reabsorption completion source inventory mismatch");
    *physical={};++metrics_.reabsorptions;
    std::erase_if(ingress_fences_,[&](const auto& fence){return fence.shard_id==receipt.shard.id;});
    std::erase_if(exposures_,[&](const auto& exposure){return exposure.shard==receipt.shard;});
    pending_->acknowledgements[1]=fingerprint;
    const auto completed=remember({Outcome::Accepted,receipt.shard,receipt.transaction,Phase::Retired,
        "same-World reabsorption completed; physical body removed and exact terrain installed"},pending_->action_fingerprint);
    receipts_[receipt.transaction%receipts_.size()].acknowledgements=pending_->acknowledgements;
    pending_->present=false;
    metrics_.maximum_pause_ns=std::max(metrics_.maximum_pause_ns,now_ns()-pause_started_ns_);
    return completed;
}

void Coordinator::refresh_admission(std::uint32_t work) {
    std::uint32_t used_slots=0,used_area=0,active_bodies=0;
    for (const auto& shard:registry_.shards())
        if (shard.phase()!=Phase::Empty && shard.phase()!=Phase::Retired) {
            ++used_slots; used_area+=static_cast<std::uint32_t>(shard.area());
        }
    for (const auto& b:bodies_) active_bodies+=b.has_body ? 1U : 0U;
    const auto available=config_.limits.max_total_area-used_area;
    const bool changed=!admission_resource_valid_ || used_slots!=admission_slots_ || available!=admission_area_ || discovery_->dirty();
    admission_slots_=used_slots;admission_area_=available;admission_resource_valid_=true;
    admission_.pending_mutations=static_cast<std::uint32_t>(world_->object_shard_mutations_->pending());
    admission_.pending_seeds=discovery_->pending();admission_.frontier_cells=discovery_->frontier_pending();
    admission_.census_complete=admission_.pending_mutations==0 && discovery_->complete();
    admission_.work_last=work;admission_.work_peak=std::max(admission_.work_peak,work);
    admission_.completed_components=discovery_->completed_components();
    admission_.invalidations=discovery_->invalidations();admission_.interrupted_searches=discovery_->interrupted_searches();
    admission_.slots_used=used_slots;admission_.slot_limit=config_.limits.max_shards;admission_.active_bodies=active_bodies;
    if (!changed) {
        if (!admission_.census_complete) admission_.reason=AdmissionReason::Discovering;
        return;
    }
    admission_.components=admission_.eligible=admission_.deferred=admission_.anchored=0;
    admission_.unknown_boundary=admission_.refused_geometry=admission_.largest_cells=admission_.candidate_count=0;
    admission_.reason=AdmissionReason::None;
    std::uint32_t available_ready=0,area_deferred=0;
    for (const auto root:discovery_->roots()) {
        const auto& c=discovery_->candidate(root);++admission_.components;
        admission_.anchored+=c.anchored ? 1U : 0U;
        admission_.unknown_boundary+=c.unknown_boundary ? 1U : 0U;
        admission_.refused_geometry+=(c.reason==AdmissionReason::ComponentCells || c.reason==AdmissionReason::BoundingBox ||
            c.reason==AdmissionReason::ShapeLimit) ? 1U : 0U;
        auto reason=c.reason;
        if (reason==AdmissionReason::Ready) {
            ++admission_.eligible;admission_.largest_cells=std::max(admission_.largest_cells,c.cells);
            if (used_slots==config_.limits.max_shards) reason=AdmissionReason::BodySlots;
            else if (c.bbox_area()>available) {reason=AdmissionReason::TotalArea;++area_deferred;}
            else if (c.retry_after>admission_calls_) reason=c.blocked_reason;
            else ++available_ready;
            if (reason!=AdmissionReason::Ready) ++admission_.deferred;
        }
        AdmissionCandidate view{config_.world_bounds.x+c.min_x,config_.world_bounds.y+c.min_y,c.cells,c.bbox_area(),
            c.first_eligible ? metrics_.promotions+1-c.first_eligible : 0,reason};
        std::size_t position=0;
        while (position<admission_.candidate_count &&
            (admission_.candidates[position].cells>view.cells ||
             (admission_.candidates[position].cells==view.cells &&
              std::pair{admission_.candidates[position].y,admission_.candidates[position].x}<std::pair{view.y,view.x}))) ++position;
        if (position<admission_.candidates.size()) {
            const auto end=std::min<std::size_t>(admission_.candidate_count,admission_.candidates.size()-1);
            for (auto i=end;i>position;--i) admission_.candidates[i]=admission_.candidates[i-1];
            admission_.candidates[position]=view;
            admission_.candidate_count=std::min<std::uint32_t>(admission_.candidate_count+1,admission_.candidates.size());
        }
    }
    if (!admission_.census_complete) admission_.reason=AdmissionReason::Discovering;
    else if (admission_.eligible) admission_.reason=used_slots==config_.limits.max_shards ? AdmissionReason::BodySlots :
        available_ready ? AdmissionReason::Ready : area_deferred==admission_.eligible ? AdmissionReason::TotalArea :
        admission_.candidate_count ? admission_.candidates[0].reason : AdmissionReason::None;
    else if (admission_.candidate_count) admission_.reason=admission_.candidates[0].reason;
    discovery_->clear_dirty();
}

// A bite out of something that stands sets off a survey of all of it. With a pace
// set, bites are surveyed together; an edit or a waiting part never waits.
bool Coordinator::survey_waits() const noexcept {
    return geometry_pace_!=0 && !survey_now_ && discovery_->complete() && admission_.eligible==0 &&
        world_->object_shard_mutations_->pending()!=0 && last_owner_tick_-survey_tick_<geometry_pace_/2U;
}

std::uint32_t Coordinator::survey_step(std::uint32_t budget) {
    check_joins();
    if (discovery_->complete() || !survey_now_) survey_tick_=last_owner_tick_;
    ++admission_calls_;
    std::uint32_t work=0;std::int64_t x{},y{};
    const auto b=config_.world_bounds;
    while (work<budget && !discovery_->settling() && world_->object_shard_mutations_->pop(x,y)) {
        const auto changed=static_cast<std::uint32_t>((y-b.y)*b.width+x-b.x);
        const bool structural=discovery_->coheres(world_->stored_material(x,y));
        discovery_->structure_changed(changed,structural);
        const auto known=structural ? discovery_->graft(changed,[&](std::uint32_t at) {
                return discovery_->coheres(world_->stored_material(b.x+at%b.width,b.y+at/b.width));}) : discovery_->peel(changed);
        if (!known) discovery_->change(changed,structural);
        ++work;
    }
    if (discovery_->settling() || world_->object_shard_mutations_->pending()==0) {
        const auto before=discovery_->visited_cells();
        const auto finalized=discovery_->finalized_cells();
        // A shorter survey can advance a timed promotion across a solver
        // boundary. Keep the original work order while a loose body could
        // feed back into terrain or the liquid in a budgeted district.
        const bool idle=!survey_share_ || std::none_of(bodies_.begin(),bodies_.end(),
            [](const auto& body) {return body.has_body;});
        const auto advanced=discovery_->advance(budget-work,metrics_.promotions,[&](std::uint32_t at) {
            return world_->stored_material(b.x+at%b.width,b.y+at/b.width);
        },idle);
        work+=advanced;
        metrics_.frontier_work+=advanced;
        metrics_.frontier_finalized+=discovery_->finalized_cells()-finalized;
        metrics_.discovered_cells+=discovery_->visited_cells()-before;
    }
    refresh_admission(work);
    return work;
}

// The search for loose parts, as far as it goes without choosing one. Whoever has the
// World after its tick may do it there, so that the owner finds it done.
void Coordinator::survey_ahead() {
    if (!attached_ || geometry_pace_==0 || quarantined_ || pending_->present || world_->has_failed() || world_->is_tick_in_progress() ||
        world_->completed_tick_index()==0 || world_->object_shard_mutations_->exhausted()) return;
    ScopedTime timing{metrics_.discovery_ns};
    constexpr int kSteps=200;
    // With a share, a search that is not through goes on after the next tick, with more
    // each time, so that a World that never stops losing cells is still kept up with.
    const auto share=survey_share_==0 ? std::numeric_limits<std::uint32_t>::max() : survey_share_*(1U+std::min(survey_behind_,15U));
    std::uint32_t work=0;
    for (int step=0;step<kSteps && work<share;++step) {
        if (survey_waits() || admission_calls_>std::numeric_limits<std::uint64_t>::max()-9 || discovery_->exhausted() ||
            (admission_.census_complete && !discovery_->dirty() && world_->object_shard_mutations_->pending()==0)) {survey_behind_=0;return;}
        work+=std::max(1U,survey_step(std::min(config_.discovery_budget,share-work)));
    }
    ++survey_behind_;
}

void Coordinator::prepare_ahead() {
    if (survey_share_==0 || quarantined_ || paused() || world_->has_failed() || world_->is_tick_in_progress() || discovery_->exhausted() ||
        !discovery_->complete() || world_->object_shard_mutations_->pending()!=0 || admission_.reason!=AdmissionReason::Ready) return;
    (void)prepare_next();
}

Result Coordinator::prepare_next() {
    ScopedTime timing{metrics_.discovery_ns};
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return finish({Outcome::GenerationExhausted});
    if (paused()) return finish({Outcome::Busy, pending_->shard, pending_->transaction,
        pending_->present ? registry_.find(pending_->shard)->phase() : Phase::Suspended, "barrier already pending"});
    if (world_->has_failed() || world_->is_tick_in_progress() ||
        (world_->completed_tick_index()==0 && !config_.original_initial) ||
        world_->object_shard_mutations_->exhausted()) return finish({Outcome::Quarantined});
    if (attached_) for (const auto& shard:registry_.shards()) {
        // Losses still waiting for their new shape are waiting for its islands too.
        if (shard.phase()!=Phase::Active || !shard.geometry().split_pending || shard.geometry_dirty()) continue;
        if (shed_cells_!=0) {
            const auto shed=shed_island(shard.handle());
            if (shed==Outcome::Accepted) return finish({shed,shard.handle(),0,shard.phase(),"small island turned to rubble; no body needed"});
            if (shed==Outcome::Quarantined) return finish({shed,shard.handle(),0,shard.phase(),"rubble commit failed; inventory retained"});
        }
        if (std::none_of(bodies_.begin(),bodies_.end(),[](const auto& value) {return value.shard.id==0;})) {
            // No body slot for the island: do not work out again which it is.
            ++metrics_.fragment_refusals;
            if (auto* physical=body(shard.handle())) physical->fragment_deferred=true;
            continue;
        }
        const auto fragmented=capture_fragment(shard.handle());
        if (fragmented==Outcome::Accepted) return finish({fragmented,pending_->shard,pending_->transaction,
            Phase::Prepared,"disconnected island staged; parent retains inventory until physical reservation"});
        ++metrics_.fragment_refusals;
        if (fragmented!=Outcome::Capacity && fragmented!=Outcome::Unsupported)
            return finish({fragmented,shard.handle(),0,shard.phase(),"fragment source preflight refused"});
        if (auto* physical=body(shard.handle())) physical->fragment_deferred=true;
        // A refused split retains its complete compound body and continues
        // play. Another smaller detached World component may still fit.
    }
    if (survey_waits()) return finish({Outcome::Busy,{},0,Phase::Empty,"Survey waits for more bites"});
    if (survey_share_!=0) {
        // The owner looks after a small change itself; a long walk is for whoever has the World after its tick.
        constexpr std::uint32_t kOwnerShare=8192;
        const auto behind=[&] {return !discovery_->complete() || world_->object_shard_mutations_->pending()!=0;};
        for (std::uint32_t work=0;behind() && work<kOwnerShare && !discovery_->exhausted();) work+=std::max(1U,survey_step(std::min(config_.discovery_budget,kOwnerShare-work)));
        if (discovery_->exhausted()) return finish({Outcome::GenerationExhausted});
        if (behind()) return finish({Outcome::Busy,{},0,Phase::Empty,"Survey waits for the World's step"});
    }
    if (admission_calls_>std::numeric_limits<std::uint64_t>::max()-9) return finish({Outcome::GenerationExhausted});
    const bool cached=admission_.census_complete && !discovery_->dirty() &&
        world_->object_shard_mutations_->pending()==0;
    const auto old_slots=admission_slots_,old_area=admission_area_;
    const auto work=survey_step(config_.discovery_budget);
    if (discovery_->exhausted()) return finish({Outcome::GenerationExhausted});
    if (!admission_.census_complete) return finish({Outcome::Busy,{},0,Phase::Empty,"Discovering: bounded complete-component census in progress"});
    survey_now_=false;
    if (admission_.reason==AdmissionReason::BodySlots || admission_.reason==AdmissionReason::TotalArea) {
        const bool unchanged=cached && old_slots==admission_slots_ && old_area==admission_area_;
        if (unchanged) ++admission_.cached_capacity_calls;
        return finish({unchanged ? Outcome::Busy : Outcome::Capacity,{},0,Phase::Empty,
            admission_.reason==AdmissionReason::BodySlots ? "BodySlots: eligible inventory deferred in World; all owner slots occupied" :
                "TotalArea: eligible inventory deferred in World; retained bounding-box budget occupied"});
    }
    if (admission_.eligible==0) {
        const bool unchanged=cached && old_slots==admission_slots_ && old_area==admission_area_;
        if (admission_.reason==AdmissionReason::UnknownBoundary) return finish({unchanged ? Outcome::Busy : Outcome::UnknownBoundary,{},0,Phase::Empty,"UnknownBoundary: complete component touches the resident boundary"});
        if (admission_.refused_geometry) return finish({unchanged ? Outcome::Busy : Outcome::Capacity,{},0,Phase::Empty,admission_reason_name(admission_.reason)});
        return finish({Outcome::Busy,{},0,Phase::Empty,"no eligible detached component"});
    }
    // Three size-priority admissions followed by one oldest eligible admission.
    // A stable small candidate cannot be starved by an endless stream of larger
    // arrivals, and no frame-rate-dependent timing decides the priority.
    const auto root=discovery_->select((metrics_.promotions+1)%4==0,admission_area_,admission_calls_);
    if (root==ComponentDiscovery::kNone) {
        return finish({Outcome::Busy,{},0,Phase::Empty,"complete candidates await bounded live-admission retry"});
    }
    discovery_->retry(root);
    if (shed_cells_!=0 && shed_component(root)==Outcome::Accepted) {
        // A pane of glass leaves hundreds of these at once. Choosing the next one looks at all
        // that are left, so the others go now. No two of them touch: none changes another.
        for (const auto other:discovery_->roots()) {
            const auto& candidate=discovery_->candidate(other);
            if (other==root || candidate.cells>shed_cells_ || candidate.reason!=AdmissionReason::Ready ||
                candidate.retry_after>admission_calls_ || candidate.bbox_area()>admission_area_) continue;
            if (shed_component(other)==Outcome::Quarantined) return finish({Outcome::Quarantined});
        }
        return finish({Outcome::Accepted,{},0,Phase::Empty,"small detached part turned to rubble where it was"});
    }
    const auto result=capture_component(root);
    if (result==Outcome::Accepted) {
        refresh_admission(work);
        return finish({result,pending_->shard,pending_->transaction,Phase::Prepared,"complete priority-selected component"});
    }
    if (result==Outcome::Stale) discovery_->invalidate(discovery_->candidate(root).canonical);
    const auto reason=result==Outcome::PendingEvent ? AdmissionReason::PendingEvent :
        result==Outcome::Unsupported ? AdmissionReason::Obstructed :
        result==Outcome::Capacity && discovery_->candidate(root).reason==AdmissionReason::Ready ? AdmissionReason::StorageCapacity :
        discovery_->candidate(root).reason;
    if (result==Outcome::PendingEvent || result==Outcome::Unsupported ||
        (result==Outcome::Capacity && reason==AdmissionReason::StorageCapacity))
        discovery_->defer(root,reason,admission_calls_+8);
    refresh_admission(work);
    // Payload/obstacle refusals can change without a topology mutation. Keep
    // their complete membership cached, but reconsider the live admission.
    admission_.reason=reason;
    return finish({result,{},0,Phase::Empty,admission_reason_name(reason)});
}

bool Coordinator::validate_prepared() const noexcept {
    if (!pending_->present || world_->has_failed() || world_->is_tick_in_progress() ||
        world_->completed_tick_index()!=pending_->captured_tick ||
        world_->object_shard_mutations_->incarnation()!=pending_->watch_incarnation ||
        world_->object_shard_mutations_->revision()!=pending_->watch_revision) return false;
    const auto* shard=registry_.find(pending_->shard);
    if (pending_->source_parent.id) {
        const auto* parent=registry_.find(pending_->source_parent);const auto* physical=body(pending_->source_parent);
        return shard && parent && physical && physical->has_body && parent->phase()==Phase::Active &&
            parent->world_incarnation()==pending_->parent_world_incarnation &&
            parent->material_revision()==pending_->parent_material_revision &&
            parent->topology_revision()==pending_->parent_topology_revision &&
            parent->geometry().mask_digest==pending_->source_mask_digest &&
            parent->geometry().shape_digest==pending_->source_shape_digest &&
            physical->body_generation==pending_->source_body_generation &&
            physical->pose.body_generation==pending_->source_body_generation &&
            physical->pose.geometry_revision==pending_->parent_geometry_revision &&
            parent->geometry().revision==pending_->parent_geometry_revision &&
            parent->applied_physics_revision()==pending_->parent_geometry_revision &&
            physical->pose.pose_serial==pending_->parent_pose_serial &&
            parent->payload_digest()==pending_->parent_payload_digest;
    }
    if (!shard || pending_conflict(shard->bounds())) return false;
    for (const auto& c : pending_->cells) {
        if (world_->object_shard_mutations_->witness(c.x,c.y)!=c.witness) return false;
        if (pending_->foreground) {
            if (world_->stored_material(c.x,c.y)!=Material::Empty || protected_world_edit(c.x,c.y) ||
                immutable_occupied(c.x,c.y)) return false;
        } else if (inspect_world(c.x,c.y)!=c.payload || capture_blocked(c.x,c.y)) return false;
    }
    return true;
}
// The caller has just validated what is prepared, under the same exclusive ownership.
Outcome Coordinator::commit_prepared() {
    auto* shard=registry_.find(pending_->shard);
    if (!shard || shard->phase()!=Phase::PhysicsReserved) return Outcome::Stale;
    if (pending_->source_parent.id) {
        auto* parent=registry_.find(pending_->source_parent);auto* physical=body(pending_->source_parent);
        const auto old_mass=parent->geometry().mass;
        if (ingress_fences_.size()+pending_->fragment_fences.size()>ingress_fences_.capacity())
            return Outcome::Capacity;
        const auto transferred=registry_.commit_fragment(pending_->source_parent,pending_->shard,pending_->captured_tick);
        if (transferred!=Outcome::Accepted) {
            if (transferred==Outcome::Quarantined) quarantined_=true;
            return transferred;
        }
        preserve_material_point_velocity(pending_->source_parent,old_mass);
        physical->geometry_pending=true;physical->geometry_pending_tick=pending_->captured_tick;
        physical->geometry_pending_ns=now_ns();
        physical->fragment_deferred=false;
        ingress_fences_.insert(ingress_fences_.end(),pending_->fragment_fences.begin(),pending_->fragment_fences.end());
        const auto offset_x=shard->bounds().x-parent->bounds().x,offset_y=shard->bounds().y-parent->bounds().y;
        for (auto& exposure:exposures_) {
            if (exposure.shard!=pending_->source_parent || exposure.consumed) continue;
            const auto x=static_cast<std::int64_t>(exposure.cell%parent->bounds().width)-offset_x;
            const auto y=static_cast<std::int64_t>(exposure.cell/parent->bounds().width)-offset_y;
            if (x<0 || y<0 || x>=shard->bounds().width || y>=shard->bounds().height) continue;
            const auto local=static_cast<std::uint32_t>(y*shard->bounds().width+x);
            if (!shard->occupied(local) || shard->schedule(local).incarnation!=exposure.incarnation) continue;
            exposure.shard=pending_->shard;exposure.cell=local;
            exposure.geometry_revision=shard->geometry().revision;exposure.pose_serial=0;
        }
        ++metrics_.fragments;
        // No World debit, terrain mutation or chemistry clock occurs here.
        return Outcome::Accepted;
    }
    // Destination, temperatures, discovery, geometry and control receipt slots
    // are already reserved. Only admitted non-Water tuples cross this boundary.
    // No callbacks or physics step can observe the bounded exclusive commit.
    const auto debiting=now_ns();
    if (registry_.commit(pending_->shard)!=Outcome::Accepted) return Outcome::Stale;
    if (pending_->foreground) {
        // External authored inventory enters once, after the normal reservation.
        // No World material existed to debit or terrain collider to rebuild.
        for (const auto& c:pending_->cells)
            ++accounting_.authored_created[static_cast<std::uint16_t>(c.payload.material)];
        ++metrics_.promotions;
        return Outcome::Accepted;
    }
    try {
        // members() is row-major and the carrier has an empty padding
        // ring. Consecutive local indices are exactly one contiguous run.
        for (std::size_t first=0;first<pending_->cells.size();) {
            const auto& c=pending_->cells[first];
            auto end=first+1;
            while (end<pending_->cells.size() && pending_->cells[end].local==c.local+(end-first)) ++end;
            if (!world_->write_shard_debit(c.x,c.y,std::span{shard->cells_}.subspan(c.local,end-first)))
                throw std::logic_error("prepared World debit did not commit");
            first=end;
        }
    } catch (...) {
        // Exclusive commit has no callback or external observer. If an
        // unexpected writer failure nevertheless occurs, retain only debited
        // cells in this quarantined owner; undebited cells still belong to World.
        // Never blindly restore source cells or label partial progress a refusal.
        component_.clear();
        for (const auto& c:pending_->cells) {
            if (world_->stored_material(c.x,c.y)==Material::Empty) {
                ++accounting_.promoted[static_cast<std::uint16_t>(c.payload.material)];
                component_.push_back(c.local);
            }
        }
        (void)registry_.quarantine_partial_commit(pending_->shard,component_);quarantined_=true;
        return Outcome::Quarantined;
    }
    for (const auto& c : pending_->cells) ++accounting_.promoted[static_cast<std::uint16_t>(c.payload.material)];
    ++metrics_.promotions;
    metrics_.capture_debit_ns+=now_ns()-debiting;
    rebuild_terrain();
    pending_->terrain.clear();
    const auto bounds=config_.world_bounds;
    const auto columns=(bounds.width+63U)/64U;
    // Members arrive in row order. All cells in one run have the same
    // freshly rebuilt tile identity. Dedupe later runs as before.
    auto last_tile=std::numeric_limits<std::uint32_t>::max();
    for (const auto& c : pending_->cells) {
        const auto tile=static_cast<std::uint32_t>((c.y-bounds.y)/64)*columns+static_cast<std::uint32_t>((c.x-bounds.x)/64);
        if (tile==last_tile) continue;
        last_tile=tile;
        if (std::find_if(pending_->terrain.begin(),pending_->terrain.end(),[&](const auto& t){return t.id==tile;})==pending_->terrain.end())
            pending_->terrain.push_back(terrain_[tile].identity);
    }
    std::sort(pending_->terrain.begin(),pending_->terrain.end(),[](const auto& a,const auto& b){return a.id<b.id;});
    return Outcome::Accepted;
}

const Coordinator::Receipt* Coordinator::prior(std::uint64_t sequence) const noexcept {
    for (const auto& receipt : receipts_) if (receipt.sequence==sequence && sequence!=0) return &receipt;
    return nullptr;
}
Result Coordinator::remember(Result result,std::uint64_t fingerprint) noexcept {
    auto& slot=receipts_[result.transaction % receipts_.size()];
    retired_transaction_=std::max(retired_transaction_,slot.sequence);
    slot={result.transaction,fingerprint,result,{}};
    return finish(result);
}
Result Coordinator::quarantine(Handle h,const char* detail) noexcept {
    if (h.id) (void)registry_.quarantine(h);
    quarantined_=true;
    return finish({Outcome::Quarantined,h,pending_->transaction,Phase::Quarantined,detail});
}

Result Coordinator::apply_geometry_ack(const Acknowledgement& a) {
    auto* shard=registry_.find(a.shard);auto* b=body(a.shard);
    if (!shard || !b) return finish({Outcome::Stale,a.shard,a.transaction});
    const auto& geometry=shard->geometry();
    if (!shard->chemistry_allowed() || !b->has_body || a.body_generation!=b->body_generation || a.geometry_revision!=geometry.revision ||
        a.mask_digest!=geometry.mask_digest || a.shape_digest!=geometry.shape_digest)
        return finish({Outcome::Stale,a.shard,a.transaction,shard->phase(),"stale geometry receipt"});
    const auto result=shard->acknowledge_geometry(a.geometry_revision,a.mask_digest,a.shape_digest);
    if (result==Outcome::Accepted) {
        // The mask already reads every piece's own cells, so of several receipts due
        // together only the last needs to lay it; no tick starts before that one.
        const bool last=!geometry_pace_ || std::none_of(bodies_.begin(),bodies_.end(),
            [&](const BodyView& other) {return &other!=b && other.geometry_pending;});
        if (last && geometry_pace_) mask_due_=true;
        else if (last && rebuild_mask(false)!=Outcome::Accepted) return quarantine(a.shard,"new geometry mask application failed");
        b->geometry_pending=false; b->pose.geometry_revision=geometry.revision;
        if (b->geometry_pending_ns) metrics_.maximum_geometry_wait_ns=std::max(metrics_.maximum_geometry_wait_ns,now_ns()-b->geometry_pending_ns);
        metrics_.maximum_geometry_age=std::max(metrics_.maximum_geometry_age,world_->completed_tick_index()-b->geometry_pending_tick);
        b->geometry_pending_ns=0;
    }
    return finish({result,a.shard,a.transaction,shard->phase()});
}

Result Coordinator::acknowledge(const Acknowledgement& a) {
    if (fragment_hold_pending()) return finish({Outcome::Fenced,a.shard,a.transaction,
        Phase::Suspended,"experimental fragment hold requires transaction-bound physical receipts"});
    if (static_cast<unsigned>(a.kind)>static_cast<unsigned>(AckKind::ReabsorptionComplete))
        return finish({Outcome::Invalid,a.shard,a.transaction,Phase::Empty,"unknown acknowledgement kind"});
    if (a.kind==AckKind::ReabsorptionFrozen || a.kind==AckKind::ReabsorptionComplete)
        return acknowledge_reabsorption(a);
    if (pending_->present && pending_->reabsorption && pending_->shard==a.shard)
        return finish({Outcome::Fenced,a.shard,a.transaction,Phase::Active,"reabsorption requires its exact physical handoff receipts"});
    const auto fingerprint=ack_fingerprint(a);
    if (a.shard.session!=session_) return finish({Outcome::Retired,a.shard,a.transaction});
    auto* shard=registry_.find(a.shard); auto* b=body(a.shard);
    if (!shard || !b) return finish({Outcome::Stale,a.shard,a.transaction});
    const auto& geometry=shard->geometry();
    if (a.kind==AckKind::GeometryInstalled) return apply_geometry_ack(a);
    if (a.kind==AckKind::BodyRetired) {
        if (shard->phase()!=Phase::Draining || shard->counts().structural || a.body_generation!=b->body_generation ||
            a.geometry_revision!=geometry.revision || a.mask_digest!=geometry.mask_digest || a.shape_digest!=geometry.shape_digest)
            return finish({Outcome::Stale,a.shard});
        b->has_body=false; b->geometry_pending=false;
        if (b->geometry_pending_ns) metrics_.maximum_geometry_wait_ns=std::max(metrics_.maximum_geometry_wait_ns,now_ns()-b->geometry_pending_ns);
        b->geometry_pending_ns=0;
        if (rebuild_mask(false)!=Outcome::Accepted) return quarantine(a.shard,"retired-body occupancy removal failed");
        return finish({Outcome::Accepted,a.shard,a.transaction,shard->phase()});
    }
    const auto kind=static_cast<std::size_t>(a.kind);
    if (!pending_->present || pending_->transaction!=a.transaction || pending_->shard!=a.shard) {
        if (const auto* done=prior(a.transaction); done && kind<3 && done->acknowledgements[kind]==fingerprint) return done->result;
        return finish({a.transaction<next_transaction_ ? Outcome::Expired : Outcome::Stale,a.shard,a.transaction});
    }
    if (pending_->acknowledgements[kind]) {
        if (pending_->acknowledgements[kind]!=fingerprint) return finish({Outcome::Stale,a.shard,a.transaction});
        return finish({Outcome::Accepted,a.shard,a.transaction,shard->phase(),"duplicate acknowledgement"});
    }
    if (a.body_generation!=b->body_generation || a.payload_digest!=pending_->payload_digest ||
        a.geometry_revision!=geometry.revision || a.mask_digest!=geometry.mask_digest || a.shape_digest!=geometry.shape_digest)
        return finish({Outcome::Stale,a.shard,a.transaction,shard->phase(),"receipt identity mismatch"});
    if (a.kind==AckKind::PhysicsReserved) {
        {
            ScopedTime checking{metrics_.capture_validate_ns};
            if (shard->phase()!=Phase::Prepared || !validate_prepared()) return finish({Outcome::Stale,a.shard,a.transaction});
        }
        auto result=registry_.reserve_physics(a.shard);
        if (result==Outcome::Accepted) result=commit_prepared();
        if (result!=Outcome::Accepted) return finish({result,a.shard,a.transaction,shard->phase()});
        b->has_body=true;
        if (shard->area()>kUsualPieceArea) {
            // The one place a slot grows: a piece this large is born here, while the World waits for it anyway.
            const auto slot=static_cast<std::size_t>(b-bodies_.data());const auto room=static_cast<std::size_t>(shard->area());
            if (slot<body_rasters_.size()) body_rasters_[slot].runs.reserve(room);
            if (slot<facts_.size()) {auto& f=facts_[slot];f.cells.reserve(room*2U);f.runs.reserve(room*2U);f.openings.reserve(room/6U+1U);f.pockets.reserve(room/3U+1U);}
        }
    } else if (a.kind==AckKind::TerrainInstalled) {
        if (shard->phase()!=Phase::CommittedInactive || a.terrain.size()!=pending_->terrain.size())
            return finish({Outcome::Stale,a.shard,a.transaction});
        for (std::size_t i=0;i<a.terrain.size();++i)
            if (a.terrain[i]!=pending_->terrain[i]) return finish({Outcome::Stale,a.shard,a.transaction,shard->phase(),"terrain was not installed exactly"});
        (void)registry_.advance(a.shard,Phase::CommittedInactive,Phase::TerrainInstalled);
        const auto result=rebuild_mask(false);
        if (result!=Outcome::Accepted) {
            static thread_local char why[200];
            std::snprintf(why,sizeof why,"postcommit mask application refused; inventory retained (outcome %d, %s %s, mask %zu of %zu, displaced %zu of %zu)",
                static_cast<int>(result),motion_diagnostic_.stage ? motion_diagnostic_.stage : "-",motion_diagnostic_.predicate ? motion_diagnostic_.predicate : "-",
                proposed_indices_.size(),proposed_indices_.capacity(),relocations_.size(),relocations_.capacity());
            return quarantine(a.shard,why);
        }
        (void)registry_.advance(a.shard,Phase::TerrainInstalled,Phase::MaskApplied);
        (void)registry_.advance(a.shard,Phase::MaskApplied,Phase::ReadyToActivate);
    } else if (a.kind==AckKind::BodyActivated) {
        if (shard->phase()!=Phase::ReadyToActivate) return finish({Outcome::Stale,a.shard,a.transaction});
        if (pending_->source_parent.id) {
            const auto* parent=registry_.find(pending_->source_parent);
            if (!parent || parent->applied_physics_revision()!=parent->geometry().revision)
                return finish({Outcome::Fenced,a.shard,a.transaction,shard->phase(),
                    "fragment activation requires exact parent geometry installation"});
        }
        if (shard->acknowledge_geometry(geometry.revision,geometry.mask_digest,geometry.shape_digest)!=Outcome::Accepted ||
            registry_.advance(a.shard,Phase::ReadyToActivate,Phase::Active)!=Outcome::Accepted)
            return quarantine(a.shard,"activation storage identity failed");
        pending_->acknowledgements[kind]=fingerprint;
        const auto result=remember({Outcome::Accepted,a.shard,a.transaction,Phase::Active},fingerprint);
        receipts_[a.transaction % receipts_.size()].acknowledgements=pending_->acknowledgements;
        pending_->present=false;
        metrics_.maximum_pause_ns=std::max(metrics_.maximum_pause_ns,now_ns()-pause_started_ns_);
        return result;
    }
    pending_->acknowledgements[kind]=fingerprint;
    return finish({Outcome::Accepted,a.shard,a.transaction,shard->phase()});
}

Result Coordinator::cancel(std::uint64_t transaction) {
    if (const auto* done=prior(transaction);done && !(pending_->present && pending_->reabsorption && pending_->transaction==transaction))
        return done->result;
    if (!pending_->present || transaction!=pending_->transaction)
        return finish({transaction<next_transaction_ ? Outcome::Expired : Outcome::Stale,{},transaction});
    const auto h=pending_->shard;
    if (pending_->reabsorption) {
        if (pending_->world_committed) return finish({Outcome::Fenced,h,transaction,Phase::Draining,
            "World handoff already committed; complete physical retirement"});
        pending_->present=false;
        return remember({Outcome::Cancelled,h,transaction,Phase::Active,
            "reabsorption cancelled before physical freeze; inventory remains with body"},pending_->action_fingerprint);
    }
    auto* shard=registry_.find(h);
    if (shard->owns_inventory()) return quarantine(h,"cancel after commit retains inactive shard inventory");
    const auto result=registry_.cancel_precommit(h);
    if (auto* b=body(h)) *b={};
    pending_->present=false;
    return remember({result==Outcome::Accepted ? Outcome::Cancelled : result,h,transaction,Phase::Retired},0);
}

void Coordinator::rebuild_terrain(bool bites_may_wait) {
    const auto source_revision=world_->hard_surface_revision();
    const auto now=world_->completed_tick_index();
    bool waiting=false;
    // Neither revision sees all changes of custody. Even a temperature
    // edit can invalidate a stationary exclusion, and a fresh witness can
    // restore it at the same address. Revisit just the affected tiles below.
    if (terrain_source_revision_==source_revision && !terrain_waits_ &&
        terrain_claim_geometry_revision_==protected_claim_geometry_revision_ &&
        std::none_of(protected_motion_claims_.begin(),protected_motion_claims_.end(),
            [](const auto& claim) {return claim.relocatable;})) return;
    const auto start=now_ns(); const auto bounds=config_.world_bounds;
    const auto columns=(bounds.width+63U)/64U;
    const bool may_defer=attached_ && bites_may_wait && geometry_pace_!=0 &&
        protected_motion_claims_.empty() && bounds.width%64==0 && bounds.height%64==0;
    const auto prior_build=metrics_.terrain_build_ns,prior_claim=metrics_.terrain_claim_ns;
    if (!protected_motion_claims_.empty()) {
        ScopedTime timing{metrics_.terrain_claim_ns};
        // Group just the authenticated exclusions. A finite-mass particle cannot
        // also be installed as infinite-mass terrain. Unrelated tiles stay clean.
        static_assert(kProtectedMotionClaimCapacity<=UINT16_MAX);
        for (std::size_t i=0;i<protected_motion_claims_.size();++i) {
            const auto& claim=protected_motion_claims_[i];
            if (!claim.relocatable || claim.witness!=world_->stored_mutation_witness(claim.x,claim.y) ||
                claim.payload!=inspect_world(claim.x,claim.y)) continue;
            const auto index=static_cast<std::size_t>((claim.y-bounds.y)/64)*columns+
                static_cast<std::size_t>((claim.x-bounds.x)/64);
            terrain_pending_[index/64U]|=std::uint64_t{1}<<(index%64U);
            terrain_claim_next_[i]=terrain_claim_heads_[index];
            terrain_claim_heads_[index]=static_cast<std::uint16_t>(i+1);
        }
    }
    for (std::size_t word=0;word<(terrain_.size()+63U)/64U;++word) {
        // The lab has no journal. Attached worlds coalesce successive edits,
        // pending bites and both ends of moved claims, in original tile order.
        std::uint64_t dirty=UINT64_MAX;
        if (attached_ && world_->object_shard_mutations_) {
            dirty=world_->object_shard_mutations_->take_tiles(word)|terrain_pending_[word];
            terrain_pending_[word]=0;
        }
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN)
        for (auto clean=~dirty;clean;clean&=clean-1) {
            const auto index=word*64U+static_cast<unsigned>(std::countr_zero(clean));
            if (index>=terrain_.size()) break;
            const auto& tile=terrain_[index];
            for (unsigned y=0;y<64;++y) for (unsigned x=0;x<64;++x) {
                const bool solid=resident(tile.x+x,tile.y+y) &&
                    MaterialRules::is_hard_surface(world_->stored_material(tile.x+x,tile.y+y));
                if (solid!=((tile_rows_[index][y]>>x)&1U)) std::terminate();
            }
        }
#endif
        for (;dirty;dirty&=dirty-1) {
            const auto bit=static_cast<unsigned>(std::countr_zero(dirty));
            const auto index=word*64U+bit;
            if (index>=terrain_.size()) break;
            ++metrics_.terrain_tiles_checked;
            auto& tile=terrain_[index];
            tile.x=bounds.x+static_cast<std::int64_t>(index%columns)*64;
            tile.y=bounds.y+static_cast<std::int64_t>(index/columns)*64;
            std::array<std::uint64_t,64> rows{};
            if (attached_ && resident(tile.x+63,tile.y+63)) {
                world_->hard_rows(tile.x,tile.y,rows);
            } else {
                // Right and bottom edge tiles must never import neighbouring
                // cells from outside the configured World bounds.
                for (unsigned y=0;y<64;++y) for (unsigned x=0;x<64;++x)
                    if (resident(tile.x+x,tile.y+y) &&
                        MaterialRules::is_hard_surface(world_->stored_material(tile.x+x,tile.y+y)))
                        rows[y]|=std::uint64_t{1}<<x;
            }
            if (attached_ && terrain_claim_heads_[index]) {
                for (auto link=terrain_claim_heads_[index];link;link=terrain_claim_next_[link-1U]) {
                    const auto& claim=protected_motion_claims_[link-1U];
                    rows[static_cast<std::size_t>(claim.y-tile.y)]&=~(std::uint64_t{1}<<(claim.x-tile.x));
                }
                terrain_claim_heads_[index]=0;
                // Restore the underlying bits when this claim goes away.
                terrain_pending_[word]|=std::uint64_t{1}<<bit;
            }
            if (attached_ && tile.identity.revision && rows==tile_rows_[index]) {terrain_since_[index]=0;continue;}
            if (may_defer && tile.identity.revision) {
                int lost=0;bool only_lost=true;
                for (std::size_t y=0;y<rows.size() && only_lost;++y) {
                    only_lost=(rows[y]&~tile_rows_[index][y])==0;lost+=std::popcount(tile_rows_[index][y]&~rows[y]);
                }
                if (only_lost && lost<=static_cast<int>(kGeometryNibble)) {
                    if (!terrain_since_[index]) terrain_since_[index]=now+1;
                    if (now+1-terrain_since_[index]<geometry_pace_) {
                        terrain_pending_[word]|=std::uint64_t{1}<<bit;
                        ++metrics_.terrain_deferred;waiting=true;continue;
                    }
                }
            }
            if (attached_) {terrain_since_[index]=0;tile_rows_[index]=rows;}
            ScopedTime timing{metrics_.terrain_build_ns};
            // Preserve the eight-byte bool digest, including zero padding.
            constexpr auto stride=[] {
                std::uint64_t h=1;
                for (int i=0;i<8;++i) h*=1099511628211ULL;
                return h;
            }();
            constexpr auto empty_row=[] {
                std::uint64_t h=1;
                for (int i=0;i<64;++i) h*=stride;
                return h;
            }();
            std::uint64_t digest=1469598103934665603ULL;
            for (const auto row:rows) {
                if (!row) {digest*=empty_row;continue;}
                for (unsigned x=0;x<64;++x) digest=(digest^((row>>x)&1U))*stride;
            }
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN)
            std::uint64_t reference=1469598103934665603ULL;
            for (unsigned y=0;y<64;++y) for (unsigned x=0;x<64;++x) {
                const auto wx=tile.x+x,wy=tile.y+y;
                const bool moving=std::any_of(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                    [&](const ProtectedMotionClaim& claim) {
                        return claim.x==wx && claim.y==wy && claim.relocatable &&
                            claim.witness==world_->stored_mutation_witness(wx,wy) && claim.payload==inspect_world(wx,wy);
                    });
                const bool solid=!moving && resident(wx,wy) && MaterialRules::is_hard_surface(world_->stored_material(wx,wy));
                if (solid!=((rows[y]>>x)&1U)) std::terminate();
                hash_word(reference,solid);
            }
            if (reference!=digest) std::terminate();
#endif
            if (tile.identity.revision && tile.identity.digest==digest) continue;
            tile.identity={static_cast<std::uint32_t>(index),tile.identity.revision+1,digest};
            ++terrain_epoch_;++metrics_.terrain_rebuilt;
            tile.rectangles.clear();
            // Only a run starting in the same column in the preceding row
            // can extend. Keep the original row-major creation and slot order.
            std::array<std::uint16_t,64> last{};
            for (std::uint16_t y=0;y<64;++y) for (auto row=rows[y];row;) {
                const auto first=static_cast<std::uint16_t>(std::countr_zero(row));
                const auto width=static_cast<std::uint16_t>(std::countr_one(row>>first));
                row&=row+(std::uint64_t{1}<<first); // Clear the lowest run, even one ending at bit 63.
                if (last[first]) {
                    auto& rect=tile.rectangles[last[first]-1U];
                    if (rect.y+rect.height==y && rect.width==width) {++rect.height;continue;}
                }
                tile.rectangles.push_back({first,y,width,1});
                last[first]=static_cast<std::uint16_t>(tile.rectangles.size());
            }
        }
    }
    const auto elapsed=now_ns()-start;
    metrics_.terrain_ns+=elapsed;
    metrics_.terrain_scan_ns+=elapsed-(metrics_.terrain_build_ns-prior_build)-(metrics_.terrain_claim_ns-prior_claim);
    terrain_waits_=waiting;
    terrain_source_revision_=source_revision;
    terrain_claim_geometry_revision_=protected_claim_geometry_revision_;
}

// One derived World mask is shared by all bodies. Contact history is captured
// before conservative relocation, so a brief Water touch cannot be erased by
// the mechanical overlap solver before the next combustion opportunity.
// The World and the composition are what the last accepted plan left behind.
// The composition receipt expires on every World tick, edit, clear or owner
// replacement, and the material revision on any stored-cell change.
bool Coordinator::accepted_plan_current() const noexcept {
    return attached_ && !microfragment_active() && protected_motion_claims_.empty() &&
        world_->object_shard_mutations_ && !world_->object_shard_mutations_->exhausted() &&
        composed_material_revision_==world_material_revision() &&
        world_->transient_composition_current(accepted_composition_);
}

// What the per-substep passes ask of a piece's own material. It changes only
// when a cell of the piece does, so it is worked out once per material revision.
const Coordinator::BodyFacts& Coordinator::facts(const Shard& shard,std::size_t slot) {
    auto& f=facts_[slot];
    if (f.shard==shard.handle() && f.revision==shard.material_revision()) return f;
    const std::size_t w=shard.bounds().width,h=shard.bounds().height,area=shard.area();
    const auto structural=shard.structural_mask(),occupied=shard.occupied_mask();
    const auto each=[](std::span<const std::uint64_t> mask,const auto& visit) {
        for (std::size_t word=0;word<mask.size();++word)
            for (auto bits=mask[word];bits;bits&=bits-1) visit(word*64+static_cast<std::size_t>(std::countr_zero(bits)));
    };
    f.fuel=f.burning=false;
    each(occupied,[&](std::size_t at) {
        const auto cell=shard.payload(at);
        if (material_mechanical::shard_fuel(cell.material)) {f.fuel=true;f.burning=f.burning || cell.state_b!=0;}
    });
    // A pocket needs a structural floor and its whole column open above it, so
    // the only candidate in a column stands on the column's topmost cell.
    f.openings.clear();f.pockets.clear();
    for (std::size_t x=0;x<w;++x) {
        std::size_t floor=x;
        while (floor<area && !(structural[floor/64]>>(floor%64)&1U)) floor+=w;
        if (floor>=area || floor<w) continue;
        const auto at=floor-w;
        const auto opening=contact::pocket_opening(shard,at,false);
        if (opening.outcome!=Outcome::Accepted) continue;
        if (x==opening.min_x) f.openings.push_back(opening);
        if (!shard.occupied(at) && contact::pocket_opening(shard,at).outcome==Outcome::Accepted)
            f.pockets.push_back(static_cast<std::uint32_t>(at));
    }
    // Both lists are read in cell order.
    std::sort(f.pockets.begin(),f.pockets.end());
    std::sort(f.openings.begin(),f.openings.end(),[](const auto& p,const auto& q) {return std::pair{p.row,p.min_x}<std::pair{q.row,q.min_x};});
    if (attached_) {
        // With a margin of two cells: the material, the cells touching it, and
        // open space; and for the first and last how far they go on each way.
        const auto stride=w+4,rows=h+4,size=stride*rows;
        f.cells.assign(size,kOpen);
        const auto solid=[&](std::size_t at) {
            auto* cell=f.cells.data()+(at/w+1)*stride+at%w+1;
            for (int row=0;row<3;++row,cell+=stride) for (int i=0;i<3;++i) if (cell[i]==kOpen) cell[i]=kEdge;
            cell[1-2*static_cast<std::ptrdiff_t>(stride)]=kSolid;
        };
        each(structural,solid);
        if (shard.counts().cargo) for (std::size_t at=0;at<area;++at) if (shard.role(at)==Role::Cargo) solid(at);
        f.runs.resize(size);
        // Separate row boundaries avoid dividing by the padded width
        // twice per cell. The two passes still visit the same neighbours in
        // the same order, including the full two-cell margin.
        for (std::size_t row=0;row<size;row+=stride) {
            const auto end=row+stride;
            for (auto at=row;at<end;++at) {
                f.runs[at].left=static_cast<std::uint16_t>(at!=row && f.cells[at-1]==f.cells[at] ? f.runs[at-1].left+1 : 1);
                f.runs[at].up=static_cast<std::uint16_t>(row && f.cells[at-stride]==f.cells[at] ? f.runs[at-stride].up+1 : 1);
            }
        }
        for (auto end=size;end;end-=stride) {
            const auto row=end-stride;
            for (auto at=end;at-->row;) {
                f.runs[at].right=static_cast<std::uint16_t>(at+1!=end && f.cells[at+1]==f.cells[at] ? f.runs[at+1].right+1 : 1);
                f.runs[at].down=static_cast<std::uint16_t>(end!=size && f.cells[at+stride]==f.cells[at] ? f.runs[at+stride].down+1 : 1);
            }
        }
    }
    f.shard=shard.handle();f.revision=shard.material_revision();
    return f;
}

// World cells covered by one body, in row order. A cell whose centre lies in an
// occupied local cell always passes the per-cell test below; only cells centred
// outside the material need the original test, against at most nine squares.
// A row crosses the piece in straight lines, so the following cells share the
// answer until the line leaves this strip of equal local cells.
Outcome Coordinator::raster_inverse(const Shard& shard,const BodyView& b,std::size_t slot,BodyRaster& raster) {
    const auto sb=shard.bounds(); const auto wb=config_.world_bounds;
    const int w=sb.width,h=sb.height;
    const auto& known=facts(shard,slot);const auto* const map=known.cells.data();const auto* const runs=known.runs.data();
    const auto c=std::cos(b.pose.rotation),s=std::sin(b.pose.rotation);
    const auto half=(std::abs(c)+std::abs(s))*.5;
    // Reach of the acceptance test in local cells, plus rounding room.
    const double reach=half+.5+1e-9;
    double lowy=1e300,highy=-1e300;
    for (const auto lx:{0.,static_cast<double>(w)}) for (const auto ly:{0.,static_cast<double>(h)}) {
        const auto y=b.pose.y+s*lx+c*ly;lowy=std::min(lowy,y);highy=std::max(highy,y);
    }
    const auto y0=static_cast<std::int64_t>(std::floor(lowy-1)),y1=static_cast<std::int64_t>(std::floor(highy+1));
    const int stride=w+4;
    // Steps until a centre moves out of a strip along x or y of the piece.
    const bool lengthwise=std::abs(c)>=std::abs(s);
    const double per_x=c!=0 ? 1./std::abs(c) : 1e300,per_y=s!=0 ? 1./std::abs(s) : 1e300;
    for (auto y=y0;y<=y1;++y) {
        const auto dy=static_cast<double>(y)+.5-b.pose.y;
        // local = (c*dx+s*dy, -s*dx+c*dy); clip dx to the widened local box.
        double lo=-1e300,hi=1e300;
        const auto clip=[&](double k,double m,double top) { // -1 <= k*dx+m <= top+1
            if (std::abs(k)<1e-12) {if (m<-1.5 || m>top+1.5) hi=-1e301;return;}
            auto p=(-1.0-m)/k,q=(top+1.0-m)/k; if (p>q) std::swap(p,q);
            lo=std::max(lo,p);hi=std::min(hi,q);
        };
        clip(c,s*dy,w);clip(-s,c*dy,h);
        if (lo>hi) continue;
        const auto x0=static_cast<std::int64_t>(std::floor(lo+b.pose.x-.5)),x1=static_cast<std::int64_t>(std::ceil(hi+b.pose.x-.5));
        const bool inside=y>=wb.y && y<wb.y+wb.height && x0>=wb.x && x1<wb.x+wb.width;
        const auto row=(y-wb.y)*static_cast<std::int64_t>(wb.width)-wb.x;
        for (auto x=x0;x<=x1;) {
            const auto dx=static_cast<double>(x)+.5-b.pose.x;
            const auto lx=c*dx+s*dy,ly=-s*dx+c*dy;
            if (lx<-1.5 || ly<-1.5 || lx>=w+1.5 || ly>=h+1.5) {++x;continue;}
            const auto ix=static_cast<int>(lx+2)-2,iy=static_cast<int>(ly+2)-2;
            const auto index=(iy+2)*stride+ix+2;
            const auto kind=map[index];
            std::int64_t run=1;
            if (kind!=kEdge) {
                const auto& strip=runs[index];
                const double before_x=lengthwise ? strip.left-1 : 0,after_x=lengthwise ? strip.right : 1;
                const double before_y=lengthwise ? 0 : strip.up-1,after_y=lengthwise ? 1 : strip.down;
                const auto along=c!=0 ? (c>0 ? ix+after_x-lx : lx-ix+before_x)*per_x : 1e300;
                const auto across=s!=0 ? (s<0 ? iy+after_y-ly : ly-iy+before_y)*per_y : 1e300;
                run=std::min(x1-x+1,static_cast<std::int64_t>(std::max(0.,std::min({along,across,1e6})-1e-7))+1);
            }
            if (kind==kOpen) {x+=run;continue;}
            if (kind==kEdge) {
                bool covered=false;
                // Exactly on a cell edge the centre belongs to either square; both pass.
                for (int j=std::max(0,iy-1);j<=std::min(h-1,iy+1) && !covered;++j) for (int i=std::max(0,ix-1);i<=std::min(w-1,ix+1) && !covered;++i) {
                    if (map[(j+2)*stride+i+2]!=kSolid) continue;
                    if (std::abs(i+.5-lx)>reach || std::abs(j+.5-ly)>reach) continue;
                    const auto cx=b.pose.x+c*(static_cast<double>(i)+.5)-s*(static_cast<double>(j)+.5),cy=b.pose.y+s*(static_cast<double>(i)+.5)+c*(static_cast<double>(j)+.5);
                    const auto ex=static_cast<double>(x)+.5-cx,ey=static_cast<double>(y)+.5-cy;
                    covered=!(std::abs(ex)>=half+.5 || std::abs(ey)>=half+.5 || std::abs(ex*c+ey*s)>=half+.5 || std::abs(-ex*s+ey*c)>=half+.5);
                }
                if (!covered) {++x;continue;}
            }
            if (!inside) for (std::int64_t i=0;i<run;++i) if (!resident(x+i,y)) return Outcome::NotResident;
            if (!raster.cover(static_cast<std::uint32_t>(row+x),static_cast<std::uint32_t>(run),static_cast<std::uint32_t>(wb.width))) return Outcome::Capacity;
            x+=run;
        }
    }
    raster.shard=b.shard;raster.body_generation=b.body_generation;
    raster.geometry_revision=shard.geometry().revision;raster.material_revision=shard.material_revision();
    raster.x=b.pose.x;raster.y=b.pose.y;raster.rotation=b.pose.rotation;raster.valid=true;
    return Outcome::Accepted;
}

// Every body whose pose or cells changed draws its own list, touching nothing
// another body reads, so the idle World's workers can draw them side by side.
// Merging stays in slot order on the owner, so the mask is the same either way.
// A moved or retired winner can uncover a lower-priority body. Erase whole
// words in both its old and new rasters and replay all intersecting runs in
// slot order. If any old list was unavailable, use the complete repaint.
bool Coordinator::begin_mask_patch() {
    if (!painted_ || proposed_indices_.empty()) return false;
    damaged_slots_.clear();
    std::size_t changed=0;
    for (std::size_t slot=0;slot<body_rasters_.size();++slot) {
        const auto& raster=body_rasters_[slot];const auto& b=bodies_[slot];const auto* shard=registry_.find(b.shard);
        const bool absent=!shard || !shard->owns_inventory() || !b.has_body ||
            (pending_->present && pending_->reabsorption && pending_->reabsorption_mask_removed && pending_->shard==b.shard);
        const auto old=painted_rasters_[slot];
        if (old && (!raster.valid || old!=raster.serial)) return false;
        if (absent ? !old : old && raster_current(raster,*shard,b)) continue;
        // Widespread movement is cheaper to repaint directly.
        changed+=old ? raster.cells : 0;
        if (changed>proposed_indices_.size()/3U) return false;
        damaged_slots_.push_back(static_cast<std::uint32_t>(slot));
    }
    if (damaged_slots_.empty()) return false;
    painted_=false; // Partial work may never service a retry as a complete mask.
    std::fill(damaged_words_.begin(),damaged_words_.end(),0U);
    clear_damaged_words();
    return true;
}

void Coordinator::clear_damaged_words() {
    for (const auto slot:damaged_slots_) for (const auto& run:body_rasters_[slot].runs) {
        for (auto w=run.at>>6;w<=((run.at+run.count-1U)>>6);++w) {
            if (damaged_words_[w]) continue;
            damaged_words_[w]=1U;++metrics_.raster_patch_words;
            if (!mask_words_[w]) continue;
            const auto base=static_cast<std::size_t>(w)<<6;
            std::fill_n(proposed_mask_.data()+base,std::min<std::size_t>(64,proposed_mask_.size()-base),std::uint16_t{0});
            mask_words_[w]=0;
        }
    }
}

void Coordinator::draw_rasters() {
    raster_jobs_.clear();
    std::size_t area=0;
    for (std::size_t slot=0;slot<body_rasters_.size();++slot) {
        raster_verdicts_[slot]=Outcome::Accepted;
        const auto& b=bodies_[slot]; const auto* shard=registry_.find(b.shard); auto& raster=body_rasters_[slot];
        if (!shard || !shard->owns_inventory() || !b.has_body || raster_current(raster,*shard,b)) continue;
        if (pending_->present && pending_->reabsorption && pending_->reabsorption_mask_removed && pending_->shard==b.shard)
            continue;
        raster.valid=false;raster.serial=0;raster.runs.clear();raster.cells=0;
        (void)facts(*shard,slot); // May allocate, so it is settled before any worker starts.
        raster_jobs_.push_back(static_cast<std::uint32_t>(slot));area+=shard->area();
    }
    const auto draw=[](void* self,std::size_t job) noexcept {
        auto& owner=*static_cast<Coordinator*>(self);const auto slot=owner.raster_jobs_[job];const auto& b=owner.bodies_[slot];
        owner.raster_verdicts_[slot]=owner.raster_inverse(*owner.registry_.find(b.shard),b,slot,owner.body_rasters_[slot]);
    };
    constexpr std::size_t kWorthSharing=12288;
    if (raster_jobs_.size()>1 && area>=kWorthSharing && world_->run_owner_tasks(raster_jobs_.size(),this,draw)) return;
    for (std::size_t job=0;job<raster_jobs_.size();++job) draw(this,job);
}

bool Coordinator::raster_current(const BodyRaster& raster,const Shard& shard,const BodyView& b) noexcept {
    return raster.valid && raster.shard==b.shard && raster.body_generation==b.body_generation &&
        raster.geometry_revision==shard.geometry().revision && raster.material_revision==shard.material_revision() &&
        raster.x==b.pose.x && raster.y==b.pose.y && raster.rotation==b.pose.rotation;
}

// Bodies are painted in slot order, so what is already covered keeps its owner.
void Coordinator::paint_run(std::uint32_t at,std::uint32_t count,std::uint16_t id) noexcept {
    metrics_.raster_paint_cells+=count;
    mask_low_=std::min(mask_low_,at>>6);mask_high_=std::max(mask_high_,(at+count-1U)>>6);
    for (auto from=at,left=count;left!=0;) {
        const auto bit=from&63U,n=std::min(left,64U-bit);
        mask_words_[from>>6]|=(n==64U ? ~std::uint64_t{0} : ((std::uint64_t{1}<<n)-1U))<<bit;
        from+=n;left-=n;
    }
    auto* mask=proposed_mask_.data()+at;
    for (std::uint32_t i=0;i<count;++i) mask[i]=mask[i] ? mask[i] : id;
}

void Coordinator::clear_painted() noexcept {
    if (mask_low_<=mask_high_) for (auto word=mask_low_;word<=mask_high_;++word) if (mask_words_[word]!=0) {
        const auto at=static_cast<std::size_t>(word)<<6;
        std::fill_n(proposed_mask_.data()+at,std::min<std::size_t>(64,proposed_mask_.size()-at),std::uint16_t{0});
        mask_words_[word]=0;
    }
    mask_low_=UINT32_MAX;mask_high_=0;painted_=false;
    proposed_indices_.clear();band_count_=0;
}

bool Coordinator::room_near(std::int64_t x,std::int64_t y,int radius) {
    const auto wb=config_.world_bounds;
    const auto columns=(static_cast<std::size_t>(wb.width)+15U)/16U;
    const auto x0=std::max(x-radius,wb.x)-wb.x,x1=std::min(x+radius,wb.x+wb.width-1)-wb.x;
    const auto y0=std::max(y-radius,wb.y)-wb.y,y1=std::min(y+radius,wb.y+wb.height-1)-wb.y;
    for (auto ty=y0/16;ty<=y1/16;++ty) for (auto tx=x0/16;tx<=x1/16;++tx) {
        auto& room=room_[static_cast<std::size_t>(ty)*columns+static_cast<std::size_t>(tx)];
        if (room.plan!=room_plan_) {
            room={room_plan_,false};
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_ROOM)
            if (plain_room_search_) {room.any=room_in_plain_sight(tx*16,ty*16);if (room.any) return true;continue;}
#endif
            for (auto cy=ty*16;cy<std::min<std::int64_t>(ty*16+16,wb.height) && !room.any;++cy) room.any=free_bits(tx*16,cy,16U)!=0;
        }
        if (room.any) return true;
    }
    return false;
}

// Every painted cell in row order, which is the old relocation priority and the
// composer's input contract whatever order bodies and shapes come in.
bool Coordinator::list_painted() {
    proposed_indices_.clear();band_count_=0;
    if (mask_low_>mask_high_) return true;
    std::size_t total=0;
    for (auto word=mask_low_;word<=mask_high_;++word) total+=static_cast<std::size_t>(std::popcount(mask_words_[word]));
    if (total>proposed_indices_.capacity()) return false;
    proposed_indices_.resize(total);
    const auto each=total<kWorthBands ? total : (total+kBands-1U)/kBands;
    std::size_t count=0,first=0;auto low=mask_low_;
    for (auto word=mask_low_;word<=mask_high_;++word) {
        count+=static_cast<std::size_t>(std::popcount(mask_words_[word]));
        if (count<each && word!=mask_high_) continue;
        if (count!=0) bands_[band_count_++]={low,word,first,count};
        first+=count;count=0;low=word+1U;
    }
    auto list=[this](std::size_t job) noexcept {
        const auto& band=bands_[job];auto* out=proposed_indices_.data()+band.first;
        for (auto word=band.low;word<=band.high;++word) {
            const auto base=word<<6;
            if (mask_words_[word]==~std::uint64_t{0}) {for (std::uint32_t i=0;i<64;++i) out[i]=base+i;out+=64;continue;}
            for (auto bits=mask_words_[word];bits;bits&=bits-1) *out++=base+static_cast<std::uint32_t>(std::countr_zero(bits));
        }
    };
    share(band_count_,list);
    return true;
}

Outcome Coordinator::rebuild_mask(bool capture_contact) {
    const auto micro_merge=merge_microfragment_occupancy();
    if (micro_merge!=Outcome::Accepted) return micro_merge;
    // A recomposition invalidates the exact-pose chemistry observation, even
    // if the same World coordinate later contains a different local cell.
    if (world_->object_shard_mutations_) world_->object_shard_mutations_->end_owner_chemistry_tick();
    const auto start=now_ns(); const auto wb=config_.world_bounds;
    if (attached_) {
        // Includes a previously refused partial raster: every nonzero entry
        // acquires its index before the write, so retry cannot retain ghosts.
        std::fill(proposed_rasters_.begin(),proposed_rasters_.end(),0);
    } else std::fill(proposed_mask_.begin(),proposed_mask_.end(),0);
    bool standing=false;
    bool patch=attached_ && begin_mask_patch();
    const auto before_draw=now_ns();
    if (attached_) draw_rasters();
    const auto replay_start=now_ns();
    metrics_.raster_generate_ns+=replay_start-before_draw;
    metrics_.raster_replay_ns+=before_draw-start;
    if (patch) {
        for (const auto slot:raster_jobs_) if (raster_verdicts_[slot]!=Outcome::Accepted) patch=false;
        if (patch) {clear_damaged_words();++metrics_.raster_patch_passes;}
    }
    if (attached_) {
        standing=painted_;
        for (std::size_t slot=0;standing && slot<bodies_.size();++slot) {
            const auto& b=bodies_[slot];const auto* shard=registry_.find(b.shard);
            const bool absent=!shard || !shard->owns_inventory() || !b.has_body ||
                (pending_->present && pending_->reabsorption && pending_->reabsorption_mask_removed && pending_->shard==b.shard);
            const auto serial=absent ? 0U : slot<body_rasters_.size() && raster_current(body_rasters_[slot],*shard,b) ? body_rasters_[slot].serial : UINT64_MAX;
            standing=painted_rasters_[slot]==serial && (absent || serial!=0U);
            if (standing && !absent) ++metrics_.raster_replays;
        }
        if (standing) proposed_rasters_.assign(painted_rasters_.begin(),painted_rasters_.end());
        else if (!patch) clear_painted();
    }
    for (std::size_t slot=0;!standing && slot<bodies_.size();++slot) {
        const auto& b=bodies_[slot]; const auto* shard=registry_.find(b.shard);
        if (!shard || !shard->owns_inventory() || !b.has_body) continue;
        if (pending_->present && pending_->reabsorption && pending_->reabsorption_mask_removed && pending_->shard==b.shard)
            continue;
        auto* raster=attached_ && slot<body_rasters_.size() ? &body_rasters_[slot] : nullptr;
        // A list drawn just now has no serial until the owner takes it, in slot order.
        if (raster && raster->serial && raster_current(*raster,*shard,b)) {
            const auto id=static_cast<std::uint16_t>(slot+1);
            for (const auto& run:raster->runs) {
                if (patch) {
                    auto word=run.at>>6; const auto end=(run.at+run.count-1U)>>6;
                    while (word<=end && !damaged_words_[word]) ++word;
                    if (word>end) continue;
                }
                // Painting a clean part of a straddling run is idempotent:
                // every such carrier still has its original winning owner.
                paint_run(run.at,run.count,id);
            }
            proposed_rasters_[slot]=raster->serial;
            ++metrics_.raster_replays;
            continue;
        }
        if (raster) {
            const auto verdict=raster_verdicts_[slot];
            // Leaving the region is refused by the original loop, which also names
            // the first cell it met; that order is part of the receipt.
            if (verdict==Outcome::Capacity) return verdict;
            if (verdict==Outcome::Accepted) {
                raster->serial=++raster_serial_;
                // Slots ascend, so the first owner of a shared cell is the lowest.
                const auto id=static_cast<std::uint16_t>(slot+1);
                for (const auto& run:raster->runs) paint_run(run.at,run.count,id);
                proposed_rasters_[slot]=raster->serial;
                continue;
            }
            raster->runs.clear();raster->cells=0;raster->valid=false;
        }
        bool recorded=raster!=nullptr;
        const auto sb=shard->bounds(); const auto c=std::cos(b.pose.rotation),s=std::sin(b.pose.rotation);
        for (std::size_t at=0;at<shard->area();++at) if (shard->structural(at) || shard->role(at)==Role::Cargo) {
            const auto lx=static_cast<double>(at%sb.width)+.5,ly=static_cast<double>(at/sb.width)+.5;
            const auto cx=b.pose.x+c*lx-s*ly,cy=b.pose.y+s*lx+c*ly;
            const auto half=(std::abs(c)+std::abs(s))*.5;
            const auto minx=static_cast<std::int64_t>(std::floor(cx-half));
            const auto maxx=static_cast<std::int64_t>(std::floor(cx+half));
            const auto miny=static_cast<std::int64_t>(std::floor(cy-half));
            const auto maxy=static_cast<std::int64_t>(std::floor(cy+half));
            for (auto y=miny;y<=maxy;++y) for (auto x=minx;x<=maxx;++x) {
                const auto dx=static_cast<double>(x)+.5-cx,dy=static_cast<double>(y)+.5-cy;
                // Positive-area SAT for binary64 reconstructed squares, with
                // no fitted shrinkage of physical occupancy.
                if (std::abs(dx)>=half+.5 || std::abs(dy)>=half+.5 ||
                    std::abs(dx*c+dy*s)>=half+.5 || std::abs(-dx*s+dy*c)>=half+.5) continue;
                if (!resident(x,y)) {
                    auto& d=motion_diagnostic_;
                    d.valid=true;d.stage="occupancy_raster";d.predicate="outside_resident_region";
                    d.precommit_refusal=true;d.contact_rolled_back=true;
                    d.shard=b.shard;d.before=b.previous_pose;d.attempted=b.pose;d.source_x=x;d.source_y=y;
                    return Outcome::NotResident;
                }
                const auto wi=static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x);
                const auto id=static_cast<std::uint16_t>(slot+1);
                // Neighbouring cells share carriers; record each one once.
                if (recorded && (raster->runs.empty() || raster->runs.back().at+raster->runs.back().count-1U!=wi) && proposed_mask_[wi]!=id)
                    recorded=raster->cover(static_cast<std::uint32_t>(wi),1U,static_cast<std::uint32_t>(wb.width));
                if (attached_) {paint_run(static_cast<std::uint32_t>(wi),1U,id);continue;}
                // Two physically disjoint subcell shapes can cover the same
                // World carrier. This derived mask is their union, not an
                // inventory arbitration rule or an additional material owner.
                if (!proposed_mask_[wi] || id<proposed_mask_[wi]) proposed_mask_[wi]=id;
            }
        }
        if (recorded) {
            raster->shard=b.shard;raster->body_generation=b.body_generation;
            raster->geometry_revision=shard->geometry().revision;raster->material_revision=shard->material_revision();
            raster->x=b.pose.x;raster->y=b.pose.y;raster->rotation=b.pose.rotation;raster->valid=true;
            raster->serial=++raster_serial_;proposed_rasters_[slot]=raster->serial;
        } else if (attached_ && slot<proposed_rasters_.size()) proposed_rasters_[slot]=++raster_serial_;
    }
    if (attached_ && !standing) {
        if (patch) {
            while (mask_low_<=mask_high_ && mask_words_[mask_low_]==0) ++mask_low_;
            while (mask_low_<=mask_high_ && mask_words_[mask_high_]==0) --mask_high_;
        }
        if (!list_painted()) return Outcome::Capacity;
        painted_rasters_.assign(proposed_rasters_.begin(),proposed_rasters_.end());painted_=true;
    }
    metrics_.raster_replay_ns+=now_ns()-replay_start;
    const auto exposure_start=exposures_.size();
    const auto accepted_start=accounting_.accepted_exposures;
    const auto sequence_start=next_exposure_;
    ingress_fences_backup_.assign(ingress_fences_.begin(),ingress_fences_.end());
    const auto rollback_contact=[&]() {
        for (std::size_t at=exposure_start;at<exposures_.size();++at) {
            const auto& e=exposures_[at];
            if (e.kind==ExposureKind::FireIgnition) fire_opportunity(e.source_x,e.source_y)&=0x7fffffffU;
        }
        exposures_.resize(exposure_start);accounting_.accepted_exposures=accepted_start;
        next_exposure_=sequence_start;
        ingress_fences_.assign(ingress_fences_backup_.begin(),ingress_fences_backup_.end());
        motion_diagnostic_.contact_rolled_back=true;
    };
    if (capture_contact && motion_contacts_.applying) {
        // A completed Rapier excursion remains real even when its displacement
        // transaction was refused. Reinstall its private contact delta only
        // inside this explicit continuation, before sampling the corrective
        // actual-pose path. These are still provisional until mask commit.
        if (motion_contacts_.exposures.size()>exposures_.capacity()-exposures_.size() ||
            motion_contacts_.fences.size()>ingress_fences_.capacity()) {
            motion_diagnostic_.valid=true;motion_diagnostic_.stage="contact_continuation";
            motion_diagnostic_.predicate="contact_history_capacity";
            rollback_contact();return Outcome::Capacity;
        }
        for (const auto& exposure:motion_contacts_.exposures) {
            if (exposure.kind==ExposureKind::FireIgnition) {
                auto& claim=fire_opportunity(exposure.source_x,exposure.source_y);
                if (claim&0x80000000U) {
                    motion_diagnostic_.valid=true;motion_diagnostic_.stage="contact_continuation";
                    motion_diagnostic_.predicate="contact_history_fire_claim_conflict";
                    rollback_contact();return Outcome::Stale;
                }
                claim|=0x80000000U;
            }
            exposures_.push_back(exposure);
            ++next_exposure_;++accounting_.accepted_exposures;
        }
        ingress_fences_.assign(motion_contacts_.fences.begin(),motion_contacts_.fences.end());
    }
    if (capture_contact) for (const auto& b:bodies_) {
        auto* shard=registry_.find(b.shard);
        if (!shard || !b.has_body || !shard->chemistry_allowed()) continue;
        auto contact_body=b;
        contact_body.previous_pose=contact_origin(b);
        auto result=capture_fire_ignition(*shard,contact_body);
        const char* stage="fire_contact";
        if (result==Outcome::Accepted) {result=capture_water(*shard,contact_body);stage="water_contact";}
        if (result!=Outcome::Accepted) {
            if (!motion_diagnostic_.valid) {
                motion_diagnostic_.valid=true;motion_diagnostic_.stage=stage;
                motion_diagnostic_.predicate="contact_capture_refused";
                motion_diagnostic_.shard=b.shard;
                motion_diagnostic_.before=b.previous_pose;motion_diagnostic_.attempted=b.pose;
            }
            rollback_contact();
            return result;
        }
    }
    // The next semantic tick may supply an already-applied zero-length pose.
    // Preserve illegal aperture-entry history from every real motion segment
    // before relocation, so that zero-length sample cannot authorize a grain
    // that crossed solid material. Ownership/mass transfer still waits for
    // semantic ingress, where exact current inventory is validated again.
    if (capture_contact) {
        automatic_ingress(false);
        if (quarantined_) return Outcome::Quarantined;
    }
    const auto result=reconcile_overlap(capture_contact);
    if (result!=Outcome::Accepted && result!=Outcome::Quarantined) {
        const auto stage=std::string_view(motion_diagnostic_.stage);
        const auto predicate=std::string_view(motion_diagnostic_.predicate);
        const bool recoverable_contact=
            (stage=="displacement_plan" &&
                (predicate=="no_destination_within_radius" || predicate=="relocation_probe_budget")) ||
            (stage=="protected_motion_claim" && predicate=="live_native_motion_claim");
        if (attached_ && capture_contact && motion_diagnostic_.precommit_refusal && recoverable_contact) {
            // Capture before rollback, but grant no continuation until
            // accept_motion has also proved unchanged World/composition/tick.
            motion_contacts_.exposures.assign(exposures_.begin()+static_cast<std::ptrdiff_t>(exposure_start),exposures_.end());
            motion_contacts_.fences.assign(ingress_fences_.begin(),ingress_fences_.end());
            motion_contacts_.actual.clear();
            for (const auto& physical:bodies_) if (physical.has_body) motion_contacts_.actual.push_back(physical.pose);
            if (!motion_contacts_.pending) {
                motion_contacts_.origin_pose_serial=motion_diagnostic_.attempted.pose_serial;
                motion_contacts_.material_revision=world_material_revision();
                motion_contacts_.tick=world_->completed_tick_index();
                motion_contacts_.composition=accepted_composition_;
            }
            motion_contacts_.responsible=motion_diagnostic_.shard;
            ++motion_contacts_.segments;
            motion_contacts_.pending=true;motion_contacts_.staged=true;
        }
        rollback_contact();
    }
    if (result==Outcome::Accepted && capture_contact && motion_contacts_.applying) {
        motion_diagnostic_.contact_history_committed=true;
        motion_diagnostic_.contact_history_exposures=static_cast<std::uint32_t>(exposures_.size()-exposure_start);
        motion_diagnostic_.contact_history_fences=static_cast<std::uint32_t>(ingress_fences_.size());
        motion_diagnostic_.contact_history_segments=motion_contacts_.segments+1;
        motion_diagnostic_.contact_history_origin_pose_serial=motion_contacts_.origin_pose_serial;
        describe_constrained_owners();
    }
    if (result==Outcome::Accepted) mask_due_=false;
    metrics_.occupancy_ns+=now_ns()-start;
    return result;
}

Outcome Coordinator::inspect_protected_contact(std::size_t claim_index,std::uint32_t& probes,
        std::span<const ProtectedContactOwner> owners,ProtectedContactSweep& result) {
    result={};result.claim_index=static_cast<std::uint32_t>(claim_index);
    const auto& initial=protected_motion_claims_[claim_index];
    const auto wb=config_.world_bounds;
    const auto at=static_cast<std::size_t>(initial.y-wb.y)*wb.width+static_cast<std::size_t>(initial.x-wb.x);
    const ProtectedContactOwner* selected_owner=nullptr;
    const auto refuse=[&](Outcome outcome,const char* predicate) {
        auto& d=motion_diagnostic_;d.valid=true;d.stage="protected_motion_claim";d.predicate=predicate;
        d.source_x=initial.x;d.source_y=initial.y;d.precommit_refusal=true;
        d.relocation_probes=probes;d.planned_relocations=static_cast<std::uint32_t>(relocations_.size());
        if(selected_owner) {d.shard=selected_owner->after.shard;d.before=selected_owner->before;d.attempted=selected_owner->after;}
        return outcome;
    };
    const double transit_drop=rubble_transit_ && claim_index<rubble_transit_claim_drop_.size() ?
        rubble_transit_claim_drop_[claim_index] : 0.0;
    const contact::Vec native_center{static_cast<double>(initial.x)+.5,static_cast<double>(initial.y)+.5+transit_drop};
    native_contact::SweptContact hit{};
    double other_contact_lower=std::numeric_limits<double>::infinity();
    for(const auto& candidate:owners) {
        if(probes==config_.relocation_probe_budget) return refuse(Outcome::Capacity,"contact_owner_probe_budget");
        ++probes;++metrics_.relocation_probes;
        const contact::Vec local_com{candidate.mass.com_x,candidate.mass.com_y};
        const contact::Vec first{candidate.first_com_x,candidate.first_com_y},last{candidate.last_com_x,candidate.last_com_y};
        // The sum of physical circumradii bounds every orientation throughout
        // the COM-linear sweep. This is broad phase only, never a contact
        // epsilon or an enlarged physical motion envelope.
        if(native_center.x<candidate.min_x || native_center.x>candidate.max_x ||
            native_center.y<candidate.min_y || native_center.y>candidate.max_y) continue;
        auto remaining=config_.relocation_probe_budget-probes;
        auto current=native_contact::sweep(contact_pose(candidate.before),contact_pose(candidate.after),
            local_com,candidate.shapes,native_center,remaining,contact_arrest_enabled_ ? kContactTouchTolerance : 0.0,
            contact_arrest_enabled_ ? kContactGrazingIterations :
                native_contact::strict_iterations(candidate.before.rotation,candidate.after.rotation));
        probes=config_.relocation_probe_budget-remaining;metrics_.relocation_probes+=current.probes;
        metrics_.contact_touch_admissions+=current.touch_admissions;
        // A shallow starting overlap is a contact at time zero. Test every
        // shape against the same depth bound. The separating exit or the
        // ordinary chain plan still has to clear the owner.
        if (!current.valid && current.initial_penetration) {
            const double depth_limit=contact_arrest_enabled_?kContactEmbedAdmission:kShallowContactDepth;
            auto remaining_embed=config_.relocation_probe_budget-probes;
            const auto embedded=native_contact::embedded_contact(contact::frame(contact_pose(candidate.before)),
                candidate.shapes,native_center,depth_limit,remaining_embed);
            metrics_.relocation_probes+=(config_.relocation_probe_budget-probes)-remaining_embed;
            probes=config_.relocation_probe_budget-remaining_embed;
            if (embedded.exhausted) {selected_owner=&candidate;return refuse(Outcome::Capacity,"contact_embed_probe_budget");}
            if (embedded.admitted) {
                current={};current.valid=true;current.hit=true;current.fraction=0;current.fraction_lower=0;
                current.normal=embedded.normal;current.shape_index=embedded.shape_index;
                ++metrics_.contact_embed_admissions;
            }
        }
        if(!current.valid) {
            selected_owner=&candidate;
            auto& trace=motion_diagnostic_;
            trace.chain_traced=true;trace.chain_owner_compact_slot=candidate.compact_slot;
            trace.chain_owner_id=candidate.after.shard.id;
            trace.chain_sweep_gap=current.last_gap;trace.chain_sweep_fraction=current.last_fraction;
            trace.chain_sweep_iterations=current.probes;
            if(current.initial_penetration) {
                double gap=std::numeric_limits<double>::infinity();
                const auto frame=contact::frame(contact_pose(candidate.before));
                for(const auto rect:candidate.shapes) gap=std::min(gap,native_contact::separation(frame,rect,native_center).gap);
                trace.chain_penetration_gap=gap;
            }
            describe_chain_neighbourhood(initial.x,initial.y,candidate);
            return refuse(current.exhausted?Outcome::Capacity:Outcome::DestinationUnavailable,
                current.initial_penetration?"claim_already_penetrated":current.exhausted?"contact_sweep_budget":"contact_sweep_invalid");
        }
        if(!current.hit) continue;
        const auto pose_at=contact::interpolated_pose(contact_pose(candidate.before),contact_pose(candidate.after),current.fraction,local_com);
        const auto center_at=contact::to_world(contact::frame(pose_at),local_com);
        const auto angle=candidate.after.rotation-candidate.before.rotation;
        const auto closing=(last.x-first.x-angle*(native_center.y-center_at.y))*current.normal.x+
            (last.y-first.y+angle*(native_center.x-center_at.x))*current.normal.y;
        if(current.fraction==0 && closing<=0) {
            bool overlaps=false;const auto frame=contact::frame(contact_pose(candidate.after));
            for(const auto rect:candidate.shapes) {
                if(probes==config_.relocation_probe_budget)return refuse(Outcome::Capacity,"contact_owner_probe_budget");
                ++probes;++metrics_.relocation_probes;
                overlaps=overlaps||native_contact::separation(frame,rect,native_center).gap<0;
            }
            if(!overlaps)continue;
        }
        if(!initial.relocatable) {selected_owner=&candidate;return refuse(Outcome::DestinationUnavailable,"live_native_motion_claim");}
        // Defer ambiguity until every owner has been swept. Two later
        // contacts may have overlapping brackets while a subsequent owner has
        // a uniquely earlier contact; visitation order cannot create a HOLD.
        if(!selected_owner || current.fraction<hit.fraction) {
            if(selected_owner)other_contact_lower=std::min(other_contact_lower,hit.fraction_lower);
            selected_owner=&candidate;hit=current;
        } else other_contact_lower=std::min(other_contact_lower,current.fraction_lower);
    }
    if(!selected_owner) {
        if(proposed_mask_[at] || immutable_occupied(initial.x,initial.y)) {
            // Transit footprint clear of every owner's whole sweep: the raster
            // over the hard anchor is kept (not composed; World stays authority).
            if(transit_drop>0 && !immutable_occupied(initial.x,initial.y) &&
                MaterialRules::is_hard_surface(initial.payload.material)) {
                rubble_transit_admitted_.set(claim_index);++rubble_transit_staged_guard_;
                return Outcome::Accepted;
            }
            return refuse(Outcome::DestinationUnavailable,"protected_claim_without_physical_contact");
        }
        return Outcome::Accepted;
    }
    if(transit_drop>0) ++rubble_transit_staged_hits_;
    if(!(hit.fraction<other_contact_lower))
        return refuse(Outcome::Unsupported,"simultaneous_contact_requires_coupled_response");
    result.owner_index=static_cast<std::uint32_t>(selected_owner-owners.data());
    result.shape_index=hit.shape_index;result.fraction=hit.fraction;result.fraction_lower=hit.fraction_lower;
    result.normal_x=hit.normal.x;result.normal_y=hit.normal.y;
    return Outcome::Accepted;
}

Result Coordinator::set_contact_arrest(bool enabled,double restitution,std::uint32_t limit) {
    if (protected_motion_response_pending_ || (world_ && world_->is_tick_in_progress()) || micro_cohort_dispatch_)
        return finish({Outcome::Fenced,{},0,Phase::Suspended,"contact arrest changes only between segments"});
    if (!std::isfinite(restitution) || restitution<0 || restitution>1 || limit==0 || limit>kContactArrestLimit)
        return finish({Outcome::Invalid,{},0,Phase::Suspended,"restitution in [0,1] and limit in [1,4] required"});
    contact_arrest_enabled_=enabled;contact_arrest_restitution_=restitution;contact_arrest_limit_=limit;
    return finish({});
}

Outcome Coordinator::arrest_jammed_owner() noexcept {
    const auto candidate=arrest_candidate_;arrest_candidate_={};
    return arrest_owner(candidate);
}

Outcome Coordinator::arrest_owner(const ArrestCandidate& candidate) noexcept {
    if (!candidate.valid) return Outcome::Invalid;
    for (std::uint32_t at=0;at<contact_arrest_count_;++at) {
        auto& prior=contact_arrests_[at];
        // An owner already at its previous accepted pose cannot be arrested
        // again: a remaining jam there is a genuine refusal. A slid owner
        // jammed at its slide pose takes the existing stop instead.
        if (prior.compact_slot==candidate.compact_slot &&
            (candidate.compact_slot!=UINT32_MAX || prior.shard==candidate.shard)) {
            if (!prior.slid) return Outcome::Unsupported;
            revert_slide(prior);
            return Outcome::Accepted;
        }
    }
    ContactArrest arrest{};
    arrest.compact_slot=candidate.compact_slot;arrest.shard=candidate.shard;
    arrest.normal_x=candidate.normal_x;arrest.normal_y=candidate.normal_y;
    arrest.contact_x=candidate.contact_x;arrest.contact_y=candidate.contact_y;
    arrest.source_x=candidate.source_x;arrest.source_y=candidate.source_y;
    PoseSample current{},origin{};MassProperties mass{};
    BodyView* full=nullptr;MicrofragmentCustody* micro=nullptr;
    if (candidate.compact_slot!=UINT32_MAX) {
        if (candidate.compact_slot>=kMicrofragmentSlots || !micro_cohort_dispatch_) return Outcome::Unsupported;
        micro=&registry_.microfragments_[candidate.compact_slot];
        if (!micro->active || micro->quarantined) return Outcome::Unsupported;
        const auto& before=micro_contact_origins_[candidate.compact_slot];
        const auto& now=micro->observation;
        current.x=now.x;current.y=now.y;current.rotation=now.rotation;
        current.vx=now.vx;current.vy=now.vy;current.angular_velocity=now.angular_velocity;
        origin.x=before.x;origin.y=before.y;origin.rotation=before.rotation;
        mass=micro->capture.mass;arrest.compact_submitted=now;arrest.compact_origin=before;
    } else {
        full=body(candidate.shard);
        const auto* shard=registry_.find(candidate.shard);
        if (!full || !full->has_body || full->geometry_pending || !shard) return Outcome::Unsupported;
        current=full->pose;origin=full->previous_pose;mass=shard->geometry().mass;
        arrest.submitted=current;
    }
    const double m=static_cast<float>(mass.mass),inertia=static_cast<float>(mass.inertia);
    if (!std::isfinite(m) || !std::isfinite(inertia) || m<=0 || inertia<=0) return Outcome::Unsupported;
    const auto com=contact::to_world(contact::frame({origin.x,origin.y,origin.rotation}),
        {static_cast<float>(mass.com_x),static_cast<float>(mass.com_y)});
    const double rx=candidate.contact_x-com.x,ry=candidate.contact_y-com.y;
    const double nx=candidate.normal_x,ny=candidate.normal_y;
    const double vx=current.vx,vy=current.vy,w=current.angular_velocity;
    const auto energy=[&](double ax,double ay,double aw){return .5*m*(ax*ax+ay*ay)+.5*inertia*aw*aw;};
    // Point velocity of the arrested contact, v + omega J r, along the outward
    // contact normal (body -> grain). Only an approaching contact is impeded.
    const double approach=(vx-w*ry)*nx+(vy+w*rx)*ny;
    const double rn=rx*ny-ry*nx;
    const double denominator=1/m+rn*rn/inertia;
    double impulse=approach>0 ? (1+contact_arrest_restitution_)*approach/denominator : 0;
    double ax=vx-impulse*nx/m,ay=vy-impulse*ny/m,aw=w-rn*impulse/inertia;
    // Coulomb friction at the same contact, bounded by kContactArrestFriction
    // times the normal impulse: purely dissipative, so an arrested resting
    // body loses the sliding velocity it can no longer realise and can sleep.
    double friction=0;
    if (impulse>0) {
        const double tx=-ny,ty=nx;
        const double slip=(ax-aw*ry)*tx+(ay+aw*rx)*ty;
        const double rt=rx*ty-ry*tx;
        const double tangent_denominator=1/m+rt*rt/inertia;
        friction=std::clamp(-slip/tangent_denominator,-kContactArrestFriction*impulse,kContactArrestFriction*impulse);
        ax+=friction*tx/m;ay+=friction*ty/m;aw+=rt*friction/inertia;
    }
    const std::uint64_t owner_key=candidate.compact_slot!=UINT32_MAX ?
        (std::uint64_t{1}<<63)|candidate.compact_slot : candidate.shard.id;
    const bool persistent=std::find(arrest_previous_.begin(),
        arrest_previous_.begin()+arrest_previous_count_,owner_key)!=arrest_previous_.begin()+arrest_previous_count_;
    if (persistent) {ax=0;ay=0;aw=0;}
    // OBJECTSHARD-SHARED-WEDGE-001 (default off): a resting arrest that was
    // genuinely excited keeps an inelastic normal stop instead of full rest.
    bool wedge_active=false;double wedge_allowed=0;
    const double radius2=inertia/m;
    const auto wedge_speed=[&](double x,double y,double a){return std::sqrt(x*x+y*y+radius2*a*a);};
    if (persistent && shared_wedge_mode_) {
        WedgeMemory prior{};
        for (std::uint32_t at=0;at<arrest_previous_count_;++at) if (arrest_previous_[at]==owner_key) prior=arrest_previous_memory_[at];
        const bool excited=wedge_speed(vx-prior.vx,vy-prior.vy,w-prior.w)>kWedgeExcitation;
        if (excited) ++metrics_.shared_wedge_excitations;
        wedge_allowed=excited ? std::numeric_limits<double>::infinity() : kWedgeDecay*prior.budget;
        wedge_active=wedge_allowed>=kWedgeRest;
        if (wedge_active) {
            // The non-persistent rule at restitution zero; scaled below.
            const double j0=approach>0 ? approach/denominator : 0;
            ax=vx-j0*nx/m;ay=vy-j0*ny/m;aw=w-rn*j0/inertia;
            if (j0>0) {
                const double tx=-ny,ty=nx;
                const double slip=(ax-aw*ry)*tx+(ay+aw*rx)*ty;
                const double rt=rx*ty-ry*tx;
                friction=std::clamp(-slip/(1/m+rt*rt/inertia),-kContactArrestFriction*j0,kContactArrestFriction*j0);
                ax+=friction*tx/m;ay+=friction*ty/m;aw+=rt*friction/inertia;
            }
            impulse=j0;
        }
    }
    // Scale a retained velocity into the decaying budget, or rest.
    const auto wedge_bound=[&](double& x,double& y,double& a)->double {
        const double s=wedge_speed(x,y,a);
        const double scale=s>0&&std::isfinite(s) ? std::min(1.0,wedge_allowed/s) : 0;
        if (!(s*scale>=kWedgeRest)) {x=0;y=0;a=0;return 0;}
        x*=scale;y*=scale;a*=scale;return s*scale;
    };
    // OBJECTSHARD-P1-RUBBLE-COUPLING-001 (opt-in): against a proven full-body
    // support the rubble is a rigid spacer, not a wall. Central, linear,
    // perfectly inelastic exchange with the support's actual velocity: only
    // closing speed is removed (never all motion, even when persistent), the
    // support's equal and opposite share is published with the cohort, and the
    // two-body kinetic energy may not rise. Spin and sliding are kept.
    bool coupled=false;
    double coupled_before=0,coupled_after=0;
    if (rubble_coupling_mode_ && !micro && full) {
        const SupportProof* best=nullptr;bool tie=false;
        for (const auto& proof:candidate.supports) {
            if (proof.kind==SupportKind::None) continue;
            if (!best || proof.alignment>best->alignment) {best=&proof;tie=false;}
            else if (proof.alignment==best->alignment && !(proof.kind==best->kind && proof.shard==best->shard)) tie=true;
        }
        const BodyView* sb=best&&!tie&&best->kind==SupportKind::FullBody&&!(best->shard==candidate.shard)?body(best->shard):nullptr;
        const auto* ss=sb?registry_.find(best->shard):nullptr;
        if (sb && ss && sb->has_body && !sb->geometry_pending &&
            pending_coupling_count_<pending_couplings_.size()) {
            const double mb=static_cast<float>(ss->geometry().mass.mass),ib=static_cast<float>(ss->geometry().mass.inertia);
            const double svx=sb->pose.vx,svy=sb->pose.vy,sw=sb->pose.angular_velocity;
            if (mb>0 && ib>0 && std::isfinite(mb+svx+svy+sw)) {
                const double closing=(vx-svx)*nx+(vy-svy)*ny;
                const auto ke=[](double mm,double ii,double x,double y,double a){return .5*mm*(x*x+y*y)+.5*ii*a*a;};
                coupled_before=ke(m,inertia,vx,vy,w)+ke(mb,ib,svx,svy,sw);
                // A support that is not receding along the normal is held by
                // its own contacts (a floor) as far as this call can tell: the
                // owner stops relative to it and the support takes the exact
                // impulse the owner lost (no residual share is left on the
                // owner to keep it pressed into the rubble). A receding support
                // keeps the free inelastic exchange; the two-body energy guard
                // falls back to that exchange as well.
                const bool receding=svx*nx+svy*ny>kCouplingRecede;
                double j=closing>0 ? (receding ? closing/(1/m+1/mb) : m*closing) : 0;
                double cx=vx-j*nx/m,cy=vy-j*ny/m,dsx=j*nx/mb,dsy=j*ny/mb;
                coupled_after=ke(m,inertia,cx,cy,w)+ke(mb,ib,svx+dsx,svy+dsy,sw);
                if (!receding && closing>0 && !(coupled_after<=coupled_before*(1+1e-9))) {
                    j=closing/(1/m+1/mb);cx=vx-j*nx/m;cy=vy-j*ny/m;dsx=j*nx/mb;dsy=j*ny/mb;
                    coupled_after=ke(m,inertia,cx,cy,w)+ke(mb,ib,svx+dsx,svy+dsy,sw);
                }
                if (std::isfinite(j) && std::isfinite(coupled_after) && coupled_after<=coupled_before*(1+1e-9)) {
                    coupled=true;ax=cx;ay=cy;aw=w;impulse=j;friction=0;wedge_active=false;
                    arrest.coupled=true;arrest.coupled_support_vx=svx;arrest.coupled_support_vy=svy;
                    auto& q=pending_couplings_[pending_coupling_count_++];
                    q={};q.owner=candidate.shard;q.support=best->shard;q.dvx=dsx;q.dvy=dsy;
                    q.jx=j*nx;q.jy=j*ny;q.j=j;q.energy_before=coupled_before;q.energy_after=coupled_after;
                    q.owner_body_generation=current.body_generation;q.owner_geometry_revision=current.geometry_revision;
                    q.support_body_generation=sb->pose.body_generation;q.support_geometry_revision=sb->pose.geometry_revision;
                } else ++metrics_.rubble_pair_energy_refusals;
            }
        }
    }
    double ax0=ax,ay0=ay,aw0=aw;const double impulse0=impulse;
    if (wedge_active) (void)wedge_bound(ax0,ay0,aw0);
    // OBJECTSHARD-RECIPROCAL-SUPPORT-001 (default off). Shadow mode records the
    // reaction a movable proven support would receive; deliver mode replaces
    // the one-sided arrest impulse with the two-body inelastic impulse and
    // queues its exact reciprocal for the support (published only on accept).
    if (support_reaction_mode_ && !coupled) {
        auto reaction=propose_support_reaction(candidate,current,origin,mass,impulse,persistent);
        if (reaction.outcome==SupportReactionOutcome::Delivered) {
            if (pending_support_reaction_count_==pending_support_reactions_.size()) {
                reaction.outcome=SupportReactionOutcome::Capacity;
            } else {
                const double j=reaction.impulse;
                if (!persistent || wedge_active) {
                    ax=vx-j*nx/m;ay=vy-j*ny/m;aw=w-rn*j/inertia;
                    const double tx=-ny,ty=nx;
                    const double slip=(ax-aw*ry)*tx+(ay+aw*rx)*ty;
                    const double rt=rx*ty-ry*tx;
                    const double tangent_denominator=1/m+rt*rt/inertia;
                    friction=std::clamp(-slip/tangent_denominator,-kContactArrestFriction*j,kContactArrestFriction*j);
                    ax+=friction*tx/m;ay+=friction*ty/m;aw+=rt*friction/inertia;
                }
                impulse=j;
                auto& pending=pending_support_reactions_[pending_support_reaction_count_++];
                pending={};pending.kind=reaction.kind;pending.shard=reaction.support_shard;
                pending.compact_slot=reaction.support_compact_slot;pending.dvx=reaction.support_dvx;
                pending.dvy=reaction.support_dvy;pending.dw=reaction.support_dw;pending.impulse_x=j*nx;pending.impulse_y=j*ny;
                pending.angular_impulse=reaction.support_angular_impulse;pending.reaction_index=support_reaction_total_+1;
            }
        }
        record_support_reaction(reaction);
    }
    double wedge_budget=0;
    if (wedge_active) {wedge_budget=wedge_bound(ax,ay,aw);if (wedge_budget>0) ++metrics_.shared_wedge_retained;}
    // The selected backend stores binary32 velocities. Round toward zero until
    // the stored state cannot exceed the submitted kinetic energy.
    const double before_energy=energy(vx,vy,w);
    float fx=static_cast<float>(ax),fy=static_cast<float>(ay),fw=static_cast<float>(aw);
    for (int attempt=0;attempt<8 && !coupled && energy(fx,fy,fw)>before_energy;++attempt) {
        fx=std::nextafter(fx,0.0f);fy=std::nextafter(fy,0.0f);fw=std::nextafter(fw,0.0f);
    }
    if (!coupled && support_reaction_mode_==2 && pending_support_reaction_count_ &&
        pending_support_reactions_[pending_support_reaction_count_-1].reaction_index==support_reaction_total_) {
        auto& pending=pending_support_reactions_[pending_support_reaction_count_-1];
        float gx=static_cast<float>(ax0),gy=static_cast<float>(ay0),gw=static_cast<float>(aw0);
        for (int attempt=0;attempt<8 && energy(gx,gy,gw)>before_energy;++attempt) {
            gx=std::nextafter(gx,0.0f);gy=std::nextafter(gy,0.0f);gw=std::nextafter(gw,0.0f);
        }
        if (!std::isfinite(gx)||!std::isfinite(gy)||!std::isfinite(gw)||energy(gx,gy,gw)>before_energy) return Outcome::Unsupported;
        pending.owner_compact_slot=candidate.compact_slot;pending.owner=candidate.shard;
        pending.fallback_vx=gx;pending.fallback_vy=gy;pending.fallback_w=gw;
        pending.delivered_vx=fx;pending.delivered_vy=fy;pending.delivered_w=fw;
        pending.fallback_impulse=impulse0;pending.fallback_energy=energy(gx,gy,gw);
    }
    if (!std::isfinite(fx) || !std::isfinite(fy) || !std::isfinite(fw) || (!coupled && energy(fx,fy,fw)>before_energy) ||
        !std::isfinite(impulse) || !std::isfinite(friction)) return Outcome::Unsupported;
    arrest.mass=m;arrest.inertia=inertia;arrest.impulse=impulse;
    arrest.energy_before=before_energy;arrest.energy_after=energy(fx,fy,fw);
    if (micro) {
        auto observation=micro->observation;
        observation.x=origin.x;observation.y=origin.y;observation.rotation=origin.rotation;
        observation.vx=fx;observation.vy=fy;observation.angular_velocity=fw;observation.sleeping=false;
        if (build_microfragment_mask(micro->capture,observation,candidate.compact_slot)!=Outcome::Accepted) {
            (void)build_microfragment_mask(micro->capture,micro->observation,candidate.compact_slot);
            return Outcome::Unsupported;
        }
        micro->observation=observation;arrest.compact_arrested=observation;
        arrest.arrested.x=origin.x;arrest.arrested.y=origin.y;arrest.arrested.rotation=origin.rotation;
        arrest.arrested.vx=fx;arrest.arrested.vy=fy;arrest.arrested.angular_velocity=fw;
    } else {
        auto pose=full->pose;
        pose.x=origin.x;pose.y=origin.y;pose.rotation=origin.rotation;
        // OBJECTSHARD-P1-RUBBLE-COUPLING-001 slide arrest (coupling only). Against
        // a proven full-body support whose admissible (RL-1) directions form ONE
        // cardinal axis a, the owner keeps its submitted centre-of-mass
        // translation minus its component into the support along a, at its
        // previous rotation, rounded as the selected backend stores it. The
        // cohort is re-planned at that pose; any jam or refusal there falls
        // back to the exact previous pose (revert_slide).
        if (coupled && rubble_coupling_mode_) {
            int axes=0;double axis_x=0,axis_y=0;
            for (const auto [dx,dy]:{std::pair{1,0},std::pair{0,1},std::pair{-1,0},std::pair{0,-1}})
                if (dx*nx+dy*ny>kCouplingChainAlignment) {++axes;axis_x=dx;axis_y=dy;}
            if (axes==1) {
                const contact::Vec local{static_cast<float>(mass.com_x),static_cast<float>(mass.com_y)};
                const auto from=contact::to_world(contact::frame({origin.x,origin.y,origin.rotation}),local);
                const auto to=contact::to_world(contact::frame({current.x,current.y,current.rotation}),local);
                double dx=to.x-from.x,dy=to.y-from.y;
                const double into=dx*axis_x+dy*axis_y;
                if (into>0) {dx-=into*axis_x;dy-=into*axis_y;}
                const double sx=static_cast<float>(origin.x+dx),sy=static_cast<float>(origin.y+dy);
                if (std::isfinite(sx) && std::isfinite(sy) && (sx!=origin.x || sy!=origin.y)) {
                    pose.x=sx;pose.y=sy;arrest.slid=true;++metrics_.coupled_slide_arrests;
                    // Tangent to the previous support plane in configuration
                    // space. Keep only the submitted spin; compensate the
                    // most advancing corner before the usual cohort recheck.
                    if(p1_column_trial() && axis_y<0 && !rubble_transit_ &&
                        std::abs(current.rotation-origin.rotation)<.05) {
                        const auto& shapes=registry_.find(candidate.shard)->geometry().shapes;
                        if(shapes.size()==1) {
                            const auto rect=shapes.front();
                            const auto anchor=contact::frame({origin.x,origin.y,origin.rotation});
                            const auto spin=contact::frame({0,0,current.rotation});
                            const auto offset=contact::to_world(spin,local);
                            const auto extent=[&](const auto& f){
                                const auto c=contact::to_world(f,{rect.x+rect.width*.5,rect.y+rect.height*.5});
                                return axis_y*c.y+.5*(rect.width*std::abs(f.sine)+rect.height*std::abs(f.cosine));
                            };
                            const double bound=extent(anchor)-extent(spin);
                            const double py=axis_y*std::min(bound,axis_y*(from.y+dy-offset.y));
                            if(std::isfinite(py) && std::abs(py-origin.y)<.5 &&
                               p1_rocking(current,rect.width)){
                                pose.x=static_cast<float>(from.x+dx-offset.x);
                                pose.y=static_cast<float>(py);
                                pose.rotation=current.rotation;
                            }
                        }
                    }
                }
            }
        }
        pose.vx=fx;pose.vy=fy;pose.angular_velocity=fw;pose.sleeping=false;
        full->pose=pose;arrest.arrested=pose;
    }
    arrest.persistent=persistent;if (persistent) ++metrics_.contact_persistent_arrests;
    for (const auto& proof:candidate.supports)
        if (proof.kind!=SupportKind::None && (arrest.support.kind==SupportKind::None || proof.alignment>arrest.support.alignment))
            arrest.support=proof;
    if (arrest_current_count_<arrest_current_.size()) {
        arrest_current_memory_[arrest_current_count_]={fx,fy,fw,wedge_budget>0?wedge_speed(fx,fy,fw):0.0};
        // OBJECTSHARD-SUPPORTED-REST-001: consecutive resting arrests at one
        // exact rewound pose with a gravity-scale submission.
        RestMemory rest{origin.x,origin.y,origin.rotation,0};
        if (persistent && fx==0 && fy==0 && fw==0 && std::sqrt(vx*vx+vy*vy+radius2*w*w)<=kRestSubmission) {
            rest.count=1;
            for (std::uint32_t at=0;at<arrest_previous_count_;++at) {
                const auto& prior=arrest_previous_rest_[at];
                if (arrest_previous_[at]==owner_key && prior.count && std::abs(prior.x-origin.x)<=kRestPoseTolerance &&
                    std::abs(prior.y-origin.y)<=kRestPoseTolerance && std::abs(prior.rotation-origin.rotation)<=kRestPoseTolerance)
                    rest.count=prior.count+1;
            }
        }
        arrest_current_rest_[arrest_current_count_]=rest;
        arrest_current_[arrest_current_count_++]=owner_key;
    }
    contact_arrests_[contact_arrest_count_++]=arrest;++metrics_.contact_arrests;
    return Outcome::Accepted;
}

// A slide arrest whose pose could not be revalidated takes the existing stop:
// the exact previous accepted pose with the velocities already decided.
void Coordinator::revert_slide(ContactArrest& arrest) noexcept {
    if (!arrest.slid || arrest.compact_slot!=UINT32_MAX) return;
    if (auto* full=body(arrest.shard)) {
        full->pose.x=full->previous_pose.x;full->pose.y=full->previous_pose.y;
        full->pose.rotation=full->previous_pose.rotation;
        arrest.arrested.x=full->pose.x;arrest.arrested.y=full->pose.y;arrest.arrested.rotation=full->pose.rotation;
    }
    arrest.slid=false;++metrics_.coupled_slide_fallbacks;
}

bool Coordinator::revert_slides() noexcept {
    bool any=false;
    for (std::uint32_t at=0;at<contact_arrest_count_;++at)
        if (contact_arrests_[at].slid) {revert_slide(contact_arrests_[at]);any=true;}
    return any;
}

// A rewind must not create rigid overlap with any other full or compact owner.
// For each arrested owner A at its previous pose and every other owner B at its
// current (accepted or arrested) pose, the exact oriented-rectangle overlap
// depth is compared with both its submitted configuration and the previous
// accepted configuration. Larger overlap was created by the rewind: B was
// stopped by A, so B is arrested too (bounded by the arrest limit), against A
// as its support. Anything else refuses the complete cohort before commit.
Outcome Coordinator::close_arrest_overlaps() noexcept {
    struct Member {
        std::uint32_t compact_slot{UINT32_MAX};Handle shard{};
        contact::Pose now{},previous{},submitted{};
        std::span<const Rect> shapes{};bool arrested{},confined{};
    };
    std::array<Member,OwnerReadback::kBodySlots+kMicrofragmentSlots> members{};
    std::size_t member_count=0;
    const auto refuse=[&](Outcome outcome,const char* predicate) {
        auto& d=motion_diagnostic_;d.valid=true;d.stage="contact_arrest";d.predicate=predicate;
        d.precommit_refusal=true;d.contact_rolled_back=true;d.contact_arrests=contact_arrest_count_;
        return outcome;
    };
    const auto collect=[&]() {
        member_count=0;
        for (const auto& b:bodies_) {
            if (!b.has_body || member_count==members.size()) continue;
            const auto* shard=registry_.find(b.shard);
            if (!shard) continue;
            auto& m=members[member_count++];
            m={UINT32_MAX,b.shard,contact_pose(b.pose),contact_pose(b.previous_pose),contact_pose(b.pose),
                shard->geometry().shapes,false};
            for (std::uint32_t at=0;at<contact_arrest_count_;++at)
                if (contact_arrests_[at].compact_slot==UINT32_MAX && contact_arrests_[at].shard==b.shard) {
                    m.arrested=true;m.confined=contact_arrests_[at].confined;
                    m.submitted=contact_pose(contact_arrests_[at].submitted);
                }
        }
        for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) {
            const auto& micro=registry_.microfragments_[slot];
            if (!micro.active || member_count==members.size()) continue;
            const auto& now=micro.observation;
            const auto& before=micro_cohort_dispatch_ ? micro_contact_origins_[slot] : micro.observation;
            auto& m=members[member_count++];
            m={slot,{},{now.x,now.y,now.rotation},{before.x,before.y,before.rotation},{now.x,now.y,now.rotation},
                std::span<const Rect>(micro.installed.shapes.data(),micro.installed.shape_count),false};
            for (std::uint32_t at=0;at<contact_arrest_count_;++at)
                if (contact_arrests_[at].compact_slot==slot) {
                    const auto& submitted=contact_arrests_[at].compact_submitted;
                    m.arrested=true;m.submitted={submitted.x,submitted.y,submitted.rotation};
                }
        }
    };
    std::uint32_t work=0;
    struct Overlap {double depth{};double nx{},ny{},cx{},cy{};};
    const auto overlap=[&](contact::Pose pa,std::span<const Rect> sa,contact::Pose pb,std::span<const Rect> sb,Overlap& out) {
        out={};
        const auto fa=contact::frame(pa),fb=contact::frame(pb);
        overlap_centres_.clear();
        for (const auto rb:sb) {
            const auto c=contact::to_world(fb,{rb.x+rb.width*.5,rb.y+rb.height*.5});
            overlap_centres_.push_back({c.x,c.y,.5*contact::magnitude(rb.width,rb.height)});
        }
        for (const auto ra:sa) {
            const auto ca=contact::to_world(fa,{ra.x+ra.width*.5,ra.y+ra.height*.5});
            const auto round=.5*contact::magnitude(ra.width,ra.height);
        for (std::size_t at=0;at<sb.size();++at) {
            // Circles around the two that do not meet: neither do they.
            const auto& other=overlap_centres_[at];const auto rb=sb[at];
            const auto gx=other[0]-ca.x,gy=other[1]-ca.y,reach=round+other[2]+1e-6;
            if (gx*gx+gy*gy>reach*reach) continue;
            if (work==config_.relocation_probe_budget) return false;
            ++work;++metrics_.relocation_probes;
            const contact::Vec cb{other[0],other[1]};
            const std::array<contact::Vec,4> axes{{{fa.cosine,fa.sine},{-fa.sine,fa.cosine},
                {fb.cosine,fb.sine},{-fb.sine,fb.cosine}}};
            double least=std::numeric_limits<double>::infinity();contact::Vec normal{};
            for (const auto n:axes) {
                const auto radius=[&](const contact::Frame& f,Rect r) {
                    return r.width*.5*std::abs(f.cosine*n.x+f.sine*n.y)+r.height*.5*std::abs(-f.sine*n.x+f.cosine*n.y);
                };
                const double distance=(cb.x-ca.x)*n.x+(cb.y-ca.y)*n.y;
                const double amount=radius(fa,ra)+radius(fb,rb)-std::abs(distance);
                if (amount<least) {least=amount;normal=distance<0 ? contact::Vec{-n.x,-n.y} : n;}
            }
            if (least>out.depth) out={least,normal.x,normal.y,(ca.x+cb.x)*.5,(ca.y+cb.y)*.5};
        }
        }
        return true;
    };
    // Circles first: the exact test is rectangles times rectangles, and a cut or
    // corroded piece can hold hundreds.
    const auto apart=[&](const Member& a,const Member& b) {
        const auto reach=[](const Member& m) {
            double r=0;
            for (const auto s:m.shapes) r=std::max({r,contact::magnitude(double(s.x)+s.width,double(s.y)+s.height)});
            return r;
        };
        // Every local rectangle lies in the positive quadrant of its pose origin.
        const double far=reach(a)+reach(b);
        return contact::magnitude(a.now.x-b.now.x,a.now.y-b.now.y)>far;
    };
    for (;;) {
        collect();
        bool cascaded=false;
        for (std::size_t i=0;i<member_count && !cascaded;++i) {
            if (!members[i].arrested) continue;
            for (std::size_t j=0;j<member_count && !cascaded;++j) {
                if (j==i || apart(members[i],members[j])) continue;
                Overlap now{},submitted{},previous{};
                if (!overlap(members[i].now,members[i].shapes,members[j].now,members[j].shapes,now))
                    return refuse(Outcome::Capacity,"contact_arrest_overlap_budget");
                if (now.depth<=0) continue;
                if (!overlap(members[i].submitted,members[i].shapes,members[j].now,members[j].shapes,submitted) ||
                    !overlap(members[i].previous,members[i].shapes,members[j].previous,members[j].shapes,previous))
                    return refuse(Outcome::Capacity,"contact_arrest_overlap_budget");
                if (now.depth<=std::max(submitted.depth,previous.depth)+kContactInducedOverlapSlack) continue;
                motion_diagnostic_.arrest_overlap_depth=now.depth;motion_diagnostic_.arrest_overlap_submitted=submitted.depth;
                motion_diagnostic_.arrest_overlap_previous=previous.depth;
                motion_diagnostic_.arrest_overlap_owner=members[j].compact_slot!=UINT32_MAX ?
                    (std::uint64_t{1}<<63)|members[j].compact_slot : members[j].shard.id;
                if (members[j].arrested) return refuse(Outcome::Unsupported,"contact_arrest_induced_overlap");
                if (members[i].confined) {
                    // B met A where A no longer is. B keeps its velocity for the
                    // solver to share with A at the next real contact.
                    if (members[j].compact_slot!=UINT32_MAX || !block_owner(members[j].shard,
                        static_cast<std::int64_t>(std::floor(now.cx)),static_cast<std::int64_t>(std::floor(now.cy)),true))
                        return refuse(Outcome::Unsupported,"contact_arrest_induced_overlap");
                    cascaded=true;continue;
                }
                if (contact_arrest_count_>=contact_arrest_limit_)
                    return refuse(Outcome::Capacity,"contact_arrest_overlap_capacity");
                // B is stopped by A: its contact normal points from B to A.
                const ArrestCandidate follower{true,members[j].compact_slot,members[j].shard,-now.nx,-now.ny,
                    now.cx,now.cy,static_cast<std::int64_t>(std::floor(now.cx)),static_cast<std::int64_t>(std::floor(now.cy))};
                if (arrest_owner(follower)!=Outcome::Accepted)
                    return refuse(Outcome::Unsupported,"contact_arrest_induced_overlap");
                ++metrics_.contact_cascade_arrests;cascaded=true;
            }
        }
        if (!cascaded) return Outcome::Accepted;
    }
}

bool Coordinator::blockable_refusal(Outcome result) const noexcept {
    if (!displacement_block_enabled_ || !attached_ || result==Outcome::Accepted || result==Outcome::Quarantined ||
        motion_contacts_.applying || microfragment_active()) return false;
    const auto& d=motion_diagnostic_;
    // Precommit only: nothing was written and the source owner is named.
    if (!d.valid || !d.precommit_refusal || d.composition_attempted || !d.shard.id) return false;
    const auto stage=std::string_view(d.stage);
    return stage=="displacement_plan" || stage=="occupancy_raster";
}

// The exact previous accepted pose, whose carriers the live composition already
// holds, so a blocked owner can never be the one without a destination again.
// First block: half the velocity (a transient jam brakes). Blocked at the
// previous accepted call too: rest, so gravity it cannot use never builds up.
// A follower keeps its velocity once; the solver shares it at the next contact.
bool Coordinator::block_owner(const Handle& shard,std::int64_t source_x,std::int64_t source_y,bool follower) noexcept {
    auto* full=body(shard);const auto* owner=registry_.find(shard);
    if (!full || !full->has_body || !owner || contact_arrest_count_==contact_arrests_.size() ||
        arrest_current_count_==arrest_current_.size()) return false;
    for (std::uint32_t at=0;at<contact_arrest_count_;++at)
        if (contact_arrests_[at].compact_slot==UINT32_MAX && contact_arrests_[at].shard==shard) return false;
    const auto& mass=owner->geometry().mass;
    const double m=static_cast<float>(mass.mass),inertia=static_cast<float>(mass.inertia);
    if (!std::isfinite(m) || !std::isfinite(inertia) || m<=0 || inertia<=0) return false;
    const auto energy=[&](double x,double y,double w){return .5*m*(x*x+y*y)+.5*inertia*w*w;};
    const auto submitted=full->pose;const auto& origin=full->previous_pose;
    const bool persistent=std::find(arrest_previous_.begin(),arrest_previous_.begin()+arrest_previous_count_,shard.id)!=
        arrest_previous_.begin()+arrest_previous_count_;
    const double keep=persistent ? 0.0 : follower ? 1.0 : kDisplacementBlockRetained;
    ContactArrest arrest{};
    arrest.shard=shard;arrest.confined=true;arrest.persistent=persistent;arrest.submitted=submitted;
    arrest.source_x=source_x;arrest.source_y=source_y;arrest.mass=m;arrest.inertia=inertia;
    auto pose=submitted;
    pose.x=origin.x;pose.y=origin.y;pose.rotation=origin.rotation;pose.sleeping=false;
    // Halving a binary32 value is exact; so are one and zero.
    pose.vx=static_cast<float>(submitted.vx*keep);pose.vy=static_cast<float>(submitted.vy*keep);
    pose.angular_velocity=static_cast<float>(submitted.angular_velocity*keep);
    arrest.energy_before=energy(submitted.vx,submitted.vy,submitted.angular_velocity);
    arrest.energy_after=energy(pose.vx,pose.vy,pose.angular_velocity);
    if (!std::isfinite(arrest.energy_after) || arrest.energy_after>arrest.energy_before) return false;
    arrest.arrested=pose;full->pose=pose;
    arrest_current_memory_[arrest_current_count_]={};arrest_current_rest_[arrest_current_count_]={};
    arrest_current_[arrest_current_count_++]=shard.id;
    contact_arrests_[contact_arrest_count_++]=arrest;
    ++metrics_.displacement_blocks;if (follower) ++metrics_.displacement_block_followers;
    if (persistent) {
        ++metrics_.displacement_block_persistent;
        const auto slot=static_cast<std::size_t>(full-bodies_.data());
        if (!follower && slot<block_latches_.size()) block_latches_[slot]={shard.id,world_->completed_tick_index()+1};
    }
    return true;
}

void Coordinator::block_every_moved_owner(std::int64_t source_x,std::int64_t source_y) noexcept {
    ++metrics_.displacement_block_fallbacks;
    for (auto& b:bodies_) if (b.has_body && (b.pose.x!=b.previous_pose.x || b.pose.y!=b.previous_pose.y ||
        b.pose.rotation!=b.previous_pose.rotation)) (void)block_owner(b.shard,source_x,source_y,false);
}

void Coordinator::restore_contact_arrests() noexcept {
    pending_support_reaction_count_=0;
    // Full poses are restored with body_backup_; compact observations here.
    for (std::uint32_t at=contact_arrest_count_;at>0;--at) {
        const auto& arrest=contact_arrests_[at-1];
        if (arrest.compact_slot==UINT32_MAX || arrest.compact_slot>=kMicrofragmentSlots) continue;
        auto& micro=registry_.microfragments_[arrest.compact_slot];
        micro.observation=arrest.compact_submitted;
        (void)build_microfragment_mask(micro.capture,micro.observation,arrest.compact_slot);
    }
    contact_arrest_count_=0;
}

void Coordinator::record_support_reaction(const SupportReaction& reaction) noexcept {
    support_reactions_[support_reaction_total_%support_reactions_.size()]=reaction;++support_reaction_total_;
}

// OBJECTSHARD-RECIPROCAL-SUPPORT-001. The jammed rubble is a rigid spacer:
// the owner's contact and the best-aligned proven support exchange one
// frictionless inelastic impulse along the contact normal (restitution as the
// arrest; zero for a persistent, resting arrest, which carries weight).
// Immovable, ambiguous, stale, separating or self supports keep the arrest.
SupportReaction Coordinator::propose_support_reaction(const ArrestCandidate& candidate,const PoseSample& now,
        const PoseSample& origin,const MassProperties& owner_mass,double arrest_impulse,bool persistent) noexcept {
    SupportReaction r;
    r.tick=world_?world_->completed_tick_index():0;r.owner_compact_slot=candidate.compact_slot;r.owner_id=candidate.shard.id;
    r.persistent=persistent;r.normal_x=candidate.normal_x;r.normal_y=candidate.normal_y;r.arrest_impulse=arrest_impulse;
    const SupportProof* best=nullptr;bool tie=false;
    const auto same=[](const SupportProof& a,const SupportProof& b) {
        return a.kind==b.kind&&a.shard==b.shard&&a.compact_slot==b.compact_slot;
    };
    for(const auto& proof:candidate.supports) {
        if(proof.kind==SupportKind::None)continue;
        if(!best||proof.alignment>best->alignment){best=&proof;tie=false;}
        else if(proof.alignment==best->alignment&&!same(proof,*best))tie=true;
    }
    if(!best){r.outcome=SupportReactionOutcome::NoSupport;return r;}
    r.kind=best->kind;r.alignment=best->alignment;
    r.support_x=static_cast<double>(best->x)+.5;r.support_y=static_cast<double>(best->y)+.5;
    r.support_compact_slot=best->compact_slot;r.support_id=best->shard.id;r.support_shard=best->shard;
    r.owner_x=origin.x;r.owner_y=origin.y;r.owner_rotation=origin.rotation;
    r.owner_vx=now.vx;r.owner_vy=now.vy;r.owner_w=now.angular_velocity;
    r.contact_x=candidate.contact_x;r.contact_y=candidate.contact_y;
    r.chain_x=best->origin_x;r.chain_y=best->origin_y;r.chain_dx=best->dx;r.chain_dy=best->dy;r.chain_members=best->members;
    if(tie){r.outcome=SupportReactionOutcome::Ambiguous;return r;}
    if(best->kind!=SupportKind::FullBody&&best->kind!=SupportKind::Compact){r.outcome=SupportReactionOutcome::Immovable;return r;}
    PoseSample support{};MassProperties support_mass{};
    if(best->kind==SupportKind::FullBody) {
        const auto* b=body(best->shard);const auto* shard=registry_.find(best->shard);
        if(!b||!b->has_body||b->geometry_pending||!shard||
           (candidate.compact_slot==UINT32_MAX&&best->shard==candidate.shard)){r.outcome=SupportReactionOutcome::Stale;return r;}
        support=b->pose;support_mass=shard->geometry().mass;
    } else {
        if(best->compact_slot>=kMicrofragmentSlots||best->compact_slot==candidate.compact_slot){r.outcome=SupportReactionOutcome::Stale;return r;}
        const auto& micro=registry_.microfragments_[best->compact_slot];
        if(!micro.active||micro.quarantined){r.outcome=SupportReactionOutcome::Stale;return r;}
        const auto& o=micro.observation;
        support.x=o.x;support.y=o.y;support.rotation=o.rotation;support.vx=o.vx;support.vy=o.vy;support.angular_velocity=o.angular_velocity;
        support_mass=micro.capture.mass;
    }
    r.support_pose_x=support.x;r.support_pose_y=support.y;r.support_rotation=support.rotation;
    r.support_vx=support.vx;r.support_vy=support.vy;r.support_w=support.angular_velocity;
    // A support already arrested in this cohort, or wedged (arrested) at the
    // previous call, would rewind its reaction at once: keep the arrest.
    const std::uint64_t support_key=best->kind==SupportKind::Compact ?
        (std::uint64_t{1}<<63)|best->compact_slot : best->shard.id;
    const bool cohort_arrested=support_arrested(best->kind,best->shard,best->compact_slot);
    const bool previously_arrested=std::find(arrest_previous_.begin(),arrest_previous_.begin()+arrest_previous_count_,
        support_key)!=arrest_previous_.begin()+arrest_previous_count_;
    if(cohort_arrested||previously_arrested) {
        // OBJECTSHARD-SHARED-WEDGE-001: with delivery, a support at persistent
        // rest in this cohort takes the reaction by composition, and one that
        // was wedged only at the previous call takes it normally.
        bool admitted=false;
        if(shared_wedge_mode_&&support_reaction_mode_==2) {
            admitted=!cohort_arrested;
            for(std::uint32_t k=0;k<contact_arrest_count_&&cohort_arrested;++k) {
                const auto& a=contact_arrests_[k];
                if(((best->kind==SupportKind::Compact&&a.compact_slot==best->compact_slot)||
                    (best->kind==SupportKind::FullBody&&a.compact_slot==UINT32_MAX&&a.shard==best->shard))&&
                   a.persistent&&a.arrested.vx==0&&a.arrested.vy==0&&a.arrested.angular_velocity==0) admitted=true;
            }
        }
        if(!admitted){r.outcome=SupportReactionOutcome::SupportArrested;return r;}
    }
    const double ma=static_cast<float>(owner_mass.mass),ia=static_cast<float>(owner_mass.inertia);
    const double mb=static_cast<float>(support_mass.mass),ib=static_cast<float>(support_mass.inertia);
    if(!(ma>0)||!(ia>0)||!(mb>0)||!(ib>0)||!std::isfinite(ma+ia+mb+ib)){r.outcome=SupportReactionOutcome::Stale;return r;}
    const double nx=candidate.normal_x,ny=candidate.normal_y;
    const auto ca=contact::to_world(contact::frame({origin.x,origin.y,origin.rotation}),
        {static_cast<float>(owner_mass.com_x),static_cast<float>(owner_mass.com_y)});
    const auto cb=contact::to_world(contact::frame({support.x,support.y,support.rotation}),
        {static_cast<float>(support_mass.com_x),static_cast<float>(support_mass.com_y)});
    const double rax=candidate.contact_x-ca.x,ray=candidate.contact_y-ca.y;
    const double rbx=r.support_x-cb.x,rby=r.support_y-cb.y;
    const double rna=rax*ny-ray*nx,rnb=rbx*ny-rby*nx;
    const double ka=1/ma+rna*rna/ia,kb=1/mb+rnb*rnb/ib;
    const double va=(now.vx-now.angular_velocity*ray)*nx+(now.vy+now.angular_velocity*rax)*ny;
    const double vb=(support.vx-support.angular_velocity*rby)*nx+(support.vy+support.angular_velocity*rbx)*ny;
    r.owner_approach=va;r.support_approach=vb;r.owner_inverse_mass=ka;r.support_inverse_mass=kb;
    const double approach=va-vb;
    if(!(approach>0)||!std::isfinite(approach)){r.outcome=SupportReactionOutcome::Separating;return r;}
    const double restitution=persistent?0:contact_arrest_restitution_;
    // Capped by the owner's own one-sided arrest impulse: the support can
    // soften the stop but never push the owner back harder than the incumbent
    // arrest (so the owner's energy guard holds), and a support moving into a
    // non-approaching owner is left to its own contacts.
    const double j=std::min((1+restitution)*approach/(ka+kb),arrest_impulse);
    if(!(j>0)){r.outcome=SupportReactionOutcome::Separating;return r;}
    const auto kinetic=[](double m,double i,double x,double y,double w){return .5*m*(x*x+y*y)+.5*i*w*w;};
    r.energy_before=kinetic(ma,ia,now.vx,now.vy,now.angular_velocity)+
        kinetic(mb,ib,support.vx,support.vy,support.angular_velocity);
    const double oax=persistent?0:now.vx-j*nx/ma,oay=persistent?0:now.vy-j*ny/ma,
        oaw=persistent?0:now.angular_velocity-rna*j/ia;
    r.support_dvx=static_cast<float>(support.vx+j*nx/mb)-support.vx;
    r.support_dvy=static_cast<float>(support.vy+j*ny/mb)-support.vy;
    r.support_dw=static_cast<float>(support.angular_velocity+rnb*j/ib)-support.angular_velocity;
    r.support_angular_impulse=rnb*j;
    r.energy_after=kinetic(ma,ia,oax,oay,oaw)+kinetic(mb,ib,support.vx+r.support_dvx,support.vy+r.support_dvy,
        support.angular_velocity+r.support_dw);
    r.impulse=j;
    if(!std::isfinite(j)||!(j>=0)||!std::isfinite(r.energy_after)||r.energy_after>r.energy_before){
        r.outcome=SupportReactionOutcome::Energy;return r;
    }
    r.outcome=support_reaction_mode_==2?SupportReactionOutcome::Delivered:SupportReactionOutcome::Shadow;
    return r;
}

bool Coordinator::set_rubble_coupling_mode(std::uint8_t mode) noexcept {
    if (mode>1) return false;
    if (mode==rubble_coupling_mode_) return true;
    if (mode==1) {
        if (protected_motion_response_pending_) return false;
        for (const auto& cert:rest_certificates_)
            if (cert.active && (cert.support.kind==SupportKind::FullBody || cert.support.kind==SupportKind::Compact)) return false;
    }
    rubble_coupling_mode_=mode;
    return true;
}

bool Coordinator::set_rubble_transit(bool enabled,double segment_seconds) noexcept {
    if (protected_motion_response_pending_ || rubble_transit_await_ack_) return false;
    if (enabled && !(std::isfinite(segment_seconds) && segment_seconds>0 && segment_seconds<1)) return false;
    rubble_transit_=enabled;rubble_transit_dt_=enabled?segment_seconds:0.0;
    rubble_transit_records_.clear();rubble_transit_staged_.clear();rubble_transit_claim_drop_.clear();
    rubble_transit_admitted_.reset();rubble_transit_pose_serial_=0;
    if (enabled) {rubble_transit_records_.reserve(kRubbleTransitCapacity);rubble_transit_staged_.reserve(kRubbleTransitCapacity);}
    return true;
}

void Coordinator::stage_rubble_transit(std::span<const ProtectedContactOwner> owners) {
    if (!rubble_transit_ || !(rubble_transit_dt_>0) || owners.empty()) return;
    // One integration per new accepted pose serial; a repeated cohort keeps drops.
    const auto pose_serial=owners.front().after.pose_serial;
    rubble_transit_staged_pose_serial_=pose_serial;
    const bool advance=pose_serial!=rubble_transit_pose_serial_;
    constexpr double cap=1.0-1e-6;
    const auto overlaps=[](const ProtectedContactOwner& o,const PoseSample& pose,double cx,double cy) {
        const auto frame=contact::frame(contact_pose(pose));const contact::Vec c{cx,cy};
        for (const auto rect:o.shapes) if (native_contact::separation(frame,rect,c).gap<0) return true;
        return false;
    };
    const auto clear_of=[&](const ProtectedContactOwner& o,double cx,double cy) {
        return !overlaps(o,o.before,cx,cy) && !overlaps(o,o.after,cx,cy);
    };
    for (std::size_t i=0;i<protected_motion_claims_.size();++i) {
        const auto& claim=protected_motion_claims_[i];
        if (!claim.relocatable || !claim.witness.available() ||
            !MaterialRules::is_hard_surface(claim.payload.material) ||
            claim.witness!=world_->stored_mutation_witness(claim.x,claim.y)) continue;
        const RubbleTransitRecord* prior=nullptr;
        for (const auto& r:rubble_transit_records_) if (r.serial==claim.serial) {prior=&r;break;}
        if (prior && (prior->x!=claim.x || prior->y!=claim.y || !(prior->payload==claim.payload) ||
            !(prior->witness==claim.witness))) prior=nullptr;
        const double cx=static_cast<double>(claim.x)+.5,cy=static_cast<double>(claim.y)+.5;
        // The support is the unique full-body owner whose proposed shapes cover
        // this column one full row below, with its centre of mass below.
        const ProtectedContactOwner* support=nullptr;std::size_t covering=0;
        for (const auto& o:owners) if (overlaps(o,o.after,cx,cy+1.0)) {++covering;support=&o;}
        if (covering>1 || (support && (support->compact_slot!=UINT32_MAX || !(support->last_com_y>cy)))) continue;
        if (prior && support && !(prior->support==support->after.shard &&
            prior->support_body_generation==support->after.body_generation &&
            prior->support_geometry==support->after.geometry_revision)) continue;
        if (!prior && !support) continue;
        double bound=cap;
        if (support && !clear_of(*support,cx,cy+cap)) {
            double lo=0,hi=cap;
            if (!clear_of(*support,cx,cy)) hi=0;
            else for (int k=0;k<48;++k) {const double mid=.5*(lo+hi);(clear_of(*support,cx,cy+mid)?lo:hi)=mid;}
            bound=lo;
        }
        const double d0=prior?prior->drop:0.0,v0=prior?prior->rate:0.0,dt=rubble_transit_dt_;
        double d1=d0;
        if (advance) d1=std::max(d0,std::min(d0+v0*dt+.5*kRubbleTransitGravity*dt*dt,bound));
        if (!prior && !(d1>0)) continue;
        if (rubble_transit_staged_.size()==kRubbleTransitCapacity) continue;
        RubbleTransitRecord r{};
        r.serial=claim.serial;r.x=claim.x;r.y=claim.y;r.payload=claim.payload;r.witness=claim.witness;
        if (support) {r.support=support->after.shard;r.support_body_generation=support->after.body_generation;
            r.support_geometry=support->after.geometry_revision;}
        else if (prior) {r.support=prior->support;r.support_body_generation=prior->support_body_generation;
            r.support_geometry=prior->support_geometry;}
        r.drop=d1;r.rate=advance?(d1-d0)/dt:v0;r.supported=support && d1>=bound;
        rubble_transit_staged_.push_back(r);rubble_transit_claim_drop_[i]=d1;
    }
}

void Coordinator::commit_rubble_transit() noexcept {
    auto& m=rubble_transit_metrics_;
    for (const auto& r:rubble_transit_staged_) {
        bool known=false;for (const auto& q:rubble_transit_records_) if (q.serial==r.serial) {known=true;break;}
        if (!known) ++m.starts;
    }
    for (const auto& q:rubble_transit_records_) {
        bool kept=false;for (const auto& r:rubble_transit_staged_) if (q.serial==r.serial) {kept=true;break;}
        if (!kept) ++m.ends;
    }
    rubble_transit_records_.assign(rubble_transit_staged_.begin(),rubble_transit_staged_.end());
    rubble_transit_pose_serial_=rubble_transit_staged_pose_serial_;
    m.guard_admissions+=rubble_transit_staged_guard_;m.footprint_hits+=rubble_transit_staged_hits_;
    m.staged+=rubble_transit_staged_.size();++m.commits;
    rubble_transit_staged_.clear();rubble_transit_staged_guard_=rubble_transit_staged_hits_=0;
    rubble_transit_await_ack_=false;
}

void Coordinator::discard_rubble_transit() noexcept {
    if (!rubble_transit_staged_.empty() || rubble_transit_await_ack_) ++rubble_transit_metrics_.discards;
    rubble_transit_staged_.clear();rubble_transit_staged_guard_=rubble_transit_staged_hits_=0;
    rubble_transit_await_ack_=false;
}

bool Coordinator::set_support_reaction_mode(std::uint8_t mode) noexcept {
    if (mode>2) return false;
    if (mode==support_reaction_mode_) return true;
    if (mode==2) {
        if (protected_motion_response_pending_) return false;
        for (const auto& cert:rest_certificates_)
            if (cert.active && (cert.support.kind==SupportKind::FullBody ||
                cert.support.kind==SupportKind::Compact)) return false;
    }
    support_reaction_mode_=mode;
    return true;
}

// ---- OBJECTSHARD-SUPPORTED-REST-001 -------------------------------------
Coordinator::RestBackoff& Coordinator::rest_backoff(std::uint64_t key) noexcept {
    RestBackoff* empty=nullptr;
    for (auto& entry:rest_backoff_) {
        if (entry.key==key) return entry;
        if (!empty && (entry.key==0 || entry.level==0)) empty=&entry;
    }
    if (!empty) empty=&rest_backoff_[key%rest_backoff_.size()];
    *empty={key,0,0};return *empty;
}

// Material occupancy (not temperature or timers) in the owner's world box
// grown by one cell: any change there can change what holds the owner.
bool Coordinator::rest_band_digest(std::uint32_t compact_slot,const Handle& shard,const PoseSample& pose,
        std::uint64_t& digest,std::uint32_t& cells) const noexcept {
    double min_x=1e300,min_y=1e300,max_x=-1e300,max_y=-1e300;
    const double c=std::cos(pose.rotation),s=std::sin(pose.rotation);
    const auto corner=[&](double lx,double ly) {
        const double wx=pose.x+c*lx-s*ly,wy=pose.y+s*lx+c*ly;
        min_x=std::min(min_x,wx);min_y=std::min(min_y,wy);max_x=std::max(max_x,wx);max_y=std::max(max_y,wy);
    };
    if (compact_slot!=UINT32_MAX) {
        if (compact_slot>=kMicrofragmentSlots) return false;
        const auto& b=registry_.microfragments_[compact_slot].capture.bounds;
        if (!b.width || !b.height) return false;
        corner(0,0);corner(b.width,0);corner(0,b.height);corner(b.width,b.height);
    } else {
        const auto* found=registry_.find(shard);
        if (!found || found->geometry().shapes.empty()) return false;
        for (const auto r:found->geometry().shapes) {
            corner(r.x,r.y);corner(r.x+r.width,r.y);corner(r.x,r.y+r.height);corner(r.x+r.width,r.y+r.height);
        }
    }
    if (!std::isfinite(min_x+min_y+max_x+max_y)) return false;
    const auto x0=static_cast<std::int64_t>(std::floor(min_x))-1,x1=static_cast<std::int64_t>(std::floor(max_x))+1;
    const auto y0=static_cast<std::int64_t>(std::floor(min_y))-1,y1=static_cast<std::int64_t>(std::floor(max_y))+1;
    if ((x1-x0+1)*(y1-y0+1)>static_cast<std::int64_t>(kRestBandCells)) return false;
    std::uint64_t h=1469598103934665603ull;cells=0;
    for (auto y=y0;y<=y1;++y) for (auto x=x0;x<=x1;++x) {
        const auto m=resident(x,y) ? static_cast<std::uint64_t>(world_->stored_material(x,y)) : 0xffull;
        h=(h^(m+1+static_cast<std::uint64_t>(x-x0)*977+static_cast<std::uint64_t>(y-y0)*131071))*1099511628211ull;++cells;
    }
    digest=h;return true;
}

// Before planning, at every motion call. An armed owner that held still for
// its weightless step is sealed (or released if anything changed); a sealed
// owner the backend woke is dropped; one whose surroundings, support or mode
// changed is woken. Actions are published with the accepted cohort only.
void Coordinator::validate_rest_certificates(std::span<RestDrop> drops,std::size_t& drop_count) noexcept {
    using Rest=ProtectedMotionResponse::Rest;
    rest_status_.active=0;
    const auto discard=[&](RestCertificate& cert,RestDropReason reason) {
        // Each certificate is visited once and the caller can log all slots.
        // Disable now so rejected/awake owners cannot absorb while planning.
        drops[drop_count++]={&cert,reason};
        cert.active=false;
    };
    const auto queue=[&](const RestCertificate& cert,Rest action) {
        if (rest_wake_count_<rest_wakes_.size()) rest_wakes_[rest_wake_count_++]={cert.compact_slot,cert.shard,action};
    };
    for (auto& cert:rest_certificates_) {
        if (!cert.active) continue;
        ++rest_status_.validations;
        PoseSample now{};bool present=false,sleeping=false;
        if (cert.compact_slot!=UINT32_MAX) {
            const auto& micro=registry_.microfragments_[cert.compact_slot];
            if (micro.active && !micro.quarantined && micro.observation.resource.resource_id==cert.identity_a &&
                micro.observation.transaction==cert.identity_b && micro.observation.reservation_generation==cert.identity_c) {
                present=true;sleeping=micro.observation.sleeping;
                now.x=micro.observation.x;now.y=micro.observation.y;now.rotation=micro.observation.rotation;
                now.vx=micro.observation.vx;now.vy=micro.observation.vy;now.angular_velocity=micro.observation.angular_velocity;
            }
        } else if (const auto* b=body(cert.shard); b && b->has_body && !b->geometry_pending &&
            b->pose.body_generation==cert.identity_a && b->pose.geometry_revision==cert.identity_b) {
            present=true;sleeping=b->pose.sleeping;now=b->pose;
        }
        // A different (recycled or recut) owner never inherits a certificate.
        if (!present) {discard(cert,RestDropReason::Identity);continue;}
        const bool still=std::abs(now.x-cert.x)<=kRestPoseTolerance && std::abs(now.y-cert.y)<=kRestPoseTolerance &&
            std::abs(now.rotation-cert.rotation)<=kRestPoseTolerance;
        // Deliver must not inherit a movable-support seal from plain/shadow
        // mode: the sleeping owner would withhold the reciprocal load.
        const bool movable_support=cert.support.kind==SupportKind::FullBody ||
            cert.support.kind==SupportKind::Compact;
        bool changed=!supported_rest_mode_ || !contact_arrest_enabled_ ||
            ((support_reaction_mode_==2 || rubble_coupling_mode_) && movable_support);
        if (changed) ++rest_status_.wake_mode;
        std::uint64_t digest=0;std::uint32_t cells=0;
        if (!changed && still && (!rest_band_digest(cert.compact_slot,cert.shard,now,digest,cells) || digest!=cert.digest)) {
            changed=true;++rest_status_.wake_band;
        }
        if (!changed && still && (cert.support.kind==SupportKind::FullBody || cert.support.kind==SupportKind::Compact)) {
            PoseSample support{};bool found=false;
            if (cert.support.kind==SupportKind::FullBody) {
                if (const auto* b=body(cert.support.shard); b && b->has_body && !b->geometry_pending) {found=true;support=b->pose;}
            } else if (cert.support.compact_slot<kMicrofragmentSlots) {
                const auto& micro=registry_.microfragments_[cert.support.compact_slot];
                if (micro.active && !micro.quarantined) {
                    found=true;support.x=micro.observation.x;support.y=micro.observation.y;support.rotation=micro.observation.rotation;
                }
            }
            // Displacement of the support at the certified contact point.
            bool drifted=!found;
            if (found) {
                const double c0=std::cos(cert.support_rotation),s0=std::sin(cert.support_rotation);
                const double lx=c0*(cert.contact_x-cert.support_x)+s0*(cert.contact_y-cert.support_y);
                const double ly=-s0*(cert.contact_x-cert.support_x)+c0*(cert.contact_y-cert.support_y);
                const double c1=std::cos(support.rotation),s1=std::sin(support.rotation);
                const double px=support.x+c1*lx-s1*ly,py=support.y+s1*lx+c1*ly;
                // Bounded contact offsets. Avoid hypot@GLIBC_2.35 on the 2.34 bundle.
                const double dx=px-cert.contact_x,dy=py-cert.contact_y;
                drifted=std::sqrt(dx*dx+dy*dy)>kRestSupportDrift;
            }
            if (drifted) {changed=true;++rest_status_.wake_support;}
        }
        if (!cert.sealed) {
            // Armed: weightless for one step at zero velocity. Seal only an
            // exactly still owner with unchanged evidence; otherwise release.
            const bool zero=now.vx==0 && now.vy==0 && now.angular_velocity==0;
            if (still && zero && !changed && !sleeping) queue(cert,Rest::Seal);
            else queue(cert,Rest::Release);
            continue;
        }
        if (!sleeping) {discard(cert,RestDropReason::BackendWake);continue;}
        if (!still) {discard(cert,RestDropReason::Moved);continue;}
        if (changed) {queue(cert,Rest::Wake);continue;}
        ++rest_status_.active;++rest_status_.held_owner_calls;
    }
}

// Commit only drops from an accepted cohort. In particular the backend
// wake is read from a speculative pose, and a refused cohort restores it.
void Coordinator::accept_rest_drops(std::span<const RestDrop> drops) noexcept {
    for (const auto& drop:drops) {
        if (drop.reason==RestDropReason::Identity) {++rest_status_.dropped_identity;continue;}
        if (drop.reason==RestDropReason::Moved) {++rest_status_.dropped_moved;continue;}
        const auto& cert=*drop.certificate;
        ++rest_status_.backend_wakes;
        auto& backoff=rest_backoff(cert.key);
        if (rest_call_-cert.since<kRestChatterCalls) {
            backoff.level=std::min(backoff.level+1,kRestMaxBackoff);++rest_status_.chatter;
            rest_status_.max_backoff=std::max(rest_status_.max_backoff,backoff.level);
        } else if (backoff.level) --backoff.level;
    }
}

// After an accepted cohort: publish the queued rest actions as velocity-only
// responses (or on the owner's existing response) and arm owners that have
// rested at one exact pose long enough.
void Coordinator::certify_rest_and_publish_wakes() noexcept {
    using Rest=ProtectedMotionResponse::Rest;
    const auto find_response=[&](std::uint32_t slot,const Handle& shard)->ProtectedMotionResponse* {
        for (std::size_t i=0;i<protected_motion_response_count_;++i) {
            auto& r=protected_motion_responses_[i];
            if (r.compact_slot==slot && (slot!=UINT32_MAX || r.before.shard==shard)) return &r;
        }
        return nullptr;
    };
    for (std::uint32_t at=0;at<rest_wake_count_;++at) {
        const auto& w=rest_wakes_[at];
        RestCertificate* cert=nullptr;
        for (auto& c:rest_certificates_) if (c.active && c.compact_slot==w.compact_slot &&
            (w.compact_slot!=UINT32_MAX || c.shard==w.shard)) cert=&c;
        auto* response=find_response(w.compact_slot,w.shard);
        if (w.action==Rest::Seal && response) {
            // An owner that met a contact in this very call is released instead.
            if (cert) cert->active=false;
            response->rest=Rest::Release;++rest_status_.released;continue;
        }
        if (!response) {
            if (protected_motion_response_count_==protected_motion_responses_.size()) continue;
            auto& created=protected_motion_responses_[protected_motion_response_count_++];created={};
            created.compact_slot=w.compact_slot;
            if (w.compact_slot!=UINT32_MAX) {
                const auto& micro=registry_.microfragments_[w.compact_slot];
                created.compact_before=micro.observation;created.compact_after=micro.observation;
                created.mass=micro.capture.mass.mass;created.inertia=micro.capture.mass.inertia;
                created.before.vx=micro.observation.vx;created.before.vy=micro.observation.vy;
                created.before.angular_velocity=micro.observation.angular_velocity;created.after=created.before;
            } else {
                const auto* b=body(w.shard);const auto* shard=registry_.find(w.shard);
                if (!b || !shard) {--protected_motion_response_count_;continue;}
                created.before=b->pose;created.after=b->pose;
                created.mass=shard->geometry().mass.mass;created.inertia=shard->geometry().mass.inertia;
            }
            response=&created;
        }
        response->rest=w.action;
        const bool asleep=w.action==Rest::Seal;
        response->after.sleeping=asleep;response->compact_after.sleeping=asleep;
        if (w.action==Rest::Seal) {if (cert) {cert->sealed=true;cert->since=rest_call_;}++rest_status_.sealed;++rest_status_.active;}
        else {
            if (cert) cert->active=false;
            if (w.action==Rest::Release) ++rest_status_.released; else ++rest_status_.native_wakes;
        }
    }
    if (!supported_rest_mode_ || !contact_arrest_enabled_) return;
    for (std::uint32_t k=0;k<contact_arrest_count_;++k) {
        const auto& arrest=contact_arrests_[k];
        if (!arrest.persistent || arrest.coupled || arrest.arrested.vx!=0 || arrest.arrested.vy!=0 || arrest.arrested.angular_velocity!=0) continue;
        const std::uint64_t key=arrest.compact_slot!=UINT32_MAX ? (std::uint64_t{1}<<63)|arrest.compact_slot : arrest.shard.id;
        std::uint32_t count=0;
        for (std::uint32_t at=0;at<arrest_current_count_;++at) if (arrest_current_[at]==key) count=arrest_current_rest_[at].count;
        if (count<(kRestCalls<<rest_backoff(key).level)) continue;
        // A support must be immovable matter or an owner that did not move.
        const auto& support=arrest.support;
        PoseSample support_pose{};bool grounded=false;
        if (support.kind==SupportKind::Edge || support.kind==SupportKind::Solid || support.kind==SupportKind::Destination) grounded=true;
        else if (support.kind==SupportKind::FullBody) {
            if (const auto* b=body(support.shard); b && b->has_body && !b->geometry_pending &&
                std::abs(b->pose.x-b->previous_pose.x)<=kRestSupportStill && std::abs(b->pose.y-b->previous_pose.y)<=kRestSupportStill &&
                std::abs(b->pose.rotation-b->previous_pose.rotation)<=kRestSupportStill) {grounded=true;support_pose=b->pose;}
        } else if (support.kind==SupportKind::Compact && support.compact_slot<kMicrofragmentSlots) {
            const auto& micro=registry_.microfragments_[support.compact_slot];
            bool still=micro.active && !micro.quarantined && micro.observation.sleeping;
            for (std::uint32_t j=0;j<contact_arrest_count_ && !still;++j) {
                const auto& other=contact_arrests_[j];
                still=other.compact_slot==support.compact_slot && other.arrested.vx==0 && other.arrested.vy==0 &&
                    other.arrested.angular_velocity==0;
            }
            if (still) {grounded=true;support_pose.x=micro.observation.x;support_pose.y=micro.observation.y;
                support_pose.rotation=micro.observation.rotation;}
        }
        if (!grounded) {++rest_status_.refused_support;continue;}
        // With support reactions delivered, a resting owner's weight reaches a
        // movable support through its arrests; a sealed owner would withhold
        // it. Rest is limited to immovable supports there (no silent load loss).
        if ((support_reaction_mode_==2 || rubble_coupling_mode_) && (support.kind==SupportKind::FullBody || support.kind==SupportKind::Compact)) {
            ++rest_status_.refused_load;continue;
        }
        PoseSample pose=arrest.arrested;
        if (arrest.compact_slot!=UINT32_MAX) {
            const auto& o=arrest.compact_arrested;pose.x=o.x;pose.y=o.y;pose.rotation=o.rotation;
        }
        std::uint64_t digest=0;std::uint32_t cells=0;
        if (!rest_band_digest(arrest.compact_slot,arrest.shard,pose,digest,cells)) {++rest_status_.refused_band;continue;}
        auto* response=find_response(arrest.compact_slot,arrest.shard);
        if (!response || !response->pose_rewind || response->rest!=Rest::None || response->after.vx!=0 ||
            response->after.vy!=0 || response->after.angular_velocity!=0) continue;
        RestCertificate* slot=nullptr;
        for (auto& cert:rest_certificates_) if (!cert.active) {slot=&cert;break;}
        if (!slot) continue;
        response->rest=Rest::Arm;
        *slot={};slot->active=true;slot->key=key;slot->compact_slot=arrest.compact_slot;slot->shard=arrest.shard;
        slot->x=pose.x;slot->y=pose.y;slot->rotation=pose.rotation;slot->support=support;
        slot->support_x=support_pose.x;slot->support_y=support_pose.y;slot->support_rotation=support_pose.rotation;
        slot->digest=digest;slot->cells=cells;slot->since=rest_call_;
        slot->normal_x=arrest.normal_x;slot->normal_y=arrest.normal_y;slot->contact_x=arrest.contact_x;slot->contact_y=arrest.contact_y;
        if (arrest.compact_slot!=UINT32_MAX) {
            const auto& o=registry_.microfragments_[arrest.compact_slot].observation;
            slot->identity_a=o.resource.resource_id;slot->identity_b=o.transaction;slot->identity_c=o.reservation_generation;
        } else {slot->identity_a=arrest.arrested.body_generation;slot->identity_b=arrest.arrested.geometry_revision;}
        for (std::uint32_t at=0;at<pending_support_reaction_count_;++at) {
            const auto& p=pending_support_reactions_[at];
            if (p.owner_compact_slot==arrest.compact_slot && (arrest.compact_slot!=UINT32_MAX || p.owner==arrest.shard) &&
                (p.composed || !support_arrested(p.kind,p.shard,p.compact_slot))) {
                slot->load_x+=p.impulse_x;slot->load_y+=p.impulse_y;slot->load_angular+=p.angular_impulse;slot->load_calls=1;
            }
        }
        rest_backoff(key).since=rest_call_;
        for (std::uint32_t at=0;at<arrest_current_count_;++at) if (arrest_current_[at]==key) arrest_current_rest_[at].count=0;
        ++rest_status_.issued;
    }
}

bool Coordinator::absorb_rest_contact(std::uint32_t compact_slot,const Handle& shard,double dvx,double dvy,double dw) noexcept {
    if (!supported_rest_mode_ || !contact_arrest_enabled_) return false;
    for (const auto& cert:rest_certificates_) {
        if (!cert.active || !cert.sealed || cert.compact_slot!=compact_slot || (compact_slot==UINT32_MAX && cert.shard!=shard)) continue;
        // An exactly unchanged velocity changes nothing: it never wakes.
        if (dvx==0 && dvy==0 && dw==0) {++rest_status_.absorbed_zero;return true;}
        rest_status_.last_refused={dvx,dvy,dw,cert.normal_x,cert.normal_y,static_cast<double>(cert.support.kind),1};
        if (cert.support.kind!=SupportKind::Edge && cert.support.kind!=SupportKind::Solid &&
            cert.support.kind!=SupportKind::Destination) {++rest_status_.absorb_refused;return false;}
        MassProperties mass{};
        if (compact_slot!=UINT32_MAX) mass=registry_.microfragments_[compact_slot].capture.mass;
        else if (const auto* found=registry_.find(shard)) mass=found->geometry().mass; else return false;
        if (!(mass.mass>0) || !(mass.inertia>0) || !std::isfinite(dvx+dvy+dw)) return false;
        const double pressing=dvx*cert.normal_x+dvy*cert.normal_y;
        const double sliding=std::abs(-dvx*cert.normal_y+dvy*cert.normal_x);
        const double turning=std::abs(dw)*std::sqrt(mass.inertia/mass.mass);
        if (!(pressing>0) || sliding>kContactArrestFriction*pressing || turning>kContactArrestFriction*pressing) {
            rest_status_.last_refused[6]=!(pressing>0)?2:(sliding>kContactArrestFriction*pressing?3:4);
            ++rest_status_.absorb_refused;return false;
        }
        ++rest_status_.absorbed_contacts;rest_status_.absorbed_impulse+=mass.mass*std::sqrt(dvx*dvx+dvy*dvy);
        return true;
    }
    return false;
}

bool Coordinator::support_arrested(SupportKind kind,const Handle& shard,std::uint32_t compact_slot) const noexcept {
    for(std::uint32_t k=0;k<contact_arrest_count_;++k) {
        const auto& prior=contact_arrests_[k];
        if((kind==SupportKind::Compact&&prior.compact_slot==compact_slot)||
           (kind==SupportKind::FullBody&&prior.compact_slot==UINT32_MAX&&prior.shard==shard))return true;
    }
    return false;
}

// Before publication: a support that was itself arrested in this cohort
// (later in the pass or by a cascade) cannot take its reciprocal, so its owner
// returns to the exact incumbent one-sided arrest (velocity only; the pose,
// mask and claims are unchanged).
void Coordinator::remember_arrest_velocity(std::uint64_t key,double vx,double vy,double w,double budget) noexcept {
    for(std::uint32_t at=0;at<arrest_current_count_;++at) if(arrest_current_[at]==key) {arrest_current_memory_[at]={vx,vy,w,budget};return;}
}

void Coordinator::apply_arrest_velocity(ContactArrest& a,double vx,double vy,double w) noexcept {
    const double dx=vx-a.arrested.vx,dy=vy-a.arrested.vy,dw=w-a.arrested.angular_velocity;
    a.arrested.vx=vx;a.arrested.vy=vy;a.arrested.angular_velocity=w;
    if(a.compact_slot!=UINT32_MAX) {
        a.compact_arrested.vx=vx;a.compact_arrested.vy=vy;a.compact_arrested.angular_velocity=w;
        auto& o=registry_.microfragments_[a.compact_slot].observation;o.vx=vx;o.vy=vy;o.angular_velocity=w;
    } else if(auto* full=body(a.shard)) {full->pose.vx=vx;full->pose.vy=vy;full->pose.angular_velocity=w;}
    for(std::size_t index=0;index<protected_motion_response_count_;++index) {
        auto& r=protected_motion_responses_[index];
        if(r.compact_slot!=a.compact_slot||(a.compact_slot==UINT32_MAX&&r.before.shard!=a.shard))continue;
        r.after.vx=static_cast<float>(r.after.vx+dx);r.after.vy=static_cast<float>(r.after.vy+dy);
        r.after.angular_velocity=static_cast<float>(r.after.angular_velocity+dw);
        if(a.compact_slot!=UINT32_MAX) {
            r.compact_after.vx=r.after.vx;r.compact_after.vy=r.after.vy;r.compact_after.angular_velocity=r.after.angular_velocity;
            // A compact response's before is the live observation (its source).
            r.compact_before.vx=vx;r.compact_before.vy=vy;r.compact_before.angular_velocity=w;
        }
        break;
    }
}

void Coordinator::revert_unpaired_support_reactions() noexcept {
    // OBJECTSHARD-SHARED-WEDGE-001: compose into a support at persistent rest.
    struct Undo {ContactArrest* arrest{};PoseSample arrested{};MicrofragmentObservation compact{};double energy{};};
    std::array<Undo,OwnerReadback::kBodySlots+kMicrofragmentSlots> undo{};std::size_t undo_count=0;
    const auto key_of=[](const ContactArrest& a){return a.compact_slot!=UINT32_MAX?(std::uint64_t{1}<<63)|a.compact_slot:a.shard.id;};
    const auto set_velocity=[&](ContactArrest& a,double vx,double vy,double w) {
        apply_arrest_velocity(a,vx,vy,w);a.energy_after=.5*a.mass*(vx*vx+vy*vy)+.5*a.inertia*w*w;
    };
    if(shared_wedge_mode_&&support_reaction_mode_==2) {
        for(std::uint32_t at=0;at<pending_support_reaction_count_;++at) {
            auto& p=pending_support_reactions_[at];
            if(!support_arrested(p.kind,p.shard,p.compact_slot))continue;
            ContactArrest* s=nullptr;
            for(std::uint32_t k=0;k<contact_arrest_count_;++k) {
                auto& a=contact_arrests_[k];
                if((p.kind==SupportKind::Compact&&a.compact_slot==p.compact_slot)||
                   (p.kind==SupportKind::FullBody&&a.compact_slot==UINT32_MAX&&a.shard==p.shard)) s=&a;
            }
            if(!s||!s->persistent||s->arrested.vx!=0||s->arrested.vy!=0||s->arrested.angular_velocity!=0)continue;
            bool saved=false;
            for(std::size_t u=0;u<undo_count;++u)saved=saved||undo[u].arrest==s;
            if(!saved&&undo_count<undo.size())undo[undo_count++]={s,s->arrested,s->compact_arrested,s->energy_after};
            else if(!saved)continue;
            const float vx=static_cast<float>(s->arrested.vx+p.dvx),vy=static_cast<float>(s->arrested.vy+p.dvy),
                w=static_cast<float>(s->arrested.angular_velocity+p.dw);
            if(!std::isfinite(vx)||!std::isfinite(vy)||!std::isfinite(w))continue;
            set_velocity(*s,vx,vy,w);p.composed=true;
        }
        // The whole cohort may not gain kinetic energy.
        double before=0,after=0;
        for(std::uint32_t k=0;k<contact_arrest_count_;++k){before+=contact_arrests_[k].energy_before;after+=contact_arrests_[k].energy_after;}
        if(undo_count&&!(after<=before)) {
            for(std::size_t u=0;u<undo_count;++u) {
                auto& a=*undo[u].arrest;set_velocity(a,undo[u].arrested.vx,undo[u].arrested.vy,undo[u].arrested.angular_velocity);
                a.energy_after=undo[u].energy;
            }
            for(std::uint32_t at=0;at<pending_support_reaction_count_;++at)pending_support_reactions_[at].composed=false;
            ++metrics_.shared_wedge_energy_refusals;undo_count=0;
        }
        for(std::size_t u=0;u<undo_count;++u) {
            const auto& a=*undo[u].arrest;
            remember_arrest_velocity(key_of(a),a.arrested.vx,a.arrested.vy,a.arrested.angular_velocity,
                std::sqrt(a.arrested.vx*a.arrested.vx+a.arrested.vy*a.arrested.vy+
                    a.inertia/a.mass*a.arrested.angular_velocity*a.arrested.angular_velocity));
        }
        for(std::uint32_t at=0;at<pending_support_reaction_count_;++at) {
            const auto& p=pending_support_reactions_[at];
            if(!p.composed)continue;
            ++metrics_.shared_wedge_compositions;
            if(support_reaction_total_-p.reaction_index<support_reactions_.size())
                support_reactions_[(p.reaction_index-1)%support_reactions_.size()].published=true;
        }
    }
    for(std::uint32_t at=0;at<pending_support_reaction_count_;++at) {
        const auto& p=pending_support_reactions_[at];
        if(p.composed||!support_arrested(p.kind,p.shard,p.compact_slot))continue;
        for(std::uint32_t k=0;k<contact_arrest_count_;++k) {
            auto& arrest=contact_arrests_[k];
            if(arrest.compact_slot!=p.owner_compact_slot||(p.owner_compact_slot==UINT32_MAX&&arrest.shard!=p.owner))continue;
            // A delta from what this owner's own exchange gave it, so a
            // reaction already composed into this owner is kept.
            const double vx=static_cast<float>(arrest.arrested.vx+(double(p.fallback_vx)-p.delivered_vx));
            const double vy=static_cast<float>(arrest.arrested.vy+(double(p.fallback_vy)-p.delivered_vy));
            const double w=static_cast<float>(arrest.arrested.angular_velocity+(double(p.fallback_w)-p.delivered_w));
            apply_arrest_velocity(arrest,vx,vy,w);
            arrest.impulse=p.fallback_impulse;
            arrest.energy_after=.5*arrest.mass*(vx*vx+vy*vy)+.5*arrest.inertia*w*w;
            remember_arrest_velocity(p.owner_compact_slot!=UINT32_MAX?(std::uint64_t{1}<<63)|p.owner_compact_slot:p.owner.id,
                vx,vy,w,0);
            ++metrics_.support_reactions_reverted;
            if(support_reaction_total_-p.reaction_index<support_reactions_.size())
                support_reactions_[(p.reaction_index-1)%support_reactions_.size()].reverted=true;
            break;
        }
    }
}

// OBJECTSHARD-P1-RUBBLE-COUPLING-001 (opt-in). Rubble between two full bodies is
// an incompressible spacer that native cells cannot carry fractionally, so a
// receiver pressed into a cargo through it and the cargo resting on it are
// both arrested, each proving the other as support. Two one-sided stops then
// delete the momentum each brings into the spacer (the drive and the weight).
// Here both owners instead share one perfectly inelastic impulse along the
// shared normal, from their submitted velocities: equal and opposite, closing
// speed through the spacer becomes zero, tangential motion is untouched and
// kinetic energy cannot rise. Poses stay at the rewound arrest pose, so masks,
// claims and custody are unchanged; only the published velocities differ.
// The explicit column trial below can replace that central exchange with
// a line through one hard grain and allow the lower plate to pivot. Its
// pose has already passed the same cohort occupancy and fallback checks.
// Called for an accepted cohort only, before support reactions are paired.
void Coordinator::resolve_rubble_pairs() noexcept {
    const auto record=[&](const PendingCoupling& q,double j,double nx,double ny,double eb,double ea,std::uint8_t kind,
            double adx,double ady,double bdx,double bdy) {
        RubblePairRecord r{};
        r.serial=rubble_pair_total_+1;r.tick=world_?world_->completed_tick_index():0;r.a=q.owner;r.b=q.support;
        r.a_body_generation=q.owner_body_generation;r.b_body_generation=q.support_body_generation;
        r.a_geometry_revision=q.owner_geometry_revision;r.b_geometry_revision=q.support_geometry_revision;
        r.normal_x=nx;r.normal_y=ny;r.impulse=j;r.approach=0;r.energy_before=eb;r.energy_after=ea;
        r.a_dvx=adx;r.a_dvy=ady;r.b_dvx=bdx;r.b_dvy=bdy;r.kind=kind;r.call=rest_call_;
        rubble_pairs_[rubble_pair_total_%rubble_pairs_.size()]=r;++rubble_pair_total_;++metrics_.rubble_pair_resolutions;
    };
    const auto find_arrest=[&](const Handle& h)->ContactArrest* {
        for (std::uint32_t k=0;k<contact_arrest_count_;++k)
            if (contact_arrests_[k].compact_slot==UINT32_MAX && contact_arrests_[k].shard==h) return &contact_arrests_[k];
        return nullptr;
    };
    // Mutual pairs: each owner already took a one-sided coupled share against
    // the other's submitted velocity. Replace both with ONE central inelastic
    // exchange from the submitted velocities (no double credit).
    for (std::uint32_t i=0;i<pending_coupling_count_;++i) {
        auto& qa=pending_couplings_[i];
        if (qa.resolved) continue;
        for (std::uint32_t k=i+1;k<pending_coupling_count_;++k) {
            auto& qb=pending_couplings_[k];
            if (qb.resolved || !(qa.owner==qb.support) || !(qb.owner==qa.support)) continue;
            auto* a=find_arrest(qa.owner);auto* b=find_arrest(qb.owner);
            if (!a || !b) break;
            const double ma=a->mass,mb=b->mass;
            double nx=a->normal_x,ny=a->normal_y;
            double la=0,lb=0;
            const auto* sa=p1_column_trial()?registry_.find(qa.owner):nullptr;
            const auto* sb=p1_column_trial()?registry_.find(qb.owner):nullptr;
            const ProtectedMotionClaim* line=nullptr;
            // Only a single witnessed vertical through-contact. The two arrest
            // witnesses alone do not establish a common line of action.
            const bool rolling=p1_column_trial() && sa && sb &&
                sa->geometry().shapes.size()==1 && sb->geometry().shapes.size()==1 &&
                (ny<0 ? p1_rocking(a->submitted,sa->geometry().shapes.front().width) :
                        p1_rocking(b->submitted,sb->geometry().shapes.front().width));
            if (p1_column_trial() && sa && sb && world_ &&
                !rubble_transit_ && ((!a->slid && !b->slid) || rolling) &&
                a->submitted.pose_serial==b->submitted.pose_serial &&
                a->submitted.body_generation==qa.owner_body_generation &&
                b->submitted.body_generation==qa.support_body_generation &&
                a->submitted.geometry_revision==qa.owner_geometry_revision &&
                b->submitted.geometry_revision==qa.support_geometry_revision &&
                qb.owner_body_generation==qa.support_body_generation &&
                qb.support_body_generation==qa.owner_body_generation &&
                qb.owner_geometry_revision==qa.support_geometry_revision &&
                qb.support_geometry_revision==qa.owner_geometry_revision &&
                std::abs(ny)>.999 && ny*b->normal_y<-.998 &&
                world_->transient_composition_current(accepted_composition_)) {
                const auto center=[](const auto& owner,const auto& shard) {
                    const auto& m=shard.geometry().mass;
                    return contact::to_world(contact::frame(contact_pose(owner.arrested)),{m.com_x,m.com_y});
                };
                const auto ca=center(*a,*sa),cb=center(*b,*sb);
                // Clip the contact patch against both rigid faces in the
                // submitted step. A single vertical line must pierce both
                // rectangles and the same protected cell, not just its AABB.
                const auto clip=[](const auto& owner,const auto& shard,double y,double& lo,double& hi) {
                    const auto& shapes=shard.geometry().shapes;
                    if(shapes.size()!=1)return false;
                    const auto rect=shapes.front();
                    const auto frame=contact::frame(contact_pose(owner.submitted));
                    const auto p=contact::to_local(frame,{0.,y});
                    const auto axis=[&](double v,double slope,double low,double high) {
                        if(slope==0)return v>=low && v<=high;
                        double x=(low-v)/slope,z=(high-v)/slope;
                        lo=std::max(lo,std::min(x,z));hi=std::min(hi,std::max(x,z));
                        return lo<hi;
                    };
                    return axis(p.x,frame.cosine,rect.x,rect.x+rect.width) &&
                           axis(p.y,-frame.sine,rect.y,rect.y+rect.height);
                };
                double pivot=0;
                // Claims are sorted by (row, column). Only scan the rows
                // between the two accepted centres, never the World extent.
                auto it=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                    std::min(ca.y,cb.y),[](const auto& g,double y){return g.y+.5<y;});
                for(;it!=protected_motion_claims_.end() && it->y+.5<std::max(ca.y,cb.y);++it) {
                    const auto& g=*it;
                    const contact::Vec pt{double(g.x)+.5,double(g.y)+.5};
                    if(!g.relocatable || !g.witness.available() || !MaterialRules::is_hard_surface(g.payload.material) ||
                       (pt.y-ca.y)*ny<=0 || (cb.y-pt.y)*ny<=0 ) continue;
                    double left=g.x,right=g.x+1;
                    if(!clip(*a,*sa,g.y+(ny<0),left,right) ||
                       !clip(*b,*sb,g.y+(ny>0),left,right))continue;
                    if(g.witness!=world_->stored_mutation_witness(g.x,g.y)){line=nullptr;break;}
                    pivot=(left+right)*.5;
                    if(line){line=nullptr;break;}
                    line=&g;
                }
                if(line && !rolling &&
                   std::max(std::abs(a->submitted.angular_velocity)*sa->geometry().shapes.front().width,
                            std::abs(b->submitted.angular_velocity)*sb->geometry().shapes.front().width)*.5 < 60./256)
                    line=nullptr;
                if(line) {
                    nx=0;ny=ny>0?1:-1;
                    la=(pivot-ca.x)*ny;lb=(pivot-cb.x)*ny;
                }
            }
            double wa=a->submitted.angular_velocity,wb=b->submitted.angular_velocity;
            const double va=a->submitted.vx*nx+a->submitted.vy*ny;
            const double vb=b->submitted.vx*nx+b->submitted.vy*ny;
            const double closing=line ? (va+la*wa)-(vb+lb*wb) : va-vb;
            double j=closing>0 ? closing/(1/ma+1/mb) : 0;
            if(line && closing>0) {
                // Trial material: a rocking lower face returns 1/9 of
                // relative normal kinetic energy. Translation stays plastic.
                const double rebound=rolling ? 1./3 : 0.;
                j=(1+rebound)*closing/(1/ma+1/mb+la*la/a->inertia+lb*lb/b->inertia);
                wa-=j*la/a->inertia;
                wb+=j*lb/b->inertia;
            }
            const double avx=a->submitted.vx-j*nx/ma,avy=a->submitted.vy-j*ny/ma;
            const double bvx=b->submitted.vx+j*nx/mb,bvy=b->submitted.vy+j*ny/mb;
            const auto ke=[](double mm,double ii,double x,double y,double ww){return .5*mm*(x*x+y*y)+.5*ii*ww*ww;};
            const double eb=ke(ma,a->inertia,a->submitted.vx,a->submitted.vy,a->submitted.angular_velocity)+
                ke(mb,b->inertia,b->submitted.vx,b->submitted.vy,b->submitted.angular_velocity);
            const double ea=ke(ma,a->inertia,avx,avy,wa)+
                ke(mb,b->inertia,bvx,bvy,wb);
            qa.resolved=qb.resolved=true;
            if (!std::isfinite(j+ea) || ea>eb*(1+1e-9)) {++metrics_.rubble_pair_energy_refusals;break;}
            const double adx=avx-a->arrested.vx,ady=avy-a->arrested.vy,bdx=bvx-b->arrested.vx,bdy=bvy-b->arrested.vy;
            apply_arrest_velocity(*a,static_cast<float>(avx),static_cast<float>(avy),wa);
            apply_arrest_velocity(*b,static_cast<float>(bvx),static_cast<float>(bvy),wb);
            a->impulse=b->impulse=j;a->energy_after=ke(ma,a->inertia,avx,avy,wa);
            b->energy_after=ke(mb,b->inertia,bvx,bvy,wb);
            remember_arrest_velocity(a->shard.id,avx,avy,wa,0);
            remember_arrest_velocity(b->shard.id,bvx,bvy,wb,0);
            record(qa,j,nx,ny,eb,ea,2,adx,ady,bdx,bdy);
            if(line && j>0){
                auto& row=rubble_pairs_[(rubble_pair_total_-1)%rubble_pairs_.size()];
                row.a_dw=wa-a->submitted.angular_velocity;row.b_dw=wb-b->submitted.angular_velocity;
                row.chain_x=line->x;row.chain_y=line->y;
            }
            break;
        }
    }
    // One-sided: the support takes the exact opposite share, velocity only:
    // into its own arrest when it is arrested in this cohort, otherwise as a
    // published velocity response (created from its accepted pose if absent).
    for (std::uint32_t i=0;i<pending_coupling_count_;++i) {
        auto& q=pending_couplings_[i];
        if (q.resolved) continue;
        q.resolved=true;
        if (!(q.j>0)) continue;
        if (auto* s=find_arrest(q.support)) {
            apply_arrest_velocity(*s,static_cast<float>(s->arrested.vx+q.dvx),static_cast<float>(s->arrested.vy+q.dvy),
                s->arrested.angular_velocity);
            remember_arrest_velocity(s->shard.id,s->arrested.vx,s->arrested.vy,s->arrested.angular_velocity,0);
        } else {
            std::size_t index=0;
            while (index<protected_motion_response_count_ && (protected_motion_responses_[index].compact_slot!=UINT32_MAX ||
                !(protected_motion_responses_[index].before.shard==q.support))) ++index;
            if (index==protected_motion_response_count_) {
                const auto* b=body(q.support);const auto* shard=registry_.find(q.support);
                if (index==protected_motion_responses_.size() || !b || !shard) {++metrics_.rubble_pair_energy_refusals;continue;}
                auto& created=protected_motion_responses_[protected_motion_response_count_++];created={};
                created.compact_slot=UINT32_MAX;created.before=b->pose;created.after=b->pose;
                created.mass=shard->geometry().mass.mass;created.inertia=shard->geometry().mass.inertia;
            }
            auto& response=protected_motion_responses_[index];
            response.after.vx=static_cast<float>(response.after.vx+q.dvx);
            response.after.vy=static_cast<float>(response.after.vy+q.dvy);
            response.after.sleeping=false;
            response.impulse_x+=q.jx;response.impulse_y+=q.jy;
        }
        record(q,q.j,q.jx/q.j,q.jy/q.j,q.energy_before,q.energy_after,1,0,0,q.dvx,q.dvy);
    }
    pending_coupling_count_=0;
}

// Accepted cohort only: each queued reaction becomes one velocity-only
// response of its support, composed with any chain response it already has.
void Coordinator::deliver_support_reactions() noexcept {
    for(std::uint32_t at=0;at<pending_support_reaction_count_;++at) {
        const auto& p=pending_support_reactions_[at];
        if(support_arrested(p.kind,p.shard,p.compact_slot))continue;
        const std::uint32_t slot=p.kind==SupportKind::Compact?p.compact_slot:UINT32_MAX;
        std::size_t index=0;
        while(index<protected_motion_response_count_&&(protected_motion_responses_[index].compact_slot!=slot||
            (slot==UINT32_MAX&&protected_motion_responses_[index].before.shard!=p.shard)))++index;
        if(index==protected_motion_response_count_) {
            if(index==protected_motion_responses_.size())continue;
            auto& created=protected_motion_responses_[protected_motion_response_count_++];created={};
            created.compact_slot=slot;
            if(slot==UINT32_MAX) {
                const auto* b=body(p.shard);const auto* shard=registry_.find(p.shard);
                if(!b||!shard){--protected_motion_response_count_;continue;}
                created.before=b->pose;created.after=b->pose;
                created.mass=shard->geometry().mass.mass;created.inertia=shard->geometry().mass.inertia;
            } else {
                const auto& micro=registry_.microfragments_[slot];
                created.compact_before=micro.observation;created.compact_after=micro.observation;
                created.mass=micro.capture.mass.mass;created.inertia=micro.capture.mass.inertia;
                created.before.vx=micro.observation.vx;created.before.vy=micro.observation.vy;
                created.before.angular_velocity=micro.observation.angular_velocity;created.after=created.before;
            }
        }
        auto& response=protected_motion_responses_[index];
        response.after.vx=static_cast<float>(response.after.vx+p.dvx);
        response.after.vy=static_cast<float>(response.after.vy+p.dvy);
        response.after.angular_velocity=static_cast<float>(response.after.angular_velocity+p.dw);
        response.after.sleeping=false;
        if(slot!=UINT32_MAX) {
            response.compact_after.vx=response.after.vx;response.compact_after.vy=response.after.vy;
            response.compact_after.angular_velocity=response.after.angular_velocity;response.compact_after.sleeping=false;
        }
        response.impulse_x+=p.impulse_x;response.impulse_y+=p.impulse_y;response.angular_impulse+=p.angular_impulse;
        ++metrics_.support_reactions_delivered;
        if(support_reaction_total_-p.reaction_index<support_reactions_.size())
            support_reactions_[(p.reaction_index-1)%support_reactions_.size()].published=true;
    }
    pending_support_reaction_count_=0;
}

void Coordinator::publish_contact_arrests() noexcept {
    for (std::uint32_t at=0;at<contact_arrest_count_;++at) {
        const auto& arrest=contact_arrests_[at];
        std::size_t index=0;
        while (index<protected_motion_response_count_ &&
            (protected_motion_responses_[index].compact_slot!=arrest.compact_slot ||
             (arrest.compact_slot==UINT32_MAX && protected_motion_responses_[index].before.shard!=arrest.shard))) ++index;
        if (index==protected_motion_response_count_) {
            if (index==protected_motion_responses_.size()) continue;
            auto& created=protected_motion_responses_[protected_motion_response_count_++];
            created={};created.compact_slot=arrest.compact_slot;created.mass=arrest.mass;created.inertia=arrest.inertia;
            if (arrest.compact_slot!=UINT32_MAX) {
                created.compact_before=arrest.compact_arrested;created.compact_after=arrest.compact_arrested;
                created.before=arrest.arrested;created.after=arrest.arrested;
            } else {created.before=arrest.arrested;created.after=arrest.arrested;}
            created.energy_before=arrest.energy_after;created.energy_after=arrest.energy_after;
        }
        auto& response=protected_motion_responses_[index];
        response.pose_rewind=true;response.submitted=arrest.submitted;response.slide=arrest.slid;
        response.compact_submitted=arrest.compact_submitted;response.compact_origin=arrest.compact_origin;
        response.arrest_impulse=arrest.impulse;
        response.arrest_energy_before=arrest.energy_before;response.arrest_energy_after=arrest.energy_after;
        response.arrest_source_x=arrest.source_x;response.arrest_source_y=arrest.source_y;
    }
    // Pairing decisions see the complete cohort and adjust published responses.
    if (rubble_coupling_mode_) resolve_rubble_pairs();
    revert_unpaired_support_reactions();
    deliver_support_reactions();
}

void Coordinator::describe_chain_neighbourhood(std::int64_t cx,std::int64_t cy,
        const ProtectedContactOwner& owner) noexcept {
    const auto wb=config_.world_bounds;
    auto& trace=motion_diagnostic_;
    for(int oy=-5;oy<=5;++oy) for(int ox=-5;ox<=5;++ox) {
        const auto x=cx+ox,y=cy+oy;char code='.';
        if(!resident(x,y)) code='x';
        else {
            const auto index=static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x);
            const auto found=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),std::pair{y,x},
                [](const ProtectedMotionClaim& claim,const auto& key){return std::pair{claim.y,claim.x}<key;});
            const auto mask=proposed_mask_[index];
            if(found!=protected_motion_claims_.end() && found->x==x && found->y==y) {
                const auto serial=found->serial;
                const bool planned=std::any_of(protected_motion_relocations_.begin(),protected_motion_relocations_.end(),
                    [&](const auto& receipt){return receipt.claim.serial==serial;});
                code=(found->relocatable && !planned)?'c':'k';
                // Upper case: the claim also lies in the previously accepted
                // body occupancy ('P') or in the proposed raster ('C').
                if(std::any_of(shard_occupancy_.begin(),shard_occupancy_.end(),
                    [&](const auto& cell){return cell.x==x&&cell.y==y;})) code='P';
                else if(mask) code='C';
            } else if(immutable_occupied(x,y)) {
                const auto cells=effective_immutable_occupancy();
                const auto cell=std::lower_bound(cells.begin(),cells.end(),std::pair{y,x},
                    [](const auto& value,const auto& key){return std::pair{value.y,value.x}<key;});
                const bool own=owner.compact_slot!=UINT32_MAX && cell!=cells.end() && cell->x==x && cell->y==y &&
                    cell->body_id==microfragment_body_id(owner.compact_slot);
                code=own?'o':'i';
            }
            else if(mask) code=(owner.compact_slot==UINT32_MAX && mask<=bodies_.size() &&
                bodies_[mask-1].shard==owner.after.shard)?'o':'f';
            else if(reserved_destinations_[index]) code='r';
            else if(world_->stored_material(x,y)!=Material::Empty) code='m';
        }
        trace.chain_neighbourhood[static_cast<std::size_t>((oy+5)*11+(ox+5))]=code;
    }
}

Outcome Coordinator::plan_protected_contact(const ProtectedContactSweep& sweep,std::uint32_t& probes,
        std::span<const ProtectedContactOwner> owners, std::bitset<kProtectedMotionClaimCapacity>& planned_claims) {
    const auto& initial=protected_motion_claims_[sweep.claim_index];
    const auto wb=config_.world_bounds;
    const auto* selected_owner=&owners[sweep.owner_index];
    const auto refuse=[&](Outcome outcome,const char* predicate) {
        auto& d=motion_diagnostic_;d.valid=true;d.stage="protected_motion_claim";d.predicate=predicate;
        d.source_x=initial.x;d.source_y=initial.y;d.precommit_refusal=true;
        d.relocation_probes=probes;d.planned_relocations=static_cast<std::uint32_t>(relocations_.size());
        d.shard=selected_owner->after.shard;d.before=selected_owner->before;d.attempted=selected_owner->after;
        return outcome;
    };
    const native_contact::SweptContact hit{true,true,false,false,sweep.fraction,sweep.fraction_lower,
        {sweep.normal_x,sweep.normal_y},0,sweep.shape_index};
    const auto& owner=*selected_owner;const auto& analytic=owner.mass;
    const auto contact_rect=owner.shapes[hit.shape_index];
    const auto final_frame=contact::frame(contact_pose(owner.after));
    const auto contact_center=contact::to_world(final_frame,{contact_rect.x+contact_rect.width*.5,contact_rect.y+contact_rect.height*.5});
    const auto outward_support=contact_rect.width*.5*std::abs(final_frame.cosine*hit.normal.x+final_frame.sine*hit.normal.y)+
        contact_rect.height*.5*std::abs(-final_frame.sine*hit.normal.x+final_frame.cosine*hit.normal.y)+
        .5*(std::abs(hit.normal.x)+std::abs(hit.normal.y));
    const auto beyond_contact=[&](std::int64_t x,std::int64_t y) {
        return (static_cast<double>(x)+.5-contact_center.x)*hit.normal.x+
            (static_cast<double>(y)+.5-contact_center.y)*hit.normal.y>=outward_support;
    };
    const auto foreign_immutable=[&](std::int64_t x,std::int64_t y) {
        const auto cells=effective_immutable_occupancy();
        const auto found=std::lower_bound(cells.begin(),cells.end(),std::pair{y,x},
            [](const auto& cell,const auto& key){return std::pair{cell.y,cell.x}<key;});
        return found!=cells.end()&&found->x==x&&found->y==y&&
            (owner.compact_slot==UINT32_MAX || found->body_id!=microfragment_body_id(owner.compact_slot));
    };
    // A chain is translated through adjacent carrier cells. The free terminal
    // run and every swept carrier are reserved first; no cell tunnels through
    // unclaimed hard matter, soft matter, immutable bodies, or another plan.
    constexpr std::size_t maximum_chain=64;
    std::array<std::size_t,maximum_chain> selected{};
    std::size_t selected_count=0;
    int selected_dx=0,selected_dy=0;
    std::array<std::pair<int,int>,4> directions{{{1,0},{0,1},{-1,0},{0,-1}}};
    for(std::size_t i=1;i<directions.size();++i) {
        const auto value=directions[i];std::size_t index=i;
        const auto score=value.first*hit.normal.x+value.second*hit.normal.y;
        while(index && directions[index-1].first*hit.normal.x+directions[index-1].second*hit.normal.y<score) {
            directions[index]=directions[index-1];--index;
        }
        directions[index]=value;
    }
    // Opt-in reach: a supported contact may squeeze its chain out up to the
    // law's existing eight-cell cap instead of the body's own one-segment
    // reach; every destination, tunnelling and energy guard is unchanged.
    const int maximum_translation=contact_arrest_enabled_ ? 8 :
        std::min(8,std::max(1,static_cast<int>(std::ceil(owner.corner_motion))+1));
    // OBJECTSHARD-P1-RUBBLE-COUPLING-001 (opt-in): rubble pinned between full
    // bodies is a rigid spacer. Off, any positive alignment admits a direction,
    // so a direction almost perpendicular to the normal can squeeze a pinned
    // row out sideways at the eight-cell reach for a microscopic normal
    // clearance (a noise-level tilt decides it). On, only the lattice
    // components of the octant nearest the normal are admissible; the others
    // are untried and neither prove nor disprove support.
    const double minimum_alignment=rubble_coupling_mode_ ? kCouplingChainAlignment : 0.0;
    auto& trace=motion_diagnostic_;
    trace.chain_traced=true;trace.chain_owner_compact_slot=owner.compact_slot;trace.chain_owner_id=owner.after.shard.id;
    trace.chain_maximum_translation=maximum_translation;
    trace.chain_normal_x=hit.normal.x;trace.chain_normal_y=hit.normal.y;trace.chain_fraction=hit.fraction;
    trace.chain_outward_support=outward_support;trace.chain_corner_motion=owner.corner_motion;
    for(std::size_t d=0;d<directions.size();++d) {
        trace.chain_direction_dx[d]=static_cast<std::int8_t>(directions[d].first);
        trace.chain_direction_dy[d]=static_cast<std::int8_t>(directions[d].second);
        trace.chain_direction_reason[d]=0;trace.chain_direction_members[d]=0;trace.chain_direction_stop[d]=0;
        trace.chain_direction_margin[d]=0;
    }
    // OBJECTSHARD-RECIPROCAL-SUPPORT-001: what ended each direction (evidence
    // only; no admissibility decision reads it).
    std::array<SupportProof,4> proofs{};
    const auto immutable_body=[&](std::int64_t x,std::int64_t y)->std::uint16_t {
        const auto cells=effective_immutable_occupancy();
        const auto found=std::lower_bound(cells.begin(),cells.end(),std::pair{y,x},
            [](const auto& cell,const auto& key){return std::pair{cell.y,cell.x}<key;});
        return found!=cells.end()&&found->x==x&&found->y==y?found->body_id:std::uint16_t{0};
    };
    // The narrow octant rule is needed for dynamic full/full spacer exchange.
    // A separately witnessed *World Wall* is not such a recipient. In this
    // scratch arm only, a stationary, already-arrested full body with a
    // shallow resting contact may try the original one-cell finite-mass lateral
    // relocation. The World transaction, exact clearances and impulse/energy
    // adjudication are the ordinary stock implementation below.
    const auto witnessed_wall=[&](std::int64_t x,std::int64_t y) {
        if (!resident(x,y) || immutable_occupied(x,y) ||
                world_->stored_material(x,y)!=Material::Wall) return false;
        const auto wall_witness=world_->stored_mutation_witness(x,y);
        const auto frontier=world_->stored_mutation_frontier();
        if (!wall_witness.available() || !frontier.available() ||
                wall_witness.watch_generation!=frontier.watch_generation ||
                wall_witness.incarnation!=frontier.incarnation || wall_witness.revision>frontier.revision ||
                initial.witness.watch_generation!=frontier.watch_generation ||
                initial.witness.incarnation!=frontier.incarnation || initial.witness.revision>frontier.revision)
            return false;
        const auto index=static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x);
        if (proposed_mask_[index]) return false;
        const auto claim=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
            std::pair{y,x},[](const auto& motion,const auto& key) {return std::pair{motion.y,motion.x}<key;});
        return claim==protected_motion_claims_.end() || claim->x!=x || claim->y!=y;
    };
    bool wall_tangent=false;
    if (single_cell_wall_tangent_trial() && attached_ && rubble_coupling_mode_ &&
            contact_arrest_enabled_ && contact_arrest_count_>0 &&
            owner.compact_slot==UINT32_MAX && hit.fraction==0 &&
            owner.before.x==owner.after.x && owner.before.y==owner.after.y &&
            owner.before.rotation==owner.after.rotation &&
            owner.before.shard==owner.after.shard &&
            owner.before.body_generation==owner.after.body_generation &&
            owner.before.geometry_revision==owner.after.geometry_revision &&
            hit.normal.y>.99 && std::abs(hit.normal.x)<.02 &&
            initial.serial && initial.relocatable && initial.witness.available() &&
            initial.velocity_qx==0 && initial.velocity_qy==0 && initial.velocity_residual==0 &&
            initial.witness==world_->stored_mutation_witness(initial.x,initial.y) &&
            inspect_world(initial.x,initial.y)==initial.payload &&
            initial.payload.material==Material::RedBrick &&
            MaterialRules::is_hard_surface(initial.payload.material) &&
            !immutable_occupied(initial.x,initial.y) &&
            world_->transient_composition_current(accepted_composition_) &&
            world_->hard_surface_revision()==terrain_source_revision_ &&
            terrain_claim_geometry_revision_==protected_claim_geometry_revision_ &&
            witnessed_wall(initial.x,initial.y+1)) {
        const bool arrested_to_wall=std::any_of(contact_arrests_.begin(),contact_arrests_.begin()+contact_arrest_count_,
            [&](const auto& arrest) {
                return arrest.compact_slot==UINT32_MAX && arrest.shard==owner.after.shard && !arrest.coupled &&
                    arrest.source_x==initial.x && arrest.source_y==initial.y &&
                    arrest.support.kind==SupportKind::Solid &&
                    arrest.support.x==initial.x && arrest.support.y==initial.y+1;
            });
        if (arrested_to_wall) {
            auto remaining=config_.relocation_probe_budget-probes;
            const auto penetration=native_contact::embedded_contact(final_frame,owner.shapes,
                {static_cast<double>(initial.x)+.5,static_cast<double>(initial.y)+.5},
                kShallowContactDepth,remaining);
            metrics_.relocation_probes+=(config_.relocation_probe_budget-probes)-remaining;
            probes=config_.relocation_probe_budget-remaining;
            if (penetration.exhausted) return refuse(Outcome::Capacity,"static_wall_tangent_probe_budget");
            wall_tangent=penetration.admitted && penetration.shape_index==hit.shape_index;
        }
    }
    for (int distance=1;distance<=maximum_translation && !selected_count;++distance) {
        for (std::size_t direction=0;direction<directions.size();++direction) {
            const auto [dx,dy]=directions[direction];
            const double alignment=dx*hit.normal.x+dy*hit.normal.y;
            // Confirm that this plan's highest-alignment ordinary probe really
            // ended on the very same direct Wall, not on a reservation, a
            // second owner, a stale claim, or a foreign body. The adjacent
            // destination must have the same independent footing proof.
            const bool extra=alignment<=minimum_alignment && wall_tangent && distance==1 && dx && !dy && alignment>0 &&
                directions[0]==std::pair{0,1} && trace.chain_direction_reason[0]==8 &&
                proofs[0].kind==SupportKind::Solid && proofs[0].x==initial.x &&
                proofs[0].y==initial.y+1 && proofs[0].members==1 && trace.chain_direction_stop[0]==1 &&
                witnessed_wall(initial.x+dx,initial.y+1);
            if (alignment<=minimum_alignment && !extra) continue;
            std::size_t count=0;int empty_run=0;bool complete=false;std::uint8_t reason=9;std::size_t stop=0;
            SupportProof proof{};
            for (std::size_t position=0;position<maximum_chain+static_cast<std::size_t>(distance);++position) {
                if (extra && position>1) break;
                if(probes==config_.relocation_probe_budget) return refuse(Outcome::Capacity,"contact_chain_probe_budget");
                ++probes;++metrics_.relocation_probes;stop=position;
                const auto x=initial.x+static_cast<std::int64_t>(position)*dx;
                const auto y=initial.y+static_cast<std::int64_t>(position)*dy;
                if (!resident(x,y)) {proof={SupportKind::Edge,{},UINT32_MAX,x,y};reason=1;break;}
                if (foreign_immutable(x,y)) {
                    const auto id=immutable_body(x,y);
                    const bool compact=id<=kMicrofragmentBodyId && id>kMicrofragmentBodyId-kMicrofragmentSlots;
                    proof={compact?SupportKind::Compact:SupportKind::Solid,{},
                        compact?static_cast<std::uint32_t>(kMicrofragmentBodyId-id):UINT32_MAX,x,y};
                    reason=2;break;
                }
                const auto index=static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x);
                const auto full_mask=proposed_mask_[index];
                if(position && full_mask && (owner.compact_slot!=UINT32_MAX || full_mask>bodies_.size() ||
                    bodies_[full_mask-1].shard!=owner.after.shard)) {
                    proof=full_mask<=bodies_.size()?SupportProof{SupportKind::FullBody,bodies_[full_mask-1].shard,UINT32_MAX,x,y}:
                        SupportProof{SupportKind::Destination,{},UINT32_MAX,x,y};
                    reason=3;break;
                }
                // A minimum-ID raster can hide another full or compact owner
                // in a different part of this same carrier. Intermediate
                // relocation cells must clear every foreign exact shape too.
                // The initial carrier's overlap is the swept contact already
                // adjudicated above; every newly traversed carrier is fenced.
                bool foreign_shape=false;const ProtectedContactOwner* shape_owner=nullptr;
                const contact::Vec carrier_center{static_cast<double>(x)+.5,static_cast<double>(y)+.5};
                for(const auto& other:owners) {
                    if(!position || &other==selected_owner || carrier_center.x<other.min_x || carrier_center.x>other.max_x ||
                        carrier_center.y<other.min_y || carrier_center.y>other.max_y)continue;
                    const auto frame=contact::frame(contact_pose(other.after));
                    for(const auto rect:other.shapes) {
                        if(probes==config_.relocation_probe_budget)return refuse(Outcome::Capacity,"contact_foreign_owner_probe_budget");
                        ++probes;++metrics_.relocation_probes;
                        if(native_contact::separation(frame,rect,carrier_center).gap<0){foreign_shape=true;shape_owner=&other;break;}
                    }
                    if(foreign_shape)break;
                }
                if(foreign_shape){
                    proof={shape_owner->compact_slot!=UINT32_MAX?SupportKind::Compact:SupportKind::FullBody,
                        shape_owner->after.shard,shape_owner->compact_slot,x,y};
                    reason=4;break;
                }
                if (reserved_destinations_[index]) {reason=5;break;}
                const auto found=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),std::pair{y,x},
                    [](const ProtectedMotionClaim& claim,const auto& key){return std::pair{claim.y,claim.x}<key;});
                if(found!=protected_motion_claims_.end() && found->x==x && found->y==y) {
                    if(!found->relocatable || planned_claims[static_cast<std::size_t>(found-protected_motion_claims_.begin())] ||
                        !found->witness.available() || world_->stored_mutation_witness(x,y)!=found->witness ||
                        inspect_world(x,y)!=found->payload) {reason=6;break;}
                    if(count==maximum_chain) {reason=7;break;}
                    selected[count++]=static_cast<std::size_t>(found-protected_motion_claims_.begin());empty_run=0;
                } else {
                    if (const auto stored=world_->stored_material(x,y); stored!=Material::Empty) {
                        // Diagnostic split only: solid matter is proven support,
                        // powder/liquid/gas blocks the chain without proving it.
                        reason=(MaterialRules::is_hard_surface(stored) ||
                            material_definition(stored).state==MaterialState::Solid) ? 8 : 15;
                        if(reason==8)proof={SupportKind::Solid,{},UINT32_MAX,x,y};
                        break;
                    }
                    if (++empty_run>=distance) {complete=true;break;}
                }
            }
            const auto record=[&](std::uint8_t why) {
                if(why==12)proof={SupportKind::Destination,{},UINT32_MAX,0,0};
                proofs[direction]=proof;proofs[direction].alignment=dx*hit.normal.x+dy*hit.normal.y;
                proofs[direction].origin_x=initial.x;proofs[direction].origin_y=initial.y;
                proofs[direction].dx=static_cast<std::int8_t>(dx);proofs[direction].dy=static_cast<std::int8_t>(dy);
                proofs[direction].members=static_cast<std::uint8_t>(std::min<std::size_t>(count,255));
                trace.chain_direction_reason[direction]=why;
                trace.chain_direction_members[direction]=static_cast<std::uint8_t>(std::min<std::size_t>(count,255));
                trace.chain_direction_stop[direction]=static_cast<std::uint8_t>(std::min<std::size_t>(stop,255));
                trace.chain_direction_margin[direction]=
                    (static_cast<double>(initial.x+distance*dx)+.5-contact_center.x)*hit.normal.x+
                    (static_cast<double>(initial.y+distance*dy)+.5-contact_center.y)*hit.normal.y-outward_support;
            };
            if(!complete) {record(reason);continue;}
            if(!count || (extra && count!=1)) {record(10);continue;}
            if(!beyond_contact(initial.x+distance*dx,initial.y+distance*dy)) {record(11);continue;}
            std::uint8_t member_block=13;
            for(std::size_t member=0;member<count && complete;++member) {
                const auto& claim=protected_motion_claims_[selected[member]];
                const auto x=claim.x+distance*dx,y=claim.y+distance*dy;
                if(!resident(x,y) || immutable_occupied(x,y)) {complete=false;member_block=12;break;}
                const auto index=static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x);
                if(proposed_mask_[index]) {complete=false;member_block=12;break;}
                if(reserved_destinations_[index]||ingress_exclusion_[index]) {complete=false;member_block=14;break;}
            }
            record(member_block);
            if(complete) {
                selected_count=count;selected_dx=distance*dx;selected_dy=distance*dy;
                break;
            }
        }
    }
    if(!selected_count) {
        describe_chain_neighbourhood(initial.x,initial.y,owner);
        // Evidence for the opt-in jam response; grants nothing by itself. A
        // jam is proven only when EVERY admissible direction, at its longest
        // attempted translation, ended at physical support: the resident edge,
        // immutable or foreign rigid occupancy, solid native matter, or a
        // member destination inside that occupancy. Chain capacity, another
        // plan's reservation, an unmovable/stale/unknown claim, soft matter, a
        // too-short translation or an exhausted run prove nothing.
        // A direction that cannot clear the support plane even at the law's
        // full eight-cell reach (11 at the cap) cannot separate this contact;
        // it neither proves nor disproves support, so at least one direction
        // must still end at strict physical support.
        bool strict=false,supported=true;
        for(std::size_t d=0;d<directions.size();++d) {
            if(directions[d].first*hit.normal.x+directions[d].second*hit.normal.y<=minimum_alignment) continue;
            const auto why=trace.chain_direction_reason[d];
            const bool proof=why==1||why==2||why==3||why==4||why==8||why==12;
            strict=strict||proof;
            supported=supported && (proof || (why==11 && maximum_translation==8));
        }
        trace.chain_support_proven=strict&&supported;
        if(trace.chain_support_proven) {
            arrest_candidate_={true,owner.compact_slot,owner.after.shard,hit.normal.x,hit.normal.y,
                static_cast<double>(initial.x)+.5,static_cast<double>(initial.y)+.5,initial.x,initial.y,{}};
            for(std::size_t d=0;d<directions.size();++d) {
                const auto why=trace.chain_direction_reason[d];
                if(why==1||why==2||why==3||why==4||why==8||why==12)arrest_candidate_.supports[d]=proofs[d];
            }
        }
    }
    if(!selected_count) return refuse(Outcome::DestinationUnavailable,"contact_chain_destination_unavailable");
    const contact::Vec chain_axis{selected_dx?double(selected_dx>0?1:-1):0,
        selected_dy?double(selected_dy>0?1:-1):0};
    if(selected_count>protected_motion_relocations_.capacity()-protected_motion_relocations_.size() ||
        selected_count>relocations_.capacity()-relocations_.size())
        return refuse(Outcome::Capacity,"contact_chain_inventory_capacity");
    std::size_t response_index=0;
    while(response_index<protected_motion_response_count_ &&
        (protected_motion_responses_[response_index].compact_slot!=owner.compact_slot ||
         (owner.compact_slot==UINT32_MAX && protected_motion_responses_[response_index].before.shard!=owner.after.shard)))
        ++response_index;
    if(response_index==protected_motion_responses_.size()) return refuse(Outcome::Capacity,"contact_response_capacity");
    const auto before=response_index<protected_motion_response_count_ ? protected_motion_responses_[response_index].after : owner.after;
    MassProperties mass{static_cast<double>(static_cast<float>(analytic.mass)),
        static_cast<double>(static_cast<float>(analytic.com_x)),static_cast<double>(static_cast<float>(analytic.com_y)),
        static_cast<double>(static_cast<float>(analytic.inertia))};
    const auto com=contact::to_world(contact::frame(contact_pose(owner.after)),{mass.com_x,mass.com_y});
    const contact::Vec center{static_cast<double>(initial.x)+.5,static_cast<double>(initial.y)+.5};
    std::array<contact::Vec,maximum_chain> velocities{};
    for(std::size_t i=0;i<selected_count;++i) {
        const auto& claim=protected_motion_claims_[selected[i]];
        velocities[i]={claim.velocity_qx*(60.0/256.0),
            (15*claim.velocity_qy+claim.velocity_residual)*(1.0/64.0)};
    }
    const auto response=native_contact::chain_response_axes(mass,{before.vx,before.vy,before.angular_velocity},com,center,
        hit.normal,chain_axis,std::span(velocities.data(),selected_count));
    if(!response.valid) return refuse(Outcome::Unsupported,"contact_unilateral_chain_response_invalid");
    const auto quantized=native_contact::quantize_chain_response(mass,
        {before.vx,before.vy,before.angular_velocity},com,center,hit.normal,chain_axis,
        std::span(velocities.data(),selected_count),std::span(response.native_velocities.data(),selected_count),contact_arrest_enabled_,
        chain_split_rounding_ ? std::span<const double>(response.impulses.data(),selected_count) : std::span<const double>{});
    if(quantized.outcome==native_contact::QuantizationOutcome::Accepted&&quantized.selected_candidate==6)++metrics_.chain_split_roundings;
    using Quantization=native_contact::QuantizationOutcome;
    switch(quantized.outcome) {
        case Quantization::Accepted:break;
        case Quantization::Capacity:return refuse(Outcome::Unsupported,"contact_velocity_capacity");
        // A push that exists but cannot be represented on the velocity lattice
        // is not evidence of support; it stays an explicit refusal.
        case Quantization::ChainTension:return refuse(Outcome::Unsupported,"contact_quantization_requires_tension");
        case Quantization::BodyTension:return refuse(Outcome::Unsupported,"contact_quantization_requires_tensile_body_impulse");
        case Quantization::Energy:return refuse(Outcome::Unsupported,"contact_quantization_adds_energy");
        default:return refuse(Outcome::Unsupported,"contact_quantization_invalid");
    }
    const auto& next_velocities=quantized.encoded;
    const auto impulse_x=quantized.impulse.x,impulse_y=quantized.impulse.y,torque=quantized.torque;
    double projection_angular_change=0;
    for(std::size_t i=0;i<selected_count;++i)
        projection_angular_change+=selected_dx*quantized.velocities[i].y-selected_dy*quantized.velocities[i].x;
    auto after=before;
    after.vx=quantized.rigid.x;after.vy=quantized.rigid.y;
    after.angular_velocity=quantized.rigid.angular;after.sleeping=false;
    const auto& energy=quantized.energy;
    const bool first_response=response_index==protected_motion_response_count_;
    const double repeated_body_energy=first_response ? 0 :
        .5*mass.mass*(before.vx*before.vx+before.vy*before.vy)+.5*mass.inertia*before.angular_velocity*before.angular_velocity;
    auto& accumulated=protected_motion_responses_[response_index];
    if(first_response) {
        accumulated={};accumulated.before=owner.after;accumulated.mass=mass.mass;accumulated.inertia=mass.inertia;
        accumulated.compact_slot=owner.compact_slot;accumulated.compact_before=owner.compact;
        ++protected_motion_response_count_;
    }
    accumulated.after=after;
    if(owner.compact_slot!=UINT32_MAX) {
        accumulated.compact_after=owner.compact;accumulated.compact_after.vx=after.vx;
        accumulated.compact_after.vy=after.vy;accumulated.compact_after.angular_velocity=after.angular_velocity;
        accumulated.compact_after.sleeping=after.sleeping;
    }
    accumulated.impulse_x+=impulse_x;accumulated.impulse_y+=impulse_y;
    accumulated.angular_impulse+=torque;accumulated.energy_before+=energy.before-repeated_body_energy;
    accumulated.energy_after+=energy.after-repeated_body_energy;accumulated.quantization_error=std::max(accumulated.quantization_error,quantized.maximum_error);
    accumulated.backend_rounding_energy_bound+=energy.backend_rounding_bound;
    accumulated.numerical_energy_bound+=energy.numerical_bound;
    accumulated.projection_angular_change+=projection_angular_change;
    accumulated.solver_constraints+=response.active_constraints;accumulated.solver_additions+=response.additions;
    accumulated.quantization_candidates+=quantized.candidates;
    accumulated.quantization_fallbacks+=quantized.selected_candidate!=0;
    accumulated.solver_residual=std::max(accumulated.solver_residual,response.maximum_constraint_residual);
    accumulated.solver_residual_bound=std::max(accumulated.solver_residual_bound,response.constraint_roundoff_bound);
    // Tail-first moves make every destination genuinely Empty at its commit.
    for(std::size_t cursor=selected_count;cursor>0;--cursor) {
        const auto i=cursor-1;const auto& claim=protected_motion_claims_[selected[i]];
        const auto tx=claim.x+selected_dx,ty=claim.y+selected_dy;
        const auto index=static_cast<std::size_t>(ty-wb.y)*wb.width+static_cast<std::size_t>(tx-wb.x);
        if(!reserved_destinations_[index]) {
            if(reserved_destination_indices_.size()<reserved_destination_indices_.capacity())
                reserved_destination_indices_.push_back(static_cast<std::uint32_t>(index));
            else reserved_destinations_dense_=true;
            reserved_destinations_[index]=1;
        }
        const auto contact_index=static_cast<std::uint32_t>(protected_motion_relocations_.size());
        const auto [qx,qy,residual]=next_velocities[i];
        protected_motion_relocations_.push_back({claim,tx,ty,qx,qy,residual,{},owner.after.shard,hit.normal.x,hit.normal.y,
            hit.fraction,hit.fraction_lower,qx*(60.0/256.0)-velocities[i].x,(15*qy+residual)*(1.0/64.0)-velocities[i].y,owner.compact_slot});
        relocations_.push_back({claim.x,claim.y,tx,ty,claim.payload,contact_index});
        planned_claims[selected[i]]=true;
    }
    return Outcome::Accepted;
}

// No World write is permitted between planning the first destination
// and admitting the last. Keep only chunk addresses inside that call.
// Bounds checks cover non-default chunk sizes and negative coordinates.
auto Coordinator::material_reader() const {
    return [this,blocks=std::array<World::MaterialBlock,16>{}](std::int64_t x,std::int64_t y) mutable {
        auto& block=blocks[static_cast<std::size_t>(((x>>7)&3) | (((y>>7)&3)<<2))];
        if (static_cast<std::uint64_t>(x)-static_cast<std::uint64_t>(block.x)>=block.side ||
            static_cast<std::uint64_t>(y)-static_cast<std::uint64_t>(block.y)>=block.side)
            block=world_->stored_block(x,y);
        if (!block.cells) return Material::Empty;
        const auto index=static_cast<std::size_t>(y-block.y)*block.side+static_cast<std::size_t>(x-block.x);
        return block.cells[index].material_value();
    };
}

Outcome Coordinator::reconcile_overlap(bool capture_contact) {
    ScopedTime timing{metrics_.relocation_ns};
    const auto wb=config_.world_bounds;
    World::TransientCompositionReceipt composed;
    const auto maximum_radius=attached_ ? kAttachedRelocationRadius : kStandaloneRelocationRadius;
    // Read once, before this plan replaces the composition it is judged by. A
    // changed actor roster has already swapped immutable_occupancy_, so only a
    // motion call may keep the whole plan; either may keep unmoved bodies.
    const bool world_unchanged=accepted_plan_current();
    if (capture_contact && world_unchanged && !immutable_fresh_ && !motion_contacts_.applying && proposed_rasters_==accepted_rasters_) {
        relocations_.clear();protected_motion_relocations_.clear();
        protected_contact_sweeps_.clear();protected_motion_response_count_=0;
        vacated_destinations_.clear();
        ++metrics_.plan_reuses;
        return Outcome::Accepted;
    }
    std::uint32_t probes=0;
    std::uint32_t pooled_relocations=0;
    std::size_t vacancy_cursor=0;
    bool vacancies_built=false;
    vacated_destinations_.clear();
    const auto reject=[&](Outcome outcome,const char* stage,const char* predicate,
            std::size_t at,bool precommit) {
        auto& d=motion_diagnostic_;
        d.valid=true;d.stage=stage;d.predicate=predicate;d.precommit_refusal=precommit;
        d.source_x=wb.x+static_cast<std::int64_t>(at%wb.width);
        d.source_y=wb.y+static_cast<std::int64_t>(at/wb.width);
        d.relocation_probes=probes;d.planned_relocations=static_cast<std::uint32_t>(relocations_.size());
        const auto slot=at<proposed_mask_.size() ? proposed_mask_[at] : 0U;
        if (slot && slot<=bodies_.size()) {
            const auto& b=bodies_[slot-1];
            d.shard=b.shard;d.before=b.previous_pose;d.attempted=b.pose;
            if (const auto* shard=registry_.find(b.shard)) {
                const auto domain=contact::motion_domain(*shard);
                const auto envelope=motion_envelope(domain);
                const auto sweep=contact::plan_sweep(contact_pose(b.previous_pose),contact_pose(b.pose),domain,envelope);
                d.translation=sweep.translation;d.rotation=sweep.rotation;d.corner_travel=sweep.corner_motion;
                d.translation_limit=envelope.max_translation;d.rotation_limit=envelope.max_rotation;
                d.corner_limit=envelope.max_corner_motion;d.requested_samples=sweep.samples;
                d.available_samples=envelope.max_samples;
            }
        }
        return outcome;
    };
    const auto clear_marks=[&](auto& marks,auto& touched,bool& dense) {
        if (!attached_ || dense) {
            std::fill(marks.begin(),marks.end(),0);
            metrics_.overlap_scratch_cleared_cells+=marks.size();
            if (attached_) ++metrics_.overlap_scratch_dense_fallbacks;
        } else {
            for (const auto at:touched) marks[at]=0;
            metrics_.overlap_scratch_cleared_cells+=touched.size();
        }
        touched.clear();dense=false;
    };
    const auto mark=[&](auto& marks,auto& touched,bool& dense,std::size_t at) {
        if (marks[at]) return;
        // Register before writing, so even an early refused plan cannot leave
        // an unrecorded mark. Capacity fallback changes reset cost only.
        if (attached_ && !dense) {
            if (touched.size()<touched.capacity()) touched.push_back(static_cast<std::uint32_t>(at));
            else dense=true;
        }
        marks[at]=1;
    };
    clear_marks(reserved_destinations_,reserved_destination_indices_,reserved_destinations_dense_);
    clear_marks(ingress_exclusion_,ingress_exclusion_indices_,ingress_exclusion_dense_);
    relocations_.clear();relief_sources_.clear();grain_sources_.clear();vented_.clear();++room_plan_;
    protected_motion_relocations_.clear();
    // Claims have distinct serials and keep their validated coordinate order
    // throughout planning. Only the sweep list rotates on a retry. Use claim
    // indices for membership without changing the ordered receipt stream.
    std::bitset<kProtectedMotionClaimCapacity> planned_claims;
    protected_contact_sweeps_.clear();
    protected_motion_response_count_=0;
    // Mechanical displacement is not a lodging authority. Never move World
    // material into a pocket's capture column: doing so could manufacture an
    // "already inside" witness after an otherwise correctly refused entry.
    // This is one shared bounded Lab field, including temporarily full ports.
    for (const auto& b:bodies_) {
        const auto* shard=registry_.find(b.shard);
        if (!shard || !shard->owns_inventory() || !b.has_body) continue;
        const auto bounds=shard->bounds();const auto frame=contact::frame(contact_pose(b.pose));
        for (const auto& opening:facts(*shard,static_cast<std::size_t>(&b-bodies_.data())).openings) {
            const auto origin=contact::to_world(frame,{static_cast<double>(opening.min_x),0});
            const auto port_frame=contact::frame({origin.x,origin.y,b.pose.rotation});
            const auto candidates=contact::grid_candidates(contact::transformed_bounds(port_frame,
                static_cast<std::uint16_t>(opening.max_x-opening.min_x),static_cast<std::uint16_t>(opening.row+1)));
            for (auto y=candidates.min_y;y<=candidates.max_y;++y) for (auto x=candidates.min_x;x<=candidates.max_x;++x) {
                if (!resident(x,y)) continue;
                const auto local=contact::to_local(frame,{static_cast<double>(x)+.5,static_cast<double>(y)+.5});
                if (local.x>=opening.min_x && local.x<opening.max_x && local.y>=0 && local.y<opening.row+1.0)
                    mark(ingress_exclusion_,ingress_exclusion_indices_,ingress_exclusion_dense_,
                        static_cast<std::size_t>(y-wb.y)*wb.width+static_cast<std::size_t>(x-wb.x));
            }
        }
    }
    std::array<ProtectedContactOwner,OwnerReadback::kBodySlots+kMicrofragmentSlots> contact_owners{};
    std::size_t contact_owner_count=0;
    const auto add_contact_owner=[&](PoseSample before,PoseSample after,const MassProperties& mass,
            std::span<const Rect> shapes,std::uint32_t compact_slot=UINT32_MAX,
            MicrofragmentObservation compact=MicrofragmentObservation{}) {
        if(contact_owner_count==contact_owners.size() || shapes.empty()) return false;
        auto& owner=contact_owners[contact_owner_count++];
        owner.before=capture_contact?before:after;owner.after=after;owner.shapes=shapes;
        // The selected backend installs correctly rounded binary32 material
        // properties; its COM is the physical centre of the interpolated sweep.
        owner.mass={static_cast<float>(mass.mass),static_cast<float>(mass.com_x),
            static_cast<float>(mass.com_y),static_cast<float>(mass.inertia)};
        owner.compact_slot=compact_slot;owner.compact=compact;
        for(const auto rect:shapes) {
            const auto dx=std::max(std::abs(double(rect.x)-owner.mass.com_x),std::abs(double(rect.x+rect.width)-owner.mass.com_x));
            const auto dy=std::max(std::abs(double(rect.y)-owner.mass.com_y),std::abs(double(rect.y+rect.height)-owner.mass.com_y));
            owner.radius=std::max(owner.radius,contact::magnitude(dx,dy));
        }
        const auto first=contact::to_world(contact::frame(contact_pose(owner.before)),{owner.mass.com_x,owner.mass.com_y});
        const auto last=contact::to_world(contact::frame(contact_pose(after)),{owner.mass.com_x,owner.mass.com_y});
        owner.corner_motion=contact::magnitude(last.x-first.x,last.y-first.y)+owner.radius*std::abs(after.rotation-owner.before.rotation);
        owner.first_com_x=first.x;owner.first_com_y=first.y;owner.last_com_x=last.x;owner.last_com_y=last.y;
        const auto radius=owner.radius+contact::magnitude(.5,.5);
        owner.min_x=std::min(first.x,last.x)-radius;owner.max_x=std::max(first.x,last.x)+radius;
        owner.min_y=std::min(first.y,last.y)-radius;owner.max_y=std::max(first.y,last.y)+radius;
        return std::isfinite(owner.radius)&&std::isfinite(owner.corner_motion);
    };
    if(rubble_transit_) {
        rubble_transit_staged_.clear();rubble_transit_admitted_.reset();
        rubble_transit_claim_drop_.assign(protected_motion_claims_.size(),0.0);
        rubble_transit_staged_guard_=rubble_transit_staged_hits_=0;++rubble_transit_stage_nonce_;
        rubble_transit_staged_pose_serial_=rubble_transit_pose_serial_;
    }
    if(!protected_motion_claims_.empty()) {
        for(const auto& physical:bodies_) if(physical.has_body) {
            const auto* shard=registry_.find(physical.shard);
            if(!shard || !add_contact_owner(physical.previous_pose,physical.pose,shard->geometry().mass,shard->geometry().shapes))
                return reject(Outcome::Stale,"protected_motion_claim","contact_owner_geometry",0,true);
        }
        const auto as_pose=[](const MicrofragmentObservation& observation) {
            PoseSample pose{};pose.x=observation.x;pose.y=observation.y;pose.rotation=observation.rotation;
            pose.vx=observation.vx;pose.vy=observation.vy;pose.angular_velocity=observation.angular_velocity;
            pose.sleeping=observation.sleeping;pose.pose_serial=observation.pose_serial;
            pose.geometry_revision=observation.geometry_revision;return pose;
        };
        for(std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) {
            const auto& micro=registry_.microfragments_[slot];if(!micro.active)continue;
            const auto& before=micro_cohort_dispatch_?micro_contact_origins_[slot]:micro.observation;
            if(!add_contact_owner(as_pose(before),as_pose(micro.observation),micro.capture.mass,
                std::span(micro.installed.shapes.data(),micro.installed.shape_count),slot,micro.observation))
                return reject(Outcome::Stale,"protected_motion_claim","contact_compact_geometry",0,true);
        }
        // Every live carrier participates in the swept broad phase, including
        // contacts whose endpoint masks no longer overlap. Inspect once using
        // the same probe budget, then plan the earliest physical contacts first.
        // Row order can otherwise move a later carrier into the earlier contact's
        // required chain path (issue983, tower84/335, serial2 before serial9).
        // The cache is derived only from this immutable completed pose cohort;
        // it has the existing4096 claim ceiling and owns no material or time.
        const auto owners=std::span(contact_owners.data(),contact_owner_count);
        stage_rubble_transit(owners);
        for(std::size_t index=0;index<protected_motion_claims_.size();++index) {
            ProtectedContactSweep sweep;
            const auto result=inspect_protected_contact(index,probes,owners,sweep);
            if(result!=Outcome::Accepted)return result;
            if(sweep.owner_index==UINT32_MAX)continue;
            if(protected_contact_sweeps_.size()==protected_contact_sweeps_.capacity())
                return reject(Outcome::Capacity,"protected_motion_claim","contact_sweep_cache_capacity",0,true);
            protected_contact_sweeps_.push_back(sweep);
        }
        std::sort(protected_contact_sweeps_.begin(),protected_contact_sweeps_.end(),
            [](const auto& a,const auto& b) {
                return a.fraction<b.fraction||(a.fraction==b.fraction&&a.claim_index<b.claim_index);
            });
        // A later contact may find its only admissible chain direction closed
        // solely by a reservation of an earlier-planned chain. Replan the
        // complete cohort once with that contact first; every plan is still
        // built from scratch by the unchanged admissibility rules, so a
        // reorder can never admit a chain the original order would refuse
        // for any other reason. Bounded: kContactReorderLimit full replans.
        std::uint32_t reorders=0;
        for(bool restart=true;restart;) {
            restart=false;
            for(std::size_t at=0;at<protected_contact_sweeps_.size();++at) {
                const auto& sweep=protected_contact_sweeps_[at];
                if(planned_claims[sweep.claim_index])continue;
                const auto result=plan_protected_contact(sweep,probes,owners,planned_claims);
                if(result==Outcome::Accepted)continue;
                const auto& d=motion_diagnostic_;
                const bool reservation_blocked=contact_arrest_enabled_ && at>0 && reorders<kContactReorderLimit &&
                    std::string_view(d.predicate)=="contact_chain_destination_unavailable" &&
                    std::find(d.chain_direction_reason.begin(),d.chain_direction_reason.end(),std::uint8_t{5})!=d.chain_direction_reason.end();
                if(!reservation_blocked)return result;
                std::rotate(protected_contact_sweeps_.begin(),protected_contact_sweeps_.begin()+static_cast<std::ptrdiff_t>(at),
                    protected_contact_sweeps_.begin()+static_cast<std::ptrdiff_t>(at)+1);
                clear_marks(reserved_destinations_,reserved_destination_indices_,reserved_destinations_dense_);
                relocations_.clear();protected_motion_relocations_.clear();protected_motion_response_count_=0;
                planned_claims.reset();
                ++reorders;++metrics_.protected_contact_reorders;
                motion_diagnostic_.valid=false;motion_diagnostic_.stage="none";motion_diagnostic_.predicate="none";
                motion_diagnostic_.precommit_refusal=false;motion_diagnostic_.chain_reorders=reorders;
                restart=true;break;
            }
        }
        // A continuous flat face arriving at a row at precisely one time
        // should not kick one end harder solely because x sorts first.
        // Try a uniform compressive pressure only on centred straight hits.
        // The ordinary chain pass already proved every move and capacity.
        if(capture_contact && rubble_coupling_mode_ && !rubble_transit_ && p1_seat_trial() &&
           !contact_arrest_count_ && protected_motion_response_count_==1) {
            const auto seat=[&]() {
                auto& r=protected_motion_responses_[0];
                auto& moves=protected_motion_relocations_;
                const auto n=moves.size();
                if(n<4 || n>16 || n!=protected_contact_sweeps_.size() || r.compact_slot!=UINT32_MAX ||
                   r.before.rotation!=0 || r.before.angular_velocity!=0 || r.before.vx!=0 ||
                   r.before.vy<=0 || r.mass<=0 || r.mass<n)return;
                const auto* physical=body(r.before.shard);
                if(!physical || physical->previous_pose.rotation!=0 ||
                   physical->previous_pose.x!=r.before.x || physical->previous_pose.y>=r.before.y)return;
                const auto* shard=registry_.find(r.before.shard);
                if(!shard || shard->geometry().shapes.size()!=1 ||
                   shard->geometry().shapes.front().width<n ||
                   r.before.x+shard->geometry().mass.com_x!=moves[0].claim.x+n*.5)return;
                double fastest=0,slowest=480;
                std::array<contact::Vec,16> initial{},final{};
                for(std::size_t i=0;i<n;++i) {
                    const auto& m=moves[i];
                    const auto& g=m.claim;
                    if(m.owner!=r.before.shard || m.normal_x!=0 || m.normal_y!=1 ||
                       m.contact_fraction!=moves[0].contact_fraction || g.y!=moves[0].claim.y ||
                       g.x!=moves[0].claim.x+static_cast<std::int64_t>(i) ||
                       m.to_y!=g.y+1 || m.to_x!=g.x || g.velocity_qx!=0 ||
                       g.payload.material!=moves[0].claim.payload.material ||
                       !MaterialRules::is_hard_surface(g.payload.material))return;
                    const double v=(15*g.velocity_qy+g.velocity_residual)/64.;
                    if(v<0 || v>=r.before.vy)return;
                    initial[i].y=v;slowest=std::min(slowest,v);fastest=std::max(fastest,v);
                }
                // Bound the spread to 1/16 of the closing speed. The least
                // common impulse that leaves no carrier closing is rounded
                // upward in the lane's signed 1/64 cell/s representation.
                if(16*(fastest-slowest)>r.before.vy-fastest)return;
                const auto ideal=(r.before.vy-slowest)/(1+n/r.mass);
                if(ideal>480)return;
                const double j=std::ceil(ideal*64)/64;
                const double vy=r.before.vy-n*j/r.mass;
                const auto out=static_cast<float>(vy);
                if(out<0 || out>slowest+j || fastest+j>480)return;
                for(std::size_t i=0;i<n;++i)final[i].y=initial[i].y+j;
                const auto e=native_contact::energy_check({r.mass,0,0,r.inertia},
                    {0,r.before.vy,0},{0,vy,0},{0,out,0},
                    std::span(initial.data(),n),std::span(final.data(),n));
                if(!e.admissible || e.after>e.before)return;
                for(std::size_t i=0;i<n;++i) {
                    auto& m=moves[i];
                    const auto vy64=static_cast<int>(final[i].y*64);
                    m.velocity_qy=(vy64+7)/15;
                    m.velocity_residual=static_cast<std::int8_t>(vy64-15*m.velocity_qy);
                    m.impulse_y=j;
                }
                // The equal increments act at opposite lever arms. Keep
                // the incoming angular velocity exactly. No pair credit.
                r.after.angular_velocity=r.before.angular_velocity;r.after.vy=out;
                r.impulse_y=n*j;r.angular_impulse=0;
                r.energy_before=e.before;r.energy_after=e.after;
                r.quantization_error=j-ideal;
                r.backend_rounding_energy_bound=e.backend_rounding_bound;
                r.numerical_energy_bound=e.numerical_bound;
            };
            seat();
        }
        // Optional unload dilation. One bilateral, horizontal packing step per
        // eighth of a cell of newly opened space. No change in height, velocity
        // or rigid impulse. This discrete material rule changes the arms
        // of carried momentum and gives no angular credit to either plate.
        // Use only a narrow, nearly flat, single-material bridge. No work on
        // ordinary contact chains or competing plans. Validate both exits before
        // reserving either, then use the existing witnessed tail-first commit.
        if(capture_contact && attached_ && rubble_coupling_mode_ && !rubble_transit_ &&
           p1_dilation_trial() && relocations_.empty() && protected_contact_sweeps_.empty() &&
           owners.size()<=8 && protected_motion_claims_.size()<=128) {
            const auto flat=[](const ProtectedContactOwner& o) {
                return o.compact_slot==UINT32_MAX && o.shapes.size()==1 &&
                    std::max(std::abs(o.before.rotation),std::abs(o.after.rotation))<=.01 &&
                    std::abs(o.last_com_x-o.first_com_x)<.01;
            };
            const auto reach=[](const ProtectedContactOwner& o) {
                const double angle=std::max(std::abs(o.before.rotation),std::abs(o.after.rotation));
                const auto r=o.shapes.front();
                return .5*(r.height+angle*r.width);
            };
            const auto split=[&](const ProtectedContactOwner& top,const ProtectedContactOwner& base) {
                const auto width=top.shapes.front().width;
                if(width<4 || width>12 || width%2 || base.shapes.front().width<width ||
                   base.last_com_y-base.first_com_y<=top.last_com_y-top.first_com_y ||
                   std::abs(top.last_com_x-base.last_com_x)>.125 ||
                   base.after.vy<=top.after.vy || base.last_com_y<=base.first_com_y)return false;
                const auto cx=static_cast<std::int64_t>(std::llround(top.last_com_x));
                if(std::abs(top.last_com_x-cx)>.125)return false;
                const auto y=static_cast<std::int64_t>(std::ceil(std::max(top.first_com_y,top.last_com_y)+reach(top)));
                if(y-top.last_com_y-reach(top)>.125)return false;
                const auto old_space=base.first_com_y-reach(base)-y-1.;
                const auto space=base.last_com_y-reach(base)-y-1.;
                if(old_space<0 || space>=1 || std::floor(space*8)<=std::floor(old_space*8))return false;
                // The conservative face bounds cover both bodies throughout
                // the swept interval, including rotation between endpoints.
                const auto half=static_cast<int>(width/2);
                const auto first=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                    std::pair{y,cx-width},[](const auto& g,const auto& p){return std::pair{g.y,g.x}<p;});
                const auto end=protected_motion_claims_.end();
                if(end-first<width || first->y!=y)return false;
                const auto opening=cx-half-first->x;
                if(opening<0 || opening>=half)return false;
                // When the last pair departs, leave the corner cells free
                // as well. A rotating face can graze both of these cells.
                // Sweep and reserve the entire run, including both exits.
                if(std::none_of(contact_arrests_.begin(),contact_arrests_.begin()+contact_arrest_count_,
                    [&](const auto& a){return a.compact_slot==UINT32_MAX && a.shard==top.after.shard &&
                        a.source_y==y && a.source_x>=first->x && a.source_x<2*cx-first->x &&
                        (a.source_x<cx-opening || a.source_x>=cx+opening);}))return false;
                const int stride=opening+1==half?2:1;
                const auto left=first->x-stride,right=2*cx-1-left;
                if(!resident(left,y) || !resident(right,y) ||
                   protected_motion_relocations_.capacity()<width || relocations_.capacity()<width ||
                   std::uint64_t(probes)+2*width+4>config_.relocation_probe_budget)return false;
                for(const auto& o:owners) if(&o!=&top && &o!=&base &&
                    o.min_y<y+1 && o.max_y>y && o.min_x<right+1 && o.max_x>left)return false;
                const auto cells=effective_immutable_occupancy();
                const auto cell=std::lower_bound(cells.begin(),cells.end(),std::pair{y,left},
                    [](const auto& a,const auto& p){return std::pair{a.y,a.x}<p;});
                if(cell!=cells.end() && cell->y==y && cell->x<=right)return false;
                const auto at=[&](std::int64_t x){return static_cast<std::size_t>(y-wb.y)*wb.width+
                    static_cast<std::size_t>(x-wb.x);};
                for(auto x=left;x<=right;++x) {
                    ++probes;++metrics_.relocation_probes;
                    if(proposed_mask_[at(x)] || ingress_exclusion_[at(x)] || reserved_destinations_[at(x)] ||
                       world_->transient_obstacle_at(x,y))return false;
                    const auto i=x<cx?x-left-stride:width-1-(right-stride-x);
                    if(x<left+stride || x>right-stride || (x>=cx-opening && x<cx+opening)) {
                        if(world_->stored_material(x,y)!=Material::Empty)return false;
                        continue;
                    }
                    const auto& g=first[i];
                    if(g.y!=y || g.x!=x || !g.serial || !g.relocatable || g.velocity_qx ||
                       g.velocity_qy<0 || g.payload.material!=first->payload.material ||
                       !MaterialRules::is_hard_surface(g.payload.material) || !g.witness.available() ||
                       g.witness!=world_->stored_mutation_witness(x,y) || inspect_world(x,y)!=g.payload)
                        return false;
                }
                const auto stage=[&](const ProtectedMotionClaim& g,int dx) {
                    const auto tx=g.x+dx;
                    mark(reserved_destinations_,reserved_destination_indices_,reserved_destinations_dense_,at(tx));
                    const auto index=static_cast<std::uint32_t>(protected_motion_relocations_.size());
                    protected_motion_relocations_.push_back({g,tx,y,g.velocity_qx,g.velocity_qy,g.velocity_residual,
                        {},top.after.shard,0.,0.,0.,0.,0.,0.,UINT32_MAX});
                    relocations_.push_back({g.x,y,tx,y,g.payload,index});
                };
                for(int i=0;i<half;++i) {stage(first[i],-stride);stage(first[width-1-i],stride);}
                return true;
            };
            for(const auto& top:owners) if(flat(top) && relocations_.empty())
                for(const auto& base:owners) if(&base!=&top && flat(base) && split(top,base))break;
        }
    }
    // Reserve every destination before moving the first World inventory cell.
    // Static terrain is Rapier's responsibility; movable material is displaced
    // by its canonical World move, preserving all World-owned solver sidecars.
    const auto mask_entries=attached_ ? proposed_indices_.size() : proposed_mask_.size();
    const bool materials_read=attached_;
    // Most of what a piece covers is empty or native hard ground, and neither needs a
    // plan. The workers read it all; the owner then visits only loose material and claims.
    static const auto kLoose=[] {
        std::array<std::uint8_t,kMaterialCapacity> table{};
        for (std::size_t m=1;m<kMaterialDefinitions.size();++m) table[m]=MaterialRules::is_hard_surface(static_cast<Material>(m)) ? 2U : 1U;
        return table;
    }();
    if (materials_read) {
        ScopedTime scan_time{metrics_.material_scan_ns};
        entry_material_.resize(proposed_indices_.size());index_scratch_.resize(proposed_indices_.size());
        auto scan=[&](std::size_t job) noexcept {
            auto& band=bands_[job];
            const auto cells=std::span<const std::uint32_t>(proposed_indices_).subspan(band.first,band.count);
            std::size_t read=0,skipped=0;
            world_->read_materials(cells,{wb.x,wb.y,wb.width,wb.height},entry_material_.data()+band.first,&read,&skipped);
            band.read=read;band.skipped=skipped;
            std::size_t loose=0,hard=0; // Not in the band: the workers' bands share cache lines.
            const auto* seen=entry_material_.data();auto* out=index_scratch_.data()+band.first;
            for (std::size_t i=band.first,end=i+band.count;i<end;++i) {
                const auto kind=kLoose[seen[i]];
                out[loose]=static_cast<std::uint32_t>(i);
                loose+=kind==1U;hard+=kind==2U;
            }
            band.loose=loose;band.hard=hard;
        };
        share(band_count_,scan);
        std::size_t loose=0;
        for (std::size_t job=0;job<band_count_;++job) {
            const auto& band=bands_[job];
            metrics_.mask_blocks_read+=band.read;metrics_.mask_blocks_skipped+=band.skipped;
            std::copy_n(index_scratch_.begin()+static_cast<std::ptrdiff_t>(band.first),band.loose,index_scratch_.begin()+static_cast<std::ptrdiff_t>(loose));
            loose+=band.loose;
        }
        index_scratch_.resize(loose);
        for (const auto& claim:protected_motion_claims_) {
            const auto at=static_cast<std::size_t>(claim.y-wb.y)*wb.width+static_cast<std::size_t>(claim.x-wb.x);
            if (at>=proposed_mask_.size() || !proposed_mask_[at]) continue;
            index_scratch_.push_back(static_cast<std::uint32_t>(std::lower_bound(proposed_indices_.begin(),proposed_indices_.end(),at)-proposed_indices_.begin()));
        }
        if (index_scratch_.size()!=loose) {
            std::sort(index_scratch_.begin(),index_scratch_.end());
            index_scratch_.erase(std::unique(index_scratch_.begin(),index_scratch_.end()),index_scratch_.end());
        }
    }
    // With sides kept, a first pass places what it can beside the wall that moved
    // it. Only what found no room on its own side then goes wherever there is some.
    bool everywhere=false;
    crowded_.clear();
    // Carriers in a row usually belong to the same wall. Its rigid frames are
    // constant until this whole preflight has been admitted or refused.
    std::size_t frame_owner=SIZE_MAX;
    contact::Frame here{},before{};
    auto stored=material_reader();
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_ROOM)
    const bool plain=plain_room_search_;
#else
    constexpr bool plain=false;
#endif
    const auto displace=[&]() -> Outcome {
    ScopedTime destination_time{metrics_.destination_ns};
    const auto entries=everywhere ? crowded_.size() : materials_read ? index_scratch_.size() : mask_entries;
    for (std::size_t entry=0;entry<entries;++entry) {
        const auto at=everywhere ? static_cast<std::size_t>(crowded_[entry]) : attached_ ? static_cast<std::size_t>(proposed_indices_[index_scratch_[entry]]) : entry;
        if (!proposed_mask_[at]) continue;
        // This body covered this carrier in the accepted plan, which left no
        // loose material here, and no stored cell has changed since.
        const auto owner=static_cast<std::size_t>(proposed_mask_[at]-1U);
        if (world_unchanged && owner<accepted_rasters_.size() && accepted_rasters_[owner]!=0 &&
            accepted_rasters_[owner]==proposed_rasters_[owner]) continue;
        const auto x=wb.x+static_cast<std::int64_t>(at%wb.width),y=wb.y+static_cast<std::int64_t>(at/wb.width);
        const auto claim=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
            std::pair{y,x},[](const ProtectedMotionClaim& a,const auto& key) {
                return std::pair{a.y,a.x}<key;
            });
        if (claim!=protected_motion_claims_.end() && claim->x==x && claim->y==y) {
            const bool planned=planned_claims[static_cast<std::size_t>(claim-protected_motion_claims_.begin())];
            // Every protected carrier was inspected above against this exact
            // cohort. A remaining masked claim cannot acquire a second sweep or
            // a storage-only relocation after the physical plan was ordered.
            if(!planned && !rubble_transit_admitted_[static_cast<std::size_t>(claim-protected_motion_claims_.begin())])
                return reject(Outcome::DestinationUnavailable,"protected_motion_claim",
                "protected_claim_without_physical_contact",at,true);
            continue;
        }
        // Most occupied raster cells are empty native space or retained hard
        // terrain. Neither requires a relocation payload; read state and
        // temperature only for an actual movable native carrier.
        const auto material=materials_read && !everywhere
            ? static_cast<Material>(entry_material_[index_scratch_[entry]]) : stored(x,y);
        if (material==Material::Empty || MaterialRules::is_hard_surface(material)) continue;
        // A search that has cost all it may ends there. Where cells may be lost for want of
        // room, the rest are; anywhere else the whole motion is refused.
        const bool may_lose=vent_ && attached_ && vented_.size()<vented_.capacity();
        if (relocations_.size()==relocations_.capacity())
            return reject(Outcome::Capacity,"displacement_plan","relocation_inventory_capacity",at,true);
        bool found=false;
        const auto take=[&](std::int64_t tx,std::int64_t ty,std::size_t dest) {
            reserve_destination(static_cast<std::uint32_t>(dest));relocations_.push_back({x,y,tx,ty,inspect_world(x,y)});found=true;
        };
        if (keep_sides_ && attached_ && !everywhere) {
            // Loose material goes with the face that reached it: to where the body's
            // own motion would have carried the cell. That is on the side of the wall
            // it was on, however far the wall has moved in one step.
            const auto& b=bodies_[static_cast<std::size_t>(proposed_mask_[at])-1U];
            const auto* shard=registry_.find(b.shard);
            if (frame_owner!=owner) {
                frame_owner=owner;here=contact::frame(contact_pose(b.pose));before=contact::frame(contact_pose(b.previous_pose));
            }
            const auto own=contact::to_local(before,{static_cast<double>(x)+.5,static_cast<double>(y)+.5});
            const auto carried=contact::to_world(here,own);
            const auto cx=static_cast<std::int64_t>(std::floor(carried.x)),cy=static_cast<std::int64_t>(std::floor(carried.y));
            // Nothing of the body lies between two points of its own frame.
            const auto clear=[&](contact::Vec from,contact::Vec to) {
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_ROOM)
                if (plain) return clear_in_plain_sight(*shard,from.x,from.y,to.x,to.y);
#endif
                const auto steps=std::max(1,static_cast<int>(std::ceil(std::max(std::abs(to.x-from.x),std::abs(to.y-from.y))*2.)));
                for (int i=1;i<=steps;++i) { // Where neither is negative, to drop the fraction is to round down.
                    const auto px=from.x+(to.x-from.x)*i/steps,py=from.y+(to.y-from.y)*i/steps;
                    if (px>=0 && py>=0 && px<shard->bounds().width && py<shard->bounds().height &&
                        shard->occupied(static_cast<std::size_t>(py)*shard->bounds().width+static_cast<std::size_t>(px))) return false;
                }
                return true;
            };
            // Nearest first, below before beside before above. The face itself hides
            // the cell beside it, so room usually starts a cell or two away.
            static constexpr auto around=[] {
                std::array<std::array<std::int8_t,2>,37> cells{};std::size_t n=0;
                for (int d=0;d<=10;++d) for (int dy=3;dy>=-3;--dy) for (int dx=-3;dx<=3;++dx)
                    if (dx*dx+dy*dy==d) cells[n++]={static_cast<std::int8_t>(dx),static_cast<std::int8_t>(dy)};
                return cells;
            }();
            const auto cell_of=[&](std::int64_t tx,std::int64_t ty) {return static_cast<std::size_t>(ty-wb.y)*wb.width+static_cast<std::size_t>(tx-wb.x);};
            const auto same_side=[&](std::int64_t tx,std::int64_t ty) {
                return clear(own,contact::to_local(here,{static_cast<double>(tx)+.5,static_cast<double>(ty)+.5}));
            };
            // Every ray inspects its source first. A covered origin
            // rules out the entire local list, including liquid seeds.
            // Retain the original budget charge for those probes.
            const auto ox=std::floor(own.x),oy=std::floor(own.y);
            if (ox>=0 && oy>=0 && ox<shard->bounds().width && oy<shard->bounds().height &&
                shard->occupied(static_cast<std::size_t>(oy)*shard->bounds().width+static_cast<std::size_t>(ox))) {
                const auto cost=std::min(config_.relocation_probe_budget-probes,static_cast<std::uint32_t>(around.size()));
                if (cost<around.size() && !may_lose) {
                    ++metrics_.relocation_probe_limit_hits;
                    return reject(Outcome::Capacity,"displacement_plan","relocation_probe_budget",at,true);
                }
                probes+=cost;
                metrics_.relocation_probes+=cost;
                crowded_.push_back(static_cast<std::uint32_t>(at));
                continue;
            }
            // A vacancy wins over every wet seed. Remember only the first
            // eligible seed while testing vacancies in their original order.
            // Reservations forbid placement but are valid relief surfaces.
            auto& deep=material_definition(material).lateral_flow!=LateralFlowMode::None ? relief_sources_ : grain_sources_;
            if (!plain && config_.relocation_probe_budget-probes>=around.size()) {
                // Deep in a liquid nothing around is free. The plan has marked what is, so only
                // those cells are tried, and every cell passed over still costs its look.
                std::uint64_t near=0;
                for (int dy=-3;dy<=3;++dy) near|=free_bits(cx-3-wb.x,cy+dy-wb.y,7U)<<(7*(dy+3));
                std::size_t looked=0;
                for (;looked<around.size() && !found;++looked) {
                    if (near==0) {looked=around.size();break;}
                    const auto [dx,dy]=around[looked];
                    if (!((near>>(7*(dy+3)+dx+3))&1U) || !same_side(cx+dx,cy+dy)) continue;
                    take(cx+dx,cy+dy,cell_of(cx+dx,cy+dy));++metrics_.sided_relocations;
                }
                probes+=static_cast<std::uint32_t>(looked);metrics_.relocation_probes+=looked;
                for (std::size_t n=0;n<around.size() && !found && deep.size()<deep.capacity();++n) {
                    const auto tx=cx+around[n][0],ty=cy+around[n][1];
                    if (!resident(tx,ty)) continue;
                    const auto dest=cell_of(tx,ty);
                    if (proposed_mask_[dest]) continue;
                    const auto target=stored(tx,ty);
                    if (MaterialRules::is_hard_surface(target) || (target==Material::Empty && !reserved_destinations_[dest] && !ingress_exclusion_[dest]) ||
                        immutable_occupied(tx,ty) || !same_side(tx,ty)) continue;
                    ReliefSource source{};source.at=static_cast<std::uint32_t>(at);source.seed=static_cast<std::uint32_t>(dest);
                    deep.push_back(source);found=true;
                }
                if (!found) crowded_.push_back(static_cast<std::uint32_t>(at));
                continue;
            }
            std::uint32_t seed=UINT32_MAX;
            for (const auto& [dx,dy]:around) {
                if (probes==config_.relocation_probe_budget) {
                    if (may_lose) break;
                    ++metrics_.relocation_probe_limit_hits;
                    return reject(Outcome::Capacity,"displacement_plan","relocation_probe_budget",at,true);
                }
                const auto tx=cx+dx,ty=cy+dy;
                ++probes;++metrics_.relocation_probes;
                if (!resident(tx,ty)) continue;
                const auto dest=cell_of(tx,ty);
                if (proposed_mask_[dest]) continue;
                const auto target=stored(tx,ty);
                const bool free=target==Material::Empty && !reserved_destinations_[dest] && !ingress_exclusion_[dest];
                if (!free && (seed!=UINT32_MAX || deep.size()==deep.capacity() || MaterialRules::is_hard_surface(target))) continue;
                if (immutable_occupied(tx,ty) || !same_side(tx,ty)) continue;
                if (!free) {seed=static_cast<std::uint32_t>(dest);continue;}
                take(tx,ty,dest);++metrics_.sided_relocations;
                break;
            }
            if (!found && seed!=UINT32_MAX) {
                ReliefSource source{};source.at=static_cast<std::uint32_t>(at);source.seed=seed;
                deep.push_back(source);found=true;
            }
            if (!found) crowded_.push_back(static_cast<std::uint32_t>(at));
            continue;
        }
        // Dense material often has enough destinations in the body's just-
        // vacated trailing band. Repeated per-source rings otherwise inspect
        // that same full liquid thousands of times and can exhaust the global
        // budget despite a valid local assignment. Build this bounded sparse
        // candidate pool lazily, only when a real overlap needs displacement.
        // Charge every old-mask visit and every attempted candidate to the SAME
        // budget; a tiny configured budget retains the original ring path.
        if (attached_ && !vacancies_built) {
            vacancies_built=true;
            // A plan that may vent always ends, so it pays only for the cells it looks at.
            // Any other pays for the whole old mask as it always has: that charge decides
            // which overfull plans are refused.
            const bool whole=!vent_;
            const bool affordable=!whole || shard_occupancy_.size()<config_.relocation_probe_budget;
            if (affordable && accepted_low_<=accepted_high_) for (auto word=accepted_low_;word<=accepted_high_;++word)
                for (auto bits=whole ? accepted_words_[word] : accepted_words_[word]&~mask_words_[word];bits;bits&=bits-1) {
                    if (probes==config_.relocation_probe_budget && may_lose) break;
                    if (probes==config_.relocation_probe_budget) {
                        ++metrics_.relocation_probe_limit_hits;
                        return reject(Outcome::Capacity,"displacement_plan","relocation_probe_budget",at,true);
                    }
                    ++probes;++metrics_.relocation_probes;
                    const auto dest=(static_cast<std::size_t>(word)<<6)+static_cast<std::size_t>(std::countr_zero(bits));
                    const auto vx=wb.x+static_cast<std::int64_t>(dest%wb.width),vy=wb.y+static_cast<std::int64_t>(dest/wb.width);
                    if (proposed_mask_[dest] || ingress_exclusion_[dest] || stored(vx,vy)!=Material::Empty || immutable_occupied(vx,vy)) continue;
                    // Source list is bounded by exactly this reserved capacity.
                    if (vacated_destinations_.size()==vacated_destinations_.capacity())
                        return reject(Outcome::Capacity,"displacement_plan","vacated_candidate_capacity",at,false);
                    vacated_destinations_.push_back(static_cast<std::uint32_t>(dest));
                }
        }
        const auto vacancy_attempts=std::min<std::size_t>(64,vacated_destinations_.size());
        for (std::size_t candidate=0;candidate<vacancy_attempts && !found;++candidate) {
            if (probes==config_.relocation_probe_budget && may_lose) break;
            if (probes==config_.relocation_probe_budget) {
                ++metrics_.relocation_probe_limit_hits;
                return reject(Outcome::Capacity,"displacement_plan","relocation_probe_budget",at,true);
            }
            ++probes;++metrics_.relocation_probes;
            const auto dest=static_cast<std::size_t>(vacated_destinations_[vacancy_cursor]);
            vacancy_cursor=(vacancy_cursor+1)%vacated_destinations_.size();
            const auto tx=wb.x+static_cast<std::int64_t>(dest%wb.width);
            const auto ty=wb.y+static_cast<std::int64_t>(dest/wb.width);
            if (std::abs(tx-x)>maximum_radius || std::abs(ty-y)>maximum_radius ||
                proposed_mask_[dest] || reserved_destinations_[dest] || ingress_exclusion_[dest] ||
                immutable_occupied(tx,ty) || stored(tx,ty)!=Material::Empty) continue;
            take(tx,ty,dest);
            ++pooled_relocations;
        }
        const int near_radius=attached_ ? std::min(maximum_radius,kNearRelocationRadius) : maximum_radius;
        const bool room=!vent_ || !attached_ || (!found && room_near(x,y,near_radius)); // Without venting every refused cell is counted by its reason.
        for (int radius=1;radius<=near_radius && !found && room;++radius)
            for (int dy=-radius;dy<=radius && !found;++dy)
                // Same row-major ring order as the original solver, without
                // revisiting the interior square at every larger radius.
                for (int dx=-radius;dx<=radius && !found;dx+=(std::abs(dy)==radius ? 1 : 2*radius)) {
                    if (attached_ && probes==config_.relocation_probe_budget && may_lose) continue;
                    if (attached_ && probes==config_.relocation_probe_budget) {
                        ++metrics_.relocation_probe_limit_hits;
                        return reject(Outcome::Capacity,"displacement_plan","relocation_probe_budget",at,true);
                    }
                    ++probes;++metrics_.relocation_probes;
                    if (!resident(x+dx,y+dy)) {++motion_diagnostic_.destination_outside;continue;}
                    const auto dest=static_cast<std::size_t>(y+dy-wb.y)*wb.width+static_cast<std::size_t>(x+dx-wb.x);
                    if (proposed_mask_[dest]) {++motion_diagnostic_.destination_structural;continue;}
                    if (reserved_destinations_[dest]) {++motion_diagnostic_.destination_reserved;continue;}
                    if (ingress_exclusion_[dest]) {++motion_diagnostic_.destination_ingress;continue;}
                    if (attached_ && immutable_occupied(x+dx,y+dy)) {++motion_diagnostic_.destination_immutable;continue;}
                    if (stored(x+dx,y+dy)!=Material::Empty) {++motion_diagnostic_.destination_occupied;continue;}
                    take(x+dx,y+dy,dest);
                }
        if (found) continue;
        if (may_lose && probes==config_.relocation_probe_budget) {vented_.push_back(static_cast<std::uint32_t>(at));continue;}
        if (!attached_) return reject(Outcome::DestinationUnavailable,"displacement_plan","no_destination_within_radius",at,true);
        if (relief_sources_.size()==relief_sources_.capacity())
            return reject(Outcome::Capacity,"displacement_plan","relocation_inventory_capacity",at,true);
        ReliefSource source{};source.at=source.seed=static_cast<std::uint32_t>(at);
        relief_sources_.push_back(source);
    }
    if (!relief_sources_.empty()) {
        std::uint32_t refused_at=0;const char* predicate="none";
        const auto relieved=relieve_displacement(probes,refused_at,predicate,keep_sides_ && attached_ && !everywhere);
        clear_relief();
        if (relieved!=Outcome::Accepted) return reject(relieved,"displacement_plan",predicate,refused_at,true);
    }
    if (!grain_sources_.empty()) {
        relief_sources_.swap(grain_sources_);
        std::uint32_t refused_at=0;const char* predicate="none";
        const auto relieved=relieve_displacement(probes,refused_at,predicate,true,kGrainHeap);
        clear_relief();
        if (relieved!=Outcome::Accepted) return reject(relieved,"displacement_plan",predicate,refused_at,true);
    }
    return Outcome::Accepted;
    };
        if (const auto placed=displace();placed!=Outcome::Accepted) return placed;
    if (!crowded_.empty()) {
        metrics_.crowded_relocations+=crowded_.size();
        everywhere=true;
        if (const auto placed=displace();placed!=Outcome::Accepted) return placed;
    }
    if (attached_) {
        ScopedTime compose_time{metrics_.compose_ns};
        std::uint64_t overlaps=0;
        // A conservative body raster can share a contact cell with native hard
        // terrain, which keeps its own authority: no proxy there. Both disjoint
        // rigid surfaces can also cover one cell; the actor keeps the contact.
        // Neither changes a material inventory, and proposed_mask_ stays whole.
        const auto immutable = effective_immutable_occupancy();
        const auto width=static_cast<std::uint32_t>(wb.width);
        const auto index_of=[&](const World::TransientCompositionCell& cell) {return static_cast<std::uint64_t>(cell.y-wb.y)*width+static_cast<std::uint64_t>(cell.x-wb.x);};
        std::size_t kept=0;
        {
            auto cursor=immutable.begin();
            for (std::size_t job=0;job<band_count_;++job) {
                auto& band=bands_[job];band.overlaps=0;
                for (;cursor!=immutable.end() && index_of(*cursor)<((static_cast<std::uint64_t>(band.high)+1U)<<6);++cursor)
                    band.overlaps+=proposed_mask_[index_of(*cursor)]!=0 && kLoose[static_cast<std::uint16_t>(world_->stored_material(cursor->x,cursor->y))]!=2U;
                band.out=kept;kept+=band.count-band.hard-band.overlaps;overlaps+=band.overlaps;
            }
        }
        if (kept>shard_occupancy_.capacity()) return reject(Outcome::Capacity,"occupancy_plan","shard_occupancy_capacity",0,false);
        shard_occupancy_.resize(kept);
        auto place=[&](std::size_t job) noexcept {
            const auto& band=bands_[job];
            auto* out=shard_occupancy_.data()+band.out;
            auto cursor=std::lower_bound(immutable.begin(),immutable.end(),static_cast<std::uint64_t>(band.low)<<6,
                [&](const auto& cell,std::uint64_t at) {return index_of(cell)<at;});
            std::uint64_t next=0;
            const auto seek=[&] {next=cursor==immutable.end() ? UINT64_MAX : index_of(*cursor);};
            seek();
            std::uint32_t row_start=0;std::int64_t y=wb.y;
            for (std::size_t i=band.first;i<band.first+band.count;++i) {
                const auto at=proposed_indices_[i];
                if (kLoose[entry_material_[i]]==2U) continue;
                while (next<at) {++cursor;seek();}
                if (next==at) continue;
                if (at-row_start>=width) {const auto r=at/width;row_start=r*width;y=wb.y+r;}
                *out++={wb.x+static_cast<std::int64_t>(at-row_start),y,static_cast<std::uint16_t>(kFirstMutableBodyId+proposed_mask_[at]-1U)};
            }
        };
        share(band_count_,place);
        // One native ownership transaction, including the GCR domain. A GCR
        // proxy and mutable shard cannot silently claim the same cell.
        for (std::size_t slot=0;slot<still_.size();++slot)
            still_[slot]=accepted_rasters_[slot]!=0 && accepted_rasters_[slot]==proposed_rasters_[slot] && world_->transient_mask_stands(accepted_composition_);
        motion_diagnostic_.composition_attempted=true;
        composed = world_->compose_transient_obstacles(effective_immutable_occupancy(),
            shard_occupancy_, kFirstMutableBodyId, true, still_);
        motion_diagnostic_.composition_outcome=static_cast<std::int32_t>(composed.outcome);
        motion_diagnostic_.occupancy_committed=composed.outcome==World::TransientCompositionOutcome::Applied ||
            composed.outcome==World::TransientCompositionOutcome::Quarantined;
        if (composed.outcome != World::TransientCompositionOutcome::Applied ||
            !world_->transient_composition_current(composed)) {
            const char* predicate="composition_receipt_not_current";
            switch (composed.outcome) {
                case World::TransientCompositionOutcome::Invalid: predicate="composition_invalid_input";break;
                case World::TransientCompositionOutcome::Overlap: predicate="composition_owner_overlap";break;
                case World::TransientCompositionOutcome::Capacity: predicate="composition_capacity";break;
                case World::TransientCompositionOutcome::Held: predicate="composition_owner_held";break;
                case World::TransientCompositionOutcome::Quarantined: predicate="composition_partial_commit";break;
                case World::TransientCompositionOutcome::Applied: break;
            }
            return reject(composed.outcome==World::TransientCompositionOutcome::Quarantined
                ? Outcome::Quarantined : Outcome::DestinationUnavailable,"occupancy_compose",predicate,0,false);
        }
        metrics_.mask_cells += shard_occupancy_.size();
        metrics_.wake_cover+=world_->wake_cover_;
        metrics_.wake_overlap+=world_->wake_overlap_;
        metrics_.wake_unchanged+=world_->wake_unchanged_;
        metrics_.wake_sweep+=world_->wake_sweep_;
        metrics_.wake_contact+=world_->wake_contact_;
        metrics_.composed_overlap_cells += overlaps;
    } else {
        motion_diagnostic_.composition_attempted=true;motion_diagnostic_.occupancy_committed=true;
        world_->clear_transient_obstacles();
        for (std::size_t at=0;at<proposed_mask_.size();++at) if (proposed_mask_[at]) {
            const auto x=wb.x+static_cast<std::int64_t>(at%wb.width),y=wb.y+static_cast<std::int64_t>(at/wb.width);
            // The standalone owner uses the same native-terrain authority as
            // the attached owner; only movable carriers need the body proxy.
            if (MaterialRules::is_hard_surface(world_->stored_material(x,y))) continue;
            if (!world_->set_transient_obstacle(x,y,proposed_mask_[at])) return Outcome::Quarantined;
            ++metrics_.mask_cells;
        }
    }
    try {
        for (const auto& move:relocations_) {
            const auto fire_token=move.payload.material==Material::Fire ? fire_opportunity(move.from_x,move.from_y) : 0U;
            // A commit attempt is not recoverable even if a later verification
            // fails. Never project a physical body past potentially moved cells.
            motion_diagnostic_.material_committed=true;
            if ((move.protected_contact!=UINT32_MAX &&
                    world_->stored_mutation_witness(move.from_x,move.from_y)!=
                        protected_motion_relocations_[move.protected_contact].claim.witness) ||
                inspect_world(move.from_x,move.from_y)!=move.payload ||
                !world_->relocate_stored_cell(move.from_x,move.from_y,move.to_x,move.to_y) ||
                inspect_world(move.to_x,move.to_y)!=move.payload)
                return reject(Outcome::Quarantined,"displacement_commit","relocation_payload_or_commit_mismatch",
                    static_cast<std::size_t>(move.from_y-wb.y)*wb.width+static_cast<std::size_t>(move.from_x-wb.x),false);
            if(move.protected_contact!=UINT32_MAX) {
                auto& contact=protected_motion_relocations_[move.protected_contact];
                contact.destination_witness=world_->stored_mutation_witness(move.to_x,move.to_y);
                if(!contact.destination_witness.available())
                    return reject(Outcome::Quarantined,"displacement_commit","contact_destination_witness_missing",
                        static_cast<std::size_t>(move.from_y-wb.y)*wb.width+static_cast<std::size_t>(move.from_x-wb.x),false);
            }
            if (move.payload.material==Material::Fire) {
                // Mechanical movement preserves both cadence anchor and claim.
                // The next real World tick starts a new opportunity inventory.
                fire_opportunity(move.to_x,move.to_y)=fire_token;
                fire_opportunity(move.from_x,move.from_y)=0;
            }
        }
        for (const auto at:vented_) {
            const auto x=wb.x+static_cast<std::int64_t>(at%wb.width),y=wb.y+static_cast<std::int64_t>(at/wb.width);
            const auto material=world_->stored_material(x,y);
            motion_diagnostic_.material_committed=true;
            if (material==Material::Empty) continue; // It burnt or was named twice.
            if (material==Material::Fire) fire_opportunity(x,y)=0;
            // As an edit from outside, which is how the World books a quantity of Water that goes.
            if (!world_->set_cell_state(x,y,Material::Empty,0,0))
                return reject(Outcome::Quarantined,"displacement_commit","vented_cell_did_not_commit",at,false);
            ++accounting_.destroyed[static_cast<std::uint16_t>(material)];++metrics_.vented_cells;
        }
    } catch (...) {return reject(Outcome::Quarantined,"displacement_commit","relocation_commit_exception",0,false);}
    if(!protected_motion_relocations_.empty()) {
        // Resolve every old index before changing the row-major census. This
        // keeps simultaneous chain swaps independent of mutation order.
        protected_motion_serial_scratch_.clear();
        for(const auto& receipt:protected_motion_relocations_) {
            const auto found=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                std::pair{receipt.claim.y,receipt.claim.x},[](const ProtectedMotionClaim& value,const auto& key) {
                    return std::pair{value.y,value.x}<key;
                });
            if(found==protected_motion_claims_.end() || *found!=receipt.claim)
                return reject(Outcome::Quarantined,"displacement_commit","contact_census_identity_changed",0,false);
            protected_motion_serial_scratch_.push_back(static_cast<std::uint64_t>(found-protected_motion_claims_.begin()));
        }
        for(std::size_t i=0;i<protected_motion_relocations_.size();++i) {
            const auto& receipt=protected_motion_relocations_[i];
            auto& claim=protected_motion_claims_[protected_motion_serial_scratch_[i]];
            claim.x=receipt.to_x;claim.y=receipt.to_y;claim.witness=receipt.destination_witness;
            claim.velocity_qx=receipt.velocity_qx;claim.velocity_qy=receipt.velocity_qy;
            claim.velocity_residual=receipt.velocity_residual;
        }
        std::sort(protected_motion_claims_.begin(),protected_motion_claims_.end(),
            [](const ProtectedMotionClaim& a,const ProtectedMotionClaim& b){return std::pair{a.y,a.x}<std::pair{b.y,b.x};});
        if(protected_claim_geometry_revision_==UINT64_MAX)
            return reject(Outcome::Quarantined,"displacement_commit","contact_census_revision_exhausted",0,false);
        ++protected_claim_geometry_revision_;
        rebuild_terrain();
    }
    // A search or refused preflight is not a fluid interaction witness. These
    // counters publish only completely committed native carrier relocations.
    metrics_.relocated_cells+=relocations_.size();
    metrics_.relocated_vacated_cells+=pooled_relocations;
    for (const auto& move:relocations_) {
        metrics_.relocated_water_cells+=move.payload.material==Material::Water ? 1U : 0U;
        metrics_.relocated_sand_cells+=move.payload.material==Material::Sand ? 1U : 0U;
    }
    if (attached_) {
        accepted_composition_=composed;immutable_fresh_=false;
        composed_material_revision_=world_material_revision();
        accepted_rasters_.assign(proposed_rasters_.begin(),proposed_rasters_.end());
    }
    // Publish edit custody only after both the full physical projection and
    // every planned native relocation commit. Failed proposals remain scratch;
    // apply_poses may restore the prior poses without rebuilding their raster.
    // Storage was reserved at construction, so publication cannot allocate.
    if (attached_) {
        accepted_edit_occupancy_.assign(proposed_indices_.begin(),proposed_indices_.end());
        if (accepted_low_<=accepted_high_) std::fill(accepted_words_.begin()+accepted_low_,accepted_words_.begin()+accepted_high_+1,0);
        accepted_low_=mask_low_;accepted_high_=mask_high_;
        if (accepted_low_<=accepted_high_) std::copy(mask_words_.begin()+accepted_low_,mask_words_.begin()+accepted_high_+1,accepted_words_.begin()+accepted_low_);
    } else {
        accepted_edit_occupancy_.clear();
        for (std::size_t at=0;at<proposed_mask_.size();++at)
            if (proposed_mask_[at]) accepted_edit_occupancy_.push_back(static_cast<std::uint32_t>(at));
    }
    return Outcome::Accepted;
}

void Coordinator::clear_relief() noexcept {
    for (const auto at:relief_seen_) relief_step_[at]=0;
    const auto height=static_cast<std::uint32_t>(config_.world_bounds.height);
    for (const auto at:relief_tiles_) {
        const auto rows=std::min(kReliefDeep,height-at%height);
        for (std::size_t column=at;column<std::min<std::size_t>(relief_step_.size(),at+std::size_t{kReliefWide}*height);column+=height)
            std::fill_n(relief_step_.data()+column,rows,std::uint8_t{0});
    }
    relief_seen_.clear();relief_tiles_.clear();relief_exits_.clear();relief_sources_.clear();
}

void Coordinator::reserve_destination(std::uint32_t at) {
    if (reserved_destinations_[at]) return;
    // Register before writing, so even an early refused plan cannot leave
    // an unrecorded mark. Capacity fallback changes reset cost only.
    if (attached_ && !reserved_destinations_dense_) {
        if (reserved_destination_indices_.size()<reserved_destination_indices_.capacity()) reserved_destination_indices_.push_back(at);
        else reserved_destinations_dense_=true;
    }
    reserved_destinations_[at]=1;
    if (free_.empty()) return;
    const auto width=static_cast<std::uint32_t>(config_.world_bounds.width),x=at%width;
    auto& word=free_[static_cast<std::size_t>(at/width)*((width+63U)/64U)+x/64U];
    if (word.plan==room_plan_) word.bits&=~(std::uint64_t{1}<<(x&63U));
}

// The bodies over the 64 cells from `at` on, in the order of the rows.
std::uint64_t Coordinator::covered_bits(std::size_t at) const noexcept {
    const auto word=at>>6,bit=at&63U;
    auto bits=mask_words_[word]>>bit;
    if (bit!=0 && word+1U<mask_words_.size()) bits|=mask_words_[word+1U]<<(64U-bit);
    return bits;
}

std::uint64_t Coordinator::read_free_word(std::uint32_t column,std::uint32_t y) {
    const auto wb=config_.world_bounds;
    const auto width=static_cast<std::uint32_t>(wb.width),left=column*64U,cells=std::min(64U,width-left);
    const auto first_x=wb.x+left,wy=wb.y+y;
    std::uint64_t bits=0;
    for (std::uint32_t x=0;x<cells;) {
        const auto block=world_->stored_block(first_x+x,wy);
        const auto bx=static_cast<std::uint32_t>(first_x+x-block.x),wide=std::min(cells-x,block.side-bx);
        if (!block.cells) bits|=(wide==64U ? ~std::uint64_t{0} : (std::uint64_t{1}<<wide)-1U)<<x;
        else {
            const auto* const from=block.cells+static_cast<std::size_t>(wy-block.y)*block.side+bx;
            for (std::uint32_t i=0;i<wide;++i) bits|=static_cast<std::uint64_t>(from[i].material_value()==Material::Empty)<<(x+i);
        }
        x+=wide;
    }
    const auto row=static_cast<std::size_t>(y)*width+left;
    bits&=~covered_bits(row);
    if (bits!=0 && std::memchr(reserved_destinations_.data()+row,1,cells))
        for (auto rest=bits;rest;rest&=rest-1U) if (reserved_destinations_[row+static_cast<std::size_t>(std::countr_zero(rest))]) bits&=~(rest&(0U-rest));
    if (bits!=0 && (ingress_exclusion_dense_ || !ingress_exclusion_indices_.empty()))
        for (auto rest=bits;rest;rest&=rest-1U) if (ingress_exclusion_[row+static_cast<std::size_t>(std::countr_zero(rest))]) bits&=~(rest&(0U-rest));
    const auto actors=effective_immutable_occupancy();
    if (bits!=0 && !actors.empty() && wy>=actors.front().y && wy<=actors.back().y)
        for (auto cell=std::lower_bound(actors.begin(),actors.end(),std::pair{wy,first_x},
                [](const auto& a,const auto& key) {return std::pair{a.y,a.x}<key;});
            cell!=actors.end() && cell->y==wy && cell->x<first_x+cells;++cell) bits&=~(std::uint64_t{1}<<(cell->x-first_x));
    free_[static_cast<std::size_t>(y)*((width+63U)/64U)+column]={room_plan_,bits};
    return bits;
}

// Up to 57 cells along a row of the region, from x on. Nothing outside it is free.
std::uint64_t Coordinator::free_bits(std::int64_t x,std::int64_t y,unsigned count) {
    const auto width=static_cast<std::int64_t>(config_.world_bounds.width);
    if (y<0 || y>=config_.world_bounds.height || x>=width || x+count<=0) return 0;
    const auto words=static_cast<std::size_t>(width+63)/64U;
    const auto read=[&](std::uint32_t column) {
        const auto& word=free_[static_cast<std::size_t>(y)*words+column];
        return word.plan==room_plan_ ? word.bits : read_free_word(column,static_cast<std::uint32_t>(y));
    };
    const auto keep=(std::uint64_t{1}<<count)-1U;
    if (x<0) return (read(0)<<static_cast<unsigned>(-x))&keep;
    const auto column=static_cast<std::uint32_t>(x>>6);const auto bit=static_cast<unsigned>(x&63);
    auto bits=read(column)>>bit;
    if (bit+count>64U && column+1U<words) bits|=read(column+1U)<<(64U-bit);
    return bits&keep;
}

// Everything a relief search asks about a cell, for the whole tile it is in: whether it is
// free, promised, closed, or loose material to pass through, and then of which kind. The
// answers hold for one search, in which no stored cell and no mark changes.
void Coordinator::read_relief_tile(ReliefReading& reading,std::uint32_t at) {
    const auto wb=config_.world_bounds;
    const auto width=static_cast<std::uint32_t>(wb.width),height=static_cast<std::uint32_t>(wb.height);
    const auto left=at/height/kReliefWide*kReliefWide,top=at%height/kReliefDeep*kReliefDeep;
    const auto columns=std::min(kReliefWide,width-left),rows=std::min(kReliefDeep,height-top);
    const auto first_x=wb.x+left,first_y=wb.y+top;
    relief_tiles_.push_back(left*height+top);
    std::array<std::array<std::uint8_t,kReliefWide>,kReliefDeep> cells;
    const auto kind_of=[&](std::size_t material) {
        auto& kind=reading.kind[material];
        if (kind!=0) return kind;
        if (material==static_cast<std::size_t>(Material::Empty)) kind=kReliefRoom;
        else if (material<kMaterialDefinitions.size() && MaterialRules::is_hard_surface(static_cast<Material>(material))) kind=kReliefShut;
        else if (reading.materials==reading.material.size()) {reading.others=true;kind=kReliefOther;}
        else {
            reading.material[reading.materials]=static_cast<Material>(material);
            kind=static_cast<std::uint8_t>(kReliefLoose+(reading.materials++<<kReliefKindShift));
        }
        return kind;
    };
    constexpr auto kIdentity=detail::PrecisionStorage::material_mask;
    for (std::uint32_t y=0;y<rows;) {
        auto deep=rows-y;
        for (std::uint32_t x=0;x<columns;) {
            const auto block=world_->stored_block(first_x+x,first_y+y);
            const auto bx=static_cast<std::uint32_t>(first_x+x-block.x),by=static_cast<std::uint32_t>(first_y+y-block.y);
            const auto wide=std::min(columns-x,block.side-bx);
            deep=std::min(deep,block.side-by);
            for (std::uint32_t row=0;row<deep;++row) {
                auto* const out=cells[y+row].data()+x;
                if (!block.cells) {std::fill_n(out,wide,kReliefRoom);continue;}
                const auto* const from=block.cells+static_cast<std::size_t>(by+row)*block.side+bx;
                const auto one=from[0].bits;
                detail::PrecisionStorage::Word differs=0;
                for (std::uint32_t i=0;i<wide;++i) differs|=from[i].bits^one;
                if (!(differs&kIdentity)) std::fill_n(out,wide,kind_of(one&kIdentity));
                else for (std::uint32_t i=0;i<wide;++i) out[i]=kind_of(from[i].bits&kIdentity);
            }
            x+=wide;
        }
        y+=deep;
    }
    const auto loose=[](std::uint8_t kind) {return kind>=kReliefLoose;};
    // Both lists are in order of rows, then columns.
    const auto each_listed=[&](const auto& listed,auto&& found) {
        if (listed.empty() || listed.front().y>=first_y+rows || listed.back().y<first_y) return;
        for (std::uint32_t y=0;y<rows;++y)
            for (auto cell=std::lower_bound(listed.begin(),listed.end(),std::pair{first_y+y,first_x},
                    [](const auto& a,const auto& key) {return std::pair{a.y,a.x}<key;});
                cell!=listed.end() && cell->y==first_y+y && cell->x<first_x+columns;++cell) found(static_cast<std::uint32_t>(cell->x-first_x),y);
    };
    each_listed(protected_motion_claims_,[&](std::uint32_t x,std::uint32_t y) {if (loose(cells[y][x])) cells[y][x]=kReliefShut;});
    each_listed(effective_immutable_occupancy(),[&](std::uint32_t x,std::uint32_t y) {
        if (!proposed_mask_[static_cast<std::size_t>(top+y)*width+left+x]) cells[y][x]=kReliefShut;
    });
    for (std::uint32_t y=0;y<rows;++y) {
        const auto row=static_cast<std::size_t>(top+y)*width+left;
        // A masked cell is passable only as another displaced cell of this plan.
        for (std::uint32_t x=0;x<columns;x+=64U) {
            auto covered=covered_bits(row+x);
            if (columns-x<64U) covered&=(std::uint64_t{1}<<(columns-x))-1U;
            for (;covered;covered&=covered-1U) {
                auto& kind=cells[y][x+static_cast<std::size_t>(std::countr_zero(covered))];
                kind=!reading.one_side && loose(kind) ? kReliefBare : kReliefShut;
            }
        }
        if (reading.ingress) for (std::uint32_t x=0;x<columns;++x) if (ingress_exclusion_[row+x] && cells[y][x]==kReliefRoom) cells[y][x]=kReliefShut;
        const auto* const promised=reserved_destinations_.data()+row;
        if (std::memchr(promised,1,columns))
            for (std::uint32_t x=0;x<columns;++x) if (promised[x]) cells[y][x]=kReliefHeld;
    }
    if (left==0) for (std::uint32_t y=0;y<rows;++y) cells[y][0]|=kReliefEdge;
    if (left+columns==width) for (std::uint32_t y=0;y<rows;++y) cells[y][columns-1U]|=kReliefEdge;
    if (top==0) for (std::uint32_t x=0;x<columns;++x) cells[0][x]|=kReliefEdge;
    if (top+rows==height) for (std::uint32_t x=0;x<columns;++x) cells[rows-1U][x]|=kReliefEdge;
    auto* const out=relief_step_.data()+static_cast<std::size_t>(left)*height+top;
    std::uint32_t x=0,y=0;
    if constexpr (std::endian::native==std::endian::little) for (;y+8U<=rows;y+=8U) for (x=0;x+8U<=columns;x+=8U) {
        // Eight by eight, rows into columns: bytes, then pairs, then fours change places.
        std::array<std::uint64_t,8> lines;
        for (std::uint32_t i=0;i<8U;++i) std::memcpy(&lines[i],cells[y+i].data()+x,8U);
        const auto swap=[&](std::uint32_t apart,unsigned shift,std::uint64_t keep) {
            for (std::uint32_t i=0;i<8U;++i) if (!(i&apart)) {
                const auto moved=((lines[i]>>shift)^lines[i+apart])&keep;
                lines[i+apart]^=moved;lines[i]^=moved<<shift;
            }
        };
        swap(1U,8U,0x00FF00FF00FF00FFU);swap(2U,16U,0x0000FFFF0000FFFFU);swap(4U,32U,0x00000000FFFFFFFFU);
        for (std::uint32_t i=0;i<8U;++i) std::memcpy(out+static_cast<std::size_t>(x+i)*height+y,&lines[i],8U);
    }
    const auto whole_rows=y,whole_columns=whole_rows!=0 ? x : 0U;
    for (y=0;y<rows;++y) for (x=y<whole_rows ? whole_columns : 0U;x<columns;++x) out[static_cast<std::size_t>(x)*height+y]=cells[y][x];
}

#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_ROOM)
bool Coordinator::plain_room_search_{};
#include "object_shard_room_reference.inc"
#endif

std::uint32_t Coordinator::relief_group(std::uint32_t source) noexcept {
    while (relief_sources_[source].parent!=source) {
        relief_sources_[source].parent=relief_sources_[relief_sources_[source].parent].parent;
        source=relief_sources_[source].parent;
    }
    return source;
}

// A cell deep in a liquid, or in packed grain, often has no empty neighbour:
// what makes room for it is the free surface of the material around it. Search
// outward from every such cell at once through connected movable material, and
// give each connected group as many surface cells as it has cells to place.
// Where the material on the way changes, for example water under oil, each
// layer moves up by one, so no parcel passes through another liquid. Within one
// material the parcels are interchangeable and only the ends move.
// Nothing crosses a wall or another body. A group with no surface at all is
// confined. A pocket of a few cells may still seep out through the contact it
// is squeezed in, as before; a larger one refuses and the body has to stop.
// With one_side, a cell is searched for from where its wall would have carried it
// and no wall is passed at all; what finds no room is left in crowded_ instead.
// With reach, a group that has walked that many cells for each it has to place
// stops there and counts as crowded.
Outcome Coordinator::relieve_displacement(std::uint32_t& probes,std::uint32_t& refused_at,const char*& predicate,bool one_side,std::uint32_t reach) {
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_ROOM)
    if (plain_room_search_) {
        relief_level_.clear(); // It keeps its queue as a list of its own length.
        const auto plain=relieve_displacement_plainly(probes,refused_at,predicate,one_side,reach);
        relief_level_.resize(relief_seen_.capacity());
        return plain;
    }
#endif
    const auto wb=config_.world_bounds;
    const auto width=static_cast<std::uint32_t>(wb.width),height=static_cast<std::uint32_t>(wb.height);
    ++metrics_.relief_searches;
    // The search counts cells down the columns, which it mostly follows; the lists of the plan
    // count them along the rows.
    const auto turned=[&](std::uint32_t at) {return at%width*height+at/width;};
    const auto in_rows=[&](std::uint32_t at) {return at%height*width+at/height;};
    const auto cell_x=[&](std::uint32_t at) {return wb.x+at%width;};
    const auto cell_y=[&](std::uint32_t at) {return wb.y+at/width;};
    auto stored=material_reader();
    ReliefReading reading;
    reading.one_side=one_side;
    reading.ingress=ingress_exclusion_dense_ || !ingress_exclusion_indices_.empty();
    auto* const state=relief_step_.data();
    auto* const roots=relief_root_.data();
    ReliefQueue queue;
    queue.words=relief_level_.data();queue.state=state;queue.roots=roots;queue.way=kReliefWay;queue.edge=kReliefEdge;
    queue.steps={0U-1U,height,height+1U,1U-height};
    const auto kind_at=[&](std::uint32_t at) {return static_cast<std::uint8_t>(state[at]&kReliefKinds);};
    const auto budget=config_.relocation_probe_budget;
    const std::size_t most_seen=relief_seen_.capacity();
    std::uint32_t tried=probes;
    std::size_t seen=0;
    const auto settle=[&](std::uint32_t now) {metrics_.relocation_probes+=now-probes;probes=now;};
    const auto exhausted=[&](std::uint32_t now,std::uint32_t at) {
        settle(now);++metrics_.relocation_probe_limit_hits;refused_at=at;predicate="relocation_probe_budget";
        return Outcome::Capacity;
    };
    // Groups short of surface cells, counted in cells still to place.
    std::uint64_t deficit=0;
    const auto shortage=[](const ReliefSource& group) {
        return group.waiting>group.exits ? group.waiting-group.exits : 0U;
    };
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        auto& source=relief_sources_[i];
        source.parent=i;source.tail=i;source.cursor=i;source.waiting=1;source.cells=1;++deficit;
    }
    // Once every source is in one group, which is then named by the first, nobody asks whose
    // a cell is.
    auto groups=relief_sources_.size();
    const auto group_of=[&](std::uint32_t root) {return groups==1 ? 0U : relief_group(root);};
    const auto join=[&](std::uint32_t a,std::uint32_t b) {
        a=relief_group(a);b=relief_group(b);
        if (a==b) return;
        if (b<a) std::swap(a,b);
        auto& kept=relief_sources_[a];auto& gone=relief_sources_[b];
        deficit-=shortage(kept)+shortage(gone);
        gone.parent=a;kept.waiting+=gone.waiting;kept.exits+=gone.exits;kept.cells+=gone.cells;
        relief_sources_[kept.tail].next=b;kept.tail=gone.tail;
        deficit+=shortage(kept);--groups;
    };
    bool odd_seed=false; // One that lies on a cell no search may enter.
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        const auto seed=turned(relief_sources_[i].seed);
        if (state[seed]&kReliefWay) {join(i,roots[seed]);continue;} // Carried to the same cell.
        if (seen==most_seen) return exhausted(tried,relief_sources_[i].seed);
        if (state[seed]==0) read_relief_tile(reading,seed);
        odd_seed=odd_seed || kind_at(seed)==kReliefShut;
        state[seed]|=kReliefSeed;roots[seed]=static_cast<std::uint16_t>(i);
        ++seen;queue.push(seed);
    }
    const auto offer=[&](std::uint32_t at,std::uint32_t root) {
        relief_exits_.push_back(at);
        auto& group=relief_sources_[group_of(root)];
        deficit-=shortage(group);++group.exits;deficit+=shortage(group);
    };
    const bool counted=reach!=0 || !one_side; // Only a grain limit or the final two-sided seepage test uses the count of cells.
    bool spent=false; // Only where cells may be lost: what has been found by then is used, and no more is looked for.
    std::uint32_t spent_at=0;
    const auto grains=[&](const ReliefSource& group) {return static_cast<std::uint64_t>(reach)*(34U+group.waiting);};
    // Up, left, right, down. Rising costs nothing, so a column goes straight to
    // its surface before the next column over is tried. Everything else joins the
    // single queue in the order it was found, seeds first.
    const std::array<std::uint32_t,5> offset{0U,0U-1U,0U-height,height,1U};
    // False ends the search: everything has its surface, or no more may be looked at.
    const auto visit=[&](std::uint32_t at) {
        for (;;) {
            const auto root=group_of(roots[at]);
            if (reach!=0 && relief_sources_[root].cells>=grains(relief_sources_[root])) return true;
            std::uint32_t beyond=0; // The ways that lead out of the region.
            if (state[at]&kReliefEdge) {
                const auto x=at/height,y=at%height;
                beyond=(y==0 ? 2U : 0U)|(x==0 ? 4U : 0U)|(x+1U==width ? 8U : 0U)|(y+1U==height ? 16U : 0U);
            }
            bool rise=false;
            for (std::uint8_t way=1;way<=4U;++way) {
                if ((beyond>>way)&1U) continue;
                const auto next=at+offset[way];
                auto there=state[next];
                if (there&kReliefWay) {
                    if (groups==1 || roots[next]==root) continue;
                    join(root,roots[next]);
                    if (deficit==0) return false;
                    continue;
                }
                if (tried==budget || seen==most_seen) {spent=true;spent_at=at;return false;}
                if (there==0) {read_relief_tile(reading,next);there=state[next];}
                ++tried;
                const auto kind=static_cast<std::uint8_t>(there&kReliefKinds);
                if (kind==kReliefShut) continue;
                state[next]=static_cast<std::uint8_t>(there|way);roots[next]=static_cast<std::uint16_t>(root);++seen;
                // Already promised to this plan, so it is surface but not room.
                if (kind==kReliefHeld) {relief_exits_.push_back(next);continue;}
                if (kind==kReliefRoom) {
                    offer(next,root);
                    if (deficit==0) return false;
                    continue;
                }
                if (counted) ++relief_sources_[group_of(root)].cells;
                if (way==1U) rise=true;
                else queue.push(next);
            }
            if (!rise) return true;
            --at;
        }
    };
    // Cells in a line see to each other: of a cell between two others only the way ahead is
    // new. Where that is the same unvisited loose material for a while, and nobody runs short
    // meanwhile, the whole stretch moves on at once, with all it costs and leaves behind.
    // The outermost cells of the region go one by one, for some of their ways lead out of it.
    const auto fresh=[](std::uint8_t there) {return !(there&(kReliefWay|kReliefEdge)) && (there&kReliefKinds)>=kReliefBare;};
    const auto affordable=[&](std::uint32_t length,std::uint32_t root,std::uint32_t each) {
        length=std::min(length,(budget-tried)/each);
        length=static_cast<std::uint32_t>(std::min<std::size_t>(length,(most_seen-seen)/each));
        if (reach!=0) {
            const auto& group=relief_sources_[root];const auto most=grains(group);
            length=group.cells>=most ? 0U : static_cast<std::uint32_t>(std::min<std::uint64_t>(length,(most-group.cells)/each));
        }
        return length;
    };
    const auto enter=[&](std::uint32_t cells,std::uint32_t root) {
        tried+=cells;seen+=cells;
        if (counted) relief_sources_[root].cells+=cells;
    };
    const auto enter_column=[&](std::uint32_t at,std::uint8_t mark,std::uint32_t length,std::uint32_t root) {
        std::memset(state+at+1U-length,mark,length);
        std::fill_n(roots+at+1U-length,length,static_cast<std::uint16_t>(root));
    };
    while (queue.read<queue.end && deficit && !spent) {
        const auto word=queue.words[queue.read];const auto at=word&ReliefQueue::kAt;
        if (ReliefQueue::tag(word)==ReliefQueue::kSingle) {
            ++queue.read;
            if (!visit(at)) break;
            continue;
        }
        const auto way=static_cast<std::uint8_t>(state[at]&kReliefWay);
        if (ReliefQueue::tag(word)==ReliefQueue::kPair) {
            const auto other=queue.words[queue.read+1U],length=queue.words[queue.read+2U];
            queue.read+=3U;
            const auto other_way=static_cast<std::uint8_t>(state[other]&kReliefWay);
            const bool sideways=(way==2U || way==3U) && (other_way==2U || other_way==3U);
            bool more=true;
            for (std::uint32_t i=0;i<length && more;) {
                if (sideways && i!=0 && i+1U<length) {
                    const auto a=at-i+offset[way],b=other-i+offset[other_way];
                    const auto there=state[a],there_too=state[b];
                    if (fresh(there) && fresh(there_too)) {
                        const auto root=group_of(roots[at]);
                        auto stretch=alike_below(state+a,there,length-1U-i);
                        stretch=affordable(alike_below(state+b,there_too,stretch),root,2U);
                        if (stretch!=0 && (a>b ? a-b : b-a)>=stretch) {
                            enter_column(a,static_cast<std::uint8_t>(there|way),stretch,root);
                            enter_column(b,static_cast<std::uint8_t>(there_too|other_way),stretch,root);
                            enter(2U*stretch,root);queue.push_pair(a,b,stretch);i+=stretch;
                            continue;
                        }
                    }
                }
                more=visit(at-i) && visit(other-i);++i;
            }
            if (!more) break;
            continue;
        }
        const auto packed=queue.words[queue.read+1U];
        queue.read+=2U;
        const auto direction=packed>>28,length=packed&ReliefQueue::kLength,step=queue.steps[direction];
        const bool column=direction==0 && (way==2U || way==3U),falling=direction!=0 && way==4U;
        bool more=true;
        for (std::uint32_t i=0;i<length && more;) {
            const auto cell=at+step*i;
            if ((column || falling) && i!=0 && i+1U<length) {
                const auto ahead=cell+offset[way];const auto there=state[ahead];
                const auto root=group_of(roots[at]);
                // On a slope the cell ahead of the one before is the neighbour on that side.
                const auto beside=ahead-step;
                if (fresh(there) && (direction<2U || ((state[beside]&kReliefWay) && roots[beside]==root))) {
                    auto stretch=affordable(length-1U-i,root,1U);
                    if (column) {
                        stretch=alike_below(state+ahead,there,stretch);
                        enter_column(ahead,static_cast<std::uint8_t>(there|way),stretch,root);
                    } else {
                        std::uint32_t n=0;
                        for (auto next=ahead;n<stretch && state[next]==there;++n,next+=step) {
                            state[next]=static_cast<std::uint8_t>(there|way);roots[next]=static_cast<std::uint16_t>(root);
                        }
                        stretch=n;
                    }
                    if (stretch!=0) {
                        enter(stretch,root);queue.push_line(ahead,direction,stretch);i+=stretch;
                        continue;
                    }
                }
            }
            more=visit(cell);++i;
        }
        if (!more) break;
    }
    if (spent && !vent_) return exhausted(tried,in_rows(spent_at));
    metrics_.relief_cells+=seen;
    // A narrow neck has fewer surface cells than it needs: let that surface
    // rise and spread into the empty space next to it.
    for (std::size_t i=0;i<relief_exits_.size() && deficit && !spent;++i) {
        const auto at=relief_exits_[i];const std::uint32_t root=roots[at];
        if (!shortage(relief_sources_[group_of(root)])) continue;
        const auto x=at/height,y=at%height;
        for (const std::uint8_t way:{std::uint8_t{2},std::uint8_t{3},std::uint8_t{1},std::uint8_t{4}}) {
            if (way==1U ? y==0 : way==2U ? x==0 : way==3U ? x+1U==width : y+1U==height) continue;
            const auto next=way==1U ? at-1U : way==2U ? at-height : way==3U ? at+height : at+1U;
            if (state[next]&kReliefWay) {if (groups!=1 && roots[next]!=root) join(root,roots[next]);continue;}
            if (tried==budget || seen==most_seen) {
                if (!vent_) return exhausted(tried,in_rows(at));
                spent=true;break;
            }
            if (state[next]==0) read_relief_tile(reading,next);
            ++tried;
            if (kind_at(next)!=kReliefRoom) continue;
            state[next]|=way;roots[next]=static_cast<std::uint16_t>(root);++seen;
            offer(next,root);
        }
    }
    settle(tried);
    // Hand the surface cells out in the order they were reached.
    const bool one_material=reading.materials==1U && !reading.others && !odd_seed;
    for (const auto exit:relief_exits_) {
        auto& group=relief_sources_[group_of(roots[exit])];
        if (!group.waiting || kind_at(exit)==kReliefHeld) continue;
        const auto source=group.cursor;
        group.cursor=relief_sources_[source].next;--group.waiting;
        auto hole=exit;
        const auto move=[&](std::uint32_t from,std::uint32_t to) { // From a cell of the rows to one of the columns.
            const auto row=in_rows(to);const auto fx=cell_x(from),fy=cell_y(from);
            reserve_destination(row);state[to]=static_cast<std::uint8_t>((state[to]&~kReliefKinds)|kReliefHeld);
            relocations_.push_back({fx,fy,cell_x(row),cell_y(row),inspect_world(fx,fy)});
            ++metrics_.relief_relocations;
        };
        const auto at_source=relief_sources_[source].at;
        if (relocations_.size()+kReliefChain+2U>relocations_.capacity()) {
            refused_at=at_source;predicate="relocation_inventory_capacity";return Outcome::Capacity;
        }
        const auto entering=stored(cell_x(at_source),cell_y(at_source));
        // With one material all the way there is nothing to hand on.
        if (!one_material || entering!=reading.material[0]) {
            std::uint32_t run=UINT32_MAX;auto run_material=Material::Empty;int links=0;
            for (auto at=exit;(state[at]&kReliefWay)!=kReliefSeed;) {
                const auto way=state[at]&kReliefWay;
                at=way==1U ? at+1U : way==2U ? at+height : way==3U ? at-height : at-1U;
                // Displaced cells leave on their own account, and a cell already
                // promised to this plan no longer holds what is stored in it.
                const auto kind=kind_at(at);
                auto material=Material::Empty;
                if (kind>=kReliefLoose && kind!=kReliefOther) material=reading.material[(kind-kReliefLoose)>>kReliefKindShift];
                else if (kind==kReliefOther || kind==kReliefShut) {
                    const auto row=in_rows(at);
                    if (!proposed_mask_[row] && !reserved_destinations_[row]) material=stored(cell_x(row),cell_y(row));
                }
                if (material==Material::Empty) continue;
                if (run!=UINT32_MAX && material!=run_material) {
                    if (++links>kReliefChain) break;
                    move(in_rows(run),hole);hole=run;
                }
                run=at;run_material=material;
            }
            if (run!=UINT32_MAX && run_material!=entering && links<=kReliefChain) {move(in_rows(run),hole);hole=run;}
        }
        move(at_source,hole);
    }
    // Whatever is left is confined.
    for (std::uint32_t i=0;i<relief_sources_.size();++i) {
        auto& group=relief_sources_[i];
        if (group.parent!=i || !group.waiting) continue;
        for (;group.waiting;group.cursor=relief_sources_[group.cursor].next) {
            const auto at=relief_sources_[group.cursor].at;const auto x=cell_x(at),y=cell_y(at);
            if (one_side) {crowded_.push_back(at);--group.waiting;continue;}
            bool found=false;
            if (group.cells<=kSeepageCells && !spent && (!vent_ || room_near(x,y,kAttachedRelocationRadius))) {
                for (int radius=kNearRelocationRadius+1;radius<=kAttachedRelocationRadius && !found;++radius)
                    for (int dy=-radius;dy<=radius && !found;++dy)
                        for (int dx=-radius;dx<=radius && !found;dx+=(std::abs(dy)==radius ? 1 : 2*radius)) {
                            if (probes==config_.relocation_probe_budget && vent_) {spent=true;continue;}
                            if (probes==config_.relocation_probe_budget) return exhausted(probes,at);
                            ++probes;++metrics_.relocation_probes;
                            if (!resident(x+dx,y+dy)) {++motion_diagnostic_.destination_outside;continue;}
                            const auto to=static_cast<std::size_t>(y+dy-wb.y)*wb.width+static_cast<std::size_t>(x+dx-wb.x);
                            if (proposed_mask_[to]) {++motion_diagnostic_.destination_structural;continue;}
                            if (reserved_destinations_[to]) {++motion_diagnostic_.destination_reserved;continue;}
                            if (ingress_exclusion_[to]) {++motion_diagnostic_.destination_ingress;continue;}
                            if (immutable_occupied(x+dx,y+dy)) {++motion_diagnostic_.destination_immutable;continue;}
                            if (stored(x+dx,y+dy)!=Material::Empty) {++motion_diagnostic_.destination_occupied;continue;}
                            if (relocations_.size()==relocations_.capacity()) {
                                refused_at=at;predicate="relocation_inventory_capacity";return Outcome::Capacity;
                            }
                            reserve_destination(static_cast<std::uint32_t>(to));relocations_.push_back({x,y,x+dx,y+dy,inspect_world(x,y)});found=true;
                        }
            }
            if (!found && vent_ && vented_.size()<vented_.capacity()) {vented_.push_back(at);found=true;}
            if (!found) {refused_at=at;predicate="no_destination_within_radius";return Outcome::DestinationUnavailable;}
            --group.waiting;
        }
    }
    return Outcome::Accepted;
}

contact::Envelope Coordinator::motion_envelope(const contact::MotionDomain& domain) const noexcept {
    auto result=contact::motion_envelope(domain,config_.max_translation_per_step,config_.max_rotation_per_step);
    if (motion_share_==1U) return result;
    result.max_translation*=motion_share_;
    result.max_corner_motion*=motion_share_;
    result.max_rotation=std::min(contact::kMaximumObservedRotation,result.max_rotation*motion_share_);
    result.max_samples=static_cast<std::uint16_t>(result.max_samples*motion_share_);
    return result;
}

Outcome Coordinator::apply_poses(std::span<const PoseSample> poses) {
    std::size_t required=0;
    for (const auto& b:bodies_) if (b.has_body) ++required;
    const auto refuse=[&](Outcome outcome,const char* predicate,const PoseSample* attempted=nullptr) {
        motion_diagnostic_.valid=true;
        motion_diagnostic_.stage="pose_validation";
        motion_diagnostic_.predicate=predicate;
        if (attempted) {
            motion_diagnostic_.shard=attempted->shard;
            motion_diagnostic_.attempted=*attempted;
            if (const auto* previous=body(attempted->shard)) motion_diagnostic_.before=previous->pose;
        }
        return outcome;
    };
    if (poses.size()!=required) return refuse(Outcome::Stale,"complete_body_roster");
    std::array<Handle,OwnerReadback::kBodySlots> over_envelope{};
    std::size_t over_envelope_count=0;
    for (const auto& p:poses) {
        auto* b=body(p.shard); const auto* shard=registry_.find(p.shard);
        if (!b || !shard || !b->has_body) return refuse(Outcome::Stale,"active_body_identity",&p);
        if (p.body_generation!=b->body_generation) return refuse(Outcome::Stale,"body_generation",&p);
        if (p.geometry_revision!=shard->applied_physics_revision()) return refuse(Outcome::Stale,"geometry_revision",&p);
        if (p.pose_serial<=b->pose.pose_serial) return refuse(Outcome::Stale,"monotonic_pose_serial",&p);
        if (!std::isfinite(p.x) || !std::isfinite(p.y) || !std::isfinite(p.rotation) ||
            !std::isfinite(p.vx) || !std::isfinite(p.vy) || !std::isfinite(p.angular_velocity))
            return refuse(Outcome::Stale,"finite_pose_and_velocity",&p);
        const auto domain=contact::motion_domain(*shard);
        const auto envelope=motion_envelope(domain);
        const auto sweep=contact::plan_sweep(contact_pose(b->pose),contact_pose(p),domain,envelope);
        if (sweep.outcome!=Outcome::Accepted && displacement_block_enabled_ && domain.valid && sweep.outcome!=Outcome::Invalid &&
            !microfragment_active() && !motion_contacts_.applying) {
            over_envelope[over_envelope_count++]=p.shard;
        } else if (sweep.outcome!=Outcome::Accepted) {
            const char* predicate=!domain.valid || sweep.outcome==Outcome::Invalid ? "valid_motion_domain" :
                sweep.translation>envelope.max_translation ? "translation_limit" :
                sweep.rotation>envelope.max_rotation ? "rotation_limit" :
                sweep.corner_motion>envelope.max_corner_motion ? "corner_travel_limit" : "contact_sample_budget";
            refuse(Outcome::Unsupported,predicate,&p);
            motion_diagnostic_.translation=sweep.translation;motion_diagnostic_.rotation=sweep.rotation;
            motion_diagnostic_.corner_travel=sweep.corner_motion;
            motion_diagnostic_.translation_limit=envelope.max_translation;
            motion_diagnostic_.rotation_limit=envelope.max_rotation;
            motion_diagnostic_.corner_limit=envelope.max_corner_motion;
            motion_diagnostic_.available_samples=envelope.max_samples;
            // Diagnostic arithmetic is clamped before integer conversion even
            // for an adversarial but finite out-of-domain requested pose.
            if (std::isfinite(sweep.corner_motion) && sweep.corner_motion>=0)
                motion_diagnostic_.requested_samples=static_cast<std::uint32_t>(std::min(
                    static_cast<double>(UINT32_MAX),std::max(1.0,std::ceil(sweep.corner_motion/envelope.sample_spacing))+1.0));
            return Outcome::Unsupported;
        }
        for (const auto& other:poses) if (&other!=&p && other.shard==p.shard)
            return refuse(Outcome::Invalid,"unique_body_roster",&p);
    }
    std::copy(bodies_.begin(),bodies_.end(),body_backup_.begin());
    for (const auto& p:poses) {auto* b=body(p.shard);b->previous_pose=b->pose;b->pose=p;}
    contact_arrest_count_=0;arrest_candidate_={};arrest_current_count_=0;pending_support_reaction_count_=0;pending_coupling_count_=0;
    rest_wake_count_=0;++rest_call_;
    std::array<RestDrop,OwnerReadback::kBodySlots+kMicrofragmentSlots> rest_drops;
    std::size_t rest_drop_count=0;
    const auto previous_active=rest_status_.active;
    const auto previous_held=rest_status_.held_owner_calls;
    if (supported_rest_mode_ || std::any_of(rest_certificates_.begin(),rest_certificates_.end(),
        [](const RestCertificate& cert){return cert.active;})) validate_rest_certificates(rest_drops,rest_drop_count);
    const auto probes_before=metrics_.relocation_probes;
    for (std::size_t at=0;at<over_envelope_count;++at) {
        const auto pose=body(over_envelope[at])->pose;
        (void)block_owner(over_envelope[at],static_cast<std::int64_t>(std::floor(pose.x)),static_cast<std::int64_t>(std::floor(pose.y)),false);
    }
    if (displacement_block_enabled_) for (std::size_t slot=0;slot<bodies_.size() && slot<block_latches_.size();++slot) {
        const auto& b=bodies_[slot];const auto& latch=block_latches_[slot];
        if (!b.has_body || latch.shard_id!=b.shard.id || latch.tick!=world_->completed_tick_index()+1 ||
            (b.pose.x==b.previous_pose.x && b.pose.y==b.previous_pose.y && b.pose.rotation==b.previous_pose.rotation)) continue;
        if (block_owner(b.shard,static_cast<std::int64_t>(std::floor(b.pose.x)),static_cast<std::int64_t>(std::floor(b.pose.y)),false))
            ++metrics_.displacement_block_latched;
    }
    if (contact_arrest_count_ && close_arrest_overlaps()!=Outcome::Accepted) block_every_moved_owner(0,0);
    motion_diagnostic_={};
    auto result=rebuild_mask(true);
    // Opt-in jam response: a packed contact with no admissible chain arrests
    // its owner at the exact previous accepted pose, then the complete cohort
    // is planned again from scratch under unchanged rules. Bounded retries.
    const auto arrestable=[&]() {
        return result==Outcome::DestinationUnavailable &&
            std::string_view(motion_diagnostic_.predicate)=="contact_chain_destination_unavailable" &&
            motion_diagnostic_.chain_support_proven;
    };
    std::uint32_t last_blocks=contact_arrest_count_;
    for (;;) {
        while (contact_arrest_enabled_ && attached_ && arrestable() &&
               arrest_candidate_.valid && contact_arrest_count_<contact_arrest_limit_) {
            if (arrest_jammed_owner()!=Outcome::Accepted) break;
            const auto closure=close_arrest_overlaps();
            if (closure!=Outcome::Accepted) {result=closure;break;}
            const auto arrests=contact_arrest_count_;
            motion_diagnostic_={};motion_diagnostic_.contact_arrests=arrests;
            result=rebuild_mask(true);
        }
        // A slide pose that the re-plan refused (for any reason) is not
        // admitted: every slid owner takes the existing stop and the cohort is
        // planned once more. Each arrest slides at most once, so this ends.
        if (result==Outcome::Accepted || result==Outcome::Quarantined) break;
        if (blockable_refusal(result)) {
            const auto refused=motion_diagnostic_;
            // The provisional contact history belongs to a pose that is given up.
            clear_motion_contacts();
            const bool spent=metrics_.relocation_probes-probes_before>=kDisplacementBlockBudgets*config_.relocation_probe_budget;
            if (spent || !block_owner(refused.shard,refused.source_x,refused.source_y,false) ||
                close_arrest_overlaps()!=Outcome::Accepted)
                block_every_moved_owner(refused.source_x,refused.source_y);
            const auto blocks=contact_arrest_count_;
            motion_diagnostic_={};motion_diagnostic_.contact_arrests=blocks;
            if (blocks!=last_blocks) {last_blocks=blocks;result=rebuild_mask(true);continue;}
            motion_diagnostic_=refused;break;
        }
        if (!revert_slides()) break;
        const auto closure=close_arrest_overlaps();
        if (closure!=Outcome::Accepted) {result=closure;break;}
        const auto arrests=contact_arrest_count_;
        motion_diagnostic_={};motion_diagnostic_.contact_arrests=arrests;
        result=rebuild_mask(true);
    }
    motion_diagnostic_.contact_arrests=contact_arrest_count_;
    if (result!=Outcome::Accepted && result!=Outcome::Quarantined) {
        restore_contact_arrests();
        std::copy(body_backup_.begin(),body_backup_.end(),bodies_.begin());
        motion_diagnostic_.poses_restored=true;
    } else if (result==Outcome::Accepted) publish_contact_arrests();
    const auto drops=std::span(rest_drops).first(rest_drop_count);
    if (result==Outcome::Accepted) {
        accept_rest_drops(drops);
        if (supported_rest_mode_ || rest_wake_count_) certify_rest_and_publish_wakes();
        // Only an accepted call advances the persistent-jam history.
        arrest_previous_=arrest_current_;arrest_previous_count_=arrest_current_count_;
        arrest_previous_memory_=arrest_current_memory_;arrest_previous_rest_=arrest_current_rest_;
    } else {
        for (const auto& drop:drops) drop.certificate->active=true;
        rest_status_.active=previous_active;
        rest_status_.held_owner_calls=previous_held;
        rest_wake_count_=0;--rest_call_;
    }
    return result;
}

Result Coordinator::accept_motion(std::span<const PoseSample> poses) {
    if (immutable_staged_) {
        immutable_staged_=false;
        const auto staged=accept_motion(poses);
        if (staged.outcome==Outcome::Accepted || quarantined_) return staged;
        clear_motion_contacts();
        flush_staged_immutable();
        return accept_motion(poses);
    }
    if(protected_motion_response_pending_)
        return finish({Outcome::Fenced,{},0,Phase::Suspended,"reciprocal native contact response acknowledgement required"});
    if (microfragment_active() && !micro_cohort_dispatch_)
        return finish({Outcome::Fenced,{},0,Phase::Suspended,
            "active microfragment requires the complete same-frontier mechanical cohort"});
    motion_diagnostic_={};
    const bool continuing=motion_contacts_.applying;
    if (motion_contacts_.pending && !continuing) {
        motion_diagnostic_.valid=true;motion_diagnostic_.stage="contact_continuation";
        motion_diagnostic_.predicate="explicit_constraint_required";describe_motion_contacts();
        return finish({Outcome::Fenced,{},0,Phase::Suspended,"actual excursion contacts require explicit constrained continuation"});
    }
    if (quarantined_) return finish({Outcome::Quarantined});
    if (paused()) return finish({Outcome::Fenced, {}, 0, Phase::Suspended,
        "motion awaits installed geometry or promotion acknowledgement"});
    const auto revision_before=world_material_revision();
    const auto tick_before=world_->completed_tick_index();
    const auto composition_before=accepted_composition_;
    const auto composition_was_current=attached_ && world_->transient_composition_current(composition_before);
    motion_contacts_.staged=false;
    const auto accepted = apply_poses(poses);
    const auto transit_nonce=rubble_transit_stage_nonce_;
    motion_diagnostic_.material_revision_before=revision_before;
    motion_diagnostic_.material_revision_after=world_material_revision();
    motion_diagnostic_.semantic_tick_before=tick_before;
    motion_diagnostic_.semantic_tick_after=world_->completed_tick_index();
    motion_diagnostic_.occupancy_unchanged=composition_was_current &&
        accepted_composition_.world_token==composition_before.world_token &&
        accepted_composition_.revision==composition_before.revision &&
        world_->transient_composition_current(composition_before);
    motion_diagnostic_.precommit_refusal=attached_ && motion_diagnostic_.precommit_refusal &&
        motion_diagnostic_.contact_rolled_back && motion_diagnostic_.poses_restored &&
        !motion_diagnostic_.composition_attempted && !motion_diagnostic_.material_committed &&
        !motion_diagnostic_.occupancy_committed && accepted!=Outcome::Quarantined;
    const auto diagnostic_stage=std::string_view(motion_diagnostic_.stage);
    const auto diagnostic_predicate=std::string_view(motion_diagnostic_.predicate);
    const bool recoverable_contact=
        (diagnostic_stage=="displacement_plan" &&
            (diagnostic_predicate=="no_destination_within_radius" ||
             diagnostic_predicate=="relocation_probe_budget")) ||
        (diagnostic_stage=="protected_motion_claim" &&
            diagnostic_predicate=="live_native_motion_claim");
    motion_diagnostic_.recoverable=motion_diagnostic_.precommit_refusal &&
        motion_diagnostic_.valid && motion_diagnostic_.occupancy_unchanged &&
        recoverable_contact &&
        motion_diagnostic_.material_revision_before==motion_diagnostic_.material_revision_after &&
        motion_diagnostic_.semantic_tick_before==motion_diagnostic_.semantic_tick_after;
    if (accepted==Outcome::Accepted && continuing) {
        clear_motion_contacts();
    } else if (accepted!=Outcome::Accepted) {
        if (!motion_diagnostic_.recoverable || !motion_contacts_.staged) {
            if (continuing) motion_contacts_.blocked=true;
            else if (motion_contacts_.staged) clear_motion_contacts();
        }
        motion_diagnostic_.recoverable=motion_diagnostic_.recoverable && motion_contacts_.pending &&
            motion_contacts_.staged && !motion_contacts_.blocked;
        describe_motion_contacts();
    }
    if (rubble_transit_ && accepted != Outcome::Accepted) discard_rubble_transit();
    if (accepted == Outcome::Quarantined)
        return quarantine({}, "partial substep occupancy application; clocks held");
    if (accepted != Outcome::Accepted) return finish({accepted, {}, 0, Phase::Suspended,
        motion_diagnostic_.valid ? motion_diagnostic_.predicate :
            "actual motion segment refused; no semantic tick advanced"});
    protected_motion_response_pending_=!protected_motion_relocations_.empty() || contact_arrest_count_>0 || rest_wake_count_>0;
    if (rubble_transit_) {
        if (protected_motion_response_pending_) {rubble_transit_await_ack_=true;rubble_transit_accepted_nonce_=transit_nonce;}
        else commit_rubble_transit();
    }
    return finish({Outcome::Accepted, {}, 0, Phase::Active,
        "motion segment occupancy and contact applied; semantic tick unchanged"});
}

Result Coordinator::constrain_motion(std::span<const PoseSample> poses, MotionConstraintPolicy policy,
        std::span<const std::uint64_t> owner_ids) {
    if (microfragment_active())
        return finish({Outcome::Fenced,{},0,Phase::Suspended,
            "microfragment corrective cohort motion is not yet qualified"});
    const auto reject=[&](const char* predicate) {
        motion_diagnostic_={};motion_diagnostic_.valid=true;
        motion_diagnostic_.stage="contact_continuation";motion_diagnostic_.predicate=predicate;
        describe_motion_contacts();
        return finish({Outcome::Fenced,{},0,Phase::Suspended,predicate});
    };
    if (!attached_ || !motion_contacts_.pending || motion_contacts_.blocked || motion_contacts_.applying)
        return reject("current_contact_history_required");
    if (!world_ || quarantined_ || pending_->present || owner_tick_admitted_ ||
        world_->has_failed() || world_->is_tick_in_progress() ||
        world_material_revision()!=motion_contacts_.material_revision ||
        world_->completed_tick_index()!=motion_contacts_.tick ||
        accepted_composition_.world_token!=motion_contacts_.composition.world_token ||
        accepted_composition_.revision!=motion_contacts_.composition.revision ||
        !world_->transient_composition_current(motion_contacts_.composition))
        return reject("contact_history_authority_changed");
    const bool group=policy==MotionConstraintPolicy::PreviousNativePoseGroup;
    if (policy!=MotionConstraintPolicy::PreviousNativePose &&
        policy!=MotionConstraintPolicy::StaticTerrainMonotoneUpward && !group)
        return reject("unknown_constraint_policy");
    if (poses.empty() || poses.size()>OwnerReadback::kBodySlots || poses.size()!=motion_contacts_.actual.size())
        return reject("bounded_constraint_roster_required");
    const auto responsible=motion_contacts_.responsible;
    std::array<Handle,OwnerReadback::kBodySlots> selected{};
    const auto selected_count=group ? owner_ids.size() : std::size_t{1};
    if ((!group && !owner_ids.empty()) || (group && (selected_count<2 || selected_count>selected.size())) ||
        selected_count>motion_contacts_.constrained.size()-motion_contacts_.constrained_count)
        return reject("bounded_constraint_group_required");
    bool includes_responsible=!group;
    if (group) {
        for (std::size_t at=0;at<owner_ids.size();++at) {
            if (!owner_ids[at] || (at && owner_ids[at]<=owner_ids[at-1]))
                return reject("sorted_unique_constraint_owners_required");
            for (const auto& actual:motion_contacts_.actual)
                if (actual.shard.id==owner_ids[at]) selected[at]=actual.shard;
            if (!selected[at].id) return reject("current_constraint_owner_required");
            includes_responsible=includes_responsible || selected[at]==responsible;
        }
    } else selected[0]=responsible;
    if (!includes_responsible) return reject("responsible_constraint_owner_required");
    for (std::size_t member=0;member<selected_count;++member)
        for (std::uint32_t at=0;at<motion_contacts_.constrained_count;++at)
            if (motion_contacts_.constrained[at]==selected[member])
                return reject("constraint_body_already_resolved");
    std::uint64_t serial=0;
    std::array<Handle,OwnerReadback::kBodySlots> seen{};
    std::size_t seen_count=0,found_count=0;
    for (const auto& next:poses) {
        if (std::find(seen.begin(),seen.begin()+seen_count,next.shard)!=seen.begin()+seen_count)
            return reject("unique_constraint_roster_required");
        seen[seen_count++]=next.shard;
        const PoseSample* prior=nullptr;
        for (const auto& actual:motion_contacts_.actual) if (actual.shard==next.shard) {prior=&actual;break;}
        const auto* native=body(next.shard);
        if (!prior || !native || !native->has_body || native->geometry_pending ||
            next.body_generation!=prior->body_generation || next.geometry_revision!=prior->geometry_revision ||
            next.pose_serial<=prior->pose_serial || (serial && next.pose_serial!=serial) ||
            !std::isfinite(next.x) || !std::isfinite(next.y) || !std::isfinite(next.rotation) ||
            !std::isfinite(next.vx) || !std::isfinite(next.vy) || !std::isfinite(next.angular_velocity))
            return reject("new_actual_constraint_roster_required");
        serial=next.pose_serial;
        if (std::find(selected.begin(),selected.begin()+selected_count,next.shard)!=selected.begin()+selected_count) {
            ++found_count;
            const auto& before=native->pose;
            constexpr double epsilon=0.00001;
            if (std::abs(next.x-before.x)>epsilon || std::abs(next.rotation-before.rotation)>epsilon ||
                next.vx!=0 || next.vy!=0 || next.angular_velocity!=0 || next.sleeping)
                return reject("bounded_stopped_constraint_required");
            if (policy==MotionConstraintPolicy::PreviousNativePose || group) {
                if (std::abs(next.y-before.y)>epsilon) return reject("previous_native_constraint_required");
            } else if (next.y>before.y+epsilon || next.y<before.y-config_.max_translation_per_step-epsilon) {
                return reject("bounded_upward_terrain_constraint_required");
            }
        } else if (next.x!=prior->x || next.y!=prior->y || next.rotation!=prior->rotation ||
            next.vx!=prior->vx || next.vy!=prior->vy || next.angular_velocity!=prior->angular_velocity ||
            next.sleeping!=prior->sleeping) return reject("unrelated_actual_pose_changed");
    }
    if (found_count!=selected_count) return reject("complete_constraint_group_required");
    // The complete caller packet has been fenced before contact/private state
    // changes. The same native owner consumes no ordinary actor sample here.
    for (std::size_t at=0;at<selected_count;++at)
        motion_contacts_.constrained[motion_contacts_.constrained_count++]=selected[at];
    motion_contacts_.applying=true;
    const auto result=accept_motion(poses);
    motion_contacts_.applying=false;
    return result;
}

Result Coordinator::begin_owner_world_tick() {
    if (!attached_ || quarantined_ || paused() || protected_motion_response_pending_ || world_->has_failed() ||
        world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index() != last_owner_tick_)
        return finish({Outcome::Fenced, {}, 0, Phase::Suspended,
            "only an idle exact same-World owner may authorize its next native tick"});
    if (microfragment_active() && microfragment_domain()!=Outcome::Accepted)
        return finish({Outcome::Fenced,{},0,Phase::Suspended,
            "microfragment requires its admitted dry material domain"});
    for (const auto& micro:registry_.microfragments()) if (micro.active && (micro.quarantined || !micro.segments_since_tick ||
        micro.segments_since_tick>16 || micro.completed_native_tick!=world_->completed_tick_index() ||
        micro.observation.completed_tick!=world_->completed_tick_index() ||
        micro.observation.physics_step<=micro.last_completed_physics_step))
        return finish({Outcome::Fenced,{},0,Phase::Suspended,
            "microfragment requires actual completed motion and its admitted dry material domain"});
    if (mask_due_ && rebuild_mask(false)!=Outcome::Accepted) return quarantine({},"new geometry mask application failed");
    last_owner_population_ = world_->quantity_ledger().material_cells;
    // The normal material tick consumes pre-existing Fire opportunity claims
    // exactly once. The Coordinator does NOT call World::tick() here.
    world_->object_shard_mutations_->set_external_fire_claims(
        fire_opportunities_, fire_opportunity_tick_);
    begin_acid_tick();
    begin_lava_tick();
    // The live finite-mass census persists across this tick. The owner must
    // refresh it from the same lane before publishing post-tick terrain.
    owner_tick_admitted_ = true;
    return finish({});
}

bool Coordinator::set_structure(StructuralPlan plan) {
    if (!attached_ || !world_ || paused() || quarantined_ || world_->has_failed() ||
        owner_tick_admitted_ || world_->is_tick_in_progress() || plan.joins.size() > StructuralPlan::kMaxJoins ||
        plan.regions.size() > StructuralPlan::kMaxRegions) return false;
    const auto b = config_.world_bounds;
    for (const auto& r : plan.regions) if (!r.box.width || !r.box.height ||
        !resident(r.box.x,r.box.y) || !resident(r.box.x+r.box.width-1,r.box.y+r.box.height-1)) return false;
    beside_.wait();
    check_joins();
    auto retired = retired_joins_;
    for (const auto& old : structure_.joins) {
        const auto retained = std::find_if(plan.joins.begin(),plan.joins.end(),[&](const auto& j) {
            return old.id == j.id && old.ma == j.ma && old.mb == j.mb && old.ax == j.ax &&
                old.ay == j.ay && old.bx == j.bx && old.by == j.by;
        });
        if ((old.retired || retained == plan.joins.end()) &&
            std::find(retired.begin(),retired.end(),old.id) == retired.end()) retired.push_back(old.id);
    }
    // Bound the tombstones to one attachment. Resetting a start is an
    // intentional reconstruction and creates a new coordinator.
    if (retired.size() > 4096U) return false;
    for (auto& j : plan.joins)
        j.retired = std::find(retired.begin(),retired.end(),j.id) != retired.end();
    plan.compile(b,[this](auto x,auto y) {return world_->stored_material(x,y);});
    std::vector<std::uint32_t> endpoints;
    endpoints.reserve(plan.joins.size()*2U);
    for (const auto& j : plan.joins) if (!j.missing && !j.retired) {
        endpoints.push_back(plan.index(j.ax,j.ay)); endpoints.push_back(plan.index(j.bx,j.by));
    }
    world_->object_shard_mutations_->watch_endpoints(std::move(endpoints));
    // Initial attachment already seeded the journal. Editing only body,
    // transfer or yield settings never needs a new connectivity census.
    const bool reseed = admission_calls_ && (plan.marks != structure_.marks || plan.joins.size() != structure_.joins.size());
    if (reseed && !structure_.marks.empty() && !plan.marks.empty()) {
        for (std::uint32_t at=0; at<plan.marks.size(); ++at)
            if (structure_.marks[at]!=plan.marks[at]) discovery_->disturb(at);
    }
    structure_ = std::move(plan); retired_joins_ = std::move(retired);
    last_event_ = {}; impact_cells_.clear(); impact_cells_.reserve(kMaximumEditCells);
    discovery_->configure_structure(structure_.empty() ? nullptr : &structure_,reseed);
    // Only Apply can change arbitrary boundaries. Reseed existing solids
    // once here. Runtime cuts use the mutation journal and local walks.
    if (reseed) {
        for (auto y=b.y; y<b.y+b.height; ++y) for (auto x=b.x; x<b.x+b.width; ++x)
            if (discovery_->coheres(world_->stored_material(x,y))) world_->object_shard_mutations_->requeue(x,y);
        admission_ = {}; admission_resource_valid_ = false; survey_now_ = true;
    }
    if (strength_) set_strength(true);
    return true;
}

bool Coordinator::rooted(std::int64_t x,std::int64_t y) const noexcept {
    if (!resident(x,y)) return false;
    const auto b = config_.world_bounds;
    const auto part = discovery_->part_of(static_cast<std::uint32_t>((y-b.y)*b.width+x-b.x));
    return part != ComponentDiscovery::kNone && discovery_->candidate(part).reason == AdmissionReason::UnknownBoundary;
}

void Coordinator::retire_join(std::size_t index,StructuralCause cause) {
    auto& j = structure_.joins[index];
    j.retired = true;
    if (!j.active) return;
    j.active = false;
    last_event_ = {cause,j.bx,j.by,last_owner_tick_,index,0.F,j.load};
    j.load = 0.F;
    if (!j.values.fixed && !structure_.tied(j.bx,j.by)) {
        const auto at = structure_.index(j.bx,j.by);
        structure_.marks[at] &= StructuralPlan::kIsland;
        discovery_->withdraw_root(at);
        survey_now_ = true;
    }
    if (strength_) strain_.reroute();
}

void Coordinator::check_joins() {
    if (structure_.joins.empty() || !world_->object_shard_mutations_->endpoint_loss()) return;
    beside_.wait();
    auto& watch = *world_->object_shard_mutations_;
    for (std::size_t i=0; i<structure_.joins.size(); ++i) {
        auto& j = structure_.joins[i];
        if (!j.retired && (watch.endpoint_lost(structure_.index(j.ax,j.ay)) || watch.endpoint_lost(structure_.index(j.bx,j.by)))) {
            j.missing = true;
            retire_join(i,StructuralCause::Support);
        }
    }
    watch.consumed_loss();
}

bool Coordinator::cut_join(const std::string& id) {
    if (!attached_ || paused() || owner_tick_admitted_ || quarantined_ || world_->has_failed() || world_->is_tick_in_progress()) return false;
    beside_.wait();
    check_joins();
    for (std::size_t i=0; i<structure_.joins.size(); ++i) if (structure_.joins[i].id == id && structure_.joins[i].active) {
        retire_join(i,StructuralCause::Support);
        return true;
    }
    return false;
}

void Coordinator::publish_loads() {
    if (structure_.empty()) return;
    for (const auto& t : strain_.tie_loads()) {
        auto& j = structure_.joins[t.join];
        if (!j.active) continue;
        j.load = t.load; j.limit = t.limit; j.stress = t.stress;
        if (t.stress > 1.F) retire_join(t.join,StructuralCause::Overload);
    }
    if (!strain_.fractures().empty()) {
        const auto& f = strain_.fractures().front();
        last_event_ = {StructuralCause::Overload,f.x,f.y,last_owner_tick_};
    }
}

bool Coordinator::impact(std::int64_t x,std::int64_t y,double speed,double mass) {
    if (!strength_ || structure_.empty() || paused() || owner_tick_admitted_ || quarantined_ ||
        world_->has_failed() || world_->is_tick_in_progress() || !std::isfinite(speed) || !std::isfinite(mass) ||
        speed <= 0 || speed > 1.e6 || mass <= 0 || mass > 1.e9 || !resident(x,y)) return false;
    // The Workbench supplies one third of the stopped mass at each of
    // three probes below the padded carrier. Resolve the upper surface.
    auto top = y - 4;
    while (top <= y && (!resident(x,top) || !discovery_->coheres(world_->stored_material(x,top)))) ++top;
    if (top > y) return false;
    const auto m = world_->stored_material(x,top);
    const auto values = structure_.resolve(x,top,m);
    if (speed < values.impact_threshold || values.impact_transfer <= 0.F) return false;
    const auto force = static_cast<float>(mass * speed * 0.077 * values.impact_transfer);
    strain_strike(x,top,force);
    if (!values.impact_authored || force <= strain_strength(m) * values.strength * 8.F ||
        impact_cells_.size() + 64U > kMaximumEditCells) return true;
    // Local punching failure is independent of static redistribution.
    // Stop at a gap or another material. The ordinary sever transaction
    // still validates and accounts for every target before removal.
    const auto before = impact_cells_.size();
    for (auto col=x-4; col<x+4; ++col) for (auto row=top; row<top+8; ++row) {
        if (!resident(col,row) || world_->stored_material(col,row) != m) break;
        const auto v = structure_.resolve(col,row,m);
        if (!v.impact_authored || speed < v.impact_threshold ||
            mass * speed * 0.077 * v.impact_transfer <= strain_strength(m)*v.strength*8.F) break;
        impact_cells_.emplace_back(col,row);
    }
    if (impact_cells_.size() != before)
        last_event_ = {StructuralCause::Impact,x,top,last_owner_tick_,SIZE_MAX,static_cast<float>(speed),force};
    return true;
}

void Coordinator::set_strength(bool on) {
    beside_.wait();
    strength_=on && attached_;
    if (world_ && world_->object_shard_mutations_) world_->object_shard_mutations_->watch_loads(strength_);
    if (!strength_) {strain_=StrainField{};strain_rows_.clear();strain_bodies_.clear();return;}
    const auto b=config_.world_bounds;
    strain_.configure(b.x,b.y,b.width,b.height,structure_.empty() ? nullptr : &structure_);strain_.settle(kStrainSettles);
    const auto blocks=static_cast<std::size_t>((b.width+7)/8)*static_cast<std::size_t>((b.height+7)/8);
    strain_bodies_.clear(); next_bodies_.clear();
    strain_bodies_.reserve(blocks); next_bodies_.reserve(blocks);
    strain_counts_.assign(blocks,0); next_counts_.assign(blocks,0);
    strain_rows_.assign(static_cast<std::size_t>((b.width+63)/64)*static_cast<std::size_t>((b.height+63)/64),{});
    answer_strain();
}

std::vector<std::pair<std::int64_t,std::int64_t>> Coordinator::oversize_seams() const {
    std::vector<std::pair<std::int64_t,std::int64_t>> out;
    if (!strength_ || quarantined_ || admission_.refused_geometry==0 || !discovery_->complete()) return out;
    // A piece may turn and still has to fit, so the parts are made a good deal smaller than the most there can be.
    const auto side=static_cast<std::uint32_t>(std::sqrt(static_cast<double>(config_.limits.max_area)))*3U/4U;
    std::vector<std::uint32_t> cells;const auto b=config_.world_bounds;
    for (const auto root:discovery_->roots()) {
        const auto reason=discovery_->candidate(root).reason;
        if (reason==AdmissionReason::ComponentCells || reason==AdmissionReason::BoundingBox || reason==AdmissionReason::ShapeLimit)
            discovery_->seams(root,side,cells);
        if (cells.size()>=kMaximumEditCells) break;
    }
    if (cells.size()>kMaximumEditCells) cells.resize(kMaximumEditCells);
    out.reserve(cells.size());
    for (const auto at:cells) out.push_back({b.x+static_cast<std::int64_t>(at%b.width),b.y+static_cast<std::int64_t>(at/b.width)});
    return out;
}

// What changed since the last answer: structure, by comparing rows of hard cells; loose
// matter, wherever a chunk is awake; and pieces, where they lie now and where they lay.
void Coordinator::answer_strain() {
    check_joins();
    // The rest of an answer under way is worked out beside the next turns, a part each, and
    // published on the turn it always was, however fast the helper is.
    if (strain_.busy()) {
        beside_.wait();
        if (strain_.judged()) {strain_.publish();publish_loads();} else beside_.start([this] {strain_.work();});
        return;
    }
    if (strain_.answers()!=0 && world_->completed_tick_index()%kStrainEvery!=0) return;
    const auto b=config_.world_bounds;const auto columns=static_cast<std::size_t>((b.width+63)/64);
    for (std::size_t tile=0;tile<strain_rows_.size();++tile) {
        const auto tx=b.x+static_cast<std::int64_t>(tile%columns)*64,ty=b.y+static_cast<std::int64_t>(tile/columns)*64;
        const auto& rows=tile_rows_[tile]; // Kept by the terrain, which has just looked.
        if (rows==strain_rows_[tile]) continue;
        for (std::size_t y=0;y<64;++y)
            for (auto changed=rows[y]^strain_rows_[tile][y];changed!=0;) {
                const auto byte=std::countr_zero(changed)/8;strain_.touch(tx+byte*8,ty+static_cast<std::int64_t>(y));changed&=~(std::uint64_t{0xff}<<(byte*8));
            }
        strain_rows_[tile]=rows;
    }
    // Keep the existing solve cadence, including leverage, settling and
    // residual blows. Skip a block read only when BOTH inputs are unchanged.
    auto& journal=*world_->object_shard_mutations_;
    bool awake=false;
    const auto wide=static_cast<std::uint32_t>((b.width+7)/8);
    world_->masked_blocks({b.x,b.y,b.width,b.height},next_bodies_,next_counts_);
    const auto check=[&](std::uint32_t at) {
        const auto x=b.x+(at%wide)*8, y=b.y+(at/wide)*8;
        const auto before=strain_counts_[at], after=next_counts_[at];
        if ((before&0x7fU)!=(after&0x7fU)) journal.moved_load(at);
        // A corner of a body by itself never woke sleeping legacy terrain.
        // Retain its new weight for the next actual read, even after it leaves.
        if (structure_.empty() && ((before|after)&0x80U)==0U) return;
        awake=true;
        if (journal.take_load(x,y)) strain_.touch(x,y);
    };
    for (const auto at:next_bodies_) if (!strain_counts_[at]) check(at);
    for (const auto at:strain_bodies_) {
        check(at);
        strain_counts_[at]=0;
    }
    strain_bodies_.swap(next_bodies_); strain_counts_.swap(next_counts_);
    world_->awake_blocks([&](std::int64_t x,std::int64_t y) {
        if (x<b.x || y<b.y || x>=b.x+b.width || y>=b.y+b.height) return;
        awake=true;
        if (journal.take_load(x,y)) strain_.touch(x,y);
    });
    if (strain_.answers()!=0 && !awake && !strain_.waiting()) return;
    const auto read=[&](std::int64_t x,std::int64_t y,std::array<Material,64>& cells) {return world_->strain_block(x,y,cells);};
    if (strain_.answers()==0) {strain_.answer(read);publish_loads();return;}
    strain_.begin(read,[this](std::size_t jobs,const std::function<void(std::size_t)>& some) {
        auto work=[&](std::size_t job) noexcept {some(job);};
        share(jobs,work);
    });
    beside_.start([this] {strain_.work();});
}

Result Coordinator::after_owner_world_tick(std::span<const PoseSample> poses) {
    if (!world_) return finish({Outcome::Retired,{},0,Phase::Retired,"World attachment retired"});
    if (attached_ && owner_tick_admitted_)
        world_->object_shard_mutations_->set_external_fire_claims({}, 0);
    if (!attached_) return finish({Outcome::Unsupported, {}, 0, Phase::Suspended,
        "only the owner-local attachment accepts external World ticks"});
    if (quarantined_ || world_->has_failed() || world_->is_tick_in_progress())
        return finish({Outcome::Quarantined});
    if (!owner_tick_admitted_ || world_->completed_tick_index() != last_owner_tick_ + 1)
        return finish({Outcome::Stale, {}, 0, Phase::Suspended,
            "an exact single native owner tick is required"});
    if (paused()) return finish({Outcome::Fenced, {}, 0, Phase::Suspended,
        "physics/geometry owner barrier cannot be bypassed by a World tick"});
    // Actual physics segments have already been applied through accept_motion.
    // An empty batch does NOT manufacture a zero-motion receipt for active RIDs.
    const auto accepted = poses.empty() && std::any_of(bodies_.begin(), bodies_.end(),
        [](const auto& b) { return b.has_body; }) ? Outcome::Accepted : apply_poses(poses);
    if (accepted != Outcome::Accepted)
        return accepted == Outcome::Quarantined
            ? quarantine({}, "owner post-tick motion occupancy partial")
            : finish({accepted, {}, 0, Phase::Suspended});
    // No second tick occurs here; world material laws (including Water)
    // executed once in CyberNativeCellWorld::simulation_tick().
    const auto current = world_->quantity_ledger().material_cells;
    for (std::size_t m = 1; m < kQuantityMaterialSlots; ++m)
        accounting_.world_tick_delta[m] += static_cast<std::int64_t>(current[m]) -
            static_cast<std::int64_t>(last_owner_population_[m]);
    last_owner_population_ = current;
    last_owner_tick_ = world_->completed_tick_index();
    metrics_.swift_ns+=world_->swift_ns_;
    metrics_.head_flow_ns+=world_->head_flow_ns_;
    metrics_.growth_ns+=world_->growth_ns_;
    for (auto& micro:registry_.microfragments_) if (micro.active) {
        micro.completed_native_tick=last_owner_tick_;
        micro.last_completed_physics_step=micro.observation.physics_step;
        micro.segments_since_tick=0;
    }
    owner_tick_admitted_ = false;
    ++metrics_.steps;
    try {
        advance_lava();
        advance_acid();
        automatic_ingress();
        if (quarantined_) return last_result_;
        advance_chemistry();
        advance_products_and_exchange();
        if (speck_pace_!=0 && last_owner_tick_%speck_pace_==0) shatter_specks();
        if (quarantined_) return last_result_;
        rebuild_terrain(true);
        // Resolve uncertain joints now. A real split is never batched, and
        // does not pull forward unrelated losses elsewhere. Only intact
        // pieces share the cost of the next roster update.
        std::uint32_t dirty=0;
        for (auto& shard:registry_.shards_) if (shard.owns_inventory() && shard.geometry_dirty())
            if (shard.count_islands(registry_.scratch_)==1) ++dirty;
        const bool together=geometry_together_ && dirty<=kGeometryCompany;
        bool all_wait=together && geometry_pace_!=0;
        for (const auto& shard : registry_.shards())
            if (all_wait && shard.owns_inventory() && shard.geometry_dirty() && shard.known_islands_==1) all_wait=geometry_may_wait(shard);
        for (const auto& shard : registry_.shards())
            if (shard.owns_inventory() && shard.geometry_dirty()) {
                if (shard.known_islands_==1 && (together ? all_wait : geometry_may_wait(shard))) {++metrics_.geometry_deferrals;continue;}
                const auto previous_mass=shard.geometry().mass;
                const auto result = registry_.rebuild_geometry(shard.handle(), last_owner_tick_);
                if (result != Outcome::Accepted) return quarantine(shard.handle(),
                    "owner geometry rebuild capacity; inventory retained");
                preserve_material_point_velocity(shard.handle(),previous_mass);
                if (auto* b = body(shard.handle())) {
                    geometry_waits_[static_cast<std::size_t>(b-bodies_.data())].waiting=false;
                    b->geometry_pending = b->has_body;
                    b->geometry_pending_tick = last_owner_tick_;
                    b->geometry_pending_ns = b->geometry_pending ? now_ns() : 0;
                }
            }
    } catch (...) {
        return quarantine({}, "owner post-tick shard service failed");
    }
    return finish({});
}

// Whether this piece's losses are still small and recent enough to be covered
// together with the next ones.
bool Coordinator::geometry_may_wait(const Shard& shard) noexcept {
    if (!geometry_pace_ || !attached_) return false;
    const auto* physical=body(shard.handle());
    if (!physical || !physical->has_body || physical->geometry_pending || shard.phase()!=Phase::Active) return false;
    auto& wait=geometry_waits_[static_cast<std::size_t>(physical-bodies_.data())];
    const auto left=shard.counts().structural;
    if (wait.shard_id!=shard.handle().id) wait={shard.handle().id,0,0,false};
    if (!wait.waiting) {
        // The cover in force knows how many cells it was built for.
        wait.waiting=true;wait.since=last_owner_tick_;wait.covered=static_cast<std::uint32_t>(std::llround(shard.geometry().mass.mass));
    }
    if (left>=64U && wait.covered>=left && wait.covered-left<=geometry_nibble(left) && last_owner_tick_-wait.since<geometry_pace_) return true;
    wait.waiting=false;
    return false;
}

std::uint16_t Coordinator::body_occupancy_id(Handle handle) const noexcept {
    const auto* current=body(handle);
    if(!current || !current->has_body) return 0;
    const auto index=static_cast<std::size_t>(current-bodies_.data());
    if(index>=OwnerReadback::kBodySlots)return 0;
    return static_cast<std::uint16_t>(kFirstMutableBodyId+index);
}

Result Coordinator::set_protected_motion_claims(
    std::span<const ProtectedMotionClaim> claims) {
    if (!attached_) return finish({Outcome::Unsupported});
    if (paused() || protected_motion_response_pending_ || world_->has_failed() || world_->is_tick_in_progress())
        return finish({Outcome::Fenced});
    if (claims.size()>kProtectedMotionClaimCapacity || claims.size()>protected_motion_claims_.capacity())
        return finish({Outcome::Capacity});
    for (std::size_t i=0;i<claims.size();++i) {
        const auto& claim=claims[i];
        if (!claim.serial || !resident(claim.x,claim.y) ||
            inspect_world(claim.x,claim.y)!=claim.payload ||
            (claim.relocatable && (!claim.witness.available() ||
                world_->stored_mutation_witness(claim.x,claim.y)!=claim.witness ||
                claim.velocity_qx < -2048 || claim.velocity_qx>2048 ||
                claim.velocity_qy < -2048 || claim.velocity_qy>2048 ||
                claim.velocity_residual < -7 || claim.velocity_residual>7 ||
                15LL*claim.velocity_qy+claim.velocity_residual < -30720 ||
                15LL*claim.velocity_qy+claim.velocity_residual > 30720)) ||
            (i && std::pair{claims[i-1].y,claims[i-1].x}>=std::pair{claim.y,claim.x}))
            return finish({Outcome::Stale,{},0,Phase::Suspended,
                "native motion claims must be current, unique and row-major ordered"});
    }
    protected_motion_serial_scratch_.clear();
    for(const auto& claim:claims) protected_motion_serial_scratch_.push_back(claim.serial);
    std::sort(protected_motion_serial_scratch_.begin(),protected_motion_serial_scratch_.end());
    if(std::adjacent_find(protected_motion_serial_scratch_.begin(),protected_motion_serial_scratch_.end())!=protected_motion_serial_scratch_.end())
        return finish({Outcome::Stale,{},0,Phase::Suspended,"native motion claim identities must be unique"});
    bool geometry_changed=claims.size()!=protected_motion_claims_.size();
    for(std::size_t i=0;i<claims.size() && !geometry_changed;++i)
        geometry_changed=claims[i].x!=protected_motion_claims_[i].x ||
            claims[i].y!=protected_motion_claims_[i].y || claims[i].relocatable!=protected_motion_claims_[i].relocatable;
    if(geometry_changed && protected_claim_geometry_revision_==UINT64_MAX)
        return quarantine({},"native claim geometry revision exhausted");
    protected_motion_claims_.assign(claims.begin(),claims.end());
    if(geometry_changed) ++protected_claim_geometry_revision_;
    rebuild_terrain();
    return finish({});
}

Result Coordinator::acknowledge_protected_motion_response(std::span<const PoseSample> poses,
        std::span<const MicrofragmentObservation> compact) {
    const auto refuse=[&](const char* detail){return finish({Outcome::Stale,{},0,Phase::Suspended,detail});};
    if(!attached_ || !protected_motion_response_pending_ ||
        (protected_motion_relocations_.empty() && !contact_arrest_count_ && !rest_wake_count_) ||
        quarantined_ || world_->has_failed() || world_->is_tick_in_progress() ||
        !world_->transient_composition_current(accepted_composition_))
        return refuse("current committed native contact required");
    std::size_t required=0;
    for(const auto& b:bodies_) if(b.has_body) ++required;
    if(poses.size()!=required || poses.size()>OwnerReadback::kBodySlots) return refuse("complete response roster required");
    std::array<Handle,OwnerReadback::kBodySlots> seen{};
    std::size_t seen_count=0;
    std::uint64_t serial=0;
    for(const auto& pose:poses) {
        const auto* current=body(pose.shard);
        if(!current || !current->has_body || current->geometry_pending ||
            std::find(seen.begin(),seen.begin()+static_cast<std::ptrdiff_t>(seen_count),pose.shard)!=seen.begin()+static_cast<std::ptrdiff_t>(seen_count))
            return refuse("current unique response owner required");
        seen[seen_count++]=pose.shard;
        auto expected=current->pose;
        for(const auto& response:protected_motion_responses()) if(response.before.shard==pose.shard) expected=response.after;
        if(pose.body_generation!=expected.body_generation || pose.geometry_revision!=expected.geometry_revision ||
            pose.pose_serial<=current->pose.pose_serial || (serial && serial!=pose.pose_serial) ||
            pose.x!=expected.x || pose.y!=expected.y || pose.rotation!=expected.rotation ||
            pose.vx!=expected.vx || pose.vy!=expected.vy || pose.angular_velocity!=expected.angular_velocity ||
            pose.sleeping!=expected.sleeping)
            return refuse("exact response readback required");
        serial=pose.pose_serial;
    }
    if(compact.size()!=registry_.microfragment_count() || compact.size()>kMicrofragmentSlots)
        return refuse("complete compact response roster required");
    std::array<std::uint32_t,kMicrofragmentSlots> compact_slots{};
    for(std::size_t index=0;index<compact.size();++index) {
        const auto& observation=compact[index];std::uint32_t slot=0;
        while(slot<kMicrofragmentSlots && (!registry_.microfragments_[slot].active ||
            registry_.microfragments_[slot].observation.resource!=observation.resource))++slot;
        if(slot==kMicrofragmentSlots || std::find(compact_slots.begin(),compact_slots.begin()+static_cast<std::ptrdiff_t>(index),slot)!=
            compact_slots.begin()+static_cast<std::ptrdiff_t>(index)) return refuse("current unique compact response owner required");
        compact_slots[index]=slot;auto expected=registry_.microfragments_[slot].observation;
        for(const auto& response:protected_motion_responses()) if(response.compact_slot==slot) expected=response.compact_after;
        if(observation!=expected) return refuse("exact compact response readback required");
    }
    for(const auto& relocation:protected_motion_relocations_) {
        if(inspect_world(relocation.to_x,relocation.to_y)!=relocation.claim.payload ||
            world_->stored_mutation_witness(relocation.to_x,relocation.to_y)!=relocation.destination_witness ||
            world_->transient_obstacle_at(relocation.to_x,relocation.to_y)!=0)
            return refuse("native contact custody changed before acknowledgement");
    }
    for(const auto& pose:poses) body(pose.shard)->pose=pose;
    for(std::size_t index=0;index<compact.size();++index)registry_.microfragments_[compact_slots[index]].observation=compact[index];
    protected_motion_response_pending_=false;
    if(rubble_transit_await_ack_) {
        if(rubble_transit_accepted_nonce_==rubble_transit_stage_nonce_) commit_rubble_transit();
        else {++rubble_transit_metrics_.stale_commits;discard_rubble_transit();}
    }
    return finish({Outcome::Accepted,{},0,Phase::Active,"reciprocal contact response acknowledged at unchanged pose and time"});
}

Result Coordinator::apply_native_boundary_response(std::span<const PoseSample> before,
        std::span<const PoseSample> after,std::span<const MicrofragmentObservation> micro_before,
        std::span<const MicrofragmentObservation> micro_after) {
    const auto refuse=[&](const char* detail){return finish({Outcome::Fenced,{},0,Phase::Suspended,detail});};
    if(!attached_ || quarantined_ || protected_motion_response_pending_ || !owner_tick_admitted_ ||
        !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        world_->completed_tick_index()!=last_owner_tick_+1 || (before.empty() && micro_before.empty()) ||
        before.size()!=after.size() || before.size()>OwnerReadback::kBodySlots ||
        micro_before.size()!=micro_after.size() || micro_before.size()>kMicrofragmentSlots)
        return refuse("same completed native boundary required");
    for(std::size_t i=0;i<before.size();++i) {
        const auto* current=body(before[i].shard);
        if(!current || !current->has_body || current->geometry_pending || current->pose!=before[i])
            return refuse("exact native boundary response origin required");
        for(std::size_t j=0;j<i;++j) if(before[j].shard==before[i].shard)
            return refuse("unique native boundary response owner required");
        auto expected=before[i];expected.vx=after[i].vx;expected.vy=after[i].vy;
        expected.angular_velocity=after[i].angular_velocity;expected.sleeping=after[i].sleeping;
        if(after[i]!=expected || !std::isfinite(after[i].vx) || !std::isfinite(after[i].vy) ||
            !std::isfinite(after[i].angular_velocity) || after[i].sleeping)
            return refuse("finite velocity-only native boundary response required");
    }
    std::array<std::size_t,kMicrofragmentSlots> micro_indices{};
    for(std::size_t i=0;i<micro_before.size();++i) {
        std::size_t slot=0;
        while(slot<registry_.microfragments_.size() &&
            registry_.microfragments_[slot].observation.resource!=micro_before[i].resource) ++slot;
        if(slot==registry_.microfragments_.size()) return refuse("native boundary compact resource required");
        const auto& current=registry_.microfragments_[slot];
        if(!current.active || current.quarantined || current.retirement_pending || current.observation!=micro_before[i])
            return refuse("exact native boundary compact origin required");
        for(std::size_t j=0;j<i;++j) if(micro_indices[j]==slot)
            return refuse("unique native boundary compact owner required");
        micro_indices[i]=slot;
        auto expected=micro_before[i];expected.vx=micro_after[i].vx;expected.vy=micro_after[i].vy;
        expected.angular_velocity=micro_after[i].angular_velocity;expected.sleeping=micro_after[i].sleeping;
        if(micro_after[i]!=expected || !std::isfinite(micro_after[i].vx) || !std::isfinite(micro_after[i].vy) ||
            !std::isfinite(micro_after[i].angular_velocity) || micro_after[i].sleeping)
            return refuse("finite velocity-only compact boundary response required");
    }
    for(const auto& pose:after) body(pose.shard)->pose=pose;
    for(std::size_t i=0;i<micro_after.size();++i) registry_.microfragments_[micro_indices[i]].observation=micro_after[i];
    return finish({Outcome::Accepted,{},0,Phase::Active,"native boundary reciprocal response recorded without additional time"});
}

Result Coordinator::stage_immutable_occupancy(
    std::span<const World::TransientCompositionCell> cells) {
    if (!attached_ || paused() || world_->has_failed() || world_->is_tick_in_progress() || cells.size() > immutable_occupancy_.capacity() ||
        microfragment_active() || quarantined_ || motion_contacts_.pending || protected_motion_response_pending_ || !protected_motion_claims_.empty())
        return set_immutable_occupancy(cells);
    for (std::size_t i=0;i<cells.size();++i) {
        const auto& cell=cells[i];
        if (cell.body_id==0 || cell.body_id>=kFirstMutableBodyId || !resident(cell.x,cell.y) ||
            (i && std::pair{cells[i-1].y,cells[i-1].x}>=std::pair{cell.y,cell.x})) return set_immutable_occupancy(cells);
    }
    if (composed_material_revision_==world_material_revision() && world_->transient_composition_current(accepted_composition_) &&
        cells.size()==immutable_occupancy_.size() && std::equal(cells.begin(),cells.end(),immutable_occupancy_.begin(),[](const auto& a,const auto& b) {
            return a.x==b.x && a.y==b.y && a.body_id==b.body_id;})) {++metrics_.composed_reuses;return finish({});}
    // A World tick can leave movable material under a piece (a landing droplet).
    // The old sequence moved it out at the OLD pose first; keep that order then.
    if (!accepted_plan_current()) {
        const auto b=config_.world_bounds;
        entry_material_.resize(accepted_edit_occupancy_.size());
        // Every covered cell, in lots for the World's idle workers.
        constexpr std::size_t kLot=16384;
        std::atomic<bool> loose{false};
        auto look=[&](std::size_t job) noexcept {
            const auto first=job*kLot,count=std::min(kLot,accepted_edit_occupancy_.size()-first);
            world_->read_materials(std::span<const std::uint32_t>(accepted_edit_occupancy_).subspan(first,count),{b.x,b.y,b.width,b.height},entry_material_.data()+first);
            for (auto i=first;i<first+count;++i) {
                const auto material=static_cast<Material>(entry_material_[i]);
                if (material!=Material::Empty && !MaterialRules::is_hard_surface(material)) {loose.store(true,std::memory_order_relaxed);return;}
            }
        };
        share((accepted_edit_occupancy_.size()+kLot-1)/kLot,look);
        if (loose.load(std::memory_order_relaxed)) return set_immutable_occupancy(cells);
    }
    immutable_occupancy_backup_.assign(immutable_occupancy_.begin(), immutable_occupancy_.end());
    immutable_occupancy_.assign(cells.begin(), cells.end());
    immutable_staged_=immutable_fresh_=true;
    return finish({});
}
// A refused motion must leave exactly the old sequence's state: the new actor
// roster composed with the restored pieces, then the refusal itself.
void Coordinator::flush_staged_immutable() {
    immutable_staged_=false;
    if (rebuild_mask(false)!=Outcome::Accepted) (void)quarantine({}, "immutable/mutable occupancy partially applied");
}
Result Coordinator::set_immutable_occupancy(
    std::span<const World::TransientCompositionCell> cells) {
    if (!attached_) return finish({Outcome::Unsupported});
    if (paused() || world_->has_failed() || world_->is_tick_in_progress())
        return finish({Outcome::Fenced});
    if (cells.size() > immutable_occupancy_.capacity())
        return finish({Outcome::Capacity});
    for (std::size_t i=0;i<cells.size();++i) {
        const auto& cell=cells[i];
        if (microfragment_active() && cell.body_id<=kMicrofragmentBodyId &&
            cell.body_id>kMicrofragmentBodyId-kMicrofragmentSlots &&
            registry_.microfragments_[kMicrofragmentBodyId-cell.body_id].active)
            return finish({Outcome::Capacity,{},0,Phase::Suspended,"experimental microfragment mask ID is occupied"});
        if (cell.body_id==0 || cell.body_id>=kFirstMutableBodyId ||
            (i && std::pair{cells[i-1].y,cells[i-1].x}>=std::pair{cell.y,cell.x}))
            return finish({Outcome::Invalid,{},0,Phase::Suspended,
                "immutable roster must be ordered and outside the mutable ID range"});
    }
    // Every admitted pose/geometry change reaches rebuild_mask before its
    // owner barrier opens. The actual native receipt additionally expires on
    // World tick, clear/set, retirement and replacement. A World mutation
    // witness prevents an unchanged roster from hiding new material overlap.
    if (!world_->object_shard_mutations_->exhausted() &&
        composed_material_revision_==world_material_revision() &&
        world_->transient_composition_current(accepted_composition_) &&
        cells.size()==immutable_occupancy_.size() &&
        std::equal(cells.begin(),cells.end(),immutable_occupancy_.begin(),[](const auto& a,const auto& b) {
            return a.x==b.x && a.y==b.y && a.body_id==b.body_id;
        })) {
        ++metrics_.composed_reuses;
        return finish({});
    }
    immutable_occupancy_backup_.assign(immutable_occupancy_.begin(), immutable_occupancy_.end());
    immutable_occupancy_.assign(cells.begin(), cells.end());
    // Workbench supplies sorted values with body IDs strictly below the
    // reserved mutable range. The World composer checks all coordinates,
    // collisions, capacity and receipt identity without modifying on refusal.
    const auto verdict = rebuild_mask(false);
    if (verdict != Outcome::Accepted) {
        immutable_occupancy_.swap(immutable_occupancy_backup_);
        if (verdict==Outcome::Quarantined)
            return quarantine({}, "immutable/mutable occupancy partially applied");
        return finish({verdict,{},0,Phase::Suspended,
            "immutable/mutable occupancy refused before material mutation"});
    }
    return finish({});
}

bool Coordinator::can_detach() const noexcept {
    if (!attached_ || !world_ || pending_->present || native_edit_pending() || owner_tick_admitted_ ||
        registry_.fragment_hold().stage!=FragmentHoldStage::Empty || microfragment_active() ||
        world_->is_tick_in_progress()) return false;
    for (const auto& shard:registry_.shards())
        if (shard.owns_inventory() || (shard.phase()!=Phase::Empty && shard.phase()!=Phase::Retired))
            return false;
    return true;
}

Result Coordinator::detach() {
    if (!can_detach()) return finish({Outcome::Fenced,{},0,Phase::Suspended,
        "live owned or prepared inventory requires explicit whole-World disposal"});
    const auto receipt=world_->compose_transient_obstacles(immutable_occupancy_,{},kFirstMutableBodyId);
    if (receipt.outcome!=World::TransientCompositionOutcome::Applied)
        return finish({Outcome::Fenced,{},0,Phase::Suspended,"retirement occupancy refused"});
    world_->object_shard_mutations_.reset();
    world_=nullptr;
    return finish({Outcome::Retired,{},0,Phase::Retired,"empty attachment retired; World inventory retained"});
}

Result Coordinator::step(std::span<const PoseSample> poses) {
    if (attached_) return finish({Outcome::Unsupported, {}, 0, Phase::Suspended,
        "ordinary World must be ticked only by CyberSimulationWorker"});
    if (quarantined_) return finish({Outcome::Quarantined});
    if (paused()) {
        ++metrics_.paused_calls;
        auto waiting=pending_->present ? pending_->shard : Handle{};
        if (!waiting.id) for (const auto& b:bodies_) if (b.geometry_pending) {waiting=b.shard;break;}
        if (++pause_calls_>config_.max_pause_calls) return quarantine(waiting,"bounded main-thread barrier deadline expired");
        return finish({Outcome::Fenced,waiting,pending_->present ? pending_->transaction : 0,Phase::Suspended,"awaiting installed-content/activation receipt"});
    }
    pause_calls_=0;
    const auto accepted=apply_poses(poses);
    if (accepted==Outcome::Quarantined) return quarantine({},"partial occupancy application; clocks held");
    if (accepted!=Outcome::Accepted) return finish({accepted,{},0,Phase::Suspended,"pose outside admitted source/motion envelope"});
    try {
        const auto before_ingress=metrics_.sand_ingested;
        automatic_ingress();
        if (quarantined_) return last_result_;
        if (metrics_.sand_ingested!=before_ingress && rebuild_mask(false)!=Outcome::Accepted)
            return quarantine({},"cargo mask application failed after exact transfer");
        const auto before_tick=world_->quantity_ledger();
        const auto start=now_ns();
        world_->object_shard_mutations_->set_external_fire_claims(fire_opportunities_,fire_opportunity_tick_);
        begin_acid_tick();
        begin_lava_tick();
        try { (void)world_->tick(); }
        catch (...) {world_->object_shard_mutations_->set_external_fire_claims({},0);
            world_->object_shard_mutations_->end_owner_chemistry_tick();throw;}
        world_->object_shard_mutations_->set_external_fire_claims({},0);
        metrics_.world_ns+=now_ns()-start;
        const auto after_tick=world_->quantity_ledger();
        for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
            accounting_.world_tick_delta[m]+=static_cast<std::int64_t>(after_tick.material_cells[m])-
                static_cast<std::int64_t>(before_tick.material_cells[m]);
        ++metrics_.steps;
        advance_lava(); advance_acid(); advance_chemistry(); advance_products_and_exchange(); rebuild_terrain();
        if (quarantined_) return last_result_;
        for (const auto& shard:registry_.shards()) if (shard.owns_inventory() && shard.geometry_dirty()) {
            ScopedTime geometry_time{metrics_.geometry_ns};
            const auto previous_mass=shard.geometry().mass;
            const auto result=registry_.rebuild_geometry(shard.handle(),world_->completed_tick_index());
            if (result!=Outcome::Accepted) return quarantine(shard.handle(),"geometry capacity; exact inventory retained");
            preserve_material_point_velocity(shard.handle(),previous_mass);
            if (auto* b=body(shard.handle())) {
                b->geometry_pending=b->has_body;b->geometry_pending_tick=world_->completed_tick_index();
                b->geometry_pending_ns=b->geometry_pending ? now_ns() : 0;
            }
        }
    } catch (...) { return quarantine({},"unexpected native progress; whole owner quarantined"); }
    return finish({});
}

Outcome Coordinator::capture_water(Shard& shard,const BodyView& body) {
    if (world_->quantity_ledger().material_cells[static_cast<std::uint16_t>(Material::Water)]==0)
        return Outcome::Accepted;
    const auto started=now_ns();
    const auto bounds=shard.bounds();
    const auto domain=contact::motion_domain(shard);
    const auto envelope=motion_envelope(domain);
    const auto before=contact_pose(body.previous_pose),after=contact_pose(body.pose);
    const auto sweep=contact::plan_sweep(before,after,domain,envelope);
    if (sweep.outcome!=Outcome::Accepted) return sweep.outcome;
    const auto* physical=this->body(shard.handle()); // Only what burns, or is about to, can be put out.
    if (physical && !facts(shard,static_cast<std::size_t>(physical-bodies_.data())).burning &&
        std::none_of(exposures_.begin(),exposures_.end(),[&](const auto& e) {return e.kind==ExposureKind::FireIgnition && !e.consumed && e.shard==shard.handle();})) {
        metrics_.contact_ns+=now_ns()-started;
        return Outcome::Accepted;
    }
    for (std::size_t at=0;at<shard.area();++at) {
        const auto payload=shard.payload(at);
        if (!material_mechanical::shard_fuel(payload.material)) continue;
        const bool ignition_pending=std::any_of(exposures_.begin(),exposures_.end(),[&](const auto& e){
            return !e.consumed && e.kind==ExposureKind::FireIgnition && e.shard==shard.handle() && e.cell==at &&
                e.incarnation==shard.schedule(at).incarnation && e.expiry_tick>=world_->completed_tick_index()+1;
        });
        if (payload.state_b==0 && !ignition_pending) continue;
        const auto incarnation=shard.schedule(at).incarnation;
        if (std::any_of(exposures_.begin(),exposures_.end(),[&](const auto& e){return !e.consumed && e.kind==ExposureKind::WaterExtinction &&
            e.shard==shard.handle() && e.cell==at && e.incarnation==incarnation &&
            e.expiry_tick>=world_->completed_tick_index()+1;})) continue;
        bool touched=false;
        for (std::uint16_t sample=0;sample<sweep.samples && !touched;++sample) {
            const auto pose=contact::interpolated_pose(before,after,static_cast<double>(sample)/(sweep.samples-1),domain.reference);
            const auto frame=contact::frame(pose);++metrics_.sweep_samples;
            // Existing combustible Moore-neighbour semantics, with exact
            // transformed unit ports. Occupied structural neighbours cannot
            // provide contact through solid material. Include the swept cell
            // itself before overlap relocation moves its touching Water away.
            for (int dy=-1;dy<=1 && !touched;++dy) for (int dx=-1;dx<=1 && !touched;++dx) {
                const auto lx=static_cast<int>(at%bounds.width)+dx,ly=static_cast<int>(at/bounds.width)+dy;
                if (lx<0 || ly<0 || lx>=bounds.width || ly>=bounds.height) continue;
                const auto local=static_cast<std::size_t>(ly)*bounds.width+static_cast<std::size_t>(lx);
                if ((dx || dy) && shard.structural(local)) continue;
                const auto candidates=contact::grid_candidates(contact::transformed_cell_aabb(frame,
                    static_cast<std::uint16_t>(lx),static_cast<std::uint16_t>(ly)));
                if (!candidates.valid) return Outcome::Unsupported;
                for (auto y=candidates.min_y;y<=candidates.max_y && !touched;++y)
                    for (auto x=candidates.min_x;x<=candidates.max_x && !touched;++x)
                        if (resident(x,y) && world_->stored_material(x,y)==Material::Water &&
                            contact::cell_overlap(frame,static_cast<std::uint16_t>(lx),static_cast<std::uint16_t>(ly),x,y)) touched=true;
            }
        }
        if (!touched) continue;
        if (exposures_.size()==exposures_.capacity()) {++metrics_.exposure_overflows;return Outcome::Capacity;}
        if (next_exposure_==std::numeric_limits<std::uint64_t>::max()) return Outcome::GenerationExhausted;
        const auto tick=world_->completed_tick_index();
        exposures_.push_back({shard.handle(),static_cast<std::uint32_t>(at),incarnation,shard.geometry().revision,
            body.pose.pose_serial,tick+1,tick+2,next_exposure_++,false});
        ++accounting_.accepted_exposures;
    }
    metrics_.contact_ns+=now_ns()-started;
    return Outcome::Accepted;
}
#include "object_shard_fire.inc"
#include "object_shard_lava.inc"

void Coordinator::begin_acid_tick() {
    auto& journal=*world_->object_shard_mutations_;
    journal.end_acid_tick();
    if (!std::any_of(bodies_.begin(),bodies_.end(),[](const auto& b){return b.has_body;})) return;
    if (world_->quantity_ledger().material_cells[static_cast<std::uint16_t>(Material::Acid)]==0) return;
    journal.begin_acid_tick(world_->completed_tick_index()+1,attached_ ? kFirstMutableBodyId : 1U);
}

// Static for the duration of advance_acid: bites change live cells, never
// the body roster or its transforms. Intersecting two strips gives all the
// possible owners of a cell, in slot order, including overlapping owners.
struct Coordinator::AcidScan {
    static constexpr std::size_t strips=64, words=(kMaximumShards+63)/64;
    using Slots=std::array<std::uint64_t,words>;
    std::array<Slots,strips> columns{},rows{};
    std::array<contact::Frame,kMaximumShards> frames{};
    static std::size_t strip(std::int64_t offset,std::uint16_t extent) noexcept {
        return static_cast<std::size_t>(offset)*strips/extent;
    }
    void add(std::size_t slot,contact::GridRange range,Bounds world) noexcept {
        const auto mark=[&](auto& bands,std::size_t first,std::size_t last) {
            for (auto at=first;at<=last;++at) bands[at][slot/64]|=std::uint64_t{1}<<(slot%64);
        };
        mark(columns,strip(range.min_x-world.x,world.width),strip(range.max_x-world.x,world.width));
        mark(rows,strip(range.min_y-world.y,world.height),strip(range.max_y-world.y,world.height));
    }
};

Bounds Coordinator::acid_scan_bounds(AcidScan* index) const noexcept {
    const auto wb=config_.world_bounds;
    contact::GridRange scan{};
    for(std::size_t slot=0;slot<bodies_.size();++slot) {
        const auto& physical=bodies_[slot];
        if(!physical.has_body || physical.geometry_pending)continue;
        const auto* shard=registry_.find(physical.shard);
        if(!shard || !shard->chemistry_allowed() ||
            shard->geometry().revision!=shard->applied_physics_revision())continue;
        const auto frame=contact::frame(contact_pose(physical.pose));
        if(index)index->frames[slot]=frame;
        // Invalid/unrepresentable bounds retain the previous full traversal.
        // This is only a work bound; all exact target/refusal predicates below
        // remain authoritative, including their handling of ambiguous overlap.
        const auto bounds=shard->bounds();
        auto region=contact::transformed_bounds(frame,bounds.width,bounds.height);
        region.min_x-=1;region.min_y-=1;region.max_x+=1;region.max_y+=1;
        auto candidates=contact::grid_candidates(region);
        if(!frame.valid || !candidates.valid)
            candidates={wb.x,wb.y,wb.x+wb.width-1,wb.y+wb.height-1,true};
        candidates.min_x=std::max(candidates.min_x,wb.x);
        candidates.min_y=std::max(candidates.min_y,wb.y);
        candidates.max_x=std::min(candidates.max_x,wb.x+wb.width-1);
        candidates.max_y=std::min(candidates.max_y,wb.y+wb.height-1);
        if(candidates.min_x>candidates.max_x || candidates.min_y>candidates.max_y)continue;
        if(index)index->add(slot,candidates,wb);
        if(!scan.valid)scan=candidates;
        else {
            scan.min_x=std::min(scan.min_x,candidates.min_x);scan.min_y=std::min(scan.min_y,candidates.min_y);
            scan.max_x=std::max(scan.max_x,candidates.max_x);scan.max_y=std::max(scan.max_y,candidates.max_y);
        }
    }
    if(!scan.valid)return {wb.x,wb.y,0,0};
    return {scan.min_x,scan.min_y,static_cast<std::uint16_t>(scan.max_x-scan.min_x+1),
        static_cast<std::uint16_t>(scan.max_y-scan.min_y+1)};
}

void Coordinator::advance_acid() {
    auto& journal=*world_->object_shard_mutations_;
    const auto tick=world_->completed_tick_index();
    if (!journal.acid_tick_current(tick)) {journal.end_acid_tick();return;}
    // Always expire the entire one-tick observation window, even on failure.
    struct Expire {MutationJournal& journal;~Expire(){journal.end_acid_tick();}} expire{journal};
    ScopedTime timing{metrics_.chemistry_ns};
    namespace chemistry=material_lifecycle;
    constexpr auto rule=[] {
        for (std::size_t i=0;i<kSpecializedInteractionRules.size();++i)
            if (kSpecializedInteractionRules[i].kernel==RuleKernel::Acid) return static_cast<std::uint16_t>(i);
        return kQuantityNoRule;
    }();
    static_assert(rule!=kQuantityNoRule);
    // An exact target lies inside an installed body's transformed bounds and
    // its source is one Moore cell away. One enclosing clipped rectangle keeps
    // the original global row-major order, including sources competing for one
    // target; separate per-body loops would change which Acid pays the debit.
    AcidScan scan;
    const auto wb=acid_scan_bounds(&scan);
    const auto world=config_.world_bounds;
    for (auto y=wb.y;y<wb.y+wb.height;++y) for (auto x=journal.next_acid(wb.x,wb.x+wb.width,y);x<wb.x+wb.width;
            x=journal.next_acid(x+1,wb.x+wb.width,y)) {
        const auto candidate=journal.take_acid(x,y,tick);
        if (!candidate) continue;
        const auto source=inspect_world(x,y);
        if (source.material!=Material::Acid || world_->transient_obstacle_at(x,y)) continue;
        const auto offset=chemistry::kNeighbours[candidate-1U];
        const auto tx=x+offset.x,ty=y+offset.y;
        if (!resident(tx,ty)) continue;
        const auto mask_id=world_->transient_obstacle_at(tx,ty);
        if (!journal.acid_mask_candidate(mask_id,tick) || immutable_occupied(tx,ty) ||
            world_->stored_material(tx,ty)!=Material::Empty) continue;
        // The conservative collision raster can cover multiple rotated cells.
        // Corrosion admits only one exact structural cell at the sampled centre,
        // never cargo, immutable GCR, true Wall or an ambiguous overlap.
        Shard* target=nullptr;std::size_t cell=0;bool ambiguous=false;
        const auto& columns=scan.columns[AcidScan::strip(tx-world.x,world.width)];
        const auto& rows=scan.rows[AcidScan::strip(ty-world.y,world.height)];
        for (std::size_t word=0;word<AcidScan::words && !ambiguous;++word)
        for (auto hits=columns[word]&rows[word];hits;hits&=hits-1) {
            const auto slot=word*64+static_cast<std::size_t>(std::countr_zero(hits));
            auto* shard=registry_.find(bodies_[slot].shard);
            const auto local=contact::to_local(scan.frames[slot],
                {static_cast<double>(tx)+.5,static_cast<double>(ty)+.5});
            const auto bounds=shard->bounds();
            if (local.x<0 || local.y<0 || local.x>=bounds.width || local.y>=bounds.height) continue;
            const auto at=static_cast<std::size_t>(std::floor(local.y))*bounds.width+
                static_cast<std::size_t>(std::floor(local.x));
            if (!shard->occupied(at)) continue;
            const auto expected_id=(attached_ ? kFirstMutableBodyId : 1U)+slot;
            if (target || !shard->structural(at) || mask_id!=expected_id) {ambiguous=true;break;}
            target=shard;cell=at;
        }
        if (!target || ambiguous) continue;
        const auto before=target->payload(cell);
        if (!chemistry::acid_susceptible(before.material)) continue;
        // Admitted structural materials have no explicit Acid pair rule. If the
        // catalogue expands, do not substitute broad corrosion for a pair product.
        if (MaterialRules::pair_reaction(Material::Acid,before.material,0).has_value()) continue;
        // The same bite as on standing ground: etched first, or gone, or alight. Only an
        // accepted one leaves anything, and what the Acid leaves lies where the Acid was.
        const auto bite=chemistry::acid_bite(before.material,before.state_a,before.state_b,source.state_a,
            chemistry::random(tick, x, y, 41U),chemistry::random(tick, x, y, 42U));
        if (!bite.accepted) continue;
        const Payload bitten{bite.target,bite.target_a,bite.target_b,before.temperature};
        const auto left=bite.target==Material::Empty ? Role::Empty : bite.target==before.material ? target->role(cell) : Role::Product;
        if (target->validate_cell_write(cell,bitten,left,tick)!=Outcome::Accepted ||
            !journal.can_observe(1,0)) continue;
        const Payload after{bite.acid,bite.acid_a,0,source.temperature};
        // Both payloads have been reserved/validated. World retains authority
        // over its source tuple and quantity ledger; the no-fail shard write
        // dirties the existing geometry pipeline. No authored debit or product.
        const auto finish_debit=[&] {
            if (target->set_cell(cell,bitten,left,tick)!=Outcome::Accepted)
                throw std::logic_error("reserved Acid target refused");
            record_transition(before,bitten);
            record_transition(source,after);
        };
        try {
            if (!world_->write_cell(x,y,after.material,after.state_a,0,nullptr,false,false,
                {QuantityKind::KernelConversion,rule})) continue;
        } catch (...) {
            // A post-write publication failure still owns the actual changed
            // prefix. Complete the reserved target debit once, then quarantine.
            if (inspect_world(x,y)==after) finish_debit();
            throw;
        }
        finish_debit();
    }
}

void Coordinator::advance_chemistry() {
    const auto start=now_ns();
    const auto tick=world_->completed_tick_index();
    namespace chemistry=material_lifecycle;
    const auto require=[](Outcome result) {
        if (result!=Outcome::Accepted) throw std::logic_error("reserved shard chemistry mutation refused");
    };
    for (const auto& view:registry_.shards()) {
        auto* shard=registry_.find(view.handle());
        if (!shard || !shard->chemistry_allowed()) continue;
        const auto bounds=shard->bounds();
        // A recorded external Fire opportunity affects this surviving Wood
        // incarnation once. It neither consumes nor copies World Fire. Waking
        // a dormant cell runs the existing combustion lane on this tick.
        for (auto& exposure:exposures_) {
            if (exposure.consumed || exposure.kind!=ExposureKind::FireIgnition ||
                exposure.shard!=shard->handle() || exposure.first_tick>tick || exposure.expiry_tick<tick ||
                exposure.cell>=shard->area() || exposure.incarnation!=shard->schedule(exposure.cell).incarnation)
                continue;
            exposure.consumed=true;
            ++accounting_.consumed_exposures;
            auto wood=shard->payload(exposure.cell);
            if (!material_mechanical::shard_fuel(wood.material) || !shard->structural(exposure.cell)) continue;
            // The exposure is one offer under the shared law: doused wood dries by
            // one, burning wood keeps its own countdown, dry wood lights.
            const auto offer=chemistry::offer_fire(wood.material,wood.state_a,wood.state_b,0,true);
            if (offer.dries) --wood.state_a;
            if (offer.lights) wood.state_b=chemistry::fuel_profile(wood.material).burn;
            // An offer is not an ignition: burning wood ignores it and damp wood only dries.
            if (!offer.lights && !offer.dries) continue;
            require(shard->set_cell(exposure.cell,wood,Role::Structural,tick));
            if (shard->schedule(exposure.cell).birth_tick<tick) require(shard->set_due(exposure.cell,tick));
            if (offer.lights) ++accounting_.external_ignitions;
        }
        const auto neighbor=[&](std::size_t at,chemistry::NeighbourOffset offset) -> std::size_t {
            const auto x=static_cast<int>(at%bounds.width)+offset.x;
            const auto y=static_cast<int>(at/bounds.width)+offset.y;
            return x>=0 && y>=0 && x<bounds.width && y<bounds.height
                ? static_cast<std::size_t>(y)*bounds.width+static_cast<std::size_t>(x) : shard->area();
        };
        // Flames and burning wood inside the shard offer fire exactly as terrain does.
        const auto offer_wood=[&](std::size_t target) {
            if (target>=shard->area() || !shard->structural(target) ||
                !material_mechanical::shard_fuel(shard->payload(target).material)) return;
            auto wood=shard->payload(target);
            const auto tx=bounds.x+static_cast<std::int64_t>(target%bounds.width);
            const auto ty=bounds.y+static_cast<std::int64_t>(target/bounds.width);
            const auto offer=chemistry::offer_fire(wood.material,wood.state_a,wood.state_b,
                chemistry::random(tick,tx,ty,13));
            if (!offer.lights && !offer.dries) return;
            if (offer.dries) --wood.state_a;
            else wood.state_b=chemistry::fuel_profile(wood.material).burn;
            require(shard->set_cell(target,wood,Role::Structural,tick));
        };
#if defined(CYBERSAND_OBJECT_SHARD_VERIFY_TERRAIN)
        if (shard->quiet_until()>tick) for (std::size_t at=0;at<shard->area();++at)
            if (shard->occupied(at) && shard->schedule(at).next_due_tick<=tick) throw std::logic_error("a quiet piece had a cell due");
#endif
        const bool due_now=shard->quiet_until()<=tick;
        if (due_now) shard->begin_due_pass();
        for (std::size_t at=0;due_now && at<shard->area();++at) {
            if (!shard->occupied(at)) continue;
            const auto clock=shard->schedule(at);
            if (clock.birth_tick>=tick || clock.next_due_tick>tick) {shard->note_due(clock.next_due_tick);continue;}
            ++metrics_.chemistry_cells;
            auto before=shard->payload(at);
            const auto x=bounds.x+static_cast<std::int64_t>(at%bounds.width);
            const auto y=bounds.y+static_cast<std::int64_t>(at/bounds.width);
            // Reuse the canonical oriented resolver. None of the v1 admitted
            // local material pairs consumes another cell. A future catalogue
            // change must receive an explicit transactional adapter first.
            if (chemistry::lane_due(tick,x,y,4,190) && MaterialRules::has_pair_reactions(before.material)) {
                const auto first=chemistry::random(tick,x,y,200);
                for (std::size_t n=0;n<chemistry::kNeighbours.size();++n) {
                    const auto target=neighbor(at,chemistry::kNeighbours[(first+n)%8]);
                    if (target<shard->area() && MaterialRules::pair_reaction(before.material,
                        shard->payload(target).material,chemistry::random(tick,x,y,201)))
                        throw std::logic_error("unadvertised local consuming reaction requires adapter");
                }
            }
            chemistry::Transition transition{before.material,before.state_a,before.state_b};
            std::uint64_t period=1,stream=0;
            bool expiry=false;
            if (material_mechanical::shard_fuel(before.material)) {
                if (!before.state_b) {require(shard->set_due(at,std::numeric_limits<std::uint64_t>::max()));continue;}
                period=chemistry::kCombustionPeriod;stream=chemistry::kCombustionStream;
                const bool due=chemistry::lane_due(tick,x,y,period,static_cast<std::uint32_t>(stream));
                bool water=false;
                if (due) for (auto& exposure:exposures_) {
                    if (!exposure.consumed && exposure.kind==ExposureKind::WaterExtinction &&
                        exposure.shard==shard->handle() && exposure.cell==at &&
                        exposure.incarnation==shard->schedule(at).incarnation &&
                        exposure.first_tick<=tick && exposure.expiry_tick>=tick) {
                        exposure.consumed=true;water=true;++accounting_.consumed_exposures;
                    }
                }
                transition=chemistry::combustible(before.material,before.state_a,before.state_b,due,water);
                // The same three endings as terrain: doused, charred or burnt out to a little Ash.
                if (water) {
                    ++accounting_.extinguished;
                    transition.state_a=chemistry::with_damp(transition.state_a,chemistry::kDouse);
                    if (chemistry::chars(before.material,before.state_b)) transition.material=Material::CharredTimber;
                } else if (transition.write && transition.material==Material::Empty &&
                    chemistry::random(tick,x,y,15)<chemistry::fuel_profile(before.material).ash)
                    transition.material=Material::Ash;
            } else if (before.material==Material::Fire) {
                // The existing specialized ignition opportunity is separate
                // from Fire lifetime. Ports do not simulate internal gas drift.
                if (chemistry::lane_due(tick,x,y,chemistry::kFireContactPeriod,10))
                    offer_wood(neighbor(at,chemistry::kNeighbours[chemistry::random(tick,x,y,10)%8]));
                transition=chemistry::fire_lifetime(before.state_a);
            } else if (before.material==Material::Smoke) {
                period=chemistry::kSmokePeriod;stream=chemistry::kSmokeStream;
                std::uint8_t open=0; // Beyond the piece's own box is open air.
                for (const auto offset:chemistry::kNeighbours) {
                    const auto target=neighbor(at,offset);
                    open+=static_cast<std::uint8_t>(target>=shard->area() || !shard->occupied(target));
                }
                transition=chemistry::smoke_lifetime(before.material,before.state_a,open,
                    chemistry::lane_due(tick,x,y,period,static_cast<std::uint32_t>(stream)),chemistry::smoke_parts(tick,x,y));
                expiry=transition.material==Material::Empty;
            } else if (before.material==Material::LavaCrust && (before.state_a || before.state_b)) {
                // A slab that broke off cools by itself: nothing in a piece can feed it.
                period=4;stream=192;
                transition={before.material,0,static_cast<std::uint8_t>(before.state_b>4U ? before.state_b-4U : 0U),
                    chemistry::lane_due(tick,x,y,period,static_cast<std::uint32_t>(stream))};
                if (!transition.write) transition={before.material,before.state_a,before.state_b};
            } else if (before.material==Material::Ash) {
                // Ash leaves for the World at the first free cell. If its place never clears it
                // crumbles, so a burnt-out body can always retire.
                constexpr std::uint64_t kAshPatience=600;
                const auto born=shard->schedule(at).birth_tick;
                if (tick-born<kAshPatience) {require(shard->set_due(at,born+kAshPatience));continue;}
                transition={Material::Empty,0,0,true};expiry=true;
            } else {
                // Inert structural fixtures and lodged Sand have no internal
                // transport. Their inventory still participates in geometry.
                require(shard->set_due(at,std::numeric_limits<std::uint64_t>::max()));continue;
            }
            if (transition.write) {
                const Payload after{transition.material,transition.state_a,transition.state_b,before.temperature};
                require(shard->set_cell(at,after,after.material==Material::Empty ? Role::Empty :
                    after.material==Material::Ash ? Role::Product : shard->role(at),tick));
                record_transition(before,after,expiry);
            }
            if (transition.sample_fire_emission) {
                const auto target=neighbor(at,chemistry::kNeighbours[chemistry::random(tick,x,y,12)%8]);
                if (target<shard->area() && !shard->occupied(target)) {
                    const auto empty=shard->payload(target);
                    const Payload fire{Material::Fire,chemistry::kWoodFireLifetime,0,empty.temperature};
                    require(shard->set_cell(target,fire,Role::Product,tick));
                    record_transition(empty,fire);++metrics_.products_created;
                }
            }
            if (material_mechanical::shard_fuel(before.material) && transition.write && transition.state_b!=0 &&
                transition.state_b%chemistry::kFuelSpreadSteps==0)
                offer_wood(neighbor(at,chemistry::kNeighbours[chemistry::random(tick,x,y,14)%8]));
            if (shard->occupied(at)) {
                const auto phase=chemistry::lane_phase(x,y,period,static_cast<std::uint32_t>(stream));
                const auto distance=(phase+period-tick%period)%period;
                require(shard->set_due(at,tick+(distance ? distance : period)));
            }
        }
    }
    // Bounded historical facts are consumed once or expire. A geometry revision
    // does not erase a fact about the same surviving cell incarnation.
    std::erase_if(exposures_,[&](const auto& e){return e.consumed || e.expiry_tick<tick || !registry_.find(e.shard);});
    metrics_.chemistry_ns+=now_ns()-start;
}
bool Coordinator::pocket_fenced(Handle handle,std::uint32_t cell) const noexcept {
    const auto* shard=registry_.find(handle);
    if (!shard || cell>=shard->area()) return true;
    const auto x=cell%shard->bounds().width;
    return std::any_of(ingress_fences_.begin(),ingress_fences_.end(),[&](const auto& fence){
        return fence.shard_id==handle.id && x>=fence.min_x && x<fence.max_x;
    });
}
Outcome Coordinator::fence_invalid_entry(Handle handle,std::uint32_t cell) {
    const auto* shard=registry_.find(handle);
    if (!shard) return Outcome::Stale;
    const auto opening=contact::pocket_opening(*shard,cell);
    if (opening.outcome!=Outcome::Accepted) return opening.outcome;
    for (auto& fence:ingress_fences_) if (fence.shard_id==handle.id &&
        fence.min_x<opening.max_x && opening.min_x<fence.max_x) {
        fence.min_x=std::min(fence.min_x,opening.min_x);fence.max_x=std::max(fence.max_x,opening.max_x);
        fence.row=std::max(fence.row,opening.row);return Outcome::Accepted;
    }
    if (ingress_fences_.size()==ingress_fences_.capacity()) return Outcome::Capacity;
    ingress_fences_.push_back({handle.id,opening.min_x,opening.max_x,opening.row});return Outcome::Accepted;
}
void Coordinator::refresh_ingress_fences() {
    // A failed swept entry must not become "already inside" on the next pose.
    // Keep the entire aperture column fenced until it is genuinely clear of
    // World Sand, or its owner is retired. This conservative historical guard
    // stores no duplicate material and follows the stable local lattice.
    std::erase_if(ingress_fences_,[&](const PocketFence& fence) {
        const BodyView* b=nullptr;
        for (const auto& current:bodies_) if (current.shard.id==fence.shard_id) { b=&current;break; }
        const auto* shard=b ? registry_.find(b->shard) : nullptr;
        if (!shard || !shard->owns_inventory() || !b || !b->has_body) return true;
        const auto frame=contact::frame(contact_pose(b->pose));
        const auto origin=contact::to_world(frame,{static_cast<double>(fence.min_x),0});
        const auto port_frame=contact::frame({origin.x,origin.y,b->pose.rotation});
        const auto candidates=contact::grid_candidates(contact::transformed_bounds(port_frame,
            static_cast<std::uint16_t>(fence.max_x-fence.min_x),static_cast<std::uint16_t>(fence.row+1)));
        for (auto y=candidates.min_y;y<=candidates.max_y;++y) for (auto x=candidates.min_x;x<=candidates.max_x;++x) {
            if (!resident(x,y) || world_->stored_material(x,y)!=Material::Sand) continue;
            const auto local=contact::to_local(frame,{static_cast<double>(x)+.5,static_cast<double>(y)+.5});
            if (local.x>=fence.min_x && local.x<fence.max_x && local.y>=0 && local.y<fence.row+1.0) return false;
        }
        return true;
    });
}

void Coordinator::automatic_ingress(bool transfer) {
    ScopedTime timing{metrics_.contact_ns};
    if (!transfer && world_->quantity_ledger().material_cells[static_cast<std::uint16_t>(Material::Sand)]==0) {
        ingress_fences_.clear();
        return;
    }
    refresh_ingress_fences();
    ingress_proposals_.clear();
    // Stable registry order resolves two-shard source contention. Native
    // ownership, not a transient raster ID, decides who can debit Sand.
    for (auto& b:bodies_) {
        auto* shard=registry_.find(b.shard);b.pocket_open=false;b.ingress_fenced=false;
        if (!shard || !b.has_body || shard->phase()!=Phase::Active) continue;
        const auto bounds=shard->bounds();const auto frame=contact::frame(contact_pose(b.pose));
        const auto domain=contact::motion_domain(*shard);
        for (const std::size_t at:facts(*shard,static_cast<std::size_t>(&b-bodies_.data())).pockets) {
            const auto x=static_cast<std::uint16_t>(at%bounds.width),y=static_cast<std::uint16_t>(at/bounds.width);
            b.pocket_open=true;b.pocket_cell=static_cast<std::uint32_t>(at);
            if (pocket_fenced(shard->handle(),static_cast<std::uint32_t>(at))) {
                b.ingress_fenced=true;++metrics_.ingress_blocked;continue;
            }
            const auto candidates=contact::grid_candidates(contact::transformed_cell_aabb(frame,x,y));
            for (auto wy=candidates.min_y;wy<=candidates.max_y;++wy)
                for (auto wx=candidates.min_x;wx<=candidates.max_x;++wx) {
                    if (!resident(wx,wy) || world_->stored_material(wx,wy)!=Material::Sand) continue;
                    const auto witness=contact::sand_pocket_witness(*shard,contact_pose(contact_origin(b)),contact_pose(b.pose),
                        {static_cast<double>(wx)+.5,static_cast<double>(wy)+.5},
                        motion_envelope(domain),domain);
                    if (witness.outcome!=Outcome::Accepted || witness.slot!=at) {
                        const auto local=contact::to_local(frame,{static_cast<double>(wx)+.5,static_cast<double>(wy)+.5});
                        if (witness.outcome==Outcome::DestinationUnavailable &&
                            std::floor(local.x)==x && std::floor(local.y)==y) {
                            if (fence_invalid_entry(shard->handle(),static_cast<std::uint32_t>(at))!=Outcome::Accepted) {
                                (void)quarantine(shard->handle(),"bounded invalid-entry history exhausted");return;
                            }
                            b.ingress_fenced=true;++metrics_.ingress_blocked;
                        }
                        continue;
                    }
                    if (ingress_proposals_.size()==ingress_proposals_.capacity()) continue;
                    TransferRequest r{shard->handle(),0,b.body_generation,shard->geometry().revision,
                        b.pose.pose_serial,static_cast<std::uint32_t>(at),shard->schedule(at).incarnation,wx,wy,inspect_world(wx,wy)};
                    r.world_witness=world_witness(wx,wy);ingress_proposals_.push_back(r);
                }
        }
    }
    // Contact/history capacity is independent of material-transfer capacity.
    // Capture every admitted pocket's history before any Cargo write can dirty
    // geometry or exhaust the transfer budget for a later body.
    if (!transfer) return;
    for (auto& request:ingress_proposals_) {
        request.sequence=next_transaction_;(void)ingest(request);
        if (quarantined_) return;
    }
}

void Coordinator::advance_products_and_exchange() {
    ScopedTime timing{metrics_.exchange_ns};
    const auto tick=world_->completed_tick_index();
    // Rubble of a shed island leaves at once: it has nothing left to ride on.
    const auto quota=shed_cells_!=0 ? shed_cells_ : config_.transfer_budget==0 ? 0U : std::max(1U,config_.transfer_budget/config_.limits.max_shards);
    std::uint32_t remaining=shed_cells_!=0 ? std::max(config_.transfer_budget,4U*shed_cells_) : config_.transfer_budget;
    for (auto& b:bodies_) {
        auto* shard=registry_.find(b.shard);
        if (!shard || !shard->chemistry_allowed()) continue;
        const auto bounds=shard->bounds();const auto frame=contact::frame(contact_pose(b.pose));
        std::uint32_t attempts=0;
        const auto first=static_cast<std::size_t>((tick%shard->area())*quota%shard->area());
        const bool leaving=shard->counts().products!=0 || (shard->counts().cargo!=0 && !b.has_body && shard->phase()==Phase::Draining);
        for (std::size_t offset=0;leaving && offset<shard->area();++offset) {
            const auto at=(first+offset)%shard->area();
            const auto role=shard->role(at);
            if (role!=Role::Product && !(role==Role::Cargo && !b.has_body && shard->phase()==Phase::Draining)) continue;
            metrics_.maximum_product_age=std::max(metrics_.maximum_product_age,tick-shard->schedule(at).birth_tick);
            if (attempts>=quota || remaining==0) continue;
            ++attempts;--remaining;
            const auto center=contact::to_world(frame,{static_cast<double>(at%bounds.width)+.5,
                static_cast<double>(at/bounds.width)+.5});
            const auto wx=static_cast<std::int64_t>(std::floor(center.x)),wy=static_cast<std::int64_t>(std::floor(center.y));
            if (!resident(wx,wy) || world_->stored_material(wx,wy)!=Material::Empty || world_->transient_obstacle_at(wx,wy)) {
                ++metrics_.output_blocked;continue;
            }
            TransferRequest r{shard->handle(),next_transaction_,b.body_generation,shard->geometry().revision,
                b.pose.pose_serial,static_cast<std::uint32_t>(at),shard->schedule(at).incarnation,wx,wy,shard->payload(at)};
            r.world_witness=world_witness(wx,wy);
            const auto result=emit(r);
            if (result.outcome!=Outcome::Accepted) ++metrics_.output_blocked;
            if (quarantined_) return;
        }
        if (!b.has_body && shard->counts().total()==0 && shard->phase()==Phase::Draining) {
            if (registry_.retire(shard->handle())!=Outcome::Accepted) throw std::logic_error("empty draining retirement refused");
            b={};
        }
    }
}
void Coordinator::record_transition(Payload before,Payload after,bool expiry) noexcept {
    if (before.material==after.material) return;
    if (before.material!=Material::Empty)
        ++(expiry ? accounting_.expired : accounting_.destroyed)[static_cast<std::uint16_t>(before.material)];
    if (after.material!=Material::Empty) ++accounting_.created[static_cast<std::uint16_t>(after.material)];
}
Result Coordinator::ingest(const TransferRequest& r) {
    const auto fingerprint=transfer_fingerprint(r,true);
    if (r.shard.session!=session_) return finish({Outcome::Retired,r.shard,r.sequence});
    if (const auto* previous=prior(r.sequence)) return previous->fingerprint==fingerprint ? previous->result
        : finish({Outcome::Stale,r.shard,r.sequence});
    if (r.sequence!=next_transaction_) return finish({r.sequence<next_transaction_ ? Outcome::Expired : Outcome::Stale,r.shard,r.sequence});
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return finish({Outcome::GenerationExhausted,r.shard,r.sequence});
    ++next_transaction_; // Terminal refusals are receipts too; replay never reopens one.
    const auto done=[&](Outcome value,const char* detail="ingress refused") {
        return remember({value,r.shard,r.sequence,Phase::Active,detail},fingerprint);
    };
    if (paused()) return done(Outcome::Fenced);
    auto* shard=registry_.find(r.shard);auto* b=body(r.shard);
    if (!shard || !b || !shard->chemistry_allowed() || !b->has_body || r.cell>=shard->area() ||
        r.body_generation!=b->body_generation || r.geometry_revision!=shard->geometry().revision ||
        r.geometry_revision!=shard->applied_physics_revision() || r.pose_serial!=b->pose.pose_serial ||
        r.incarnation!=shard->schedule(r.cell).incarnation) return done(Outcome::Stale);
    if (r.capability_version!=kCapabilityVersion || r.expected.material!=Material::Sand || !coherent_payload(r.expected))
        return done(Outcome::Unsupported);
    if (!resident(r.world_x,r.world_y)) return done(Outcome::NotResident);
    if (r.world_witness!=world_witness(r.world_x,r.world_y) || inspect_world(r.world_x,r.world_y)!=r.expected)
        return done(Outcome::Stale);
    if (shard->occupied(r.cell) || world_->transient_obstacle_at(r.world_x,r.world_y)) return done(Outcome::DestinationUnavailable);
    if (pocket_fenced(r.shard,r.cell)) return done(Outcome::Fenced,"previous side entry awaits a genuinely empty aperture");
    const auto domain=contact::motion_domain(*shard);
    const auto witness=contact::sand_pocket_witness(*shard,contact_pose(b->previous_pose),contact_pose(b->pose),
        {static_cast<double>(r.world_x)+.5,static_cast<double>(r.world_y)+.5},
        motion_envelope(domain),domain);
    if (witness.outcome!=Outcome::Accepted || witness.slot!=r.cell || witness.incarnation!=r.incarnation) {
        const auto local=contact::to_local(contact::frame(contact_pose(b->pose)),
            {static_cast<double>(r.world_x)+.5,static_cast<double>(r.world_y)+.5});
        if (witness.outcome==Outcome::DestinationUnavailable && std::floor(local.x)==r.cell%shard->bounds().width &&
            std::floor(local.y)==r.cell/shard->bounds().width &&
            contact::pocket_opening(*shard,r.cell).outcome==Outcome::Accepted &&
            fence_invalid_entry(r.shard,r.cell)!=Outcome::Accepted)
            return done(Outcome::Capacity);
        return done(witness.outcome==Outcome::Accepted ? Outcome::Stale : witness.outcome);
    }
    const auto tick=world_->completed_tick_index();
    const auto admitted=shard->validate_cell_write(r.cell,r.expected,Role::Cargo,tick);
    if (admitted!=Outcome::Accepted) return done(admitted);
    bool debited=false,credited=false;
    try {
        debited=world_->write_cell(r.world_x,r.world_y,Material::Empty,0,0,nullptr,false);
        if (!debited || shard->set_cell(r.cell,r.expected,Role::Cargo,tick)!=Outcome::Accepted)
            throw std::logic_error("reserved Sand transfer failed");
        credited=true;
    } catch (...) {
        // An injected exception may occur immediately after the canonical
        // World write. Read back under the same exclusive owner and complete
        // the already reserved credit before quarantining, never duplicate it.
        debited=world_->stored_material(r.world_x,r.world_y)==Material::Empty;
        if (debited && !credited) credited=shard->set_cell(r.cell,r.expected,Role::Cargo,tick)==Outcome::Accepted;
        if (debited && credited) {++accounting_.ingested[static_cast<std::uint16_t>(Material::Sand)];++metrics_.sand_ingested;}
        auto result=quarantine(r.shard,"partial ingress retained under exact owner");result.transaction=r.sequence;
        return remember(result,fingerprint);
    }
    ++accounting_.ingested[static_cast<std::uint16_t>(Material::Sand)];++metrics_.sand_ingested;
    b->pocket_open=false;b->pocket_cell=r.cell;
    return done(Outcome::Accepted,"physical Sand pocket transfer committed");
}

Result Coordinator::emit(const TransferRequest& r) {
    const auto fingerprint=transfer_fingerprint(r,false);
    if (r.shard.session!=session_) return finish({Outcome::Retired,r.shard,r.sequence});
    if (const auto* previous=prior(r.sequence)) return previous->fingerprint==fingerprint ? previous->result
        : finish({Outcome::Stale,r.shard,r.sequence});
    if (r.sequence!=next_transaction_) return finish({r.sequence<next_transaction_ ? Outcome::Expired : Outcome::Stale,r.shard,r.sequence});
    if (next_transaction_==std::numeric_limits<std::uint64_t>::max()) return finish({Outcome::GenerationExhausted,r.shard,r.sequence});
    ++next_transaction_;
    const auto done=[&](Outcome value,const char* detail="emission refused") {
        return remember({value,r.shard,r.sequence,Phase::Active,detail},fingerprint);
    };
    if (paused()) return done(Outcome::Fenced);
    auto* shard=registry_.find(r.shard);auto* b=body(r.shard);
    if (!shard || !b || !shard->chemistry_allowed() || r.cell>=shard->area() ||
        r.body_generation!=b->body_generation || r.geometry_revision!=shard->geometry().revision ||
        r.pose_serial!=b->pose.pose_serial || r.incarnation!=shard->schedule(r.cell).incarnation ||
        shard->payload(r.cell)!=r.expected) return done(Outcome::Stale);
    const bool product=shard->role(r.cell)==Role::Product &&
        material_mechanical::shard_product(r.expected.material);
    const bool draining_sand=shard->role(r.cell)==Role::Cargo && r.expected.material==Material::Sand &&
        shard->phase()==Phase::Draining && !b->has_body;
    if (r.capability_version!=kCapabilityVersion || (!product && !draining_sand)) return done(Outcome::Unsupported);
    if (!resident(r.world_x,r.world_y)) return done(Outcome::NotResident);
    if (r.world_witness!=world_witness(r.world_x,r.world_y)) return done(Outcome::Stale);
    if (world_->stored_material(r.world_x,r.world_y)!=Material::Empty || world_->transient_obstacle_at(r.world_x,r.world_y))
        return done(Outcome::DestinationUnavailable);
    const auto bounds=shard->bounds();
    const auto center=contact::to_world(contact::frame(contact_pose(b->pose)),
        {static_cast<double>(r.cell%bounds.width)+.5,static_cast<double>(r.cell/bounds.width)+.5});
    if (r.world_x!=static_cast<std::int64_t>(std::floor(center.x)) ||
        r.world_y!=static_cast<std::int64_t>(std::floor(center.y))) return done(Outcome::DestinationUnavailable);
    const auto tick=world_->completed_tick_index();
    const Payload empty{Material::Empty,0,0,r.expected.temperature};
    const auto admitted=shard->validate_cell_write(r.cell,empty,Role::Empty,tick);
    if (admitted!=Outcome::Accepted) return done(admitted);
    bool credited=false,debited=false;
    try {
        credited=world_->write_cell(r.world_x,r.world_y,r.expected.material,r.expected.state_a,r.expected.state_b,nullptr,false);
        if (!credited) throw std::logic_error("reserved output destination changed");
        world_->set_temperature(r.world_x,r.world_y,r.expected.temperature);
        debited=shard->set_cell(r.cell,empty,Role::Empty,tick)==Outcome::Accepted;
        if (!debited) throw std::logic_error("reserved output source changed");
    } catch (...) {
        const auto actual=inspect_world(r.world_x,r.world_y);
        credited=actual.material==r.expected.material && actual.state_a==r.expected.state_a && actual.state_b==r.expected.state_b;
        if (credited) {
            world_->set_temperature(r.world_x,r.world_y,r.expected.temperature);
            if (!debited) debited=shard->set_cell(r.cell,empty,Role::Empty,tick)==Outcome::Accepted;
            if (debited) ++accounting_.emitted[static_cast<std::uint16_t>(r.expected.material)];
        }
        auto result=quarantine(r.shard,"partial emission retained under exact owner");result.transaction=r.sequence;
        return remember(result,fingerprint);
    }
    ++accounting_.emitted[static_cast<std::uint16_t>(r.expected.material)];
    return done(Outcome::Accepted,"exact owned product admitted to World");
}

Result Coordinator::reset(std::uint32_t scenario,std::uint64_t seed) {
    if (attached_) return finish({Outcome::Unsupported, {}, 0, Phase::Suspended,
        "ordinary World replacement belongs solely to CyberNativeCellWorld"});
    if (scenario>6) return finish({Outcome::Invalid});
    // Reset is also the recovery control for a quarantined World. The public
    // healthy-ledger API intentionally refuses that state; this exclusive
    // coordinator can still account the retained native population directly.
    const auto world_disposed=world_->quantity_;
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m) accounting_.reset_disposed[m]+=world_disposed.material_cells[m];
    accounting_.reset_water_quanta+=world_disposed.water_visible+world_disposed.water_overfill+world_disposed.water_ballistic;
    for (const auto& shard:registry_.shards()) if (shard.owns_inventory())
        for (std::size_t at=0;at<shard.area();++at) if (shard.occupied(at)) ++accounting_.reset_disposed[static_cast<std::uint16_t>(shard.payload(at).material)];
    for (const auto& atom:registry_.fragment_hold().inventory())
        ++accounting_.reset_disposed[static_cast<std::uint16_t>(atom.payload.material)];
    for (const auto& micro:registry_.microfragments()) for (const auto& atom:micro.inventory())
        ++accounting_.reset_disposed[static_cast<std::uint16_t>(atom.payload.material)];
    Counts disposed;
    const auto session=new_session();
    const auto result=registry_.reset(session,session,disposed);
    if (result!=Outcome::Accepted) return finish({result});
    session_=session;world_incarnation_=session;config_.scenario=scenario;config_.seed=seed;
    pending_->present=false;pending_->cells.clear();pending_->terrain.clear();
    fragment_hold_barrier_={};fragment_placement_={};micro_retirement_={};micro_split_={};native_edit_={};
    micro_occupancy_.clear();micro_composed_immutable_.clear();
    for (auto& cells:micro_slot_occupancy_) cells.clear();
    for (auto& b:bodies_) b={};
    for (auto& r:receipts_) r={};
    for (auto& t:terrain_) {t.identity={};t.rectangles.clear();}
    exposures_.clear();ingress_fences_.clear();ingress_proposals_.clear();quarantined_=false;pause_calls_=0;
    accepted_edit_occupancy_.clear();
    clear_motion_contacts();
    std::fill(fire_opportunities_.begin(),fire_opportunities_.end(),0);fire_opportunity_tick_=0;
    ingress_fences_backup_.clear();
    discovery_->reset();admission_={};admission_resource_valid_=false;admission_calls_=0;
    historical_metrics_=lifetime_metrics();metrics_={};
    // Cancellation takes a transaction sequence, so sequences may never be
    // reused by a new session even after detailed receipts have been retired.
    retired_transaction_=next_transaction_-1;
    initialize_world();
    return finish({});
}

std::vector<std::pair<std::int64_t,std::int64_t>> Coordinator::loose_specks(std::uint32_t limit) const {
    std::vector<std::pair<std::int64_t,std::int64_t>> found,group;
    // A crumb that is itself a loose part needs no looking for: the census finds it.
    static const bool some=[] {
        for (std::size_t m=0;m<kMaterialDefinitions.size();++m) if (const auto material=static_cast<Material>(m);
            !material_mechanical::structural_supported(material) && material_mechanical::crumb(material)!=Material::Empty) return true;
        return false;
    }();
    if (!some || !attached_ || limit==0) return found;
    const auto b=config_.world_bounds;
    const auto hard=[&](std::int64_t x,std::int64_t y) {return resident(x,y) && MaterialRules::is_hard_surface(world_->stored_material(x,y));};
    std::array<std::uint64_t,64> rows;
    for (const auto& tile:terrain_) {
        if (tile.rectangles.empty()) continue;
        world_->hard_rows(tile.x,tile.y,rows);
        for (int y=0;y<64;++y) for (auto bits=rows[static_cast<std::size_t>(y)];bits;bits&=bits-1) {
            const auto x0=tile.x+std::countr_zero(bits),y0=tile.y+y;
            // Only a cell with nothing solid before it in reading order can start a
            // group, and only one that may crumble but is no piece's material.
            if (!resident(x0,y0) || hard(x0-1,y0) || hard(x0,y0-1) || hard(x0-1,y0-1) || hard(x0+1,y0-1)) continue;
            group.assign(1,{x0,y0});bool speck=x0>b.x && y0>b.y && x0+1<b.x+b.width && y0+1<b.y+b.height;
            for (std::size_t next=0;next<group.size() && speck;++next) {
                const auto [x,y1]=group[next];const auto material=world_->stored_material(x,y1);
                speck=!material_mechanical::structural_supported(material) && material_mechanical::crumb(material)!=Material::Empty;
                for (std::int64_t dy=-1;dy<=1 && speck;++dy) for (std::int64_t dx=-1;dx<=1 && speck;++dx) {
                    const std::pair<std::int64_t,std::int64_t> at{x+dx,y1+dy};
                    if (!hard(at.first,at.second) || std::find(group.begin(),group.end(),at)!=group.end()) continue;
                    if (group.size()==limit) speck=false; else group.push_back(at);
                }
            }
            if (speck) for (const auto& at:group) if (std::find(found.begin(),found.end(),at)==found.end()) found.push_back(at);
        }
    }
    std::sort(found.begin(),found.end(),[](const auto& p,const auto& q) {return std::pair{p.second,p.first}<std::pair{q.second,q.first};});
    return found;
}

// Between the World's own step and the next look at its ground, so clearing a few
// drops takes no edit and no shape exchange of its own.
void Coordinator::shatter_specks() {
    for (const auto& [x,y]:loose_specks(kSpeckCells)) {
        const auto before=inspect_world(x,y);const auto at=static_cast<std::uint64_t>(y-config_.world_bounds.y)*config_.world_bounds.width+static_cast<std::uint64_t>(x-config_.world_bounds.x);
        const bool kept=survives(RubbleCause::Shed,at);
        const Payload after=kept ? Payload{material_mechanical::crumb(before.material),material_mechanical::crumb_origin(before.material),material_mechanical::crumb_state(before.material),before.temperature} :
            Payload{Material::Empty,0,0,before.temperature};
        if (write_authored_world_cell(x,y,after).outcome!=Outcome::Accepted) {(void)quarantine({},"speck write refused after its scan");return;}
        ++metrics_.shattered_specks;if (!kept) ++metrics_.rubble_lost;
    }
}

const Snapshot& Coordinator::snapshot(bool include_world) {
    if (!world_) {
        snapshot_={};snapshot_.session=session_;snapshot_.world_incarnation=world_incarnation_;
        snapshot_.bounds=config_.world_bounds;snapshot_.paused=true;snapshot_.next_transaction=next_transaction_;
        snapshot_.last_result={Outcome::Retired,{},0,Phase::Retired,"World attachment retired"};
        snapshot_.metrics=metrics_;snapshot_.lifetime_metrics=lifetime_metrics();snapshot_.accounting=accounting_;
        return snapshot_;
    }
    const auto start=now_ns();const auto b=config_.world_bounds;
    // Edits can precede the next discovery pass. Never label an old catalogue
    // complete while new topology invalidations are waiting in World.
    refresh_admission(admission_.work_last);
    rebuild_terrain(true);
    if (include_world) for (std::size_t at=0;at<materials_.size();++at)
        materials_[at]=static_cast<std::uint16_t>(world_->stored_material(b.x+static_cast<std::int64_t>(at%b.width),
            b.y+static_cast<std::int64_t>(at/b.width)));
    const auto memory=registry_.memory_usage();
    metrics_.world_bytes=world_->resident_cell_bytes();
    metrics_.coordinator_bytes=sizeof(Coordinator)+sizeof(Pending)+materials_.capacity()*sizeof(std::uint16_t)+proposed_mask_.capacity()*sizeof(std::uint16_t)+
        raster_verdicts_.capacity()*sizeof(Outcome)+
        damaged_words_.capacity()*sizeof(std::uint8_t)+
        (raster_jobs_.capacity()+damaged_slots_.capacity()+proposed_indices_.capacity()+index_scratch_.capacity()+body_rasters_.size()*static_cast<std::size_t>(config_.limits.max_area)*2U+accepted_edit_occupancy_.capacity()+reserved_destination_indices_.capacity()+ingress_exclusion_indices_.capacity())*sizeof(std::uint32_t)+
        discovery_->storage_bytes()+
        component_.capacity()*sizeof(std::uint32_t)+exposures_.capacity()*sizeof(Exposure)+
        (ingress_fences_.capacity()+ingress_fences_backup_.capacity()+motion_contacts_.fences.capacity())*sizeof(PocketFence)+
        motion_contacts_.exposures.capacity()*sizeof(Exposure)+motion_contacts_.actual.capacity()*sizeof(PoseSample)+
        fire_opportunities_.capacity()*sizeof(std::uint32_t)+
        ingress_proposals_.capacity()*sizeof(TransferRequest)+
        receipts_.capacity()*sizeof(Receipt)+pending_->cells.capacity()*sizeof(Pending::Captured)+pending_->displaced.capacity()*sizeof(Pending::Displaced)+
        pending_->terrain.capacity()*sizeof(TerrainReceipt)+pending_->fragment_fences.capacity()*sizeof(PocketFence)+
        (terrain_pending_.capacity()+terrain_since_.capacity())*sizeof(std::uint64_t)+
        (terrain_claim_heads_.capacity()+terrain_claim_next_.capacity())*sizeof(std::uint16_t)+
        reserved_destinations_.capacity()+ingress_exclusion_.capacity()+relocations_.capacity()*sizeof(Relocation)+
        vacated_destinations_.capacity()*sizeof(std::uint32_t)+
        entry_material_.capacity()*sizeof(std::uint16_t)+(mask_words_.capacity()+accepted_words_.capacity())*sizeof(std::uint64_t)+room_.capacity()*sizeof(Room)+free_.capacity()*sizeof(FreeWord)+tile_rows_.capacity()*sizeof(tile_rows_[0])+
        facts_.size()*(sizeof(BodyFacts)+static_cast<std::size_t>(config_.limits.max_area)*(4U+2U*sizeof(BodyFacts::Run)))+
        relief_step_.capacity()+relief_root_.capacity()*sizeof(std::uint16_t)+relief_sources_.capacity()*sizeof(ReliefSource)+
        (relief_seen_.capacity()+relief_level_.capacity()+relief_exits_.capacity()+relief_tiles_.capacity())*sizeof(std::uint32_t)+
        protected_contact_sweeps_.capacity()*sizeof(ProtectedContactSweep)+
        protected_motion_claims_.capacity()*sizeof(ProtectedMotionClaim)+
        protected_motion_serial_scratch_.capacity()*sizeof(std::uint64_t)+
        protected_motion_relocations_.capacity()*sizeof(ProtectedMotionRelocation)+
        (bodies_.capacity()+body_backup_.capacity())*sizeof(BodyView)+terrain_.capacity()*sizeof(TerrainChunk)+
        (immutable_occupancy_.capacity()+immutable_occupancy_backup_.capacity()+shard_occupancy_.capacity()+
            micro_occupancy_.capacity()+micro_composed_immutable_.capacity())*
            sizeof(World::TransientCompositionCell)+
        fragment_placement_.targets.capacity()*sizeof(FragmentPlacementBarrier::Target)+
        fragment_placement_.terrain.capacity()*sizeof(TerrainReceipt)+
        world_->object_shard_mutations_->storage_bytes();
    for (const auto& tile:terrain_) metrics_.coordinator_bytes+=tile.rectangles.capacity()*sizeof(Rect);
    metrics_.live_bytes=memory.live_bytes+metrics_.coordinator_bytes+metrics_.world_bytes;
    metrics_.retained_bytes=memory.retained_bytes+metrics_.coordinator_bytes+metrics_.world_bytes;
    metrics_.peak_bytes=std::max(metrics_.peak_bytes,metrics_.retained_bytes);
    snapshot_={};snapshot_.session=session_;snapshot_.world_incarnation=world_incarnation_;
    snapshot_.next_transaction=next_transaction_;
    snapshot_.tick=world_->completed_tick_index();snapshot_.bounds=b;snapshot_.paused=paused();snapshot_.quarantined=quarantined_;
    snapshot_.last_result=last_result_;
    if (include_world) snapshot_.world_materials=materials_;
    snapshot_.terrain_chunks=terrain_;snapshot_.terrain_epoch=terrain_epoch_;
    snapshot_.shards=registry_.shards();snapshot_.fragment_hold=&registry_.fragment_hold();
    snapshot_.microfragment=&registry_.microfragment();snapshot_.microfragments=registry_.microfragments();snapshot_.bodies=bodies_;snapshot_.accounting=accounting_;snapshot_.admission=admission_;
    if (pending_->present && !pending_->reabsorption) snapshot_.promotion={true,pending_->shard,pending_->transaction,pending_->payload_digest,
        pending_->captured_tick,registry_.find(pending_->shard)->phase(),pending_->terrain,pending_->source_parent};
    if (pending_->present && pending_->reabsorption) snapshot_.reabsorption={true,pending_->world_committed,pending_->shard,
        pending_->transaction,pending_->payload_digest,pending_->captured_tick,pending_->source_body_generation,
        pending_->parent_geometry_revision,pending_->source_mask_digest,pending_->source_shape_digest,pending_->terrain};
    metrics_.snapshot_ns+=now_ns()-start;snapshot_.metrics=metrics_;snapshot_.lifetime_metrics=lifetime_metrics();
    return snapshot_;
}

#include "object_shard_microfragment.inc"
#include "object_shard_microfragment_retirement.inc"
#include "object_shard_microfragment_split.inc"
#include "object_shard_native_edit_with_micro.inc"

} // namespace cybersand::object_shard
