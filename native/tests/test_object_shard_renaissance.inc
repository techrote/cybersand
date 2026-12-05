// Renaissance native custody tests. Physical observations are deliberately
// synthetic values; actual same-space resources are separately engine-qualified.
bool admit_renaissance_micro(Coordinator& c,Handle parent,std::uint64_t rid,
        MicrofragmentInstallation& installation) {
    FragmentCandidate candidate;FragmentReservation token;
    CHECK(c.inspect_fragment(parent,candidate)==Outcome::Accepted);
    const auto prepared=c.prepare_microfragment_hold(parent,token);CHECK(prepared==Outcome::Accepted);
    if (prepared!=Outcome::Accepted) return false;
    const auto* shard=c.registry().find(parent);const auto tick=c.world().completed_tick_index();
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,parent.id+100,tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    auto pose=CoordinatorTestAccess::body(c,parent)->pose;pose.geometry_revision=shard->geometry().revision;
    FragmentPhysicalReceipt geometry{token,FragmentPhysicalKind::SourceGeometryInstalled,parent.id+100,tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,pose};
    CHECK(c.acknowledge_fragment_hold(geometry)==Outcome::Accepted);
    installation={};installation.reservation=token;installation.mass=candidate.capture.mass;
    auto& observed=installation.observation;
    observed.resource={rid,2000,7,token.generation};observed.transaction=token.transaction;
    observed.reservation_generation=token.generation;observed.component_digest=candidate.capture.component_digest;
    observed.geometry_revision=kMicrofragmentGeometryRevision;observed.completed_tick=tick;
    observed.pose_serial=1;observed.x=candidate.proposed_pose.x;observed.y=candidate.proposed_pose.y;
    observed.rotation=candidate.proposed_pose.rotation;observed.vx=candidate.proposed_pose.vx;
    observed.vy=candidate.proposed_pose.vy;observed.angular_velocity=candidate.proposed_pose.angular_velocity;
    observed.sleeping=true;
    CHECK(microfragment_detail::cover(candidate.capture,installation.shapes,installation.shape_count)==Outcome::Accepted);
    const auto admitted=c.admit_microfragment(installation);CHECK(admitted==Outcome::Accepted);
    return admitted==Outcome::Accepted;
}

