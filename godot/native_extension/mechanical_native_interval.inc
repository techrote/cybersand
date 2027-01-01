// Production opt-in native half of the mechanical interval. This code runs on
// the existing exclusive World owner. It never advances Rapier or borrows RIDs.
namespace m5_bridge {
Dictionary micro_observation(const cybersand::object_shard::MicrofragmentObservation& observation);
}
namespace mechanical_interval_detail {
constexpr std::uint64_t maximum_identity = 9'007'199'254'740'991ULL;
constexpr double semantic_delta = 1.0 / 60.0;

bool integer(const Dictionary& value, const char* name, std::uint64_t& out,
             bool positive = false) {
    if (!value.has(name) || value[name].get_type() != Variant::INT) return false;
    const auto read = static_cast<std::int64_t>(value[name]);
    if (read < (positive ? 1 : 0) || static_cast<std::uint64_t>(read) > maximum_identity) return false;
    out = static_cast<std::uint64_t>(read);
    return true;
}

bool exact_keys(const Dictionary& value, std::initializer_list<const char*> names) {
    if (value.size() != static_cast<std::int64_t>(names.size())) return false;
    for (const auto* name : names) if (!value.has(name)) return false;
    return true;
}

bool same_dictionary(const Dictionary& actual, const Dictionary& expected) {
    if (actual.size() != expected.size()) return false;
    const auto names = expected.keys();
    for (std::int64_t i = 0; i < names.size(); ++i)
        if (!actual.has(names[i]) || actual[names[i]] != expected[names[i]]) return false;
    return true;
}
} // namespace mechanical_interval_detail

bool CyberNativeCellWorld::mechanical_owner() const noexcept {
    return mechanical_.owner == std::thread::id{} || mechanical_.owner == std::this_thread::get_id();
}

bool CyberNativeCellWorld::mechanical_mutation_fenced() const noexcept {
    if (mechanical_.bound && !mechanical_owner()) return true;
    if (mechanical_.internal_operation || mechanical_.committing_tick) return false;
    // Controlled edits revoke claims before mutation. Unmediated same-payload
    // ABA is refused while claims or committed transfer custody remain.
    if (object_shard_m5_ && (object_shard_m5_->pending() ||
        (object_shard_m5_->debris && object_shard_m5_->debris->active()!=0))) return true;
    if (shard_owner() && shard_lab_->coordinator_->microfragment_active()) return true;
    return mechanical_.phase == MechanicalPhase::Prepared || mechanical_.phase == MechanicalPhase::Constraint ||
        mechanical_.phase == MechanicalPhase::AwaitingNativeTick ||
        mechanical_.phase == MechanicalPhase::Partial || mechanical_.phase == MechanicalPhase::Held;
}

bool CyberNativeCellWorld::mechanical_world_matches() const {
    if (!mechanical_owner() || !world_ || world_->has_failed() || world_->is_tick_in_progress() ||
        liquid_policy_session_generation_ != mechanical_.native_generation ||
        world_->completed_tick_index() != mechanical_.native_tick) return false;
    if (!shard_owner()) return mechanical_.shard_session == 0 && !shard_lab_.is_valid();
    const auto proof = shard_lab_->coordinator_->m4_owner_readback();
    return proof.world_available && !proof.quarantined && !shard_quarantined_ &&
        proof.session == mechanical_.shard_session && proof.world_incarnation == mechanical_.world_incarnation;
}

bool CyberNativeCellWorld::mechanical_capture_material_frontier() {
    mechanical_.initial_revision = revision_;
    mechanical_.initial_material_revision = shard_owner()
        ? shard_lab_->coordinator_->world_material_revision() : 0;
    mechanical_.initial_material_owner_count = 0;
    if (shard_owner()) for (const auto& shard : shard_lab_->coordinator_->registry().shards()) {
        // A captured Prepared candidate does not yet own any material. Its
        // reversible reservation and cancellation must not manufacture effects.
        if (!shard.owns_inventory()) continue;
        if (mechanical_.initial_material_owner_count == mechanical_.initial_material_owners.size()) return false;
        const auto handle = shard.handle();
        mechanical_.initial_material_owners[mechanical_.initial_material_owner_count++] = {
            handle.session, handle.id, handle.generation, shard.material_revision(), shard.geometry().revision};
    }
    mechanical_.material_frontier_recorded = true;
    return true;
}

bool CyberNativeCellWorld::mechanical_material_changed() const {
    if (!mechanical_.material_frontier_recorded ||
        liquid_policy_session_generation_ != mechanical_.native_generation) return false;
    if (revision_ != mechanical_.initial_revision) return true;
    if (!shard_owner()) return mechanical_.initial_material_owner_count != 0;
    if (shard_lab_->coordinator_->world_material_revision() != mechanical_.initial_material_revision) return true;
    std::size_t index = 0;
    for (const auto& shard : shard_lab_->coordinator_->registry().shards()) {
        if (!shard.owns_inventory()) continue;
        if (index == mechanical_.initial_material_owner_count) return true;
        const auto& original = mechanical_.initial_material_owners[index++];
        const auto handle = shard.handle();
        if (handle.session != original.session || handle.id != original.id || handle.generation != original.generation ||
            shard.material_revision() != original.material_revision || shard.geometry().revision != original.geometry_revision)
            return true;
    }
    return index != mechanical_.initial_material_owner_count;
}

bool CyberNativeCellWorld::mechanical_base_matches(const Dictionary& request) const {
    using namespace mechanical_interval_detail;
    std::uint64_t lease{}, interval{}, generation{};
    return mechanical_owner() && integer(request, "native_lease", lease, true) &&
        integer(request, "interval_id", interval, true) && integer(request, "generation", generation, true) &&
        lease == mechanical_.native_lease && interval == mechanical_.interval_id && generation == mechanical_.generation;
}

Dictionary CyberNativeCellWorld::mechanical_identity(bool prepared) const {
    Dictionary identity;
    identity["native_instance_id"] = static_cast<std::int64_t>(get_instance_id());
    identity["native_generation"] = static_cast<std::int64_t>(mechanical_.native_generation);
    identity["shard_session"] = static_cast<std::int64_t>(mechanical_.shard_session);
    identity["world_incarnation"] = static_cast<std::int64_t>(mechanical_.world_incarnation);
    identity["native_lease"] = static_cast<std::int64_t>(mechanical_.native_lease);
    identity["interval_id"] = static_cast<std::int64_t>(mechanical_.interval_id);
    identity["generation"] = static_cast<std::int64_t>(mechanical_.generation);
    identity["physics_step"] = static_cast<std::int64_t>(mechanical_.physics_step + (prepared ? 1U : 0U));
    identity["segment_index"] = static_cast<std::int64_t>(mechanical_.completed_segments);
    identity["segment_count"] = static_cast<std::int64_t>(mechanical_.segment_count);
    identity["interval_delta"] = mechanical_.interval_delta;
    identity["segment_delta"] = prepared ? mechanical_.prepared_delta : 0.0;
    return identity;
}

