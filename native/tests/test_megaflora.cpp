#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>
using namespace cybersand;
namespace mf=cybersand::megaflora;
namespace {
unsigned checks=0;
void check(bool ok,const char* why){++checks;if(!ok)throw std::runtime_error(why);}
WorldConfig config(unsigned workers=1){WorldConfig c;c.worker_threads=workers;c.parallel_job_threshold=1;c.maximum_chunk_count=1024;c.active_chunk_capacity=1024;return c;}
void rect(World& w,int x,int y,int width,int height,Material m){for(int j=y;j<y+height;++j)for(int i=x;i<x+width;++i)w.set(i,j,m);}
void setup(World& w,int width=256,int height=256){w.reserve_region({0,0,width,height});w.set_simulation_region(RectI64{0,0,width,height});rect(w,0,0,width,1,Material::Wall);rect(w,0,height-1,width,1,Material::Wall);rect(w,0,0,1,height,Material::Wall);rect(w,width-1,0,1,height,Material::Wall);}
TickStats ticks(World& w,int n){TickStats s;for(int i=0;i<n;++i)s=w.tick();return s;}
unsigned count(const World& w,Material m,int width=256,int height=256){unsigned n=0;for(int y=0;y<height;++y)for(int x=0;x<width;++x)n+=w.stored_material(x,y)==m;return n;}
std::uint64_t potential(const World& w,int width=256,int height=256){std::uint64_t n=0;for(int y=0;y<height;++y)for(int x=0;x<width;++x){const auto m=w.stored_material(x,y);if(mf::is_flora(m))n+=1U+mf::energy(w.stored_state_a(x,y));else n+=mf::soil_credit(m);if(m==Material::NanoFeed)n+=200U;if(m==Material::NutrientVein)n+=w.stored_state_a(x,y);}return n;}
std::uint64_t water(const World& w,int width=256,int height=256){std::uint64_t n=0;for(int y=0;y<height;++y)for(int x=0;x<width;++x)if(w.stored_material(x,y)==Material::Water)n+=w.stored_state_a(x,y);return n;}
void capture(const World& w,const std::filesystem::path& dir,const std::string& name,int width=256,int height=256){if(dir.empty())return;std::filesystem::create_directories(dir);std::vector<std::uint8_t> rgba(static_cast<std::size_t>(width)*height*4U);w.copy_rgba({0,0,width,height},rgba,static_cast<std::size_t>(width)*4U);std::ofstream out(dir/(name+".ppm"),std::ios::binary);out<<"P6\n"<<width<<' '<<height<<"\n255\n";for(std::size_t i=0;i<rgba.size();i+=4U)for(unsigned j=0;j<3;++j)out.put(static_cast<char>(rgba[i+j]));check(bool(out),"capture write");}
void paid_growth(const std::filesystem::path& captures){
 for(unsigned id=167;id<=197;++id){World w(config());setup(w);rect(w,1,195,254,45,Material::PackedEarth);w.set(128,194,static_cast<Material>(id));if(id==174||id==178||id==179||id==182||id==192||id==196){rect(w,1,195,254,1,Material::Wall);rect(w,105,194,46,1,Material::Water);w.set(128,id==174?194:193,static_cast<Material>(id));}if(id==193){w.set(128,194,Material::Empty);rect(w,110,78,36,2,Material::Wall);w.set(128,80,Material::HangingEpiphyte);w.set(127,80,Material::NanoFeed);w.set(129,80,Material::NanoFeed);}const auto limit=potential(w);std::uint64_t visits=0;for(int i=0;i<768;++i){visits+=w.tick().visited_cells;if(i%64==0)check(potential(w)<=limit,"growth minted finite resource");}const auto population=count(w,static_cast<Material>(id));if(population<=1U)std::cerr<<"FAILED_SPECIES "<<id<<" cells="<<population<<'\n';check(population>1U,"species did not grow");capture(w,captures,"flora-"+std::to_string(id));int minx=256,miny=256,maxx=0,maxy=0;std::array<unsigned,8> roles{};for(int y=0;y<256;++y)for(int x=0;x<256;++x)if(w.stored_material(x,y)==static_cast<Material>(id)){minx=std::min(minx,x);maxx=std::max(maxx,x);miny=std::min(miny,y);maxy=std::max(maxy,y);++roles[static_cast<unsigned>(mf::role(w.stored_state_b(x,y)))];}std::cout<<"MEGA_FORM "<<id<<" cells="<<population<<" width="<<maxx-minx+1<<" height="<<maxy-miny+1<<" roots="<<roles[1]<<" stems="<<roles[2]<<" branches="<<roles[3]<<" foliage="<<roles[5]<<" visits="<<visits<<'\n';}
}
void support_and_hazards(){
 World w(config());setup(w);w.set(64,101,Material::Wall);check(w.set_cell_state(64,100,Material::BroadOak,0,mf::encode(mf::Role::Anchor,0,0)),"anchor");
 for(int y=99;y>=60;--y)check(w.set_cell_state(64,y,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)),"supported stem");
 check(ticks(w,32).visited_cells==0,"mature structure did not sleep");w.set(64,90,Material::Empty);ticks(w,80);
 for(int y=89;y>=60;--y)check(!mf::is_flora(w.stored_material(64,y)),"severed descendant remained living");
 check(mf::is_flora(w.stored_material(64,91)),"cut killed attached lower tissue");
 for(int y=89;y>=60;--y)if(w.stored_material(64,y)==Material::Wood)check(w.stored_state_a(64,y)==255,"grown dead wood became free nutrient");
 World fire(config());setup(fire);check(fire.set_cell_state(64,64,Material::BroadOak,0,0),"air anchor");fire.set(65,64,Material::Lava);ticks(fire,8);check(fire.stored_material(64,64)!=Material::BroadOak,"unsupported anchor was hazard immune");
 World blocked(config());setup(blocked);rect(blocked,63,63,3,3,Material::Wall);blocked.set(64,64,Material::SpireTree);check(ticks(blocked,40).visited_cells==0,"blocked funded tree did not sleep");blocked.set(64,63,Material::Empty);ticks(blocked,8);check(blocked.stored_material(64,63)==Material::SpireTree,"edited frontier did not wake");
}
void continuation_and_workers(){
 World a(config(1)),b(config(4));setup(a,512,256);setup(b,512,256);
 for(auto* w:{&a,&b}){rect(*w,1,180,510,35,Material::PackedEarth);for(int x=32;x<490;x+=48)w->set(x,179,static_cast<Material>(167+((x/48)%31)));}
 unsigned observed=0;
 for(int i=0;i<312;++i){(void)a.tick();observed=std::max(observed,b.tick().worker_threads_observed);check(a.content_hash()==b.content_hash(),"one/four worker growth parity");}
 const auto snapshot=a.save_physical_state();auto restored=World::restore_physical_state(config(),snapshot);
 for(int i=0;i<128;++i){(void)a.tick();(void)restored->tick();check(a.content_hash()==restored->content_hash(),"save/reload continuation");}
 std::cout<<"MEGA_REPLAY bytes="<<snapshot.size()<<" workers_observed="<<observed<<'\n';
}
void aquatic_conservation(){
 World w(config());setup(w);rect(w,1,128,254,1,Material::Wall);rect(w,40,110,160,18,Material::Water);w.set(100,127,Material::GiantKelp);w.set(101,127,Material::Empty);const auto q=water(w);for(int i=0;i<256;++i){(void)w.tick();check(water(w)==q,"aquatic growth lost exact Water");}
 World full(config());setup(full);rect(full,62,62,5,5,Material::Wall);rect(full,63,63,3,3,Material::Water);full.set(64,64,Material::GiantKelp);const auto fixed=water(full);ticks(full,40);check(count(full,Material::GiantKelp)==1,"sealed full pool admitted growth");check(water(full)==fixed,"sealed pool changed Water quantity");
}
void coordinate_boundaries(){
 // Exercise cached local reads across negative coordinates, chunk boundaries
 // and non-power-of-two storage. The verification build also compares every
 // interior tuple with the ordinary visible World accessors at runtime.
 for(const int chunk_size:{32,48,128}){
  auto one=config(1),four=config(4);one.chunk_size=chunk_size;four.chunk_size=chunk_size;
  one.activity_block_size=16;four.activity_block_size=16;
  one.scheduling_core_size=16;four.scheduling_core_size=16;
  World a(one),b(four);
  for(auto* w:{&a,&b}){
   w->reserve_region({-192,-128,384,256});w->set_simulation_region(RectI64{-192,-128,384,256});
   rect(*w,-192,-128,384,1,Material::Wall);rect(*w,-192,127,384,1,Material::Wall);
   rect(*w,-192,-128,1,256,Material::Wall);rect(*w,191,-128,1,256,Material::Wall);
   rect(*w,-176,24,352,32,Material::PackedEarth);
   for(unsigned i=0;i<31;++i){
    const int x=-170+static_cast<int>(i)*11;const auto m=static_cast<Material>(167U+i);
    w->set(x,23,m);
    if(m==Material::MarshReed||mf::is_aquatic(m))
     w->set(x+1,23,Material::Water);
   }
  }
  for(unsigned i=0;i<96;++i){(void)a.tick();(void)b.tick();check(a.content_hash()==b.content_hash(),"signed/chunk-boundary worker parity");}
  auto restored=World::restore_physical_state(one,a.save_physical_state());
  for(unsigned i=0;i<16;++i){(void)a.tick();(void)restored->tick();check(a.content_hash()==restored->content_hash(),"signed/chunk-boundary restore parity");}
 }
}
}
int main(int argc,char**argv){try{std::filesystem::path output;if(argc>1)output=argv[1];support_and_hazards();continuation_and_workers();aquatic_conservation();coordinate_boundaries();paid_growth(output);std::cout<<"MEGAFLORA PASS checks="<<checks<<'\n';return 0;}catch(const std::exception&e){std::cerr<<"MEGAFLORA FAIL checks="<<checks<<" reason="<<e.what()<<'\n';return 1;}}
