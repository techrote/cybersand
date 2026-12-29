#include "cyber_object_shard_lab.hpp"
#include "cybersand/object_shard_contact.hpp"
#include "cybersand/material_appearance.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/transform2d.hpp>
#include <algorithm>
#include <bit>
#include <charconv>
#include <cmath>
#include <limits>
#include <stdexcept>
#include <string>

namespace godot {
namespace os = cybersand::object_shard;
namespace {

String number(std::uint64_t value) { return String::utf8(std::to_string(value).c_str()); }

bool unsigned_value(const Variant& value, std::uint64_t& result) {
    if (value.get_type() == Variant::INT) {
        const std::int64_t integer = value;
        if (integer < 0) return false;
        result = static_cast<std::uint64_t>(integer);
        return true;
    }
    if (value.get_type() != Variant::STRING) return false;
    const CharString text = static_cast<String>(value).utf8();
    const char* first = text.get_data();
    const char* end = first + text.length();
    const auto parsed = std::from_chars(first, end, result);
    return parsed.ec == std::errc{} && parsed.ptr == end && first != end;
}

bool field(const Dictionary& row, const char* key, std::uint64_t& result) {
    return row.has(key) && unsigned_value(row[key], result);
}

bool identity(const Dictionary& row, os::Handle& handle) {
    return field(row, "session", handle.session) && field(row, "id", handle.id) &&
        field(row, "generation", handle.generation);
}

const char* read_edit(const Dictionary& request, os::ShardEditRequest& copied) {
    std::uint64_t cell{},incarnation{},capability{};
    if (!identity(request,copied.shard) || !field(request,"sequence",copied.sequence) ||
        !field(request,"body_generation",copied.body_generation) ||
        !field(request,"geometry_revision",copied.geometry_revision) ||
        !field(request,"pose_serial",copied.pose_serial) ||
        !field(request,"material_revision",copied.material_revision) ||
        !field(request,"cell",cell) || !field(request,"incarnation",incarnation) ||
        !field(request,"capability_version",capability) || cell>UINT32_MAX || incarnation>UINT32_MAX || capability>UINT32_MAX)
        return "InvalidShardEditIdentity";
    const Variant expected_value=request.get("expected",Variant());
    if (expected_value.get_type()!=Variant::DICTIONARY) return "InvalidPayload";
    const Dictionary expected=expected_value;
    for (const auto* key:{"material","state_a","state_b","temperature"})
        if (!expected.has(key) || expected[key].get_type()!=Variant::INT) return "InvalidPayload";
    const auto material=static_cast<std::int64_t>(expected["material"]);
    const auto state_a=static_cast<std::int64_t>(expected["state_a"]);
    const auto state_b=static_cast<std::int64_t>(expected["state_b"]);
    const auto temperature=static_cast<std::int64_t>(expected["temperature"]);
    if (material<0 || material>=static_cast<std::int64_t>(cybersand::kMaterialDefinitions.size()) ||
        state_a<0 || state_a>65535 || state_b<0 || state_b>255 || temperature<-32768 || temperature>32767 ||
        !cybersand::material_definition(static_cast<cybersand::Material>(material)).valid) return "InvalidPayload";
    copied.cell=static_cast<std::uint32_t>(cell);copied.incarnation=static_cast<std::uint32_t>(incarnation);
    copied.capability_version=static_cast<std::uint32_t>(capability);
    copied.expected={static_cast<cybersand::Material>(material),static_cast<std::uint16_t>(state_a),
        static_cast<std::uint8_t>(state_b),static_cast<std::int16_t>(temperature)};
    return nullptr;
}

bool read_selection(const Dictionary& request,os::EditSelection& selection) {
    for (const auto* key:{"probability_ppm","seed","material_filter"})
        if (request.has(key) && request[key].get_type()!=Variant::INT) return false;
    const auto probability=static_cast<std::int64_t>(request.get("probability_ppm",1'000'000));
    const auto seed=static_cast<std::int64_t>(request.get("seed",0));
    const auto filter=static_cast<std::int64_t>(request.get("material_filter",-1));
    if (probability<0 || probability>1'000'000 || seed<0 || filter<-1 ||
        filter>=static_cast<std::int64_t>(cybersand::kMaterialDefinitions.size()) ||
        (filter>=0 && !cybersand::material_definition(static_cast<cybersand::Material>(filter)).valid)) return false;
    selection={static_cast<std::uint32_t>(probability),static_cast<std::uint64_t>(seed),static_cast<std::int32_t>(filter)};
    return true;
}

bool bounded_target(const Dictionary& target) {
    if (target.size()>24 || target.get("expected",Variant()).get_type()!=Variant::DICTIONARY) return false;
    const Dictionary expected=target["expected"];
    if (expected.size()!=4) return false;
    for (const auto* key:{"material","state_a","state_b","temperature"})
        if (expected.get(key,Variant()).get_type()!=Variant::INT) return false;
    const Array keys=target.keys();
    for (int64_t at=0;at<keys.size();++at) {
        if (keys[at].get_type()!=Variant::STRING) return false;
        if (keys[at]==Variant(String("expected"))) continue;
        const auto type=target[keys[at]].get_type();
        if (type!=Variant::INT && type!=Variant::VECTOR2I) return false;
    }
    return true;
}

void batch_receipt(Dictionary& receipt,const os::BatchEditResult& value) {
    const auto& s=value.stats;
#define EDIT_STAT(name) receipt[#name]=static_cast<std::int64_t>(s.name)
    EDIT_STAT(requested_cells);EDIT_STAT(unique_cells);EDIT_STAT(eligible_cells);EDIT_STAT(changed_cells);
    EDIT_STAT(removed_cells);EDIT_STAT(geometry_rebuilds);EDIT_STAT(islands_before);EDIT_STAT(islands_after);
    EDIT_STAT(target_ns);EDIT_STAT(mutation_ns);EDIT_STAT(geometry_ns);
#undef EDIT_STAT
    receipt["native_edit_ns"]=static_cast<std::int64_t>(s.target_ns+s.mutation_ns+s.geometry_ns);
    receipt["changed_owners"]=s.changed_cells>0 ? 1 : 0;
    receipt["batch"]=true;receipt["replayed"]=value.replayed;
    receipt["atomicity"]="one_owner";
    receipt["partial"]=value.result.outcome==os::Outcome::Quarantined && s.changed_cells>0;
}

Dictionary payload(os::Payload cell) {
    Dictionary row;
    row["material"] = static_cast<std::int64_t>(cell.material);
    row["state_a"] = cell.state_a;
    row["state_b"] = cell.state_b;
    row["temperature"] = cell.temperature;
    row["material_name"] = String::utf8(cybersand::material_definition(cell.material).name.data());
    return row;
}

Dictionary motion_pose(const os::PoseSample& pose) {
    Dictionary row;
    row["session"]=static_cast<std::int64_t>(pose.shard.session);
    row["id"]=static_cast<std::int64_t>(pose.shard.id);
    row["generation"]=static_cast<std::int64_t>(pose.shard.generation);
    row["body_generation"]=static_cast<std::int64_t>(pose.body_generation);
    row["geometry_revision"]=static_cast<std::int64_t>(pose.geometry_revision);
    row["pose_serial"]=static_cast<std::int64_t>(pose.pose_serial);
    row["x"]=pose.x;row["y"]=pose.y;row["rotation"]=pose.rotation;
    row["vx"]=pose.vx;row["vy"]=pose.vy;row["angular_velocity"]=pose.angular_velocity;
    row["sleeping"]=pose.sleeping;
    return row;
}

Dictionary motion_diagnostic(const os::MotionDiagnostic& value) {
    Dictionary row;
    row["schema"]="objectshard-motion-rejection-v1";
    row["scope"]="last_native_motion_call; physical interval and actor effects are Main-owned";
    row["valid"]=value.valid;row["stage"]=value.stage;row["predicate"]=value.predicate;
    row["precommit_refusal"]=value.precommit_refusal;
    row["recoverable"]=value.recoverable;
    row["material_committed"]=value.material_committed;
    row["occupancy_committed"]=value.occupancy_committed;
    row["composition_attempted"]=value.composition_attempted;
    row["contact_rolled_back"]=value.contact_rolled_back;
    row["poses_restored"]=value.poses_restored;
    row["occupancy_unchanged"]=value.occupancy_unchanged;
    row["contact_history_pending"]=value.contact_history_pending;
    row["contact_history_blocked"]=value.contact_history_blocked;
    row["contact_history_committed"]=value.contact_history_committed;
    row["contact_history_exposures"]=value.contact_history_exposures;
    row["contact_history_fences"]=value.contact_history_fences;
    row["contact_history_segments"]=value.contact_history_segments;
    row["contact_history_origin_pose_serial"]=static_cast<std::int64_t>(value.contact_history_origin_pose_serial);
    Array constrained_owners;
    for (std::uint32_t at=0;at<value.contact_history_constrained_count;++at)
        constrained_owners.push_back(static_cast<std::int64_t>(value.contact_history_constrained_owners[at]));
    row["contact_history_constrained_owners"]=constrained_owners;
    row["before"]=motion_pose(value.before);row["attempted"]=motion_pose(value.attempted);
#define MOTION_NUMBER(name) row[#name]=value.name
    MOTION_NUMBER(translation);MOTION_NUMBER(rotation);MOTION_NUMBER(corner_travel);
    MOTION_NUMBER(translation_limit);MOTION_NUMBER(rotation_limit);MOTION_NUMBER(corner_limit);
    MOTION_NUMBER(requested_samples);MOTION_NUMBER(available_samples);
    MOTION_NUMBER(source_x);MOTION_NUMBER(source_y);
    MOTION_NUMBER(relocation_probes);MOTION_NUMBER(planned_relocations);
    MOTION_NUMBER(destination_outside);MOTION_NUMBER(destination_occupied);MOTION_NUMBER(destination_structural);
    MOTION_NUMBER(destination_immutable);MOTION_NUMBER(destination_reserved);MOTION_NUMBER(destination_ingress);
    MOTION_NUMBER(composition_outcome);MOTION_NUMBER(contact_arrests);
    MOTION_NUMBER(chain_support_proven);MOTION_NUMBER(arrest_overlap_depth);
    MOTION_NUMBER(arrest_overlap_submitted);MOTION_NUMBER(arrest_overlap_previous);
    row["arrest_overlap_owner"]=static_cast<std::int64_t>(value.arrest_overlap_owner);
    if (value.chain_traced) {
        Dictionary chain;
        chain["owner_compact_slot"]=value.chain_owner_compact_slot==UINT32_MAX ? -1 : static_cast<std::int64_t>(value.chain_owner_compact_slot);
        chain["maximum_translation"]=value.chain_maximum_translation;
        chain["normal"]=Array::make(value.chain_normal_x,value.chain_normal_y);
        chain["fraction"]=value.chain_fraction;chain["outward_support"]=value.chain_outward_support;
        chain["corner_motion"]=value.chain_corner_motion;
        chain["owner_id"]=static_cast<std::int64_t>(value.chain_owner_id);
        chain["penetration_gap"]=value.chain_penetration_gap;
        chain["sweep_gap"]=value.chain_sweep_gap;chain["sweep_fraction"]=value.chain_sweep_fraction;
        chain["sweep_probes"]=static_cast<std::int64_t>(value.chain_sweep_iterations);
        chain["reorders"]=static_cast<std::int64_t>(value.chain_reorders);
        Array directions;
        for (std::size_t d=0;d<4;++d) {
            Dictionary direction;
            direction["dx"]=value.chain_direction_dx[d];direction["dy"]=value.chain_direction_dy[d];
            direction["reason"]=value.chain_direction_reason[d];direction["members"]=value.chain_direction_members[d];
            direction["stop"]=value.chain_direction_stop[d];direction["margin"]=value.chain_direction_margin[d];
            directions.push_back(direction);
        }
        chain["directions"]=directions;
        if (value.chain_neighbourhood[0]) {
            Array rows;
            for (std::size_t r=0;r<11;++r) rows.push_back(String::utf8(value.chain_neighbourhood.data()+r*11,11));
            chain["neighbourhood"]=rows;
        }
        row["chain"]=chain;
    }
    row["material_revision_before"]=static_cast<std::int64_t>(value.material_revision_before);
    row["material_revision_after"]=static_cast<std::int64_t>(value.material_revision_after);
    row["semantic_tick_before"]=static_cast<std::int64_t>(value.semantic_tick_before);
    row["semantic_tick_after"]=static_cast<std::int64_t>(value.semantic_tick_after);
#undef MOTION_NUMBER
    return row;
}

void rgba(std::uint8_t* bytes, cybersand::Material material, std::uint8_t state_b, bool transparent_empty) {
    const auto& color = cybersand::material_definition(material).rgba;
    for (std::size_t component = 0; component < 4; ++component) bytes[component] = color[component];
    if (transparent_empty && material == cybersand::Material::Empty) bytes[3] = 0;
    // This only visualizes the actual native burn countdown; no decorative
    // particle or unowned material is created by the presentation adapter.
    if (material == cybersand::Material::Wood && state_b != 0) {
        bytes[0] = 192; bytes[1] = 82; bytes[2] = 35;
    }
}

Dictionary metrics_value(const os::Metrics& value) {
    Dictionary result;
#define COPY_METRIC(name) result[#name] = static_cast<std::int64_t>(value.name)
    COPY_METRIC(steps); COPY_METRIC(paused_calls); COPY_METRIC(discovered_cells);
    COPY_METRIC(promotions); COPY_METRIC(refusals); COPY_METRIC(chemistry_cells);
    COPY_METRIC(products_created); COPY_METRIC(output_blocked); COPY_METRIC(sand_ingested);
    COPY_METRIC(exposure_overflows); COPY_METRIC(stale_messages); COPY_METRIC(mask_cells);
    COPY_METRIC(ingress_blocked);
    COPY_METRIC(composed_overlap_cells); COPY_METRIC(composed_reuses); COPY_METRIC(fragments); COPY_METRIC(fragment_refusals); COPY_METRIC(reabsorptions);
    COPY_METRIC(batch_edits); COPY_METRIC(batch_requested_cells); COPY_METRIC(batch_changed_cells); COPY_METRIC(batch_geometry_rebuilds);
    COPY_METRIC(batch_target_ns); COPY_METRIC(batch_mutation_ns); COPY_METRIC(batch_geometry_ns);
    COPY_METRIC(relief_searches); COPY_METRIC(relief_cells); COPY_METRIC(relief_relocations); COPY_METRIC(sided_relocations); COPY_METRIC(vented_cells); COPY_METRIC(shed_islands); COPY_METRIC(shed_cells); COPY_METRIC(rubble_lost); COPY_METRIC(shattered_specks); COPY_METRIC(crowded_relocations); COPY_METRIC(laid_bodies); COPY_METRIC(laid_cells); COPY_METRIC(laid_displaced); COPY_METRIC(crumbled_bodies); COPY_METRIC(crumbled_cells); COPY_METRIC(geometry_deferrals); COPY_METRIC(relocation_probes); COPY_METRIC(relocation_probe_limit_hits); COPY_METRIC(protected_contact_reorders); COPY_METRIC(contact_arrests); COPY_METRIC(chain_split_roundings); COPY_METRIC(support_reactions_delivered); COPY_METRIC(support_reactions_reverted);
    COPY_METRIC(shared_wedge_excitations); COPY_METRIC(shared_wedge_retained); COPY_METRIC(shared_wedge_compositions); COPY_METRIC(shared_wedge_energy_refusals);
    COPY_METRIC(contact_touch_admissions); COPY_METRIC(contact_embed_admissions); COPY_METRIC(contact_persistent_arrests); COPY_METRIC(contact_cascade_arrests);
    COPY_METRIC(relocated_cells); COPY_METRIC(relocated_water_cells); COPY_METRIC(relocated_sand_cells);
    COPY_METRIC(relocated_vacated_cells);
    COPY_METRIC(displacement_blocks); COPY_METRIC(displacement_block_followers); COPY_METRIC(displacement_block_persistent); COPY_METRIC(displacement_block_fallbacks); COPY_METRIC(displacement_block_latched);
    COPY_METRIC(overlap_scratch_cleared_cells); COPY_METRIC(overlap_scratch_dense_fallbacks);
    COPY_METRIC(sweep_samples); COPY_METRIC(world_ns); COPY_METRIC(chemistry_ns);
    COPY_METRIC(contact_ns); COPY_METRIC(occupancy_ns); COPY_METRIC(geometry_ns); COPY_METRIC(raster_replays); COPY_METRIC(plan_reuses);
    COPY_METRIC(discovery_ns); COPY_METRIC(terrain_ns); COPY_METRIC(exchange_ns); COPY_METRIC(relocation_ns);
    COPY_METRIC(raster_generate_ns); COPY_METRIC(raster_replay_ns); COPY_METRIC(material_scan_ns);
    COPY_METRIC(destination_ns); COPY_METRIC(compose_ns); COPY_METRIC(swift_ns); COPY_METRIC(head_flow_ns);
    COPY_METRIC(growth_ns); COPY_METRIC(wake_cover); COPY_METRIC(wake_overlap); COPY_METRIC(wake_unchanged);
    COPY_METRIC(wake_sweep); COPY_METRIC(wake_contact); COPY_METRIC(mask_blocks_read); COPY_METRIC(mask_blocks_skipped);
    COPY_METRIC(terrain_scan_ns); COPY_METRIC(terrain_build_ns); COPY_METRIC(terrain_claim_ns);
    COPY_METRIC(terrain_rebuilt); COPY_METRIC(terrain_tiles_checked); COPY_METRIC(terrain_deferred);
    COPY_METRIC(raster_patch_words); COPY_METRIC(raster_patch_passes); COPY_METRIC(raster_paint_cells);
    COPY_METRIC(capture_prepare_ns); COPY_METRIC(capture_seed_ns); COPY_METRIC(capture_geometry_ns);
    COPY_METRIC(capture_validate_ns); COPY_METRIC(capture_debit_ns);
    COPY_METRIC(frontier_finalized); COPY_METRIC(frontier_work);
    COPY_METRIC(snapshot_ns); COPY_METRIC(maximum_pause_ns); COPY_METRIC(maximum_geometry_age);
    COPY_METRIC(maximum_geometry_wait_ns);
    COPY_METRIC(maximum_product_age); COPY_METRIC(coordinator_bytes); COPY_METRIC(world_bytes);
    COPY_METRIC(live_bytes); COPY_METRIC(retained_bytes); COPY_METRIC(peak_bytes);
#undef COPY_METRIC
    result["occupancy_timing_scope"] = "Inclusive of contact capture and conservative overlap relocation; do not sum nested counters";
    result["memory_scope"] = "Accounted native storage lower bound; excludes World non-cell metadata, allocator overhead, Godot and Rapier";
    return result;
}

Dictionary terrain_identity(const os::TerrainReceipt& value) {
    Dictionary result;
    result["id"] = value.id;
    result["revision"] = static_cast<std::int64_t>(value.revision);
    result["digest"] = number(value.digest);
    return result;
}

Dictionary admission_value(const os::AdmissionStatus& value) {
    Dictionary result;
    result["census_complete"] = value.census_complete;
    result["reason"] = os::admission_reason_name(value.reason);
#define ADMISSION_COUNT(name) result[#name] = static_cast<std::int64_t>(value.name)
    ADMISSION_COUNT(pending_mutations); ADMISSION_COUNT(pending_seeds); ADMISSION_COUNT(frontier_cells);
    ADMISSION_COUNT(components); ADMISSION_COUNT(eligible); ADMISSION_COUNT(deferred);
    ADMISSION_COUNT(anchored); ADMISSION_COUNT(unknown_boundary); ADMISSION_COUNT(refused_geometry);
    ADMISSION_COUNT(slots_used); ADMISSION_COUNT(slot_limit); ADMISSION_COUNT(active_bodies);
    ADMISSION_COUNT(largest_cells); ADMISSION_COUNT(work_last); ADMISSION_COUNT(work_peak);
    ADMISSION_COUNT(completed_components); ADMISSION_COUNT(invalidations);
    ADMISSION_COUNT(interrupted_searches); ADMISSION_COUNT(cached_capacity_calls);
#undef ADMISSION_COUNT
    Array candidates;
    for (std::size_t i = 0; i < value.candidate_count && i < value.candidates.size(); ++i) {
        const auto& candidate = value.candidates[i];
        Dictionary row;
        row["x"] = candidate.x; row["y"] = candidate.y;
        row["cells"] = candidate.cells; row["bbox_area"] = candidate.bbox_area;
        row["age"] = static_cast<std::int64_t>(candidate.age);
        row["reason"] = os::admission_reason_name(candidate.reason);
        candidates.push_back(row);
    }
    result["candidates"] = candidates;
    result["age_scope"] = "completed admissions waited, independent of frame rate";
    return result;
}

} // namespace

CyberObjectShardLab::CyberObjectShardLab() : owner_(std::this_thread::get_id()) {}
CyberObjectShardLab::~CyberObjectShardLab() = default;

bool CyberObjectShardLab::owned() const noexcept {
    return owner_ == std::this_thread::get_id() && coordinator_ && !failed_;
}

Dictionary CyberObjectShardLab::refusal(const char* reason) const {
    Dictionary value;
    value["ok"] = false;
    value["outcome"] = reason;
    value["quarantined"] = failed_;
    value["detail"] = failed_ ? failure_ : String(reason);
    return value;
}

Dictionary CyberObjectShardLab::fail(const char* reason) {
    failed_ = true;
    failure_ = reason;
    return refusal("Quarantined");
}

Dictionary CyberObjectShardLab::result(const os::Result& value) const {
    Dictionary row;
    row["ok"] = value.outcome == os::Outcome::Accepted;
    row["outcome"] = os::outcome_name(value.outcome);
    row["detail"] = value.detail;
    row["session"] = static_cast<std::int64_t>(value.shard.session);
    row["id"] = static_cast<std::int64_t>(value.shard.id);
    row["generation"] = static_cast<std::int64_t>(value.shard.generation);
    row["transaction"] = static_cast<std::int64_t>(value.transaction);
    row["phase"] = os::phase_name(value.phase);
    return row;
}

Dictionary CyberObjectShardLab::configure(const Dictionary& configuration) {
    if (owner_ != std::this_thread::get_id()) return refusal("ExclusiveOwnerRequired");
    if (coordinator_) return refusal("AlreadyConfiguredUseReset");
    try {
        os::Config config;
        const Variant scenario_value = configuration.get("scenario", 1);
        const Variant seed_value = configuration.get("seed", 12);
        if (scenario_value.get_type() != Variant::INT || seed_value.get_type() != Variant::INT)
            return refusal("InvalidConfiguration");
        const auto scenario = static_cast<std::int64_t>(scenario_value);
        const auto seed = static_cast<std::int64_t>(seed_value);
        const Variant transfer_limit = configuration.get("transfer_budget", 64);
        if (transfer_limit.get_type() != Variant::INT) return refusal("InvalidConfiguration");
        const auto transfer_budget = static_cast<std::int64_t>(transfer_limit);
        const Variant width_value = configuration.get("width", 192);
        const Variant height_value = configuration.get("height", 128);
        if (width_value.get_type() != Variant::INT || height_value.get_type() != Variant::INT)
            return refusal("InvalidConfiguration");
        const auto width = static_cast<std::int64_t>(width_value);
        const auto height = static_cast<std::int64_t>(height_value);
        if (width < 64 || width > 512 || height < 64 || height > 512 || width * height > 262144)
            return refusal("InvalidConfiguration");
        if (scenario < 0 || scenario > 6 || seed < 0) return refusal("InvalidConfiguration");
        if (transfer_budget < 0 || transfer_budget > 64) return refusal("InvalidConfiguration");
        config.scenario = static_cast<std::uint32_t>(scenario);
        config.seed = static_cast<std::uint64_t>(seed);
        config.transfer_budget = static_cast<std::uint32_t>(transfer_budget);
        config.world_bounds.width = static_cast<std::uint16_t>(width);
        config.world_bounds.height = static_cast<std::uint16_t>(height);
        coordinator_ = std::make_unique<os::Coordinator>(config);
        return snapshot();
    } catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::attach_owner_world(cybersand::World& world, os::Config config) {
    if (owner_ != std::this_thread::get_id()) return refusal("ExclusiveOwnerRequired");
    if (coordinator_) return refusal("AlreadyConfiguredUseReset");
    try {
        coordinator_ = std::make_unique<os::Coordinator>(world, config);
        const auto proof = coordinator_->m4_owner_readback();
        Dictionary receipt;
        receipt["ok"] = coordinator_->same_world_attached(world) && proof.world_available;
        receipt["outcome"] = receipt["ok"] ? "AttachedSameWorld" : "AttachmentRefused";
        receipt["session"] = static_cast<std::int64_t>(proof.session);
        receipt["world_incarnation"] = static_cast<std::int64_t>(proof.world_incarnation);
        receipt["tick"] = static_cast<std::int64_t>(proof.tick);
        return receipt;
    } catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::after_owner_tick() {
    if (!owned() || !coordinator_->same_world_attached(coordinator_->world()))
        return refusal("SameWorldOwnerRequired");
    const auto closed=coordinator_->after_owner_world_tick();
    if (closed.outcome==os::Outcome::Accepted && coordinator_->survey_share()!=0) coordinator_->survey_ahead();
    coordinator_->strain_tick();return result(closed);
}

Dictionary CyberObjectShardLab::reset(std::int64_t scenario, std::int64_t seed) {
    if (owner_ != std::this_thread::get_id() || !coordinator_) return refusal("ExclusiveOwnerRequired");
    if (scenario < 0 || scenario > 6 || seed < 0) return refusal("InvalidConfiguration");
    try {
        const auto outcome = coordinator_->reset(static_cast<std::uint32_t>(scenario), static_cast<std::uint64_t>(seed));
        if (outcome.outcome == os::Outcome::Accepted) { failed_ = false; failure_ = String(); }
        return result(outcome);
    } catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::step(const Array& poses) {
    return advance_native(poses, true);
}

Dictionary CyberObjectShardLab::accept_motion(const Array& poses) {
    return advance_native(poses, false);
}

Dictionary CyberObjectShardLab::constrain_motion(const Array& poses, const String& policy, const Array& owner_ids) {
    if (policy!="previous_native_pose" && policy!="static_terrain_monotone_upward" &&
        policy!="previous_native_pose_group")
        return refusal("InvalidConstraintPolicy");
    return advance_native(poses,false,policy,owner_ids);
}

Dictionary CyberObjectShardLab::advance_native(const Array& poses, bool semantic_step,
        const String& constraint_policy, const Array& owner_ids,
        std::span<const os::MicrofragmentObservation> micro, ShardMotionLane* lane) {
    if (!owned()) return refusal("Fenced");
    if (poses.size() > static_cast<std::int64_t>(coordinator_->config().limits.max_shards) ||
        poses.size() > static_cast<std::int64_t>(os::OwnerReadback::kBodySlots)) return refusal("PoseCapacity");
    if (owner_ids.size()>static_cast<std::int64_t>(os::OwnerReadback::kBodySlots))
        return refusal("ConstraintOwnerCapacity");
    std::array<std::uint64_t,os::OwnerReadback::kBodySlots> selected{};
    for (std::int64_t at=0;at<owner_ids.size();++at) {
        if (owner_ids[at].get_type()!=Variant::INT || static_cast<std::int64_t>(owner_ids[at])<=0)
            return refusal("InvalidConstraintOwner");
        selected[static_cast<std::size_t>(at)]=static_cast<std::uint64_t>(static_cast<std::int64_t>(owner_ids[at]));
    }
    std::array<os::PoseSample, os::OwnerReadback::kBodySlots> copied{};
    for (std::int64_t index = 0; index < poses.size(); ++index) {
        if (poses[index].get_type() != Variant::DICTIONARY) return refusal("InvalidPose");
        const Dictionary row = poses[index];
        auto& pose = copied[static_cast<std::size_t>(index)];
        if (!identity(row, pose.shard) || !field(row, "body_generation", pose.body_generation) ||
            !field(row, "geometry_revision", pose.geometry_revision) || !field(row, "pose_serial", pose.pose_serial))
            return refusal("InvalidPoseIdentity");
        for (const auto* key : {"x", "y", "rotation", "vx", "vy", "angular_velocity"}) {
            if (!row.has(key)) return refusal("InvalidPose");
            const auto type = row[key].get_type();
            if (type != Variant::FLOAT && type != Variant::INT) return refusal("InvalidPose");
        }
        if (!row.has("sleeping") || row["sleeping"].get_type() != Variant::BOOL)
            return refusal("InvalidPose");
        pose.x = row.get("x", 0.0); pose.y = row.get("y", 0.0); pose.rotation = row.get("rotation", 0.0);
        pose.vx = row.get("vx", 0.0); pose.vy = row.get("vy", 0.0);
        pose.angular_velocity = row.get("angular_velocity", 0.0); pose.sleeping = row.get("sleeping", false);
        if (!std::isfinite(pose.x) || !std::isfinite(pose.y) || !std::isfinite(pose.rotation) ||
            !std::isfinite(pose.vx) || !std::isfinite(pose.vy) || !std::isfinite(pose.angular_velocity)) return refusal("InvalidPose");
    }
    try {
        const auto samples = std::span(copied.data(), static_cast<std::size_t>(poses.size()));
        Array identities;
        auto build_identities = [&] {
            for (const auto& pose : samples) {
                Dictionary identity;
                identity["session"] = static_cast<std::int64_t>(pose.shard.session);
                identity["id"] = static_cast<std::int64_t>(pose.shard.id);
                identity["generation"] = static_cast<std::int64_t>(pose.shard.generation);
                identity["body_generation"] = static_cast<std::int64_t>(pose.body_generation);
                identity["geometry_revision"] = static_cast<std::int64_t>(pose.geometry_revision);
                identity["pose_serial"] = static_cast<std::int64_t>(pose.pose_serial);
                identities.push_back(identity);
            }
        };
        // No Godot callback or owner access between submission and join.
        // Keep even the exceptional path inside the lifetime of copied[].
        if (lane) {
            if (semantic_step || !micro.empty() || !constraint_policy.is_empty()) return refusal("MotionLaneScope");
            lane->submit_motion(*coordinator_, samples);
            try { build_identities(); }
            catch (...) { lane->join_motion(); throw; }
        }
        const auto applied = lane ? lane->join_motion() : !micro.empty() ? coordinator_->accept_motion_with_micro(samples,micro) :
            semantic_step ? coordinator_->step(samples) : constraint_policy.is_empty() ?
            coordinator_->accept_motion(samples) : coordinator_->constrain_motion(samples,
                constraint_policy=="previous_native_pose" ? os::MotionConstraintPolicy::PreviousNativePose :
                constraint_policy=="previous_native_pose_group" ? os::MotionConstraintPolicy::PreviousNativePoseGroup :
                    os::MotionConstraintPolicy::StaticTerrainMonotoneUpward,
                std::span(selected.data(),static_cast<std::size_t>(owner_ids.size())));
        Dictionary receipt = result(applied);
        if (!semantic_step) {
            receipt["applied"] = applied.outcome == os::Outcome::Accepted;
            receipt["semantic_tick"] = static_cast<std::int64_t>(coordinator_->world().completed_tick_index());
            if (applied.outcome!=os::Outcome::Accepted)
                receipt["motion_diagnostic"]=motion_diagnostic(coordinator_->motion_diagnostic());
            if (!constraint_policy.is_empty()) {
                const auto& contacts=coordinator_->motion_diagnostic();
                Dictionary history;
                history["committed"]=contacts.contact_history_committed;
                history["pending"]=contacts.contact_history_pending;
                history["blocked"]=contacts.contact_history_blocked;
                history["exposures"]=contacts.contact_history_exposures;
                history["fences"]=contacts.contact_history_fences;
                history["segments"]=contacts.contact_history_segments;
                history["origin_pose_serial"]=static_cast<std::int64_t>(contacts.contact_history_origin_pose_serial);
                Array constrained_owners;
                for (std::uint32_t at=0;at<contacts.contact_history_constrained_count;++at)
                    constrained_owners.push_back(static_cast<std::int64_t>(contacts.contact_history_constrained_owners[at]));
                history["constrained_owners"]=constrained_owners;
                receipt["contact_history"]=history;
                receipt["constraint_policy"]=constraint_policy;
            }
            if (!lane && applied.outcome == os::Outcome::Accepted) build_identities();
            if (lane && applied.outcome != os::Outcome::Accepted) identities.clear();
            receipt["accepted_pose_serials"] = identities;
            // An intermediate M4 transport receipt may omit the full material
            // presentation only when Main can independently compare every
            // actual installed native pose. Copy the bounded owner readback;
            // never echo caller values as evidence of applied coordinates.
            if (applied.outcome == os::Outcome::Accepted) {
                const auto proof = coordinator_->m4_owner_readback();
                Array echoes;
                for (std::size_t index = 0; index < proof.copied_count; ++index) {
                    const auto& body = proof.bodies[index];
                    if (!body.has_body) continue;
                    const auto& pose = body.pose;
                    Dictionary echo;
                    echo["has_body"] = true;
                    echo["session"] = static_cast<std::int64_t>(body.shard.session);
                    echo["id"] = static_cast<std::int64_t>(body.shard.id);
                    echo["generation"] = static_cast<std::int64_t>(body.shard.generation);
                    echo["body_generation"] = static_cast<std::int64_t>(body.body_generation);
                    echo["geometry_revision"] = static_cast<std::int64_t>(pose.geometry_revision);
                    echo["pose_serial"] = static_cast<std::int64_t>(pose.pose_serial);
                    echo["position_x"] = pose.x; echo["position_y"] = pose.y;
                    echo["rotation"] = pose.rotation;
                    echo["vx"] = pose.vx; echo["vy"] = pose.vy;
                    echo["angular_velocity"] = pose.angular_velocity;
                    echo["sleeping"] = pose.sleeping;
                    echoes.push_back(echo);
                }
                receipt["pose_echo_contract"] = "bounded-owner-readback-v1";
                receipt["pose_echo_complete"] = proof.world_available && !proof.paused &&
                    !proof.quarantined && !proof.truncated &&
                    proof.active_count == static_cast<std::uint32_t>(poses.size()) &&
                    echoes.size() == poses.size();
                receipt["applied_pose_echoes"] = echoes;
            }
        }
        return receipt;
    }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::edit_cell(Vector2i position, std::int64_t material,
    std::int64_t state_a, std::int64_t state_b, std::int64_t temperature) {
    if (!owned()) return refusal("Fenced");
    if (material < 0 || material >= static_cast<std::int64_t>(cybersand::kMaterialDefinitions.size()) ||
        state_a < 0 || state_a > 65535 || state_b < 0 || state_b > 255 ||
        temperature < -32768 || temperature > 32767) return refusal("InvalidPayload");
    const auto kind = static_cast<cybersand::Material>(material);
    if (!cybersand::material_definition(kind).valid) return refusal("UnsupportedMaterial");
    try { return result(coordinator_->edit(position.x, position.y, {kind,
        static_cast<std::uint16_t>(state_a), static_cast<std::uint8_t>(state_b), static_cast<std::int16_t>(temperature)})); }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::ignite(Vector2i position) {
    if (!owned()) return refusal("Fenced");
    try { return result(coordinator_->ignite(position.x, position.y)); }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::erase_shard(const Dictionary& request) {
    return act_on_shard(request,os::ShardAction::Erase);
}

Dictionary CyberObjectShardLab::act_on_shard(const Dictionary& request,os::ShardAction action) {
    if (!owned()) return refusal("Fenced");
    os::ShardEditRequest copied;
    if (const auto* error=read_edit(request,copied)) return refusal(error);
    try {
        auto receipt=result(coordinator_->act_on_shard(copied,action));
        const auto* shard=coordinator_->registry().find(copied.shard);
        if (shard) {
            receipt["material_revision"]=static_cast<std::int64_t>(shard->material_revision());
            receipt["geometry_revision"]=static_cast<std::int64_t>(shard->geometry().revision);
            receipt["applied_physics_revision"]=static_cast<std::int64_t>(shard->applied_physics_revision());
            receipt["incarnation"]=copied.cell<shard->area() ? shard->schedule(copied.cell).incarnation : 0;
            const auto readback=coordinator_->m4_owner_readback();
            for (std::size_t i=0;i<readback.copied_count;++i) if (readback.bodies[i].shard==copied.shard) {
                receipt["pose_serial"]=static_cast<std::int64_t>(readback.bodies[i].pose.pose_serial);
                receipt["body_generation"]=static_cast<std::int64_t>(readback.bodies[i].body_generation);
                break;
            }
        }
        receipt["owner"]=static_cast<std::int64_t>(copied.shard.id);
        receipt["cell"]=copied.cell;
        return receipt;
    }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::workbench_action(const Dictionary& request) {
    if (!owned()) return refusal("Fenced");
    const auto proof=coordinator_->m4_owner_readback();
    std::uint64_t session{},incarnation{};
    if (!field(request,"shard_session",session) || session!=proof.session ||
        !field(request,"world_incarnation",incarnation) || incarnation!=proof.world_incarnation)
        return refusal("Retired");
    const String operation=request.get("operation","");
    os::ShardAction action;
    if (operation=="erase") action=os::ShardAction::Erase;
    else if (operation=="ignite") action=os::ShardAction::Ignite;
    else if (operation=="inspect") action=os::ShardAction::Inspect;
    else if (operation=="reabsorb") action=os::ShardAction::Reabsorb;
    else if (operation=="lay") action=os::ShardAction::Lay;
    else if (operation=="crumble") action=os::ShardAction::Crumble;
    else return refusal("UnsupportedAction");
    Dictionary target,receipt;
    if (request.has("targets") || request.has("terrain_cells")) {
        receipt=workbench_batch_action(request,action);
        if (request.get("target",Variant()).get_type()==Variant::DICTIONARY) {
            const Dictionary candidate=request["target"];
            // A malformed refused request must not reach the deep-copy echo
            // below with unbounded caller-controlled nested containers.
            if (candidate.is_empty() || bounded_target(candidate)) target=candidate;
        }
    } else {
        const Variant value=request.get("target",Variant());
        if (value.get_type()!=Variant::DICTIONARY) return refusal("InvalidPayload");
        target=value;
        Dictionary exact=target.duplicate(true);
        exact["session"]=static_cast<std::int64_t>(session);
        exact["id"]=target.get("owner",0);
        exact["sequence"]=static_cast<std::int64_t>(coordinator_->next_transaction());
        exact["capability_version"]=os::kCapabilityVersion;
        receipt=act_on_shard(exact,action);
    }
    receipt["accepted"]=receipt.get("ok",false);
    receipt["same_world"]=true;
    receipt["source_target"]=target.duplicate(true);
    receipt["transaction_id"]=receipt.get("transaction",0);
    if (action==os::ShardAction::Inspect) receipt["receipt_id"]=receipt.get("transaction",0);
    for (const auto* key:{"session","world_generation","transport_generation","owner_epoch",
        "shard_session","world_incarnation","action_id","port_generation","operation","position"})
        receipt[key]=request.get(key,Variant());
    if (!request.has("terrain_cells") && (action==os::ShardAction::Reabsorb || action==os::ShardAction::Lay || action==os::ShardAction::Crumble)) {
        receipt["staged"]=receipt.get("ok",false);receipt["applied"]=false;
        if (static_cast<bool>(receipt.get("ok",false))) reabsorption_receipt_=receipt.duplicate(true);
    }
    return receipt;
}

Dictionary CyberObjectShardLab::workbench_batch_action(const Dictionary& request,os::ShardAction action) {
    if (action!=os::ShardAction::Erase && action!=os::ShardAction::Ignite &&
        (action!=os::ShardAction::Crumble || !request.has("terrain_cells"))) return refusal("UnsupportedAction");
    os::EditSelection selection;
    if (!read_selection(request,selection)) return refusal("InvalidBatchSelection");
    const Variant domain=request.get("domain",String());
    if (domain.get_type()!=Variant::STRING ||
        (domain!=Variant(String()) && domain!=Variant(String("terrain")))) return refusal("InvalidBatchDomain");
    const bool terrain=domain==Variant(String("terrain"));
    if (request.has("targets") == request.has("terrain_cells") ||
        terrain!=request.has("terrain_cells")) return refusal("InvalidBatchDomain");
    const Variant value=request.get(terrain ? "terrain_cells" : "targets",Variant());
    if (value.get_type()!=Variant::ARRAY) return refusal("InvalidBatchTargets");
    const Array targets=value;
    if (targets.is_empty() || targets.size()>os::kMaximumEditCells) return refusal("BatchCapacity");
    if (request.get("position",Variant()).get_type()!=Variant::VECTOR2I ||
        request.get("target",Variant()).get_type()!=Variant::DICTIONARY) return refusal("InvalidBatchPosition");
    const Dictionary first_target=request["target"];
    if (terrain && (!first_target.is_empty() || request["position"]!=targets[0])) return refusal("InvalidTerrainTarget");
    if (!terrain && (!bounded_target(first_target) || request["position"]!=first_target.get("position",Variant())))
        return refusal("InvalidBatchFirstTarget");
    const auto proof=coordinator_->m4_owner_readback();
    struct VisibleCell {std::uint64_t owner{};std::uint32_t cell{};bool structural{};};
    const auto foreground=[&](Vector2i position) {
        VisibleCell visible;
        for (std::size_t at=0;at<proof.copied_count;++at) {
            const auto& b=proof.bodies[at];const auto* shard=coordinator_->registry().find(b.shard);
            if (!shard || !shard->owns_inventory() || b.shard.id<visible.owner) continue;
            const Transform2D pose(static_cast<real_t>(b.pose.rotation),
                Vector2(static_cast<real_t>(b.pose.x),static_cast<real_t>(b.pose.y)));
            const Vector2 local=(pose.affine_inverse().xform(Vector2(position)+Vector2(0.5,0.5))).floor();
            const auto bounds=shard->bounds();
            if (local.x<0 || local.y<0 || local.x>=bounds.width || local.y>=bounds.height) continue;
            const auto cell=static_cast<std::uint32_t>(local.y)*bounds.width+static_cast<std::uint32_t>(local.x);
            if (shard->occupied(cell)) visible={b.shard.id,cell,shard->structural(cell)};
        }
        return visible;
    };
    try {
        Dictionary receipt;
        if (terrain) {
            std::vector<os::WorldEditTarget> copied;
            copied.reserve(static_cast<std::size_t>(targets.size()));
            for (int64_t at=0;at<targets.size();++at) {
                if (targets[at].get_type()!=Variant::VECTOR2I) return refusal("InvalidTerrainTarget");
                const Vector2i position=targets[at];
                if (foreground(position).owner) return refusal("DestinationUnavailable");
                copied.push_back({position.x,position.y,coordinator_->inspect_world(position.x,position.y),
                    coordinator_->world_witness(position.x,position.y)});
            }
            const auto applied=coordinator_->act_on_world_batch(proof.session,coordinator_->next_transaction(),
                coordinator_->world_material_revision(),copied,action,selection);
            receipt=result(applied.result);batch_receipt(receipt,applied);
            receipt["domain"]="terrain";receipt["source_terrain_cells"]=targets.duplicate(true);
            std::sort(copied.begin(),copied.end(),[](const auto& a,const auto& b) {
                return a.y<b.y || (a.y==b.y && a.x<b.x);
            });
            Array changed;
            for (std::size_t at=0;at<copied.size();++at) {
                const auto& before=copied[at];
                if (at && before.x==copied[at-1].x && before.y==copied[at-1].y) continue;
                if (before.expected!=coordinator_->inspect_world(before.x,before.y))
                    changed.push_back(Vector2i(static_cast<int32_t>(before.x),static_cast<int32_t>(before.y)));
            }
            receipt["terrain_changed_cells"]=changed;
        } else {
            const Variant observation_value=request.get("observation",Variant());
            if (observation_value.get_type()!=Variant::DICTIONARY) return refusal("VisiblePublicationRequired");
            const Dictionary observation=observation_value;
            if (request.get("target",Variant()).get_type()!=Variant::DICTIONARY ||
                targets[0].get_type()!=Variant::DICTIONARY || request["target"]!=targets[0])
                return refusal("InvalidBatchFirstTarget");
            // A turned body has cells that no World cell centre falls in, so the
            // visible picker can never name them. A caller editing the body
            // itself may state its local cells. Every pose, geometry, material
            // and incarnation witness below still applies to each one.
            const Variant local_value=request.get("local_cells",false);
            if (local_value.get_type()!=Variant::BOOL) return refusal("InvalidBatchTargets");
            const bool local_cells=local_value;
            std::vector<os::ShardEditRequest> copied;
            copied.reserve(static_cast<std::size_t>(targets.size()));
            for (int64_t at=0;at<targets.size();++at) {
                if (targets[at].get_type()!=Variant::DICTIONARY) return refusal("InvalidBatchTargets");
                const Dictionary target=targets[at];
                if (!bounded_target(target)) return refusal("InvalidBatchTargets");
                if (target.get("position",Variant()).get_type()!=Variant::VECTOR2I) return refusal("InvalidBatchPosition");
                for (const auto* key:{"session","owner_epoch","shard_session","world_incarnation","transport_generation"})
                    if (target.get(key,Variant()).get_type()!=Variant::INT || target.get(key,Variant())!=request.get(key,Variant()))
                        return refusal("Stale");
                if (target.get("publication_sequence",Variant()).get_type()!=Variant::INT ||
                    target.get("publication_sequence",Variant())!=observation.get("publication_sequence",Variant()))
                    return refusal("Stale");
                Dictionary exact=target.duplicate(true);
                exact["session"]=static_cast<std::int64_t>(proof.session);
                exact["id"]=target.get("owner",0);
                exact["sequence"]=static_cast<std::int64_t>(coordinator_->next_transaction());
                exact["capability_version"]=os::kCapabilityVersion;
                os::ShardEditRequest parsed;
                if (const auto* error=read_edit(exact,parsed)) return refusal(error);
                // Use the same Godot value transform as the visible picker,
                // against native's acknowledged pose. Highest owner id is
                // the documented foreground order in the Workbench overlay.
                const Vector2i position=target["position"];
                const auto visible=foreground(position);
                if (local_cells) {
                    const auto* owner=coordinator_->registry().find(parsed.shard);
                    if (!owner || parsed.cell>=owner->area() || !owner->structural(parsed.cell)) return refusal("Stale");
                } else if (!visible.structural || visible.owner!=parsed.shard.id || visible.cell!=parsed.cell) return refusal("Stale");
                copied.push_back(parsed);
            }
            const auto applied=coordinator_->act_on_shard_batch(copied,action,selection);
            receipt=result(applied.result);batch_receipt(receipt,applied);
            receipt["source_targets"]=targets.duplicate(true);
            const auto& first=copied.front();
            const auto* shard=coordinator_->registry().find(first.shard);
            if (shard) {
                receipt["material_revision"]=static_cast<std::int64_t>(shard->material_revision());
                receipt["geometry_revision"]=static_cast<std::int64_t>(shard->geometry().revision);
                receipt["applied_physics_revision"]=static_cast<std::int64_t>(shard->applied_physics_revision());
                receipt["incarnation"]=first.cell<shard->area() ? shard->schedule(first.cell).incarnation : 0;
            }
            for (std::size_t at=0;at<proof.copied_count;++at) if (proof.bodies[at].shard==first.shard) {
                receipt["pose_serial"]=static_cast<std::int64_t>(proof.bodies[at].pose.pose_serial);
                receipt["body_generation"]=static_cast<std::int64_t>(proof.bodies[at].body_generation);break;
            }
            receipt["owner"]=static_cast<std::int64_t>(first.shard.id);receipt["cell"]=first.cell;
        }
        receipt["probability_ppm"]=selection.probability_ppm;
        receipt["seed"]=static_cast<std::int64_t>(selection.seed);receipt["material_filter"]=selection.material_filter;
        return receipt;
    } catch (const std::exception& error) {return fail(error.what());}
}

Dictionary CyberObjectShardLab::ignite_shard(std::int64_t id, std::int64_t generation, std::int64_t cell) {
    if (!owned() || id <= 0 || generation <= 0 || cell < 0 || cell > 65535) return refusal("InvalidShardCell");
    try { return result(coordinator_->ignite_shard({coordinator_->registry().session(),
        static_cast<std::uint64_t>(id), static_cast<std::uint64_t>(generation)}, static_cast<std::uint32_t>(cell))); }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::prepare_next() {
    if (!owned()) return refusal("Fenced");
    try { return result(coordinator_->prepare_next()); }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::acknowledge(const Dictionary& receipt) {
    if (!owned()) return refusal("Fenced");
    os::Acknowledgement ack;
    const String phase = receipt.get("kind", "");
    if (phase == "PhysicsReserved") ack.kind = os::AckKind::PhysicsReserved;
    else if (phase == "TerrainInstalled") ack.kind = os::AckKind::TerrainInstalled;
    else if (phase == "BodyActivated") ack.kind = os::AckKind::BodyActivated;
    else if (phase == "GeometryInstalled") ack.kind = os::AckKind::GeometryInstalled;
    else if (phase == "BodyRetired") ack.kind = os::AckKind::BodyRetired;
    else if (phase == "ReabsorptionFrozen") ack.kind = os::AckKind::ReabsorptionFrozen;
    else if (phase == "ReabsorptionComplete") ack.kind = os::AckKind::ReabsorptionComplete;
    else return refusal("UnsupportedAcknowledgement");
    if (!identity(receipt, ack.shard) || !field(receipt, "transaction", ack.transaction) ||
        !field(receipt, "body_generation", ack.body_generation) || !field(receipt, "payload_digest", ack.payload_digest) ||
        !field(receipt, "geometry_revision", ack.geometry_revision) || !field(receipt, "mask_digest", ack.mask_digest) ||
        !field(receipt, "shape_digest", ack.shape_digest)) return refusal("InvalidAcknowledgementIdentity");
    const Array rows = receipt.get("chunks", Array());
    // One 64 by 64 tile each: the whole of the largest World.
    if (rows.size() > static_cast<std::int64_t>(os::kMaximumAttachedCells / 4096U)) return refusal("TerrainReceiptCapacity");
    std::vector<os::TerrainReceipt> terrain(static_cast<std::size_t>(rows.size()));
    for (std::int64_t index = 0; index < rows.size(); ++index) {
        if (rows[index].get_type() != Variant::DICTIONARY) return refusal("InvalidTerrainReceipt");
        const Dictionary row = rows[index];
        auto& value = terrain[static_cast<std::size_t>(index)];
        std::uint64_t id{};
        if (!field(row, "id", id) || id > std::numeric_limits<std::uint32_t>::max() ||
            !field(row, "revision", value.revision) || !field(row, "digest", value.digest)) return refusal("InvalidTerrainReceipt");
        value.id = static_cast<std::uint32_t>(id);
    }
    ack.terrain = std::span(terrain.data(), static_cast<std::size_t>(rows.size()));
    try {
        auto receipt=result(coordinator_->acknowledge(ack));
        if ((ack.kind==os::AckKind::ReabsorptionFrozen || ack.kind==os::AckKind::ReabsorptionComplete) &&
            static_cast<std::int64_t>(reabsorption_receipt_.get("transaction_id",0))==static_cast<std::int64_t>(ack.transaction)) {
            for (const auto* key:{"source_target","session","world_generation","transport_generation","owner_epoch",
                "shard_session","world_incarnation","action_id","port_generation","operation","position"})
                receipt[key]=reabsorption_receipt_.get(key,Variant());
            receipt["same_world"]=true;receipt["transaction_id"]=static_cast<std::int64_t>(ack.transaction);
            receipt["applied"]=ack.kind==os::AckKind::ReabsorptionComplete && static_cast<bool>(receipt.get("ok",false));
            receipt["world_committed"]=static_cast<bool>(receipt.get("ok",false));
            if (static_cast<bool>(receipt["applied"])) {
                receipt["retired_inventory_cells"]=0;
                PackedInt64Array quantities;
                for (const auto value:coordinator_->world().quantity_ledger().material_cells)
                    quantities.push_back(static_cast<std::int64_t>(value));
                receipt["world_material_counts"]=quantities;
            }
        }
        return receipt;
    }
    catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::cancel(std::int64_t transaction) {
    if (!owned() || transaction < 0) return refusal("InvalidTransaction");
    try { return result(coordinator_->cancel(static_cast<std::uint64_t>(transaction))); }
    catch (const std::exception& error) { return fail(error.what()); }
}

Array CyberObjectShardLab::export_terrain(std::uint64_t epoch, std::span<const os::TerrainChunk> chunks,
        std::uint64_t session, std::uint64_t incarnation) {
    // Only the conversion to Variants is reusable. Compare the actual ordered
    // rectangles too, even for a matching digest. Never retain a coordinator span.
    const bool same_grid = terrain_session_ == session && terrain_incarnation_ == incarnation &&
        terrain_values_.size() == chunks.size();
    // The one place a tile is made anew counts it, so an equal count is an equal grid.
    if (same_grid && epoch != 0U && epoch == terrain_epoch_) return terrain_export_;
    terrain_epoch_ = epoch;
    if (same_grid && std::equal(chunks.begin(), chunks.end(), terrain_values_.begin(),
            [](const auto& a, const auto& b) {
                return a.identity == b.identity && a.x == b.x && a.y == b.y && a.rectangles == b.rectangles;
            })) return terrain_export_;

    // A held synchronization view must survive later edits and replacement.
    Array next;
    next.resize(static_cast<int64_t>(chunks.size()));
    terrain_values_.resize(chunks.size());
    ++terrain_version_; terrain_rectangles_ = 0;
    if (!same_grid) terrain_row_versions_.assign(chunks.size(), terrain_version_);
    for (std::size_t i = 0; i < chunks.size(); ++i) {
        const auto& chunk = chunks[i];
        auto& old = terrain_values_[i];
        terrain_rectangles_ += chunk.rectangles.size();
        if (same_grid && old.identity == chunk.identity && old.x == chunk.x && old.y == chunk.y &&
                old.rectangles == chunk.rectangles) {
            next[static_cast<int64_t>(i)] = static_cast<const Array&>(terrain_export_)[static_cast<int64_t>(i)];
            continue;
        }
        terrain_row_versions_[i] = terrain_version_;
        Dictionary row = terrain_identity(chunk.identity);
        row["session"] = static_cast<std::int64_t>(session);
        PackedInt32Array rectangles;
        rectangles.resize(static_cast<int64_t>(4 * chunk.rectangles.size()));
        auto* dst = rectangles.ptrw();
        for (const auto& rect : chunk.rectangles) {
            *dst++ = static_cast<std::int32_t>(chunk.x + rect.x);
            *dst++ = static_cast<std::int32_t>(chunk.y + rect.y);
            *dst++ = rect.width;
            *dst++ = rect.height;
        }
        row["rectangles"] = rectangles;
        row.make_read_only();
        next[static_cast<int64_t>(i)] = row;
        old = chunk;
    }
    terrain_session_ = session;
    terrain_incarnation_ = incarnation;
    next.make_read_only();
    terrain_export_ = next;
    return terrain_export_;
}

Dictionary CyberObjectShardLab::snapshot(bool include_world, bool full_evidence) {
    return snapshot_impl(include_world, full_evidence, false);
}

// A piece's row has some forty keys and is made for every piece every turn. Each
// key is made once and kept for the life of the library.
#define ROW_KEY(name) ([]() -> const Variant& { static const Variant* const key = new Variant(String(#name)); return *key; }())

// Everything a snapshot reads cell by cell: each piece's payload digest, and the
// per-cell lists of the pieces that changed. Godot storage is made and stored by
// the owner; the World's idle workers only fill plain memory, a piece each.
void CyberObjectShardLab::fill_carriers(std::span<const os::Shard> shards, bool lists) {
    struct Job {
        const os::Shard* shard; std::size_t slot; bool lists;
        PackedByteArray pixels, render;
        PackedInt32Array materials, states_a, states_b, temperature, roles, incarnations;
        std::uint8_t *to_pixel, *to_render;
        std::int32_t *to_material, *to_a, *to_b, *to_temperature, *to_role, *to_incarnation;
    };
    struct Work { std::vector<Job> jobs; decltype(coordinator_->world().config().water_experiment_policy) policy; };
    Work work{{}, coordinator_->world().config().water_experiment_policy};
    work.jobs.reserve(shards.size());
    std::size_t cells = 0;
    for (std::size_t slot = 0; slot < shards.size(); ++slot) {
        const auto& shard = shards[slot];
        if (shard.phase() == os::Phase::Empty || shard.phase() == os::Phase::Retired) continue;
        const auto& cached = carrier_cache_[slot];
        const bool stale = lists && (cached.handle != shard.handle() || cached.material_revision != shard.material_revision());
        if (!stale && !shard.payload_digest_due()) continue;
        Job job{}; job.shard = &shard; job.slot = slot; job.lists = stale;
        if (stale) {
            const auto area = static_cast<std::int64_t>(shard.area());
            job.materials.resize(area); job.pixels.resize(area * 4); job.render.resize(area * 4);
            for (auto* list : {&job.states_a, &job.states_b, &job.temperature, &job.roles, &job.incarnations}) list->resize(area);
            job.to_material = job.materials.ptrw(); job.to_pixel = job.pixels.ptrw(); job.to_render = job.render.ptrw();
            job.to_a = job.states_a.ptrw(); job.to_b = job.states_b.ptrw(); job.to_temperature = job.temperature.ptrw();
            job.to_role = job.roles.ptrw(); job.to_incarnation = job.incarnations.ptrw();
        }
        cells += shard.area();
        work.jobs.push_back(std::move(job));
    }
    if (work.jobs.empty()) return;
    const auto fill = [](void* context, std::size_t index) noexcept {
        const auto& all = *static_cast<const Work*>(context); const auto& job = all.jobs[index]; const auto& shard = *job.shard;
        (void)shard.payload_digest();
        if (!job.lists) return;
        for (std::size_t at = 0; at < shard.area(); ++at) {
            const auto cell = shard.payload(at);
            const auto id = static_cast<std::uint16_t>(cell.material);
            job.to_material[at] = id;
            // The ordinary palette consumes material + projected visual
            // condition. Reuse that read-only contract for owned cells;
            // raw state_a is not a universal condition channel.
            job.to_render[at * 4] = static_cast<std::uint8_t>(id & 255U);
            job.to_render[at * 4 + 1] = cybersand::project_visual_state(cell.material, cell.state_a, cell.state_b, all.policy);
            job.to_render[at * 4 + 2] = static_cast<std::uint8_t>(id >> 8U);
            job.to_render[at * 4 + 3] = 255U;
            job.to_a[at] = cell.state_a; job.to_b[at] = cell.state_b;
            job.to_temperature[at] = cell.temperature; job.to_role[at] = static_cast<std::int32_t>(shard.role(at));
            job.to_incarnation[at] = static_cast<std::int32_t>(shard.schedule(at).incarnation);
            rgba(job.to_pixel + at * 4, cell.material, cell.state_b, true);
        }
    };
    constexpr std::size_t kWorthSharing = 8192;
    if (work.jobs.size() < 2 || cells < kWorthSharing || !coordinator_->world().run_owner_tasks(work.jobs.size(), &work, fill))
        for (std::size_t index = 0; index < work.jobs.size(); ++index) fill(&work, index);
    for (const auto& job : work.jobs) if (job.lists) {
        Dictionary carriers;
        carriers["materials"] = job.materials; carriers["rgba"] = job.pixels; carriers["render_cells"] = job.render;
        carriers["states_a"] = job.states_a; carriers["states_b"] = job.states_b; carriers["temperature"] = job.temperature;
        carriers["roles"] = job.roles; carriers["incarnations"] = job.incarnations;
        carrier_cache_[job.slot] = {job.shard->handle(), job.shard->material_revision(), carriers};
    }
}

Dictionary CyberObjectShardLab::snapshot_impl(bool include_world, bool full_evidence, bool shared_grid, bool frozen, bool changes_only) {
    if (!owned()) return refusal("Fenced");
    try {
        const auto& source = coordinator_->snapshot(include_world);
        // A synchronization projection is only an export optimization. Native
        // snapshot construction and every fresh authoritative observation still
        // run. Aggregate pause/quarantine forces complete payload evidence, but for
        // the owner's own reads between the steps of admitting a piece: a crack makes
        // a dozen of those, and copying every cell of every piece each time was most
        // of its hitch. Transfer custody asks for complete evidence by itself.
        full_evidence = full_evidence || include_world || source.quarantined || (source.paused && !shared_grid);
        Dictionary output;
        output["ok"] = !source.quarantined;
        output["session"] = static_cast<std::int64_t>(source.session);
        output["world_incarnation"] = static_cast<std::int64_t>(source.world_incarnation);
        output["tick"] = static_cast<std::int64_t>(source.tick);
        output["next_transaction"] = static_cast<std::int64_t>(source.next_transaction);
        output["width"] = source.bounds.width; output["height"] = source.bounds.height;
        output["paused"] = source.paused; output["quarantined"] = source.quarantined;
        output["last_result"] = result(source.last_result);
        output["admission"] = admission_value(source.admission);
        PackedInt32Array materials;
        PackedByteArray pixels;
        materials.resize(source.world_materials.size()); pixels.resize(source.world_materials.size() * 4);
        // The coordinator just read every stored material in this snapshot.
        // Only Wood uses additional state for this lab's colour. Keep both
        // packed buffers private and fixed-size until the copies are complete.
        if (!source.world_materials.empty()) {
            std::copy(source.world_materials.begin(), source.world_materials.end(), materials.ptrw());
            auto* const dst = pixels.ptrw();
            for (std::size_t index = 0; index < source.world_materials.size(); ++index) {
                const auto material = static_cast<cybersand::Material>(source.world_materials[index]);
                std::uint8_t burn = 0;
                if (material == cybersand::Material::Wood) {
                    burn = coordinator_->inspect_world(source.bounds.x + static_cast<std::int64_t>(index % source.bounds.width),
                        source.bounds.y + static_cast<std::int64_t>(index / source.bounds.width)).state_b;
                }
                rgba(dst + index * 4, material, burn, false);
            }
        }
        output["world_materials"] = materials; output["world_rgba"] = pixels;
        output["world_pixels_included"] = include_world;
        if (full_evidence) {
            PackedInt64Array world_counts;
            for (const auto count:coordinator_->world().quantity_ledger().material_cells)
                world_counts.push_back(static_cast<std::int64_t>(count));
            output["world_material_counts"]=world_counts;
        }
        const Array grid = export_terrain(source.terrain_epoch, source.terrain_chunks, source.session, source.world_incarnation);
        // Public evidence, including every pending custody barrier, remains
        // independently editable. Only the private sync uses frozen containers.
        output["terrain_version"] = static_cast<std::int64_t>(terrain_version_); output["terrain_rectangles"] = static_cast<std::int64_t>(terrain_rectangles_);
        output["terrain_chunks"] = frozen || (shared_grid && !full_evidence) ? grid : grid.duplicate(true);
        Dictionary promotion;
        promotion["present"] = source.promotion.present;
        if (source.promotion.present) {
            promotion["id"] = static_cast<std::int64_t>(source.promotion.shard.id);
            promotion["transaction"] = static_cast<std::int64_t>(source.promotion.transaction);
            promotion["payload_digest"] = number(source.promotion.payload_digest);
            promotion["phase"] = os::phase_name(source.promotion.phase);
            promotion["captured_tick"] = static_cast<std::int64_t>(source.promotion.captured_tick);
            promotion["fragment"] = source.promotion.source_parent.id != 0;
            promotion["source_parent_id"] = static_cast<std::int64_t>(source.promotion.source_parent.id);
            Array expected;
            for (const auto& chunk : source.promotion.terrain) expected.push_back(terrain_identity(chunk));
            promotion["chunks"] = expected;
        }
        output["promotion"] = promotion;
        Dictionary reabsorption;
        reabsorption["present"]=source.reabsorption.present;
        if (source.reabsorption.present) {
            const auto& staged=source.reabsorption;
            reabsorption["session"]=static_cast<std::int64_t>(staged.shard.session);
            reabsorption["id"]=static_cast<std::int64_t>(staged.shard.id);
            reabsorption["generation"]=static_cast<std::int64_t>(staged.shard.generation);
            reabsorption["body_generation"]=static_cast<std::int64_t>(staged.body_generation);
            reabsorption["transaction"]=static_cast<std::int64_t>(staged.transaction);
            reabsorption["captured_tick"]=static_cast<std::int64_t>(staged.captured_tick);
            reabsorption["payload_digest"]=number(staged.payload_digest);
            reabsorption["geometry_revision"]=static_cast<std::int64_t>(staged.geometry_revision);
            reabsorption["mask_digest"]=number(staged.mask_digest);reabsorption["shape_digest"]=number(staged.shape_digest);
            reabsorption["phase"]=staged.world_committed ? "WorldCommitted" : "Prepared";
            reabsorption["source_target"]=reabsorption_receipt_.get("source_target",Dictionary());
            Array expected;for (const auto& chunk:staged.terrain) expected.push_back(terrain_identity(chunk));
            reabsorption["chunks"]=expected;
        }
        output["reabsorption"]=reabsorption;
        Array shards;
        if (source.shards.size()>carrier_cache_.size()) return fail("CarrierSnapshotCapacity");
        // Ordinary physics needs a complete list of owners for retirement,
        // but full rows only for operations awaiting a receipt. A moving
        // pose alone otherwise recreates every row on every busy turn.
        changes_only = changes_only && shared_grid && !full_evidence && !frozen;
        PackedInt64Array retained;
        if (!changes_only) fill_carriers(source.shards, full_evidence);
        std::size_t slot=0;
        for (const auto& shard : source.shards) {
            auto& cached=carrier_cache_[slot++];
            if (shard.phase() == os::Phase::Empty || shard.phase() == os::Phase::Retired) continue;
            const auto handle = shard.handle();
            const os::BodyView* body = nullptr;
            for (const auto& candidate : source.bodies) if (candidate.shard == handle) { body = &candidate; break; }
            if (changes_only) {
                if (shard.owns_inventory()) retained.push_back(static_cast<std::int64_t>(handle.id));
                if (!(body && body->geometry_pending) &&
                    !(source.promotion.present && source.promotion.shard == handle) &&
                    !(source.reabsorption.present && source.reabsorption.shard == handle)) continue;
            }
            const auto bounds = shard.bounds();
            const auto& geometry = shard.geometry();
            // Within one synchronization most pieces are read several times and
            // change once. Every value below comes from these words, so an equal
            // key is an equal row. Only frozen rows are ever shared.
            const RowKey key{handle.session, handle.id, handle.generation, static_cast<std::uint64_t>(shard.phase()) | (shard.owns_inventory() ? 256U : 0U),
                body ? body->transaction : source.promotion.transaction, body ? body->body_generation + 1U : 0U,
                body ? body->pose.pose_serial : 0U, std::bit_cast<std::uint64_t>(body ? body->pose.x : 0.0), std::bit_cast<std::uint64_t>(body ? body->pose.y : 0.0),
                std::bit_cast<std::uint64_t>(body ? body->pose.rotation : 0.0), std::bit_cast<std::uint64_t>(body ? body->pose.vx : 0.0),
                std::bit_cast<std::uint64_t>(body ? body->pose.vy : 0.0), std::bit_cast<std::uint64_t>(body ? body->pose.angular_velocity : 0.0),
                body ? body->source_parent.id : 0U,
                !body ? 0U : (body->pose.sleeping ? 1U : 0U) | (body->fragment_deferred ? 2U : 0U) | (body->has_body ? 4U : 0U) | (body->geometry_pending ? 8U : 0U) |
                    (body->ingress_fenced ? 16U : 0U) | (body->pocket_open ? 32U + (std::uint64_t{body->pocket_cell} << 8U) : 0U),
                shard.material_revision(), shard.topology_revision(), geometry.revision, shard.applied_physics_revision(), shard.payload_digest()};
            auto& kept = (frozen ? presentation_rows_ : sync_rows_)[slot - 1];
            const bool share = frozen || (shared_grid && !full_evidence);
            if (share && kept.key == key && !kept.row.is_empty()) { shards.push_back(kept.row); continue; }
            Dictionary row;
            row[ROW_KEY(session)] = static_cast<std::int64_t>(handle.session);
            row[ROW_KEY(id)] = static_cast<std::int64_t>(handle.id); row[ROW_KEY(generation)] = static_cast<std::int64_t>(handle.generation);
            row[ROW_KEY(transaction)] = static_cast<std::int64_t>(body ? body->transaction : source.promotion.transaction);
            row[ROW_KEY(lifecycle)] = os::phase_name(shard.phase()); row[ROW_KEY(owns_inventory)] = shard.owns_inventory();
            row[ROW_KEY(origin_x)] = bounds.x; row[ROW_KEY(origin_y)] = bounds.y;
            row[ROW_KEY(width)] = bounds.width; row[ROW_KEY(height)] = bounds.height;
            row[ROW_KEY(body_generation)] = static_cast<std::int64_t>(body && body->body_generation ? body->body_generation : handle.generation);
            row[ROW_KEY(pose_serial)] = static_cast<std::int64_t>(body ? body->pose.pose_serial : 0);
            // A draining domain keeps its last physical release anchor after
            // its RID retires. Capture coordinates never regain pose authority.
            row[ROW_KEY(position_x)] = body ? body->pose.x : static_cast<double>(bounds.x);
            row[ROW_KEY(position_y)] = body ? body->pose.y : static_cast<double>(bounds.y);
            row[ROW_KEY(rotation)] = body ? body->pose.rotation : 0.0;
            row[ROW_KEY(vx)] = body ? body->pose.vx : 0.0;
            row[ROW_KEY(vy)] = body ? body->pose.vy : 0.0;
            row[ROW_KEY(angular_velocity)] = body ? body->pose.angular_velocity : 0.0;
            row[ROW_KEY(sleeping)] = body && body->pose.sleeping;
            row[ROW_KEY(fragment)] = body && body->source_parent.id != 0;
            row[ROW_KEY(fragment_deferred)] = body && body->fragment_deferred;
            row[ROW_KEY(source_parent_id)] = static_cast<std::int64_t>(body ? body->source_parent.id : 0);
            row[ROW_KEY(has_body)] = body && body->has_body;
            row[ROW_KEY(geometry_pending)] = body && body->geometry_pending;
            row[ROW_KEY(ingress_fenced)] = body && body->ingress_fenced;
            row[ROW_KEY(material_revision)] = static_cast<std::int64_t>(shard.material_revision());
            row[ROW_KEY(topology_revision)] = static_cast<std::int64_t>(shard.topology_revision());
            row[ROW_KEY(geometry_revision)] = static_cast<std::int64_t>(geometry.revision);
            row[ROW_KEY(applied_physics_revision)] = static_cast<std::int64_t>(shard.applied_physics_revision());
            row[ROW_KEY(payload_digest)] = number(shard.payload_digest());
            row[ROW_KEY(geometry_digest)] = number(geometry.shape_digest);
            row[ROW_KEY(mask_digest)] = number(geometry.mask_digest); row[ROW_KEY(shape_digest)] = number(geometry.shape_digest);
            row[ROW_KEY(mass)] = geometry.mass.mass; row[ROW_KEY(com_x)] = geometry.mass.com_x; row[ROW_KEY(com_y)] = geometry.mass.com_y;
            row[ROW_KEY(inertia)] = geometry.mass.inertia; row[ROW_KEY(split_pending)] = geometry.split_pending;
            const auto motion=os::contact::motion_domain(shard);
            row[ROW_KEY(motion_contract)]="material-com-reference-v1";
            row[ROW_KEY(motion_reference_x)]=motion.reference.x;row[ROW_KEY(motion_reference_y)]=motion.reference.y;
            row[ROW_KEY(motion_radius)]=motion.valid ? motion.radius : 0.0;
            row[ROW_KEY(motion_rotation_radius)]=motion.valid ? motion.rotation_radius : 0.0;
            row[ROW_KEY(motion_material_revision)]=static_cast<std::int64_t>(shard.material_revision());
            row[ROW_KEY(motion_geometry_revision)]=static_cast<std::int64_t>(geometry.revision);
            row[ROW_KEY(islands)] = geometry.islands;
            const auto counts = shard.counts();
            row[ROW_KEY(structural)] = counts.structural; row[ROW_KEY(products)] = counts.products; row[ROW_KEY(cargo)] = counts.cargo;
            if (body && body->pocket_open) {
                const auto opening = os::contact::pocket_opening(shard, body->pocket_cell);
                if (opening.outcome == os::Outcome::Accepted)
                    row[ROW_KEY(pocket)] = Rect2i(opening.min_x, opening.row, opening.max_x - opening.min_x, 1);
            }
            PackedInt32Array rectangles;
            rectangles.resize(static_cast<std::int64_t>(geometry.shapes.size() * 4));
            auto* rectangle = rectangles.ptrw();
            for (const auto& rect : geometry.shapes) {
                *rectangle++ = rect.x; *rectangle++ = rect.y; *rectangle++ = rect.width; *rectangle++ = rect.height;
            }
            row[ROW_KEY(rectangles)] = rectangles;
            if (full_evidence) {
                // Variant-held packed arrays can retain the same mutable wrapper
                // across Dictionary publication. Copy each carrier at this public
                // boundary: caller fill()/resize() must not poison the native cache
                // or a separately completed material observation.
                if (frozen) {row.merge(cached.values);} else {
                for (const char* name : {"rgba", "render_cells"})
                    row[name] = PackedByteArray(cached.values[name]).duplicate();
                for (const char* name : {"materials", "states_a", "states_b", "temperature", "roles", "incarnations"})
                    row[name] = PackedInt32Array(cached.values[name]).duplicate();
                }
            }
            if (share) { row.make_read_only(); kept.key = key; kept.row = row; }
            shards.push_back(row);
        }
        output["shards"] = shards;
        if (changes_only) output["retained_ids"] = retained;
        if (!full_evidence || frozen) {
            output["evidence_scope"] = frozen ? "presentation" : "synchronization";
            return output;
        }
        Dictionary accounting;
#define COPY_COUNTS(name) { PackedInt64Array counts; for (auto value : source.accounting.name) counts.push_back(static_cast<std::int64_t>(value)); accounting[#name] = counts; }
        COPY_COUNTS(promoted); COPY_COUNTS(ingested); COPY_COUNTS(emitted);
        COPY_COUNTS(created); COPY_COUNTS(destroyed); COPY_COUNTS(expired); COPY_COUNTS(reset_disposed);
        COPY_COUNTS(setup_created); COPY_COUNTS(authored_created); COPY_COUNTS(authored_destroyed); COPY_COUNTS(world_tick_delta);
#undef COPY_COUNTS
        accounting["reset_water_quanta"] = static_cast<std::int64_t>(source.accounting.reset_water_quanta);
        accounting["extinguished"] = static_cast<std::int64_t>(source.accounting.extinguished);
        accounting["accepted_exposures"] = static_cast<std::int64_t>(source.accounting.accepted_exposures);
        accounting["consumed_exposures"] = static_cast<std::int64_t>(source.accounting.consumed_exposures);
        accounting["external_ignitions"] = static_cast<std::int64_t>(source.accounting.external_ignitions);
        accounting["scope"] = "Lifetime ownership ledger, including explicit reset disposal; not session-only totals";
        output["accounting"] = accounting; output["metrics"] = metrics_value(source.metrics);
        output["metrics_scope"] = "Current session counters and maxima, reset at native reset";
        output["lifetime_metrics"] = metrics_value(source.lifetime_metrics);
        output["lifetime_metrics_scope"] = "This native owner instance including reset sessions; canvas replacement creates a new owner";
        return output;
    } catch (const std::exception& error) { return fail(error.what()); }
}

Dictionary CyberObjectShardLab::inspect(Vector2i position) const {
    if (!owned()) return refusal("Fenced");
    Dictionary row = payload(coordinator_->inspect_world(position.x, position.y));
    row["ok"] = true; row["position"] = position; row["owner"] = "World";
    return row;
}

Dictionary CyberObjectShardLab::metrics() const {
    if (!owned()) return refusal("Fenced");
    return metrics_value(coordinator_->metrics());
}

Dictionary CyberObjectShardLab::capabilities() const {
    Dictionary value;
    value["version"] = os::kCapabilityVersion;
    value["implemented_milestone"] = 2;
    value["qualification"] = "M2 experimental source; exact platform/package receipts are separate from capability advertisement";
    value["surface_contact"] = true;
    value["surface_contact_scope"] = "Historical non-consuming Water extinction; selected World Fire ignition opportunity bound to the same Wood incarnation";
    value["reaction"] = true;
    value["selected_lifecycle"] = "Wood combustion; retained Fire to Smoke; Smoke expiry; no internal transport";
    Dictionary rules;
    rules["int.kernel.combustible.burn.v1"] = "Wood only: burn cadence, Water extinction, consumption and real Fire production";
    rules["int.kernel.fire.ignite-smoke.v1"] = "Selected local ignition and Fire expiry; movement stays World-owned after delivery";
    value["selected_rule_ids"] = rules;
    value["mutable_geometry"] = true;
    value["emission"] = true;
    value["emission_scope"] = "Exact Fire/Smoke product transfer; retained cargo release while draining";
    value["ingestion"] = true;
    value["ingestion_scope"] = "Baseline whole-cell Sand through a validated open lodging aperture; cargo never forms structural bonds";
    value["cargo_mass_policy"] = "Retained Sand contributes mass, COM and inertia but does not add a rigid shape";
    value["whole_cell_quantity"] = true;
    value["fractional_quantity"] = false; value["momentum_state_transfer"] = false;
    value["solver_sidecar_transfer"] = false; value["internal_transport"] = false;
    value["persistence_restore"] = false; value["fracture"] = false;
    value["max_bodies"] = 3; value["max_shapes_per_body"] = 256;
    value["transfer_budget_per_tick"] = owner_ == std::this_thread::get_id() && coordinator_
        ? coordinator_->config().transfer_budget : 64;
    value["motion_envelope"] = "Each actual physics segment: at most 4 cells translation, 0.20 radians rotation and 8 cells corner travel; at most 16 segments per semantic step; unresolved complete rotations hold the Lab";
    value["world_solver"] = "Explicit isolated SerialInPlace baseline; production Water defaults unchanged";
    return value;
}

void CyberObjectShardLab::_bind_methods() {
    ClassDB::bind_method(D_METHOD("configure", "configuration"), &CyberObjectShardLab::configure);
    ClassDB::bind_method(D_METHOD("reset", "scenario", "seed"), &CyberObjectShardLab::reset);
    ClassDB::bind_method(D_METHOD("step", "poses"), &CyberObjectShardLab::step);
    ClassDB::bind_method(D_METHOD("accept_motion", "poses"), &CyberObjectShardLab::accept_motion);
    ClassDB::bind_method(D_METHOD("constrain_motion", "poses", "policy", "owner_ids"),
        &CyberObjectShardLab::constrain_motion, DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("edit_cell", "position", "material", "state_a", "state_b", "temperature"), &CyberObjectShardLab::edit_cell);
    ClassDB::bind_method(D_METHOD("erase_shard", "request"), &CyberObjectShardLab::erase_shard);
    ClassDB::bind_method(D_METHOD("ignite", "position"), &CyberObjectShardLab::ignite);
    ClassDB::bind_method(D_METHOD("ignite_shard", "id", "generation", "cell"), &CyberObjectShardLab::ignite_shard);
    ClassDB::bind_method(D_METHOD("prepare_next"), &CyberObjectShardLab::prepare_next);
    ClassDB::bind_method(D_METHOD("acknowledge", "receipt"), &CyberObjectShardLab::acknowledge);
    ClassDB::bind_method(D_METHOD("cancel", "transaction"), &CyberObjectShardLab::cancel);
    ClassDB::bind_method(D_METHOD("snapshot", "include_world", "full_evidence"), &CyberObjectShardLab::snapshot, DEFVAL(true), DEFVAL(true));
    ClassDB::bind_method(D_METHOD("inspect", "position"), &CyberObjectShardLab::inspect);
    ClassDB::bind_method(D_METHOD("capabilities"), &CyberObjectShardLab::capabilities);
    ClassDB::bind_method(D_METHOD("metrics"), &CyberObjectShardLab::metrics);
}

} // namespace godot
