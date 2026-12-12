#include "lab.hpp"

#include <algorithm>
#include <limits>
#include <stdexcept>
#include <tuple>

namespace cybersand::terramechanics {
namespace {
constexpr std::int64_t coordinate_limit = 999'999'900;
bool valid_rect(RectI64 r) noexcept {
    return r.x >= -coordinate_limit && r.x <= coordinate_limit &&
           r.y >= -coordinate_limit && r.y <= coordinate_limit &&
           r.width > 0 && r.width <= 8192 && r.height > 0 && r.height <= 8192 &&
           r.width * r.height <= 8'388'608 &&
           r.x + r.width - 1 <= coordinate_limit && r.y + r.height - 1 <= coordinate_limit;
}
bool inside(RectI64 r, std::int64_t x, std::int64_t y) noexcept {
    return x >= r.x && y >= r.y && x < r.x + r.width && y < r.y + r.height;
}
bool contains(RectI64 a, RectI64 b) noexcept {
    return inside(a, b.x, b.y) && inside(a, b.x + b.width - 1, b.y + b.height - 1);
}
std::size_t bucket(std::int64_t x, std::size_t capacity) noexcept {
    return static_cast<std::size_t>(static_cast<std::uint64_t>(x) *
        0x9e3779b185ebca87ULL) & (capacity - 1U);
}
struct NativeStore {
    World& world;
    RectI64 region;
    bool in_bounds(std::int64_t x, std::int64_t y) const { return inside(region, x, y); }
    bool is_empty(std::int64_t x, std::int64_t y) const {
        return world.stored_material(x, y) == Material::Empty;
    }
    bool is_blocked(std::int64_t x, std::int64_t y) const {
        return world.transient_obstacle_at(x, y) != 0;
    }
    Material material(std::int64_t x, std::int64_t y) const { return world.stored_material(x, y); }
    bool supports(std::int64_t x, std::int64_t y) const {
        const auto m = material(x, y);
        const auto id = static_cast<std::size_t>(m);
        if (id >= kMaterialDefinitions.size()) return false;
        // Native Paste is a yielding liquid but deliberately supplies the mud
        // laboratory's ground. Other liquid/gas cells never support a berm.
        if (classify_native_cell(m, world.stored_state_b(x, y), true)) return true;
        const auto state = kMaterialDefinitions[id].state;
        return state == MaterialState::Solid || state == MaterialState::Powder;
    }
    bool move(std::int64_t sx, std::int64_t sy, std::int64_t dx, std::int64_t dy) {
        if (!in_bounds(sx, sy) || !in_bounds(dx, dy) || is_blocked(sx, sy) ||
            is_blocked(dx, dy) || world.has_failed() || world.is_tick_in_progress()) return false;
        return world.relocate_stored_cell(sx, sy, dx, dy);
    }
};
struct Surface {
    bool found = false, wet = false;
    std::int64_t x = 0, y = 0;
    Material material = Material::Empty;
    TerrainClass terrain = TerrainClass::Rock;
};
bool spend(TransferBudget& budget) noexcept {
    if (budget.examinations_remaining == 0) return false;
    --budget.examinations_remaining;
    return true;
}
bool wet_neighbor(NativeStore& store, std::int64_t x, std::int64_t y,
                  TransferBudget& budget) {
    bool wet = false;
    constexpr std::array<std::array<int, 2>, 4> offsets{{{{-1, 0}}, {{1, 0}}, {{0, -1}}, {{0, 1}}}};
    for (auto d : offsets) {
        if (!spend(budget)) break;
        if (store.in_bounds(x + d[0], y + d[1]) &&
            store.material(x + d[0], y + d[1]) == Material::Water &&
            store.world.liquid_mass(x + d[0], y + d[1]) != 0) wet = true;
    }
    return wet;
}
Surface surface(NativeStore& store, const LabConfig& cfg, std::int64_t x,
                std::int64_t hint, TransferBudget& budget) {
    Surface result;
    result.x = x;
    const auto low = std::max(cfg.prepared_region.y, hint - cfg.scan_up);
    const auto high = std::min(cfg.prepared_region.y + cfg.prepared_region.height - 1,
                               hint + cfg.scan_down);
    bool water_above = false;
    for (auto y = low; y <= high; ++y) {
        if (!spend(budget)) return result;
        if (store.is_blocked(x, y)) return result;
        const auto material = store.material(x, y);
        if (material == Material::Empty) continue;
        if (material == Material::Water) { water_above = true; continue; }
        const bool wet = wet_neighbor(store, x, y, budget) || water_above;
        const auto terrain = classify_native_cell(material, store.world.stored_state_b(x, y), true, wet);
        // Do not tunnel through an unrecognised carrier or barrier to find soil.
        if (!terrain) return result;
        return {true, wet, x, y, material, *terrain};
    }
    return result;
}
PressureLaw pressure_law(const SoilProfile& p, TerrainClass terrain) {
    return {p.base_bearing, p.stiffness_per_cell, p.compaction_strength,
            p.max_sinkage_cells, p.compaction_rate, rigid_terrain(terrain)};
}
ShearParameters shear_law(const SoilProfile& p) {
    return {p.friction_q8, static_cast<std::uint16_t>(p.cohesion * 256U),
            p.shear_scale_q8, p.erosion_threshold, p.slip_softening_q8};
}
void hash_number(std::uint64_t& h, std::uint64_t value, unsigned bytes = 8) noexcept {
    for (unsigned n = 0; n < bytes; ++n) {
        h ^= static_cast<std::uint8_t>(value >> (n * 8));
        h *= 1099511628211ULL;
    }
}
void append(std::vector<std::uint8_t>& bytes, std::uint64_t value, unsigned n = 8) {
    for (unsigned i = 0; i < n; ++i) bytes.push_back(static_cast<std::uint8_t>(value >> (i * 8)));
}
struct Reader {
    std::span<const std::uint8_t> bytes;
    std::size_t at = 0;
    bool good = true;
    std::uint64_t take(unsigned n = 8) {
        if (at > bytes.size() || n > bytes.size() - at) { good = false; return 0; }
        std::uint64_t value = 0;
        for (unsigned i = 0; i < n; ++i) value |= std::uint64_t{bytes[at++]} << (i * 8);
        return value;
    }
};
std::uint64_t config_hash(const LabConfig& c) noexcept {
    std::uint64_t h = 14695981039346656037ULL;
    // Advance for any future constitutive, scheduling or transport-law change.
    // Table tuning is independently bound below. This is a private lab format.
    constexpr std::uint64_t algorithm_version = 3;
    hash_number(h, algorithm_version);
    for (const auto& p : kSoilProfiles) {
        for (auto v : {std::uint32_t{p.base_bearing}, std::uint32_t{p.stiffness_per_cell},
                      std::uint32_t{p.compaction_strength}, std::uint32_t{p.max_sinkage_cells},
                      std::uint32_t{p.compaction_rate}, std::uint32_t{p.friction_q8},
                      std::uint32_t{p.cohesion}, std::uint32_t{p.shear_scale_q8},
                      std::uint32_t{p.erosion_threshold}, std::uint32_t{p.slip_softening_q8},
                      std::uint32_t{p.recovery_interval}, std::uint32_t{p.repose_drop},
                      std::uint32_t{p.relaxation_q8}}) hash_number(h, v);
    }
    for (const auto& r : {c.world_bounds, c.prepared_region}) {
        hash_number(h, static_cast<std::uint64_t>(r.x)); hash_number(h, static_cast<std::uint64_t>(r.y));
        hash_number(h, static_cast<std::uint64_t>(r.width)); hash_number(h, static_cast<std::uint64_t>(r.height));
    }
    hash_number(h,c.bind_native_continuation);
    for (auto v : {c.history_capacity, c.examination_budget, std::uint32_t{c.move_budget},
                  std::uint32_t{c.scan_up}, std::uint32_t{c.scan_down},
                  std::uint32_t{c.berm_margin}, std::uint32_t{c.lift_height}}) hash_number(h, v);
    // The original mode retains its exact v3 checkpoint fingerprint.
    // Experimental mode is domain-separated and cannot consume legacy soil.
    if (c.consolidated_shear) hash_number(h,0x31524548534e4f43ULL);
    if (c.pressure_consolidation) hash_number(h,0x3154455345525055ULL);
    if (c.distributed_pressure) hash_number(h,0x3154534944504d54ULL);
    if (c.gravity_bounded_berms) hash_number(h,0x314d524542564152ULL);
    if (c.bearing_redistribution) hash_number(h,0x3454534944524142ULL); // v4 loaded flank repose relief
    return h;
}
std::uint64_t native_checkpoint_binding(const World& world, const LabConfig& config) {
    if (!config.bind_native_continuation) return world.physical_state_hash();
    // This fingerprint is derived from the real authoritative native World at
    // the paused checkpoint boundary. No caller-supplied fingerprint or hidden
    // Rapier cache can substitute for actual canonical continuation bytes.
    const auto bytes=world.save_physical_state();
    std::uint64_t hash=14695981039346656037ULL;
    hash_number(hash,0x3253505943544dULL); // domain: TM-CYPS2
    hash_number(hash,bytes.size());
    for (const auto byte:bytes) hash_number(hash,byte,1);
    return hash;
}
} // namespace

TerrainLab::TerrainLab(World& world, LabConfig config) : world_(world), config_(config) {
    if (!valid_rect(config.world_bounds) || !valid_rect(config.prepared_region) ||
        !contains(config.world_bounds, config.prepared_region) ||
        config.history_capacity < 256 || config.history_capacity > kHistoryCapacity ||
        (config.history_capacity & (config.history_capacity - 1U)) != 0 ||
        config.examination_budget == 0 || config.examination_budget > 65536 ||
        config.move_budget == 0 || config.move_budget > 128 ||
        config.scan_up > 32 || config.scan_down == 0 || config.scan_down > 64 ||
        config.berm_margin == 0 || config.berm_margin > 32 ||
        config.lift_height == 0 || config.lift_height > 32 ||
        world.has_failed() || world.is_tick_in_progress()) {
        throw std::invalid_argument("terramechanics: invalid prepared region, budget or World lifetime");
    }
    histories_.resize(config.history_capacity);
    active_.resize(config.history_capacity);
    dirty_.reserve(config.history_capacity);
    world.reserve_region(config.prepared_region);
    world.reserve_temperature_region(config.prepared_region);
    world_identity_ = world.material_audition_world_id();
}
bool TerrainLab::ready() const noexcept {
    return !world_.has_failed() && !world_.is_tick_in_progress() &&
           world_.material_audition_world_id() == world_identity_;
}
std::size_t TerrainLab::history_storage_bytes() const noexcept {
    return histories_.capacity() * sizeof(History) +
        (active_.capacity()+dirty_.capacity()) * sizeof(std::uint16_t);
}
void TerrainLab::mark_dirty(History& entry) {
    if (entry.digest_dirty) return;
    entry.digest_dirty = true;
    // Constructor reserves one slot per possible history entry.
    dirty_.push_back(static_cast<std::uint16_t>(&entry-histories_.data()));
}
TerrainLab::History* TerrainLab::history(std::int64_t x, Response& result) {
    const auto first = bucket(x, histories_.size());
    for (std::size_t n = 0; n < kHistoryProbeLimit; ++n) {
        ++result.history_probes;
        const auto index = (first + n) & (histories_.size() - 1U);
        auto& slot = histories_[index];
        if (slot.occupied && slot.x == x) { mark_dirty(slot); return &slot; }
        if (!slot.occupied) {
            if (history_count_ == histories_.size()) break;
            slot.occupied = true;
            slot.x = x;
            active_[history_count_++] = static_cast<std::uint16_t>(index);
            hash_number(roster_digest_,index,2);
            mark_dirty(slot);
            return &slot;
        }
    }
    result.history_limited = true;
    return nullptr;
}
const TerrainLab::History* TerrainLab::existing_history(std::int64_t x) const noexcept {
    const auto first=bucket(x,histories_.size());
    for (std::size_t n=0;n<kHistoryProbeLimit;++n) {
        const auto& h=histories_[(first+n)&(histories_.size()-1U)];
        if (!h.occupied) return nullptr;
        if (h.x==x) return &h;
    }
    return nullptr;
}

Response TerrainLab::apply(const Contact& c) {
    return apply(c, {config_.examination_budget, config_.move_budget});
}
Response TerrainLab::apply(const Contact& c, StepBudget limit) {
    return apply(c,limit,nullptr,0);
}

bool TerrainLab::prepare_pressure_frame(std::span<const Contact> contacts, StepBudget limit,
                                        PressureFrame& frame) {
    frame.group_for.fill(PressureFrame::kMissing);
    if (!ready() || contacts.size()>PressureFrame::kContacts) return false;
    NativeStore store{world_,config_.prepared_region};
    auto remaining=limit.examinations;
    for (std::size_t index=0;index<contacts.size();++index) {
        const auto& c=contacts[index];
        if (c.left < -coordinate_limit || c.left > coordinate_limit ||
            c.surface_y < -coordinate_limit || c.surface_y > coordinate_limit ||
            c.width == 0 || c.width > PressureFrame::kWidth || c.out_of_plane_width == 0 ||
            c.out_of_plane_width > 32 || std::uint32_t{c.width}*c.out_of_plane_width > 4096 ||
            c.normal_load > 1'000'000 || c.duration_q8 > 256 ||
            c.velocity_q8 < -16384 || c.velocity_q8 > 16384 ||
            c.slip_q8 < -16384 || c.slip_q8 > 16384 ||
            !inside(config_.prepared_region,c.left,c.surface_y) ||
            !inside(config_.prepared_region,c.left+c.width-1,c.surface_y)) return false;
        if (!c.normal_load || !c.duration_q8) continue;
        const auto quota=std::min(config_.examination_budget,
            remaining/static_cast<std::uint32_t>(contacts.size()-index));
        TransferBudget budget{quota,0};
        std::array<Surface,PressureFrame::kWidth> samples{};
        std::size_t count=0;
        for (std::uint32_t offset=0;offset<c.width && budget.examinations_remaining;++offset) {
            const auto s=surface(store,config_,c.left+offset,c.surface_y,budget);
            if (s.found) samples[count++]=s;
        }
        const auto used=quota-budget.examinations_remaining;
        remaining-=used; frame.examinations[index]=used; frame.total_examinations+=used;
        if (!budget.examinations_remaining) return false; // no partially sampled load admission
        if (!count) continue;
        const auto load_q8=std::uint64_t{c.normal_load}*kPressureOneQ8;
        frame.supported_load_q8+=load_q8;
        for (std::size_t n=0;n<count;++n) {
            const auto& s=samples[n];
            // Prefix differences distribute every Q8 load unit exactly, even
            // when a station's actual supported count does not divide load.
            const auto share=load_q8*(n+1)/count-load_q8*n/count;
            const auto slot=index*PressureFrame::kWidth+static_cast<std::size_t>(s.x-c.left);
            frame.entries[frame.count++]={s.x,s.y,share,c.out_of_plane_width,c.duration_q8,
                static_cast<std::uint16_t>(slot),s.material,s.terrain,false,false};
        }
    }
    const auto less=[](const PressureFrame::Entry& a,const PressureFrame::Entry& b) {
        return std::tie(a.x,a.y,a.material,a.terrain,a.slot)<std::tie(b.x,b.y,b.material,b.terrain,b.slot);
    };
    std::sort(frame.entries.begin(),frame.entries.begin()+static_cast<std::ptrdiff_t>(frame.count),less);
    for (std::size_t start=0;start<frame.count;) {
        std::size_t end=start+1;
        while (end<frame.count && frame.entries[end].x==frame.entries[start].x) ++end;
        auto& root=frame.entries[start];
        bool ambiguous=false;
        for (auto i=start+1;i<end;++i) {
            const auto& e=frame.entries[i];
            ambiguous=ambiguous || e.y!=root.y || e.material!=root.material ||
                e.terrain!=root.terrain || e.duration!=root.duration;
        }
        if (ambiguous) {
            ++frame.ambiguous_columns;
            for (auto i=start;i<end;++i) {
                auto& e=frame.entries[i]; e.ambiguous=true;
                frame.group_for[e.slot]=static_cast<std::uint16_t>(i);
                frame.distributed_load_q8+=e.load_q8;
            }
        } else {
            frame.group_for[root.slot]=static_cast<std::uint16_t>(start);
            for (auto i=start+1;i<end;++i) {
                const auto& e=frame.entries[i]; root.load_q8+=e.load_q8;
                // No out-of-plane offset exists in this side-profile wire;
                // conservatively use the widest actual footprint, not summed
                // overlapping area or invented lateral support.
                root.width=std::max(root.width,e.width);
                frame.group_for[e.slot]=static_cast<std::uint16_t>(start);
                ++frame.merged_contributions;
            }
            frame.distributed_load_q8+=root.load_q8;
        }
        start=end;
    }
    frame.complete=frame.supported_load_q8==frame.distributed_load_q8;
    return frame.complete;
}

Response TerrainLab::apply(const Contact& c, StepBudget limit, PressureFrame* frame,
                           std::size_t frame_contact, const TransportFootprint* footprint) {
    Response result;
    const auto examination_limit = std::min(config_.examination_budget, limit.examinations);
    const auto move_limit = std::min<std::uint32_t>(config_.move_budget, limit.moves);
    if (!ready()) { result.outcome = ContactOutcome::WorldUnavailable; return result; }
    if (c.left < -coordinate_limit || c.left > coordinate_limit ||
        c.surface_y < -coordinate_limit || c.surface_y > coordinate_limit ||
        c.width == 0 || c.width > 128 || c.out_of_plane_width == 0 || c.out_of_plane_width > 32 ||
        std::uint32_t{c.width} * c.out_of_plane_width > 4096 || c.normal_load > 1'000'000 ||
        c.velocity_q8 < -16384 || c.velocity_q8 > 16384 ||
        c.slip_q8 < -16384 || c.slip_q8 > 16384 || c.duration_q8 > 256) return result;
    const auto right = c.left + c.width - 1;
    if (!inside(config_.prepared_region, c.left, c.surface_y) ||
        !inside(config_.prepared_region, right, c.surface_y)) {
        result.outcome = ContactOutcome::OutsidePreparedRegion; return result;
    }
    result.outcome = ContactOutcome::Applied;
    // An unloaded/zero-time request does not mutate even the laboratory history.
    if (c.normal_load == 0 || c.duration_q8 == 0) return result;
    if (sequence_ == std::numeric_limits<std::uint64_t>::max()) {
        result.outcome = ContactOutcome::WorldUnavailable; return result;
    }
    if (examination_limit == 0) {
        result.work_limited = true; result.metrics_complete = false; return result;
    }
    NativeStore store{world_, config_.prepared_region};
    TransferBudget budget{examination_limit, move_limit};
    struct Sample {
        Surface surface;
        History* history = nullptr;
        std::uint32_t pressure_requests = 0, shear_requests = 0, moved = 0;
        bool blocked = false;
    };
    std::array<Sample, 128> samples{};
    std::size_t count = 0;
    for (std::uint32_t i = 0; i < c.width; ++i) {
        auto s = surface(store, config_, c.left + i, c.surface_y, budget);
        if (s.found) samples[count++].surface = s;
        if (budget.examinations_remaining == 0) {
            result.work_limited = true; result.metrics_complete = false;
            result.examined_cells = examination_limit; return result;
        }
    }
    result.supported_columns = static_cast<std::uint32_t>(count);
    if (count == 0) {
        result.outcome = ContactOutcome::NoSupport;
        result.examined_cells = examination_limit - budget.examinations_remaining;
        return result;
    }
    ++sequence_;
    const auto area = static_cast<std::uint32_t>(count) * c.out_of_plane_width;
    std::uint64_t sum_pressure = 0, sum_support = 0, sum_traction = 0, sum_capacity = 0, sum_resistance = 0;
    for (std::size_t i = 0; i < count; ++i) {
        auto& sample = samples[i];
        auto& s = sample.surface;
        auto* h = history(s.x, result);
        sample.history = h;
        if (!h) { sample.blocked = true; result.metrics_complete = false; continue; }
        const auto old_terrain = h->soil.terrain;
        const bool reset = refresh_history(h->soil, s.material, s.terrain, s.y);
        if (reset) { h->pressure_residual_q8 = 0; h->shear = {}; }
        if (old_terrain != s.terrain) h->shear = {};
        h->soil.moisture = s.wet ? 255 : h->soil.moisture;
        h->last_contact = sequence_;
        const auto& p = soil_profile(s.terrain);
        // Sample the entry state: the current contact cannot use future compaction.
        const auto erosion_scale = config_.consolidated_shear && !rigid_terrain(s.terrain)
            ? consolidation_work_scale_q8(h->soil.compaction_q8,p.compaction_strength,h->soil.moisture)
            : std::uint16_t{256};
        const auto depth = static_cast<std::uint32_t>(std::clamp<std::int64_t>(
            s.y - h->soil.reference_y, 0, 32)) * 256U;
        PressureInput pressure_input{c.normal_load, area, depth, h->soil.compaction_q8,
            c.duration_q8, h->soil.compaction_residual};
        bool advance_pressure=true;
        if (frame) {
            auto* shared=frame->lookup(frame_contact,static_cast<std::size_t>(s.x-c.left));
            if (!shared) {
                advance_pressure=false; ++result.pressure_stale_samples;
                result.metrics_complete=false;
            } else if (shared->ambiguous) {
                // Existing x-keyed history cannot distinguish layered surfaces.
                // Preserve the established per-contact law, flag the limitation.
                result.metrics_complete=false;
            } else {
                const auto intensity=(shared->load_q8+shared->width-1U)/shared->width;
                pressure_input.aggregate_pressure_q8=static_cast<std::uint32_t>(
                    std::min<std::uint64_t>(intensity,std::numeric_limits<std::uint32_t>::max()));
                advance_pressure=!shared->claimed;
                if (advance_pressure && (shared->y!=s.y || shared->material!=s.material || shared->terrain!=s.terrain)) {
                    advance_pressure=false; ++result.pressure_stale_samples;
                    result.metrics_complete=false;
                }
                shared->claimed=true;
            }
            if (!advance_pressure) pressure_input.duration_q8=0;
        }
        const auto law = pressure_law(p, s.terrain);
        const auto pr = config_.pressure_consolidation
            ? evaluate_consolidating_pressure(law, pressure_input)
            : evaluate_pressure(law, pressure_input);
        if (!pr.valid) { sample.blocked = true; continue; }
        result.constitutive_clamped = result.constitutive_clamped || pr.clamped;
        result.depth_limited = result.depth_limited || pr.sinkage_limited;
        if (advance_pressure) {
            h->soil.compaction_q8 = pr.compaction_next_q8;
            h->soil.compaction_residual = pr.compaction_residual;
        }
        sum_pressure += pr.pressure_q8; sum_support += pr.support_q8;
        if (advance_pressure) {
            const auto remaining = pr.target_sinkage_q8 > depth ? pr.target_sinkage_q8 - depth : 0U;
            const auto credit = std::min<std::uint32_t>(remaining,
                pr.additional_sinkage_q8 + h->pressure_residual_q8);
            sample.pressure_requests = credit / 256U;
            h->pressure_residual_q8 = static_cast<std::uint16_t>(credit % 256U);
        }
        auto sh = evaluate_shear({c.normal_load, area, c.slip_q8, c.velocity_q8,
                                 c.duration_q8, static_cast<std::uint16_t>(move_limit), erosion_scale}, shear_law(p), h->shear);
        if (!sh.valid) { sample.blocked = true; continue; }
        sum_traction += sh.traction_proxy_q8; sum_capacity += sh.traction_limit_q8;
        sum_resistance += sh.resistance_proxy_q8;
        sample.shear_requests = rigid_terrain(s.terrain) ? 0U : sh.requested_cells;
        result.saturated_requests += sh.saturated_cells;
        if (rigid_terrain(s.terrain)) sample.pressure_requests = 0;
        result.pressure_requested_cells += sample.pressure_requests;
    }
    result.pressure_q8 = static_cast<std::uint32_t>(sum_pressure / count);
    result.support_q8 = static_cast<std::uint32_t>(sum_support / count);
    result.traction_q8 = static_cast<std::uint32_t>(sum_traction / count);
    result.traction_capacity_q8 = static_cast<std::uint32_t>(sum_capacity / count);
    result.resistance_q8 = static_cast<std::uint32_t>(sum_resistance / count);
    // Round-robin layers avoid giving the first column the entire work budget.
    // The immutable source footprint prevents reprocessing newly deposited cells.
    const auto start = static_cast<std::size_t>(sequence_ % count);
    for (std::uint32_t layer = 0; layer < 32 && budget.moves_remaining != 0; ++layer) {
        bool requested = false;
        for (std::size_t n = 0; n < count && budget.moves_remaining != 0; ++n) {
            auto& s = samples[(start + n) % count];
            if (s.blocked || !s.history || (s.pressure_requests == 0 && s.shear_requests == 0)) continue;
            requested = true;
            const auto y = s.surface.y + s.moved;
            if (y - s.history->soil.reference_y >= 32 || !spend(budget)) {
                s.blocked = true; result.work_limited = true;
                result.depth_limited = result.depth_limited || y - s.history->soil.reference_y >= 32;
                continue;
            }
            if (store.material(s.surface.x, y) != s.surface.material || store.is_blocked(s.surface.x, y)) {
                s.blocked = true; ++result.refused_moves; continue;
            }
            const bool wet = wet_neighbor(store, s.surface.x, y, budget);
            const auto current_class = classify_native_cell(s.surface.material,
                world_.stored_state_b(s.surface.x, y), true, wet || s.surface.wet);
            if (!current_class || *current_class != s.surface.terrain || budget.examinations_remaining == 0) {
                s.blocked = true; ++result.refused_moves;
                if (budget.examinations_remaining == 0) result.work_limited = true;
                continue;
            }
            const bool shear = s.shear_requests != 0 &&
                (s.pressure_requests == 0 || ((layer + sequence_) & 1U) != 0);
            std::int8_t direction = s.surface.x < c.left + c.width / 2 ? -1 : 1;
            if (c.slip_q8 != 0 && !c.pivot) direction = c.slip_q8 > 0 ? -1 : 1;
            if (c.pivot && c.slip_q8 < 0) direction = static_cast<std::int8_t>(-direction);
            TransferRequest request{s.surface.x, y, c.left, right, direction,
                                    config_.berm_margin, config_.lift_height};
            request.search_start = static_cast<std::uint8_t>((sequence_ +
                static_cast<std::uint64_t>(s.surface.x - c.left) + layer * 3U) % config_.berm_margin);
            // Keep the same route, occupancy, movement and examination bounds.
            // Use the existing material repose scale as an admissible local
            // uplift of displaced matter, not a new propulsion/work source.
            // Search other legal berths rather than stacking a hard spike.
            if (config_.gravity_bounded_berms)
                request.maximum_deposit_rise=soil_profile(s.surface.terrain).repose_drop;
            TransferResult moved;
            bool redistributed=false;
            bool flank_relief=false;
            std::int64_t relief_source_x=0,relief_source_y=0;
            // V4: a loaded footprint straddles a real rut and an elevated
            // flank crest. Spend existing pressure OR signed shear work on conservative
            // downhill repose relief rather than generating another crest.
            // Occupancy, tuple conservation and both finite budgets remain
            // authoritative: no force, lift, storage or extra work credit.
            if ((shear ? s.shear_requests != 0 : s.pressure_requests != 0) &&
                config_.bearing_redistribution &&
                footprint && footprint->left<=c.left && footprint->right>=right &&
                footprint->right-footprint->left<128 &&
                y>s.history->soil.reference_y) {
                const auto repose=soil_profile(s.surface.terrain).repose_drop;
                for (std::size_t d=1;d<count && !flank_relief && budget.examinations_remaining;++d) {
                    for (int side=0;side<2 && !flank_relief;++side) {
                        const auto index=static_cast<std::int64_t>((start+n)%count);
                        const auto k=index+(side==0?static_cast<std::int64_t>(d):-static_cast<std::int64_t>(d));
                        if (k<0 || k>=static_cast<std::int64_t>(count)) continue;
                        const auto& crest=samples[static_cast<std::size_t>(k)];
                        if (crest.blocked || crest.moved || crest.surface.material!=s.surface.material ||
                            crest.surface.terrain!=s.surface.terrain ||
                            (shear && (crest.surface.x>s.surface.x?-1:1)!=direction)) continue;
                        // Normal short station scans can start inside a high
                        // berm. Walk upward through the known same native soil
                        // until its real top, never through air or body masks.
                        // An overhead hull must not conceal a valid lower route.
                        auto current=crest.surface;
                        bool crest_valid=true;
                        for (std::uint32_t up=0;up<config_.lift_height;++up) {
                            if (!spend(budget)) {crest_valid=false;break;}
                            const auto above=current.y-1;
                            if (!store.in_bounds(current.x,above) ||
                                store.is_blocked(current.x,above) ||
                                store.is_empty(current.x,above)) break;
                            if (store.material(current.x,above)!=current.material) {
                                crest_valid=false;break;
                            }
                            current.y=above;
                        }
                        if (!crest_valid || y-current.y<static_cast<std::int64_t>(repose) ||
                            !store.in_bounds(current.x,current.y) ||
                            store.is_blocked(current.x,current.y)) continue;
                        const auto actual=classify_native_cell(current.material,
                            world_.stored_state_b(current.x,current.y),true,
                            wet_neighbor(store,current.x,current.y,budget));
                        if (!actual || *actual!=s.surface.terrain) continue;
                        TransferRequest relief{current.x,current.y,
                            std::min(current.x,s.surface.x+1),
                            std::max(current.x,s.surface.x-1),
                            static_cast<std::int8_t>(current.x>s.surface.x?-1:1),
                            1,config_.lift_height};
                        relief.maximum_deposit_rise=0;
                        relief.required_deposit_y=y-1;
                        moved=transfer_to_berm(store,relief,budget);
                        if (moved.outcome==TransferOutcome::Moved) {
                            redistributed=true;flank_relief=true;
                            relief_source_x=current.x;relief_source_y=current.y;
                        } else if (moved.outcome==TransferOutcome::BudgetExhausted) {
                            break;
                        }
                    }
                }
            }
            if (!redistributed && config_.bearing_redistribution && footprint &&
                footprint->left<=c.left && footprint->right>=right &&
                footprint->right-footprint->left<128) {
                // Only an existing pressure/shear request can move a parcel.
                // Prefer a known depressed same-material surface anywhere
                // inside the actual assembly's transport span, including the
                // currently loaded station. This is the actual footprint that
                // is producing the rut; excluding it prevents conservative
                // lateral equalization exactly where bearing is lost.
                // A >=2-cell top-to-top drop strictly reduces local relief;
                // moving one parcel cannot merely invert a one-cell step.
                // Search nearest first in the work direction. Pressure can
                // spread both ways; longitudinal shear retains its direction.
                for (int side=0;side<(shear?1:2) && !redistributed && budget.examinations_remaining;++side) {
                    const auto dir=side==0?direction:-direction;
                    for (std::int64_t d=1;d<=config_.berm_margin && budget.examinations_remaining;++d) {
                        const auto tx=s.surface.x+dir*d;
                        if (tx<footprint->left || tx>footprint->right) break;
                        const auto* target=existing_history(tx);
                        if (!target || !target->soil.valid || target->soil.native_material!=s.surface.material ||
                            target->soil.terrain!=s.surface.terrain ||
                            target->soil.reference_y-y>config_.lift_height ||
                            y-target->soil.reference_y>config_.lift_height) continue;
                        const auto observed=surface(store,config_,tx,target->soil.reference_y,budget);
                        if (!observed.found || observed.material!=s.surface.material ||
                            observed.terrain!=s.surface.terrain || observed.y<=target->soil.reference_y ||
                            observed.y-y<2 || observed.y-y>config_.lift_height) continue;
                        auto local=request;
                        local.direction=static_cast<std::int8_t>(dir);
                        local.left=dir>0?s.surface.x:tx+1;
                        local.right=dir>0?tx-1:s.surface.x;
                        local.margin=1; local.search_start=0;
                        local.maximum_deposit_rise=0;
                        local.required_deposit_y=observed.y-1;
                        moved=transfer_to_berm(store,local,budget);
                        if (moved.outcome==TransferOutcome::Moved) { redistributed=true; break; }
                        if (moved.outcome==TransferOutcome::BudgetExhausted) break;
                    }
                }
                // No internal berm building between two loaded stations.
                // Preserve the same work and route limits for exterior soil.
                request.left=footprint->left; request.right=footprint->right;
                if (!shear && !c.pivot)
                    request.direction=s.surface.x<request.left+(request.right-request.left+1)/2?-1:1;
                request.maximum_deposit_rise=soil_profile(s.surface.terrain).repose_drop;
            }
            if (!redistributed) moved=transfer_to_berm(store, request, budget);
            if (redistributed) ++result.bearing_redistribution_moves;
            if (moved.outcome != TransferOutcome::Moved) {
                s.blocked = true; ++result.refused_moves;
                if (moved.outcome == TransferOutcome::BudgetExhausted) result.work_limited = true;
                continue;
            }
            if (flank_relief) {
                // This source was the crest: the loaded rut was backfilled,
                // never excavated. Rebase subsequent station-level sampling.
                s.surface.y=moved.dy-static_cast<std::int64_t>(s.moved);
            } else {
                ++s.moved;
            }
            if (shear) { --s.shear_requests; ++result.shear_moves; }
            else { --s.pressure_requests; ++result.pressure_moves; }
            ++result.removed_cells; ++result.deposited_cells;
            result.moves[result.move_count++] = {
                flank_relief?relief_source_x:s.surface.x,
                flank_relief?relief_source_y:y,
                moved.dx, moved.dy, s.surface.material, shear};
            if (s.surface.terrain == TerrainClass::Vegetation)
                result.cover_crushed += crush_cover(s.history->soil, 32U * 256U);
            // Deposited berms join the same finite recovery roster as the rut.
            if (auto* destination = history(moved.dx, result)) {
                if (!destination->soil.valid) destination->soil = initial_history(
                    s.surface.material, s.surface.terrain, moved.dy + 1);
            }
        }
        if (!requested || budget.examinations_remaining == 0) break;
    }
    std::uint64_t sinkage = 0, compaction = 0;
    for (std::size_t i = 0; i < count; ++i) {
        const auto& sample = samples[i];
        if (sample.pressure_requests || sample.shear_requests) result.work_limited = true;
        if (!sample.history) continue;
        // Re-read geometry: requested motion is never counted as actual sinkage.
        const auto observed = surface(store, config_, sample.surface.x, c.surface_y, budget);
        if (!observed.found) { result.metrics_complete = false; continue; }
        const auto depth = static_cast<std::uint32_t>(std::max<std::int64_t>(
            0, observed.y - sample.history->soil.reference_y)) * 256U;
        sinkage += depth;
        result.max_sinkage_q8 = std::max(result.max_sinkage_q8, depth);
        compaction += sample.history->soil.compaction_q8;
    }
    result.mean_sinkage_q8 = static_cast<std::uint32_t>(sinkage / count);
    result.mean_compaction_q8 = static_cast<std::uint32_t>(compaction / count);
    result.examined_cells = examination_limit - budget.examinations_remaining;
    if (budget.examinations_remaining == 0) result.work_limited = true;
    return result;
}

RecoveryReport TerrainLab::recover(std::uint32_t elapsed_ticks, std::uint32_t column_budget) {
    return recover_unloaded(elapsed_ticks, column_budget, {},
                            {config_.examination_budget, config_.move_budget});
}
RecoveryReport TerrainLab::recover_unloaded(std::uint32_t elapsed_ticks,
        std::uint32_t column_budget, std::span<const RectI64> loaded, StepBudget limit) {
    RecoveryReport report;
    if (loaded.size() > 24) { report.work_limited = true; return report; }
    const auto examination_limit = std::min(config_.examination_budget, limit.examinations);
    const auto move_limit = std::min<std::uint32_t>(config_.move_budget, limit.moves);
    const auto protected_cell = [&](std::int64_t x, std::int64_t y) {
        for (const auto& region : loaded) if (inside(region,x,y)) return true;
        return false;
    };
    if (!ready() || elapsed_ticks == 0 || history_count_ == 0 || column_budget == 0) return report;
    NativeStore store{world_, config_.prepared_region};
    TransferBudget budget{examination_limit, move_limit};
    const auto count = std::min<std::size_t>({column_budget, 128U, history_count_});
    for (std::size_t i = 0; i < count && budget.examinations_remaining != 0; ++i) {
        auto& h = histories_[active_[recovery_cursor_++ % history_count_]];
        ++report.columns_visited;
        if (!h.soil.valid) continue;
        bool loaded_column = false;
        for (const auto& region : loaded) {
            if (h.x >= region.x && h.x < region.x + region.width &&
                h.soil.reference_y + config_.scan_down >= region.y &&
                h.soil.reference_y - config_.scan_up < region.y + region.height) {
                loaded_column = true; break;
            }
        }
        if (loaded_column) {
            ++report.loaded_columns; report.deferred_ticks += elapsed_ticks; continue;
        }
        auto s = surface(store, config_, h.x, h.soil.reference_y, budget);
        if (budget.examinations_remaining == 0) break;
        if (!s.found) continue;
        mark_dirty(h);
        const auto old = h.soil.terrain;
        if (refresh_history(h.soil, s.material, s.terrain, s.y) || old != s.terrain) {
            h.shear = {}; h.pressure_residual_q8 = 0;
        }
        const auto r = recover_history(h.soil, {elapsed_ticks, s.wet, false});
        h.soil = r.state;
        report.deferred_ticks += r.deferred_ticks;
        if (!r.slump_due || budget.moves_remaining == 0) continue;
        const auto empty = [&](std::int64_t x, std::int64_t y) {
            return spend(budget) && store.in_bounds(x, y) && !protected_cell(x,y) && !store.is_blocked(x, y) && store.is_empty(x, y);
        };
        RecoveryNeighborhood nb;
        nb.below_empty = empty(s.x, s.y + 1);
        // Requiring the same-height side vacancy prevents diagonal corner cuts.
        const bool left = empty(s.x - 1, s.y), right = empty(s.x + 1, s.y);
        nb.left_diagonal_empty = left && empty(s.x - 1, s.y + 1);
        nb.right_diagonal_empty = right && empty(s.x + 1, s.y + 1);
        const auto drop = [&](std::int64_t x) {
            std::uint8_t depth = 0;
            for (std::uint8_t d = 1; d <= 8; ++d) {
                if (!empty(x, s.y + d)) break;
                depth = d;
            }
            return depth;
        };
        if (nb.left_diagonal_empty) nb.left_drop = drop(s.x - 1);
        if (nb.right_diagonal_empty) nb.right_drop = drop(s.x + 1);
        nb.prefer_right = ((sequence_ + i) & 1U) != 0;
        const auto proposal = propose_recovery_move(s.terrain, true, nb);
        const auto dx = proposal == RecoveryMove::Left ? -1 : proposal == RecoveryMove::Right ? 1 : 0;
        if (proposal != RecoveryMove::None && budget.examinations_remaining != 0 &&
            store.move(s.x, s.y, s.x + dx, s.y + 1)) {
            --budget.moves_remaining;
            ++report.moved_cells; ++report.removed_cells; ++report.deposited_cells;
            report.moves[report.move_count++]={s.x,s.y,s.x+dx,s.y+1,s.material,false};
            Response ignored;
            if (auto* destination = history(s.x + dx, ignored)) {
                if (!destination->soil.valid) destination->soil = initial_history(s.material, s.terrain,
                    std::min(s.y + 2, config_.prepared_region.y + config_.prepared_region.height - 1));
            }
            report.work_limited = report.work_limited || ignored.history_limited;
        }
    }
    recovery_cursor_ %= history_count_;
    report.examined_cells = examination_limit - budget.examinations_remaining;
    report.work_limited = report.work_limited || budget.examinations_remaining == 0 || budget.moves_remaining == 0;
    return report;
}
void TerrainLab::invalidate_history(RectI64 region) {
    if (!valid_rect(region)) return;
    // Brush/tool edits have a bounded x footprint. Probe those keys directly,
    // rather than scanning every previously visited expedition column.
    const auto left=std::max(region.x,config_.prepared_region.x);
    const auto right=std::min(region.x+region.width,
        config_.prepared_region.x+config_.prepared_region.width);
    for (auto x=left;x<right;++x) {
        const auto first=bucket(x,histories_.size());
        for (std::size_t n=0;n<kHistoryProbeLimit;++n) {
            auto& h=histories_[(first+n)&(histories_.size()-1U)];
            if (!h.occupied) break;
            if (h.x!=x) continue;
            if (h.soil.reference_y+config_.scan_down>=region.y &&
                h.soil.reference_y-config_.scan_up<region.y+region.height) {
                mark_dirty(h);
                h.soil={}; h.shear={}; h.pressure_residual_q8=0; h.last_contact=0;
            }
            break;
        }
    }
}
std::uint64_t TerrainLab::state_hash() const noexcept {
    // The exact diagnostic content hash updates only touched entries. The
    // position-sensitive roster digest separately binds recovery visitation
    // order; XOR combines independently slot-keyed entry digests, not native
    // material authority. Checkpoint bytes retain their full checksum.
    hash_columns_last_call_=dirty_.size();
    for (const auto slot:dirty_) {
        const auto& e=histories_[slot];
        std::uint64_t next=14695981039346656037ULL;
        hash_number(next,slot); hash_number(next,static_cast<std::uint64_t>(e.x));
        hash_number(next,static_cast<std::uint64_t>(e.soil.reference_y));
        hash_number(next,e.soil.compaction_q8); hash_number(next,e.soil.compaction_residual);
        hash_number(next,e.soil.recovery_phase); hash_number(next,e.soil.moisture); hash_number(next,e.soil.cover);
        hash_number(next,static_cast<std::uint8_t>(e.soil.native_material));
        hash_number(next,static_cast<std::uint8_t>(e.soil.terrain)); hash_number(next,e.soil.valid);
        hash_number(next,e.shear.fractional_dose_q24); hash_number(next,e.shear.resistance_identity);
        hash_number(next,e.pressure_residual_q8); hash_number(next,e.last_contact);
        content_digest_^=e.digest^next;
        e.digest=next; e.digest_dirty=false;
    }
    dirty_.clear();
    auto h=config_hash(config_);
    hash_number(h,2); // diagnostic aggregation scheme, not the save format
    hash_number(h,sequence_); hash_number(h,history_count_); hash_number(h,recovery_cursor_);
    hash_number(h,roster_digest_); hash_number(h,content_digest_);
    return h;
}
std::vector<std::uint8_t> TerrainLab::save_state() const {
    if (!ready() || world_.physical_state_format_version() == 0)
        throw std::invalid_argument("terramechanics: World cannot save exact continuation");
    std::vector<std::uint8_t> bytes;
    bytes.reserve(64 + history_count_ * 64);
    append(bytes, 0x31544d4c43595343ULL); // CSYCLMT1, private lab companion format
    append(bytes, config_hash(config_)); append(bytes, native_checkpoint_binding(world_,config_));
    append(bytes, sequence_); append(bytes, history_count_, 4); append(bytes, recovery_cursor_, 4);
    for (std::size_t i = 0; i < history_count_; ++i) {
        const auto index = active_[i]; const auto& e = histories_[index];
        append(bytes, index, 2); append(bytes, static_cast<std::uint64_t>(e.x));
        append(bytes, static_cast<std::uint64_t>(e.soil.reference_y));
        append(bytes, e.soil.compaction_q8, 2); append(bytes, e.soil.recovery_phase, 2);
        append(bytes, e.soil.compaction_residual, 1); append(bytes, e.soil.moisture, 1); append(bytes, e.soil.cover, 1);
        append(bytes, static_cast<std::uint8_t>(e.soil.native_material), 1);
        append(bytes, static_cast<std::uint8_t>(e.soil.terrain), 1); append(bytes, e.soil.valid, 1);
        append(bytes, e.shear.fractional_dose_q24); append(bytes, e.shear.resistance_identity, 4);
        append(bytes, e.pressure_residual_q8, 2); append(bytes, e.last_contact);
    }
    std::uint64_t hash = 14695981039346656037ULL;
    for (auto b : bytes) hash_number(hash, b, 1);
    append(bytes, hash);
    return bytes;
}
bool TerrainLab::restore_state(std::span<const std::uint8_t> bytes, std::string& error) {
    const auto refuse = [&](const char* why) {
        // Construct then swap: no overlapping string replacement is needed.
        // GCC 13 otherwise emits _M_replace_cold (GLIBCXX_3.4.31), beyond
        // the pinned portable Linux runtime floor (GLIBCXX_3.4.30).
        std::string message(why);
        error.swap(message);
        return false;
    };
    if (!ready()) return refuse("World is unavailable or was reset");
    constexpr std::size_t record_size = 50;
    if (bytes.size() < 48 || bytes.size() > 48 + histories_.size() * record_size)
        return refuse("Invalid checkpoint size");
    Reader reader{bytes};
    if (reader.take() != 0x31544d4c43595343ULL) return refuse("Unknown laboratory checkpoint version");
    if (reader.take() != config_hash(config_)) return refuse("Prepared region or contact budgets differ");
    if (reader.take() != native_checkpoint_binding(world_,config_))
        return refuse("Checkpoint belongs to different World continuation");
    const auto sequence = reader.take(); const auto count = reader.take(4); const auto cursor = reader.take(4);
    if (count > histories_.size() || bytes.size() != 48 + count * record_size ||
        (count == 0 ? cursor != 0 : cursor >= count)) return refuse("Invalid history dimensions");
    std::uint64_t hash = 14695981039346656037ULL;
    for (auto b : bytes.first(bytes.size() - 8)) hash_number(hash, b, 1);
    Reader tail{bytes.last(8)};
    if (tail.take() != hash) return refuse("Checkpoint checksum mismatch");
    // Temporary storage is allocated only by explicit checkpoint restore.
    auto candidate = std::make_unique<std::vector<History>>(histories_.size());
    std::vector<std::uint16_t> active(histories_.size());
    for (std::size_t i = 0; i < count; ++i) {
        const auto index = reader.take(2);
        if (index >= histories_.size() || (*candidate)[index].occupied) return refuse("Duplicate or invalid history slot");
        auto& e = (*candidate)[index];
        e.occupied = true; e.x = static_cast<std::int64_t>(reader.take());
        e.soil.reference_y = static_cast<std::int64_t>(reader.take());
        e.soil.compaction_q8 = static_cast<std::uint16_t>(reader.take(2));
        e.soil.recovery_phase = static_cast<std::uint16_t>(reader.take(2));
        e.soil.compaction_residual = static_cast<std::uint8_t>(reader.take(1));
        e.soil.moisture = static_cast<std::uint8_t>(reader.take(1)); e.soil.cover = static_cast<std::uint8_t>(reader.take(1));
        e.soil.native_material = static_cast<Material>(reader.take(1)); e.soil.terrain = static_cast<TerrainClass>(reader.take(1));
        const auto valid = reader.take(1); e.soil.valid = valid == 1;
        e.shear.fractional_dose_q24 = reader.take(); e.shear.resistance_identity = static_cast<std::uint32_t>(reader.take(4));
        e.pressure_residual_q8 = static_cast<std::uint16_t>(reader.take(2)); e.last_contact = reader.take();
        if (!reader.good || valid > 1 || e.x < config_.prepared_region.x ||
            e.x >= config_.prepared_region.x + config_.prepared_region.width ||
            e.pressure_residual_q8 > 255 || e.last_contact > sequence ||
            (e.soil.valid && (!inside(config_.prepared_region, e.x, e.soil.reference_y) || !history_is_valid(e.soil))))
            return refuse("Invalid column history");
        if (e.soil.valid) {
            const auto resistance = soil_profile(e.soil.terrain).erosion_threshold;
            if ((e.shear.resistance_identity == 0 && e.shear.fractional_dose_q24 != 0) ||
                (e.shear.resistance_identity != 0 && e.shear.resistance_identity != resistance) ||
                e.shear.fractional_dose_q24 >= std::uint64_t{resistance} * (1ULL << 24U))
                return refuse("Invalid shear continuation");
        } else if (e.soil != SoilHistory{} || e.shear.fractional_dose_q24 != 0 ||
                   e.shear.resistance_identity != 0 || e.pressure_residual_q8 != 0 || e.last_contact != 0)
            return refuse("Noncanonical invalid history");
        bool reached = false;
        for (std::size_t n = 0; n < kHistoryProbeLimit; ++n) {
            const auto probe = (bucket(e.x, histories_.size()) + n) & (histories_.size() - 1U);
            if (probe == index) { reached = true; break; }
            if (!(*candidate)[probe].occupied || (*candidate)[probe].x == e.x) break;
        }
        if (!reached) return refuse("Unreachable or duplicate column key");
        active[i] = static_cast<std::uint16_t>(index);
    }
    if (!reader.good || reader.at != bytes.size() - 8) return refuse("Truncated history");
    histories_ = std::move(*candidate); active_ = std::move(active);
    content_digest_=0; roster_digest_=14695981039346656037ULL; dirty_.clear();
    for (std::size_t i=0;i<count;++i) {
        hash_number(roster_digest_,active_[i],2);
        mark_dirty(histories_[active_[i]]);
    }
    history_count_ = static_cast<std::size_t>(count); recovery_cursor_ = static_cast<std::size_t>(cursor); sequence_ = sequence;
    error.clear(); return true;
}
const char* outcome_name(ContactOutcome outcome) noexcept {
    switch (outcome) {
    case ContactOutcome::Applied: return "applied";
    case ContactOutcome::InvalidContact: return "invalid-contact";
    case ContactOutcome::OutsidePreparedRegion: return "outside-prepared-region";
    case ContactOutcome::NoSupport: return "no-support";
    case ContactOutcome::WorldUnavailable: return "world-unavailable";
    }
    return "unknown";
}
} // namespace cybersand::terramechanics
