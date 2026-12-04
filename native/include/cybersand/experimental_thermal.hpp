#pragma once
// Opt-in serial research domain; no production thermal or persistence law.
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>
#include <memory>
#include <span>
#include <stdexcept>
#include <vector>
#include <utility>

namespace cybersand {
struct ThermalSeed {
    Material material = Material::Empty;
    int temperature = 0; // experimental units, reference zero, not SI
    std::uint16_t water_quantity = 0; // explicit 1..255 for FreeMass Water
};

struct ThermalSchedule { int tile_size=16; bool force_dense=false; };

struct ExperimentalThermalDomain {
    using I = std::int64_t;
    static constexpr I scale = I{1} << 24;
    static constexpr I max_energy = I{255} * 256 * scale;
    static constexpr I budget = I{1} << 55;
    struct Record {
        I energy=0; Material witness=Material::Empty; std::uint16_t quantity=0;
    };
    struct Receipt {
        std::int64_t ax=0,ay=0,bx=0,by=0;
        std::uint16_t amount=0,donor_before=0,receiver_before=0;
        I energy=0;
    };
    struct PreparedTransfer {
        std::size_t a=0,b=0;
        Record after_a{},after_b{};
        Receipt receipt{};
    };
    const std::int64_t x0,y0;
    const int width,height;
    std::vector<Record> records;
    std::vector<I> delta;
    const int tile_size,tiles_x,tiles_y;
    const bool force_dense;
    std::vector<std::uint8_t> frontier,next_frontier;
    I initial=0,sources=0,sinks=0;
    std::uint64_t steps=0,moves=0;
    std::size_t nonzero_faces=0,faces_examined=0,active_tiles=0;
    bool dense_last=false;
    std::uint64_t partial_transfers=0,gross_quantity=0;
    std::array<Receipt,64> receipts{};
    std::size_t receipt_count=0,receipt_dropped=0;

