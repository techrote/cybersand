// RR002 accepted-main native-only active Water and prescribed obstacle study.
// No GDExtension overlap ejection, live rigid body, buoyancy or renderer.
// static_retained is an experimental observation protocol, not a production fix.
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
using Clock=std::chrono::steady_clock;
static void need(bool ok,const std::string& message) { if(!ok)throw std::runtime_error(message); }
static void fill(World& world,int x,int y,int width,int height,Material material) {
    for(int yy=y;yy<y+height;++yy)for(int xx=x;xx<x+width;++xx)world.set(xx,yy,material);
}
static double milliseconds(Clock::time_point begin,Clock::time_point end) {
    return std::chrono::duration<double,std::milli>(end-begin).count();
}
static double percentile(std::vector<double> values,double q) {
    std::sort(values.begin(),values.end());
    return values[std::min(values.size()-1,static_cast<std::size_t>(q*static_cast<double>(values.size())))];
}
static bool closure(const QuantityLedgerSnapshot& ledger) {
    std::uint64_t left=ledger.baseline_water,right=ledger.water_visible+ledger.water_overfill+ledger.water_ballistic;
    for(const auto& flow:ledger.kinds){left+=flow.produced;right+=flow.consumed;}
    return left==right;
}
static std::size_t mask(World& world,const std::string& mode,int tick) {
    if(mode=="static_retained"&&tick>0){world.clear_transient_contact_observations();return 288;}
    world.clear_transient_obstacles();
    if(mode=="none")return 0;
    const bool moving=mode=="moving";
    const double cx=128+(moving?40*std::sin(.035*tick):0),cy=126+(moving?8*std::sin(.05*tick):0);
    const double angle=moving?.3*std::sin(.02*tick):0,c=std::cos(angle),s=std::sin(angle);
    std::size_t count=0;
    for(int y=105;y<148;++y)for(int x=72;x<184;++x) {
        const double dx=x+.5-cx,dy=y+.5-cy,lx=c*dx+s*dy,ly=-s*dx+c*dy;
        if(std::abs(lx)<12&&std::abs(ly)<6){need(world.set_transient_obstacle(x,y,1),"mask admission");++count;}
    }
    return count;
}
static void array(std::ostream& out,const std::vector<double>& values) {
    out<<'[';for(std::size_t i=0;i<values.size();++i){if(i)out<<',';out<<values[i];}out<<']';
}
using CellValue=std::array<int,4>;
static CellValue cell_value(const World& world,int x,int y) {
    return {static_cast<int>(world.stored_material(x,y)),world.stored_state_a(x,y),
            world.stored_state_b(x,y),world.stored_temperature(x,y)};
}
int main(int argc,char** argv) {
    try {
        need(argc==6||argc==7,"usage: probe SCENARIO MASK WORKERS WARMUP MEASURED [RESEARCH_PHASE_RESET]");
        const std::string scenario=argv[1],mode=argv[2];
        const int workers=std::stoi(argv[3]),warmup=std::stoi(argv[4]),measured=std::stoi(argv[5]);
        const std::int64_t phase_reset=argc==7?std::stoll(argv[6]):-1;
#ifndef CYBERSAND_RR002_WAVE_PHASE
        need(phase_reset==-1,"phase reset requires explicitly patched research build");
        const char* classification="accepted-main native source rebuilt as diagnostic standalone; prescribed mask; no Rapier";
#else
        const char* classification="explicit diagnostic native variant; research Wave round control; no production qualification";
#endif
        need(workers>=1&&workers<=12&&warmup>=0&&measured>=1&&measured<=2400,"bounded arguments");
        need(scenario=="flat"||scenario=="dry_clearance"||scenario=="dry_reactivation"||scenario=="stone"||scenario=="quench"||scenario=="reactive","known scenario");
        need(mode=="none"||mode=="static"||mode=="moving"||mode=="static_retained"||mode=="static_to_retained"||mode=="retained_to_static","known mask protocol");
        const bool continuation=scenario=="dry_reactivation";
        const int activation=warmup+measured/2;
        need((mode!="static_to_retained"&&mode!="retained_to_static")||continuation,"common-suffix modes require reactivation");
        WorldConfig cfg;
        cfg.worker_threads=static_cast<std::uint32_t>(workers);cfg.parallel_job_threshold=2;
        cfg.initial_chunk_reserve=64;cfg.maximum_chunk_count=64;cfg.active_chunk_capacity=64;cfg.active_core_capacity=64;
        cfg.wave_flow.enabled=true;cfg.wave_flow.substeps=2;cfg.wave_flow.deep_gain=32;cfg.wave_flow.floor_gain=1024;
        cfg.wave_flow.flux_smoothing=16;cfg.wave_flow.coast=32;cfg.wave_flow.damp_shift=16;cfg.wave_flow.calm_damp_shift=8;
        cfg.wave_flow.sleep_after=90;cfg.wave_flow.body_push_by_mass=1;
        cfg.wave_flow.spill.enabled=true;cfg.wave_flow.spill.launch_budget=128;cfg.ballistic_water.enabled=true;
        World world(cfg);
        world.reserve_region({0,0,256,256});world.reserve_temperature_region({0,0,256,256});
        world.configure_transient_obstacles({0,0,256,256},true);world.set_simulation_region(RectI64{0,0,256,256});
        fill(world,0,252,256,4,Material::Wall);fill(world,0,0,256,4,Material::Wall);fill(world,0,0,4,252,Material::Wall);fill(world,252,0,4,252,Material::Wall);
        const int waterline=scenario.starts_with("dry_")?160:128;
        fill(world,4,waterline,248,252-waterline,Material::Water);
        if(scenario=="stone")fill(world,112,110,32,8,Material::Stone);
        if(scenario=="quench"||scenario=="reactive")fill(world,112,110,32,8,Material::Lava);
        if(scenario=="reactive") {
            fill(world,32,216,32,4,Material::Sodium);fill(world,64,216,32,4,Material::Gunpowder);
            fill(world,96,216,16,4,Material::Rocket);fill(world,48,176,160,4,Material::Wood);fill(world,200,100,12,8,Material::Acid);
        }
        const auto initial=world.quantity_ledger();
        std::vector<CellValue> initial_cells;
        if(continuation)for(int y=0;y<256;++y)for(int x=0;x<256;++x)initial_cells.push_back(cell_value(world,x,y));
        std::uint64_t visits=0,moves=0,contacts=0,chunk_alloc=0,temp_alloc=0,revision_changes=0,mask_cells=0;
        std::int64_t contact_x=0,contact_y=0,ballistic_x=0,ballistic_y=0;
        std::uint32_t maximum_workers=0;
        std::uint64_t peak_steam=0,peak_fire=0,peak_ballistic=0;
        std::vector<double> tick_ms,mask_ms,contacts_per_tick,impulse_x_per_tick,impulse_y_per_tick,water_per_tick,steam_per_tick;
        std::vector<double> rounds_per_tick;
        std::vector<std::uint64_t> content_per_tick;
        std::uint64_t prefix_rounds=0,prefix_content=0,prefix_physical=0;
        std::int64_t actual_phase_before=-1,actual_phase_after=-1,actual_phase_final=-1;
        WaveFlowDiagnostics before{};
        std::uint64_t revision=world.hard_surface_revision();
        for(int tick=0;tick<warmup+measured;++tick) {
            // Identical actual material event after an idle prefix tests whether
            // retained-mask sleep changes future Water behaviour, not only rest.
            if(continuation&&tick==activation) {
                prefix_rounds=world.wave_flow_diagnostics().rounds;
                prefix_content=world.content_hash();prefix_physical=world.physical_state_hash();
#ifdef CYBERSAND_RR002_WAVE_PHASE
                actual_phase_before=world.rr002_research_wave_round();
                if(phase_reset>=0)world.rr002_research_set_wave_round(static_cast<std::uint32_t>(phase_reset));
                actual_phase_after=world.rr002_research_wave_round();
#endif
                fill(world,80,159,4,1,Material::Water);
            }
            if(tick==warmup)before=world.wave_flow_diagnostics();
            const std::string effective_mode=mode=="static_to_retained"?(tick<activation?"static":"static_retained"):
                mode=="retained_to_static"?(tick<activation?"static_retained":"static"):mode;
            const auto a=Clock::now();const auto occupied=mask(world,effective_mode,tick);const auto b=Clock::now();
            const auto stats=world.tick();const auto end=Clock::now();
            const auto ledger=world.quantity_ledger();need(closure(ledger),"Water ledger closure");
            peak_steam=std::max(peak_steam,ledger.material_cells[static_cast<unsigned>(Material::Steam)]);
            peak_fire=std::max(peak_fire,ledger.material_cells[static_cast<unsigned>(Material::Fire)]);
            peak_ballistic=std::max(peak_ballistic,ledger.water_ballistic);
            if(tick>=warmup) {
                tick_ms.push_back(milliseconds(b,end));mask_ms.push_back(milliseconds(a,b));
                visits+=stats.visited_cells;moves+=stats.moved_cells;mask_cells+=occupied;
                chunk_alloc+=stats.chunk_allocations;temp_alloc+=stats.temperature_field_allocations;
                maximum_workers=std::max(maximum_workers,stats.worker_threads_observed);
                const auto n=world.transient_contact_count(1);const auto ix=world.transient_contact_impulse_x(1);const auto iy=world.transient_contact_impulse_y(1);
                contacts+=n;contact_x+=ix;contact_y+=iy;
                ballistic_x+=world.transient_ballistic_impulse_x(1);ballistic_y+=world.transient_ballistic_impulse_y(1);
                contacts_per_tick.push_back(static_cast<double>(n));impulse_x_per_tick.push_back(static_cast<double>(ix));impulse_y_per_tick.push_back(static_cast<double>(iy));
                water_per_tick.push_back(static_cast<double>(ledger.water_visible+ledger.water_ballistic));
                steam_per_tick.push_back(static_cast<double>(ledger.material_cells[static_cast<unsigned>(Material::Steam)]));
                revision_changes+=world.hard_surface_revision()!=revision;
                if(continuation) {
                    rounds_per_tick.push_back(static_cast<double>(world.wave_flow_diagnostics().rounds));
                    content_per_tick.push_back(world.content_hash());
                }
            }
            revision=world.hard_surface_revision();
        }
        const auto ledger=world.quantity_ledger();const auto after=world.wave_flow_diagnostics();
#ifdef CYBERSAND_RR002_WAVE_PHASE
        actual_phase_final=world.rr002_research_wave_round();
#endif
        std::uint64_t census_water=0;std::array<std::uint64_t,256> census{};
        for(int y=0;y<256;++y)for(int x=0;x<256;++x){const auto m=world.stored_material(x,y);if(m!=Material::Empty)++census[static_cast<unsigned>(m)];if(m==Material::Water)census_water+=world.stored_state_a(x,y);}
        need(census_water==ledger.water_visible,"independent Water census");need(census==ledger.material_cells,"independent material census");
        const auto events=std::accumulate(ledger.pair_events.begin(),ledger.pair_events.end(),std::uint64_t{});
        std::cout<<std::setprecision(10)<<"{\"scenario\":\""<<scenario<<"\",\"mask\":\""<<mode<<"\",\"workers\":"<<workers<<",\"warmup\":"<<warmup<<",\"measured\":"<<measured
            <<",\"classification\":\""<<classification<<"\""
            <<",\"reactivation_tick\":"<<(scenario=="dry_reactivation"?warmup+measured/2:-1)
            <<",\"research_phase_reset\":"<<phase_reset
            <<",\"actual_phase_before\":"<<actual_phase_before<<",\"actual_phase_after\":"<<actual_phase_after<<",\"actual_phase_final\":"<<actual_phase_final
            <<",\"prefix_rounds\":"<<prefix_rounds<<",\"prefix_content_hash\":\""<<std::hex<<prefix_content
            <<"\",\"prefix_physical_hash\":\""<<prefix_physical<<std::dec<<"\""
            <<",\"tick_p50_ms\":"<<percentile(tick_ms,.5)<<",\"tick_p95_ms\":"<<percentile(tick_ms,.95)
            <<",\"tick_mean_ms\":"<<std::accumulate(tick_ms.begin(),tick_ms.end(),0.)/measured<<",\"mask_p50_ms\":"<<percentile(mask_ms,.5)
            <<",\"visited_cells\":"<<visits<<",\"moved_cells\":"<<moves<<",\"mask_cell_sum\":"<<mask_cells<<",\"contacts\":"<<contacts
            <<",\"contact_impulse_x\":"<<contact_x<<",\"contact_impulse_y\":"<<contact_y<<",\"ballistic_impulse_x\":"<<ballistic_x<<",\"ballistic_impulse_y\":"<<ballistic_y
            <<",\"observed_workers_max\":"<<maximum_workers<<",\"chunk_allocations\":"<<chunk_alloc<<",\"temperature_allocations\":"<<temp_alloc
            <<",\"hard_revision_changed_ticks\":"<<revision_changes<<",\"peak_steam_cells\":"<<peak_steam<<",\"peak_fire_cells\":"<<peak_fire<<",\"peak_ballistic_quantity\":"<<peak_ballistic
            <<",\"pair_events\":"<<events<<",\"initial_water\":"<<initial.water_visible<<",\"final_water_visible\":"<<ledger.water_visible<<",\"final_water_ballistic\":"<<ledger.water_ballistic
            <<",\"ledger_closed\":true,\"independent_census_passed\":true,\"physical_hash\":\""<<std::hex<<world.physical_state_hash()<<"\",\"content_hash\":\""<<world.content_hash()
            <<"\",\"quiescent_hash\":\""<<world.liquid_comparison_hash(LiquidStateProjection::QuiescentPhysicalContentV1)<<std::dec<<"\""
            <<",\"wave\":{\"prepare_ns\":"<<after.prepare_nanoseconds-before.prepare_nanoseconds<<",\"column_ns\":"<<after.column_nanoseconds-before.column_nanoseconds
            <<",\"flux_ns\":"<<after.flux_nanoseconds-before.flux_nanoseconds<<",\"apply_ns\":"<<after.apply_nanoseconds-before.apply_nanoseconds
            <<",\"merge_ns\":"<<after.merge_nanoseconds-before.merge_nanoseconds<<",\"launch_ns\":"<<after.launch_nanoseconds-before.launch_nanoseconds
            <<",\"solved_chunks\":"<<after.solved_chunks-before.solved_chunks<<",\"tasks\":"<<after.tasks-before.tasks<<",\"moved_units\":"<<after.moved_units-before.moved_units
            <<",\"rounds_before\":"<<before.rounds<<",\"rounds_after\":"<<after.rounds
            <<",\"launched_parcels\":"<<after.launched_parcels-before.launched_parcels<<",\"launch_refusals\":"<<after.launch_refusals-before.launch_refusals<<"},\"tick_ms\":";
        array(std::cout,tick_ms);std::cout<<",\"mask_ms\":";array(std::cout,mask_ms);std::cout<<",\"contacts_per_tick\":";array(std::cout,contacts_per_tick);
        std::cout<<",\"contact_x_per_tick\":";array(std::cout,impulse_x_per_tick);std::cout<<",\"contact_y_per_tick\":";array(std::cout,impulse_y_per_tick);
        std::cout<<",\"water_per_tick\":";array(std::cout,water_per_tick);std::cout<<",\"steam_per_tick\":";array(std::cout,steam_per_tick);
        std::cout<<",\"rounds_per_tick\":";array(std::cout,rounds_per_tick);
        std::cout<<",\"content_hash_per_tick\":[";
        for(std::size_t i=0;i<content_per_tick.size();++i){if(i)std::cout<<',';std::cout<<'\"'<<std::hex<<content_per_tick[i]<<std::dec<<'\"';}
        std::cout<<"],\"cell_changes_from_initial\":[";
        bool comma=false;
        if(continuation)for(int y=0;y<256;++y)for(int x=0;x<256;++x) {
            const auto value=cell_value(world,x,y);const auto original=initial_cells[static_cast<std::size_t>(y*256+x)];
            if(value==original)continue;
            if(comma)std::cout<<',';
            comma=true;
            std::cout<<'['<<x<<','<<y;
            for(const auto v:original)std::cout<<','<<v;
            for(const auto v:value)std::cout<<','<<v;
            std::cout<<']';
        }
        std::cout<<"],\"nonzero_final_flux\":[";comma=false;
        if(continuation)for(int y=0;y<256;++y)for(int x=0;x<256;++x) {
            const auto flux=world.wave_flow_flux(x,y);if(flux==0)continue;
            if(comma)std::cout<<',';
            comma=true;std::cout<<'['<<x<<','<<y<<','<<flux<<']';
        }
        std::cout<<"]}\n";
        return 0;
    } catch(const std::exception& e) {std::cerr<<"RR002_NATIVE_FAILURE: "<<e.what()<<'\n';return 1;}
}
