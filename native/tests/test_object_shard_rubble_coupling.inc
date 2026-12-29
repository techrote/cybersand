// OBJECTSHARD-P1-RUBBLE-COUPLING-001: two full bodies pressed into the same
// RedBrick chain from both ends are each other's proven support.
namespace rubble_coupling_test {
using namespace support_reaction_test;
struct Pair {
    Outcome outcome{Outcome::Invalid};
    const ProtectedMotionResponse* a{};const ProtectedMotionResponse* b{};
    std::vector<ProtectedMotionResponse> responses;
    PoseSample a_in{},b_in{};double ma{},mb{},ia{},ib{};
    std::uint64_t pairs{},delivered{},reverted{};
    RubblePairRecord record{};
};
inline Pair press(std::uint8_t coupling,std::uint8_t reaction,double va,double vb,bool refuse=false) {
    Pair out;Setup s;build(s,true,29);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    c.set_support_reaction_mode(reaction);CHECK(c.set_rubble_coupling_mode(coupling));
    auto moved=next_poses(c);
    moved[0].x+=2;moved[0].vx=va;moved[0].sleeping=false;
    if(vb<0)moved[1].x-=2;
    moved[1].vx=vb;moved[1].sleeping=false;
    if(refuse)moved[0].pose_serial=0;
    out.a_in=moved[0];out.b_in=moved[1];
    const auto& ga=c.registry().find(moved[0].shard)->geometry().mass;const auto& gb=c.registry().find(moved[1].shard)->geometry().mass;
    out.ma=static_cast<float>(ga.mass);out.mb=static_cast<float>(gb.mass);out.ia=static_cast<float>(ga.inertia);out.ib=static_cast<float>(gb.inertia);
    out.outcome=c.accept_motion(moved).outcome;
    for(const auto& r:c.protected_motion_responses())out.responses.push_back(r);
    for(const auto& r:out.responses){if(r.before.shard==moved[0].shard)out.a=&r;if(r.before.shard==moved[1].shard)out.b=&r;}
    out.pairs=c.rubble_pair_total();
    out.delivered=c.lifetime_metrics().support_reactions_delivered;out.reverted=c.lifetime_metrics().support_reactions_reverted;
    if(out.pairs)out.record=c.rubble_pair_records()[(out.pairs-1)%c.rubble_pair_records().size()];
    return out;
}
}

