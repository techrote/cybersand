// Only this owner-verified receipt may complete a managed continuing cut.
// The ordinary value-only acknowledgement route remains unchanged.
if(operation=="cut_geometry") {
    if(!object_shard_m5_)return refuse("m5_cut_geometry_owner_missing");
    auto& state=*object_shard_m5_;
    auto& pending=state.continuing_geometry;
    if(!pending.pending||state.micro_retirement.pending()||
       (state.phase!=Phase::Idle&&state.phase!=Phase::Complete&&state.phase!=Phase::Cancelled))
        return refuse("m5_cut_geometry_boundary");
    auto* source_node=Object::cast_to<RigidBody2D>(source_body);
    const auto& expected=pending.acknowledgement;
    const bool retiring=expected.kind==os::AckKind::BodyRetired;
    if(!source_node||(!retiring&&(!source_node->is_inside_tree()||source_node->get_world_2d().is_null()))||
       source_node->get_instance_id()!=pending.source_object||
       source_node->get_rid().get_id()!=pending.source_resource||
       pending.owner_generation!=mechanical_.generation||
       pending.native_generation!=liquid_policy_session_generation_||
       pending.world_incarnation!=proof.world_incarnation||
       pending.completed_tick!=world_->completed_tick_index()||
       !identity.has("receipt")||identity["receipt"].get_type()!=Variant::DICTIONARY)
        return refuse("m5_cut_geometry_source_identity");
    const Dictionary supplied=identity["receipt"];
    if(supplied.get("kind",Variant()).get_type()!=Variant::STRING||
       String(supplied["kind"])!=(retiring?"BodyRetired":"GeometryInstalled"))
        return refuse("m5_cut_geometry_kind");
    auto exact_counter=[&](const char* key,std::uint64_t value) {
        std::uint64_t parsed{};
        return mechanical_interval_detail::integer(supplied,key,parsed)&&parsed==value;
    };
    auto exact_digest=[&](const char* key,std::uint64_t value) {
        return supplied.has(key)&&supplied[key].get_type()==Variant::STRING&&
            String(supplied[key])==number(value);
    };
    if(!exact_counter("session",expected.shard.session)||!exact_counter("id",expected.shard.id)||
       !exact_counter("generation",expected.shard.generation)||
       !exact_counter("transaction",expected.transaction)||
       !exact_counter("body_generation",expected.body_generation)||
       !exact_counter("geometry_revision",expected.geometry_revision)||
       !exact_digest("payload_digest",expected.payload_digest)||
       !exact_digest("mask_digest",expected.mask_digest)||!exact_digest("shape_digest",expected.shape_digest))
        return refuse("m5_cut_geometry_stale_receipt");
    const auto* shard=c.registry().find(expected.shard);
    const os::BodyView* source=nullptr;
    for(std::size_t i=0;i<proof.copied_count;++i)
        if(proof.bodies[i].shard==expected.shard){source=&proof.bodies[i];break;}
    if(!shard||!source||!source->has_body||!source->geometry_pending||
       source->transaction!=expected.transaction||source->body_generation!=expected.body_generation||
       source->pose!=pending.pose||shard->payload_digest()!=expected.payload_digest||
       shard->material_revision()!=pending.material_revision||shard->topology_revision()!=pending.topology_revision||
       shard->geometry().revision!=expected.geometry_revision||
       shard->geometry().mask_digest!=expected.mask_digest||shard->geometry().shape_digest!=expected.shape_digest||
       (retiring ? (!shard->geometry().shapes.empty()||shard->counts().structural||
                    shard->phase()!=os::Phase::Draining) : shard->geometry().shapes.empty()))
        return refuse("m5_cut_geometry_pending_source_changed");
    const RID admitted_space=state.space;
    Dictionary actual_source;
    if(retiring) {
        auto* server=PhysicsServer2D::get_singleton();const RID rid=source_node->get_rid();
        if(!server||source_node->is_inside_tree()||source_node->get_parent()||!source_node->is_freeze_enabled()||
           server->body_get_space(rid).is_valid()||server->body_get_shape_count(rid)!=0||
           server->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_STATIC||
           server->body_get_collision_layer(rid)||server->body_get_collision_mask(rid))
            return refuse("m5_cut_retirement_actual_resource_still_active");
        actual_source["verified"]=true;actual_source["retired"]=true;
        actual_source["resource_id"]=number(rid.get_id());actual_source["shapes"]=0;
        actual_source["space_id"]=number(0);actual_source["source_object"]=number(pending.source_object);
    } else {
        if(source_node->get_world_2d()->get_space()!=admitted_space)return refuse("m5_cut_geometry_space_changed");
        actual_source=body(source_node,*shard,source->pose,false,admitted_space);
        if(!bool(actual_source.get("verified",false)))return refuse("m5_cut_geometry_actual_readback");
    }
    Array observed_resources;
    const auto slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active)continue;
        const auto& resource=state.micro_resources[slot];
        if(micro.quarantined||micro.retirement_pending||!resource.resource.is_valid()||
           resource.resource.get_id()!=micro.observation.resource.resource_id||
           resource.destination_generation!=micro.observation.resource.destination_generation||
           resource.transaction!=micro.observation.transaction)
            return refuse("m5_cut_geometry_compact_resource_identity");
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,admitted_space,true,installed,physical))
            return refuse("m5_cut_geometry_compact_actual_readback");
        const auto& actual=installed.observation;const auto& prior=micro.observation;
        if(!near(actual.x,prior.x)||!near(actual.y,prior.y)||!near(std::remainder(actual.rotation-prior.rotation,6.283185307179586),0.)||
           !near(actual.vx,prior.vx)||!near(actual.vy,prior.vy)||
           !near(actual.angular_velocity,prior.angular_velocity)||
           (actual.sleeping!=prior.sleeping && !(prior.sleeping&&!actual.sleeping&&
             std::find(pending.compact_wakes.begin(),pending.compact_wakes.begin()+pending.compact_wake_count,prior)
                !=pending.compact_wakes.begin()+pending.compact_wake_count)))
            return refuse("m5_cut_geometry_compact_frontier_changed");
        observed_resources.push_back(physical);
    }
    SupportWakePlan wake_plan;
    if(const auto* failure=prepare_support_wake(c,state,pending,wake_plan))return refuse(failure);
    if(state.debris&&!state.debris->before_managed_edit())
        return refuse("m5_cut_geometry_motion_witness_boundary");
    const auto before=c.world_material_revision();
    const auto applied=c.acknowledge(expected);
    if(c.world_material_revision()!=before)++revision_;
    if(applied.outcome==os::Outcome::Accepted) {
        if(const auto* failure=apply_support_wake(c,pending,wake_plan))return refuse(failure);
        // The compact evidence was authenticated before source ACK. Wake is
        // the only subsequently permitted state change; publish its actual
        // completed value rather than the earlier sleeping observation.
        for(std::int64_t at=0;at<observed_resources.size();++at) {
            Dictionary physical=observed_resources[at];
            const String resource=physical["resource_id"];
            for(std::size_t i=0;i<wake_plan.count;++i)
                if(resource==number(wake_plan.rids[i].get_id()))
                    physical["sleeping"]=PhysicsServer2D::get_singleton()->body_get_state(
                        wake_plan.rids[i],PhysicsServer2D::BODY_STATE_SLEEPING);
            observed_resources[at]=physical;
        }
    }
    const bool reconciled=!state.debris||state.debris->reconcile_owner_mutations();
    if(applied.outcome==os::Outcome::Accepted&&reconciled)pending.pending=false;
    if(!reconciled)state.phase=Phase::Quarantined;
    auto receipt=shard_lab_->result(applied);
    receipt["accepted"]=applied.outcome==os::Outcome::Accepted&&reconciled;
    receipt["ok"]=receipt["accepted"];
    receipt["source_physical"]=actual_source;
    receipt["compact_physical_cohort"]=observed_resources;
    receipt["motion_witnesses_reconciled"]=reconciled;
    receipt["owner_generation"]=number(mechanical_.generation);
    receipt["completed_tick"]=number(world_->completed_tick_index());
    receipt["geometry_revision"]=number(expected.geometry_revision);
    receipt["payload_digest"]=number(expected.payload_digest);
    receipt["source_id"]=number(expected.shard.id);
    receipt["source_generation"]=number(expected.shard.generation);
    receipt["support_wake_full_count"]=pending.full_wake_count;
    receipt["support_wake_compact_count"]=pending.compact_wake_count;
    receipt["support_wake_conservative"]=pending.conservative_wake_cohort;
    if(!reconciled)receipt["reason"]="m5_cut_geometry_acknowledged_motion_quarantined";
    receipt["scope"]="actual same-resource continuing-cut geometry acknowledgement";
    return receipt;
}

