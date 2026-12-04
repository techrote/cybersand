// Shared native World specimen: no substitute simulation.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/prepared_world.hpp"
#include "cybersand/material_rules.hpp"
#include <limits>
#include <vector>
#include <algorithm>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
using namespace cybersand;
namespace mf=cybersand::megaflora;
namespace {
constexpr int side=256;
unsigned observed=0;
void check(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
WorldConfig config(unsigned workers){WorldConfig c;c.worker_threads=workers;c.parallel_job_threshold=1;c.maximum_chunk_count=1024;c.active_chunk_capacity=1024;return c;}
void rect(World&w,int x,int y,int width,int height,Material m){for(int j=y;j<y+height;++j)for(int i=x;i<x+width;++i)w.set(i,j,m);}
void setup(World&w){w.reserve_region({0,0,side,side});w.set_simulation_region(RectI64{0,0,side,side});rect(w,0,0,side,1,Material::Wall);rect(w,0,255,side,1,Material::Wall);rect(w,0,0,1,side,Material::Wall);rect(w,255,0,1,side,Material::Wall);}
unsigned count(const World&w,Material m){unsigned n=0;for(int y=0;y<side;++y)for(int x=0;x<side;++x)n+=w.stored_material(x,y)==m;return n;}
std::uint64_t potential(const World&w){std::uint64_t n=0;for(int y=0;y<side;++y)for(int x=0;x<side;++x){auto m=w.stored_material(x,y);if(mf::is_flora(m))n+=1U+mf::energy(w.stored_state_a(x,y));else n+=mf::soil_credit(m);if(m==Material::NanoFeed)n+=200U;if(m==Material::NutrientVein)n+=w.stored_state_a(x,y);}return n;}
void byte(std::uint64_t&h,unsigned v){h^=v&255U;h*=1099511628211ULL;}
// Independent fixed-width little-endian tuple traversal; no size_t fields.
std::uint64_t tuples(const World&w){std::uint64_t h=14695981039346656037ULL;for(int y=0;y<side;++y)for(int x=0;x<side;++x){byte(h,static_cast<unsigned>(w.stored_material(x,y)));auto a=w.stored_state_a(x,y);byte(h,a);byte(h,a>>8U);byte(h,w.stored_state_b(x,y));auto t=static_cast<std::uint16_t>(w.stored_temperature(x,y));byte(h,t);byte(h,t>>8U);}return h;}
void row(const char*name,unsigned stage,const World&w){std::cout<<name<<','<<stage<<','<<w.completed_tick_index()<<','<<tuples(w)<<','<<w.content_hash()<<','<<w.physical_state_hash()<<','<<w.water_quantity({0,0,side,side})<<','<<count(w,Material::Sand)<<','<<count(w,Material::BroadOak)<<','<<count(w,Material::SpireTree)<<','<<potential(w)<<'\n';}
TickStats tick(World&w){auto s=w.tick();observed=std::max(observed,s.worker_threads_observed);return s;}
void replay(World&w,unsigned workers,const char*name,unsigned stage){auto saved=w.save_physical_state();auto restored=World::restore_physical_state(config(workers),saved);check(bool(restored),"restore failed");check(tuples(w)==tuples(*restored),"restore tuple mismatch");for(unsigned i=0;i<16;++i){tick(w);tick(*restored);check(w.content_hash()==restored->content_hash()&&tuples(w)==tuples(*restored),"restore continuation mismatch");}row(name,stage,*restored);}
void ordinary(unsigned workers){World w(config(workers));setup(w);rect(w,112,30,32,12,Material::Sand);rect(w,118,65,20,12,Material::Water);const auto q=w.water_quantity({0,0,side,side});auto initial=tuples(w);row("ordinary",0,w);for(unsigned i=1;i<=64;++i){tick(w);if(i%16==0)row("ordinary",i,w);}check(tuples(w)!=initial,"ordinary movement absent");check(w.water_quantity({0,0,side,side})==q,"closed Water quantity changed");replay(w,workers,"ordinary-restored",80);}
void growth(unsigned workers){World w(config(workers));setup(w);rect(w,1,195,254,45,Material::PackedEarth);w.set(72,194,Material::BroadOak);w.set(176,194,Material::SpireTree);auto limit=potential(w);row("growth",0,w);for(unsigned i=1;i<=768;++i){tick(w);if(i%128==0){check(potential(w)<=limit,"botanical resource minted");row("growth",i,w);}}check(count(w,Material::BroadOak)>1&&count(w,Material::SpireTree)>1,"growth absent");replay(w,workers,"growth-restored",784);}
void damage(unsigned workers){World w(config(workers));setup(w);w.set(64,101,Material::Wall);check(w.set_cell_state(64,100,Material::BroadOak,0,mf::encode(mf::Role::Anchor,0,0)),"anchor refused");for(int y=99;y>=60;--y)check(w.set_cell_state(64,y,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)),"stem refused");TickStats s{};for(unsigned i=0;i<32;++i)s=tick(w);check(s.visited_cells==0,"mature support did not rest");row("rest",32,w);w.set(64,90,Material::Empty);for(unsigned i=0;i<80;++i)tick(w);for(int y=89;y>=60;--y)check(!mf::is_flora(w.stored_material(64,y)),"severed tissue stayed living");check(mf::is_flora(w.stored_material(64,91)),"attached tissue lost");row("wake-damage",112,w);}

namespace norm=cybersand::normalization;
// Original 003 field-at-a-time payload encoding, retained as a separate oracle
// for the donor's bounded batched writer and row-run capture.
auto original_payload(const World& w,const norm::FinalSetupInput& input){
    const auto& d=input.setup.domain;
    std::vector<norm::FinalSetupCell> cells;
    for(std::uint32_t y=0;y<d.height;++y)for(std::uint32_t x=0;x<d.width;++x){
        auto wx=d.x+x,wy=d.y+y;auto m=w.stored_material(wx,wy);auto t=w.stored_temperature(wx,wy);
        if(m!=Material::Empty||t!=input.ambient_temperature)
            cells.push_back({wx,wy,m,w.stored_state_a(wx,wy),w.stored_state_b(wx,wy),t});
    }
    norm::detail::CanonicalHash out;
    out.tag("cybersand-lcb-final-cell-payload-v1");out.integer(std::uint16_t{1});
    out.integer(input.mass_bits);out.integer(input.ambient_temperature);
    out.integer(d.x);out.integer(d.y);out.integer(d.width);out.integer(d.height);
    out.integer(static_cast<std::uint64_t>(cells.size()));
    for(const auto& c:cells){out.integer(c.x);out.integer(c.y);out.integer(static_cast<std::uint8_t>(c.material));out.integer(c.state_a);out.integer(c.state_b);out.integer(c.temperature);}
    return out.finish();
}
void prepared(unsigned workers){
    norm::FinalSetupInput input;input.setup.domain={0,0,side,side};input.setup.seed=7;
    input.cells={{1,1,Material::Water,255,0,200},{2,1,Material::Sand,17,23,444},
                 {7,7,Material::Empty,0,0,-99},{0,0,Material::Empty,0,0,200},
                 {128,128,Material::Wall,0,0,200}};
    for(int y=110;y<130;++y)for(int x=110;x<150;++x)if(x!=128||y!=128)
        input.cells.push_back({x,y,Material::Sand,0,0,200});
    PreparationTiming timing{};
    auto result=PreparedWorldBuilder::prepare(config(workers),input,norm::NormalizationOptIn::None,{},&timing);
    check(std::holds_alternative<PreparedWorld>(result),"prepared World refused");
    auto& admitted=std::get<PreparedWorld>(result);const auto& expected=admitted.setup();const auto& w=admitted.world();
    auto digest=expected.native_payload_hash();
    check(digest==original_payload(w,input)&&digest==receipt::capture_native_payload(w,input.setup)&&digest==receipt::capture_prepared_native_payload(w,expected),"prepared canonical digest changed");
    std::vector<World::StoredCellValue> values(260*260);
    w.copy_stored_cells({-2,-2,260,260},values);
    for(int y=0;y<260;++y)for(int x=0;x<260;++x){const auto& v=values[y*260+x];check(v.material==w.stored_material(x-2,y-2)&&v.state_a==w.stored_state_a(x-2,y-2)&&v.state_b==w.stored_state_b(x-2,y-2)&&v.temperature==w.stored_temperature(x-2,y-2),"stored row differs from scalar lanes");}
    std::vector<std::uint64_t> bits(4*side);
    w.copy_hard_surface_bits({0,0,side,side},bits);
    for(int y=0;y<side;++y)for(int x=0;x<side;++x)check(((bits[y*4+x/64]>>(x%64))&1U)==MaterialRules::is_hard_surface(w.stored_material(x,y)),"hard-surface bit mismatch");
    std::vector<std::uint64_t> sentinel(1,123);
    bool refused=false;try{w.copy_hard_surface_bits({std::numeric_limits<std::int64_t>::max()-1,0,64,1},sentinel);}catch(const std::overflow_error&){refused=true;}
    check(refused&&sentinel[0]==123,"overflow request wrote hard-surface output");
    std::vector<World::StoredCellValue> short_copy(1);short_copy[0].temperature=123;
    refused=false;try{w.copy_stored_cells({0,0,2,2},short_copy);}catch(const std::invalid_argument&){refused=true;}
    check(refused&&short_copy[0].temperature==123,"undersized copy wrote stored output");
    row("prepared",0,w);
    auto owned=admitted.take_world();
    owned->set_temperature(2,1,445);
    check(receipt::capture_prepared_native_payload(*owned,expected)!=digest&&receipt::capture_native_payload(*owned,input.setup)==original_payload(*owned,input),"changed tuple digest not detected");
    owned->set(6,6,Material::Wall);
    refused=false;try{(void)receipt::capture_prepared_native_payload(*owned,expected);}catch(const std::logic_error&){refused=true;}
    check(refused,"extra canonical cell not refused");
    const auto live=owned->physical_state_hash();auto bad=input;bad.cells.push_back({9,9,static_cast<Material>(10),0,0,200});
    auto rejected=PreparedWorldBuilder::prepare(config(workers),bad,norm::NormalizationOptIn::None);
    check(std::holds_alternative<ConstructionRefusal>(rejected)&&owned->physical_state_hash()==live,"invalid candidate altered retained World");
    std::cerr<<"prepared_us setup="<<timing.setup_us<<" install="<<timing.install_us<<" capture="<<timing.capture_us<<" ledger="<<timing.ledger_us<<'\n';
}

void wave_hash(unsigned workers){
    auto cfg=config(workers);cfg.wave_flow.enabled=true;cfg.wave_flow.substeps=1;
    World w(cfg);setup(w);rect(w,2,100,64,130,Material::Water);rect(w,66,215,185,15,Material::Water);
    row("wave-hash",0,w);
    bool nonzero=false;
    for(unsigned t=1;t<=24;++t){tick(w);(void)w.physical_state_hash();
        if(t%8==0){for(int y=1;y<side-1&&!nonzero;++y)for(int x=1;x<side-1&&!nonzero;++x)nonzero=w.wave_flow_flux(x,y)!=0;}}
    check(nonzero,"Wave hash fixture never exercised nonzero flux");
    row("wave-hash",24,w);
}
}
int main(int argc,char**argv)try{check(argc==2,"explicit workers required");const unsigned workers=static_cast<unsigned>(std::stoul(argv[1]));check(workers==1||workers==4,"worker count refused");ordinary(workers);growth(workers);damage(workers);prepared(workers);wave_hash(workers);
#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE
check(physical_state_hash_oracle_checks()>0,"hash oracle inactive");std::cerr<<"physical_hash_oracle_checks="<<physical_state_hash_oracle_checks()<<'\n';
#endif
std::cerr<<"observed_workers="<<observed<<'\n';if(workers==4)check(observed>1,"parallel participation absent");return 0;}catch(const std::exception&e){std::cerr<<"FAIL "<<e.what()<<'\n';return 1;}
