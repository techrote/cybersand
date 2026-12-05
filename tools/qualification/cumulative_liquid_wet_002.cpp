// Independent E1 executable witness. The wet habitat is the original
// test_megaflora_colonies.cpp::waterfall recipe; the liquid configuration is
// the experimental variable. No production rules or historical hashes changed.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/precision_storage.hpp"
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
namespace {
using namespace cybersand;
namespace mf = megaflora;
constexpr RectI64 domain{0,0,512,512};
std::uint64_t checks=0;
void require(bool ok,const char* why) {
    ++checks;
    if(!ok) throw std::runtime_error(why);
}
WorldConfig config(const std::string& family,unsigned workers) {
    WorldConfig c;
    c.chunk_size=128; c.activity_block_size=32; c.scheduling_core_size=64;
    c.maximum_chunk_count=c.active_chunk_capacity=256;
    c.active_core_capacity=1024; c.worker_threads=workers;
    c.parallel_job_threshold=1;
    if(family=="wave") c.wave_flow.enabled=true;
    else {
        auto req=LiquidSolverPolicy::default_request();
        req[21]=3; req[22]=2;
        auto decoded=LiquidSolverPolicy::decode(std::span<const std::int32_t>(req));
        require(decoded.accepted(),"B2 policy rejected");
        c.liquid_solver_policy=*decoded.policy;
        c.pressure_bulk_transport=true;
        if(family=="b2-inertia") {
            c.pressure_bulk_inertia=true;
            c.pressure_bulk_ballistic_pour=8;
            c.ballistic_water.enabled=true;
            c.ballistic_water.capacity=32768;
        } else require(family=="b2-bulk","unknown family");
    }
    return c;
}
void rect(World& w,int x,int y,int width,int height,Material m) {
    for(int j=y;j<y+height;++j) for(int i=x;i<x+width;++i) w.set(i,j,m);
}
void waterfall(World& w) {
    w.reserve_region(domain); w.set_simulation_region(domain);
    rect(w,0,0,512,1,Material::Wall);rect(w,0,511,512,1,Material::Wall);
    rect(w,0,1,1,510,Material::Wall);rect(w,511,1,1,510,Material::Wall);
    rect(w,1,468,510,30,Material::PackedEarth);rect(w,1,498,510,1,Material::Wall);
    rect(w,64,24,3,96,Material::ChemicalGlass);rect(w,445,24,3,96,Material::ChemicalGlass);
    rect(w,64,117,384,3,Material::ChemicalGlass);rect(w,67,27,378,90,Material::Water);
    for(const int x:{128,256,384}) {rect(w,x,117,1,3,Material::Empty);w.set(x,467,Material::GiantKelp);}
}
std::uint64_t total_water(const World& w) {
    auto q=w.quantity_ledger();
    std::uint64_t produced=q.baseline_water,consumed=0;
    for(const auto& flow:q.kinds){produced+=flow.produced;consumed+=flow.consumed;}
    auto live=q.water_visible+q.water_overfill+q.water_ballistic;
    require(produced>=consumed&&live==produced-consumed,"Water ledger not closed");
    return live;
}
struct Flora {std::uint64_t count=0,potential=0;};
Flora inspect(const World& w) {
    Flora s;
    for(int y=0;y<512;++y)for(int x=0;x<512;++x) {
        auto m=w.stored_material(x,y);
        s.count+=m==Material::GiantKelp;
        if(mf::is_flora(m))s.potential+=1U+mf::energy(w.stored_state_a(x,y));
        else s.potential+=mf::soil_credit(m);
        if(m==Material::NanoFeed)s.potential+=200U;
        if(m==Material::NutrientVein)s.potential+=w.stored_state_a(x,y);
    }
    return s;
}
struct Row {
    std::uint64_t physical,content,quantity,kelp,potential;
    QuantityLedgerSnapshot ledger;
    bool operator==(const Row&)const=default;
};
std::vector<Row> witness(const std::string& family,unsigned workers) {
    auto cfg=config(family,workers);
    auto w=std::make_unique<World>(cfg);
    waterfall(*w);
    const auto initial=inspect(*w);
    const auto water=total_water(*w);
    require(initial.count==3,"original recipe seed population changed");
    std::vector<Row> trace;std::vector<double> tick_us;
    std::uint64_t visited=0,moved=0;
    unsigned observed=0;
    for(unsigned t=1;t<=2048;++t) {
        auto start=std::chrono::steady_clock::now();
        auto stats=w->tick();
        auto stop=std::chrono::steady_clock::now();
        if(t>128) tick_us.push_back(std::chrono::duration<double,std::micro>(stop-start).count());
        require(!w->has_failed(),"World tick failed");
        observed=std::max(observed,stats.worker_threads_observed);
        visited+=stats.visited_cells;moved+=stats.moved_cells;
        require(total_water(*w)==water,"wet habitat changed total Water");
        if(t%64==0) {
            const auto s=inspect(*w);
            require(s.potential<=initial.potential,"wet habitat minted finite resource");
            trace.push_back({w->physical_state_hash(),w->content_hash(),total_water(*w),s.count,s.potential,w->quantity_ledger()});
            std::cout<<"WET_CHECK family="<<family<<" workers="<<workers<<" tick="<<t
                     <<" kelp="<<s.count<<" water="<<water<<" potential="<<s.potential
                     <<" physical="<<trace.back().physical<<std::endl;
        }
        if(t==256||t==1024) {
            if(family=="wave") {
                require(w->physical_state_format_version()==0,"Wave persistence contract changed");
            } else {
                const auto saved=w->save_physical_state();
                auto restored=World::restore_physical_state(cfg,saved);
                require(restored&&restored->physical_state_hash()==w->physical_state_hash()
                        &&restored->quantity_ledger()==w->quantity_ledger()
                        &&restored->save_physical_state()==saved,"fresh restoration changed authority");
                // A retained owner and the restored owner both execute the
                // next real tick before retiring the retained owner.
                const auto a=w->tick(), b=restored->tick();
                require(!w->has_failed()&&!restored->has_failed()&&a.tick==b.tick
                        &&a.visited_cells==b.visited_cells&&a.moved_cells==b.moved_cells
                        &&w->physical_state_hash()==restored->physical_state_hash()
                        &&w->save_physical_state()==restored->save_physical_state(),"restored continuation diverged");
                require(total_water(*w)==water&&total_water(*restored)==water,"restored tick changed Water");
                // Keep exactly 2048 total ticks, including the paired step.
                ++t;w=std::move(restored);
            }
        }
    }
    const auto grown=inspect(*w);
    require(grown.count>initial.count,"no actual aquatic growth");
    require(visited>0&&moved>0,"wet habitat did not execute moving work");
    if(workers>1)require(observed>=2,"no observed parallel participation");
    std::sort(tick_us.begin(),tick_us.end());
    std::cout<<"WET_EXECUTED family="<<family<<" configured="<<workers<<" observed="<<observed
             <<" initial_kelp="<<initial.count<<" final_kelp="<<grown.count<<" water="<<water
             <<" initial_potential="<<initial.potential<<" final_potential="<<grown.potential
             <<" counted_visited="<<visited<<" counted_moved="<<moved
             <<" timed_samples="<<tick_us.size()<<" p50_us="<<tick_us[tick_us.size()/2]
             <<" p99_us="<<tick_us[tick_us.size()*99/100]
             <<" strict_hash="<<trace.back().physical<<std::endl;
    return trace;
}
}
int main(int argc,char** argv) {
    try {
        static_assert(sizeof(cybersand::detail::PrecisionStorage)==8);
        require(argc==2,"usage: wet-witness wave|b2-bulk|b2-inertia");
        const std::string family=argv[1];
        const auto one=witness(family,1);
        for(auto n:{2U,4U,6U}) require(witness(family,n)==one,"wet trajectory differs by worker configuration");
        std::cout<<"WET_COEXISTENCE PASS family="<<family<<" checks="<<checks<<" cell_bytes=8\n";
        return 0;
    }catch(const std::exception& e) {
        std::cerr<<"WET_COEXISTENCE FAIL checks="<<checks<<" reason="<<e.what()<<"\n";
        return 1;
    }
}