Dictionary CyberNativeCellWorld::mechanical_readback() const {
    Dictionary out;
    out["native_instance_id"] = static_cast<std::int64_t>(get_instance_id());
    out["native_generation"] = static_cast<std::int64_t>(liquid_policy_session_generation_);
    out["native_tick"] = get_tick_index();
    out["revision"] = static_cast<std::int64_t>(revision_);
    out["world_healthy"] = world_ && !world_->has_failed();
    out["shard_session"] = 0;
    out["world_incarnation"] = 0;
    out["material_revision"] = 0;
    out["object_shard_attached"] = shard_owner();
    out["geometry_pending"] = false;
    out["promotion_pending"] = false;
    Array cohort;
    if (shard_owner()) {
        const auto proof = shard_lab_->coordinator_->m4_owner_readback();
        out["shard_session"] = static_cast<std::int64_t>(proof.session);
        out["world_incarnation"] = static_cast<std::int64_t>(proof.world_incarnation);
        out["material_revision"] = static_cast<std::int64_t>(shard_lab_->coordinator_->world_material_revision());
        out["promotion_pending"] = proof.promotion_pending;
        out["world_healthy"] = !proof.quarantined && !shard_quarantined_ && !proof.truncated &&
            proof.world_available && world_ && !world_->has_failed();
        bool geometry_pending = false;
        for (std::size_t index = 0; index < proof.copied_count; ++index) {
            const auto& body = proof.bodies[index];
            geometry_pending = geometry_pending || body.geometry_pending;
            if (!body.has_body) continue;
            const auto& pose = body.pose;
            Dictionary row;
            row["session"] = static_cast<std::int64_t>(body.shard.session);
            row["id"] = static_cast<std::int64_t>(body.shard.id);
            row["generation"] = static_cast<std::int64_t>(body.shard.generation);
            row["body_generation"] = static_cast<std::int64_t>(body.body_generation);
            row["geometry_revision"] = static_cast<std::int64_t>(pose.geometry_revision);
            row["pose_serial"] = static_cast<std::int64_t>(pose.pose_serial);
            row["x"] = pose.x; row["y"] = pose.y; row["rotation"] = pose.rotation;
            row["vx"] = pose.vx; row["vy"] = pose.vy; row["angular_velocity"] = pose.angular_velocity;
            row["sleeping"] = pose.sleeping;
            cohort.push_back(row);
        }
        out["geometry_pending"] = geometry_pending;
    }
    out["cohort"] = cohort;
    out["active_bodies"] = cohort.size();
    std::int64_t immutable_bodies = 0;
    for (std::size_t id = 1; id <= current_body_high_water_; ++id)
        if (current_bodies_[id].valid) ++immutable_bodies;
    out["immutable_proxies"] = immutable_bodies;
    return out;
}

Dictionary CyberNativeCellWorld::mechanical_interval_status(bool include_readback) const {
    Dictionary out;
    if (!mechanical_owner()) { out["ok"] = false; out["reason"] = "native_owner_thread"; return out; }
    const char* phase = "idle";
    switch (mechanical_.phase) {
    case MechanicalPhase::Idle: break;
    case MechanicalPhase::Ready: phase = "ready"; break;
    case MechanicalPhase::Prepared: phase = "prepared"; break;
    case MechanicalPhase::Constraint: phase = "constraint"; break;
    case MechanicalPhase::AwaitingNativeTick: phase = "awaiting_native_tick"; break;
    case MechanicalPhase::Complete: phase = "complete"; break;
    case MechanicalPhase::Cancelled: phase = "cancelled"; break;
    case MechanicalPhase::Partial: phase = "partial_retired"; break;
    case MechanicalPhase::Held: phase = "held"; break;
    case MechanicalPhase::Retired: phase = "retired"; break;
    }
    out["schema"] = "cybersand-native-mechanical-interval-v1";
    out["phase"] = phase;
    out["owner_bound"] = mechanical_.bound;
    if (structures_in_flight_) out["structures_pending"] = true;
    out["identity"] = mechanical_identity(mechanical_.phase == MechanicalPhase::Prepared);
    out["native_tick"] = get_tick_index();
    out["native_tick_before"] = static_cast<std::int64_t>(mechanical_.native_tick);
    out["physics_step"] = static_cast<std::int64_t>(mechanical_.physics_step);
    out["completed_segments"] = static_cast<std::int64_t>(mechanical_.completed_segments);
    out["segment_count"] = static_cast<std::int64_t>(mechanical_.segment_count);
    out["interval_delta"] = mechanical_.interval_delta;
    out["segment_delta"] = mechanical_.prepared_delta;
    out["consumed_delta"] = mechanical_.consumed_delta;
    out["material_effects_committed"] = mechanical_.material_effects_committed || mechanical_material_changed();
    out["material_frontier_recorded"] = mechanical_.material_frontier_recorded;
    out["native_revision_before"] = static_cast<std::int64_t>(mechanical_.initial_revision);
    out["native_material_revision_before"] = static_cast<std::int64_t>(mechanical_.initial_material_revision);
    out["owned_material_domains_before"] = static_cast<std::int64_t>(mechanical_.initial_material_owner_count);
    out["occupancy_committed"] = mechanical_.occupancy_committed;
    out["prepared_native_operations"] = 0; // Preparation only acquires an owner-local boundary.
    out["committed_native_operations"] = static_cast<std::int64_t>(mechanical_.committed_native_operations);
    out["native_tick_completed"] = mechanical_.phase == MechanicalPhase::Complete;
    out["fault"] = mechanical_.fault;
    // Internal scalar-frontier checks do not consume a second cohort export.
    // Authoritative commit still takes its own independent fresh readback.
    // Adverse held/partial/retired states always retain complete diagnostics.
    if (include_readback || mechanical_.phase == MechanicalPhase::Constraint || mechanical_.phase == MechanicalPhase::Held ||
        mechanical_.phase == MechanicalPhase::Partial || mechanical_.phase == MechanicalPhase::Retired)
        out["readback"] = mechanical_readback();
    else out["observation_scope"] = "native-interval-frontier";
    return out;
}

Dictionary CyberNativeCellWorld::mechanical_result(bool accepted, const char* reason, bool full) const {
    auto out = mechanical_interval_status(full);
    out["ok"] = accepted;
    out["accepted"] = accepted;
    out["reason"] = reason;
    return out;
}

Dictionary CyberNativeCellWorld::mechanical_hold(const char* reason) {
    mechanical_.phase = MechanicalPhase::Held;
    mechanical_.fault = reason;
    return mechanical_result(false, reason);
}

