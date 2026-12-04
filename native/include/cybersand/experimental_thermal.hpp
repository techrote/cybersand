#pragma once
// Opt-in serial research domain; no production thermal or persistence law.
#include "cybersand/world.hpp"
#include <algorithm>
#include <cstdint>
#include <limits>
#include <memory>
#include <span>
#include <stdexcept>
#include <vector>

namespace cybersand {
struct ThermalSeed {
    Material material = Material::Empty;
    int temperature = 0; // experimental units, reference zero, not SI
};

struct ExperimentalThermalDomain {
    using I = std::int64_t;
    static constexpr I scale = I{1} << 24;
    static constexpr I max_energy = I{4} * 256 * scale;
    static constexpr I budget = I{1} << 55;
    struct Record { I energy = 0; Material witness = Material::Empty; };
    const std::int64_t x0,y0;
    const int width,height;
    std::vector<Record> records;
    std::vector<I> delta;
    I initial=0,sources=0,sinks=0;
    std::uint64_t steps=0,moves=0;
    std::size_t nonzero_faces=0;

    static int capacity(Material m) {
        switch(m) {
            case Material::Empty:return 0;
            case Material::Wall:case Material::Glass:return 1;
            case Material::Sand:return 2;
            case Material::Metal:return 4;
            default:throw std::invalid_argument("unsupported thermal material");
        }
    }
    static int conductivity(Material m) {
        switch(m) {
            case Material::Empty:case Material::Wall:return 0;
            case Material::Glass:return 2;
            case Material::Sand:return 1;
            case Material::Metal:return 8;
            default:throw std::invalid_argument("unsupported thermal material");
        }
    }
    static I limit(Material m) { return I{capacity(m)}*256*scale; }
    static std::size_t checked_size(std::int64_t x,std::int64_t y,int w,int h,std::size_t n) {
        if(x < -1000000 || x > 1000000 || y < -1000000 || y > 1000000 ||
           w<3 || w>512 || h<3 || h>512 ||
           n!=static_cast<std::size_t>(w)*static_cast<std::size_t>(h))
            throw std::invalid_argument("thermal rectangle outside bounded domain");
        return n;
    }
    ExperimentalThermalDomain(std::int64_t x,std::int64_t y,int w,int h,
                              std::span<const ThermalSeed> seeds)
      :x0(x),y0(y),width(w),height(h),
       records(checked_size(x,y,w,h,seeds.size())),delta(records.size()) {
        for(int j=0;j<h;++j)for(int i=0;i<w;++i) {
            auto k=local(i,j);auto s=seeds[k];int c=capacity(s.material);
            if(s.temperature < -256 || s.temperature > 256 ||
               (!c && s.temperature!=0) ||
               ((i==0 || j==0 || i==w-1 || j==h-1) && s.material!=Material::Wall))
                throw std::invalid_argument("invalid thermal seed or unsealed boundary");
            records[k]={I{c}*s.temperature*scale,s.material};
            initial+=records[k].energy;
        }
    }
    std::size_t local(int x,int y) const noexcept {
        return static_cast<std::size_t>(y)*static_cast<std::size_t>(width)+static_cast<std::size_t>(x);
    }
    bool contains(std::int64_t x,std::int64_t y) const noexcept {
        return x>=x0 && y>=y0 && x<x0+width && y<y0+height;
    }
    bool interior(std::int64_t x,std::int64_t y) const noexcept {
        return contains(x,y) && x>x0 && y>y0 && x<x0+width-1 && y<y0+height-1;
    }
    std::size_t index(std::int64_t x,std::int64_t y) const {
        if(!contains(x,y))throw std::out_of_range("outside thermal domain");
        return local(static_cast<int>(x-x0),static_cast<int>(y-y0));
    }
    I total() const noexcept {
        I sum=0;for(const auto& c:records)sum+=c.energy;return sum;
    }
    I temperature_quanta(std::size_t i) const {
        const auto& c=records.at(i);int cap=capacity(c.witness);
        if(!cap)throw std::logic_error("Empty has no material temperature");
        return c.energy/cap;
    }
    void verify(const World& world) const {
        for(int j=0;j<height;++j)for(int i=0;i<width;++i) {
            const auto& c=records[local(i,j)];
            if(world.stored_material(x0+i,y0+j)!=c.witness ||
               c.energy < -limit(c.witness) || c.energy > limit(c.witness))
                throw std::logic_error("thermal custody mismatch");
        }
        if(total()!=initial+sources-sinks)throw std::logic_error("thermal ledger mismatch");
    }
    // The native tuple remains material authority. The record's material ID is
    // a custody witness, not a second mutable material grid.
    void check_move(std::int64_t ax,std::int64_t ay,std::int64_t bx,std::int64_t by,
                    Material a,Material b,bool swap) const {
        if(!interior(ax,ay) || !interior(bx,by) || (ax==bx && ay==by) ||
           a==Material::Empty || a==Material::Wall || b==Material::Wall ||
           (!swap && b!=Material::Empty) ||
           records[index(ax,ay)].witness!=a || records[index(bx,by)].witness!=b ||
           moves==std::numeric_limits<std::uint64_t>::max())
            throw std::logic_error("unsupported or stale native thermal move");
    }
    void commit_move(std::int64_t ax,std::int64_t ay,std::int64_t bx,std::int64_t by) noexcept {
        std::swap(records[local(static_cast<int>(ax-x0),static_cast<int>(ay-y0))],
                  records[local(static_cast<int>(bx-x0),static_cast<int>(by-y0))]);
        ++moves;
    }
    bool heat(std::size_t i,I q) {
        auto& c=records.at(i);
        if(c.witness==Material::Empty || q < -2*max_energy || q > 2*max_energy)return false;
        I next=c.energy+q;
        if(next < -limit(c.witness) || next > limit(c.witness))return false;
        if((q>=0 && sources>budget-q) || (q<0 && sinks>budget+q))return false;
        c.energy=next;if(q>=0)sources+=q;else sinks-=q;return true;
    }
    // Harmonic interface conductance, immutable E, dt=1/32. C<=4, K<=8,
    // |E|<=2^34 and numerator <2^44; all products fit signed int64.
    // Four-face stability: dt*sum(G)/C<=1; truncation toward zero.
    static I exchange(const Record& a,const Record& b) {
        int ka=conductivity(a.witness),kb=conductivity(b.witness);
        if(!ka || !kb)return 0;
        I ca=capacity(a.witness),cb=capacity(b.witness);
        return (a.energy*cb-b.energy*ca)*(2*ka*kb)/(32*ca*cb*(ka+kb));
    }
    void advance(const World& world) {
        verify(world);
        if(steps==std::numeric_limits<std::uint64_t>::max())
            throw std::overflow_error("thermal clock exhausted");
        std::fill(delta.begin(),delta.end(),I{0});
        std::size_t active=0;
        auto face=[&](std::size_t a,std::size_t b){
            I q=exchange(records[a],records[b]);delta[a]-=q;delta[b]+=q;active+=q!=0;
        };
        for(int j=0;j<height;++j)for(int i=0;i<width;++i) {
            auto a=local(i,j);
            if(i+1<width)face(a,local(i+1,j));
            if(j+1<height)face(a,local(i,j+1));
        }
        I sum=0;
        for(std::size_t i=0;i<records.size();++i) {
            I next=records[i].energy+delta[i];
            if(next < -limit(records[i].witness) || next > limit(records[i].witness))
                throw std::logic_error("thermal step outside bound");
            sum+=next;
        }
        if(sum!=initial+sources-sinks)throw std::logic_error("nonconservative thermal step");
        for(std::size_t i=0;i<records.size();++i)records[i].energy+=delta[i];
        nonzero_faces=active;++steps;
    }
};

// Exclusive actual-World owner: no mutable escape, no arbitrary paint, save,
// phase/reaction, liquid, parcel or mechanical admission. Fresh authored
// chambers only. Native legacy T remains unchanged and is not the E authority.
class ExperimentalThermalWorld {
    World world_;
    ExperimentalThermalDomain& state() {
        world_.require_healthy();return *world_.experimental_thermal_;
    }
    const ExperimentalThermalDomain& state() const {
        world_.require_healthy();return *world_.experimental_thermal_;
    }
public:
    using I=ExperimentalThermalDomain::I;
    static constexpr I scale=ExperimentalThermalDomain::scale;
    static WorldConfig native_config() {
        WorldConfig c;c.chunk_size=32;c.scheduling_core_size=32;c.activity_block_size=16;
        c.backend=SimulationBackend::SerialInPlace;c.worker_threads=1;c.maximum_chunk_count=1024;
        return c;
    }
    ExperimentalThermalWorld(std::int64_t x,std::int64_t y,int w,int h,
                             std::span<const ThermalSeed> seeds):world_(native_config()) {
        auto d=std::make_unique<ExperimentalThermalDomain>(x,y,w,h,seeds);
        world_.reserve_region({x-32,y-32,w+64,h+64});
        world_.set_simulation_region(RectI64{x,y,w,h});
        for(int j=0;j<h;++j)for(int i=0;i<w;++i) {
            auto m=seeds[d->local(i,j)].material;
            if(m!=Material::Empty)world_.set(x+i,y+j,m);
        }
        d->verify(world_);world_.experimental_thermal_=std::move(d);
    }
    ExperimentalThermalWorld(const ExperimentalThermalWorld&)=delete;
    ExperimentalThermalWorld& operator=(const ExperimentalThermalWorld&)=delete;
    TickStats tick(){return world_.tick();}
    bool heat(std::int64_t x,std::int64_t y,I q){
        auto& d=state();return d.interior(x,y) && d.heat(d.index(x,y),q);
    }
    bool relocate(std::int64_t ax,std::int64_t ay,std::int64_t bx,std::int64_t by) {
        auto& d=state();
        if(!d.interior(ax,ay)||!d.interior(bx,by) ||
           world_.stored_material(ax,ay)==Material::Empty ||
           world_.stored_material(ax,ay)==Material::Wall ||
           world_.stored_material(bx,by)!=Material::Empty)return false;
        try {
            bool ok=world_.relocate_stored_cell(ax,ay,bx,by);d.verify(world_);return ok;
        }catch(...){world_.quarantine_external_coupling();throw;}
    }
    Material material(std::int64_t x,std::int64_t y) const {
        (void)state().index(x,y);return world_.stored_material(x,y);
    }
    I energy(std::int64_t x,std::int64_t y) const {
        const auto& d=state();return d.records[d.index(x,y)].energy;
    }
    I temperature_quanta(std::int64_t x,std::int64_t y) const {
        const auto& d=state();return d.temperature_quanta(d.index(x,y));
    }
    I initial() const{return state().initial;}
    I total() const{return state().total();}
    I sources() const{return state().sources;}
    I sinks() const{return state().sinks;}
    std::uint64_t steps() const{return state().steps;}
    std::uint64_t moves() const{return state().moves;}
    std::size_t nonzero_faces() const{return state().nonzero_faces;}
    std::size_t payload_bytes() const {
        const auto& d=state();return d.records.capacity()*sizeof(ExperimentalThermalDomain::Record)+d.delta.capacity()*sizeof(I);
    }
    std::uint64_t native_hash() const{(void)state();return world_.state_hash();}
    std::uint64_t completed_tick() const{(void)state();return world_.completed_tick_index();}
    std::int16_t legacy_temperature(std::int64_t x,std::int64_t y) const {
        (void)state().index(x,y);return world_.stored_temperature(x,y);
    }
};
} // namespace cybersand
