// Included inside namespace godot by cyber_native_cell_world.cpp.
// All methods require the adapter's exclusive owner between native ticks.

bool CyberNativeCellWorld::tracked_cargo_loaded() const noexcept {
    return workbench_ && workbench_->tracked_terrain &&
        mechanical_terrain_ && !mechanical_terrain_->empty();
}

void CyberNativeCellWorld::retire_tracked_terrain() noexcept {
    if (!workbench_ || !workbench_->tracked_terrain) return;
    mechanical_terrain_.reset();
    mechanical_last_request_ = 0;
    mechanical_cargo_import_allowed_ = false;
    workbench_->tracked_terrain = false;
}

bool CyberNativeCellWorld::tracked_terrain_access(bool write) const noexcept {
    // Preserve the existing diagnostic MechanicalTerrain capability. Only a
    // Workbench owner published at prepared commit has the opt-in capability.
    if (!workbench_ || !workbench_->tracked_terrain) return true;
    if (mechanical_.bound || shard_lab_.is_valid()) {
        // A stopped worker can transfer the World to Structures. That lease
        // needs support queries, never permission to collect or deposit.
        if (write || !mechanical_.bound || !mechanical_owner() || !shard_owner()) return false;
    } else if (workbench_->owner_thread != std::this_thread::get_id()) return false;
    return !pending_liquid_world_ && !active_resident_handle_ && world_ && !world_->has_failed() &&
        !world_->is_tick_in_progress() && world_->tick_index() == world_->completed_tick_index();
}

bool CyberNativeCellWorld::prepare_workbench_tracked_terrain() {
    // Idempotent presence check for the joined Structures owner. A new
    // store may only be allocated by the ordinary owner before handover.
    if (workbench_ && workbench_->tracked_terrain && mechanical_terrain_)
        return tracked_terrain_access(false);
    if (!workbench_ || workbench_->owner_thread != std::this_thread::get_id() ||
        mechanical_.bound || shard_lab_.is_valid() || mechanical_mutation_fenced() ||
        active_resident_handle_ || pending_liquid_world_ || !world_ || world_->has_failed() ||
        world_->is_tick_in_progress() || world_->tick_index() != world_->completed_tick_index())
        return false;
    if (mechanical_terrain_) return workbench_->tracked_terrain;
    try {
        // One finite bucket store, created outside the simulation tick. No
        // transient mask changes or new cadence, generation, or terrain plane.
        mechanical_terrain_ = std::make_unique<cybersand::MechanicalTerrain>();
    } catch (const std::bad_alloc&) {
        return false;
    }
    mechanical_last_request_ = 0;
    mechanical_cargo_import_allowed_ = false;
    workbench_->tracked_terrain = true;
    return true;
}

PackedInt32Array CyberNativeCellWorld::workbench_track_surface_crop16(Vector2i origin, Vector2i size) const {
    if (!world_) return {};
    return expand_occupancy_ids(*world_, workbench_track_surface_crop(origin, size), origin, size);
}

PackedByteArray CyberNativeCellWorld::workbench_track_surface_crop(Vector2i origin, Vector2i size) const {
    PackedByteArray result;
    if (!workbench_ || !workbench_->tracked_terrain || !tracked_terrain_access(false) ||
        size.x < 1 || size.y < 1 || size.x > 160 || size.y > 160 ||
        origin.x < 0 || origin.y < 0 || origin.x > extent_.x-size.x || origin.y > extent_.y-size.y ||
        result.resize(static_cast<std::int64_t>(size.x)*size.y) != OK) return {};
    auto* out = result.ptrw();
    for (int row=0; row<size.y; ++row) for (int col=0; col<size.x; ++col) {
        const auto x=origin.x+col, y=origin.y+row;
        // A body-covered stored cell must not supply a second road surface.
        const auto material=world_->stored_material(x,y);
        const bool support=!world_->transient_obstacle_at(x,y) &&
            (cybersand::MaterialRules::is_hard_surface(material) ||
             world_->granular_support_at(x,y,false,false));
        out[row*size.x+col]=support ? cybersand::World::legacy_occupancy(material) : 0;
    }
    return result;
}