Dictionary CyberNativeCellWorld::mechanical_owner_bind(const Dictionary& request) {
    using namespace mechanical_interval_detail;
    std::uint64_t generation{};
    if (!mechanical_owner() || !exact_keys(request, {"generation"}) ||
        !integer(request, "generation", generation, true))
        return mechanical_result(false, "native_owner_identity");
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || mechanical_.bound ||
        (mechanical_.phase != MechanicalPhase::Idle && mechanical_.phase != MechanicalPhase::Retired))
        return mechanical_result(false, "native_owner_already_bound_or_retired");
    const auto sequence = mechanical_.lease_sequence;
    mechanical_ = {};
    mechanical_.lease_sequence = sequence;
    mechanical_.owner = std::this_thread::get_id();
    mechanical_.bound = true;
    mechanical_.generation = generation;
    mechanical_.native_generation = liquid_policy_session_generation_;
    mechanical_.native_tick = world_->completed_tick_index();
    return mechanical_result(true, "native_owner_bound");
}

Dictionary CyberNativeCellWorld::mechanical_owner_retire(const Dictionary& request) {
    if (structures_in_flight_) return mechanical_result(false, "structures_pending");
    if (!mechanical_owner()) return mechanical_result(false,"native_owner_thread");
    const bool split_disposal=object_shard_m5_&&object_shard_m5_->micro_split.pending()&&
        object_shard_m5_->micro_split.disposal_requested&&!object_shard_m5_->micro_retirement.pending()&&
        !object_shard_m5_->native_edit.pending&&!object_shard_m5_->continuing_geometry.pending&&
        (object_shard_m5_->phase==ObjectShardM5State::Phase::Idle||
         object_shard_m5_->phase==ObjectShardM5State::Phase::Complete||
         object_shard_m5_->phase==ObjectShardM5State::Phase::Cancelled);
    if (object_shard_m5_ && object_shard_m5_->pending() && !split_disposal)
        return mechanical_result(false, "m5_pending_custody_requires_live_owner");
    using namespace mechanical_interval_detail;
    std::uint64_t generation{};
    if (!mechanical_owner() || !exact_keys(request, {"generation"}) ||
        !integer(request, "generation", generation, true) || !mechanical_.bound ||
        generation != mechanical_.generation || liquid_policy_session_generation_ != mechanical_.native_generation)
        return mechanical_result(false, "native_owner_identity");
    // The admitted compact body has no scene node. Retire this exact stored
    // resource here, on its actual owner, before permitting whole-World disposal.
    // The Registry inventory remains authoritative until that explicit disposal;
    // this is not deposition or natural material retirement.
    if (shard_owner() && shard_lab_->coordinator_->microfragment_active()) {
        if (!Thread::is_main_thread() || !object_shard_m5_)
            return mechanical_result(false, "m5_micro_retirement_owner_required");
        auto& state=*object_shard_m5_;
        if (!state.micro_resources_retired()) {
            auto* server=PhysicsServer2D::get_singleton();
            if(!server)return mechanical_result(false,"m5_micro_retirement_server_required");
            const auto slots=shard_lab_->coordinator_->registry().microfragments();
            // Validate the complete roster before the first irreversible free.
            for(std::size_t slot=0;slot<slots.size();++slot)if(slots[slot].active) {
                const auto& stored=state.micro_resources[slot];
                if(!stored.resource.is_valid()||
                    stored.resource.get_id()!=slots[slot].observation.resource.resource_id||
                    stored.transaction!=slots[slot].observation.transaction||
                    stored.destination_generation!=slots[slot].observation.resource.destination_generation)
                    return mechanical_result(false,"m5_micro_retirement_resource_required");
            }
            std::array<std::uint64_t,cybersand::object_shard::kMicrofragmentSlots> seen{};
            std::size_t seen_count=0;
            for(std::size_t slot=0;slot<slots.size();++slot) {
                const auto& stored=state.micro_resources[slot];if(!stored.resource.is_valid())continue;
                for(std::size_t at=0;at<seen_count;++at)if(seen[at]==stored.resource.get_id())
                    return mechanical_result(false,"m5_micro_retirement_duplicate_resource");
                seen[seen_count++]=stored.resource.get_id();
                if(slots[slot].active)continue;
                const auto& split=state.micro_split;bool attributed=false;
                if(split_disposal) {
                    attributed=slot==split.source_slot&&stored.resource.get_id()==split.source.resource.resource_id&&
                        stored.transaction==split.source.transaction&&stored.destination_generation==split.source.resource.destination_generation;
                    for(std::size_t child=0;child<2;++child)if(split.reserved[child]) {
                        const auto& reserved=split.children[child].reservation;
                        if(slot==reserved.micro_slot&&stored.transaction==reserved.transaction&&
                            stored.destination_generation==reserved.generation)attributed=true;
                    }
                }
                if(!attributed||server->body_get_object_instance_id(stored.resource)!=0||
                    (server->body_get_space(stored.resource).is_valid()&&server->body_get_space(stored.resource)!=state.space))
                    return mechanical_result(false,"m5_micro_retirement_unattributed_held_resource");
            }
            Array rows;
            for(std::size_t slot=0;slot<slots.size();++slot) {
                auto& prior=state.micro_resources[slot];
                if(!prior.resource.is_valid()&&bool(prior.retirement.get("body_freed",false))) {
                    rows.push_back(prior.retirement.duplicate(true));continue;
                }
                if(!prior.resource.is_valid())continue;
                auto& stored=state.micro_resources[slot];Dictionary retired;
                retired["slot"]=int(slot);
                retired["transaction"]=String::utf8(std::to_string(stored.transaction).c_str());
                retired["destination_generation"]=String::utf8(std::to_string(stored.destination_generation).c_str());
                retired["resource_id"]=String::utf8(std::to_string(stored.resource.get_id()).c_str());
                retired["space_id"]=String::utf8(std::to_string(server->body_get_space(stored.resource).get_id()).c_str());
                retired["owner_generation"]=String::utf8(std::to_string(mechanical_.generation).c_str());
                retired["completed_tick"]=String::utf8(std::to_string(world_->completed_tick_index()).c_str());
                retired["shape_count"]=server->body_get_shape_count(stored.resource);
                retired["material_slot_active_at_disposal"]=slots[slot].active;
                if(split_disposal)retired["split_transaction"]=String::utf8(std::to_string(state.micro_split.transaction).c_str());
                retired["body_freed"]=false;retired["scope"]="explicit_whole_owner_disposal";
                retired["natural_material_retirement"]=false;stored.retirement=retired;rows.push_back(retired);
                server->free_rid(stored.resource);stored.resource=RID();retired["body_freed"]=true;
            }
            if(rows.is_empty())return mechanical_result(false,"m5_micro_retirement_roster_missing");
            // The first receipt remains a compatibility view; every resource
            // has its own retained identity in the complete receipt cohort.
            state.micro_resource_retirement=Dictionary(rows[0]).duplicate(true);
            state.micro_resource_retirement["resources"]=rows;
            state.micro_resource_retirement["all_bodies_freed"]=true;
        }
    }
    if(split_disposal) {
        // Raw RIDs are absent, but pooled references and full scene bodies may
        // still exist. Keep native reset fenced until their actual closure is
        // acknowledged by the same bound split helper and owner.
        object_shard_m5_->micro_split.phase=ObjectShardM5State::MicroSplit::Phase::ResourcesDisposed;
        object_shard_m5_->micro_resource_retirement["split_material_disposal"]="only upon explicit World replacement; Registry custody retained";
    }
    // The material/consumed-time ledger survives mechanical resource retirement.
    // Reconstructing another solver from these values is not solver rollback.
    mechanical_.material_effects_committed = mechanical_.material_effects_committed || mechanical_material_changed();
    mechanical_.phase = MechanicalPhase::Held;
    mechanical_.fault = "native_owner_retired_requires_world_replacement";
    auto result=mechanical_result(true, "native_owner_retired");
    if(object_shard_m5_&&!object_shard_m5_->micro_resource_retirement.is_empty())
        result["m5_micro_resource_retirement"]=object_shard_m5_->micro_resource_retirement.duplicate(true);
    return result;
}

