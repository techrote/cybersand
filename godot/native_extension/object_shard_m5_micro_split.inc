// Existing Main/native owner only. The caller supplies live objects for fresh
// readback, never a value-only physical installation acknowledgement.
if(operation.begins_with("micro_split_")) {
    using SP=ObjectShardM5State::MicroSplit::Phase;
    if(!object_shard_m5_)return refuse("micro_split_owner_missing");
    auto& s=*object_shard_m5_;auto& r=s.micro_split;
    auto* server=PhysicsServer2D::get_singleton();
    if(!server)return refuse("micro_split_selected_server_missing");
    auto finished=[&](bool accepted,const char* reason) {
        auto value=object_shard_m5_status();value["ok"]=accepted;value["accepted"]=accepted;
        if(!accepted)value["reason"]=reason;return value;
    };
    auto same_pose=[&](const os::MicrofragmentObservation& actual,
            const os::MicrofragmentObservation& expected,bool frozen) {
        return near(actual.x,expected.x)&&near(actual.y,expected.y)&&
            near(std::remainder(actual.rotation-expected.rotation,6.283185307179586),0.)&&
            near(actual.vx,frozen?0.:expected.vx)&&near(actual.vy,frozen?0.:expected.vy)&&
            near(actual.angular_velocity,frozen?0.:expected.angular_velocity)&&
            (frozen||actual.sleeping==expected.sleeping);
    };
    Object* helper=nullptr;
    if(identity.has("physics_helper")&&identity["physics_helper"].get_type()==Variant::OBJECT)
        helper=static_cast<Object*>(identity["physics_helper"]);
    if(!helper||!helper->is_class("RefCounted")||helper->get("_space").get_type()!=Variant::RID||
        RID(helper->get("_space"))!=s.space||helper->get("_generation")!=Variant(static_cast<std::int64_t>(generation))||
        helper->get("_native_instance")!=Variant(static_cast<std::int64_t>(get_instance_id()))||
        helper->get("_world_incarnation")!=Variant(static_cast<std::int64_t>(proof.world_incarnation)))
        return refuse("micro_split_actual_bound_helper_required");
    if(operation=="micro_split_prepare") {
        if(s.pending())return refuse("micro_split_other_custody_pending");
        std::uint64_t slot{},cell{};
        if(!mechanical_interval_detail::integer(identity,"micro_slot",slot)||slot>=c.registry().microfragments().size()||
            !mechanical_interval_detail::integer(identity,"local_index",cell)||cell>UINT32_MAX||
            !identity.has("source")||identity["source"].get_type()!=Variant::DICTIONARY||
            !identity.has("atom")||identity["atom"].get_type()!=Variant::DICTIONARY)
            return refuse("micro_split_exact_source_required");
        const auto& micro=c.registry().microfragments()[slot];
        if(!micro.active||Dictionary(identity["source"])!=micro_observation(micro.observation))
            return refuse("micro_split_stale_completed_source");
        const os::FragmentAtom* removed=nullptr;
        for(const auto& candidate:micro.capture.atoms)if(candidate.local_index==cell)removed=&candidate;
        if(!removed||Dictionary(identity["atom"])!=atom(*removed))return refuse("micro_split_stale_occupied_atom");
        std::vector<os::PoseSample> full;std::vector<os::MicrofragmentObservation> compact;
        Array resources,full_physical,compact_physical;
        if(const auto* reason=native_edit_cohort(c,s,identity,full,compact,resources,full_physical,compact_physical))
            return refuse(reason);
        Dictionary source_physical;
        for(std::int64_t i=0;i<compact_physical.size();++i) {
            const Dictionary value=compact_physical[i];if(int(value["slot"])==static_cast<int>(slot))source_physical=value;
        }
        if(source_physical.is_empty())return refuse("micro_split_actual_source_required");
        const Array contacts=source_physical["contact_resource_ids"];
        // The selected backend reports at most32 contacts for these resources.
        // A saturated report cannot certify that every partner was observed.
        if(contacts.size()>=32)return refuse("micro_split_contact_report_capacity");
        const auto& snapshot=c.snapshot(false);
        std::vector<os::TerrainReceipt> required,installed;Array terrain_physical;
        required.reserve(snapshot.terrain_chunks.size());
        for(const auto& chunk:snapshot.terrain_chunks)required.push_back(chunk.identity);
        if(const auto* reason=required_terrain_readback(server,s.space,terrain_nodes,
                snapshot.terrain_chunks,required,installed,terrain_physical))return refuse(reason);
        for(std::int64_t i=0;i<contacts.size();++i) {
            bool authenticated_partner=false;
            for(std::int64_t j=0;j<terrain_physical.size();++j) {
                const Dictionary physical=terrain_physical[j];
                authenticated_partner=authenticated_partner||physical["resource_id"]==contacts[i];
            }
            for(const Array cohort:{full_physical,compact_physical})for(std::int64_t j=0;j<cohort.size();++j) {
                const Dictionary physical=cohort[j];
                authenticated_partner=authenticated_partner||
                    (physical["resource_id"]!=source_physical["resource_id"]&&physical["resource_id"]==contacts[i]);
            }
            if(!authenticated_partner)return refuse("micro_split_foreign_contact_partner");
        }
        auto source_capture=micro.capture;
        if(!compose_shard_with_workbench_occupancy())return refuse("micro_split_completed_composition_refresh");
        if(s.debris&&!s.debris->before_managed_edit())return refuse("micro_split_native_motion_boundary");
        const auto prepared=c.prepare_microfragment_split(static_cast<std::uint32_t>(slot),micro.observation,
            static_cast<std::uint32_t>(cell),removed->schedule.incarnation,removed->payload,full,compact);
        if(prepared!=os::Outcome::Accepted)return outcome(prepared);
        ObjectShardM5State::MicroSplit staged;
        try {staged.children=c.microfragment_split_plan().children;}
        catch(const std::bad_alloc&) {
            (void)c.cancel_microfragment_split(c.microfragment_split_plan().transaction);
            return outcome(os::Outcome::Capacity);
        }
        staged.phase=SP::Prepared;staged.transaction=c.microfragment_split_plan().transaction;
        staged.source_slot=static_cast<std::uint32_t>(slot);staged.source=micro.observation;
        staged.source_transform=server->body_get_state(s.micro_resources[slot].resource,PhysicsServer2D::BODY_STATE_TRANSFORM);
        staged.source_capture=std::move(source_capture);staged.helper_object=helper->get_instance_id();
        staged.full_resources=resources;staged.full_before=full_physical;staged.compact_before=compact_physical;
        staged.source_before=source_physical;staged.removed=c.microfragment_split_plan().removed;
        staged.terrain_receipts=std::move(installed);staged.terrain_before=terrain_physical;
        r=std::move(staged);
        return finished(true,"");
    }
    // Cancellation already returned all material to the unchanged source and
    // cleared the Coordinator plan. Its only pending wrapper work is release
    // of the exact retained helper references; whole-owner disposal is not a
    // second cancellation path.
    if(operation=="micro_split_dispose"&&r.phase==SP::Cancelled)
        return refuse("micro_split_cancelled_helper_release_retry_required");
    std::uint64_t transaction{};
    if(!mechanical_interval_detail::integer(identity,"split_transaction",transaction,true)||transaction!=r.transaction||
        r.source_slot>=s.micro_resources.size()||helper->get_instance_id()!=r.helper_object||
        r.source.resource.owner_generation!=generation||
        c.microfragment_split_plan().completed_native_tick!=world_->completed_tick_index())
        return refuse("micro_split_stale_transaction_or_helper");
    auto& source_resource=s.micro_resources[r.source_slot];
    if(operation=="micro_split_disposal_complete") {
        if(!r.disposal_requested||mechanical_.phase!=MechanicalPhase::Held||
            (r.phase!=SP::ResourcesDisposed&&r.phase!=SP::Disposed)||!s.micro_resources_retired())
            return refuse("micro_split_actual_resource_disposal_required");
        if(helper->get("_slots").get_type()!=Variant::DICTIONARY||
            helper->get("_shapes").get_type()!=Variant::DICTIONARY||
            !Dictionary(helper->get("_slots")).is_empty()||!Dictionary(helper->get("_shapes")).is_empty())
            return refuse("micro_split_derived_disposal_not_complete");
        for(std::int64_t index=0;index<r.full_resources.size();++index) {
            const Dictionary resource=r.full_resources[index];
            const auto instance=static_cast<std::uint64_t>(String(resource["instance_id"]).to_int());
            if(!instance||ObjectDB::get_instance(instance))return refuse("micro_split_full_body_disposal_not_complete");
        }
        if(r.phase==SP::ResourcesDisposed) {
            Dictionary acknowledgement;
            acknowledgement["transaction"]=number(r.transaction);
            acknowledgement["owner_generation"]=number(generation);
            acknowledgement["world_incarnation"]=number(proof.world_incarnation);
            acknowledgement["native_instance_id"]=number(get_instance_id());
            acknowledgement["helper_object_id"]=number(helper->get_instance_id());
            acknowledgement["completed_native_tick"]=number(world_->completed_tick_index());
            acknowledgement["raw_resources_absent"]=true;
            acknowledgement["helper_slots_empty"]=true;acknowledgement["pooled_shapes_empty"]=true;
            acknowledgement["full_instances_absent"]=r.full_resources.size();
            acknowledgement["native_material_disposed"]=false;
            r.disposal_acknowledgement=acknowledgement;
            r.phase=SP::Disposed;
        }
        return finished(true,"");
    }
    if(operation=="micro_split_dispose") {
        if(!r.pending()||s.micro_retirement.pending()||s.native_edit.pending||s.continuing_geometry.pending||
            (s.phase!=Phase::Idle&&s.phase!=Phase::Complete&&s.phase!=Phase::Cancelled))
            return refuse("micro_split_disposal_exclusive_custody_required");
        // This authorizes only actual resource retirement followed by explicit
        // World replacement. Registry material and pause remain untouched.
        r.disposal_requested=true;
        return finished(true,"");
    }
    if(r.disposal_requested)return refuse("micro_split_disposal_requires_world_replacement");
    auto source_readback=[&](bool frozen,Dictionary& evidence) {
        os::MicrofragmentInstallation actual;
        return source_resource.resource.is_valid()&&source_resource.resource.get_id()==r.source.resource.resource_id&&
            source_resource.transaction==r.source.transaction&&
            source_resource.destination_generation==r.source.resource.destination_generation&&
            Transform2D(server->body_get_state(source_resource.resource,PhysicsServer2D::BODY_STATE_TRANSFORM))==r.source_transform&&
            micro_body(source_resource.resource,r.source_capture,s.space,!frozen,actual,evidence)&&
            same_pose(actual.observation,r.source,frozen);
    };
    auto child_readback=[&](std::size_t child,bool installed,os::MicrofragmentInstallation& actual,Dictionary& evidence) {
        const auto& expected=r.children[child];const auto& resource=s.micro_resources[expected.reservation.micro_slot];
        if(!r.reserved[child]||!resource.resource.is_valid()||resource.transaction!=expected.reservation.transaction||
            resource.destination_generation!=expected.reservation.generation||
            Transform2D(server->body_get_state(resource.resource,PhysicsServer2D::BODY_STATE_TRANSFORM))!=r.source_transform||
            !micro_body(resource.resource,expected.capture,s.space,installed,actual,evidence)||
            !same_pose(actual.observation,expected.proposed,!installed))return false;
        const auto observed=actual.observation;actual.reservation=expected.reservation;actual.observation=expected.proposed;
        actual.observation.resource.resource_id=resource.resource.get_id();
        actual.observation.x=observed.x;actual.observation.y=observed.y;actual.observation.rotation=observed.rotation;
        actual.observation.vx=observed.vx;actual.observation.vy=observed.vy;
        actual.observation.angular_velocity=observed.angular_velocity;actual.observation.sleeping=observed.sleeping;
        evidence["slot"]=int(expected.reservation.micro_slot);evidence["transaction"]=number(expected.reservation.transaction);
        evidence["destination_generation"]=number(expected.reservation.generation);return true;
    };
    Array full_current,compact_current;
    if(const auto* reason=micro_split_other_cohort(c,s,identity,full_current,compact_current))return refuse(reason);
    std::vector<os::TerrainReceipt> installed_terrain;Array actual_terrain;
    const auto& current_snapshot=c.snapshot(false);
    if(const auto* reason=required_terrain_readback(server,s.space,terrain_nodes,current_snapshot.terrain_chunks,
            r.terrain_receipts,installed_terrain,actual_terrain))return refuse(reason);
    if(actual_terrain!=r.terrain_before)return refuse("micro_split_actual_terrain_changed");
    if(operation=="micro_split_reserved") {
        if(r.phase!=SP::Prepared)return refuse("micro_split_reservation_order");
        std::uint64_t child{};
        if(!mechanical_interval_detail::integer(identity,"child",child)||child>=2||r.reserved[child]||
            !identity.has("destination_resource")||identity["destination_resource"].get_type()!=Variant::RID)
            return refuse("micro_split_child_resource_required");
        const RID rid=identity["destination_resource"];const auto& expected=r.children[child];
        auto& resource=s.micro_resources[expected.reservation.micro_slot];
        if(!rid.is_valid()||resource.resource.is_valid())return refuse("micro_split_child_resource_capacity");
        const Variant helper_storage=helper->get("_slots");
        if(helper_storage.get_type()!=Variant::DICTIONARY)return refuse("micro_split_actual_helper_slots_required");
        const Dictionary helper_slots=helper_storage;const auto tx=static_cast<std::int64_t>(expected.reservation.transaction);
        if(!helper_slots.has(tx)||helper_slots[tx].get_type()!=Variant::DICTIONARY)
            return refuse("micro_split_helper_reservation_missing");
        const Dictionary helper_child=helper_slots[tx];
        if(!helper_child.has("rid")||helper_child["rid"].get_type()!=Variant::RID||RID(helper_child["rid"])!=rid||
            bool(helper_child.get("installed",false))||
            helper_child.get("destination_generation",0)!=Variant(static_cast<std::int64_t>(expected.reservation.generation))||
            helper_child.get("reservation_generation",0)!=Variant(static_cast<std::int64_t>(expected.reservation.generation)))
            return refuse("micro_split_foreign_or_changed_helper_resource");
        for(const auto& existing:s.micro_resources)if(existing.resource==rid)return refuse("micro_split_duplicate_resource");
        os::MicrofragmentInstallation actual;Dictionary evidence;
        if(!micro_body(rid,expected.capture,s.space,false,actual,evidence)||
            Transform2D(server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM))!=r.source_transform||
            !same_pose(actual.observation,expected.proposed,true))return refuse("micro_split_reserved_actual_readback");
        resource={};resource.resource=rid;resource.transaction=expected.reservation.transaction;
        resource.destination_generation=expected.reservation.generation;resource.installation=evidence;
        r.reserved[child]=true;evidence["child"]=static_cast<std::int64_t>(child);r.prepared_children.push_back(evidence);
        if(r.reserved[0]&&r.reserved[1])r.phase=SP::Reserved;
        return finished(true,"");
    }
    // Remaining stages never admit arbitrary supplied child RIDs.
    if(operation=="micro_split_cancel") {
        if(r.phase!=SP::Prepared&&r.phase!=SP::Reserved)return refuse("micro_split_cancel_after_freeze");
        Dictionary actual;if(!source_readback(false,actual))return refuse("micro_split_cancel_source_changed");
        Array retired;
        for(std::size_t child=0;child<2;++child)if(r.reserved[child]) {
            os::MicrofragmentInstallation observed;Dictionary evidence;
            if(!child_readback(child,false,observed,evidence))return refuse("micro_split_cancel_reserved_child_changed");
        }
        // Free only registered detached children. Their helper releases its
        // derived references using these actual native receipts afterwards.
        for(std::size_t child=0;child<2;++child)if(r.reserved[child]) {
            auto& resource=s.micro_resources[r.children[child].reservation.micro_slot];
            Dictionary receipt;receipt["resource_id"]=number(resource.resource.get_id());
            receipt["transaction"]=number(resource.transaction);receipt["destination_generation"]=number(resource.destination_generation);
            receipt["body_freed"]=false;receipt["scope"]="cancelled_uncredited_compact_split_child";
            resource.retirement=receipt;retired.push_back(receipt);
            server->free_rid(resource.resource);resource.resource=RID();receipt["body_freed"]=true;
            object_shard_m5_seed_compact_frontier(r.children[child].reservation.micro_slot);
        }
        const auto cancelled=c.cancel_microfragment_split(r.transaction);
        if(cancelled!=os::Outcome::Cancelled){r.phase=SP::Quarantined;return finished(false,"micro_split_cancel_acknowledgement");}
        r.source_retirement["cancelled_children"]=retired;r.phase=SP::Cancelled;
        return finished(true,"");
    }
    #include "object_shard_m5_micro_split_commit.inc"
    return refuse("micro_split_unknown_operation");
}
