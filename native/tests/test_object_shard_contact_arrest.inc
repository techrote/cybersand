// M5-TOWER-CONTINUATION-006: opt-in contact arrest for a packed, supported
// jam. A rigid owner pushes a live RedBrick debris chain whose only chain
// direction ends in Wall. The reference refuses; with the opt-in arrest the
// owner is accepted at its exact previous pose with a finite non-energetic
// impulse, and no debris, material, claim or semantic tick changes.
void m5_opt_in_contact_arrest_resolves_packed_jam() {
    using namespace m5_debris::world_v2;
    for(const double restitution:{0.0,0.5}) {
        constexpr std::size_t chain_count=6;const int end=34+static_cast<int>(chain_count);
        World world;const RectI64 region{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
        Coordinator c(world,small_config());make_supported(c);erase_support(c);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        const Payload payload{Material::RedBrick,0,0,200};
        for(int x=34;x<end;++x)CHECK(c.edit(x,30,payload).outcome==Outcome::Accepted);
        CHECK(c.edit(end,30,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        Lane lane(world,313,128,96,chain_count+2,Contact::finite);
        for(int x=34;x<end;++x)CHECK(lane.admit({x,30},{0,18})==m5_debris::Admission::accepted);
        std::array<MotionClaim,chain_count+2> raw{};const auto count=lane.copy_motion_claims(raw);CHECK(count==chain_count);
        std::vector<ProtectedMotionClaim> claims;
        for(std::size_t i=0;i<count;++i) {const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,payload,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
        // Default off; out-of-range configurations change nothing.
        CHECK(!c.contact_arrest_enabled());
        CHECK(c.set_contact_arrest(true,-0.1).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,1.5).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,0.5,0).outcome==Outcome::Invalid);
        CHECK(c.set_contact_arrest(true,0.5,Coordinator::kContactArrestLimit+1).outcome==Outcome::Invalid);
        CHECK(!c.contact_arrest_enabled());
        const auto origin=next_poses(c);
        auto moved=origin;moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
        // The unassisted reference refusal is unchanged.
        CHECK(c.accept_motion(moved).outcome==Outcome::DestinationUnavailable);
        CHECK(std::string_view(c.motion_diagnostic().predicate)=="contact_chain_destination_unavailable");
        CHECK(c.motion_diagnostic().chain_traced);
        CHECK(!c.protected_motion_response_pending());
        CHECK(c.set_contact_arrest(true,restitution).outcome==Outcome::Accepted);
        CHECK(c.contact_arrest_enabled()&&c.contact_arrest_restitution()==restitution);
        const auto census=world.quantity_ledger().material_cells;const auto tick=world.completed_tick_index();
        const auto applied=c.accept_motion(moved);
        CHECK(applied.outcome==Outcome::Accepted);
        if(applied.outcome!=Outcome::Accepted) {std::fprintf(stderr,"ARREST REFUSED %s\n",c.motion_diagnostic().predicate);return;}
        CHECK(c.protected_motion_response_pending());
        CHECK(c.protected_motion_relocations().empty());
        CHECK(c.contact_arrests().size()==1&&!c.contact_arrests()[0].persistent);
        CHECK(c.motion_diagnostic().contact_arrests==1);
        CHECK(c.protected_motion_responses().size()==1);
        const auto response=c.protected_motion_responses()[0];
        CHECK(response.pose_rewind);
        CHECK(response.submitted.x==moved[0].x&&response.submitted.vx==moved[0].vx);
        CHECK(response.after.x==origin[0].x&&response.after.y==origin[0].y&&response.after.rotation==origin[0].rotation);
        CHECK(response.after.vx<moved[0].vx);
        CHECK(response.arrest_impulse>0);
        CHECK(response.arrest_energy_after<=response.arrest_energy_before);
        CHECK(static_cast<double>(static_cast<float>(response.after.vx))==response.after.vx);
        CHECK(world.quantity_ledger().material_cells==census&&world.completed_tick_index()==tick);
        for(int x=34;x<end;++x)CHECK(c.inspect_world(x,30)==payload&&lane.has_motion_claim({x,30}));
        // The acknowledgement must carry the exact arrested pose and velocity.
        auto acknowledgement=moved;acknowledgement[0]=response.after;acknowledgement[0].pose_serial=moved[0].pose_serial+1;
        auto unrewound=acknowledgement;unrewound[0].x=moved[0].x;
        CHECK(c.acknowledge_protected_motion_response(unrewound).outcome==Outcome::Stale);
        CHECK(c.acknowledge_protected_motion_response(acknowledgement).outcome==Outcome::Accepted);
        CHECK(!c.protected_motion_response_pending());
        // A repeat arrest at the next call is a persistent jam: full rest.
        auto again=next_poses(c);again[0].x+=2;again[0].vx=60;again[0].sleeping=false;
        CHECK(c.accept_motion(again).outcome==Outcome::Accepted);
        CHECK(c.contact_arrests().size()==1&&c.contact_arrests()[0].persistent);
        if(!c.protected_motion_responses().empty()) {
            const auto& rest=c.protected_motion_responses()[0].after;
            CHECK(rest.vx==0&&rest.vy==0&&rest.angular_velocity==0);
            CHECK(rest.x==origin[0].x&&rest.y==origin[0].y);
        }
        // Disabling restores the reference refusal at the next boundary.
        auto settled=next_poses(c);
        for(auto& pose:settled) for(const auto& r:c.protected_motion_responses()) if(r.before.shard==pose.shard) {
            const auto serial=pose.pose_serial;pose=r.after;pose.pose_serial=serial;
        }
        CHECK(c.acknowledge_protected_motion_response(settled).outcome==Outcome::Accepted);
        CHECK(c.set_contact_arrest(false,0).outcome==Outcome::Accepted);
        auto refused=next_poses(c);refused[0].x+=2;refused[0].vx=60;refused[0].sleeping=false;
        CHECK(c.accept_motion(refused).outcome==Outcome::DestinationUnavailable);
    }
}
