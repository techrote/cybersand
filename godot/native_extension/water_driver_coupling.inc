// PIXELBOATS-001, included by cyber_native_cell_world.cpp in namespace godot.
// A bounded external paddle/current actuator over the admitted Wave Water law.
// No material source/sink, decorative wave surface or new liquid owner exists.
// The simulation worker configures this value state and invokes it exactly at
// its ordinary semantic-tick boundary. Display frames and Rapier-only turns do
// not advance it. Existing World replacement generations revoke configuration.

namespace {

[[nodiscard]] String water_driver_outcome(cybersand::WaveFlowImpulseOutcome outcome) {
    using O = cybersand::WaveFlowImpulseOutcome;
    switch (outcome) {
        case O::Applied: return "applied";
        case O::Disabled: return "unsupported_water_law";
        case O::WorldFailed: return "world_failed";
        case O::TickInProgress: return "tick_in_progress";
        case O::InvalidRequest: return "invalid_request";
    }
    return "unknown";
}

[[nodiscard]] Dictionary water_driver_result(const cybersand::WaveFlowImpulseResult& result) {
    Dictionary value;
    value["outcome"] = water_driver_outcome(result.outcome);
    value["requested_faces"] = static_cast<std::int64_t>(result.requested_faces);
    value["changed_faces"] = static_cast<std::int64_t>(result.changed_faces);
    value["dry_faces"] = static_cast<std::int64_t>(result.dry_faces);
    value["blocked_faces"] = static_cast<std::int64_t>(result.blocked_faces);
    value["nonresident_faces"] = static_cast<std::int64_t>(result.nonresident_faces);
    value["paused_faces"] = static_cast<std::int64_t>(result.paused_faces);
    value["saturated_faces"] = static_cast<std::int64_t>(result.saturated_faces);
    value["applied_flux"] = result.applied_flux;
    return value;
}

} // namespace

Dictionary CyberNativeCellWorld::water_driver_settings_dictionary(const WaterDriverSettings& settings) {
    Dictionary value;
    value["enabled"] = settings.enabled;
    value["region"] = settings.region;
    value["period_ticks"] = static_cast<std::int64_t>(settings.period_ticks);
    value["amplitude"] = static_cast<double>(settings.amplitude_q) / 4096.0;
    value["current"] = static_cast<double>(settings.current_q) / 4096.0;
    return value;
}

