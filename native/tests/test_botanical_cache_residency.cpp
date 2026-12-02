// Independent requested-allocation and lifetime evidence. These counters are
// observers, not timing instrumentation; measured timings are intentionally absent.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <limits>
#include <memory>
#include <new>
#include <stdexcept>
#include <string>

#if defined(__has_feature)
#if __has_feature(address_sanitizer)
#define BOTANICAL_RESIDENCY_ASAN 1
#endif
#endif
#if defined(__SANITIZE_ADDRESS__)
#define BOTANICAL_RESIDENCY_ASAN 1
#endif

#if !defined(BOTANICAL_RESIDENCY_ASAN)
namespace allocation_observer {
std::atomic<std::size_t> outstanding{0}, refused{0}, requests{0};
std::atomic<bool> refuse{false};
struct Header { void* base; std::size_t bytes; };
void* allocate(std::size_t bytes, std::size_t alignment) {
    requests.fetch_add(1, std::memory_order_relaxed);
    if (refuse.load(std::memory_order_relaxed)) {
        refused.fetch_add(1, std::memory_order_relaxed);
        throw std::bad_alloc();
    }
    alignment = std::max(alignment, alignof(Header));
    if (bytes > std::numeric_limits<std::size_t>::max() - alignment - sizeof(Header)) throw std::bad_alloc();
    void* base = std::malloc(bytes + alignment + sizeof(Header));
    if (!base) throw std::bad_alloc();
    const auto start = reinterpret_cast<std::uintptr_t>(base) + sizeof(Header);
    const auto address = (start + alignment - 1) & ~(static_cast<std::uintptr_t>(alignment) - 1);
    auto* header = reinterpret_cast<Header*>(address) - 1;
    header->base = base; header->bytes = bytes;
    outstanding.fetch_add(bytes, std::memory_order_relaxed);
    return reinterpret_cast<void*>(address);
}
void release(void* ptr) noexcept {
    if (!ptr) return;
    auto* header = static_cast<Header*>(ptr) - 1;
    outstanding.fetch_sub(header->bytes, std::memory_order_relaxed);
    std::free(header->base);
}
}
void* operator new(std::size_t n) { return allocation_observer::allocate(n, alignof(std::max_align_t)); }
void* operator new[](std::size_t n) { return ::operator new(n); }
void* operator new(std::size_t n, std::align_val_t a) { return allocation_observer::allocate(n, static_cast<std::size_t>(a)); }
void* operator new[](std::size_t n, std::align_val_t a) { return ::operator new(n,a); }
void operator delete(void* p) noexcept { allocation_observer::release(p); }
void operator delete[](void* p) noexcept { allocation_observer::release(p); }
void operator delete(void* p,std::size_t) noexcept { allocation_observer::release(p); }
void operator delete[](void* p,std::size_t) noexcept { allocation_observer::release(p); }
void operator delete(void* p,std::align_val_t) noexcept { allocation_observer::release(p); }
void operator delete[](void* p,std::align_val_t) noexcept { allocation_observer::release(p); }
void operator delete(void* p,std::size_t,std::align_val_t) noexcept { allocation_observer::release(p); }
void operator delete[](void* p,std::size_t,std::align_val_t) noexcept { allocation_observer::release(p); }
#endif

namespace {
using namespace cybersand;
namespace mf = megaflora;
std::size_t checks = 0;
void require(bool value, const char* reason) { ++checks; if (!value) throw std::runtime_error(reason); }
std::size_t outstanding() {
#if !defined(BOTANICAL_RESIDENCY_ASAN)
    return allocation_observer::outstanding.load(std::memory_order_relaxed);
#else
    return 0;
#endif
}
WorldConfig configuration(unsigned workers, std::size_t chunks=256) {
    WorldConfig config;
    config.worker_threads=workers;
    config.parallel_job_threshold=1;
    config.maximum_chunk_count=config.active_chunk_capacity=chunks;
    config.active_core_capacity=chunks*4;
    config.sleep_after_quiet_ticks=16;
    return config;
}
void tissue(World& world, int x, int y) {
    world.set(x,y+1,Material::Wall);
    require(world.set_cell_state(x,y,Material::BroadOak,0,mf::encode(mf::Role::Anchor,1,0)),"anchor admission");
    for(int row=y-1;row>=y-12;--row)
        require(world.set_cell_state(x,row,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)),"stem admission");
}
void warm(World& world) { for(unsigned i=0;i<24;++i)(void)world.tick(); }
void same(const World& a,const World& b) {
    require(!a.has_failed()&&!b.has_failed(),"optional cache allocation quarantined World");
    require(a.state_hash()==b.state_hash(),"allocation refusal changed native state");
    require(a.physical_state_hash()==b.physical_state_hash(),"allocation refusal changed physical state");
    require(a.save_physical_state()==b.save_physical_state(),"allocation refusal changed supported save bytes");
}