void m5_rubble_pair_coupling() {
    using namespace rubble_coupling_test;
    // Off: both owners keep their incumbent one-sided arrests; no pair record.
    const auto off=press(0,0,60,-20);
    CHECK(off.outcome==Outcome::Accepted&&off.pairs==0&&off.a&&off.b&&off.a->pose_rewind&&off.b->pose_rewind);
    const auto on=press(1,0,60,-20);
    CHECK(on.outcome==Outcome::Accepted&&on.pairs==1&&on.a&&on.b&&on.a->pose_rewind&&on.b->pose_rewind);
    if(on.a&&on.b&&off.a&&off.b) {
        // Same rewound poses as the incumbent: no mask, claim or custody change.
        CHECK(on.a->after.x==off.a->after.x&&on.a->after.y==off.a->after.y&&on.b->after.x==off.b->after.x);
        const double p_in=on.ma*on.a_in.vx+on.mb*on.b_in.vx;
        const double p_out=on.ma*on.a->after.vx+on.mb*on.b->after.vx;
        const double p_off=off.ma*off.a->after.vx+off.mb*off.b->after.vx;
        const double py=on.ma*on.a->after.vy+on.mb*on.b->after.vy;
        const double ke_in=.5*on.ma*on.a_in.vx*on.a_in.vx+.5*on.mb*on.b_in.vx*on.b_in.vx;
        const double ke_out=.5*on.ma*(on.a->after.vx*on.a->after.vx+on.a->after.vy*on.a->after.vy)+.5*on.ia*on.a->after.angular_velocity*on.a->after.angular_velocity+
            .5*on.mb*(on.b->after.vx*on.b->after.vx+on.b->after.vy*on.b->after.vy)+.5*on.ib*on.b->after.angular_velocity*on.b->after.angular_velocity;
        std::printf("M5_RUBBLE_PAIR {\"p_in\":%.6f,\"p_out\":%.6f,\"p_off\":%.6f,\"py\":%.6f,\"ke_in\":%.6f,\"ke_out\":%.6f,\"va\":%.6f,\"vb\":%.6f,\"j\":%.6f,\"approach\":%.6f}\n",
            p_in,p_out,p_off,py,ke_in,ke_out,on.a->after.vx,on.b->after.vx,on.record.impulse,on.record.approach);
        // Equal and opposite exchange: linear momentum along the normal kept.
        CHECK(std::abs(p_out-p_in)<=1e-3*std::abs(p_in)+1e-4);
        // The incumbent deletes part of it (two one-sided stops): the defect.
        CHECK(std::abs(p_off-p_in)>0.1*std::abs(p_in));
        CHECK(ke_out<=ke_in*(1+1e-6));
        CHECK(on.record.impulse>0&&on.record.energy_after<=on.record.energy_before);
        const bool ab=on.record.a==on.a_in.shard&&on.record.b==on.b_in.shard,ba=on.record.a==on.b_in.shard&&on.record.b==on.a_in.shard;
        CHECK((ab||ba)&&on.record.serial==1&&on.record.kind==2);
        // Central exchange: both owners leave with one common normal velocity.
        CHECK(std::abs(on.a->after.vx-on.b->after.vx)<=1e-3);
        CHECK(ab?(on.record.a_body_generation==on.a_in.body_generation&&on.record.b_body_generation==on.b_in.body_generation):
            (on.record.a_body_generation==on.b_in.body_generation&&on.record.b_body_generation==on.a_in.body_generation));
    }
    // With Deliver, the pair exchange replaces the reciprocal: nothing is
    // delivered or reverted in addition (no double credit).
    const auto deliver=press(1,2,60,-20);
    CHECK(deliver.outcome==Outcome::Accepted&&deliver.pairs==1&&deliver.delivered==0&&deliver.reverted==0);
    if(deliver.a&&deliver.b&&on.a&&on.b)
        CHECK(deliver.a->after.vx==on.a->after.vx&&deliver.b->after.vx==on.b->after.vx);
    // A refused cohort publishes nothing.
    const auto refused=press(1,0,60,-20,true);
    CHECK(refused.outcome!=Outcome::Accepted&&refused.pairs==0);
    // Only A pressing (B not pressing back): one-sided exchange, B takes the
    // exact opposite share as a published velocity response.
    const auto one=press(1,0,60,20);
    CHECK(one.outcome==Outcome::Accepted&&one.pairs==1&&one.record.kind==1&&one.a&&one.b&&one.a->pose_rewind&&!one.b->pose_rewind);
    if(one.a&&one.b) {
        const double pin=one.ma*one.a_in.vx+one.mb*one.b_in.vx,pout=one.ma*one.a->after.vx+one.mb*one.b->after.vx;
        CHECK(std::abs(pout-pin)<=1e-3*std::abs(pin)+1e-4);
        CHECK(one.a->after.vx>=one.b->after.vx-1e-4&&one.a->after.vx<=one.b->after.vx+1e-4);
        std::printf("M5_RUBBLE_ONE_SIDED {\"p_in\":%.6f,\"p_out\":%.6f,\"va\":%.6f,\"vb\":%.6f}\n",pin,pout,one.a->after.vx,one.b->after.vx);
    }
    std::printf("M5_RUBBLE_PAIR_CONTROLS off_pairs=%llu deliver_delivered=%llu deliver_reverted=%llu refused_pairs=%llu one_sided_records=%llu\n",
        (unsigned long long)off.pairs,(unsigned long long)deliver.delivered,(unsigned long long)deliver.reverted,
        (unsigned long long)refused.pairs,(unsigned long long)one.pairs);
}

