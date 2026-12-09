// Linux process residency observer. This is deliberately separate from native
// timing and from the requested-allocation oracle; retained malloc arenas are
// reported as such, never interpreted as live World ownership.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <malloc.h>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <unistd.h>

namespace {
using namespace cybersand;
namespace mf = megaflora;
struct ProcessMemory {
    std::uint64_t rss=0, pss=0, private_clean=0, private_dirty=0,
        anonymous=0, swap=0, heap_in_use=0, heap_free=0, mapped=0, threads=0;
};
ProcessMemory process_memory() {
    ProcessMemory out;
    const auto heap=mallinfo2();
    out.heap_in_use=heap.uordblks;out.heap_free=heap.fordblks;out.mapped=heap.hblkhd;
    std::ifstream memory("/proc/self/smaps_rollup");
    if(!memory)throw std::runtime_error("smaps_rollup unavailable; RSS evidence unsupported");
    std::string line;
    while(std::getline(memory,line)) {
        std::istringstream row(line);std::string name,unit;std::uint64_t value=0;
        if(!(row>>name>>value>>unit)||unit!="kB")continue;
        value*=1024;
        if(name=="Rss:")out.rss=value;
        else if(name=="Pss:")out.pss=value;
        else if(name=="Private_Clean:")out.private_clean=value;
        else if(name=="Private_Dirty:")out.private_dirty=value;
        else if(name=="Anonymous:")out.anonymous=value;
        else if(name=="Swap:")out.swap=value;
    }
    std::ifstream status("/proc/self/status");
    while(std::getline(status,line))if(line.rfind("Threads:",0)==0)
        out.threads=std::stoull(line.substr(8));
    if(!out.rss||!out.threads)throw std::runtime_error("incomplete process memory observation");
    return out;
}
void observe(const char* phase,unsigned generation,unsigned botanical_chunks,
             unsigned workers,unsigned observed,const World* world=nullptr) {
    // Full hashes are read before RSS so their observer cost is represented.
    const auto hash=world?world->physical_state_hash():0;
    const auto memory=process_memory();
    std::cout<<"{\"phase\":\""<<phase<<"\",\"generation\":"<<generation
        <<",\"botanical_chunks\":"<<botanical_chunks<<",\"configured_workers\":"<<workers
        <<",\"observed_workers\":"<<observed<<",\"pid\":"<<getpid()
        <<",\"rss_bytes\":"<<memory.rss<<",\"pss_bytes\":"<<memory.pss
        <<",\"private_clean_bytes\":"<<memory.private_clean
        <<",\"private_dirty_bytes\":"<<memory.private_dirty
        <<",\"anonymous_bytes\":"<<memory.anonymous<<",\"swap_bytes\":"<<memory.swap
        <<",\"malloc_heap_in_use_bytes\":"<<memory.heap_in_use
        <<",\"malloc_free_arena_bytes\":"<<memory.heap_free
        <<",\"malloc_mapped_bytes\":"<<memory.mapped<<",\"process_threads\":"<<memory.threads
        <<",\"resident_chunks\":"<<(world?world->chunk_count():0)
        <<",\"storage_estimate_bytes\":"<<(world?world->current_resident_storage_bytes():0)
        <<",\"reservation_estimate_bytes\":"<<(world?world->current_resident_reservation_bytes():0)
        <<",\"physical_hash\":\""<<std::hex<<std::setfill('0')<<std::setw(16)<<hash<<std::dec<<"\"}\n";
    std::cout.flush();
}
unsigned warm(World& world) {
    unsigned observed=0;
    for(unsigned tick=0;tick<24;++tick)
        observed=std::max(observed,world.tick().worker_threads_observed);
    if(world.has_failed())throw std::runtime_error("World quarantined");
    return observed;
}
void plant(World& world,unsigned index) {
    const int x=static_cast<int>(index%64)*128+64;
    const int y=static_cast<int>(index/64)*128+99;
    if(!world.set_cell_state(x,y,Material::BroadOak,0,mf::encode(mf::Role::Anchor,1,0)))
        throw std::runtime_error("anchor refused");
    for(int row=y-1;row>=y-12;--row)
        if(!world.set_cell_state(x,row,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)))
            throw std::runtime_error("stem refused");
}
}
int main(int argc,char** argv) {
    try {
        if(argc!=4)throw std::runtime_error("expected iterations botanical_chunks workers");
        const unsigned iterations=std::stoul(argv[1]),botanical=std::stoul(argv[2]),workers=std::stoul(argv[3]);
        if(!iterations||iterations>64||botanical>512||!workers||workers>6)
            throw std::runtime_error("probe bound exceeded");
        {const LiquidSolverPolicy policy;(void)policy;}
        observe("process-baseline",0,botanical,workers,0);
        for(unsigned generation=1;generation<=iterations;++generation) {
            unsigned observed=0;
            {
                WorldConfig config;config.worker_threads=workers;config.parallel_job_threshold=1;
                config.maximum_chunk_count=config.active_chunk_capacity=2048;
                config.active_core_capacity=8192;config.sleep_after_quiet_ticks=16;
                World world(config);
                const RectI64 area{0,0,8192,1024};
                world.reserve_region(area);world.set_simulation_region(area);
                for(int y=0;y<8;++y)for(int x=0;x<64;++x)
                    world.set(x*128+64,y*128+100,Material::Wall);
                observed=warm(world);
                if(world.chunk_count()!=512)throw std::runtime_error("resident extent changed");
                observe("ordinary-resident",generation,botanical,workers,observed,&world);
                for(unsigned i=0;i<botanical;++i)plant(world,i);
                observed=std::max(observed,warm(world));
                observe("botanical-resident",generation,botanical,workers,observed,&world);
                world.clear();
                if(world.chunk_count())throw std::runtime_error("clear retained chunks");
                observe("cleared-live-world",generation,botanical,workers,observed,&world);
            }
            observe("world-destroyed",generation,botanical,workers,observed);
        }
        return 0;
    }catch(const std::exception& error){std::cerr<<"FAIL: "<<error.what()<<"\n";return 1;}
}
