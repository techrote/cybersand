#include "cyber_native_cell_world.hpp"
#include "../../native/experiments/terramechanics/fleet.hpp"
#include "worker_policy.hpp"
#include "worker_poll_wait.hpp"
#include "presentation_particle_bounds.hpp"
#include "presentation_material_domain.hpp"
#include "cybersand/hard_surface_rectangles.hpp"
#include "cyber_object_shard_m5_state.hpp"

#include "cybersand/material_rules.hpp"
#include "cybersand/convex_outline.hpp"
#include "cybersand/behaviour_evaluation_profiles.hpp"
#include "cybersand/default_demo_recipe.hpp"
#include "cybersand/marine_water.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/classes/collision_shape2d.hpp>
#include <godot_cpp/classes/physics_server2d.hpp>
#include <godot_cpp/classes/rigid_body2d.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/rect2i.hpp>

#include <algorithm>
#include <array>
#include <bit>
#include <chrono>
#include <condition_variable>
#include <cstring>
#include <exception>
#include <mutex>
#include <charconv>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <numbers>
#include <numeric>
#include <span>
#include <stdexcept>
#include <string>
#include <thread>
#include <unordered_map>

namespace godot {
#include "material_span_pack.inc"
#include "wave_hybrid_options.hpp"
#include "pixeltanks_water_configuration.inc"
namespace {

constexpr std::int32_t kInputBodyId = 0;
constexpr std::int32_t kInputCenterX = 1;
constexpr std::int32_t kInputCenterY = 2;
constexpr std::int32_t kInputRotation = 3;
constexpr std::int32_t kInputSizeX = 4;
constexpr std::int32_t kInputSizeY = 5;
constexpr std::int32_t kInputVelocityX = 6;
constexpr std::int32_t kInputVelocityY = 7;
constexpr std::int32_t kInputAngularVelocity = 8;
constexpr std::int32_t kInputMass = 9;
constexpr std::int32_t kInputSampleSerial = 10;
// All integer values up to this bound are exactly representable by the ABI's
// float32 carrier. The live bridge wraps its sample serial much earlier.
constexpr double kMaximumBodySampleSerial = 16'777'215.0;

constexpr double kMaximumBodySweepDistance = 32.0;
constexpr double kBodySweepSampleSpacing = 1.0;
constexpr std::int32_t kMaximumBodySweepSteps = 24;
constexpr std::int32_t kMaximumEjectionDistance = 8;
constexpr double kBodyDisplacementReactionImpulse = 0.18;
constexpr double kBodyBoundaryPressureImpulse = 0.19;
constexpr double kBodyPixelContactImpulse = 0.025;
constexpr double kMaximumBodyImpulsePerTick = 3.0;
constexpr double kGravityImpulsePerMassTick = 92.0 / 60.0;
constexpr double kGranularYieldVelocityResponse = 0.18;
constexpr double kGranularImpulseCapacityPerSample = 2.0;
constexpr double kMaximumGranularBearingImpulse = 20.0;
constexpr double kGranularSettleVelocity = 4.0;
constexpr double kMaximumGranularBearingCorrection = 0.5;
constexpr double kGranularBearingCorrectionFraction = 0.99;

[[nodiscard]] Vector2 normalized_or_zero(Vector2 value) {
    const auto length = value.length();
    return length > 0.000001 ? value / length : Vector2{};
}

}  // namespace

#include "structures_worker.inc"

CyberNativeCellWorld::CyberNativeCellWorld(bool gameplay_water) {
    create_world();
    reset_demo_world(gameplay_water);
}

Ref<CyberNativeCellWorld> CyberNativeCellWorld::create_gameplay_world() {
    return Ref<CyberNativeCellWorld>(memnew(CyberNativeCellWorld(true)));
}

CyberNativeCellWorld::CyberNativeCellWorld(bool gameplay_water, bool wetting,
    std::uint8_t mechanisms, bool profiles) {
    create_world();
    if (has_failed()) return;
    const auto rows = cybersand::behaviour_evaluation_profiles();
    if (!world_->set_sand_wetting_enabled(wetting) ||
        !world_->set_absorption_mechanisms(mechanisms) ||
        !world_->set_behaviour_profiles(profiles ? rows.data() : nullptr, profiles ? rows.size() : 0U)) {
        record_native_failure("experimental material startup", "native configuration refused before demo construction");
        return;
    }
    if (!reset_demo_world(gameplay_water))
        record_native_failure("experimental material startup", "native demo construction refused");
}

Ref<CyberNativeCellWorld> CyberNativeCellWorld::create_material_primitives_world(
    bool gameplay_water, bool wetting, int mechanisms, bool profiles) {
    if (mechanisms < 0 || mechanisms > 15) return {};
    Ref<CyberNativeCellWorld> candidate(memnew(CyberNativeCellWorld(
        gameplay_water, wetting, static_cast<std::uint8_t>(mechanisms), profiles)));
    return candidate->has_failed() ? Ref<CyberNativeCellWorld>{} : candidate;
}

CyberNativeCellWorld::~CyberNativeCellWorld() {
    if (structures_in_flight_) collect_structures();
}

PackedInt32Array CyberNativeCellWorld::structural_materials() {
    PackedInt32Array out;
    for (std::uint16_t id = 1; id < cybersand::kMaterialDefinitions.size(); ++id)
        if (cybersand::material_mechanical::structural_supported(static_cast<cybersand::Material>(id))) out.push_back(id);
    return out;
}

PackedByteArray CyberNativeCellWorld::presentation_material_domain(
    const PackedByteArray& cells, Vector2i extent, std::int64_t channels) {
    const auto domain = cybersand::presentation::material_domain(
        std::span<const std::uint8_t>(cells.ptr(), static_cast<std::size_t>(cells.size())),
        extent.x, extent.y, channels);
    PackedByteArray result;
    if (!domain.valid) return result;
    result.resize(static_cast<std::int64_t>(domain.present.size()));
    std::copy(domain.present.begin(), domain.present.end(), result.ptrw());
    return result;
}

PackedInt32Array CyberNativeCellWorld::presentation_particle_bounds(
    const PackedByteArray& cells, Vector2i extent, std::int64_t channels) {
    const auto bounds = cybersand::presentation::particle_bounds(
        std::span<const std::uint8_t>(cells.ptr(), static_cast<std::size_t>(cells.size())),
        extent.x, extent.y, channels);
    PackedInt32Array result;
    if (!bounds.valid) return result;
    result.resize(4);
    auto* values = result.ptrw();
    values[0] = bounds.left;
    values[1] = bounds.top;
    values[2] = bounds.right;
    values[3] = bounds.bottom;
    return result;
}

void CyberNativeCellWorld::record_native_failure(const char* operation, const char* detail) const noexcept {
    if (world_) world_->quarantine_external_coupling();
    if (workbench_) workbench_->valid = false;
    // World::tick() quarantines before rethrowing, so native health alone is
    // not the latch. Healthy configuration refusals can also set error text.
    if (tick_failure_count_ != 0) return;
    ++tick_failure_count_;
    try {
        last_tick_error_ = String(operation) + " failed: " + String(detail);
        const auto& context = coupling_failure_context_;
        if (context.stage != nullptr) {
            char location[256];
            std::snprintf(location, sizeof(location),
                " [stage=%s body=%u source=(%d,%d) target=(%d,%d)]",
                context.stage, static_cast<unsigned>(context.body), context.source_x,
                context.source_y, context.target_x, context.target_y);
            last_tick_error_ += String(location);
        }
    } catch (...) {
        // Quarantine and the latch above must survive even an allocation
        // failure while retaining diagnostic text. Never throw into Godot.
    }
    coupling_failure_context_ = {};
}

Dictionary CyberNativeCellWorld::native_failure_status() const {
    Dictionary result;
    result["failed"] = true;
    result["healthy"] = false;
    result["ok"] = false;
    result["accepted"] = false;
    result["error"] = last_tick_error_;
    return result;
}

void CyberNativeCellWorld::_bind_methods() {
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("structural_materials"),
        &CyberNativeCellWorld::structural_materials);
    ClassDB::bind_static_method("CyberNativeCellWorld",
        D_METHOD("presentation_material_domain", "cells", "extent", "channels"),
        &CyberNativeCellWorld::presentation_material_domain);
    ClassDB::bind_static_method("CyberNativeCellWorld",
        D_METHOD("presentation_particle_bounds", "cells", "extent", "channels"),
        &CyberNativeCellWorld::presentation_particle_bounds);
    ClassDB::bind_method(D_METHOD("mechanical_owner_bind", "request"), &CyberNativeCellWorld::mechanical_owner_bind);
    ClassDB::bind_method(D_METHOD("mechanical_owner_retire", "request"), &CyberNativeCellWorld::mechanical_owner_retire);
    ClassDB::bind_method(D_METHOD("mechanical_interval_begin", "request"), &CyberNativeCellWorld::mechanical_interval_begin);
    ClassDB::bind_method(D_METHOD("mechanical_segment_prepare", "request", "mode"), &CyberNativeCellWorld::mechanical_segment_prepare, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("mechanical_segment_commit", "identity", "poses", "workbench_sample"),
        &CyberNativeCellWorld::mechanical_segment_commit, DEFVAL(Dictionary()));
    ClassDB::bind_method(D_METHOD("mechanical_segment_constrain", "identity", "poses", "compact"),
        &CyberNativeCellWorld::mechanical_segment_constrain, DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("mechanical_async_submit", "request"), &CyberNativeCellWorld::mechanical_async_submit);
    ClassDB::bind_method(D_METHOD("mechanical_async_ready"), &CyberNativeCellWorld::mechanical_async_ready);
    ClassDB::bind_method(D_METHOD("mechanical_interval_complete", "request"), &CyberNativeCellWorld::mechanical_interval_complete);
    ClassDB::bind_method(D_METHOD("mechanical_interval_cancel", "request"), &CyberNativeCellWorld::mechanical_interval_cancel);
    ClassDB::bind_method(D_METHOD("mechanical_interval_status", "include_readback"), &CyberNativeCellWorld::mechanical_interval_status, DEFVAL(true));
    ClassDB::bind_method(D_METHOD("get_material_audition_state"), &CyberNativeCellWorld::get_material_audition_state);
    ClassDB::bind_method(D_METHOD("apply_material_audition", "request"), &CyberNativeCellWorld::apply_material_audition);
    ClassDB::bind_method(D_METHOD("prepare_workbench_tracked_terrain"), &CyberNativeCellWorld::prepare_workbench_tracked_terrain);
    ClassDB::bind_method(D_METHOD("workbench_track_surface_crop","origin","size"), &CyberNativeCellWorld::workbench_track_surface_crop);
    ClassDB::bind_method(D_METHOD("workbench_track_surface_crop16","origin","size"), &CyberNativeCellWorld::workbench_track_surface_crop16);
    ClassDB::bind_method(D_METHOD("mechanical_terrain_command","request"), &CyberNativeCellWorld::mechanical_terrain_command);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_configure","origin","size"), &CyberNativeCellWorld::mechanical_terramechanics_configure);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_configure_profile","origin","size","consolidated_shear"), &CyberNativeCellWorld::mechanical_terramechanics_configure_profile);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_configure_experiment","origin","size","consolidated_shear","pressure_consolidation"), &CyberNativeCellWorld::mechanical_terramechanics_configure_experiment);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_configure_pressure_profiles","origin","size","consolidated_shear","pressure_consolidation","distributed_pressure","gravity_bounded_berms"), &CyberNativeCellWorld::mechanical_terramechanics_configure_pressure_profiles);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_configure_bearing_profile","origin","size","consolidated_shear","pressure_consolidation","distributed_pressure","gravity_bounded_berms","bearing_redistribution"), &CyberNativeCellWorld::mechanical_terramechanics_configure_bearing_profile);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_step","rows","expected_tick","unloaded"), &CyberNativeCellWorld::mechanical_terramechanics_step);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_fleet_step","rows","expected_tick","tools_idle"), &CyberNativeCellWorld::mechanical_terramechanics_fleet_step);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_save"), &CyberNativeCellWorld::mechanical_terramechanics_save);
    ClassDB::bind_method(D_METHOD("mechanical_terramechanics_restore","bytes"), &CyberNativeCellWorld::mechanical_terramechanics_restore);
    ClassDB::bind_method(D_METHOD("mechanical_terrain_snapshot","origin","size"), &CyberNativeCellWorld::mechanical_terrain_snapshot);
    ClassDB::bind_method(D_METHOD("mechanical_terrain_probe","from","to"), &CyberNativeCellWorld::mechanical_terrain_probe);
    ClassDB::bind_method(D_METHOD("mechanical_cargo_state"), &CyberNativeCellWorld::mechanical_cargo_state);
    ClassDB::bind_method(D_METHOD("mechanical_restore_cargo","state"), &CyberNativeCellWorld::mechanical_restore_cargo);
    ClassDB::bind_method(D_METHOD("mechanical_refresh_coupling"), &CyberNativeCellWorld::mechanical_refresh_coupling);
    ClassDB::bind_method(D_METHOD("mechanical_prepare_occupancy","states","geometry","owners","session","epoch"), &CyberNativeCellWorld::mechanical_prepare_occupancy);
    ClassDB::bind_method(D_METHOD("diagnostic_reset", "options"), &CyberNativeCellWorld::diagnostic_reset);
    ClassDB::bind_method(D_METHOD("diagnostic_fill_rect", "origin", "size", "material", "state_b"), &CyberNativeCellWorld::diagnostic_fill_rect, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("diagnostic_relocate_cell", "from", "to"),
                         &CyberNativeCellWorld::diagnostic_relocate_cell);
    ClassDB::bind_method(D_METHOD("diagnostic_snapshot", "origin", "size", "include_histogram"), &CyberNativeCellWorld::diagnostic_snapshot, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("diagnostic_body_metrics"), &CyberNativeCellWorld::diagnostic_body_metrics);
    ClassDB::bind_method(D_METHOD("set_water_spray", "settings"), &CyberNativeCellWorld::set_water_spray);
    ClassDB::bind_method(D_METHOD("get_water_spray"), &CyberNativeCellWorld::get_water_spray);
    ClassDB::bind_method(D_METHOD("water_spray_before_tick"), &CyberNativeCellWorld::water_spray_before_tick);
    ClassDB::bind_method(D_METHOD("inject_water_parcel", "position", "velocity_cells_per_tick", "quantity"),
                         &CyberNativeCellWorld::inject_water_parcel);
    ClassDB::bind_method(D_METHOD("inspect_ballistic_parcels", "maximum"), &CyberNativeCellWorld::inspect_ballistic_parcels);
    ClassDB::bind_method(D_METHOD("get_water_experiment_policy"),
                         &CyberNativeCellWorld::get_water_experiment_policy);
    ClassDB::bind_method(D_METHOD("get_wave_flow_status"), &CyberNativeCellWorld::get_wave_flow_status);
    ClassDB::bind_method(D_METHOD("inspect_wave_flow_cell", "point"), &CyberNativeCellWorld::inspect_wave_flow_cell);
    ClassDB::bind_method(D_METHOD("set_water_driver", "settings"), &CyberNativeCellWorld::set_water_driver);
    ClassDB::bind_method(D_METHOD("get_water_driver"), &CyberNativeCellWorld::get_water_driver);
    ClassDB::bind_method(D_METHOD("capture_pixelboats_checkpoint"), &CyberNativeCellWorld::capture_pixelboats_checkpoint);
    ClassDB::bind_method(D_METHOD("water_driver_before_tick"), &CyberNativeCellWorld::water_driver_before_tick);
    ClassDB::bind_method(D_METHOD("get_pixelboat_flooding_state"), &CyberNativeCellWorld::get_pixelboat_flooding_state);
    ClassDB::bind_method(D_METHOD("restore_pixelboat_flooding_state", "saved"), &CyberNativeCellWorld::restore_pixelboat_flooding_state);
    ClassDB::bind_method(D_METHOD("get_liquid_solver_policy"),
                         &CyberNativeCellWorld::get_liquid_solver_policy);
    ClassDB::bind_method(D_METHOD("get_liquid_policy_session_generation"),
                         &CyberNativeCellWorld::get_liquid_policy_session_generation);
    ClassDB::bind_method(D_METHOD("water_experiment_fill_rect", "origin", "size",
                                  "normalized_mass", "coherence"),
                         &CyberNativeCellWorld::water_experiment_fill_rect);
    ClassDB::bind_method(D_METHOD("water_experiment_erase_rect", "origin", "size"),
                         &CyberNativeCellWorld::water_experiment_erase_rect);
    ClassDB::bind_method(D_METHOD("water_experiment_observation", "origin", "size"),
                         &CyberNativeCellWorld::water_experiment_observation);
    ClassDB::bind_method(D_METHOD("get_physical_state_hash"), &CyberNativeCellWorld::get_physical_state_hash);
    ClassDB::bind_method(D_METHOD("get_physical_state_hash_version"),
                         &CyberNativeCellWorld::get_physical_state_hash_version);
    ClassDB::bind_method(D_METHOD("get_physical_state_format_version"),
                         &CyberNativeCellWorld::get_physical_state_format_version);
    ClassDB::bind_method(D_METHOD("inspect_inertial_cell", "point"), &CyberNativeCellWorld::inspect_inertial_cell);
    ClassDB::bind_method(D_METHOD("inspect_gas_compartments"), &CyberNativeCellWorld::inspect_gas_compartments);
    ClassDB::bind_method(D_METHOD("inspect_pressure_cell", "point"), &CyberNativeCellWorld::inspect_pressure_cell);
    ClassDB::bind_method(D_METHOD("get_pressure_flow_ledger"), &CyberNativeCellWorld::get_pressure_flow_ledger);
    ClassDB::bind_method(D_METHOD("get_liquid_comparison_hash", "projection_id"),
                         &CyberNativeCellWorld::get_liquid_comparison_hash);
    ClassDB::bind_method(D_METHOD("inspect_pressure_optimization"),
                         &CyberNativeCellWorld::inspect_pressure_optimization);
    ClassDB::bind_method(D_METHOD("get_liquid_run_receipt", "setup"), &CyberNativeCellWorld::get_liquid_run_receipt);
    ClassDB::bind_method(D_METHOD("get_applied_liquid_construction_receipt"), &CyberNativeCellWorld::get_applied_liquid_construction_receipt);
    ClassDB::bind_method(D_METHOD("get_liquid_construction_attempt"), &CyberNativeCellWorld::get_liquid_construction_attempt);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("auto_worker_threads", "logical_threads", "physical_cores"), &CyberNativeCellWorld::auto_worker_threads, DEFVAL(0));
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("logical_processor_count"), &CyberNativeCellWorld::logical_processor_count);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("physical_core_count"), &CyberNativeCellWorld::physical_core_count);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("precise_delay_usec", "usec"),
                                &CyberNativeCellWorld::precise_delay_usec);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("create_gameplay_world"),
                                &CyberNativeCellWorld::create_gameplay_world);
    ClassDB::bind_static_method("CyberNativeCellWorld",
        D_METHOD("create_material_primitives_world", "gameplay_water", "wetting", "mechanisms", "profiles"),
        &CyberNativeCellWorld::create_material_primitives_world);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("gameplay_water_options"),
                                &CyberNativeCellWorld::gameplay_water_options);
    ClassDB::bind_method(D_METHOD("reset_demo_world", "gameplay_water"),
                         &CyberNativeCellWorld::reset_demo_world, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("get_default_demo_identity"), &CyberNativeCellWorld::get_default_demo_identity);
    ClassDB::bind_method(D_METHOD("simulation_tick"),
                         &CyberNativeCellWorld::simulation_tick);
    ClassDB::bind_method(D_METHOD("object_shard_attach", "bounds", "compact_slots", "body_slots"), &CyberNativeCellWorld::object_shard_attach, DEFVAL(4), DEFVAL(16));
    ClassDB::bind_method(D_METHOD("object_shard_attach_original_fixture", "bounds", "origin", "cells", "material",
        "angle", "vx", "vy", "omega"), &CyberNativeCellWorld::object_shard_attach_original_fixture);
    ClassDB::bind_method(D_METHOD("set_wave_task_timings", "enabled"), &CyberNativeCellWorld::set_wave_task_timings);
    ClassDB::bind_method(D_METHOD("object_shard_metrics"), &CyberNativeCellWorld::object_shard_metrics);
    ClassDB::bind_method(D_METHOD("object_shard_status"), &CyberNativeCellWorld::object_shard_status);
    ClassDB::bind_method(D_METHOD("object_shard_sync_snapshot"), &CyberNativeCellWorld::object_shard_sync_snapshot);
    ClassDB::bind_method(D_METHOD("object_shard_pending_snapshot"), &CyberNativeCellWorld::object_shard_pending_snapshot);
    ClassDB::bind_method(D_METHOD("get_material_counts", "materials"), &CyberNativeCellWorld::get_material_counts);
    ClassDB::bind_method(D_METHOD("object_shard_loose_specks", "limit"), &CyberNativeCellWorld::object_shard_loose_specks);
    ClassDB::bind_method(D_METHOD("object_shard_blast_pieces", "at", "radius"), &CyberNativeCellWorld::object_shard_blast_pieces);
    ClassDB::bind_method(D_METHOD("object_shard_presentation_snapshot"), &CyberNativeCellWorld::object_shard_presentation_snapshot);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("body_shapes_match", "body", "rectangles"), &CyberNativeCellWorld::body_shapes_match);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("bodies_shapes_mismatch", "bodies", "covers"), &CyberNativeCellWorld::bodies_shapes_mismatch);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("material_patch_pixels", "before", "payload", "rectangles", "width"), &CyberNativeCellWorld::material_patch_pixels);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("material_span_pack", "pixels", "retained", "rectangles", "width", "channels"), &CyberNativeCellWorld::material_span_pack);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("body_configuration", "body", "node"), &CyberNativeCellWorld::body_configuration);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("terrain_changes", "chunks", "standing", "maximum"), &CyberNativeCellWorld::terrain_changes);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("outline_match", "body", "placed"), &CyberNativeCellWorld::outline_match);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("outline_install", "body", "placed", "rectangles"), &CyberNativeCellWorld::outline_install);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("cover_lost", "before", "after", "pose", "boxes"), &CyberNativeCellWorld::cover_lost);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("roster_read", "members", "space", "known", "maximum_shapes"), &CyberNativeCellWorld::roster_read);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("pile_contacts", "boxes", "fixed", "reach"), &CyberNativeCellWorld::pile_contacts);
    ClassDB::bind_method(D_METHOD("object_shard_snapshot", "include_world", "full_evidence"), &CyberNativeCellWorld::object_shard_snapshot, DEFVAL(true), DEFVAL(true));
    ClassDB::bind_method(D_METHOD("object_shard_workbench_action", "request"), &CyberNativeCellWorld::object_shard_workbench_action);
    ClassDB::bind_method(D_METHOD("object_shard_remove_supports", "request"), &CyberNativeCellWorld::object_shard_remove_supports);
    ClassDB::bind_method(D_METHOD("object_shard_edit_cell", "cell", "material", "state_a", "state_b", "temperature"), &CyberNativeCellWorld::object_shard_edit_cell);
    ClassDB::bind_method(D_METHOD("object_shard_prepare_foreground", "origin", "extent", "material"), &CyberNativeCellWorld::object_shard_prepare_foreground);
    ClassDB::bind_method(D_METHOD("object_shard_inspect_cell", "cell"), &CyberNativeCellWorld::object_shard_inspect_cell);
    ClassDB::bind_method(D_METHOD("object_shard_prepare_next"), &CyberNativeCellWorld::object_shard_prepare_next);
    ClassDB::bind_method(D_METHOD("object_shard_cancel_precommit", "request"), &CyberNativeCellWorld::object_shard_cancel_precommit);
    ClassDB::bind_method(D_METHOD("object_shard_acknowledge", "receipt"), &CyberNativeCellWorld::object_shard_acknowledge);
    ClassDB::bind_method(D_METHOD("object_shard_accept_motion", "poses"), &CyberNativeCellWorld::object_shard_accept_motion);
    ClassDB::bind_method(D_METHOD("object_shard_constrain_motion", "poses", "policy", "owner_ids"),
        &CyberNativeCellWorld::object_shard_constrain_motion, DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("object_shard_accept_workbench_motion", "poses", "states", "geometry", "bodies", "session", "epoch"),
        &CyberNativeCellWorld::object_shard_accept_workbench_motion);
    ClassDB::bind_method(D_METHOD("object_shard_erase_shard", "receipt"), &CyberNativeCellWorld::object_shard_erase_shard);
    ClassDB::bind_method(D_METHOD("object_shard_ignite_shard", "id", "generation", "cell"), &CyberNativeCellWorld::object_shard_ignite_shard);
    ClassDB::bind_method(D_METHOD("object_shard_retire"), &CyberNativeCellWorld::object_shard_retire);
    ClassDB::bind_method(D_METHOD("object_shard_m5_action", "operation", "identity", "source_body", "terrain_nodes", "full_evidence"), &CyberNativeCellWorld::object_shard_m5_action, DEFVAL(true));
    ClassDB::bind_method(D_METHOD("object_shard_m5_status"), &CyberNativeCellWorld::object_shard_m5_status);
    ClassDB::bind_method(D_METHOD("object_shard_set_debris_sleep", "enabled"),
        &CyberNativeCellWorld::object_shard_set_debris_sleep);
    ClassDB::bind_method(D_METHOD("object_shard_set_debris_sleep_load", "mode"),
        &CyberNativeCellWorld::object_shard_set_debris_sleep_load);
    ClassDB::bind_method(D_METHOD("object_shard_debris_sleep_load_status", "full"),
        &CyberNativeCellWorld::object_shard_debris_sleep_load_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_set_supported_rest", "mode"),
        &CyberNativeCellWorld::object_shard_set_supported_rest);
    ClassDB::bind_method(D_METHOD("object_shard_supported_rest_status", "full"),
        &CyberNativeCellWorld::object_shard_supported_rest_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_sealed_weight_shadow_pair", "identity", "cargo", "receiver"),
        &CyberNativeCellWorld::object_shard_sealed_weight_shadow_pair);
    ClassDB::bind_method(D_METHOD("object_shard_set_shared_wedge", "mode"),
        &CyberNativeCellWorld::object_shard_set_shared_wedge);
    ClassDB::bind_method(D_METHOD("object_shard_shared_wedge_status"),
        &CyberNativeCellWorld::object_shard_shared_wedge_status);
    ClassDB::bind_method(D_METHOD("object_shard_set_rubble_coupling", "mode"),
        &CyberNativeCellWorld::object_shard_set_rubble_coupling);
    ClassDB::bind_method(D_METHOD("object_shard_rubble_coupling_status", "full"),
        &CyberNativeCellWorld::object_shard_rubble_coupling_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_set_rubble_transit", "mode", "segment_seconds"),
        &CyberNativeCellWorld::object_shard_set_rubble_transit);
    ClassDB::bind_method(D_METHOD("object_shard_rubble_transit_status", "full"),
        &CyberNativeCellWorld::object_shard_rubble_transit_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_set_support_reaction", "mode"),
        &CyberNativeCellWorld::object_shard_set_support_reaction);
    ClassDB::bind_method(D_METHOD("object_shard_support_reaction_status", "full"),
        &CyberNativeCellWorld::object_shard_support_reaction_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_set_geometry_pace", "ticks", "together"), &CyberNativeCellWorld::object_shard_set_geometry_pace, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("object_shard_set_shed_limit", "cells"), &CyberNativeCellWorld::object_shard_set_shed_limit);
    ClassDB::bind_method(D_METHOD("object_shard_set_rubble_keep", "crushed", "shed", "cut"), &CyberNativeCellWorld::object_shard_set_rubble_keep);
    ClassDB::bind_method(D_METHOD("set_swift_fall", "material", "fall", "level"), &CyberNativeCellWorld::set_swift_fall);
    ClassDB::bind_method(D_METHOD("set_head_flow", "material", "readiness"), &CyberNativeCellWorld::set_head_flow);
    ClassDB::bind_method(D_METHOD("set_growth_fall", "every_ticks"), &CyberNativeCellWorld::set_growth_fall);
    ClassDB::bind_method(D_METHOD("set_wave_settling", "after_ticks"), &CyberNativeCellWorld::set_wave_settling);
    ClassDB::bind_method(D_METHOD("set_growth_anchor", "extent", "cells"), &CyberNativeCellWorld::set_growth_anchor);
    ClassDB::bind_method(D_METHOD("object_shard_answers"), &CyberNativeCellWorld::object_shard_answers);
    ClassDB::bind_method(D_METHOD("object_shard_set_motion_share", "steps"), &CyberNativeCellWorld::object_shard_set_motion_share);
    ClassDB::bind_method(D_METHOD("object_shard_set_speck_pace", "ticks"), &CyberNativeCellWorld::object_shard_set_speck_pace);
    ClassDB::bind_method(D_METHOD("object_shard_drawing_stands", "on"), &CyberNativeCellWorld::object_shard_drawing_stands);
    ClassDB::bind_method(D_METHOD("object_shard_set_strength", "on"), &CyberNativeCellWorld::object_shard_set_strength);
    ClassDB::bind_method(D_METHOD("object_shard_set_structure", "doc"), &CyberNativeCellWorld::object_shard_set_structure);
    ClassDB::bind_method(D_METHOD("object_shard_cut_join", "id"), &CyberNativeCellWorld::object_shard_cut_join);
    ClassDB::bind_method(D_METHOD("object_shard_impact", "x", "y", "speed", "mass"), &CyberNativeCellWorld::object_shard_impact);
    ClassDB::bind_method(D_METHOD("object_shard_structure_at", "x", "y"), &CyberNativeCellWorld::object_shard_structure_at);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("cover_install", "body", "placed", "rectangles"), &CyberNativeCellWorld::cover_install);
    ClassDB::bind_static_method("CyberNativeCellWorld", D_METHOD("cover_drop", "body"), &CyberNativeCellWorld::cover_drop);
    ClassDB::bind_method(D_METHOD("object_shard_set_survey_share", "cells"), &CyberNativeCellWorld::object_shard_set_survey_share);
    ClassDB::bind_method(D_METHOD("object_shard_terrain_since", "version"), &CyberNativeCellWorld::object_shard_terrain_since);
    ClassDB::bind_method(D_METHOD("object_shard_fixed_cells", "cells"), &CyberNativeCellWorld::object_shard_fixed_cells);
    ClassDB::bind_method(D_METHOD("object_shard_fractures", "most"), &CyberNativeCellWorld::object_shard_fractures);
    ClassDB::bind_method(D_METHOD("object_shard_strike", "at", "weight"), &CyberNativeCellWorld::object_shard_strike);
    ClassDB::bind_method(D_METHOD("object_shard_set_burst", "heat"), &CyberNativeCellWorld::object_shard_set_burst);
    ClassDB::bind_method(D_METHOD("object_shard_bursts", "most"), &CyberNativeCellWorld::object_shard_bursts);
    ClassDB::bind_method(D_METHOD("layer_ownership_begin", "extent", "keep", "rooms"), &CyberNativeCellWorld::layer_ownership_begin);
    ClassDB::bind_method(D_METHOD("layer_ownership_map", "rows"), &CyberNativeCellWorld::layer_ownership_map);
    ClassDB::bind_method(D_METHOD("layer_ownership_end"), &CyberNativeCellWorld::layer_ownership_end);
    ClassDB::bind_method(D_METHOD("layer_wear_begin", "slot", "extent", "layer", "keep", "behind"), &CyberNativeCellWorld::layer_wear_begin);
    ClassDB::bind_method(D_METHOD("layer_wear_hit", "at", "radius"), &CyberNativeCellWorld::layer_wear_hit);
    ClassDB::bind_method(D_METHOD("layer_wear_step", "slot", "most"), &CyberNativeCellWorld::layer_wear_step);
    ClassDB::bind_method(D_METHOD("layer_wear_end"), &CyberNativeCellWorld::layer_wear_end);
    ClassDB::bind_method(D_METHOD("object_shard_strain"), &CyberNativeCellWorld::object_shard_strain);
    ClassDB::bind_method(D_METHOD("object_shard_strain_at", "at"), &CyberNativeCellWorld::object_shard_strain_at);
    ClassDB::bind_method(D_METHOD("object_shard_keep_sides", "enabled"), &CyberNativeCellWorld::object_shard_keep_sides);
    ClassDB::bind_method(D_METHOD("object_shard_set_vent", "enabled"), &CyberNativeCellWorld::object_shard_set_vent);
    ClassDB::bind_method(D_METHOD("object_shard_set_crumble_limit", "cells"), &CyberNativeCellWorld::object_shard_set_crumble_limit);
    ClassDB::bind_method(D_METHOD("object_shard_set_contact_arrest", "enabled", "restitution"),
        &CyberNativeCellWorld::object_shard_set_contact_arrest);
    ClassDB::bind_method(D_METHOD("object_shard_m5_presentation_status", "include_motion"), &CyberNativeCellWorld::object_shard_m5_presentation_status, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("has_failed"), &CyberNativeCellWorld::published_failure);
    ClassDB::bind_method(D_METHOD("get_attempted_tick_index"),
                         &CyberNativeCellWorld::get_attempted_tick_index);
    ClassDB::bind_method(D_METHOD("emit_disc", "centre_x", "centre_y", "radius",
                                  "material_id", "emission_flags"),
                         &CyberNativeCellWorld::emit_disc, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("paint_disc", "centre_x", "centre_y", "radius",
                                  "material_id", "emission_flags"),
                         &CyberNativeCellWorld::paint_disc, DEFVAL(0));
    ClassDB::bind_method(D_METHOD("apply_player_material_field", "center", "direction",
                                  "material_id", "mode", "phase"),
                         &CyberNativeCellWorld::apply_player_material_field);
    ClassDB::bind_method(D_METHOD("prepare_workbench_coupling","states","geometry","bodies","session","epoch","resolve_overlaps"), &CyberNativeCellWorld::prepare_workbench_coupling);
    ClassDB::bind_method(D_METHOD("workbench_coupling_results"), &CyberNativeCellWorld::workbench_coupling_results);
    ClassDB::bind_method(D_METHOD("prepare_rigid_body_coupling", "states",
                                  "resolve_overlaps"),
                         &CyberNativeCellWorld::prepare_rigid_body_coupling,
                         DEFVAL(true));
    ClassDB::bind_method(D_METHOD("rigid_body_results"),
                         &CyberNativeCellWorld::rigid_body_results);
    ClassDB::bind_method(D_METHOD("rigid_body_id_at", "x", "y"),
                         &CyberNativeCellWorld::rigid_body_id_at);
    ClassDB::bind_method(D_METHOD("material_at", "x", "y"),
                         &CyberNativeCellWorld::material_at);
    ClassDB::bind_method(D_METHOD("stored_material_at", "x", "y"),
                         &CyberNativeCellWorld::stored_material_at);
    ClassDB::bind_method(D_METHOD("stored_paint_value_at", "x", "y"),
                         &CyberNativeCellWorld::stored_paint_value_at);
    ClassDB::bind_method(D_METHOD("get_finish_revision"), &CyberNativeCellWorld::get_finish_revision);
    ClassDB::bind_method(D_METHOD("copy_finish_plane"), &CyberNativeCellWorld::copy_finish_plane);
    ClassDB::bind_method(D_METHOD("count_physics", "on"), &CyberNativeCellWorld::count_physics);
    ClassDB::bind_method(D_METHOD("refresh_finish_plane"), &CyberNativeCellWorld::refresh_finish_plane);
    ClassDB::bind_method(D_METHOD("capture_stored_material_slice", "region", "first",
                                  "maximum_cells", "protected_regions", "source_allowed"),
                         &CyberNativeCellWorld::capture_stored_material_slice);
    ClassDB::bind_method(D_METHOD("inspect_material_census", "maximum_cells"),
                         &CyberNativeCellWorld::inspect_material_census);
    ClassDB::bind_method(D_METHOD("paint_authoring_slice_v1", "request"),
                         &CyberNativeCellWorld::paint_authoring_slice_v1);
    ClassDB::bind_method(D_METHOD("box_collides", "origin", "size"),
                         &CyberNativeCellWorld::box_collides);
    ClassDB::bind_method(D_METHOD("character_box_collides", "origin", "size", "mode"),
                         &CyberNativeCellWorld::character_box_collides);
    ClassDB::bind_method(D_METHOD("character_disturb_granular", "origin", "size", "impact_speed"),
                         &CyberNativeCellWorld::character_disturb_granular);
    ClassDB::bind_method(D_METHOD("get_cells"), &CyberNativeCellWorld::get_cells);
    ClassDB::bind_method(D_METHOD("get_cells16"), &CyberNativeCellWorld::get_cells16);
    ClassDB::bind_method(D_METHOD("take_render_snapshot", "force_full", "wide"),
                         &CyberNativeCellWorld::take_render_snapshot,
                         DEFVAL(false), DEFVAL(false));
    ClassDB::bind_method(D_METHOD("get_hard_surface_rectangles"),
                         &CyberNativeCellWorld::get_hard_surface_rectangles);
    ClassDB::bind_method(D_METHOD("get_hard_surface_chunk_rectangles"),
                         &CyberNativeCellWorld::get_hard_surface_chunk_rectangles);
    ClassDB::bind_method(D_METHOD("diagnostic_full_hard_surface_chunk_rectangles"),
                         &CyberNativeCellWorld::diagnostic_full_hard_surface_chunk_rectangles);
    ClassDB::bind_method(D_METHOD("diagnostic_hard_surface_packet_stats"),
                         &CyberNativeCellWorld::diagnostic_hard_surface_packet_stats);
    ClassDB::bind_method(D_METHOD("set_interest_center", "world_cell"),
                         &CyberNativeCellWorld::set_interest_center);
    ClassDB::bind_method(D_METHOD("set_workbench_regions", "regions"), &CyberNativeCellWorld::set_workbench_regions);
    ClassDB::bind_method(D_METHOD("applied_workbench_cells"), &CyberNativeCellWorld::applied_workbench_cells);
    ClassDB::bind_method(D_METHOD("applied_workbench_cell", "point"), &CyberNativeCellWorld::applied_workbench_cell);
    ClassDB::bind_method(D_METHOD("set_simulation_window", "view_origin", "view_size",
                                  "horizontal_buffer", "vertical_buffer"),
                         &CyberNativeCellWorld::set_simulation_window);
    ClassDB::bind_method(D_METHOD("set_simulation_window_enabled", "enabled"),
                         &CyberNativeCellWorld::set_simulation_window_enabled);
    ClassDB::bind_method(D_METHOD("get_simulation_window_enabled"),
                         &CyberNativeCellWorld::get_simulation_window_enabled);
    ClassDB::bind_method(D_METHOD("set_cadence_lod_enabled", "enabled"),
                         &CyberNativeCellWorld::set_cadence_lod_enabled);
    ClassDB::bind_method(D_METHOD("get_cadence_lod_enabled"),
                         &CyberNativeCellWorld::get_cadence_lod_enabled);
    ClassDB::bind_method(D_METHOD("set_liquid_surface_adhesion_enabled", "enabled"),
                         &CyberNativeCellWorld::set_liquid_surface_adhesion_enabled);
    ClassDB::bind_method(D_METHOD("set_sand_wetting_enabled", "enabled"),
                         &CyberNativeCellWorld::set_sand_wetting_enabled);
    ClassDB::bind_method(D_METHOD("get_sand_wetting_enabled"),
                         &CyberNativeCellWorld::get_sand_wetting_enabled);
    ClassDB::bind_method(D_METHOD("set_absorption_mechanisms", "mechanisms"),
                         &CyberNativeCellWorld::set_absorption_mechanisms);
    ClassDB::bind_method(D_METHOD("get_absorption_mechanisms"),
                         &CyberNativeCellWorld::get_absorption_mechanisms);
    ClassDB::bind_method(D_METHOD("set_behaviour_primitives_enabled", "enabled"),
                         &CyberNativeCellWorld::set_behaviour_primitives_enabled);
    ClassDB::bind_method(D_METHOD("get_behaviour_primitives_enabled"),
                         &CyberNativeCellWorld::get_behaviour_primitives_enabled);
    ClassDB::bind_method(D_METHOD("get_material_primitives_configuration"),
                         &CyberNativeCellWorld::get_material_primitives_configuration);
    ClassDB::bind_method(D_METHOD("get_liquid_surface_adhesion_enabled"),
                         &CyberNativeCellWorld::get_liquid_surface_adhesion_enabled);