Dictionary CyberNativeCellWorld::set_water_driver(const Dictionary& request) try {
    // Match the worker mailbox admission. These commands belong to its
    // ordinary native Workbench, outside a shared mechanical lease or shard
    // owner; they cannot bypass interval preparation or coherent custody.
    if (mechanical_.bound || shard_lab_.is_valid() || object_shard_m5_ ||
        mechanical_mutation_fenced() || !world_ ||
        world_->tick_index()!=world_->completed_tick_index()) {
        Dictionary out; out["accepted"]=false;
        out["refusal"]="Water driver requires the unbound native Workbench owner at a completed tick";
        return out;
    }
    if (has_failed()) return native_failure_status();
    const bool current_generation = water_driver_.generation == liquid_policy_session_generation_;
    auto next = current_generation ? water_driver_.settings : WaterDriverSettings{};
    String refusal;
    bool restart = false;
    for (const Variant& key : request.keys()) {
        if (key.get_type() != Variant::STRING && key.get_type() != Variant::STRING_NAME) {
            refusal = "Water driver keys must be strings";
            continue;
        }
        const String name = key;
        if (name != "enabled" && name != "region" && name != "period_ticks" &&
            name != "amplitude" && name != "current" && name != "restart")
            refusal = "Unknown Water driver setting: " + name;
    }
    const auto boolean = [&](const char* key, bool& value) {
        if (!request.has(key)) return;
        if (request[key].get_type() != Variant::BOOL) refusal = String(key) + " must be boolean";
        else value = request[key];
    };
    boolean("enabled", next.enabled);
    boolean("restart", restart);
    if (request.has("region")) {
        if (request["region"].get_type() != Variant::RECT2I) refusal = "Water driver region must be Rect2i";
        else next.region = request["region"];
    }
    if (request.has("period_ticks")) {
        if (request["period_ticks"].get_type() != Variant::INT) refusal = "Wave period must be an integer";
        else {
            const std::int64_t period = request["period_ticks"];
            if (period < 32 || period > 1200) refusal = "Wave period must be 32..1200 semantic ticks";
            else next.period_ticks = static_cast<std::uint32_t>(period);
        }
    }
    const auto number = [&](const char* key, std::int32_t& value, double low, double high) {
        if (!request.has(key)) return;
        const Variant item = request[key];
        if (item.get_type() != Variant::FLOAT && item.get_type() != Variant::INT) {
            refusal = String(key) + " must be a number"; return;
        }
        const double raw = item;
        if (!std::isfinite(raw) || raw < low || raw > high) {
            refusal = String(key) + " outside its admitted range"; return;
        }
        value = static_cast<std::int32_t>(std::llround(raw * 4096.0));
    };
    number("amplitude", next.amplitude_q, 0.0, 64.0);
    number("current", next.current_q, -32.0, 32.0);
    // Sum is the bounded external impulse. Do not hide clipping of a named
    // profile: a configuration above the bound is refused transactionally.
    if (static_cast<std::int64_t>(next.amplitude_q) + std::abs(next.current_q) >
        cybersand::WaveFlowImpulseLimits::kMaximumDelta)
        refusal = "Wave amplitude plus absolute current must not exceed 64";
    if (next.enabled || request.has("region")) {
        const auto x = static_cast<std::int64_t>(next.region.position.x);
        const auto y = static_cast<std::int64_t>(next.region.position.y);
        const auto w = static_cast<std::int64_t>(next.region.size.x);
        const auto h = static_cast<std::int64_t>(next.region.size.y);
        if (x < 0 || y < 0 || w < 1 || h < 1 || w > cybersand::WaveFlowImpulseLimits::kMaximumFaces ||
            h > cybersand::WaveFlowImpulseLimits::kMaximumFaces / std::max<std::int64_t>(w, 1) ||
            x + w >= extent_.x || y + h > extent_.y)
            refusal = "Water driver must cover 1..4096 faces inside the canvas, including the right neighbour";
    }
    if (next.enabled && !world_->wave_flow_enabled()) refusal = "Water driver requires Wave Flow Water";
    Dictionary result;
    result["accepted"] = refusal.is_empty();
    result["refusal"] = refusal;
    if (refusal.is_empty()) {
        if (!current_generation || restart) {
            water_driver_ = {};
            water_driver_.generation = liquid_policy_session_generation_;
            water_driver_.origin_tick = world_->tick_index();
        }
        water_driver_.settings = next;
    }
    result["applied"] = water_driver_settings_dictionary(
        water_driver_.generation == liquid_policy_session_generation_ ? water_driver_.settings : WaterDriverSettings{});
    result["session_generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    return result;
} catch (const std::exception& error) {
    record_native_failure("set_water_driver", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("set_water_driver", "unknown native exception");
    return native_failure_status();
}

Dictionary CyberNativeCellWorld::get_water_driver() const try {
    const bool current_generation = water_driver_.generation == liquid_policy_session_generation_;
    const auto state = current_generation ? water_driver_ : WaterDriverState{};
    Dictionary value;
    value["schema"] = "bounded-water-driver-v1";
    value["settings"] = water_driver_settings_dictionary(state.settings);
    value["available"] = world_ != nullptr && world_->wave_flow_enabled() &&
        !mechanical_.bound && !shard_lab_.is_valid() && !object_shard_m5_ &&
        !mechanical_mutation_fenced() && world_->tick_index()==world_->completed_tick_index();
    value["session_generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    value["ticks"] = static_cast<std::int64_t>(state.ticks);
    value["changed_faces"] = static_cast<std::int64_t>(state.changed_faces);
    value["skipped_faces"] = static_cast<std::int64_t>(state.skipped_faces);
    value["saturated_faces"] = static_cast<std::int64_t>(state.saturated_faces);
    value["applied_flux"] = state.applied_flux;
    value["last_delta_flux"] = state.last_delta_flux;
    value["last"] = water_driver_result(state.last);
    value["phase_ticks"] = current_generation && world_ ?
        static_cast<std::int64_t>(world_->tick_index() - state.origin_tick) : 0;
    value["quantity_source"] = false;
    const auto wake = water_wake_.generation == liquid_policy_session_generation_ ? water_wake_ : WaterWakeState{};
    Dictionary wake_value;
    wake_value["schema"] = "wet-surface-horizontal-transfer-v1";
    wake_value["samples"] = static_cast<std::int64_t>(wake.samples);
    wake_value["changed_faces"] = static_cast<std::int64_t>(wake.changed_faces);
    wake_value["last_changed_faces"] = static_cast<std::int64_t>(wake.last_changed_faces);
    wake_value["last_sample_points"] = static_cast<std::int64_t>(wake.last_sample_points);
    wake_value["skipped_faces"] = static_cast<std::int64_t>(wake.skipped_faces);
    wake_value["capacity_hits"] = static_cast<std::int64_t>(wake.capacity_hits);
    wake_value["applied_flux"] = wake.applied_flux;
    value["wake"] = wake_value;
    return value;
} catch (const std::exception& error) {
    record_native_failure("get_water_driver", error.what());
    return native_failure_status();
} catch (...) {
    record_native_failure("get_water_driver", "unknown native exception");
    return native_failure_status();
}

void CyberNativeCellWorld::water_driver_before_tick() try {
    if (mechanical_.bound || shard_lab_.is_valid() || object_shard_m5_ ||
        mechanical_mutation_fenced() || !world_ ||
        world_->tick_index()!=world_->completed_tick_index()) return;
    if (water_driver_.generation != liquid_policy_session_generation_) {
        water_driver_ = {}; // Native reset/replace revokes all prior actuators.
        return;
    }
    if (has_failed() || !water_driver_.settings.enabled) return;
    const auto tick = world_->tick_index();
    if (water_driver_.last_tick == tick) return; // No duplicate/interstitial forcing.
    const auto& settings = water_driver_.settings;
    const auto delta = settings.current_q + cybersand::wave_driver_triangle(
        tick - water_driver_.origin_tick, settings.period_ticks, settings.amplitude_q);
    const auto& r = settings.region;
    const auto result = world_->impart_wave_flow({r.position.x, r.position.y, r.size.x, r.size.y}, delta);
    water_driver_.last = result;
    water_driver_.last_delta_flux = delta;
    water_driver_.last_tick = tick;
    ++water_driver_.ticks;
    water_driver_.changed_faces += result.changed_faces;
    water_driver_.skipped_faces += result.dry_faces + result.blocked_faces + result.nonresident_faces + result.paused_faces;
    water_driver_.saturated_faces += result.saturated_faces;
    water_driver_.applied_flux += result.applied_flux;
} catch (const std::exception& error) {
    record_native_failure("water_driver_before_tick", error.what());
} catch (...) {
    record_native_failure("water_driver_before_tick", "unknown native exception");
}

void CyberNativeCellWorld::impart_workbench_water_wake() {
    if (water_wake_.generation != liquid_policy_session_generation_) {
        water_wake_ = {};
        water_wake_.generation = liquid_policy_session_generation_;
    }
    water_wake_.last_changed_faces = 0;
    water_wake_.last_sample_points = 0;
    if (!workbench_ || !world_ || !world_->wave_flow_enabled()) return;
    // One bounded wet-contour pass for the accepted physical sample. The
    // retained sample parser refuses duplicate sample serials. Readbacks never
    // call this method. It is deliberately opt-in with the generic hydro law.
    constexpr std::size_t kBodyFaceBudget = 64;
    constexpr std::uint64_t kSampleBudget = 1024;
    constexpr double kWakeMaximumDelta = 16.0 * 4096.0;
    const double rounds = world_->config().wave_flow.substeps;
    bool active = false;
    for (const auto& owner : workbench_->sample.owners) {
        if (!owner.instance || !owner.hydro.enabled || owner.hydro.drag <= 0) continue;
        active = true;
        std::array<std::int32_t, kBodyFaceBudget> faces{};
        std::size_t face_count = 0;
        for (int proxy = owner.first; proxy < owner.first + owner.count; ++proxy) {
            const auto& body = current_bodies_[static_cast<std::size_t>(proxy)];
            if (!body.valid) continue;
            for (int edge = 0; edge < 4; ++edge) {
                const bool horizontal = edge == 0 || edge == 2;
                const double side = edge < 2 ? -1.0 : 1.0;
                const double length = 2.0 * (horizontal ? body.half_size.x : body.half_size.y);
                const int count = std::clamp(static_cast<int>(std::ceil(length / 2.0)), 1, 32);
                const Vector2 local_normal = horizontal ? Vector2{0, static_cast<real_t>(side)}
                    : Vector2{static_cast<real_t>(side), 0};
                const Vector2 normal = local_normal.rotated(static_cast<real_t>(body.rotation));
                for (int sample = 0; sample < count; ++sample) {
                    if (water_wake_.last_sample_points >= kSampleBudget || face_count >= kBodyFaceBudget) {
                        ++water_wake_.capacity_hits;
                        break;
                    }
                    ++water_wake_.last_sample_points;
                    const double along = (static_cast<double>(sample) + .5) / count - .5;
                    const Vector2 local = horizontal
                        ? Vector2{static_cast<real_t>(along * length), static_cast<real_t>(side * body.half_size.y)}
                        : Vector2{static_cast<real_t>(side * body.half_size.x), static_cast<real_t>(along * length)};
                    const auto point = body.center + local.rotated(static_cast<real_t>(body.rotation)) + normal * real_t{1.25};
                    const auto x = static_cast<std::int32_t>(std::floor(point.x)) - (normal.x < -.25 ? 1 : 0);
                    const auto y = static_cast<std::int32_t>(std::floor(point.y));
                    if (!in_bounds(x, y) || !in_bounds(x + 1, y)) { ++water_wake_.skipped_faces; continue; }
                    const auto key = y * extent_.x + x;
                    if (std::find(faces.begin(), faces.begin() + static_cast<std::ptrdiff_t>(face_count), key) !=
                        faces.begin() + static_cast<std::ptrdiff_t>(face_count)) continue;
                    if (world_->stored_material(x, y) != cybersand::Material::Water ||
                        world_->stored_material(x + 1, y) != cybersand::Material::Water ||
                        world_->transient_obstacle_at(x, y) || world_->transient_obstacle_at(x + 1, y)) {
                        ++water_wake_.skipped_faces; continue;
                    }
                    faces[face_count++] = key;
                    const double mass = std::max(1., .5 * (world_->stored_state_a(x, y) + world_->stored_state_a(x + 1, y)));
                    const double fluid_cells_per_sample = std::clamp(
                        static_cast<double>(world_->wave_flow_flux(x, y)) * rounds / (4096.0 * mass), -2., 2.);
                    const double surface_cells_per_sample =
                        (body.velocity.x - body.angular_velocity * (point.y - body.com.y)) * body.dt;
                    // Normal-facing surfaces carry more liquid than tangential
                    // skin. This is a bounded horizontal velocity relaxation,
                    // not a claim of exact combined Rapier/grid momentum balance.
                    const double coupling = .20 * owner.hydro.drag * (.08 + .92 * std::abs(normal.x));
                    const double raw = (surface_cells_per_sample - fluid_cells_per_sample) *
                        mass * 4096.0 * coupling / rounds;
                    const auto delta = static_cast<std::int32_t>(std::llround(std::clamp(raw, -kWakeMaximumDelta, kWakeMaximumDelta)));
                    if (delta == 0) continue;
                    const auto result = world_->impart_wave_flow({x, y, 1, 1}, delta);
                    water_wake_.changed_faces += result.changed_faces;
                    water_wake_.last_changed_faces += result.changed_faces;
                    water_wake_.skipped_faces += result.paused_faces + result.blocked_faces + result.dry_faces + result.nonresident_faces;
                    water_wake_.applied_flux += result.applied_flux;
                    water_wake_.capacity_hits += result.saturated_faces;
                }
            }
        }
        if (water_wake_.last_sample_points >= kSampleBudget) break;
    }
    if (active) ++water_wake_.samples;
}
