// Linux process residency observer. This is deliberately separate from native
// timing and from the requested-allocation oracle; retained malloc arenas are
// reported as such, never interpreted as live World ownership.
#if !defined(CYBERSAND_RETIREMENT_ACCOUNTING_CONTROL)
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#endif
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <thread>
#include <vector>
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

// Observer-only successor. A completed std::jthread join can precede removal
// of the kernel task from /proc's process-wide Threads count. Keep the first
// count verbatim and observe actual retirement; never change World teardown.
constexpr std::uint64_t retirement_budget_ns = 100000000;
constexpr std::uint64_t sample_spacing_ns = 100000;
constexpr unsigned stable_samples_required = 3;
using RetirementClock = std::chrono::steady_clock;
struct ThreadSample { std::uint64_t elapsed_ns=0, threads=0; };
struct RetirementObservation {
    std::array<ThreadSample,1024> samples{};
    std::size_t count=0;
    bool stable=false;
};
std::uint64_t process_thread_count() {
    std::ifstream status("/proc/self/status");
    std::string line;
    while(std::getline(status,line)) if(line.rfind("Threads:",0)==0)
        return std::stoull(line.substr(8));
    throw std::runtime_error("process thread count unavailable");
}
RetirementObservation observe_retirement(std::uint64_t initial, RetirementClock::time_point start) {
    RetirementObservation result;
    auto elapsed=[&] { return static_cast<std::uint64_t>(
        std::chrono::duration_cast<std::chrono::nanoseconds>(RetirementClock::now()-start).count()); };
    result.samples[result.count++]={elapsed(),initial};
    unsigned stable=initial==1?1:0;
    while(result.count<result.samples.size()) {
        if(elapsed()>=retirement_budget_ns) return result;
        std::this_thread::sleep_for(std::chrono::nanoseconds(sample_spacing_ns));
        const auto threads=process_thread_count();
        const auto stamp=elapsed();
        result.samples[result.count++]={stamp,threads};
        if(stamp>retirement_budget_ns) return result;
        stable=threads==1?stable+1:0;
        if(stable>=stable_samples_required) { result.stable=true; return result; }
    }
    return result;
}
void print_retirement(const RetirementObservation& value) {
    std::cout<<",\"retirement_observation\":{\"budget_ns\":"<<retirement_budget_ns
        <<",\"sample_spacing_ns\":"<<sample_spacing_ns
        <<",\"stable_samples_required\":"<<stable_samples_required
        <<",\"stable_single_thread\":"<<(value.stable?"true":"false")<<",\"samples\":[";
    for(std::size_t i=0;i<value.count;++i) {
        if(i)std::cout<<',';
        std::cout<<"{\"elapsed_ns\":"<<value.samples[i].elapsed_ns
            <<",\"threads\":"<<value.samples[i].threads<<'}';
    }
    std::cout<<"]}";
}
#if !defined(CYBERSAND_RETIREMENT_ACCOUNTING_CONTROL)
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
    const auto retirement_start=RetirementClock::now();
    // Full hashes are read before RSS so their observer cost is represented.
    const auto hash=world?world->physical_state_hash():0;
    const auto memory=process_memory();
    const bool destroyed=std::string(phase)=="world-destroyed";
    const auto retirement=destroyed?observe_retirement(memory.threads,retirement_start):RetirementObservation{};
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
        <<",\"physical_hash\":\""<<std::hex<<std::setfill('0')<<std::setw(16)<<hash<<std::dec<<"\"";
    if(destroyed) print_retirement(retirement);
    std::cout<<"}\n";
    std::cout.flush();
    if(destroyed && !retirement.stable) throw std::runtime_error("bounded process thread retirement failed");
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
#endif
}
#if defined(CYBERSAND_RETIREMENT_ACCOUNTING_CONTROL)
// This branch links no World or other CyberSand native implementation.
int main(int argc,char** argv) {
    try {
        const bool live=argc==2 && std::string(argv[1])=="--live-thread";
        if(!live && !(argc==2 && std::string(argv[1])=="--joined-threads"))
            throw std::runtime_error("expected registered accounting control");
        if(live) {
            std::atomic<bool> release=false,ready=false;
            std::jthread thread([&] { ready.store(true);ready.notify_all();release.wait(false); });
            ready.wait(false);
            const auto start=RetirementClock::now();
            const auto initial=process_thread_count();
            const auto observed=observe_retirement(initial,start);
            release.store(true);release.notify_all();thread.join();
            std::cout<<"{\"control\":\"live-thread\",\"initial_threads\":"<<initial;
            print_retirement(observed);std::cout<<"}\n";
            return observed.stable?0:1;
        }
        for(unsigned iteration=0;iteration<4096;++iteration) {
            { std::vector<std::jthread> threads;
              for(unsigned worker=0;worker<4;++worker)threads.emplace_back([]{});
              threads.clear(); }
            const auto start=RetirementClock::now();
            const auto initial=process_thread_count();
            const auto observed=observe_retirement(initial,start);
            std::cout<<"{\"control\":\"joined-threads\",\"iteration\":"<<iteration
                <<",\"initial_threads\":"<<initial;
            print_retirement(observed);std::cout<<"}\n";
            if(!observed.stable)return 1;
        }
        return 0;
    }catch(const std::exception& error){std::cerr<<"FAIL: "<<error.what()<<"\n";return 1;}
}
#else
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

#endif
