// These are synthetic physical acknowledgements for native ownership tests.
// The separate Godot compact-recut witness requires actual selected RIDs.
void m5_microfragment_split_custody() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=128;wc.maximum_chunk_count=512;wc.active_chunk_capacity=512;wc.active_core_capacity=512;
    World owner(wc);const RectI64 domain{0,0,512,256};
    owner.reserve_region({-32,-32,576,320});owner.reserve_temperature_region({-32,-32,576,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,512,256};config.limits.max_shards=16;
    config.limits.max_area=16384;config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(owner,config);
    for (int y=40;y<48;++y) for (int x=30;x<40;++x)
        CHECK(c.edit(x,y,{Material::RedBrick}).outcome==Outcome::Accepted);
    for (int x=40;x<70;++x) CHECK(c.edit(x,40,{Material::RedBrick}).outcome==Outcome::Accepted);
    for (int n=0;n<15;++n) for (int y=0;y<3;++y) for (int x=0;x<3;++x)
        CHECK(c.edit(100+24*n+x,180+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    Handle parent{};
    for (int n=0;n<16;++n) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        if (c.registry().find(prepared.shard)->bounds().width>20) parent=prepared.shard;
    }
    auto* physical=CoordinatorTestAccess::body(c,parent);const auto* shard=c.registry().find(parent);
    CHECK(physical&&shard);if (!physical||!shard) return;
    const auto bounds=shard->bounds();const auto at=static_cast<std::uint32_t>((40-bounds.y)*bounds.width+54-bounds.x);
    const ShardEditRequest cut{parent,c.next_transaction(),physical->body_generation,
        shard->geometry().revision,physical->pose.pose_serial,shard->material_revision(),at,
        shard->schedule(at).incarnation,shard->payload(at)};
    CHECK(c.erase_shard(cut).outcome==Outcome::Accepted);install_geometry(c);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentCandidate candidate;CHECK(c.inspect_fragment(parent,candidate)==Outcome::Accepted);
    CHECK(candidate.capture.atoms.size()==15);if (candidate.capture.atoms.size()!=15) return;
    FragmentReservation token;CHECK(c.prepare_microfragment_hold(parent,token)==Outcome::Accepted);
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,1,owner.completed_tick_index(),
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    auto pose=physical->pose;pose.geometry_revision=shard->geometry().revision;
    FragmentPhysicalReceipt geometry{token,FragmentPhysicalKind::SourceGeometryInstalled,1,owner.completed_tick_index(),
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,pose};
    CHECK(c.acknowledge_fragment_hold(geometry)==Outcome::Accepted);
    MicrofragmentInstallation admitted;admitted.reservation=token;admitted.mass=candidate.capture.mass;
    auto& observation=admitted.observation;observation.resource={1000,2000,7,token.generation};
    observation.transaction=token.transaction;observation.reservation_generation=token.generation;
    observation.component_digest=candidate.capture.component_digest;observation.geometry_revision=kMicrofragmentGeometryRevision;
    observation.completed_tick=owner.completed_tick_index();observation.pose_serial=1;
    observation.x=candidate.proposed_pose.x;observation.y=candidate.proposed_pose.y;
    CHECK(microfragment_detail::cover(candidate.capture,admitted.shapes,admitted.shape_count)==Outcome::Accepted);
    CHECK(c.admit_microfragment(admitted)==Outcome::Accepted);
    for (int step=0;step<3;++step) {
        auto full=next_poses(c);++observation.physics_step;++observation.pose_serial;
        observation.completed_tick=owner.completed_tick_index();observation.x+=2.;observation.rotation+=.01;
        observation.vx=2.;observation.vy=-1.;observation.angular_velocity=.75;
        CHECK(c.accept_motion_with_micro(full,observation).outcome==Outcome::Accepted);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
        (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    }
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    std::vector<PoseSample> full;
    for (const auto& body:c.m4_owner_readback().bodies) if (body.has_body) full.push_back(body.pose);
    auto* sleeping_peer=CoordinatorTestAccess::body(c,full.back().shard);
    sleeping_peer->pose.sleeping=true;full.back().sleeping=true;
    std::array<MicrofragmentObservation,1> compact{observation};
    const auto original=c.registry().microfragments()[0].capture;
    const auto removed=original.atoms[7];const auto before=owned_population(c,Material::RedBrick);
    const auto prepare=[&](const MicrofragmentObservation& expected,const FragmentAtom& atom,
            std::span<const PoseSample> cohort,std::span<const MicrofragmentObservation> pieces) {
        return c.prepare_microfragment_split(0,expected,atom.local_index,atom.schedule.incarnation,atom.payload,cohort,pieces);
    };
    auto wrong=observation;++wrong.resource.destination_generation;
    CHECK(prepare(wrong,removed,full,compact)==Outcome::Stale);
    auto stale=removed;++stale.schedule.incarnation;CHECK(prepare(observation,stale,full,compact)==Outcome::Stale);
    CHECK(prepare(observation,original.atoms.front(),full,compact)==Outcome::Unsupported);
    CHECK(prepare(observation,removed,{},compact)==Outcome::Stale);
    CHECK(prepare(observation,removed,full,{})==Outcome::Stale);
    CHECK(!c.paused()&&owned_population(c,Material::RedBrick)==before);
    CHECK(prepare(observation,removed,full,compact)==Outcome::Accepted);
    const auto cancelled=c.microfragment_split_plan().transaction;
    CHECK(c.paused()&&c.registry().microfragment_count()==1&&owned_population(c,Material::RedBrick)==before);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(c.edit(250,100,{Material::RedBrick}).outcome==Outcome::Fenced);
    CHECK(c.prepare_next().outcome!=Outcome::Accepted);
    CHECK(c.accept_motion(full).outcome==Outcome::Fenced);
    CHECK(c.cancel_microfragment_split(cancelled)==Outcome::Cancelled&&!c.paused());
    CHECK(prepare(observation,removed,full,compact)==Outcome::Accepted);
    const auto plan=c.microfragment_split_plan();CHECK(plan.transaction>cancelled);
    CHECK(plan.source.completed_tick+1==plan.completed_native_tick);
    CHECK(c.freeze_microfragment_split(cancelled)==Outcome::Stale);
    CHECK(c.freeze_microfragment_split(plan.transaction)==Outcome::Accepted);
    CHECK(c.cancel_microfragment_split(plan.transaction)==Outcome::Stale);
    std::array<MicrofragmentInstallation,2> children{};
    for (std::size_t i=0;i<2;++i) {
        const auto& child=plan.children[i];auto& install=children[i];
        install.reservation=child.reservation;install.observation=child.proposed;
        install.observation.resource.resource_id=2001+i;install.mass=child.capture.mass;
        CHECK(microfragment_detail::cover(child.capture,install.shapes,install.shape_count)==Outcome::Accepted);
        CHECK(child.capture.atoms.size()==7&&child.capture.bounds==original.bounds);
        CHECK(child.proposed.x==observation.x&&child.proposed.y==observation.y&&child.proposed.rotation==observation.rotation);
        for (const auto& atom:child.capture.atoms) {
            const auto prior=std::find_if(original.atoms.begin(),original.atoms.end(),[&](const auto& value){return value.source_index==atom.source_index;});
            CHECK(prior!=original.atoms.end()&&prior->local_index==atom.local_index&&prior->payload==atom.payload&&prior->role==atom.role&&
                prior->schedule.incarnation==atom.schedule.incarnation&&prior->schedule.birth_tick==atom.schedule.birth_tick&&
                prior->schedule.next_due_tick==atom.schedule.next_due_tick);
        }
    }
    auto corrupt=children;corrupt[1].mass.mass+=1;
    CHECK(c.commit_microfragment_split(plan.transaction,corrupt)==Outcome::Stale);
    corrupt=children;corrupt[1].observation.x+=1e-8;
    CHECK(c.commit_microfragment_split(plan.transaction,corrupt)==Outcome::Stale);
    CHECK(owned_population(c,Material::RedBrick)==before&&c.registry().microfragment_count()==1);
    CHECK(c.commit_microfragment_split(plan.transaction,children)==Outcome::Accepted);
    CHECK(c.registry().microfragment_count()==2&&c.registry().microfragments()[1].inventory().size()==7&&
        c.registry().microfragments()[2].inventory().size()==7&&c.paused());
    CHECK(!c.registry().microfragments()[0].active&&c.registry().microfragments()[0].retirement_pending);
    CHECK(owned_population(c,Material::RedBrick)==before-1);
    CHECK(c.accounting().authored_destroyed[static_cast<std::uint8_t>(Material::RedBrick)]==2);
    CHECK(c.commit_microfragment_split(plan.transaction,children)==Outcome::Stale);
    CHECK(owned_population(c,Material::RedBrick)==before-1);
    auto wrong_resource=plan.source.resource;++wrong_resource.destination_generation;
    CHECK(c.acknowledge_microfragment_split(plan.transaction,wrong_resource,true)==Outcome::Stale);
    CHECK(sleeping_peer->pose.sleeping);
    CHECK(c.acknowledge_microfragment_split(plan.transaction,plan.source.resource,true)==Outcome::Accepted);
    auto awake=full.back();awake.sleeping=false;
    CHECK(sleeping_peer->pose==awake);
    CHECK(!c.paused()&&!c.registry().microfragments()[0].retirement_pending);
    check_population_balance(c);
    std::printf("M5_MICRO_SPLIT_NATIVE original=15 children=7,7 sink=1 coherent_roster=16 physical_receipts=SYNTHETIC\n");
}
