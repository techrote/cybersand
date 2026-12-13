// Separately versioned actual-World performance experiment. Original 405 and
// historical R5 benchmark identities are unchanged. Compile with the same
// native objects and source headers as the measured candidate.
#include <world_lane.hpp>
#include "cybersand/object_shard_coordinator.hpp"
#include <atomic>
#include <cstdlib>
#include <iostream>
#include <new>
#include <numeric>
#include <string>
#include <vector>
#if defined(_MSC_VER)
#include <malloc.h>
#endif

namespace allocation_probe {
std::atomic<bool> enabled{false};
std::atomic<std::uint64_t> calls{},bytes{};
void count(std::size_t size)noexcept {
    if(enabled.load(std::memory_order_relaxed)){
        calls.fetch_add(1,std::memory_order_relaxed);bytes.fetch_add(size,std::memory_order_relaxed);
    }
}
}
void* operator new(std::size_t size){
    if(auto* p=std::malloc(size?size:1)){allocation_probe::count(size);return p;}throw std::bad_alloc();
}
void* operator new[](std::size_t size){return ::operator new(size);}
void operator delete(void* p)noexcept{std::free(p);}
void operator delete[](void* p)noexcept{std::free(p);}
void operator delete(void* p,std::size_t)noexcept{std::free(p);}
void operator delete[](void* p,std::size_t)noexcept{std::free(p);}
void* operator new(std::size_t size,std::align_val_t alignment){
    void* p{};
#if defined(_MSC_VER)
    p=_aligned_malloc(size?size:1,static_cast<std::size_t>(alignment));
#else
    if(posix_memalign(&p,static_cast<std::size_t>(alignment),size?size:1)!=0)p=nullptr;
#endif
    if(!p)throw std::bad_alloc();allocation_probe::count(size);return p;
}
void* operator new[](std::size_t size,std::align_val_t alignment){return ::operator new(size,alignment);}
void operator delete(void* p,std::align_val_t)noexcept{
#if defined(_MSC_VER)
    _aligned_free(p);
#else
    std::free(p);
#endif
}
void operator delete[](void* p,std::align_val_t alignment)noexcept{::operator delete(p,alignment);}
void operator delete(void* p,std::size_t,std::align_val_t alignment)noexcept{::operator delete(p,alignment);}
void operator delete[](void* p,std::size_t,std::align_val_t alignment)noexcept{::operator delete(p,alignment);}

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::World;
using cybersand::Material;
namespace os=cybersand::object_shard;
namespace {
using Clock=std::chrono::steady_clock;
void require(bool value,const char* reason){if(!value)throw std::runtime_error(reason);}
std::uint64_t elapsed(Clock::time_point start){return static_cast<std::uint64_t>(
    std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count());}
struct Metrics {
    std::vector<std::uint64_t> whole,motion,native,publication,queries,updates,peer_pairs,peer_passes,peer_cells,peer_positions;
    std::uint64_t allocations{},allocated_bytes{};
    Metrics(){for(auto* v:{&whole,&motion,&native,&publication,&queries,&updates,&peer_pairs,&peer_passes,&peer_cells,&peer_positions})v->reserve(4096);}
    void add(std::uint64_t total,const Stats& stats,std::uint64_t query_delta,std::uint64_t update_delta,
            std::uint64_t calls,std::uint64_t bytes,const Stats& before){
        whole.push_back(total);motion.push_back(stats.motion_ns);native.push_back(stats.native_ns);
        publication.push_back(stats.publication_ns);queries.push_back(query_delta);updates.push_back(update_delta);
        allocations+=calls;allocated_bytes+=bytes;
        peer_pairs.push_back(stats.peer_pair_queries-before.peer_pair_queries);peer_passes.push_back(stats.peer_projection_passes-before.peer_projection_passes);
        peer_cells.push_back(stats.peer_projection_cells-before.peer_projection_cells);peer_positions.push_back(stats.peer_position_corrections-before.peer_position_corrections);
    }
};
std::uint64_t percentile(std::vector<std::uint64_t> values,unsigned fraction){
    if(values.empty())return 0;std::sort(values.begin(),values.end());return values[(values.size()*fraction+99)/100-1];
}
void distribution(const char* name,const std::vector<std::uint64_t>& values){
    std::cout<<'"'<<name<<"\":{\"p50\":"<<percentile(values,50)<<",\"p95\":"<<percentile(values,95)
        <<",\"p99\":"<<percentile(values,99)<<",\"worst\":"<<percentile(values,100)<<'}';
}
void metrics(const char* name,const Metrics& m){
    std::cout<<'"'<<name<<"\":{\"samples\":"<<m.whole.size()<<',';distribution("whole_ns",m.whole);std::cout<<',';
    distribution("motion_ns",m.motion);std::cout<<',';distribution("native_ns",m.native);std::cout<<',';
    distribution("publication_ns",m.publication);std::cout<<',';distribution("queries",m.queries);std::cout<<',';
    distribution("updates",m.updates);std::cout<<',';distribution("peer_pair_queries",m.peer_pairs);std::cout<<',';
    distribution("peer_projection_passes",m.peer_passes);std::cout<<',';distribution("peer_projection_cells",m.peer_cells);std::cout<<',';
    distribution("peer_position_corrections",m.peer_positions);std::cout<<",\"cpp_allocation_calls\":"<<m.allocations
        <<",\"cpp_requested_bytes\":"<<m.allocated_bytes<<'}';
}
OwnerContactDecision impossible_owner(void*,const OwnerContactRequest&)noexcept{return {};}
bool impossible_commit(void*,const OwnerContactRequest&,const OwnerContactDecision&)noexcept{return false;}
struct Identity {std::uint64_t trace{},final_world{},settle_intervals{};friend bool operator==(Identity,Identity)=default;};
void mix(std::uint64_t& hash,std::uint64_t value){hash^=value;hash*=1099511628211ULL;}
Identity run(unsigned population,unsigned workers,unsigned mode,unsigned repetitions){
    constexpr int width=256,height=256;
    Metrics loaded,settling,settled;Identity reference{};unsigned workers_observed=0;
    std::size_t loaded_storage{},settled_storage{};
    for(unsigned repetition=0;repetition<repetitions;++repetition){
        cybersand::WorldConfig config;config.worker_threads=workers;World world(config);
        world.reserve_region({0,0,width,height});world.reserve_temperature_region({0,0,width,height});
        world.set_simulation_region(cybersand::RectI64{0,0,width,height});
        world.configure_transient_obstacles({0,0,width,height},true);
        for(int x=0;x<width;++x)world.set(x,height-4,Material::Wall);
        (void)world.tick();
        for(unsigned i=0;i<population;++i)world.set(8+2*int(i%120),8+2*int(i/120),Material::RedBrick);
        os::Config shard;shard.scenario=0;shard.world_bounds={0,0,width,height};
        shard.limits.max_area=4096;shard.limits.max_total_area=4096;os::Coordinator coordinator(world,shard);
        Lane lane(world,9000+population,width,height,population,Contact::finite,PeerSupport::provisional,
            RestSupport::completed_hard_below,mode==0?GravityLaw::historical_q9:GravityLaw::original_60_ballistic);
        if(mode==2)require(lane.set_owner_contact_resolver(nullptr,impossible_owner,impossible_commit),"owner callback registration");
        for(unsigned i=0;i<population;++i)require(lane.admit({8+2*int(i%120),8+2*int(i/120)},{})==Admission::accepted,"native population admission");
        const auto expected=world.quantity_ledger().material_cells;const auto initial_tick=world.completed_tick_index();
        loaded_storage=lane.storage_lower_bound()+sizeof(Lane);
        std::vector<MotionClaim> claims(population);Identity identity{14695981039346656037ULL,0,0};
        auto step=[&](Metrics& sample){
            const auto old_stats=lane.stats();const auto old_queries=old_stats.queries,old_updates=old_stats.updates;
            const auto old_calls=allocation_probe::calls.load(),old_bytes=allocation_probe::bytes.load();
            allocation_probe::enabled.store(true,std::memory_order_relaxed);const auto start=Clock::now();
            const auto began=lane.begin_interval(4);
            if(!began)std::cerr<<"PERFORMANCE_HOLD population="<<population<<" mode="<<mode<<" tick="<<world.completed_tick_index()
                <<" peer_holds="<<lane.stats().peer_contact_holds<<" sweep_holds="<<lane.stats().peer_sweep_holds
                <<" projections="<<lane.stats().peer_projection_passes<<" corrections="<<lane.stats().peer_position_corrections
                <<" maximum_correction_q="<<lane.stats().peer_maximum_position_correction_q<<'\n';
            require(began,"native motion begin");
            const auto tick_start=Clock::now();const auto native=world.tick();const auto tick_ns=elapsed(tick_start);
            require(lane.finish_interval(tick_ns),"native motion completion");const auto whole_ns=elapsed(start);
            allocation_probe::enabled.store(false,std::memory_order_relaxed);
            sample.add(whole_ns,lane.stats(),lane.stats().queries-old_queries,lane.stats().updates-old_updates,
                allocation_probe::calls.load()-old_calls,allocation_probe::bytes.load()-old_bytes,old_stats);
            workers_observed=std::max(workers_observed,native.worker_threads_observed);
            require(world.quantity_ledger().material_cells==expected&&lane.stats().revoked==0,"complete material and motion custody");
            require(lane.copy_motion_claims(claims)==lane.active(),"authenticated current claims");
            mix(identity.trace,lane.active());mix(identity.trace,lane.stats().contacts);mix(identity.trace,lane.stats().deposited);
            const auto observation=lane.completed(true);
            for(const auto& piece:observation.motion){
                mix(identity.trace,piece.id);mix(identity.trace,piece.q.x);mix(identity.trace,piece.q.y);
                mix(identity.trace,piece.v.x);mix(identity.trace,piece.v.y);
                mix(identity.trace,piece.residual.velocity);mix(identity.trace,piece.residual.position);
            }
        };
        for(unsigned interval=0;interval<48;++interval){require(lane.active()==population,"first48 is full-load population");step(loaded);}
        while(lane.active()&&world.completed_tick_index()-initial_tick<512)step(settling);
        require(lane.active()==0&&lane.stats().deposited==population,"all native motion actually settled within declared budget");
        identity.settle_intervals=world.completed_tick_index()-initial_tick;
        settled_storage=lane.storage_lower_bound()+sizeof(Lane);
        for(unsigned interval=0;interval<48;++interval)step(settled);
        identity.final_world=world.physical_state_hash();
        if(repetition)require(identity==reference,"repeated native execution parity");else reference=identity;
    }
    const char* law=mode==0?"historical_q9":"original_60_ballistic";
#if defined(_MSC_VER)
    const auto compiler=std::string("MSVC ")+std::to_string(_MSC_FULL_VER);
#else
    const auto compiler=std::string(__VERSION__);
#endif
    std::cout<<"{\"case\":\"definitive004-native-performance-v1\",\"status\":\"PASS\",\"compiler\":\""<<compiler
        <<"\",\"scope\":\"actual_native_World_no_Rapier_no_owner_machine_FPS\",\"population\":"<<population
        <<",\"workers_requested\":"<<workers<<",\"workers_observed\":"<<workers_observed<<",\"law\":\""<<law
        <<"\",\"owner_callback_installed\":"<<(mode==2?"true":"false")<<",\"repetitions\":"<<repetitions
        <<",\"settle_intervals\":"<<reference.settle_intervals<<",\"trace_hash\":\""<<reference.trace
        <<"\",\"final_world_hash\":\""<<reference.final_world<<"\",\"piece_size\":"<<sizeof(Piece)
        <<",\"lane_size\":"<<sizeof(Lane)<<",\"loaded_storage_lower_bound\":"<<loaded_storage
        <<",\"settled_storage_lower_bound\":"<<settled_storage<<',';
    metrics("full_load_first48",loaded);std::cout<<',';metrics("settling",settling);std::cout<<',';metrics("settled48",settled);
    std::cout<<"}\n"<<std::flush;return reference;
}
}
int main(int argc,char** argv){
    try{
        unsigned repetitions=3;if(argc==3&&std::string(argv[1])=="--repetitions")repetitions=static_cast<unsigned>(std::stoul(argv[2]));
        require(repetitions>=1&&repetitions<=10,"repetition budget");
        for(unsigned population:{64U,256U,1024U,4096U}){
            std::array<Identity,3> single{};
            for(unsigned workers:{1U,4U})for(unsigned mode:{0U,1U,2U}){
                const auto result=run(population,workers,mode,repetitions);
                if(workers==1)single[mode]=result;else require(result==single[mode],"native worker parity");
                if(mode==2)require(result==single[1],"owner callback installation preserves mask-free native trajectory");
            }
        }
        std::cout<<"{\"case\":\"definitive004-native-performance-total-v1\",\"status\":\"PASS\","
            <<"\"native_worker_parity\":true,\"callback_no_mask_parity\":true,\"q9_ballistic_equivalence_claimed\":false}\n";
    }catch(const std::exception& error){allocation_probe::enabled.store(false);std::cerr<<"NATIVE_PERFORMANCE_FAILURE: "<<error.what()<<'\n';return 1;}
}
