#include "cybersand/airframe_lab.hpp"
#include <chrono>
#include <iomanip>
#include <iostream>
#include <stdexcept>

using namespace cybersand;
using namespace cybersand::airframe_lab;

namespace {
std::uint64_t assertions = 0, cases = 0;
void require(bool condition, const char* description) {
    ++assertions;
    if (!condition) throw std::runtime_error(description);
}
bool near(double a, double b, double tolerance = 1e-9) {
    return std::abs(a - b) <= tolerance * std::max({1., std::abs(a), std::abs(b)});
}
std::size_t region_index(const Model& model, const std::string& name) {
    const auto& regions = model.snapshot().regions;
    for (std::size_t i = 0; i < regions.size(); ++i) if (regions[i].definition.id == name) return i;
    throw std::runtime_error("fixture_region_missing");
}
Model fixture(Fixture kind = Fixture::Monoplane) {
    Model model;
    require(model.restore(make_fixture(kind)).accepted, "fixture_admission");
    return model;
}
void accounted(const Model& model) {
    const auto& snapshot = model.snapshot(); const auto& ledger = snapshot.ledger;
    require(ledger.cell_error == 0, "exact_cell_ledger");
    require(near(ledger.mass_error, 0), "mass_ledger");
    require(ledger.initial_cells == ledger.airframe_cells + ledger.fragment_cells + ledger.debris_cells + ledger.returned_cells,
        "all_material_custodies_counted");
    std::array<std::uint32_t, 256> original{}, owned{};
    for (std::size_t i = 0; i < model.state().cells.size(); ++i) {
        const auto material = model.state().authored[i].material;
        if (!material) continue;
        ++original[material];
        require(model.state().cells[i].custody != Custody::Empty, "authored_cell_has_one_owner");
        ++owned[material];
    }
    require(original == owned, "material_identity_counts_conserved");
    require(snapshot.properties.cells == ledger.airframe_cells && near(snapshot.properties.mass, ledger.airframe_mass),
        "parent_mass_comes_from_native_custody");
}
void exact_rectangles(const Model& model) {
    const auto& snapshot = model.snapshot();
    std::vector<std::uint32_t> coverage(snapshot.cells.size(), 0);
    const auto cover = [&](const std::vector<Rect>& rectangles, Custody custody, std::uint64_t fragment_id) {
        std::fill(coverage.begin(), coverage.end(), 0);
        for (const auto& rectangle : rectangles) {
            require(rectangle.x >= 0 && rectangle.y >= 0 && rectangle.width > 0 && rectangle.height > 0 &&
                rectangle.x + rectangle.width <= snapshot.width && rectangle.y + rectangle.height <= snapshot.height,
                "rectangle_within_airframe");
            for (int y = rectangle.y; y < rectangle.y + rectangle.height; ++y)
                for (int x = rectangle.x; x < rectangle.x + rectangle.width; ++x)
                    ++coverage[std::size_t(y) * snapshot.width + x];
        }
        for (std::size_t i = 0; i < snapshot.cells.size(); ++i) {
            const bool occupied = snapshot.cells[i].custody == custody &&
                (custody != Custody::Fragment || snapshot.cells[i].fragment_id == fragment_id);
            require(coverage[i] == (occupied ? 1U : 0U), "rectangle_cover_exact_no_hole_fill");
        }
    };
    cover(snapshot.rectangles, Custody::Airframe, 0);
    for (const auto& fragment : snapshot.fragments) cover(fragment.rectangles, Custody::Fragment, fragment.id);
}
State grid(int width, int height, bool checker = false) {
    State state; state.width = width; state.height = height;
    state.authored.resize(std::size_t(width) * height); state.cells.resize(state.authored.size());
    for (int y = 0; y < height; ++y) for (int x = 0; x < width; ++x) {
        if (checker && ((x + y) & 1)) continue;
        const auto index = static_cast<std::uint16_t>(y * width + x);
        state.authored[index] = {static_cast<std::uint8_t>(Material::Metal), Role::Core, 100, 0, index};
        state.cells[index] = {100, Custody::Airframe, 0, 0};
    }
    state.anchors = {0};
    return state;
}
void refusal_preserves(Model& model, State invalid, const char* description) {
    const auto signature = model.snapshot().signature, revision = model.snapshot().revision, rebuilds = model.snapshot().work.rebuilds;
    require(!model.restore(std::move(invalid)).accepted, description);
    require(model.snapshot().signature == signature && model.snapshot().revision == revision &&
        model.snapshot().work.rebuilds == rebuilds, "restore_refusal_is_atomic");
}
std::uint16_t skin_cell(const Model& model, std::size_t region) {
    for (const auto& cell : model.snapshot().cells)
        if ((cell.region_mask & (1U << region)) && cell.role == Role::Skin && cell.custody == Custody::Airframe)
            return cell.index;
    throw std::runtime_error("fixture_skin_missing");
}

void analytic_and_fixture_contracts() {
    ++cases;
    Model square;
    require(square.restore(grid(2, 2)).accepted, "analytic_square_admission");
    const double expected_mass = 4. * material_definition(Material::Metal).density * .00001;
    require(near(square.snapshot().properties.mass, expected_mass), "analytic_square_mass");
    require(near(square.snapshot().properties.center_of_mass.x, 0) && near(square.snapshot().properties.center_of_mass.y, 0), "analytic_square_com");
    require(near(square.snapshot().properties.inertia, expected_mass * 2. / 3.), "analytic_uniform_square_inertia");
    exact_rectangles(square); accounted(square);
    for (auto kind : {Fixture::Monoplane, Fixture::Glider, Fixture::TwinEngine, Fixture::Heavy}) {
        ++cases; auto model = fixture(kind); const auto& snapshot = model.snapshot();
        require(snapshot.cells.size() <= kMaximumCells && snapshot.components.size() == 1, "bounded_intact_coherent_fixture");
        require(near(snapshot.properties.center_of_mass.x, 0), "balanced_fixture_mass");
        require(snapshot.rectangles.size() <= kMaximumRectangles, "bounded_intact_colliders");
        for (const auto& region : snapshot.regions) {
            require(region.initial_cells > 0 && region.current_cells == region.initial_cells, "authored_region_occupied");
            require(region.supported_cells == region.initial_cells, "intact_region_support");
            require(region.root_connected && region.linkage_connected, "intact_attachment_and_control_linkage");
        }
        const auto engines = std::count_if(snapshot.regions.begin(), snapshot.regions.end(),
            [](const RegionState& region) { return region.definition.kind == RegionKind::Engine; });
        require(engines == (kind == Fixture::Glider ? 0 : (kind == Fixture::Monoplane ? 1 : 2)), "fixture_propulsion_identity");
        exact_rectangles(model); accounted(model);
        const auto rebuilds = snapshot.work.rebuilds, signature = snapshot.signature;
        for (int i = 0; i < 10000; ++i) static_cast<void>(model.snapshot());
        require(model.snapshot().work.rebuilds == rebuilds && model.snapshot().signature == signature, "unchanged_reads_do_no_geometry_work");
    }
}

void meaningful_damage_topology() {
    ++cases;
    auto punctured = fixture(); const auto left = region_index(punctured, "left_wing"), right = region_index(punctured, "right_wing");
    const auto chosen = skin_cell(punctured, left); const double initial_mass = punctured.snapshot().properties.mass;
    const auto initial_left = punctured.snapshot().regions[left].supported_cells;
    const auto initial_right = punctured.snapshot().regions[right].supported_cells;
    const Damage puncture{chosen, punctured.state().cells[chosen].strength};
    require(punctured.damage(std::span<const Damage>(&puncture, 1)).accepted, "skin_puncture_admitted");
    require(punctured.snapshot().components.size() == 1 && punctured.snapshot().regions[left].root_connected, "skin_hole_preserves_coherent_spar");
    require(punctured.snapshot().regions[left].supported_cells == initial_left - 1 &&
        punctured.snapshot().regions[right].supported_cells == initial_right, "local_skin_loss_is_asymmetric");
    require(near(punctured.snapshot().properties.mass, initial_mass - punctured.cell_mass(chosen)), "removed_skin_exact_mass");
    require(punctured.snapshot().pending_debris.size() == 1, "puncture_has_retained_material_outbox");
    const auto signature = punctured.snapshot().signature, revision = punctured.snapshot().revision;
    require(punctured.damage(std::span<const Damage>(&puncture, 1)).accepted && punctured.snapshot().signature == signature &&
        punctured.snapshot().revision == revision, "repeat_damage_does_not_duplicate_debris");
    accounted(punctured); exact_rectangles(punctured);

    ++cases;
    auto spar_cut = fixture(); const auto wing = spar_cut.state().regions[left].bounds;
    const int seam_x = wing.x + wing.width - 1;
    std::vector<Damage> cut;
    for (int y = wing.y; y < wing.y + wing.height; ++y) {
        const auto index = static_cast<std::uint16_t>(y * spar_cut.state().width + seam_x);
        if (load_bearing(spar_cut.state().authored[index].role)) cut.push_back({index, spar_cut.state().cells[index].strength});
    }
    const auto original_cells = spar_cut.snapshot().properties.cells;
    require(spar_cut.damage(cut).accepted, "spar_only_cut_admitted");
    require(spar_cut.snapshot().components.size() == 1, "skin_bridge_still_connects_material");
    require(spar_cut.snapshot().regions[left].supported_cells < initial_left / 4, "skin_bridge_does_not_replace_load_path");
    require(spar_cut.snapshot().properties.cells > original_cells * .95, "topology_failure_is_not_hitpoint_threshold");
    require(spar_cut.snapshot().regions[right].supported_cells == initial_right, "opposite_wing_support_unchanged");
    require(!spar_cut.apply_load(left, 10).mutation.accepted, "severed_load_path_refuses_force_routing");
    accounted(spar_cut); exact_rectangles(spar_cut);

    ++cases;
    auto weakened = fixture(); const auto root = weakened.state().regions[left].root;
    const auto baseline = weakened.apply_load(left, 1, false);
    require(baseline.mutation.accepted && baseline.capacity > 0 && baseline.path_cells > 1, "bounded_root_to_anchor_load_path");
    const auto original_mass = weakened.snapshot().properties.mass;
    const auto original_area = weakened.snapshot().regions[left].current_cells;
    const Damage crack{root, static_cast<std::uint16_t>(weakened.state().cells[root].strength / 2)};
    require(weakened.damage(std::span<const Damage>(&crack, 1)).accepted, "partial_spar_crack");
    const auto damaged = weakened.apply_load(left, 1, false);
    require(damaged.mutation.accepted && damaged.capacity < baseline.capacity * .51, "partial_spar_damage_reduces_load_capacity");
    require(near(weakened.snapshot().properties.mass, original_mass) && weakened.snapshot().regions[left].current_cells == original_area,
        "strength_damage_is_distinct_from_missing_matter");
    const auto failed = weakened.apply_load(left, damaged.capacity * 2.1);
    require(failed.mutation.accepted && failed.mutation.changed_cells == 1 && weakened.state().cells[root].custody == Custody::Debris,
        "overload_fails_critical_cell_locally");
    require(weakened.snapshot().ledger.debris_cells == 1, "local_load_failure_no_whole_aircraft_disintegration");
    accounted(weakened);

    ++cases;
    auto linkage = fixture(); const auto control = region_index(linkage, "left_aileron");
    const auto control_cells = linkage.snapshot().regions[control].current_cells;
    const auto link = linkage.state().regions[control].linkage;
    const Damage link_cut{link, linkage.state().cells[link].strength};
    require(linkage.damage(std::span<const Damage>(&link_cut, 1)).accepted, "linkage_cut_admitted");
    require(!linkage.snapshot().regions[control].linkage_connected && linkage.snapshot().regions[control].current_cells == control_cells,
        "linkage_failure_without_control_skin_loss");
    require(linkage.snapshot().regions[region_index(linkage, "right_aileron")].linkage_connected, "opposite_linkage_unaffected");
    accounted(linkage);
}

void material_custody_and_reconstruction() {
    ++cases;
    auto model = fixture(); const auto left = region_index(model, "left_wing");
    const auto wing = model.state().regions[left].bounds;
    require(model.remove_rect({wing.x + wing.width - 1, wing.y, 1, wing.height}).accepted, "complete_wing_root_sever");
    require(model.snapshot().components.size() == 2, "sever_creates_two_material_components");
    const auto island = std::find_if(model.snapshot().components.begin(), model.snapshot().components.end(), [](const Component& c) { return !c.primary; });
    require(island != model.snapshot().components.end(), "detached_component_identified");
    const auto island_id = island->id; const auto island_cells = island->cells.size();
    const auto before_revision = model.snapshot().revision;
    ComponentTransfer transfer{island_id, Custody::Fragment};
    const auto promoted = model.transfer_components(before_revision, std::span<const ComponentTransfer>(&transfer, 1));
    require(promoted.accepted && promoted.created_fragments.size() == 1, "component_custody_promoted_after_reservation");
    require(model.snapshot().fragments.size() == 1 && model.snapshot().ledger.fragment_cells == island_cells, "large_island_one_fragment");
    require(!model.transfer_components(before_revision, std::span<const ComponentTransfer>(&transfer, 1)).accepted, "old_transfer_revision_refused");
    accounted(model); exact_rectangles(model);
    State saved = model.state(); Model reconstructed;
    require(reconstructed.restore(saved).accepted, "damaged_fragment_state_reconstructs");
    require(reconstructed.snapshot().signature == model.snapshot().signature &&
        near(reconstructed.snapshot().properties.mass, model.snapshot().properties.mass), "reconstruction_uses_canonical_matter");
    require(reconstructed.snapshot().fragments.front().cells == model.snapshot().fragments.front().cells, "fragment_ownership_reconstructs");
    const auto fragment_id = promoted.created_fragments.front();
    require(reconstructed.demote_fragment(reconstructed.snapshot().revision, fragment_id).accepted, "fragment_demotion");
    require(reconstructed.snapshot().fragments.empty() && reconstructed.snapshot().ledger.fragment_cells == 0, "demotion_releases_fragment_owner");
    std::size_t provenance_cells = 0;
    for (const auto& parcel : reconstructed.snapshot().pending_debris) if (parcel.source_fragment_id == fragment_id) ++provenance_cells;
    require(provenance_cells == island_cells, "moving_fragment_debris_keeps_source_pose_identity");
    require(!reconstructed.demote_fragment(reconstructed.snapshot().revision, fragment_id).accepted, "duplicate_demotion_refused");
    Model demoted_restore;
    require(demoted_restore.restore(reconstructed.state()).accepted && demoted_restore.snapshot().signature == reconstructed.snapshot().signature,
        "demoted_pending_debris_reconstructs");
    std::vector<std::uint64_t> serials;
    for (const auto& parcel : reconstructed.snapshot().pending_debris) serials.push_back(parcel.serial);
    require(reconstructed.acknowledge_debris(reconstructed.snapshot().revision, serials).accepted, "actual_transfer_acknowledgement");
    require(reconstructed.snapshot().pending_debris.empty() && reconstructed.snapshot().ledger.returned_cells == serials.size(), "returned_material_recorded");
    require(!reconstructed.acknowledge_debris(reconstructed.snapshot().revision, serials).accepted, "replayed_acknowledgement_refused");
    accounted(reconstructed); exact_rectangles(reconstructed);

    ++cases;
    auto payload = fixture(); const auto rack = region_index(payload, "left_payload");
    const auto root = payload.state().regions[rack].root;
    const auto previous_com = payload.snapshot().properties.center_of_mass;
    const Damage release{root, payload.state().cells[root].strength};
    require(payload.damage(std::span<const Damage>(&release, 1)).accepted, "payload_rack_release");
    const auto found = std::find_if(payload.snapshot().components.begin(), payload.snapshot().components.end(), [](const Component& c) { return !c.primary; });
    require(found != payload.snapshot().components.end() && found->cells.size() >= 12, "payload_is_coherent_detachable_fixture");
    ComponentTransfer release_transfer{found->id, Custody::Fragment};
    require(payload.transfer_components(payload.snapshot().revision, std::span<const ComponentTransfer>(&release_transfer, 1)).accepted, "payload_promoted");
    require(payload.snapshot().properties.center_of_mass.x > previous_com.x, "asymmetric_payload_loss_shifts_native_com");
    require(payload.snapshot().regions[region_index(payload, "right_payload")].current_cells == 12, "other_payload_remains_attached");
    accounted(payload);
}

void atomic_refusals_and_capacity() {
    ++cases;
    auto model = fixture();
    State bad = model.state(); bad.version = 2; refusal_preserves(model, bad, "unknown_schema_refused");
    bad = model.state(); bad.width = std::numeric_limits<int>::max(); refusal_preserves(model, bad, "dimension_overflow_refused");
    bad = model.state(); bad.mass_scale = std::numeric_limits<double>::quiet_NaN(); refusal_preserves(model, bad, "nan_mass_scale_refused");
    bad = model.state(); bad.mass_scale = 0; refusal_preserves(model, bad, "zero_mass_scale_refused");
    bad = model.state(); bad.anchors.push_back(bad.anchors.front()); refusal_preserves(model, bad, "duplicate_anchor_refused");
    bad = model.state(); bad.anchors.clear(); refusal_preserves(model, bad, "missing_anchor_refused");
    bad = model.state(); bad.regions.front().bounds.width = std::numeric_limits<int>::max(); refusal_preserves(model, bad, "region_overflow_refused");
    bad = model.state(); bad.regions.back().id = bad.regions.front().id; refusal_preserves(model, bad, "duplicate_region_refused");
    bad = model.state(); bad.cells[0].custody = Custody::Airframe; bad.cells[0].strength = 1; refusal_preserves(model, bad, "matter_creation_refused");
    bad = model.state(); const auto first = bad.anchors.front(); bad.cells[first].custody = Custody::Empty; refusal_preserves(model, bad, "unaccounted_material_loss_refused");
    bad = model.state(); bad.authored[first].material = static_cast<std::uint8_t>(Material::Water); refusal_preserves(model, bad, "liquid_in_structural_owner_refused");
    bad = model.state(); bad.authored[first].support = 65500; refusal_preserves(model, bad, "invalid_support_index_refused");
    bad = model.state(); const auto other = bad.anchors.back();
    bad.authored[first].role = Role::Linkage; bad.authored[other].role = Role::Linkage;
    bad.authored[first].support = other; bad.authored[other].support = first;
    bad.anchors.erase(bad.anchors.begin()); bad.anchors.pop_back();
    refusal_preserves(model, bad, "cyclic_linkage_refused");
    const auto signature = model.snapshot().signature;
    const Damage duplicate[]{{first, 1}, {first, 1}};
    require(!model.damage(duplicate).accepted && model.snapshot().signature == signature, "ambiguous_duplicate_damage_refused");
    require(!model.remove_rect({std::numeric_limits<int>::max(), 0, 10, 10}).accepted, "damage_rect_overflow_refused");
    require(!model.remove_disc({0, 0}, std::numeric_limits<double>::infinity()).accepted, "nonfinite_damage_disc_refused");
    const auto invalid_load = model.apply_load(0, std::numeric_limits<double>::quiet_NaN());
    require(!invalid_load.mutation.accepted && std::isfinite(invalid_load.load), "nonfinite_load_refused_with_finite_receipt");
    const ComponentTransfer forbidden{model.snapshot().primary_component, Custody::Fragment};
    require(!model.transfer_components(model.snapshot().revision, std::span<const ComponentTransfer>(&forbidden, 1)).accepted,
        "primary_breakup_requires_explicit_intent");
    require(model.snapshot().signature == signature, "invalid_mutations_leave_owner_unchanged");

    ++cases;
    Model budget;
    require(budget.restore(grid(32, 8, true)).accepted && budget.snapshot().rectangles.size() == 128, "exact_128_rectangle_boundary_admitted");
    exact_rectangles(budget);
    refusal_preserves(budget, grid(32, 9, true), "over_collider_capacity_refused");
    Model dense;
    require(dense.restore(grid(64, 64)).accepted && dense.snapshot().properties.cells == 4096, "maximum_cell_roster_admitted");
    refusal_preserves(dense, grid(65, 64), "over_cell_and_side_capacity_refused");

    ++cases;
    auto serial = fixture(); auto state = serial.state(); state.revision = kMaximumSerial;
    require(serial.restore(state).accepted, "terminal_revision_can_be_read");
    const Damage damage{state.anchors.front(), 1}; const auto serial_signature = serial.snapshot().signature;
    require(!serial.damage(std::span<const Damage>(&damage, 1)).accepted && serial.snapshot().signature == serial_signature,
        "revision_exhaustion_refuses_without_mutation");
    state = make_fixture(Fixture::Monoplane); state.next_parcel_serial = kMaximumSerial;
    require(serial.restore(state).accepted, "terminal_parcel_serial_can_be_read");
    const Damage remove{state.anchors.front(), state.cells[state.anchors.front()].strength};
    require(!serial.damage(std::span<const Damage>(&remove, 1)).accepted, "parcel_serial_exhaustion_refuses");
    auto parcels = fixture(); const auto left = region_index(parcels, "left_wing");
    const auto cell = skin_cell(parcels, left); const auto adjacent = static_cast<std::uint16_t>(cell + 1);
    const Damage removals[]{{cell, parcels.state().cells[cell].strength}, {adjacent, parcels.state().cells[adjacent].strength}};
    require(parcels.damage(removals).accepted && parcels.snapshot().pending_debris.size() == 2, "two_pending_parcels");
    state = parcels.state(); state.cells[adjacent].parcel_serial = state.cells[cell].parcel_serial;
    refusal_preserves(parcels, state, "duplicate_material_parcel_refused");
    const std::uint64_t unknown = parcels.state().next_parcel_serial;
    const auto parcel_signature = parcels.snapshot().signature;
    require(!parcels.acknowledge_debris(parcels.snapshot().revision, std::span<const std::uint64_t>(&unknown, 1)).accepted &&
        parcels.snapshot().signature == parcel_signature, "unknown_parcel_refusal_is_atomic");
    const auto serial_id = parcels.snapshot().pending_debris.front().serial;
    const std::uint64_t duplicates[]{serial_id, serial_id};
    require(!parcels.acknowledge_debris(parcels.snapshot().revision, duplicates).accepted, "duplicate_acknowledgement_refused");
}

struct StressResult {
    std::uint32_t operations = 0, accepted = 0, refused = 0, mutations = 0, restores = 0;
    double p50_microseconds = 0, p95_microseconds = 0, max_microseconds = 0;
};
StressResult deterministic_stress() {
    ++cases; StressResult output;
    std::uint32_t seed = 0x718ac52U;
    const auto random = [&]() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return seed; };
    Model first, second; std::vector<double> times; times.reserve(4096);
    for (std::uint32_t operation = 0; operation < 4096; ++operation) {
        if ((operation % 64) == 0) {
            const auto kind = static_cast<Fixture>((operation / 64) % 4);
            require(first.restore(make_fixture(kind)).accepted && second.restore(make_fixture(kind)).accepted, "stress_fixture_reset");
        }
        std::vector<Damage> edits;
        for (int i = 0; i < 3; ++i) {
            const auto index = static_cast<std::uint16_t>(random() % first.state().cells.size());
            if (!first.state().authored[index].material ||
                std::any_of(edits.begin(), edits.end(), [&](const Damage& edit) { return edit.index == index; })) continue;
            const auto amount = (random() & 3U) == 0 ? std::numeric_limits<std::uint16_t>::max() : std::uint16_t(1 + random() % 40);
            edits.push_back({index, amount});
        }
        const auto started = std::chrono::steady_clock::now();
        const auto result = first.damage(edits);
        times.push_back(std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - started).count());
        std::reverse(edits.begin(), edits.end()); const auto mirror = second.damage(edits);
        ++output.operations;
        if (result.accepted) ++output.accepted; else ++output.refused;
        if (result.changed_cells) ++output.mutations;
        require(result.accepted == mirror.accepted && result.reason == mirror.reason && first.snapshot().signature == second.snapshot().signature,
            "damage_order_is_deterministic");
        require(first.snapshot().ledger.cell_error == 0 && near(first.snapshot().ledger.mass_error, 0), "stress_material_accounting");
        if ((operation % 8) == 0) {
            Model restored; require(restored.restore(first.state()).accepted, "stress_damaged_state_restore");
            require(restored.snapshot().signature == first.snapshot().signature && restored.snapshot().rectangles.size() == first.snapshot().rectangles.size() &&
                near(restored.snapshot().properties.inertia, first.snapshot().properties.inertia), "stress_reconstructed_geometry_matches");
            ++output.restores;
        }
        if ((operation % 64) == 63) { accounted(first); exact_rectangles(first); }
    }
    std::sort(times.begin(), times.end());
    output.p50_microseconds = times[times.size() / 2]; output.p95_microseconds = times[times.size() * 95 / 100]; output.max_microseconds = times.back();
    require(output.mutations > 1000 && output.restores == 512, "stress_has_actual_mutations_and_restores");
    return output;
}
} // namespace

int main() {
    try {
        analytic_and_fixture_contracts(); meaningful_damage_topology(); material_custody_and_reconstruction(); atomic_refusals_and_capacity();
        const auto stress = deterministic_stress();
        std::cout << std::setprecision(12) << "AIRFRAME_STRUCTURE_RESULT={\"passed\":true,\"assertions\":" << assertions
            << ",\"cases\":" << cases << ",\"stress_operations\":" << stress.operations
            << ",\"accepted\":" << stress.accepted << ",\"refused\":" << stress.refused << ",\"actual_mutations\":" << stress.mutations
            << ",\"damaged_reconstructions\":" << stress.restores << ",\"damage_p50_us\":" << stress.p50_microseconds
            << ",\"damage_p95_us\":" << stress.p95_microseconds << ",\"damage_max_us\":" << stress.max_microseconds
            << ",\"maximum_cells\":4096,\"maximum_rectangles\":128}" << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "Structure regression failed: " << error.what() << '\n';
        std::cout << "AIRFRAME_STRUCTURE_RESULT={\"passed\":false,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"failure\":\"" << error.what() << "\"}" << '\n';
        return 1;
    }
}