void m5_renaissance_roster_retirement_and_continuing_cut(double resting_y_offset=0.) {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,256,256};
    owner.reserve_region({-32,-32,320,320});owner.reserve_temperature_region({-32,-32,320,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,256};
    config.limits.max_shards=16;config.limits.max_area=16384;config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(owner,config);std::array<Handle,6> parents{};
    for (int n=0;n<16;++n) for (int y=0;y<3;++y) for (int x=0;x<(n<6?11:3);++x)
        CHECK(c.edit(8+(n%8)*29+x,8+(n/8)*30+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    for (int n=0;n<16;++n) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        if (n<6) parents[n]=prepared.shard;
    }
    CHECK(c.m4_owner_readback().active_count==16);
    const auto cut=[&](Handle parent,bool continuing) {
        const auto* shard=c.registry().find(parent);const auto bounds=shard->bounds();
        const auto* physical=CoordinatorTestAccess::body(c,parent);std::vector<ShardEditRequest> requests;
        const auto cut_x=bounds.width/2;
        for (int y=0;y<3;++y) {
            const auto at=static_cast<std::uint32_t>((8+y-bounds.y)*bounds.width+cut_x);
            requests.push_back({parent,c.next_transaction(),physical->body_generation,shard->geometry().revision,
                physical->pose.pose_serial,shard->material_revision(),at,shard->schedule(at).incarnation,shard->payload(at)});
        }
        BatchEditResult changed;
        if (continuing) {
            std::vector<MicrofragmentObservation> cohort;
            for (const auto& micro:c.registry().microfragments()) if (micro.active) cohort.push_back(micro.observation);
            auto incomplete=cohort;incomplete.pop_back();
            // A completed native tick expires transient occupancy. Republish
            // the completed cohort before further authoring, as the owner does.
            CHECK(c.act_on_shard_batch_with_micro(requests,incomplete).result.outcome==Outcome::Fenced);
            CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
            CHECK(c.act_on_shard_batch_with_micro(requests,incomplete).result.outcome==Outcome::Stale);
            changed=c.act_on_shard_batch_with_micro(requests,cohort);
        } else changed=c.act_on_shard_batch(requests,ShardAction::Erase);
        CHECK(changed.result.outcome==Outcome::Accepted && changed.stats.changed_cells==3);
        install_geometry(c);CHECK(shard->geometry().islands==2);return changed.result.outcome==Outcome::Accepted;
    };
    for (int n=0;n<5;++n) if (!cut(parents[n],false)) return;
    // Native hard support is placed AFTER ordinary promotion, so it remains
    // actual World material and never joins the coherent body inventory.
    for (int x=8;x<8+6*29;++x) CHECK(c.edit(x,11,{Material::Wall}).outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    auto total=owned_population(c,Material::RedBrick);
    std::array<MicrofragmentInstallation,4> installed{};
    for (std::uint32_t slot=0;slot<4;++slot) {
        if (!admit_renaissance_micro(c,parents[slot],1000+slot,installed[slot])) return;
        CHECK(installed[slot].reservation.micro_slot==slot);
        CHECK(c.registry().microfragment_count()==slot+1 && c.m4_owner_readback().active_count==16);
        CHECK(owned_population(c,Material::RedBrick)==total);check_population_balance(c);
    }
    FragmentReservation exhausted;
    CHECK(c.prepare_microfragment_hold(parents[4],exhausted)==Outcome::Capacity);
    CHECK(c.registry().fragment_hold().inventory().empty());
    std::vector<MicrofragmentObservation> cohort;
    for (const auto& micro:c.registry().microfragments()) {
        auto next=micro.observation;++next.physics_step;++next.pose_serial;
        if (next.resource==installed[0].observation.resource) next.y+=resting_y_offset;
        cohort.push_back(next);
    }
    auto poses=next_poses(c);auto bad=cohort;bad.pop_back();
    CHECK(c.accept_motion_with_micro(poses,bad).outcome==Outcome::Stale);
    bad=cohort;bad[1]=bad[0];CHECK(c.accept_motion_with_micro(poses,bad).outcome==Outcome::Stale);
    bad=cohort;++bad[2].resource.destination_generation;
    CHECK(c.accept_motion_with_micro(poses,bad).outcome==Outcome::Stale);
    std::reverse(cohort.begin(),cohort.end());
    CHECK(c.accept_motion_with_micro(poses,cohort).outcome==Outcome::Accepted);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(c.registry().microfragment_count()==4 && owned_population(c,Material::RedBrick)==total);
    if (!cut(parents[5],true)) return;
    total-=3;CHECK(owned_population(c,Material::RedBrick)==total);check_population_balance(c);
    const auto old_resource=c.registry().microfragments()[0].observation.resource;
    // Native-only controlled support projection: exact grid and a 1/1024-cell
    // resting penetration use identical matter and physical-receipt scope.
    const auto& first_micro=c.registry().microfragments()[0];
    const auto& lower_atom=first_micro.capture.atoms.back();
    const auto support_x=static_cast<std::int64_t>(std::llround(first_micro.observation.x))+
        lower_atom.local_index%first_micro.capture.bounds.width;
    const auto support_y=static_cast<std::int64_t>(std::llround(first_micro.observation.y))+
        lower_atom.local_index/first_micro.capture.bounds.width+1;
    const auto own_support=c.inspect_microfragment_support(0,support_x,support_y);
    CHECK(own_support.valid && own_support.composition_current && own_support.resident && own_support.hard);
    CHECK(!own_support.immutable && !own_support.full && !own_support.other_compact && !own_support.pending);
    CHECK(own_support.occupancy_id==(resting_y_offset>0. ? own_support.retiring_occupancy_id : 0));
    const auto& other_micro=c.registry().microfragments()[1];const auto& other_atom=other_micro.capture.atoms.front();
    const auto other_x=static_cast<std::int64_t>(other_micro.observation.x)+other_atom.local_index%other_micro.capture.bounds.width;
    const auto other_y=static_cast<std::int64_t>(other_micro.observation.y)+other_atom.local_index/other_micro.capture.bounds.width;
    CHECK(c.inspect_microfragment_support(0,other_x,other_y).other_compact);
    const auto* retained=c.registry().find(parents[0]);const auto* retained_body=CoordinatorTestAccess::body(c,parents[0]);
    bool full_seen=false;
    for (std::uint32_t at=0;at<retained->area();++at) if (retained->occupied(at)) {
        full_seen=c.inspect_microfragment_support(0,
            static_cast<std::int64_t>(retained_body->pose.x)+at%retained->bounds().width,
            static_cast<std::int64_t>(retained_body->pose.y)+at/retained->bounds().width).full;
        break;
    }
    CHECK(full_seen);
    MicrofragmentRetirementReservation retirement;
    const std::array<World::TransientCompositionCell,1> foreign_support{{{support_x,support_y,1}}};
    CHECK(c.set_immutable_occupancy(foreign_support).outcome==Outcome::Accepted);
    CHECK(c.inspect_microfragment_support(0,support_x,support_y).immutable);
    CHECK(c.prepare_microfragment_retirement(0,old_resource.destination_generation,retirement)==Outcome::Unsupported);
    CHECK(!c.paused() && c.registry().microfragment_count()==4 && owned_population(c,Material::RedBrick)==total);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.prepare_microfragment_retirement(0,old_resource.destination_generation+1,retirement)==Outcome::Stale);
    CHECK(c.prepare_microfragment_retirement(0,old_resource.destination_generation,retirement)==Outcome::Accepted);
    CHECK(c.paused() && std::abs(retirement.maximum_projection_residual-resting_y_offset)<1e-12);
    CHECK(retirement.maximum_projection_residual<=kMicrofragmentRetirementMaxResidual);
    CHECK(c.cancel_microfragment_retirement(retirement)==Outcome::Cancelled);
    CHECK(c.prepare_microfragment_retirement(0,old_resource.destination_generation,retirement)==Outcome::Accepted);
    MicrofragmentRetirementProgress progress;
    CHECK(c.acknowledge_microfragment_retirement(retirement,old_resource)==Outcome::Stale);
    CHECK(c.advance_microfragment_retirement(retirement,0,2,progress)==Outcome::Accepted);
    CHECK(progress.credited_before==0 && progress.credited_after==2 && progress.total_atoms==15);
    CHECK(c.registry().microfragments()[0].inventory().size()==13 && world_population(c,Material::RedBrick)==2);
    for (const auto& atom:c.registry().microfragments()[0].capture.atoms)
        CHECK(owner.transient_obstacle_at(retirement.projected_x+atom.local_index%first_micro.capture.bounds.width,
            retirement.projected_y+atom.local_index/first_micro.capture.bounds.width)==0);
    CHECK(owner.transient_obstacle_at(other_x,other_y)!=0);
    const auto support_after_credit=c.inspect_microfragment_support(0,support_x,support_y);
    CHECK(support_after_credit.valid && support_after_credit.hard && support_after_credit.occupancy_id==0);
    CHECK(owned_population(c,Material::RedBrick)==total);check_population_balance(c);
    CHECK(c.cancel_microfragment_retirement(retirement)==Outcome::Fenced);
    CHECK(c.advance_microfragment_retirement(retirement,0,2,progress)==Outcome::Stale);
    CHECK(c.advance_microfragment_retirement(retirement,2,64,progress)==Outcome::Accepted);
    CHECK(progress.credited_after==15 && progress.stage==MicrofragmentRetirementStage::WorldCommitted);
    CHECK(c.registry().microfragment_count()==4 && c.registry().microfragments()[0].inventory().empty());
    CHECK(world_population(c,Material::RedBrick)==15 && owned_population(c,Material::RedBrick)==total);
    CHECK(c.prepare_microfragment_hold(parents[4],exhausted)==Outcome::Capacity);
    CHECK(c.acknowledge_microfragment_retirement_terrain(retirement,{})==Outcome::Stale);
    const auto terrain=c.microfragment_retirement_terrain();CHECK(!terrain.empty());
    CHECK(c.acknowledge_microfragment_retirement_terrain(retirement,terrain)==Outcome::Accepted);
    CHECK(c.registry().microfragment_count()==4 && c.paused());
    auto wrong_resource=old_resource;++wrong_resource.resource_id;
    CHECK(c.acknowledge_microfragment_retirement(retirement,wrong_resource)==Outcome::Stale);
    CHECK(c.acknowledge_microfragment_retirement(retirement,old_resource)==Outcome::Accepted);
    CHECK(c.acknowledge_microfragment_retirement(retirement,old_resource)==Outcome::Accepted);
    CHECK(c.registry().microfragment_count()==3 && !c.paused());
    MicrofragmentInstallation reused;
    if (!admit_renaissance_micro(c,parents[5],1010,reused)) return;
    CHECK(reused.reservation.micro_slot==0 && reused.observation.resource.destination_generation>old_resource.destination_generation);
    CHECK(c.acknowledge_microfragment_retirement(retirement,old_resource)==Outcome::Stale);
    CHECK(c.advance_microfragment_retirement(retirement,15,1,progress)==Outcome::Stale);
    CHECK(c.registry().microfragment_count()==4 && c.m4_owner_readback().active_count==16);
    CHECK(owned_population(c,Material::RedBrick)==total);check_population_balance(c);
    std::printf("M5_RENAISSANCE_NATIVE slots=4 compact_atoms=60 native_retired=15 continuing_cuts=1 live_reuses=1 resting_y_offset=%.12g physical_receipts=SYNTHETIC\n",resting_y_offset);
}
