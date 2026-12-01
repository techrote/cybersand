#include "cybersand/airframe_breakup.hpp"
#include "cybersand/airframe_world_return.hpp"
#include <iostream>
#include <numbers>
#include <stdexcept>

using namespace cybersand;
using namespace cybersand::airframe_lab;

namespace {
std::uint64_t assertions = 0, cases = 0, actual_placements = 0;
void require(bool condition, const char* description) {
    ++assertions;
    if (!condition) throw std::runtime_error(description);
}
bool near(double a, double b) { return std::abs(a - b) < 1e-8 * std::max({1., std::abs(a), std::abs(b)}); }
WorldConfig config(std::size_t chunks = 16) {
    WorldConfig result;
    result.chunk_size = 64; result.activity_block_size = 16; result.scheduling_core_size = 32;
    result.initial_chunk_reserve = std::min<std::size_t>(chunks, 4);
    result.maximum_chunk_count = chunks; result.active_chunk_capacity = std::max<std::size_t>(chunks, 4);
    result.active_core_capacity = std::max<std::size_t>(chunks * 4, 16);
    result.worker_threads = 1; result.backend = SimulationBackend::SerialInPlace;
    return result;
}
Model fixture(Fixture kind = Fixture::Monoplane) {
    Model model; require(model.restore(make_fixture(kind)).accepted, "fixture_admission"); return model;
}
std::size_t region_index(const Model& model, const std::string& name) {
    for (std::size_t i = 0; i < model.state().regions.size(); ++i) if (model.state().regions[i].id == name) return i;
    throw std::runtime_error("missing_fixture_region");
}
void damage_roles(Model& model) {
    std::vector<Damage> edits;
    for (const auto role : {Role::Skin, Role::Spar, Role::Linkage, Role::Payload}) {
        const auto found = std::find_if(model.snapshot().cells.begin(), model.snapshot().cells.end(),
            [&](const CellView& cell) { return cell.role == role && cell.custody == Custody::Airframe; });
        require(found != model.snapshot().cells.end(), "fixture_material_role_found");
        edits.push_back({found->index, found->strength});
    }
    require(model.damage(edits).accepted && model.snapshot().pending_debris.size() == edits.size(), "mixed_material_damage");
}
WorldReturnReceipt deliver(Model& model, World& world, std::span<const MaterialReturnTarget> targets,
                          RectI64 allowed = {0, 0, 128, 128}) {
    auto receipt = return_material_to_world(model, world, model.snapshot().revision, model.snapshot().signature,
        world.material_audition_world_id(), allowed, targets);
    actual_placements += receipt.placed;
    return receipt;
}
void combined_oracle(const Model& model, const World& world, RectI64 bounds = {0, 0, 128, 128}) {
    std::array<std::uint64_t, 256> initial{}, airframe{}, world_count{}, returned{};
    for (std::size_t i = 0; i < model.state().authored.size(); ++i) {
        const auto material = model.state().authored[i].material;
        if (!material) continue;
        ++initial[material];
        if (model.state().cells[i].custody != Custody::Returned) ++airframe[material];
        else ++returned[material];
    }
    for (std::int64_t y = bounds.y; y < bounds.y + bounds.height; ++y)
        for (std::int64_t x = bounds.x; x < bounds.x + bounds.width; ++x) {
            const auto material = static_cast<std::uint8_t>(world.stored_material(x, y));
            if (material) ++world_count[material];
        }
    require(world_count == world.quantity_ledger().material_cells, "independent_world_material_scan_matches_ledger");
    require(world_count == returned, "world_received_exactly_acknowledged_materials");
    for (std::size_t i = 0; i < initial.size(); ++i)
        require(initial[i] == airframe[i] + world_count[i], "two_owner_per_material_conservation");
    require(model.snapshot().ledger.cell_error == 0 && near(model.snapshot().ledger.mass_error, 0), "source_ledger_closed");
}

void exact_native_delivery() {
    ++cases;
    auto model = fixture(); World world(config()); world.reserve_region({0, 0, 128, 128});
    damage_roles(model);
    const auto parcels = model.snapshot().pending_debris;
    std::vector<MaterialReturnTarget> targets;
    for (std::size_t i = 0; i < parcels.size(); ++i) targets.push_back({parcels[i].serial, 30 + static_cast<std::int64_t>(i), 30});
    const auto geometry_rebuilds = model.snapshot().work.rebuilds;
    const auto receipt = deliver(model, world, targets);
    require(receipt.accepted && receipt.complete && receipt.placed == parcels.size() && receipt.pending == 0, "actual_world_delivery_complete");
    require(model.snapshot().work.rebuilds == geometry_rebuilds, "return_ack_does_not_rebuild_colliders");
    for (std::size_t i = 0; i < targets.size(); ++i) {
        const auto material = static_cast<Material>(parcels[i].material);
        require(world.stored_material(targets[i].x, targets[i].y) == material, "exact_native_material_readback");
        require(world.stored_state_a(targets[i].x, targets[i].y) == material_definition(material).initial_state_a &&
            world.stored_state_b(targets[i].x, targets[i].y) == material_definition(material).initial_state_b,
            "native_material_initial_state_preserved");
    }
    combined_oracle(model, world);
    const auto world_hash = world.physical_state_hash(), source_hash = model.snapshot().signature;
    const auto replayed = deliver(model, world, targets);
    require(!replayed.accepted && replayed.placed == 0 && world.physical_state_hash() == world_hash &&
        model.snapshot().signature == source_hash, "replayed_delivery_cannot_duplicate_matter");
    for (int i = 0; i < 4; ++i) static_cast<void>(world.tick());
    combined_oracle(model, world);
}

void blocked_destinations_and_capacity() {
    ++cases;
    auto model = fixture(); damage_roles(model); World world(config()); world.reserve_region({0, 0, 128, 128});
    const auto parcels = model.snapshot().pending_debris;
    std::vector<MaterialReturnTarget> targets;
    for (std::size_t i = 0; i < parcels.size(); ++i) targets.push_back({parcels[i].serial, 30 + static_cast<std::int64_t>(i), 30});
    world.set(targets[0].x, targets[0].y, Material::Wall);
    world.configure_transient_obstacles({0, 0, 128, 128}, true);
    require(world.set_transient_obstacle(targets[1].x, targets[1].y, 1), "transient_body_mask_setup");
    const auto receipt = deliver(model, world, targets);
    require(receipt.accepted && !receipt.complete && receipt.placed == 2 && receipt.blocked == 2 && receipt.pending == 2,
        "occupied_and_transient_destinations_stay_pending");
    require(world.stored_material(targets[0].x, targets[0].y) == Material::Wall &&
        world.stored_material(targets[1].x, targets[1].y) == Material::Empty, "blocked_material_not_overwritten");
    world.set(targets[0].x, targets[0].y, Material::Empty); world.clear_transient_obstacles();
    std::vector<MaterialReturnTarget> remaining{targets[0], targets[1]};
    require(deliver(model, world, remaining).complete && model.snapshot().pending_debris.empty(), "blocked_material_delivered_on_explicit_retry");
    combined_oracle(model, world);

    ++cases;
    auto capacity_model = fixture(); damage_roles(capacity_model); World limited(config(1)); limited.reserve_region({0, 0, 64, 64});
    const auto source = capacity_model.snapshot().pending_debris;
    const MaterialReturnTarget partial[]{{source[0].serial, 30, 30}, {source[1].serial, 70, 30}};
    const auto partial_result = deliver(capacity_model, limited, partial);
    require(partial_result.accepted && !partial_result.complete && partial_result.placed == 1 && partial_result.capacity_refused == 1,
        "capacity_failure_reports_completed_prefix");
    require(capacity_model.snapshot().pending_debris.size() == 3 && limited.chunk_count() == 1 &&
        limited.stored_material(70, 30) == Material::Empty, "capacity_failure_keeps_unwritten_parcel_owned");
    combined_oracle(capacity_model, limited);
    const auto old_signature = capacity_model.snapshot().signature;
    const MaterialReturnTarget blocked{source[1].serial, 70, 30};
    const auto repeated = deliver(capacity_model, limited, std::span<const MaterialReturnTarget>(&blocked, 1));
    require(repeated.capacity_refused == 1 && capacity_model.snapshot().signature == old_signature, "repeated_capacity_refusal_changes_no_matter");
}

void stale_and_invalid_requests() {
    ++cases;
    auto model = fixture(); damage_roles(model); World world(config()); world.reserve_region({0, 0, 128, 128});
    const auto world_id = world.material_audition_world_id();
    const auto revision = model.snapshot().revision, signature = model.snapshot().signature;
    const auto serial = model.snapshot().pending_debris.front().serial;
    const MaterialReturnTarget target{serial, 30, 30};
    const auto refuse = [&](std::uint64_t expected_revision, std::uint64_t expected_signature,
                            std::uint64_t expected_world, RectI64 bounds, std::span<const MaterialReturnTarget> targets) {
        const auto before = world.physical_state_hash(), source = model.snapshot().signature;
        const auto result = return_material_to_world(model, world, expected_revision, expected_signature, expected_world, bounds, targets);
        require(!result.accepted && result.placed == 0, "invalid_return_refused");
        require(world.physical_state_hash() == before && model.snapshot().signature == source, "invalid_return_changes_neither_owner");
    };
    refuse(revision - 1, signature, world_id, {0, 0, 128, 128}, std::span<const MaterialReturnTarget>(&target, 1));
    refuse(revision, signature ^ 1U, world_id, {0, 0, 128, 128}, std::span<const MaterialReturnTarget>(&target, 1));
    refuse(revision, signature, world_id + 1, {0, 0, 128, 128}, std::span<const MaterialReturnTarget>(&target, 1));
    refuse(revision, signature, world_id, {0, 0, 129, 128}, std::span<const MaterialReturnTarget>(&target, 1));
    const MaterialReturnTarget duplicates[]{target, target};
    refuse(revision, signature, world_id, {0, 0, 128, 128}, duplicates);
    const MaterialReturnTarget outside{serial, 128, 30};
    refuse(revision, signature, world_id, {0, 0, 128, 128}, std::span<const MaterialReturnTarget>(&outside, 1));
    std::vector<MaterialReturnTarget> too_many(65, target);
    refuse(revision, signature, world_id, {0, 0, 128, 128}, too_many);
    world.clear();
    require(world.material_audition_world_id() != world_id, "world_replacement_changes_authority_identity");
    refuse(revision, signature, world_id, {0, 0, 128, 128}, std::span<const MaterialReturnTarget>(&target, 1));
    require(deliver(model, world, std::span<const MaterialReturnTarget>(&target, 1)).complete, "fresh_world_identity_explicitly_admitted");
    combined_oracle(model, world);
}

void transformed_fragment_return() {
    ++cases;
    auto model = fixture(Fixture::TwinEngine);
    const auto wing = model.state().regions[region_index(model, "left_wing")].bounds;
    require(model.remove_rect({wing.x + wing.width - 1, wing.y, 1, wing.height}).accepted, "wing_root_sever");
    const auto component = std::find_if(model.snapshot().components.begin(), model.snapshot().components.end(), [](const Component& value) { return !value.primary; });
    require(component != model.snapshot().components.end(), "detached_wing_component");
    ComponentTransfer transfer{component->id, Custody::Fragment};
    const auto promoted = model.transfer_components(model.snapshot().revision, std::span<const ComponentTransfer>(&transfer, 1));
    require(promoted.accepted && promoted.created_fragments.size() == 1, "wing_promoted");
    const auto fragment = model.snapshot().fragments.front();
    const BodyMotion motion{{64, 64}, std::numbers::pi / 2., {8, -3}, .2};
    require(model.demote_fragment(model.snapshot().revision, fragment.id).accepted, "settled_wing_demoted_to_native_outbox");
    Model reopened;
    require(reopened.restore(model.state()).accepted, "fragment_origin_outbox_reopens");
    World source_world(config()); source_world.reserve_region({0, 0, 128, 128});
    const auto bytes = source_world.save_physical_state();
    auto world = World::restore_physical_state(config(), bytes);
    require(world != nullptr, "actual_native_world_reconstructed");
    std::uint32_t fragment_placed = 0;
    while (true) {
        std::vector<MaterialReturnTarget> targets;
        for (const auto& parcel : reopened.snapshot().pending_debris) {
            if (parcel.source_fragment_id != fragment.id) continue;
            const auto placement = place_parcel(parcel, motion, fragment.properties.center_of_mass);
            require(std::isfinite(placement.world_center.x) && std::isfinite(placement.world_center.y) &&
                std::isfinite(placement.velocity.x) && std::isfinite(placement.velocity.y), "retained_fragment_pose_placement_valid");
            require(near(placement.world_center.x, 64. - parcel.center.y) && near(placement.world_center.y, 64. + parcel.center.x),
                "fragment_targets_follow_actual_quarter_turn_pose");
            const double local_x = parcel.center.x - fragment.properties.center_of_mass.x;
            const double local_y = parcel.center.y - fragment.properties.center_of_mass.y;
            require(near(placement.velocity.x, 8. - .2 * local_x) && near(placement.velocity.y, -3. - .2 * local_y),
                "fragment_parcels_inherit_point_velocity");
            targets.push_back({parcel.serial, static_cast<std::int64_t>(std::floor(placement.world_center.x)),
                static_cast<std::int64_t>(std::floor(placement.world_center.y))});
            if (targets.size() == kMaximumReturnBatch) break;
        }
        if (targets.empty()) break;
        const auto result = deliver(reopened, *world, targets);
        require(result.accepted && result.complete, "transformed_wing_matter_actually_returned");
        fragment_placed += result.placed;
    }
    require(fragment_placed == fragment.cells.size(), "all_fragment_cells_accounted_at_transformed_positions");
    require(reopened.snapshot().pending_debris.size() == static_cast<std::size_t>(wing.height), "parent_origin_cut_debris_still_owned");
    combined_oracle(reopened, *world);
}

void repeated_owner_replacement() {
    ++cases;
    for (int i = 0; i < 32; ++i) {
        auto model = fixture(static_cast<Fixture>(i % 4)); damage_roles(model);
        World world(config()); world.reserve_region({0, 0, 128, 128});
        std::vector<MaterialReturnTarget> targets;
        for (std::size_t j = 0; j < model.snapshot().pending_debris.size(); ++j)
            targets.push_back({model.snapshot().pending_debris[j].serial, 40 + static_cast<std::int64_t>(j), 40});
        require(deliver(model, world, targets).complete, "replacement_cycle_material_return");
        for (int tick = 0; tick < 2; ++tick) static_cast<void>(world.tick());
        combined_oracle(model, world);
        if ((i % 4) == 0) {
            auto world_copy = World::restore_physical_state(config(), world.save_physical_state());
            Model model_copy; require(model_copy.restore(model.state()).accepted, "returned_ledger_reopen");
            combined_oracle(model_copy, *world_copy);
        }
    }
}
} // namespace

int main() {
    try {
        exact_native_delivery(); blocked_destinations_and_capacity(); stale_and_invalid_requests(); transformed_fragment_return(); repeated_owner_replacement();
        std::cout << "AIRFRAME_WORLD_RETURN_RESULT={\"passed\":true,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"actual_native_placements\":" << actual_placements << ",\"owner_replacement_cycles\":32,\"maximum_batch\":64,\"tray_width\":128,\"tray_height\":128}" << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "World-return regression failed: " << error.what() << '\n';
        std::cout << "AIRFRAME_WORLD_RETURN_RESULT={\"passed\":false,\"assertions\":" << assertions << ",\"cases\":" << cases
            << ",\"failure\":\"" << error.what() << "\"}" << '\n';
        return 1;
    }
}
