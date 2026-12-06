// Included inside namespace godot. No RID, second material plane or force
// application: the mechanical World owns the bounded conservative soil history.
bool CyberNativeCellWorld::terramechanics_ready() const noexcept {
    return mechanical_terrain_ && terramechanics_ && world_ && !world_->has_failed() &&
           !world_->is_tick_in_progress() &&
           world_->material_audition_world_id() == terramechanics_world_id_;
}

bool CyberNativeCellWorld::mechanical_terramechanics_configure(Vector2i origin, Vector2i size) {
    return mechanical_terramechanics_configure_profile(origin,size,false);
}
bool CyberNativeCellWorld::mechanical_terramechanics_configure_profile(Vector2i origin, Vector2i size, bool consolidated_shear) {
    return mechanical_terramechanics_configure_experiment(origin,size,consolidated_shear,false);
}
bool CyberNativeCellWorld::mechanical_terramechanics_configure_experiment(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation) {
    return mechanical_terramechanics_configure_pressure_profiles(origin,size,consolidated_shear,pressure_consolidation,false,false);
}
bool CyberNativeCellWorld::mechanical_terramechanics_configure_pressure_profiles(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation, bool distributed_pressure, bool gravity_bounded_berms) {
    return mechanical_terramechanics_configure_bearing_profile(origin,size,consolidated_shear,pressure_consolidation,distributed_pressure,gravity_bounded_berms,false);
}
bool CyberNativeCellWorld::mechanical_terramechanics_configure_bearing_profile(Vector2i origin, Vector2i size, bool consolidated_shear, bool pressure_consolidation, bool distributed_pressure, bool gravity_bounded_berms, bool bearing_redistribution) try {
    if (!mechanical_terrain_ || !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        terramechanics_ready() || size.x < 1 || size.y < 1 ||
        static_cast<std::int64_t>(size.x) * size.y > 8'388'608 ||
        !in_bounds(origin.x, origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                   static_cast<std::int64_t>(origin.y) + size.y - 1)) return false;
    cybersand::terramechanics::LabConfig cfg;
    cfg.world_bounds = {0,0,extent_.x,extent_.y};
    cfg.prepared_region = {origin.x,origin.y,size.x,size.y};
    // The same global budget serves 1..4 assemblies; sparse columns retain
    // history across the full finite landscape without region-edge loss.
    cfg.history_capacity = 16384;
    cfg.bind_native_continuation = true;
    cfg.consolidated_shear = consolidated_shear;
    cfg.pressure_consolidation = pressure_consolidation;
    cfg.distributed_pressure = distributed_pressure;
    cfg.gravity_bounded_berms = gravity_bounded_berms;
    cfg.bearing_redistribution = bearing_redistribution;
    // Per-contact maxima; the fleet owner shares 24576 examinations / 48 moves.
    // Start near the actual probe so the search does not cross the hull.
    cfg.examination_budget = 4096;
    cfg.move_budget = 8;
    cfg.scan_up = 2;
    cfg.scan_down = 32;
    auto candidate = std::make_unique<cybersand::terramechanics::TerrainLab>(*world_,cfg);
    terramechanics_.swap(candidate);
    terramechanics_world_id_ = world_->material_audition_world_id();
    terramechanics_last_tick_ = -1;
    return true;
} catch (const std::exception&) { return false; }

Dictionary CyberNativeCellWorld::mechanical_terramechanics_step(
        const PackedFloat64Array& values, std::int64_t expected_tick, bool unloaded) {
    // Retained single-assembly wire contract. Its explicit global-unloaded
    // witness keeps its historical meaning; the fleet entry permits local recovery.
    Dictionary refused;
    refused["ok"] = false;
    refused["reason"] = "invalid_contact_rows";
    constexpr std::int64_t stride=13;
    if (values.size()%stride != 0 || values.size()>12*stride) return refused;
    const auto count=values.size()/stride;
    PackedFloat64Array fleet;
    fleet.resize(count*15);
    for (std::int64_t i=0;i<count;++i) {
        if (unloaded && values[i*stride+2] == 1 && values[i*stride+3] == 1) {
            refused["reason"] = "contradictory_unloaded_witness"; return refused;
        }
        fleet.set(i*15,1); fleet.set(i*15+1,1);
        for (std::int64_t j=0;j<stride;++j) fleet.set(i*15+j+2,values[i*stride+j]);
    }
    return mechanical_terramechanics_fleet_step(fleet,expected_tick,unloaded);
}

