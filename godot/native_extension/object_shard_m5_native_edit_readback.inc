// Detached value observations for the existing Coordinator's native authoring
// transaction. These dictionaries are evidence, never material or permission.
Dictionary native_edit_frontier_value(const os::NativeEditFrontier& f) {
    Dictionary d;
    d["session"]=number(f.session);d["world_identity"]=number(f.world_identity);
    d["world_incarnation"]=number(f.world_incarnation);d["completed_tick"]=number(f.completed_tick);
    d["watch_generation"]=number(f.watch_generation);d["watch_incarnation"]=number(f.watch_incarnation);
    d["revision"]=number(f.revision);return d;
}
Dictionary native_edit_payload_value(const os::Payload& p) {
    Dictionary d;d["material"]=static_cast<int>(p.material);d["state_a"]=p.state_a;
    d["state_b"]=p.state_b;d["temperature"]=p.temperature;return d;
}
Dictionary native_edit_reservation_value(const os::NativeEditReservation& r) {
    Dictionary d;d["frontier"]=native_edit_frontier_value(r.frontier);
    d["transaction"]=number(r.transaction);d["target_count"]=static_cast<std::int64_t>(r.target_count);return d;
}
Dictionary native_edit_target_value(const os::NativeEditTarget& t) {
    Dictionary d;Array point;point.push_back(t.x);point.push_back(t.y);d["position"]=point;
    d["expected"]=native_edit_payload_value(t.expected);d["replacement"]=native_edit_payload_value(t.replacement);
    d["witness"]=number(t.witness);return d;
}
Dictionary native_edit_status(const os::Coordinator& c,const ObjectShardM5State& s,bool full=true) {
    Dictionary d;const auto& p=c.native_edit_progress();const auto& e=s.native_edit;
    switch(p.stage) {
    case os::NativeEditStage::Empty:d["stage"]="Empty";break;
    case os::NativeEditStage::Committed:d["stage"]="Committed";break;
    case os::NativeEditStage::TerrainInstalled:d["stage"]="TerrainInstalled";break;
    case os::NativeEditStage::Quarantined:d["stage"]="Quarantined";break;
    }
    if(e.quarantined)d["stage"]="Quarantined";
    d["pending"]=e.pending||c.native_edit_pending();d["reservation"]=native_edit_reservation_value(p.reservation);
    d["changed_cells"]=p.changed_cells;d["created_cells"]=p.created_cells;d["destroyed_cells"]=p.destroyed_cells;
    d["completed_revision"]=number(p.completed_revision);
    if(full) {
    Array targets;for(const auto& t:c.native_edit_targets())targets.push_back(native_edit_target_value(t));
    d["targets"]=targets;d["capture"]=e.capture.duplicate(true);
    d["physical_before"]=e.physical_before.duplicate(true);d["physical_after"]=e.physical_after.duplicate(true);
    d["compact_before"]=e.compact_before.duplicate(true);d["compact_after"]=e.compact_after.duplicate(true);
    d["native_before"]=e.native_before.duplicate(true);d["native_after"]=e.native_after.duplicate(true);
    d["installed_terrain"]=e.installed_terrain.duplicate(true);
    }
    d["scope"]="bounded remote ambient native authoring with actual terrain acknowledgement";
    d["exceptional_resume_supported"]=false;return d;
}

