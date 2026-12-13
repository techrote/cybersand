#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/megaflora_woody.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

// Paired authored-start experiment. Both arms use identical source/seed geometry;
// the optional reserve changes finite substrate resources, never growth laws.
namespace {
using namespace cybersand;
namespace mf=cybersand::megaflora;
struct Rect {int x,y,w,h,id;};
struct Seed {int x,y;};
struct Recipe {int width{},height{};std::vector<Rect> edits;std::vector<Seed> redwoods;};
void require(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
Recipe read(const char* path){
 std::ifstream in(path);Recipe r;unsigned count=0;in>>r.width>>r.height>>count;
 require(bool(in)&&r.width==2048&&r.height==1024&&count<=32768,"reserve recipe dimensions/capacity");
 for(unsigned i=0;i<count;++i){Rect e{};in>>e.x>>e.y>>e.w>>e.h>>e.id;
  require(bool(in)&&e.x>=0&&e.y>=0&&e.w>0&&e.h>0&&e.x+e.w<=r.width&&e.y+e.h<=r.height&&e.id>=0&&e.id<=197&&e.id!=10,"reserve rectangle admission");
  r.edits.push_back(e);if(e.id==186){require(e.w==1&&e.h==1,"only ordinary Redwood seeds");r.redwoods.push_back({e.x,e.y});}}
 std::string tail;require(!(in>>tail)&&r.redwoods.size()==8,"eight original seeds and no trailing recipe");
 std::sort(r.redwoods.begin(),r.redwoods.end(),[](auto a,auto b){return a.x<b.x;});return r;
}
struct Census {
 std::array<std::uint64_t,31> species{};
 std::array<std::uint64_t,8> roles{},redwood_roles{},redwood_energy{},upper_wood{},upper_leaf{};
 std::uint64_t potential{},nano_feed{},packed_earth{},waste{},stored_credit{},water{},open_leaves{},unfunded_leaves{};
};
Census census(const World& w,const Recipe& r){
 Census c;
 for(int y=0;y<r.height;++y)for(int x=0;x<r.width;++x){
  const auto m=w.stored_material(x,y);const auto a=w.stored_state_a(x,y);
  if(m==Material::NanoFeed){++c.nano_feed;c.potential+=200;}
  else if(m==Material::NutrientVein)c.potential+=a;
  else c.potential+=mf::soil_credit(m);
  c.packed_earth+=m==Material::PackedEarth;c.waste+=m==Material::NanoWaste;
  if(m==Material::Water)c.water+=a;
  if(!mf::is_flora(m))continue;
  const auto b=w.stored_state_b(x,y),energy=mf::energy(a);const auto role=mf::role(b);
  ++c.species[static_cast<unsigned>(m)-167U];++c.roles[static_cast<unsigned>(role)];
  c.stored_credit+=energy;c.potential+=1U+energy;
  if(m!=Material::GiantRedwood)continue;
  ++c.redwood_roles[static_cast<unsigned>(role)];c.redwood_energy[static_cast<unsigned>(role)]+=energy;
  unsigned region=0;while(region+1U<r.redwoods.size()&&x>(r.redwoods[region].x+r.redwoods[region+1].x)/2)++region;
  if(y<r.redwoods[region].y-400){c.upper_leaf[region]+=role==mf::Role::Foliage;
   c.upper_wood[region]+=role==mf::Role::Stem||role==mf::Role::Branch||role==mf::Role::Twig;}
  if(role==mf::Role::Foliage&&mf::phase(b)<3U){
   mf::Context local{};local.species=m;local.x=x;local.y=y;local.energy=energy;local.state=b;local.development=mf::development(a);
   for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)local.cells[static_cast<unsigned>((dy+1)*3+dx+1)]={w.stored_material(x+dx,y+dy),mf::energy(w.stored_state_a(x+dx,y+dy)),w.stored_state_b(x+dx,y+dy),mf::development(w.stored_state_a(x+dx,y+dy))};
   const auto plan=mf::woody_plan(local);bool open=false;
   for(unsigned i=0;i<plan.count;++i)open=open||w.stored_material(x+plan.buds[i].dx,y+plan.buds[i].dy)==Material::Empty;
   c.open_leaves+=open;c.unfunded_leaves+=open&&energy==0;
  }
 }
 return c;
}
template<std::size_t N>void array(const std::array<std::uint64_t,N>& values){std::cout<<'[';for(unsigned i=0;i<N;++i)std::cout<<(i?",":"")<<values[i];std::cout<<']';}
void report(const World& w,const Recipe& r,unsigned tick,const TickStats& s,std::uint64_t bound){
 const auto c=census(w,r);require(c.potential<=bound,"finite initial potential increased");
 std::cout<<"REDWOOD_RESERVE {\"tick\":"<<tick<<",\"initial_potential\":"<<bound<<",\"remaining_potential\":"<<c.potential
  <<",\"nano_feed\":"<<c.nano_feed<<",\"packed_earth\":"<<c.packed_earth<<",\"nano_waste\":"<<c.waste<<",\"stored_credit\":"<<c.stored_credit
  <<",\"water_quantity\":"<<c.water<<",\"redwood_open_leaf_fronts\":"<<c.open_leaves<<",\"redwood_unfunded_leaf_fronts\":"<<c.unfunded_leaves
  <<",\"active_blocks\":"<<s.active_blocks_after<<",\"visited_last\":"<<s.visited_cells<<",\"species\":";array(c.species);
 std::cout<<",\"all_roles\":";array(c.roles);std::cout<<",\"redwood_roles\":";array(c.redwood_roles);std::cout<<",\"redwood_energy_by_role\":";array(c.redwood_energy);
 std::cout<<",\"upper_wood_by_x_region\":";array(c.upper_wood);std::cout<<",\"upper_foliage_by_x_region\":";array(c.upper_leaf);
 std::cout<<",\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec<<"\"}\n";std::cout.flush();
}
void capture(const World& w,const Recipe& r,const std::filesystem::path& path){
 std::vector<std::uint8_t> rgba(static_cast<std::size_t>(r.width)*r.height*4U);w.copy_rgba({0,0,r.width,r.height},rgba,static_cast<std::size_t>(r.width)*4U);
 std::ofstream out(path,std::ios::binary);out<<"P6\n"<<r.width<<' '<<r.height<<"\n255\n";
 for(std::size_t i=0;i<rgba.size();i+=4)for(unsigned k=0;k<3;++k)out.put(static_cast<char>(rgba[i+k]));require(bool(out),"native frame write");
}
}
int main(int argc,char** argv){try{
 require(argc==5,"usage: megaflora002_woody_reserve recipe.rects ticks output workers");const auto recipe=read(argv[1]);const unsigned duration=std::stoul(argv[2]),workers=std::stoul(argv[4]);
 require(duration>0&&duration<=32768&&workers>=1&&workers<=4,"bounded paired campaign");std::filesystem::path out(argv[3]);std::filesystem::create_directories(out);
 WorldConfig cfg;cfg.worker_threads=workers;cfg.maximum_chunk_count=2048;cfg.active_chunk_capacity=2048;World w(cfg);
 w.reserve_region({0,0,recipe.width,recipe.height});w.set_simulation_region(RectI64{0,0,recipe.width,recipe.height});
 for(const auto& e:recipe.edits)for(int y=e.y;y<e.y+e.h;++y)for(int x=e.x;x<e.x+e.w;++x)w.set(x,y,static_cast<Material>(e.id));
 const auto initial=census(w,recipe).potential;TickStats s{};report(w,recipe,0,s,initial);capture(w,recipe,out/"tick-0.ppm");
 std::uint64_t visits=0,rest_visits=0;unsigned observed=0;const auto start=std::chrono::steady_clock::now();
 for(unsigned tick=1;tick<=duration;++tick){s=w.tick();visits+=s.visited_cells;observed=std::max(observed,s.worker_threads_observed);require(!w.has_failed(),"native world failed");
  if(tick%1024==0)require(census(w,recipe).potential<=initial,"finite sampled potential increased");
  if(tick==4096||tick==8192||tick==16384||tick==duration){report(w,recipe,tick,s,initial);capture(w,recipe,out/("tick-"+std::to_string(tick)+".ppm"));}}
 for(unsigned i=0;i<256;++i){s=w.tick();rest_visits+=s.visited_cells;}report(w,recipe,duration+256,s,initial);
 std::cout<<"REDWOOD_RESERVE_RESULT {\"ticks\":"<<duration<<",\"rest_ticks\":256,\"rest_visits\":"<<rest_visits<<",\"configured_workers\":"<<workers<<",\"observed_workers\":"<<observed<<",\"growth_visits\":"<<visits<<",\"elapsed_seconds\":"<<std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count()<<"}\n";return 0;
 }catch(const std::exception& e){std::cerr<<"REDWOOD_RESERVE_FAIL "<<e.what()<<'\n';return 1;}}