// OBJECTSHARD-P1-RUBBLE-COUPLING-001 chain alignment. A barely pressed, barely
// tilted owner against a row pinned by a full body: the incumbent law (any
// positive alignment) may squeeze the pinned claim out sideways, nearly
// perpendicular to the normal, for a microscopic normal clearance. With
// coupling only the octant components of the normal are admissible: the
// pinned row is a proven support and the owner is arrested against it.
namespace rubble_coupling_test {
struct Squeeze {
    Outcome outcome{Outcome::Invalid};
    std::size_t lateral{},along{};
    std::uint64_t pairs{},arrests{};
    bool a_rewind{};
    double worst_alignment{1};
};
inline Squeeze squeeze(std::uint8_t coupling,double dx,double rotation) {
    Squeeze out;Setup s;build(s,true,29);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);CHECK(c.set_rubble_coupling_mode(coupling));
    auto moved=next_poses(c);
    moved[0].x+=dx;moved[0].rotation+=rotation;moved[0].vx=6;moved[0].sleeping=false;
    moved[1].vx=0;moved[1].sleeping=false;
    out.outcome=c.accept_motion(moved).outcome;
    for(const auto& m:c.protected_motion_relocations()) {
        const double ax=m.to_x>m.claim.x?1:m.to_x<m.claim.x?-1:0,ay=m.to_y>m.claim.y?1:m.to_y<m.claim.y?-1:0;
        out.worst_alignment=std::min(out.worst_alignment,ax*m.normal_x+ay*m.normal_y);
        if(m.to_y!=m.claim.y)++out.lateral;else ++out.along;
    }
    for(const auto& r:c.protected_motion_responses())if(r.compact_slot==UINT32_MAX&&r.before.shard==moved[0].shard)out.a_rewind=r.pose_rewind;
    out.pairs=c.rubble_pair_total();out.arrests=c.contact_arrests().size();
    return out;
}
}

void m5_rubble_chain_alignment() {
    using namespace rubble_coupling_test;
    // Incumbent (off), the knife-edge: 1e-3 of penetration and a 1e-3 tilt
    // squeeze the pinned claim sideways (alignment ~ the tilt, no arrest);
    // 2e-3 of penetration with a 2e-4 tilt cannot clear 8 sin(tilt) and is
    // arrested instead. A noise-level tilt decides the load path.
    const auto edge=squeeze(0,1.001,-1e-3),deeper=squeeze(0,1.002,-2e-4);
    CHECK(edge.outcome==Outcome::Accepted&&edge.lateral==1&&edge.worst_alignment<0.01&&!edge.a_rewind);
    CHECK(deeper.outcome==Outcome::Accepted&&deeper.lateral==0&&deeper.a_rewind);
    // Coupling: no near-tangential move anywhere on the grid; wherever the
    // incumbent squeezes, the owner is instead arrested against the pinned
    // row (its proven full-body support) with one coupled exchange.
    std::size_t grid=0,incumbent_squeezes=0,coupled_arrests=0;
    for(const double dx:{1.0005,1.001,1.002,1.005,1.01,1.02}) for(const double rotation:{2e-4,-2e-4,1e-3,-1e-3,4e-3,-4e-3}) {
        const auto off=squeeze(0,dx,rotation),on=squeeze(1,dx,rotation);++grid;
        CHECK(off.outcome==Outcome::Accepted&&on.outcome==Outcome::Accepted&&on.lateral==0);
        CHECK(on.worst_alignment>=Coordinator::kCouplingChainAlignment);
        if(off.lateral) {
            ++incumbent_squeezes;
            CHECK(off.worst_alignment<0.01&&on.a_rewind&&on.pairs==1&&on.arrests==1);
            coupled_arrests+=on.a_rewind&&on.pairs==1;
        }
        // Where the incumbent already arrests, the coupled run arrests too.
        if(off.a_rewind)CHECK(on.a_rewind);
    }
    CHECK(incumbent_squeezes>=10&&coupled_arrests==incumbent_squeezes);
    std::printf("M5_RUBBLE_CHAIN_ALIGNMENT grid=%zu incumbent_squeezes=%zu coupled_arrests=%zu edge_alignment=%.6f\n",
        grid,incumbent_squeezes,coupled_arrests,edge.worst_alignment);
}