const char* native_edit_cohort(const os::Coordinator& c,const ObjectShardM5State& state,
        const Dictionary& request,std::vector<os::PoseSample>& full,
        std::vector<os::MicrofragmentObservation>& compact,Array& resources,
        Array& full_physical,Array& compact_physical,bool require_compact=true) {
    if(!request.has("full_bodies")||request["full_bodies"].get_type()!=Variant::ARRAY)
        return "native_edit_full_cohort_required";
    const Array nodes=request["full_bodies"];const auto proof=c.m4_owner_readback();
    if(nodes.size()!=static_cast<std::int64_t>(proof.active_count)||nodes.size()>static_cast<std::int64_t>(os::OwnerReadback::kBodySlots))
        return "native_edit_complete_full_cohort_required";
    full.reserve(os::OwnerReadback::kBodySlots);compact.reserve(os::kMicrofragmentSlots);
    std::array<std::uint64_t,os::OwnerReadback::kBodySlots> seen_resources{};std::size_t seen=0;
    for(std::size_t index=0;index<proof.copied_count;++index) {
        const auto& current=proof.bodies[index];if(!current.has_body)continue;
        RigidBody2D* node=nullptr;std::size_t matches=0;
        for(std::int64_t at=0;at<nodes.size();++at) {
            if(nodes[at].get_type()!=Variant::DICTIONARY)return "native_edit_full_cohort_schema";
            const Dictionary row=nodes[at];std::uint64_t id{};
            if(!mechanical_interval_detail::integer(row,"id",id,true)||!row.has("node")||
                row["node"].get_type()!=Variant::OBJECT)return "native_edit_full_cohort_identity";
            if(id==current.shard.id) {
                ++matches;node=Object::cast_to<RigidBody2D>(static_cast<Object*>(row["node"]));
            }
        }
        const auto* shard=c.registry().find(current.shard);
        if(matches!=1||!node||!shard||current.geometry_pending||!node->is_inside_tree()||
            node->get_world_2d().is_null()||node->get_world_2d()->get_space()!=state.space)
            return "native_edit_actual_full_resource_required";
        const auto physical=body(node,*shard,current.pose,false,state.space);
        if(!bool(physical.get("verified",false)))return "native_edit_full_actual_readback";
        const auto rid=node->get_rid().get_id();
        for(std::size_t at=0;at<seen;++at)if(seen_resources[at]==rid)return "native_edit_duplicate_full_resource";
        if(seen==seen_resources.size())return "native_edit_full_resource_capacity";
        seen_resources[seen++]=rid;
        Dictionary identity;identity["id"]=number(current.shard.id);
        identity["generation"]=number(current.shard.generation);identity["body_generation"]=number(current.body_generation);
        identity["resource_id"]=number(rid);identity["instance_id"]=number(node->get_instance_id());
        identity["material_revision"]=number(shard->material_revision());
        identity["geometry_revision"]=number(shard->geometry().revision);identity["topology_revision"]=number(shard->topology_revision());
        identity["pose_serial"]=number(current.pose.pose_serial);resources.push_back(identity);
        Dictionary row=physical.duplicate(true);row["id"]=number(current.shard.id);
        row["generation"]=number(current.shard.generation);full_physical.push_back(row);full.push_back(current.pose);
    }
    const auto slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active)continue;
        const auto& resource=state.micro_resources[slot];
        if(micro.quarantined||micro.retirement_pending||!resource.resource.is_valid()||
            resource.resource.get_id()!=micro.observation.resource.resource_id||
            resource.destination_generation!=micro.observation.resource.destination_generation||
            resource.transaction!=micro.observation.transaction)
            return "native_edit_compact_resource_identity";
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,state.space,true,installed,physical))
            return "native_edit_compact_actual_readback";
        const auto& actual=installed.observation;const auto& prior=micro.observation;
        if(!near(actual.x,prior.x)||!near(actual.y,prior.y)||!near(std::remainder(actual.rotation-prior.rotation,6.283185307179586),0.)||
            !near(actual.vx,prior.vx)||!near(actual.vy,prior.vy)||
            !near(actual.angular_velocity,prior.angular_velocity)||actual.sleeping!=prior.sleeping)
            return "native_edit_compact_completed_frontier_changed";
        physical["slot"]=static_cast<std::int64_t>(slot);compact_physical.push_back(physical);compact.push_back(prior);
    }
    return require_compact&&compact.empty()?"native_edit_active_compact_required":nullptr;
}
