// Included inside the split action after exact identity and unchanged cohort
// readback. No simulation time can pass between these explicit frontiers.
if(operation=="micro_split_freeze") {
    if(r.phase!=SP::Reserved)return refuse("micro_split_freeze_order");
    Dictionary actual;if(!source_readback(false,actual))return refuse("micro_split_pre_freeze_source_readback");
    for(std::size_t child=0;child<2;++child) {
        os::MicrofragmentInstallation observed;Dictionary evidence;
        if(!child_readback(child,false,observed,evidence))return refuse("micro_split_pre_freeze_child_readback");
    }
    server->body_set_mode(source_resource.resource,PhysicsServer2D::BODY_MODE_STATIC);
    server->body_set_collision_layer(source_resource.resource,0);server->body_set_collision_mask(source_resource.resource,0);
    server->body_set_space(source_resource.resource,RID());
    if(!source_readback(true,r.source_frozen)) {
        r.phase=SP::Quarantined;return finished(false,"micro_split_actual_freeze_quarantined");
    }
    const auto frozen=c.freeze_microfragment_split(r.transaction);
    if(frozen!=os::Outcome::Accepted){r.phase=SP::Quarantined;return finished(false,"micro_split_frozen_custody_quarantined");}
    r.phase=SP::Frozen;return finished(true,"");
}
if(operation=="micro_split_installed") {
    if(r.phase!=SP::Frozen)return refuse("micro_split_installation_order");
    Dictionary original;if(!source_readback(true,original))return refuse("micro_split_frozen_source_changed");
    Array installed;
    for(std::size_t child=0;child<2;++child) {
        os::MicrofragmentInstallation observed;Dictionary evidence;
        if(!child_readback(child,true,observed,evidence))return refuse("micro_split_installed_child_actual_readback");
        installed.push_back(evidence);
    }
    r.installed_children=installed;r.phase=SP::Installed;return finished(true,"");
}
if(operation=="micro_split_credit") {
    if(r.phase==SP::Credited||r.phase==SP::ResourceRetired||r.phase==SP::Complete)return finished(true,"");
    if(r.phase!=SP::Installed)return refuse("micro_split_credit_order");
    Dictionary original;if(!source_readback(true,original))return refuse("micro_split_credit_frozen_source_readback");
    std::array<os::MicrofragmentInstallation,2> installed;Array physical;
    for(std::size_t child=0;child<2;++child) {
        Dictionary evidence;
        if(!child_readback(child,true,installed[child],evidence))return refuse("micro_split_credit_actual_child_readback");
        physical.push_back(evidence);
    }
    if(s.debris&&!s.debris->before_managed_edit())return refuse("micro_split_credit_native_motion_boundary");
    const auto credited=c.commit_microfragment_split(r.transaction,installed);
    if(credited!=os::Outcome::Accepted) {
        if(credited==os::Outcome::Quarantined)r.phase=SP::Quarantined;
        return finished(false,os::outcome_name(credited));
    }
    // Save actual resource installation immediately after the atomic custody
    // change, before any diagnostic allocation or external helper cleanup.
    r.phase=SP::Credited;++revision_;
    for(std::size_t child=0;child<2;++child) {
        s.micro_resources[r.children[child].reservation.micro_slot].installation=physical[child];
        object_shard_m5_seed_compact_frontier(r.children[child].reservation.micro_slot);
    }
    r.installed_children=physical;
    if(s.debris&&!s.debris->reconcile_owner_mutations()) {
        r.phase=SP::Quarantined;return finished(false,"micro_split_credited_motion_reconciliation_quarantined");
    }
    return finished(true,"");
}
if(operation=="micro_split_retire") {
    if(r.phase==SP::ResourceRetired||r.phase==SP::Complete)return finished(true,"");
    if(r.phase!=SP::Credited)return refuse("micro_split_source_retirement_order");
    Dictionary original;if(!source_readback(true,original))return refuse("micro_split_final_source_readback");
    for(std::size_t child=0;child<2;++child) {
        os::MicrofragmentInstallation observed;Dictionary evidence;
        if(!child_readback(child,true,observed,evidence))return refuse("micro_split_retirement_child_readback");
    }
    Dictionary receipt;receipt["slot"]=int(r.source_slot);receipt["split_transaction"]=number(r.transaction);
    receipt["transaction"]=number(r.source.transaction);receipt["destination_generation"]=number(r.source.resource.destination_generation);
    receipt["resource_id"]=number(source_resource.resource.get_id());receipt["owner_generation"]=number(generation);
    receipt["space_id"]=number(s.space.get_id());receipt["completed_tick"]=number(world_->completed_tick_index());
    receipt["shape_count"]=server->body_get_shape_count(source_resource.resource);
    receipt["native_material_partition_committed"]=true;receipt["slot_released"]=false;
    receipt["derived_shape_references_released"]=false;receipt["natural_material_retirement"]=false;
    receipt["scope"]="exact_compact_to_compact_severance";
    receipt["body_freed"]=false;source_resource.retirement=receipt;r.source_retirement=receipt;
    server->free_rid(source_resource.resource);source_resource.resource=RID();receipt["body_freed"]=true;
    object_shard_m5_seed_compact_frontier(r.source_slot);
    r.phase=SP::ResourceRetired;
    return finished(true,"");
}
if(operation=="micro_split_complete") {
    if(r.phase==SP::Complete)return finished(true,"");
    if(r.phase!=SP::ResourceRetired||source_resource.resource.is_valid()||
        !bool(r.source_retirement.get("body_freed",false)))return refuse("micro_split_helper_release_order");
    // Read the exact bound helper's live storage, not a caller's boolean. The
    // source transaction must be absent and every surviving shape reference
    // must equal the actual selected-server shape occurrence population.
    const Variant raw_slots=helper->get("_slots"),raw_shapes=helper->get("_shapes");
    if(raw_slots.get_type()!=Variant::DICTIONARY||raw_shapes.get_type()!=Variant::DICTIONARY)
        return refuse("micro_split_actual_helper_storage_required");
    const Dictionary helper_slots=raw_slots,helper_shapes=raw_shapes;
    if(helper_slots.has(static_cast<std::int64_t>(r.source.transaction))||
        helper_slots.size()!=static_cast<std::int64_t>(c.registry().microfragment_count()))
        return refuse("micro_split_source_helper_references_retained");
    std::vector<std::pair<std::uint64_t,std::size_t>> references;
    for(const auto& micro:c.registry().microfragments())if(micro.active) {
        const auto tx=static_cast<std::int64_t>(micro.observation.transaction);
        if(!helper_slots.has(tx)||helper_slots[tx].get_type()!=Variant::DICTIONARY)
            return refuse("micro_split_helper_live_slot_missing");
        const Dictionary actual=helper_slots[tx];
        if(!actual.has("rid")||actual["rid"].get_type()!=Variant::RID||
            RID(actual["rid"]).get_id()!=micro.observation.resource.resource_id||
            !bool(actual.get("installed",false))||
            static_cast<std::uint64_t>(static_cast<std::int64_t>(actual.get("destination_generation",0)))!=
                micro.observation.resource.destination_generation)
            return refuse("micro_split_helper_live_resource_changed");
        const RID rid=actual["rid"];
        for(int index=0;index<server->body_get_shape_count(rid);++index) {
            const auto shape=server->body_get_shape(rid,index).get_id();
            auto found=std::find_if(references.begin(),references.end(),[&](const auto& value){return value.first==shape;});
            if(found==references.end())references.emplace_back(shape,1);else ++found->second;
        }
    }
    if(helper_shapes.size()!=static_cast<std::int64_t>(references.size()))return refuse("micro_split_helper_shape_population");
    const Array keys=helper_shapes.keys();
    for(std::int64_t at=0;at<keys.size();++at) {
        if(helper_shapes[keys[at]].get_type()!=Variant::DICTIONARY)return refuse("micro_split_helper_shape_schema");
        const Dictionary shape=helper_shapes[keys[at]];
        if(!shape.has("rid")||shape["rid"].get_type()!=Variant::RID||!shape.has("references")||
            shape["references"].get_type()!=Variant::INT)return refuse("micro_split_helper_shape_identity");
        const auto id=RID(shape["rid"]).get_id();
        const auto found=std::find_if(references.begin(),references.end(),[&](const auto& value){return value.first==id;});
        if(found==references.end()||static_cast<std::int64_t>(shape["references"])!=static_cast<std::int64_t>(found->second))
            return refuse("micro_split_helper_shape_reference_mismatch");
    }
    // Rapier can clear sleeping contact reports and does not reliably wake
    // neighbours when their support collider disappears. Authenticate and wake
    // the existing bounded cohort, preserving every actual pose and velocity.
    // No selected-server or native time can pass before this final ACK.
    constexpr std::size_t wake_capacity=16+os::kMicrofragmentSlots;
    std::array<RID,wake_capacity> wakes{};
    std::array<Transform2D,wake_capacity> transforms{};
    std::array<Vector2,wake_capacity> velocities{};
    std::array<double,wake_capacity> angular{};
    std::size_t wake_count=0;Array wake_evidence;
    auto capture_wake=[&](RID rid) {
        if(!rid.is_valid()||wake_count==wake_capacity)return false;
        for(std::size_t i=0;i<wake_count;++i)if(wakes[i]==rid)return false;
        wakes[wake_count]=rid;
        transforms[wake_count]=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
        velocities[wake_count]=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        angular[wake_count]=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
        Dictionary row;row["resource_id"]=number(rid.get_id());
        row["sleeping_before"]=bool(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_SLEEPING));
        wake_evidence.push_back(row);++wake_count;return true;
    };
    for(std::int64_t i=0;i<r.full_resources.size();++i) {
        const Dictionary resource=r.full_resources[i];
        auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(static_cast<std::uint64_t>(String(resource["instance_id"]).to_int())));
        if(!node||!capture_wake(node->get_rid()))return refuse("micro_split_full_wake_identity");
    }
    for(std::size_t i=0;i<c.registry().microfragments().size();++i)if(c.registry().microfragments()[i].active)
        if(!capture_wake(s.micro_resources[i].resource))return refuse("micro_split_compact_wake_identity");
    for(std::size_t i=0;i<wake_count;++i)server->body_set_state(wakes[i],PhysicsServer2D::BODY_STATE_SLEEPING,false);
    for(std::size_t i=0;i<wake_count;++i)
        if(bool(server->body_get_state(wakes[i],PhysicsServer2D::BODY_STATE_SLEEPING))||
            Transform2D(server->body_get_state(wakes[i],PhysicsServer2D::BODY_STATE_TRANSFORM))!=transforms[i]||
            Vector2(server->body_get_state(wakes[i],PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY))!=velocities[i]||
            double(server->body_get_state(wakes[i],PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY))!=angular[i])
            return finished(false,"micro_split_actual_peer_wake_frontier_changed");
    const auto acknowledged=c.acknowledge_microfragment_split(r.transaction,r.source.resource,true);
    if(acknowledged!=os::Outcome::Accepted)return finished(false,"micro_split_final_custody_acknowledgement");
    r.phase=SP::Complete;
    r.peer_wake["actual_resources"]=wake_evidence;r.peer_wake["woken_count"]=static_cast<std::int64_t>(wake_count);
    r.peer_wake["scope"]="bounded current full/compact cohort; sleep-only change without time, pose, velocity or material mutation";
    r.source_retirement["slot_released"]=true;r.source_retirement["derived_shape_references_released"]=true;
    source_resource.retirement=r.source_retirement;r.phase=SP::Complete;return finished(true,"");
}