#define CYBERSAND_BIND_GETTER(name) \
    ClassDB::bind_method(D_METHOD("get_" #name), &CyberNativeCellWorld::get_##name)
    CYBERSAND_BIND_GETTER(revision);
    CYBERSAND_BIND_GETTER(hard_surface_revision);
    CYBERSAND_BIND_GETTER(tick_index);
    CYBERSAND_BIND_GETTER(moves_last_tick);
    CYBERSAND_BIND_GETTER(scanned_last_tick);
    CYBERSAND_BIND_GETTER(dormant_cells_skipped_last_tick);
    CYBERSAND_BIND_GETTER(active_blocks_last_tick);
    CYBERSAND_BIND_GETTER(eligible_blocks_last_tick);
    CYBERSAND_BIND_GETTER(adaptive_block_stride_last_tick);
    CYBERSAND_BIND_GETTER(deferred_blocks_last_tick);
    CYBERSAND_BIND_GETTER(frozen_blocks_last_tick);
    CYBERSAND_BIND_GETTER(scheduler_jobs_last_tick);
    CYBERSAND_BIND_GETTER(scheduler_parallel_phases_last_tick);
    CYBERSAND_BIND_GETTER(sparse_flight_moves_last_tick);
    CYBERSAND_BIND_GETTER(rigid_body_contacts_last_tick);
    CYBERSAND_BIND_GETTER(rigid_body_displaced_last_tick);
    CYBERSAND_BIND_GETTER(rigid_body_unresolved_last_tick);
    CYBERSAND_BIND_GETTER(simulation_time_ms);
    CYBERSAND_BIND_GETTER(worker_threads);
    CYBERSAND_BIND_GETTER(backend_name);
    CYBERSAND_BIND_GETTER(last_tick_error);
    CYBERSAND_BIND_GETTER(tick_failure_count);
#undef CYBERSAND_BIND_GETTER

    ADD_PROPERTY(PropertyInfo(Variant::PACKED_BYTE_ARRAY, "cells"), "", "get_cells");
    ADD_PROPERTY(PropertyInfo(Variant::STRING, "last_tick_error"), "",
                 "get_last_tick_error");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "tick_failure_count"), "",
                 "get_tick_failure_count");
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "simulation_window_enabled"),
                 "set_simulation_window_enabled", "get_simulation_window_enabled");
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "cadence_lod_enabled"),
                 "set_cadence_lod_enabled", "get_cadence_lod_enabled");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "revision"), "", "get_revision");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "hard_surface_revision"), "",
                 "get_hard_surface_revision");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "tick_index"), "", "get_tick_index");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "moves_last_tick"), "",
                 "get_moves_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "scanned_last_tick"), "",
                 "get_scanned_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "dormant_cells_skipped_last_tick"), "",
                 "get_dormant_cells_skipped_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "active_blocks_last_tick"), "",
                 "get_active_blocks_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "eligible_blocks_last_tick"), "",
                 "get_eligible_blocks_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "adaptive_block_stride_last_tick"), "",
                 "get_adaptive_block_stride_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "deferred_blocks_last_tick"), "",
                 "get_deferred_blocks_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "frozen_blocks_last_tick"), "",
                 "get_frozen_blocks_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "scheduler_jobs_last_tick"), "",
                 "get_scheduler_jobs_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "scheduler_parallel_phases_last_tick"), "",
                 "get_scheduler_parallel_phases_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "sparse_flight_moves_last_tick"), "",
                 "get_sparse_flight_moves_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "rigid_body_contacts_last_tick"), "",
                 "get_rigid_body_contacts_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "rigid_body_displaced_last_tick"), "",
                 "get_rigid_body_displaced_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::INT, "rigid_body_unresolved_last_tick"), "",
                 "get_rigid_body_unresolved_last_tick");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "simulation_time_ms"), "",
                 "get_simulation_time_ms");
}

std::int64_t CyberNativeCellWorld::auto_worker_threads(std::int64_t logical_threads, std::int64_t physical_cores) {
    const auto count = [](std::int64_t value) { return static_cast<std::uint32_t>(std::clamp<std::int64_t>(value, 0, 4096)); };
    const auto workers = cybersand::host::auto_worker_threads(count(logical_threads), count(physical_cores));
#if defined(__EMSCRIPTEN__)
    // The threaded Web export prewarms 32 threads for every World alive at once.
    return std::min<std::int64_t>(workers, 6);
#else
    return workers;
#endif
}

std::int64_t CyberNativeCellWorld::physical_core_count() { return cybersand::host::physical_core_count(); }

std::int64_t CyberNativeCellWorld::logical_processor_count() {
    return std::max(1U, std::thread::hardware_concurrency());
}

void CyberNativeCellWorld::precise_delay_usec(std::int64_t usec) {
    cybersand::host::precise_delay_usec(usec);
}

void CyberNativeCellWorld::create_world() {
    retire_shard_for_world_replacement();
    try {
        // Reject the preserved negative experiment explicitly. The ordinary
        // reference path remains the only admitted column execution layout.
        const Variant column_tiles = ProjectSettings::get_singleton()->get_setting(
            "cybersand/experimental_wave_column_tiles", false);
        if (column_tiles.get_type() != Variant::BOOL)
            throw std::invalid_argument("PUBPRES column tiles setting must be boolean");
        if (static_cast<bool>(column_tiles))
            throw std::invalid_argument("PUBPRES column tiles experiment is retired; reference columns required");
        const Variant column_probe = ProjectSettings::get_singleton()->get_setting(
            "cybersand/pubpres_wave_column_probe", false);
        if (column_probe.get_type() != Variant::BOOL)
            throw std::invalid_argument("PUBPRES Wave column probe setting must be boolean");
        pubpres_wave_column_probe_ = static_cast<bool>(column_probe);
        const Variant task_completion = ProjectSettings::get_singleton()->get_setting(
            "cybersand/pubpres_task_completion_barrier", false);
        if (task_completion.get_type() != Variant::BOOL)
            throw std::invalid_argument("PUBPRES task completion barrier setting must be boolean");
        pubpres_task_completion_barrier_ = static_cast<bool>(task_completion);
        const auto processors = std::max(1U, std::thread::hardware_concurrency());
        const auto automatic_threads = static_cast<std::uint32_t>(
            auto_worker_threads(processors, physical_core_count()));
        const auto requested_threads = static_cast<std::int64_t>(
            ProjectSettings::get_singleton()->get_setting(
                "cybersand/native_worker_threads", 0));
        worker_threads_ = requested_threads > 0
                              ? static_cast<std::uint32_t>(std::clamp<std::int64_t>(
                                    requested_threads, 1, std::min<std::uint32_t>(32U, processors)))
                              : automatic_threads;
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
        worker_threads_ = 1; // No-thread Web cannot instantiate a pthread pool.
#endif
        cybersand::WorldConfig config{};
        config.worker_threads = worker_threads_;
        config.pubpres_task_completion_barrier = pubpres_task_completion_barrier_;
        config.backend = cybersand::SimulationBackend::PhasedInPlace;
        config.initial_chunk_reserve = 64;
        config.maximum_chunk_count = 128;
        config.active_core_capacity = static_cast<std::size_t>(std::clamp<std::int64_t>(
            ProjectSettings::get_singleton()->get_setting(
                "cybersand/native_active_core_capacity", 1024), 1, 1024));
        config.active_chunk_capacity = 128;
        config.parallel_job_threshold = 2;
        world_ = std::make_unique<cybersand::World>(config);
        render_exchange_ = std::make_unique<cybersand::RenderSnapshotExchange>(
            3, 64, static_cast<std::size_t>(kWorldWidth) * kWorldHeight * 2U);
        world_->reserve_region({0, 0, kWorldWidth, kWorldHeight});
        world_->configure_transient_obstacles({0, 0, kWorldWidth, kWorldHeight});
    } catch (const std::exception& error) {
        record_native_failure("World initialization", error.what());
        world_.reset();
    } catch (...) {
        record_native_failure("World initialization", "unknown native exception");
        world_.reset();
    }
}

// These are candidate-local construction options. A non-PressureFlow
// destination cannot inherit PF-only bulk state or the C2048 reservation.
// Retain compatible explicit PF settings; native admission still validates
// the complete candidate before the existing atomic install swap.
void CyberNativeCellWorld::discard_incompatible_pressure_options(cybersand::WorldConfig& config) {
    const auto water = config.liquid_solver_policy.assignment(
        static_cast<std::uint16_t>(cybersand::Material::Water));
    const bool pressure_water = water &&
        water->family == cybersand::LiquidSolverFamily::PressureFlowV1;
    if (!pressure_water || !config.wave_flow.enabled) config.bulk_pressure_pockets = false;
    if (pressure_water) return;
    config.pressure_gas_compartment_capacity = cybersand::PressureFlowParameters::kCompartmentCapacity;
    config.pressure_bulk_transport = false;
    config.pressure_bulk_ballistic_pour = 0;
    config.pressure_bulk_inertia = false;
}

void CyberNativeCellWorld::select_gameplay_water(cybersand::WorldConfig& config, bool enabled) {
    if (enabled || config.wave_flow.enabled) config.ballistic_water = {};
    config.wave_flow = {};
    if (!enabled) return;
    config.inertial_signed_vertical = false;
    auto& wave = config.wave_flow;
    wave.enabled = true;
    wave.substeps = 2;
    wave.gain = 32;
    wave.deep_gain = 32;
    wave.floor_gain = 1024;
    wave.flux_smoothing = 16;
    wave.coast = 32;
    wave.empty_pour_shift = 2;
    wave.damp_shift = 16;
    wave.calm_damp_shift = 8;
    wave.calm = 128;
    wave.stick = 128;
    wave.sleep_after = 90;
    wave.body_push_by_mass = 1;
    wave.spill.enabled = true;
    wave.spill.sheet_rate = 64;
    wave.spill.coyote_ticks = 4;
    wave.spill.full_face = 1;
    wave.spill.fall = 3;
    wave.spill.draw = 127;
    wave.spill.draw_head = 255;
    wave.spill.deep_draw = 64;
    wave.spill.launch_budget = 128;
    config.ballistic_water.enabled = true;
}

Dictionary CyberNativeCellWorld::gameplay_water_options() {
    cybersand::WorldConfig config{};
    select_gameplay_water(config, true);
    const auto& wave = config.wave_flow;
    Dictionary options;
    options["workbench_wave_flow"] = wave.enabled;
    options["workbench_ballistic"] = config.ballistic_water.enabled;
    options["workbench_wave_substeps"] = static_cast<std::int64_t>(wave.substeps);
    options["workbench_wave_gain"] = wave.gain;
    options["workbench_wave_deep_gain"] = wave.deep_gain;
    options["workbench_wave_floor_gain"] = wave.floor_gain;
    options["workbench_wave_flux_smoothing"] = wave.flux_smoothing;
    options["workbench_wave_coast"] = wave.coast;
    options["workbench_wave_empty_pour_shift"] = wave.empty_pour_shift;
    options["workbench_wave_damp_shift"] = wave.damp_shift;
    options["workbench_wave_calm_damp_shift"] = wave.calm_damp_shift;
    options["workbench_wave_calm"] = wave.calm;
    options["workbench_wave_stick"] = wave.stick;
    options["workbench_wave_sleep_after"] = wave.sleep_after;
    options["workbench_wave_body_push_by_mass"] = wave.body_push_by_mass;
    options["workbench_wave_spill"] = wave.spill.enabled;
    options["workbench_wave_spill_parcels"] = wave.spill.launch_budget > 0;
    options["workbench_wave_spill_sheet_rate"] = wave.spill.sheet_rate;
    options["workbench_wave_spill_coyote_ticks"] = wave.spill.coyote_ticks;
    options["workbench_wave_spill_full_face"] = wave.spill.full_face != 0;
    options["workbench_wave_spill_fall"] = wave.spill.fall;
    options["workbench_wave_spill_draw"] = wave.spill.draw;
    options["workbench_wave_spill_draw_head"] = wave.spill.draw_head;
    options["workbench_wave_spill_deep_draw"] = wave.spill.deep_draw;
    options["workbench_wave_spill_launch_budget"] = wave.spill.launch_budget;
    return options;
}

bool CyberNativeCellWorld::reset_demo_world(bool gameplay_water) {
    // Refuse foreign callers before touching either owner state or error text.
    // A false shard_owner() result must never turn into permission to replace
    // another thread's live authoritative World.
    if ((mechanical_.bound && !mechanical_owner()) ||
        (shard_lab_.is_valid() && shard_owner_thread_!=std::thread::id{} &&
         shard_owner_thread_!=std::this_thread::get_id())) return false;
    if (const auto* refusal = mechanical_world_replacement_refusal()) {
        last_tick_error_ = refusal;
        return false;
    }
    if (active_resident_handle_!=0) {
        last_tick_error_="Resident active World requires an admitted handoff before reset";
        return false;
    }
    if (world_ == nullptr) return false;
    bool committed = false;
    try {
        auto config = world_->config();
        config.physics_diagnostics = {};
        config.interaction_policy = {};
        config.liquid_solver_policy = {}; // The ordinary demo runs every liquid's default.
        if (gameplay_water) {
            config.transport_policy = {};
            config.water_experiment_policy = cybersand::WaterExperimentPolicy{};
        }
        select_gameplay_water(config, gameplay_water);
        discard_incompatible_pressure_options(config);
        config.maximum_rule_radius = kProtectedCurrentRuleRadius;
        if (workbench_) {
            config.maximum_chunk_count = 128;
            config.active_chunk_capacity = 128;
        }
        auto candidate = std::make_unique<cybersand::World>(config);
        candidate->reserve_region({0, 0, kWorldWidth, kWorldHeight});
        candidate->configure_transient_obstacles({0, 0, kWorldWidth, kWorldHeight});
        candidate->set_liquid_surface_adhesion_enabled(liquid_surface_adhesion_enabled_);

        cybersand::demo::visit_default_demo_recipe([&](std::int32_t x, std::int32_t y, cybersand::Material material) {
            candidate->set(x, y, material);
        });

        candidate->set_simulation_region(world_->simulation_region());
        retire_shard_for_world_replacement();
        terramechanics_.reset(); // Borrows the retiring authoritative World.
        world_.swap(candidate);
        committed = true;
        tick_failure_count_ = 0; last_tick_error_ = String{};
        coupling_failure_context_ = {};
        workbench_.reset(); extent_ = {kWorldWidth,kWorldHeight};
        retire_liquid_construction_identity();
        ++liquid_policy_session_generation_;
        default_demo_recipe_active_ = true;
        reset_demo_coupling_parameters();
        render_snapshot_full_refresh_required_ = true;
        reset_body_states();
        clear_observations();
        last_stats_ = {};
        simulation_time_ms_ = 0.0;
        tick_failure_count_ = 0;
        last_tick_error_ = String{};
        render_cells_revision_ = UINT64_MAX;
        hard_surface_rectangles_revision_ = UINT64_MAX;
        hard_surface_chunk_rectangles_revision_ = UINT64_MAX;
        ++hard_surface_revision_;
        ++revision_;
        refresh_simulation_region();
        return true;
    } catch (const std::exception& error) {
        if (committed) record_native_failure("Reset completion", error.what());
        else if (tick_failure_count_ == 0) last_tick_error_ = String("Reset failed: ") + error.what();
        return false;
    } catch (...) {
        if (committed) record_native_failure("Reset completion", "unknown native exception");
        else if (tick_failure_count_ == 0) last_tick_error_ = "Reset failed: unknown native exception";
        return false;
    }
}

