// Native authoritative-read differential + matched microbenchmark.
// No renderer, GDScript, synthetic cell storage or simulation-worker waits.
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <limits>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using Clock = std::chrono::steady_clock;
std::size_t checks = 0;

void require(bool condition, const char* label) {
    ++checks;
    if (!condition) throw std::runtime_error(label);
}

void compare_row(const World& world, std::int64_t x, std::int64_t y, std::size_t n) {
    std::vector<Material> stored(n, Material::Wall);
    std::vector<std::uint16_t> bodies(n, 65535U);
    require(world.copy_stored_authoring_row(x,y,stored,bodies), "valid row refused");
    for (std::size_t i=0;i<n;++i) {
        const auto px = x + static_cast<std::int64_t>(i);
        require(stored[i] == world.stored_material(px,y), "stored identity differs");
        require(bodies[i] == world.transient_obstacle_at(px,y), "body identity differs");
    }
}

void oracle() {
    World world;
    world.reserve_region({-128,-128,256,256});
    world.set(-128,-3,Material::Stone);
    world.set(-1,-3,Material::Sand);
    world.set(0,-3,Material::Concrete);
    require(world.set_cell_state(127,-3,Material::Water,37,0), "fractional water fixture");
    world.configure_transient_obstacles({-2,-4,130,4});
    require(world.set_transient_obstacle(-1,-3,1), "occupied stored Sand");
    require(world.set_transient_obstacle(127,-3,2), "occupied fractional Water");
    require(world.set_transient_obstacle(1,-2,3), "occupied stored Empty");
    const auto hash = world.physical_state_hash();
    const auto dirty = world.dirty_chunk_count();
    const auto hard = world.hard_surface_revision();
    for (const auto y : {-129,-128,-5,-4,-3,-2,-1,0,127,128})
        for (const auto x : {-257,-129,-128,-3,-2,-1,0,1,126,127,128,255})
            for (const auto n : {1U,3U,4U,31U,128U,129U,513U,4096U})
                compare_row(world,x,y,n);
    compare_row(world,std::numeric_limits<std::int64_t>::min(),-3,128);
    compare_row(world,std::numeric_limits<std::int64_t>::max()-127,-3,128);
    require(world.physical_state_hash()==hash && world.dirty_chunk_count()==dirty &&
        world.hard_surface_revision()==hard, "copy altered native state or dirty publication");
    world.clear_transient_obstacles();
    compare_row(world,-130,-3,260);
    std::array<Material,2> m{Material::Wall,Material::Wall};
    std::array<std::uint16_t,2> b{7,7};
    require(!world.copy_stored_authoring_row(std::numeric_limits<std::int64_t>::max(),0,m,b),
            "overflowing inclusive row accepted");
    require(!world.copy_stored_authoring_row(0,0,m,std::span<std::uint16_t>(b.data(),1)),
            "mismatched output spans accepted");
    require(!world.copy_stored_authoring_row(0,0,{},{}), "empty row accepted");
    std::vector<Material> too_many(4097,Material::Wall);
    std::vector<std::uint16_t> too_many_bodies(4097,7);
    require(!world.copy_stored_authoring_row(0,0,too_many,too_many_bodies), "row exceeds slice cap");
    require(m[0]==Material::Wall && m[1]==Material::Wall && b[0]==7 && b[1]==7 &&
        std::all_of(too_many.begin(),too_many.end(),[](auto v){return v==Material::Wall;}) &&
        std::all_of(too_many_bodies.begin(),too_many_bodies.end(),[](auto v){return v==7;}),
        "refusal wrote output");
}

struct Packet {
    explicit Packet(std::size_t n): materials(n), bodies(n) {}
    std::vector<Material> materials;
    std::vector<std::uint16_t> bodies;
};