Dictionary CyberNativeCellWorld::mechanical_interval_begin(const Dictionary& request) {
    if (object_shard_m5_ && object_shard_m5_->pending())
        return mechanical_result(false, "m5_transfer_pending");
    using namespace mechanical_interval_detail;
    if (!mechanical_owner()) return mechanical_result(false, "native_owner_thread");
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress())
        return mechanical_result(false, "native_world_unavailable");
    if (mechanical_.phase != MechanicalPhase::Idle && mechanical_.phase != MechanicalPhase::Complete &&
        mechanical_.phase != MechanicalPhase::Cancelled && mechanical_.phase != MechanicalPhase::Retired)
        return mechanical_result(false, "native_interval_active");
    if (!exact_keys(request, {"generation", "physics_step", "interval_id", "interval_delta", "segment_count"}))
        return mechanical_result(false, "native_interval_schema");
    std::uint64_t generation{}, step{}, interval{}, count{};
    if (!integer(request, "generation", generation, true) || !integer(request, "physics_step", step) ||
        !integer(request, "interval_id", interval, true) || !integer(request, "segment_count", count, true) ||
        count > 16 || step > maximum_identity - count ||
        (request["interval_delta"].get_type() != Variant::FLOAT && request["interval_delta"].get_type() != Variant::INT))
        return mechanical_result(false, "native_interval_identity");
    if (!mechanical_.bound || generation != mechanical_.generation ||
        liquid_policy_session_generation_ != mechanical_.native_generation)
        return mechanical_result(false, "native_owner_binding");
    const double delta = request["interval_delta"];
    if (!std::isfinite(delta) || std::abs(delta - semantic_delta) > 1e-12)
        return mechanical_result(false, "native_interval_duration");
    const bool same_world = liquid_policy_session_generation_ == mechanical_.native_generation;
    const bool same_owner = generation == mechanical_.generation && same_world;
    if ((same_world && generation < mechanical_.generation) ||
        interval != (same_owner ? mechanical_.interval_id + 1U : 1U) ||
        mechanical_.lease_sequence == maximum_identity)
        return mechanical_result(false, "native_interval_sequence");
    const auto proof = mechanical_readback();
    if (!proof.get("world_healthy", false) || proof.get("geometry_pending", false) || proof.get("promotion_pending", false))
        return mechanical_result(false, "native_roster_pending");
    const auto sequence = mechanical_.lease_sequence + 1U;
    mechanical_ = {};
    mechanical_.bound = true;
    mechanical_.owner = std::this_thread::get_id();
    mechanical_.phase = MechanicalPhase::Ready;
    mechanical_.lease_sequence = mechanical_.native_lease = sequence;
    mechanical_.interval_id = interval;
    mechanical_.generation = generation;
    mechanical_.native_generation = liquid_policy_session_generation_;
    mechanical_.native_tick = world_->completed_tick_index();
    mechanical_.shard_session = static_cast<std::int64_t>(proof["shard_session"]);
    mechanical_.world_incarnation = static_cast<std::int64_t>(proof["world_incarnation"]);
    mechanical_.initial_physics_step = mechanical_.physics_step = step;
    mechanical_.segment_count = static_cast<std::uint32_t>(count);
    mechanical_.interval_delta = delta;
    if (!mechanical_capture_material_frontier()) return mechanical_hold("native_material_frontier_capacity");
    return mechanical_result(true, "native_interval_admitted");
}

// Same immutable evidence as mechanical_readback().cohort, compared in
// native value form. Re-read on both sides of the real solver invocation.
bool CyberNativeCellWorld::segment_frontier(SegmentFrontier& out) const {
    if (!shard_owner() || shard_quarantined_ || !world_ || world_->has_failed()) return false;
    const auto& owner = *shard_lab_->coordinator_;
    const auto proof = owner.m4_owner_readback();
    if (!proof.world_available || proof.truncated || proof.quarantined || proof.promotion_pending) return false;
    out = {};
    out.revision = owner.world_material_revision();
    for (std::size_t i = 0; i < proof.copied_count; ++i) {
        const auto& body = proof.bodies[i];
        if (body.geometry_pending) return false;
        if (!body.has_body) continue;
        auto& pose = out.poses[out.count++];
        pose = body.pose;
        pose.shard = body.shard;
        pose.body_generation = body.body_generation;
    }
    return true;
}

Dictionary CyberNativeCellWorld::mechanical_segment_prepare(const Dictionary& request, int mode) {
    using namespace mechanical_interval_detail;
    if (!exact_keys(request, {"native_lease", "interval_id", "generation", "physics_step", "segment_index"}) ||
        !mechanical_base_matches(request)) return mechanical_result(false, "native_segment_identity");
    if (mechanical_.phase != MechanicalPhase::Ready) return mechanical_result(false, "native_segment_not_ready");
    if (!mechanical_world_matches()) return mechanical_hold("native_world_changed");
    std::uint64_t step{}, segment{};
    if (!integer(request, "physics_step", step, true) || !integer(request, "segment_index", segment) ||
        step != mechanical_.physics_step + 1U || segment != mechanical_.completed_segments ||
        segment >= mechanical_.segment_count) return mechanical_result(false, "native_segment_order");
    if (mode < 0 || mode > 2) return mechanical_result(false, "native_segment_mode");
    mechanical_.parallel_segment = false;
#ifdef WINDOWS_ENABLED
    // Reuse the slot created by a successful asynchronous World submission.
    mechanical_.parallel_segment = mode != 0 && structures_worker_ && !structures_in_flight_ &&
        shard_owner() && !(object_shard_m5_ && (object_shard_m5_->debris || object_shard_m5_->pending())) &&
        sleep_load_mode_ == SleepLoadMode::Off && !sleep_load_applied_count_ &&
        !shard_lab_->coordinator_->microfragment_active();
#endif
    if (!structures_in_flight_ && shard_owner() && !(object_shard_m5_ && (object_shard_m5_->debris || object_shard_m5_->pending())) &&
        sleep_load_mode_ == SleepLoadMode::Off && !sleep_load_applied_count_ && !shard_lab_->coordinator_->microfragment_active()) mechanical_.parallel_segment = true;
    mechanical_.dispatch_motion = mechanical_.parallel_segment && mode == 2 && structures_worker_;
    if (mechanical_.parallel_segment) {
        if (!segment_frontier(mechanical_.frontier)) return mechanical_result(false, "native_roster_pending");
        mechanical_.prepared_material_revision = mechanical_.frontier.revision;
    } else {
        const auto proof = mechanical_readback();
        if (!proof.get("world_healthy", false) || proof.get("geometry_pending", false) || proof.get("promotion_pending", false))
            return mechanical_result(false, "native_roster_pending");
        mechanical_.prepared_material_revision = static_cast<std::int64_t>(proof["material_revision"]);
        // mechanical_readback constructed this detached cohort for this private
        // call. Retain it until commit; no public response exposes this Array.
        mechanical_.prepared_cohort = Array(proof["cohort"]);
    }
    mechanical_.material_effects_committed = mechanical_.material_effects_committed || mechanical_material_changed();
    mechanical_.prepared_revision = revision_;
    mechanical_.prepared_delta = segment + 1U == mechanical_.segment_count
        ? mechanical_.interval_delta - mechanical_.consumed_delta
        : mechanical_.interval_delta / static_cast<double>(mechanical_.segment_count);
    // Opt-in contact arrest: the exact pre-step compact frontier (no effect on
    // state; the full-body frontier is recorded by the Main owner itself).
    if (shard_owner() && object_shard_m5_ && shard_lab_->coordinator_->contact_arrest_enabled())
        for (std::size_t slot=0;slot<object_shard_m5_->micro_resources.size();++slot)
            object_shard_m5_seed_compact_frontier(slot,true);
    mechanical_.phase = MechanicalPhase::Prepared;
    return mechanical_result(true, "native_segment_prepared", !mechanical_.parallel_segment);
}