void memory_case(std::size_t chunks, unsigned botanical_chunks, unsigned workers) {
    const auto baseline=outstanding();
    std::size_t reserved=0, initial=0, ordinary=0, populated=0, cleared=0;
    [[maybe_unused]] std::size_t requested_ordinary=0,requested_populated=0,requested_cleared=0;
    std::size_t resident=0,resident_entries=0;
    {
        auto config=configuration(workers,2048);
        World world(config);
        reserved=world.current_resident_reservation_bytes();
        initial=world.current_resident_storage_bytes();
        const int columns=static_cast<int>(chunks/8);
        const RectI64 area{0,0,columns*128,1024};
        world.reserve_region(area);world.set_simulation_region(area);
        for(int y=0;y<8;++y)for(int x=0;x<columns;++x)world.set(x*128+64,y*128+100,Material::Wall);
        warm(world);
        ordinary=world.current_resident_storage_bytes();requested_ordinary=outstanding()-baseline;
        require(world.chunk_count()==chunks,"memory fixture changed resident chunk count");
        resident_entries=world.chunk_count()*static_cast<std::size_t>(config.chunk_size)*static_cast<std::size_t>(config.chunk_size);
        require(ordinary<=reserved,"ordinary storage exceeds declared reservation");
        for(unsigned i=0;i<botanical_chunks;++i)
            tissue(world,static_cast<int>(i%static_cast<unsigned>(columns))*128+64,
                         static_cast<int>(i/static_cast<unsigned>(columns))*128+99);
        warm(world);
        populated=world.current_resident_storage_bytes();requested_populated=outstanding()-baseline;
        resident=world.resident_cell_bytes();
        require(populated<=reserved,"botanical storage exceeds declared reservation");
#if !defined(BOTANICAL_RESIDENCY_ASAN)
        require(requested_populated<=reserved,"observed native allocations exceed reservation");
#endif
        world.clear();cleared=world.current_resident_storage_bytes();requested_cleared=outstanding()-baseline;
        require(world.chunk_count()==0,"clear retained resident chunks");
    }
    [[maybe_unused]] const auto remaining=outstanding()-baseline;
#if !defined(BOTANICAL_RESIDENCY_ASAN)
    if(remaining!=0) std::cerr<<"requested baseline="<<baseline<<" remaining="<<remaining<<"\n";
    require(remaining==0,"World destruction retained requested allocations");
#endif
    std::cout<<"{\"kind\":\"botanical-residency\",\"requested_chunks\":"<<chunks
             <<",\"botanical_chunks\":"<<botanical_chunks<<",\"workers\":"<<workers
             <<",\"resident_entries\":"<<resident_entries<<",\"maximum_chunk_count\":2048"
             <<",\"initial_estimate\":"<<initial<<",\"ordinary_estimate\":"<<ordinary
             <<",\"populated_estimate\":"<<populated<<",\"reservation_estimate\":"<<reserved
             <<",\"resident_cell_and_activity_bytes\":"<<resident<<",\"after_clear_estimate\":"<<cleared
             
#if !defined(BOTANICAL_RESIDENCY_ASAN)
             <<",\"allocation_counter_enabled\":true"
             <<",\"ordinary_requested_allocation\":"<<requested_ordinary
             <<",\"populated_requested_allocation\":"<<requested_populated
             <<",\"after_clear_requested_allocation\":"<<requested_cleared
             <<",\"requested_bytes_after_destruction\":"<<remaining
#else
             <<",\"allocation_counter_enabled\":false"
#endif
             <<"}\n";
}

