// PIXELBOATS-RENAISSANCE-001: exclusive-owner completed-boundary capture.
// No mutable World handle escapes. All restoration work precedes adoption.
namespace {
constexpr std::int64_t kPixelboatsCheckpointMaximumBytes = 512LL*1024*1024;
}
Dictionary CyberNativeCellWorld::capture_pixelboats_checkpoint() const {
    Dictionary result; result["ok"]=false;
    const auto started=std::chrono::steady_clock::now();
    try {
        if (!world_ || has_failed() || !workbench_ || !world_->wave_flow_enabled())
            throw std::invalid_argument("Pixelboats checkpoint requires a healthy native Wave Workbench");
        if (world_->tick_index()!=world_->completed_tick_index())
            throw std::invalid_argument("Pixelboats checkpoint requires a completed native tick");
        const auto bytes=world_->save_physical_state();
        if (bytes.size()>static_cast<std::size_t>(kPixelboatsCheckpointMaximumBytes))
            throw std::length_error("Pixelboats checkpoint exceeds 512 MiB");
        PackedByteArray payload;
        if (payload.resize(static_cast<std::int64_t>(bytes.size()))!=OK) throw std::bad_alloc();
        std::copy(bytes.begin(),bytes.end(),payload.ptrw());
        Dictionary capsule;
        capsule["schema"]=1; capsule["extent"]=extent_; capsule["bytes"]=payload;
        capsule["workbench_response"]=workbench_->response;
        capsule["sha256"]=String(cybersand::Sha256::hex(cybersand::Sha256::of(bytes)).c_str());
        capsule["physical_hash"]=get_physical_state_hash();
        capsule["physical_hash_version"]=static_cast<std::int64_t>(world_->physical_state_hash_version());
        capsule["physical_format_version"]=static_cast<std::int64_t>(world_->physical_state_format_version());
        capsule["completed_tick"]=static_cast<std::int64_t>(world_->completed_tick_index());
        capsule["native_generation"]=static_cast<std::int64_t>(liquid_policy_session_generation_);
        capsule["water_driver"]=get_water_driver(); capsule["flooding"]=get_pixelboat_flooding_state();
        const bool current=water_driver_.generation==liquid_policy_session_generation_;
        capsule["driver_last_tick"]=current && water_driver_.last_tick!=UINT64_MAX
            ? Variant(static_cast<std::int64_t>(water_driver_.last_tick)) : Variant(-1);
        capsule["simulation_window_enabled"]=simulation_window_enabled_;
        capsule["cadence_lod_enabled"]=cadence_lod_enabled_;
        capsule["liquid_surface_adhesion_enabled"]=liquid_surface_adhesion_enabled_;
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
    if (saved.get("schema",Variant())!=Variant(1) || saved.get("extent",Variant())!=Variant(pending.extent) ||
        saved.get("bytes",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY ||
        saved.get("sha256",Variant()).get_type()!=Variant::STRING ||
        saved.get("physical_hash",Variant()).get_type()!=Variant::STRING ||
        saved.get("completed_tick",Variant()).get_type()!=Variant::INT ||
        saved.get("water_driver",Variant()).get_type()!=Variant::DICTIONARY ||
        saved.get("flooding",Variant()).get_type()!=Variant::DICTIONARY ||
        saved.get("driver_last_tick",Variant()).get_type()!=Variant::INT ||
        saved.get("physical_format_version",Variant())!=Variant(6) ||
        saved.get("physical_hash_version",Variant())!=Variant(6) || !pending.workbench)
        throw std::invalid_argument("Incomplete or incompatible Pixelboats checkpoint capsule");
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
        restored->liquid_solver_policy().policy_hash()!=execution->liquid_solver_policy.policy_hash())
        throw std::invalid_argument("Checkpoint Water law differs from its saved requested setup");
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
    pending.world=std::move(restored); pending.pixelboats_checkpoint=true;
    pending.source_checkpoint_sha256=sha;
    pending.source_checkpoint_tick=static_cast<std::uint64_t>(tick);
}