Dictionary CyberNativeCellWorld::mechanical_segment_commit(const Dictionary& identity,
        const Array& poses, const Dictionary& sample) try {
    using namespace mechanical_interval_detail;
    if (!mechanical_owner() || mechanical_.phase != MechanicalPhase::Prepared ||
        !same_dictionary(identity, mechanical_identity(true)))
        return mechanical_result(false, "native_segment_identity");
    // The real mechanical owner invokes this only after its solver invocation.
    // Even a refused native application cannot undo that physical time.
    mechanical_.consumed_delta += mechanical_.prepared_delta;
    ++mechanical_.physics_step;
    if (!mechanical_world_matches()) return mechanical_hold("native_world_changed_after_mechanics");
    bool has_proxies = false;
    if (mechanical_.parallel_segment) {
        SegmentFrontier current;
        if (revision_ != mechanical_.prepared_revision || !segment_frontier(current) ||
            current != mechanical_.frontier)
            return mechanical_hold("native_prepared_frontier_changed");
        for (std::size_t id = 1; id <= current_body_high_water_; ++id)
            has_proxies |= current_bodies_[id].valid;
    } else {
        const auto before = mechanical_readback();
        if (revision_ != mechanical_.prepared_revision ||
            static_cast<std::uint64_t>(static_cast<std::int64_t>(before["material_revision"])) != mechanical_.prepared_material_revision ||
            Array(before["cohort"]) != mechanical_.prepared_cohort)
            return mechanical_hold("native_prepared_frontier_changed");
        has_proxies = static_cast<std::int64_t>(before["immutable_proxies"]) != 0;
    }
    if (poses.size() > static_cast<std::int64_t>(cybersand::object_shard::OwnerReadback::kBodySlots))
        return mechanical_hold("native_pose_capacity");
    Dictionary native_result;
    mechanical_.internal_operation = true;
    if (!sample.is_empty()) {
        std::uint64_t session{}, epoch{};
        if (!exact_keys(sample, {"states", "geometry", "bodies", "session", "epoch"}) ||
            sample["states"].get_type() != Variant::PACKED_FLOAT64_ARRAY ||
            sample["geometry"].get_type() != Variant::PACKED_FLOAT64_ARRAY ||
            sample["bodies"].get_type() != Variant::ARRAY ||
            !integer(sample, "session", session, true) || !integer(sample, "epoch", epoch, true)) {
            mechanical_.internal_operation = false;
            return mechanical_hold("native_workbench_sample_schema");
        }
        const bool installed = prepare_workbench_coupling(sample["states"], sample["geometry"], sample["bodies"],
            static_cast<std::int64_t>(session), static_cast<std::int64_t>(epoch), false);
        if (!installed) {
            mechanical_.internal_operation = false;
            return mechanical_hold("native_workbench_sample_refused");
        }
        mechanical_.occupancy_committed = true;
        ++mechanical_.committed_native_operations;
    } else if (has_proxies) {
        mechanical_.internal_operation = false;
        return mechanical_hold("native_workbench_sample_required");
    }
    if (shard_owner()) {
        if (!object_shard_m5_publish_motion_claims()) {
            mechanical_.internal_operation = false;
            return mechanical_hold("native_motion_claim_frontier");
        }
#ifdef WINDOWS_ENABLED
        if (mechanical_.dispatch_motion) {
            const auto revision = shard_lab_->coordinator_->world_material_revision();
            native_result = shard_lab_->advance_native(poses, false, String(), Array(), {}, structures_worker_.get());
            if (shard_lab_->coordinator_->world_material_revision() != revision) ++revision_;
        } else
#endif
        {
            // Only this route hands the accepted poses back to the solver.
            auto& owner=*shard_lab_->coordinator_;
            owner.set_displacement_block(true);
            native_result = owner.microfragment_active()
                ? object_shard_m5_accept_motion(poses) : object_shard_accept_motion(poses);
            owner.set_displacement_block(false);
        }
        mechanical_.internal_operation = false;
        const auto material_after = shard_lab_->coordinator_->world_material_revision();
        mechanical_.material_effects_committed = mechanical_.material_effects_committed ||
            material_after != mechanical_.prepared_material_revision;
        if (!native_result.get("ok", false) || !native_result.get("applied", false) ||
            !native_result.get("pose_echo_complete", false) ||
            static_cast<std::int64_t>(native_result.get("semantic_tick", -1)) != static_cast<std::int64_t>(mechanical_.native_tick)) {
            auto failed = mechanical_hold("native_material_motion_refused");
            failed["native_result"] = native_result.duplicate(true);
            return failed;
        }
        mechanical_.occupancy_committed = true;
        ++mechanical_.committed_native_operations;
        auto& coordinator=*shard_lab_->coordinator_;
        if(coordinator.protected_motion_response_pending()) {
            // An arrest-only response relocates no debris; the lane is unchanged.
            // A displacement block needs no debris lane at all.
            if(!coordinator.protected_motion_relocations().empty() && (!object_shard_m5_ || !object_shard_m5_->debris ||
                 !object_shard_m5_->debris->accept_owner_relocations(coordinator.protected_motion_relocations())))
                return mechanical_hold("native_contact_claim_commit_refused");
            Array responses,relocations;bool any_rewind=false;
            for(const auto& response:coordinator.protected_motion_responses()) {
                Dictionary row;const auto& pose=response.after;
                row["representation"]=response.compact_slot==UINT32_MAX?"full":"compact";
                if(response.compact_slot!=UINT32_MAX) {
                    row["slot"]=static_cast<int64_t>(response.compact_slot);
                    row["compact_before"]=m5_bridge::micro_observation(response.compact_before);
                    row["compact_after"]=m5_bridge::micro_observation(response.compact_after);
                }
                row["pose_rewind"]=response.pose_rewind;
                if(response.slide)row["slide"]=true;
                for(const auto& arrest:coordinator.contact_arrests())
                    if(arrest.confined && response.compact_slot==UINT32_MAX && arrest.shard==response.before.shard)row["confined"]=true;
                {
                    static constexpr const char* rest_names[]{"","arm","seal","release","wake"};
                    row["rest"]=rest_names[static_cast<int>(response.rest)];
                }
                if(response.pose_rewind) {
                    any_rewind=true;
                    row["arrest_impulse"]=response.arrest_impulse;
                    row["arrest_energy_before"]=response.arrest_energy_before;
                    row["arrest_energy_after"]=response.arrest_energy_after;
                    row["arrest_source_x"]=response.arrest_source_x;row["arrest_source_y"]=response.arrest_source_y;
                    if(response.compact_slot!=UINT32_MAX) {
                        const auto& resource=object_shard_m5_->micro_resources[response.compact_slot];
                        if(resource.previous_pose_serial==0 ||
                            resource.previous_pose_serial!=response.compact_origin.pose_serial)
                            return mechanical_hold("native_contact_arrest_frontier");
                        row["compact_submitted"]=m5_bridge::micro_observation(response.compact_submitted);
                        row["rewind_transform"]=resource.previous_transform;
                    } else {
                        row["submitted_x"]=response.submitted.x;row["submitted_y"]=response.submitted.y;
                        row["submitted_rotation"]=response.submitted.rotation;
                        row["submitted_vx"]=response.submitted.vx;row["submitted_vy"]=response.submitted.vy;
                        row["submitted_angular_velocity"]=response.submitted.angular_velocity;
                    }
                }
                row["session"]=static_cast<std::int64_t>(pose.shard.session);
                row["id"]=static_cast<std::int64_t>(pose.shard.id);
                row["generation"]=static_cast<std::int64_t>(pose.shard.generation);
                row["body_generation"]=static_cast<std::int64_t>(pose.body_generation);
                row["geometry_revision"]=static_cast<std::int64_t>(pose.geometry_revision);
                row["pose_serial"]=static_cast<std::int64_t>(pose.pose_serial);
                row["x"]=pose.x;row["y"]=pose.y;row["rotation"]=pose.rotation;
                row["before_vx"]=response.before.vx;row["before_vy"]=response.before.vy;
                row["before_angular_velocity"]=response.before.angular_velocity;
                row["vx"]=pose.vx;row["vy"]=pose.vy;row["angular_velocity"]=pose.angular_velocity;
                row["sleeping"]=pose.sleeping;row["mass"]=response.mass;row["inertia"]=response.inertia;
                row["native_impulse_x"]=response.impulse_x;row["native_impulse_y"]=response.impulse_y;
                row["native_angular_impulse"]=response.angular_impulse;
                row["energy_before"]=response.energy_before;row["energy_after"]=response.energy_after;
                row["velocity_quantization_error"]=response.quantization_error;
                row["velocity_quantization_candidates"]=static_cast<int64_t>(response.quantization_candidates);
                row["velocity_quantization_fallbacks"]=static_cast<int64_t>(response.quantization_fallbacks);
                row["velocity_quantization_policy"]="nearest-then-four-admissible-cell-corners-v1";
                row["backend_rounding_energy_bound"]=response.backend_rounding_energy_bound;
                row["numerical_energy_bound"]=response.numerical_energy_bound;
                row["lattice_projection_angular_change"]=response.projection_angular_change;
                row["contact_solver"]="bounded-unilateral-body-cardinal-chain-v1";
                row["contact_claim_order"]="ascending-authenticated-sweep-fraction-v1";
                row["active_contact_constraints"]=static_cast<int64_t>(response.solver_constraints);
                row["contact_solver_additions"]=static_cast<int64_t>(response.solver_additions);
                row["contact_constraint_residual"]=response.solver_residual;
                row["contact_constraint_roundoff_bound"]=response.solver_residual_bound;
                responses.push_back(row);
            }
            for(const auto& move:coordinator.protected_motion_relocations()) {
                Dictionary row;row["claim_serial"]=static_cast<std::int64_t>(move.claim.serial);
                row["owner_representation"]=move.owner_compact_slot==UINT32_MAX?"full":"compact";
                row["owner_compact_slot"]=static_cast<int64_t>(move.owner_compact_slot);
                row["material"]=static_cast<int>(move.claim.payload.material);
                row["from_x"]=move.claim.x;row["from_y"]=move.claim.y;row["to_x"]=move.to_x;row["to_y"]=move.to_y;
                row["normal_x"]=move.normal_x;row["normal_y"]=move.normal_y;
                row["contact_fraction_lower"]=move.contact_fraction_lower;row["contact_fraction"]=move.contact_fraction;
                row["impulse_x"]=move.impulse_x;row["impulse_y"]=move.impulse_y;
                row["destination_witness_revision"]=static_cast<std::int64_t>(move.destination_witness.revision);
                relocations.push_back(row);
            }
            mechanical_.phase=MechanicalPhase::Constraint;
            auto pending=mechanical_result(false,"native_motion_response_required");
            pending["recoverable"]=true;pending["identity"]=mechanical_identity(false);
            pending["native_result"]=native_result;pending["contact_responses"]=responses;
            pending["claim_relocations"]=relocations;
            pending["contact_law"]="finite-mass-inelastic-native-lattice-v1";
            pending["pose_rewind"]=any_rewind;pending["additional_mechanical_time"]=0.0;
            pending["contact_arrests"]=static_cast<int64_t>(coordinator.contact_arrests().size());
            return pending;
        }
        if(!object_shard_m5_publish_motion_claims()) return mechanical_hold("native_completed_claim_frontier");
    } else {
        mechanical_.internal_operation = false;
        if (!poses.is_empty()) return mechanical_hold("native_coherent_roster_unattached");
        // An empty native population still commits its actual empty occupancy
        // boundary. No synthetic body or material acknowledgement is inserted.
        if (sample.is_empty()) {
            world_->clear_transient_obstacles();
            mechanical_.occupancy_committed = true;
            ++mechanical_.committed_native_operations;
        }
        native_result["ok"] = true;
        native_result["applied"] = true;
        native_result["semantic_tick"] = get_tick_index();
        native_result["operation"] = sample.is_empty() ? "empty_native_occupancy" : "workbench_occupancy";
    }
    ++mechanical_.completed_segments;
    mechanical_.phase = mechanical_.completed_segments == mechanical_.segment_count
        ? MechanicalPhase::AwaitingNativeTick : MechanicalPhase::Ready;
    auto result = mechanical_result(true, "native_segment_committed", !mechanical_.parallel_segment);
#ifdef WINDOWS_ENABLED
    if (mechanical_.dispatch_motion) {
        result["motion_worker_us"] = structures_worker_->service_us;
        result["motion_overlap_us"] = structures_worker_->overlap_us;
        result["motion_join_us"] = structures_worker_->wait_us;
    }
#endif
    result["identity"] = identity.duplicate(true);
    // The completed native receipt is a fresh value, with no stored authority
    // behind its arrays. Transfer it into this fresh response without copying
    // the complete pose echo a second time. Caller identity remains detached.
    result["native_result"] = native_result;
    return result;
} catch (const std::exception& error) {
    mechanical_.internal_operation = false;
    record_native_failure("native mechanical segment commit", error.what());
    return mechanical_hold("native_segment_exception");
} catch (...) {
    mechanical_.internal_operation = false;
    record_native_failure("native mechanical segment commit", "unknown native exception");
    return mechanical_hold("native_segment_exception");
}

