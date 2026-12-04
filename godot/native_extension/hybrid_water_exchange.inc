// This adapter is a serial transaction authority, not a particle solver. The
// main-thread fluid service supplies detached actual-backend receipts. Native
// workers never call Godot scene nodes, Fluid2D, or PhysicsServer2D.
Dictionary CyberNativeCellWorld::hybrid_water_status() const {
    Dictionary out;
    out["schema"] = "cybersand.hybrid-water.v1";
    out["native_instance_id"] = static_cast<std::int64_t>(get_instance_id());
    out["generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    out["tick"] = world_ ? static_cast<std::int64_t>(world_->completed_tick_index()) : -1;
    out["bound"] = hybrid_water_ != nullptr;
    out["sequence"] = static_cast<std::int64_t>(hybrid_water_sequence_);
    out["particle_units"] = static_cast<std::int64_t>(hybrid_water_particle_units_);
    out["particle_count"] = static_cast<std::int64_t>(hybrid_water_particle_count_);
    out["backend_step"] = static_cast<std::int64_t>(hybrid_water_step_);
    out["stale_generation"] = hybrid_water_ && hybrid_water_generation_ != liquid_policy_session_generation_;
    out["phase"] = hybrid_water_ ? String(cybersand::HybridWaterExchange::phase_name(hybrid_water_->phase()).data()) : String("unbound");
    out["token"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->token()) : 0;
    out["escrow_quantity"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->escrow()) : 0;
    out["particle_quantity"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->particle_owned()) : 0;
    out["pending_retirement_quantity"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->pending_return()) : 0;
    out["native_debited"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->native_debited()) : 0;
    out["native_credited"] = hybrid_water_ ? static_cast<std::int64_t>(hybrid_water_->native_credited()) : 0;
    out["balanced"] = !hybrid_water_ || hybrid_water_->balanced();
    out["save_refused"] = hybrid_water_capture_refused();
    out["scope"] = "mass8 FreeMass Water; homogeneous particle authority; exact quantity and nominal volume; no momentum/thermal/persistence claim";
    return out;
}

Dictionary CyberNativeCellWorld::hybrid_water_exchange(const Dictionary& request) try {
    using Journal = cybersand::HybridWaterExchange;
    using mechanical_interval_detail::integer;
    const auto result = [&](bool ok, const char* code, std::uint64_t moved = 0) {
        auto out = hybrid_water_status();
        out["ok"] = ok;
        out["code"] = code;
        out["moved_quantity"] = static_cast<std::int64_t>(moved);
        return out;
    };
    if (!mechanical_owner() || mechanical_mutation_fenced() || !world_ || world_->has_failed() || world_->is_tick_in_progress())
        return result(false, "exclusive_native_frontier_required");
    std::uint64_t generation{}, tick{}, sequence{};
    // RefCounted ObjectIDs use the high bit. Godot transports that same opaque
    // identity through a signed Variant::INT; negativity is not staleness.
    if (!request.has("native_instance_id") || request["native_instance_id"].get_type() != Variant::INT ||
        !integer(request, "generation", generation, true) || !integer(request, "tick", tick) ||
        !integer(request, "sequence", sequence, true) ||
        static_cast<std::uint64_t>(static_cast<std::int64_t>(request["native_instance_id"])) != get_instance_id() ||
        generation != liquid_policy_session_generation_ ||
        tick != world_->completed_tick_index()) return result(false, "stale_native_identity");
    if (!request.has("op") || request["op"].get_type() != Variant::STRING)
        return result(false, "operation_required");
    const String op = request["op"];
    if (op == "bind") {
        const bool replacing_empty = hybrid_water_ != nullptr;
        if (replacing_empty && (hybrid_water_->owned_quantity() != 0 ||
            hybrid_water_->phase() != Journal::Phase::Idle || !hybrid_water_->balanced()))
            return result(false, "existing_transfer_ownership");
        if (sequence != hybrid_water_sequence_ + 1) return result(false, "stale_sequence");
        std::uint64_t radius_num{}, radius_den{}, pitch_num{}, pitch_den{};
        if (!integer(request, "radius_num", radius_num, true) || !integer(request, "radius_den", radius_den, true) ||
            !integer(request, "cell_pitch_num", pitch_num, true) || !integer(request, "cell_pitch_den", pitch_den, true) ||
            radius_num > 4096 || radius_den > 4096 || pitch_num > 4096 || pitch_den > 4096)
            return result(false, "calibration_invalid");
        const auto calibration = Journal::calibrate(static_cast<std::uint32_t>(radius_num), static_cast<std::uint32_t>(radius_den),
            static_cast<std::uint32_t>(pitch_num), static_cast<std::uint32_t>(pitch_den), world_->config().water_experiment_policy.maximum());
        if (!calibration.valid || calibration.denominator != 1 || calibration.numerator > Journal::maximum_region_cells * 255ULL)
            return result(false, "fractional_or_excess_particle_quantity_unsupported");
        if (world_->config().water_experiment_policy.maximum() != 255 || world_->pressure_flow_enabled() ||
            world_->wave_flow_enabled() || world_->whole_cell_water_enabled() || world_->ballistic_water_enabled())
            return result(false, "native_policy_unsupported");
        hybrid_water_ = std::make_unique<Journal>();
        hybrid_water_generation_ = generation;
        hybrid_water_sequence_ = sequence;
        hybrid_water_particle_units_ = calibration.numerator;
        hybrid_water_particle_count_ = 0;
        hybrid_water_step_ = 0;
        hybrid_water_return_step_ = 0;
        return result(true, replacing_empty ? "rebound_empty" : "bound");
    }
    if (!hybrid_water_ || generation != hybrid_water_generation_) return result(false, "unbound_or_stale_generation");
    if (sequence != hybrid_water_sequence_ + 1) return result(false, "stale_sequence");
    std::uint64_t token{}, quantity{};
    cybersand::RectI64 region;
    if (op == "take" || op == "reserve_return" || op == "deposit") {
        if (!request.has("region") || request["region"].get_type() != Variant::RECT2I)
            return result(false, "region_required");
        const Rect2i rect = request["region"];
        region = {rect.position.x, rect.position.y, rect.size.x, rect.size.y};
        if (region.width < 1 || region.height < 1 || !in_bounds(region.x, region.y) ||
            !in_bounds(region.x + region.width - 1, region.y + region.height - 1))
            return result(false, "region_outside_native_world");
    }
    if (op == "take" || op == "reserve_return" || op == "admit" || op == "retire") {
        if (!integer(request, "quantity", quantity, true) || quantity % hybrid_water_particle_units_ != 0)
            return result(false, "whole_particle_quantity_required");
    }
    if (op == "admit" || op == "retire" || op == "deposit" || op == "cancel_return") {
        if (!integer(request, "token", token, true)) return result(false, "token_required");
    }
    Journal::Result receipt;
    std::uint64_t count_before{}, count_after{}, backend_step{};
    if (op == "admit" || op == "retire" || op == "reserve_return") {
        if (!integer(request, "backend_step", backend_step) || backend_step < hybrid_water_step_)
            return result(false, "stale_backend_step");
    }
    if (op == "admit" || op == "retire") {
        if (!integer(request, "count_before", count_before) || !integer(request, "count_after", count_after) ||
            count_before != hybrid_water_particle_count_) return result(false, "population_receipt_mismatch");
        const auto number = quantity / hybrid_water_particle_units_;
        if ((op == "admit" && (count_after < count_before || count_after - count_before != number)) ||
            (op == "retire" && (count_before < count_after || count_before - count_after != number || backend_step <= hybrid_water_return_step_)))
            return result(false, "completed_population_receipt_required");
    }
    if (op == "take") receipt = hybrid_water_->take(*world_, region, quantity);
    else if (op == "admit") receipt = hybrid_water_->acknowledge_admission(token, quantity);
    else if (op == "reserve_return") receipt = hybrid_water_->reserve_return(*world_, region, quantity);
    else if (op == "retire") receipt = hybrid_water_->acknowledge_retirement(token, quantity);
    else if (op == "deposit") receipt = hybrid_water_->deposit(*world_, region, token);
    else if (op == "cancel_return") receipt = hybrid_water_->cancel_unsubmitted_return(token);
    else return result(false, "unknown_operation");
    // A partial native movement is a committed frontier even when the full
    // requested transfer did not complete. The receipt retains every moved unit.
    if (receipt.ok || receipt.moved != 0) {
        ++hybrid_water_sequence_;
        if (receipt.moved != 0 && (op == "take" || op == "deposit")) ++revision_;
        if (op == "admit" || op == "retire") {
            hybrid_water_particle_count_ = count_after;
            hybrid_water_step_ = backend_step;
        }
        if (op == "reserve_return") hybrid_water_return_step_ = backend_step;
    }
    return result(receipt.ok, receipt.code.data(), receipt.moved);
} catch (const std::exception& error) {
    record_native_failure("hybrid_water_exchange", error.what());
    auto out = hybrid_water_status(); out["ok"] = false; out["code"] = "native_exception_hold";
    return out;
} catch (...) {
    record_native_failure("hybrid_water_exchange", "unknown native exception");
    auto out = hybrid_water_status(); out["ok"] = false; out["code"] = "native_exception_hold";
    return out;
}
