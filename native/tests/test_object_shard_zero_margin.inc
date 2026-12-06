// Diagnostic physical receipts exercise the actual native ownership paths;
// selected-engine population qualification remains a separate experiment.
void m5_zero_margin_full_compact_projection_parity() {
    constexpr double delta=0x1p-40;
    std::array<std::unique_ptr<World>,2> worlds;
    std::array<std::unique_ptr<Coordinator>,2> owners;
    std::array<PoseSample,2> initial{};
    std::array<std::uint64_t,2> census{};
    for(std::size_t lane=0;lane<2;++lane) {
        worlds[lane]=std::make_unique<World>();auto& world=*worlds[lane];
        const RectI64 region{0,0,192,128};
        world.reserve_region({-32,-32,256,192});world.reserve_temperature_region({-32,-32,256,192});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);
        auto config=small_config();config.world_bounds={0,0,192,128};
        OriginalInitialFixture fixture;fixture.origin_x=64;fixture.origin_y=32;
        fixture.material=Material::RedBrick;fixture.indices={32U*192U+64U};config.original_initial=fixture;
        owners[lane]=std::make_unique<Coordinator>(world,config);auto& owner=*owners[lane];
        CHECK(owner.edit(64,32,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
        const auto prepared=discover(owner);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted||!activate(owner,prepared.shard))return;
        const auto* parent=owner.registry().find(prepared.shard);
        initial[lane]=CoordinatorTestAccess::body(owner,prepared.shard)->pose;
        if(lane) {
            FragmentCandidate candidate;FragmentReservation reservation;
            CHECK(owner.prepare_original_compact(prepared.shard,candidate,reservation)==Outcome::Accepted);
            MicrofragmentInstallation installed;installed.reservation=reservation;installed.mass=candidate.capture.mass;
            CHECK(microfragment_detail::row_run_cover(candidate.capture,installed.shapes,installed.shape_count)==Outcome::Accepted);
            auto& observed=installed.observation;observed.resource={1000,2000,7,reservation.generation};
            observed.transaction=reservation.transaction;observed.reservation_generation=reservation.generation;
            observed.component_digest=candidate.capture.component_digest;observed.geometry_revision=kMicrofragmentGeometryRevision;
            observed.pose_serial=1;observed.x=initial[lane].x;observed.y=initial[lane].y;
            const FragmentPhysicalReceipt frozen{reservation,FragmentPhysicalKind::SourceFrozen,19,0,
                parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,initial[lane]};
            CHECK(owner.admit_original_compact(installed,frozen)==Outcome::Accepted);
        }
        census[lane]=owned_population(owner,Material::RedBrick);
    }
    CHECK(initial[0].x==initial[1].x&&initial[0].y==initial[1].y);
    // Fifteen observations retain the existing sixteen-segment bound and
    // consume no native time. Include both near-grid and rotated geometry.
    for(const double shift:{-delta,0.,delta})for(const double angle:{0.,-delta,delta,-.125,.125}) {
        auto full=next_poses(*owners[0]);full[0].x=initial[0].x+shift;
        full[0].y=initial[0].y+shift;full[0].rotation=angle;
        CHECK(owners[0]->accept_motion(full).outcome==Outcome::Accepted);
        auto compact=owners[1]->registry().microfragment().observation;
        ++compact.pose_serial;++compact.physics_step;
        compact.x=initial[1].x+shift;compact.y=initial[1].y+shift;compact.rotation=angle;
        CHECK(owners[1]->accept_motion_with_micro({},compact).outcome==Outcome::Accepted);
        const auto frame=contact::frame({full[0].x,full[0].y,angle});
        const auto* shard=owners[0]->registry().find(full[0].shard);
        const auto rect=shard->geometry().shapes.front();
        for(int y=29;y<=35;++y)for(int x=61;x<=67;++x) {
            const bool first=worlds[0]->transient_obstacle_at(x,y)!=0;
            const bool second=worlds[1]->transient_obstacle_at(x,y)!=0;
            CHECK(first==second);
            CHECK(first==contact::cell_overlap(frame,rect.x,rect.y,x,y));
            if(angle==0.) {
                const long double left=static_cast<long double>(full[0].x)+rect.x;
                const long double top=static_cast<long double>(full[0].y)+rect.y;
                const auto width=std::min(left+1.L,static_cast<long double>(x)+1.L)-std::max(left,static_cast<long double>(x));
                const auto height=std::min(top+1.L,static_cast<long double>(y)+1.L)-std::max(top,static_cast<long double>(y));
                CHECK(first==(width>0.L&&height>0.L));
            }
        }
        for(std::size_t lane=0;lane<2;++lane)
            CHECK(worlds[lane]->completed_tick_index()==0&&owned_population(*owners[lane],Material::RedBrick)==census[lane]);
    }
    std::printf("M5_ZERO_MARGIN_OCCUPANCY full_compact_poses=15 independent_dyadic_area=true unchanged_custody=true physical_receipts=SYNTHETIC\n");
}

void m4_reabsorption_rejects_sub_epsilon_hidden_foreign_overlap() {
    for(const double separation:{-0x1p-40,0.,0x1p-40}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator owner(world,small_config());std::array<Handle,2> handles{};
        for(std::size_t index=0;index<2;++index) {
            CHECK(owner.edit(64+static_cast<int>(index)*2,32,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
            const auto prepared=discover(owner);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted||!activate(owner,prepared.shard))return;
            handles[index]=prepared.shard;
        }
        auto poses=next_poses(owner);CHECK(poses.size()==2);
        for(auto& pose:poses)if(pose.shard==handles[1])pose.x-=1.-separation;
        CHECK(owner.accept_motion(poses).outcome==Outcome::Accepted);
        const auto* source=owner.registry().find(handles[0]);
        const auto pose=CoordinatorTestAccess::body(owner,handles[0])->pose;
        const auto cell=static_cast<std::uint32_t>(source->bounds().width+1);
        const ShardEditRequest request{handles[0],owner.next_transaction(),pose.body_generation,
            source->geometry().revision,pose.pose_serial,source->material_revision(),cell,
            source->schedule(cell).incarnation,source->payload(cell)};
        const auto before=owned_population(owner,Material::RedBrick),tick=world.completed_tick_index();
        const auto result=owner.act_on_shard(request,ShardAction::Reabsorb);
        CHECK(result.outcome==(separation<0?Outcome::DestinationUnavailable:Outcome::Accepted));
        if(result.outcome==Outcome::Accepted)CHECK(owner.cancel(result.transaction).outcome==Outcome::Cancelled);
        CHECK(owned_population(owner,Material::RedBrick)==before&&source->counts().total()==1);
        CHECK(world.completed_tick_index()==tick&&world_population(owner,Material::RedBrick)==0);
    }
    std::printf("M4_ZERO_MARGIN_REABSORPTION tiny_foreign_overlap=REFUSED exact_touch=ACCEPTED tiny_gap=ACCEPTED physical_receipts=SYNTHETIC\n");
}
