#pragma once

#include "cybersand/airframe_lab.hpp"
#include <string_view>

namespace cybersand::airframe_lab {

namespace scenario_detail {
[[nodiscard]] inline Result refused(const Model& model, const char* reason) {
    return {false, reason, 0, model.configured() ? model.snapshot().revision : 0, {}};
}
[[nodiscard]] inline Result unchanged(const Model& model) {
    return {true, "unchanged", 0, model.snapshot().revision, {}};
}
[[nodiscard]] inline const Region* region(const Model& model, RegionKind kind, int side = 0) {
    for (const auto& value : model.state().regions)
        if (value.kind == kind && (side == 0 || value.side == side)) return &value;
    return nullptr;
}
inline void parent_cell(const Model& model, std::vector<Damage>& edits, int x, int y) {
    const auto& state = model.state();
    if (x < 0 || y < 0 || x >= state.width || y >= state.height) return;
    const auto index = static_cast<std::uint16_t>(y * state.width + x);
    if (state.cells[index].custody == Custody::Airframe)
        edits.push_back({index, state.cells[index].strength});
}
[[nodiscard]] inline Result damage_parent_cell(Model& model, std::uint16_t index) {
    const auto& state = model.state();
    if (index == kNoCell || index >= state.cells.size()) return refused(model, "fixture_missing_attachment_cell");
    if (state.cells[index].custody != Custody::Airframe) return unchanged(model);
    const Damage edit{index, state.cells[index].strength};
    return model.damage(std::span<const Damage>(&edit, 1), state.revision);
}
// A one-cell exterior seam isolates an authored attachment without deleting
// the attachment itself. This also works when a pod overlaps wing skin: every
// material path across its bounded perimeter is cut, not merely one marker.
[[nodiscard]] inline Result isolate_region(Model& model, const Region& target) {
    const auto bounds = target.bounds;
    std::vector<Damage> edits;
    edits.reserve(static_cast<std::size_t>(2 * (bounds.width + bounds.height)));
    for (int y = bounds.y; y < bounds.y + bounds.height; ++y) {
        parent_cell(model, edits, bounds.x - 1, y);
        parent_cell(model, edits, bounds.x + bounds.width, y);
    }
    for (int x = bounds.x; x < bounds.x + bounds.width; ++x) {
        parent_cell(model, edits, x, bounds.y - 1);
        parent_cell(model, edits, x, bounds.y + bounds.height);
    }
    return model.damage(edits, model.snapshot().revision);
}
[[nodiscard]] inline Result puncture_skin(Model& model, const Region& wing) {
    const auto bounds = wing.bounds;
    const double target_x = bounds.x + bounds.width * .35;
    const double target_y = bounds.y + 1.5;
    double nearest = std::numeric_limits<double>::max();
    std::uint16_t selected = kNoCell;
    for (int y = bounds.y; y < bounds.y + bounds.height; ++y)
        for (int x = bounds.x; x < bounds.x + bounds.width; ++x) {
            const auto index = static_cast<std::uint16_t>(y * model.state().width + x);
            if (model.state().cells[index].custody != Custody::Airframe ||
                model.state().authored[index].role != Role::Skin) continue;
            const double dx = x + .5 - target_x, dy = y + .5 - target_y;
            const double distance = dx * dx + dy * dy;
            if (distance < nearest) { nearest = distance; selected = index; }
        }
    return selected == kNoCell ? unchanged(model) : damage_parent_cell(model, selected);
}
} // namespace scenario_detail

// Named specimens target the current coherent parent only. Detached fragments
// have moved in the host's physics space; their original grid coordinates are
// not a valid second-impact query. Actual fragment contacts must route stable
// cell IDs to Model::damage separately, preserving source_fragment_id.
// Every specimen is one native transaction, with explicit capacity refusal.
[[nodiscard]] inline Result apply_scenario(Model& model, std::string_view name) {
    if (!model.configured()) return scenario_detail::refused(model, "unconfigured_airframe");
    if (name == "intact") return scenario_detail::unchanged(model);
    if (name == "catastrophic") {
        std::vector<Damage> edits;
        edits.reserve(model.snapshot().properties.cells);
        const auto& state = model.state();
        for (std::size_t i = 0; i < state.cells.size(); ++i) {
            if (state.cells[i].custody != Custody::Airframe) continue;
            const auto x = static_cast<int>(i % state.width), y = static_cast<int>(i / state.width);
            if (x % 7 == 0 || y % 7 == 0)
                edits.push_back({static_cast<std::uint16_t>(i), state.cells[i].strength});
        }
        return model.damage(edits, state.revision);
    }
    if (name == "tail_loss") {
        const auto* tail = scenario_detail::region(model, RegionKind::Tail);
        if (tail == nullptr) return scenario_detail::refused(model, "fixture_missing_tail");
        if (tail->bounds.y == 0) return scenario_detail::refused(model, "fixture_has_no_tail_crosscut");
        // Cut one complete aircraft-local row just ahead of the tail.
        // Removing a row of tail skin alone leaves the tail spar attached.
        return model.remove_rect({0, tail->bounds.y - 1, model.state().width, 1}, model.snapshot().revision);
    }
    if (name == "engine_loss" || name == "payload_loss") {
        const auto kind = name == "engine_loss" ? RegionKind::Engine : RegionKind::Payload;
        const auto* attachment = scenario_detail::region(model, kind, -1);
        if (attachment == nullptr) attachment = scenario_detail::region(model, kind);
        if (attachment == nullptr)
            return scenario_detail::refused(model, name == "engine_loss" ? "fixture_has_no_engine" : "fixture_missing_payload");
        return scenario_detail::isolate_region(model, *attachment);
    }
    if (name == "control_loss" || name == "linkage_loss") {
        const auto* control = scenario_detail::region(model, RegionKind::Control, -1);
        if (control == nullptr) return scenario_detail::refused(model, "fixture_missing_control");
        if (name == "control_loss") return model.remove_rect(control->bounds, model.snapshot().revision);
        return scenario_detail::damage_parent_cell(model, control->linkage);
    }
    const bool wing_scenario = name == "puncture" || name == "leading_edge" || name == "trailing_edge" ||
        name == "large_hole" || name == "wingtip" || name == "partial_sever" || name == "spar_failure" || name == "wing_root";
    if (!wing_scenario) return scenario_detail::refused(model, "unknown_scenario");
    const auto* wing = scenario_detail::region(model, RegionKind::Wing, -1);
    if (wing == nullptr) return scenario_detail::refused(model, "fixture_missing_left_wing");
    const auto bounds = wing->bounds;
    if (name == "puncture") return scenario_detail::puncture_skin(model, *wing);
    if (name == "leading_edge") return model.remove_rect({bounds.x, bounds.y, bounds.width, 1}, model.snapshot().revision);
    if (name == "trailing_edge")
        return model.remove_rect({bounds.x, bounds.y + bounds.height - 1, bounds.width, 1}, model.snapshot().revision);
    if (name == "large_hole")
        return model.remove_disc({bounds.x + bounds.width * .45, bounds.y + bounds.height * .5}, 2.4, model.snapshot().revision);
    if (name == "wingtip")
        return model.remove_rect({bounds.x, bounds.y, std::max(1, bounds.width / 3), bounds.height}, model.snapshot().revision);
    if (name == "partial_sever")
        return model.remove_rect({bounds.x + std::max(0, bounds.width - 2), bounds.y, 1, std::max(1, bounds.height - 2)}, model.snapshot().revision);
    if (name == "wing_root")
        return model.remove_rect({bounds.x + bounds.width - 1, bounds.y, 1, bounds.height}, model.snapshot().revision);
    // Both spars (and any rib crossing the seam) must fail. Surviving skin is
    // deliberately left in place to distinguish connectivity from load paths.
    std::vector<Damage> edits;
    const int seam_x = bounds.x + bounds.width - 1;
    for (int y = bounds.y; y < bounds.y + bounds.height; ++y) {
        const auto index = static_cast<std::uint16_t>(y * model.state().width + seam_x);
        if (load_bearing(model.state().authored[index].role)) scenario_detail::parent_cell(model, edits, seam_x, y);
    }
    return model.damage(edits, model.snapshot().revision);
}

} // namespace cybersand::airframe_lab
