// OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001 matched native timing.
// Real World + lane, two scripted static-owner shelves (masks 100 | 101), a
// square resting population. Arms (exact prediction and chain reuse stay on):
//   A awake        sleep off
//   B legacy       sleep on, no ledger (#1051)
//   C ledger       sleep on, omitted-gravity ledger recorded (native cost of
//                  both Wake and Rest; their delivery is per owner, not per grain)
// Phases: quiet steady state; local disturbance (shelf 100 moving one interval,
// waking half); resettlement. Timing covers begin_interval + World::tick +
// finish_interval. Usage: sleep_load_bench SIDE [REPS] (SIDE x SIDE grains).
#include "world_lane.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <vector>
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace os=cybersand::object_shard;
namespace {
struct Resolver {
    static OwnerContactDecision propose(void*,const OwnerContactRequest&)noexcept{
        OwnerContactDecision d;d.disposition=OwnerContactDisposition::resolve;d.velocity={};d.velocity_residual=0;
        static std::uint64_t receipt=0;d.receipt=++receipt;return d;
    }
    static bool acknowledge(void*,const OwnerContactRequest&,const OwnerContactDecision&)noexcept{return true;}
};
struct Sample {double p50{},p95{},mean{};};
Sample stats(std::vector<double> v){
    if(v.empty())return {};
    std::sort(v.begin(),v.end());double sum=0;for(double x:v)sum+=x;
    return {v[v.size()/2],v[std::min(v.size()-1,(v.size()*95)/100)],sum/double(v.size())};
}
struct Result {Sample quiet,disturb,resettle;std::uint64_t asleep{},skipped{},rows{},ledger_bytes{},visits{},owner_calls{};};
Result run(int side,int arm){
    // Same geometry as the #1052/Dec17 fixed-shelf fixture: SIDE columns two
    // cells apart, SIDE rows high, each column on its own shelf mask cell.
    const int width=std::max(64,side*2+16),height=std::max(64,side+36),first=8,mask_y=first+side;
    World world;
    world.reserve_region({0,0,width,height});world.reserve_temperature_region({0,0,width,height});
    world.set_simulation_region(cybersand::RectI64{0,0,width,height});
    world.configure_transient_obstacles({0,0,width,height},true);
    for(int x=0;x<width;++x)world.set(x,height-4,Material::Wall);
    (void)world.tick();
    os::Config cfg;cfg.scenario=0;cfg.world_bounds={0,0,static_cast<std::uint16_t>(width),static_cast<std::uint16_t>(height)};
    cfg.limits.max_area=4096;cfg.limits.max_total_area=4096;
    os::Coordinator coordinator(world,cfg);
    Lane lane(world,3001,width,height,std::size_t(side)*std::size_t(side),Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    for(int col=0;col<side;++col){
        const int x=first+2*col;
        for(int row=0;row<side;++row)world.set(x,first+row,Material::Wood);
        if(!world.set_transient_obstacle(x,mask_y,col<side/2?100:101))std::abort();
        for(int row=0;row<side;++row)if(lane.admit({x,first+row},{0,256})!=Admission::accepted)std::abort();
    }
    if(!lane.set_owner_contact_resolver(nullptr,Resolver::propose,Resolver::acknowledge))std::abort();
    if(arm>=1&&!lane.set_debris_sleep(true))std::abort();
    if(arm==2&&!lane.set_sleep_load_record(true))std::abort();
    auto interval=[&](){
        const auto t0=std::chrono::steady_clock::now();
        if(!lane.begin_interval(4))std::abort();
        (void)world.tick();
        if(!lane.finish_interval())std::abort();
        return std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-t0).count();
    };
    for(int i=0;i<40;++i)interval();
    Result r;std::vector<double> q,d,s;
    const auto visits0=lane.stats().peer_dependency_visits,calls0=lane.stats().owner_contacts;
    for(int i=0;i<48;++i)q.push_back(interval());
    r.visits=(lane.stats().peer_dependency_visits-visits0)/48;r.owner_calls=(lane.stats().owner_contacts-calls0)/48;
    r.asleep=lane.stats().asleep_now;
    const auto receipt=lane.sleep_load_receipt();r.skipped=receipt.skipped;r.rows=receipt.rows.size();
    r.ledger_bytes=lane.sleep_load_memory_bytes();
    const std::array<std::uint16_t,1> moving{100};
    if(arm>=1&&!lane.set_moving_supports(moving))std::abort();
    d.push_back(interval());
    if(arm>=1&&!lane.set_moving_supports({}))std::abort();
    for(int i=0;i<8;++i)d.push_back(interval());
    for(int i=0;i<24;++i)s.push_back(interval());
    r.quiet=stats(q);r.disturb=stats(d);r.resettle=stats(s);
    return r;
}
}
int main(int argc,char** argv){
    const int side=argc>1?std::atoi(argv[1]):32,reps=argc>2?std::atoi(argv[2]):3;
    static const char* names[]{"A_awake","B_legacy_sleep","C_sleep_ledger"};
    for(int rep=0;rep<reps;++rep)for(int k=0;k<3;++k){
        const int arm=(k+rep)%3;// rotate arm order per repetition
        const auto r=run(side,arm);
        std::printf("{\"case\":\"sleep-load-bench\",\"grains\":%d,\"rep\":%d,\"arm\":\"%s\","
            "\"quiet_p50_ms\":%.4f,\"quiet_p95_ms\":%.4f,\"disturb_mean_ms\":%.4f,\"disturb_max_ms\":%.4f,"
            "\"resettle_mean_ms\":%.4f,\"asleep\":%llu,\"skipped\":%llu,\"rows\":%llu,\"ledger_bytes\":%llu,"
            "\"visits_per_interval\":%llu,\"owner_calls_per_interval\":%llu}\n",
            side*side,rep,names[arm],r.quiet.p50,r.quiet.p95,r.disturb.mean,r.disturb.p95,r.resettle.mean,
            (unsigned long long)r.asleep,(unsigned long long)r.skipped,(unsigned long long)r.rows,
            (unsigned long long)r.ledger_bytes,(unsigned long long)r.visits,(unsigned long long)r.owner_calls);
        std::fflush(stdout);
    }
}
