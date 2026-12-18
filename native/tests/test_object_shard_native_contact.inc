// Multiple simultaneous rows, admitted in reverse coordinate order. Serial
// numbers are labels, never indices into the validated claim population.
void m5_ordered_dense_claim_membership() {
    using namespace m5_debris::world_v2;
    for (const int side : {4,64}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());
        const Payload brick{Material::RedBrick,0,0,200};
        for(int y=10;y<10+side;++y) for(int x=30;x<33;++x)
            CHECK(c.edit(x,y,brick).outcome==Outcome::Accepted);
        const auto prepared=discover(c);
        CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        const std::size_t count=static_cast<std::size_t>(side*side);
        for(int y=10;y<10+side;++y) for(int x=34;x<34+side;++x)
            CHECK(c.edit(x,y,brick).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;
        Lane lane(world,313,128,96,count,Contact::finite);
        for(int y=9+side;y>=10;--y) for(int x=33+side;x>=34;--x)
            CHECK(lane.admit({x,y},{0,18})==m5_debris::Admission::accepted);
        std::vector<MotionClaim> raw(count);
        CHECK(lane.copy_motion_claims(raw)==count);
        std::vector<ProtectedMotionClaim> claims;
        for(const auto& p:raw) claims.push_back({p.position.x,p.position.y,brick,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});
        std::sort(claims.begin(),claims.end(),[](const auto& a,const auto& b){
            return std::pair{a.y,a.x}<std::pair{b.y,b.x};
        });
        CHECK(claims.front().serial>claims.back().serial);
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        auto moved=next_poses(c);moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
        CHECK(c.accept_motion(moved).outcome==Outcome::Accepted);
        const auto receipts=c.protected_motion_relocations();
        CHECK(receipts.size()==count);
        CHECK(c.protected_motion_responses().size()==1);
        std::vector<int> next(side,33+side);
        for(const auto& r:receipts) {
            const auto row=r.claim.y-10;
            CHECK(row>=0 && row<side);
            if(row<0 || row>=side)return;
            const auto x=next[row]--;
            CHECK(x>=34 && r.claim.x==x);
            if(x<34)return;
            CHECK(r.claim==claims[row*side+x-34]);
            CHECK(r.to_x==x+1 && r.to_y==r.claim.y);
        }
        for(const auto x:next)CHECK(x==33);
        if(receipts.size()!=count)return;
        // Each rejected handoff must leave every old claim intact for retry.
        // The second source can reach the first destination in two cells.
        const auto refuse=[&](std::span<const ProtectedMotionRelocation> bad) {
            CHECK(!lane.accept_owner_relocations(bad));
            for(const auto& p:raw)CHECK(lane.has_motion_claim(p.position));
        };
        refuse(receipts.subspan(1));
        auto bad=std::vector<ProtectedMotionRelocation>(receipts.begin(),receipts.end());
        bad.back()=bad.front();
        refuse(bad);
        bad.back()=receipts.back();
        bad[1].to_x=bad[0].to_x;
        bad[1].destination_witness=bad[0].destination_witness;
        refuse(bad);
        bad[1]=receipts[1];
        bad.back().to_x+=std::int64_t{1}<<32;
        refuse(bad);
        bad.back()=receipts.back();
        bad.back().claim.y+=std::int64_t{1}<<32;
        refuse(bad);
        CHECK(lane.accept_owner_relocations(receipts));
        CHECK(lane.completed().motion.size()==count && lane.stats().revoked==0);
        CHECK(world.quantity_ledger().material_cells==census);
    }
}

