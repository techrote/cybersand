// Real World/Registry custody, with explicitly synthetic selected-owner value
// receipts. Actual terrain/resource readback is independently engine-qualified.
void m5_native_edit_with_completed_compact(int interruption) {
    const auto starting_checks=checks,starting_failures=failures;
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,256,256};
    owner.reserve_region({-32,-32,320,320});owner.reserve_temperature_region({-32,-32,320,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,256};
    Coordinator c(owner,config);std::array<Handle,2> parents{};
    for (int parent=0;parent<2;++parent) for (int y=0;y<3;++y) for (int x=0;x<11;++x)
        CHECK(c.edit(8+parent*40+x,8+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    for (auto& parent:parents) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        parent=prepared.shard;
    }
    for (const auto parent:parents) {
        const auto* shard=c.registry().find(parent);const auto bounds=shard->bounds();
        std::vector<ShardEditRequest> cut;
        const auto* physical=CoordinatorTestAccess::body(c,parent);
        for (int y=8;y<11;++y) {
            const auto at=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+bounds.width/2);
            cut.push_back({parent,c.next_transaction(),physical->body_generation,shard->geometry().revision,
                physical->pose.pose_serial,shard->material_revision(),at,shard->schedule(at).incarnation,shard->payload(at)});
        }
        CHECK(c.act_on_shard_batch(cut,ShardAction::Erase).result.outcome==Outcome::Accepted);
        install_geometry(c);CHECK(shard->geometry().islands==2);
    }
    CHECK(c.edit(160,160,{Material::Wall}).outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    MicrofragmentInstallation installed;
    if (!admit_renaissance_micro(c,parents[0],12000,installed)) return;
    CHECK(c.registry().microfragment_count()==1 && c.m4_owner_readback().active_count==2);
    const auto tick=owner.completed_tick_index(),brick=owned_population(c,Material::RedBrick);
    const auto coherent=c.registry().inventory_counts().total();
    std::vector<PoseSample> poses;
    for (const auto& body:c.m4_owner_readback().bodies) if (body.has_body) poses.push_back(body.pose);
    const std::array<MicrofragmentObservation,1> micro{{c.registry().microfragment().observation}};
    const auto target=[&](std::int64_t x,std::int64_t y,Payload replacement) {
        return NativeEditTarget{x,y,c.inspect_world(x,y),replacement,c.world_witness(x,y)};
    };
    const std::array<NativeEditTarget,3> targets{{
        target(211,210,{Material::Wall}),target(160,160,{}),target(210,210,{Material::RedBrick})}};
    const auto frontier=c.native_edit_frontier();
    NativeEditReservation reservation;NativeEditProgress progress;
    const auto commit=[&](std::span<const NativeEditTarget> values) {
        return c.commit_native_edit_with_micro(frontier,values,poses,micro,reservation,progress);
    };
    const auto unchanged=[&]() {
        CHECK(c.native_edit_frontier()==frontier && !c.native_edit_pending() && !c.paused());
        CHECK(owned_population(c,Material::RedBrick)==brick && owned_population(c,Material::Wall)==1);
        CHECK(c.registry().inventory_counts().total()==coherent && owner.completed_tick_index()==tick);
        CHECK(c.registry().microfragment().observation==micro[0]);
    };
    if (!interruption) {
        CHECK(c.commit_native_edit_with_micro(frontier,targets,poses,micro,reservation,progress,true)==Outcome::Unsupported);unchanged();
        CHECK(commit({})==Outcome::Invalid);unchanged();
        auto bad=targets;bad[0].replacement={Material::Wood};
        CHECK(commit(bad)==Outcome::Unsupported);unchanged();
        bad=targets;bad[0].replacement.temperature=201;
        CHECK(commit(bad)==Outcome::Unsupported);unchanged();
        bad=targets;bad[0].replacement.state_a=1;
        CHECK(commit(bad)==Outcome::Unsupported);unchanged();
        bad=targets;bad[0].replacement.state_b=1;
        CHECK(commit(bad)==Outcome::Unsupported);unchanged();
        bad=targets;bad[0].replacement=bad[0].expected;
        CHECK(commit(bad)==Outcome::Unsupported);unchanged();
        bad=targets;bad[0]=bad[1];CHECK(commit(bad)==Outcome::Invalid);unchanged();
        std::array<NativeEditTarget,65> excessive{};
        CHECK(commit(excessive)==Outcome::Capacity);unchanged();
        bad=targets;++bad[0].witness;CHECK(commit(bad)==Outcome::Stale);unchanged();
        bad=targets;bad[0].expected={Material::RedBrick};CHECK(commit(bad)==Outcome::Stale);unchanged();
        bad=targets;bad[0]=target(1,200,{Material::Wall});CHECK(commit(bad)==Outcome::NotResident);unchanged();
        bad=targets;bad[0]=target(6,8,{Material::Wall});
        CHECK(commit(bad)==Outcome::DestinationUnavailable);unchanged();
        const auto& live=c.registry().microfragment();const auto& atom=live.capture.atoms.back();
        const auto mx=static_cast<std::int64_t>(live.observation.x)+atom.local_index%live.capture.bounds.width;
        const auto my=static_cast<std::int64_t>(live.observation.y)+atom.local_index/live.capture.bounds.width;
        bad=targets;bad[0]=target(mx+2,my,{Material::Wall});
        CHECK(commit(bad)==Outcome::DestinationUnavailable);unchanged();
        using Occupancy=World::TransientCompositionCell;
        const std::array<Occupancy,1> immutable{{{190,190,2}}};
        CHECK(c.set_immutable_occupancy(immutable).outcome==Outcome::Accepted);
        bad=targets;bad[0]=target(192,190,{Material::Wall});
        CHECK(commit(bad)==Outcome::DestinationUnavailable);unchanged();
        CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
        auto stale=frontier;++stale.watch_generation;
        CHECK(c.commit_native_edit_with_micro(stale,targets,poses,micro,reservation,progress)==Outcome::Stale);unchanged();
        auto missing=poses;missing.pop_back();
        CHECK(c.commit_native_edit_with_micro(frontier,targets,missing,micro,reservation,progress)==Outcome::Stale);unchanged();
        missing=poses;missing[1]=missing[0];
        CHECK(c.commit_native_edit_with_micro(frontier,targets,missing,micro,reservation,progress)==Outcome::Stale);unchanged();
        auto old_micro=micro;++old_micro[0].resource.destination_generation;
        CHECK(c.commit_native_edit_with_micro(frontier,targets,poses,old_micro,reservation,progress)==Outcome::Stale);unchanged();
        CHECK(c.commit_native_edit_with_micro(frontier,targets,poses,{},reservation,progress)==Outcome::Stale);unchanged();
        FragmentReservation competing;
        CHECK(c.prepare_microfragment_hold(parents[1],competing)==Outcome::Accepted);
        CHECK(commit(targets)==Outcome::Fenced);
        CHECK(c.cancel_fragment_hold(competing)==Outcome::Cancelled);unchanged();
    }
    CHECK(commit(targets)==Outcome::Accepted);
    CHECK(reservation.transaction && reservation.frontier==frontier && reservation.target_count==3);
    CHECK(progress.stage==NativeEditStage::Committed && progress.changed_cells==3 &&
        progress.created_cells==2 && progress.destroyed_cells==1);
    CHECK(progress.completed_revision>frontier.revision && c.native_edit_pending() && c.paused());
    CHECK(c.native_edit_targets()[0].x==160 && c.native_edit_targets()[0].y==160);
    CHECK(c.inspect_world(160,160)==Payload{});
    CHECK((c.inspect_world(210,210)==Payload{Material::RedBrick}));
    CHECK((c.inspect_world(211,210)==Payload{Material::Wall}));
    CHECK(owned_population(c,Material::RedBrick)==brick+1 && owned_population(c,Material::Wall)==1);
    CHECK(c.registry().inventory_counts().total()==coherent && owner.completed_tick_index()==tick);
    CHECK(c.registry().microfragment().observation==micro[0]);check_population_balance(c);
    const auto required=c.native_edit_terrain();CHECK(required.size()==2);
    const std::vector<TerrainReceipt> receipts(required.begin(),required.end());
    const auto& snapshot=c.snapshot(false);bool empty_tile=false,painted_tile=false;
    for (const auto& receipt:receipts) for (const auto& tile:snapshot.terrain_chunks) if (tile.identity==receipt) {
        empty_tile|=tile.rectangles.empty();painted_tile|=!tile.rectangles.empty();
    }
    CHECK(empty_tile && painted_tile);
    if (!interruption) {
        CHECK(c.acknowledge_native_edit_terrain(reservation,{})==Outcome::Stale);
        auto wrong=receipts;++wrong[0].revision;
        CHECK(c.acknowledge_native_edit_terrain(reservation,wrong)==Outcome::Stale);
        wrong=receipts;wrong[1]=wrong[0];CHECK(c.acknowledge_native_edit_terrain(reservation,wrong)==Outcome::Stale);
        auto stale=reservation;++stale.transaction;
        CHECK(c.acknowledge_native_edit_terrain(stale,receipts)==Outcome::Stale);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
        CHECK(c.accept_motion_with_micro(next_poses(c),micro).outcome==Outcome::Fenced);
        CHECK(c.edit(220,220,{Material::RedBrick}).outcome==Outcome::Fenced);
        CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Fenced);
        CHECK(c.reset(0,12).outcome==Outcome::Unsupported && !c.can_detach());
        CHECK(c.detach().outcome==Outcome::Fenced);
        NativeEditReservation unused;NativeEditProgress held;
        CHECK(c.commit_native_edit_with_micro(c.native_edit_frontier(),targets,poses,micro,unused,held)==Outcome::Fenced);
        CHECK(c.native_edit_pending() && c.native_edit_progress().changed_cells==3);
        CHECK(c.acknowledge_native_edit_terrain(reservation,receipts)==Outcome::Accepted);
        CHECK(!c.native_edit_pending() && !c.paused());
        CHECK(c.acknowledge_native_edit_terrain(reservation,receipts)==Outcome::Stale);
        const std::array<NativeEditTarget,2> erase{{target(210,210,{}),target(211,210,{})}};
        NativeEditReservation second;NativeEditProgress erased;
        CHECK(c.commit_native_edit_with_micro(c.native_edit_frontier(),erase,poses,micro,second,erased)==Outcome::Accepted);
        CHECK(second.transaction>reservation.transaction && erased.changed_cells==2 &&
            erased.created_cells==0 && erased.destroyed_cells==2);
        const auto second_terrain=c.native_edit_terrain();CHECK(second_terrain.size()==1);
        CHECK(c.acknowledge_native_edit_terrain(reservation,second_terrain)==Outcome::Stale);
        CHECK(c.acknowledge_native_edit_terrain(second,second_terrain)==Outcome::Accepted);
        CHECK(owned_population(c,Material::RedBrick)==brick && owned_population(c,Material::Wall)==0);
        CHECK(owner.completed_tick_index()==tick && !c.paused());check_population_balance(c);
    } else {
        // Deliberately erroneous exclusive-owner mutations cannot make a late
        // terrain receipt permission to continue. The actual authored matter
        // remains live under the held boundary until whole-World disposal.
        if (interruption==1) {
            owner.set(210,210,Material::Empty);owner.set(210,210,Material::RedBrick);
        } else if (interruption==2) {
            auto* shard=CoordinatorTestAccess::registry(c).find(parents[1]);std::size_t at=0;
            while (at<shard->area() && !shard->occupied(at)) ++at;
            CHECK(at<shard->area());if (at==shard->area()) return;
            const auto original=shard->payload(at);auto changed=original;changed.temperature=201;
            CHECK(shard->set_cell(at,changed,Role::Structural,tick)==Outcome::Accepted);
            CHECK(shard->set_cell(at,original,Role::Structural,tick)==Outcome::Accepted);
        } else if (interruption==3) {
            PrecisionProbe::replace_m5_watch(owner,domain);
        } else if (interruption==4) {
            owner.clear_transient_obstacles();
        }
        CHECK(c.acknowledge_native_edit_terrain(reservation,receipts)==Outcome::Stale);
        CHECK(c.native_edit_pending() && c.paused() && owner.completed_tick_index()==tick);
        CHECK(c.native_edit_progress().changed_cells==3 && c.registry().inventory_counts().total()==coherent);
        CHECK(owned_population(c,Material::RedBrick)==brick+1 && owned_population(c,Material::Wall)==1);
    }
    std::printf("M5_NATIVE_EDIT_WITH_COMPACT interruption=%d checks=%llu failures=%llu physical_scope=SYNTHETIC_RECEIPTS\n",
        interruption,static_cast<unsigned long long>(checks-starting_checks),
        static_cast<unsigned long long>(failures-starting_failures));
}