// Included inside object_shard_m5_action after the common exclusive-owner fence.
// Caller values only detect staleness. Actual physical receipts are read here.
if(operation=="cut") {
    if(!object_shard_m5_||object_shard_m5_->pending())
        return refuse("m5_continuing_edit_boundary");
    auto& state=*object_shard_m5_;
    auto* source_node=Object::cast_to<RigidBody2D>(source_body);
    std::uint64_t id{},source_generation{},cell{};
    if(!mechanical_interval_detail::integer(identity,"id",id,true)||
       !mechanical_interval_detail::integer(identity,"generation",source_generation,true)||
       !mechanical_interval_detail::integer(identity,"cell",cell)||
       !identity.has("target")||identity["target"].get_type()!=Variant::DICTIONARY)
        return refuse("m5_cut_source_identity");
    const os::Handle handle{proof.session,id,source_generation};
    const auto* shard=c.registry().find(handle);
    if(!shard||cell>=shard->area()||!shard->structural(static_cast<std::uint32_t>(cell))||
       !source_node||!source_node->is_inside_tree()||source_node->get_world_2d().is_null())
        return refuse("m5_cut_structural_source_required");
    const os::BodyView* source=nullptr;
    for(std::size_t i=0;i<proof.copied_count;++i)
        if(proof.bodies[i].shard==handle){source=&proof.bodies[i];break;}
    if(!source)return refuse("m5_cut_completed_source_missing");
    const RID admitted_space=source_node->get_world_2d()->get_space();
    const auto actual_source=body(source_node,*shard,source->pose,false,admitted_space);
    if(admitted_space!=state.space||!bool(actual_source.get("verified",false)))
        return refuse("m5_cut_actual_source_readback");
    const Dictionary target=identity["target"];
    os::ShardEditRequest request;request.shard=handle;request.sequence=c.next_transaction();
    std::uint64_t incarnation{};
    if(!mechanical_interval_detail::integer(target,"body_generation",request.body_generation,true)||
       !mechanical_interval_detail::integer(target,"geometry_revision",request.geometry_revision,true)||
       !mechanical_interval_detail::integer(target,"pose_serial",request.pose_serial)||
       !mechanical_interval_detail::integer(target,"material_revision",request.material_revision,true)||
       !mechanical_interval_detail::integer(target,"incarnation",incarnation,true)||
       incarnation>std::numeric_limits<std::uint32_t>::max())return refuse("m5_cut_source_revision");
    request.cell=static_cast<std::uint32_t>(cell);request.incarnation=static_cast<std::uint32_t>(incarnation);
    request.expected=shard->payload(request.cell);
    if(!target.has("expected")||target["expected"].get_type()!=Variant::DICTIONARY)
        return refuse("m5_cut_expected_payload_required");
    const Dictionary expected=target["expected"];
    for(const auto* key:{"material","state_a","state_b","temperature"})
        if(!expected.has(key)||expected[key].get_type()!=Variant::INT)return refuse("m5_cut_expected_payload_required");
    if(static_cast<std::int64_t>(expected["material"])!=static_cast<int>(request.expected.material)||
       static_cast<std::int64_t>(expected["state_a"])!=request.expected.state_a||
       static_cast<std::int64_t>(expected["state_b"])!=request.expected.state_b||
       static_cast<std::int64_t>(expected["temperature"])!=request.expected.temperature)
        return refuse("m5_cut_stale_payload");
    std::array<os::MicrofragmentObservation,os::kMicrofragmentSlots> observations{};
    std::size_t count=0;Array observed_resources;
    const auto slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active)continue;
        const auto& resource=state.micro_resources[slot];
        if(micro.quarantined||!resource.resource.is_valid()||
           resource.resource.get_id()!=micro.observation.resource.resource_id||
           resource.destination_generation!=micro.observation.resource.destination_generation||
           resource.transaction!=micro.observation.transaction)
            return refuse("m5_cut_compact_resource_identity");
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,admitted_space,true,installed,physical))
            return refuse("m5_cut_compact_actual_readback");
        const auto& actual=installed.observation;const auto& prior=micro.observation;
        if(!near(actual.x,prior.x)||!near(actual.y,prior.y)||!near(std::remainder(actual.rotation-prior.rotation,6.283185307179586),0.)||
           !near(actual.vx,prior.vx)||!near(actual.vy,prior.vy)||
           !near(actual.angular_velocity,prior.angular_velocity)||actual.sleeping!=prior.sleeping)
            return refuse("m5_cut_compact_completed_frontier_changed");
        observations[count++]=prior;observed_resources.push_back(physical);
    }
    // The full/compact support-withdrawal retirement path is admitted, but
    // removing an entire full-body resource during continuing mixed native
    // motion has no qualified roster-retirement boundary. Restore R8's exact
    // pre-debit refusal in that domain only. Read authoritative live claims,
    // not lifetime admissions or caller evidence; an empty lane must not
    // permanently disable the supported full/compact BodyRetired path.
    // Refuse before occupancy refresh, edit admission or any material debit.
    if(shard->counts().structural<=1 && count && state.debris && state.debris->active())
        return refuse("m5_cut_retained_geometry_required");
    ObjectShardM5State::ContinuingGeometry wake_witness;
    if(const auto* failure=capture_support_wake(c,state,identity,handle,wake_witness))return refuse(failure);
    // Republish the verified completed cohort after native tick expiration.
    if(!compose_shard_with_workbench_occupancy())return refuse("m5_cut_completed_composition_refresh");
    if(state.debris&&!state.debris->before_managed_edit())return refuse("m5_cut_motion_witness_boundary");
    Dictionary removed=atom({request.cell,request.cell,request.expected,
        shard->role(request.cell),shard->schedule(request.cell)});
    removed["source_id"]=number(handle.id);removed["source_generation"]=number(handle.generation);
    const auto before=c.world_material_revision();
    const auto applied=c.registry().microfragment_count()==0?
        c.act_on_shard_batch(std::span(&request,1),os::ShardAction::Erase):
        c.act_on_shard_batch_with_micro(std::span(&request,1),std::span(observations.data(),count));
    if(c.world_material_revision()!=before||applied.stats.changed_cells)++revision_;
    if(applied.stats.changed_cells) {
        // Persist the native witness before allocating diagnostic dictionaries.
        // A subsequent failure retains the ordinary geometry-pending barrier.
        auto& pending=state.continuing_geometry;
        pending=std::move(wake_witness);
        pending.pending=true;
        pending.source_object=source_node->get_instance_id();
        pending.source_resource=source_node->get_rid().get_id();
        pending.owner_generation=mechanical_.generation;
        pending.native_generation=liquid_policy_session_generation_;
        pending.world_incarnation=proof.world_incarnation;
        pending.completed_tick=world_->completed_tick_index();
        const auto current=c.m4_owner_readback();
        const auto* changed=c.registry().find(handle);
        const os::BodyView* changed_body=nullptr;
        for(std::size_t i=0;i<current.copied_count;++i)
            if(current.bodies[i].shard==handle){changed_body=&current.bodies[i];break;}
        if(!changed||!changed_body||!changed_body->has_body||!changed_body->geometry_pending||
           (changed->geometry().shapes.empty() &&
            (changed->counts().structural||changed->phase()!=os::Phase::Draining))) {
            state.phase=Phase::Quarantined;
            return refuse("m5_cut_committed_geometry_witness_unavailable");
        }
        pending.pose=changed_body->pose;
        pending.material_revision=changed->material_revision();
        pending.topology_revision=changed->topology_revision();
        const auto& geometry=changed->geometry();
        pending.acknowledgement={handle,changed_body->transaction,changed_body->body_generation,
            changed->payload_digest(),geometry.revision,geometry.mask_digest,geometry.shape_digest,
            changed->geometry().shapes.empty()?os::AckKind::BodyRetired:os::AckKind::GeometryInstalled,{}};
    }
    auto receipt=shard_lab_->result(applied.result);
    receipt["accepted"]=applied.result.outcome==os::Outcome::Accepted;
    receipt["owner"]=number(id);receipt["cell"]=static_cast<std::int64_t>(cell);
    receipt["source_physical"]=actual_source;receipt["compact_physical_cohort"]=observed_resources;
    receipt["removed_cells"]=applied.stats.removed_cells;
    Array sinks;if(applied.stats.removed_cells==1)sinks.push_back(removed);
    receipt["authored_sinks"]=sinks;
    const bool motion_reconciled=!state.debris||state.debris->reconcile_owner_mutations();
    receipt["motion_witnesses_reconciled"]=motion_reconciled;
    if(!motion_reconciled){receipt["accepted"]=false;receipt["ok"]=false;
        receipt["reason"]="m5_cut_committed_motion_reconciliation_required";}
    receipt["world_revision"]=number(revision_);
    receipt["scope"]=count ? "monotone ambient RedBrick erase at unchanged completed pose with complete compact physical cohort" :
        "ordinary admitted structural cut with actual native-motion witness reconciliation";
    return receipt;
}
