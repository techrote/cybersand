#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <tuple>

namespace {
using namespace cybersand;
std::string current_case;
std::uint64_t assertions = 0;
void require(bool value, const std::string& reason) {
    ++assertions;
    if (!value) throw std::runtime_error(current_case + ": " + reason);
}
WorldConfig config(std::uint32_t workers = 1) {
    WorldConfig c; c.worker_threads=workers; c.parallel_job_threshold=1; return c;
}
void rectangle(World& w,int x,int y,int width,int height,Material m) {
    for(int yy=y;yy<y+height;++yy) for(int xx=x;xx<x+width;++xx) w.set(xx,yy,m);
}
void vessel(World& w,int x,int y,int width,int height) {
    rectangle(w,x,y,width,1,Material::Wall); rectangle(w,x,y+height-1,width,1,Material::Wall);
    rectangle(w,x,y,1,height,Material::Wall); rectangle(w,x+width-1,y,1,height,Material::Wall);
}
void step(World& w,int ticks) {for(int i=0;i<ticks;++i)(void)w.tick();}
std::uint64_t population(const World& w,Material m) {return w.quantity_ledger().material_cells[static_cast<std::uint8_t>(m)];}
std::uint64_t budget(const World& w,Material m,RectI64 area) {
    std::uint64_t total=0;
    for(auto y=area.y;y<area.y+area.height;++y) for(auto x=area.x;x<area.x+area.width;++x)
        if(w.stored_material(x,y)==m) total+=w.stored_state_a(x,y);
    return total;
}
auto cell(const World& w,int x,int y) {
    return std::tuple{w.stored_material(x,y),w.stored_state_a(x,y),w.stored_state_b(x,y),w.stored_temperature(x,y)};
}
void pair(World& w,Material left,Material right,int x=10,int y=10) {
    rectangle(w,x-1,y-1,4,3,Material::Wall); w.set(x,y,left); w.set(x+1,y,right);
}

void descriptors() {
    static_assert(static_cast<unsigned>(Material::CrystalSolution)==161U);
    static_assert(static_cast<unsigned>(Material::WickFibre)==162U);
    static_assert(static_cast<unsigned>(Material::ReactiveFoam)==163U);
    static_assert(sizeof(Material)==1U);
    require(!valid_material(10),"sentinel changed");
    for(auto m:{Material::CrystalSolution,Material::WickFibre,Material::ReactiveFoam}) {
        const auto& d=MaterialRules::descriptor(m);
        require(d.valid&&d.current_rule_available,"missing executable descriptor");
        require(d.maximum_write_radius==1U,"unexpected radius");
        require(d.kernel==RuleKernel::ArtisticMatter,"wrong dispatch");
    }
}
void crystal_growth_and_conservation() {
    World blank(config()); vessel(blank,0,0,24,24); rectangle(blank,1,1,22,22,Material::CrystalSolution);
    step(blank,512);
    require(population(blank,Material::CrystalSolution)==484U,"unseeded bath changed quantity");
    require(population(blank,Material::QuartzCrystal)==0U,"unseeded bath crystallised");
    World seeded(config()); vessel(seeded,0,0,32,40); rectangle(seeded,1,1,30,38,Material::CrystalSolution);
    seeded.set(16,37,Material::QuartzCrystal);
    const auto total=population(seeded,Material::CrystalSolution)+population(seeded,Material::QuartzCrystal);
    for(int tick=0;tick<768;++tick) {
        step(seeded,1);
        require(population(seeded,Material::CrystalSolution)+population(seeded,Material::QuartzCrystal)==total,
                "precipitation created/lost feedstock");
    }
    require(population(seeded,Material::QuartzCrystal)>40U,"growth not macroscopic");
    bool tip=false;
    for(int x=1;x<31;++x)for(int y=1;y<22;++y)tip=tip||seeded.stored_material(x,y)==Material::QuartzCrystal;
    require(tip,"growth stayed near seed");
    std::cout<<"CRYSTAL cells="<<population(seeded,Material::QuartzCrystal)<<" initial_total="<<total<<" ticks=768\n";
}
void crystal_heat_and_wake() {
    World hot(config()); rectangle(hot,8,8,6,5,Material::Wall);
    hot.set(10,10,Material::CrystalSolution);hot.set(11,10,Material::QuartzCrystal);hot.set(9,10,Material::Lava);
    step(hot,128); require(hot.stored_material(10,10)==Material::CrystalSolution,"heat inhibition failed");
    hot.set(9,10,Material::Wall); step(hot,256);
    require(hot.stored_material(10,10)==Material::QuartzCrystal,"cooled seeded bath did not wake");
    World dry(config()); pair(dry,Material::CrystalSolution,Material::Wall); step(dry,128);
    require(dry.tick().visited_cells==0U,"unseeded blocked solution did not rest");
    dry.set(11,10,Material::QuartzCrystal); step(dry,256);
    require(dry.stored_material(10,10)==Material::QuartzCrystal,"new seed did not wake solution");
}
void capillary_conservation_and_wake() {
    World wick(config()); vessel(wick,0,0,32,48); rectangle(wick,15,8,1,30,Material::WickFibre);
    rectangle(wick,12,38,7,1,Material::Wall);rectangle(wick,13,36,1,3,Material::Wall);
    wick.set(14,36,Material::Wall);wick.set(14,37,Material::Oil);
    const auto supplied=population(wick,Material::Oil); bool top=false;
    for(int tick=0;tick<512;++tick) {
        step(wick,1);
        require(population(wick,Material::Oil)+budget(wick,Material::WickFibre,{0,0,32,48})==supplied,"wick copied/lost oil");
        top=top||wick.stored_state_a(15,8)!=0U;
    }
    require(top,"oil did not climb thirty fibre cells");
    require(population(wick,Material::WickFibre)==30U,"transport changed fibre population");
    require(wick.tick().visited_cells==0U,"filled terminal did not rest");
    wick.set(15,7,Material::WickFibre); step(wick,16);
    require(wick.stored_state_a(15,7)==1U,"new dry tip did not wake oil");
    World level(config()); rectangle(level,1,1,20,1,Material::WickFibre);
    require(level.set_cell_state(1,1,Material::WickFibre,1,0),"filled fixture refused"); step(level,256);
    require(level.stored_state_a(1,1)==1U&&level.stored_state_a(2,1)==0U,"level chain became a circulating pump");
}
void capillary_heat_and_masks() {
    for(bool wet:{false,true}) {
        World heat(config()); pair(heat,Material::WickFibre,Material::Lava);
        if(wet)require(heat.set_cell_state(10,10,Material::WickFibre,1U,0),"wick state refused");
        bool product=false;
        for(int tick=0;tick<16;++tick){step(heat,1);product=product||population(heat,wet?Material::Fire:Material::Ash)!=0U;}
        require(product,"wet/dry heat lacked declared product");
    }
    World hidden(config()); pair(hidden,Material::WickFibre,Material::Oil);
    hidden.configure_transient_obstacles({0,0,32,32}); require(hidden.set_transient_obstacle(11,10,1),"mask refused");
    step(hidden,128);
    require(hidden.stored_state_a(10,10)==0U&&hidden.stored_material(11,10)==Material::Oil,"hidden oil consumed");
    hidden.clear_transient_obstacles(); step(hidden,8);
    require(hidden.stored_state_a(10,10)==1U&&population(hidden,Material::Oil)==0U,"unmasked oil not absorbed");
}

void foam_budget_and_cure() {
    World foam(config()); vessel(foam,0,0,80,80);
    require(foam.set_cell_state(40,40,Material::ReactiveFoam,48,0),"foam fixture refused");
    std::uint64_t previous=49,maximum=1;
    for(int tick=0;tick<192;++tick) {
        step(foam,1);
        const auto cells=population(foam,Material::ReactiveFoam)+population(foam,Material::Aerogel);
        const auto potential=cells+budget(foam,Material::ReactiveFoam,{0,0,80,80});
        require(potential<=previous,"foam increased credit-plus-volume"); previous=potential;
        maximum=std::max(maximum,cells); require(cells<=49U,"foam exceeded precharge bound");
    }
    require(maximum>=16U,"foam did not visibly expand");
    require(population(foam,Material::ReactiveFoam)==0U,"foam failed finite cure");
    require(population(foam,Material::Aerogel)>=16U,"foam left no porous structure");
    step(foam,64); require(foam.tick().visited_cells==0U,"cured structure did not rest");
    std::cout<<"FOAM initial_credit=48 peak_cells="<<maximum<<" bound=49 cure_ticks=192\n";
}
void foam_water_and_sorption_chain() {
    World dry(config()),wet(config()); pair(dry,Material::ReactiveFoam,Material::Wall);
    pair(wet,Material::ReactiveFoam,Material::Water);
    require(wet.set_cell_state(11,10,Material::Water,7,0),"fractional Water refused");
    const auto before=wet.quantity_ledger(); step(dry,30);step(wet,30);
    require(dry.stored_material(10,10)==Material::ReactiveFoam,"dry foam cured early");
    require(wet.stored_material(10,10)==Material::Aerogel,"Water did not accelerate cure");
    require(wet.quantity_ledger().water_visible==before.water_visible&&wet.quantity_ledger().kinds==before.kinds,
            "wet cure changed Water quantity");
    step(dry,70);require(dry.stored_material(10,10)==Material::Aerogel,"confined cure clock stopped");
    dry.set(11,10,Material::Oil);bool resin=false;
    for(int tick=0;tick<160;++tick){step(dry,1);resin=resin||population(dry,Material::Resin)!=0U;}
    require(resin&&population(dry,Material::CuredResin)==1U&&population(dry,Material::Oil)==0U,
            "foam/Aerogel/Oil/Resin/CuredResin chain failed");
    World heat(config());pair(heat,Material::ReactiveFoam,Material::Lava);step(heat,8);
    require(population(heat,Material::ReactiveFoam)==0U&&population(heat,Material::Ash)==1U,"heat did not stop foam");
}
void source_masks_regions_and_water() {
    for(auto m:{Material::CrystalSolution,Material::WickFibre,Material::ReactiveFoam}) {
        World masked(config());pair(masked,m,Material::QuartzCrystal);masked.configure_transient_obstacles({0,0,32,32});
        require(masked.set_transient_obstacle(10,10,1),"source mask refused");
        const auto retained=cell(masked,10,10);step(masked,256);
        require(cell(masked,10,10)==retained,"masked source changed");
        World paused(config());pair(paused,m,Material::QuartzCrystal);paused.set_simulation_region(RectI64{1024,1024,64,64});
        const auto excluded=cell(paused,10,10);step(paused,256);require(cell(paused,10,10)==excluded,"excluded source evolved");
        paused.set_simulation_region(std::nullopt);step(paused,256);
        if(m!=Material::WickFibre)require(paused.stored_material(10,10)!=m,"region reentry did not resume");
        for(int orientation:{0,1,2}) {
            World w(config());
            if(orientation==0)pair(w,m,Material::Water);
            else {rectangle(w,9,9,3,4,Material::Wall);w.set(10,orientation==1?10:11,m);w.set(10,orientation==1?11:10,Material::Water);}
            require(w.set_cell_state(orientation==0?11:10,orientation==1?11:10,Material::Water,7,0),"Water fixture refused");
            const auto before=w.quantity_ledger();step(w,256);const auto after=w.quantity_ledger();
            require(after.water_visible==before.water_visible&&after.water_overfill==before.water_overfill&&after.kinds==before.kinds,
                    "artistic material changed fractional Water ledger");
        }
    }
}
void populate_mix(World& w) {
    for(int row=0;row<3;++row)for(int col=0;col<4;++col) {
        const int x=col*128-65,y=row*128-65;vessel(w,x,y,80,80);
        rectangle(w,x+2,y+2,28,34,Material::CrystalSolution);w.set(x+16,y+34,Material::QuartzCrystal);
        rectangle(w,x+40,y+8,1,44,Material::WickFibre);rectangle(w,x+37,y+52,7,1,Material::Wall);
        w.set(x+39,y+51,Material::Oil);w.set(x+60,y+60,Material::ReactiveFoam);
    }
}
void workers_and_restore() {
    World one(config(1)),four(config(4));populate_mix(one);populate_mix(four);std::uint32_t observed=0;
    for(int tick=0;tick<192;++tick){(void)one.tick();observed=std::max(observed,four.tick().worker_threads_observed);
        require(one.physical_state_hash()==four.physical_state_hash(),"one/four worker divergence");}
    require(observed>1U,"parallel witness did not observe multiple workers");
    auto restored=World::restore_physical_state(config(4),one.save_physical_state());
    require(restored->physical_state_hash()==one.physical_state_hash(),"evolved state lost in roundtrip");
    for(int tick=0;tick<128;++tick){step(one,1);step(*restored,1);require(restored->physical_state_hash()==one.physical_state_hash(),"continuation diverged");}
    std::cout<<"PARITY requested=4 observed="<<observed<<" ticks=192 continuation=128\n";
}
std::uint64_t crystal_lateral_moves(std::int32_t viscosity,std::uint32_t workers) {
    World w(config(workers));
    for(int bay=0;bay<96;++bay){const int x=(bay%16)*10,y=(bay/16)*16;vessel(w,x,y,5,3);w.set(x+2,y+1,Material::CrystalSolution);}
    MaterialAuditionProfile profile;profile.profile_id="mr002-crystal-viscosity";
    profile.viscosity[static_cast<std::size_t>(Material::CrystalSolution)]=viscosity;
    require(w.apply_material_audition(w.material_audition_world_id(),w.material_audition_revision(),profile).applied(),
            "Crystal Solution viscosity refused");
    step(w,1);std::uint64_t moved=0;
    for(int bay=0;bay<96;++bay)moved+=w.stored_material((bay%16)*10+2,(bay/16)*16+1)!=Material::CrystalSolution;
    return moved;
}
void crystal_viscosity_consumer() {
    require(material_audition_supports_viscosity(Material::CrystalSolution),"Crystal Solution lacks viscosity capability");
    require(!material_audition_supports_viscosity(Material::WickFibre)&&!material_audition_supports_viscosity(Material::ReactiveFoam),
            "solid experiment advertises a nonexistent viscosity consumer");
    const auto fast=crystal_lateral_moves(0,1),middle=crystal_lateral_moves(128,1),slow=crystal_lateral_moves(255,1);
    require(fast>middle&&middle>slow,"viscosity did not monotonically alter actual lateral moves");
    require(crystal_lateral_moves(0,4)==fast&&crystal_lateral_moves(128,4)==middle&&crystal_lateral_moves(255,4)==slow,
            "viscosity outcomes differed by worker count");
    std::cout<<"VISCOSITY material_id=161 bays=96 ticks=1 fast="<<fast<<" middle="<<middle<<" slow="<<slow<<'\n';
}
void ppm(const World& w,const std::filesystem::path& path,int width,int height) {
    std::ofstream out(path,std::ios::binary);out<<"P6\n"<<width<<' '<<height<<"\n255\n";
    for(int y=0;y<height;++y)for(int x=0;x<width;++x) {
        const auto m=w.stored_material(x,y);auto rgb=MaterialRules::descriptor(m).rgba;
        if(m==Material::WickFibre&&w.stored_state_a(x,y)!=0U)rgb={255,111,48,255};
        const std::array<char,3> pixel{{static_cast<char>(rgb[0]),static_cast<char>(rgb[1]),static_cast<char>(rgb[2])}};
        out.write(pixel.data(),3);
    }
    require(out.good(),"gallery image write failed");
}
void gallery(const std::filesystem::path& directory) {
    std::filesystem::create_directories(directory);World w(config(4));vessel(w,0,0,256,160);
    vessel(w,5,5,80,150);rectangle(w,6,6,78,148,Material::CrystalSolution);
    for(int x:{18,43,68})w.set(x,148,Material::QuartzCrystal);
    vessel(w,90,5,76,150);rectangle(w,94,138,68,14,Material::Oil);
    for(int x:{106,128,150}) {
        rectangle(w,x,20,1,122,Material::WickFibre);
        for(int y=36;y<120;y+=24)for(int d=1;d<8;++d) {
            w.set(x-d,y-d,Material::WickFibre);w.set(x+d,y-d,Material::WickFibre);
        }
    }
    vessel(w,171,5,80,150);
    for(int x:{188,211,234})for(int y:{45,82,119})w.set(x,y,Material::ReactiveFoam);
    int previous=0;
    for(int tick:{0,16,48,96,192,384,768,1536}) {
        const auto begin=std::chrono::steady_clock::now();std::uint64_t visits=0;
        for(int i=previous;i<tick;++i)visits+=w.tick().visited_cells;
        const auto elapsed=std::chrono::duration<double>(std::chrono::steady_clock::now()-begin).count();
        ppm(w,directory/("artistic-"+std::to_string(tick)+".ppm"),256,160);
        std::cout<<"GALLERY tick="<<tick<<" crystal="<<population(w,Material::QuartzCrystal)
                 <<" solution="<<population(w,Material::CrystalSolution)<<" held_oil="<<budget(w,Material::WickFibre,{0,0,256,160})
                 <<" foam="<<population(w,Material::ReactiveFoam)<<" aerogel="<<population(w,Material::Aerogel)
                 <<" interval_ticks="<<tick-previous<<" interval_seconds="<<elapsed<<" visits="<<visits<<'\n';
        previous=tick;
    }
}
} // namespace

int main(int argc,char** argv) {
    try {
        const std::array<std::pair<const char*,void(*)()>,10> cases{{
            {"descriptors",descriptors},{"crystal_growth_and_conservation",crystal_growth_and_conservation},
            {"crystal_heat_and_wake",crystal_heat_and_wake},{"capillary_conservation_and_wake",capillary_conservation_and_wake},
            {"capillary_heat_and_masks",capillary_heat_and_masks},{"foam_budget_and_cure",foam_budget_and_cure},
            {"foam_water_and_sorption_chain",foam_water_and_sorption_chain},{"source_masks_regions_and_water",source_masks_regions_and_water},
            {"workers_and_restore",workers_and_restore},{"crystal_viscosity_consumer",crystal_viscosity_consumer}}};
        for(const auto& [name,run]:cases){current_case=name;run();std::cout<<"PASS "<<name<<'\n';}
        if(argc==3&&std::string(argv[1])=="--gallery"){current_case="gallery";gallery(argv[2]);}
        std::cout<<"PASS MATERIAL-RENAISSANCE-002 artistic assertions="<<assertions<<'\n';return 0;
    }catch(const std::exception& e){std::cerr<<"FAIL "<<e.what()<<'\n';return 1;}
}
