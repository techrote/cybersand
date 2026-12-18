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
