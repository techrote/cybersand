#include "cybersand/airframe_scenarios.hpp"
#include "cybersand/airframe_aerodynamics.hpp"
#include <array>
#include <iostream>
#include <stdexcept>
#include <string_view>

using namespace cybersand;
using namespace cybersand::airframe_lab;

namespace {
std::uint64_t assertions = 0, cases = 0, accepted_scenarios = 0, explicit_refusals = 0;
void require(bool condition, const char* description) {
    ++assertions;
    if (!condition) throw std::runtime_error(description);
}
bool near(double a, double b) { return std::abs(a - b) < 1e-9 * std::max({1., std::abs(a), std::abs(b)}); }
std::size_t region_index(const Model& model, std::string_view name) {
    for (std::size_t i = 0; i < model.state().regions.size(); ++i)
        if (model.state().regions[i].id == name) return i;
    throw std::runtime_error("fixture_region_missing");
}
const AerodynamicSurface& surface(const Aerodynamics& aero, std::string_view name) {
    for (const auto& value : aero.state().surfaces) if (value.id == name) return value;
    throw std::runtime_error("aerodynamic_surface_missing");
}
void accounted(const Model& model, const State& original) {
    const auto& ledger = model.snapshot().ledger;
    require(ledger.cell_error == 0 && near(ledger.mass_error, 0), "scenario_material_ledger_closed");
    require(model.state().authored.size() == original.authored.size(), "scenario_roster_fixed");
    std::array<std::uint32_t, 256> initial{}, retained{};
    for (std::size_t i = 0; i < original.authored.size(); ++i) {
        const auto& before = original.authored[i]; const auto& after = model.state().authored[i];
        require(before.material == after.material && before.role == after.role && before.strength == after.strength &&
            before.region_mask == after.region_mask && before.support == after.support, "scenario_preserves_authored_material_identity");
        if (!before.material) continue;
        ++initial[before.material];
        require(model.state().cells[i].custody != Custody::Empty, "scenario_material_has_explicit_custody");
        ++retained[after.material];
    }
    require(initial == retained && ledger.returned_cells == 0, "scenario_cannot_delete_or_acknowledge_matter");
    std::size_t rectangles = model.snapshot().rectangles.size();
    for (const auto& fragment : model.snapshot().fragments) rectangles += fragment.rectangles.size();
    require(rectangles <= kMaximumRectangles && model.snapshot().fragments.size() <= kMaximumFragments, "scenario_capacity_preserved");
}
std::uint16_t detached_region_component(const Model& model, std::size_t region) {
    const auto mask = static_cast<std::uint16_t>(1U << region);
    std::uint16_t component = kNoCell;
    std::uint32_t remaining = 0;
    for (const auto& cell : model.snapshot().cells) {
        if (!(cell.region_mask & mask) || cell.custody != Custody::Airframe) continue;
        ++remaining;
        require(!cell.attached && !cell.supported && cell.component != model.snapshot().primary_component,
            "whole_target_region_is_detached_not_only_its_marker");
        if (component == kNoCell) component = cell.component;
        require(cell.component == component, "detached_target_region_remains_coherent");
    }
    require(remaining > 0 && component != kNoCell, "detached_target_retains_real_matter");
    return component;
}
std::vector<CellState> fragment_states(const Model& model, const Fragment& fragment) {
    std::vector<CellState> states;
    for (const auto index : fragment.cells) states.push_back(model.state().cells[index]);
    return states;
}
void unchanged_fragment(const Model& model, const Fragment& fragment, const std::vector<CellState>& before) {
    require(before.size() == fragment.cells.size(), "fragment_witness_size");
    for (std::size_t i = 0; i < fragment.cells.size(); ++i) {
        const auto& now = model.state().cells[fragment.cells[i]];
        require(now.strength == before[i].strength && now.custody == before[i].custody &&
            now.fragment_id == before[i].fragment_id && now.parcel_serial == before[i].parcel_serial,
            "parent_scenario_never_reuses_detached_fragment_authoring_coordinates");
    }
}

void fixture_scenario_matrix() {
    constexpr std::array<std::string_view, 15> names{
        "intact", "puncture", "leading_edge", "trailing_edge", "large_hole", "wingtip", "partial_sever",
        "spar_failure", "linkage_loss", "control_loss", "wing_root", "tail_loss", "engine_loss", "payload_loss", "catastrophic"};
    for (auto kind : {Fixture::Monoplane, Fixture::Glider, Fixture::TwinEngine, Fixture::Heavy})
        for (const auto name : names) {
            ++cases;
            Model model; require(model.restore(make_fixture(kind)).accepted, "scenario_fixture_admitted");
            const auto original = model.state();
            const auto signature = model.snapshot().signature;
            const auto initial_cells = model.snapshot().properties.cells;
            const auto left = region_index(model, "left_wing"), right = region_index(model, "right_wing");
            const auto tail = region_index(model, "tail");
            const auto original_left = model.snapshot().regions[left].initial_cells;
            const auto original_right = model.snapshot().regions[right].initial_cells;
            Aerodynamics aero; require(aero.update(model).accepted, "initial_scenario_aero");
            const auto before_left_area = surface(aero, "left_wing").effective_area;
            const auto before_tail_area = surface(aero, "tail").effective_area;
            const auto mutation = apply_scenario(model, name);
            if (kind == Fixture::Glider && name == "engine_loss") {
                require(!mutation.accepted && mutation.reason == "fixture_has_no_engine" &&
                    model.snapshot().signature == signature, "unpowered_glider_refuses_engine_loss_explicitly");
                ++explicit_refusals;
                accounted(model, original); continue;
            }
            require(mutation.accepted, "registered_scenario_admitted_for_fixture");
            ++accepted_scenarios;
            require(aero.update(model).accepted, "damaged_scenario_aero");
            if (name == "intact") {
                require(mutation.changed_cells == 0 && model.snapshot().signature == signature, "intact_is_noop_not_repair");
            } else require(mutation.changed_cells > 0, "damage_scenario_changes_actual_parent_cells");
            if (name == "puncture") {
                require(mutation.changed_cells == 1 && model.snapshot().components.size() == 1 &&
                    model.snapshot().regions[left].root_connected, "small_skin_puncture_keeps_coherent_spar");
                require(surface(aero, "left_wing").effective_area < before_left_area &&
                    surface(aero, "right_wing").effective_area == original_right, "puncture_aero_is_local_and_asymmetric");
            }
            if (name == "leading_edge" || name == "trailing_edge" || name == "large_hole" || name == "wingtip" || name == "partial_sever") {
                require(surface(aero, "left_wing").effective_area < before_left_area, "geometry_damage_changes_aerodynamic_area");
                require(surface(aero, "right_wing").effective_area == original_right, "opposite_wing_geometry_preserved");
            }
            if (name == "spar_failure") {
                require(model.snapshot().components.size() == 1 && !model.snapshot().regions[left].root_connected,
                    "spar_failure_leaves_skin_connectivity_but_breaks_load_path");
                require(model.snapshot().regions[left].supported_cells < original_left / 4 &&
                    model.snapshot().properties.cells > initial_cells * .95, "load_topology_matters_more_than_total_cell_fraction");
            }
            if (name == "linkage_loss" || name == "control_loss" || name == "trailing_edge")
                require(surface(aero, "left_aileron").control_authority == 0, "control_loss_degrades_actual_authority");
            if (name == "wing_root") {
                require(model.snapshot().components.size() >= 2, "wing_root_creates_detached_coherent_matter");
                static_cast<void>(detached_region_component(model, left));
                require(surface(aero, "left_wing").effective_area == 0, "detached_wing_lift_removed_from_parent");
            }
            if (name == "tail_loss") {
                require(model.snapshot().components.size() >= 2 && model.snapshot().regions[tail].current_cells ==
                    model.snapshot().regions[tail].initial_cells, "tail_crosscut_separates_tail_without_deleting_tail_skin");
                static_cast<void>(detached_region_component(model, tail));
                require(before_tail_area > 0 && surface(aero, "tail").effective_area == 0 &&
                    surface(aero, "elevator").control_authority == 0, "separated_tail_loses_lift_and_pitch_control");
            }
            if (name == "engine_loss" || name == "payload_loss") {
                const auto id = name == "engine_loss" ? "left_engine" : "left_payload";
                const auto target = region_index(model, id);
                require(model.snapshot().regions[target].current_cells == model.snapshot().regions[target].initial_cells,
                    "attachment_loss_preserves_attachment_material");
                const auto component_id = detached_region_component(model, target);
                const auto found = std::find_if(model.snapshot().components.begin(), model.snapshot().components.end(),
                    [&](const Component& value) { return value.id == component_id; });
                require(found != model.snapshot().components.end(), "attachment_component_exists");
                if (name == "engine_loss") {
                    require(surface(aero, id).thrust_fraction == 0, "detached_engine_has_no_parent_thrust");
                    if (kind != Fixture::Monoplane) require(found->cells.size() >= 12, "twin_and_heavy_engine_pods_promotable");
                } else require(found->cells.size() >= 12, "payload_is_coherent_fixture_not_point_mass");
                const ComponentTransfer transfer{component_id, found->cells.size() >= 12 ? Custody::Fragment : Custody::Debris};
                require(model.transfer_components(model.snapshot().revision, std::span<const ComponentTransfer>(&transfer, 1)).accepted,
                    "attachment_has_explicit_fragment_or_cellular_custody");
                if (name == "payload_loss") require(model.snapshot().properties.center_of_mass.x > 0, "left_payload_loss_moves_parent_com_right");
            }
            if (name == "catastrophic")
                require(model.snapshot().components.size() > 1 && model.snapshot().ledger.debris_cells > 0,
                    "catastrophic_specimen_retains_fragments_and_debris");
            accounted(model, original);
            const auto second = apply_scenario(model, name);
            require(second.accepted, "repeated_named_damage_stays_valid");
            accounted(model, original);
            require(aero.update(model).accepted, "repeated_scenario_aero");
            const auto forces = aero.neutral_forces({});
            require(forces.valid && std::isfinite(forces.total_force.x) && std::isfinite(forces.total_force.y) &&
                std::isfinite(forces.total_torque), "repeated_damage_has_finite_neutral_force_contract");
        }
}

void detached_fragment_second_damage() {
    ++cases;
    Model model; require(model.restore(make_fixture(Fixture::TwinEngine)).accepted, "fragment_scenario_fixture");
    const auto original = model.state();
    require(apply_scenario(model, "engine_loss").accepted, "initial_engine_separation");
    const auto engine = region_index(model, "left_engine");
    const auto component_id = detached_region_component(model, engine);
    const ComponentTransfer transfer{component_id, Custody::Fragment};
    require(model.transfer_components(model.snapshot().revision, std::span<const ComponentTransfer>(&transfer, 1)).accepted,
        "engine_fragment_custody_admitted");
    require(model.snapshot().fragments.size() == 1, "one_engine_fragment");
    auto fragment = model.snapshot().fragments.front();
    const auto before = fragment_states(model, fragment);
    require(apply_scenario(model, "catastrophic").accepted, "later_parent_crash");
    unchanged_fragment(model, fragment, before);
    require(apply_scenario(model, "engine_loss").accepted, "repeat_engine_loss_after_promotion");
    unchanged_fragment(model, fragment, before);
    // An actual fragment contact is deliberately routed by its stable cell ID.
    // This is distinct from a parent-local named specimen.
    const Damage fragment_impact{fragment.cells.front(), 65535};
    require(model.damage(std::span<const Damage>(&fragment_impact, 1)).accepted, "explicit_second_impact_on_fragment");
    const auto parcel = std::find_if(model.snapshot().pending_debris.begin(), model.snapshot().pending_debris.end(),
        [&](const Parcel& value) { return value.index == fragment_impact.index; });
    require(parcel != model.snapshot().pending_debris.end() && parcel->source_fragment_id == fragment.id,
        "second_fragment_damage_keeps_actual_source_pose_identity");
    const auto remaining = std::find_if(model.snapshot().fragments.begin(), model.snapshot().fragments.end(),
        [&](const Fragment& value) { return value.id == fragment.id; });
    require(remaining != model.snapshot().fragments.end() && remaining->cells.size() + 1 == fragment.cells.size(),
        "fragment_second_damage_changes_only_one_cell");
    fragment = *remaining; const auto after_impact = fragment_states(model, fragment);
    require(apply_scenario(model, "wing_root").accepted, "another_parent_damage_event");
    unchanged_fragment(model, fragment, after_impact);
    accounted(model, original);
    Model restored; require(restored.restore(model.state()).accepted, "multi_damage_fragment_state_reconstructed");
    require(restored.snapshot().signature == model.snapshot().signature, "reconstructed_fragment_custody_exact");
    accounted(restored, original);

    ++cases;
    Model wing; require(wing.restore(make_fixture(Fixture::Monoplane)).accepted, "wing_fragment_fixture");
    require(apply_scenario(wing, "wing_root").accepted, "wing_separation_before_repeat_puncture");
    const auto left = region_index(wing, "left_wing");
    const ComponentTransfer wing_transfer{detached_region_component(wing, left), Custody::Fragment};
    require(wing.transfer_components(wing.snapshot().revision, std::span<const ComponentTransfer>(&wing_transfer, 1)).accepted, "wing_promoted");
    const auto wing_fragment = wing.snapshot().fragments.front(); const auto wing_before = fragment_states(wing, wing_fragment);
    const auto puncture = apply_scenario(wing, "puncture");
    require(puncture.accepted && puncture.changed_cells == 0, "parent_puncture_does_not_search_detached_wing");
    unchanged_fragment(wing, wing_fragment, wing_before);
}

void capacity_and_unknown_refusals() {
    ++cases;
    Model absent;
    require(!apply_scenario(absent, "intact").accepted, "unconfigured_scenario_refused");
    State state; state.width = 64; state.height = 8;
    state.authored.resize(512); state.cells.resize(512);
    state.regions.push_back({"left_wing", RegionKind::Wing, -1, {0, 0, 64, 8}, 0, kNoCell});
    state.anchors = {0};
    // Sixteen width-three runs in each row. Alternate their start by one cell
    // so no identical adjacent-row runs merge: exactly 128 rectangles.
    for (int y = 0; y < state.height; ++y)
        for (int start = y % 2; start < state.width; start += 4)
            for (int x = start; x < std::min(state.width, start + 3); ++x) {
                const auto index = static_cast<std::uint16_t>(y * state.width + x);
                state.authored[index] = {static_cast<std::uint8_t>(Material::Metal), index == 0 ? Role::Core : Role::Skin, 100, 1, 0};
                state.cells[index] = {100, Custody::Airframe, 0, 0};
            }
    Model model; require(model.restore(state).accepted && model.snapshot().rectangles.size() == 128, "scenario_exact_rectangle_limit_admitted");
    const auto signature = model.snapshot().signature, revision = model.snapshot().revision;
    // The deterministic puncture selects the middle cell of a width-three
    // run in row one, which would need a 129th exact collider rectangle.
    const auto overflow = apply_scenario(model, "puncture");
    require(!overflow.accepted && overflow.reason == "collider_rectangle_budget", "scenario_geometry_capacity_refusal_is_explicit");
    require(model.snapshot().signature == signature && model.snapshot().revision == revision &&
        model.snapshot().pending_debris.empty(), "scenario_capacity_failure_is_atomic");
    require(!apply_scenario(model, "unregistered_case").accepted && model.snapshot().signature == signature, "unknown_scenario_changes_nothing");
    accounted(model, state);
}
} // namespace

int main() {
    try {
        fixture_scenario_matrix(); detached_fragment_second_damage(); capacity_and_unknown_refusals();
        std::cout << "AIRFRAME_SCENARIOS_RESULT={\"passed\":true,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"fixtures\":4,\"scenarios\":15,\"accepted_scenarios\":" << accepted_scenarios
            << ",\"explicit_unpowered_refusals\":" << explicit_refusals
            << ",\"attachment_separation\":true,\"fragment_second_damage\":true,\"rectangle_capacity_refusal\":true}" << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "Scenario regression failed: " << error.what() << '\n';
        std::cout << "AIRFRAME_SCENARIOS_RESULT={\"passed\":false,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"failure\":\"" << error.what() << "\"}" << '\n';
        return 1;
    }
}
