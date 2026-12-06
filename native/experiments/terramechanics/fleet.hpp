#pragma once

#include "lab.hpp"
#include "track_contact_adapter.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <span>
#include <tuple>

namespace cybersand::terramechanics {

// One native owner admits every machine before any material work. Identity is
// explicit and order is independent of the scene-tree/array submission order.
inline constexpr std::size_t kFleetAssemblies = 4, kFleetStations = 6;
inline constexpr std::size_t kFleetContacts = kFleetAssemblies * kFleetStations;
inline constexpr StepBudget kFleetBudget{24576,48};
struct FleetTrackRow {
    std::uint32_t assembly = 0, generation = 0;
    TrackContactRow track{};
};
struct FleetContact {
    std::uint32_t assembly = 0, generation = 0, station = 0;
    Contact contact{};
    TransportFootprint transport{};
    bool transport_valid=false;
};
enum class FleetStatus {
    Ok, InvalidIdentity, Capacity, ProjectionRefused, OutsideRegion
};
struct FleetBatch {
    FleetStatus status = FleetStatus::InvalidIdentity;
    TrackContactStatus projection_status = TrackContactStatus::Ok;
    std::size_t assembly_count = 0, count = 0;
    std::uint32_t overlapping_station_pairs = 0;
    std::array<FleetContact,kFleetContacts> contacts{};
};

[[nodiscard]] inline const char* fleet_status_name(FleetStatus status) noexcept {
    switch (status) {
    case FleetStatus::Ok: return "admitted";
    case FleetStatus::InvalidIdentity: return "invalid_assembly_identity";
    case FleetStatus::Capacity: return "fleet_contact_capacity";
    case FleetStatus::ProjectionRefused: return "projection_refused";
    case FleetStatus::OutsideRegion: return "outside_prepared_region";
    }
    return "invalid_fleet_status";
}

[[nodiscard]] inline FleetBatch project_fleet_contacts(
        std::span<const FleetTrackRow> input, RectI64 region, double load_scale = 8.0,
        bool bearing_redistribution = false) noexcept {
    FleetBatch out;
    const auto refuse = [&](FleetStatus status) {
        out.status = status; out.count = 0; return out;
    };
    if (input.size() > kFleetContacts * 2) return refuse(FleetStatus::Capacity);
    std::array<FleetTrackRow,kFleetContacts * 2> sorted{};
    std::copy(input.begin(),input.end(),sorted.begin());
    std::sort(sorted.begin(),sorted.begin()+static_cast<std::ptrdiff_t>(input.size()),
        [](const FleetTrackRow& a, const FleetTrackRow& b) {
            return std::tie(a.assembly,a.generation,a.track.station,a.track.side) <
                   std::tie(b.assembly,b.generation,b.track.station,b.track.side);
        });
    std::uint32_t previous_assembly = 0;
    for (std::size_t start=0;start<input.size();) {
        const auto& first = sorted[start];
        if (first.assembly == 0 || first.generation == 0 ||
            first.assembly > 2147483647U || first.generation > 2147483647U ||
            first.assembly == previous_assembly) return refuse(FleetStatus::InvalidIdentity);
        previous_assembly = first.assembly;
        if (++out.assembly_count > kFleetAssemblies) return refuse(FleetStatus::Capacity);
        std::size_t end=start;
        std::array<TrackContactRow,kFleetStations*2> rows{};
        while (end<input.size() && sorted[end].assembly==first.assembly &&
               sorted[end].generation==first.generation) {
            if (end-start >= rows.size() || sorted[end].track.station >= kFleetStations)
                return refuse(FleetStatus::Capacity);
            rows[end-start] = sorted[end].track;
            ++end;
        }
        const auto batch = project_track_contacts({rows.data(),end-start},load_scale);
        if (batch.status != TrackContactStatus::Ok) {
            out.projection_status = batch.status;
            return refuse(FleetStatus::ProjectionRefused);
        }
        const auto member_begin = out.count;
        std::size_t projected = 0;
        for (std::size_t i=0;i<end-start;++i) {
            const auto& row = rows[i];
            if (row.side != 0 || !row.contact || !row.native_support || row.dynamic_support) continue;
            if (projected >= batch.count) return refuse(FleetStatus::ProjectionRefused);
            const auto& c = batch.contacts[projected++];
            if (c.left < region.x || c.left+c.width > region.x+region.width ||
                c.surface_y < region.y || c.surface_y >= region.y+region.height)
                return refuse(FleetStatus::OutsideRegion);
            for (std::size_t j=member_begin;j<out.count;++j) {
                const auto& d = out.contacts[j].contact;
                // Distinct loaded stations can overlap in side projection on
                // steps or folded chassis. Their loads are separate measured
                // contributions, just as for independent machines. Duplicate
                // station/side identities were already refused by projection.
                if (c.left < d.left+d.width && d.left < c.left+c.width)
                    ++out.overlapping_station_pairs;
            }
            // Transport uses the measured projected belt-station geometry,
            // including extended/unsupported stations. Only admitted native
            // contacts above contribute load, area or mechanical work.
            TransportFootprint envelope{c.left,c.left+c.width-1};
            for (std::size_t k=0;bearing_redistribution && k<end-start;++k) {
                const auto& g=rows[k];
                if (g.side!=0 || std::abs(g.tangent_x)<0.25 ||
                    std::abs(g.y-static_cast<double>(c.surface_y))>32.0) continue;
                const double width=std::ceil(g.length*std::abs(g.tangent_x));
                const double l=std::floor(g.x-width*0.5);
                if (width<1 || width>128 || l<static_cast<double>(region.x) ||
                    l+width>static_cast<double>(region.x+region.width)) continue;
                envelope.left=std::min(envelope.left,static_cast<std::int64_t>(l));
                envelope.right=std::max(envelope.right,static_cast<std::int64_t>(l+width-1));
            }
            out.contacts[out.count++] = {first.assembly,first.generation,row.station,c,
                envelope,bearing_redistribution && envelope.right-envelope.left<128};
        }
        start=end;
    }
    out.status = FleetStatus::Ok;
    return out;
}

[[nodiscard]] inline RectI64 protected_footprint(const Contact& c, const LabConfig& config) noexcept {
    return {c.left-1,c.surface_y-config.scan_up-1,
        static_cast<std::int64_t>(c.width)+2,
        static_cast<std::int64_t>(config.scan_up+config.scan_down)+3};
}

struct FleetObservation {
    FleetContact source{};
    ContactOutcome outcome = ContactOutcome::InvalidContact;
    std::uint32_t supported_columns=0, examined_cells=0, removed_cells=0, deposited_cells=0;
    std::uint32_t pressure_q8=0, support_q8=0, traction_q8=0, traction_capacity_q8=0;
    std::uint32_t resistance_q8=0, sinkage_q8=0, compaction_q8=0;
    bool metrics_complete=false, work_limited=false, history_limited=false;
    std::uint32_t pressure_moves=0, shear_moves=0, max_sinkage_q8=0;
    std::uint32_t pressure_requested_cells=0, pressure_stale_samples=0;
    std::uint32_t bearing_redistribution_moves=0;
};
struct FleetResponse {
    bool ok=false, metrics_complete=false, work_limited=false, history_limited=false;
    bool recovery_applied=false;
    bool pressure_frame_complete=false;
    std::uint32_t pressure_frame_examinations=0, pressure_merged_contributions=0, pressure_ambiguous_columns=0, pressure_stale_samples=0;
    std::uint64_t pressure_supported_load_q8=0, pressure_distributed_load_q8=0;
    std::uint32_t examined_cells=0, removed_cells=0, deposited_cells=0, lost_cells=0;
    std::uint32_t recovery_protection_violations=0;
    std::uint32_t bearing_redistribution_moves=0;
    std::size_t count=0;
    std::array<FleetObservation,kFleetContacts> contacts{};
    RecoveryReport recovery{};
};

// Combined work always stays within the same global budget, regardless of
// fleet size. Fixed fair quotas prevent an early assembly exhausting later
// machines' entire turn. Unused quota can be consumed later in the same turn;
// no work or unloaded-time debt is carried to a future turn.
[[nodiscard]] inline FleetResponse apply_fleet_impl(TerrainLab& lab, const FleetBatch& batch,
                                              bool tools_idle, PressureFrame* frame,
                                              std::uint32_t bearing_material_owner_mask) {
    FleetResponse out;
    if (batch.status != FleetStatus::Ok || batch.count > kFleetContacts) return out;
    out.metrics_complete = batch.count != 0;
    auto remaining = kFleetBudget;
    if (frame) {
        out.pressure_frame_complete=frame->complete;
        out.pressure_frame_examinations=frame->total_examinations;
        out.pressure_merged_contributions=frame->merged_contributions;
        out.pressure_ambiguous_columns=frame->ambiguous_columns;
        out.pressure_supported_load_q8=frame->supported_load_q8;
        out.pressure_distributed_load_q8=frame->distributed_load_q8;
        out.examined_cells=frame->total_examinations;
        if (!frame->complete || frame->total_examinations>remaining.examinations) {
            out.metrics_complete=false; out.work_limited=true; return out;
        }
        remaining.examinations-=frame->total_examinations;
        out.metrics_complete=out.metrics_complete && frame->ambiguous_columns==0;
    }
    std::array<RectI64,kFleetContacts> loaded{};
    for (std::size_t i=0;i<batch.count;++i) {
        const auto& request = batch.contacts[i];
        const auto& c = request.contact;
        loaded[i] = protected_footprint(c,lab.config());
        const auto left = static_cast<std::uint32_t>(batch.count-i);
        const auto prepass=frame ? frame->examinations[i] : 0U;
        const StepBudget quota{std::min(remaining.examinations/left,
            lab.config().examination_budget-prepass),remaining.moves/left};
        TransportFootprint footprint{c.left,c.left+c.width-1};
        const TransportFootprint* transport=nullptr;
        const bool equipment_owns_material = request.assembly >= 1U && request.assembly <= 32U &&
            (bearing_material_owner_mask & (std::uint32_t{1} << (request.assembly-1U))) != 0U;
        if (lab.config().bearing_redistribution && !equipment_owns_material) {
            // A same-generation assembly can have separate support islands.
            // Refuse an oversized or vertically unrelated envelope rather
            // than invent an extended station or cross a distant level.
            auto leftmost=footprint.left, rightmost=footprint.right;
            for (std::size_t j=0;j<batch.count;++j) {
                const auto& other=batch.contacts[j];
                if (other.assembly!=request.assembly || other.generation!=request.generation ||
                    other.contact.surface_y<c.surface_y-lab.config().scan_down ||
                    other.contact.surface_y>c.surface_y+lab.config().scan_down) continue;
                leftmost=std::min(leftmost,other.contact.left);
                rightmost=std::max(rightmost,other.contact.left+other.contact.width-1);
            }
            if (request.transport_valid && request.transport.left<=c.left &&
                request.transport.right>=c.left+c.width-1 &&
                request.transport.right-request.transport.left<128) {
                footprint=request.transport; transport=&footprint;
            } else if (rightmost-leftmost<128) {
                footprint={leftmost,rightmost}; transport=&footprint;
            }
        }
        const auto q = lab.apply(c,quota,frame,i,transport);
        out.bearing_redistribution_moves+=q.bearing_redistribution_moves;
        remaining.examinations -= q.examined_cells;
        remaining.moves -= q.removed_cells;
        out.examined_cells += q.examined_cells;
        out.removed_cells += q.removed_cells;
        out.deposited_cells += q.deposited_cells;
        out.lost_cells += q.lost_cells;
        out.work_limited = out.work_limited || q.work_limited;
        out.history_limited = out.history_limited || q.history_limited;
        out.pressure_stale_samples+=q.pressure_stale_samples;
        out.metrics_complete = out.metrics_complete && q.metrics_complete &&
            q.outcome == ContactOutcome::Applied;
        out.contacts[out.count++] = {request,q.outcome,q.supported_columns,q.examined_cells+prepass,
            q.removed_cells,q.deposited_cells,q.pressure_q8,q.support_q8,q.traction_q8,
            q.traction_capacity_q8,q.resistance_q8,q.mean_sinkage_q8,q.mean_compaction_q8,
            q.metrics_complete,q.work_limited,q.history_limited,
            q.pressure_moves,q.shear_moves,q.max_sinkage_q8,q.pressure_requested_cells,q.pressure_stale_samples,
            q.bearing_redistribution_moves};
    }
    if (tools_idle && remaining.examinations != 0) {
        out.recovery = lab.recover_unloaded(1,64,{loaded.data(),batch.count},remaining);
        out.recovery_applied = true;
        out.examined_cells += out.recovery.examined_cells;
        out.removed_cells += out.recovery.removed_cells;
        out.deposited_cells += out.recovery.deposited_cells;
        out.lost_cells += out.recovery.lost_cells;
        out.work_limited = out.work_limited || out.recovery.work_limited;
    }
    for (std::uint32_t i=0;i<out.recovery.move_count;++i) {
        const auto& move=out.recovery.moves[i];
        for (std::size_t j=0;j<batch.count;++j) {
            const auto& region=loaded[j];
            const auto inside=[&](std::int64_t x,std::int64_t y) {
                return x>=region.x && x<region.x+region.width &&
                    y>=region.y && y<region.y+region.height;
            };
            if (inside(move.sx,move.sy) || inside(move.dx,move.dy))
                ++out.recovery_protection_violations;
        }
    }
    out.metrics_complete = out.metrics_complete && !out.work_limited && !out.history_limited;
    out.ok = out.removed_cells == out.deposited_cells && out.lost_cells == 0 &&
        out.examined_cells <= kFleetBudget.examinations && out.removed_cells <= kFleetBudget.moves &&
        out.recovery_protection_violations==0 && out.recovery.move_count==out.recovery.moved_cells;
    return out;
}

// Keep default-mode scratch and prepass entirely out of the legacy hot path.
[[nodiscard]] inline FleetResponse apply_distributed_fleet(TerrainLab& lab,
        const FleetBatch& batch,bool tools_idle,std::uint32_t bearing_material_owner_mask) {
    static_assert(kFleetContacts==PressureFrame::kContacts);
    PressureFrame frame;
    std::array<Contact,kFleetContacts> contacts{};
    if (batch.status!=FleetStatus::Ok || batch.count>kFleetContacts) return {};
    for (std::size_t i=0;i<batch.count;++i) contacts[i]=batch.contacts[i].contact;
    lab.prepare_pressure_frame({contacts.data(),batch.count},kFleetBudget,frame);
    return apply_fleet_impl(lab,batch,tools_idle,&frame,bearing_material_owner_mask);
}
[[nodiscard]] inline FleetResponse apply_fleet(TerrainLab& lab, const FleetBatch& batch,
                                              bool tools_idle,
                                              std::uint32_t bearing_material_owner_mask=0U) {
    if (lab.config().distributed_pressure)
        return apply_distributed_fleet(lab,batch,tools_idle,bearing_material_owner_mask);
    return apply_fleet_impl(lab,batch,tools_idle,nullptr,bearing_material_owner_mask);
}

} // namespace cybersand::terramechanics