Dictionary CyberNativeCellWorld::mechanical_segment_constrain(
        const Dictionary& identity, const Array& poses, const Array& compact) try {
    using namespace mechanical_interval_detail;
    if (!mechanical_owner() || mechanical_.phase!=MechanicalPhase::Constraint ||
        !same_dictionary(identity,mechanical_identity(false)))
        return mechanical_result(false,"native_constraint_identity");
    if (!mechanical_world_matches() ||
        poses.size()>static_cast<std::int64_t>(cybersand::object_shard::OwnerReadback::kBodySlots))
        return mechanical_hold("native_constraint_frontier");
    const bool lane=object_shard_m5_ && object_shard_m5_->debris;
    if(!shard_owner() || !shard_lab_->coordinator_->protected_motion_response_pending() ||
        (!lane && !shard_lab_->coordinator_->protected_motion_relocations().empty()) ||
        (lane && object_shard_m5_->debris->copy_motion_claims(object_shard_m5_->debris_claim_scratch)==std::numeric_limits<std::size_t>::max()))
        return mechanical_hold("native_response_current_claims_required");
    std::array<cybersand::object_shard::PoseSample,cybersand::object_shard::OwnerReadback::kBodySlots> copied{};
    for(std::int64_t index=0;index<poses.size();++index) {
        if(poses[index].get_type()!=Variant::DICTIONARY) return mechanical_hold("native_response_pose_schema");
        const Dictionary row=poses[index];auto& pose=copied[static_cast<std::size_t>(index)];
        if(!exact_keys(row,{"session","id","generation","body_generation","geometry_revision","pose_serial",
            "x","y","rotation","vx","vy","angular_velocity","sleeping"}) ||
            !integer(row,"session",pose.shard.session,true) || !integer(row,"id",pose.shard.id,true) ||
            !integer(row,"generation",pose.shard.generation,true) ||
            !integer(row,"body_generation",pose.body_generation,true) ||
            !integer(row,"geometry_revision",pose.geometry_revision,true) || !integer(row,"pose_serial",pose.pose_serial,true))
            return mechanical_hold("native_response_pose_identity");
        for(const auto* name:{"x","y","rotation","vx","vy","angular_velocity"})
            if(row[name].get_type()!=Variant::FLOAT && row[name].get_type()!=Variant::INT)
                return mechanical_hold("native_response_pose_scalar");
        if(row["sleeping"].get_type()!=Variant::BOOL) return mechanical_hold("native_response_pose_sleep");
        pose.x=row["x"];pose.y=row["y"];pose.rotation=row["rotation"];pose.vx=row["vx"];pose.vy=row["vy"];
        pose.angular_velocity=row["angular_velocity"];pose.sleeping=row["sleeping"];
    }
    std::array<cybersand::object_shard::MicrofragmentObservation,cybersand::object_shard::kMicrofragmentSlots> compact_copied{};
    std::size_t compact_count=0;
    if(!object_shard_m5_contact_readback(compact,compact_copied,compact_count))
        return mechanical_hold("native_compact_response_readback_refused");
    const auto accepted=shard_lab_->coordinator_->acknowledge_protected_motion_response(
        std::span(copied.data(),static_cast<std::size_t>(poses.size())),std::span(compact_copied.data(),compact_count));
    if(accepted.outcome!=cybersand::object_shard::Outcome::Accepted)
        return mechanical_hold("native_response_readback_refused");
    if(!object_shard_m5_publish_motion_claims()) return mechanical_hold("native_response_claim_frontier");
    const auto proof=mechanical_readback();
    if(!proof.get("world_healthy",false) || proof.get("geometry_pending",true))
        return mechanical_hold("native_response_owner_readback");
    Array echoes;const Array cohort=proof["cohort"];
    for(std::int64_t index=0;index<cohort.size();++index) {
        Dictionary echo=Dictionary(cohort[index]).duplicate(true);
        echo["has_body"]=true;echo["position_x"]=echo["x"];echo["position_y"]=echo["y"];
        echo.erase("x");echo.erase("y");echoes.push_back(echo);
    }
    Dictionary native_result;native_result["ok"]=true;native_result["applied"]=true;
    native_result["semantic_tick"]=get_tick_index();native_result["pose_echo_contract"]="bounded-owner-readback-v1";
    native_result["pose_echo_complete"]=echoes.size()==poses.size();native_result["applied_pose_echoes"]=echoes;
    native_result["contact_law"]="finite-mass-inelastic-native-lattice-v1";
    native_result["pose_rewind"]=false;native_result["additional_mechanical_time"]=0.0;
    if(compact_count) {
        native_result["microfragment_observation_cohort"]=compact.duplicate(true);
        native_result["microfragment_observation"]=Dictionary(compact[0]).duplicate(true);
    }
    mechanical_.occupancy_committed=true;
    ++mechanical_.committed_native_operations;
    ++mechanical_.completed_segments;
    mechanical_.phase=mechanical_.completed_segments==mechanical_.segment_count
        ? MechanicalPhase::AwaitingNativeTick : MechanicalPhase::Ready;
    auto result=mechanical_result(true,"native_segment_response_committed");
    result["identity"]=identity.duplicate(true);
    result["native_result"]=native_result;
    result["velocity_response_applied"]=true;
    return result;
} catch (const std::exception& error) {
    mechanical_.internal_operation=false;
    record_native_failure("native mechanical contact continuation",error.what());
    return mechanical_hold("native_constraint_exception");
} catch (...) {
    mechanical_.internal_operation=false;
    record_native_failure("native mechanical contact continuation","unknown native exception");
    return mechanical_hold("native_constraint_exception");
}

