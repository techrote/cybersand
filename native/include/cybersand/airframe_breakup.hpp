#pragma once

#include "airframe_lab.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <limits>
#include <string>
#include <utility>
#include <vector>

namespace cybersand::airframe_lab {

// Recovered from the outage-era contract and tested design. This source needs
// its own build/test receipt; prior machine-local passes are not inherited.
struct BreakupPolicy {
    std::size_t minimum_rigid_cells = 12;
    std::size_t maximum_fragments = 8;
    std::size_t available_body_slots = 8;
    std::size_t maximum_rectangles = 128;
    std::size_t maximum_pending_debris = 4096;
    double minimum_rigid_mass = .00002;
    double minimum_rigid_inertia = .00002;
};
struct FragmentCandidate {
    std::uint16_t component_id = 0;
    MassProperties properties;
    std::vector<Rect> rectangles;
};
struct BreakupPlan {
    bool accepted = false;
    std::string reason;
    std::uint64_t generation = 0, revision = 0, signature = 0;
    BreakupPolicy policy;
    bool include_primary = false;
    std::vector<ComponentTransfer> transfers;
    std::vector<FragmentCandidate> fragments;
    MassProperties parent_after;
    std::size_t required_bodies = 0, required_rectangles = 0, required_debris = 0;
    std::size_t deferred_components = 0, deferred_cells = 0, tiny_debris_components = 0;
};
struct BreakupReservation {
    std::uint64_t generation = 0, revision = 0, signature = 0;
    std::size_t body_slots = 0, collider_slots = 0, debris_slots = 0;
    bool ready = false;
};
enum class CrashStage {
    Coherent, DamagedCoherent, StructuralFailure, RigidFragmentsAndDebris, CellularWreckage
};

namespace breakup_detail {
inline bool finite(Point p) noexcept { return std::isfinite(p.x) && std::isfinite(p.y); }
inline Point rotate(Point p, double angle) noexcept {
    const double c = std::cos(angle), s = std::sin(angle);
    return {c * p.x - s * p.y, s * p.x + c * p.y};
}
inline Point plus(Point a, Point b) noexcept { return {a.x + b.x, a.y + b.y}; }
inline Point minus(Point a, Point b) noexcept { return {a.x - b.x, a.y - b.y}; }
inline Point point_velocity(Point velocity, double omega, Point offset) noexcept {
    return {velocity.x - omega * offset.y, velocity.y + omega * offset.x};
}
inline Result refusal(const Model& model, const char* reason) {
    return {false, reason, 0, model.snapshot().revision, {}};
}
inline MassProperties properties_for(const Snapshot& snapshot, const std::vector<std::uint16_t>& cells) {
    MassProperties result;
    result.cells = static_cast<std::uint32_t>(cells.size());
    for (const auto index : cells) {
        const auto& cell = snapshot.cells[index];
        result.mass += cell.mass;
        result.center_of_mass.x += cell.mass * cell.center.x;
        result.center_of_mass.y += cell.mass * cell.center.y;
    }
    if (result.mass > 0) {
        result.center_of_mass.x /= result.mass;
        result.center_of_mass.y /= result.mass;
        for (const auto index : cells) {
            const auto& cell = snapshot.cells[index];
            const auto offset = minus(cell.center, result.center_of_mass);
            result.inertia += cell.mass * (offset.x * offset.x + offset.y * offset.y + 1.0 / 6.0);
        }
    }
    return result;
}
// Exact row-run rectangles preserve holes. Work is confined to the local
// bounded grid; equal runs on adjacent rows merge without filling a void.
inline std::vector<Rect> rectangles_for(const Snapshot& snapshot, const std::vector<std::uint16_t>& cells) {
    std::vector<std::uint8_t> mask(snapshot.cells.size(), 0);
    for (const auto index : cells) if (index < mask.size()) mask[index] = 1;
    std::vector<Rect> rectangles;
    std::vector<std::size_t> previous;
    for (int y = 0; y < snapshot.height; ++y) {
        std::vector<std::size_t> current;
        for (int x = 0; x < snapshot.width;) {
            if (!mask[static_cast<std::size_t>(y * snapshot.width + x)]) { ++x; continue; }
            const int start = x;
            while (x < snapshot.width && mask[static_cast<std::size_t>(y * snapshot.width + x)]) ++x;
            const int width = x - start;
            auto prior = std::find_if(previous.begin(), previous.end(), [&](std::size_t index) {
                const auto& rect = rectangles[index];
                return rect.x == start && rect.width == width && rect.y + rect.height == y;
            });
            if (prior != previous.end()) {
                ++rectangles[*prior].height; current.push_back(*prior);
            } else {
                current.push_back(rectangles.size()); rectangles.push_back({start, y, width, 1});
            }
        }
        previous = std::move(current);
    }
    return rectangles;
}
inline bool same_properties(const MassProperties& a, const MassProperties& b) noexcept {
    return a.cells == b.cells && a.mass == b.mass && a.center_of_mass.x == b.center_of_mass.x &&
        a.center_of_mass.y == b.center_of_mass.y && a.inertia == b.inertia;
}
inline bool same_rectangles(const std::vector<Rect>& a, const std::vector<Rect>& b) noexcept {
    if (a.size() != b.size()) return false;
    for (std::size_t i = 0; i < a.size(); ++i)
        if (a[i].x != b[i].x || a[i].y != b[i].y || a[i].width != b[i].width || a[i].height != b[i].height)
            return false;
    return true;
}
inline bool same_transfers(const std::vector<ComponentTransfer>& a, const std::vector<ComponentTransfer>& b) noexcept {
    if (a.size() != b.size()) return false;
    for (std::size_t i = 0; i < a.size(); ++i)
        if (a[i].component_id != b[i].component_id || a[i].destination != b[i].destination) return false;
    return true;
}
inline bool same_candidates(const std::vector<FragmentCandidate>& a, const std::vector<FragmentCandidate>& b) noexcept {
    if (a.size() != b.size()) return false;
    for (std::size_t i = 0; i < a.size(); ++i)
        if (a[i].component_id != b[i].component_id || !same_properties(a[i].properties, b[i].properties) ||
            !same_rectangles(a[i].rectangles, b[i].rectangles)) return false;
    return true;
}
} // namespace breakup_detail


// Pure planning. The host reserves actual physics owners/colliders and outbox
// capacity before committing custody. Large overflow stays owned and deferred;
// it is never silently discarded or converted to thousands of tiny bodies.
[[nodiscard]] inline BreakupPlan prepare_breakup(const Snapshot& snapshot, std::uint64_t generation,
    BreakupPolicy policy = {}, bool include_primary = false) {
    BreakupPlan plan;
    plan.generation = generation; plan.revision = snapshot.revision; plan.signature = snapshot.signature;
    plan.policy = policy; plan.include_primary = include_primary;
    if (!generation || generation > kMaximumSerial || snapshot.width <= 0 || snapshot.height <= 0 ||
        snapshot.width > kMaximumSide || snapshot.height > kMaximumSide ||
        snapshot.cells.size() != static_cast<std::size_t>(snapshot.width * snapshot.height) ||
        snapshot.cells.size() > kMaximumCells || !policy.minimum_rigid_cells || policy.minimum_rigid_cells > kMaximumCells ||
        policy.maximum_fragments > 8 || policy.available_body_slots > 8 || policy.maximum_rectangles > 128 ||
        !policy.maximum_rectangles || policy.maximum_pending_debris > kMaximumCells ||
        !std::isfinite(policy.minimum_rigid_mass) || policy.minimum_rigid_mass <= 0 ||
        !std::isfinite(policy.minimum_rigid_inertia) || policy.minimum_rigid_inertia <= 0 ||
        snapshot.fragments.size() > policy.maximum_fragments ||
        snapshot.pending_debris.size() > policy.maximum_pending_debris) {
        plan.reason = "invalid_breakup_policy_or_snapshot"; return plan;
    }
    for (std::size_t i = 0; i < snapshot.cells.size(); ++i)
        if (snapshot.cells[i].index != i) { plan.reason = "invalid_breakup_cell_roster"; return plan; }
    std::vector<const Component*> large;
    std::vector<const Component*> tiny;
    for (const auto& component : snapshot.components) {
        if (component.primary && !include_primary) continue;
        if (component.cells.empty()) { plan.reason = "invalid_breakup_component"; return plan; }
        for (const auto index : component.cells)
            if (index >= snapshot.cells.size() || snapshot.cells[index].custody != Custody::Airframe) {
                plan.reason = "invalid_breakup_component"; return plan;
            }
        if (component.cells.size() >= policy.minimum_rigid_cells &&
            component.properties.mass >= policy.minimum_rigid_mass &&
            component.properties.inertia >= policy.minimum_rigid_inertia) large.push_back(&component);
        else tiny.push_back(&component);
    }
    std::stable_sort(large.begin(), large.end(), [](const Component* a, const Component* b) {
        if (a->cells.size() != b->cells.size()) return a->cells.size() > b->cells.size();
        return a->id < b->id;
    });
    const auto slots = std::min(policy.available_body_slots, policy.maximum_fragments - snapshot.fragments.size());
    std::vector<std::uint8_t> transferred(snapshot.cells.size(), 0);
    for (std::size_t i = 0; i < large.size(); ++i) {
        const auto& component = *large[i];
        if (i >= slots) {
            ++plan.deferred_components; plan.deferred_cells += component.cells.size(); continue;
        }
        plan.transfers.push_back({component.id, Custody::Fragment});
        plan.fragments.push_back({component.id, component.properties, breakup_detail::rectangles_for(snapshot, component.cells)});
        for (const auto index : component.cells) transferred[index] = 1;
    }
    for (const auto* component : tiny) {
        plan.transfers.push_back({component->id, Custody::Debris});
        plan.required_debris += component->cells.size();
        ++plan.tiny_debris_components;
        for (const auto index : component->cells) transferred[index] = 1;
    }
    if (plan.required_debris > policy.maximum_pending_debris - snapshot.pending_debris.size()) {
        plan.reason = "breakup_debris_capacity"; return plan;
    }
    // Model::transfer_components assigns fragment serials in component-ID order.
    std::sort(plan.transfers.begin(), plan.transfers.end(), [](const auto& a, const auto& b) {
        return a.component_id < b.component_id;
    });
    std::sort(plan.fragments.begin(), plan.fragments.end(), [](const auto& a, const auto& b) {
        return a.component_id < b.component_id;
    });
    std::vector<std::uint16_t> retained;
    for (const auto& cell : snapshot.cells)
        if (cell.custody == Custody::Airframe && !transferred[cell.index]) retained.push_back(cell.index);
    plan.parent_after = breakup_detail::properties_for(snapshot, retained);
    plan.required_rectangles = breakup_detail::rectangles_for(snapshot, retained).size();
    for (const auto& fragment : snapshot.fragments) plan.required_rectangles += fragment.rectangles.size();
    for (const auto& candidate : plan.fragments) plan.required_rectangles += candidate.rectangles.size();
    plan.required_bodies = plan.fragments.size();
    if (plan.required_rectangles > policy.maximum_rectangles) {
        plan.reason = "breakup_collider_capacity"; return plan;
    }
    plan.accepted = true;
    plan.reason = plan.deferred_components ? "prepared_with_deferred_components" : "prepared";
    return plan;
}

inline Result commit_breakup(Model& model, const BreakupPlan& plan, std::uint64_t generation,
    const BreakupReservation& reservation) {
    if (!model.configured() || !plan.accepted) return breakup_detail::refusal(model, "unprepared_breakup");
    const auto& snapshot = model.snapshot();
    if (!generation || generation != plan.generation || generation != reservation.generation)
        return breakup_detail::refusal(model, "stale_breakup_generation");
    if (snapshot.revision != plan.revision || snapshot.signature != plan.signature ||
        reservation.revision != plan.revision || reservation.signature != plan.signature)
        return breakup_detail::refusal(model, "stale_breakup_snapshot");
    const auto canonical = prepare_breakup(snapshot, generation, plan.policy, plan.include_primary);
    if (!canonical.accepted || !breakup_detail::same_transfers(plan.transfers, canonical.transfers) ||
        !breakup_detail::same_properties(plan.parent_after, canonical.parent_after) ||
        !breakup_detail::same_candidates(plan.fragments, canonical.fragments) ||
        plan.required_bodies != canonical.required_bodies || plan.required_rectangles != canonical.required_rectangles ||
        plan.required_debris != canonical.required_debris)
        return breakup_detail::refusal(model, "modified_breakup_plan");
    if (!reservation.ready || reservation.body_slots < canonical.required_bodies ||
        reservation.collider_slots < canonical.required_rectangles || reservation.debris_slots < canonical.required_debris)
        return breakup_detail::refusal(model, "insufficient_breakup_reservation");
    return model.transfer_components(snapshot.revision, canonical.transfers, plan.include_primary);
}

[[nodiscard]] inline CrashStage crash_stage(const Snapshot& snapshot) noexcept {
    if (snapshot.ledger.airframe_cells == 0 && snapshot.fragments.empty()) return CrashStage::CellularWreckage;
    if (!snapshot.fragments.empty()) return CrashStage::RigidFragmentsAndDebris;
    if (snapshot.components.size() > 1) return CrashStage::StructuralFailure;
    for (const auto& region : snapshot.regions)
        if ((region.definition.kind == RegionKind::Wing || region.definition.kind == RegionKind::Tail) &&
            region.initial_cells && !region.root_connected) return CrashStage::StructuralFailure;
    if (snapshot.ledger.airframe_cells != snapshot.ledger.initial_cells) return CrashStage::DamagedCoherent;
    for (const auto& cell : snapshot.cells)
        if (cell.strength != cell.initial_strength) return CrashStage::DamagedCoherent;
    return CrashStage::Coherent;
}
[[nodiscard]] inline const char* crash_stage_name(CrashStage stage) noexcept {
    switch (stage) {
    case CrashStage::Coherent: return "coherent";
    case CrashStage::DamagedCoherent: return "damaged_coherent";
    case CrashStage::StructuralFailure: return "structural_failure";
    case CrashStage::RigidFragmentsAndDebris: return "rigid_fragments_and_debris";
    case CrashStage::CellularWreckage: return "cellular_wreckage";
    }
    return "invalid";
}


struct BodyMotion {
    Point origin;
    double angle = 0;
    Point linear_velocity; // velocity at this owner's actual centre of mass
    double angular_velocity = 0;
};
struct Momentum {
    Point linear;
    double angular_about_origin = 0;
    double kinetic_energy = 0;
};
[[nodiscard]] inline BodyMotion body_motion_at_com(const BodyMotion& motion, Point old_com, Point new_com) noexcept {
    BodyMotion result = motion;
    const auto offset = breakup_detail::rotate(breakup_detail::minus(new_com, old_com), motion.angle);
    result.linear_velocity = breakup_detail::point_velocity(motion.linear_velocity, motion.angular_velocity, offset);
    return result;
}
[[nodiscard]] inline Momentum body_momentum(const MassProperties& properties, const BodyMotion& motion) noexcept {
    const auto world_com = breakup_detail::plus(motion.origin, breakup_detail::rotate(properties.center_of_mass, motion.angle));
    Momentum result;
    result.linear = {properties.mass * motion.linear_velocity.x, properties.mass * motion.linear_velocity.y};
    result.angular_about_origin = world_com.x * result.linear.y - world_com.y * result.linear.x +
        properties.inertia * motion.angular_velocity;
    result.kinetic_energy = .5 * properties.mass *
        (motion.linear_velocity.x * motion.linear_velocity.x + motion.linear_velocity.y * motion.linear_velocity.y) +
        .5 * properties.inertia * motion.angular_velocity * motion.angular_velocity;
    return result;
}
struct MaterialPlacement {
    std::uint64_t serial = 0;
    std::uint16_t index = 0;
    std::uint8_t material = 0;
    Point world_center;
    Point velocity;
    double mass = 0;
};
// Supply the last actual source owner pose, selected by Parcel.source_fragment_id.
// Keep that motion and COM until all pending returns from this source finish.
// A cellular parcel exports translation, not an independent rigid spin DOF.
[[nodiscard]] inline MaterialPlacement place_parcel(const Parcel& parcel, const BodyMotion& source_motion,
    Point source_com) noexcept {
    const auto offset = breakup_detail::rotate(breakup_detail::minus(parcel.center, source_com), source_motion.angle);
    return {parcel.serial, parcel.index, parcel.material,
        breakup_detail::plus(source_motion.origin, breakup_detail::rotate(parcel.center, source_motion.angle)),
        breakup_detail::point_velocity(source_motion.linear_velocity, source_motion.angular_velocity, offset), parcel.mass};
}
struct DemotionObservation {
    double linear_speed = 0, angular_speed = 0;
    std::uint32_t quiet_steps = 0;
    bool supported = false;
};
struct DemotionDecision {
    bool accepted = false;
    std::string reason;
    std::size_t required_debris = 0;
};
[[nodiscard]] inline DemotionDecision assess_demotion(const Fragment& fragment, DemotionObservation observation,
    std::size_t available_debris_slots) {
    DemotionDecision result;
    result.required_debris = fragment.cells.size();
    if (!fragment.id || fragment.cells.empty() || fragment.cells.size() > kMaximumCells ||
        !std::isfinite(observation.linear_speed) || !std::isfinite(observation.angular_speed) ||
        observation.linear_speed < 0 || observation.angular_speed < 0) {
        result.reason = "invalid_demotion_observation"; return result;
    }
    if (!observation.supported || observation.quiet_steps < 90 ||
        observation.linear_speed > .5 || observation.angular_speed > .1) {
        result.reason = "fragment_not_settled"; return result;
    }
    if (available_debris_slots < fragment.cells.size()) {
        result.reason = "demotion_debris_capacity"; return result;
    }
    result.accepted = true; result.reason = "eligible_for_material_return";
    return result;
}

enum class ImpactMedium { Ground, Water };
struct ImpactEvent {
    std::uint64_t generation = 0, revision = 0, signature = 0;
    Point local_contact;
    double normal_impulse = 0, radius = 2.0;
    ImpactMedium medium = ImpactMedium::Ground;
    std::uint64_t source_fragment_id = 0; // zero = coherent aircraft
};
struct ImpactPlan {
    bool accepted = false;
    std::string reason;
    ImpactEvent event;
    double strength_units_per_impulse = 0.25;
    std::size_t maximum_cells = 64;
    std::vector<Damage> edits;
    double applied_strength_units = 0;
};
// Explicit lab mapping from observed impulse to bounded local structural edits.
// This is not a constitutive material law. A downstream hydromechanics owner
// supplies any Water impact; it is never inferred from scenery here.
[[nodiscard]] inline ImpactPlan prepare_impact(const Snapshot& snapshot, ImpactEvent event,
    double strength_units_per_impulse = 0.25, std::size_t maximum_cells = 64) {
    ImpactPlan plan;
    plan.event = event; plan.strength_units_per_impulse = strength_units_per_impulse; plan.maximum_cells = maximum_cells;
    if (!event.generation || event.generation > kMaximumSerial || event.revision != snapshot.revision ||
        event.signature != snapshot.signature || !breakup_detail::finite(event.local_contact) ||
        !std::isfinite(event.normal_impulse) || event.normal_impulse < 0 || event.normal_impulse > 1e9 ||
        !std::isfinite(event.radius) || event.radius <= 0 || event.radius > kMaximumSide ||
        !std::isfinite(strength_units_per_impulse) || strength_units_per_impulse <= 0 || strength_units_per_impulse > 1000 ||
        maximum_cells == 0 || maximum_cells > kMaximumCells || snapshot.cells.size() > kMaximumCells ||
        static_cast<unsigned>(event.medium) > static_cast<unsigned>(ImpactMedium::Water)) {
        plan.reason = "invalid_or_stale_impact"; return plan;
    }
    if (event.source_fragment_id && std::none_of(snapshot.fragments.begin(), snapshot.fragments.end(),
        [&](const Fragment& fragment) { return fragment.id == event.source_fragment_id; })) {
        plan.reason = "unknown_impact_fragment"; return plan;
    }
    struct Hit { std::uint16_t index; double distance; };
    std::vector<Hit> nearby;
    const double radius_squared = event.radius * event.radius;
    for (const auto& cell : snapshot.cells) if (cell.strength &&
        (event.source_fragment_id ? cell.custody == Custody::Fragment && cell.fragment_id == event.source_fragment_id :
                                   cell.custody == Custody::Airframe)) {
        if (cell.index >= snapshot.cells.size()) { plan.reason = "invalid_impact_cell"; return plan; }
        const double dx = cell.center.x - event.local_contact.x, dy = cell.center.y - event.local_contact.y;
        const double distance = dx * dx + dy * dy;
        if (distance <= radius_squared) nearby.push_back({cell.index, distance});
    }
    std::stable_sort(nearby.begin(), nearby.end(), [](const Hit& a, const Hit& b) {
        return a.distance == b.distance ? a.index < b.index : a.distance < b.distance;
    });
    if (nearby.size() > maximum_cells) nearby.resize(maximum_cells);
    if (!nearby.empty()) {
        const double budget = std::min(event.normal_impulse * strength_units_per_impulse, 65535.0 * double(nearby.size()));
        // Round down; a zero/insufficient impulse never fabricates one-unit loss.
        const auto amount = static_cast<std::uint16_t>(std::min(65535.0, std::floor(budget / double(nearby.size()))));
        if (amount) for (const auto& hit : nearby) {
            plan.edits.push_back({hit.index, amount});
            plan.applied_strength_units += std::min<unsigned>(amount, snapshot.cells[hit.index].strength);
        }
    }
    plan.accepted = true;
    return plan;
}
inline Result commit_impact(Model& model, const ImpactPlan& plan, std::uint64_t generation) {
    const auto& snapshot = model.snapshot();
    if (!plan.accepted || !generation || generation != plan.event.generation ||
        snapshot.revision != plan.event.revision || snapshot.signature != plan.event.signature)
        return breakup_detail::refusal(model, "unprepared_or_stale_impact");
    const auto canonical = prepare_impact(snapshot, plan.event, plan.strength_units_per_impulse, plan.maximum_cells);
    if (!canonical.accepted || plan.edits.size() != canonical.edits.size())
        return breakup_detail::refusal(model, "modified_impact_plan");
    for (std::size_t i = 0; i < plan.edits.size(); ++i)
        if (plan.edits[i].index != canonical.edits[i].index || plan.edits[i].amount != canonical.edits[i].amount)
            return breakup_detail::refusal(model, "modified_impact_plan");
    return model.damage(canonical.edits, snapshot.revision);
}

} // namespace cybersand::airframe_lab