void refused_optional_allocation(unsigned workers,bool serial) {
#if !defined(BOTANICAL_RESIDENCY_ASAN)
    const auto baseline=outstanding();
    const auto before_refused=allocation_observer::refused.load();
    {
        auto config=configuration(workers);
        if(serial)config.backend=SimulationBackend::SerialInPlace;
        World actual(config),reference(config);
        const RectI64 area{0,0,512,512};
        for(auto* world:{&actual,&reference}) {
            world->reserve_region(area);world->set_simulation_region(area);
            for(int y=0;y<4;++y)for(int x=0;x<4;++x)world->set(x*128+64,y*128+100,Material::Wall);
            warm(*world);
            for(int y=0;y<4;++y)for(int x=0;x<4;++x)tissue(*world,x*128+64,y*128+99);
        }
        for(unsigned tick=0;tick<40;++tick) {
            allocation_observer::refuse.store(true);
            try { (void)actual.tick(); }
            catch(...) { allocation_observer::refuse.store(false);throw; }
            allocation_observer::refuse.store(false);
            (void)reference.tick();same(actual,reference);
        }
        require(allocation_observer::refused.load()>before_refused,"allocation-refusal control did not exercise a real allocation");
        auto restored=World::restore_physical_state(config,actual.save_physical_state());same(actual,*restored);
        tissue(actual,40,99);tissue(*restored,40,99);
        for(unsigned tick=0;tick<16;++tick){(void)actual.tick();(void)restored->tick();same(actual,*restored);}
    }
    require(outstanding()==baseline,"refused/retired World leaked requested allocations");
    std::cout<<"{\"kind\":\"optional-allocation-refusal\",\"workers\":"<<workers
             <<",\"serial\":"<<(serial?"true":"false")<<",\"refused_requests\":"
             <<allocation_observer::refused.load()-before_refused<<",\"state_and_save_bytes_equal\":true}\n";
#else
    (void)workers;(void)serial;
    std::cout<<"{\"kind\":\"optional-allocation-refusal\",\"status\":\"unsupported-under-asan-interception\"}\n";
#endif
}

void repeated_retirement() {
    [[maybe_unused]] const auto baseline=outstanding();
    for(unsigned generation=0;generation<32;++generation) {
        {
            auto config=configuration(1+generation%4);
            World world(config);
            const RectI64 area{0,0,256,256};
            world.reserve_region(area);world.set_simulation_region(area);
            tissue(world,64,99);warm(world);
            auto restored=World::restore_physical_state(config,world.save_physical_state());
            same(world,*restored);
        }
#if !defined(BOTANICAL_RESIDENCY_ASAN)
        require(outstanding()==baseline,"repeated replacement retained requested allocations");
#endif
    }
    std::cout<<"{\"kind\":\"repeated-world-retirement\",\"generations\":32"
#if !defined(BOTANICAL_RESIDENCY_ASAN)
             <<",\"requested_bytes_retained\":"<<outstanding()-baseline
#else
             <<",\"allocation_counter_enabled\":false"
#endif
             <<"}\n";
}
} // namespace

int main(int argc,char** argv) {
    try {
        const bool memory_only=argc==2&&std::string(argv[1])=="--memory-only";
        std::cout<<"Requested new/delete bytes exclude allocator retention and OS working set; no throughput claim.\n";
        // WorldConfig initializes process-wide immutable policy tables. Admit
        // those once, explicitly, before measuring per-World ownership.
        [[maybe_unused]] const auto policy_before=outstanding();
        { const LiquidSolverPolicy policy; (void)policy; }
        std::cout<<"{\"kind\":\"immutable-policy-bootstrap\""
#if !defined(BOTANICAL_RESIDENCY_ASAN)
                 <<",\"requested_bytes\":"<<outstanding()-policy_before
#else
                 <<",\"allocation_counter_enabled\":false"
#endif
                 <<"}\n";
        memory_case(512,0,1);
        memory_case(512,16,1);
        memory_case(64,16,4);
        if(!memory_only) {
            refused_optional_allocation(1,true);
            refused_optional_allocation(1,false);
            refused_optional_allocation(4,false);
            repeated_retirement();
        }
        std::cout<<"PASS "<<checks<<" checks\n";
        return 0;
    } catch(const std::exception& error) {
#if !defined(BOTANICAL_RESIDENCY_ASAN)
        allocation_observer::refuse.store(false);
#endif
        std::cerr<<"FAIL: "<<error.what()<<"\n";
        return 1;
    }
}