bool CyberNativeCellWorld::mechanical_interval_due(const Dictionary& request) const {
    return mechanical_interval_detail::exact_keys(request, {"native_lease", "interval_id", "generation"}) &&
        mechanical_base_matches(request) && mechanical_.phase == MechanicalPhase::AwaitingNativeTick &&
        mechanical_.completed_segments == mechanical_.segment_count &&
        std::abs(mechanical_.consumed_delta - mechanical_.interval_delta) <= 1e-12;
}

bool CyberNativeCellWorld::mechanical_async_submit(const Dictionary& request) {
#ifdef WINDOWS_ENABLED
    // The M5 debris and sleep lanes have additional ordered owner callbacks.
    // Leave them entirely on the existing path.
    if (!mechanical_interval_due(request) || structures_in_flight_ || !mechanical_world_matches() ||
        !shard_owner() || (object_shard_m5_ && (object_shard_m5_->debris || object_shard_m5_->pending())) ||
        sleep_load_mode_ != SleepLoadMode::Off || sleep_load_applied_count_ ||
        shard_lab_->coordinator_->microfragment_active()) return false;
    if (!structures_worker_) {
        try { structures_worker_ = std::make_unique<StructuresWorker>(); }
        catch (...) { return false; } // Still before admission, safe to use synchronous service.
    }
    auto& job = *structures_worker_;
    std::lock_guard lock(job.mutex);
    mechanical_cargo_import_allowed_ = false;
    job.start = std::chrono::steady_clock::now();
    job.before = shard_lab_->coordinator_->world_material_revision();
    job.failure = nullptr;
    job.elapsed = 0;
    mechanical_.committing_tick = true;
    try {
        if (shard_lab_->coordinator_->begin_owner_world_tick().outcome != cybersand::object_shard::Outcome::Accepted)
            job.failure = "owner tick admission refused";
        else
        {
            pixelboat_flooding_before_tick();
            wave_law_before_tick();
        }
    } catch (...) { job.failure = "owner tick preparation failed"; }
    mechanical_.committing_tick = false;
    auto& hulls = job.hulls;
    hulls.owners_end = hulls.count = hulls.usec = 0;
    if (!job.failure && mechanical_.parallel_segment && workbench_ && workbench_->valid &&
        (!mechanical_terrain_ || workbench_->tracked_terrain)) {
        const auto& sample = workbench_->sample;
        if (sample.owner_high_water < hulls.owners.size() && sample.proxy_high_water < hulls.proxies.size() &&
            current_body_high_water_ == sample.proxy_high_water) {
            hulls.width = extent_.x;
            hulls.height = extent_.y;
            hulls.owners_end = sample.owner_high_water + 1;
            hulls.proxies_end = sample.proxy_high_water + 1;
            std::copy_n(sample.owners.begin(), hulls.owners_end, hulls.owners.begin());
            std::copy_n(current_bodies_.begin(), hulls.proxies_end, hulls.proxies.begin());
            std::copy_n(sample.owner_of.begin(), hulls.proxies_end, hulls.owner_of.begin());
        }
    }
    world_.swap(job.world);
    shard_lab_->coordinator_.swap(job.coordinator);
    structures_in_flight_ = true;
    // A refused admission must be collected as a failed interval, never replayed.
    if (job.trace) job.submitted = std::chrono::steady_clock::now();
    job.state = job.failure ? StructuresWorker::State::Complete : StructuresWorker::State::Submitted;
    job.signal.notify_one();
    return true;
#else
    return false;
#endif
}

