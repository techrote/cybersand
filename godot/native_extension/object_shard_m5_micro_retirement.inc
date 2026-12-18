// Included inside object_shard_m5_action after common completed-owner identity
// validation and before full-source-body dispatch. Only the existing Main
// mechanical owner can observe, freeze and free its exact stored raw compact RID.
if(operation.begins_with("micro_retire_")) {
    using RP=ObjectShardM5State::MicroRetirement::Phase;
    if(!object_shard_m5_)return refuse("micro_retirement_owner_missing");
    auto& s=*object_shard_m5_;auto& r=s.micro_retirement;
    auto* server=PhysicsServer2D::get_singleton();
    if(!server)return refuse("micro_retirement_physics_server_missing");
    auto finished=[&](bool accepted,const char* reason) {
        auto result=object_shard_m5_status();result["ok"]=accepted;result["accepted"]=accepted;
        if(!accepted)result["reason"]=reason;return result;
    };
    auto same_pose=[&](const os::MicrofragmentObservation& actual,
            const os::MicrofragmentObservation& expected,bool frozen) {
        return near(actual.x,expected.x)&&near(actual.y,expected.y)&&
            near(std::remainder(actual.rotation-expected.rotation,6.283185307179586),0.)&&
            near(actual.vx,frozen?0.:expected.vx)&&near(actual.vy,frozen?0.:expected.vy)&&
            near(actual.angular_velocity,frozen?0.:expected.angular_velocity)&&
            (frozen||actual.sleeping==expected.sleeping);
    };
    auto read_support=[&]() {
        Array rows;
        for(const auto& a:r.capture.atoms) {
            const auto lx=a.local_index%r.capture.bounds.width,ly=a.local_index/r.capture.bounds.width;
            const bool internal=std::any_of(r.capture.atoms.begin(),r.capture.atoms.end(),[&](const auto& other) {
                return other.local_index%r.capture.bounds.width==lx&&other.local_index/r.capture.bounds.width==ly+1;
            });
            if(internal)continue;
            const auto x=r.reservation.projected_x+lx,y=r.reservation.projected_y+ly+1;
            const auto actual=c.inspect_microfragment_support(r.reservation.slot,x,y);
            Dictionary support;
            support["x"]=actual.x;support["y"]=actual.y;
            support["material"]=static_cast<int>(actual.payload.material);
            support["state_a"]=actual.payload.state_a;support["state_b"]=actual.payload.state_b;
            support["temperature"]=actual.payload.temperature;
            support["native_occupancy"]=actual.occupancy_id!=0;
            support["occupancy_id"]=actual.occupancy_id;
            support["retiring_occupancy_id"]=actual.retiring_occupancy_id;
            support["valid"]=actual.valid;support["composition_current"]=actual.composition_current;
            support["resident"]=actual.resident;support["hard"]=actual.hard;
            support["immutable"]=actual.immutable;support["full"]=actual.full;
            support["other_compact"]=actual.other_compact;support["pending"]=actual.pending;
            rows.push_back(support);
        }
        return rows;
    };
    if(operation=="micro_retire_prepare") {
        if(s.pending())return refuse("micro_retirement_other_custody_pending");
        std::uint64_t slot{},destination_generation{};
        if(!mechanical_interval_detail::integer(identity,"micro_slot",slot)||
            !mechanical_interval_detail::integer(identity,"destination_generation",destination_generation,true)||
            slot>=c.registry().microfragments().size())return refuse("micro_retirement_identity_required");
        const auto& micro=c.registry().microfragments()[slot];
        const auto& resource=s.micro_resources[slot];
        if(!micro.active||micro.quarantined||micro.retirement_pending||!resource.resource.is_valid()||
            resource.resource.get_id()!=micro.observation.resource.resource_id||
            resource.transaction!=micro.observation.transaction||
            resource.destination_generation!=destination_generation||
            destination_generation!=micro.observation.resource.destination_generation)
            return refuse("micro_retirement_stale_or_missing_resource");
        os::MicrofragmentInstallation actual;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,s.space,true,actual,physical)||
            !same_pose(actual.observation,micro.observation,false))
            return refuse("micro_retirement_actual_completed_readback");
        // Allocate the detached capture before preparing the authoritative
        // reservation, so an allocation failure cannot conceal pending custody.
        auto captured=micro.capture;os::MicrofragmentRetirementReservation reservation;
        // A completed native tick invalidates the older composition frontier,
        // including when the actual resting poses stayed unchanged. Publish
        // this observed cohort at the current native frontier without stepping.
        if(!compose_shard_with_workbench_occupancy())return refuse("micro_retirement_completed_composition_refresh");
        const auto prepared=c.prepare_microfragment_retirement(static_cast<std::uint32_t>(slot),
            destination_generation,reservation);
        if(prepared!=os::Outcome::Accepted)return outcome(prepared);
        r={};r.phase=RP::Prepared;r.reservation=reservation;r.capture=std::move(captured);r.physical_before=physical;
        r.native_support=read_support();
        r.native_support_prepared=r.native_support.duplicate(true);
        return finished(true,"");
    }
    std::uint64_t transaction{};
    if(!mechanical_interval_detail::integer(identity,"retirement_transaction",transaction,true)||
        transaction!=r.reservation.transaction||r.reservation.slot>=c.registry().microfragments().size()||
        r.reservation.source.resource.owner_generation!=generation)
        return refuse("micro_retirement_stale_transaction");
    auto& resource=s.micro_resources[r.reservation.slot];
    auto frozen_readback=[&](Dictionary& evidence) {
        if(!resource.resource.is_valid()||
            resource.resource.get_id()!=r.reservation.source.resource.resource_id||
            resource.transaction!=r.reservation.source.transaction||
            resource.destination_generation!=r.reservation.source.resource.destination_generation)return false;
        os::MicrofragmentInstallation actual;
        return micro_body(resource.resource,r.capture,s.space,false,actual,evidence)&&
            same_pose(actual.observation,r.reservation.source,true);
    };
    if(operation=="micro_retire_freeze") {
        if(r.phase!=RP::Prepared)return refuse("micro_retirement_freeze_order");
        os::MicrofragmentInstallation actual;Dictionary physical;
        if(!micro_body(resource.resource,r.capture,s.space,true,actual,physical)||
            !same_pose(actual.observation,r.reservation.source,false))
            return refuse("micro_retirement_pre_freeze_readback");
        // Freeze and detach before any native credit. A failed readback keeps
        // the actual changed physical state held; no rollback is invented.
        server->body_set_mode(resource.resource,PhysicsServer2D::BODY_MODE_STATIC);
        server->body_set_collision_layer(resource.resource,0);
        server->body_set_collision_mask(resource.resource,0);
        server->body_set_space(resource.resource,RID());
        if(!frozen_readback(r.physical_frozen)) {
            r.phase=RP::Quarantined;
            return finished(false,"micro_retirement_frozen_resource_quarantined");
        }
        r.phase=RP::Frozen;
    } else if(operation=="micro_retire_credit") {
        if(r.phase!=RP::Frozen&&r.phase!=RP::PartialCredit)return refuse("micro_retirement_credit_order");
        std::uint64_t expected{},maximum{};
        if(!mechanical_interval_detail::integer(identity,"expected_credited",expected)||
            !mechanical_interval_detail::integer(identity,"max_additional",maximum,true)||
            expected>os::kMicrofragmentAtoms||maximum>os::kMicrofragmentAtoms)
            return refuse("micro_retirement_cursor_and_budget_required");
        Dictionary physical;
        if(!frozen_readback(physical))return refuse("micro_retirement_frozen_credit_readback");
        if(s.debris&&!s.debris->before_managed_edit())return refuse("micro_retirement_motion_boundary");
        os::MicrofragmentRetirementProgress progress;
        const auto credited=c.advance_microfragment_retirement(r.reservation,static_cast<std::uint32_t>(expected),
            static_cast<std::uint32_t>(maximum),progress);
        const bool motion_reconciled=!s.debris||s.debris->reconcile_owner_mutations();
        r.physical_frozen=physical;r.credited=c.registry().microfragments()[r.reservation.slot].world_credited_atoms;
        Dictionary step;step["transaction"]=number(progress.transaction);
        step["completed_tick"]=number(progress.completed_tick);step["watch_revision"]=number(progress.watch_revision);
        step["credited_before"]=int(progress.credited_before);step["credited_after"]=int(progress.credited_after);
        step["total_atoms"]=int(progress.total_atoms);step["stage"]=int(progress.stage);
        step["expected_credited"]=number(expected);step["max_additional"]=number(maximum);
        step["outcome"]=os::outcome_name(credited);step["motion_reconciled"]=motion_reconciled;r.progress=step;
        r.native_credit.clear();
        for(std::size_t i=0;i<r.credited&&i<r.capture.atoms.size();++i) {
            const auto& a=r.capture.atoms[i];
            const auto x=r.reservation.projected_x+a.local_index%r.capture.bounds.width;
            const auto y=r.reservation.projected_y+a.local_index/r.capture.bounds.width;
            const auto payload=c.inspect_world(x,y);Dictionary item=atom(a);
            item["x"]=x;item["y"]=y;item["material"]=static_cast<int>(payload.material);
            item["state_a"]=payload.state_a;item["state_b"]=payload.state_b;item["temperature"]=payload.temperature;
            item["native_occupancy"]=world_->transient_obstacle_at(x,y)!=0;r.native_credit.push_back(item);
        }
        // Keep the prepared witness separate from actual current native support.
        r.native_support=read_support();
        if(progress.credited_after>progress.credited_before)++revision_;
        if(credited==os::Outcome::Quarantined||!motion_reconciled)r.phase=RP::Quarantined;
        else if(credited==os::Outcome::Accepted)
            r.phase=progress.stage==os::MicrofragmentRetirementStage::WorldCommitted?RP::Credited:RP::PartialCredit;
        if(!motion_reconciled)return finished(false,"micro_retirement_motion_reconciliation_quarantined");
        if(credited!=os::Outcome::Accepted)return finished(false,os::outcome_name(credited));
    } else if(operation=="micro_retire_terrain") {
        if(r.phase!=RP::Credited)return refuse("micro_retirement_terrain_order");
        if(terrain_nodes.size()>256)return refuse("micro_retirement_terrain_capacity");
        Dictionary frozen;
        if(!frozen_readback(frozen))return refuse("micro_retirement_terrain_source_readback");
        std::vector<os::TerrainReceipt> installed;Array physical;
        const auto required=c.microfragment_retirement_terrain();installed.reserve(required.size());
        const auto& snapshot=c.snapshot(false);
        for(const auto& wanted:required) {
            const os::TerrainChunk* chunk=nullptr;
            for(const auto& possible:snapshot.terrain_chunks)if(possible.identity==wanted){chunk=&possible;break;}
            if(!chunk)return refuse("micro_retirement_native_terrain_changed");
            StaticBody2D* terrain=nullptr;std::size_t matches=0;
            for(std::int64_t i=0;i<terrain_nodes.size();++i) {
                if(terrain_nodes[i].get_type()!=Variant::DICTIONARY)return refuse("micro_retirement_terrain_schema");
                const Dictionary entry=terrain_nodes[i];std::uint64_t id{};
                if(!mechanical_interval_detail::integer(entry,"id",id)||!entry.has("node")||
                    entry["node"].get_type()!=Variant::OBJECT)return refuse("micro_retirement_terrain_identity");
                if(id==wanted.id){++matches;terrain=Object::cast_to<StaticBody2D>(static_cast<Object*>(entry["node"]));}
            }
            if(matches!=1||!terrain||!terrain->is_inside_tree()||!scene_shape_policy(terrain))
                return refuse("micro_retirement_actual_terrain_required");
            const RID rid=terrain->get_rid();Array geometry;
            const Transform2D transform=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
            if(!rid.is_valid()||server->body_get_object_instance_id(rid)!=terrain->get_instance_id()||
                server->body_get_space(rid)!=s.space||server->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_STATIC||
                server->body_get_collision_layer(rid)!=1||server->body_get_collision_mask(rid)!=1||
                !transform.is_equal_approx(Transform2D{})||!shapes(server,rid,chunk->rectangles,geometry,chunk->x,chunk->y))
                return refuse("micro_retirement_actual_terrain_readback");
            Dictionary row;row["id"]=wanted.id;row["revision"]=number(wanted.revision);row["digest"]=number(wanted.digest);
            row["resource_id"]=number(rid.get_id());row["instance_id"]=number(terrain->get_instance_id());
            row["space_id"]=number(s.space.get_id());row["shapes"]=geometry;row["verified"]=true;
            physical.push_back(row);installed.push_back(wanted);
        }
        const auto acknowledged=c.acknowledge_microfragment_retirement_terrain(r.reservation,installed);
        if(acknowledged!=os::Outcome::Accepted)return finished(false,os::outcome_name(acknowledged));
        r.installed_terrain=physical;r.phase=RP::Terrain;
    } else if(operation=="micro_retire_resource") {
        if(r.phase!=RP::Terrain||c.microfragment_retirement_stage()!=os::MicrofragmentRetirementStage::TerrainInstalled)
            return refuse("micro_retirement_resource_order");
        Dictionary frozen;
        if(!frozen_readback(frozen))return refuse("micro_retirement_final_frozen_readback");
        Dictionary receipt;receipt["slot"]=int(r.reservation.slot);
        receipt["transaction"]=number(r.reservation.source.transaction);
        receipt["retirement_transaction"]=number(r.reservation.transaction);
        receipt["destination_generation"]=number(r.reservation.source.resource.destination_generation);
        receipt["owner_generation"]=number(generation);receipt["resource_id"]=number(resource.resource.get_id());
        receipt["space_id"]=number(s.space.get_id());receipt["completed_tick"]=number(world_->completed_tick_index());
        receipt["shape_count"]=server->body_get_shape_count(resource.resource);
        receipt["native_material_committed"]=r.credited==r.capture.atoms.size();
        receipt["terrain_acknowledged"]=true;receipt["slot_released"]=false;
        receipt["maximum_projection_residual"]=r.reservation.maximum_projection_residual;
        receipt["scope"]="qualified_resting_compact_to_native";receipt["natural_material_retirement"]=true;
        // Capacity stays held until actual irreversible free and exact resource
        // acknowledgement both complete; a later failure records the real free.
        server->free_rid(resource.resource);resource.resource=RID();receipt["body_freed"]=true;
        object_shard_m5_seed_compact_frontier(r.reservation.slot);
        resource.retirement=receipt;r.receipt=receipt;
        const auto acknowledged=c.acknowledge_microfragment_retirement(r.reservation,r.reservation.source.resource);
        if(acknowledged!=os::Outcome::Accepted) {
            r.phase=RP::Quarantined;
            return finished(false,"micro_retirement_resource_freed_acknowledgement_quarantined");
        }
        receipt["slot_released"]=true;resource.retirement=receipt;r.receipt=receipt;r.phase=RP::Complete;++revision_;
    } else return refuse("micro_retirement_unknown_operation");
    return finished(true,"");
}
