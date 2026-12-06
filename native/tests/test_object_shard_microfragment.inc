// Focused native ownership/control tests. ALL physical receipts below are
// synthetic test values; these tests do not satisfy the actual-engine G5 gate.
void m5_microfragment_canonical_capacity_retains_source() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator c(owner,small_config());
    // A 32-cell comb has 17 canonical row rectangles but 16 transposed ones.
    // The larger retained island keeps the comb as the detached candidate.
    for (int x=0;x<16;++x) {
        CHECK(c.edit(8+x,9,{Material::RedBrick}).outcome==Outcome::Accepted);
        CHECK(c.edit(8+x,(x%2?10:8),{Material::RedBrick}).outcome==Outcome::Accepted);
    }
    CHECK(c.edit(24,9,{Material::RedBrick}).outcome==Outcome::Accepted);
    for (int y=0;y<8;++y) for (int x=0;x<8;++x)
        CHECK(c.edit(25+x,8+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
    const auto* source=c.registry().find(prepared.shard);CHECK(source!=nullptr);if (!source) return;
    const auto bounds=source->bounds();
    const auto cut=static_cast<std::uint32_t>((9-bounds.y)*bounds.width+24-bounds.x);
    const auto* physical=CoordinatorTestAccess::body(c,prepared.shard);
    const ShardEditRequest request{prepared.shard,c.next_transaction(),physical->body_generation,
        source->geometry().revision,physical->pose.pose_serial,source->material_revision(),cut,
        source->schedule(cut).incarnation,source->payload(cut)};
    CHECK(c.erase_shard(request).outcome==Outcome::Accepted);install_geometry(c);
    CHECK(source->geometry().islands==2);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentCandidate candidate;CHECK(c.inspect_fragment(prepared.shard,candidate)==Outcome::Accepted);
    CHECK(candidate.capture.atoms.size()==32);
    std::array<Rect,kMicrofragmentShapes> shapes{};std::uint32_t count{};
    CHECK(microfragment_detail::row_run_cover(candidate.capture,shapes,count)==Outcome::Capacity);
    CHECK(microfragment_detail::cover(candidate.capture,shapes,count)==Outcome::Accepted && count==16);
    const auto population=owned_population(c,Material::RedBrick);
    const auto payload=source->payload_digest(),geometry=source->geometry().revision;
    const auto transaction=c.next_transaction(),tick=owner.completed_tick_index();
    const auto pose=physical->pose;
    FragmentReservation refused;CHECK(c.prepare_microfragment_hold(prepared.shard,refused)==Outcome::Capacity);
    CHECK(!c.paused() && c.registry().fragment_hold().inventory().empty() && !c.registry().microfragment_count());
    CHECK(c.next_transaction()==transaction && owner.completed_tick_index()==tick);
    CHECK(source->payload_digest()==payload && source->geometry().revision==geometry && physical->pose==pose);
    CHECK(owned_population(c,Material::RedBrick)==population && population==96);
    CHECK(c.m4_owner_readback().active_count==1 && source->owns_inventory());
    std::printf("M5_CANONICAL_COMPACT_CAPACITY cells=32 canonical=REFUSED alternate=16 source_atoms=96 custody=PRESERVED physical_receipts=SYNTHETIC\n");
}

void m5_microfragment_single_slot_custody() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,256,256};
    owner.reserve_region({-32,-32,320,320});owner.reserve_temperature_region({-32,-32,320,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,256};
    config.limits.max_shards=16;config.limits.max_area=16384;
    config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(owner,config);
    for (int n=0;n<16;++n) for (int y=0;y<3;++y) for (int x=0;x<(n<2?11:3);++x)
        CHECK(c.edit(8+(n%8)*29+x,8+(n/8)*30+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    std::array<Handle,2> parents{};
    for (int n=0;n<16;++n) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        if (n<2) parents[n]=prepared.shard;
    }
    CHECK(c.m4_owner_readback().active_count==16);
    for (const auto parent:parents) {
        const auto* shard=c.registry().find(parent);CHECK(shard!=nullptr);if (!shard) return;
        const auto bounds=shard->bounds();
        const auto cut_x=bounds.x+bounds.width/2;
        for (int y=0;y<3;++y) {
            const auto at=static_cast<std::uint32_t>((8+y-bounds.y)*bounds.width+cut_x-bounds.x);
            const auto* physical=CoordinatorTestAccess::body(c,parent);
            const ShardEditRequest cut{parent,c.next_transaction(),physical->body_generation,
                shard->geometry().revision,physical->pose.pose_serial,shard->material_revision(),at,
                shard->schedule(at).incarnation,shard->payload(at)};
            CHECK(c.erase_shard(cut).outcome==Outcome::Accepted);install_geometry(c);
        }
        CHECK(shard->geometry().islands==2);
    }
    CHECK(c.prepare_next().outcome!=Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentCandidate candidate;
    CHECK(c.inspect_fragment(parents[0],candidate)==Outcome::Accepted);
    CHECK(candidate.capture.atoms.size()==15);
    if (candidate.capture.atoms.size()!=15) return;
    const auto total=owned_population(c,Material::RedBrick);
    const auto registry_total=c.registry().inventory_counts().total();
    const auto tick=owner.completed_tick_index();
    using Cell=World::TransientCompositionCell;
    const std::array<Cell,1> occupied_id{{{230,230,Coordinator::kMicrofragmentBodyId}}};
    CHECK(c.set_immutable_occupancy(occupied_id).outcome==Outcome::Accepted);
    FragmentReservation token;
    CHECK(c.prepare_microfragment_hold(parents[0],token)==Outcome::Capacity);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.edit(230,230,{Material::Acid}).outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.prepare_microfragment_hold(parents[0],token)==Outcome::Unsupported);
    CHECK(c.edit(230,230,{Material::Empty}).outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentReservation cancelled;
    CHECK(c.prepare_microfragment_hold(parents[0],cancelled)==Outcome::Accepted);
    CHECK(cancelled.destination==FragmentDestination::Microfragment);
    CHECK(c.registry().fragment_hold().inventory().empty());
    CHECK(!c.registry().microfragment().active && c.paused());
    CHECK(c.cancel_fragment_hold(cancelled)==Outcome::Cancelled);
    CHECK(c.prepare_microfragment_hold(parents[0],token)==Outcome::Accepted);
    CHECK(token.generation>cancelled.generation);
    const auto* parent=c.registry().find(parents[0]);
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,1,tick,
        parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,candidate.parent_pose};
    auto stale=frozen;stale.reservation=cancelled;
    CHECK(c.acknowledge_fragment_hold(stale)==Outcome::Stale);
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().inventory().size()==15);
    CHECK(c.registry().microfragment().inventory().empty());
    CHECK(owned_population(c,Material::RedBrick)==total);
    CHECK(c.cancel_fragment_hold(token)==Outcome::Fenced);
    auto parent_pose=CoordinatorTestAccess::body(c,parents[0])->pose;
    parent_pose.geometry_revision=parent->geometry().revision;
    FragmentPhysicalReceipt geometry{token,FragmentPhysicalKind::SourceGeometryInstalled,1,tick,
        parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,parent_pose};
    CHECK(c.acknowledge_fragment_hold(geometry)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Complete && c.paused());
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    MicrofragmentInstallation installation;
    installation.reservation=token;
    auto& observed=installation.observation;
    observed.resource={1000,2000,7,token.generation};
    observed.transaction=token.transaction;observed.reservation_generation=token.generation;
    observed.component_digest=candidate.capture.component_digest;
    observed.geometry_revision=kMicrofragmentGeometryRevision;
    observed.completed_tick=tick;observed.physics_step=0;observed.pose_serial=1;
    observed.x=candidate.proposed_pose.x;observed.y=candidate.proposed_pose.y;
    observed.rotation=candidate.proposed_pose.rotation;
    observed.vx=candidate.proposed_pose.vx;observed.vy=candidate.proposed_pose.vy;
    observed.angular_velocity=candidate.proposed_pose.angular_velocity;
    installation.mass=candidate.capture.mass;
    CHECK(microfragment_detail::cover(candidate.capture,installation.shapes,installation.shape_count)==Outcome::Accepted);
    CHECK(microfragment_detail::exact_geometry(candidate.capture,installation));
    auto bad=installation;bad.observation.component_digest^=1;
    CHECK(c.admit_microfragment(bad)==Outcome::Invalid);
    bad=installation;bad.mass.mass+=1;
    CHECK(c.admit_microfragment(bad)==Outcome::Invalid);
    bad=installation;++bad.shapes[0].width;
    CHECK(c.admit_microfragment(bad)==Outcome::Invalid);
    bad=installation;bad.observation.resource.resource_id=1;
    CHECK(c.admit_microfragment(bad)==Outcome::Invalid);
    bad=installation;++bad.observation.resource.destination_generation;
    CHECK(c.admit_microfragment(bad)==Outcome::Invalid);
    CHECK(c.registry().fragment_hold().inventory().size()==15 && c.paused());
    CHECK(!c.registry().microfragment().active);
    CHECK(c.admit_microfragment(installation)==Outcome::Accepted);
    const auto& micro=c.registry().microfragment();
    CHECK(micro.active && micro.inventory().size()==15 && !micro.quarantined);
    const auto captured_due=micro.inventory().front().schedule.next_due_tick;
    CHECK(captured_due==tick+1);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty);
    CHECK(c.registry().fragment_hold().inventory().empty());
    CHECK(!c.paused() && c.m4_owner_readback().active_count==16);
    CHECK(c.registry().inventory_counts().total()==registry_total);
    CHECK(owned_population(c,Material::RedBrick)==total);
    CHECK(c.snapshot(false).microfragment==&micro);
    CHECK(c.admit_microfragment(installation)==Outcome::Accepted);
    CHECK(micro.inventory().size()==15);
    for (std::size_t i=0;i<micro.inventory().size();++i) {
        const auto& a=micro.inventory()[i];const auto& b=candidate.capture.atoms[i];
        CHECK(a.source_index==b.source_index && a.local_index==b.local_index && a.payload==b.payload &&
            a.role==b.role && a.schedule.incarnation==b.schedule.incarnation &&
            a.schedule.birth_tick==b.schedule.birth_tick && a.schedule.next_due_tick==b.schedule.next_due_tick);
    }
    const auto& first=micro.inventory()[0];
    const auto mx=static_cast<std::int64_t>(observed.x)+first.local_index%candidate.capture.bounds.width;
    const auto my=static_cast<std::int64_t>(observed.y)+first.local_index/candidate.capture.bounds.width;
    CHECK(owner.transient_obstacle_at(mx,my)==Coordinator::kMicrofragmentBodyId);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(mx,my)==Coordinator::kMicrofragmentBodyId);
    CHECK(c.set_immutable_occupancy(occupied_id).outcome==Outcome::Capacity);
    CHECK(c.edit(240,240,{Material::Acid}).outcome==Outcome::Fenced);
    CHECK(!c.can_detach());
    FragmentReservation other;
    // Renaissance successor: the second exact compact reservation is now
    // independently available; cancellation preserves the historical specimen.
    CHECK(c.prepare_microfragment_hold(parents[1],other)==Outcome::Accepted);
    CHECK(other.micro_slot==1 && c.registry().microfragment_count()==1);
    CHECK(c.cancel_fragment_hold(other)==Outcome::Cancelled);
    CHECK(c.prepare_fragment_hold(parents[1],other)==Outcome::Accepted);
    CHECK(c.cancel_fragment_hold(other)==Outcome::Cancelled);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    const auto observe=[&](const MicrofragmentObservation& value) {
        std::vector<PoseSample> cohort;
        for (const auto& body:c.m4_owner_readback().bodies) if (body.has_body) {
            auto pose=body.pose;++pose.pose_serial;cohort.push_back(pose);
        }
        return c.accept_motion_with_micro(cohort,value).outcome;
    };
    CHECK(c.accept_motion({}).outcome==Outcome::Fenced);
    auto motion=observed;
    ++motion.physics_step;++motion.pose_serial;motion.x+=.25;motion.rotation+=.025;
    auto wrong=motion;++wrong.resource.owner_generation;
    CHECK(observe(wrong)==Outcome::Stale);
    CHECK(observe(motion)==Outcome::Accepted);
    CHECK(observe(motion)==Outcome::Stale);
    CHECK(micro.segments_since_tick==1);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(micro.completed_native_tick==tick+1 && !micro.segments_since_tick);
    // Compact retains the captured clock: this inert domain has no scheduled
    // chemistry. Full bodies service the due no-op once and then mark Never.
    for (const auto& atom:micro.inventory()) CHECK(atom.schedule.next_due_tick==captured_due);
    for (const auto& full:c.registry().shards()) if (full.owns_inventory())
        for (std::size_t at=0;at<full.area();++at) if (full.occupied(at)) {
            CHECK((full.payload(at)==Payload{Material::RedBrick,0,0,200}));
            CHECK(full.schedule(at).next_due_tick==UINT64_MAX);
        }
    CHECK(c.admit_microfragment(installation)==Outcome::Stale);
    check_population_balance(c);
    for (const unsigned segments:{1U,2U,4U,8U,16U}) {
        const auto before_tick=owner.completed_tick_index();
        for (unsigned i=0;i<segments;++i) {
            ++motion.physics_step;++motion.pose_serial;motion.completed_tick=before_tick;
            motion.x+=.01;
            CHECK(observe(motion)==Outcome::Accepted);
        }
        CHECK(micro.segments_since_tick==segments);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
        (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        CHECK(owner.completed_tick_index()==before_tick+1 && micro.completed_native_tick==before_tick+1);
        CHECK(owned_population(c,Material::RedBrick)==total && c.m4_owner_readback().active_count==16);
        for (std::size_t at=0;at<micro.inventory().size();++at) {
            const auto& actual=micro.inventory()[at];const auto& captured=candidate.capture.atoms[at];
            CHECK(actual.payload==captured.payload && actual.schedule.incarnation==captured.schedule.incarnation &&
                actual.schedule.birth_tick==captured.schedule.birth_tick && actual.schedule.next_due_tick==captured.schedule.next_due_tick);
        }
        check_population_balance(c);
    }
    // A real unmediated native mutation is refused BEFORE the next material
    // law tick; no unsupported Acid/micro chemistry is silently suppressed.
    CHECK(owner.set_cell_state(240,240,Material::Acid,0,0));
    ++motion.physics_step;++motion.pose_serial;motion.completed_tick=owner.completed_tick_index();
    CHECK(observe(motion)==Outcome::Accepted);
    const auto held_tick=owner.completed_tick_index();
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(owner.completed_tick_index()==held_tick && micro.inventory().size()==15);
    CHECK(owner.set_cell_state(240,240,Material::Empty,0,0));
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    // A valid actually consumed micro sample with a missing full-body cohort
    // cannot install intermediate stale geometry or retry physical time.
    ++motion.physics_step;++motion.pose_serial;motion.x+=.01;
    CHECK(c.accept_motion_with_micro({},motion).outcome==Outcome::Quarantined);
    CHECK(micro.observation==motion && micro.rejected_observation==motion);
    CHECK(micro.active && micro.quarantined && micro.inventory().size()==15 && c.paused());
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(c.registry().inventory_counts().total()==registry_total);
    Counts disposed;
    auto& storage=CoordinatorTestAccess::registry(c);
    CHECK(storage.reset(storage.session()+1,storage.world_incarnation()+1,disposed)==Outcome::Accepted);
    CHECK(disposed.total()==registry_total && storage.inventory_counts().total()==0 &&
        storage.microfragment().inventory().empty());
    std::printf("M5_MICROFRAGMENT_NATIVE slot=1 atoms=15 coherent_roster=16 completed_intervals=6 physical_receipts=SYNTHETIC\n");
}

