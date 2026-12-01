// Included inside namespace godot. No RID, second material plane or force
// application: the mechanical World owns the bounded conservative soil history.
bool CyberNativeCellWorld::terramechanics_ready() const noexcept {
    return mechanical_terrain_ && terramechanics_ && world_ && !world_->has_failed() &&
           !world_->is_tick_in_progress() &&
           world_->material_audition_world_id() == terramechanics_world_id_;
}

bool CyberNativeCellWorld::mechanical_terramechanics_configure(Vector2i origin, Vector2i size) try {
    if (!mechanical_terrain_ || !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        terramechanics_ready() || size.x < 1 || size.y < 1 ||
        static_cast<std::int64_t>(size.x) * size.y > 32768 ||
        !in_bounds(origin.x, origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x) + size.x - 1,
                   static_cast<std::int64_t>(origin.y) + size.y - 1)) return false;
    cybersand::terramechanics::LabConfig cfg;
    cfg.world_bounds = {0,0,extent_.x,extent_.y};
    cfg.prepared_region = {origin.x,origin.y,size.x,size.y};
    // Six projected stations: at most 24576 examined cells and 48 moves.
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
        const PackedFloat64Array& values, std::int64_t expected_tick, bool unloaded) try {
    namespace tm = cybersand::terramechanics;
    Dictionary result;
    result["ok"] = false;
    result["metrics_complete"] = false;
    result["reason"] = "terramechanics_owner_required";
    if (!terramechanics_ready()) return result;
    result["reason"] = "stale_or_wrong_tick";
    if (expected_tick < 0 || expected_tick <= terramechanics_last_tick_ ||
        static_cast<std::uint64_t>(expected_tick) != world_->completed_tick_index()) return result;
    // station, side, contact, native support, dynamic support, x, y,
    // tangent-x, length, width, half-load, relative speed, belt speed.
    constexpr std::int64_t stride = 13;
    result["reason"] = "invalid_contact_rows";
    if (values.size() % stride != 0 || values.size() > 12 * stride) return result;
    const auto count = static_cast<std::size_t>(values.size() / stride);
    std::array<tm::TrackContactRow,12> rows{};
    const auto* v = values.ptr();
    bool soil_loaded = false;
    for (std::size_t i=0;i<count;++i) {
        const auto* x = v + i*stride;
        for (std::int64_t j=0;j<stride;++j) if (!std::isfinite(x[j])) return result;
        if (x[0] < 0 || x[0] > 5 || x[0] != std::floor(x[0]) ||
            (x[1] != 0 && x[1] != 1)) return result;
        for (int j=2;j<=4;++j) if (x[j] != 0 && x[j] != 1) return result;
        rows[i] = {static_cast<unsigned>(x[0]),static_cast<unsigned>(x[1]),
            x[2]!=0,x[3]!=0,x[4]!=0,x[5],x[6],x[7],x[8],x[9],x[10],x[11],x[12]};
        soil_loaded = soil_loaded || (rows[i].contact && rows[i].native_support);
    }
    constexpr double load_scale = 8.0; // authored, not SI calibration
    const auto batch = tm::project_track_contacts(
        std::span<const tm::TrackContactRow>{rows.data(),count},load_scale);
    if (batch.status != tm::TrackContactStatus::Ok || batch.count > 6) {
        result["reason"] = "projection_refused";
        result["projection_status"] = static_cast<int>(batch.status);
        return result;
    }
    if (unloaded && soil_loaded) {
        result["reason"] = "contradictory_unloaded_witness"; return result;
    }
    const auto region = terramechanics_->config().prepared_region;
    // Admit the entire batch before mutation. One history sample per column.
    for (std::size_t i=0;i<batch.count;++i) {
        const auto& c = batch.contacts[i];
        const auto right = c.left + c.width;
        if (c.left < region.x || right > region.x+region.width ||
            c.surface_y < region.y || c.surface_y >= region.y+region.height) {
            result["reason"] = "outside_prepared_region"; return result;
        }
        for (std::size_t j=0;j<i;++j) {
            const auto& d = batch.contacts[j];
            if (c.left < d.left+d.width && d.left < right) {
                result["reason"] = "overlapping_station_columns"; return result;
            }
        }
    }
    terramechanics_last_tick_ = expected_tick;
    std::uint32_t examined=0, removed=0, deposited=0, lost=0;
    bool complete=true, work_limited=false, history_limited=false;
    Array observations;
    for (std::size_t i=0;i<batch.count;++i) {
        const auto& c = batch.contacts[i];
        const auto q = terramechanics_->apply(c);
        examined += q.examined_cells; removed += q.removed_cells;
        deposited += q.deposited_cells; lost += q.lost_cells;
        complete = complete && q.metrics_complete && q.outcome == tm::ContactOutcome::Applied;
        work_limited = work_limited || q.work_limited;
        history_limited = history_limited || q.history_limited;
        Dictionary row;
        row["outcome"] = String(tm::outcome_name(q.outcome));
        row["left"] = c.left; row["surface_y"] = c.surface_y;
        row["width"] = static_cast<int>(c.width);
        row["normal_load"] = static_cast<std::int64_t>(c.normal_load);
        row["velocity_q8"] = c.velocity_q8; row["slip_q8"] = c.slip_q8;
        row["pressure_q8"] = static_cast<std::int64_t>(q.pressure_q8);
        row["traction_q8"] = static_cast<std::int64_t>(q.traction_q8);
        row["sinkage_q8"] = static_cast<std::int64_t>(q.mean_sinkage_q8);
        row["supported_columns"] = static_cast<std::int64_t>(q.supported_columns);
        row["examined_cells"] = static_cast<std::int64_t>(q.examined_cells);
        row["removed_cells"] = static_cast<std::int64_t>(q.removed_cells);
        row["deposited_cells"] = static_cast<std::int64_t>(q.deposited_cells);
        row["metrics_complete"] = q.metrics_complete;
        row["work_limited"] = q.work_limited; row["history_limited"] = q.history_limited;
        observations.push_back(row);
    }
    // Global conservative defer while any potential native bearing remains.
    // No elapsed unloaded interval is invented. Occupancy guards every move.
    const bool recover = unloaded && batch.count == 0;
    if (recover) {
        const auto q = terramechanics_->recover(1,64);
        examined += q.examined_cells; removed += q.removed_cells;
        deposited += q.deposited_cells; lost += q.lost_cells;
        work_limited = work_limited || q.work_limited;
        result["recovery_columns"] = static_cast<std::int64_t>(q.columns_visited);
        result["recovery_deferred_ticks"] = static_cast<std::int64_t>(q.deferred_ticks);
    }
    if (removed != 0) ++revision_;
    const bool conserved = removed == deposited && lost == 0;
    const bool bounded = examined <= 24576 && removed <= 48;
    result["ok"] = conserved && bounded && !world_->has_failed();
    result["reason"] = conserved && bounded ? "admitted" : "conservation_or_budget_failure";
    result["tick"] = expected_tick;
    result["projected_contacts"] = static_cast<std::int64_t>(batch.count);
    result["examined_cells"] = static_cast<std::int64_t>(examined);
    result["removed_cells"] = static_cast<std::int64_t>(removed);
    result["deposited_cells"] = static_cast<std::int64_t>(deposited);
    result["lost_cells"] = static_cast<std::int64_t>(lost);
    result["history_count"] = static_cast<std::int64_t>(terramechanics_->history_count());
    result["history_hash"] = std::bit_cast<std::int64_t>(terramechanics_->state_hash());
    result["metrics_complete"] = complete && !work_limited && !history_limited && batch.count != 0;
    result["work_limited"] = work_limited; result["history_limited"] = history_limited;
    result["recovery_applied"] = recover; result["recovery_deferred"] = !recover;
    result["load_scale"] = load_scale;
    result["contacts"] = observations;
    return result;
} catch (const std::exception& error) {
    record_native_failure("mechanical_terramechanics_step",error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("mechanical_terramechanics_step","unknown native exception");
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
