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
