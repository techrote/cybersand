#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/megaflora_woody.hpp"
#include "cybersand/megaflora_colonies.hpp"
#include "cybersand/megaflora_fungal.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/precision_storage.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <vector>

using namespace cybersand;
namespace mf=cybersand::megaflora;
namespace {
unsigned checks=0;
void require(bool value,const char* message){++checks;if(!value)throw std::runtime_error(message);}
WorldConfig config(unsigned workers=1){WorldConfig c;c.worker_threads=workers;c.parallel_job_threshold=1;c.maximum_chunk_count=64;return c;}
void prepare(World&w){w.reserve_region({0,0,256,256});w.set_simulation_region(RectI64{0,0,256,256});}
void ticks(World&w,unsigned n){for(unsigned i=0;i<n;++i){(void)w.tick();require(!w.has_failed(),"native tick failed");}}
unsigned count(const World&w,Material m){unsigned n=0;for(int y=0;y<256;++y)for(int x=0;x<256;++x)n+=w.stored_material(x,y)==m;return n;}

void representation_and_admission(){
 static_assert(sizeof(detail::PrecisionStorage)==8);
 for(unsigned id=0;id<256;++id){
  const auto m=static_cast<Material>(id);
  const auto flags=mf::contact_flags(m);
  const auto state=MaterialRules::descriptor(m).state;
  require(((flags&mf::kContactHot)!=0U)==(m==Material::Fire||m==Material::Lava||m==Material::Spark||m==Material::MoltenGlass),"contact heat projection changed");
  require(((flags&mf::kContactChemical)!=0U)==(m==Material::Acid||m==Material::ToxicSludge),"contact chemical projection changed");
  require(((flags&mf::kContactWet)!=0U)==mf::wet(m),"contact wet projection changed");
  require(((flags&mf::kContactInhibited)!=0U)==(m==Material::InhibitorCell),"contact inhibitor projection changed");
  require(((flags&mf::kContactSupport)!=0U)==(!mf::is_flora(m)&&m!=Material::Empty&&m!=Material::Dust&&
   (state==MaterialState::Solid||state==MaterialState::Powder)),"contact attachment descriptor projection changed");
  require(((flags&mf::kContactFlora)!=0U)==mf::is_flora(m),"contact flora projection changed");
  require(((flags&mf::kContactWoody)!=0U)==mf::is_woody(m),"contact woody projection changed");
 }
 // Exact direction mapping includes the historical zero return for invalid
 // offsets; signed endpoints must not overflow the compact lookup index.
 for(int dy=-4;dy<=4;++dy)for(int dx=-4;dx<=4;++dx){
  unsigned expected=0;
  for(unsigned d=0;d<8;++d)if(mf::kDx[d]==dx&&mf::kDy[d]==dy)expected=d;
  require(mf::direction(dx,dy)==expected,"compact direction mapping changed");
 }
 for(int outside:{std::numeric_limits<int>::min(),std::numeric_limits<int>::max()})
  for(int other:{-1,0,1}){
   require(mf::direction(outside,other)==0,"invalid direction x escaped fallback");
   require(mf::direction(other,outside)==0,"invalid direction y escaped fallback");
  }
 for(unsigned credit:{0U,1U,16U,127U,255U})for(unsigned development:{0U,1U,127U,255U}){
  require(mf::energy(mf::pack(credit,development))==credit,"development contaminated nutrient byte");
  require(mf::development(mf::pack(credit,development))==development,"nutrient contaminated development byte");
 }
 World w(config());prepare(w);
 for(unsigned id=167;id<=197;++id){
  const int x=20+static_cast<int>(id-167U)*7;
  require(w.set_cell_state(x,64,static_cast<Material>(id),65535,mf::encode(mf::Role::Foliage,4,3)),"flora full existing register rejected");
  require(w.stored_state_a(x,64)==65535,"flora full register truncated");
 }
 const auto before=w.content_hash();
 for(const auto m:{Material::Sand,Material::Wood,Material::PackedEarth,Material::NanoFeed,Material::NutrientVein}){
  bool refused=false;try{(void)w.set_cell_state(8,8,m,256,0);}catch(const std::invalid_argument&){refused=true;}
  require(refused,"unrelated material gained expanded state");
  require(w.content_hash()==before,"refused state mutated World");
 }
 auto restored=World::restore_physical_state(config(),w.save_physical_state());
 require(restored->content_hash()==before,"full botanical register lost in physical snapshot");
 for(unsigned i=0;i<32;++i){(void)w.tick();(void)restored->tick();require(w.content_hash()==restored->content_hash(),"development physical continuation diverged");}
}

void terminal_plan_projection(){
 // Every state byte and all species, with varying extent, energy, coordinates
 // and neighbourhoods. Classification is allowed only when the authoritative
 // planner cannot make a proposal and no independent root/anchor path exists.
 constexpr std::array<Material,12> neighbours{Material::Empty,Material::Wall,
  Material::PackedEarth,Material::Water,Material::Acid,Material::Fire,
  Material::NanoFeed,Material::NutrientVein,Material::Wood,Material::BroadOak,
  Material::MycoNetwork,Material::HangingEpiphyte};
 unsigned terminal_cases=0;
 for(unsigned id=167;id<=197;++id)for(unsigned bits=0;bits<256;++bits)
 for(unsigned extent:{0U,1U,31U,127U,255U})for(unsigned sample=0;sample<4;++sample){
  mf::Context c;
  c.species=static_cast<Material>(id);c.state=static_cast<std::uint8_t>(bits);
  c.development=static_cast<std::uint8_t>(extent);c.energy=static_cast<std::uint8_t>(sample*85U);
  c.x=static_cast<int>(mf::hash(id,bits,extent+sample)%8192U)-4096;
  c.y=static_cast<int>(mf::hash(bits,extent,id+sample)%8192U)-4096;
  for(unsigned i=0;i<c.cells.size();++i){
   const auto h=mf::hash(c.x+i,c.y,101U+sample);
   c.cells[i]={neighbours[h%neighbours.size()],static_cast<std::uint8_t>(h),
    static_cast<std::uint8_t>(h>>8U),static_cast<std::uint8_t>(h>>16U)};
  }
  c.cells[4]={c.species,c.energy,c.state,c.development};
  if(!mf::has_terminal_growth_plan(c.species,c.state,c.development))continue;
  ++terminal_cases;
  require(mf::role(c.state)!=mf::Role::Root&&mf::role(c.state)!=mf::Role::Anchor,
   "terminal projection skipped independent attachment or root work");
  const auto plan=mf::is_woody(c.species)?mf::woody_plan(c):
   mf::is_colony(c.species)?mf::colony_plan(c):mf::fungal_plan(c);
  require(plan.count==0,"terminal projection lost an authoritative planner proposal");
 }
 require(terminal_cases>0,"terminal projection fixture exercised no terminal cases");
 for(const auto m:{Material::Empty,Material::Wood,Material::Water,Material::Wall})
  require(!mf::has_terminal_growth_plan(m,255U,0U),"nonbotanical material classified terminal");
 require(!mf::has_terminal_growth_plan(Material::BambooReed,mf::encode(mf::Role::Foliage,0,3),1),
  "phase-three developing colony foliage must remain active");
 require(!mf::has_terminal_growth_plan(Material::BroadOak,mf::encode(mf::Role::Branch,0,3),1),
  "positive-extent cambium must remain active");
}

void development_is_not_food(){
 World w(config());prepare(w);w.set(128,181,Material::Wall);
 require(w.set_cell_state(128,180,Material::GiantRedwood,mf::pack(0,255),mf::encode(mf::Role::Anchor,0,0)),"unfunded seed admission");
 ticks(w,128);
 require(count(w,Material::GiantRedwood)==1,"development alone created tissue");
 require(w.stored_state_a(128,180)==mf::pack(0,255),"development or zero credit changed without growth");
 require(w.tick().visited_cells==0,"blocked unfunded development did not sleep");
}

void host_support_and_loss(){
 World w(config());prepare(w);w.set(128,181,Material::Wall);
 require(w.set_cell_state(128,180,Material::BroadOak,0,mf::encode(mf::Role::Anchor,0,0)),"host anchor");
 for(int y=179;y>=64;--y)require(w.set_cell_state(128,y,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)),"host skeleton");
 w.set(129,72,Material::HangingEpiphyte);
 ticks(w,512);
 require(count(w,Material::HangingEpiphyte)>20,"epiphyte did not establish on live woody host");
 require(count(w,Material::BroadOak)==117,"epiphyte consumed host tissue");
 w.set(128,170,Material::Empty);
 ticks(w,512);
 require(count(w,Material::HangingEpiphyte)==0,"drape retained viability after exact host lineage died");
 require(w.stored_material(128,171)==Material::BroadOak,"host cut killed attached lower reserve");
}