void m5_live_claim_chain_contact_preserves_custody_and_reciprocal_response() {
    using namespace m5_debris::world_v2;
    for(const std::size_t chain_count:{6U,64U}) for(const bool blocked:{false,true}) {
        const int end=34+static_cast<int>(chain_count);
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());make_supported(c);erase_support(c);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        const auto terrain_contains=[&](int x,int y) {
            for(const auto& tile:c.snapshot(false).terrain_chunks) for(const auto& rect:tile.rectangles)
                if(x>=tile.x+rect.x && x<tile.x+rect.x+rect.width && y>=tile.y+rect.y && y<tile.y+rect.y+rect.height) return true;
            return false;
        };
        const Payload payload{Material::RedBrick,0,0,200};
        for(int x=34;x<end;++x)CHECK(c.edit(x,30,payload).outcome==Outcome::Accepted);
        if(blocked)CHECK(c.edit(end,30,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        for(int x=34;x<end;++x)CHECK(terrain_contains(x,30));
        Lane lane(world,313,128,96,chain_count+2,Contact::finite);
        for(int x=34;x<end;++x)CHECK(lane.admit({x,30},{0,18})==m5_debris::Admission::accepted);
        std::array<MotionClaim,66> raw{};const auto count=lane.copy_motion_claims(raw);CHECK(count==chain_count);
        CHECK(c.edit(8,8,{Material::Sand,0,0,200}).outcome==Outcome::Accepted);
        CHECK(lane.copy_motion_claims(raw)==chain_count);CHECK(lane.completed().motion.size()==chain_count);
        CHECK(lane.stats().revoked==0);
        std::vector<ProtectedMotionClaim> claims;
        for(std::size_t i=0;i<count;++i) {const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,payload,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
        auto duplicate=claims;duplicate[1].serial=duplicate[0].serial;
        CHECK(c.set_protected_motion_claims(duplicate).outcome==Outcome::Stale);
        auto stale=claims;++stale[0].witness.revision;CHECK(c.set_protected_motion_claims(stale).outcome==Outcome::Stale);
        std::vector<ProtectedMotionClaim> excessive(kProtectedMotionClaimCapacity+1);
        CHECK(c.set_protected_motion_claims(excessive).outcome==Outcome::Capacity);
        for(const int sign:{-1,1}) {
            auto out_of_range=claims;out_of_range[0].velocity_qy=sign*2048;out_of_range[0].velocity_residual=static_cast<std::int8_t>(sign);
            CHECK(c.set_protected_motion_claims(out_of_range).outcome==Outcome::Stale);
            auto boundary=claims;boundary[0].velocity_qy=sign*2048;boundary[0].velocity_residual=0;
            CHECK(c.set_protected_motion_claims(boundary).outcome==Outcome::Accepted);
        }
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        for(int x=34;x<end;++x)CHECK(!terrain_contains(x,30));
        if(blocked)CHECK(terrain_contains(end,30));
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        auto moved=next_poses(c);moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
        const auto applied=c.accept_motion(moved);
        if(blocked) {
            CHECK(applied.outcome==Outcome::DestinationUnavailable);
            CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
            CHECK(!c.motion_diagnostic().material_committed&&!c.motion_diagnostic().occupancy_committed);
            CHECK(!c.protected_motion_response_pending());
            for(int x=34;x<end;++x)CHECK(c.inspect_world(x,30)==payload&&lane.has_motion_claim({x,30}));
        } else {
            CHECK(applied.outcome==Outcome::Accepted);
            if(applied.outcome!=Outcome::Accepted) {std::fprintf(stderr,"CONTACT PLAN REFUSED %s\n",c.motion_diagnostic().predicate);return;}
            CHECK(c.protected_motion_response_pending());CHECK(c.protected_motion_relocations().size()==chain_count);
            CHECK(c.protected_motion_responses().size()==1);CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced);
            auto wrong=std::vector<ProtectedMotionRelocation>(c.protected_motion_relocations().begin(),c.protected_motion_relocations().end());
            ++wrong[0].claim.serial;CHECK(!lane.accept_owner_relocations(std::span<const ProtectedMotionRelocation>(wrong)));
            for(const int sign:{-1,1}) {
                auto out_of_range=std::vector<ProtectedMotionRelocation>(c.protected_motion_relocations().begin(),c.protected_motion_relocations().end());
                out_of_range[0].velocity_qy=sign*2048;out_of_range[0].velocity_residual=static_cast<std::int8_t>(sign);
                CHECK(!lane.accept_owner_relocations(std::span<const ProtectedMotionRelocation>(out_of_range)));
            }
            CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
            const auto observation=lane.completed(true);CHECK(observation.motion.size()==chain_count&&observation.stats.revoked==0);
            for(std::size_t i=0;i<observation.motion.size();++i) {const auto& p=observation.motion[i];
                CHECK(p.id==i+1&&floor_cell(p.q)==(m5_debris::Pos{35+static_cast<int>(i),30}));
                CHECK(world.transient_obstacle_at(35+static_cast<int>(i),30)==0);CHECK(c.inspect_world(35+static_cast<int>(i),30)==payload);}
            const auto& response=c.protected_motion_responses()[0];
            CHECK(response.after.x==moved[0].x&&response.after.y==moved[0].y&&response.after.rotation==moved[0].rotation);
            CHECK(response.after.vx<moved[0].vx&&response.after.vx!=0);CHECK(response.energy_after<=response.energy_before+1e-4);
            auto acknowledgement=moved;acknowledgement[0]=response.after;acknowledgement[0].pose_serial=moved[0].pose_serial+1;
            auto rewound=acknowledgement;rewound[0].x-=2;CHECK(c.acknowledge_protected_motion_response(rewound).outcome==Outcome::Stale);
            auto incorrect=acknowledgement;incorrect[0].vx=0;CHECK(c.acknowledge_protected_motion_response(incorrect).outcome==Outcome::Stale);
            CHECK(c.acknowledge_protected_motion_response(acknowledgement).outcome==Outcome::Accepted);
            CHECK(!c.protected_motion_response_pending());CHECK(c.acknowledge_protected_motion_response(acknowledgement).outcome==Outcome::Stale);
            CHECK(lane.copy_motion_claims(raw)==chain_count);
            for(int x=35;x<end+1;++x)CHECK(!terrain_contains(x,30));
            CHECK(lane.before_external_edit());CHECK(c.set_protected_motion_claims({}).outcome==Outcome::Accepted);
            for(int x=35;x<end+1;++x)CHECK(terrain_contains(x,30));
            CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);(void)world.tick();CHECK(world.completed_tick_index()==tick+1);
            const auto current=c.m4_owner_readback();std::vector<PoseSample> origin,responded;
            for(std::size_t i=0;i<current.copied_count;++i)if(current.bodies[i].has_body)origin.push_back(current.bodies[i].pose);
            responded=origin;responded[0].vx+=1;responded[0].sleeping=false;
            auto changed_pose=responded;changed_pose[0].x+=1;
            CHECK(c.apply_native_boundary_response(origin,changed_pose).outcome==Outcome::Fenced);
            CHECK(c.apply_native_boundary_response(origin,responded).outcome==Outcome::Accepted);
            CHECK(c.apply_native_boundary_response(origin,responded).outcome==Outcome::Fenced);
            CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        }
        CHECK(world.completed_tick_index()==tick+(blocked ? 0U : 1U));CHECK(world.quantity_ledger().material_cells==census);check_population_balance(c);
        if(blocked) {
            CHECK(c.edit(34,30,{Material::Empty}).outcome==Outcome::Accepted);
            CHECK(c.edit(34,30,payload).outcome==Outcome::Accepted);
            CHECK(lane.copy_motion_claims(raw)==std::numeric_limits<std::size_t>::max());
            CHECK(lane.active()==chain_count&&lane.stats().revoked==0);
        }
    }
    std::printf("M5_LIVE_CLAIM_CONTACT {\"maximum_chain_cells\":64,\"same_identity\":true,\"pose_rewind\":false,\"contact_native_ticks_added\":0,\"blocked_destination\":\"HOLD\",\"physical_receipts\":\"SYNTHETIC\"}\n");
}

