const char* micro_split_phase(ObjectShardM5State::MicroSplit::Phase value) {
    using SP=ObjectShardM5State::MicroSplit::Phase;
    switch(value) {
    case SP::Empty:return "Empty";case SP::Prepared:return "Prepared";case SP::Reserved:return "Reserved";
    case SP::Frozen:return "Frozen";case SP::Installed:return "Installed";case SP::Credited:return "Credited";
    case SP::ResourceRetired:return "ResourceRetired";case SP::Complete:return "Complete";
    case SP::Cancelled:return "Cancelled";case SP::Quarantined:return "Quarantined";
    case SP::ResourcesDisposed:return "ResourcesDisposed";case SP::Disposed:return "Disposed";
    }return "Invalid";
}
Dictionary micro_split_child(const os::MicrofragmentSplitChild& child,
        const os::MicrofragmentObservation& source,const os::MassProperties& parent_mass) {
    os::FragmentCandidate candidate;candidate.capture=child.capture;candidate.parent_mass=parent_mass;
    candidate.parent_pose.x=source.x;candidate.parent_pose.y=source.y;candidate.parent_pose.rotation=source.rotation;
    candidate.parent_pose.vx=source.vx;candidate.parent_pose.vy=source.vy;candidate.parent_pose.angular_velocity=source.angular_velocity;
    const auto& p=child.proposed;candidate.proposed_pose.x=p.x;candidate.proposed_pose.y=p.y;
    candidate.proposed_pose.rotation=p.rotation;candidate.proposed_pose.vx=p.vx;candidate.proposed_pose.vy=p.vy;
    candidate.proposed_pose.angular_velocity=p.angular_velocity;
    auto result=capture(candidate);result["slot"]=int(child.reservation.micro_slot);
    result["transaction"]=number(child.reservation.transaction);result["destination_generation"]=number(child.reservation.generation);
    return result;
}
Dictionary micro_split_status(const os::Coordinator& c,const ObjectShardM5State& s,bool full=true) {
    const auto& r=s.micro_split;Dictionary result;
    result["phase"]=micro_split_phase(r.phase);result["pending"]=r.pending();
    result["disposal_requested"]=r.disposal_requested;
    result["transaction"]=number(r.transaction);result["source_slot"]=int(r.source_slot);
    result["completed_native_tick"]=number(c.microfragment_split_plan().completed_native_tick);
    result["native_stage"]=int(c.microfragment_split_plan().stage);
    result["scope"]="explicit one-cell compact severance into two exact connected children; configured compact slot limit";
    result["contact_policy"]="verified native full/compact cohort or unchanged World terrain; foreign partners refused; bounded survivors actually woken";
    result["geometry_policy"]="exact source transform and local atom coordinates; monotone occupied subset";
    const auto stage=c.microfragment_split_plan().stage;
    result["material_committed"]=stage==os::MicrofragmentSplitStage::Credited || stage==os::MicrofragmentSplitStage::Complete;
    if(full) {
        result["source"]=micro_observation(r.source);
        Array source_atoms;for(const auto& item:r.source_capture.atoms)source_atoms.push_back(atom(item));
        result["source_atoms"]=source_atoms;
        result["source_bounds"]=values({double(r.source_capture.bounds.x),double(r.source_capture.bounds.y),
            double(r.source_capture.bounds.width),double(r.source_capture.bounds.height)});
        result["source_mass"]=values({r.source_capture.mass.mass,r.source_capture.mass.com_x,
            r.source_capture.mass.com_y,r.source_capture.mass.inertia});
        Array children;
        if(r.transaction)for(std::size_t index=0;index<2;++index) {
            auto child=micro_split_child(r.children[index],r.source,r.source_capture.mass);
            child["reserved"]=r.reserved[index];children.push_back(child);
        }
        result["children"]=children;result["removed"]=atom(r.removed);
        result["physical_before"]=r.source_before.duplicate(true);result["physical_frozen"]=r.source_frozen.duplicate(true);
        result["full_resources"]=r.full_resources.duplicate(true);result["full_before"]=r.full_before.duplicate(true);
        result["compact_before"]=r.compact_before.duplicate(true);result["prepared_children"]=r.prepared_children.duplicate(true);
        result["verified_terrain"]=r.terrain_before.duplicate(true);
        result["peer_wake"]=r.peer_wake.duplicate(true);
        result["installed_children"]=r.installed_children.duplicate(true);result["source_retirement"]=r.source_retirement.duplicate(true);
        result["disposal_acknowledgement"]=r.disposal_acknowledgement.duplicate(true);
    }
    return result;
}