void collect(const World& world, RectI64 r, Packet& packet, bool spans) {
    const auto width = static_cast<std::size_t>(r.width);
    for (std::int64_t dy=0;dy<r.height;++dy) {
        const auto off=static_cast<std::size_t>(dy)*width;
        const auto y=r.y+dy;
        if (spans) {
            if (!world.copy_stored_authoring_row(r.x,y,
                std::span<Material>(packet.materials).subspan(off,width),
                std::span<std::uint16_t>(packet.bodies).subspan(off,width)))
                throw std::runtime_error("timed row refused");
        } else {
            for (std::size_t dx=0;dx<width;++dx) {
                const auto x=r.x+static_cast<std::int64_t>(dx);
                packet.materials[off+dx]=world.stored_material(x,y);
                packet.bodies[off+dx]=world.transient_obstacle_at(x,y);
            }
        }
    }
}

void benchmark(const World& world, RectI64 region, const std::string& label) {
    const auto n=static_cast<std::size_t>(region.width*region.height);
    Packet reference(n), result(n);
    collect(world,region,reference,false);
    collect(world,region,result,true);
    require(reference.materials==result.materials && reference.bodies==result.bodies,
            "benchmark warmup parity");
    std::array<std::vector<double>,2> samples;
    constexpr std::array<int,12> order{0,1,1,0,1,0,0,1,0,1,1,0};
    // Twelve independent paired wall-time windows, same World and buffers.
    // Verify every timed output outside the measured section. Repeated reads
    // are an explicit warm-cache microbenchmark, not a fresh-world latency.
    for (const auto mode:order) {
        const auto start=Clock::now();
        for (int repeat=0;repeat<64;++repeat) collect(world,region,result,mode==1);
        const auto stop=Clock::now();
        require(reference.materials==result.materials && reference.bodies==result.bodies,
                "timed material/body identity mismatch");
        samples[static_cast<std::size_t>(mode)].push_back(
            std::chrono::duration<double,std::micro>(stop-start).count()/64.0);
    }
    auto median=[](auto v){std::sort(v.begin(),v.end());return (v[2]+v[3])/2.0;};
    std::cout<<"AUTHORING_ROW_BENCH {\"case\":\""<<label<<"\",\"cells\":"<<n
        <<",\"scalar_median_usec\":"<<median(samples[0])
        <<",\"span_median_usec\":"<<median(samples[1])
        <<",\"speedup\":"<<median(samples[0])/median(samples[1])
        <<",\"scalar_samples\":[";
    for (std::size_t i=0;i<samples[0].size();++i) std::cout<<(i?",":"")<<samples[0][i];
    std::cout<<"],\"span_samples\":[";
    for (std::size_t i=0;i<samples[1].size();++i) std::cout<<(i?",":"")<<samples[1][i];
    std::cout<<"]}\n";
}
}

int main(int argc,char**) try {
    oracle();
    if (argc==1) {
        World world;
        world.reserve_region({0,0,512,512});
        for (int y=0;y<512;y+=4) for (int x=0;x<512;x+=4)
            world.set(x,y,(x+y)%8==0?Material::Stone:Material::Sand);
        world.configure_transient_obstacles({0,0,512,512});
        for (int y=0;y<512;y+=17) for (int x=0;x<512;x+=23)
            require(world.set_transient_obstacle(x,y,1), "benchmark mask installation");
        const auto hash=world.physical_state_hash();
        benchmark(world,{0,0,128,128},"16k-resident");
        benchmark(world,{0,0,256,256},"65k-resident");
        benchmark(world,{0,0,512,512},"262k-resident");
        benchmark(world,{-256,-256,512,512},"262k-partially-resident");
        require(hash==world.physical_state_hash(),"benchmark mutated World");
    }
    std::cout<<"AUTHORING_ROW_ORACLE_PASS "<<checks<<"\n";
    return 0;
} catch (const std::exception& e) {
    std::cerr<<"AUTHORING_ROW_FAIL "<<e.what()<<"\n";
    return 1;
}