void m5_contact_claim_order_follows_the_physical_sweep() {
    // Tower84/335 reduced to its two contacting carriers, translated by
    //(-150,-140). Carrier33,28 touches at~.169537; the lower-x carrier32,28
    //touches at~.934148. Row order wrongly plans the later carrier first.
    // The downstream column is blocked, but a complete left chain is clear.
    using namespace m5_debris::world_v2;
    for(const bool blocked:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());const Payload brick{Material::RedBrick,0,0,200};
        for(int y=19;y<26;++y)for(int x=34;x<41;++x)CHECK(c.edit(x,y,brick).outcome==Outcome::Accepted);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted||!activate(c,prepared.shard))return;
        const auto origin=next_poses(c).front();
        for(int step=1;step<=3;++step) {
            auto staged=next_poses(c);const auto part=step/3.;
            staged[0].x=origin.x+(33.4031524658203-origin.x)*part;
            staged[0].y=origin.y+(18.76095581054688-origin.y)*part;
            staged[0].rotation=.4422633945941925*part;
            staged[0].vx=1.153120994567871;staged[0].vy=148.41162109375;
            staged[0].angular_velocity=-.2371472269296646;staged[0].sleeping=false;
            CHECK(c.accept_motion(staged).outcome==Outcome::Accepted);
        }
        CHECK(c.edit(33,33,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        if(blocked)for(int x=30;x<=31;++x)CHECK(c.edit(x,28,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        const std::array<m5_debris::Pos,6> cells{{{32,28},{33,28},{33,29},{33,30},{33,31},{33,32}}};
        Lane lane(world,993,128,96,cells.size(),Contact::finite);
        for(const auto p:cells) {
            CHECK(c.edit(p.x,p.y,brick).outcome==Outcome::Accepted);
            CHECK(lane.admit(p,{})==m5_debris::Admission::accepted);
        }
        std::array<MotionClaim,6> raw{};CHECK(lane.copy_motion_claims(raw)==6);
        std::vector<ProtectedMotionClaim> claims;
        for(const auto& p:raw)claims.push_back({p.position.x,p.position.y,brick,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        auto moved=next_poses(c);moved[0].x=33.4020538330078;moved[0].y=19.38314819335938;
        moved[0].rotation=.4412752687931061;moved[0].vx=1.1526408195495605;
        moved[0].vy=148.99957275390625;moved[0].angular_velocity=-.2361631989479065;
        const auto result=c.accept_motion(moved);
        if(blocked) {
            CHECK(result.outcome==Outcome::DestinationUnavailable);
            CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
            CHECK(!c.motion_diagnostic().material_committed&&!c.motion_diagnostic().occupancy_committed);
            for(const auto p:cells)CHECK(lane.has_motion_claim(p)&&c.inspect_world(p.x,p.y)==brick);
        } else {
            CHECK(result.outcome==Outcome::Accepted);
            if(result.outcome!=Outcome::Accepted) {
                std::fprintf(stderr,"TOWER CONTACT ORDER refused=%s cell=%lld,%lld planned=%u\n",
                    c.motion_diagnostic().predicate,static_cast<long long>(c.motion_diagnostic().source_x),
                    static_cast<long long>(c.motion_diagnostic().source_y),c.motion_diagnostic().planned_relocations);return;
            }
            const auto moves=c.protected_motion_relocations();CHECK(moves.size()==2);
            for(const auto& move:moves) {
                CHECK(move.claim.y==28&&move.to_y==28&&move.to_x==move.claim.x-2);
                CHECK(move.contact_fraction>.16&&move.contact_fraction<.18);
            }
            CHECK(c.protected_motion_responses().size()==1);
            const auto& response=c.protected_motion_responses().front();
            CHECK(response.energy_after<=response.energy_before+response.backend_rounding_energy_bound+
                response.numerical_energy_bound);
            CHECK(lane.accept_owner_relocations(moves));
            CHECK(lane.has_motion_claim({30,28})&&lane.has_motion_claim({31,28})&&lane.active()==6);
            auto acknowledged=next_poses(c);const auto serial=acknowledged[0].pose_serial;
            acknowledged[0]=response.after;acknowledged[0].pose_serial=serial;
            CHECK(c.acknowledge_protected_motion_response(acknowledged).outcome==Outcome::Accepted);
        }
        CHECK(world.completed_tick_index()==tick&&world.quantity_ledger().material_cells==census);
        check_population_balance(c);
    }
    std::printf("M5_CONTACT_CLAIM_ORDER first_fraction=0.169537 later_fraction=0.934148 clear_chain=ACCEPTED blocked_chain=HOLD physical_receipts=SYNTHETIC\n");
}

void m5_live_claim_swept_frontier_ignores_raster_id_order() {
    using namespace m5_debris::world_v2;
    for(const bool reverse:{false,true}) for(const bool simultaneous:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());std::array<Handle,2> handles{};
        for(std::size_t i=0;i<2;++i) {
            CHECK(c.edit(30,32+static_cast<int>(i)*4,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
            handles[i]=prepared.shard;
        }
        auto staged=next_poses(c);Handle earliest{};
        for(std::size_t i=0;i<staged.size();++i) {
            const bool bottom=(i!=0)!=reverse;
            const auto& shape=c.registry().find(staged[i].shard)->geometry().shapes.front();
            staged[i].x=30-shape.x;staged[i].y=(bottom?34.75:33.25)-shape.y;
            if(bottom)earliest=staged[i].shard;
        }
        CHECK(c.accept_motion(staged).outcome==Outcome::Accepted);
        const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(33,34,brick).outcome==Outcome::Accepted);
        Lane lane(world,319,128,96,4,Contact::finite);CHECK(lane.admit({33,34},{})==m5_debris::Admission::accepted);
        std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
        const std::array<ProtectedMotionClaim,1> claims{{{33,34,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;
        auto moved=next_poses(c);for(auto& pose:moved) {pose.x+=(pose.shard==earliest||simultaneous)?3.:2.5;pose.vx=60;pose.sleeping=false;}
        const auto result=c.accept_motion(moved);
        if(simultaneous) {
            CHECK(result.outcome==Outcome::Unsupported);
            CHECK(std::string_view(c.motion_diagnostic().predicate)=="simultaneous_contact_requires_coupled_response");
            CHECK(!c.motion_diagnostic().material_committed&&!c.motion_diagnostic().occupancy_committed);
            CHECK(lane.has_motion_claim({33,34})&&c.inspect_world(33,34)==brick);
        } else {
            CHECK(result.outcome==Outcome::Accepted);
            if(result.outcome!=Outcome::Accepted) {std::fprintf(stderr,"EARLIEST CONTACT %s\n",c.motion_diagnostic().predicate);return;}
            CHECK(c.protected_motion_responses().size()==1);
            CHECK(c.protected_motion_responses()[0].before.shard==earliest);
            CHECK(c.protected_motion_relocations()[0].contact_fraction<.8);
            CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
            auto acknowledged=next_poses(c);for(auto& pose:acknowledged)if(pose.shard==earliest) {
                const auto serial=pose.pose_serial;pose=c.protected_motion_responses()[0].after;pose.pose_serial=serial;
            }
            CHECK(c.acknowledge_protected_motion_response(acknowledged).outcome==Outcome::Accepted);
            CHECK(lane.active()==1&&lane.stats().revoked==0);
        }
        CHECK(world.quantity_ledger().material_cells==census);
    }
    std::printf("M5_SWEPT_OWNER_SELECTION reversed_ids=2 ambiguous_controls=2 earliest_bracket=true physical_receipts=SYNTHETIC\n");
}

void m5_earliest_owner_precedes_an_ambiguous_later_pair() {
    using namespace m5_debris::world_v2;
    for(const bool earliest_first:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());std::array<Handle,3> handles{};std::size_t late_authoring=0;
        for(std::size_t i=0;i<handles.size();++i) {
            const bool early=i==(earliest_first?0U:2U);
            CHECK(c.edit(early?31:30,early?34:(late_authoring++?35:33),{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted||!activate(c,prepared.shard))return;
            handles[i]=prepared.shard;
        }
        auto staged=next_poses(c);Handle earliest{};std::size_t late_count=0;
        for(std::size_t i=0;i<staged.size();++i) {
            const bool early=i==(earliest_first?0U:2U);
            const auto& shape=c.registry().find(staged[i].shard)->geometry().shapes.front();
            staged[i].x=(early?31.:30.)-shape.x;
            staged[i].y=(early?34.:(late_count++?34.75:33.25))-shape.y;
            if(early)earliest=staged[i].shard;
        }
        const auto staging=c.accept_motion(staged);CHECK(staging.outcome==Outcome::Accepted);
        if(staging.outcome!=Outcome::Accepted){std::fprintf(stderr,"THREE OWNER STAGING %s\n",c.motion_diagnostic().predicate);return;}
        const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(33,34,brick).outcome==Outcome::Accepted);
        Lane lane(world,529,128,96,4,Contact::finite);CHECK(lane.admit({33,34},{})==m5_debris::Admission::accepted);
        std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
        const std::array<ProtectedMotionClaim,1> claims{{{33,34,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        auto moved=next_poses(c);for(auto& pose:moved) {
            if(pose.shard==earliest){pose.x+=3;pose.vx=180;}
            else {pose.x+=2.5;pose.vx=150;}
            pose.sleeping=false;
        }
        const auto result=c.accept_motion(moved);CHECK(result.outcome==Outcome::Accepted);
        if(result.outcome!=Outcome::Accepted){std::fprintf(stderr,"EARLIEST OF THREE %s\n",c.motion_diagnostic().predicate);return;}
        CHECK(c.protected_motion_responses().size()==1&&c.protected_motion_responses()[0].before.shard==earliest);
        CHECK(c.protected_motion_relocations().size()==1&&c.protected_motion_relocations()[0].contact_fraction<.4);
        CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
        auto acknowledged=next_poses(c);for(auto& pose:acknowledged)if(pose.shard==earliest) {
            const auto serial=pose.pose_serial;pose=c.protected_motion_responses()[0].after;pose.pose_serial=serial;
        }
        CHECK(c.acknowledge_protected_motion_response(acknowledged).outcome==Outcome::Accepted);
        CHECK(lane.active()==1&&lane.stats().revoked==0);
        CHECK(world.quantity_ledger().material_cells==census&&world.completed_tick_index()==tick);
    }
    std::printf("M5_EARLIEST_OF_THREE order_controls=2 later_ambiguous_pair=true bodies_geometrically_disjoint=true physical_receipts=SYNTHETIC\n");
}

void m5_live_claim_swept_pass_through_has_conservative_frontier() {
    using namespace m5_debris::world_v2;
    for(const bool moving:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());make_supported(c);erase_support(c);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(33,31,brick).outcome==Outcome::Accepted);
        Lane lane(world,317,128,96,4,Contact::finite);CHECK(lane.admit({33,31},{})==m5_debris::Admission::accepted);
        std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
        const std::array<ProtectedMotionClaim,1> claims{{{33,31,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto tick=world.completed_tick_index();const auto census=world.quantity_ledger().material_cells;
        auto motion=next_poses(c);if(moving) {motion[0].x+=4;motion[0].vx=240;motion[0].sleeping=false;}
        const auto result=c.accept_motion(motion);CHECK(result.outcome==Outcome::Accepted);
        if(result.outcome!=Outcome::Accepted) {std::fprintf(stderr,"PASS THROUGH %s\n",c.motion_diagnostic().predicate);return;}
        CHECK(world.transient_obstacle_at(33,31)==0);
        if(moving) {
            CHECK(c.protected_motion_responses().size()==1&&c.protected_motion_relocations().size()==1);
            const auto& relocation=c.protected_motion_relocations()[0];CHECK(relocation.to_x>=37&&relocation.to_y==31);
            CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
            auto acknowledged=c.protected_motion_responses()[0].after;++acknowledged.pose_serial;
            CHECK(c.acknowledge_protected_motion_response(std::span(&acknowledged,1)).outcome==Outcome::Accepted);
            CHECK(lane.has_motion_claim({static_cast<int>(relocation.to_x),31}));
        } else CHECK(c.protected_motion_relocations().empty()&&lane.has_motion_claim({33,31}));
        CHECK(world.completed_tick_index()==tick&&world.quantity_ledger().material_cells==census);
        CHECK(lane.active()==1&&lane.stats().revoked==0);
    }
    std::printf("M5_SWEPT_PASS_THROUGH endpoint_overlap=false actual_claim_response=true stationary_tangency_unchanged=true physical_receipts=SYNTHETIC\n");
}

void m5_relocation_never_crosses_a_foreign_full_body() {
    using namespace m5_debris::world_v2;
    for(const bool peer_first:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());Handle primary{},peer{};
        for(unsigned index=0;index<2;++index) {
            const bool is_peer=(index==0)==peer_first;
            if(is_peer)CHECK(c.edit(37,31,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
            else {make_supported(c);erase_support(c);}
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted||!activate(c,prepared.shard))return;
            (is_peer?peer:primary)=prepared.shard;
        }
        const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(33,31,brick).outcome==Outcome::Accepted);
        Lane lane(world,701,128,96,4,Contact::finite);CHECK(lane.admit({33,31},{})==m5_debris::Admission::accepted);
        std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
        const std::array<ProtectedMotionClaim,1> claims{{{33,31,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        auto moved=next_poses(c);for(auto& pose:moved)if(pose.shard==primary){pose.x+=4;pose.vx=240;pose.sleeping=false;}
        CHECK(c.accept_motion(moved).outcome==Outcome::DestinationUnavailable);
        CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
        CHECK(c.protected_motion_relocations().empty()&&!c.protected_motion_response_pending());
        CHECK(!c.motion_diagnostic().material_committed&&!c.motion_diagnostic().occupancy_committed);
        CHECK(lane.has_motion_claim({33,31})&&lane.active()==1&&lane.stats().revoked==0);
        CHECK(world.transient_obstacle_at(37,31)!=0&&world.stored_material(38,31)==Material::Empty);
        CHECK(world.completed_tick_index()==tick&&world.quantity_ledger().material_cells==census);
    }
    std::printf("M5_FOREIGN_FULL_RELOCATION crossing_cell37_to_empty38=REFUSED reversed_ids=2 custody=UNCHANGED physical_receipts=SYNTHETIC\n");
}

void m5_extreme_solver_velocity_refuses_before_quantization() {
    using namespace m5_debris::world_v2;
    for(const double speed:{1024.,1e30}) {
    World world;const RectI64 region{0,0,128,96};
    world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
    Coordinator c(world,small_config());make_supported(c);erase_support(c);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if(prepared.outcome!=Outcome::Accepted||!activate(c,prepared.shard))return;
    const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(33,31,brick).outcome==Outcome::Accepted);
    Lane lane(world,619,128,96,4,Contact::finite);CHECK(lane.admit({33,31},{})==m5_debris::Admission::accepted);
    std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
    const std::array<ProtectedMotionClaim,1> claims{{{33,31,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
    auto motion=next_poses(c);motion[0].x+=1;motion[0].vx=static_cast<double>(static_cast<float>(speed));motion[0].sleeping=false;
    CHECK(c.accept_motion(motion).outcome==Outcome::Unsupported);
    const auto predicate=std::string_view(c.motion_diagnostic().predicate);
    if(speed==1024.)CHECK(predicate=="contact_velocity_capacity");
    else CHECK(predicate=="contact_velocity_capacity"||predicate=="contact_unilateral_chain_response_invalid");
    CHECK(!c.motion_diagnostic().material_committed&&!c.motion_diagnostic().occupancy_committed);
    CHECK(lane.has_motion_claim({33,31})&&lane.active()==1&&lane.stats().revoked==0);
    CHECK(world.completed_tick_index()==tick&&world.quantity_ledger().material_cells==census);
    }
    std::printf("M5_CONTACT_VELOCITY_RANGE finite_extreme=REFUSED conversion_domain=PRECHECKED custody=UNCHANGED physical_receipts=SYNTHETIC\n");
}

void m5_compact_swept_claim_response_retains_exact_frontier() {
    using namespace m5_debris::world_v2;
    World world;const RectI64 region{0,0,192,128};
    world.reserve_region({-32,-32,256,192});world.reserve_temperature_region({-32,-32,256,192});
    world.set_simulation_region(region);world.configure_transient_obstacles(region,true);
    auto config=small_config();config.world_bounds={0,0,192,128};OriginalInitialFixture fixture;
    fixture.origin_x=64;fixture.origin_y=32;fixture.material=Material::RedBrick;fixture.indices={32U*192U+64U};
    config.original_initial=fixture;Coordinator c(world,config);
    const Payload brick{Material::RedBrick,0,0,200};CHECK(c.edit(64,32,brick).outcome==Outcome::Accepted);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
    const auto* parent=c.registry().find(prepared.shard);const auto physical=CoordinatorTestAccess::body(c,prepared.shard)->pose;
    const auto rect=parent->geometry().shapes.front();
    const int carrier_x=static_cast<int>(physical.x)+rect.x+2,carrier_y=static_cast<int>(physical.y)+rect.y;
    CHECK(c.edit(carrier_x,carrier_y,brick).outcome==Outcome::Accepted);
    Lane lane(world,331,192,128,4,Contact::finite);CHECK(lane.admit({carrier_x,carrier_y},{})==m5_debris::Admission::accepted);
    std::array<MotionClaim,1> raw{};CHECK(lane.copy_motion_claims(raw)==1);
    const std::array<ProtectedMotionClaim,1> claims{{{carrier_x,carrier_y,brick,raw[0].serial,0,0,0,raw[0].witness,true}}};
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    FragmentCandidate candidate;FragmentReservation reservation;
    const auto ready=c.prepare_original_compact(prepared.shard,candidate,reservation);CHECK(ready==Outcome::Accepted);
    if(ready!=Outcome::Accepted)return;
    MicrofragmentInstallation installed;installed.reservation=reservation;installed.mass=candidate.capture.mass;
    CHECK(microfragment_detail::row_run_cover(candidate.capture,installed.shapes,installed.shape_count)==Outcome::Accepted);
    auto& observed=installed.observation;observed.resource={1000,2000,7,reservation.generation};
    observed.transaction=reservation.transaction;observed.reservation_generation=reservation.generation;
    observed.component_digest=candidate.capture.component_digest;observed.geometry_revision=kMicrofragmentGeometryRevision;
    observed.pose_serial=1;observed.x=physical.x;observed.y=physical.y;
    const FragmentPhysicalReceipt frozen{reservation,FragmentPhysicalKind::SourceFrozen,19,0,
        parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,physical};
    CHECK(c.admit_original_compact(installed,frozen)==Outcome::Accepted);
    CHECK(c.m4_owner_readback().active_count==0&&c.registry().microfragment_count()==1);
    auto completed=c.registry().microfragment().observation;++completed.physics_step;++completed.pose_serial;
    completed.x+=3;completed.vx=180;completed.sleeping=false;
    const auto census=world.quantity_ledger().material_cells;
    const auto result=c.accept_motion_with_micro({},completed);CHECK(result.outcome==Outcome::Accepted);
    if(result.outcome!=Outcome::Accepted) {std::fprintf(stderr,"COMPACT CONTACT %s / %s\n",c.motion_diagnostic().predicate,result.detail);return;}
    CHECK(c.protected_motion_responses().size()==1&&c.protected_motion_responses()[0].compact_slot==0);
    const auto& response=c.protected_motion_responses()[0];CHECK(response.compact_before==completed);
    CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
    auto wrong=response.compact_after;++wrong.pose_serial;
    CHECK(c.acknowledge_protected_motion_response({},std::span(&wrong,1)).outcome==Outcome::Stale);
    wrong=response.compact_after;wrong.x+=.01;
    CHECK(c.acknowledge_protected_motion_response({},std::span(&wrong,1)).outcome==Outcome::Stale);
    CHECK(c.acknowledge_protected_motion_response({},std::span(&response.compact_after,1)).outcome==Outcome::Accepted);
    CHECK(c.registry().microfragment().observation==response.compact_after);
    CHECK(c.registry().microfragment().segments_since_tick==1);
    CHECK(world.completed_tick_index()==0&&world.quantity_ledger().material_cells==census);
    CHECK(lane.active()==1&&lane.stats().revoked==0&&c.registry().microfragment().inventory().size()==1);
    std::printf("M5_COMPACT_FORWARD_NATIVE endpoint_overlap=false same_pose=true same_clock=true same_claim=true physical_receipts=SYNTHETIC\n");
}

void m5_multiple_coherent_contacts_commit_one_complete_claim_batch() {
    using namespace m5_debris::world_v2;
    for(const bool reversed:{false,true}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());
        for(int index=0;index<2;++index) {
            const int side=reversed?1-index:index,x=30+40*side,y=30+20*side;
            make_supported(c,x,y);erase_support(c,x,y);const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        }
        const Payload brick{Material::RedBrick,0,0,200};
        CHECK(c.edit(34,31,brick).outcome==Outcome::Accepted);CHECK(c.edit(74,51,brick).outcome==Outcome::Accepted);
        Lane lane(world,337,128,96,4,Contact::finite);
        for(int index=0;index<2;++index) {
            const int side=reversed?1-index:index;CHECK(lane.admit({34+40*side,31+20*side},{})==m5_debris::Admission::accepted);
        }
        std::array<MotionClaim,2> raw{};CHECK(lane.copy_motion_claims(raw)==2);
        std::array<ProtectedMotionClaim,2> claims{};
        for(std::size_t index=0;index<2;++index)claims[index]={raw[index].position.x,raw[index].position.y,
            brick,raw[index].serial,0,0,0,raw[index].witness,true};
        std::sort(claims.begin(),claims.end(),[](const auto& a,const auto& b){return std::pair{a.y,a.x}<std::pair{b.y,b.x};});
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        const auto census=world.quantity_ledger().material_cells;auto moving=next_poses(c);
        for(auto& pose:moving){pose.x+=2;pose.vx=60;pose.sleeping=false;}
        CHECK(c.accept_motion(moving).outcome==Outcome::Accepted);
        CHECK(c.protected_motion_responses().size()==2&&c.protected_motion_relocations().size()==2);
        CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
        auto acknowledged=next_poses(c);
        for(auto& pose:acknowledged)for(const auto& response:c.protected_motion_responses())if(response.before.shard==pose.shard) {
            const auto serial=pose.pose_serial;pose=response.after;pose.pose_serial=serial;
        }
        auto incomplete=acknowledged;incomplete.pop_back();
        CHECK(c.acknowledge_protected_motion_response(incomplete).outcome==Outcome::Stale);
        CHECK(c.protected_motion_response_pending());
        CHECK(c.acknowledge_protected_motion_response(acknowledged).outcome==Outcome::Accepted);
        const auto completed=lane.completed();CHECK(completed.motion.size()==2&&completed.stats.revoked==0);
        for(const auto& particle:completed.motion) {
            const auto original=std::find_if(claims.begin(),claims.end(),[&](const auto& claim){return claim.serial==particle.id;});
            CHECK(original!=claims.end());if(original==claims.end())continue;
            CHECK(floor_cell(particle.q)==(m5_debris::Pos{static_cast<int>(original->x)+1,static_cast<int>(original->y)}));
            CHECK(world.transient_obstacle_at(original->x+1,original->y)==0);
        }
        CHECK(world.quantity_ledger().material_cells==census&&world.completed_tick_index()==1);
    }
    std::printf("M5_MULTIPLE_CLAIM_CONTACT bodies=2 claims=2 reversed_identity_controls=2 incomplete_ack=REFUSED physical_receipts=SYNTHETIC\n");
}

void m5_oblique_obstruction_frontier_has_unilateral_cardinal_chain_response() {
    using namespace m5_debris::world_v2;
    World world;const RectI64 region{0,0,128,96};
    world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
    Coordinator c(world,small_config());make_supported(c,20,40);erase_support(c,20,40);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
    // Actual selected-engine v3 s4/w1 failed frontier, replayed here only as
    // synthetic physical receipts. The genuine engine continuation is separate.
    auto before=next_poses(c);before[0].x=21.877077102661133;before[0].y=39.07151412963867;
    before[0].rotation=-0.02821178175508976;before[0].vx=33.437503814697266;
    before[0].angular_velocity=-1.3541665077209473;before[0].sleeping=false;
    CHECK(c.accept_motion(before).outcome==Outcome::Accepted);
    const Payload brick{Material::RedBrick,0,0,200};
    CHECK(c.edit(26,40,brick).outcome==Outcome::Accepted);CHECK(c.edit(27,40,brick).outcome==Outcome::Accepted);
    Lane lane(world,347,128,96,4,Contact::finite);
    CHECK(lane.admit({26,40},{})==m5_debris::Admission::accepted);CHECK(lane.admit({27,40},{})==m5_debris::Admission::accepted);
    std::array<MotionClaim,2> raw{};CHECK(lane.copy_motion_claims(raw)==2);
    std::array<ProtectedMotionClaim,2> claims{};
    for(std::size_t i=0;i<2;++i)claims[i]={raw[i].position.x,raw[i].position.y,brick,raw[i].serial,0,0,0,raw[i].witness,true};
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    const auto census=world.quantity_ledger().material_cells;
    auto after=next_poses(c);after[0].x=22.002735137939453;after[0].y=39.08605194091797;
    after[0].rotation=-0.03385414183139801;
    const auto result=c.accept_motion(after);CHECK(result.outcome==Outcome::Accepted);
    if(result.outcome!=Outcome::Accepted){std::fprintf(stderr,"OBLIQUE FRONTIER %s\n",c.motion_diagnostic().predicate);return;}
    CHECK(c.protected_motion_relocations().size()==2&&c.protected_motion_responses().size()==1);
    const auto& response=c.protected_motion_responses()[0];
    CHECK(response.solver_constraints==2&&response.solver_additions<=2);
    CHECK(response.solver_residual<=response.solver_residual_bound);
    CHECK(response.energy_after<=response.energy_before+response.backend_rounding_energy_bound+response.numerical_energy_bound);
    CHECK(std::abs(c.protected_motion_relocations()[0].normal_y)>0);
    CHECK(lane.accept_owner_relocations(c.protected_motion_relocations()));
    auto acknowledgement=response.after;++acknowledgement.pose_serial;
    CHECK(c.acknowledge_protected_motion_response(std::span(&acknowledgement,1)).outcome==Outcome::Accepted);
    CHECK(lane.active()==2&&lane.stats().revoked==0&&world.quantity_ledger().material_cells==census);
    CHECK(lane.has_motion_claim({27,40})&&lane.has_motion_claim({28,40}));
    CHECK(lane.copy_motion_claims(raw)==2);
    CHECK(raw[1].velocity.y==0&&raw[1].residual.velocity==0);
    std::printf("M5_OBLIQUE_ADVERSE_FRONTIER original_step=15 chain=2 normal_oblique=true internal_cardinal=true exact_custody=true physical_receipts=SYNTHETIC\n");
}
