#include "cybersand/marine_water.hpp"

#include <cmath>
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <memory>
#include <stdexcept>
#include <string_view>

namespace {
using namespace cybersand;
unsigned checks=0;
void require(bool result,const char* why) { ++checks; if (!result) throw std::runtime_error(why); }
WorldConfig config(int family,unsigned workers=1,int variant=0) {
    WorldConfig c;
    auto words=LiquidSolverPolicy::default_request();
    if (family>1) words[21]=family;
    if (family==3) words[22]=variant;
    if (family==4) {
        words[words.size()-2]=1;
        words.insert(words.end()-1,{4,2,1,1});
        c.maximum_rule_radius=3;
    }
    const auto decoded=LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
    require(decoded.accepted(),"solver policy refused");
    c.liquid_solver_policy=*decoded.policy;
    c.wave_flow.enabled=family==0;
    c.worker_threads=workers;c.parallel_job_threshold=1;
    return c;
}
void box(World& w) {
    w.reserve_region({0,0,64,64});w.set_simulation_region(RectI64{0,0,64,64});
    w.configure_transient_obstacles({0,0,64,64});
    for (int i=0;i<64;++i) for (const int j:{0,63}) {w.set(i,j,Material::Wall);w.set(j,i,Material::Wall);}
}
void pressure_profile_readback() {
    auto historical=config(3,1,2);
    historical.pressure_bulk_transport=true;
    World reference(historical);
    require(marine_water::maritime_pressure_bulk_profile(reference.config()),"historical B2 profile lost its configuration domain");
    require(std::string_view(marine_water::name(reference))=="pressure_bulk_b2_maritime_v1","historical B2 readback changed");
    for (int option=0;option<6;++option) {
        auto changed=historical;
        if (option==0) changed.pressure_bulk_inertia=true;
        if (option==1) {changed.pressure_bulk_ballistic_pour=1;changed.ballistic_water.enabled=true;}
        if (option==2) changed.pressure_gas_cadence=2;
        if (option==3) changed.pressure_gas_atmosphere_recheck=2;
        if (option==4) changed.pressure_gas_atmosphere_cells=256;
        if (option==5) changed.pressure_gas_compartment_capacity=PressureFlowParameters::kAdmittedCompartmentCapacity;
        World actual(changed);
        const auto before=actual.physical_state_hash();
        require(!marine_water::maritime_pressure_bulk_profile(actual.config()),"later cumulative B2 option inherited historical profile identity");
        require(std::string_view(marine_water::name(actual))=="pressure_bulk_transport","later cumulative B2 option misreported as maritime v1");
        require(actual.physical_state_hash()==before,"profile readback changed native state");
    }
    World ordinary(config(1));
    require(std::string_view(marine_water::name(ordinary))=="freemass_v1","ordinary Water readback changed");
}
void observation_and_refusal(int family) {
    const auto c=config(family);
    World w(c);box(w);
    const auto q=c.water_experiment_policy.maximum();
    w.set(20,30,Material::Water);
    const auto o=marine_water::observe(w,20,30,1./60.);
    require(o.known && o.wet==1. && o.quantity==q,"full Water observation");
    require(marine_water::observe(w,15,15,1./60.).known,"air must be known dry");
    require(!marine_water::observe(w,0,15,1./60.).known,"solid must be unknown");
    require(!marine_water::observe(w,-1,15,1./60.).known,"excluded must be unknown");
    require(w.set_transient_obstacle(20,30,7),"mask install");
    const auto masked=w.physical_state_hash();
    require(!marine_water::observe(w,20,30,1./60.).known,"masked Water obscures gauge");
    require(w.withdraw_water_quantity(20,30,q)==0 && w.deposit_water_quantity(20,30,q)==0,"masked exchange refused");
    require(w.physical_state_hash()==masked,"masked refusal mutated World");
    w.clear_transient_obstacles();
    require(w.transient_obstacle_at(20,30)==0,"mask retire");
    const auto before=w.physical_state_hash();
    require(w.deposit_water_quantity(0,20,q)==0 && w.withdraw_water_quantity(0,20,q)==0,"foreign material exchange refused");
    require(w.deposit_water_quantity(1000,1000,q)==0 && w.withdraw_water_quantity(-1,20,q)==0,"out-of-domain exchange refused");
    require(w.withdraw_water_quantity(20,30,0)==0 && w.deposit_water_quantity(15,15,0)==0,"zero exchange refused");
    require(w.physical_state_hash()==before,"refusal mutated physical state");
    for (const double dt:{0.,-1.,std::numeric_limits<double>::quiet_NaN()}) {
        const auto bad=marine_water::observe(w,20,30,dt);
        require(bad.wet==1. && bad.vx==0 && bad.vy==0 && !bad.flow_observed,"invalid dt leaked a velocity");
    }
    const auto amount=w.withdraw_water_quantity(20,30,17);
    require(amount==(family==4?0U:17U),"whole-cell withdrawal admission");
    const auto all=w.withdraw_water_quantity(20,30,q);
    require(all+amount==q && w.stored_material(20,30)==Material::Empty,"complete withdrawal closes");
    require(w.deposit_water_quantity(20,30,q)==q,"full deposit");
    require(w.water_quantity({0,0,64,64})==q,"round-trip quantity");
    (void)w.save_physical_state(); // full native census/ledger validator
}
void pressure_velocity_and_overfill(int variant) {
    auto c=config(3,1,variant);World w(c);box(w);
    require(w.deposit_water_quantity(20,30,100,1024)==100,"PF flow source");
    const auto observed=marine_water::observe(w,20,30,1./60.);
    require(std::abs(observed.vx-60.)<1e-10 && observed.flow_observed,"PF carrier units");
    require(w.deposit_water_quantity(20,30,100,-1024)==100,"PF opposed deposit");
    require(w.pressure_cell(20,30).flow==0,"PF quantity-weighted incoming flow");
    require(w.withdraw_water_quantity(20,30,50)==50 && w.pressure_cell(20,30).flow==0,"PF remainder flow preserved");
    (void)w.save_physical_state();

    c.chunk_size=8;c.activity_block_size=8;c.scheduling_core_size=8;
    World compressed(c);compressed.reserve_region({0,0,8,408});
    compressed.set_simulation_region(RectI64{0,400,8,8});
    for (int y=1;y<=400;++y) compressed.set(3,y,Material::Water);
    compressed.set(2,400,Material::Wall);compressed.set(5,400,Material::Wall);
    for (int x=2;x<=5;++x) compressed.set(x,401,Material::Wall);
    require(compressed.set_cell_state(4,400,Material::Water,255,12),"compressed receiver");
    int px=0;
    for (int tick=0;tick<4 && !px;++tick) {
        (void)compressed.tick();
        for (int x=3;x<=4;++x) if (compressed.pressure_cell(x,400).overfill) {px=x;break;}
    }
    const auto old=compressed.pressure_cell(px,400);
    require(old.overfill>0,"actual PF overfill was not exercised");
    const auto before=compressed.water_quantity({0,0,8,408});
    const auto removed=compressed.withdraw_water_quantity(px,400,1);
    require(removed==1 && compressed.pressure_cell(px,400).overfill==old.overfill-1,"PF excess withdrawn without deleting remainder");
    require(compressed.pressure_cell(px,400).flow==old.flow,"PF withdrawal must not erase velocity");
    require(compressed.water_quantity({0,0,8,408})+removed==before,"PF overfill custody closes");
    require(compressed.deposit_water_quantity(px,400,100)==0,"PF pump cannot silently overpack saturated outlet");
    const auto rest=compressed.withdraw_water_quantity(px,400,std::numeric_limits<std::uint32_t>::max());
    require(rest+removed==255U+old.overfill,"PF complete withdrawal exact quantity");
    require(compressed.stored_material(px,400)==Material::Empty && compressed.pressure_cell(px,400).flow==0,"retired PF carrier");
    (void)compressed.save_physical_state();
}
void evolving_exchange(int family,int variant=0) {
    auto c=config(family,1,variant);World a(c);box(a);
    for (int y=40;y<63;++y) for (int x=1;x<63;++x) a.set(x,y,Material::Water);
    const auto expected=a.water_quantity({0,0,64,64});std::uint64_t internal=0;
    auto other=c;other.worker_threads=4;
    auto b=World::restore_physical_state(other,a.save_physical_state());
    std::uint64_t internal_b=0;
    const auto evolve=[&](World& w,std::uint64_t& tank,int tick) {
        const std::uint32_t budget=family==4?255U:53U;
        tank+=w.withdraw_water_quantity(5+tick%20,48+tick%10,budget);
        if (tick%3==0) tank-=w.deposit_water_quantity(35+tick%20,15+tick%8,
            static_cast<std::uint32_t>(std::min<std::uint64_t>(tank,budget)),128);
        (void)w.tick();
        require(w.water_quantity({0,0,64,64})+tank==expected,"evolving external+internal custody drift");
    };
    for (int tick=0;tick<160;++tick) {
        evolve(a,internal,tick);evolve(*b,internal_b,tick);
        require(internal==internal_b && a.physical_state_hash()==b->physical_state_hash(),"worker-dependent marine exchange");
        if (tick==80) b=World::restore_physical_state(other,b->save_physical_state());
    }
    (void)a.save_physical_state();(void)b->save_physical_state();
}
void large_pressure_repair_equivalence() {
    auto normal=config(3,1,2),large=normal;
    require(normal.pressure_optimization.head_repair_cell_budget==(4U<<20U),"global PF repair budget changed");
    large.pressure_optimization.head_repair_cell_budget=std::uint64_t{1}<<28U;
    large.worker_threads=4;
    const RectI64 extent{0,0,1280,2048};
    World a(normal),b(large);
    for (auto* w:{&a,&b}) {
        w->reserve_region(extent);w->set_simulation_region(extent);
        for (int x=0;x<1280;++x) w->set(x,2047,Material::Wall);
        for (int y=1980;y<2047;++y) {
            w->set(0,y,Material::Wall);w->set(1279,y,Material::Wall);
            for (int x=1;x<1279;++x) w->set(x,y,Material::Water);
        }
    }
    require(a.physical_state_hash()==b.physical_state_hash(),"repair budget changed physical initialization");
    require(a.pressure_optimization_identity()!=b.pressure_optimization_identity(),"repair budget missing from execution identity");
    const auto quantity=a.water_quantity(extent);
    std::uint64_t warm=0;
    for (int tick=0;tick<24;++tick) {
        if (tick==8 || tick==16) for (auto* w:{&a,&b}) {
            const auto moved=w->withdraw_water_quantity(30+tick,2000,127);
            require(w->deposit_water_quantity(80+tick,1975,moved)==moved,"sparse edit custody");
        }
        (void)a.tick();(void)b.tick();
        require(!a.has_failed() && !b.has_failed(),"large repair quarantined");
        require(a.water_quantity(extent)==quantity && b.water_quantity(extent)==quantity,"large repair quantity drift");
        require(a.physical_state_hash()==b.physical_state_hash(),"large repair or worker count altered physical state");
        const auto read=b.pressure_optimization_snapshot();
        warm+=read.status==PressureOptimizationStatus::Ready;
    }
    require(warm>0,"explicit large repair never admitted a complete cache");
}
void water_contact_partition() {
    for (const int family:{0,1,3}) for (const bool scaled:{false,true}) {
        if (scaled && family!=0) continue;
        std::array<std::int64_t,8> expected{};
        std::uint64_t expected_hash=0;
        for (const unsigned workers:{1U,4U}) {
            auto c=config(family,workers,2);
            if (scaled) {c.wave_flow.body_push=128;c.wave_flow.body_push_by_mass=1;}
            World w(c);box(w);
            for (int shaft=0;shaft<4;++shaft) {
                const int x=8+shaft*12;
                for (int y=29;y<=36;++y) {w.set(x-1,y,Material::Wall);w.set(x+1,y,Material::Wall);}
                w.set(x,31,Material::Wall);
                require(w.set_cell_state(x,32,shaft%2==0?Material::Water:Material::Sand,
                    shaft%2==0?127:0,0),"partition carrier install");
                require(w.set_transient_obstacle(x,33,static_cast<std::uint16_t>(shaft<2?shaft+1:3)),"partition mask install");
            }
            for (int tick=0;tick<8;++tick) (void)w.tick();
            require(w.transient_contact_impulse_y(1)>0 && w.transient_contact_count(1)>0,"Water contact path was not exercised");
            require(w.transient_water_contact_impulse_y(1)==w.transient_contact_impulse_y(1)
                && w.transient_water_contact_impulse_x(1)==w.transient_contact_impulse_x(1),"Water-only total partition differs");
            require(w.transient_contact_impulse_y(2)>0 && w.transient_water_contact_impulse_y(2)==0
                && w.transient_water_contact_impulse_x(2)==0,"non-Water contact entered Water partition");
            require(w.transient_contact_impulse_y(3)>w.transient_water_contact_impulse_y(3)
                && w.transient_water_contact_impulse_y(3)>0,"mixed-material partition lost either contribution");
            if (scaled) {
                const auto density=std::clamp<std::int64_t>(MaterialRules::descriptor(Material::Water).density,50,1600);
                const auto push=density*128*127/(256*255);
                require(w.transient_water_contact_impulse_y(1)==static_cast<std::int64_t>(w.transient_contact_count(1))*push,
                    "scaled mass-weighted Wave push is not exactly partitioned");
            }
            const std::array<std::int64_t,8> observed{w.transient_contact_impulse_x(1),w.transient_contact_impulse_y(1),
                w.transient_water_contact_impulse_x(1),w.transient_water_contact_impulse_y(1),
                w.transient_contact_impulse_y(2),w.transient_water_contact_impulse_y(2),
                w.transient_contact_impulse_y(3),w.transient_water_contact_impulse_y(3)};
            if (workers==1) {expected=observed;expected_hash=w.physical_state_hash();}
            else require(expected==observed && expected_hash==w.physical_state_hash(),"contact partition altered worker parity");
            w.clear_transient_contact_observations();
            for (std::uint16_t id=0;id<=World::kMaximumTransientBodies+1;++id)
                require(w.transient_water_contact_impulse_x(id)==0 && w.transient_water_contact_impulse_y(id)==0
                    && w.transient_contact_impulse_y(id)==0,"observation reset left Water or total impulse");
            (void)w.tick();w.clear_transient_obstacles();
            require(w.transient_water_contact_impulse_y(1)==0 && w.transient_contact_count(1)==0,"mask retirement left contact ownership");
        }
    }
}
void pressure_mask_checkpoint() {
    for (const bool bulk : {false,true}) for (const unsigned workers : {1U,4U}) {
        auto c=config(3,workers,2);
        c.ballistic_water.enabled=true;
        c.pressure_bulk_transport=bulk;
        World source(c);box(source);
        source.enable_transient_granular_wrenches(true);
        for (int y=32;y<63;++y) for (int x=1;x<63;++x) source.set(x,y,Material::Water);
        require(source.set_transient_obstacle(20,34,1) && source.set_transient_obstacle(21,34,7),"checkpoint source masks");
        for (int step=0;step<8;++step) (void)source.tick();
        const auto masks=source.capture_transient_obstacles_checkpoint();
        const auto bytes=source.save_physical_state();
        const auto hash=source.physical_state_hash();
        auto restored=World::restore_physical_state(c,bytes);
        require(restored->transient_obstacle_at(20,34)==0,"raw PF stream falsely claimed host masks");
        restored->restore_transient_obstacles_checkpoint(masks);
        require(restored->physical_state_hash()==hash && restored->save_physical_state()==bytes,
            "PF host-mask adoption changed exact native bytes or physical hash");
        const auto again=restored->capture_transient_obstacles_checkpoint();
        require(again.occupied==masks.occupied && again.granular_wrenches &&
            again.region.x==masks.region.x && again.region.y==masks.region.y &&
            again.region.width==masks.region.width && again.region.height==masks.region.height,
            "PF mask custody did not round trip exactly");
        for (int step=0;step<32;++step) {
            (void)source.tick();(void)restored->tick();
            require(source.physical_state_hash()==restored->physical_state_hash(),"PF mask checkpoint lost actual future evolution");
        }
        for (int invalid=0;invalid<7;++invalid) {
            auto bad=masks;
            if (invalid==0) bad.occupied[0].second=0;
            if (invalid==1) bad.occupied[0].second=World::kMaximumTransientBodies+1;
            if (invalid==2) bad.occupied[0].first=4096;
            if (invalid==3) bad.occupied.push_back(bad.occupied.back());
            if (invalid==4) std::swap(bad.occupied[0],bad.occupied[1]);
            if (invalid==5) bad.region.width=8193;
            if (invalid==6) bad.region.x=std::numeric_limits<std::int64_t>::max();
            auto target=World::restore_physical_state(c,bytes);
            const auto retained=target->physical_state_hash();
            bool refused=false;
            try {target->restore_transient_obstacles_checkpoint(bad);} catch (const std::invalid_argument&) {refused=true;}
            require(refused && retained==target->physical_state_hash() && target->transient_obstacle_at(20,34)==0,
                "invalid pressure mask changed private destination");
        }
        bool refused=false;
        const auto retained=restored->physical_state_hash();
        try {restored->restore_transient_obstacles_checkpoint(masks);} catch (const std::invalid_argument&) {refused=true;}
        require(refused && retained==restored->physical_state_hash(),"already installed mask owner was replaced");
    }
    World wave(config(0));
    World::TransientObstacleCheckpoint masks;masks.region={0,0,64,64};
    bool refused=false;
    try {wave.restore_transient_obstacles_checkpoint(masks);} catch (const std::invalid_argument&) {refused=true;}
    require(refused,"pressure adjunct modified the Wave persistence boundary");
}
}
int main() {
    try {
        pressure_profile_readback();
        for (const int family:{0,1,3,4}) {observation_and_refusal(family);evolving_exchange(family);}
        for (int variant=0;variant<3;++variant) pressure_velocity_and_overfill(variant);
        evolving_exchange(3,1);evolving_exchange(3,2);
        large_pressure_repair_equivalence();
        water_contact_partition();
        pressure_mask_checkpoint();
        std::cout<<"MARINE_WATER: "<<checks<<" checks, 0 failures\n";return 0;
    } catch (const std::exception& error) {std::cerr<<"MARINE_WATER FAILED after "<<checks<<": "<<error.what()<<'\n';return 1;}
}