Dictionary CyberNativeCellWorld::get_default_demo_identity() const {
    if (!world_ || !default_demo_recipe_active_) return {};
    Dictionary identity;
    identity["native_recipe_id"] = String(cybersand::demo::kDefaultRecipeIdentity.data());
    identity["session_generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    identity["prepared"] = !applied_liquid_construction_receipt_.is_empty();
    identity["healthy"] = !world_->has_failed();
    return identity;
}

void CyberNativeCellWorld::reset_demo_coupling_parameters() noexcept {
    terramechanics_.reset();
    mechanical_terrain_.reset();
    mechanical_last_request_ = 0;
    mechanical_cargo_import_allowed_ = false;
    diagnostic_fixture_ = false;
    body_diagnostics_.reset();
    displacement_gain_ = kBodyDisplacementReactionImpulse;
    boundary_gain_ = kBodyBoundaryPressureImpulse;
    contact_gain_ = kBodyPixelContactImpulse;
    impulse_cap_ = kMaximumBodyImpulsePerTick;
    density_limit_ = 1.6;
}

const char* CyberNativeCellWorld::mechanical_world_replacement_refusal() const noexcept {
    if (structures_in_flight_) return "Structures tick still in flight";
    if ((mechanical_.bound && !mechanical_owner()) ||
        (shard_lab_.is_valid() && shard_owner_thread_ != std::thread::id{} &&
         shard_owner_thread_ != std::this_thread::get_id()))
        return "World replacement requires its exclusive native owner";
    if (tracked_cargo_loaded())
        return "Deposit tracked equipment cargo before replacing the Workbench World";
    if (object_shard_m5_ && object_shard_m5_->pending())
        return "M5 pending transfer requires forward completion before World replacement";
    if (shard_lab_.is_valid() && shard_lab_->coordinator_ && shard_lab_->coordinator_->microfragment_active() &&
        (!object_shard_m5_ || !object_shard_m5_->micro_resources_retired()))
        return "M5 active microfragment requires acknowledged owner disposal before World replacement";
    // Full coherent bodies also have live scene resources. The native owner
    // deliberately remains bound after acknowledgement so its material ledger
    // stays diagnosable until explicit replacement. A bound flag alone cannot
    // distinguish that supported retirement path from an unsafe live reset.
    if (shard_lab_.is_valid() && mechanical_.bound &&
        !(mechanical_.phase == MechanicalPhase::Held &&
          mechanical_.fault == "native_owner_retired_requires_world_replacement"))
        return "Structural body World replacement requires acknowledged mechanical owner retirement";
    return nullptr;
}

void CyberNativeCellWorld::retire_shard_for_world_replacement() noexcept {
    // Must happen before World pointer swap or owner destruction.
    object_shard_m5_release_sleep_load();
    object_shard_m5_.reset();
    if (mechanical_.bound || mechanical_.phase != MechanicalPhase::Idle) mechanical_.phase = MechanicalPhase::Retired;
    mechanical_.bound = false;
    mechanical_.owner = {};
    shard_lab_.unref();
    shard_owner_thread_ = {};
    shard_quarantined_ = false;
}

bool CyberNativeCellWorld::object_shard_retire() {
    if (mechanical_.bound || mechanical_mutation_fenced() || mechanical_.phase == MechanicalPhase::Ready) return false;
    if (!shard_owner()) return false;
    if (shard_lab_->coordinator_->detach().outcome!=cybersand::object_shard::Outcome::Retired)
        return false;
    retire_shard_for_world_replacement();
    return true;
}

Dictionary CyberNativeCellWorld::object_shard_attach(Rect2i bounds, std::int64_t compact_slots, std::int64_t body_slots) {
    return object_shard_attach_impl(bounds,std::nullopt,compact_slots,body_slots);
}

Dictionary CyberNativeCellWorld::object_shard_attach_original_fixture(Rect2i bounds, Vector2i origin,
        const Array& cells, std::int64_t material, double angle, double vx, double vy, double omega) {
    Dictionary refused;refused["ok"]=false;refused["outcome"]="OriginalFixtureAttachmentRefused";
    if (!diagnostic_fixture_ || !world_ || world_->completed_tick_index()!=0 ||
        !Thread::is_main_thread() || bounds!=Rect2i(0,0,192,128) || extent_!=Vector2i(192,128) ||
        origin!=Vector2i(64,32) || cells.is_empty() || cells.size()>64 ||
        (material!=7 && material!=43 && material!=62))
        return refused;
    cybersand::object_shard::OriginalInitialFixture fixture;
    fixture.origin_x=origin.x; fixture.origin_y=origin.y;
    fixture.material=static_cast<cybersand::Material>(material);
    fixture.angle=angle;fixture.vx=vx;fixture.vy=vy;fixture.omega=omega;
    fixture.indices.reserve(static_cast<std::size_t>(cells.size()));
    for (std::int64_t i=0;i<cells.size();++i) {
        if (cells[i].get_type()!=Variant::VECTOR2I) return refused;
        const Vector2i point=cells[i];
        if (point.x<0 || point.x>=64 || point.y<0 || point.y>=64) return refused;
        fixture.indices.push_back(static_cast<std::uint32_t>((origin.y+point.y)*192+origin.x+point.x));
    }
    return object_shard_attach_impl(bounds,std::move(fixture));
}

Dictionary CyberNativeCellWorld::object_shard_attach_impl(Rect2i bounds,
        std::optional<cybersand::object_shard::OriginalInitialFixture> original, std::int64_t compact_slots,
        std::int64_t body_slots) {
    Dictionary refused;
    refused["ok"] = false;
    refused["outcome"] = "SameWorldAttachmentRefused";
    if (compact_slots!=4 && compact_slots!=8 && compact_slots!=16) {
        refused["detail"]="Compact capacity must be 4, 8 or 16";
        return refused;
    }
    constexpr std::int64_t kOrdinaryBodies=16;
    if (body_slots<kOrdinaryBodies || body_slots>static_cast<std::int64_t>(cybersand::object_shard::OwnerReadback::kBodySlots)) {
        refused["detail"]="Body capacity must be 16 to 64";
        return refused;
    }
    if (mechanical_mutation_fenced() || mechanical_.phase == MechanicalPhase::Ready) return refused;
    if (active_resident_handle_ != 0) {
        refused["detail"] = "Persistent Areas requires a structural-body-free World";
        return refused;
    }
    if (tracked_cargo_loaded()) {
        refused["detail"] = "Deposit tracked equipment cargo before attaching shared Structures";
        return refused;
    }
    if (world_ == nullptr || world_->has_failed() || world_->is_tick_in_progress() ||
        !workbench_ || shard_lab_.is_valid() ||
        bounds.size.x < 64 || bounds.size.y < 64 ||
        bounds.size.x > cybersand::object_shard::kMaximumAttachedSide || bounds.size.y > cybersand::object_shard::kMaximumAttachedSide ||
        static_cast<std::size_t>(bounds.size.x) * static_cast<std::size_t>(bounds.size.y) > cybersand::object_shard::kMaximumAttachedCells ||
        bounds.position.x < 0 || bounds.position.y < 0 ||
        bounds.get_end().x > extent_.x || bounds.get_end().y > extent_.y ||
        (world_->completed_tick_index() == 0 && !original))
        return refused;
    try {
        for (const auto& body:current_bodies_)
            if (body.valid && body.id>=cybersand::object_shard::Coordinator::kFirstMutableBodyId) {
                refused["detail"]="An existing actor occupies an ID reserved for a mutable structural body";
                refused["first_mutable_body_id"]=cybersand::object_shard::Coordinator::kFirstMutableBodyId;
                refused["conflicting_body_id"]=body.id;
                return refused;
            }
        cybersand::object_shard::Config config;
        config.scenario = 0; // Do not create or paint a competing Lab World.
        config.drawing_stands=drawing_stands_;
        config.every_solid=drawing_stands_; // Breakable. Structures alone keeps to what older maps were drawn for.
        config.world_bounds = {bounds.position.x, bounds.position.y,
            static_cast<std::uint16_t>(bounds.size.x),
            static_cast<std::uint16_t>(bounds.size.y)};
        config.limits.max_shards=static_cast<std::uint32_t>(body_slots);
        // What sixteen bodies share, every further body brings its own part of.
        const auto share=[&](std::size_t of_sixteen) {return static_cast<std::uint32_t>(of_sixteen*static_cast<std::size_t>(body_slots)/kOrdinaryBodies);};
        config.transfer_budget=share(config.transfer_budget);
        config.exposure_capacity=std::min(65536U,share(config.exposure_capacity));
        config.limits.compact_slots=static_cast<std::uint32_t>(compact_slots);
        // A piece may be 512 by 512 cells of bounding box: a whole tower can topple as one.
        config.limits.max_area=static_cast<std::uint32_t>(std::min<std::size_t>(262144,config.world_bounds.area()));
        config.limits.max_total_area=static_cast<std::uint32_t>(std::min<std::size_t>(std::max<std::size_t>(share(131072),1048576),config.world_bounds.area()));
        // The solver's cost of taking a body in grows with the cube of its shapes: 160
        // take it 10 ms, 512 take it 220. The compact route keeps its own allowance.
        config.limits.max_shapes=body_slots>kOrdinaryBodies ? 160 : 512;
        config.limits.coarsen_cover=true;
        config.original_initial=std::move(original);
        shard_gcr_mask_.assign(static_cast<std::size_t>(extent_.x)*extent_.y,0);
        shard_gcr_cells_.reserve(shard_gcr_mask_.size());
        Ref<CyberObjectShardLab> pending = Ref<CyberObjectShardLab>(memnew(CyberObjectShardLab));
        auto receipt = pending->attach_owner_world(*world_, config);
        if (!receipt.get("ok", false)) return receipt;
        debris_sleep_requested_=false;
        object_shard_m5_release_sleep_load();sleep_load_mode_=SleepLoadMode::Off;sleep_load_stats_={};
        shard_lab_ = pending;
        shard_owner_thread_ = std::this_thread::get_id();
        shard_quarantined_ = false;
        receipt["native_instance_id"] = static_cast<std::int64_t>(get_instance_id());
        receipt["same_world"] = true;
        receipt["worker_exclusive"] = true;
        return receipt;
    } catch (const std::exception& error) {
        refused["detail"] = String(error.what());
        return refused;
    }
}

Dictionary CyberNativeCellWorld::object_shard_status() const {
    Dictionary status;
    status["attached"] = false;
    status["outcome"] = "SameWorldAdapterMissing";
    if (!shard_owner() || !shard_lab_->coordinator_ || world_ == nullptr) return status;
    const auto proof = shard_lab_->coordinator_->m4_owner_readback();
    const bool attached = shard_lab_->coordinator_->same_world_attached(*world_) &&
        proof.world_available && !world_->has_failed() && !shard_quarantined_;
    status["attached"] = attached;
    status["outcome"] = attached ? "AttachedSameWorld" : "OwnerHeld";
    status["native_instance_id"] = static_cast<std::int64_t>(get_instance_id());
    status["session"] = static_cast<std::int64_t>(proof.session);
    status["shard_session"] = static_cast<std::int64_t>(proof.session);
    status["world_incarnation"] = static_cast<std::int64_t>(proof.world_incarnation);
    status["tick"] = static_cast<std::int64_t>(proof.tick);
    status["paused"] = proof.paused;
    status["promotion_pending"] = proof.promotion_pending;
    status["quarantined"] = proof.quarantined || shard_quarantined_;
    status["active_bodies"] = proof.active_count;
    status["can_retire"] = shard_lab_->coordinator_->can_detach();
    status["max_bodies"] = shard_lab_->coordinator_->config().limits.max_shards;
    status["max_body_area"] = shard_lab_->coordinator_->config().limits.max_area;
    status["max_total_area"] = shard_lab_->coordinator_->config().limits.max_total_area;
    status["relocation_radius"] = cybersand::object_shard::Coordinator::kAttachedRelocationRadius;
    status["relocation_probe_budget"] = shard_lab_->coordinator_->config().relocation_probe_budget;
    status["contact_arrest_enabled"] = shard_lab_->coordinator_->contact_arrest_enabled();
    status["contact_arrest_restitution"] = shard_lab_->coordinator_->contact_arrest_restitution();
    status["contact_arrests_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().contact_arrests);
    status["protected_contact_reorders_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().protected_contact_reorders);
    status["contact_touch_admissions_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().contact_touch_admissions);
    status["contact_embed_admissions_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().contact_embed_admissions);
    status["contact_persistent_arrests_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().contact_persistent_arrests);
    status["contact_cascade_arrests_total"] = static_cast<std::int64_t>(shard_lab_->coordinator_->metrics().contact_cascade_arrests);
    status["compact_slots"] = static_cast<int>(shard_lab_->coordinator_->config().limits.compact_slots);
    status["first_mutable_body_id"] = cybersand::object_shard::Coordinator::kFirstMutableBodyId;
    status["physical_fragmentation"] = true;
    status["settled_reabsorption"] = true;
    status["reabsorption_policy"] = "explicit slow quarter-turn body; unique empty grid destinations; freeze, World transfer, physical retirement receipts";
    status["support_policy"] = "boundary-rooted connected architecture; severed Wall caps travel with structure";
    return status;
}

void CyberNativeCellWorld::set_wave_task_timings(bool enabled) {
    if (shard_owner() && !structures_in_flight_ && world_ && !world_->has_failed())
        world_->set_wave_task_timings(enabled);
}

// The session's counters by themselves; a snapshot copies every piece to say the same.
Dictionary CyberNativeCellWorld::object_shard_metrics() const {
    if (!shard_owner()) return {};
    auto out = shard_lab_->metrics();
    if (!structures_in_flight_ && shard_lab_->coordinator_) {
        const auto& field = shard_lab_->coordinator_->strain();
        out["strain_block_visits"] = static_cast<std::int64_t>(field.block_visits());
        out["strain_graph_builds"] = static_cast<std::int64_t>(field.graph_builds());
    }
    // Cumulative World counters at the same owned boundary as displacement.
    // These phases are already inside World::tick().
    if (world_ && world_->wave_flow_enabled()) {
        const auto wave = world_->wave_flow_diagnostics();
        out["wave_column_job_max_ns"] = static_cast<std::int64_t>(wave.column_job_max_ns);
        out["wave_column_job_sum_ns"] = static_cast<std::int64_t>(wave.column_job_sum_ns);
        out["wave_flux_job_max_ns"] = static_cast<std::int64_t>(wave.flux_job_max_ns);
        out["wave_flux_job_sum_ns"] = static_cast<std::int64_t>(wave.flux_job_sum_ns);
        out["wave_apply_job_max_ns"] = static_cast<std::int64_t>(wave.apply_job_max_ns);
        out["wave_apply_job_sum_ns"] = static_cast<std::int64_t>(wave.apply_job_sum_ns);
        out["wave_wake_rest_ns"] = static_cast<std::int64_t>(wave.wake_rest_ns);
        out["wave_columns_reused"] = static_cast<std::int64_t>(wave.columns_reused);
        out["wave_column_rows"] = static_cast<std::int64_t>(wave.column_rows);
        out["wave_deep_rows"] = static_cast<std::int64_t>(wave.deep_rows);
        out["wave_deep_columns"] = static_cast<std::int64_t>(wave.deep_columns);
        out["wave_internal_faces"] = static_cast<std::int64_t>(wave.internal_faces);
        out["wave_boundary_faces"] = static_cast<std::int64_t>(wave.boundary_faces);
        out["wave_boundary_transfers"] = static_cast<std::int64_t>(wave.boundary_transfers);
        out["wave_body_columns"] = static_cast<std::int64_t>(wave.body_columns);
        out["wave_body_presses"] = static_cast<std::int64_t>(wave.body_presses);
        out["wave_prepare_ns"] = static_cast<std::int64_t>(wave.prepare_nanoseconds);
        out["wave_column_ns"] = static_cast<std::int64_t>(wave.column_nanoseconds);
        out["wave_flux_ns"] = static_cast<std::int64_t>(wave.flux_nanoseconds);
        out["wave_apply_ns"] = static_cast<std::int64_t>(wave.apply_nanoseconds);
        out["wave_merge_ns"] = static_cast<std::int64_t>(wave.merge_nanoseconds);
        out["wave_launch_ns"] = static_cast<std::int64_t>(wave.launch_nanoseconds);
    }
    return out;
}

Dictionary CyberNativeCellWorld::object_shard_sync_snapshot() {
    if (!shard_owner()) return {};
    return shard_lab_->snapshot_impl(false, object_shard_m5_ && object_shard_m5_->pending(), true);
}
Dictionary CyberNativeCellWorld::object_shard_pending_snapshot() {
    if (!shard_owner()) return {};
    return shard_lab_->snapshot_impl(false, object_shard_m5_ && object_shard_m5_->pending(), true, false, true);
}
// Fixed crumbs that hang on nothing, as cells. See Coordinator::loose_specks.
Array CyberNativeCellWorld::object_shard_loose_specks(int limit) const {
    Array cells;
    if (limit <= 0 || limit > 64 || !shard_owner() || world_ == nullptr || world_->is_tick_in_progress()) return cells;
    for (const auto& [x, y] : shard_lab_->coordinator_->loose_specks(static_cast<std::uint32_t>(limit)))
        cells.push_back(Vector2i(static_cast<std::int32_t>(x), static_cast<std::int32_t>(y)));
    return cells;
}
// Breaks what is solid of the loose pieces round a point. See Coordinator::blast_pieces.
int CyberNativeCellWorld::object_shard_blast_pieces(const Vector2& at, float radius) {
    if (!shard_owner() || world_ == nullptr || world_->is_tick_in_progress() || !at.is_finite() || !(radius > 0.0F)) return 0;
    try { return static_cast<int>(shard_lab_->coordinator_->blast_pieces(at.x, at.y, radius)); }
    catch (const std::exception& error) { UtilityFunctions::push_error(error.what()); return 0; }
}
PackedInt64Array CyberNativeCellWorld::get_material_counts(const PackedInt32Array& materials) const {
    PackedInt64Array result;
    if (world_ == nullptr || world_->has_failed() || world_->is_tick_in_progress()) return result;
    const auto& cells = world_->quantity_ledger().material_cells;
    for (std::int64_t i = 0; i < materials.size(); ++i)
        result.push_back(materials[i] >= 0 && static_cast<std::size_t>(materials[i]) < cells.size() ? static_cast<std::int64_t>(cells[static_cast<std::size_t>(materials[i])]) : 0);
    return result;
}
// The same comparison the owner makes in script, of every live shape.
bool CyberNativeCellWorld::body_shapes_match(const RID& body, const PackedInt32Array& rectangles) {
    auto* const server = PhysicsServer2D::get_singleton();
    const auto count = static_cast<std::int32_t>(rectangles.size() / 4);
    if (server == nullptr || server->body_get_shape_count(body) != count) return false;
    const auto* rect = rectangles.ptr();
    for (std::int32_t index = 0; index < count; ++index, rect += 4) {
        const auto shape = server->body_get_shape(body, index);
        const auto half = Vector2(static_cast<real_t>(rect[2]), static_cast<real_t>(rect[3])) * static_cast<real_t>(0.5);
        const Transform2D pose(0.0, Vector2(static_cast<real_t>(rect[0]), static_cast<real_t>(rect[1])) + half);
        if (server->shape_get_type(shape) != PhysicsServer2D::SHAPE_RECTANGLE ||
            !Vector2(server->shape_get_data(shape)).is_equal_approx(half) ||
            !server->body_get_shape_transform(body, index).is_equal_approx(pose)) return false;
    }
    return true;
}
// Gives a body these rectangles, on the server alone, and says in which slot order. Of the
// cover it had, whatever stays keeps its slot: the solver keeps its contacts, and a nibble
// costs the few rectangles it changed. Each shape belongs to this one body.
// Which of `boxes` (four corners each: x, y, right, bottom) touch a rectangle of `before` that
// `after` no longer has. The rectangles are placed by `pose`.
PackedInt32Array CyberNativeCellWorld::cover_lost(const PackedInt32Array& before, const PackedInt32Array& after, const Transform2D& pose, const PackedFloat32Array& boxes) {
    // One standing terrain tile. A hole in its left end may split a long
    // rectangle all the way across. Only cells that actually lost support
    // can wake a sleeper. Larger or rotated loose covers take the path below.
    if (pose == Transform2D() && before.size() >= 4 && before.size()%4 == 0 && after.size()%4 == 0) {
        const auto* old = before.ptr();
        std::int64_t x = old[0], y = old[1], right = x, bottom = y;
        for (std::int64_t i = 0; i < before.size(); i += 4) {
            x = std::min<std::int64_t>(x, old[i]); y = std::min<std::int64_t>(y, old[i+1]);
            right = std::max(right, std::int64_t{old[i]} + old[i+2]);
            bottom = std::max(bottom, std::int64_t{old[i+1]} + old[i+3]);
        }
        if (right-x <= 64 && bottom-y <= 64) {
            std::array<std::uint64_t,64> lost{};
            const auto span = [](std::int64_t start, std::int64_t end) {
                return (~std::uint64_t{} << start) & (~std::uint64_t{} >> (64-end));
            };
            const auto paint = [&](const PackedInt32Array& cover, bool taking) {
                const auto* rect = cover.ptr();
                for (std::int64_t i = 0; i < cover.size(); i += 4) {
                    const auto first = std::max<std::int64_t>(0, rect[i]-x);
                    const auto end = std::min<std::int64_t>(64, rect[i]-x+rect[i+2]);
                    if (first >= end) continue;
                    const auto bits = span(first,end);
                    const auto until = std::min<std::int64_t>(64, rect[i+1]-y+rect[i+3]);
                    for (auto row = std::max<std::int64_t>(0, rect[i+1]-y); row < until; ++row) {
                        auto& line = lost[static_cast<std::size_t>(row)];
                        if (taking) line &= ~bits; else line |= bits;
                    }
                }
            };
            paint(before,false); paint(after,true);
            PackedInt32Array out;
            const auto* box = boxes.ptr();
            for (std::int64_t i = 0; i < boxes.size()/4; ++i, box += 4) {
                if (!std::isfinite(box[0]) || !std::isfinite(box[1]) || !std::isfinite(box[2]) || !std::isfinite(box[3])) continue;
                const auto clip = [](double value) { return std::clamp(value,0.0,64.0); };
                const auto first = static_cast<std::int64_t>(clip(box[0]-static_cast<double>(x)));
                const auto end = static_cast<std::int64_t>(std::ceil(clip(box[2]-static_cast<double>(x))));
                if (first >= end) continue;
                const auto bits = span(first,end);
                const auto until = static_cast<std::size_t>(std::ceil(clip(box[3]-static_cast<double>(y))));
                for (auto row = static_cast<std::size_t>(clip(box[1]-static_cast<double>(y))); row < until; ++row)
                    if (lost[row] & bits) { out.push_back(static_cast<std::int32_t>(i)); break; }
            }
            return out;
        }
    }
    using Rect = std::array<std::int32_t, 4>;
    const auto read = [](const PackedInt32Array& from) {
        std::vector<Rect> out(static_cast<std::size_t>(from.size() / 4));
        const auto* value = from.ptr();
        for (auto& rect : out) for (auto& part : rect) part = *value++;
        std::sort(out.begin(), out.end());
        return out;
    };
    const auto held = read(before), kept = read(after);
    std::vector<Rect> gone;
    std::set_difference(held.begin(), held.end(), kept.begin(), kept.end(), std::back_inserter(gone));
    PackedInt32Array out;
    if (gone.empty()) return out;
    std::vector<Rect2> areas; areas.reserve(gone.size());
    for (const auto& r : gone) areas.push_back(pose.xform(Rect2(static_cast<real_t>(r[0]), static_cast<real_t>(r[1]), static_cast<real_t>(r[2]), static_cast<real_t>(r[3]))));
    const auto* box = boxes.ptr();
    for (std::int64_t i = 0; i < boxes.size() / 4; ++i, box += 4) {
        const Rect2 at(box[0], box[1], box[2] - box[0], box[3] - box[1]);
        if (std::any_of(areas.begin(), areas.end(), [&](const Rect2& r) { return at.intersects(r); })) out.push_back(static_cast<std::int32_t>(i));
    }
    return out;
}
// A loose piece's simplified outline (see convex_outline.hpp), eight numbers a part. What stays
// keeps its slot and its contacts. A part that is a plain box is a rectangle to the solver.
namespace {
using OutlinePart = std::array<float, 8>;
bool outline_box(const OutlinePart& q) { return q[0] == q[6] && q[2] == q[4] && q[1] == q[3] && q[5] == q[7]; }
Vector2 outline_half(const OutlinePart& q) { return Vector2(q[4] - q[0], q[5] - q[1]) * static_cast<real_t>(0.5); }
Transform2D outline_pose(const OutlinePart& q) { return outline_box(q) ? Transform2D(0.0, Vector2(q[0], q[1]) + outline_half(q)) : Transform2D(); }
PackedVector2Array outline_corners(const OutlinePart& q) {
    PackedVector2Array out;
    for (std::size_t k = 0; k < 4; ++k) {
        const Vector2 at(q[2 * k], q[2 * k + 1]);
        if (out.is_empty() || (out[out.size() - 1] != at && out[0] != at)) out.push_back(at);
    }
    return out;
}
std::vector<OutlinePart> outline_parts(const PackedFloat32Array& from) {
    std::vector<OutlinePart> out(static_cast<std::size_t>(from.size() / 8));
    const auto* value = from.ptr();
    for (auto& part : out) for (auto& number : part) number = *value++;
    return out;
}
}
bool CyberNativeCellWorld::outline_match(const RID& body, const PackedFloat32Array& placed) {
    auto* const server = PhysicsServer2D::get_singleton();
    const auto parts = outline_parts(placed);
    if (server == nullptr || parts.empty() || static_cast<std::size_t>(server->body_get_shape_count(body)) != parts.size()) return false;
    for (std::size_t i = 0; i < parts.size(); ++i) {
        const auto index = static_cast<std::int32_t>(i); const auto shape = server->body_get_shape(body, index);
        if (!server->body_get_shape_transform(body, index).is_equal_approx(outline_pose(parts[i]))) return false;
        if (outline_box(parts[i])) {
            if (server->shape_get_type(shape) != PhysicsServer2D::SHAPE_RECTANGLE || !Vector2(server->shape_get_data(shape)).is_equal_approx(outline_half(parts[i]))) return false;
            continue;
        }
        if (server->shape_get_type(shape) != PhysicsServer2D::SHAPE_CONVEX_POLYGON) return false;
        const PackedVector2Array held = server->shape_get_data(shape), wanted = outline_corners(parts[i]);
        if (held.size() != wanted.size()) return false;
        for (std::int64_t k = 0; k < held.size(); ++k) if (!held[k].is_equal_approx(wanted[k])) return false;
    }
    return true;
}
PackedFloat32Array CyberNativeCellWorld::outline_install(const RID& body, const PackedFloat32Array& placed, const PackedInt32Array& rectangles) {
    auto* const server = PhysicsServer2D::get_singleton();
    if (server == nullptr || rectangles.size() % 4 != 0) return placed;
    std::vector<OutlinePart> wanted;
    for (const auto& quad : cybersand::convex_outline::cover({rectangles.ptr(), static_cast<std::size_t>(rectangles.size())})) {
        OutlinePart part; double twice = 0;
        for (std::size_t k = 0; k < 4; ++k) {
            part[2 * k] = quad[k].x; part[2 * k + 1] = quad[k].y;
            const auto& next = quad[(k + 1) % 4]; twice += double(quad[k].x) * next.y - double(next.x) * quad[k].y;
        }
        if (std::abs(twice) >= 0.5) wanted.push_back(part);
    }
    auto held = outline_parts(placed);
    if (static_cast<std::size_t>(server->body_get_shape_count(body)) != held.size()) { cover_drop(body); held.clear(); }
    std::vector<std::uint32_t> have(held.size()), want(wanted.size()), spare, fresh;
    std::iota(have.begin(), have.end(), 0U); std::iota(want.begin(), want.end(), 0U);
    std::stable_sort(have.begin(), have.end(), [&](auto a, auto b) { return held[a] < held[b]; });
    std::stable_sort(want.begin(), want.end(), [&](auto a, auto b) { return wanted[a] < wanted[b]; });
    for (std::size_t a = 0, b = 0; a < have.size() || b < want.size();) {
        if (b == want.size() || (a < have.size() && held[have[a]] < wanted[want[b]])) spare.push_back(have[a++]);
        else if (a == have.size() || wanted[want[b]] < held[have[a]]) fresh.push_back(want[b++]);
        else { ++a; ++b; }
    }
    std::sort(spare.begin(), spare.end()); std::sort(fresh.begin(), fresh.end());
    const auto set = [&](const RID& shape, const OutlinePart& part) {
        if (outline_box(part)) server->shape_set_data(shape, outline_half(part)); else server->shape_set_data(shape, outline_corners(part));
    };
    const auto make = [&](const OutlinePart& part) {
        const auto shape = outline_box(part) ? server->rectangle_shape_create() : server->convex_polygon_shape_create();
        set(shape, part); return shape;
    };
    const auto reused = std::min(spare.size(), fresh.size());
    for (std::size_t i = 0; i < reused; ++i) {
        const auto slot = static_cast<std::int32_t>(spare[i]); const auto& part = wanted[fresh[i]];
        const auto shape = server->body_get_shape(body, slot);
        if (outline_box(part) == outline_box(held[spare[i]])) {
            set(shape, part);
        } else {
            server->body_set_shape(body, slot, make(part)); server->free_rid(shape);
        }
        if (server->body_get_shape_transform(body, slot) != outline_pose(part)) server->body_set_shape_transform(body, slot, outline_pose(part));
        held[spare[i]] = part;
    }
    for (auto i = spare.size(); i-- > reused;) {
        const auto slot = static_cast<std::int32_t>(spare[i]); const auto shape = server->body_get_shape(body, slot);
        server->body_remove_shape(body, slot); server->free_rid(shape); held.erase(held.begin() + slot);
    }
    for (std::size_t i = reused; i < fresh.size(); ++i) {
        const auto& part = wanted[fresh[i]];
        server->body_add_shape(body, make(part), outline_pose(part)); held.push_back(part);
    }
    PackedFloat32Array out; out.resize(static_cast<std::int64_t>(held.size()) * 8);
    auto* value = out.ptrw();
    for (const auto& part : held) for (const auto number : part) *value++ = number;
    return out;
}
PackedInt32Array CyberNativeCellWorld::cover_install(const RID& body, const PackedInt32Array& placed, const PackedInt32Array& rectangles) {
    auto* const server = PhysicsServer2D::get_singleton();
    if (server == nullptr || rectangles.size() % 4 != 0) return placed;
    using Rect = std::array<std::int32_t, 4>;
    const auto read = [](const PackedInt32Array& from) {
        std::vector<Rect> out(static_cast<std::size_t>(from.size() / 4));
        const auto* value = from.ptr();
        for (auto& rect : out) for (auto& part : rect) part = *value++;
        return out;
    };
    auto held = read(placed);
    const auto wanted = read(rectangles);
    if (static_cast<std::size_t>(server->body_get_shape_count(body)) != held.size()) { cover_drop(body); held.clear(); }
    const auto size = [](const Rect& rect) { return Vector2(static_cast<real_t>(rect[2]), static_cast<real_t>(rect[3])) * static_cast<real_t>(0.5); };
    const auto pose = [&](const Rect& rect) { return Transform2D(0.0, Vector2(static_cast<real_t>(rect[0]), static_cast<real_t>(rect[1])) + size(rect)); };
    // Both lists in one order: what is in both stays, the rest of each is spare or fresh.
    std::vector<std::uint32_t> have(held.size()), want(wanted.size()), spare, fresh;
    std::iota(have.begin(), have.end(), 0U); std::iota(want.begin(), want.end(), 0U);
    std::stable_sort(have.begin(), have.end(), [&](auto a, auto b) { return held[a] < held[b]; });
    std::stable_sort(want.begin(), want.end(), [&](auto a, auto b) { return wanted[a] < wanted[b]; });
    for (std::size_t a = 0, b = 0; a < have.size() || b < want.size();) {
        if (b == want.size() || (a < have.size() && held[have[a]] < wanted[want[b]])) spare.push_back(have[a++]);
        else if (a == have.size() || wanted[want[b]] < held[have[a]]) fresh.push_back(want[b++]);
        else { ++a; ++b; }
    }
    std::sort(spare.begin(), spare.end()); std::sort(fresh.begin(), fresh.end());
    const auto reused = std::min(spare.size(), fresh.size());
    for (std::size_t i = 0; i < reused; ++i) {
        const auto slot = spare[i]; const auto& rect = wanted[fresh[i]];
        if (held[slot][2] != rect[2] || held[slot][3] != rect[3]) server->shape_set_data(server->body_get_shape(body, static_cast<std::int32_t>(slot)), size(rect));
        server->body_set_shape_transform(body, static_cast<std::int32_t>(slot), pose(rect));
        held[slot] = rect;
    }
    for (auto i = spare.size(); i-- > reused;) {
        const auto slot = static_cast<std::int32_t>(spare[i]);
        const auto shape = server->body_get_shape(body, slot);
        server->body_remove_shape(body, slot);
        server->free_rid(shape);
        held.erase(held.begin() + slot);
    }
    for (std::size_t i = reused; i < fresh.size(); ++i) {
        const auto& rect = wanted[fresh[i]];
        const auto shape = server->rectangle_shape_create();
        server->shape_set_data(shape, size(rect));
        server->body_add_shape(body, shape, pose(rect));
        held.push_back(rect);
    }
    PackedInt32Array out; out.resize(static_cast<std::int64_t>(held.size()) * 4);
    auto* value = out.ptrw();
    for (const auto& rect : held) for (const auto part : rect) *value++ = part;
    return out;
}
void CyberNativeCellWorld::cover_drop(const RID& body) {
    auto* const server = PhysicsServer2D::get_singleton();
    if (server == nullptr || !body.is_valid()) return;
    std::vector<RID> shapes(static_cast<std::size_t>(server->body_get_shape_count(body)));
    for (std::size_t i = 0; i < shapes.size(); ++i) shapes[i] = server->body_get_shape(body, static_cast<std::int32_t>(i));
    server->body_clear_shapes(body);
    for (const auto& shape : shapes) server->free_rid(shape);
}
// Index of the first body whose live shapes are not its cover, or -1.
std::int64_t CyberNativeCellWorld::bodies_shapes_mismatch(const Array& bodies, const Array& covers) {
    if (bodies.size() != covers.size()) return 0;
    for (std::int64_t index = 0; index < bodies.size(); ++index)
        if (!body_shapes_match(bodies[index], covers[index])) return index;
    return -1;
}
// Which rows of a terrain grid are not the very rows that stand installed, how many
// rectangles the whole grid has, and whether every new row is well formed. The
// installer then touches only those rows.
Dictionary CyberNativeCellWorld::terrain_changes(const Array& chunks, const Array& standing, int maximum) {
    Dictionary look; PackedInt32Array changed; std::int64_t total = 0; bool sound = true, same_grid = standing.size() == chunks.size();
    for (std::int64_t index = 0; index < chunks.size(); ++index) {
        const Dictionary chunk = chunks[index]; const PackedInt32Array cover = chunk["rectangles"];
        total += cover.size() / 4;
        if (same_grid && UtilityFunctions::is_same(chunks[index], standing[index])) continue;
        if (standing.size() == chunks.size() && static_cast<std::int64_t>(Dictionary(standing[index])["id"]) != static_cast<std::int64_t>(chunk["id"])) same_grid = false;
        changed.push_back(static_cast<std::int32_t>(index));
        sound = sound && cover.size() % 4 == 0 && cover.size() / 4 <= maximum;
        const auto* rect = cover.ptr();
        for (std::int64_t at = 0; at + 3 < cover.size() && sound; at += 4) sound = rect[at + 2] > 0 && rect[at + 3] > 0;
    }
    look["changed"] = changed; look["rectangles"] = total; look["sound"] = sound; look["same_grid"] = same_grid;
    return look;
}
// The member checks of the roster (mechanical_member_roster.gd), every one against
// the live solver, in one call. "refused" names the first that fails.
Dictionary CyberNativeCellWorld::roster_read(const Array& members, const RID& space, const Dictionary& known, std::int64_t maximum_shapes) {
    auto* const server = PhysicsServer2D::get_singleton(); Dictionary out;
    const auto refuse = [&](const char* reason, bool fault = false) { out.clear(); out["refused"] = reason; out["fault"] = fault; return out; };
    if (server == nullptr) return refuse("member_space");
    const Dictionary slots_before = known["slots"], revisions_before = known["revisions"], configurations_before = known["configurations"];
    const Array rids_before = known["rids"]; const PackedVector2Array sizes_before = known["sizes"];
    const std::int64_t maximum_id = known["maximum_id"];
    // Reading back every rectangle of a hundred pieces costs milliseconds, and one that is
    // corroding asks again each turn. A member whose revision, body, size, mass and shape count
    // are what they were keeps the reading it has; `rounds` turns read all of them once over.
    const std::int64_t rounds = known.get("rounds", 1), round = known.get("round", 0);
    Array bodies, rids; PackedInt64Array ids; PackedVector2Array sizes; Dictionary slots, rid_slots, revisions, configurations; std::int64_t shapes = 0;
    static const char* const names[]{"logical_id", "node", "size", "geometry_revision"};
    for (std::int64_t index = 0; index < members.size(); ++index) {
        if (members[index].get_type() != Variant::DICTIONARY) return refuse("member_schema");
        const Dictionary member = members[index];
        if (member.size() != 4) return refuse("member_schema");
        for (const auto* name : names) if (!member.has(name)) return refuse("member_schema");
        const Variant id = member["logical_id"], revision = member["geometry_revision"], size = member["size"], held = member["node"];
        auto* const body = Object::cast_to<RigidBody2D>(held.get_validated_object());
        if (id.get_type() != Variant::INT || static_cast<std::int64_t>(id) <= 0 || static_cast<std::int64_t>(id) > maximum_id || slots.has(id) ||
            revision.get_type() != Variant::INT || static_cast<std::int64_t>(revision) < 0 || static_cast<std::int64_t>(revision) > maximum_id ||
            body == nullptr || size.get_type() != Variant::VECTOR2 || !Vector2(size).is_finite() || Vector2(size).x <= 0 || Vector2(size).y <= 0)
            return refuse("member_identity");
        const RID rid = body->get_rid();
        if (!body->is_inside_tree() || !rid.is_valid() || rid_slots.has(rid) || server->body_get_space(rid) != space) return refuse("member_space");
        const Transform2D pose = server->body_get_state(rid, PhysicsServer2D::BODY_STATE_TRANSFORM);
        const Vector2 velocity = server->body_get_state(rid, PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        const double omega = server->body_get_state(rid, PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
        const double mass = server->body_get_param(rid, PhysicsServer2D::BODY_PARAM_MASS);
        const auto count = server->body_get_shape_count(rid); shapes += count;
        if (!pose.is_finite() || !velocity.is_finite() || !std::isfinite(omega) || !std::isfinite(mass) || mass <= 0 || count == 0 || shapes > maximum_shapes)
            return refuse("member_properties");
        Array actual;
        if (rounds > 1 && index % rounds != round && slots_before.has(id)) {
            const Array held_reading = configurations_before.get(id, Array());
            if (held_reading.size() == 6 && static_cast<std::int64_t>(revisions_before[id]) == static_cast<std::int64_t>(revision) &&
                rid == RID(rids_before[slots_before[id]]) && Vector2(size) == sizes_before[slots_before[id]] &&
                static_cast<double>(held_reading[0]) == mass && PackedInt64Array(held_reading[3]).size() == count) actual = held_reading;
        }
        if (actual.is_empty()) actual = body_configuration(rid, body);
        if (actual.is_empty()) return refuse("not_read"); // Not all rectangles: the script reads it.
        if (slots_before.has(id)) {
            const std::int64_t slot = slots_before[id], previous = revisions_before[id];
            const bool changed = rid != RID(rids_before[slot]) || Vector2(size) != sizes_before[slot] || Variant(actual) != configurations_before.get(id, Array());
            if (static_cast<std::int64_t>(revision) < previous || (changed && static_cast<std::int64_t>(revision) <= previous))
                return refuse("stale_geometry_revision", changed);
        }
        slots[id] = index; rid_slots[rid] = index; bodies.push_back(body); rids.push_back(rid); ids.push_back(id); sizes.push_back(size);
        revisions[id] = revision; configurations[id] = actual;
    }
    out["bodies"] = bodies; out["rids"] = rids; out["ids"] = ids; out["sizes"] = sizes; out["slots"] = slots; out["rid_slots"] = rid_slots;
    out["revisions"] = revisions; out["configurations"] = configurations;
    return out;
}
// Boxes as x, y, width, height. For each, the later boxes it meets within reach,
// then the fixed ones, each list led by its length.
PackedInt32Array CyberNativeCellWorld::pile_contacts(const PackedFloat32Array& boxes, const PackedFloat32Array& fixed, double reach) {
    PackedInt32Array met; const auto count = boxes.size() / 4, others = fixed.size() / 4; const auto* a = boxes.ptr(); const auto* f = fixed.ptr();
    const auto grow = static_cast<float>(reach);
    const auto touch = [&](const float* p, const float* q) { // As Rect2.grow(reach).intersects(), to the last bit.
        const float x = p[0] - grow, y = p[1] - grow, right = x + (p[2] + grow * 2), bottom = y + (p[3] + grow * 2);
        return !(x >= q[0] + q[2] || right <= q[0] || y >= q[1] + q[3] || bottom <= q[1]);
    };
    for (std::int64_t i = 0; i < count; ++i) {
        auto at = met.size(); met.push_back(0);
        for (std::int64_t j = i + 1; j < count; ++j) if (touch(a + i * 4, a + j * 4)) met.push_back(static_cast<std::int32_t>(j));
        met.set(at, static_cast<std::int32_t>(met.size() - at - 1)); at = met.size(); met.push_back(0);
        for (std::int64_t j = 0; j < others; ++j) if (touch(a + i * 4, f + j * 4)) met.push_back(static_cast<std::int32_t>(j));
        met.set(at, static_cast<std::int32_t>(met.size() - at - 1));
    }
    return met;
}
// Mass properties, shape identities, sizes and places, and the node's enabled
// slots, as values to compare. Empty when a shape is not a rectangle.
Array CyberNativeCellWorld::body_configuration(const RID& body, Object* node) {
    auto* const server = PhysicsServer2D::get_singleton();
    if (server == nullptr) return {};
    const auto count = server->body_get_shape_count(body);
    PackedInt64Array shapes, slots;
    PackedFloat32Array places;
    shapes.resize(count); places.resize(std::int64_t{8} * count);
    auto* id = shapes.ptrw(); auto* place = places.ptrw();
    for (std::int32_t index = 0; index < count; ++index) {
        const auto shape = server->body_get_shape(body, index);
        const auto type = server->shape_get_type(shape);
        if (type == PhysicsServer2D::SHAPE_CONVEX_POLYGON) {
            // An outline part. Its corners are on the body already; eight numbers hold four of them.
            const PackedVector2Array corners = server->shape_get_data(shape);
            if (corners.size() > 4 || server->body_get_shape_transform(body, index) != Transform2D()) return {};
            *id++ = -static_cast<std::int64_t>(shape.get_id());
            for (std::int64_t k = 0; k < 4; ++k) {
                const auto corner = k < corners.size() ? corners[k] : Vector2(-1, -1);
                *place++ = static_cast<float>(corner.x); *place++ = static_cast<float>(corner.y);
            }
            continue;
        }
        if (type != PhysicsServer2D::SHAPE_RECTANGLE) return {};
        *id++ = shape.get_id();
        const Vector2 half = server->shape_get_data(shape);
        const auto pose = server->body_get_shape_transform(body, index);
        for (const auto value : {half.x, half.y, pose.columns[0].x, pose.columns[0].y, pose.columns[1].x, pose.columns[1].y, pose.columns[2].x, pose.columns[2].y})
            *place++ = static_cast<float>(value);
    }
    if (auto* const parent = Object::cast_to<Node>(node)) for (std::int32_t index = 0; index < parent->get_child_count(); ++index)
        if (auto* const child = Object::cast_to<CollisionShape2D>(parent->get_child(index))) {
            slots.push_back(static_cast<std::int64_t>(child->get_instance_id())); slots.push_back(child->is_disabled() ? 1 : 0);
        }
    Array result;
    result.push_back(server->body_get_param(body, PhysicsServer2D::BODY_PARAM_MASS));
    result.push_back(server->body_get_param(body, PhysicsServer2D::BODY_PARAM_INERTIA));
    result.push_back(server->body_get_param(body, PhysicsServer2D::BODY_PARAM_CENTER_OF_MASS));
    result.push_back(shapes); result.push_back(places); result.push_back(slots);
    return result;
}
// Frozen cell data shared between equal reads by the owner. Drawing and
// lay/crumble targeting both need current carriers without the full ledger.
// Native checks edit witnesses again before mutation.
Dictionary CyberNativeCellWorld::object_shard_presentation_snapshot() {
    if (!shard_owner()) return {};
    if (object_shard_m5_ && object_shard_m5_->pending()) return shard_lab_->snapshot(false, true);
    return shard_lab_->snapshot_impl(false, true, true, true);
}
Dictionary CyberNativeCellWorld::object_shard_snapshot(bool include_world, bool full_evidence) {
    if (!shard_owner()) return {};
    // Aggregate pending() includes every M5 custody barrier, including compact
    // split/retirement extensions. Never select a bounded read in that state.
    full_evidence = full_evidence || (object_shard_m5_ && object_shard_m5_->pending());
    return shard_lab_->snapshot(include_world, full_evidence);
}
Dictionary CyberNativeCellWorld::object_shard_workbench_action(const Dictionary& request) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    if (!shard_owner() || !world_ || world_->has_failed() ||
        request.get("native_instance_id",Variant()).get_type()!=Variant::INT ||
        static_cast<std::int64_t>(request.get("native_instance_id",0))!=static_cast<std::int64_t>(get_instance_id())) {
        Dictionary refusal;refusal["ok"]=false;refusal["outcome"]="ForeignNativeOwner";return refusal;
    }
    if (request.has("terrain_cells")) {
        const Variant observation_value=request.get("observation",Variant());
        if (observation_value.get_type()!=Variant::DICTIONARY) {
            Dictionary refused;refused["ok"]=false;refused["outcome"]="VisiblePublicationRequired";return refused;
        }
        const Dictionary observation=observation_value;
        if (observation.get("world_revision",Variant()).get_type()!=Variant::INT ||
            static_cast<std::int64_t>(observation["world_revision"])!=static_cast<std::int64_t>(revision_)) {
            Dictionary refused;refused["ok"]=false;refused["outcome"]="Stale";
            refused["detail"]="terrain batch visible World revision changed";return refused;
        }
    }
    const auto before=shard_lab_->coordinator_->world_material_revision();
    auto receipt=shard_lab_->workbench_action(request);
    if (shard_lab_->coordinator_->world_material_revision()!=before) ++revision_;
    receipt["native_instance_id"]=static_cast<std::int64_t>(get_instance_id());
    receipt["world_revision"]=static_cast<std::int64_t>(revision_);
    return receipt;
}
// OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: live moving-native rubble on its
// own fences every ordinary edit, which left no way to withdraw a Gallery
// support under (or near) rubble, nor to publish the resulting body wake.
// Support removal only erases witnessed ambient Wall, never a rubble claim, so
// it is admitted at the lane's managed-edit boundary: unaffected claims survive
// the witnessed frontier refresh, and rubble whose support changes wakes at the
// completed-frontier recheck. Compact custody, pending transfers and every
// open or held mechanical interval remain fenced.
bool CyberNativeCellWorld::object_shard_m5_debris_edit_boundary() {
    return object_shard_m5_ && object_shard_m5_->debris && !object_shard_m5_->pending() &&
        mechanical_.bound && mechanical_owner() && shard_owner() && world_ && !world_->has_failed() &&
        !shard_lab_->coordinator_->microfragment_active() && !mechanical_.internal_operation &&
        !mechanical_.committing_tick &&
        mechanical_.phase!=MechanicalPhase::Prepared && mechanical_.phase!=MechanicalPhase::Constraint &&
        mechanical_.phase!=MechanicalPhase::AwaitingNativeTick && mechanical_.phase!=MechanicalPhase::Partial &&
        mechanical_.phase!=MechanicalPhase::Held && object_shard_m5_->debris->before_managed_edit();
}

Dictionary CyberNativeCellWorld::object_shard_remove_supports(const Dictionary& request) {
    Dictionary refused;refused["ok"]=false;refused["accepted"]=false;
    refused["reason"]="world_support_owner_frontier";
    // OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: see object_shard_m5_debris_edit_boundary.
    const bool fenced=mechanical_mutation_fenced() && !object_shard_m5_debris_edit_boundary();
    if (fenced || !shard_owner() || !mechanical_.bound || !world_ || world_->has_failed())
        return refused;
    auto& coordinator=*shard_lab_->coordinator_;
    const auto frontier=coordinator.m4_owner_readback();
    for (const char* key:{"native_instance_id","shard_session","world_incarnation","generation","world_revision"})
        if (request.get(key,Variant()).get_type()!=Variant::INT) return refused;
    if (static_cast<std::int64_t>(request["native_instance_id"])!=static_cast<std::int64_t>(get_instance_id()) ||
        static_cast<std::int64_t>(request["shard_session"])!=static_cast<std::int64_t>(frontier.session) ||
        static_cast<std::int64_t>(request["world_incarnation"])!=static_cast<std::int64_t>(frontier.world_incarnation) ||
        static_cast<std::int64_t>(request["generation"])!=static_cast<std::int64_t>(mechanical_.generation) ||
        static_cast<std::int64_t>(request["world_revision"])!=static_cast<std::int64_t>(revision_)) return refused;
    if (request.get("cells",Variant()).get_type()!=Variant::ARRAY) return refused;
    const Array cells=request["cells"];
    if (cells.is_empty() || cells.size()>256) {refused["reason"]="world_support_capacity";return refused;}
    std::array<cybersand::object_shard::WorldEditTarget,256> targets{};
    for (std::int64_t i=0;i<cells.size();++i) {
        if (cells[i].get_type()!=Variant::VECTOR2I) return refused;
        const Vector2i point=cells[i];
        targets[static_cast<std::size_t>(i)]={point.x,point.y,coordinator.inspect_world(point.x,point.y),
            coordinator.world_witness(point.x,point.y)};
    }
    const auto before=coordinator.world_material_revision();
    const auto result=coordinator.remove_world_supports(frontier.session,coordinator.next_transaction(),before,
        std::span(targets).first(static_cast<std::size_t>(cells.size())));
    auto receipt=shard_lab_->result(result.result);
    if (coordinator.world_material_revision()!=before) ++revision_;
    receipt["accepted"]=receipt.get("ok",false);
    receipt["reason"]=receipt.get("detail",String());
    receipt["removed_cells"]=result.stats.removed_cells;
    receipt["changed_cells"]=result.stats.changed_cells;
    receipt["native_tick"]=static_cast<std::int64_t>(world_->completed_tick_index());
    receipt["world_revision"]=static_cast<std::int64_t>(revision_);
    return receipt;
}

Dictionary CyberNativeCellWorld::object_shard_edit_cell(Vector2i cell,
    std::int64_t material, std::int64_t state_a, std::int64_t state_b, std::int64_t temperature) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    if (!shard_owner() || !world_ || world_->has_failed()) {
        Dictionary refused;
        refused["ok"] = false;
        refused["outcome"] = "SameWorldWorkerRequired";
        return refused;
    }
    const auto before=shard_lab_->coordinator_->world_material_revision();
    auto receipt=shard_lab_->edit_cell(cell, material, state_a, state_b, temperature);
    if (shard_lab_->coordinator_->world_material_revision()!=before) ++revision_;
    return receipt;
}
Dictionary CyberNativeCellWorld::object_shard_inspect_cell(Vector2i cell) const {
    return shard_owner() ? shard_lab_->inspect(cell) : Dictionary{};
}
Dictionary CyberNativeCellWorld::object_shard_prepare_foreground(Vector2i origin, Vector2i extent, std::int64_t material) {
    if (mechanical_mutation_fenced() || !shard_owner() || !mechanical_.bound || !world_ || world_->has_failed())
        return mechanical_result(false,"foreground_owner_fenced");
    if (extent.x<1 || extent.y<1 || extent.x>8192 || extent.y>8192 ||
        material<1 || material>=static_cast<std::int64_t>(cybersand::kMaterialDefinitions.size()))
        return mechanical_result(false,"foreground_payload");
    return shard_lab_->result(shard_lab_->coordinator_->prepare_foreground(
        {origin.x,origin.y,static_cast<std::uint16_t>(extent.x),static_cast<std::uint16_t>(extent.y)},
        static_cast<cybersand::Material>(material)));
}
Dictionary CyberNativeCellWorld::object_shard_prepare_next() {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    return shard_owner() ? shard_lab_->prepare_next() : Dictionary{};
}
Dictionary CyberNativeCellWorld::object_shard_cancel_precommit(const Dictionary& request) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    Dictionary refused; refused["ok"]=false; refused["accepted"]=false; refused["reason"]="precommit_identity";
    if (!shard_owner() || !mechanical_.bound || !world_ || world_->has_failed()) return refused;
    const auto& current=shard_lab_->coordinator_->snapshot(false);
    for (const char* key : {"native_instance_id", "shard_session", "world_incarnation", "generation", "transaction"})
        if (request.get(key,Variant()).get_type()!=Variant::INT) return refused;
    if (static_cast<std::int64_t>(request["native_instance_id"])!=static_cast<std::int64_t>(get_instance_id()) ||
        static_cast<std::int64_t>(request["shard_session"])!=static_cast<std::int64_t>(current.session) ||
        static_cast<std::int64_t>(request["world_incarnation"])!=static_cast<std::int64_t>(current.world_incarnation) ||
        static_cast<std::int64_t>(request["generation"])!=static_cast<std::int64_t>(mechanical_.generation)) return refused;
    const auto transaction=static_cast<std::int64_t>(request["transaction"]);
    // Never call the research cancel path after a World debit: its recovery
    // disposition is quarantine, not rollback. This production operation is
    // restricted to an actual, still-reversible preparation in this World.
    if (transaction<=0 || !current.promotion.present || current.reabsorption.present ||
        static_cast<std::uint64_t>(transaction)!=current.promotion.transaction ||
        current.promotion.phase!=cybersand::object_shard::Phase::Prepared) {
        refused["reason"]="precommit_only"; return refused;
    }
    auto result=shard_lab_->cancel(transaction);
    const bool cancelled=static_cast<String>(result.get("outcome",String()))=="Cancelled";
    result["ok"]=cancelled; result["accepted"]=cancelled;
    result["reason"]=cancelled ? "precommit_cancelled" : "precommit_cancel_refused";
    result["native_instance_id"]=static_cast<std::int64_t>(get_instance_id());
    result["shard_session"]=static_cast<std::int64_t>(current.session);
    result["world_incarnation"]=static_cast<std::int64_t>(current.world_incarnation);
    result["generation"]=static_cast<std::int64_t>(mechanical_.generation);
    result["material_effects_committed"]=false;
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_acknowledge(const Dictionary& receipt) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    if (!shard_owner()) return {};
    const auto before=shard_lab_->coordinator_->world_material_revision();
    auto result=shard_lab_->acknowledge(receipt);
    result["native_instance_id"]=static_cast<std::int64_t>(get_instance_id());
    if (shard_lab_->coordinator_->world_material_revision()!=before) ++revision_;
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_accept_motion(const Array& poses) {
    if (mechanical_mutation_fenced() && !object_shard_m5_debris_edit_boundary())
        return mechanical_result(false, "native_interval_prepared");
    if (!shard_owner()) return {};
    const auto before=shard_lab_->coordinator_->world_material_revision();
    auto result=shard_lab_->accept_motion(poses);
    if (shard_lab_->coordinator_->world_material_revision()!=before) ++revision_;
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_set_debris_sleep(bool enabled) {
    Dictionary result;
    result["accepted"]=false;
    if(!shard_owner()){result["reason"]="shard_owner_required";return result;}
    if(mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
       mechanical_.phase==MechanicalPhase::Constraint){
        result["reason"]="between_segments_required";return result;
    }
    if(object_shard_m5_ && object_shard_m5_->debris && !object_shard_m5_->debris->set_debris_sleep(enabled)){
        result["reason"]="debris_lane_busy_or_unsupported";return result;
    }
    // Switching sleep off wakes every sleeper now; withdraw any held load now too.
    if(!enabled)object_shard_m5_release_sleep_load();
    debris_sleep_requested_=enabled;
    result["enabled"]=enabled;result["accepted"]=true;
    return result;
}

Dictionary CyberNativeCellWorld::object_shard_set_support_reaction(int mode) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    if (mode<0 || mode>2) {result["reason"]="invalid_mode";return result;}
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {result["reason"]="between_segments_required";return result;}
    if (!shard_lab_->coordinator_->set_support_reaction_mode(static_cast<std::uint8_t>(mode))) {
        result["reason"]="support_reaction_transition_pending";
        result["mode"]=static_cast<int>(shard_lab_->coordinator_->support_reaction_mode());
        return result;
    }
    result["accepted"]=true;result["mode"]=mode;return result;
}

Dictionary CyberNativeCellWorld::object_shard_set_shared_wedge(int mode) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    if (mode<0 || mode>1) {result["reason"]="invalid_mode";return result;}
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {result["reason"]="between_segments_required";return result;}
    shard_lab_->coordinator_->set_shared_wedge_mode(static_cast<std::uint8_t>(mode));
    result["accepted"]=true;result["mode"]=mode;return result;
}

Dictionary CyberNativeCellWorld::object_shard_set_supported_rest(int mode) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    if (mode<0 || mode>1) {result["reason"]="invalid_mode";return result;}
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {result["reason"]="between_segments_required";return result;}
    shard_lab_->coordinator_->set_supported_rest_mode(static_cast<std::uint8_t>(mode));
    result["accepted"]=true;result["mode"]=mode;return result;
}

Dictionary CyberNativeCellWorld::object_shard_supported_rest_status(bool full) const {
    Dictionary d;
    if (!shard_owner()) return d;
    const auto& c=*shard_lab_->coordinator_;const auto& s=c.supported_rest_status();
    d["contract"]="cybersand.m5.supported-rest.v1";d["mode"]=static_cast<int>(c.supported_rest_mode());
    d["active"]=static_cast<int>(s.active);d["issued"]=static_cast<std::int64_t>(s.issued);
    d["sealed"]=static_cast<std::int64_t>(s.sealed);d["released"]=static_cast<std::int64_t>(s.released);
    d["backend_wakes"]=static_cast<std::int64_t>(s.backend_wakes);d["chatter"]=static_cast<std::int64_t>(s.chatter);
    d["native_wakes"]=static_cast<std::int64_t>(s.native_wakes);d["wake_band"]=static_cast<std::int64_t>(s.wake_band);
    d["wake_support"]=static_cast<std::int64_t>(s.wake_support);d["wake_mode"]=static_cast<std::int64_t>(s.wake_mode);
    d["dropped_identity"]=static_cast<std::int64_t>(s.dropped_identity);d["dropped_moved"]=static_cast<std::int64_t>(s.dropped_moved);
    d["refused_band"]=static_cast<std::int64_t>(s.refused_band);d["refused_support"]=static_cast<std::int64_t>(s.refused_support);
    d["held_owner_calls"]=static_cast<std::int64_t>(s.held_owner_calls);d["validations"]=static_cast<std::int64_t>(s.validations);
    d["max_backoff"]=static_cast<int>(s.max_backoff);
    d["absorbed_contacts"]=static_cast<std::int64_t>(s.absorbed_contacts);d["absorb_refused"]=static_cast<std::int64_t>(s.absorb_refused);
    d["absorbed_zero"]=static_cast<std::int64_t>(s.absorbed_zero);
    d["refused_load"]=static_cast<std::int64_t>(s.refused_load);
    d["absorbed_impulse"]=s.absorbed_impulse;
    {Array last;for(const double v:s.last_refused)last.push_back(v);d["last_absorb_refused"]=last;}
    if (full) {
        static constexpr const char* kinds[]{"none","edge","solid","full_body","compact","shape","destination"};
        Array rows;
        for (const auto& cert:c.rest_certificates()) {
            if (!cert.active) continue;
            Dictionary row;row["owner_id"]=static_cast<std::int64_t>(cert.shard.id);row["sealed"]=cert.sealed;
            row["compact_slot"]=cert.compact_slot==UINT32_MAX?-1:static_cast<std::int64_t>(cert.compact_slot);
            Array pose;pose.push_back(cert.x);pose.push_back(cert.y);pose.push_back(cert.rotation);row["pose"]=pose;
            row["support_kind"]=kinds[static_cast<int>(cert.support.kind)];
            row["support_id"]=static_cast<std::int64_t>(cert.support.shard.id);
            row["support_compact_slot"]=cert.support.compact_slot==UINT32_MAX?-1:static_cast<std::int64_t>(cert.support.compact_slot);
            row["cells"]=static_cast<int>(cert.cells);row["since"]=static_cast<std::int64_t>(cert.since);
            Array contact;contact.push_back(cert.contact_x);contact.push_back(cert.contact_y);
            contact.push_back(cert.normal_x);contact.push_back(cert.normal_y);row["contact"]=contact;
            Array load;load.push_back(cert.load_x);load.push_back(cert.load_y);load.push_back(cert.load_angular);row["load_per_call"]=load;
            rows.push_back(row);
        }
        d["certificates"]=rows;
    }
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_set_rubble_coupling(int mode) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    if (mode<0 || mode>1) {result["reason"]="invalid_mode";return result;}
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {result["reason"]="between_segments_required";return result;}
    if (!shard_lab_->coordinator_->set_rubble_coupling_mode(static_cast<std::uint8_t>(mode))) {
        result["reason"]="rubble_coupling_transition_pending";
        result["mode"]=static_cast<int>(shard_lab_->coordinator_->rubble_coupling_mode());
        return result;
    }
    result["accepted"]=true;result["mode"]=mode;return result;
}

Dictionary CyberNativeCellWorld::object_shard_set_rubble_transit(int mode, double segment_seconds) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    if (mode<0 || mode>1) {result["reason"]="invalid_mode";return result;}
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {result["reason"]="between_segments_required";return result;}
    if (!shard_lab_->coordinator_->set_rubble_transit(mode==1,segment_seconds)) {
        result["reason"]="rubble_transit_transition_refused";return result;
    }
    result["accepted"]=true;result["mode"]=mode;return result;
}

Dictionary CyberNativeCellWorld::object_shard_rubble_transit_status(bool full) const {
    Dictionary d;
    if (!shard_owner()) return d;
    const auto& c=*shard_lab_->coordinator_;const auto& m=c.rubble_transit_metrics();
    d["contract"]="cybersand.m5.rubble-transit.v0-prototype";d["mode"]=c.rubble_transit_enabled()?1:0;
    d["starts"]=static_cast<std::int64_t>(m.starts);d["ends"]=static_cast<std::int64_t>(m.ends);
    d["commits"]=static_cast<std::int64_t>(m.commits);d["discards"]=static_cast<std::int64_t>(m.discards);
    d["stale_commits"]=static_cast<std::int64_t>(m.stale_commits);
    d["guard_admissions"]=static_cast<std::int64_t>(m.guard_admissions);
    d["footprint_hits"]=static_cast<std::int64_t>(m.footprint_hits);
    d["resolver_footprints"]=static_cast<std::int64_t>(m.resolver_footprints);
    d["active"]=static_cast<std::int64_t>(c.rubble_transit_records().size());
    if (full) {
        Array rows;
        for (const auto& r:c.rubble_transit_records()) {
            Array row;row.push_back(static_cast<std::int64_t>(r.serial));row.push_back(static_cast<std::int64_t>(r.x));
            row.push_back(static_cast<std::int64_t>(r.y));row.push_back(r.drop);row.push_back(r.rate);
            row.push_back(static_cast<std::int64_t>(r.support.id));row.push_back(r.supported);
            rows.push_back(row);
        }
        d["records"]=rows;
    }
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_rubble_coupling_status(bool full) const {
    Dictionary d;
    if (!shard_owner()) return d;
    const auto& c=*shard_lab_->coordinator_;const auto m=c.lifetime_metrics();
    d["contract"]="cybersand.m5.rubble-coupling.v1";d["mode"]=static_cast<int>(c.rubble_coupling_mode());
    d["total"]=static_cast<std::int64_t>(c.rubble_pair_total());
    d["resolutions"]=static_cast<std::int64_t>(m.rubble_pair_resolutions);
    d["separating"]=static_cast<std::int64_t>(m.rubble_pair_separating);
    d["energy_refusals"]=static_cast<std::int64_t>(m.rubble_pair_energy_refusals);
    d["slide_arrests"]=static_cast<std::int64_t>(m.coupled_slide_arrests);
    d["slide_fallbacks"]=static_cast<std::int64_t>(m.coupled_slide_fallbacks);
    if (full) {
        Array rows;
        for (const auto& r:c.rubble_pair_records()) {
            Dictionary row;
            row["serial"]=static_cast<std::int64_t>(r.serial);row["tick"]=static_cast<std::int64_t>(r.tick);
            row["a"]=static_cast<std::int64_t>(r.a.id);row["b"]=static_cast<std::int64_t>(r.b.id);
            row["a_generation"]=static_cast<std::int64_t>(r.a.generation);row["b_generation"]=static_cast<std::int64_t>(r.b.generation);
            row["a_body_generation"]=static_cast<std::int64_t>(r.a_body_generation);
            row["b_body_generation"]=static_cast<std::int64_t>(r.b_body_generation);
            row["a_geometry_revision"]=static_cast<std::int64_t>(r.a_geometry_revision);
            row["b_geometry_revision"]=static_cast<std::int64_t>(r.b_geometry_revision);
            Array n;n.push_back(r.normal_x);n.push_back(r.normal_y);row["normal"]=n;
            row["approach"]=r.approach;row["impulse"]=r.impulse;
            row["energy_before"]=r.energy_before;row["energy_after"]=r.energy_after;
            Array da;da.push_back(r.a_dvx);da.push_back(r.a_dvy);da.push_back(r.a_dw);row["a_dv"]=da;
            Array db;db.push_back(r.b_dvx);db.push_back(r.b_dvy);db.push_back(r.b_dw);row["b_dv"]=db;
            Array chain;chain.push_back(r.chain_x);chain.push_back(r.chain_y);row["chain"]=chain;
            row["kind"]=r.kind==2?"pair":"one_sided";
            row["call"]=static_cast<std::int64_t>(r.call);
            rows.push_back(row);
        }
        d["records"]=rows;
    }
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_shared_wedge_status() const {
    Dictionary d;
    if (!shard_owner()) return d;
    const auto& c=*shard_lab_->coordinator_;const auto m=c.lifetime_metrics();
    d["contract"]="cybersand.m5.shared-wedge.v1";d["mode"]=static_cast<int>(c.shared_wedge_mode());
    d["excitations"]=static_cast<std::int64_t>(m.shared_wedge_excitations);
    d["retained"]=static_cast<std::int64_t>(m.shared_wedge_retained);
    d["compositions"]=static_cast<std::int64_t>(m.shared_wedge_compositions);
    d["energy_refusals"]=static_cast<std::int64_t>(m.shared_wedge_energy_refusals);
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_support_reaction_status(bool full) const {
    Dictionary d;
    if (!shard_owner()) return d;
    const auto& c=*shard_lab_->coordinator_;
    d["contract"]="cybersand.m5.support-reaction.v1";
    d["mode"]=static_cast<int>(c.support_reaction_mode());
    d["total"]=static_cast<std::int64_t>(c.support_reaction_total());
    d["delivered"]=static_cast<std::int64_t>(c.lifetime_metrics().support_reactions_delivered);
    d["reverted"]=static_cast<std::int64_t>(c.lifetime_metrics().support_reactions_reverted);
    static constexpr const char* outcomes[]{"delivered","shadow","immovable","ambiguous","stale","separating",
        "support_arrested","energy","capacity","no_support"};
    static constexpr const char* kinds[]{"none","edge","solid","full_body","compact","shape","destination"};
    Dictionary counts;
    Array rows;
    for (const auto& r:c.support_reactions()) {
        const auto name=outcomes[static_cast<int>(r.outcome)];
        counts[name]=static_cast<int>(counts.get(name,0))+1;
        if (!full) continue;
        Dictionary row;
        row["tick"]=static_cast<std::int64_t>(r.tick);row["outcome"]=name;row["kind"]=kinds[static_cast<int>(r.kind)];
        row["owner_id"]=static_cast<std::int64_t>(r.owner_id);
        row["owner_compact_slot"]=r.owner_compact_slot==UINT32_MAX?-1:static_cast<std::int64_t>(r.owner_compact_slot);
        row["support_id"]=static_cast<std::int64_t>(r.support_id);
        row["support_compact_slot"]=r.support_compact_slot==UINT32_MAX?-1:static_cast<std::int64_t>(r.support_compact_slot);
        row["persistent"]=r.persistent;
        Array normal;normal.push_back(r.normal_x);normal.push_back(r.normal_y);row["normal"]=normal;
        Array point;point.push_back(r.support_x);point.push_back(r.support_y);row["support_point"]=point;
        row["alignment"]=r.alignment;row["owner_approach"]=r.owner_approach;row["support_approach"]=r.support_approach;
        row["owner_inverse_mass"]=r.owner_inverse_mass;row["support_inverse_mass"]=r.support_inverse_mass;
        row["arrest_impulse"]=r.arrest_impulse;row["impulse"]=r.impulse;
        Array dv;dv.push_back(r.support_dvx);dv.push_back(r.support_dvy);dv.push_back(r.support_dw);row["support_dv"]=dv;
        row["support_angular_impulse"]=r.support_angular_impulse;
        row["energy_before"]=r.energy_before;row["energy_after"]=r.energy_after;
        Array owner_pose;for(const double v:{r.owner_x,r.owner_y,r.owner_rotation,r.owner_vx,r.owner_vy,r.owner_w})owner_pose.push_back(v);
        Array support_pose;for(const double v:{r.support_pose_x,r.support_pose_y,r.support_rotation,r.support_vx,r.support_vy,r.support_w})support_pose.push_back(v);
        Array contact;contact.push_back(r.contact_x);contact.push_back(r.contact_y);
        Array chain;for(const std::int64_t v:{r.chain_x,r.chain_y,std::int64_t{r.chain_dx},std::int64_t{r.chain_dy},std::int64_t{r.chain_members}})chain.push_back(v);
        row["owner_state"]=owner_pose;row["support_state"]=support_pose;row["contact"]=contact;row["chain"]=chain;
        row["published"]=r.published;row["reverted"]=r.reverted;
        rows.push_back(row);
    }
    d["recent_outcomes"]=counts;
    if (full) d["recent"]=rows;
    return d;
}

bool CyberNativeCellWorld::object_shard_set_geometry_pace(int ticks, bool together) {
    if (!shard_owner() || ticks<0) return false;
    shard_lab_->coordinator_->set_geometry_pace(static_cast<std::uint32_t>(ticks),together);
    return true;
}
bool CyberNativeCellWorld::object_shard_set_shed_limit(int cells) {
    if (mechanical_mutation_fenced() || !shard_owner() || cells<0) return false;
    shard_lab_->coordinator_->set_shed_limit(static_cast<std::uint32_t>(cells));
    return true;
}
bool CyberNativeCellWorld::object_shard_set_rubble_keep(int crushed, int shed, int cut) {
    if (mechanical_mutation_fenced() || !shard_owner()) return false;
    for (const int percent:{crushed,shed,cut}) if (percent<0 || percent>100) return false;
    using Cause=cybersand::object_shard::Coordinator::RubbleCause;
    auto& owner=*shard_lab_->coordinator_;
    owner.set_rubble_keep(Cause::Crushed,static_cast<std::uint32_t>(crushed));
    owner.set_rubble_keep(Cause::Shed,static_cast<std::uint32_t>(shed));
    owner.set_rubble_keep(Cause::Cut,static_cast<std::uint32_t>(cut));
    return true;
}
bool CyberNativeCellWorld::set_swift_fall(int material, int fall, int level) {
    if (world_ == nullptr || world_->has_failed() || material <= 0 || material >= static_cast<int>(cybersand::kMaterialCapacity) || fall < 0 || level < 0 ||
        fall > cybersand::World::kSwiftReach || level > cybersand::World::kSwiftReach || !cybersand::valid_material(static_cast<std::uint16_t>(material))) return false;
    return world_->set_swift_fall(static_cast<cybersand::Material>(material), static_cast<std::uint8_t>(fall), static_cast<std::uint8_t>(level));
}
bool CyberNativeCellWorld::set_head_flow(int material, int readiness) {
    if (world_ == nullptr || world_->has_failed() || material <= 0 || material >= static_cast<int>(cybersand::kMaterialCapacity) || readiness < 0 ||
        readiness > cybersand::World::kHeadFlowMaximum || !cybersand::valid_material(static_cast<std::uint16_t>(material))) return false;
    return world_->set_head_flow(static_cast<cybersand::Material>(material), static_cast<std::uint8_t>(readiness));
}
bool CyberNativeCellWorld::set_growth_fall(int every_ticks) {
    return world_ != nullptr && !world_->has_failed() && every_ticks >= 0 && every_ticks <= 600 &&
        world_->set_growth_fall(static_cast<std::uint32_t>(every_ticks));
}

bool CyberNativeCellWorld::set_wave_settling(int after_ticks) {
    return world_ != nullptr && !world_->has_failed() && after_ticks >= 0 && after_ticks <= 600 &&
        world_->set_wave_settling(static_cast<std::uint32_t>(after_ticks));
}
bool CyberNativeCellWorld::set_growth_anchor(const Vector2i& extent, const PackedByteArray& cells) {
    if (world_ == nullptr || world_->has_failed()) return false;
    return world_->set_growth_anchor({0, 0, extent.x, extent.y}, {cells.ptr(), static_cast<std::size_t>(cells.size())});
}
PackedInt64Array CyberNativeCellWorld::object_shard_answers() const {
    PackedInt64Array result;
    if (!shard_owner() || structures_in_flight_) return result;
    const auto& owner = *shard_lab_->coordinator_;
    result.push_back(static_cast<std::int64_t>(owner.answers()));
    result.push_back(static_cast<std::int64_t>(owner.world_material_revision()));
    result.push_back(static_cast<std::int64_t>(revision_));
    result.push_back(static_cast<std::int64_t>(world_->completed_tick_index()));
    return result;
}
bool CyberNativeCellWorld::object_shard_set_motion_share(int steps) {
    return !mechanical_mutation_fenced() && shard_owner() && steps>0 &&
        shard_lab_->coordinator_->set_motion_share(static_cast<std::uint32_t>(steps));
}
#include "object_shard_structure.inc"
// General strength for the whole World. On takes the World as it stands for the drawing.
bool CyberNativeCellWorld::object_shard_set_strength(bool on) {
    if (!shard_owner() || !shard_lab_->coordinator_) return false;
    shard_lab_->coordinator_->set_strength(on);
    return true;
}
// Cells to take out so that the worst contacts let go: x, y, x, y. Asking takes them.
// Which of these cells are solid and the World's own: inside the canvas, of a material that
// can be part of a piece, and with no loose piece in front of them. The poses and the
// transform are those of the material owner's own picker (_member_at).
Array CyberNativeCellWorld::object_shard_fixed_cells(const Array& cells) const {
    Array out;
    if (!shard_owner() || !world_ || world_->has_failed()) return out;
    struct Piece { const cybersand::object_shard::Shard* shard; Transform2D inverse; Rect2 box; };
    std::vector<Piece> pieces;
    const auto& now = shard_lab_->coordinator_->snapshot(false);
    for (const auto& shard : now.shards) {
        if (!shard.owns_inventory()) continue;
        for (const auto& body : now.bodies) {
            if (!(body.shard == shard.handle())) continue;
            const Transform2D pose(static_cast<real_t>(body.pose.rotation), Vector2(static_cast<real_t>(body.pose.x), static_cast<real_t>(body.pose.y)));
            const auto bounds = shard.bounds();
            pieces.push_back({&shard, pose.affine_inverse(), pose.xform(Rect2(0, 0, static_cast<real_t>(bounds.width), static_cast<real_t>(bounds.height))).grow(1.0)});
            break;
        }
    }
    for (std::int64_t at = 0; at < cells.size(); ++at) {
        if (cells[at].get_type() != Variant::VECTOR2I) continue;
        const Vector2i cell = cells[at];
        if (!in_bounds(cell.x, cell.y) || !cybersand::material_mechanical::structural_supported(world_->stored_material(cell.x, cell.y))) continue;
        const Vector2 centre(static_cast<real_t>(cell.x) + static_cast<real_t>(0.5), static_cast<real_t>(cell.y) + static_cast<real_t>(0.5));
        const bool covered = std::any_of(pieces.begin(), pieces.end(), [&](const Piece& piece) {
            if (!piece.box.has_point(centre)) return false;
            const Vector2i local = piece.inverse.xform(centre).floor();
            const auto bounds = piece.shard->bounds();
            return local.x >= 0 && local.y >= 0 && local.x < static_cast<std::int32_t>(bounds.width) && local.y < static_cast<std::int32_t>(bounds.height) &&
                piece.shard->role(static_cast<std::size_t>(local.y) * bounds.width + static_cast<std::size_t>(local.x)) != cybersand::object_shard::Role::Empty;
        });
        if (!covered) out.push_back(cell);
    }
    return out;
}

PackedInt32Array CyberNativeCellWorld::object_shard_fractures(int most) {
    PackedInt32Array out;
    if (!shard_owner() || !shard_lab_->coordinator_) return out;
    auto& coordinator=*shard_lab_->coordinator_;
    int count=0;
    for (const auto& f:coordinator.strain().fractures()) {
        if (count++>=most) break;
        for (int k=0;k<f.width;++k) for (int depth=0;depth<2;++depth) {
            out.push_back(static_cast<int>(f.x+(f.upright ? depth : k)));out.push_back(static_cast<int>(f.y+(f.upright ? k : depth)));
        }
    }
    for (const auto& [x,y] : coordinator.impact_cells()) {out.push_back(static_cast<int>(x));out.push_back(static_cast<int>(y));}
    coordinator.strain_taken();
    for (const auto& [x,y]:coordinator.oversize_seams()) {out.push_back(static_cast<int>(x));out.push_back(static_cast<int>(y));}
    return out;
}
bool CyberNativeCellWorld::object_shard_set_survey_share(std::int64_t cells) {
    if (!shard_owner() || !shard_lab_->coordinator_ || structures_in_flight_ || cells < 0 || cells > (std::int64_t{1} << 24)) return false;
    shard_lab_->coordinator_->set_survey_share(static_cast<std::uint32_t>(cells));
    return true;
}
// Which tiles of the ground are not as they were in the frame of that version. All of them
// for a version this grid does not go back to.
PackedInt32Array CyberNativeCellWorld::object_shard_terrain_since(std::int64_t version) const {
    PackedInt32Array out;
    if (!shard_owner()) return out;
    const auto& changed = shard_lab_->terrain_row_versions_;
    for (std::size_t index = 0; index < changed.size(); ++index)
        if (version <= 0 || changed[index] > static_cast<std::uint64_t>(version)) out.push_back(static_cast<std::int32_t>(index));
    return out;
}
bool CyberNativeCellWorld::object_shard_set_burst(double heat) {
    if (!shard_owner() || !shard_lab_->coordinator_ || !(heat >= 0.0) || heat > 1.0e6) return false;
    shard_lab_->coordinator_->set_burst(static_cast<float>(heat));
    return true;
}
// x, y and heat of each, hottest first.
PackedInt32Array CyberNativeCellWorld::object_shard_bursts(int most) {
    PackedInt32Array result;
    if (!shard_owner() || !shard_lab_->coordinator_) return result;
    for (const auto& b : shard_lab_->coordinator_->take_bursts()) {
        if (most-- <= 0) break;
        result.push_back(static_cast<std::int32_t>(b.x)); result.push_back(static_cast<std::int32_t>(b.y));
        result.push_back(static_cast<std::int32_t>(b.heat));
    }
    return result;
}
bool CyberNativeCellWorld::layer_ownership_begin(const Vector2i& extent,
    const PackedInt32Array& keep, const PackedInt32Array& rooms) {
    layer_ownership_.clear();
    if (!shard_owner() || !shard_lab_->coordinator_ || structures_in_flight_ ||
        keep.size()%4 || keep.size()>1024 || rooms.size()%4 || rooms.size()>131072) return false;
    const auto region=shard_lab_->coordinator_->config().world_bounds;
    if (region.x || region.y || region.width!=extent.x || region.height!=extent.y) return false;
    const auto rectangles=[](const PackedInt32Array& input) {
        std::vector<cybersand::LayerOwnership::Rect> result;
        result.reserve(static_cast<std::size_t>(input.size()/4));
        for (int i=0; i<input.size(); i+=4) result.push_back({input[i],input[i+1],input[i+2],input[i+3]});
        return result;
    };
    return layer_ownership_.begin(extent.x,extent.y,shard_lab_->coordinator_->standing_rows(),
                                  rectangles(keep),rectangles(rooms));
}

// This is a presentation cache, initialized at the fixed boundary. Reading
// an accepted detached roster here never inspects the World or the worker.
Dictionary CyberNativeCellWorld::layer_ownership_map(const Array& rows) {
    using Ownership=cybersand::LayerOwnership;
    if (!layer_ownership_.ready() || rows.size()>=Ownership::lost) return {};
    struct Held {
        std::int64_t id{};
        PackedInt32Array roles;
        PackedByteArray render;
    };
    std::vector<Held> held(static_cast<std::size_t>(rows.size()));
    std::vector<Ownership::Piece> pieces;
    pieces.reserve(held.size());
    Dictionary bounds, slots;
    for (int i=0; i<rows.size(); ++i) {
        if (rows[i].get_type()!=Variant::DICTIONARY) return {};
        const Dictionary row=rows[i];
        if (row.get("id",Variant()).get_type()!=Variant::INT ||
            row.get("width",Variant()).get_type()!=Variant::INT ||
            row.get("height",Variant()).get_type()!=Variant::INT ||
            row.get("authored_origin",Variant()).get_type()!=Variant::VECTOR2I) return {};
        auto& h=held[static_cast<std::size_t>(i)];
        h.id=row["id"];
        if (h.id<=0 || slots.has(h.id)) return {};
        const Vector2i origin=row["authored_origin"];
        const std::int64_t width=row["width"], height=row["height"];
        if (width<1 || width>16777216 || height<1 || height>16777216 || width*height>16777216) return {};
        if (row.get("roles",Variant()).get_type()==Variant::PACKED_INT32_ARRAY) h.roles=row["roles"];
        if (h.roles.is_empty() && row.get("render_cells",Variant()).get_type()==Variant::PACKED_BYTE_ARRAY)
            h.render=row["render_cells"];
        pieces.push_back({{origin.x,origin.y,static_cast<int>(width),static_cast<int>(height)},
            {h.roles.ptr(),static_cast<std::size_t>(h.roles.size())},
            {h.render.ptr(),static_cast<std::size_t>(h.render.size())}});
        slots[h.id]=i+1;
    }
    PackedByteArray pixels;
    const auto size=layer_ownership_.byte_count();
    if (pixels.resize(static_cast<std::int64_t>(size))!=OK) return {};
    cybersand::LayerOwnership::Result result;
    if (!layer_ownership_.publish(pieces,{pixels.ptrw(),size},result)) return {};
    for (std::size_t i=0; i<held.size(); ++i) {
        const auto& r=result.bounds[i];
        if (r.width>0) bounds[held[i].id]=Rect2i(r.x,r.y,r.width,r.height);
    }
    const auto flatten=[](const std::vector<Ownership::Rect>& input) {
        PackedInt32Array out;
        if (!input.empty()) {
            out.resize(static_cast<std::int64_t>(input.size()*4));
            auto* dst=out.ptrw();
            for (const auto& r : input) { *dst++=r.x; *dst++=r.y; *dst++=r.width; *dst++=r.height; }
        }
        return out;
    };
    Dictionary answer;
    answer["cells"]=pixels; answer["slots"]=slots; answer["bounds"]=bounds;
    answer["changed"]=result.changed; answer["cuts"]=flatten(result.cuts); answer["chips"]=flatten(result.chips);
    return answer;
}

void CyberNativeCellWorld::layer_ownership_end() { layer_ownership_.clear(); }

bool CyberNativeCellWorld::layer_wear_begin(int slot, const Vector2i& extent, const PackedByteArray& layer, const PackedInt32Array& keep, const Array& behind) {
    if (slot < 0 || slot >= static_cast<int>(layer_wear_.size()) || !shard_owner() || !shard_lab_->coordinator_ ||
        extent.x <= 0 || extent.y <= 0 || keep.size() % 4 != 0 || keep.size() > 1024 || behind.size() > 2) return false;
    const auto region = shard_lab_->coordinator_->config().world_bounds;
    if (region.x != 0 || region.y != 0 || region.width != extent.x || region.height != extent.y) return false;
    std::vector<cybersand::LayerWear::Rect> kept;
    std::vector<PackedByteArray> planes; std::vector<std::span<const std::uint8_t>> seen;
    for (int i = 0; i < behind.size(); ++i) { if (behind[i].get_type() != Variant::PACKED_BYTE_ARRAY) return false; planes.push_back(behind[i]); }
    for (const auto& plane : planes) seen.emplace_back(plane.ptr(), static_cast<std::size_t>(plane.size()));
    for (int i = 0; i < keep.size(); i += 4) kept.push_back({keep[i], keep[i + 1], keep[i + 2], keep[i + 3]});
    return layer_wear_[static_cast<std::size_t>(slot)].begin(static_cast<std::uint32_t>(extent.x), static_cast<std::uint32_t>(extent.y),
        shard_lab_->coordinator_->standing_rows(), {layer.ptr(), static_cast<std::size_t>(layer.size())}, kept, {seen.data(), planes.size()});
}
void CyberNativeCellWorld::layer_wear_hit(const Vector2& at, double radius) {
    if (at.x>=0 && at.x<16777216 && at.y>=0 && at.y<16777216)
        layer_ownership_.hit(static_cast<int>(at.x),static_cast<int>(at.y),radius);
    for (auto& wear : layer_wear_) wear.hit(static_cast<std::int64_t>(at.x), static_cast<std::int64_t>(at.y), static_cast<float>(radius));
}
// The cells that changed, as a surface takes them, and the rectangles that came off.
Array CyberNativeCellWorld::layer_wear_step(int slot, int most) {
    Array result;
    if (slot < 0 || slot >= static_cast<int>(layer_wear_.size()) || most < 0 || !shard_owner() || !shard_lab_->coordinator_ ||
        !layer_wear_[static_cast<std::size_t>(slot)].ready()) return result;
    const auto& change = layer_wear_[static_cast<std::size_t>(slot)].step(shard_lab_->coordinator_->standing_rows(), static_cast<std::uint32_t>(most));
    if (change.patches.empty()) return result;
    PackedInt32Array patches, pieces, flights; PackedByteArray cells;
    std::int32_t from = 0;
    for (const auto& p : change.patches) {
        for (const auto value : {p.x, p.y, p.width, p.height, from, p.width * change.stride}) patches.push_back(value);
        from += p.width * p.height * change.stride;
    }
    for (const auto& p : change.pieces) for (const auto value : {p.x, p.y, p.width, p.height}) pieces.push_back(value);
    for (const auto& f : change.flights) {
        flights.push_back(f.material);
        flights.push_back(static_cast<std::int32_t>(f.drop));
    }
    cells.resize(static_cast<std::int64_t>(change.cells.size()));
    std::copy(change.cells.begin(), change.cells.end(), cells.ptrw());
    result.push_back(patches); result.push_back(cells); result.push_back(pieces); result.push_back(flights);
    return result;
}
void CyberNativeCellWorld::layer_wear_end() { for (auto& wear : layer_wear_) wear.clear(); }
void CyberNativeCellWorld::object_shard_strike(Vector2 at, double weight) {
    if (shard_owner() && shard_lab_->coordinator_ && weight>0.0) shard_lab_->coordinator_->strain_strike(static_cast<std::int64_t>(at.x),static_cast<std::int64_t>(at.y),static_cast<float>(weight));
}
Dictionary CyberNativeCellWorld::object_shard_strain() const {
    Dictionary out;
    if (!shard_owner() || !shard_lab_->coordinator_) return out;
    const auto& s=shard_lab_->coordinator_->strain();
    out["on"]=s.ready();out["answers"]=static_cast<std::int64_t>(s.answers());out["nodes"]=static_cast<std::int64_t>(s.nodes());out["worst"]=s.worst();out["fractures"]=static_cast<std::int64_t>(s.fractures().size());
    return out;
}
double CyberNativeCellWorld::object_shard_strain_at(Vector2i at) const {
    return shard_owner() && shard_lab_->coordinator_ ? static_cast<double>(shard_lab_->coordinator_->strain_at(at.x,at.y)) : 0.0;
}

bool CyberNativeCellWorld::object_shard_set_speck_pace(int ticks) {
    if (mechanical_mutation_fenced() || !shard_owner() || ticks<0) return false;
    shard_lab_->coordinator_->set_speck_pace(static_cast<std::uint32_t>(ticks));
    return true;
}
bool CyberNativeCellWorld::object_shard_set_vent(bool enabled) {
    if (mechanical_mutation_fenced() || !shard_owner() || !shard_lab_->coordinator_) return false;
    shard_lab_->coordinator_->set_vent(enabled);
    return shard_lab_->coordinator_->vents()==enabled;
}
bool CyberNativeCellWorld::object_shard_keep_sides(bool enabled) {
    if (mechanical_mutation_fenced() || !shard_owner() || !shard_lab_->coordinator_) return false;
    shard_lab_->coordinator_->set_keep_sides(enabled);
    return shard_lab_->coordinator_->keep_sides()==enabled;
}

bool CyberNativeCellWorld::object_shard_set_crumble_limit(int cells) {
    if (!shard_owner() || cells<0) return false;
    shard_lab_->coordinator_->set_crumble_limit(static_cast<std::uint32_t>(cells));
    return true;
}

Dictionary CyberNativeCellWorld::object_shard_set_contact_arrest(bool enabled, double restitution) {
    Dictionary result;result["accepted"]=false;
    if (!shard_owner()) {result["reason"]="shard_owner_required";return result;}
    // Only at a segment boundary: a prepared, dispatched or constrained
    // segment has no pre-step rewind frontier for a newly enabled arrest.
    if (mechanical_.internal_operation || mechanical_.phase==MechanicalPhase::Prepared ||
        mechanical_.phase==MechanicalPhase::Constraint) {
        result["reason"]="between_segments_required";return result;
    }
    const auto applied=shard_lab_->coordinator_->set_contact_arrest(enabled,restitution);
    result["accepted"]=applied.outcome==cybersand::object_shard::Outcome::Accepted;
    result["reason"]=String(applied.detail ? applied.detail : "contact_arrest_configured");
    auto& c=*shard_lab_->coordinator_;
    result["enabled"]=c.contact_arrest_enabled();result["restitution"]=c.contact_arrest_restitution();
    result["limit"]=static_cast<std::int64_t>(c.contact_arrest_limit());
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_constrain_motion(const Array& poses, const String& policy,
        const Array& owner_ids) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    if (!shard_owner()) return {};
    const auto before=shard_lab_->coordinator_->world_material_revision();
    auto result=shard_lab_->constrain_motion(poses,policy,owner_ids);
    if (shard_lab_->coordinator_->world_material_revision()!=before) ++revision_;
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_accept_workbench_motion(const Array& poses,
    const PackedFloat64Array& states, const PackedFloat64Array& geometry, const Array& bodies,
    std::int64_t session, std::int64_t epoch) {
    Dictionary result;
    if (!shard_owner() || !world_ || world_->has_failed() || shard_lab_->coordinator_->paused()) {
        result["ok"]=false;result["outcome"]="SameWorldMotionHeld";return result;
    }
    // The worker invokes one exclusive command for the actual shared Rapier
    // segment. Install its exact GCR sample before validating the shard pose;
    // no native tick, equipment effect or publication can interleave. Expected
    // pose refusal retains this actual immutable-body occupancy and holds play.
    if (!prepare_workbench_coupling(states,geometry,bodies,session,epoch,false)) {
        result["ok"]=false;result["outcome"]="WorkbenchMotionSampleRefused";return result;
    }
    result=object_shard_accept_motion(poses);
    result["workbench_session"]=session;result["workbench_epoch"]=epoch;
    result["workbench_sample_applied"]=true;
    result["native_instance_id"]=static_cast<std::int64_t>(get_instance_id());
    return result;
}
Dictionary CyberNativeCellWorld::object_shard_erase_shard(const Dictionary& receipt) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    return shard_owner() ? shard_lab_->erase_shard(receipt) : Dictionary{};
}
Dictionary CyberNativeCellWorld::object_shard_ignite_shard(
    std::int64_t id, std::int64_t generation, std::int64_t cell) {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    return shard_owner() ? shard_lab_->ignite_shard(id, generation, cell) : Dictionary{};
}

// Material and shard collision domains join inside the authoritative World.
bool CyberNativeCellWorld::compose_shard_with_workbench_occupancy() {
    if (!shard_owner()) return true;
    auto& gcr=shard_gcr_cells_;
    gcr.clear();
    for (const auto index : raster_indices_) {
        if (index < 0 || index >= extent_.x * extent_.y) return false;
        const auto x = index % extent_.x, y = index / extent_.x;
        const auto id = shard_gcr_mask_[static_cast<std::size_t>(index)];
        if (id == 0) continue;
        if (id >= cybersand::object_shard::Coordinator::kFirstMutableBodyId) return false;
        gcr.push_back({x, y, id});
    }
    std::sort(gcr.begin(), gcr.end(), [](const auto& a, const auto& b) {
        return a.y != b.y ? a.y < b.y : a.x < b.x;
    });
    gcr.erase(std::unique(gcr.begin(), gcr.end(), [](const auto& a, const auto& b) {
        return a.x == b.x && a.y == b.y;
    }), gcr.end());
    if (mechanical_.internal_operation)
        return shard_lab_->coordinator_->stage_immutable_occupancy(gcr).outcome == cybersand::object_shard::Outcome::Accepted;
    return shard_lab_->coordinator_->set_immutable_occupancy(gcr).outcome ==
        cybersand::object_shard::Outcome::Accepted;
}

bool CyberNativeCellWorld::simulation_tick() {
    if (!mechanical_.committing_tick && (mechanical_.bound || mechanical_mutation_fenced() || mechanical_.phase == MechanicalPhase::Ready))
        return false; // A native-issued lease authorizes its own later completion only.
    if (world_ == nullptr || world_->has_failed()) return false;
    mechanical_cargo_import_allowed_ = false;
    const auto start = std::chrono::steady_clock::now();
    bool succeeded = false;
    const auto shard_before=shard_owner() ? shard_lab_->coordinator_->world_material_revision() : 0;
    // OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: a native interval that does
    // not complete publishes no new receipt, so no Rest load may outlive it.
    // A forward continuation re-applies from its own completed receipt.
    struct SleepLoadFailureRelease {
        CyberNativeCellWorld* world; const bool* succeeded;
        ~SleepLoadFailureRelease() {
            if(*succeeded || !world->sleep_load_applied_count_)return;
            ++world->sleep_load_stats_.failure_releases;world->object_shard_m5_release_sleep_load();
        }
    } sleep_load_failure_release{this,&succeeded};
    try {
        if (shard_owner()) {
            const auto admission = shard_lab_->coordinator_->begin_owner_world_tick();
            if (admission.outcome != cybersand::object_shard::Outcome::Accepted) {
                shard_quarantined_ = true;
                record_native_failure("ObjectShard owner tick admission", "physics or ownership barrier");
                return false;
            }
        }
        if (!object_shard_m5_prepare_native_contacts()) return false;
        if (object_shard_m5_ && object_shard_m5_->debris &&
            !object_shard_m5_->debris->begin_interval(mechanical_.segment_count ? mechanical_.segment_count : 1)) {
            // A partially prepared native interval retains claims, material,
            // rational phases and pending reciprocal responses. The mechanical
            // owner enters HOLD; revocation cannot masquerade as contact.
            if(object_shard_m5_->debris->preparation_pending()) {
                mechanical_.material_effects_committed=true;
                auto& boundary=object_shard_m5_->native_boundary;
                boundary.held=true;
                if(!boundary.hold_reason)boundary.hold_reason="native_contact_preparation_pending";
            }
            return false;
        }
        const bool measure_m5_native=object_shard_m5_ && object_shard_m5_->debris;
        std::chrono::steady_clock::time_point m5_native_started{};
        if(measure_m5_native)m5_native_started=std::chrono::steady_clock::now();
        pixelboat_flooding_before_tick();
        last_stats_ = world_->tick();
        const auto m5_native_elapsed=measure_m5_native
            ? static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
                std::chrono::steady_clock::now()-m5_native_started).count()) : 0;
        // Reconcile the lane at the completed World frontier before material
        // service derives static terrain. Live hard-cell claims remain mobile;
        // only genuinely retired/deposited cells return to static terrain.
        if (object_shard_m5_ && object_shard_m5_->debris &&
            !object_shard_m5_->debris->finish_interval(m5_native_elapsed)) {
            record_native_failure("M5 motion completion", "completed native frontier mismatch");
            return false;
        }
        if (shard_owner() && !object_shard_m5_publish_motion_claims()) {
            record_native_failure("M5 motion census", "completed claim identity mismatch");
            return false;
        }
        if (!object_shard_m5_apply_native_contacts()) return false;
        object_shard_m5_apply_sleep_load();
        if (shard_owner()) {
            const auto advanced = shard_lab_->after_owner_tick();
            if (!advanced.get("ok", false)) {
                shard_quarantined_ = true;
                record_native_failure("ObjectShard after owner tick", "exact owner-local service refused");
                return false;
            }
        }
        if (last_stats_.moved_cells != 0U || last_stats_.deferred_events != 0U ||
            (shard_owner() && shard_lab_->coordinator_->world_material_revision()!=shard_before)) ++revision_;
        succeeded = true;
    } catch (const std::exception& error) {
        record_native_failure("simulation_tick", error.what());
        // Do not turn partial cells/results into a new successful publication.
        last_stats_ = {};
        clear_observations();
    } catch (...) {
        record_native_failure("simulation_tick", "unknown native exception");
        last_stats_ = {};
        clear_observations();
    }
    simulation_time_ms_ = std::chrono::duration<double, std::milli>(
                              std::chrono::steady_clock::now() - start)
                              .count();
    return succeeded;
}

void CyberNativeCellWorld::emit_disc(std::int64_t centre_x, std::int64_t centre_y,
                                     std::int64_t radius, std::int64_t material_id,
                                     std::int64_t emission_flags) try {
    if (mechanical_mutation_fenced()) return;
    // Placement carries a uint16 material and an independent cosmetic finish byte.
    if (world_ == nullptr || world_->has_failed() || radius < 0 || radius > 128 ||
        !cybersand::material_finish::valid_value(material_id)) {
        return;
    }
    const auto look = static_cast<std::uint8_t>(material_id >> 16);
    material_id &= 65535;
    // Clip the brush's possible intersection before adding offsets to arbitrary
    // int64 input. Even a centre far outside the canvas must not overflow.
    if (centre_x < -radius || centre_y < -radius ||
        centre_x >= static_cast<std::int64_t>(extent_.x) + radius ||
        centre_y >= static_cast<std::int64_t>(extent_.y) + radius) return;
    const auto material = static_cast<cybersand::Material>(material_id);
    if (world_->wave_flow_enabled() && material == cybersand::Material::Water &&
        (emission_flags & 1) != 0) {
        last_tick_error_ = "Wave Flow does not support coherent Water emission";
        return; // Refuse the complete brush before any cell or revision changes.
    }
    const auto& definition = cybersand::MaterialRules::descriptor(material);
    const auto radius_squared = radius * radius;
    const auto shard_before = shard_owner()
        ? shard_lab_->coordinator_->world_material_revision() : 0;
    bool changed = false;
    bool hard_changed = false;
    for (auto offset_y = -radius; offset_y <= radius; ++offset_y) {
        for (auto offset_x = -radius; offset_x <= radius; ++offset_x) {
            if (offset_x * offset_x + offset_y * offset_y > radius_squared) continue;
            const auto x = centre_x + offset_x;
            const auto y = centre_y + offset_y;
            if (!in_bounds(x, y)) continue;
            const auto before = world_->stored_material(x, y);
            auto state_a = static_cast<std::uint16_t>(definition.initial_state_a);
            auto state_b = definition.initial_state_b;
            if (material == cybersand::Material::Water) {
                state_a = world_->config().water_experiment_policy.maximum();
            }
            if (material == cybersand::Material::Water && (emission_flags & 1) != 0) {
                state_b = world_->config().water_experiment_policy.coherence_ticks();
            }
            const bool written=shard_owner()
                ? shard_lab_->coordinator_->edit(x,y,{material,state_a,state_b,
                    world_->stored_temperature(x,y)}).outcome==cybersand::object_shard::Outcome::Accepted
                : world_->set_cell_state(x, y, material, state_a, state_b);
            const bool dressed = look != 0U && world_->stored_material(x, y) == material &&
                world_->stored_finish(x, y) != look && world_->set_finish(x, y, look);
            if (!written && !dressed) {
                continue;
            }
            changed = true;
            hard_changed = hard_changed ||
                           cybersand::MaterialRules::is_hard_surface(before) !=
                               cybersand::MaterialRules::is_hard_surface(material);
        }
    }
    // The coordinator accepts an unchanged World cell without writing it.
    // A partly protected Erase can therefore contain successful acknowledgements
    // but no mutation at all. Bind the application revision to the actual native
    // mutation witness, including state changes, as the direct shard edit path
    // already does; otherwise NoChanges render packets cannot publish that
    // fictitious revision and a paused material publication waits forever.
    if (shard_owner()) changed = shard_lab_->coordinator_->world_material_revision() != shard_before;
    if (changed) {
        ++revision_;
        if (terramechanics_ready()) terramechanics_->invalidate_history(
            {centre_x-radius,centre_y-radius,radius*2+1,radius*2+1});
    }
    if (hard_changed) ++hard_surface_revision_;
} catch (const std::exception& error) {
    record_native_failure("emit_disc", error.what());
    return;
} catch (...) {
    record_native_failure("emit_disc", "unknown native exception");
    return;
}

void CyberNativeCellWorld::paint_disc(std::int64_t centre_x, std::int64_t centre_y,
                                      std::int64_t radius, std::int64_t material_id,
                                      std::int64_t emission_flags) try {
    emit_disc(centre_x, centre_y, radius, material_id, emission_flags);
} catch (const std::exception& error) {
    record_native_failure("paint_disc", error.what());
    return;
} catch (...) {
    record_native_failure("paint_disc", "unknown native exception");
    return;
}

void CyberNativeCellWorld::prepare_rigid_body_coupling(const PackedFloat32Array& states, bool resolve_overlaps) try {
    if (mechanical_mutation_fenced()) return;
    if (workbench_ || world_ == nullptr || world_->has_failed()) return;
    parse_body_states(states);
    prepare_body_coupling(resolve_overlaps);
} catch (const std::exception& error) {
    record_native_failure("prepare_rigid_body_coupling", error.what());
    return;
} catch (...) {
    record_native_failure("prepare_rigid_body_coupling", "unknown native exception");
    return;
}

void CyberNativeCellWorld::prepare_body_coupling(bool resolve_overlaps) {
    const auto shard_before=shard_owner() ? shard_lab_->coordinator_->world_material_revision() : 0;
    // A paused publication adopts a new sample serial, not a new physical
    // boundary. Reinstalling an identical mask would spuriously set Wave's
    // woken/dry-reset flags and change an exactly restored CYPS checkpoint.
    // This is deliberately NOT a running-step optimization: material edits,
    // pressure/contact observations and wake transfer still use the complete
    // coupling path whenever resolve_overlaps is true.
    const bool unchanged_paused_workbench = !resolve_overlaps && workbench_ && !shard_owner() &&
        std::equal(current_bodies_.begin(), current_bodies_.end(), previous_bodies_.begin(),
            [](const BodyState& next, const BodyState& previous) {
                if (next.valid != previous.valid) return false;
                if (!next.valid) return true;
                // Include subpixel transforms and velocity, not only integer
                // coverage. A physical change must retain the normal wake path.
                return next.id == previous.id && next.center == previous.center &&
                    next.rotation == previous.rotation && next.half_size == previous.half_size &&
                    next.velocity == previous.velocity && next.angular_velocity == previous.angular_velocity &&
                    next.mass == previous.mass && next.inertia == previous.inertia &&
                    next.com == previous.com && next.friction == previous.friction &&
                    next.dt == previous.dt;
            });
    if (unchanged_paused_workbench) {
        // Contact counters are per-publication observations, not CYPS state.
        world_->clear_transient_contact_observations();
        clear_observations();
        spray_tick_ = {};
        spray_budget_used_.fill(0);
        // Private preparation installs the initial mask before adoption; exact
        // checkpoint adoption restores it. Rebuild only this adapter's scratch,
        // including after commit cleared it, without writing World authority.
        raster_indices_.clear();
        for (const auto& body : current_bodies_) if (body.valid)
            rasterize_transform_in(*world_, extent_, &raster_indices_, body.id,
                body.center, body.rotation, body.half_size, nullptr, true);
        previous_bodies_ = current_bodies_;
        coupling_failure_context_ = {};
        return;
    }
    coupling_failure_context_ = {"clear swept mask"};
    if (shard_owner()) {
        for (const auto index:raster_indices_) shard_gcr_mask_[static_cast<std::size_t>(index)]=0;
    } else world_->clear_transient_obstacles();
    clear_observations();
    spray_tick_ = {};
    spray_budget_used_.fill(0);
    raster_indices_.clear();
    // An attached physical subsegment requests no GCR overlap reconciliation
    // and advances no World tick here. Its intermediate sweep has no observer;
    // install the actual final GCR raster once before accepting shard poses.
    // Preserve the ordinary non-M4 coupling path and every real swept solve.
    if (resolve_overlaps || !shard_owner()) {
        for (std::size_t body_id = 1; body_id <= current_body_high_water_; ++body_id) {
            const auto& body = current_bodies_[body_id];
            if (!body.valid) continue;
            const auto& previous = previous_bodies_[body_id];
            coupling_failure_context_ = {"raster swept mask", static_cast<std::uint16_t>(body_id)};
            if (previous.valid) rasterize_body_sweep(body, previous);
            else rasterize_body(body);
        }
        if (!compose_shard_with_workbench_occupancy()) {
            record_native_failure("ObjectShard GCR swept compose", "shared occupancy refused");
            return;
        }
        if (resolve_overlaps) {
            coupling_failure_context_ = {"reconcile overlaps"};
            reconcile_swept_overlaps();
        }
    }

    coupling_failure_context_ = {"clear final mask"};
    if (shard_owner()) {
        for (const auto index:raster_indices_) shard_gcr_mask_[static_cast<std::size_t>(index)]=0;
    } else world_->clear_transient_obstacles();
    raster_indices_.clear();
    for (std::size_t body_id = 1; body_id <= current_body_high_water_; ++body_id) {
        coupling_failure_context_ = {"raster final mask", static_cast<std::uint16_t>(body_id)};
        if (current_bodies_[body_id].valid) rasterize_body(current_bodies_[body_id]);
    }
    if (!compose_shard_with_workbench_occupancy()) {
        record_native_failure("ObjectShard GCR final compose", "shared occupancy refused");
        return;
    }
    if (resolve_overlaps) {
        coupling_failure_context_ = {"boundary pressure"};
        accumulate_boundary_pressure();
        coupling_failure_context_ = {"contact sampling"};
        if (workbench_) {
            accumulate_workbench_contacts();
            coupling_failure_context_ = {"Water surface momentum transfer"};
            impart_workbench_water_wake();
        }
        else accumulate_granular_bearing();
    }
    retain_previous_body_states();
    if (shard_owner() && shard_lab_->coordinator_->world_material_revision()!=shard_before) ++revision_;
    coupling_failure_context_ = {};
}


void CyberNativeCellWorld::clear_observations() {
    // Clear departed IDs as well as the newly admitted interval. Entries above
    // both bounds have never been written since construction or the last reset.
    const auto count = std::max(observation_high_water_, current_body_high_water_) + 1;
    std::fill_n(observations_.begin(), count, BodyObservation{});
    if (body_diagnostics_) std::fill_n(body_diagnostics_->begin(), count, BodyDiagnostic{});
    observation_high_water_ = current_body_high_water_;
}

void CyberNativeCellWorld::reset_body_states() noexcept {
    current_bodies_.fill({});
    previous_bodies_.fill({});
    current_body_high_water_ = previous_body_high_water_ = 0;
    // Keep observation_high_water_ until clear_observations retires old values.
}

void CyberNativeCellWorld::replace_body_states(const BodyStates& states,
                                               std::size_t high_water_bound) noexcept {
    auto high_water = std::min(high_water_bound, states.size() - 1);
    while (high_water > 0 && !states[high_water].valid) --high_water;
    const auto count = std::max(current_body_high_water_, high_water) + 1;
    std::copy_n(states.begin(), count, current_bodies_.begin());
    current_body_high_water_ = high_water;
}

void CyberNativeCellWorld::retain_previous_body_states() noexcept {
    const auto count = std::max(previous_body_high_water_, current_body_high_water_) + 1;
    std::copy_n(current_bodies_.begin(), count, previous_bodies_.begin());
    previous_body_high_water_ = current_body_high_water_;
}

void CyberNativeCellWorld::parse_body_states(const PackedFloat32Array& states) {
    current_body_high_water_ = parse_body_state_values(
        current_bodies_, states, false, current_body_high_water_);
}

std::size_t CyberNativeCellWorld::parse_body_state_values(
    BodyStates& bodies, const PackedFloat32Array& states, bool strict, std::size_t clear_high_water) {
    std::fill_n(bodies.begin(), std::min(clear_high_water, bodies.size() - 1) + 1, BodyState{});
    std::size_t high_water = 0;
    if (strict && (states.size() % kInputStride != 0 ||
        states.size() / kInputStride > cybersand::World::kMaximumTransientBodies))
        throw std::invalid_argument("Initial body input exceeds its fixed record bound");
    const auto count = std::min<std::int64_t>(
        cybersand::World::kMaximumTransientBodies, states.size() / kInputStride);
    for (std::int64_t body_index = 0; body_index < count; ++body_index) {
        const auto offset = body_index * kInputStride;
        bool finite_record = true;
        for (std::int32_t field = 0; field < kInputStride; ++field) {
            finite_record = finite_record && std::isfinite(states[offset + field]);
        }
        if (!finite_record) {
            if (strict) throw std::invalid_argument("Initial body input contains a nonfinite value");
            continue;
        }
        const double input_id = states[offset + kInputBodyId];
        const double serial = states[offset + kInputSampleSerial];
        if (input_id < 1.0 || input_id > cybersand::World::kMaximumTransientBodies ||
            std::trunc(input_id) != input_id || serial < 0.0 ||
            serial > kMaximumBodySampleSerial || std::trunc(serial) != serial ||
            states[offset + kInputSizeX] <= 0.0F ||
            states[offset + kInputSizeY] <= 0.0F ||
            states[offset + kInputMass] <= 0.0F) {
            if (strict) throw std::invalid_argument("Initial body input has invalid identity, size, mass or serial");
            continue;
        }
        const auto id_value = static_cast<std::int64_t>(input_id);
        auto& body = bodies[static_cast<std::size_t>(id_value)];
        if (body.valid) {
            if (strict) throw std::invalid_argument("Initial body input duplicates a body identity");
            continue;
        }
        body.id = static_cast<std::uint16_t>(id_value);
        body.center = {states[offset + kInputCenterX], states[offset + kInputCenterY]};
        body.rotation = states[offset + kInputRotation];
        body.half_size = {
            std::max(0.5, static_cast<double>(states[offset + kInputSizeX]) * 0.5),
            std::max(0.5, static_cast<double>(states[offset + kInputSizeY]) * 0.5),
        };
        body.velocity = {states[offset + kInputVelocityX], states[offset + kInputVelocityY]};
        body.angular_velocity = states[offset + kInputAngularVelocity];
        body.mass = std::max(0.001, static_cast<double>(states[offset + kInputMass]));
        body.sample_serial = static_cast<std::int32_t>(serial);
        body.valid = true;
        high_water = std::max(high_water, static_cast<std::size_t>(id_value));
    }
    return high_water;
}

void CyberNativeCellWorld::rasterize_body(const BodyState& body) {
    rasterize_transform(body.id, body.center, body.rotation, body.half_size);
}

void CyberNativeCellWorld::rasterize_body_sweep(const BodyState& body,
                                                const BodyState& previous) {
    const auto travel = static_cast<double>(body.center.distance_to(previous.center));
    const bool material_geometry = workbench_ &&
        workbench_->sample.owners[workbench_->sample.owner_of[body.id]].material_geometry;
    if (material_geometry) {
        // Material-aircraft samples are admitted under a finite corner-travel
        // bound. Preserve half-cell spacing instead of dropping a fast sweep
        // to its endpoint; this is separate from Rapier hard-body CCD.
        const double rotation_delta=std::remainder(body.rotation-previous.rotation,2.0*std::numbers::pi);
        const double corner_travel=travel+std::abs(rotation_delta)*
            std::max(body.half_size.length(),previous.half_size.length());
        if (corner_travel>kWorkbenchMaterialSweepExtent)
            throw std::invalid_argument("Material aircraft sweep exceeds the admitted 128-cell extent");
        if (corner_travel==0.0) { rasterize_body(body); return; }
        const auto steps=std::max(1,static_cast<int>(std::ceil(corner_travel/kWorkbenchMaterialSweepSpacing)));
        for (int step=0;step<=steps;++step) {
            const double weight=double(step)/steps;
            rasterize_transform(body.id,previous.center.lerp(body.center,weight),
                previous.rotation+rotation_delta*weight,body.half_size);
        }
        return;
    }
    if (travel > kMaximumBodySweepDistance) {
        rasterize_body(body);
        return;
    }
    const auto rotation_delta = std::remainder(
        body.rotation - previous.rotation, 2.0 * std::numbers::pi);
    const auto rotational_travel = std::abs(rotation_delta) *
        std::max(body.half_size.length(), previous.half_size.length());
    const auto sweep_extent = std::max(travel, rotational_travel);
    if (sweep_extent <= kBodySweepSampleSpacing) {
        rasterize_body(body);
        return;
    }
    const auto steps = static_cast<std::int32_t>(std::clamp(
        std::ceil(sweep_extent / kBodySweepSampleSpacing),
        1.0, static_cast<double>(kMaximumBodySweepSteps)));
    for (std::int32_t step = 0; step <= steps; ++step) {
        const auto weight = static_cast<double>(step) / steps;
        rasterize_transform(
            body.id,
            previous.center.lerp(body.center, weight),
            previous.rotation + rotation_delta * weight,
            previous.half_size.lerp(body.half_size, weight));
    }
}

void CyberNativeCellWorld::rasterize_transform(std::uint16_t body_id, Vector2 center,
                                               double rotation, Vector2 half_size) {
    rasterize_transform_in(*world_, extent_, &raster_indices_, body_id, center, rotation, half_size,
        shard_owner() ? &shard_gcr_mask_ : nullptr);
}

void CyberNativeCellWorld::rasterize_transform_in(cybersand::World& world, Vector2i canvas,
    std::vector<std::int32_t>* indices, std::uint16_t body_id, Vector2 center,
    double rotation, Vector2 half_size, std::vector<std::uint16_t>* staging_mask, bool read_only) {
    const auto cosine = std::cos(rotation);
    const auto sine = std::sin(rotation);
    const Vector2 extent{
        std::abs(cosine) * half_size.x + std::abs(sine) * half_size.y,
        std::abs(sine) * half_size.x + std::abs(cosine) * half_size.y,
    };
    // Clamp in floating point before conversion: an escaped body may be far
    // outside the cell world, but must not overflow an integer raster bound.
    const auto first_x = static_cast<std::int32_t>(std::clamp(
        std::floor(static_cast<double>(center.x) - extent.x), 0.0, double(canvas.x - 1)));
    const auto last_x = static_cast<std::int32_t>(std::clamp(
        std::ceil(static_cast<double>(center.x) + extent.x) - 1.0, 0.0, double(canvas.x - 1)));
    const auto first_y = static_cast<std::int32_t>(std::clamp(
        std::floor(static_cast<double>(center.y) - extent.y), 0.0, double(canvas.y - 1)));
    const auto last_y = static_cast<std::int32_t>(std::clamp(
        std::ceil(static_cast<double>(center.y) + extent.y) - 1.0, 0.0, double(canvas.y - 1)));
    for (auto y = first_y; y <= last_y; ++y) {
        for (auto x = first_x; x <= last_x; ++x) {
            const Vector2 delta{static_cast<double>(x) + 0.5 - center.x,
                                static_cast<double>(y) + 0.5 - center.y};
            const Vector2 local{cosine * delta.x + sine * delta.y,
                                -sine * delta.x + cosine * delta.y};
            if (std::abs(local.x) > half_size.x || std::abs(local.y) > half_size.y) continue;
            if (staging_mask) {
                auto& target=(*staging_mask)[static_cast<std::size_t>(y)*canvas.x+x];
                if (!target) {target=body_id;if (indices) indices->push_back(y*canvas.x+x);}
                else target=std::min(target,body_id);
            } else if (read_only) {
                // The first rasterized body owns overlapping cells. Reading the
                // retained ID keeps each index unique without changing that law.
                if (indices && world.transient_obstacle_at(x, y) == body_id)
                    indices->push_back(y * canvas.x + x);
            } else if (world.set_transient_obstacle(x, y, body_id)) {
                if (indices) indices->push_back(y * canvas.x + x);
            }
        }
    }
}

void CyberNativeCellWorld::reconcile_swept_overlaps() {
    for (const auto cell_index : raster_indices_) {
        const auto x = cell_index % extent_.x;
        const auto y = cell_index / extent_.x;
        const auto body_id = world_->transient_obstacle_at(x, y);
        if (body_id != 0U && world_->stored_material(x, y) != cybersand::Material::Empty) {
            reconcile_overlap(cell_index, body_id);
        }
    }
}

void CyberNativeCellWorld::reconcile_overlap(std::int32_t cell_index,
                                             std::uint16_t body_id) {
    if (body_id == 0U || body_id >= current_bodies_.size()) return;
    const auto& body = current_bodies_[body_id];
    if (!body.valid) return;
    const auto x = cell_index % extent_.x;
    const auto y = cell_index / extent_.x;
    const auto material = world_->stored_material(x, y);
    auto& observation = observations_[body_id];
    const bool maritime_water = workbench_ && material == cybersand::Material::Water &&
        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.enabled &&
        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.model_version == 2;
    ++observation.contacts;

    double penetration = 0.5;
    Vector2 outward{};
    if (cell_inside_body(body, x, y)) {
        outward = overlap_normal(body, x, y, penetration);
    } else {
        const auto travel = body.center - previous_bodies_[body_id].center;
        outward = normalized_or_zero(travel);
        if (outward.length_squared() <= 0.000001) {
            outward = overlap_normal(body, x, y, penetration);
        }
    }

    if (cybersand::MaterialRules::is_hard_surface(material)) {
        // Rapier owns hard contacts through the separately generated static
        // collider. A second delayed correction here is the bounce/tunnelling bug.
        return;
    }
    if (!cybersand::MaterialRules::descriptor(material).movable) {
        ++observation.unresolved;
        return;
    }

    if (workbench_) authored_entry_normal(body_id, x, y, outward, penetration);
    const auto target = find_ejection_target(x, y, body_id, outward, penetration);
    coupling_failure_context_ = {"ballistic launch", body_id, x, y, target.x, target.y};
    // Measured before the cell can leave as a parcel.
    const auto push = water_push_scale(material, x, y);
    if (material == cybersand::Material::Water && try_water_spray(body, body_id, x, y, outward, target)) {
        // Actual launch recoil is booked inside try_water_spray. This extra
        // fixed cell-count reaction belongs to the legacy approximation.
        ++observation.displaced;
        const auto impulse = -outward * displacement_gain_ * density_scale(material) * push;
        if (body_diagnostics_) (*body_diagnostics_)[body_id].displacement += impulse;
        if (maritime_water) observation.water_overlap_excluded += impulse;
        else record_impulse_at(body_id, impulse,
            {static_cast<real_t>(x + 0.5), static_cast<real_t>(y + 0.5)});
        ++revision_;
        return;
    }
    coupling_failure_context_ = {"cell relocation", body_id, x, y, target.x, target.y};
    if (target.x < 0 || !world_->relocate_stored_cell(x, y, target.x, target.y)) {
        ++observation.unresolved;
        const auto impulse = -outward * displacement_gain_ * push;
        if (body_diagnostics_) (*body_diagnostics_)[body_id].displacement += impulse;
        if (!workbench_ || !cybersand::MaterialRules::supports_granular_load(material)) {
            if (maritime_water) observation.water_overlap_excluded += impulse;
            else record_impulse_at(body_id, impulse,
                {static_cast<real_t>(x + 0.5), static_cast<real_t>(y + 0.5)});
        }
        return;
    }
    ++observation.displaced;
    const auto impulse = -outward * displacement_gain_ * density_scale(material) * push;
    if (body_diagnostics_) (*body_diagnostics_)[body_id].displacement += impulse;
    if (!workbench_ || !cybersand::MaterialRules::supports_granular_load(material)) {
        if (maritime_water) observation.water_overlap_excluded += impulse;
        else record_impulse_at(body_id, impulse,
            {static_cast<real_t>(x + 0.5), static_cast<real_t>(y + 0.5)});
    }
    ++revision_;
}

bool CyberNativeCellWorld::cell_inside_body(const BodyState& body,
                                            std::int32_t x, std::int32_t y) const {
    const auto cosine = std::cos(body.rotation);
    const auto sine = std::sin(body.rotation);
    const Vector2 delta{static_cast<double>(x) + 0.5 - body.center.x,
                        static_cast<double>(y) + 0.5 - body.center.y};
    const Vector2 local{cosine * delta.x + sine * delta.y,
                        -sine * delta.x + cosine * delta.y};
    return std::abs(local.x) <= body.half_size.x &&
           std::abs(local.y) <= body.half_size.y;
}

Vector2 CyberNativeCellWorld::overlap_normal(const BodyState& body,
                                             std::int32_t x, std::int32_t y,
                                             double& penetration) const {
    const auto cosine = std::cos(body.rotation);
    const auto sine = std::sin(body.rotation);
    const Vector2 delta{static_cast<double>(x) + 0.5 - body.center.x,
                        static_cast<double>(y) + 0.5 - body.center.y};
    const Vector2 local{cosine * delta.x + sine * delta.y,
                        -sine * delta.x + cosine * delta.y};
    const auto x_penetration = body.half_size.x - std::abs(local.x) + 0.5;
    const auto y_penetration = body.half_size.y - std::abs(local.y) + 0.5;
    Vector2 local_normal{};
    if (x_penetration < y_penetration) {
        local_normal = {local.x >= 0.0 ? 1.0 : -1.0, 0.0};
        penetration = std::max(0.5, x_penetration);
    } else {
        local_normal = {0.0, local.y >= 0.0 ? 1.0 : -1.0};
        penetration = std::max(0.5, y_penetration);
    }
    return {cosine * local_normal.x - sine * local_normal.y,
            sine * local_normal.x + cosine * local_normal.y};
}

Vector2i CyberNativeCellWorld::find_ejection_target(std::int32_t source_x,
                                                    std::int32_t source_y,
                                                    std::uint16_t source_body_id,
                                                    Vector2 outward_normal,
                                                    double penetration) const {
    const Vector2 tangent{-outward_normal.y, outward_normal.x};
    const Vector2 source_center{static_cast<double>(source_x) + 0.5,
                                static_cast<double>(source_y) + 0.5};
    const auto first_distance = std::max(1, static_cast<std::int32_t>(std::ceil(penetration)));
    for (auto distance = first_distance;
         distance <= first_distance + kMaximumEjectionDistance; ++distance) {
        for (std::int32_t probe = 0; probe < 9; ++probe) {
            const auto tangent_offset = symmetric_probe_offset(probe);
            const auto candidate = source_center + outward_normal * distance +
                                   tangent * tangent_offset;
            const auto x = static_cast<std::int32_t>(std::floor(candidate.x));
            const auto y = static_cast<std::int32_t>(std::floor(candidate.y));
            if (!in_bounds(x, y) || world_->transient_obstacle_at(x, y) != 0U ||
                world_->stored_material(x, y) != cybersand::Material::Empty) {
                continue;
            }
            if (!ejection_path_reachable(source_x, source_y, x, y,
                                         source_body_id)) continue;
            return {x, y};
        }
    }
    return {-1, -1};
}

bool CyberNativeCellWorld::ejection_path_reachable(std::int32_t source_x,
                                                    std::int32_t source_y,
                                                    std::int32_t target_x,
                                                    std::int32_t target_y,
                                                    std::uint16_t source_body_id) const {
    const auto delta_x = target_x - source_x;
    const auto delta_y = target_y - source_y;
    const auto samples = std::max(std::abs(delta_x), std::abs(delta_y)) * 2;
    for (std::int32_t sample = 1; sample < samples; ++sample) {
        const auto x = source_x + static_cast<std::int32_t>(
            std::floor(static_cast<double>(delta_x * sample) / samples + 0.5));
        const auto y = source_y + static_cast<std::int32_t>(
            std::floor(static_cast<double>(delta_y * sample) / samples + 0.5));
        if (!in_bounds(x, y)) return false;
        const auto obstacle = world_->transient_obstacle_at(x, y);
        if ((obstacle != 0U && obstacle != source_body_id) ||
            cybersand::MaterialRules::is_hard_surface(world_->stored_material(x, y))) {
            return false;
        }
    }
    return true;
}

void CyberNativeCellWorld::accumulate_boundary_pressure() {
    static constexpr std::array<Vector2i, 4> directions{{
        {0, -1}, {1, 0}, {0, 1}, {-1, 0},
    }};
    for (const auto cell_index : raster_indices_) {
        const auto x = cell_index % extent_.x;
        const auto y = cell_index / extent_.x;
        const auto body_id = world_->transient_obstacle_at(x, y);
        if (body_id == 0U || body_id >= observations_.size()) continue;
        for (const auto direction : directions) {
            const auto target_x = x + direction.x;
            const auto target_y = y + direction.y;
            if (!in_bounds(target_x, target_y) ||
                world_->transient_obstacle_at(target_x, target_y) != 0U) {
                continue;
            }
            const auto material = world_->stored_material(target_x, target_y);
            if (material == cybersand::Material::Wall ||
                !cybersand::MaterialRules::descriptor(material).movable) {
                continue;
            }
            ++observations_[body_id].contacts;
            if (workbench_ && cybersand::MaterialRules::supports_granular_load(material)) continue;
            // Hydro owners receive displaced-volume buoyancy and wet-surface drag
            // from the same native Water; do not add the old boundary approximation.
            if (workbench_ && material == cybersand::Material::Water &&
                workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.enabled) continue;
            const Vector2 normal{-static_cast<double>(direction.x),
                                 -static_cast<double>(direction.y)};
            const auto impulse = normal * boundary_gain_ * density_scale(material, 0.01) *
                water_push_scale(material, target_x, target_y);
            if (body_diagnostics_) {
                auto& diagnostic = (*body_diagnostics_)[body_id];
                diagnostic.boundary += impulse;
                const auto face = direction.y < 0 ? 0U : direction.x > 0 ? 1U : direction.y > 0 ? 2U : 3U;
                ++diagnostic.faces[face * cybersand::kMaterialDefinitions.size() +
                                   static_cast<std::size_t>(material)];
            }
            // Reaction acts at the shared material/body cell face. Points are
            // absolute native-cell coordinates, not a rotated local offset.
            record_impulse_at(body_id, impulse,
                {static_cast<real_t>(x + 0.5 + 0.5 * direction.x),
                 static_cast<real_t>(y + 0.5 + 0.5 * direction.y)});
        }
    }
}

void CyberNativeCellWorld::accumulate_granular_bearing() {
    std::array<std::uint16_t, cybersand::World::kMaximumTransientBodies + 1U>
        support_samples{};
    for (const auto cell_index : raster_indices_) {
        const auto x = cell_index % extent_.x;
        const auto y = cell_index / extent_.x;
        const auto body_id = world_->transient_obstacle_at(x, y);
        if (body_id == 0U || body_id >= current_bodies_.size() ||
            !in_bounds(x, y + 1) || world_->transient_obstacle_at(x, y + 1) != 0U) {
            continue;
        }
        if (world_->granular_support_at(x, y + 1, false, false)) {
            ++support_samples[body_id];
        }
    }

    for (std::size_t body_id = 1; body_id <= current_body_high_water_; ++body_id) {
        const auto samples = support_samples[body_id];
        const auto& body = current_bodies_[body_id];
        if (!body.valid || samples == 0U || body.velocity.y <= 0.0) continue;

        const auto gravity = kGravityImpulsePerMassTick * body.mass;
        const auto arrest = body.velocity.y * body.mass;
        const auto yielding = gravity + std::max(
            0.0, body.velocity.y - kGravityImpulsePerMassTick) *
            body.mass * kGranularYieldVelocityResponse;
        const auto capacity = std::min(
            kMaximumGranularBearingImpulse,
            static_cast<double>(samples) * kGranularImpulseCapacityPerSample);
        const auto magnitude = std::min({arrest, yielding, capacity});
        if (magnitude <= 0.0) continue;

        auto& observation = observations_[body_id];
        observation.bearing = {0.0, -magnitude};
        observation.contacts += samples;
        const auto& previous = previous_bodies_[body_id];
        if (previous.valid && body.velocity.y <= kGranularSettleVelocity) {
            const auto downward_travel = std::max(
                0.0, static_cast<double>(body.center.y - previous.center.y));
            observation.correction.y = -std::min(
                kMaximumGranularBearingCorrection,
                downward_travel * kGranularBearingCorrectionFraction);
        }
        if (body_diagnostics_) {
            auto& diagnostic = (*body_diagnostics_)[body_id];
            diagnostic.bearing = observation.bearing;
            diagnostic.support_samples = samples;
        }
    }
}

void CyberNativeCellWorld::record_impulse_at(std::uint16_t body_id, Vector2 impulse,
                                            Vector2 world_point) {
    if (body_id == 0U || body_id >= observations_.size()) return;
    auto& observation = observations_[body_id];
    // Legacy rectangular-demo wire values remain linear-only. The authored
    // Workbench response carries the full supported displacement/pressure
    // wrench about the sampled coherent COM. No material state is changed.
    double moment = observation.impulse_moment;
    if (workbench_) {
        const auto lever = world_point - current_bodies_[body_id].center;
        moment += static_cast<double>(lever.x) * impulse.y -
                  static_cast<double>(lever.y) * impulse.x;
    }
    if (workbench_ && workbench_->sample.owners[workbench_->sample.owner_of[body_id]].count > 1) {
        observation.impulse += impulse; // cap once across this owner's hull.
        observation.impulse_moment = moment;
        return;
    }
    auto combined = observation.impulse + impulse;
    if (combined.length() > impulse_cap_) {
        if (body_diagnostics_) ++(*body_diagnostics_)[body_id].intermediate_caps;
        // The existing intermediate cap scales the entire accumulated wrench,
        // never its linear part alone. Final coherent-body limits apply below.
        moment *= impulse_cap_ / combined.length();
        combined = combined.normalized() * impulse_cap_;
    }
    observation.impulse = combined;
    observation.impulse_moment = moment;
}

PackedFloat32Array CyberNativeCellWorld::rigid_body_results() const try {
    if (workbench_) return {};
    PackedFloat32Array results;
    if (world_ == nullptr || world_->has_failed()) return results;
    for (std::size_t body_id = 1; body_id <= current_body_high_water_; ++body_id) {
        const auto& body = current_bodies_[body_id];
        if (!body.valid) continue;
        auto observation = observations_[body_id];
        const auto contact_x = world_->transient_contact_impulse_x(
            static_cast<std::uint16_t>(body_id));
        const auto contact_y = world_->transient_contact_impulse_y(
            static_cast<std::uint16_t>(body_id));
        observation.contacts += world_->transient_contact_count(
            static_cast<std::uint16_t>(body_id));
        observation.impulse += Vector2{
            static_cast<double>(contact_x) / 1000.0 * contact_gain_,
            static_cast<double>(contact_y) / 1000.0 * contact_gain_,
        };
        observation.impulse += spray_droplet_impulse(static_cast<std::uint16_t>(body_id));
        if (observation.impulse.length() > impulse_cap_) {
            observation.impulse = observation.impulse.normalized() *
                                  impulse_cap_;
        }
        if (observation.bearing.y < 0.0) {
            observation.impulse += observation.bearing;
            // Boundary/contact response and bearing share the cellular owner.
            // Do not stack upward terms beyond the local load/yield target.
            observation.impulse.y = std::max(observation.impulse.y,
                                             observation.bearing.y);
        }
        results.append(static_cast<float>(body_id));
        results.append(static_cast<float>(observation.impulse.x));
        results.append(static_cast<float>(observation.impulse.y));
        results.append(static_cast<float>(observation.correction.x));
        results.append(static_cast<float>(observation.correction.y));
        results.append(static_cast<float>(observation.contacts));
        results.append(static_cast<float>(observation.displaced));
        results.append(static_cast<float>(observation.unresolved));
        results.append(static_cast<float>(body.sample_serial));
    }
    return results;
} catch (const std::exception& error) {
    record_native_failure("rigid_body_results", error.what());
    return {};
} catch (...) {
    record_native_failure("rigid_body_results", "unknown native exception");
    return {};
}

std::int64_t CyberNativeCellWorld::material_at(std::int64_t x, std::int64_t y) const {
    // ADR-010: a quarantined World stays diagnosable through raw reads. The
    // native read is noexcept on a failed World; collision queries fail closed.
    if (world_ == nullptr || !in_bounds(x, y)) {
        return static_cast<std::int64_t>(cybersand::Material::Wall);
    }
    return static_cast<std::int64_t>(world_->get(x, y));
}

std::int64_t CyberNativeCellWorld::stored_material_at(std::int64_t x, std::int64_t y) const {
    // ADR-010: a quarantined World stays diagnosable through raw reads. The
    // native read is noexcept on a failed World; collision queries fail closed.
    if (world_ == nullptr || !in_bounds(x, y)) {
        return static_cast<std::int64_t>(cybersand::Material::Wall);
    }
    return static_cast<std::int64_t>(world_->stored_material(x, y));
}

std::int64_t CyberNativeCellWorld::stored_paint_value_at(std::int64_t x, std::int64_t y) const {
    if (world_ == nullptr || !in_bounds(x, y)) return static_cast<std::int64_t>(cybersand::Material::Wall);
    const auto id = world_->stored_material(x, y);
    return static_cast<std::int64_t>(id) | (static_cast<std::int64_t>(world_->stored_finish(x, y)) << 16);
}

std::int64_t CyberNativeCellWorld::get_finish_revision() const {
    return world_ == nullptr ? 0 : static_cast<std::int64_t>(world_->finish_revision());
}

PackedByteArray CyberNativeCellWorld::copy_finish_plane() const {
    PackedByteArray out;
    if (world_ == nullptr || world_->has_failed()) return out;
    out.resize(static_cast<std::int64_t>(extent_.x) * extent_.y);
    world_->copy_finishes({0, 0, extent_.x, extent_.y},
        {out.ptrw(), static_cast<std::size_t>(out.size())});
    return out;
}

void CyberNativeCellWorld::count_physics(bool on) {
    if (world_ != nullptr && !structures_in_flight_) world_->count_physics(on);
}

// copy_finish_plane for the one reader that asks again and again. What it was given
// stays as it was: writing here makes a copy while somebody still holds the last one.
PackedByteArray CyberNativeCellWorld::refresh_finish_plane() {
    if (world_ == nullptr || world_->has_failed()) return {};
    const auto cells = static_cast<std::int64_t>(extent_.x) * extent_.y;
    const cybersand::RectI64 whole{0, 0, extent_.x, extent_.y};
    if (finish_plane_.size() != cells || !world_->refresh_finishes(whole,
            {finish_plane_.ptrw(), static_cast<std::size_t>(cells)}, false)) {
        finish_plane_.resize(cells);
        finish_plane_.fill(0);
        (void)world_->refresh_finishes(whole, {finish_plane_.ptrw(), static_cast<std::size_t>(cells)}, true);
    }
    return finish_plane_;
}

Dictionary CyberNativeCellWorld::capture_stored_material_slice(Rect2i region,
    std::int64_t first, std::int64_t maximum_cells, const Array& protected_regions,
    const PackedInt32Array& source_allowed) const try {
    Dictionary result;
    result["checked"] = 0;
    result["materials"] = PackedInt32Array();
    result["error"] = String();
    const auto refuse = [&](const char* reason) {
        result["error"] = String(reason);
        return result;
    };
    if (has_failed()) return refuse("The native simulation failed.");
    // Widen before arithmetic: callers can supply any Rect2i and int64 value.
    // Retain the PAINT operation, slice and policy bounds at this API too.
    const auto width = static_cast<std::int64_t>(region.size.x);
    const auto height = static_cast<std::int64_t>(region.size.y);
    if (width <= 0 || height <= 0 || width > 2048 || height > 2048 ||
        width * height > 262144 || first < 0 || first >= width * height ||
        maximum_cells <= 0 || maximum_cells > 4096 ||
        protected_regions.size() > 64 || source_allowed.size() > static_cast<std::int64_t>(cybersand::kMaterialCapacity))
        return refuse("Invalid bounded native capture slice.");
    if (region.position.x < 0 || region.position.y < 0 ||
        static_cast<std::int64_t>(region.position.x) + width > extent_.x ||
        static_cast<std::int64_t>(region.position.y) + height > extent_.y)
        return refuse("Capture crosses the native canvas boundary.");
    std::array<Rect2i, 64> guards;
    for (std::int64_t i = 0; i < protected_regions.size(); ++i) {
        const Variant value = protected_regions[i];
        if (value.get_type() != Variant::RECT2I)
            return refuse("Invalid protection rectangle.");
        guards[static_cast<std::size_t>(i)] = value;
        const auto& guard = guards[static_cast<std::size_t>(i)];
        if (guard.size.x < 0 || guard.size.y < 0)
            return refuse("Invalid protection rectangle.");
    }
    std::array<bool, cybersand::kMaterialCapacity> allowed{};
    for (const auto material : source_allowed)
        if (material >= 0 && static_cast<std::size_t>(material) < allowed.size()) allowed[static_cast<std::size_t>(material)] = true;
    const auto count = std::min(maximum_cells, width * height - first);
    PackedInt32Array materials;
    materials.resize(count);
    auto* destination = materials.ptrw();
    for (std::int64_t i = 0; i < count; ++i) {
        const auto index = first + i;
        const auto x = static_cast<std::int64_t>(region.position.x) + index % width;
        const auto y = static_cast<std::int64_t>(region.position.y) + index / width;
        // Match scalar row order and refusal precedence: source rectangle,
        // transient body, then stored-material policy. A partial private copy
        // never becomes a returned capture or a successful receipt.
        for (std::int64_t g = 0; g < protected_regions.size(); ++g) {
            const auto& guard = guards[static_cast<std::size_t>(g)];
            if (x >= guard.position.x && y >= guard.position.y &&
                x < static_cast<std::int64_t>(guard.position.x) + guard.size.x &&
                y < static_cast<std::int64_t>(guard.position.y) + guard.size.y) {
                result["checked"] = i;
                return refuse("Operation intersects protected source cells.");
            }
        }
        if (world_->transient_obstacle_at(x, y) != 0) {
            result["checked"] = i;
            return refuse("Move or remove the body before editing or copying its covered cells.");
        }
        const auto before = static_cast<std::uint16_t>(world_->stored_material(x, y));
        if (!source_allowed.is_empty() && (before >= allowed.size() || !allowed[before])) {
            result["checked"] = i;
            return refuse("Source material is protected by this caller's policy.");
        }
        destination[i] = before | (static_cast<std::int32_t>(world_->stored_finish(x, y)) << 16);
    }
    result["checked"] = count;
    result["materials"] = materials;
    return result;
} catch (const std::exception& error) {
    record_native_failure("capture_stored_material_slice", error.what());
    Dictionary result;
    result["checked"] = 0;
    result["materials"] = PackedInt32Array();
    result["error"] = String("The native simulation failed.");
    return result;
} catch (...) {
    record_native_failure("capture_stored_material_slice", "unknown native exception");
    Dictionary result;
    result["checked"] = 0;
    result["materials"] = PackedInt32Array();
    result["error"] = String("The native simulation failed.");
    return result;
}

Dictionary CyberNativeCellWorld::inspect_material_census(std::int64_t maximum_cells) const {
    Dictionary result;
    result["ok"] = false;
    result["schema"] = "resident-material-census-v1";
    if (!world_ || has_failed() || maximum_cells < 1 || maximum_cells > 4'194'304 ||
        (shard_lab_.is_valid() && !shard_owner())) {
        result["outcome"] = "MaterialCensusOwnerOrCapacityRefused";
        return result;
    }
    try {
        const auto census = world_->material_census({0,0,extent_.x,extent_.y},
            static_cast<std::size_t>(maximum_cells));
        result["ok"] = census.complete;
        result["outcome"] = census.complete ? "CompleteResidentMaterialCensus" : "MaterialCensusCapacity";
        result["tick"] = static_cast<std::int64_t>(world_->completed_tick_index());
        result["maximum_cells"] = maximum_cells;
        result["resident_chunks"] = static_cast<std::int64_t>(census.resident_chunks);
        result["scanned_cells"] = static_cast<std::int64_t>(census.scanned_cells);
        PackedInt64Array total, outside;
        if (census.complete) {
            for (const auto value : census.material_cells) total.push_back(static_cast<std::int64_t>(value));
            for (const auto value : census.outside_region_cells) outside.push_back(static_cast<std::int64_t>(value));
        }
        result["material_counts"] = total;
        result["outside_viewport_counts"] = outside;
    } catch (const std::exception& error) {
        result["outcome"] = String::utf8(error.what());
    }
    return result;
}

std::int64_t CyberNativeCellWorld::rigid_body_id_at(std::int64_t x, std::int64_t y) const {
    if (has_failed() || !in_bounds(x, y)) return 0;
    return world_->transient_obstacle_at(x, y);
}

// Keep the mutation primitive identical to the reference executor: emit_disc
// radius zero, flags zero, and immediate stored-material confirmation. No raw
// writes, changed emission semantics, relaxed guards or cross-slice authority.
Dictionary CyberNativeCellWorld::paint_authoring_slice_v1(const Dictionary& request) {
    constexpr std::int64_t kSliceLimit = 4096;
    Dictionary result;
    PackedInt32Array values;
    std::int64_t processed = 0;
    std::int64_t last_key = -1;
    auto finish = [&](const char* termination, const char* reason) {
        result["termination"] = String(termination);
        result["reason"] = String(reason);
        result["processed"] = processed;
        result["last_key"] = last_key;
        result["revision"] = get_revision();
        // The bounded buffer is sized before mutation. Only processed entries
        // are authoritative; the owner copies exactly that prefix.
        result["values"] = values;
        return result;
    };
    for (const char* field : {"mode", "length", "offset", "last_key", "revision", "tick"}) {
        if (request.get(field, Variant()).get_type() != Variant::INT)
            return finish("refused", "Malformed native authoring slice.");
    }
    for (const char* field : {"paint_allowed", "erase_allowed"}) {
        if (request.get(field, Variant()).get_type() != Variant::BOOL)
            return finish("refused", "Malformed native authoring permission.");
    }
    if (request.get("region", Variant()).get_type() != Variant::RECT2I ||
        request.get("cells", Variant()).get_type() != Variant::PACKED_INT32_ARRAY ||
        request.get("expected", Variant()).get_type() != Variant::PACKED_INT32_ARRAY ||
        request.get("source_allowed", Variant()).get_type() != Variant::PACKED_INT32_ARRAY ||
        request.get("allowed", Variant()).get_type() != Variant::PACKED_BYTE_ARRAY ||
        request.get("protected", Variant()).get_type() != Variant::ARRAY)
        return finish("refused", "Malformed native authoring payload.");
    const auto mode = static_cast<std::int64_t>(request["mode"]); // capture, preflight, apply
    const auto length = static_cast<std::int64_t>(request["length"]);
    const auto offset = static_cast<std::int64_t>(request["offset"]);
    const auto revision = static_cast<std::int64_t>(request["revision"]);
    const auto tick = static_cast<std::int64_t>(request["tick"]);
    last_key = static_cast<std::int64_t>(request["last_key"]);
    const auto fail_phase = mode == 2 ? "invalidated" : "refused";
    if (mode < 0 || mode > 2 || length <= 0 || length > kSliceLimit ||
        offset < 0 || offset > 262144 || last_key < -1)
        return finish(fail_phase, "Invalid bounded authoring slice.");
    if (has_failed()) return finish("invalidated", "The native simulation failed.");
    if (get_revision() != revision || get_tick_index() != tick)
        return finish("invalidated", "Native authoring slice source changed.");
    const Rect2i region = request["region"];
    const PackedInt32Array cells = request["cells"];
    const PackedInt32Array expected = request["expected"];
    const PackedInt32Array source_allowed = request["source_allowed"];
    const PackedByteArray allowed = request["allowed"];
    const Array protected_rects = request["protected"];
    const bool paint_allowed = request["paint_allowed"];
    const bool erase_allowed = request["erase_allowed"];
    if (allowed.size() != static_cast<std::int64_t>(cybersand::kMaterialCapacity) || source_allowed.size() > static_cast<std::int64_t>(cybersand::kMaterialCapacity) ||
        protected_rects.size() > 64 ||
        (mode == 0 && (!cells.is_empty() || !expected.is_empty())) ||
        (mode != 0 && cells.size() != 3 * length) ||
        (!expected.is_empty() && expected.size() != length) ||
        (mode == 2 && expected.size() != length))
        return finish(fail_phase, "Invalid native authoring slice capacity.");
    if (mode == 0) {
        const auto w = static_cast<std::int64_t>(region.size.x);
        const auto h = static_cast<std::int64_t>(region.size.y);
        if (w <= 0 || h <= 0 || w > 2048 || h > 2048 || w*h > 262144 ||
            offset + length > w*h || !in_bounds(region.position.x, region.position.y) ||
            !in_bounds(static_cast<std::int64_t>(region.position.x)+w-1,
                       static_cast<std::int64_t>(region.position.y)+h-1))
            return finish("refused", "Capture crosses the native canvas boundary.");
    }
    std::array<Rect2i, 64> guards{};
    const auto guard_count = protected_rects.size();
    for (std::int64_t i = 0; i < guard_count; ++i) {
        const Variant guard = protected_rects[i];
        if (guard.get_type() != Variant::RECT2I)
            return finish(fail_phase, "Invalid protection rectangle.");
        guards[static_cast<std::size_t>(i)] = static_cast<Rect2i>(guard);
        if (guards[static_cast<std::size_t>(i)].size.x < 0 ||
            guards[static_cast<std::size_t>(i)].size.y < 0)
            return finish(fail_phase, "Invalid protection rectangle.");
    }
    std::array<bool, cybersand::kMaterialCapacity> source_mask{};
    if (source_allowed.is_empty()) source_mask.fill(true);
    for (std::int64_t i = 0; i < source_allowed.size(); ++i) {
        const auto id = source_allowed[i];
        if (id >= 0 && static_cast<std::size_t>(id) < source_mask.size()) source_mask[static_cast<std::size_t>(id)] = true;
    }
    values.resize(length);
    auto* out = values.ptrw();
    const auto* triples = cells.ptr();
    const auto* expected_ids = expected.ptr();
    const auto* material_mask = allowed.ptr();
    // Independent research switch; the existing slice ABI and ordinary
    // scalar/native paths are the control. Apply never uses a cached source.
    const char* hotpath = std::getenv("CYBERSAND_PAINT_HOTPATH_004");
    const bool row_reads = mode != 2 && hotpath != nullptr && hotpath[0] == '1' && hotpath[1] == '\0';
    // Fixed, nonescaping scratch, reused for each row run. No heap allocation
    // for span planning, no persistent per-cell bytes, no unverified tail in
    // the receipt: only sequentially admitted cells are copied to values.
    std::array<cybersand::Material, static_cast<std::size_t>(kSliceLimit)> row_materials;
    std::array<std::uint16_t, static_cast<std::size_t>(kSliceLimit)> row_bodies;
    std::int64_t row_begin = 0, row_end = 0;
    std::int64_t capture_x = 0, capture_y = 0;
    if (row_reads && mode == 0) {
        capture_x = static_cast<std::int64_t>(region.position.x) + offset % region.size.x;
        capture_y = static_cast<std::int64_t>(region.position.y) + offset / region.size.x;
    }
    for (std::int64_t i = 0; i < length; ++i) {
        const auto x = mode == 0 ? (row_reads ? capture_x :
                                    static_cast<std::int64_t>(region.position.x) + (offset+i)%region.size.x)
                                 : static_cast<std::int64_t>(triples[3*i]);
        const auto y = mode == 0 ? (row_reads ? capture_y :
                                    static_cast<std::int64_t>(region.position.y) + (offset+i)/region.size.x)
                                 : static_cast<std::int64_t>(triples[3*i+1]);
        if (row_reads && mode == 0) {
            ++capture_x;
            if (capture_x == static_cast<std::int64_t>(region.position.x) + region.size.x) {
                capture_x = region.position.x;
                ++capture_y;
            }
        }
        if (!in_bounds(x,y)) return finish(fail_phase, "Operation crosses the native canvas boundary.");
        const Vector2i point(static_cast<std::int32_t>(x), static_cast<std::int32_t>(y));
        for (std::int64_t g = 0; g < guard_count; ++g) {
            if (guards[static_cast<std::size_t>(g)].has_point(point))
                return finish(fail_phase, "Operation intersects protected source cells.");
        }
        if (row_reads && i >= row_end) {
            // Capture has a known contiguous rectangle. Preflight may contain
            // arbitrary triples: group only adjacent cells in the same row,
            // never reorder or skip validation. Sparse runs stay scalar.
            const auto row_limit = mode == 0
                ? static_cast<std::int64_t>(region.position.x) + region.size.x
                : static_cast<std::int64_t>(extent_.x);
            const auto maximum = std::min(length-i, row_limit-x);
            auto run = mode == 0 ? maximum : std::int64_t{1};
            if (mode == 1) {
                while (run < maximum && triples[3*(i+run)] == x+run &&
                       triples[3*(i+run)+1] == y) ++run;
            }
            if (run >= 4) {
                const auto n = static_cast<std::size_t>(run);
                if (!world_->copy_stored_authoring_row(x, y,
                    std::span<cybersand::Material>(row_materials.data(), n),
                    std::span<std::uint16_t>(row_bodies.data(), n)))
                    return finish("invalidated", "Native authoring row source unavailable.");
                row_begin = i;
                row_end = i+run;
            }
        }
        const bool cached = row_reads && i < row_end;
        const auto row_index = static_cast<std::size_t>(i-row_begin);
        if ((cached ? row_bodies[row_index] : world_->transient_obstacle_at(x,y)) != 0)
            return finish(fail_phase, "Move or remove the body before editing or copying its covered cells.");
        const auto before = static_cast<std::int64_t>(
            cached ? row_materials[row_index] : world_->stored_material(x,y)) |
            (static_cast<std::int64_t>(world_->stored_finish(x, y)) << 16);
        if (mode == 2 && before != expected_ids[i])
            return finish("invalidated", "A source cell changed after preflight.");
        std::int64_t desired = 0;
        if (mode != 0) {
            const auto key = y * static_cast<std::int64_t>(extent_.x) + x;
            if (key <= last_key)
                return finish(fail_phase, "Paint cells must be unique and in row-major order.");
            last_key = key;
            desired = triples[3*i+2];
            if (!(desired == 0 ? erase_allowed : paint_allowed))
                return finish(fail_phase, mode == 2 ?
                    "The installed scenario changed its painting permission." :
                    "The installed scenario does not allow this painting tool.");
            if (!cybersand::material_finish::valid_value(desired) || material_mask[desired & 65535] == 0)
                return finish(fail_phase, "Material is not supported by the loaded native runtime.");
        }
        if (mode != 2) {
            if (static_cast<std::size_t>(before & 65535) >= source_mask.size() ||
                !source_mask[static_cast<std::size_t>(before & 65535)])
                return finish("refused", "Source material is protected by this caller's policy.");
            if (!expected.is_empty() && before != expected_ids[i])
                return finish("refused", "Undo source material changed; operation was not applied.");
            out[i] = static_cast<std::int32_t>(before);
            ++processed;
        } else {
            if (before != desired) emit_disc(x,y,0,desired);
            const auto actual = stored_paint_value_at(x,y);
            out[i] = static_cast<std::int32_t>(actual);
            ++processed;
            if (actual != desired)
                return finish("failed", "Native readback did not match the requested material.");
            if (has_failed()) return finish("failed", "The native simulation failed.");
        }
    }
    return finish("completed", "");
}

bool CyberNativeCellWorld::box_collides(Vector2 origin, Vector2 size) const {
    return character_box_collides(origin, size, 0);
}

bool CyberNativeCellWorld::character_box_collides(Vector2 origin, Vector2 size, std::int64_t mode) const {
    return character_box_collides_in(world_.get(), extent_, origin, size, mode);
}

bool CyberNativeCellWorld::character_box_collides_in(
    const cybersand::World* world, Vector2i canvas, Vector2 origin, Vector2 size, std::int64_t mode) {
    // 0: enclosure/volume, 1: downward feet, 2: sides, 3: upward head.
    // Bounded owner query; malformed/out-of-world queries fail closed.
    if (!origin.is_finite() || !size.is_finite() || size.x <= 0 || size.y <= 0 ||
        size.x > 32 || size.y > 32 || mode < 0 || mode > 3 ||
        origin.x < 0 || origin.y < 0 || origin.x + size.x > canvas.x ||
        origin.y + size.y > canvas.y || world == nullptr || world->has_failed()) return true;
    const auto first_x = static_cast<std::int32_t>(std::floor(origin.x + 0.001));
    const auto first_y = static_cast<std::int32_t>(std::floor(origin.y + 0.001));
    const auto last_x = static_cast<std::int32_t>(std::ceil(origin.x + size.x - 0.001)) - 1;
    const auto last_y = static_cast<std::int32_t>(std::ceil(origin.y + size.y - 0.001)) - 1;
    for (auto y = first_y; y <= last_y; ++y) for (auto x = first_x; x <= last_x; ++x) {
        const auto material = world->get(x, y);
        if (cybersand::MaterialRules::is_hard_surface(material)) return true;
        if ((mode == 1 && y != last_y) ||
            (mode == 2 && x != first_x && x != last_x) ||
            (mode == 3 && y != first_y)) continue;
        if (world->granular_support_at(x, y, mode >= 2)) return true;
    }
    return false;
}

std::int64_t CyberNativeCellWorld::character_disturb_granular(
    Vector2 origin, Vector2 size, double impact_speed) try {
    if (mechanical_mutation_fenced()) return 0;
    if (world_ == nullptr || world_->has_failed() || !origin.is_finite() ||
        !size.is_finite() || !std::isfinite(impact_speed) || impact_speed < 24.0 ||
        size.x <= 0 || size.y <= 0 || size.x > 32 || size.y > 32 ||
        origin.x < 0 || origin.y < 0 || origin.x + size.x > extent_.x ||
        origin.y + size.y > extent_.y) {
        return 0;
    }

    const auto first_x = static_cast<std::int32_t>(std::floor(origin.x + 0.001));
    const auto first_y = static_cast<std::int32_t>(std::floor(origin.y + 0.001));
    const auto last_x = static_cast<std::int32_t>(std::ceil(origin.x + size.x - 0.001)) - 1;
    const auto contact_y =
        static_cast<std::int32_t>(std::ceil(origin.y + size.y - 0.001)) - 1;

    // A hard-surface collision remains wholly owned by the existing character /
    // terrain contract. Do not add granular disturbance merely because a mixed
    // contact also has an eligible grain at one foot edge.
    for (auto y = first_y; y <= contact_y; ++y) {
        for (auto x = first_x; x <= last_x; ++x) {
            if (cybersand::MaterialRules::is_hard_surface(
                    world_->stored_material(x, y))) {
                return 0;
            }
        }
    }

    const auto budget = impact_speed >= 72.0 ? 2 : 1;
    const bool left_first = (world_->tick_index() & 1U) == 0U;
    std::int64_t moved = 0;

    for (int pass = 0; pass < 2 && moved < budget; ++pass) {
        const bool use_left = pass == 0 ? left_first : !left_first;
        const auto source_x = use_left ? first_x : last_x;
        const auto outward = use_left ? -1 : 1;
        const auto target_x = source_x + outward;
        const auto target_y = contact_y - 1;
        if (!in_bounds(source_x, contact_y) || !in_bounds(target_x, target_y)) continue;

        const auto material = world_->stored_material(source_x, contact_y);
        if (!cybersand::MaterialRules::supports_granular_load(material) ||
            !world_->granular_support_at(source_x, contact_y, false, false)) {
            continue;
        }
        if (world_->relocate_stored_cell(source_x, contact_y, target_x, target_y)) {
            ++moved;
        }
    }

    if (moved != 0) ++revision_;
    return moved;
} catch (const std::exception& error) {
    record_native_failure("character_disturb_granular", error.what());
    return 0;
} catch (...) {
    record_native_failure("character_disturb_granular", "unknown native exception");
    return 0;
}

void CyberNativeCellWorld::refresh_render_cells() const {
    if (world_ == nullptr || world_->has_failed()) return;
    render_cells_.resize(static_cast<std::int64_t>(extent_.x) * extent_.y);
    auto* bytes = render_cells_.ptrw();
    world_->copy_material_cells(
        {0, 0, extent_.x, extent_.y},
        std::span<std::uint8_t>{bytes, static_cast<std::size_t>(render_cells_.size())},
        extent_.x);
    render_cells_revision_ = revision_;
}

PackedByteArray CyberNativeCellWorld::get_cells() const try {
    if (render_cells_revision_ != revision_) refresh_render_cells();
    return render_cells_;
} catch (const std::exception& error) {
    record_native_failure("get_cells", error.what());
    return {};
} catch (...) {
    record_native_failure("get_cells", "unknown native exception");
    return {};
}

// Keep low-page render coverage (including Water dithering). Only the reserved
// high-page marker needs an exact lookup in the same exclusively owned World.
static PackedInt32Array expand_occupancy_ids(const cybersand::World& world, const PackedByteArray& cells,
                                              Vector2i origin, Vector2i size) {
    PackedInt32Array result;
    if (cells.is_empty() || size.x < 1 || size.y < 1 ||
        cells.size() != static_cast<std::int64_t>(size.x)*size.y || result.resize(cells.size()) != OK) return {};
    auto* out = result.ptrw();
    const auto* in = cells.ptr();
    for (std::int64_t i = 0; i < cells.size(); ++i)
        out[i] = in[i] == 10U ? static_cast<std::int32_t>(world.stored_material(
            origin.x + i % size.x, origin.y + i / size.x)) : in[i];
    return result;
}

PackedInt32Array CyberNativeCellWorld::get_cells16() const {
    if (!world_ || has_failed()) return {};
    return expand_occupancy_ids(*world_, get_cells(), Vector2i(), extent_);
}

Dictionary CyberNativeCellWorld::take_render_snapshot(bool force_full, bool wide) try {
    wide = wide || (world_ && world_->needs_wide_snapshot());
    const std::size_t channels = wide ? 4U : 2U;
    Dictionary packet;
    if (has_failed()) {
        packet["failed"] = true;
        packet["error"] = last_tick_error_;
        return packet;
    }
    PackedInt32Array rectangles;
    PackedByteArray cells;
    std::uint64_t serial = 0;
    auto status = cybersand::RenderPublishStatus::NoChanges;
    bool full_refresh = force_full || render_snapshot_full_refresh_required_;

    if (world_ != nullptr && render_exchange_ != nullptr) {
        const auto publish_result = render_exchange_->publish(*world_,wide);
        status = publish_result.status;
        serial = publish_result.snapshot_serial;

        if (status == cybersand::RenderPublishStatus::CapacityExceeded) {
            // The full packet is an explicit, correct recovery path. Dirty
            // state is acknowledged only after the complete world copy below.
            full_refresh = true;
        }

        if (full_refresh) {
            const auto width = static_cast<std::size_t>(extent_.x);
            const auto height = static_cast<std::size_t>(extent_.y);
            cells.resize(static_cast<std::int64_t>(width * height * channels));
            world_->copy_render_cells(
                {0, 0, extent_.x, extent_.y},
                std::span<std::uint8_t>{cells.ptrw(), static_cast<std::size_t>(cells.size())},
                width * channels,wide);
            rectangles.resize(6);
            auto* metadata = rectangles.ptrw();
            metadata[0] = 0;
            metadata[1] = 0;
            metadata[2] = extent_.x;
            metadata[3] = extent_.y;
            metadata[4] = 0;
            metadata[5] = extent_.x * static_cast<int>(channels);
            if (status == cybersand::RenderPublishStatus::CapacityExceeded) {
                (void)world_->take_dirty_chunks();
            }
            render_snapshot_full_refresh_required_ = false;
        } else if (status == cybersand::RenderPublishStatus::Published) {
            auto lease = render_exchange_->acquire_latest(serial - 1U);
            if (lease.has_value()) {
                const auto patches = lease->patches();
                const auto source_cells = lease->cells();
                rectangles.resize(static_cast<std::int64_t>(patches.size() * 6U));
                cells.resize(static_cast<std::int64_t>(source_cells.size()));
                std::copy(source_cells.begin(), source_cells.end(), cells.ptrw());
                auto* metadata = rectangles.ptrw();
                std::size_t written = 0;
                for (const auto& patch : patches) {
                    auto rect = patch.world_rect;
                    auto offset = patch.data_offset;
                    if (workbench_) {
                        // The scheduler reserves a halo. Only the intersection with
                        // the authored finite canvas has presentation coordinates.
                        const auto left = std::max<std::int64_t>(0,rect.x);
                        const auto top = std::max<std::int64_t>(0,rect.y);
                        const auto right = std::min<std::int64_t>(extent_.x,rect.x+rect.width);
                        const auto bottom = std::min<std::int64_t>(extent_.y,rect.y+rect.height);
                        if (left>=right || top>=bottom) continue;
                        offset += static_cast<std::size_t>(top-rect.y)*patch.stride_bytes +
                                  static_cast<std::size_t>(left-rect.x)*channels;
                        rect = {left,top,right-left,bottom-top};
                    }
                    const auto base = written++ * 6U;
                    metadata[base] = static_cast<std::int32_t>(rect.x);
                    metadata[base + 1U] = static_cast<std::int32_t>(rect.y);
                    metadata[base + 2U] = static_cast<std::int32_t>(rect.width);
                    metadata[base + 3U] = static_cast<std::int32_t>(rect.height);
                    metadata[base + 4U] = static_cast<std::int32_t>(offset);
                    metadata[base + 5U] = static_cast<std::int32_t>(patch.stride_bytes);
                }
                if (written != patches.size()) rectangles.resize(static_cast<std::int64_t>(written * 6U));
                if (!written) cells.clear();
            }
        }
    }

    packet["serial"] = static_cast<std::int64_t>(serial);
    packet["status"] = static_cast<std::int64_t>(status);
    packet["full_refresh"] = full_refresh;
    packet["channels"] = static_cast<int>(channels);
    packet["rectangles"] = rectangles;
    packet["cells"] = cells;
    return packet;
} catch (const std::exception& error) {
    record_native_failure("take_render_snapshot", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("take_render_snapshot", "unknown native exception");
    return native_failure_status();
}

PackedInt32Array CyberNativeCellWorld::get_hard_surface_rectangles() const try {
    if (has_failed()) return hard_surface_rectangles_;
    if (world_ == nullptr) return {};
    const auto hard_revision = static_cast<std::uint64_t>(get_hard_surface_revision());
    if (hard_surface_rectangles_revision_ == hard_revision) {
        return hard_surface_rectangles_;
    }
    struct Rectangle {
        std::int32_t x = 0;
        std::int32_t y = 0;
        std::int32_t width = 0;
        std::int32_t height = 0;
    };
    const auto run_key = [](std::int32_t x, std::int32_t width) {
        return (static_cast<std::uint64_t>(static_cast<std::uint32_t>(x)) << 32U) |
               static_cast<std::uint32_t>(width);
    };
    const auto append_rectangle = [](std::vector<Rectangle>& destination,
                                     const Rectangle& rectangle) {
        if (rectangle.width > 0 && rectangle.height > 0) destination.push_back(rectangle);
    };

    std::unordered_map<std::uint64_t, Rectangle> active;
    std::unordered_map<std::uint64_t, Rectangle> next;
    active.reserve(static_cast<std::size_t>(extent_.x / 2 + 1));
    next.reserve(static_cast<std::size_t>(extent_.x / 2 + 1));
    std::vector<Rectangle> completed;
    completed.reserve(1024);
    for (std::int32_t y = 0; y < extent_.y; ++y) {
        next.clear();
        std::int32_t x = 0;
        while (x < extent_.x) {
            while (x < extent_.x &&
                   !cybersand::MaterialRules::is_hard_surface(
                       world_->stored_material(x,y))) {
                ++x;
            }
            if (x >= extent_.x) break;
            const auto first_x = x;
            while (x < extent_.x &&
                   cybersand::MaterialRules::is_hard_surface(
                       world_->stored_material(x,y))) {
                ++x;
            }
            const auto width = x - first_x;
            const auto key = run_key(first_x, width);
            auto previous = active.find(key);
            next.emplace(key, previous == active.end()
                                  ? Rectangle{first_x, y, width, 1}
                                  : Rectangle{previous->second.x, previous->second.y,
                                              previous->second.width,
                                              previous->second.height + 1});
        }
        for (const auto& [key, rectangle] : active) {
            if (!next.contains(key)) append_rectangle(completed, rectangle);
        }
        active.swap(next);
    }
    for (const auto& [key, rectangle] : active) {
        (void)key;
        append_rectangle(completed, rectangle);
    }
    std::sort(completed.begin(), completed.end(), [](const Rectangle& left,
                                                     const Rectangle& right) {
        if (left.y != right.y) return left.y < right.y;
        if (left.x != right.x) return left.x < right.x;
        if (left.height != right.height) return left.height < right.height;
        return left.width < right.width;
    });

    hard_surface_rectangles_.resize(static_cast<std::int64_t>(completed.size() * 4U));
    auto* packed = hard_surface_rectangles_.ptrw();
    for (std::size_t index = 0; index < completed.size(); ++index) {
        const auto& rectangle = completed[index];
        const auto offset = index * 4U;
        packed[offset] = rectangle.x;
        packed[offset + 1U] = rectangle.y;
        packed[offset + 2U] = rectangle.width;
        packed[offset + 3U] = rectangle.height;
    }
    hard_surface_rectangles_revision_ = hard_revision;
    return hard_surface_rectangles_;
} catch (const std::exception& error) {
    record_native_failure("get_hard_surface_rectangles", error.what());
    return {};
} catch (...) {
    record_native_failure("get_hard_surface_rectangles", "unknown native exception");
    return {};
}

PackedInt32Array CyberNativeCellWorld::get_hard_surface_chunk_rectangles() const try {
    if (has_failed()) return hard_surface_chunk_rectangles_;
    if (world_ == nullptr) return {};
    const auto hard_revision = static_cast<std::uint64_t>(get_hard_surface_revision());
    if (hard_surface_chunk_rectangles_revision_ == hard_revision &&
        hard_surface_cache_valid_ && hard_surface_cache_world_ == world_.get())
        return hard_surface_chunk_rectangles_;

    // The complete packet remains byte-for-byte compatible with
    // hard_surface_chunks_from_cells(). World owns a separate 64x64 collider
    // invalidation stream, so ordinary hard revisions copy only potentially
    // changed tile masks. Render dirty chunks are neither read nor acknowledged.
    constexpr std::int32_t chunk_size = 64;
    if (extent_.x <= 0 || extent_.y <= 0 || extent_.x % chunk_size || extent_.y % chunk_size)
        throw std::invalid_argument("Invalid terrain chunk extent");
    const auto words = static_cast<std::size_t>(extent_.x / chunk_size);
    const auto columns = extent_.x / chunk_size, rows = extent_.y / chunk_size;
    const auto chunk_count = static_cast<std::size_t>(columns) * static_cast<std::size_t>(rows);
    const auto bit_count = words * static_cast<std::size_t>(extent_.y);
    const bool cold =
        !hard_surface_cache_valid_ ||
        hard_surface_cache_world_ != world_.get() ||
        hard_surface_cache_extent_ != extent_ ||
        hard_surface_chunk_cache_.size() != chunk_count ||
        hard_surface_bits_.size() != bit_count;
    // This must precede both invalidation consumption and any cache update.
    // Exceptions and failed publication leave an explicit cold-recovery fence.
    hard_surface_cache_valid_ = false;
    if (cold) {
        hard_surface_bits_.assign(bit_count, 0U);
        hard_surface_chunk_cache_.assign(chunk_count, {});
        hard_surface_cache_extent_ = extent_;
    }

    const auto invalidation = world_->take_hard_surface_invalidation();
    hard_surface_last_invalidated_tiles_ =
        static_cast<std::uint64_t>(invalidation.tiles.size());
    hard_surface_last_changed_tiles_ = 0;

    bool full_refresh = cold || invalidation.full_refresh;
    // If a previous consumer attempt consumed invalidation but failed before
    // committing this adapter cache, the revision mismatch cannot be trusted as
    // "no changed tiles". Recover explicitly with one full mask refresh.
    if (!full_refresh && invalidation.tiles.empty() &&
        hard_surface_chunk_rectangles_revision_ != UINT64_MAX &&
        hard_surface_chunk_rectangles_revision_ != hard_revision) {
        full_refresh = true;
        ++hard_surface_recovery_full_refreshes_;
    }

    std::vector<std::uint8_t> changed_tiles(chunk_count, full_refresh ? 1U : 0U);
    if (full_refresh) {
        world_->copy_hard_surface_bits(
            {0, 0, extent_.x, extent_.y},
            std::span<std::uint64_t>{hard_surface_bits_.data(), hard_surface_bits_.size()});
        ++hard_surface_full_mask_copies_;
        hard_surface_last_changed_tiles_ = static_cast<std::uint64_t>(chunk_count);
    } else {
        std::array<std::uint64_t, chunk_size> tile_bits{};
        for (const auto tile : invalidation.tiles) {
            // Finite adapters can reserve scheduler/physics halo chunks outside
            // the authored canvas. Those hard changes do not belong in this
            // packet and need no mask read.
            if (tile.x < 0 || tile.y < 0 ||
                tile.x >= columns || tile.y >= rows) {
                continue;
            }
            const auto tile_x = static_cast<std::int32_t>(tile.x);
            const auto tile_y = static_cast<std::int32_t>(tile.y);
            world_->copy_hard_surface_bits(
                {static_cast<std::int64_t>(tile_x) * chunk_size,
                 static_cast<std::int64_t>(tile_y) * chunk_size,
                 chunk_size, chunk_size},
                std::span<std::uint64_t>{tile_bits.data(), tile_bits.size()});
            ++hard_surface_tile_mask_copies_;

            bool changed = false;
            for (std::int32_t row = 0; row < chunk_size; ++row) {
                const auto word =
                    static_cast<std::size_t>(tile_y * chunk_size + row) * words +
                    static_cast<std::size_t>(tile_x);
                changed = changed || hard_surface_bits_[word] != tile_bits[static_cast<std::size_t>(row)];
                hard_surface_bits_[word] = tile_bits[static_cast<std::size_t>(row)];
            }
            if (changed) {
                const auto chunk_index =
                    static_cast<std::size_t>(tile_y) * static_cast<std::size_t>(columns) +
                    static_cast<std::size_t>(tile_x);
                if (changed_tiles[chunk_index] == 0U)
                    ++hard_surface_last_changed_tiles_;
                changed_tiles[chunk_index] = 1U;
            }
        }
    }

    const auto run_key = [](std::int32_t x, std::int32_t width) {
        return (static_cast<std::uint64_t>(static_cast<std::uint32_t>(x)) << 32U) |
               static_cast<std::uint32_t>(width);
    };
    struct Open { std::uint64_t key; HardSurfaceRectangle rectangle; };
    std::vector<Open> active, next;
    active.reserve(chunk_size / 2 + 1);
    next.reserve(chunk_size / 2 + 1);

    std::size_t rectangle_count = 0;
    for (std::int32_t chunk_y = 0; chunk_y < rows; ++chunk_y) {
        for (std::int32_t chunk_x = 0; chunk_x < columns; ++chunk_x) {
            const auto chunk_index =
                static_cast<std::size_t>(chunk_y) * static_cast<std::size_t>(columns) +
                static_cast<std::size_t>(chunk_x);
            auto& completed = hard_surface_chunk_cache_[chunk_index];
            if (changed_tiles[chunk_index] == 0U) {
                ++hard_surface_chunks_reused_;
                rectangle_count += completed.size();
                continue;
            }

            ++hard_surface_chunks_rebuilt_;
            completed.clear();
            active.clear();
            for (std::int32_t row = 0; row < chunk_size; ++row) {
                const auto y = chunk_y * chunk_size + row;
                next.clear();
                auto bits = hard_surface_bits_[
                    static_cast<std::size_t>(y) * words + static_cast<std::size_t>(chunk_x)];
                while (bits != 0U) {
                    const auto start = std::countr_zero(bits);
                    const auto shifted = bits >> start;
                    const auto length =
                        shifted == ~std::uint64_t{0} ? 64 - start : std::countr_one(shifted);
                    const auto first_x = chunk_x * chunk_size + start;
                    const auto key = run_key(first_x, length);
                    const auto previous = std::find_if(
                        active.begin(), active.end(),
                        [key](const Open& open) { return open.key == key; });
                    next.push_back({
                        key,
                        previous == active.end()
                            ? HardSurfaceRectangle{first_x, y, length, 1}
                            : HardSurfaceRectangle{
                                  previous->rectangle.x, previous->rectangle.y,
                                  previous->rectangle.width,
                                  previous->rectangle.height + 1},
                    });
                    bits = start + length >= 64
                               ? 0U
                               : bits & (~std::uint64_t{0} << (start + length));
                }
                for (const auto& open : active) {
                    if (std::none_of(next.begin(), next.end(),
                                     [&open](const Open& candidate) {
                                         return candidate.key == open.key;
                                     })) {
                        completed.push_back(open.rectangle);
                    }
                }
                active.swap(next);
            }
            for (const auto& open : active) completed.push_back(open.rectangle);
            std::sort(completed.begin(), completed.end(),
                      [](const HardSurfaceRectangle& left,
                         const HardSurfaceRectangle& right) {
                          if (left.y != right.y) return left.y < right.y;
                          if (left.x != right.x) return left.x < right.x;
                          if (left.height != right.height) return left.height < right.height;
                          return left.width < right.width;
                      });
            rectangle_count += completed.size();
        }
    }

    const auto header_size = chunk_count + 2U;
    PackedInt32Array result;
    result.resize(static_cast<std::int64_t>(header_size + rectangle_count * 4U));
    auto* packed = result.ptrw();
    packed[0] = static_cast<std::int32_t>(chunk_count);
    auto cursor = header_size;
    for (std::size_t chunk_index = 0; chunk_index < chunk_count; ++chunk_index) {
        packed[1U + chunk_index] = static_cast<std::int32_t>(cursor);
        for (const auto& rectangle : hard_surface_chunk_cache_[chunk_index]) {
            packed[cursor++] = rectangle.x;
            packed[cursor++] = rectangle.y;
            packed[cursor++] = rectangle.width;
            packed[cursor++] = rectangle.height;
        }
    }
    packed[1U + chunk_count] = static_cast<std::int32_t>(cursor);
    hard_surface_chunk_rectangles_ = result;
    hard_surface_chunk_rectangles_revision_ = hard_revision;
    hard_surface_cache_world_ = world_.get();
    hard_surface_cache_valid_ = true;
    return hard_surface_chunk_rectangles_;
} catch (const std::exception& error) {
    record_native_failure("get_hard_surface_chunk_rectangles", error.what());
    return {};
} catch (...) {
    record_native_failure("get_hard_surface_chunk_rectangles", "unknown native exception");
    return {};
}

PackedInt32Array CyberNativeCellWorld::diagnostic_full_hard_surface_chunk_rectangles() const try {
    if (world_ == nullptr || has_failed()) return {};
    // Compare the independent full scan against the incremental collider using full IDs.
    return hard_surface_chunks_from_cells(*world_, extent_);
} catch (const std::exception& error) {
    record_native_failure("diagnostic_full_hard_surface_chunk_rectangles", error.what());
    return {};
} catch (...) {
    record_native_failure("diagnostic_full_hard_surface_chunk_rectangles", "unknown native exception");
    return {};
}

Dictionary CyberNativeCellWorld::diagnostic_hard_surface_packet_stats() const {
    Dictionary out;
    out["chunks_rebuilt"] = static_cast<std::int64_t>(hard_surface_chunks_rebuilt_);
    out["chunks_reused"] = static_cast<std::int64_t>(hard_surface_chunks_reused_);
    out["full_mask_copies"] = static_cast<std::int64_t>(hard_surface_full_mask_copies_);
    out["tile_mask_copies"] = static_cast<std::int64_t>(hard_surface_tile_mask_copies_);
    out["recovery_full_refreshes"] =
        static_cast<std::int64_t>(hard_surface_recovery_full_refreshes_);
    out["last_invalidated_tiles"] =
        static_cast<std::int64_t>(hard_surface_last_invalidated_tiles_);
    out["last_changed_tiles"] =
        static_cast<std::int64_t>(hard_surface_last_changed_tiles_);
    return out;
}

PackedInt32Array CyberNativeCellWorld::hard_surface_chunks_from_cells(const cybersand::World& world, Vector2i canvas) {
    // Collision chunks are intentionally smaller than storage chunks. The
    // main-thread PhysicsServer budget can stop only between complete chunks,
    // so 64x64 bounds a pathological fragmented replacement far better than
    // the previous 128x128 atomic unit.
    if (canvas.x <= 0 || canvas.y <= 0 || canvas.x % 64 || canvas.y % 64)
        throw std::invalid_argument("Invalid terrain chunk extent");
    static const auto hard = [] {
        std::array<bool, cybersand::kMaterialCapacity> table{};
        for (std::size_t id = 0; id < cybersand::kMaterialDefinitions.size(); ++id)
            table[id] = cybersand::MaterialRules::is_hard_surface(static_cast<cybersand::Material>(id));
        return table;
    }();
    const auto words = static_cast<std::size_t>(canvas.x / 64);
    std::vector<std::uint64_t> rows(words * static_cast<std::size_t>(canvas.y), 0U);
    for (std::int64_t y = 0; y < canvas.y; ++y) {
        auto* row = rows.data() + static_cast<std::size_t>(y) * words;
        for (std::int64_t x = 0; x < canvas.x; ++x)
            if (hard[static_cast<std::uint16_t>(world.stored_material(x, y))])
                row[static_cast<std::size_t>(x) / 64U] |= std::uint64_t{1} << (x % 64);
    }
    return hard_surface_chunks_from_rows(rows, canvas);
}

PackedInt32Array CyberNativeCellWorld::hard_surface_chunks_from_rows(std::span<const std::uint64_t> rows, Vector2i canvas) {
    const auto packed = cybersand::hard_surface::chunk_rectangles(rows, canvas.x, canvas.y);
    PackedInt32Array result;
    if (result.resize(static_cast<std::int64_t>(packed.size())) != OK) throw std::bad_alloc();
    std::copy(packed.begin(), packed.end(), result.ptrw());
    return result;
}

void CyberNativeCellWorld::set_interest_center(Vector2i world_cell) try {
    if (has_failed()) return;
    interest_center_.x = std::clamp<std::int64_t>(world_cell.x, 0, extent_.x - 1);
    interest_center_.y = std::clamp<std::int64_t>(world_cell.y, 0, extent_.y - 1);
} catch (const std::exception& error) {
    record_native_failure("set_interest_center", error.what());
    return;
} catch (...) {
    record_native_failure("set_interest_center", "unknown native exception");
    return;
}

// Worker-owned. A zero result requests the registered Whole fallback. No
// partial mask is installed on a validation refusal.
std::int64_t CyberNativeCellWorld::set_workbench_regions(const Array& regions) try {
    if (!world_ || has_failed() || mechanical_.bound || !simulation_window_enabled_ ||
        extent_ != Vector2i(8192, 512) || regions.is_empty() ||
        regions.size() > static_cast<int64_t>(cybersand::World::kMaxSimulationRegions)) return 0;
    // This contract intentionally excludes PressureFlow and its hybrid gas
    // topology. Inspect the installed policy, never the UI's staged values.
    if (!world_->wave_flow_enabled() || world_->config().scheduling_core_size != 64 ||
        world_->config().bulk_pressure_pockets) return -1;
    std::array<cybersand::RectI64, cybersand::World::kMaxSimulationRegions> rects;
    for (int i = 0; i < regions.size(); ++i) {
        if (regions[i].get_type() != Variant::RECT2I) return 0;
        const Rect2i r = regions[i];
        if (r.position.x < 0 || r.position.y < 0 || r.size.x <= 0 || r.size.y <= 0 ||
            r.position.x > extent_.x - r.size.x || r.position.y > extent_.y - r.size.y) return 0;
        rects[i] = {r.position.x, r.position.y, r.size.x, r.size.y};
    }
    world_->set_simulation_regions({rects.data(), static_cast<std::size_t>(regions.size())});
    return static_cast<std::int64_t>(world_->simulation_region_core_count()) * 64 * 64;
} catch (const std::invalid_argument&) {
    return 0;
} catch (const std::exception& error) {
    record_native_failure("set_workbench_regions", error.what());
    return 0;
} catch (...) {
    record_native_failure("set_workbench_regions", "unknown native exception");
    return 0;
}

std::int64_t CyberNativeCellWorld::applied_workbench_cells() const {
    if (!world_ || has_failed() || !world_->completed_tick_index() || extent_ != Vector2i(8192, 512) ||
        world_->config().scheduling_core_size != 64) return -1;
    const auto cores = world_->simulation_region_core_count(true);
    return cores ? static_cast<std::int64_t>(cores) * 4096 : 8192 * 512;
}

bool CyberNativeCellWorld::applied_workbench_cell(Vector2i point) const {
    return world_ && !has_failed() && world_->completed_tick_index() &&
        world_->simulation_includes_cell(point.x, point.y, true);
}

void CyberNativeCellWorld::set_simulation_window(Vector2i view_origin, Vector2i view_size,
                                                 std::int64_t horizontal_buffer,
                                                 std::int64_t vertical_buffer) try {
    if (mechanical_.bound) return; // Bound material ownership retains its admitted native region.
    if (has_failed()) return;
    last_view_origin_ = view_origin;
    last_view_size_ = view_size;
    last_horizontal_buffer_ = std::max<std::int64_t>(0, horizontal_buffer);
    last_vertical_buffer_ = std::max<std::int64_t>(0, vertical_buffer);
    refresh_simulation_region();
} catch (const std::exception& error) {
    record_native_failure("set_simulation_window", error.what());
    return;
} catch (...) {
    record_native_failure("set_simulation_window", "unknown native exception");
    return;
}

void CyberNativeCellWorld::refresh_simulation_region() {
    if (has_failed()) return;
    if (!simulation_window_enabled_) {
        world_->set_simulation_region(cybersand::RectI64{0, 0, extent_.x, extent_.y});
        return;
    }
    // Keep off-canvas viewport/buffer semantics, while saturating extreme
    // int64 buffers before the final finite-canvas clipping.
    const auto subtract_buffer = [](std::int64_t value, std::int64_t buffer) {
        return value < INT64_MIN + buffer ? INT64_MIN : value - buffer;
    };
    const auto add_buffer = [](std::int64_t value, std::int64_t buffer) {
        return value > INT64_MAX - buffer ? INT64_MAX : value + buffer;
    };
    const auto first_x = std::clamp<std::int64_t>(
        subtract_buffer(last_view_origin_.x, last_horizontal_buffer_), 0, extent_.x - 1);
    const auto first_y = std::clamp<std::int64_t>(
        subtract_buffer(last_view_origin_.y, last_vertical_buffer_), 0, extent_.y - 1);
    const auto last_x = std::clamp<std::int64_t>(
        add_buffer(static_cast<std::int64_t>(last_view_origin_.x) + last_view_size_.x, last_horizontal_buffer_),
        first_x + 1, extent_.x);
    const auto last_y = std::clamp<std::int64_t>(
        add_buffer(static_cast<std::int64_t>(last_view_origin_.y) + last_view_size_.y, last_vertical_buffer_),
        first_y + 1, extent_.y);
    world_->set_simulation_region(
        cybersand::RectI64{first_x, first_y, last_x - first_x, last_y - first_y});
}

void CyberNativeCellWorld::set_simulation_window_enabled(bool enabled) try {
    if (mechanical_.bound) return;
    if (has_failed()) return;
    if (simulation_window_enabled_ == enabled) return;
    simulation_window_enabled_ = enabled;
    refresh_simulation_region();
} catch (const std::exception& error) {
    record_native_failure("set_simulation_window_enabled", error.what());
    return;
} catch (...) {
    record_native_failure("set_simulation_window_enabled", "unknown native exception");
    return;
}

bool CyberNativeCellWorld::get_simulation_window_enabled() const {
    return simulation_window_enabled_;
}

void CyberNativeCellWorld::set_cadence_lod_enabled(bool enabled) {
    if (has_failed()) return;
    cadence_lod_enabled_ = enabled;
}

bool CyberNativeCellWorld::get_cadence_lod_enabled() const {
    return cadence_lod_enabled_;
}

bool CyberNativeCellWorld::set_sand_wetting_enabled(bool enabled) {
    if (has_failed() || mechanical_mutation_fenced() || !world_->set_sand_wetting_enabled(enabled)) return false;
    ++revision_; render_snapshot_full_refresh_required_ = true;
    return true;
}

bool CyberNativeCellWorld::get_sand_wetting_enabled() const {
    return world_ != nullptr && world_->sand_wetting_enabled();
}

bool CyberNativeCellWorld::set_absorption_mechanisms(int mechanisms) {
    if (has_failed() || mechanical_mutation_fenced() || mechanisms < 0 || mechanisms > 15 ||
        !world_->set_absorption_mechanisms(static_cast<std::uint8_t>(mechanisms))) return false;
    ++revision_; render_snapshot_full_refresh_required_ = true;
    return true;
}

int CyberNativeCellWorld::get_absorption_mechanisms() const {
    return world_ == nullptr ? 0 : world_->absorption_mechanisms();
}

bool CyberNativeCellWorld::set_behaviour_primitives_enabled(bool enabled) {
    if (has_failed() || mechanical_mutation_fenced()) return false;
    const auto rows = cybersand::behaviour_evaluation_profiles();
    if (!world_->set_behaviour_profiles(enabled ? rows.data() : nullptr, enabled ? rows.size() : 0U)) return false;
    ++revision_; render_snapshot_full_refresh_required_ = true;
    return true;
}

bool CyberNativeCellWorld::get_behaviour_primitives_enabled() const {
    return world_ != nullptr && world_->behaviour_profile_count() != 0U;
}

Dictionary CyberNativeCellWorld::get_material_primitives_configuration() const {
    Dictionary result;
    result["ok"] = !has_failed();
    result["sand_wetting_enabled"] = get_sand_wetting_enabled();
    result["absorption_mechanisms"] = get_absorption_mechanisms();
    result["absorption_state_owned"] = world_ != nullptr && world_->config().absorption_state_owned;
    result["behaviour_primitives_enabled"] = get_behaviour_primitives_enabled();
    result["profile_count"] = world_ == nullptr ? 0 : static_cast<std::int64_t>(world_->behaviour_profile_count());
    result["physical_continuation_supported"] = world_ != nullptr && world_->physical_state_format_version() != 0U;
    result["profile_set"] = get_behaviour_primitives_enabled() ? "portfolio-evaluation-v1" : "none";
    return result;
}

void CyberNativeCellWorld::set_liquid_surface_adhesion_enabled(bool enabled) try {
    if (has_failed()) return;
    liquid_surface_adhesion_enabled_ = enabled;
    if (world_ != nullptr) world_->set_liquid_surface_adhesion_enabled(enabled);
} catch (const std::exception& error) {
    record_native_failure("set_liquid_surface_adhesion_enabled", error.what());
    return;
} catch (...) {
    record_native_failure("set_liquid_surface_adhesion_enabled", "unknown native exception");
    return;
}

bool CyberNativeCellWorld::get_liquid_surface_adhesion_enabled() const {
    return liquid_surface_adhesion_enabled_;
}

std::int32_t CyberNativeCellWorld::symmetric_probe_offset(std::int32_t index) {
    if (index == 0) return 0;
    const auto magnitude = (index + 1) / 2;
    return (index & 1) != 0 ? magnitude : -magnitude;
}

bool CyberNativeCellWorld::in_bounds(std::int64_t x, std::int64_t y) const {
    return x >= 0 && x < extent_.x && y >= 0 && y < extent_.y;
}


std::int64_t CyberNativeCellWorld::get_revision() const { return revision_; }
std::int64_t CyberNativeCellWorld::get_hard_surface_revision() const {
    return world_ == nullptr
               ? static_cast<std::int64_t>(hard_surface_revision_)
               : static_cast<std::int64_t>(world_->hard_surface_revision());
}
std::int64_t CyberNativeCellWorld::get_tick_index() const {
    if (structures_in_flight_) return static_cast<std::int64_t>(mechanical_.native_tick);
    return world_ == nullptr ? 0 : static_cast<std::int64_t>(world_->completed_tick_index());
}
// Internal cell access must fail closed when ownership is away. A loan
// itself is not a failed publication at the script API boundary.
bool CyberNativeCellWorld::has_failed() const { return !world_ || world_->has_failed(); }
bool CyberNativeCellWorld::published_failure() const { return !structures_in_flight_ && has_failed(); }
std::int64_t CyberNativeCellWorld::get_attempted_tick_index() const {
    return world_ == nullptr ? 0 : static_cast<std::int64_t>(world_->tick_index());
}
std::int64_t CyberNativeCellWorld::get_moves_last_tick() const {
    return static_cast<std::int64_t>(last_stats_.moved_cells);
}
std::int64_t CyberNativeCellWorld::get_scanned_last_tick() const {
    return static_cast<std::int64_t>(last_stats_.visited_cells);
}
std::int64_t CyberNativeCellWorld::get_dormant_cells_skipped_last_tick() const { return 0; }
std::int64_t CyberNativeCellWorld::get_active_blocks_last_tick() const {
    std::uint64_t jobs = 0;
    for (const auto count : last_stats_.phase_jobs) jobs += count;
    return static_cast<std::int64_t>(jobs);
}
std::int64_t CyberNativeCellWorld::get_eligible_blocks_last_tick() const {
    return static_cast<std::int64_t>(last_stats_.scheduled_cores);
}
std::int64_t CyberNativeCellWorld::get_adaptive_block_stride_last_tick() const { return 1; }
std::int64_t CyberNativeCellWorld::get_deferred_blocks_last_tick() const { return 0; }
std::int64_t CyberNativeCellWorld::get_frozen_blocks_last_tick() const { return 0; }
std::int64_t CyberNativeCellWorld::get_scheduler_jobs_last_tick() const {
    return get_active_blocks_last_tick();
}
std::int64_t CyberNativeCellWorld::get_scheduler_parallel_phases_last_tick() const {
    if (worker_threads_ <= 1U) return 0;
    std::int64_t phases = 0;
    for (const auto count : last_stats_.phase_jobs) {
        if (count >= 2U) ++phases;
    }
    return phases;
}
std::int64_t CyberNativeCellWorld::get_sparse_flight_moves_last_tick() const { return 0; }
std::int64_t CyberNativeCellWorld::get_rigid_body_contacts_last_tick() const {
    std::uint64_t total = 0;
    for (std::size_t id = 1; id < observations_.size(); ++id) {
        total += observations_[id].contacts + world_->transient_contact_count(id);
    }
    return static_cast<std::int64_t>(total);
}
std::int64_t CyberNativeCellWorld::get_rigid_body_displaced_last_tick() const {
    std::uint64_t total = 0;
    for (std::size_t id = 1; id < observations_.size(); ++id) total += observations_[id].displaced;
    return static_cast<std::int64_t>(total);
}
std::int64_t CyberNativeCellWorld::get_rigid_body_unresolved_last_tick() const {
    std::uint64_t total = 0;
    for (std::size_t id = 1; id < observations_.size(); ++id) total += observations_[id].unresolved;
    return static_cast<std::int64_t>(total);
}
double CyberNativeCellWorld::water_push_scale(cybersand::Material material, std::int32_t x, std::int32_t y) const {
    if (material != cybersand::Material::Water || world_ == nullptr || !world_->wave_flow_enabled()) return 1.0;
    const auto& tune = world_->config().wave_flow;
    double scale = static_cast<double>(tune.body_push) / 256.0;
    if (tune.body_push_by_mass != 0) {
        const auto maximum = static_cast<double>(world_->config().water_experiment_policy.maximum());
        scale *= std::min(1.0, static_cast<double>(world_->liquid_mass(x, y)) / maximum);
    }
    return scale;
}

double CyberNativeCellWorld::density_scale(cybersand::Material material, double minimum) const {
    return std::clamp(static_cast<double>(cybersand::MaterialRules::descriptor(material).density) /
                      1000.0, minimum, density_limit_);
}

bool CyberNativeCellWorld::diagnostic_reset(const Dictionary& options) {
    if ((mechanical_.bound && !mechanical_owner()) ||
        (shard_lab_.is_valid() && shard_owner_thread_!=std::thread::id{} &&
         shard_owner_thread_!=std::this_thread::get_id())) return false;
    if (const auto* refusal = mechanical_world_replacement_refusal()) {
        last_tick_error_ = refusal;
        return false;
    }
    if (active_resident_handle_!=0) {
        last_tick_error_="Resident active World requires an admitted handoff before diagnostic reset";
        return false;
    }
    // Explicit API, fresh construction, no live descriptor edits. A demo reset
    // restores production defaults. Validate before replacing existing authority.
    bool committed = false;
    try {
        const auto workers = static_cast<std::int64_t>(options.get("workers", 1));
        if (workers < 1 || workers > 32) return false;
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
        if (workers != 1) return false;
#endif
        const auto gain = [&options](const char* name, double baseline) {
            const double value = options.get(name, baseline);
            if (!std::isfinite(value) || value < 0 || value > 16)
                throw std::invalid_argument("diagnostic gain outside 0..16");
            return value;
        };
        const auto displacement = gain("displacement", 0.18);
        const auto boundary = gain("boundary", 0.19);
        const auto contact = gain("contact", 0.025);
        const auto cap = gain("cap", 3.0);
        const auto density = gain("density_limit", 1.6);
        if (density < 0.05 || cap <= 0) return false;
        cybersand::WorldConfig config;
        if (world_ != nullptr) {
            config.sand_wetting_enabled = world_->config().sand_wetting_enabled;
            config.absorption_state_owned = world_->config().absorption_state_owned;
            config.absorption_mechanisms = world_->config().absorption_mechanisms;
            config.behaviour_profiles = world_->config().behaviour_profiles;
        }
        config.pubpres_task_completion_barrier = pubpres_task_completion_barrier_;
        const auto extent_value = options.get("extent", Vector2i{kWorldWidth, kWorldHeight});
        if (extent_value.get_type() != Variant::VECTOR2I)
            throw std::invalid_argument("diagnostic extent must be Vector2i");
        const Vector2i extent = extent_value;
        if (options.has("mechanical_world") && options["mechanical_world"].get_type() != Variant::BOOL)
            throw std::invalid_argument("mechanical_world must be boolean");
        const bool mechanical_world = options.get("mechanical_world",false);
        // The area is the limit, whichever way round the canvas lies. A layer of a map is as wide as its map.
        constexpr std::int32_t kLongestSide = 8192;
        if (extent.x < 64 || extent.y < 64 || extent.x > kLongestSide || extent.y > kLongestSide ||
            static_cast<std::int64_t>(extent.x)*extent.y > 16'777'216)
            throw std::invalid_argument("extent outside admitted diagnostic/mechanical canvas");
        auto mechanical_owner = mechanical_world
            ? std::make_unique<cybersand::MechanicalTerrain>() : nullptr;
        if (options.has("wave_flow") && options["wave_flow"].get_type() != Variant::BOOL)
            throw std::invalid_argument("wave_flow must be boolean");
        if (options.has("wave_substeps") && options["wave_substeps"].get_type() != Variant::INT)
            throw std::invalid_argument("wave_substeps must be integer");
        const auto wave_substeps = static_cast<std::int64_t>(options.get("wave_substeps", 1));
        if (wave_substeps < 1 || wave_substeps > cybersand::WaveFlowParameters::kMaximumSubsteps)
            throw std::invalid_argument("wave_substeps outside 1..8");
        config.wave_flow.enabled = options.get("wave_flow", false);
        if (options.has("pressure_bulk_transport") && options["pressure_bulk_transport"].get_type()!=Variant::BOOL)
            throw std::invalid_argument("pressure_bulk_transport must be boolean");
        config.pressure_bulk_transport=options.get("pressure_bulk_transport",false);
        config.wave_flow.substeps = static_cast<std::uint8_t>(wave_substeps);
        const auto wave_integer = [&options](const char* key, std::int32_t fallback) {
            if (!options.has(key)) return fallback;
            if (options[key].get_type() != Variant::INT)
                throw std::invalid_argument(std::string(key) + " must be integer");
            const auto value = static_cast<std::int64_t>(options[key]);
            if (value < std::numeric_limits<std::int32_t>::min() || value > std::numeric_limits<std::int32_t>::max())
                throw std::invalid_argument(std::string(key) + " outside native integer range");
            return static_cast<std::int32_t>(value);
        };
        config.wave_flow.active_rows = wave_integer("wave_active_rows", config.wave_flow.active_rows);
        config.wave_flow.gain = wave_integer("wave_gain", config.wave_flow.gain);
        config.wave_flow.deep_gain = wave_integer("wave_deep_gain", config.wave_flow.deep_gain);
        config.wave_flow.floor_gain = wave_integer("wave_floor_gain", config.wave_flow.floor_gain);
        config.wave_flow.flux_smoothing = wave_integer("wave_flux_smoothing", config.wave_flow.flux_smoothing);
        config.wave_flow.gain_confined = wave_integer("wave_gain_confined", config.wave_flow.gain_confined);
        config.wave_flow.stiffness = wave_integer("wave_stiffness", config.wave_flow.stiffness);
        config.wave_flow.damp_shift = wave_integer("wave_damp_shift", config.wave_flow.damp_shift);
        config.wave_flow.coast = wave_integer("wave_coast", config.wave_flow.coast);
        config.wave_flow.level_shift = wave_integer("wave_level_shift", config.wave_flow.level_shift);
        config.wave_flow.sleep_after = wave_integer("wave_sleep_after", config.wave_flow.sleep_after);
        config.wave_flow.wake_peak = wave_integer("wave_wake_peak", config.wave_flow.wake_peak);
        config.wave_flow.rest_head = wave_integer("wave_rest_head", config.wave_flow.rest_head);
        config.wave_flow.stick = wave_integer("wave_stick", config.wave_flow.stick);
        config.wave_flow.calm = wave_integer("wave_calm", config.wave_flow.calm);
        config.wave_flow.calm_damp_shift = wave_integer("wave_calm_damp_shift", config.wave_flow.calm_damp_shift);
        config.wave_flow.maximum_mass = wave_integer("wave_maximum_mass", config.wave_flow.maximum_mass);
        config.wave_flow.empty_pour_shift = wave_integer("wave_empty_pour_shift", config.wave_flow.empty_pour_shift);
        config.wave_flow.flow_share_shift = wave_integer("wave_flow_share_shift", config.wave_flow.flow_share_shift);
        config.wave_flow.adhesion_shift = wave_integer("wave_adhesion_shift", config.wave_flow.adhesion_shift);
        if (options.has("liquid_policy")) {
            if (options["liquid_policy"].get_type() != Variant::PACKED_INT32_ARRAY)
                throw std::invalid_argument("liquid_policy must be PackedInt32Array");
            const PackedInt32Array request = options["liquid_policy"];
            auto decoded = cybersand::LiquidSolverPolicy::decode(
                std::span<const std::int32_t>{request.ptr(), static_cast<std::size_t>(request.size())});
            if (!decoded.accepted()) throw std::invalid_argument(decoded.refusal.detail);
            config.liquid_solver_policy = std::move(*decoded.policy);
            for (const auto& assignment : config.liquid_solver_policy.assignments())
                if (assignment.family == cybersand::LiquidSolverFamily::InertialCellularV1)
                    config.maximum_rule_radius = cybersand::InertialParameters::kExecutionRadius;
        }
        if (options.has("workbench") && options["workbench"].get_type() != Variant::BOOL)
            throw std::invalid_argument("workbench must be boolean");
        const bool workbench = options.get("workbench", false);
        config.worker_threads = static_cast<std::uint32_t>(workers);
        config.maximum_chunk_count = std::max<std::size_t>(128,
            static_cast<std::size_t>((extent.x + 127) / 128 + 2) * ((extent.y + 127) / 128 + 2));
        config.active_chunk_capacity = config.maximum_chunk_count;
        config.active_core_capacity = std::max<std::size_t>(1024, config.maximum_chunk_count * 4);
        config.parallel_job_threshold = 2;
        if (static_cast<bool>(options.get("serial", false))) config.backend = cybersand::SimulationBackend::SerialInPlace;
        config.physics_diagnostics.enabled = options.get("telemetry", true);
        config.physics_diagnostics.disable_powder_exchange_targets = options.get("exchange_off", false);
        const auto viscosity = static_cast<std::int64_t>(options.get("viscosity", -1));
        if (viscosity < -1 || viscosity > 255) return false;
        config.physics_diagnostics.mercury_viscosity = static_cast<std::int16_t>(viscosity);
        const auto support_cells = static_cast<std::int64_t>(options.get("support_cells", 8));
        if (support_cells < 1 || support_cells > 9) return false;
        config.interaction_policy.downward_support_cells = static_cast<std::uint8_t>(support_cells);
        const auto period = static_cast<std::int64_t>(options.get("mercury_period", 30));
        if (period < 1 || period > 60) return false;
        config.interaction_policy.mercury_exchange_period = static_cast<std::uint32_t>(period);
        if(options.has("transport")) {
            if(options["transport"].get_type()!=Variant::PACKED_INT32_ARRAY) return false;
            const PackedInt32Array profile=options["transport"];
            config.transport_policy=cybersand::TransportPolicy::unpack(
                {profile.ptr(),static_cast<std::size_t>(profile.size())});
        }
        if (mechanical_world) configure_pixeltanks_water(config, options, workbench, extent);
        auto candidate = std::make_unique<cybersand::World>(config);
        candidate->reserve_region({0, 0, extent.x, extent.y});
        candidate->configure_transient_obstacles({0, 0, extent.x, extent.y}, workbench);
        std::unique_ptr<Workbench> workbench_owner;
        if (workbench) {
            workbench_owner = std::make_unique<Workbench>();
            workbench_owner->response = "LA-SELECTIVE";
            candidate->enable_transient_granular_wrenches(true);
            candidate->enable_granular_arrival_witness(true);
            raster_indices_.reserve(static_cast<std::size_t>(extent.x) * extent.y);
        }
        auto diagnostics = config.physics_diagnostics.enabled
            ? std::make_unique<BodyDiagnostics>() : nullptr;
        // Initialization can fail before the presentation exchange exists.
        // Stage that missing owner before committing a fresh diagnostic World;
        // a successful reset must be able to publish its actual material plane.
        auto replacement_exchange = !render_exchange_
            ? std::make_unique<cybersand::RenderSnapshotExchange>(
                3, 64, static_cast<std::size_t>(kWorldWidth) * kWorldHeight * 2U)
            : nullptr;
        // All fallible preparation precedes retirement. The coordinator borrows
        // the current World, so destroy it before swapping that owner away.
        retire_shard_for_world_replacement();
        terramechanics_.reset(); // Borrows the retiring authoritative World.
        world_.swap(candidate);
        if (replacement_exchange) render_exchange_.swap(replacement_exchange);
        committed = true;
        tick_failure_count_ = 0; last_tick_error_ = String{};
        coupling_failure_context_ = {};
        workbench_ = std::move(workbench_owner); extent_ = extent;
        retire_liquid_construction_identity();
        ++liquid_policy_session_generation_;
        body_diagnostics_ = std::move(diagnostics);
        diagnostic_fixture_ = true;
        mechanical_terrain_ = std::move(mechanical_owner);
        mechanical_last_request_ = 0;
        mechanical_cargo_import_allowed_ = mechanical_world;
        worker_threads_ = config.worker_threads;
        displacement_gain_ = displacement; boundary_gain_ = boundary;
        contact_gain_ = contact; impulse_cap_ = cap; density_limit_ = density;
        reset_body_states(); clear_observations();
        last_stats_ = {}; tick_failure_count_ = 0; last_tick_error_ = String{};
        render_cells_revision_ = hard_surface_rectangles_revision_ = hard_surface_chunk_rectangles_revision_ = UINT64_MAX;
        render_snapshot_full_refresh_required_ = true;
        ++revision_;
        refresh_simulation_region();
        return true;
    } catch (const std::exception& error) {
        if (committed) record_native_failure("Diagnostic reset completion", error.what());
        else if (tick_failure_count_ == 0) last_tick_error_ = error.what();
        return false;
    } catch (...) {
        if (committed) record_native_failure("Diagnostic reset completion", "unknown native exception");
        else if (tick_failure_count_ == 0) last_tick_error_ = "Diagnostic reset failed: unknown native exception";
        return false;
    }
}

bool CyberNativeCellWorld::diagnostic_fill_rect(Vector2i origin, Vector2i size,
    std::int64_t material, std::int64_t state_b) try {
    if (mechanical_mutation_fenced()) return false;
    if (!diagnostic_fixture_ || has_failed() || material < 0 ||
        !cybersand::material_finish::valid_value(material) || state_b < 0 || state_b > 255 ||
        size.x < 1 || size.y < 1 || size.x > extent_.x || size.y > extent_.y ||
        !in_bounds(origin.x, origin.y) || !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                                                   static_cast<std::int64_t>(origin.y) + size.y - 1)) return false;
    const auto value = static_cast<cybersand::Material>(material & 65535);
    const auto look = static_cast<std::uint8_t>(material >> 16);
    if (world_->wave_flow_enabled() && value == cybersand::Material::Water && state_b != 0)
        return false; // Do not report success for an unsupported coherent write.
    const auto state_a = value == cybersand::Material::Water
        ? world_->config().water_experiment_policy.maximum()
        : static_cast<std::uint16_t>(cybersand::MaterialRules::descriptor(value).initial_state_a);
    for (auto y = origin.y; y < origin.y + size.y; ++y)
        for (auto x = origin.x; x < origin.x + size.x; ++x)
        {
            (void)world_->set_cell_state(x, y, value, state_a,
                                       static_cast<std::uint8_t>(state_b));
            if (look != 0U) (void)world_->set_finish(x, y, look);
        }
    ++revision_;
    return true;
} catch (const std::exception& error) {
    record_native_failure("diagnostic_fill_rect", error.what());
    return false;
} catch (...) {
    record_native_failure("diagnostic_fill_rect", "unknown native exception");
    return false;
}

Dictionary CyberNativeCellWorld::apply_player_material_field(Vector2i center,
    Vector2 direction, std::int64_t material_id, std::int64_t mode, std::int64_t phase) try {
    if (mechanical_mutation_fenced()) return mechanical_result(false, "native_interval_prepared");
    Dictionary result;
    result["accepted"] = false;
    result["reason"] = "invalid_command";
    if (world_ == nullptr || world_->has_failed()) {
        result["reason"] = "world_failed";
        return result;
    }
    if (!in_bounds(center.x, center.y) || !std::isfinite(direction.x) ||
        !std::isfinite(direction.y) ||
        (material_id != static_cast<std::int64_t>(cybersand::Material::Sand) &&
         material_id != static_cast<std::int64_t>(cybersand::Material::Water)) ||
        mode < 0 || mode > 3 || phase < 0 || phase > 2'147'483'647LL) {
        return result;
    }
    cybersand::PlayerMaterialFieldCommand command;
    command.center_x = center.x;
    command.center_y = center.y;
    command.move_x = direction.x;
    command.move_y = direction.y;
    command.material = static_cast<cybersand::Material>(material_id);
    command.mode = static_cast<std::uint32_t>(mode);
    command.phase = static_cast<std::uint64_t>(phase);
    command.bounds = {0, 0, extent_.x, extent_.y};
    const auto receipt = world_->apply_player_material_field(command);
    using Outcome = cybersand::PlayerMaterialFieldOutcome;
    result["accepted"] = receipt.outcome == Outcome::Applied;
    switch (receipt.outcome) {
        case Outcome::Applied: result["reason"] = "applied"; break;
        case Outcome::WorldFailed: result["reason"] = "world_failed"; break;
        case Outcome::TickInProgress: result["reason"] = "tick_in_progress"; break;
        case Outcome::InvalidCommand: break;
    }
    result["scanned_cells"] = receipt.scanned_cells;
    result["observed_cells"] = receipt.observed_cells;
    result["controlled_cells"] = receipt.controlled_cells;
    result["moved_cells"] = receipt.moved_cells;
    result["movement_steps"] = receipt.movement_steps;
    result["blocked_steps"] = receipt.blocked_steps;
    result["storage_refusals"] = receipt.storage_refusals;
    result["quantity"] = static_cast<std::int64_t>(receipt.quantity);
    result["centroid"] = Vector2(receipt.centroid_x, receipt.centroid_y);
    result["truncated"] = receipt.truncated;
    result["radius"] = cybersand::PlayerMaterialFieldCommand::kRadius;
    if (receipt.movement_steps > 0U) ++revision_;
    return result;
} catch (const std::exception& error) {
    record_native_failure("apply_player_material_field", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("apply_player_material_field", "unknown native exception");
    return native_failure_status();
}

bool CyberNativeCellWorld::diagnostic_relocate_cell(Vector2i from, Vector2i to) try {
    if (mechanical_mutation_fenced()) return false;
    if (!diagnostic_fixture_ || world_ == nullptr || world_->has_failed() ||
        !in_bounds(from.x, from.y) || !in_bounds(to.x, to.y)) {
        return false;
    }
    const auto source = world_->stored_material(from.x, from.y);
    if (source == cybersand::Material::Empty ||
        cybersand::MaterialRules::is_hard_surface(source)) {
        return false;
    }
    if (!world_->relocate_stored_cell(from.x, from.y, to.x, to.y)) {
        return false;
    }
    ++revision_;
    return true;
} catch (const std::exception& error) {
    record_native_failure("diagnostic_relocate_cell", error.what());
    return false;
} catch (...) {
    record_native_failure("diagnostic_relocate_cell", "unknown native exception");
    return false;
}

Dictionary CyberNativeCellWorld::get_water_experiment_policy() const {
    Dictionary result;
    if (world_ == nullptr) return result;
    const auto& policy = world_->config().water_experiment_policy;
    result["version"] = policy.version();
    result["mass_bits"] = policy.mass_bits();
    result["coherence_ticks"] = policy.coherence_ticks();
    result["rest_policy"] = static_cast<std::uint8_t>(policy.rest_policy());
    result["maximum"] = policy.maximum();
    result["film"] = policy.film();
    result["tolerance"] = policy.tolerance();
    return result;
}

Dictionary CyberNativeCellWorld::liquid_policy_receipt(
    const cybersand::LiquidSolverPolicy& policy, std::int64_t session_generation,
    const cybersand::World* actual) {
    Dictionary result;
    result["version"] = static_cast<std::int64_t>(policy.policy_version());
    result["wire_version"] = static_cast<std::int64_t>(cybersand::LiquidSolverPolicy::kEnvelopeVersion);
    PackedInt32Array envelope;
    for (const auto word : policy.envelope()) envelope.push_back(word);
    result["envelope"] = envelope;
    result["session_generation"] = session_generation;
    result["policy_hash"] = String(policy.policy_hash_hex().c_str());
    result["catalogue_digest"] = String(cybersand::Sha256::hex(policy.catalogue_digest()).c_str());
    result["capability_matrix_digest"] =
        String(cybersand::Sha256::hex(policy.capability_matrix_digest()).c_str());
#if defined(__EMSCRIPTEN__)
    result["platform"] = "web";
#elif defined(_WIN32)
    result["platform"] = "windows";
#elif defined(__APPLE__)
    result["platform"] = "macos";
#else
    result["platform"] = "linux";
#endif
    // A policy equal to this build's default runs only Current defaults; any
    // other admitted policy is a qualified LCB candidate (pressure reference).
    result["admission"] = policy == cybersand::LiquidSolverPolicy{} ? "current_defaults_only"
                                                                    : "qualified_candidate";
    if (actual && actual->wave_flow_enabled()) result["admission"] = "experimental_wave_flow_v1";
    if (actual && actual->config().pressure_bulk_transport) {
        result["admission"]=cybersand::marine_water::maritime_pressure_bulk_profile(actual->config())
            ? "experimental_pressure_bulk_b2_maritime_v1" : "experimental_pressure_bulk_transport";
        result["effective_water_solver"]=cybersand::marine_water::name(*actual);
        result["pressure_bulk_transport"]=true;
    }
    if (actual && actual->wave_flow_enabled()) {
        result["wave_flow_enabled"] = true;
        result["effective_water_solver"] = "wave_flow_v1";
        result["wave_substeps"] = static_cast<std::int64_t>(actual->config().wave_flow.substeps);
    }
    auto id = [](std::string_view text) { return String(std::string(text).c_str()); };
    Array assignments;
    for (const auto& item : policy.assignments()) {
        Dictionary entry;
        entry["material"] = static_cast<std::int64_t>(item.material);
        if (const auto* name = cybersand::liquid_policy_material_name(item.material)) entry["name"] = name;
        entry["requested_family"] = id(cybersand::liquid_solver_family_id(item.requested_family));
        entry["applied_family"] = id(cybersand::liquid_solver_family_id(item.family));
        entry["applied_variant"] = id(cybersand::liquid_solver_variant_id(item.variant));
        assignments.push_back(entry);
    }
    result["assignments"] = assignments;
    for (const auto family_blocks : {true, false}) {
        Array blocks;
        for (const auto& block : family_blocks ? policy.family_blocks() : policy.material_blocks()) {
            Dictionary entry;
            if (family_blocks)
                entry["family"] = id(cybersand::liquid_solver_family_id(
                    static_cast<cybersand::LiquidSolverFamily>(block.owner)));
            else
                entry["material"] = static_cast<std::int64_t>(block.owner);
            entry["block_version"] = static_cast<std::int64_t>(block.version);
            PackedInt32Array values;
            for (const auto value : block.values) values.push_back(value);
            entry["values"] = values;
            blocks.push_back(entry);
        }
        result[family_blocks ? "family_blocks" : "material_blocks"] = blocks;
    }
    Dictionary parameters;
    bool inertial = false;
    for (const auto& assignment : policy.assignments())
        inertial = inertial || assignment.family == cybersand::LiquidSolverFamily::InertialCellularV1;
    if (inertial) {
        const auto effective = actual ? actual->inertial_parameters() : cybersand::inertial_parameters_for_policy(policy);
        Dictionary value;
        value["family_version"] = static_cast<std::int64_t>(cybersand::InertialParameters::kVersion);
        value["block_version"] = static_cast<std::int64_t>(cybersand::InertialParameters::kFamilyBlockVersion);
        value["damping_numerator"] = static_cast<std::int64_t>(effective.damping_numerator);
        value["damping_denominator"] = static_cast<std::int64_t>(cybersand::InertialParameters::kDampingDenominator);
        value["minimum_rule_radius"] = static_cast<std::int64_t>(cybersand::InertialParameters::kExecutionRadius);
        value["extension_identity"] = String(cybersand::Sha256::hex(cybersand::inertial_extension_identity(effective)).c_str());
        value["readback_source"] = actual ? "applied_world" : "validated_policy";
        parameters["inertial_cellular_v1"] = value;
    }
    if (const auto water = policy.assignment(static_cast<std::uint16_t>(cybersand::Material::Water));
        water && water->family == cybersand::LiquidSolverFamily::PressureFlowV1) {
        cybersand::PressureFlowParameters effective;
        for (const auto& block : policy.family_blocks())
            if (block.owner == 3U && block.version == cybersand::LiquidPolicyBuild::kPressureBlockVersion &&
                block.values.size() == 2U) {
                effective.gas_enabled = block.values[0] != 0;
                effective.atmospheric_head_rows = block.values[1];
            }
        Dictionary pressure;
        pressure["family_version"] = static_cast<std::int64_t>(cybersand::PressureFlowParameters::kVersion);
        pressure["gas_enabled"] = effective.gas_enabled;
        pressure["atmospheric_head_rows"] = static_cast<std::int64_t>(effective.atmospheric_head_rows);
        pressure["flow_scale"] = static_cast<std::int64_t>(cybersand::PressureFlowParameters::kFlowScale);
        pressure["compartment_volume_limit"] =
            static_cast<std::int64_t>(cybersand::PressureFlowParameters::kCompartmentVolumeLimit);
        pressure["compartment_capacity"] =
            static_cast<std::int64_t>(actual ? actual->config().pressure_gas_compartment_capacity
                                              : cybersand::PressureFlowParameters::kCompartmentCapacity);
        pressure["acceleration"] = static_cast<std::int64_t>(cybersand::PressureFlowParameters::kAccelNumerator);
        pressure["retain_per_256"] = static_cast<std::int64_t>(cybersand::PressureFlowParameters::kRetain);
        pressure["friction"] = static_cast<std::int64_t>(cybersand::PressureFlowParameters::kFriction);
        pressure["start_dead_band_per_255"] =
            static_cast<std::int64_t>(cybersand::PressureFlowParameters::kStartDeadBand255);
        pressure["moving_dead_band_per_255"] =
            static_cast<std::int64_t>(cybersand::PressureFlowParameters::kMovingDeadBand255);
        pressure["overfill_limit"] = "maximum()";
        pressure["adhesion_film"] = "resting cells only";
        parameters["pressure_flow_v1"] = pressure;
    }
    result["family_parameters"] = parameters;
    result["physical_state_hash_version"] = static_cast<std::int64_t>(actual ? actual->physical_state_hash_version() : (inertial ? 3 : 2));
    result["physical_state_format_version"] = static_cast<std::int64_t>(actual ? actual->physical_state_format_version() : (inertial ? 3 : 2));
    result["minimum_rule_radius"] = static_cast<std::int64_t>(inertial ? cybersand::InertialParameters::kExecutionRadius : 2);
    result["maximum_rule_radius"] = actual ? Variant(static_cast<std::int64_t>(actual->config().maximum_rule_radius)) : Variant();
    result["normalization"] = Variant();
    result["refusal"] = Variant();
    return result;
}

String CyberNativeCellWorld::get_physical_state_hash() const try {
    if (has_failed()) return {};
    char text[17];
    std::snprintf(text, sizeof(text), "%016llx", static_cast<unsigned long long>(world_->physical_state_hash()));
    return String(text);
} catch (const std::exception& error) {
    record_native_failure("get_physical_state_hash", error.what());
    return {};
} catch (...) {
    record_native_failure("get_physical_state_hash", "unknown native exception");
    return {};
}

std::int64_t CyberNativeCellWorld::get_physical_state_hash_version() const {
    return world_ ? static_cast<std::int64_t>(world_->physical_state_hash_version()) : 0;
}

std::int64_t CyberNativeCellWorld::get_physical_state_format_version() const {
    return world_ ? static_cast<std::int64_t>(world_->physical_state_format_version()) : 0;
}

Dictionary CyberNativeCellWorld::inspect_inertial_cell(Vector2i point) const try {
    if (!world_ || world_->has_failed() || point.x < 0 || point.y < 0 || point.x >= extent_.x || point.y >= extent_.y) {
        Dictionary refused; refused["ok"] = false; refused["error"] = "Healthy finite native cell required";
        return refused;
    }
    const auto state = world_->inertial_cell(point.x,point.y);
    Dictionary out;
    out["ok"] = true;
    out["available"] = state.available;
    out["material"] = static_cast<std::int64_t>(world_->stored_material(point.x,point.y));
    out["inertial_family"] = world_->inertial_family(world_->stored_material(point.x,point.y));
    out["vx"] = state.vx; out["vy"] = state.vy; out["ax"] = state.ax; out["ay"] = state.ay;
    out["physical_state_hash_version"] = static_cast<std::int64_t>(world_->physical_state_hash_version());
    return out;
} catch (const std::exception& error) {
    record_native_failure("inspect_inertial_cell", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("inspect_inertial_cell", "unknown native exception");
    return native_failure_status();
}

namespace {
Dictionary gas_compartment_dictionary(const cybersand::GasCompartmentSnapshot& c) {
    Dictionary out;
    out["id"] = static_cast<std::int64_t>(c.id);
    out["generation"] = static_cast<std::int64_t>(c.generation);
    Array parents;
    for (std::size_t i = 0; i < c.parent_count; ++i) parents.push_back(static_cast<std::int64_t>(c.parents[i]));
    out["ancestry"] = parents;
    out["amount"] = static_cast<std::int64_t>(c.amount);
    out["volume"] = static_cast<std::int64_t>(c.volume);
    out["anchor"] = Vector2i(static_cast<std::int32_t>(c.anchor_x), static_cast<std::int32_t>(c.anchor_y));
    out["created_tick"] = static_cast<std::int64_t>(c.created_tick);
    out["topology_revision"] = static_cast<std::int64_t>(c.revision);
    out["gauge_mass"] = static_cast<std::int64_t>(c.gauge);
    out["vent_state"] = "sealed";
    return out;
}
}  // namespace

Dictionary CyberNativeCellWorld::inspect_gas_compartments() const try {
    Dictionary out;
    out["available"] = world_ != nullptr && world_->pressure_flow_enabled();
    if (world_ == nullptr || !world_->pressure_flow_enabled()) return out;
    const auto parameters = world_->pressure_flow_parameters();
    out["gas_enabled"] = parameters.gas_enabled;
    out["compartment_capacity"] = static_cast<std::int64_t>(parameters.gas_compartment_capacity);
    out["atmospheric_head_rows"] = static_cast<std::int64_t>(parameters.atmospheric_head_rows);
    out["topology_revision"] = static_cast<std::int64_t>(world_->gas_topology_revision());
    out["next_id"] = static_cast<std::int64_t>(world_->gas_next_id());
    out["completed_tick"] = static_cast<std::int64_t>(world_->completed_tick_index());
    Array compartments;
    for (const auto& c : world_->gas_compartments()) compartments.push_back(gas_compartment_dictionary(c));
    out["compartments"] = compartments;
    Array history;
    for (const auto& record : world_->gas_history()) {
        auto entry = gas_compartment_dictionary(record.compartment);
        static constexpr const char* kReasons[] = {"", "merged", "split", "vented", "collapsed"};
        entry["vent_state"] = record.reason == cybersand::GasRetireReason::Vented ? "vented" : "retired";
        entry["retired"] = kReasons[static_cast<std::size_t>(record.reason)];
        Array successors;
        for (std::size_t i = 0; i < record.successor_count; ++i)
            successors.push_back(static_cast<std::int64_t>(record.successors[i]));
        entry["successors"] = successors;
        entry["retired_tick"] = static_cast<std::int64_t>(record.tick);
        history.push_back(entry);
    }
    out["history"] = history;
    const auto ledger = world_->gas_ledger();
    Dictionary book;
    book["created"] = static_cast<std::int64_t>(ledger.created);
    book["absorbed"] = static_cast<std::int64_t>(ledger.absorbed);
    book["vented"] = static_cast<std::int64_t>(ledger.vented);
    book["collapsed"] = static_cast<std::int64_t>(ledger.collapsed);
    book["merges"] = static_cast<std::int64_t>(ledger.merges);
    book["splits"] = static_cast<std::int64_t>(ledger.splits);
    book["creations"] = static_cast<std::int64_t>(ledger.creations);
    book["vents"] = static_cast<std::int64_t>(ledger.vents);
    book["collapses"] = static_cast<std::int64_t>(ledger.collapses);
    book["amount_live"] = static_cast<std::int64_t>(ledger.amount_live);
    book["closes"] = ledger.amount_live + ledger.vented + ledger.collapsed == ledger.created + ledger.absorbed;
    out["ledger"] = book;
    return out;
} catch (const std::exception& error) {
    record_native_failure("inspect_gas_compartments", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("inspect_gas_compartments", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::inspect_pressure_cell(Vector2i point) const try {
    Dictionary out;
    out["available"] = false;
    if (world_ == nullptr || !in_bounds(point.x, point.y)) return out;
    const auto state = world_->pressure_cell(point.x, point.y);
    out["available"] = state.available;
    out["material"] = static_cast<std::int64_t>(world_->stored_material(point.x, point.y));
    out["state_a"] = static_cast<std::int64_t>(world_->stored_state_a(point.x, point.y));
    out["overfill"] = static_cast<std::int64_t>(state.overfill);
    out["flow"] = static_cast<std::int64_t>(state.flow);
    String gas = "compartment";
    if (state.gas == cybersand::kAtmosphereLabel) gas = "atmosphere";
    else if (state.gas == cybersand::kVacuumLabel) gas = "vacuum";
    else if (state.gas == 0U) gas = "unresolved";
    out["gas"] = gas;
    out["gas_compartment"] = state.gas == 0U || state.gas >= cybersand::kVacuumLabel
        ? Variant() : Variant(static_cast<std::int64_t>(state.gas));
    return out;
} catch (const std::exception& error) {
    record_native_failure("inspect_pressure_cell", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("inspect_pressure_cell", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::get_pressure_flow_ledger() const try {
    Dictionary out;
    out["available"] = world_ != nullptr && world_->pressure_flow_enabled();
    if (world_ == nullptr || !world_->pressure_flow_enabled()) return out;
    const auto ledger = world_->pressure_flow_ledger();
    out["overfill_converted"] = static_cast<std::int64_t>(ledger.overfill_converted);
    out["overfill_external"] = static_cast<std::int64_t>(ledger.overfill_external);
    out["flow_remainder"] = static_cast<std::int64_t>(ledger.flow_remainder);
    out["contact_loss"] = static_cast<std::int64_t>(ledger.contact_loss);
    out["relief_cells"] = static_cast<std::int64_t>(ledger.relief_cells);
    const auto d = world_->pressure_flow_diagnostics();
    Dictionary diagnostics;
    diagnostics["head_cells"] = static_cast<std::int64_t>(d.head_cells);
    diagnostics["unknown_heads"] = static_cast<std::int64_t>(d.unknown_heads);
    diagnostics["gas_visited"] = static_cast<std::int64_t>(d.gas_visited);
    diagnostics["gas_regions"] = static_cast<std::int64_t>(d.gas_regions);
    diagnostics["atmosphere_regions"] = static_cast<std::int64_t>(d.atmosphere_regions);
    diagnostics["chunk_allocations"] = static_cast<std::int64_t>(d.chunk_allocations);
    diagnostics["woken_blocks"] = static_cast<std::int64_t>(d.woken_blocks);
    out["last_tick"] = diagnostics;
    return out;
} catch (const std::exception& error) {
    record_native_failure("get_pressure_flow_ledger", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("get_pressure_flow_ledger", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::get_liquid_run_receipt(const Dictionary& setup) const try {
    if (has_failed()) return native_failure_status();
    Dictionary out;
    if (world_ == nullptr) return out;
    const auto& config = world_->config();
    cybersand::Sha256 hash;
    const auto put = [&hash](const std::string& value) {
        const auto length = static_cast<std::uint32_t>(value.size());
        const std::array<std::uint8_t, 4> le{static_cast<std::uint8_t>(length), static_cast<std::uint8_t>(length >> 8U),
                                             static_cast<std::uint8_t>(length >> 16U),
                                             static_cast<std::uint8_t>(length >> 24U)};
        hash.update(le);
        hash.update({reinterpret_cast<const std::uint8_t*>(value.data()), value.size()});
    };
    put(std::string("lcb-run-receipt-v1"));
    Dictionary components;
    const auto add = [&](const char* key, const std::string& value) {
        put(key);
        put(value);
        components[key] = String(value.c_str());
    };
    add("policy_hash", world_->liquid_solver_policy().policy_hash_hex());
    const auto& water = config.water_experiment_policy;
    // Append-only assembly (liquid_policy_detail::concat): string&& + string&&
    // front insertion imports a GLIBCXX symbol above the Linux runtime floor.
    using cybersand::liquid_policy_detail::concat;
    add("water_policy", concat(static_cast<int>(water.version()), ":", static_cast<int>(water.mass_bits()), ":",
                               static_cast<int>(water.coherence_ticks()), ":", static_cast<int>(water.rest_policy())));
    std::string transport = "baseline";
    if (config.transport_policy.configured) {
        cybersand::Sha256 transport_hash;
        for (const auto n : config.transport_policy.horizontal) transport_hash.update(std::array<std::uint8_t, 1>{n});
        for (const auto n : config.transport_policy.cadence) transport_hash.update(std::array<std::uint8_t, 1>{n});
        for (const auto& pair : config.transport_policy.pairs)
            transport_hash.update(std::array<std::uint8_t, 6>{pair.mixing, pair.carrying, pair.pickup, pair.packing,
                                                              pair.erosion, pair.permeability});
        transport = cybersand::Sha256::hex(transport_hash.finish());
    }
    add("transport_profile", transport);
    add("interaction_policy", concat(static_cast<int>(config.interaction_policy.downward_support_cells), ":",
                                     static_cast<int>(config.interaction_policy.side_support_cells), ":",
                                     config.interaction_policy.mercury_exchange_period));
    add("workers", concat(config.worker_threads));
    if (config.pubpres_task_completion_barrier) add("task_completion_barrier", "actual_tasks_v1");
    add("backend", concat(static_cast<int>(config.backend)));
    add("scheduler", concat(config.chunk_size, ":", config.activity_block_size, ":", config.scheduling_core_size, ":",
                            config.maximum_rule_radius, ":", config.sleep_after_quiet_ticks));
    add("diagnostic_physics", concat(config.physics_diagnostics.disable_powder_exchange_targets ? 1 : 0, ":",
                                     config.physics_diagnostics.mercury_viscosity));
    add("execution", concat(simulation_window_enabled_ ? "window" : "full", ":", cadence_lod_enabled_ ? "lod" : "nolod",
                            ":", liquid_surface_adhesion_enabled_ ? "adhesion" : "noadhesion"));
    const auto region = world_->simulation_region();
    add("simulation_region", region ? concat(region->x, ":", region->y, ":", region->width, ":", region->height)
                                     : std::string("unrestricted"));
    add("physical_state_hash_version", concat(world_->physical_state_hash_version()));
    // Preserve every default-off receipt byte; the opt-in law has distinct
    // authoritative execution inputs despite reusing the FreeMass carrier.
    if (config.wave_flow.enabled)
        add("wave_flow", concat(cybersand::WaveFlowParameters::kVersion, ":", config.wave_flow.substeps));
    if (world_->inertial_enabled())
        add("inertial_parameter_identity", cybersand::Sha256::hex(cybersand::inertial_extension_identity(world_->inertial_parameters())));
    for (const char* key : {"setup_hash", "seed", "normalization_receipt", "source_revision", "native_binary_sha256",
                            "catalogue_digest"}) {
        const auto value = setup.has(key) ? std::string(String(setup[key]).utf8().get_data()) : std::string("none");
        add(key, value);
    }
    out["receipt_hash"] = String(cybersand::Sha256::hex(hash.finish()).c_str());
    out["components"] = components;
    out["tick"] = static_cast<std::int64_t>(world_->completed_tick_index());
    return out;
} catch (const std::exception& error) {
    record_native_failure("get_liquid_run_receipt", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("get_liquid_run_receipt", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::get_applied_liquid_construction_receipt() const {
    // This is the immutable tick-zero value; ordinary ticks do not recapture it.
    return applied_liquid_construction_receipt_.duplicate(true);
}

void CyberNativeCellWorld::retire_liquid_construction_identity() {
    default_demo_recipe_active_ = false;
    pending_liquid_world_.reset();
    applied_liquid_construction_receipt_.clear();
    liquid_construction_attempt_.clear();
    applied_liquid_setup_ = {};
    applied_liquid_setup_.domain = {0, 0, static_cast<std::uint32_t>(extent_.x), static_cast<std::uint32_t>(extent_.y)};
}

Dictionary CyberNativeCellWorld::get_liquid_construction_attempt() const {
    return liquid_construction_attempt_.duplicate(true);
}


Dictionary CyberNativeCellWorld::get_liquid_solver_policy() const try {
    if (has_failed()) return native_failure_status();
    return liquid_policy_receipt(world_->liquid_solver_policy(),
                                 static_cast<std::int64_t>(liquid_policy_session_generation_),world_.get());
} catch (const std::exception& error) {
    record_native_failure("get_liquid_solver_policy", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("get_liquid_solver_policy", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::get_wave_flow_status() const try {
    Dictionary out;
    if (!world_) return native_failure_status();
    const auto& config = world_->config();
    const auto wave = world_->wave_flow_diagnostics();
    // A bound method must never let an exception reach Godot (that aborts the
    // process). A failed World has no admitted ledger; report it unhealthy.
    cybersand::QuantityLedgerSnapshot quantity{};
    bool ledger_ok = !world_->has_failed();
    if (ledger_ok) {
        try { quantity = world_->quantity_ledger(); }
        catch (const std::exception& error) {
            record_native_failure("get_wave_flow_status", error.what());
            ledger_ok = false; out["ledger_error"] = String(error.what());
        }
    }
    out["enabled"] = world_->wave_flow_enabled();
    out["session_generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    out["healthy"] = !world_->has_failed() && ledger_ok;
    out["transport_configured"] = config.transport_policy.configured;
    out["pressure_gas_compartment_capacity"] = static_cast<std::int64_t>(config.pressure_gas_compartment_capacity);
    // The shared Apply action also owns non-Wave construction controls. Read
    // them from this World, never from the last submitted Workbench request.
    Dictionary construction;
    // Ballistic Water is one parcel pool under every law. Under Wave spill's
    // hybrid release (reported below) throws faces through the same pool.
    const bool wave_spill = world_->wave_flow_enabled() && config.wave_flow.spill.enabled;
    construction["workbench_ballistic"] = world_->ballistic_water_enabled();
    construction["workbench_inertial_signed"] = world_->inertial_parameters().signed_vertical;
    construction["workbench_pressure_bulk"] = config.pressure_bulk_transport;
    construction["workbench_pressure_voyages"] = workbench_ && workbench_->pressure_voyages;
    construction["workbench_pressure_large_repair"] = config.pressure_optimization.head_repair_cell_budget > (4U<<20U);
    construction["workbench_face_release"] = config.ballistic_water.face_release;
    construction["workbench_fine_cores"] = config.scheduling_core_size == 32;
    construction["workbench_face_budget"] = static_cast<std::int64_t>(config.ballistic_water.face_budget);
    construction["workbench_face_speed"] = static_cast<std::int64_t>(config.ballistic_water.face_speed);
    construction["workbench_face_period"] = static_cast<std::int64_t>(config.ballistic_water.face_period);
    construction["workbench_face_min_height"] = static_cast<std::int64_t>(config.ballistic_water.face_min_height);
    construction["pressure_gas_compartment_capacity"] = static_cast<std::int64_t>(config.pressure_gas_compartment_capacity);
    construction["pressure_gas_cadence"] = static_cast<std::int64_t>(config.pressure_gas_cadence);
    construction["pressure_gas_atmosphere_recheck"] = static_cast<std::int64_t>(config.pressure_gas_atmosphere_recheck);
    construction["pressure_gas_atmosphere_cells"] = static_cast<std::int64_t>(config.pressure_gas_atmosphere_cells);
    construction["pressure_bulk_transport"] = config.pressure_bulk_transport;
    construction["pressure_bulk_ballistic_pour"] = static_cast<std::int64_t>(config.pressure_bulk_ballistic_pour);
    construction["pressure_bulk_inertia"] = config.pressure_bulk_inertia;
    out["construction_options"] = construction;
    out["scheduling_core_size"] = static_cast<std::int64_t>(config.scheduling_core_size);
    out["version"] = static_cast<std::int64_t>(cybersand::WaveFlowParameters::kVersion);
    out["substeps"] = static_cast<std::int64_t>(config.wave_flow.substeps);
    Dictionary parameters;
    parameters["active_rows"] = config.wave_flow.active_rows;
    parameters["gain"] = config.wave_flow.gain;
    parameters["deep_gain"] = config.wave_flow.deep_gain;
    parameters["floor_gain"] = config.wave_flow.floor_gain;
    parameters["flux_smoothing"] = config.wave_flow.flux_smoothing;
    parameters["gain_confined"] = config.wave_flow.gain_confined;
    parameters["stiffness"] = config.wave_flow.stiffness;
    parameters["damp_shift"] = config.wave_flow.damp_shift;
    parameters["coast"] = config.wave_flow.coast;
    parameters["level_shift"] = config.wave_flow.level_shift;
    parameters["sleep_after"] = config.wave_flow.sleep_after;
    parameters["wake_peak"] = config.wave_flow.wake_peak;
    parameters["rest_head"] = config.wave_flow.rest_head;
    parameters["stick"] = config.wave_flow.stick;
    parameters["calm"] = config.wave_flow.calm;
    parameters["calm_damp_shift"] = config.wave_flow.calm_damp_shift;
    parameters["maximum_mass"] = config.wave_flow.maximum_mass;
    parameters["empty_pour_shift"] = config.wave_flow.empty_pour_shift;
    parameters["flow_share_shift"] = config.wave_flow.flow_share_shift;
    parameters["adhesion_shift"] = config.wave_flow.adhesion_shift;
    parameters["body_push"] = config.wave_flow.body_push;
    parameters["body_push_by_mass"] = config.wave_flow.body_push_by_mass;
    out["parameters"] = parameters;
    // #1015 hybrid transport: actual applied values (enabled 0 = preceding law).
    {
        Dictionary hybrid;
#define CYBERSAND_HYBRID_READBACK(F) hybrid[#F] = config.wave_flow.hybrid.F;
        hybrid["enabled"] = config.wave_flow.hybrid.enabled;
        WAVE_HYBRID_FIELDS(CYBERSAND_HYBRID_READBACK)
#undef CYBERSAND_HYBRID_READBACK
        hybrid["slot"] = config.wave_flow.hybrid.slot; // DISCHARGE-005 drain slot
        out["hybrid"] = hybrid;
    }
    // WAVE-WATERWALL-001: applied spill configuration and copied counters.
    {
        const auto& s = config.wave_flow.spill;
        const auto flight = world_->ballistic_water_snapshot();
        Dictionary spill;
        spill["enabled"] = wave_spill;
        spill["parcels"] = wave_spill && world_->ballistic_water_enabled() && s.launch_budget > 0;
        spill["full_face"] = s.full_face != 0;
        spill["hybrid"] = config.wave_flow.hybrid.enabled != 0;
        spill["fall"] = s.fall;
        spill["share_shift"] = s.share_shift;
        spill["draw"] = s.draw;
        spill["draw_head"] = s.draw_head;
        spill["deep_draw"] = s.deep_draw;
        spill["stream"] = s.stream;
        spill["launch_min"] = s.launch_min;
        spill["launch_budget"] = s.launch_budget;
        spill["launch_speed"] = s.launch_speed;
        spill["stream_share"] = s.stream_share;
        spill["blobs"] = s.catch_falling;
        spill["stream_draw"] = s.stream_draw;
        spill["sheet_rate"] = s.sheet_rate;
        spill["coyote_ticks"] = s.coyote_ticks;
        spill["spill_units"] = static_cast<std::int64_t>(wave.spill_units);
        spill["relief_units"] = static_cast<std::int64_t>(wave.relief_units);
        spill["spill_faces"] = static_cast<std::int64_t>(wave.spill_faces);
        spill["falling_units"] = static_cast<std::int64_t>(wave.last_falling_units);
        spill["falling_cells"] = static_cast<std::int64_t>(wave.last_falling_cells);
        spill["launched_parcels"] = static_cast<std::int64_t>(wave.launched_parcels);
        spill["launched_units"] = static_cast<std::int64_t>(wave.launched_units);
        spill["launch_refusals"] = static_cast<std::int64_t>(wave.launch_refusals);
        spill["launch_deferrals"] = static_cast<std::int64_t>(wave.launch_deferrals);
        spill["launch_capacity_skips"] = static_cast<std::int64_t>(wave.launch_capacity_skips);
        spill["launch_ms_per_tick"] = wave.ticks == 0U ? 0.0
            : static_cast<double>(wave.launch_nanoseconds) / 1.0e6 / static_cast<double>(wave.ticks);
        spill["parcels_live"] = static_cast<std::int64_t>(flight.live);
        spill["parcels_capacity"] = static_cast<std::int64_t>(flight.capacity);
        spill["parcels_peak"] = static_cast<std::int64_t>(flight.ledger.maximum_live);
        spill["in_flight_units"] = static_cast<std::int64_t>(flight.in_flight_quantity);
        spill["deposited_units"] = static_cast<std::int64_t>(flight.ledger.deposited_quantity);
        spill["deferred_deposits"] = static_cast<std::int64_t>(flight.ledger.deferred_deposits);
        spill["parcel_advance_ms"] = static_cast<double>(flight.last_advance_nanoseconds) / 1.0e6;
        out["spill"] = spill;
    }
    out["workers_requested"] = static_cast<std::int64_t>(config.worker_threads);
    out["workers_observed"] = static_cast<std::int64_t>(last_stats_.worker_threads_observed);
    const auto pool = world_->worker_pool_diagnostics();
    Dictionary completion;
    completion["schema"] = "PUBPRES-TASK-COMPLETION-V1";
    completion["mode"] = pool.task_completion_barrier ? "actual_tasks" : "all_workers";
    // "all_workers" is the setting's old name. Since 31 December 2026 the
    // default calls only the workers a dispatch is worth; this names what runs.
    completion["dispatch"] = pool.task_completion_barrier ? "claimed_tasks" : "called_workers";
    completion["completed_dispatches"] = static_cast<std::int64_t>(pool.completed_dispatches);
    completion["completed_tasks"] = static_cast<std::int64_t>(pool.completed_tasks);
    out["task_completion"] = completion;
    out["maximum_participants"] = static_cast<std::int64_t>(wave.maximum_participants);
    out["ticks"] = static_cast<std::int64_t>(wave.ticks);
    out["rounds"] = static_cast<std::int64_t>(wave.rounds);
    out["last_tasks"] = static_cast<std::int64_t>(wave.last_tasks);
    out["last_solved_chunks"] = static_cast<std::int64_t>(wave.last_solved_chunks);
    out["storage_bytes"] = static_cast<std::int64_t>(wave.storage_bytes);
    out["capacity_refusals"] = static_cast<std::int64_t>(wave.capacity_refusals);
    out["resident_cell_bytes"] = static_cast<std::int64_t>(world_->resident_cell_bytes());
    out["active_chunks"] = static_cast<std::int64_t>(world_->active_chunk_count());
    out["chunks"] = static_cast<std::int64_t>(world_->chunk_count());
    out["water_quantity"] = String::num_uint64(quantity.water_visible + quantity.water_overfill + quantity.water_ballistic);
    out["water_cells"] = static_cast<std::int64_t>(quantity.material_cells[static_cast<std::uint16_t>(cybersand::Material::Water)]);
    out["native_tick_ms"] = simulation_time_ms_;
    out["completed_tick"] = static_cast<std::int64_t>(world_->completed_tick_index());
    if (pubpres_wave_column_probe_) {
        // Existing cumulative native counters: bounded owner-side readback,
        // no new per-cell clocks, pool callbacks or physical authority.
        Dictionary stages;
        stages["schema"] = "PUBPRES-WAVE-COLUMNS-V1";
        stages["experimental_column_tiles"] = false;
        stages["column_slots"] = 1;
        stages["ticks"] = static_cast<std::int64_t>(wave.ticks);
        stages["prepare_ns"] = static_cast<std::int64_t>(wave.prepare_nanoseconds);
        stages["column_ns"] = static_cast<std::int64_t>(wave.column_nanoseconds);
        stages["flux_ns"] = static_cast<std::int64_t>(wave.flux_nanoseconds);
        stages["apply_ns"] = static_cast<std::int64_t>(wave.apply_nanoseconds);
        stages["merge_ns"] = static_cast<std::int64_t>(wave.merge_nanoseconds);
        stages["launch_ns"] = static_cast<std::int64_t>(wave.launch_nanoseconds);
        stages["storage_bytes"] = static_cast<std::int64_t>(wave.storage_bytes);
        out["column_probe"] = stages;
    }
    // Native CYPS6 and the older application-owner save have separate contracts.
    out["physical_save_supported"] = world_->physical_state_format_version()!=0U &&
        !config.settled_discovery_enabled;
    out["legacy_owner_save_supported"] = !world_->wave_flow_enabled();
    out["pixelboats_checkpoint_supported"] = workbench_ != nullptr && !world_->has_failed() && !tracked_cargo_loaded() &&
        !mechanical_.bound && !shard_lab_.is_valid() && !object_shard_m5_ &&
        world_->tick_index()==world_->completed_tick_index() &&
        ((world_->wave_flow_enabled() && world_->physical_state_format_version()==6U) ||
         (workbench_->pressure_voyages && world_->pressure_flow_enabled() && !world_->wave_flow_enabled() &&
          config.pressure_gas_compartment_capacity==1024 &&
          world_->physical_state_format_version()==4U));
    out["extent"] = extent_;
    return out;
} catch (const std::exception& error) {
    record_native_failure("get_wave_flow_status", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("get_wave_flow_status", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::inspect_wave_flow_cell(Vector2i point) const try {
    Dictionary out;
    out["ok"] = false;
    if (!world_ || world_->has_failed() || !in_bounds(point.x, point.y)) return out;
    out["ok"] = true;
    out["enabled"] = world_->wave_flow_enabled();
    out["material"] = static_cast<std::int64_t>(world_->stored_material(point.x, point.y));
    out["stored_mass"] = static_cast<std::int64_t>(world_->stored_state_a(point.x, point.y));
    out["liquid_mass"] = static_cast<std::int64_t>(world_->liquid_mass(point.x, point.y));
    out["face_flux"] = static_cast<std::int64_t>(world_->wave_flow_flux(point.x, point.y));
    return out;
} catch (const std::exception& error) {
    record_native_failure("inspect_wave_flow_cell", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("inspect_wave_flow_cell", "unknown native exception");
    return native_failure_status();
}

std::int64_t CyberNativeCellWorld::get_liquid_policy_session_generation() const {
    return static_cast<std::int64_t>(liquid_policy_session_generation_);
}

bool CyberNativeCellWorld::water_experiment_fill_rect(
    Vector2i origin, Vector2i size, std::int64_t normalized_mass,
    std::int64_t coherence) try {
    if (mechanical_mutation_fenced()) return false;
    if (world_ == nullptr || world_->has_failed() || normalized_mass < 1 ||
        normalized_mass > 255 || coherence < 0 ||
        coherence > world_->config().water_experiment_policy.coherence_ticks() ||
        size.x < 1 || size.y < 1 ||
        !in_bounds(origin.x, origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                   static_cast<std::int64_t>(origin.y) + size.y - 1)) {
        return false;
    }
    if (world_->wave_flow_enabled() && coherence != 0) {
        last_tick_error_ = "Wave Flow does not support coherent Water emission";
        return false; // Validate the entire fill before its first native write.
    }
    const auto& policy = world_->config().water_experiment_policy;
    const auto mass = static_cast<std::uint16_t>(
        (2U * static_cast<std::uint32_t>(normalized_mass) * policy.maximum() + 255U) /
        (2U * 255U));
    // A registered physical source can sit below a candidate lattice's first
    // representable unit. It is a valid, observable zero-delta action, not a
    // runtime failure or hidden accumulation channel.
    if (mass == 0U) return true;
    bool changed = false;
    for (auto y = origin.y; y < origin.y + size.y; ++y) {
        for (auto x = origin.x; x < origin.x + size.x; ++x) {
            if (world_->stored_material(x, y) == cybersand::Material::Water &&
                world_->stored_state_a(x, y) == mass &&
                world_->stored_state_b(x, y) == coherence) {
                continue;
            }
            if (!world_->set_cell_state(x, y, cybersand::Material::Water, mass,
                                        static_cast<std::uint8_t>(coherence))) {
                return false;
            }
            changed = true;
        }
    }
    if (changed) ++revision_;
    return true;
} catch (const std::exception& error) {
    record_native_failure("water_experiment_fill_rect", error.what());
    return false;
} catch (...) {
    record_native_failure("water_experiment_fill_rect", "unknown native exception");
    return false;
}

bool CyberNativeCellWorld::water_experiment_erase_rect(Vector2i origin, Vector2i size) try {
    if (mechanical_mutation_fenced()) return false;
    if (world_ == nullptr || world_->has_failed() || size.x < 1 || size.y < 1 ||
        !in_bounds(origin.x, origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                   static_cast<std::int64_t>(origin.y) + size.y - 1)) {
        return false;
    }
    bool changed = false;
    bool hard_surface_changed = false;
    for (auto y = origin.y; y < origin.y + size.y; ++y) {
        for (auto x = origin.x; x < origin.x + size.x; ++x) {
            const auto previous = world_->stored_material(x, y);
            if (previous == cybersand::Material::Empty) continue;
            if (!world_->set_cell_state(x, y, cybersand::Material::Empty, 0U, 0U)) {
                return false;
            }
            changed = true;
            hard_surface_changed = hard_surface_changed ||
                cybersand::MaterialRules::is_hard_surface(previous);
        }
    }
    if (changed) ++revision_;
    if (hard_surface_changed) ++hard_surface_revision_;
    return true;
} catch (const std::exception& error) {
    record_native_failure("water_experiment_erase_rect", error.what());
    return false;
} catch (...) {
    record_native_failure("water_experiment_erase_rect", "unknown native exception");
    return false;
}

Dictionary CyberNativeCellWorld::water_experiment_observation(
    Vector2i origin, Vector2i size) const try {
    if (has_failed()) return native_failure_status();
    Dictionary result;
    if (world_ == nullptr || size.x < 1 || size.y < 1 ||
        !in_bounds(origin.x, origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                   static_cast<std::int64_t>(origin.y) + size.y - 1)) {
        return result;
    }
    std::uint64_t water_integer = 0;
    std::uint64_t water_cells = 0;
    std::uint64_t water_overfill = 0;
    const bool pressure = world_->pressure_flow_enabled();
    for (auto y = origin.y; y < origin.y + size.y; ++y) {
        for (auto x = origin.x; x < origin.x + size.x; ++x) {
            if (world_->stored_material(x, y) == cybersand::Material::Water) {
                water_integer += world_->stored_state_a(x, y);
                if (pressure) water_overfill += world_->pressure_cell(x, y).overfill;
                ++water_cells;
            }
        }
    }
    result["tick"] = world_->tick_index();
    // pressure_flow_v1 quantity is visible state_a plus never-rendered overfill;
    // overfill is identically zero under every other family.
    result["water_visible"] = water_integer;
    result["water_overfill"] = water_overfill;
    water_integer += water_overfill;
    result["water_integer"] = water_integer;
    result["water_cells"] = water_cells;
    result["content_hash"] = String::num_uint64(world_->content_hash(), 16);
    result["state_hash"] = String::num_uint64(world_->state_hash(), 16);
    return result;
} catch (const std::exception& error) {
    record_native_failure("water_experiment_observation", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("water_experiment_observation", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::diagnostic_snapshot(Vector2i origin, Vector2i size, bool include_histogram) const try {
    if (has_failed()) return native_failure_status();
    Dictionary result;
    if (!diagnostic_fixture_ || size.x < 1 || size.y < 1 || size.x > 512 || size.y > 768 ||
        !in_bounds(origin.x, origin.y) || !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                                                   static_cast<std::int64_t>(origin.y) + size.y - 1)) return result;
    std::array<std::int64_t, cybersand::kMaterialDefinitions.size()> counts{}, sum_y{};
    PackedByteArray cells;
    cells.resize(static_cast<std::int64_t>(size.x) * size.y);
    auto* bytes = cells.ptrw();
    std::int64_t water = 0;
    PackedInt32Array wide;
    for (auto y = 0; y < size.y; ++y) for (auto x = 0; x < size.x; ++x) {
        const auto m = static_cast<std::uint16_t>(world_->stored_material(origin.x + x, origin.y + y));
        const auto index = y * size.x + x;
        if (m > 255U && wide.is_empty()) {
            wide.resize(cells.size());
            std::copy_n(bytes,index,wide.ptrw());
        }
        if (!wide.is_empty()) wide.set(index,m);
        else bytes[index] = static_cast<std::uint8_t>(m);
        ++counts[m]; sum_y[m] += y + origin.y;
        // liquid_mass() is an occupancy query and hides cells under a body.
        // Conservation must count authoritative stored mass, including overlap.
        if (m == static_cast<std::uint8_t>(cybersand::Material::Water))
            water += world_->stored_state_a(origin.x + x, origin.y + y);
    }
    Array material_counts, material_sum_y;
    for (std::size_t i = 0; i < counts.size(); ++i) { material_counts.append(counts[i]); material_sum_y.append(sum_y[i]); }
    result["counts"] = material_counts; result["sum_y"] = material_sum_y;
    result["water_mass"] = water;
    if (!wide.is_empty()) result["cells"] = wide;
    else result["cells"] = cells;
    result["hash"] = String::num_uint64(world_->state_hash(), 16);
    result["completed_ticks"] = static_cast<std::int64_t>(world_->completed_tick_index());
    result["attempted_ticks"] = static_cast<std::int64_t>(world_->tick_index());
    result["failed"] = world_->has_failed();
    result["chunks"] = static_cast<std::int64_t>(world_->chunk_count());
    result["active_chunks"] = static_cast<std::int64_t>(world_->active_chunk_count());
    result["cores"] = static_cast<std::int64_t>(last_stats_.scheduled_cores);
    result["chunk_allocations"] = static_cast<std::int64_t>(last_stats_.chunk_allocations);
    if (const auto* diagnostic = world_->physics_diagnostics()) {
        result["overflow"] = static_cast<std::int64_t>(diagnostic->overflow);
        result["histogram_used"] = static_cast<std::int64_t>(diagnostic->used);
        if (include_histogram) {
            Array histogram;
            for (const auto& entry : diagnostic->entries) if (entry.key != 0) {
                Array row; row.append(entry.key); row.append(static_cast<std::int64_t>(entry.count)); histogram.append(row);
            }
            result["histogram"] = histogram;
        }
    }
    return result;
} catch (const std::exception& error) {
    record_native_failure("diagnostic_snapshot", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("diagnostic_snapshot", "unknown native exception");
    return native_failure_status();
}

Array CyberNativeCellWorld::diagnostic_body_metrics() const try {
    Array result;
    if (!body_diagnostics_ || has_failed()) return result;
    for (std::size_t id = 1; id < current_bodies_.size(); ++id) {
        if (!current_bodies_[id].valid) continue;
        const auto& d = (*body_diagnostics_)[id];
        const auto& o = observations_[id];
        const Vector2 pixel{static_cast<double>(world_->transient_contact_impulse_x(static_cast<std::uint16_t>(id))) / 1000.0 * contact_gain_,
                            static_cast<double>(world_->transient_contact_impulse_y(static_cast<std::uint16_t>(id))) / 1000.0 * contact_gain_};
        auto pre_final = o.impulse + pixel;
        if (pre_final.length() > impulse_cap_) {
            pre_final = pre_final.normalized() * impulse_cap_;
        }
        if (o.bearing.y < 0.0) {
            pre_final += o.bearing;
            pre_final.y = std::max(pre_final.y, o.bearing.y);
        }
        Array row;
        row.append(static_cast<std::int64_t>(id)); row.append(current_bodies_[id].sample_serial);
        for (const auto v : {d.displacement, d.boundary, pixel, o.impulse, pre_final}) {
            row.append(v.x); row.append(v.y);
        }
        row.append(static_cast<std::int64_t>(d.intermediate_caps));
        row.append((o.impulse + pixel).length() > impulse_cap_);
        row.append(static_cast<std::int64_t>(o.displaced)); row.append(static_cast<std::int64_t>(o.unresolved));
        Array faces;
        for (const auto count : d.faces) faces.append(static_cast<std::int64_t>(count));
        row.append(faces);
        row.append(d.bearing.x); row.append(d.bearing.y);
        row.append(static_cast<std::int64_t>(d.support_samples));
        result.append(row);
    }
    return result;
} catch (const std::exception& error) {
    record_native_failure("diagnostic_body_metrics", error.what());
    return {};
} catch (...) {
    record_native_failure("diagnostic_body_metrics", "unknown native exception");
    return {};
}

double CyberNativeCellWorld::get_simulation_time_ms() const { return simulation_time_ms_; }
std::int64_t CyberNativeCellWorld::get_worker_threads() const { return worker_threads_; }
String CyberNativeCellWorld::get_backend_name() const { return "native-phased"; }
String CyberNativeCellWorld::get_last_tick_error() const { return last_tick_error_; }
std::int64_t CyberNativeCellWorld::get_tick_failure_count() const {
    return static_cast<std::int64_t>(tick_failure_count_);
}

#include "pressure_optimization_inspection.inc"

#include "workbench_granular_coupling.inc"
#include "pixelboat_flooding.inc"
#include "workbench_hydromechanics.inc"
#include "pixeltanks_terrain_adapter.inc"
#include "pixeltanks_terramechanics_adapter.inc"
#include "water_spray_coupling.inc"
#include "water_driver_coupling.inc"
#include "pixelboats_checkpoint.inc"
#include "material_audition_adapter.inc"
#include "mechanical_native_interval.inc"
#include "object_shard_m5_adapter.inc"
#include "object_shard_m5_native_boundary.inc"
#include "object_shard_m5_sleep_load.inc"

}  // namespace godot
