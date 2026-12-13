// Advisory cost probe for exact authored gallery rectangles. Separate from the
// immutable registered Material Renaissance performance gate.
#include "cybersand/world.hpp"
#include "cybersand/sha256.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <stdexcept>
#include <string>
#include <vector>
using namespace cybersand;
using Clock = std::chrono::steady_clock;
std::string tuple_digest(const World& world,int width,int height) {
    Sha256 hash;
    for(int y=0;y<height;++y)for(int x=0;x<width;++x) {
        const auto a=world.stored_state_a(x,y);
        const auto t=static_cast<std::uint16_t>(world.stored_temperature(x,y));
        const std::array<std::uint8_t,6> cell{{static_cast<std::uint8_t>(world.stored_material(x,y)),
            static_cast<std::uint8_t>(a),static_cast<std::uint8_t>(a>>8U),world.stored_state_b(x,y),
            static_cast<std::uint8_t>(t),static_cast<std::uint8_t>(t>>8U)}};
        hash.update(cell);
    }
    return Sha256::hex(hash.finish());
}
double percentile(std::vector<double> values,double q) {
    std::sort(values.begin(),values.end());
    return values[static_cast<std::size_t>(std::ceil(q*values.size()))-1U];
}
void phase(World& world,const char* name,int width,int height) {
    constexpr unsigned count=256U;
    const auto begin_tick=world.completed_tick_index();
    std::array<std::uint64_t,5> topology{};
    std::uint64_t visited=0,moved=0,blocks=0,scheduled=0,zero_work=0;
    std::vector<double> timings;timings.reserve(count);
    for(unsigned tick=0;tick<count;++tick) {
        const auto start=Clock::now();const auto result=world.tick();
        timings.push_back(std::chrono::duration<double,std::milli>(Clock::now()-start).count());
        if(result.worker_threads_observed>4U)throw std::runtime_error("unexpected worker topology");
        ++topology[result.worker_threads_observed];
        visited+=result.visited_cells;moved+=result.moved_cells;blocks+=result.active_blocks_after;
        scheduled+=result.scheduled_cores;zero_work+=result.visited_cells==0U;
    }
    if(world.completed_tick_index()!=begin_tick+count)throw std::runtime_error("semantic tick mismatch");
    const auto elapsed=std::accumulate(timings.begin(),timings.end(),0.0);
    const auto ledger=world.quantity_ledger();
    std::cout<<"{\"name\":\""<<name<<"\",\"first_completed_tick\":"<<begin_tick+1U
        <<",\"last_completed_tick\":"<<world.completed_tick_index()<<",\"semantic_ticks\":"<<count
        <<",\"elapsed_ms\":"<<elapsed<<",\"ticks_per_second\":"<<count*1000.0/elapsed
        <<",\"median_tick_ms\":"<<percentile(timings,.5)<<",\"p95_tick_ms\":"<<percentile(timings,.95)
        <<",\"p99_tick_ms\":"<<percentile(timings,.99)<<",\"maximum_tick_ms\":"<<*std::max_element(timings.begin(),timings.end())
        <<",\"visited_cells\":"<<visited<<",\"moved_cells\":"<<moved<<",\"zero_work_ticks\":"<<zero_work
        <<",\"mean_active_blocks\":"<<static_cast<double>(blocks)/count<<",\"scheduled_cores\":"<<scheduled
        <<",\"resident_chunks\":"<<world.chunk_count()<<",\"water_quantity\":"<<ledger.water_visible+ledger.water_overfill
        <<",\"tuple_sha256\":\""<<tuple_digest(world,width,height)<<"\",\"worker_histogram\":[";
    for(unsigned i=0;i<topology.size();++i)std::cout<<(i?",":"")<<topology[i];
    std::cout<<"],\"material_counts\":[";
    for(unsigned i=0;i<ledger.material_cells.size();++i)std::cout<<(i?",":"")<<ledger.material_cells[i];
    std::cout<<"],\"tick_ms\":[";
    for(unsigned i=0;i<timings.size();++i)std::cout<<(i?",":"")<<timings[i];
    std::cout<<"]}";
}
int main(int argc,char** argv) {
    try {
        if(argc!=3)throw std::runtime_error("usage: gallery_cost_probe rectangle-input workers");
        const auto workers=std::stoi(argv[2]);
        if(workers!=1 && workers!=4)throw std::runtime_error("workers must be 1 or 4");
        std::ifstream input(argv[1]);int width=0,height=0,count=0;
        if(!(input>>width>>height>>count)||width!=512||height!=512||count<1||count>4096)
            throw std::runtime_error("invalid authored rectangle header");
        WorldConfig config;config.worker_threads=static_cast<std::uint32_t>(workers);
        World world(config);world.reserve_region({0,0,width,height});
        world.set_simulation_region(RectI64{0,0,width,height});
        for(int i=0;i<count;++i) {
            int x=0,y=0,w=0,h=0,id=0;
            if(!(input>>x>>y>>w>>h>>id)||x<0||y<0||w<1||h<1||x+w>width||y+h>height
                ||id<0||id>166||!valid_material(static_cast<std::uint16_t>(id)))
                throw std::runtime_error("invalid authored rectangle");
            for(int yy=y;yy<y+h;++yy)for(int xx=x;xx<x+w;++xx)world.set(xx,yy,static_cast<Material>(id));
        }
        std::string tail;if(input>>tail)throw std::runtime_error("unexpected trailing rectangle input");
        std::cout<<std::setprecision(12)<<"{\"schema\":1,\"requested_workers\":"<<workers
            <<",\"parallel_job_threshold\":"<<config.parallel_job_threshold
            <<",\"width\":"<<width<<",\"height\":"<<height<<",\"setup_tuple_sha256\":\""
            <<tuple_digest(world,width,height)<<"\",\"phases\":[";
        phase(world,"early_active",width,height);
        while(world.completed_tick_index()<2048U)(void)world.tick();
        std::cout<<",";phase(world,"after_2048",width,height);std::cout<<"]}\n";
    }catch(const std::exception& error){std::cerr<<"GALLERY_COST_FAIL "<<error.what()<<'\n';return 1;}
}