// A generated cell has one direct parent. Walk all actual paths in a bounded
// specimen after differentiation; a cycle would falsely preserve severed mass.
void generated_dependency_paths(){
 for(const auto species:{Material::BroadOak,Material::GiantRedwood,Material::BanyanTree,
                         Material::FernBracken,Material::LivingLattice,Material::PrismFlora}){
  World w(config());prepare(w);
  for(int y=210;y<250;++y)for(int x=16;x<240;++x)w.set(x,y,Material::PackedEarth);
  w.set(128,209,species);ticks(w,2048);
  std::vector<std::uint8_t> colors(256U*256U,0);
  for(int sy=0;sy<256;++sy)for(int sx=0;sx<256;++sx){
   if(!mf::is_flora(w.stored_material(sx,sy)))continue;
   int x=sx,y=sy;std::vector<unsigned> path;
   for(;;){
    if(x<0||x>=256||y<0||y>=256||!mf::is_flora(w.stored_material(x,y)))break;
    const auto key=static_cast<unsigned>(y*256+x);
    if(colors[key]==2)break;
    require(colors[key]!=1,"generated structural dependency cycle");
    colors[key]=1;path.push_back(key);
    const auto bits=w.stored_state_b(x,y);
    if(mf::role(bits)==mf::Role::Anchor)break;
    const auto parent=mf::parent(bits);x+=mf::kDx[parent];y+=mf::kDy[parent];
   }
   for(const auto key:path)colors[key]=2;
  }
 }
}
}
int main(){try{
 representation_and_admission();terminal_plan_projection();development_is_not_food();host_support_and_loss();generated_dependency_paths();
 std::cout<<"MEGAFLORA002_STATE PASS checks="<<checks<<" cell_bytes="<<sizeof(detail::PrecisionStorage)<<" added_bytes=0\n";return 0;
}catch(const std::exception&e){std::cerr<<"MEGAFLORA002_STATE FAIL checks="<<checks<<" reason="<<e.what()<<'\n';return 1;}}