// OBJECTSHARD-P1-RUBBLE-COUPLING-001 slide arrest. A owner pressed into the
// pinned row (+x, the support axis) while also moving along it (y): with
// coupling, the accepted pose keeps the y translation at the previous x and
// rotation (rounded as binary32); coupling off keeps the exact previous pose.
// A slide the re-plan cannot admit (a rubble claim in its path, pinned under
// Wall) takes the existing stop. Every outcome is an accepted cohort. Static
// terrain is not a native jam (Rapier owns it), so it is not exercised here.
namespace rubble_coupling_test {
struct Slide {
    Outcome outcome{Outcome::Invalid};
    PoseSample before{},after{};
    bool rewind{},slide{};
    std::uint64_t slides{},fallbacks{},pairs{};
};
inline Slide slide(std::uint8_t coupling,double dy,bool pinned_claim=false) {
    Slide out;Setup s;build(s,true,29);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);CHECK(c.set_rubble_coupling_mode(coupling));
    if(pinned_claim) {
        const Payload brick{Material::RedBrick,0,0,200};
        CHECK(c.edit(31,28,brick).outcome==Outcome::Accepted);
        CHECK(c.edit(31,27,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
        CHECK(s.lane->admit({31,28},{0,0})==m5_debris::Admission::accepted);
        std::vector<MotionClaim> raw(kChain+2);
        const auto count=s.lane->copy_motion_claims(std::span(raw.data(),raw.size()));CHECK(count==kChain+1);
        std::vector<ProtectedMotionClaim> claims;
        for(std::size_t i=0;i<count;++i){const auto& p=raw[i];claims.push_back({p.position.x,p.position.y,brick,p.serial,
            p.velocity.x,p.velocity.y,p.residual.velocity,p.witness,true});}
        std::sort(claims.begin(),claims.end(),[](const auto& a,const auto& b){return std::pair{a.y,a.x}<std::pair{b.y,b.x};});
        CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    }
    auto moved=next_poses(c);out.before=moved[0];
    moved[0].x+=2;moved[0].y+=dy;moved[0].vx=60;moved[0].vy=dy*60;moved[0].sleeping=false;
    moved[1].vx=0;moved[1].sleeping=false;
    out.outcome=c.accept_motion(moved).outcome;
    for(const auto& r:c.protected_motion_responses())
        if(r.compact_slot==UINT32_MAX&&r.before.shard==moved[0].shard){out.after=r.after;out.rewind=r.pose_rewind;out.slide=r.slide;}
    const auto m=c.lifetime_metrics();out.slides=m.coupled_slide_arrests;out.fallbacks=m.coupled_slide_fallbacks;
    out.pairs=c.rubble_pair_total();
    return out;
}
}

void m5_rubble_slide_arrest() {
    using namespace rubble_coupling_test;
    const auto off=slide(0,0.25),on=slide(1,0.25),up=slide(1,-0.25),still=slide(1,0.0);
    // Coupling off: the incumbent exact previous pose.
    CHECK(off.outcome==Outcome::Accepted&&off.rewind&&!off.slide&&off.slides==0);
    CHECK(off.after.x==off.before.x&&off.after.y==off.before.y&&off.after.rotation==off.before.rotation);
    // Coupled: no motion into the support (x), the free y motion kept.
    CHECK(on.outcome==Outcome::Accepted&&on.rewind&&on.slide&&on.slides==1&&on.fallbacks==0&&on.pairs==1);
    CHECK(on.after.x==on.before.x&&on.after.rotation==on.before.rotation);
    CHECK(on.after.y==static_cast<double>(static_cast<float>(on.before.y+0.25)));
    CHECK(up.outcome==Outcome::Accepted&&up.slide&&up.after.y==static_cast<double>(static_cast<float>(up.before.y-0.25)));
    // Nothing to keep: the exact previous pose, not a slide.
    CHECK(still.outcome==Outcome::Accepted&&still.rewind&&!still.slide&&still.slides==0&&
        still.after.x==still.before.x&&still.after.y==still.before.y);
    // A slide into a pinned claim cannot be admitted: the existing stop
    // (the submitted path meets the row first, at fraction 0.5).
    const auto blocked=slide(1,-1.5,true),blocked_off=slide(0,-1.5,true);
    CHECK(blocked.outcome==Outcome::Accepted&&blocked.rewind&&!blocked.slide&&blocked.fallbacks>=1&&
        blocked.after.x==blocked.before.x&&blocked.after.y==blocked.before.y&&blocked.after.rotation==blocked.before.rotation);
    CHECK(blocked_off.outcome==blocked.outcome&&blocked_off.after.x==blocked.after.x&&blocked_off.after.y==blocked.after.y);
    std::printf("M5_RUBBLE_SLIDE_ARREST on_dy=%.6f up_dy=%.6f slides=%llu blocked=%s/%d/%d fallbacks=%llu\n",
        on.after.y-on.before.y,up.after.y-up.before.y,(unsigned long long)on.slides,outcome_name(blocked.outcome),
        int(blocked.rewind),int(blocked.slide),(unsigned long long)blocked.fallbacks);
}

// OBJECTSHARD-P1-RUBBLE-COUPLING-001 refusals around a coupled slide response:
// a refused (partial) step publishes nothing; stale, wrong-target and
// duplicate acknowledgements are refused without touching ledger or poses;
// enabling coupling while a response is pending is refused.
void m5_rubble_coupling_refusals() {
    using namespace rubble_coupling_test;
    Setup s;build(s,true,29);if(!s.ready)return;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);CHECK(c.set_rubble_coupling_mode(1));
    const auto origin=next_poses(c);
    auto moved=origin;
    moved[0].x+=2;moved[0].y+=0.25;moved[0].vx=60;moved[0].vy=15;moved[0].sleeping=false;
    moved[1].vx=0;moved[1].sleeping=false;
    const auto pairs0=c.rubble_pair_total();
    const auto slides0=c.lifetime_metrics().coupled_slide_arrests;
    // Partial/refused step: an invalid pose serial refuses the whole cohort.
    auto bad=moved;bad[0].pose_serial=0;
    CHECK(c.accept_motion(bad).outcome!=Outcome::Accepted);
    CHECK(c.rubble_pair_total()==pairs0&&!c.protected_motion_response_pending()&&c.protected_motion_responses().empty());
    const auto restored=next_poses(c);
    CHECK(restored[0].x==origin[0].x&&restored[0].y==origin[0].y&&restored[0].rotation==origin[0].rotation);
    CHECK(c.lifetime_metrics().coupled_slide_arrests==slides0);
    // The accepted coupled slide.
    CHECK(c.accept_motion(moved).outcome==Outcome::Accepted);
    const auto pairs1=c.rubble_pair_total();
    CHECK(pairs1==pairs0+1&&c.protected_motion_response_pending());
    std::vector<PoseSample> ack(moved.begin(),moved.end());std::uint64_t serial=0;bool slid=false;
    for(const auto& p:ack)serial=std::max(serial,p.pose_serial);
    for(auto& p:ack){for(const auto& r:c.protected_motion_responses())
        if(r.compact_slot==UINT32_MAX&&r.before.shard==p.shard){p=r.after;slid=slid||r.slide;}p.pose_serial=serial+1;}
    CHECK(slid);
    // Enabling while pending is refused; disabling is allowed and changes
    // nothing already computed; re-enabling stays refused until the ack.
    CHECK(c.set_rubble_coupling_mode(0));CHECK(!c.set_rubble_coupling_mode(1));
    // Stale: the previous pose instead of the native slide pose.
    auto stale=ack;stale[0].x=origin[0].x;stale[0].y=origin[0].y;
    CHECK(c.acknowledge_protected_motion_response(stale).outcome!=Outcome::Accepted);
    // Wrong target: another identity / generation.
    auto wrong=ack;wrong[0].shard.generation+=1;
    CHECK(c.acknowledge_protected_motion_response(wrong).outcome!=Outcome::Accepted);
    auto swapped=ack;std::swap(swapped[0].shard,swapped[1].shard);
    CHECK(c.acknowledge_protected_motion_response(swapped).outcome!=Outcome::Accepted);
    CHECK(c.rubble_pair_total()==pairs1&&c.protected_motion_response_pending());
    // The exact ack is accepted once; a duplicate is refused.
    CHECK(c.acknowledge_protected_motion_response(ack).outcome==Outcome::Accepted);
    CHECK(!c.protected_motion_response_pending());
    CHECK(c.acknowledge_protected_motion_response(ack).outcome!=Outcome::Accepted);
    CHECK(c.rubble_pair_total()==pairs1);
    const auto now=next_poses(c);
    CHECK(now[0].x==ack[0].x&&now[0].y==ack[0].y&&now[0].y!=origin[0].y);
    CHECK(c.set_rubble_coupling_mode(1));
    std::printf("M5_RUBBLE_COUPLING_REFUSALS pairs=%llu slid_y=%.6f\n",(unsigned long long)(pairs1-pairs0),now[0].y-origin[0].y);
}
