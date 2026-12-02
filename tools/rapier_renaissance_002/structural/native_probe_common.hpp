#pragma once
#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
using namespace cybersand::object_shard;
using Clock = std::chrono::steady_clock;
inline std::array<std::uint64_t,6> phase_ns{}, phase_calls{};
inline std::uint64_t elapsed(Clock::time_point begin) {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-begin).count());
}
inline void require(bool condition,const char* message) {
    if (!condition) throw std::runtime_error(message);
}
inline void accepted(Outcome value,const char* message) { require(value==Outcome::Accepted,message); }
inline void reset_phases() {phase_ns.fill(0);phase_calls.fill(0);}
inline void acknowledge(Shard& shard) {
    const auto& g=shard.geometry();
    accepted(shard.acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest),"synthetic geometry acknowledgement");
}
inline void activate_committed(Registry& registry,Handle handle) {
    accepted(registry.advance(handle,Phase::CommittedInactive,Phase::TerrainInstalled),"terrain phase");
    accepted(registry.advance(handle,Phase::TerrainInstalled,Phase::MaskApplied),"mask phase");
    accepted(registry.advance(handle,Phase::MaskApplied,Phase::ReadyToActivate),"ready phase");
    acknowledge(*registry.find(handle));
    accepted(registry.advance(handle,Phase::ReadyToActivate,Phase::Active),"active phase");
}
inline void activate(Registry& registry,Handle handle) {
    accepted(registry.finish_preparation(handle),"finish preparation");
    accepted(registry.reserve_physics(handle),"synthetic physics reservation");
    accepted(registry.commit(handle),"inventory commit");
    activate_committed(registry,handle);
}
struct Fixture {
    unsigned width{},height{};
    std::vector<std::uint8_t> mask;
    std::vector<std::uint32_t> erases;
};
inline Fixture read_fixture(const char* path) {
    std::ifstream in(path);require(bool(in),"fixture input");
    Fixture f;in>>f.width>>f.height;
    require(f.width && f.height && f.width*f.height<=65536,"fixture bounds");
    f.mask.resize(f.width*f.height);
    for (unsigned y=0;y<f.height;++y) {
        std::string row;in>>row;require(row.size()==f.width,"fixture row width");
        for (unsigned x=0;x<f.width;++x) {require(row[x]=='0'||row[x]=='1',"fixture bit");f.mask[y*f.width+x]=row[x]=='1';}
    }
    unsigned count{};in>>count;require(count<=4096,"edit capacity");
    f.erases.resize(count);for(auto& at:f.erases){in>>at;require(at<f.mask.size()&&f.mask[at],"edit occupied cell");}
    return f;
}
inline Handle populate(Registry& registry,const Fixture& f) {
    Handle h;accepted(registry.prepare({0,0,static_cast<std::uint16_t>(f.width),static_cast<std::uint16_t>(f.height)},7,h),"prepare");
    auto* s=registry.find(h);
    for(std::size_t at=0;at<f.mask.size();++at) if(f.mask[at])
        accepted(s->set_cell(at,{Material::Wood,0,0,200},Role::Structural,7),"populate");
    return h;
}
inline void check_geometry(const Shard& shard,const std::vector<std::uint8_t>& expected) {
    require(expected.size()==shard.area(),"oracle area");
    std::vector<unsigned> coverage(shard.area());
    const auto b=shard.bounds();
    for(const auto& r:shard.geometry().shapes) {
        require(r.width&&r.height&&r.x+r.width<=b.width&&r.y+r.height<=b.height,"shape bounds");
        for(unsigned y=r.y;y<r.y+r.height;++y)for(unsigned x=r.x;x<r.x+r.width;++x)++coverage[y*b.width+x];
    }
    long double mass=0,xsum=0,ysum=0,inertia=0;
    for(std::size_t at=0;at<coverage.size();++at) {
        require(coverage[at]==expected[at],"exact disjoint structural union");
        require(shard.structural(at)==bool(expected[at]),"native structural mask");
        if(shard.role(at)==Role::Structural||shard.role(at)==Role::Cargo) {
            ++mass;xsum+=at%b.width+.5L;ysum+=at/b.width+.5L;
        }
    }
    if(mass) {
        xsum/=mass;ysum/=mass;
        for(std::size_t at=0;at<coverage.size();++at) if(shard.role(at)==Role::Structural||shard.role(at)==Role::Cargo) {
            const auto dx=at%b.width+.5L-xsum,dy=at/b.width+.5L-ysum;
            inertia+=dx*dx+dy*dy+1.L/6.L;
        }
    }
    const auto& actual=shard.geometry().mass;
    require(actual.mass==mass,"mass oracle");
    require(std::abs(actual.com_x-xsum)<1e-9L&&std::abs(actual.com_y-ysum)<1e-9L,"COM oracle");
    require(std::abs(actual.inertia-inertia)<1e-10L*(1+std::abs(inertia)),"inertia oracle");
}
inline void print_geometry(const Geometry& g) {
    std::cout<<"{\"revision\":"<<g.revision<<",\"shape_digest\":\""<<g.shape_digest<<"\",\"mask_digest\":\""<<g.mask_digest
      <<"\",\"mass\":"<<g.mass.mass<<",\"com\":["<<g.mass.com_x<<','<<g.mass.com_y<<"],\"inertia\":"<<g.mass.inertia
      <<",\"islands\":"<<g.islands<<",\"rectangles\":[";
    bool first=true;for(const auto& r:g.shapes){if(!first)std::cout<<',';first=false;std::cout<<'['<<r.x<<','<<r.y<<','<<r.width<<','<<r.height<<']';}
    std::cout<<"]}";
}
inline void print_phases(const std::array<std::uint64_t,6>& values) {
    std::cout<<'[';for(unsigned i=0;i<values.size();++i){if(i)std::cout<<',';std::cout<<values[i];}std::cout<<']';
}
