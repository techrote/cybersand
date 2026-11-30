#include "cybersand/world.hpp"
#include "cybersand/sha256.hpp"
#include <algorithm>
#include <iostream>
#include <stdexcept>
#include <vector>
namespace cybersand {
// Mechanism-only dense codec probe; the separate arrival fixture uses real ticks.
class PrecisionProbe {
public:
    static void stamp_dense(World& world) {
        world.tick_index_=1; world.completed_tick_index_=1; world.tick_in_progress_=true;
        for (int y=0;y<128;++y) for (int x=0;x<128;x+=2)
            world.move_cell(x,y,x+1,y,true,nullptr);
        world.tick_in_progress_=false; world.tick_index_=2; world.completed_tick_index_=2;
    }
};
}
namespace {
using namespace cybersand;
void require(bool value,const char* why) { if (!value) throw std::runtime_error(why); }
template<class F> void refuses(F&& fn,const char* why) {
    bool rejected=false; try { fn(); } catch (const std::exception&) { rejected=true; }
    require(rejected,why);
}
WorldConfig config(bool spill,unsigned workers) {
    WorldConfig c;
    c.maximum_chunk_count=128; c.active_chunk_capacity=128;
    c.worker_threads=workers; c.parallel_job_threshold=2;
    c.wave_flow.enabled=true; c.wave_flow.substeps=2;
    c.wave_flow.flux_smoothing=16; c.wave_flow.deep_gain=48;
    c.wave_flow.floor_gain=512; c.wave_flow.body_push=384; c.wave_flow.body_push_by_mass=1;
    c.wave_flow.spill.enabled=spill; c.wave_flow.spill.sheet_rate=spill?32:0;
    c.wave_flow.spill.full_face=spill?1:0; c.wave_flow.spill.coyote_ticks=spill?4:0;
    c.ballistic_water.enabled=spill;
    return c;
}
void fixture(World& world,bool masked) {
    world.reserve_region({0,0,256,256}); world.set_simulation_region(RectI64{0,0,256,256});
    world.configure_transient_obstacles({0,0,256,256});
    if (masked) for (int x=96;x<112;++x) for (int y=116;y<124;++y)
        require(world.set_transient_obstacle(x,y,1),"fixture mask refused");
    for (int x=0;x<256;++x) for (int y=224;y<256;++y) world.set(x,y,Material::ReinforcedConcrete);
    for (int y=0;y<224;++y) for (const int x : {0,1,254,255}) world.set(x,y,Material::ReinforcedConcrete);
    for (int x=2;x<254;++x) for (int y=120;y<224;++y) world.set(x,y,Material::Water);
    for (int x=130;x<165;++x) for (int y=88;y<120;++y) world.set(x,y,Material::Water);
    require(world.set_cell_state(90,180,Material::Water,1000,0),"overfill refused");
    world.set_temperature(100,200,221);
    for (int x=124;x<132;++x) for (int y=188;y<224;++y) world.set(x,y,Material::ReinforcedConcrete);
}
void forcing(World& world,int tick) {
    const auto result=world.impart_wave_flow({192,104,8,80},
        wave_driver_triangle(static_cast<std::uint64_t>(tick),96,6*4096));
    require(result.outcome==WaveFlowImpulseOutcome::Applied,"forcing refused");
    if (tick==197) world.set(127,190,Material::Water);
    (void)world.tick();
}
void continuation(bool spill,bool masked) {
    auto execution=config(spill,4);
    World source(execution); fixture(source,masked);
    for (int tick=0;tick<180;++tick) forcing(source,tick);
    const auto before=source.physical_state_hash();
    const auto quantity=source.quantity_ledger();
    const auto bytes=source.save_physical_state();
    require(source.physical_state_format_version()==6U,"Wave format is not CYPS6");
    require(source.physical_state_hash()==before && source.quantity_ledger()==quantity,"capture mutated authority");
    execution.worker_threads=1;
    auto restored=World::restore_physical_state(execution,bytes);
    require(restored->physical_state_hash()==before && restored->quantity_ledger()==quantity,"checkpoint differs");
    require(restored->config().wave_flow==source.config().wave_flow,"tuning did not survive");
    require(restored->save_physical_state()==bytes,"canonical reserialization differs");
    for (int tick=180;tick<308;++tick) {
        forcing(source,tick); forcing(*restored,tick);
        require(source.physical_state_hash()==restored->physical_state_hash(),"resumed evolution diverged");
        require(source.quantity_ledger()==restored->quantity_ledger(),"resumed Water ledger diverged");
    }
    auto bad=bytes; bad[bad.size()/2]^=1U;
    refuses([&]{(void)World::restore_physical_state(execution,bad);},"corrupt checkpoint admitted");
    bad=bytes; bad.pop_back();
    refuses([&]{(void)World::restore_physical_state(execution,bad);},"truncation admitted");
    auto wrong=execution; wrong.wave_flow.enabled=false;
    refuses([&]{(void)World::restore_physical_state(wrong,bytes);},"saved law silently changed selection");
    bad=bytes; bad[4]=99U;
    const auto digest=Sha256::of(std::span<const std::uint8_t>(bad).first(bad.size()-32U));
    std::copy(digest.begin(),digest.end(),bad.end()-32);
    refuses([&]{(void)World::restore_physical_state(execution,bad);},"unknown format admitted");
    std::cout<<"WAVE_CHECKPOINT continuation spill="<<spill<<" masked="<<masked
        <<" captured_tick=180 resumed_ticks=128 bytes="<<bytes.size()
        <<" exact_hash=true exact_water=true worker_transition=4_to_1\n";
}
void dense_arrival_codec() {
    const auto execution=config(false,1);
    World source(execution);
    source.reserve_region({0,0,128,128});
    for (int y=0;y<128;++y) for (int x=0;x<128;++x)
        source.set(x,y,(x%2)==0?Material::Sand:Material::Salt);
    source.enable_granular_arrival_witness(true);
    source.enable_transient_granular_wrenches(true);
    PrecisionProbe::stamp_dense(source);
    const auto bytes=source.save_physical_state();
    auto restored=World::restore_physical_state(execution,bytes);
    require(restored->save_physical_state()==bytes,"dense arrival codec changed exact provenance");
    require(restored->physical_state_hash()==source.physical_state_hash(),"dense arrival codec changed cells");
    std::cout<<"WAVE_CHECKPOINT dense_arrival_codec cells=16384 exact_encoding=true\n";
}
void arrival_continuation() {
    auto execution=config(false,4);
    World source(execution);
    source.configure_transient_obstacles({0,0,32,32});
    source.set(10,9,Material::Sand);
    source.enable_granular_arrival_witness(true);
    source.enable_transient_granular_wrenches(true);
    (void)source.tick();
    require(source.stored_material(10,10)==Material::Sand,"scheduled arrival fixture did not fall");
    for (int x=9;x<=11;++x)
        require(source.set_transient_obstacle(x,11,1),"arrival contact mask refused");
    const auto bytes=source.save_physical_state();
    execution.worker_threads=1;
    auto restored=World::restore_physical_state(execution,bytes);
    require(restored->granular_arrival_storage_bytes()==source.granular_arrival_storage_bytes() &&
        restored->granular_arrival_storage_bytes()>0,"arrival sidecars were not restored");
    require(restored->save_physical_state()==bytes,"arrival checkpoint encoding changed");
    (void)source.tick(); (void)restored->tick();
    require(source.transient_arrival_count(1)==1 && restored->transient_arrival_count(1)==1,
        "first resumed granular contact lost its once-only preceding-tick witness");
    require(source.transient_arrival_impulse_y(1)==restored->transient_arrival_impulse_y(1) &&
        source.transient_arrival_moment2(1)==restored->transient_arrival_moment2(1),
        "resumed granular force or moment differs");
    require(source.physical_state_hash()==restored->physical_state_hash(),"arrival continuation changed cells");
    refuses([&]{restored->enable_granular_arrival_witness(false);},"live witness reconfiguration admitted");
    std::cout<<"WAVE_CHECKPOINT arrival first_resumed_contact=1 exact_force=true exact_moment=true\n";
}
}
int main() try {
    dense_arrival_codec();
    arrival_continuation();
    continuation(false,false); continuation(true,false);
    continuation(false,true); continuation(true,true);
    std::cout<<"WAVE_CHECKPOINT PASS\n";
    return 0;
} catch(const std::exception& error) {
    std::cerr<<"WAVE_CHECKPOINT FAIL: "<<error.what()<<'\n'; return 1;
}