// Every unchanged full RID and every compact other than the intentionally
// frozen source is read from the selected server at each external frontier.
const char* micro_split_other_cohort(const os::Coordinator& c,const ObjectShardM5State& state,
        const Dictionary& request,Array& full_physical,Array& compact_physical) {
    const auto& r=state.micro_split;
    using SP=ObjectShardM5State::MicroSplit::Phase;
    const bool wake_permitted=r.phase==SP::Frozen||r.phase==SP::Installed||r.phase==SP::Credited||r.phase==SP::ResourceRetired;
    if(!request.has("full_bodies")||request["full_bodies"].get_type()!=Variant::ARRAY)
        return "micro_split_full_cohort_required";
    const Array nodes=request["full_bodies"];const auto proof=c.m4_owner_readback();
    if(nodes.size()!=static_cast<std::int64_t>(proof.active_count)||nodes.size()!=r.full_resources.size())
        return "micro_split_complete_full_cohort_required";
    for(std::size_t index=0;index<proof.copied_count;++index) {
        const auto& current=proof.bodies[index];if(!current.has_body)continue;
        RigidBody2D* node=nullptr;std::size_t matches=0;
        for(std::int64_t at=0;at<nodes.size();++at) {
            if(nodes[at].get_type()!=Variant::DICTIONARY)return "micro_split_full_cohort_schema";
            const Dictionary row=nodes[at];std::uint64_t id{};
            if(!mechanical_interval_detail::integer(row,"id",id,true)||!row.has("node")||
                row["node"].get_type()!=Variant::OBJECT)return "micro_split_full_cohort_identity";
            if(id==current.shard.id){++matches;node=Object::cast_to<RigidBody2D>(static_cast<Object*>(row["node"]));}
        }
        const auto* shard=c.registry().find(current.shard);
        if(matches!=1||!node||!shard||current.geometry_pending)return "micro_split_actual_full_required";
        bool same=false;
        for(std::int64_t at=0;at<r.full_resources.size();++at) {
            const Dictionary previous=r.full_resources[at];
            if(previous["id"]==Variant(number(current.shard.id)) &&
                previous["resource_id"]==Variant(number(node->get_rid().get_id())) &&
                previous["instance_id"]==Variant(number(node->get_instance_id())))same=true;
        }
        if(!same)return "micro_split_full_resource_changed";
        auto physical=body(node,*shard,current.pose,false,state.space);
        if(!bool(physical.get("verified",false)))return "micro_split_full_actual_readback";
        const bool sleeping=PhysicsServer2D::get_singleton()->body_get_state(node->get_rid(),PhysicsServer2D::BODY_STATE_SLEEPING);
        if(sleeping!=current.pose.sleeping&&!(wake_permitted&&current.pose.sleeping&&!sleeping))
            return "micro_split_full_sleep_frontier_changed";
        physical["id"]=number(current.shard.id);full_physical.push_back(physical);
    }
    const auto slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active||slot==r.source_slot)continue;
        const auto& resource=state.micro_resources[slot];
        if(micro.quarantined||micro.retirement_pending||!resource.resource.is_valid()||
            resource.resource.get_id()!=micro.observation.resource.resource_id||
            resource.destination_generation!=micro.observation.resource.destination_generation||
            resource.transaction!=micro.observation.transaction)return "micro_split_compact_resource_identity";
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,state.space,true,installed,physical))
            return "micro_split_compact_actual_readback";
        const auto& a=installed.observation;const auto& b=micro.observation;
        if(!near(a.x,b.x)||!near(a.y,b.y)||!near(std::remainder(a.rotation-b.rotation,6.283185307179586),0.)||!near(a.vx,b.vx)||
            !near(a.vy,b.vy)||!near(a.angular_velocity,b.angular_velocity)||
            (a.sleeping!=b.sleeping&&!(wake_permitted&&b.sleeping&&!a.sleeping)))
            return "micro_split_compact_completed_frontier_changed";
        physical["slot"]=int(slot);compact_physical.push_back(physical);
    }
    return nullptr;
}
