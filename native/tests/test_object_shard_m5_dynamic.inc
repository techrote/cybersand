// Native ownership and arithmetic controls. Physical receipts in this file are
// synthetic; the separate dynamic-destruction Godot specimen owns real motion.
void m5_completed_moving_parent_cuts_preserve_custody() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,256,256};
    owner.reserve_region({-32,-32,320,320});owner.reserve_temperature_region({-32,-32,320,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,256};config.limits.max_shards=16;
    config.limits.max_area=16384;config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(owner,config);std::array<Handle,16> parents{};
    for (int n=0;n<16;++n) {
        const auto width=n==0?11:(n==3?7:3),height=n==3?5:3;
        for (int y=0;y<height;++y) for (int x=0;x<width;++x)
            CHECK(c.edit(12+(n%8)*29+x,32+(n/8)*40+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    }
    for (std::size_t admitted=0;admitted<parents.size();++admitted) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        const auto bounds=c.registry().find(prepared.shard)->bounds();
        const auto authored=static_cast<std::size_t>((bounds.x+1-12)/29+8*((bounds.y+1-32)/40));
        CHECK(authored<parents.size());if (authored>=parents.size()) return;
        parents[authored]=prepared.shard;
    }
    const auto request_at=[&](Handle parent,std::uint32_t cell) {
        const auto* shard=c.registry().find(parent);const auto* physical=CoordinatorTestAccess::body(c,parent);
        return ShardEditRequest{parent,c.next_transaction(),physical->body_generation,shard->geometry().revision,
            physical->pose.pose_serial,shard->material_revision(),cell,shard->schedule(cell).incarnation,shard->payload(cell)};
    };
    const auto* initial=c.registry().find(parents[0]);std::vector<ShardEditRequest> bridge;
    for (int y=0;y<3;++y) {
        const auto at=static_cast<std::uint32_t>((32+y-initial->bounds().y)*initial->bounds().width+17-initial->bounds().x);
        bridge.push_back(request_at(parents[0],at));
    }
    const auto first_cut=c.act_on_shard_batch(bridge,ShardAction::Erase);
    if (first_cut.result.outcome!=Outcome::Accepted)
        std::fprintf(stderr,"M5 dynamic setup cut: %s %s bounds=%lld,%lld,%u,%u parent=%llu\n",
            outcome_name(first_cut.result.outcome),first_cut.result.detail,
            static_cast<long long>(initial->bounds().x),static_cast<long long>(initial->bounds().y),
            initial->bounds().width,initial->bounds().height,static_cast<unsigned long long>(parents[0].id));
    CHECK(first_cut.result.outcome==Outcome::Accepted);
    install_geometry(c);CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    MicrofragmentInstallation installed;if (!admit_renaissance_micro(c,parents[0],1001,installed)) return;
    auto* physical=CoordinatorTestAccess::body(c,parents[3]);const auto* shard=c.registry().find(parents[3]);
    const auto compact_digest=c.registry().microfragments()[0].capture.component_digest;
    const auto compact_resource=c.registry().microfragments()[0].observation.resource;
    auto poses=next_poses(c);std::vector<MicrofragmentObservation> cohort;
    auto compact=c.registry().microfragments()[0].observation;++compact.physics_step;++compact.pose_serial;
    cohort.push_back(compact);
    for (auto& pose:poses) if (pose.shard==parents[3]) {
        pose.x+=.125;pose.y+=.25;pose.rotation=.05;pose.vx=7.;pose.vy=-3.;pose.angular_velocity=.75;
        pose.sleeping=false;
    }
    CHECK(c.accept_motion_with_micro(poses,cohort).outcome==Outcome::Accepted);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    cohort[0]=c.registry().microfragments()[0].observation;
    const auto tick=owner.completed_tick_index();const auto total=owned_population(c,Material::RedBrick);
    const auto digest=shard->payload_digest();const auto original=physical->pose;
    auto request=request_at(parents[3],static_cast<std::uint32_t>((32-shard->bounds().y)*shard->bounds().width+99-shard->bounds().x));
    // These injected malformed native pose controls test admission only. They
    // never enter an actual engine and are restored before accepted mutation.
    physical->pose.angular_velocity=std::numeric_limits<double>::quiet_NaN();
    CHECK(c.act_on_shard_batch_with_micro(std::span(&request,1),cohort).result.outcome==Outcome::Unsupported);
    physical->pose=original;
    physical->pose.x=compact.x+8.;physical->pose.y=compact.y-1.;physical->pose.rotation=1.5707963267948966;
    // Proximity is not a valid negative predicate for monotone deletion.
    // A stale exact pose identity must still refuse before any material debit.
    auto near_stale=request;++near_stale.pose_serial;
    CHECK(c.act_on_shard_batch_with_micro(std::span(&near_stale,1),cohort).result.outcome==Outcome::Stale);
    physical->pose=original;
    CHECK(shard->payload_digest()==digest && owned_population(c,Material::RedBrick)==total);
    for (int cut=0;cut<3;++cut) {
        const auto cell=static_cast<std::uint32_t>((32+cut-shard->bounds().y)*shard->bounds().width+99-shard->bounds().x);
        request=request_at(parents[3],cell);auto stale=request;++stale.pose_serial;
        CHECK(c.act_on_shard_batch_with_micro(std::span(&stale,1),cohort).result.outcome==Outcome::Stale);
        request=request_at(parents[3],cell);
        const auto before=physical->pose;const auto mass_before=shard->geometry().mass;
        const auto result=c.act_on_shard_batch_with_micro(std::span(&request,1),cohort);
        CHECK(result.result.outcome==Outcome::Accepted && result.stats.removed_cells==1 && result.stats.geometry_rebuilds==1);
        CHECK(physical->geometry_pending && c.paused());
        const auto after=physical->pose;const auto mass_after=shard->geometry().mass;
        const auto dx=mass_after.com_x-mass_before.com_x,dy=mass_after.com_y-mass_before.com_y;
        const auto sn=std::sin(before.rotation),cs=std::cos(before.rotation);
        CHECK(mass_after.mass==mass_before.mass-1.);
        CHECK(after.x==before.x && after.y==before.y && after.rotation==before.rotation);
        CHECK(std::abs(after.vx-(before.vx-before.angular_velocity*(sn*dx+cs*dy)))<1e-12);
        CHECK(std::abs(after.vy-(before.vy+before.angular_velocity*(cs*dx-sn*dy)))<1e-12);
        CHECK(after.angular_velocity==before.angular_velocity && after.body_generation==before.body_generation);
        CHECK(owner.completed_tick_index()==tick && owned_population(c,Material::RedBrick)==total-static_cast<std::uint64_t>(cut)-1);
        CHECK(c.registry().microfragments()[0].capture.component_digest==compact_digest);
        CHECK(c.registry().microfragments()[0].observation.resource==compact_resource);
        install_geometry(c);CHECK(!c.paused());check_population_balance(c);
    }
    // The retained source is one cell from its actual compact extraction.
    // Every accepted edit removes exactly one occupied square, including the
    // last square; the pre-existing compact capture/resource never changes.
    const auto parent=parents[0];auto* adjacent=CoordinatorTestAccess::body(c,parent);
    const auto* retained=c.registry().find(parent);std::uint32_t adjacent_cuts=0;
    while(adjacent->has_body) {
        std::vector<Payload> prior_payload;prior_payload.reserve(retained->area());
        std::uint32_t selected=UINT32_MAX;
        for(std::uint32_t at=0;at<retained->area();++at) {
            prior_payload.push_back(retained->payload(at));
            if(selected==UINT32_MAX&&retained->structural(at))selected=at;
        }
        CHECK(selected!=UINT32_MAX);if(selected==UINT32_MAX)break;
        const auto old_pose=adjacent->pose;const auto before_count=owned_population(c,Material::RedBrick);
        const auto edit=request_at(parent,selected);
        const auto changed=c.act_on_shard_batch_with_micro(std::span(&edit,1),cohort);
        CHECK(changed.result.outcome==Outcome::Accepted&&changed.stats.removed_cells==1);
        if(changed.result.outcome!=Outcome::Accepted)break;
        ++adjacent_cuts;
        for(std::uint32_t at=0;at<retained->area();++at)
            CHECK(at==selected ? retained->payload(at).material==Material::Empty : retained->payload(at)==prior_payload[at]);
        CHECK(adjacent->pose.x==old_pose.x&&adjacent->pose.y==old_pose.y&&adjacent->pose.rotation==old_pose.rotation);
        CHECK(c.registry().microfragments()[0].observation==cohort[0]);
        CHECK(c.registry().microfragments()[0].capture.component_digest==compact_digest);
        CHECK(owned_population(c,Material::RedBrick)+1==before_count&&owner.completed_tick_index()==tick);
        const auto acknowledgement=geometry_ack(c,parent,retained->counts().structural?
            AckKind::GeometryInstalled:AckKind::BodyRetired);
        const auto other_before=CoordinatorTestAccess::body(c,parents[3])->pose;
        CHECK(c.acknowledge_support_withdrawal(acknowledgement,std::span(&other_before,1),cohort).outcome==Outcome::Fenced);
        install_geometry(c);check_population_balance(c);
        auto stale_ack=acknowledgement;++stale_ack.geometry_revision;
        CHECK(c.acknowledge_support_withdrawal(stale_ack,std::span(&other_before,1),cohort).outcome==Outcome::Stale);
        auto stale_peer=other_before;++stale_peer.pose_serial;
        CHECK(c.acknowledge_support_withdrawal(acknowledgement,std::span(&stale_peer,1),cohort).outcome==Outcome::Stale);
        const std::array duplicate{cohort[0],cohort[0]};
        CHECK(c.acknowledge_support_withdrawal(acknowledgement,std::span(&other_before,1),duplicate).outcome==Outcome::Stale);
        auto awake=other_before;awake.sleeping=false;auto compact_awake=cohort[0];compact_awake.sleeping=false;
        CHECK(c.acknowledge_support_withdrawal(acknowledgement,std::span(&other_before,1),cohort).outcome==Outcome::Accepted);
        CHECK(CoordinatorTestAccess::body(c,parents[3])->pose==awake);
        CHECK(c.registry().microfragments()[0].observation==compact_awake&&owner.completed_tick_index()==tick);
        cohort[0]=compact_awake;
    }
    CHECK(adjacent_cuts==15&&!adjacent->has_body&&retained->counts().structural==0&&!c.paused());
    std::printf("M5_DYNAMIC_NATIVE cuts=3 adjacent_monotone_cuts=%u active_compacts=1 final_cell_retired=true subcell_parent=true rotated_parent=true physical_receipts=SYNTHETIC\n",adjacent_cuts);
}
