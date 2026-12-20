// OBJECTSHARD-SHARED-WEDGE-001: excitation-preserving persistent arrest.
// Owner A pushes the live RedBrick chain into Wall (support_reaction_test).
// Each later push submits the velocity the owner was last given plus a delta
// (what an integrator does), so gravity-scale deltas model rest and a large
// delta models a gameplay kick or a contact push.
namespace shared_wedge_test {
using namespace support_reaction_test;
inline std::vector<PoseSample> ack(Coordinator& c,std::vector<PoseSample> moved) {
    std::uint64_t serial=0;for(const auto& p:moved)serial=std::max(serial,p.pose_serial);
    for(auto& p:moved){for(const auto& r:c.protected_motion_responses())if(r.compact_slot==UINT32_MAX&&r.before.shard==p.shard)p=r.after;p.pose_serial=serial+1;}
    return moved;
}
struct Step {PoseSample after{};bool accepted{};bool persistent{};double energy_before{},energy_after{};};
inline double speed(const Coordinator& c,const PoseSample& p,const Handle& shard) {
    const auto mass=c.registry().find(shard)->geometry().mass;
    return std::sqrt(p.vx*p.vx+p.vy*p.vy+mass.inertia/mass.mass*p.angular_velocity*p.angular_velocity);
}
inline std::vector<Step> drive(std::uint8_t mode,const std::vector<std::array<double,3>>& deltas,std::vector<double>* speeds=nullptr) {
    std::vector<Step> out;Setup s;build(s,false,29);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    c.set_shared_wedge_mode(mode);
    PoseSample last{};bool first=true;
    for(const auto& d:deltas) {
        auto moved=next_poses(c);moved[0].x+=2;moved[0].sleeping=false;
        if(first){moved[0].vx=d[0];moved[0].vy=d[1];moved[0].angular_velocity=d[2];first=false;}
        else {moved[0].vx=last.vx+d[0];moved[0].vy=last.vy+d[1];moved[0].angular_velocity=last.angular_velocity+d[2];}
        Step step;step.accepted=c.accept_motion(moved).outcome==Outcome::Accepted;
        if(!step.accepted||c.protected_motion_responses().empty()){out.push_back(step);break;}
        step.after=c.protected_motion_responses()[0].after;last=step.after;
        step.persistent=!c.contact_arrests().empty()&&c.contact_arrests()[0].persistent;
        step.energy_before=c.contact_arrests().empty()?0:c.contact_arrests()[0].energy_before;
        step.energy_after=c.contact_arrests().empty()?0:c.contact_arrests()[0].energy_after;
        if(speeds)speeds->push_back(speed(c,step.after,moved[0].shard));
        out.push_back(step);
        CHECK(c.acknowledge_protected_motion_response(ack(c,moved)).outcome==Outcome::Accepted);
    }
    return out;
}
inline bool at_rest(const PoseSample& p){return p.vx==0&&p.vy==0&&p.angular_velocity==0;}
}

void m5_shared_wedge_excitation() {
    using namespace shared_wedge_test;
    // Off: every persistent arrest is full rest, kick or not.
    const auto off=drive(0,{{60,0,0},{0,0.3,0},{40,-40,0},{0,0.3,0}});
    CHECK(off.size()==4);
    for(std::size_t i=1;i<off.size();++i)CHECK(off[i].persistent&&at_rest(off[i].after));
    // On: identical rest for gravity-scale increments (never excited).
    std::vector<std::array<double,3>> gravity{{60,0,0}};
    for(int i=0;i<12;++i)gravity.push_back({0,0.32,0});
    const auto rest=drive(1,gravity);
    CHECK(rest.size()==gravity.size());
    for(std::size_t i=1;i<rest.size();++i)CHECK(rest[i].persistent&&at_rest(rest[i].after));
    // On: a sliding kick keeps an inelastic normal stop with bounded friction,
    // never gains energy, then decays geometrically to rest under gravity.
    std::vector<std::array<double,3>> kicked{{60,0,0},{0,0.32,0},{40,-40,0}};
    for(int i=0;i<40;++i)kicked.push_back({0,0.32,0});
    std::vector<double> speeds;
    const auto kick=drive(1,kicked,&speeds);
    CHECK(kick.size()==kicked.size());
    if(kick.size()==kicked.size()) {
        CHECK(at_rest(kick[1].after));
        CHECK(kick[2].persistent&&!at_rest(kick[2].after)&&kick[2].energy_after<=kick[2].energy_before);
        bool rested=false;std::size_t retained=0;
        for(std::size_t i=3;i<kick.size();++i) {
            CHECK(kick[i].energy_after<=kick[i].energy_before);
            CHECK(speeds[i]<=Coordinator::kWedgeDecay*speeds[i-1]+1e-4||speeds[i]==0);
            if(at_rest(kick[i].after))rested=true;else if(!rested)++retained;
            if(rested)CHECK(at_rest(kick[i].after));
        }
        CHECK(rested&&retained>0);
        std::printf("M5_SHARED_WEDGE {\"kick_after\":[%.6g,%.6g,%.6g],\"kick_energy\":[%.6g,%.6g],\"retained_calls\":%zu,\"first_speeds\":[%.4g,%.4g,%.4g,%.4g]}\n",
            kick[2].after.vx,kick[2].after.vy,kick[2].after.angular_velocity,kick[2].energy_before,kick[2].energy_after,retained+1,
            speeds[2],speeds[3],speeds[4],speeds[5]);
    }
}

