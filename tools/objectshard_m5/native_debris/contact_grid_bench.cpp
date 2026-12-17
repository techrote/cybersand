// Standalone matched-build probe. Reuse the real coordinator fixture and helpers.
// Compile this translation unit instead of the coordinator test, never alongside it.
#define main coordinator_suite_main
#include "../../../native/tests/test_object_shard_coordinator.cpp"
#undef main

int main() {
    using namespace m5_debris::world_v2;
    for (int rows : {4,16,32,64}) for(int cols : {4,16,64}) {
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());
        const Payload payload{Material::RedBrick,0,0,200};
        for(int y=10;y<10+rows;++y)for(int x=30;x<33;++x)CHECK(c.edit(x,y,payload).outcome==Outcome::Accepted);
        const auto prepared=discover(c);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)){std::puts("no discovery");return 2;}
        for(int y=10;y<10+rows;++y)for(int x=34;x<34+cols;++x)CHECK(c.edit(x,y,payload).outcome==Outcome::Accepted);
        Lane lane(world,313,128,96,rows*cols,Contact::finite);
        for(int y=10;y<10+rows;++y)for(int x=34;x<34+cols;++x)CHECK(lane.admit({x,y},{0,18})==m5_debris::Admission::accepted);
        std::vector<MotionClaim> raw(rows*cols);const auto count=lane.copy_motion_claims(raw);CHECK(count==raw.size());
        std::vector<ProtectedMotionClaim> claims;
        for(const auto& p:raw)claims.push_back({p.position.x,p.position.y,payload,p.serial,p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        auto moved=next_poses(c);moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
        const auto start=std::chrono::steady_clock::now();
        const auto applied=c.accept_motion(moved);
        const auto dt=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-start).count();
        const auto start2=std::chrono::steady_clock::now();
        if(!lane.accept_owner_relocations(c.protected_motion_relocations()))return 3;
        const auto dt2=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-start2).count();
        std::printf("LANE %d %d %lld\n",rows,cols,(long long)dt2);
        std::printf("CHAIN %d %d %zu %lld %d %s\n",rows,cols,c.protected_motion_relocations().size(),(long long)dt,int(applied.outcome),c.motion_diagnostic().predicate);
        if(failures || applied.outcome!=Outcome::Accepted || c.protected_motion_relocations().size()!=count)return 1;
        for(const auto& m:c.protected_motion_relocations()){
            CHECK(m.claim==claims.at(m.claim.serial-1));
            std::printf("MOVE %llu %lld %lld %d %d %d %llu %llu %llu %llu %u %a %a %a %a %a %a\n",
              (unsigned long long)m.claim.serial,(long long)m.to_x,(long long)m.to_y,m.velocity_qx,m.velocity_qy,
              int(m.velocity_residual),(unsigned long long)m.destination_witness.watch_generation,
              (unsigned long long)m.destination_witness.incarnation,(unsigned long long)m.destination_witness.revision,
              (unsigned long long)m.owner.id,m.owner_compact_slot,m.normal_x,m.normal_y,m.contact_fraction,m.contact_fraction_lower,m.impulse_x,m.impulse_y);
        }
        for(const auto& r:c.protected_motion_responses())
            std::printf("OWNER %a %a %a %a %a %a %a %a %u %u\n",r.after.vx,r.after.vy,r.after.angular_velocity,r.impulse_x,r.impulse_y,r.angular_impulse,r.energy_before,r.energy_after,r.solver_constraints,r.solver_additions);
        if(failures)return 1;
    }
}