    static int capacity(Material m,std::uint16_t quantity) {
        if(m==Material::Water) {
            if(!quantity || quantity>255)throw std::invalid_argument("FreeMass quantity outside admitted range");
            return quantity;
        }
        if(quantity!=(m==Material::Empty?0U:1U))throw std::logic_error("invalid whole-owner quantity");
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
            case Material::Water:return 4;
            default:throw std::invalid_argument("unsupported thermal material");
        }
    }
    static int capacity(const Record& r){return capacity(r.witness,r.quantity);}
    static I limit(const Record& r){return I{capacity(r)}*256*scale;}
    static std::size_t checked_size(std::int64_t x,std::int64_t y,int w,int h,std::size_t n) {
        if(x < -1000000 || x > 1000000 || y < -1000000 || y > 1000000 ||
           w<3 || w>512 || h<3 || h>512 ||
           n!=static_cast<std::size_t>(w)*static_cast<std::size_t>(h))
            throw std::invalid_argument("thermal rectangle outside bounded domain");
        return n;
    }
    static int checked_tile(int tile) {
        if(tile!=8 && tile!=16 && tile!=32 && tile!=64)
            throw std::invalid_argument("unsupported thermal tile size");
        return tile;
    }
    ExperimentalThermalDomain(std::int64_t x,std::int64_t y,int w,int h,
                              std::span<const ThermalSeed> seeds,ThermalSchedule schedule={})
      :x0(x),y0(y),width(w),height(h),
       records(checked_size(x,y,w,h,seeds.size())),delta(records.size()),
       tile_size(checked_tile(schedule.tile_size)),tiles_x((w+tile_size-1)/tile_size),
       tiles_y((h+tile_size-1)/tile_size),force_dense(schedule.force_dense),
       frontier(static_cast<std::size_t>(tiles_x*tiles_y),1),next_frontier(frontier.size()) {
        for(int j=0;j<h;++j)for(int i=0;i<w;++i) {
            auto k=local(i,j);auto s=seeds[k];
            if(s.material!=Material::Water && s.water_quantity)
                throw std::invalid_argument("Water quantity on non-Water seed");
            const auto quantity=static_cast<std::uint16_t>(
                s.material==Material::Water?s.water_quantity:s.material==Material::Empty?0:1);
            int c=capacity(s.material,quantity);
            if(s.temperature < -256 || s.temperature > 256 ||
               (!c && s.temperature!=0) ||
               ((i==0 || j==0 || i==w-1 || j==h-1) && s.material!=Material::Wall))
                throw std::invalid_argument("invalid thermal seed or unsealed boundary");
            records[k]={I{c}*s.temperature*scale,s.material,quantity};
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
    // Faces are owned by the left/top cell. A changed endpoint invalidates
    // its own tile and all neighbouring tiles (conservative one-tile halo).
    // All bitsets are preallocated; no allocation in native move/transfer.
    std::size_t tile_of(std::size_t i) const noexcept {
        const int x=static_cast<int>(i%static_cast<std::size_t>(width))/tile_size;
        const int y=static_cast<int>(i/static_cast<std::size_t>(width))/tile_size;
        return static_cast<std::size_t>(y*tiles_x+x);
    }
    void mark_near(std::vector<std::uint8_t>& bits,std::size_t i) const noexcept {
        const int x=static_cast<int>(i%static_cast<std::size_t>(width))/tile_size;
        const int y=static_cast<int>(i/static_cast<std::size_t>(width))/tile_size;
        for(int ty=std::max(0,y-1);ty<=std::min(tiles_y-1,y+1);++ty)
            for(int tx=std::max(0,x-1);tx<=std::min(tiles_x-1,x+1);++tx)
                bits[static_cast<std::size_t>(ty*tiles_x+tx)]=1;
    }
    I total() const noexcept {
        I sum=0;for(const auto& c:records)sum+=c.energy;return sum;
    }
    I temperature_quanta(std::size_t i) const {
        const auto& c=records.at(i);int cap=capacity(c);
        if(!cap)throw std::logic_error("Empty has no material temperature");
        return c.energy/cap;
    }
    void verify(const World& world) const {
        for(int j=0;j<height;++j)for(int i=0;i<width;++i) {
            const auto& c=records[local(i,j)];
            if(world.stored_material(x0+i,y0+j)!=c.witness ||
               (c.witness==Material::Water && world.stored_state_a(x0+i,y0+j)!=c.quantity) ||
               c.energy < -limit(c) || c.energy > limit(c))
                throw std::logic_error("thermal custody mismatch");
        }
        if(total()!=initial+sources-sinks)throw std::logic_error("thermal ledger mismatch");
    }
    // The native tuple remains material authority. The record's material ID is
    // a custody witness, not a second mutable material grid.
    void check_move(std::int64_t ax,std::int64_t ay,std::int64_t bx,std::int64_t by,
                    Material a,Material b,std::uint16_t native_a,std::uint16_t native_b,bool swap) const {
        if(!interior(ax,ay) || !interior(bx,by) || (ax==bx && ay==by) ||
           a==Material::Empty || a==Material::Wall || b==Material::Wall ||
           (!swap && b!=Material::Empty) ||
           records[index(ax,ay)].witness!=a || records[index(bx,by)].witness!=b ||
           (a==Material::Water && records[index(ax,ay)].quantity!=native_a) ||
           (b==Material::Water && records[index(bx,by)].quantity!=native_b) ||
           moves==std::numeric_limits<std::uint64_t>::max())
            throw std::logic_error("unsupported or stale native thermal move");
    }
    void commit_move(std::int64_t ax,std::int64_t ay,std::int64_t bx,std::int64_t by) noexcept {
        const auto ai=local(static_cast<int>(ax-x0),static_cast<int>(ay-y0));
        const auto bi=local(static_cast<int>(bx-x0),static_cast<int>(by-y0));
        std::swap(records[ai],records[bi]);
        mark_near(frontier,ai);mark_near(frontier,bi);
        ++moves;
    }
    void begin_stage() noexcept {receipt_count=0;receipt_dropped=0;}
    // FreeMass is serial in-place: each accepted operation spends the current
    // donor inventory. Later operations may re-export received material,
    // matching actual serial semantics, not simultaneous Wave semantics.
    PreparedTransfer prepare_transfer(std::int64_t ax,std::int64_t ay,
        std::int64_t bx,std::int64_t by,std::uint16_t source_mass,
        std::uint16_t destination_mass,std::uint16_t amount) const {
        if(!interior(ax,ay)||!interior(bx,by)||(ax==bx&&ay==by) ||
           !amount || amount>source_mass || source_mass>255 || destination_mass>255 ||
           amount>255-destination_mass ||
           partial_transfers==std::numeric_limits<std::uint64_t>::max() ||
           gross_quantity>std::numeric_limits<std::uint64_t>::max()-amount)
            throw std::logic_error("thermal FreeMass transfer outside admitted domain");
        const auto ai=index(ax,ay),bi=index(bx,by);
        const auto a=records[ai],b=records[bi];
        if(a.witness!=Material::Water || a.quantity!=source_mass ||
           b.witness!=(destination_mass?Material::Water:Material::Empty) ||
           b.quantity!=destination_mass)
            throw std::logic_error("stale thermal FreeMass donor/receiver");
        // Signed truncation toward zero. Full drain transfers every quantum.
        const I e=(a.energy/source_mass)*amount+(a.energy%source_mass)*amount/source_mass;
        const auto am=static_cast<std::uint16_t>(source_mass-amount);
        const auto bm=static_cast<std::uint16_t>(destination_mass+amount);
        const Record aa{a.energy-e,am?Material::Water:Material::Empty,am};
        const Record bb{b.energy+e,Material::Water,bm};
        if(aa.energy < -limit(aa) || aa.energy > limit(aa) ||
           bb.energy < -limit(bb) || bb.energy > limit(bb) ||
           aa.energy+bb.energy!=a.energy+b.energy)
            throw std::logic_error("thermal FreeMass energy outside admitted bound");
        return {ai,bi,aa,bb,{ax,ay,bx,by,amount,source_mass,destination_mass,e}};
    }
    void commit_transfer(const PreparedTransfer& p) noexcept {
        records[p.a]=p.after_a;records[p.b]=p.after_b;
        mark_near(frontier,p.a);mark_near(frontier,p.b);
        ++partial_transfers;gross_quantity+=p.receipt.amount;
        if(receipt_count<receipts.size())receipts[receipt_count++]=p.receipt;
        else ++receipt_dropped;
    }
    bool heat(std::size_t i,I q) {
        auto& c=records.at(i);
        if(c.witness==Material::Empty || q < -2*max_energy || q > 2*max_energy)return false;
        I next=c.energy+q;
        if(next < -limit(c) || next > limit(c))return false;
        if((q>=0 && sources>budget-q) || (q<0 && sinks>budget+q))return false;
        c.energy=next;if(q>=0)sources+=q;else sinks-=q;
        if(q)mark_near(frontier,i);
        return true;
    }
    // Harmonic interface conductance, immutable E, dt=1/32. C<=255, K<=8,
    // |E|<2^40 and numerator <2^56; all products fit signed int64.
    // Four-face stability: dt*sum(G)/C<=1; truncation toward zero.
    static I exchange(const Record& a,const Record& b) {
        int ka=conductivity(a.witness),kb=conductivity(b.witness);
        if(!ka || !kb)return 0;
        I ca=capacity(a),cb=capacity(b);
        return (a.energy*cb-b.energy*ca)*(2*ka*kb)/(32*ca*cb*(ka+kb));
    }
    void advance(const World& world) {
        verify(world);
        if(steps==std::numeric_limits<std::uint64_t>::max())
            throw std::overflow_error("thermal clock exhausted");
        active_tiles=static_cast<std::size_t>(std::count(frontier.begin(),frontier.end(),std::uint8_t{1}));
        dense_last=force_dense || active_tiles*2>=frontier.size();
        faces_examined=0;nonzero_faces=0;
        // Exact discrete rest: every formerly examined face was zero and no
        // admitted energy/material mutation invalidated it. NOT continuum
        // equilibrium; integer subquantum gradients may remain. Full custody
        // verification above is deliberately retained even at rest.
        if(!active_tiles && !force_dense){++steps;return;}
        std::fill(delta.begin(),delta.end(),I{0});
        std::fill(next_frontier.begin(),next_frontier.end(),std::uint8_t{0});
        std::size_t active=0;
        auto face=[&](std::size_t a,std::size_t b){
            ++faces_examined;
            I q=exchange(records[a],records[b]);
            if(q) {
                delta[a]-=q;delta[b]+=q;++active;
                // Retain every nonzero face and its incident halo even if
                // multiple fluxes cancel the owner's net energy change.
                next_frontier[tile_of(a)]=1;next_frontier[tile_of(b)]=1;
            }
        };
        auto cell_faces=[&](int i,int j) {
            auto a=local(i,j);
            if(i+1<width)face(a,local(i+1,j));
            if(j+1<height)face(a,local(i,j+1));
        };
        if(dense_last) {
            for(int j=0;j<height;++j)for(int i=0;i<width;++i)cell_faces(i,j);
        } else {
            for(int ty=0;ty<tiles_y;++ty)for(int tx=0;tx<tiles_x;++tx) {
                if(!frontier[static_cast<std::size_t>(ty*tiles_x+tx)])continue;
                for(int j=ty*tile_size;j<std::min(height,(ty+1)*tile_size);++j)
                    for(int i=tx*tile_size;i<std::min(width,(tx+1)*tile_size);++i)cell_faces(i,j);
            }
        }
        I sum=0;
        for(std::size_t i=0;i<records.size();++i) {
            I next=records[i].energy+delta[i];
            if(next < -limit(records[i]) || next > limit(records[i]))
                throw std::logic_error("thermal step outside bound");
            sum+=next;
        }
        if(sum!=initial+sources-sinks)throw std::logic_error("nonconservative thermal step");
        for(std::size_t i=0;i<records.size();++i)records[i].energy+=delta[i];
        // Dilate changed/nonzero-face endpoint tiles once per tile, not once
        // per face: conservative and cheap at high activity.
        std::fill(frontier.begin(),frontier.end(),std::uint8_t{0});
        for(int ty=0;ty<tiles_y;++ty)for(int tx=0;tx<tiles_x;++tx)
            if(next_frontier[static_cast<std::size_t>(ty*tiles_x+tx)])
                mark_near(frontier,local(tx*tile_size,ty*tile_size));
        nonzero_faces=active;++steps;
    }
};

// Exclusive actual-World owner: no mutable escape, arbitrary paint, legacy save export,
// phase/reaction, non-FreeMass liquid, parcel or mechanical admission. Fresh authored
// chambers only. Native legacy T remains unchanged and is not the E authority.
class ExperimentalThermalWorld {
    World world_;
    ExperimentalThermalDomain& state() {
        world_.require_healthy();return *world_.experimental_thermal_;
    }
    const ExperimentalThermalDomain& state() const {
        world_.require_healthy();return *world_.experimental_thermal_;
    }
    ExperimentalThermalWorld(World&& native,std::unique_ptr<ExperimentalThermalDomain> d)
      :world_(std::move(native)){world_.experimental_thermal_=std::move(d);}
public:
    using I=ExperimentalThermalDomain::I;
    // Opaque, same-build, in-memory snapshot. Not a serialized production
    // save format. Snapshot values own no live material; restoring creates
    // an independent simulation. Frontier and diagnostic receipts are derived.
    class Capture {
        friend class ExperimentalThermalWorld;
        unsigned version_=0;
        std::int64_t x_=0,y_=0;
        int w_=0,h_=0;
        ThermalSchedule schedule_{};
        std::vector<std::uint8_t> native_;
        std::vector<ExperimentalThermalDomain::Record> records_;
        I initial_=0,sources_=0,sinks_=0;
        std::uint64_t steps_=0,moves_=0,partial_=0,gross_=0,native_hash_=0;
    public:
        Capture()=default;
        unsigned version() const noexcept{return version_;}
        std::uint64_t tick() const noexcept{return steps_;}
        std::size_t native_bytes() const noexcept{return native_.size();}
    };
    Capture capture() const {
        const auto& d=state();
        d.verify(world_);
        if(d.steps!=world_.completed_tick_index())
            throw std::logic_error("capture requires completed thermal frontier");
        Capture c;c.version_=1;c.x_=d.x0;c.y_=d.y0;c.w_=d.width;c.h_=d.height;
        c.schedule_={d.tile_size,d.force_dense};
        c.native_=world_.save_physical_state();c.native_hash_=world_.physical_state_hash();
        c.records_=d.records;c.initial_=d.initial;c.sources_=d.sources;c.sinks_=d.sinks;
        c.steps_=d.steps;c.moves_=d.moves;c.partial_=d.partial_transfers;c.gross_=d.gross_quantity;
        return c;
    }
    static std::unique_ptr<ExperimentalThermalWorld> reconstruct(const Capture& c,
                                                                 std::uint64_t expected_tick) {
        using D=ExperimentalThermalDomain;
        if(c.version_!=1 || c.steps_!=expected_tick || c.native_.empty() ||
           c.initial_<-(I{1}<<58) || c.initial_>(I{1}<<58) ||
           c.sources_<0 || c.sources_>D::budget || c.sinks_<0 || c.sinks_>D::budget)
            throw std::invalid_argument("invalid experimental capture or expected frontier");
        D::checked_size(c.x_,c.y_,c.w_,c.h_,c.records_.size());
        std::vector<ThermalSeed> seeds;seeds.reserve(c.records_.size());
        for(const auto& rec:c.records_) {
            (void)D::capacity(rec);
            seeds.push_back({rec.witness,0,rec.witness==Material::Water?rec.quantity:std::uint16_t{0}});
        }
        auto d=std::make_unique<D>(c.x_,c.y_,c.w_,c.h_,seeds,c.schedule_);
        d->records=c.records_;d->initial=c.initial_;d->sources=c.sources_;d->sinks=c.sinks_;
        d->steps=c.steps_;d->moves=c.moves_;d->partial_transfers=c.partial_;d->gross_quantity=c.gross_;
        auto native=World::restore_physical_state(native_config(),c.native_);
        if(!native || native->completed_tick_index()!=expected_tick ||
           native->physical_state_hash()!=c.native_hash_)
            throw std::invalid_argument("native capture frontier or state mismatch");
        d->verify(*native);
        // All tiles start awake; the frontier is recomputed from authority,
        // not copied from the snapshot. No mutation of a live World.
        return std::unique_ptr<ExperimentalThermalWorld>(
            new ExperimentalThermalWorld(std::move(*native),std::move(d)));
    }
    std::uint64_t native_physical_hash() const{(void)state();return world_.physical_state_hash();}

    static constexpr I scale=ExperimentalThermalDomain::scale;
    static WorldConfig native_config() {
        WorldConfig c;c.chunk_size=32;c.scheduling_core_size=32;c.activity_block_size=16;
        c.backend=SimulationBackend::SerialInPlace;c.worker_threads=1;c.maximum_chunk_count=1024;
        return c;
    }
    ExperimentalThermalWorld(std::int64_t x,std::int64_t y,int w,int h,
                             std::span<const ThermalSeed> seeds,ThermalSchedule schedule={}):world_(native_config()) {
        const auto water=world_.liquid_solver_policy().assignment(static_cast<std::uint16_t>(Material::Water));
        if(!water || water->family!=LiquidSolverFamily::FreeMassV1 ||
           world_.wave_ || world_.pressure_ || world_.whole_cell_water_enabled() ||
           world_.ballistic_water_enabled() || world_.config().water_experiment_policy.maximum()!=255)
            throw std::logic_error("thermal experiment requires serial 8-bit FreeMass");
        auto d=std::make_unique<ExperimentalThermalDomain>(x,y,w,h,seeds,schedule);
        world_.reserve_region({x-32,y-32,w+64,h+64});
        world_.set_simulation_region(RectI64{x,y,w,h});
        for(int j=0;j<h;++j)for(int i=0;i<w;++i) {
            const auto s=seeds[d->local(i,j)];
            if(s.material==Material::Water) {
                if(!world_.set_cell_state(x+i,y+j,s.material,s.water_quantity,0))
                    throw std::logic_error("native authored Water refused");
            } else if(s.material!=Material::Empty)world_.set(x+i,y+j,s.material);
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
    std::uint16_t quantity(std::int64_t x,std::int64_t y) const {
        const auto& d=state();const auto& c=d.records[d.index(x,y)];
        return c.witness==Material::Water?world_.stored_state_a(x,y):c.quantity;
    }
    std::uint64_t partial_transfers() const{return state().partial_transfers;}
    std::uint64_t gross_quantity() const{return state().gross_quantity;}
    std::span<const ExperimentalThermalDomain::Receipt> last_receipts() const {
        const auto& d=state();return {d.receipts.data(),d.receipt_count};
    }
    std::size_t receipt_dropped() const{return state().receipt_dropped;}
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
    std::size_t faces_examined() const{return state().faces_examined;}
    std::size_t active_tiles() const{return state().active_tiles;}
    bool dense_last() const{return state().dense_last;}
    std::size_t payload_bytes() const {
        const auto& d=state();return d.records.capacity()*sizeof(ExperimentalThermalDomain::Record)+d.delta.capacity()*sizeof(I)
               +d.frontier.capacity()+d.next_frontier.capacity();
    }
    std::uint64_t native_hash() const{(void)state();return world_.state_hash();}
    std::uint64_t completed_tick() const{(void)state();return world_.completed_tick_index();}
    std::int16_t legacy_temperature(std::int64_t x,std::int64_t y) const {
        (void)state().index(x,y);return world_.stored_temperature(x,y);
    }
};
} // namespace cybersand