Dictionary CyberNativeCellWorld::mechanical_interval_complete(const Dictionary& request) {
    using namespace mechanical_interval_detail;
    if (!exact_keys(request, {"native_lease", "interval_id", "generation"}) || !mechanical_base_matches(request))
        return mechanical_result(false, "native_completion_identity");
    if (mechanical_.phase != MechanicalPhase::AwaitingNativeTick ||
        mechanical_.completed_segments != mechanical_.segment_count ||
        std::abs(mechanical_.consumed_delta - mechanical_.interval_delta) > 1e-12)
        return mechanical_result(false, "native_completion_not_due");
    if (!structures_in_flight_ && !mechanical_world_matches()) return mechanical_hold("native_world_changed_before_tick");
    mechanical_.committing_tick = true;
    const bool collected = structures_in_flight_;
    const bool advanced = collected ? collect_structures() : simulation_tick();
    mechanical_.committing_tick = false;
    if (!advanced || get_tick_index() != static_cast<std::int64_t>(mechanical_.native_tick + 1U))
        return mechanical_hold("native_semantic_completion_failed");
    ++mechanical_.committed_native_operations;
    mechanical_.material_effects_committed = mechanical_.material_effects_committed ||
        revision_ != mechanical_.prepared_revision;
    mechanical_.phase = MechanicalPhase::Complete;
    auto completed = mechanical_result(true, "native_interval_completed");
#ifdef WINDOWS_ENABLED
    if (collected && structures_worker_->trace) {
        // Clock differences cross the adapter, never platform-specific epochs.
        const auto& job = *structures_worker_;
        const auto us = [](auto delta) { return std::chrono::duration_cast<std::chrono::microseconds>(delta).count(); };
        Dictionary costs;
        costs["admit_usec"] = us(job.submitted - job.start);
        costs["queue_usec"] = us(job.taken - job.submitted);
        costs["tick_usec"] = us(job.ticked - job.taken);
        costs["post_tick_usec"] = us(job.ready - job.ticked);
        costs["join_usec"] = us(job.joined - job.collecting);
        costs["ready_idle_usec"] = us(job.joined - job.ready);
        completed["worker_costs"] = costs;
    }
    // Consume the private numeric packet only in this call, before the
    // owner can edit, replace or request a subsequent step.
    if (collected && structures_worker_->hulls.count > 0) {
        const auto& hulls = structures_worker_->hulls;
        completed["hull_response"] = coupling_results(&hulls);
        completed["hull_count"] = hulls.count;
        completed["hull_usec"] = hulls.usec;
    }
#endif
    return completed;
}

Dictionary CyberNativeCellWorld::mechanical_interval_cancel(const Dictionary& request) {
    using namespace mechanical_interval_detail;
    if (!exact_keys(request, {"native_lease", "interval_id", "generation"}) || !mechanical_base_matches(request))
        return mechanical_result(false, "native_cancellation_identity");
    if (mechanical_.phase != MechanicalPhase::Ready && mechanical_.phase != MechanicalPhase::Prepared)
        return mechanical_result(false, "native_cancellation_not_due");
    if (!mechanical_world_matches()) return mechanical_hold("native_world_changed_before_cancellation");
    mechanical_.material_effects_committed = mechanical_.material_effects_committed || mechanical_material_changed();
    if (mechanical_.consumed_delta > 0.0 || mechanical_.material_effects_committed || mechanical_.occupancy_committed) {
        mechanical_.phase = MechanicalPhase::Partial;
        mechanical_.fault = "partial_interval_requires_world_replacement";
        auto result = mechanical_result(true, "native_unconsumed_remainder_cancelled");
        result["partial"] = true;
        result["rollback_performed"] = false;
        return result;
    }
    mechanical_.phase = MechanicalPhase::Cancelled;
    auto result = mechanical_result(true, "native_interval_cancelled_unconsumed");
    result["partial"] = false;
    result["rollback_performed"] = false;
    return result;
}