// Resting-partner composition. Owner A (30,30) and owner B (40,29) face each
// other across a six-carrier RedBrick chain on row 30; each proves the other
// as its support (circular). Call 1: A +2 at vx 60, B -2 at vx -60 (both
// arrested, first arrest). Call 2: A kicked again (excited), B nudged -1 at
// gravity scale (persistent rest). With Deliver + shared wedge, A's reaction
// is composed into B's resting arrest (B leaves +x, away from the chain)
// instead of being reverted; with the wedge off B stays at full rest.
namespace shared_wedge_test {
struct PairRun {
    Outcome outcome{Outcome::Invalid};
    PoseSample a{},b{};bool b_rewound{},a_rewound{};
    std::uint64_t compositions{},refusals{};double energy_before{},energy_after{};
    std::vector<SupportReaction> reactions;
};
inline PairRun pair_run(std::uint8_t wedge) {
    PairRun out;Setup s;build(s,true,29);if(!s.ready)return out;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    c.set_support_reaction_mode(2);c.set_shared_wedge_mode(wedge);
    auto first=next_poses(c);
    first[0].x+=2;first[0].vx=60;first[0].sleeping=false;
    first[1].x-=2;first[1].vx=-60;first[1].sleeping=false;
    if(c.accept_motion(first).outcome!=Outcome::Accepted)return out;
    CHECK(c.contact_arrests().size()==2);
    CHECK(c.acknowledge_protected_motion_response(ack(c,first)).outcome==Outcome::Accepted);
    auto second=next_poses(c);
    second[0].x+=2;second[0].vx=second[0].vx+60;second[0].sleeping=false;
    second[1].x-=1;second[1].vx=second[1].vx-0.3;second[1].sleeping=false;
    const auto before=c.lifetime_metrics();
    out.outcome=c.accept_motion(second).outcome;
    if(out.outcome!=Outcome::Accepted)return out;
    for(const auto& r:c.protected_motion_responses()) {
        if(r.compact_slot!=UINT32_MAX)continue;
        if(r.before.shard==second[0].shard){out.a=r.after;out.a_rewound=r.pose_rewind;}
        if(r.before.shard==second[1].shard){out.b=r.after;out.b_rewound=r.pose_rewind;}
    }
    for(const auto& a:c.contact_arrests()){out.energy_before+=a.energy_before;out.energy_after+=a.energy_after;}
    if(std::getenv("WEDGE_TRACE")) {
        for(const auto& a:c.contact_arrests())std::fprintf(stderr,"PAIR arrest id %llu pers %d v (%g,%g,%g)\n",(unsigned long long)a.shard.id,a.persistent,a.arrested.vx,a.arrested.vy,a.arrested.angular_velocity);
        for(const auto& r:c.protected_motion_responses())std::fprintf(stderr,"PAIR response id %llu rewind %d after (%g,%g,%g)\n",(unsigned long long)r.before.shard.id,r.pose_rewind,r.after.vx,r.after.vy,r.after.angular_velocity);
        for(std::uint64_t k=0;k<std::min<std::uint64_t>(c.support_reaction_total(),4);++k){const auto& r=c.support_reactions()[(c.support_reaction_total()-1-k)%c.support_reactions().size()];
            std::fprintf(stderr,"PAIR reaction owner %llu support %llu outcome %d pers %d J %g dv (%g,%g,%g) pub %d rev %d\n",(unsigned long long)r.owner_id,(unsigned long long)r.support_id,(int)r.outcome,r.persistent,r.impulse,r.support_dvx,r.support_dvy,r.support_dw,r.published,r.reverted);}
    }
    const auto after=c.lifetime_metrics();
    out.compositions=after.shared_wedge_compositions-before.shared_wedge_compositions;
    out.refusals=after.shared_wedge_energy_refusals-before.shared_wedge_energy_refusals;
    for(std::uint64_t k=0;k<std::min<std::uint64_t>(c.support_reaction_total(),c.support_reactions().size());++k)
        out.reactions.push_back(c.support_reactions()[(c.support_reaction_total()-1-k)%c.support_reactions().size()]);
    return out;
}
}

void m5_shared_wedge_resting_partner() {
    using namespace shared_wedge_test;
    const auto off=pair_run(0),on=pair_run(1);
    CHECK(off.outcome==Outcome::Accepted&&on.outcome==Outcome::Accepted);
    CHECK(off.a_rewound&&off.b_rewound&&on.a_rewound&&on.b_rewound);
    // Off: both rest (persistent) and nothing is composed.
    CHECK(off.compositions==0&&at_rest(off.b));
    // On: B (at rest) takes A's reaction along +x inside its own arrest.
    CHECK(on.compositions>=1&&on.refusals==0);
    CHECK(on.b.vx>0&&on.energy_after<=on.energy_before);
    bool composed_record=false;
    for(const auto& r:on.reactions)composed_record=composed_record||(r.outcome==SupportReactionOutcome::Delivered&&r.published);
    CHECK(composed_record);
    std::printf("M5_SHARED_WEDGE_PARTNER {\"off_b\":[%.6g,%.6g,%.6g],\"on_a\":[%.6g,%.6g,%.6g],\"on_b\":[%.6g,%.6g,%.6g],"
        "\"compositions\":%llu,\"energy\":[%.6g,%.6g]}\n",off.b.vx,off.b.vy,off.b.angular_velocity,on.a.vx,on.a.vy,on.a.angular_velocity,
        on.b.vx,on.b.vy,on.b.angular_velocity,static_cast<unsigned long long>(on.compositions),on.energy_before,on.energy_after);
}
