// Shared native World specimen: no substitute simulation.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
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
}
int main(int argc,char**argv)try{check(argc==2,"explicit workers required");const unsigned workers=static_cast<unsigned>(std::stoul(argv[1]));check(workers==1||workers==4,"worker count refused");ordinary(workers);growth(workers);damage(workers);std::cerr<<"observed_workers="<<observed<<'\n';if(workers==4)check(observed>1,"parallel participation absent");return 0;}catch(const std::exception&e){std::cerr<<"FAIL "<<e.what()<<'\n';return 1;}
