// Paired cumulative material boundary timings: real World/Coordinator, no RID claims.
// Same low-byte authoring workload on both arms; high-byte compatibility is
// separately a correctness witness, never a mismatched throughput denominator.
#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdio>
#include <stdexcept>
#include <string_view>
#include <vector>

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
namespace mf=megaflora;
void check(bool ok,const char* s){if(!ok)throw std::runtime_error(s);}
void accepted(Result r){check(r.outcome==Outcome::Accepted,outcome_name(r.outcome));}
void run(std::string_view scenario,unsigned workers) {
    const bool botanical=scenario!="ordinary",liquid=scenario!="botanical",mixed=scenario=="mixed";
    WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
    wc.worker_threads=workers;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
    wc.active_chunk_capacity=128;wc.active_core_capacity=512;wc.sleep_after_quiet_ticks=16;
    World w(wc);const RectI64 region{0,0,256,192};
    w.reserve_region({-32,-32,320,256});w.reserve_temperature_region({-32,-32,320,256});
    w.set_simulation_region(region);w.configure_transient_obstacles(region,true);(void)w.tick();
    Config config;config.scenario=0;config.world_bounds={0,0,256,192};
    Coordinator c(w,config);
    for(int x=0;x<256;++x){w.set(x,190,Material::Wall);w.set(x,150,Material::PackedEarth);}
    for(int y=0;y<190;++y){w.set(0,y,Material::Wall);w.set(255,y,Material::Wall);}
    if(liquid)for(int y=20;y<60;++y)for(int x=10;x<235;++x)if((x+2*y)%3)
        w.set(x,y,(x+y)%3?Material::Sand:Material::Water);
    if(botanical)for(int x=8;x<244;x+=16){
        accepted(c.edit(x,149,{Material::BroadOak,120,mf::encode(mf::Role::Anchor,1,0),200}));
        for(int y=148;y>138;--y)
            accepted(c.edit(x,y,{Material::BroadOak,120,mf::encode(mf::Role::Stem,4,0),200}));
        w.set(x+1,150,Material::NutrientVein);
    }
    std::vector<double> ns;ns.reserve(256);
    std::uint64_t visited=0,moved=0;unsigned seen_workers=0;
    for(unsigned i=0;i<288;++i){
        const auto begin=std::chrono::steady_clock::now();
        if(mixed){
            std::array<World::TransientCompositionCell,8> mask{};
            for(unsigned j=0;j<mask.size();++j)
                mask[j]={10+static_cast<int>(i%32)+static_cast<int>(j),100,1};
            accepted(c.set_immutable_occupancy(mask));
        }
        for(unsigned j=0;j<32;++j) {
            const auto x=16+static_cast<int>(j)*7;
            // Edit the same owner, separately from the seeded growing flora.
            const Payload p=botanical&&j%2?Payload{Material::BroadOak,static_cast<std::uint16_t>(40+i%50),mf::encode(mf::Role::Dormant,1,0),200}:
                Payload{Material::Wood,static_cast<std::uint16_t>(40+i%50),0,200};
            accepted(c.edit(x,178,p));
        }
        accepted(c.begin_owner_world_tick());const auto stats=w.tick();accepted(c.after_owner_world_tick());
        check(!w.has_failed(),"native World failed");
        const auto end=std::chrono::steady_clock::now();
        seen_workers=std::max(seen_workers,stats.worker_threads_observed);
        if(i>=32){ns.push_back(std::chrono::duration<double,std::milli>(end-begin).count());visited+=stats.visited_cells;moved+=stats.moved_cells;}
    }
    std::sort(ns.begin(),ns.end());
    const auto q=[&](unsigned p){return ns[(ns.size()-1)*p/100];};
    std::printf("{\"scenario\":\"%.*s\",\"workers\":%u,\"observed_workers\":%u,\"samples\":%zu,\"p50_ms\":%.9f,\"p95_ms\":%.9f,\"p99_ms\":%.9f,\"max_ms\":%.9f,\"visited\":%llu,\"moved\":%llu,\"physical_hash\":\"%llu\"}\n",
        static_cast<int>(scenario.size()),scenario.data(),workers,seen_workers,ns.size(),q(50),q(95),q(99),ns.back(),
        static_cast<unsigned long long>(visited),static_cast<unsigned long long>(moved),static_cast<unsigned long long>(w.physical_state_hash()));
}
}
int main(int argc,char** argv){
    try{
        if(argc!=2)throw std::runtime_error("usage: benchmark ordinary|botanical|mixed");
        const std::string_view name(argv[1]);
        if(name!="ordinary"&&name!="botanical"&&name!="mixed")throw std::runtime_error("unknown scenario");
        for(unsigned workers:{1U,4U})run(name,workers);
        return 0;
    }catch(const std::exception& e){std::fprintf(stderr,"FAIL %s\n",e.what());return 1;}
}