Dictionary CyberNativeCellWorld::mechanical_terramechanics_fleet_step(
        const PackedFloat64Array& values, std::int64_t expected_tick, bool tools_idle) {
    return mechanical_terramechanics_fleet_step_owner_mask(values,expected_tick,tools_idle,0);
}

Dictionary CyberNativeCellWorld::mechanical_terramechanics_fleet_step_owned(
        const PackedFloat64Array& values, std::int64_t expected_tick, bool recovery_safe,
        bool bearing_redistribution_allowed) {
    return mechanical_terramechanics_fleet_step_owner_mask(values,expected_tick,recovery_safe,
        bearing_redistribution_allowed ? 0 : 15);
}

Dictionary CyberNativeCellWorld::mechanical_terramechanics_fleet_step_owner_mask(
        const PackedFloat64Array& values, std::int64_t expected_tick, bool recovery_safe,
        std::int64_t bearing_material_owner_mask) try {
    namespace tm = cybersand::terramechanics;
    Dictionary result;
    result["ok"] = false;
    if (bearing_material_owner_mask < 0 || bearing_material_owner_mask > 15) {
        result["reason"]="invalid_bearing_material_owner_mask";
        return result;
    }
    result["metrics_complete"] = false;
    result["reason"] = "terramechanics_owner_required";
    if (!terramechanics_ready()) return result;
    result["reason"] = "stale_or_wrong_tick";
    if (expected_tick < 0 || expected_tick <= terramechanics_last_tick_ ||
        static_cast<std::uint64_t>(expected_tick) != world_->completed_tick_index()) return result;
    // assembly, generation, then the unchanged 13-value contact projection row.
    constexpr std::int64_t stride=15;
    result["reason"] = "invalid_contact_rows";
    if (values.size()%stride != 0 || values.size()>48*stride) return result;
    const auto count=static_cast<std::size_t>(values.size()/stride);
    std::array<tm::FleetTrackRow,48> rows{};
    const auto* data=values.ptr();
    for (std::size_t i=0;i<count;++i) {
        const auto* v=data+i*stride;
        for (std::int64_t j=0;j<stride;++j) if (!std::isfinite(v[j])) return result;
        for (int j=0;j<2;++j)
            if (v[j]<1 || v[j]>2147483647.0 || v[j]!=std::floor(v[j])) return result;
        if (v[2]<0 || v[2]>5 || v[2]!=std::floor(v[2]) || (v[3]!=0 && v[3]!=1)) return result;
        for (int j=4;j<=6;++j) if (v[j]!=0 && v[j]!=1) return result;
        rows[i]={static_cast<std::uint32_t>(v[0]),static_cast<std::uint32_t>(v[1]),
            {static_cast<unsigned>(v[2]),static_cast<unsigned>(v[3]),v[4]!=0,v[5]!=0,v[6]!=0,
             v[7],v[8],v[9],v[10],v[11],v[12],v[13],v[14]}};
    }
    constexpr double load_scale=8.0; // authored, not SI calibration
    const auto batch=tm::project_fleet_contacts({rows.data(),count},
        terramechanics_->config().prepared_region,load_scale,terramechanics_->config().bearing_redistribution);
    if (batch.status!=tm::FleetStatus::Ok) {
        result["reason"]=String(tm::fleet_status_name(batch.status));
        result["projection_status"]=static_cast<int>(batch.projection_status);
        return result;
    }
    // All identities, pairs and dimensions validate before native material work.
    // Distinct overlapping stations/machines execute in stable identity order.
    terramechanics_last_tick_=expected_tick;
    const auto receipt=tm::apply_fleet(*terramechanics_,batch,recovery_safe,static_cast<std::uint32_t>(bearing_material_owner_mask));
    if (receipt.removed_cells!=0) ++revision_;
    Array observations;
    for (std::size_t i=0;i<receipt.count;++i) {
        const auto& q=receipt.contacts[i];
        const auto& c=q.source.contact;
        Dictionary row;
        row["assembly_id"]=static_cast<std::int64_t>(q.source.assembly);
        row["generation"]=static_cast<std::int64_t>(q.source.generation);
        row["station"]=static_cast<std::int64_t>(q.source.station);
        row["outcome"]=String(tm::outcome_name(q.outcome));
        row["left"]=c.left; row["surface_y"]=c.surface_y;
        row["width"]=static_cast<int>(c.width);
        row["normal_load"]=static_cast<std::int64_t>(c.normal_load);
        row["velocity_q8"]=c.velocity_q8; row["slip_q8"]=c.slip_q8;
        row["pressure_q8"]=static_cast<std::int64_t>(q.pressure_q8);
        row["support_q8"]=static_cast<std::int64_t>(q.support_q8);
        row["traction_q8"]=static_cast<std::int64_t>(q.traction_q8);
        row["traction_capacity_q8"]=static_cast<std::int64_t>(q.traction_capacity_q8);
        row["resistance_q8"]=static_cast<std::int64_t>(q.resistance_q8);
        row["sinkage_q8"]=static_cast<std::int64_t>(q.sinkage_q8);
        row["compaction_q8"]=static_cast<std::int64_t>(q.compaction_q8);
        row["pressure_moves"]=static_cast<std::int64_t>(q.pressure_moves);
        row["pressure_requested_cells"]=static_cast<std::int64_t>(q.pressure_requested_cells);
        row["pressure_stale_samples"]=static_cast<std::int64_t>(q.pressure_stale_samples);
        if (terramechanics_->config().bearing_redistribution) {
            row["bearing_redistribution_moves"]=static_cast<std::int64_t>(q.bearing_redistribution_moves);
            row["transport_span_valid"]=q.source.transport_valid;
            if (q.source.transport_valid) {
                row["transport_left"]=q.source.transport.left;
                row["transport_right"]=q.source.transport.right;
            }
        }
        row["shear_moves"]=static_cast<std::int64_t>(q.shear_moves);
        row["max_sinkage_q8"]=static_cast<std::int64_t>(q.max_sinkage_q8);
        row["supported_columns"]=static_cast<std::int64_t>(q.supported_columns);
        row["examined_cells"]=static_cast<std::int64_t>(q.examined_cells);
        row["removed_cells"]=static_cast<std::int64_t>(q.removed_cells);
        row["deposited_cells"]=static_cast<std::int64_t>(q.deposited_cells);
        row["metrics_complete"]=q.metrics_complete;
        row["work_limited"]=q.work_limited; row["history_limited"]=q.history_limited;
        observations.push_back(row);
    }
    result["ok"]=receipt.ok && !world_->has_failed();
    result["reason"]=receipt.ok ? "admitted" : "conservation_or_budget_failure";
    result["tick"]=expected_tick;
    result["assemblies"]=static_cast<std::int64_t>(batch.assembly_count);
    result["projected_contacts"]=static_cast<std::int64_t>(batch.count);
    result["overlapping_station_pairs"]=static_cast<std::int64_t>(batch.overlapping_station_pairs);
    result["contact_capacity"]=static_cast<std::int64_t>(tm::kFleetContacts);
    result["examination_budget"]=static_cast<std::int64_t>(tm::kFleetBudget.examinations);
    result["move_budget"]=static_cast<std::int64_t>(tm::kFleetBudget.moves);
    result["examined_cells"]=static_cast<std::int64_t>(receipt.examined_cells);
    result["removed_cells"]=static_cast<std::int64_t>(receipt.removed_cells);
    result["deposited_cells"]=static_cast<std::int64_t>(receipt.deposited_cells);
    result["lost_cells"]=static_cast<std::int64_t>(receipt.lost_cells);
    result["history_count"]=static_cast<std::int64_t>(terramechanics_->history_count());
    result["history_capacity"]=static_cast<std::int64_t>(terramechanics_->config().history_capacity);
    result["history_storage_bytes"]=static_cast<std::int64_t>(terramechanics_->history_storage_bytes());
    result["history_hash"]=std::bit_cast<std::int64_t>(terramechanics_->state_hash());
    result["history_hash_columns"]=static_cast<std::int64_t>(terramechanics_->hash_columns_last_call());
    result["metrics_complete"]=receipt.metrics_complete;
    result["work_limited"]=receipt.work_limited; result["history_limited"]=receipt.history_limited;
    result["recovery_applied"]=receipt.recovery_applied;
    result["recovery_deferred"]=!receipt.recovery_applied;
    result["recovery_columns"]=static_cast<std::int64_t>(receipt.recovery.columns_visited);
    result["recovery_loaded_columns"]=static_cast<std::int64_t>(receipt.recovery.loaded_columns);
    result["recovery_deferred_ticks"]=static_cast<std::int64_t>(receipt.recovery.deferred_ticks);
    result["tools_idle"]=recovery_safe;
    result["bearing_material_owner_mask"]=bearing_material_owner_mask;
    result["recovery_moved_cells"]=static_cast<std::int64_t>(receipt.recovery.moved_cells);
    result["recovery_examined_cells"]=static_cast<std::int64_t>(receipt.recovery.examined_cells);
    result["recovery_protection_violations"]=static_cast<std::int64_t>(receipt.recovery_protection_violations);
    PackedInt32Array protected_regions, recovery_moves;
    protected_regions.resize(static_cast<std::int64_t>(batch.count)*4);
    for (std::size_t i=0;i<batch.count;++i) {
        const auto region=tm::protected_footprint(batch.contacts[i].contact,terramechanics_->config());
        const auto at=static_cast<std::int64_t>(i)*4;
        protected_regions.set(at,static_cast<std::int32_t>(region.x));
        protected_regions.set(at+1,static_cast<std::int32_t>(region.y));
        protected_regions.set(at+2,static_cast<std::int32_t>(region.width));
        protected_regions.set(at+3,static_cast<std::int32_t>(region.height));
    }
    recovery_moves.resize(static_cast<std::int64_t>(receipt.recovery.move_count)*5);
    for (std::uint32_t i=0;i<receipt.recovery.move_count;++i) {
        const auto& move=receipt.recovery.moves[i];
        const auto at=static_cast<std::int64_t>(i)*5;
        recovery_moves.set(at,static_cast<std::int32_t>(move.sx));
        recovery_moves.set(at+1,static_cast<std::int32_t>(move.sy));
        recovery_moves.set(at+2,static_cast<std::int32_t>(move.dx));
        recovery_moves.set(at+3,static_cast<std::int32_t>(move.dy));
        recovery_moves.set(at+4,static_cast<std::int32_t>(move.material));
    }
    result["recovery_protected_regions"]=protected_regions; // x,y,width,height
    result["recovery_moves"]=recovery_moves; // source x,y,destination x,y,material
    result["load_scale"]=load_scale;
    if (terramechanics_->config().consolidated_shear) result["soil_profile"]="consolidated_shear_v1";
    if (terramechanics_->config().pressure_consolidation) result["pressure_profile"]="finite_rate_pressure_v1";
    if (terramechanics_->config().gravity_bounded_berms) result["berm_profile"]="gravity_bounded_berms_v1";
    if (terramechanics_->config().bearing_redistribution) {
        result["bearing_redistribution_profile"]="bearing_redistribution_v6";
        result["bearing_redistribution_moves"]=static_cast<std::int64_t>(receipt.bearing_redistribution_moves);
    }
    if (terramechanics_->config().distributed_pressure) {
        result["distributed_pressure_profile"]="distributed_pressure_v1";
        result["pressure_frame_complete"]=receipt.pressure_frame_complete;
        result["pressure_frame_examinations"]=static_cast<std::int64_t>(receipt.pressure_frame_examinations);
        result["pressure_merged_contributions"]=static_cast<std::int64_t>(receipt.pressure_merged_contributions);
        result["pressure_ambiguous_columns"]=static_cast<std::int64_t>(receipt.pressure_ambiguous_columns);
        result["pressure_stale_samples"]=static_cast<std::int64_t>(receipt.pressure_stale_samples);
        result["pressure_supported_load_q8"]=static_cast<std::int64_t>(receipt.pressure_supported_load_q8);
        result["pressure_distributed_load_q8"]=static_cast<std::int64_t>(receipt.pressure_distributed_load_q8);
    }
    result["contacts"]=observations;
    return result;
} catch (const std::exception& error) {
    record_native_failure("mechanical_terramechanics_fleet_step",error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("mechanical_terramechanics_fleet_step","unknown native exception");
    return native_failure_status();
}

PackedByteArray CyberNativeCellWorld::mechanical_terramechanics_save() const try {
    if (!terramechanics_ready()) return {};
    const auto bytes = terramechanics_->save_state();
    PackedByteArray out;
    out.resize(static_cast<std::int64_t>(bytes.size()));
    std::copy(bytes.begin(),bytes.end(),out.ptrw());
    return out;
} catch (const std::exception&) { return {}; }

bool CyberNativeCellWorld::mechanical_terramechanics_restore(const PackedByteArray& bytes) try {
    if (!terramechanics_ready() || terramechanics_last_tick_ != -1 ||
        terramechanics_->history_count() != 0 || bytes.is_empty()) return false;
    std::string error;
    return terramechanics_->restore_state(
        {bytes.ptr(),static_cast<std::size_t>(bytes.size())},error);
} catch (const std::exception&) { return false; }
