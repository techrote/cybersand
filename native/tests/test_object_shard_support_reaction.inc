// OBJECTSHARD-RECIPROCAL-SUPPORT-001: reciprocal support reaction sidecar.
// Owner A (3x3 Wood at 30,30) pushes a live RedBrick chain on row 30 from
// x=34. The chain ends at a Wall cell or at a free 3x3 Wood body B whose rows
// start at support_y (29: centred on the chain row; 28: off-centre).
namespace support_reaction_test {
using namespace m5_debris::world_v2;
struct Setup {
    World world;
    std::unique_ptr<Coordinator> c;
    std::unique_ptr<Lane> lane;
    bool ready{};
};
constexpr int kChain=6,kEnd=34+kChain;
inline void build(Setup& s,bool body_support,int support_y) {
    const RectI64 region{0,0,128,96};
    s.world.reserve_region({-32,-32,192,160});s.world.reserve_temperature_region({-32,-32,192,160});
    s.world.set_simulation_region(region);s.world.configure_transient_obstacles(region,true);(void)s.world.tick();
    s.c=std::make_unique<Coordinator>(s.world,small_config());auto& c=*s.c;
    make_supported(c);erase_support(c);
    const auto first=discover(c);CHECK(first.outcome==Outcome::Accepted);
    if(first.outcome!=Outcome::Accepted||!activate(c,first.shard))return;
    if(body_support) {
        make_supported(c,kEnd,support_y);erase_support(c,kEnd,support_y);
        const auto second=discover(c);CHECK(second.outcome==Outcome::Accepted);
        if(second.outcome!=Outcome::Accepted||!activate(c,second.shard))return;
    }
    const Payload payload{Material::RedBrick,0,0,200};
    for(int x=34;x<kEnd;++x)CHECK(c.edit(x,30,payload).outcome==Outcome::Accepted);
    if(!body_support)CHECK(c.edit(kEnd,30,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
    s.lane=std::make_unique<Lane>(s.world,313,128,96,kChain+2,Contact::finite);
    for(int x=34;x<kEnd;++x)CHECK(s.lane->admit({x,30},{0,18})==m5_debris::Admission::accepted);
    std::vector<MotionClaim> raw(kChain+2);
    const auto count=s.lane->copy_motion_claims(std::span(raw.data(),raw.size()));CHECK(count==kChain);
    std::vector<ProtectedMotionClaim> claims;
    for(std::size_t i=0;i<count;++i){const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,payload,p.serial,
        p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    s.ready=true;
}
struct Run {
    Outcome outcome{Outcome::Invalid};
    std::vector<ProtectedMotionResponse> responses;
    SupportReaction reaction{};
    std::uint64_t reactions{};
    PoseSample a_before{},b_before{};
    double ma{},mb{};
};
// support_vx: B's submitted velocity (B stays at its pose).
inline Run run(bool body_support,int support_y,std::uint8_t mode,double restitution,double support_vx,bool repeat=false) {
    Run out;Setup s;build(s,body_support,support_y);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,restitution).outcome==Outcome::Accepted);
    c.set_support_reaction_mode(mode);
    auto moved=next_poses(c);
    moved[0].x+=2;moved[0].vx=60;moved[0].sleeping=false;
    if(body_support){moved[1].vx=support_vx;moved[1].sleeping=false;}
    out.a_before=moved[0];if(body_support)out.b_before=moved[1];
    out.ma=c.registry().find(moved[0].shard)->geometry().mass.mass;
    if(body_support)out.mb=c.registry().find(moved[1].shard)->geometry().mass.mass;
    out.outcome=c.accept_motion(moved).outcome;
    if(repeat&&out.outcome==Outcome::Accepted) {
        auto ack=moved;std::uint64_t serial=0;
        for(const auto& p:ack)serial=std::max(serial,p.pose_serial);
        for(auto& p:ack){for(const auto& r:c.protected_motion_responses())if(r.compact_slot==UINT32_MAX&&r.before.shard==p.shard)p=r.after;p.pose_serial=serial+1;}
        CHECK(c.acknowledge_protected_motion_response(ack).outcome==Outcome::Accepted);
        auto again=next_poses(c);again[0].x+=2;again[0].vx=60;again[0].sleeping=false;
        if(body_support){again[1].vx=0;again[1].sleeping=false;}
        out.a_before=again[0];if(body_support)out.b_before=again[1];
        out.outcome=c.accept_motion(again).outcome;
    }
    for(const auto& r:c.protected_motion_responses())out.responses.push_back(r);
    out.reactions=c.support_reaction_total();
    if(out.reactions)out.reaction=c.support_reactions()[(out.reactions-1)%c.support_reactions().size()];
    return out;
}
inline const ProtectedMotionResponse* response_of(const Run& r,const Handle& shard) {
    for(const auto& x:r.responses)if(x.compact_slot==UINT32_MAX&&x.before.shard==shard)return &x;
    return nullptr;
}
}

void m5_support_reaction_sidecar() {
    using namespace support_reaction_test;
    // Off is the incumbent arrest: no reaction is computed or delivered.
    const auto off=run(true,29,0,0,0);
    CHECK(off.outcome==Outcome::Accepted&&off.reactions==0&&off.responses.size()==1&&off.responses[0].pose_rewind);
    // Immovable wall: shadow and deliver record Immovable and change nothing.
    for(const std::uint8_t mode:{std::uint8_t{1},std::uint8_t{2}}) {
        const auto wall_off=run(false,29,0,0,0),wall=run(false,29,mode,0,0);
        CHECK(wall.outcome==Outcome::Accepted&&wall.reactions==1&&wall.reaction.outcome==SupportReactionOutcome::Immovable&&
            wall.reaction.kind==SupportKind::Solid);
        CHECK(wall.responses.size()==1&&wall_off.responses.size()==1&&wall.responses[0].after.vx==wall_off.responses[0].after.vx&&
            wall.responses[0].after.angular_velocity==wall_off.responses[0].after.angular_velocity);
    }
    // Shadow on a movable body: the reaction is computed, nothing changes.
    const auto shadow=run(true,29,1,0,0);
    CHECK(shadow.outcome==Outcome::Accepted&&shadow.reaction.outcome==SupportReactionOutcome::Shadow&&
        shadow.reaction.kind==SupportKind::FullBody);
    CHECK(shadow.responses.size()==1&&shadow.responses[0].after.vx==off.responses[0].after.vx&&
        shadow.responses[0].after.vy==off.responses[0].after.vy&&
        shadow.responses[0].after.angular_velocity==off.responses[0].after.angular_velocity);
    CHECK(shadow.reaction.impulse>0&&shadow.reaction.impulse<shadow.reaction.arrest_impulse&&
        shadow.reaction.energy_after<=shadow.reaction.energy_before);
    // Deliver, centred support: one reciprocal response, normal momentum
    // conserved, owner no longer fully stopped, negligible support spin.
    const auto centred=run(true,29,2,0,0);
    CHECK(centred.outcome==Outcome::Accepted&&centred.reaction.outcome==SupportReactionOutcome::Delivered);
    const auto* a=response_of(centred,centred.a_before.shard);const auto* b=response_of(centred,centred.b_before.shard);
    CHECK(a&&b&&a->pose_rewind&&!b->pose_rewind&&centred.responses.size()==2);
    if(a&&b) {
        const double pa=centred.ma*(a->after.vx-centred.a_before.vx),pb=centred.mb*(b->after.vx-centred.b_before.vx);
        CHECK(std::abs(pa+pb)<=1e-4*std::abs(pb));
        CHECK(b->after.vx>0&&a->after.vx>off.responses[0].after.vx);
        CHECK(b->after.x==centred.b_before.x&&b->after.y==centred.b_before.y&&b->before.vx==centred.b_before.vx);
        CHECK(std::abs(b->after.angular_velocity)<1e-6&&static_cast<double>(static_cast<float>(b->after.vx))==b->after.vx);
        CHECK(centred.reaction.energy_after<=centred.reaction.energy_before);
    }
    // Off-centre: the chain meets B's bottom row, so B also spins.
    const auto tilted=run(true,28,2,0,0);
    const auto* tb=response_of(tilted,tilted.b_before.shard);
    CHECK(tilted.reaction.outcome==SupportReactionOutcome::Delivered&&tb&&tb->after.angular_velocity<0&&
        tilted.reaction.support_dw<0);
    // Bounce restitution raises the impulse, never above the one-sided arrest's.
    const auto bounce=run(true,29,2,.35,0);
    CHECK(bounce.reaction.outcome==SupportReactionOutcome::Delivered&&bounce.reaction.impulse>centred.reaction.impulse&&
        bounce.reaction.energy_after<=bounce.reaction.energy_before);
    // Counter-moving support: larger closing speed, larger impulse.
    const auto counter=run(true,29,2,0,-30);
    CHECK(counter.reaction.outcome==SupportReactionOutcome::Delivered&&counter.reaction.impulse>centred.reaction.impulse);
    // Support already leaving faster than the owner arrives: no reaction, and
    // the incumbent arrest is unchanged.
    const auto leaving=run(true,29,2,0,100),leaving_off=run(true,29,0,0,100);
    CHECK(leaving.reaction.outcome==SupportReactionOutcome::Separating&&leaving.responses.size()==leaving_off.responses.size());
    if(!leaving.responses.empty()&&!leaving_off.responses.empty())
        CHECK(leaving.responses[0].after.vx==leaving_off.responses[0].after.vx);
    // Persistent (resting) arrest: the owner rests and its incident momentum
    // still reaches the support exactly once per accepted call.
    const auto rest=run(true,29,2,0,0,true);
    const auto* ra=response_of(rest,rest.a_before.shard);const auto* rb=response_of(rest,rest.b_before.shard);
    CHECK(rest.outcome==Outcome::Accepted&&rest.reaction.persistent&&rest.reaction.outcome==SupportReactionOutcome::Delivered);
    CHECK(ra&&rb&&ra->after.vx==0&&ra->after.vy==0&&rb->after.vx>0&&rest.responses.size()==2);
    std::printf("M5_SUPPORT_REACTION {\"arrest_impulse\":%.6g,\"centred_impulse\":%.6g,\"centred_support_dvx\":%.6g,"
        "\"tilted_support_dw\":%.6g,\"bounce_impulse\":%.6g,\"counter_impulse\":%.6g,\"resting_impulse\":%.6g,"
        "\"energy_before\":%.6g,\"energy_after\":%.6g,\"owner_mass\":%.6g,\"support_mass\":%.6g}\n",
        centred.reaction.arrest_impulse,centred.reaction.impulse,centred.reaction.support_dvx,tilted.reaction.support_dw,
        bounce.reaction.impulse,counter.reaction.impulse,rest.reaction.impulse,centred.reaction.energy_before,
        centred.reaction.energy_after,centred.ma,centred.mb);
}
