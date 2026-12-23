// PIXELBOATS-RENAISSANCE-001: exclusive-owner completed-boundary capture.
// No mutable World handle escapes. All restoration work precedes adoption.
namespace {
constexpr std::int64_t kPixelboatsCheckpointMaximumBytes = 512LL*1024*1024;
String pixelboats_mask_digest(const cybersand::World::TransientObstacleCheckpoint& masks,
    const PackedInt64Array& roster) {
    std::vector<std::uint8_t> bytes(57+masks.occupied.size()*10+static_cast<std::size_t>(roster.size())*8);
    std::size_t cursor=0;
    const auto integer=[&](std::uint64_t value,unsigned count=8) {
        for (unsigned i=0;i<count;++i) bytes[cursor++]=static_cast<std::uint8_t>(value>>(8*i));
    };
    integer(1); integer(masks.region.x);integer(masks.region.y);
    integer(masks.region.width);integer(masks.region.height);integer(masks.granular_wrenches,1);
    integer(masks.occupied.size());
    for (const auto [index,id] : masks.occupied) {integer(index);integer(id,2);}
    integer(roster.size());
    for (std::int64_t i=0;i<roster.size();++i) integer(roster[i]);
    return String(cybersand::Sha256::hex(cybersand::Sha256::of(bytes)).c_str());
}
}
Dictionary CyberNativeCellWorld::capture_pixelboats_checkpoint() const {
    Dictionary result; result["ok"]=false;
    const auto started=std::chrono::steady_clock::now();
    try {
        // Match the shared native-only capture boundary. A boat capsule has
        // no coherent registry or M5 custody, even after that owner retires.
        if (tracked_cargo_loaded())
            throw std::invalid_argument("Deposit tracked equipment cargo before saving a voyage");
        if (mechanical_.bound || shard_lab_.is_valid() || object_shard_m5_)
            throw std::invalid_argument("Pixelboats voyage cannot capture an active mechanical lease or coherent structure custody; release the lease and replace a structural native World before saving");
        if (!world_ || has_failed() || !workbench_)
            throw std::invalid_argument("Pixelboats checkpoint requires a healthy native Workbench");
        const bool pressure=!world_->wave_flow_enabled() && workbench_->pressure_voyages &&
            world_->pressure_flow_enabled() && world_->config().pressure_gas_compartment_capacity==1024 &&
            world_->physical_state_format_version()==4U;
        if (!world_->wave_flow_enabled() && !pressure)
            throw std::invalid_argument("Pixelboats checkpoint requires Wave or explicitly admitted versioned pressure voyages");
        if (world_->tick_index()!=world_->completed_tick_index())
            throw std::invalid_argument("Pixelboats checkpoint requires a completed native tick");
        const auto bytes=world_->save_physical_state();
        if (bytes.size()>static_cast<std::size_t>(kPixelboatsCheckpointMaximumBytes))
            throw std::length_error("Pixelboats checkpoint exceeds 512 MiB");
        PackedByteArray payload;
        if (payload.resize(static_cast<std::int64_t>(bytes.size()))!=OK) throw std::bad_alloc();
        std::copy(bytes.begin(),bytes.end(),payload.ptrw());
        Dictionary capsule;
        capsule["schema"]=pressure ? 2 : 1; capsule["extent"]=extent_; capsule["bytes"]=payload;
        capsule["workbench_response"]=workbench_->response;
        capsule["sha256"]=String(cybersand::Sha256::hex(cybersand::Sha256::of(bytes)).c_str());
        capsule["physical_hash"]=get_physical_state_hash();
        capsule["physical_hash_version"]=static_cast<std::int64_t>(world_->physical_state_hash_version());
        capsule["physical_format_version"]=static_cast<std::int64_t>(world_->physical_state_format_version());
        capsule["completed_tick"]=static_cast<std::int64_t>(world_->completed_tick_index());
        capsule["native_generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);
        capsule["water_driver"]=get_water_driver(); capsule["flooding"]=get_pixelboat_flooding_state();
        const bool current=water_driver_.generation==liquid_policy_session_generation_;
        capsule["driver_configured"]=current;
        capsule["driver_last_tick"]=current && water_driver_.last_tick!=UINT64_MAX
            ? Variant(static_cast<std::int64_t>(water_driver_.last_tick)) : Variant(-1);
        capsule["simulation_window_enabled"]=simulation_window_enabled_;
        capsule["cadence_lod_enabled"]=cadence_lod_enabled_;
        capsule["liquid_surface_adhesion_enabled"]=liquid_surface_adhesion_enabled_;
        if (pressure) {
            const auto masks=world_->capture_transient_obstacles_checkpoint();
            PackedInt64Array occupied,roster;
            if (occupied.resize(static_cast<std::int64_t>(masks.occupied.size()*2))!=OK) throw std::bad_alloc();
            for (std::size_t i=0;i<masks.occupied.size();++i) {
                occupied.set(static_cast<std::int64_t>(i*2),static_cast<std::int64_t>(masks.occupied[i].first));
                occupied.set(static_cast<std::int64_t>(i*2+1),masks.occupied[i].second);
            }
            for (std::size_t id=1;id<workbench_->sample.proxies.size();++id) {
                if (!workbench_->sample.proxies[id].valid) continue;
                roster.push_back(static_cast<std::int64_t>(id));
                roster.push_back(workbench_->sample.owners[workbench_->sample.owner_of[id]].instance);
            }
            Dictionary host_masks;
            host_masks["schema"]=1;
            host_masks["region"]=Rect2i(masks.region.x,masks.region.y,masks.region.width,masks.region.height);
            host_masks["granular_wrenches"]=masks.granular_wrenches;
            host_masks["occupied"]=occupied;host_masks["roster"]=roster;
            host_masks["sha256"]=pixelboats_mask_digest(masks,roster);
            capsule["host_masks"]=host_masks;
            capsule["pressure_law"]=world_->config().pressure_bulk_transport ? "pressure_bulk_b2_maritime_v1" : "pressure_flow_v1";
            capsule["pressure_gas_capacity"]=1024;
        }
        if (has_failed()) throw std::runtime_error("Checkpoint adjunct capture failed");
        result["capsule"]=capsule; result["ok"]=true; result["error"]=String();
        result["capture_usec"]=std::chrono::duration_cast<std::chrono::microseconds>(
            std::chrono::steady_clock::now()-started).count();
    } catch (const std::exception& error) {
        // A rejected save is not a numerical failure of the running World.
        result["error"]=String(error.what());
    }
    return result;
}
void CyberNativeCellWorld::stage_pixelboats_checkpoint(PendingLiquidWorld& pending,const Dictionary& saved) {
    const bool pressure=saved.get("schema",Variant())==Variant(2);
    if (!pressure && !pending.world->wave_flow_enabled())
        throw std::invalid_argument("Wave checkpoint schema requires the Wave native law");
    // Older capsules did not distinguish an unconfigured driver from a
    // configured disabled one. Preserve their original configured semantics.
    const Variant driver_configured=saved.get("driver_configured",Variant(true));
    if (driver_configured.get_type()!=Variant::BOOL)
        throw std::invalid_argument("Checkpoint Water driver configured state must be boolean");
    pending.checkpoint_driver_configured=static_cast<bool>(driver_configured);
    // Cumulative hash and format identities are independent. In particular,
    // retained B2 uses CYPS4 while material primitives reserve hash version8.
    const auto format=static_cast<std::int64_t>(pending.world->physical_state_format_version());
    const auto hash_version=static_cast<std::int64_t>(pending.world->physical_state_hash_version());
    if ((!pressure && saved.get("schema",Variant())!=Variant(1)) || saved.get("extent",Variant())!=Variant(pending.extent) ||
        saved.get("bytes",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY ||
        saved.get("sha256",Variant()).get_type()!=Variant::STRING ||
        saved.get("physical_hash",Variant()).get_type()!=Variant::STRING ||
        saved.get("completed_tick",Variant()).get_type()!=Variant::INT ||
        saved.get("water_driver",Variant()).get_type()!=Variant::DICTIONARY ||
        saved.get("flooding",Variant()).get_type()!=Variant::DICTIONARY ||
        saved.get("driver_last_tick",Variant()).get_type()!=Variant::INT ||
        saved.get("physical_format_version",Variant())!=Variant(format) ||
        saved.get("physical_hash_version",Variant())!=Variant(hash_version) || !pending.workbench)
        throw std::invalid_argument("Incomplete or incompatible Pixelboats checkpoint capsule");
    if (pressure && (!pending.workbench->pressure_voyages || !pending.world->pressure_flow_enabled() ||
        pending.world->wave_flow_enabled() || saved.get("pressure_gas_capacity",Variant())!=Variant(1024) ||
        saved.get("pressure_law",Variant())!=Variant(pending.world->config().pressure_bulk_transport
            ? "pressure_bulk_b2_maritime_v1" : "pressure_flow_v1") ||
        saved.get("host_masks",Variant()).get_type()!=Variant::DICTIONARY))
        throw std::invalid_argument("Pressure voyage law or host mask admission differs");
    if (saved.get("workbench_response",Variant()) != Variant(pending.workbench->response))
        throw std::invalid_argument("Pixelboats checkpoint contact response differs from its vessel setup");
    const PackedByteArray payload=saved["bytes"];
    if (payload.size()<40 || payload.size()>kPixelboatsCheckpointMaximumBytes)
        throw std::invalid_argument("Pixelboats checkpoint outside 40 bytes..512 MiB");
    const std::span<const std::uint8_t> bytes{payload.ptr(),static_cast<std::size_t>(payload.size())};
    const String sha(cybersand::Sha256::hex(cybersand::Sha256::of(bytes)).c_str());
    if (sha!=String(saved["sha256"])) throw std::invalid_argument("Pixelboats checkpoint SHA-256 mismatch");
    // WorldConfig includes the fixed transport catalogue: keep it off MSVC's
    // default 1 MiB stack. The bootstrap is private and disposable; live
    // retained authority remains unchanged through every possible refusal.
    const auto execution=std::make_unique<cybersand::WorldConfig>(pending.world->config());
    pending.world.reset();
    auto restored=cybersand::World::restore_physical_state(*execution,bytes);
    if (restored->config().wave_flow!=execution->wave_flow ||
        restored->config().water_experiment_policy!=execution->water_experiment_policy ||
        restored->config().ballistic_water!=execution->ballistic_water ||
        restored->config().pressure_bulk_transport!=execution->pressure_bulk_transport ||
        restored->config().pressure_gas_compartment_capacity!=execution->pressure_gas_compartment_capacity ||
        restored->liquid_solver_policy().policy_hash()!=execution->liquid_solver_policy.policy_hash())
        throw std::invalid_argument("Checkpoint Water law differs from its saved requested setup");
    if (pressure) {
        const Dictionary value=saved["host_masks"];
        if (value.get("schema",Variant())!=Variant(1) ||
            value.get("region",Variant())!=Variant(Rect2i(Vector2i(),pending.extent)) ||
            value.get("granular_wrenches",Variant())!=Variant(true) ||
            value.get("occupied",Variant()).get_type()!=Variant::PACKED_INT64_ARRAY ||
            value.get("roster",Variant()).get_type()!=Variant::PACKED_INT64_ARRAY ||
            value.get("sha256",Variant()).get_type()!=Variant::STRING)
            throw std::invalid_argument("Incomplete pressure host-mask custody");
        const PackedInt64Array occupied=value["occupied"],roster=value["roster"];
        if (occupied.size()%2!=0 || occupied.size()>2LL*pending.extent.x*pending.extent.y ||
            roster.size()%2!=0 || roster.size()>2LL*cybersand::World::kMaximumTransientBodies)
            throw std::invalid_argument("Pressure host-mask population exceeds bounds");
        std::int64_t cursor=0;
        for (std::size_t id=1;id<pending.workbench->sample.proxies.size();++id) {
            if (!pending.workbench->sample.proxies[id].valid) continue;
            if (cursor+1>=roster.size() || roster[cursor]!=static_cast<std::int64_t>(id) ||
                roster[cursor+1]!=pending.workbench->sample.owners[pending.workbench->sample.owner_of[id]].instance)
                throw std::invalid_argument("Pressure mask roster differs from its new generation-fenced owner");
            cursor+=2;
        }
        if (cursor!=roster.size()) throw std::invalid_argument("Pressure mask roster contains foreign bodies");
        cybersand::World::TransientObstacleCheckpoint masks;
        masks.region={0,0,pending.extent.x,pending.extent.y};masks.granular_wrenches=true;
        masks.occupied.reserve(static_cast<std::size_t>(occupied.size()/2));
        for (std::int64_t i=0;i<occupied.size();i+=2) {
            const auto index=occupied[i],id=occupied[i+1];
            if (index<0 || id<=0 || id>cybersand::World::kMaximumTransientBodies ||
                !pending.workbench->sample.proxies[static_cast<std::size_t>(id)].valid)
                throw std::invalid_argument("Pressure mask cell references an absent physical body");
            masks.occupied.emplace_back(static_cast<std::uint64_t>(index),static_cast<std::uint16_t>(id));
        }
        if (pixelboats_mask_digest(masks,roster)!=String(value["sha256"]))
            throw std::invalid_argument("Pressure host-mask custody SHA-256 mismatch");
        restored->restore_transient_obstacles_checkpoint(masks);
    }
    const auto region=restored->simulation_region();
    if (!region || region->x!=0 || region->y!=0 || region->width!=pending.extent.x ||
        region->height!=pending.extent.y || saved.get("cadence_lod_enabled",Variant())!=Variant(false) ||
        saved.get("simulation_window_enabled",Variant()).get_type()!=Variant::BOOL ||
        saved.get("liquid_surface_adhesion_enabled",Variant()).get_type()!=Variant::BOOL)
        throw std::invalid_argument("Pixelboats checkpoint requires the complete finite canvas without cadence LOD");
    const auto tick=static_cast<std::int64_t>(restored->completed_tick_index());
    if (tick<0 || tick!=static_cast<std::int64_t>(saved["completed_tick"]) ||
        String::num_uint64(restored->physical_state_hash(),16).lpad(16,"0")!=String(saved["physical_hash"]))
        throw std::invalid_argument("Pixelboats checkpoint tick or physical hash mismatch");
    const Dictionary flooding=saved["flooding"];
    if (flooding.get("tick",Variant())!=Variant(tick) ||
        !restore_pixelboat_flooding_value(*pending.workbench,flooding,restored->config().water_experiment_policy.maximum()))
        throw std::invalid_argument("Checkpoint compartment cells do not match its tick and vessel roster");
    const Dictionary driver=saved["water_driver"];
    if (driver.get("settings",Variant()).get_type()!=Variant::DICTIONARY ||
        driver.get("phase_ticks",Variant()).get_type()!=Variant::INT)
        throw std::invalid_argument("Checkpoint Water driver phase is missing");
    const Dictionary settings=driver["settings"];
    if (settings.get("enabled",Variant()).get_type()!=Variant::BOOL ||
        settings.get("region",Variant()).get_type()!=Variant::RECT2I ||
        settings.get("period_ticks",Variant()).get_type()!=Variant::INT)
        throw std::invalid_argument("Checkpoint Water driver settings are incomplete");
    auto& state=pending.checkpoint_driver;
    state.settings.enabled=settings["enabled"]; state.settings.region=settings["region"];
    if (pressure && state.settings.enabled)
        throw std::invalid_argument("Pressure voyages cannot restore a Wave actuator");
    const auto period=static_cast<std::int64_t>(settings["period_ticks"]);
    const auto phase=static_cast<std::int64_t>(driver["phase_ticks"]);
    const auto last_tick=static_cast<std::int64_t>(saved["driver_last_tick"]);
    if (period<32 || period>1200 || phase<0 || phase>tick || last_tick< -1 || last_tick>tick)
        throw std::invalid_argument("Checkpoint Water driver clock is invalid");
    state.settings.period_ticks=static_cast<std::uint32_t>(period);
    state.origin_tick=static_cast<std::uint64_t>(tick-phase);
    state.last_tick=last_tick<0 ? UINT64_MAX : static_cast<std::uint64_t>(last_tick);
    const auto number=[&](const char* key,double low,double high) {
        const Variant value=settings.get(key,Variant());
        if (value.get_type()!=Variant::FLOAT && value.get_type()!=Variant::INT)
            throw std::invalid_argument("Checkpoint driver number is missing");
        const double raw=value;
        if (!std::isfinite(raw) || raw<low || raw>high)
            throw std::invalid_argument("Checkpoint driver number exceeds bounds");
        return static_cast<std::int32_t>(std::llround(raw*4096.0));
    };
    state.settings.amplitude_q=number("amplitude",0,64);
    state.settings.current_q=number("current",-32,32);
    if (state.settings.amplitude_q+std::abs(state.settings.current_q)>cybersand::WaveFlowImpulseLimits::kMaximumDelta)
        throw std::invalid_argument("Checkpoint driver impulse exceeds bounds");
    if (state.settings.enabled) {
        const auto& r=state.settings.region;
        const auto x=static_cast<std::int64_t>(r.position.x),y=static_cast<std::int64_t>(r.position.y);
        const auto w=static_cast<std::int64_t>(r.size.x),h=static_cast<std::int64_t>(r.size.y);
        if (x<0 || y<0 || w<1 || h<1 || w>4096 || h>4096/w || x+w>=pending.extent.x || y+h>pending.extent.y)
            throw std::invalid_argument("Checkpoint driver region is outside the finite canvas");
    }
    for (const auto& pair : {std::pair{"ticks",&state.ticks},std::pair{"changed_faces",&state.changed_faces},
            std::pair{"skipped_faces",&state.skipped_faces},std::pair{"saturated_faces",&state.saturated_faces}}) {
        const Variant value=driver.get(pair.first,Variant());
        if (value.get_type()!=Variant::INT || static_cast<std::int64_t>(value)<0)
            throw std::invalid_argument("Checkpoint driver counter is invalid");
        *pair.second=static_cast<std::uint64_t>(static_cast<std::int64_t>(value));
    }
    if (driver.get("applied_flux",Variant()).get_type()!=Variant::INT)
        throw std::invalid_argument("Checkpoint driver flux counter is invalid");
    state.applied_flux=static_cast<std::int64_t>(driver["applied_flux"]);
    if (!pending.checkpoint_driver_configured) {
        // False may only describe a genuinely never-configured state. Do not
        // discard nondefault saved settings or counters under this marker.
        if (Variant(settings)!=Variant(water_driver_settings_dictionary(WaterDriverSettings{})) ||
            phase!=0 || last_tick!=-1 || state.ticks!=0 || state.changed_faces!=0 ||
            state.skipped_faces!=0 || state.saturated_faces!=0 || state.applied_flux!=0 ||
            driver.get("last_delta_flux",Variant())!=Variant(0) ||
            driver.get("last",Variant())!=Variant(water_driver_result(cybersand::WaveFlowImpulseResult{})))
            throw std::invalid_argument("Unconfigured checkpoint Water driver must retain canonical defaults and zero counters");
        state=WaterDriverState{};
    }
    pending.world=std::move(restored); pending.pixelboats_checkpoint=true;
    pending.source_checkpoint_sha256=sha;
    pending.source_checkpoint_tick=static_cast<std::uint64_t>(tick);
}