Dictionary CyberNativeCellWorld::mechanical_terrain_command(const Dictionary& request) try {
    Dictionary result;
    result["ok"] = false;
    result["accepted"] = false;
    result["reason"] = "mechanical_world_required";
    if (!tracked_terrain_access(true)) { result["reason"]="tracked_terrain_owner_or_transition"; return result; }
    if (mechanical_mutation_fenced()) { result["reason"]="native_interval_prepared"; return result; }
    if (!mechanical_terrain_ || !world_ || world_->has_failed() || world_->is_tick_in_progress()) return result;
    const auto integer = [&request](const char* key, std::int64_t fallback) {
        if (request.has(key) && request[key].get_type() != Variant::INT)
            throw std::invalid_argument(std::string(key) + " must be integer");
        return static_cast<std::int64_t>(request.get(key,fallback));
    };
    if (!request.has("kind") || request["kind"].get_type() != Variant::STRING ||
        !request.has("origin") || request["origin"].get_type() != Variant::VECTOR2I) {
        result["reason"] = "invalid_command"; return result;
    }
    const String kind = request["kind"];
    const auto request_id = integer("request_id",0);
    const auto bucket = integer("bucket_id",0);
    const auto radius = integer("radius",1);
    const auto reach = integer("reach",6);
    const auto maximum = integer("max_cells",16);
    if (request_id <= mechanical_last_request_ || request_id > 2'147'483'647 ||
        bucket < 0 || bucket >= static_cast<std::int64_t>(cybersand::MechanicalTerrain::kBuckets) ||
        radius < 0 || radius > cybersand::MechanicalTerrain::kMaximumRadius ||
        reach < 1 || reach > cybersand::MechanicalTerrain::kMaximumReach ||
        maximum < 1 || maximum > cybersand::MechanicalTerrain::kMaximumCells ||
        (kind != "push" && kind != "collect" && kind != "release")) {
        result["reason"] = request_id <= mechanical_last_request_ ? "stale_request" : "invalid_command";
        return result;
    }
    Vector2i direction{1,0};
    if (request.has("direction")) {
        if (request["direction"].get_type() != Variant::VECTOR2I) {
            result["reason"] = "invalid_direction"; return result;
        }
        direction = request["direction"];
    }
    if (direction.x < -1 || direction.x > 1 || direction.y < -1 || direction.y > 1 ||
        (kind == "push" && direction == Vector2i{})) {
        result["reason"] = "invalid_direction"; return result;
    }
    const Vector2i origin = request["origin"];
    cybersand::MechanicalTerrain::Command command;
    using Kind = cybersand::MechanicalTerrain::Kind;
    command.kind = kind == "push" ? Kind::Push : kind == "collect" ? Kind::Collect : Kind::Release;
    command.x = origin.x; command.y = origin.y;
    command.radius = static_cast<std::int32_t>(radius);
    command.dx = direction.x; command.dy = direction.y;
    command.reach = static_cast<std::int32_t>(reach);
    command.maximum_cells = static_cast<std::uint32_t>(maximum);
    command.bucket = static_cast<std::uint32_t>(bucket);
    const auto receipt = mechanical_terrain_->apply(*world_,{0,0,extent_.x,extent_.y},command);
    if (receipt.accepted) {
        mechanical_last_request_ = request_id;
        mechanical_cargo_import_allowed_ = false;
    }
    if (receipt.moved + receipt.collected + receipt.released != 0) {
        ++revision_;
        if (terramechanics_ready()) {
            const auto margin = radius + reach + 2;
            terramechanics_->invalidate_history(
                {command.x-margin,command.y-margin,margin*2+1,margin*2+1});
        }
    }
    result["ok"] = receipt.accepted;
    result["accepted"] = receipt.accepted;
    result["reason"] = receipt.reason;
    result["request_id"] = request_id;
    result["bucket_id"] = bucket;
    result["moved"] = static_cast<std::int64_t>(receipt.moved);
    result["collected"] = static_cast<std::int64_t>(receipt.collected);
    result["released"] = static_cast<std::int64_t>(receipt.released);
    result["scanned"] = static_cast<std::int64_t>(receipt.scanned);
    result["blocked"] = static_cast<std::int64_t>(receipt.blocked);
    result["unsupported"] = static_cast<std::int64_t>(receipt.unsupported);
    result["remaining"] = static_cast<std::int64_t>(receipt.remaining);
    result["carried_density"] = static_cast<std::int64_t>(receipt.carried_density);
    // Model mass only: one Sand cell is 0.025 Godot mass units.
    result["carried_mass"] = static_cast<double>(receipt.carried_density) * (0.025/1600.0);
    result["mass_semantics"] = "model_units_density_scaled_sand_cell_0.025";
    result["revision"] = static_cast<std::int64_t>(revision_);
    result["tick"] = static_cast<std::int64_t>(world_->tick_index());
    return result;
} catch (const std::invalid_argument& error) {
    Dictionary result; result["ok"] = false; result["reason"] = String(error.what()); return result;
} catch (const std::exception& error) {
    record_native_failure("mechanical_terrain_command",error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("mechanical_terrain_command","unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::mechanical_terrain_snapshot(Vector2i origin, Vector2i size) const try {
    Dictionary out; out["ok"] = false;
    if (!tracked_terrain_access(false) || !mechanical_terrain_ || !world_ || world_->has_failed() ||
        size.x < 1 || size.y < 1 || size.x > 1024 || size.y > 768 ||
        !in_bounds(origin.x,origin.y) ||
        !in_bounds(static_cast<std::int64_t>(origin.x)+size.x-1,
                   static_cast<std::int64_t>(origin.y)+size.y-1)) return out;
    const auto count = static_cast<std::int64_t>(size.x)*size.y;
    PackedByteArray cells, rgba;
    cells.resize(count); rgba.resize(count*4);
    auto* ids = cells.ptrw(); auto* pixels = rgba.ptrw();
    for (std::int32_t y=0; y<size.y; ++y) for (std::int32_t x=0; x<size.x; ++x) {
        const auto material = world_->stored_material(origin.x+x,origin.y+y);
        const auto index = static_cast<std::int64_t>(y)*size.x+x;
        ids[index] = cybersand::World::legacy_occupancy(material);
        const auto& colour = cybersand::MaterialRules::descriptor(material).rgba;
        for (std::size_t channel=0;channel<4;++channel) pixels[index*4+static_cast<std::int64_t>(channel)] = colour[channel];
    }
    out["ok"] = true; out["origin"] = origin; out["size"] = size;
    // PixelTanks uses cells for sky/placement occupancy and rgba for true colour.
    // Supply full identity for consumers inspecting high-page terrain.
    out["cells"] = cells; out["rgba"] = rgba;
    if (world_->needs_wide_snapshot()) out["cells16"] = expand_occupancy_ids(*world_, cells, origin, size);
    out["revision"] = static_cast<std::int64_t>(revision_);
    out["tick"] = static_cast<std::int64_t>(world_->tick_index());
    out["semantics"] = "bounded_native_stored_material_crop_no_world_scan";
    return out;
} catch (const std::exception& error) {
    record_native_failure("mechanical_terrain_snapshot",error.what()); return native_failure_status();
} catch (...) {
    record_native_failure("mechanical_terrain_snapshot","unknown native exception"); return native_failure_status();
}

Dictionary CyberNativeCellWorld::mechanical_terrain_probe(Vector2 from, Vector2 to) const {
    Dictionary out; out["hit"] = false; out["support"] = 0.0;
    out["native_granular_bearing"] = false;
    if (!tracked_terrain_access(false) || !mechanical_terrain_ || !world_ || world_->has_failed() ||
        !std::isfinite(from.x) || !std::isfinite(from.y) ||
        !std::isfinite(to.x) || !std::isfinite(to.y) ||
        from.x < -192 || from.y < -192 || to.x < -192 || to.y < -192 ||
        from.x > extent_.x+192 || from.y > extent_.y+192 ||
        to.x > extent_.x+192 || to.y > extent_.y+192) return out;
    const auto delta=to-from;
    const auto length=delta.length();
    if (length <= 0 || length > 192) return out;
    const auto steps=std::max(1,static_cast<int>(std::ceil(length*2.0)));
    const auto supports=[this](std::int64_t x,std::int64_t y) {
        if (!in_bounds(x,y) || (workbench_ && workbench_->tracked_terrain && world_->transient_obstacle_at(x,y))) return false;
        const auto material=world_->stored_material(x,y);
        return cybersand::MaterialRules::is_hard_surface(material) ||
            world_->granular_support_at(x,y,false,false);
    };
    for (int step=0;step<=steps;++step) {
        const Vector2 point=from+delta*(static_cast<double>(step)/steps);
        const auto x=static_cast<std::int32_t>(std::floor(point.x));
        const auto y=static_cast<std::int32_t>(std::floor(point.y));
        if (!supports(x,y)) continue;
        const auto material=world_->stored_material(x,y);
        const bool hard=cybersand::MaterialRules::is_hard_surface(material);
        double friction=hard ? 0.9 : 0.62;
        if (material==cybersand::Material::Ice) friction=0.08;
        else if (material==cybersand::Material::WetAsphalt ||
                 material==cybersand::Material::WetCobblestone) friction=0.32;
        else if (material==cybersand::Material::Dust) friction=0.38;
        else if (material==cybersand::Material::Stone) friction=0.78;
        Vector2 normal{
            static_cast<double>(supports(x-1,y))-static_cast<double>(supports(x+1,y)),
            static_cast<double>(supports(x,y-1))-static_cast<double>(supports(x,y+1))};
        if (normal.length_squared()<0.01) normal=-delta.normalized();
        else normal=normal.normalized();
        if (normal.dot(delta)>0) normal=-normal;
        out["hit"]=true;
        out["position"]=Vector2{point.x,delta.y>=0 ? static_cast<double>(y) : static_cast<double>(y+1)};
        out["normal"]=normal;
        out["material_id"]=static_cast<std::int64_t>(material);
        out["friction"]=friction;
        out["support"]=hard ? 1.0 : 0.72;
        // A hard-cell probe is also a contact witness, but its bearing belongs
        // to Rapier. Only the admitted granular branch can duplicate native
        // hull bearing when a sampled suspension reaches inside the hull.
        out["native_granular_bearing"]=!hard;
        out["displaceable"]=cybersand::MechanicalTerrain::cargo_material(material);
        out["density"]=static_cast<std::int64_t>(cybersand::MaterialRules::descriptor(material).density);
        out["semantics"]="native_support_witness_model_friction_and_support";
        out["samples"]=step+1;
        return out;
    }
    out["samples"]=steps+1;
    return out;
}

Dictionary CyberNativeCellWorld::mechanical_cargo_state() const {
    Dictionary out; out["ok"]=false;
    if (!tracked_terrain_access(false) || !mechanical_terrain_ || !world_ || world_->has_failed()) return out;
    PackedInt32Array values;
    Array buckets;
    for (std::size_t id=0;id<cybersand::MechanicalTerrain::kBuckets;++id) {
        const auto& bucket=mechanical_terrain_->cargo(id);
        for (std::size_t index=0;index<bucket.count;++index) {
            const auto& cell=bucket.cells[index];
            values.push_back(static_cast<std::int32_t>(id));
            values.push_back(static_cast<std::int32_t>(cell.material));
            values.push_back(cell.state_a); values.push_back(cell.state_b); values.push_back(cell.temperature);
        }
        Dictionary item;
        item["bucket_id"]=static_cast<std::int64_t>(id);
        item["remaining"]=static_cast<std::int64_t>(bucket.count);
        item["carried_density"]=static_cast<std::int64_t>(bucket.density_sum());
        item["carried_mass"]=static_cast<double>(bucket.density_sum())*(0.025/1600.0);
        buckets.push_back(item);
    }
    out["ok"]=true; out["schema"]=1; out["parcels"]=values; out["buckets"]=buckets;
    out["last_request_id"]=mechanical_last_request_;
    out["semantics"]="frozen_powder_material_state_a_state_b_temperature";
    return out;
}

bool CyberNativeCellWorld::mechanical_restore_cargo(const Dictionary& state) try {
    if ((workbench_ && workbench_->tracked_terrain) || mechanical_mutation_fenced()) return false;
    if (!mechanical_terrain_ || !world_ || world_->has_failed() ||
        !mechanical_cargo_import_allowed_ || !mechanical_terrain_->empty() ||
        state.get("schema",Variant{}).get_type()!=Variant::INT ||
        static_cast<std::int64_t>(state["schema"])!=1 ||
        state.get("parcels",Variant{}).get_type()!=Variant::PACKED_INT32_ARRAY ||
        state.get("last_request_id",Variant{}).get_type()!=Variant::INT) return false;
    const auto sequence=static_cast<std::int64_t>(state["last_request_id"]);
    if (sequence<0 || sequence>2'147'483'647) return false;
    const PackedInt32Array values=state["parcels"];
    if (values.size()%5!=0 ||
        values.size()>static_cast<std::int64_t>(cybersand::MechanicalTerrain::kBuckets*
            cybersand::MechanicalTerrain::kBucketCapacity*5)) return false;
    auto candidate=std::make_unique<cybersand::MechanicalTerrain>();
    for (std::int64_t i=0;i<values.size();i+=5) {
        const auto bucket=values[i],material=values[i+1],a=values[i+2],b=values[i+3],temperature=values[i+4];
        if (bucket<0 || material<0 || material>255 ||
            !cybersand::valid_material(static_cast<std::uint16_t>(material)) ||
            a<0 || a>255 || b<0 || b>255 || temperature<-32768 || temperature>32767) return false;
        const cybersand::MechanicalTerrain::Parcel parcel{
            static_cast<cybersand::Material>(material),static_cast<std::uint16_t>(a),
            static_cast<std::uint8_t>(b),static_cast<std::int16_t>(temperature)};
        if (!candidate->restore_parcel(static_cast<std::size_t>(bucket),parcel)) return false;
    }
    mechanical_terrain_.swap(candidate);
    mechanical_last_request_=sequence;
    mechanical_cargo_import_allowed_=false;
    return true;
} catch (const std::exception&) { return false; }


bool CyberNativeCellWorld::mechanical_refresh_coupling() try {
    if ((workbench_ && workbench_->tracked_terrain) || mechanical_mutation_fenced() || mechanical_.bound) return false;
    if (!mechanical_terrain_ || !world_ || world_->has_failed() || world_->is_tick_in_progress()) return false;
    // CYPS persists material authority, not live Rapier occupancy. Restore a
    // fresh overlay without touching a single stored cell, then let the host
    // publish reconstructed body transforms before it advances native time.
    world_->configure_transient_obstacles({0,0,extent_.x,extent_.y},false);
    if (workbench_) {
        world_->enable_transient_granular_wrenches(true);
        workbench_->sample.clear_active();
        workbench_->pending.clear_active();
        workbench_->valid = false;
        workbench_->sampled = false;
        workbench_->prepared_tick = 0;
    }
    reset_body_states();
    clear_observations();
    raster_indices_.clear();
    return true;
} catch (const std::exception& error) {
    record_native_failure("mechanical_refresh_coupling",error.what()); return false;
} catch (...) {
    record_native_failure("mechanical_refresh_coupling","unknown native exception"); return false;
}


bool CyberNativeCellWorld::mechanical_prepare_occupancy(const PackedFloat64Array& states,
        const PackedFloat64Array& geometry, const Array& owners, std::int64_t session,
        std::int64_t epoch) try {
    if (!tracked_terrain_access(true) || mechanical_mutation_fenced()) return false;
    if (!mechanical_terrain_ || !world_ || world_->has_failed() || !workbench_ ||
        world_->is_tick_in_progress()) return false;
    // Publish only the current mask before tool transfers. Do not reconcile
    // overlaps, consume the serial, replace previous poses, or measure contacts.
    // Cargo can then change inertia before the sole physical preparation below.
    if (workbench_->valid && workbench_->sampled &&
        workbench_->prepared_tick == world_->completed_tick_index()) return false;
    auto& next=workbench_->pending;
    if (!parse_workbench_sample(next,*workbench_,states,geometry,owners,session,epoch,!workbench_->tracked_terrain)) return false;
    workbench_->valid=false;
    replace_body_states(next.proxies, next.proxy_high_water);
    world_->clear_transient_obstacles();
    clear_observations();
    raster_indices_.clear();
    for (std::size_t id=1;id<=current_body_high_water_;++id)
        if (current_bodies_[id].valid) rasterize_body(current_bodies_[id]);
    return true;
} catch (const std::exception& error) {
    record_native_failure("mechanical_prepare_occupancy",error.what()); return false;
} catch (...) {
    record_native_failure("mechanical_prepare_occupancy","unknown native exception"); return false;
}
