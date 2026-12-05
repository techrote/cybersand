#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

// Actual native World, ordinary single-cell seeds and finite environment.
// Only declared cut/erase/feed actions edit established organisms. Native RGBA
// captures are diagnostic planes, not a substitute for the Godot app gate.
namespace {
using namespace cybersand;namespace mf=cybersand::megaflora;
unsigned checks=0;
void check(bool v,const char*why){++checks;if(!v)throw std::runtime_error(why);}
WorldConfig config(unsigned n=1){WorldConfig c;c.worker_threads=n;c.parallel_job_threshold=1;return c;}
void rect(World&w,int x,int y,int width,int height,Material m){
 for(int j=y;j<y+height;++j)for(int i=x;i<x+width;++i)w.set(i,j,m);
}
void prepare(World&w,int width=256,int height=256){
 w.reserve_region({0,0,width,height});w.set_simulation_region(RectI64{0,0,width,height});
 rect(w,0,0,width,1,Material::Wall);rect(w,0,height-1,width,1,Material::Wall);
 rect(w,0,1,1,height-2,Material::Wall);rect(w,width-1,1,1,height-2,Material::Wall);
}
struct Stats{
 std::uint64_t count=0,energy=0,water=0;std::array<std::uint64_t,8> roles{};
 int minx=8192,miny=2048,maxx=-1,maxy=-1,aminx=8192,aminy=2048,amaxx=-1,amaxy=-1;
 int width()const{return maxx<0?0:maxx-minx+1;}
 int aerial_width()const{return amaxx<0?0:amaxx-aminx+1;}
 int aerial_height()const{return amaxy<0?0:amaxy-aminy+1;}
};
Stats inspect(const World&w,Material m,int width=256,int height=256){
 Stats s;
 for(int y=0;y<height;++y)for(int x=0;x<width;++x){
  const auto material=w.stored_material(x,y);
  if(material==Material::Water)s.water+=w.stored_state_a(x,y);
  if(material!=m)continue;
  ++s.count;s.energy+=mf::energy(w.stored_state_a(x,y));
  const auto role=mf::role(w.stored_state_b(x,y));++s.roles[static_cast<unsigned>(role)];
  s.minx=std::min(s.minx,x);s.miny=std::min(s.miny,y);s.maxx=std::max(s.maxx,x);s.maxy=std::max(s.maxy,y);
  if(role==mf::Role::Root)continue;
  s.aminx=std::min(s.aminx,x);s.aminy=std::min(s.aminy,y);s.amaxx=std::max(s.amaxx,x);s.amaxy=std::max(s.amaxy,y);
 }
 return s;
}
std::uint64_t potential(const World&w,int side=256){
 std::uint64_t value=0;
 for(int y=0;y<side;++y)for(int x=0;x<side;++x){
  const auto m=w.stored_material(x,y);
  if(mf::is_flora(m))value+=1U+mf::energy(w.stored_state_a(x,y));
  value+=mf::soil_credit(m);
  if(m==Material::NanoFeed)value+=200U;
  if(m==Material::NutrientVein)value+=w.stored_state_a(x,y);
 }
 return value;
}
std::uint64_t advance(World&w,unsigned ticks){
 std::uint64_t visits=0;for(unsigned i=0;i<ticks;++i)visits+=w.tick().visited_cells;
 check(!w.has_failed(),"native colony World failed");return visits;
}
void capture(const World&w,const std::filesystem::path&dir,const std::string&name,int width=256,int height=256){
 if(dir.empty())return;
 std::filesystem::create_directories(dir);
 std::vector<std::uint8_t> rgba(static_cast<std::size_t>(width)*height*4U);
 w.copy_rgba({0,0,width,height},rgba,static_cast<std::size_t>(width)*4U);
 std::ofstream out(dir/(name+".ppm"),std::ios::binary);out<<"P6\n"<<width<<' '<<height<<"\n255\n";
 for(std::size_t i=0;i<rgba.size();i+=4U)for(unsigned c=0;c<3;++c)out.put(static_cast<char>(rgba[i+c]));
 check(bool(out),"native colony capture write failed");
 // Read-only observation after the original native pixel capture. No tick,
 // material edit, resource injection or altered native configuration is added.
 const auto physical=w.save_physical_state();
 std::ofstream saved(dir/(name+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(physical.data()),static_cast<std::streamsize>(physical.size()));
 if(!saved)throw std::runtime_error("preservation physical capture write failed");
 std::ofstream cells(dir/(name+".cells"),std::ios::binary);
 cells.write("CYMP1",5);
 for(const auto value:{width,height})for(unsigned byte=0;byte<4;++byte)cells.put(static_cast<char>((static_cast<unsigned>(value)>>(byte*8U))&255U));
 for(int y=0;y<height;++y)for(int x=0;x<width;++x){
  cells.put(static_cast<char>(w.stored_material(x,y)));
  const auto a=w.stored_state_a(x,y);cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));
  cells.put(static_cast<char>(w.stored_state_b(x,y)));
  const auto t=static_cast<std::uint16_t>(w.stored_temperature(x,y));
  cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
 }
 if(!cells)throw std::runtime_error("preservation canonical cell capture write failed");

}
void result(const char*name,const Stats&s){
 std::cout<<"MEGAFLORA_COLONY "<<name<<" cells="<<s.count<<" stored_energy="<<s.energy<<" aerial_width="<<s.aerial_width()
  <<" aerial_height="<<s.aerial_height()<<" roots="<<s.roles[1]<<" stems="<<s.roles[2]
  <<" branches="<<s.roles[3]<<" foliage="<<s.roles[5]<<" water="<<s.water<<'\n';
}
void ground_forms(const std::filesystem::path&dir){
 for(const auto m:{Material::MeadowGrass,Material::BrambleShrub,Material::CarpetMoss}){
  World w(config());prepare(w);rect(w,1,196,254,30,Material::PackedEarth);w.set(128,195,m);
  const auto initial=potential(w);
  for(unsigned i=0;i<4;++i){advance(w,256);check(potential(w)<=initial,"ground colony minted resource");}
  const auto s=inspect(w,m);result(m==Material::MeadowGrass?"grass":m==Material::BrambleShrub?"shrub":"moss",s);
  check(s.count>=128U&&s.width()>=128&&s.roles[1]!=0U,"colony failed to occupy a substantial rooted strip");
  if(m==Material::MeadowGrass)check(s.aerial_height()>=12&&s.roles[2]>=16U,"grass did not form multiple substantial blades");
  if(m==Material::BrambleShrub)check(s.roles[3]>=8U&&s.roles[5]>=32U,"bramble did not differentiate branches and foliage");
  if(m==Material::CarpetMoss)check(s.roles[5]>=256U,"moss remained a root line instead of a leafy carpet");
  check(advance(w,256)==0U,"mature dry colony did not become scheduler-quiet");
  capture(w,dir,"ground-"+std::to_string(static_cast<unsigned>(m)));
 }
}
void reed_and_fern(const std::filesystem::path&dir){
 for(const bool wet:{false,true}){
  World w(config());prepare(w);rect(w,1,196,254,30,Material::PackedEarth);w.set(128,195,Material::MarshReed);
  if(wet){w.set(129,195,Material::Water);w.set(130,195,Material::Wall);}
  const auto initial=inspect(w,Material::MarshReed);const auto budget=potential(w);advance(w,1024);
  const auto s=inspect(w,Material::MarshReed);check(s.water==initial.water,"reed changed exact Water quantity");
  check(potential(w)<=budget,"reed minted resource");
  if(wet)check(s.aerial_height()>=32&&s.roles[2]>=16U,"wet reed did not form a substantial culm");
  else check(s.count==1U,"dry reed ignored its wet germination gate");
  result(wet?"wet-reed":"dry-reed",s);capture(w,dir,wet?"wet-reed":"dry-reed");
 }
 for(const bool wet:{false,true}){
  World w(config());prepare(w);rect(w,1,197,254,1,Material::Wall);
  if(wet)rect(w,1,196,254,1,Material::Water);
  w.set(128,195,Material::FloatingFern);const auto initial=inspect(w,Material::FloatingFern);advance(w,512);
  const auto s=inspect(w,Material::FloatingFern);check(s.water==initial.water,"floating mat changed exact Water quantity");
  if(wet)check(s.count>=24U&&s.aerial_width()>=12&&s.roles[3]>=8U,"fern failed to form a supported surface mat");
  else check(s.count==1U,"fern created an unsupported airborne mat");
  result(wet?"wet-fern":"dry-fern",s);capture(w,dir,wet?"wet-fern":"dry-fern");
 }
}
void vine_severing(const std::filesystem::path&dir){
 World w(config());prepare(w);rect(w,1,220,254,25,Material::PackedEarth);
 rect(w,129,30,1,190,Material::Wall);w.set(128,219,Material::ClimbingVine);
 const auto budget=potential(w);advance(w,1024);
 const auto before=inspect(w,Material::ClimbingVine);result("attached-vine",before);
 check(before.aerial_height()>=128,"vine failed to climb a substantial real support");capture(w,dir,"vine-before-cut");
 // Keep the inherited comparison frame at 1,024 ticks. Small packets take
 // longer to fill the upper canopy, so maturity has its own declared window.
 advance(w,7168);
 const auto mature=inspect(w,Material::ClimbingVine);result("attached-vine-mature-8192",mature);
 check(mature.roles[5]>=before.roles[5],"upper vine canopy did not continue paid maturation");
 check(potential(w)<=budget,"maturing vine manufactured finite resources");
 capture(w,dir,"vine-mature-8192");
 check(advance(w,256)==0U,"mature climbing canopy did not become scheduler-quiet");
 // A complete barrier maintains the cut: immediate regrowth cannot conceal
 // unsupported upper tissue by rejoining its parent in the next tick.
 rect(w,1,120,254,3,Material::Glass);advance(w,512);
 unsigned above=0,below=0;
 for(int y=1;y<255;++y)for(int x=1;x<255;++x)
  if(w.stored_material(x,y)==Material::ClimbingVine){above+=y<120;below+=y>122;}
 check(above==0U,"severed climbing vine remained alive above a maintained cut");
 check(below!=0U,"vine severing killed its attached lower colony");capture(w,dir,"vine-after-cut");
}
void recovery(Material m,const std::filesystem::path&dir){
 World kept(config()),erased(config());
 for(auto*w:{&kept,&erased}){
  prepare(*w);rect(*w,1,196,254,30,Material::PackedEarth);w->set(128,195,m);
  if(m==Material::MarshReed){w->set(129,195,Material::Water);w->set(130,195,Material::Wall);}
  advance(*w,512);
 }
 check(kept.content_hash()==erased.content_hash(),"recovery controls did not start identically");
 // Grass is clipped through its original crown. Reed is pruned above its
 // wet crown: removing that crown lets the real Water film fill the wound,
 // and a fully occupied local neighborhood correctly refuses displacement.
 const int cut_bottom=m==Material::MarshReed?195:196;
 for(auto*w:{&kept,&erased})for(int y=1;y<cut_bottom;++y)for(int x=1;x<255;++x)
  if(w->stored_material(x,y)==m)w->set(x,y,Material::Empty);
 // Root survival and additional food are separate causes. One World keeps
 // native roots; the other loses every remaining organism before equal food.
 for(int y=cut_bottom;y<255;++y)for(int x=1;x<255;++x)
  if(erased.stored_material(x,y)==m)erased.set(x,y,Material::Empty);
 for(auto*w:{&kept,&erased})w->set(127,195,Material::NanoFeed);
 const auto initial=potential(kept);advance(kept,512);advance(erased,512);
 const auto a=inspect(kept,m),b=inspect(erased,m);
 result(m==Material::MeadowGrass?"grass-root-recovery":"reed-crown-recovery",a);
 check(a.roles[2]!=0U&&a.aerial_height()>=4,"surviving roots did not restart paid shoots");
 check(b.count==0U,"food recreated an organism after all roots were erased");
 check(potential(kept)<=initial,"root recovery minted resource beyond finite added food");
 capture(kept,dir,m==Material::MeadowGrass?"grass-recovered":"reed-recovered");
 capture(erased,dir,m==Material::MeadowGrass?"grass-roots-erased":"reed-roots-erased");
}
void waterfall(World&w){
 prepare(w,512,512);rect(w,1,468,510,30,Material::PackedEarth);rect(w,1,498,510,1,Material::Wall);
 rect(w,64,24,3,96,Material::ChemicalGlass);rect(w,445,24,3,96,Material::ChemicalGlass);
 rect(w,64,117,384,3,Material::ChemicalGlass);rect(w,67,27,378,90,Material::Water);
 for(const int x:{128,256,384}){rect(w,x,117,1,3,Material::Empty);w.set(x,467,Material::GiantKelp);}
}
void write_waterfall_recipe(const std::filesystem::path&dir){
 if(dir.empty())return;
 const std::vector<std::array<int,5>> rows{
  {0,0,512,1,1},{0,511,512,1,1},{0,1,1,510,1},{511,1,1,510,1},
  {1,468,510,30,56},{1,498,510,1,1},{64,24,3,96,71},{445,24,3,96,71},
  {64,117,384,3,71},{67,27,378,90,3},
  {128,117,1,3,0},{128,467,1,1,178},{256,117,1,3,0},{256,467,1,1,178},
  {384,117,1,3,0},{384,467,1,1,178}};
 std::ofstream out(dir/"finite-waterfall.rects");out<<512<<' '<<512<<' '<<rows.size()<<'\n';
 for(const auto&r:rows)out<<r[0]<<' '<<r[1]<<' '<<r[2]<<' '<<r[3]<<' '<<r[4]<<'\n';
 check(bool(out),"wet habitat recipe write failed");
}
void kelp_habitats(const std::filesystem::path&dir){
 World dry(config());prepare(dry);rect(dry,1,196,254,30,Material::PackedEarth);dry.set(128,195,Material::GiantKelp);
 advance(dry,512);check(inspect(dry,Material::GiantKelp).count==1U,"dry kelp seed formed an aerial tree");
 World shallow(config());prepare(shallow);rect(shallow,1,197,254,1,Material::Wall);
 rect(shallow,1,196,254,1,Material::Water);shallow.set(128,195,Material::GiantKelp);
 const auto shallow_water=inspect(shallow,Material::GiantKelp).water;advance(shallow,1024);
 const auto short_form=inspect(shallow,Material::GiantKelp);result("shallow-kelp",short_form);
 check(short_form.aerial_height()<=9,"shallow-water kelp escaped into tall dry air");
 check(short_form.water==shallow_water,"shallow kelp changed exact Water quantity");capture(shallow,dir,"kelp-shallow-control");
 World full(config());prepare(full);rect(full,62,62,5,5,Material::Glass);rect(full,63,63,3,3,Material::Water);
 full.set(64,64,Material::GiantKelp);const auto full_water=inspect(full,Material::GiantKelp).water;advance(full,256);
 const auto fixed=inspect(full,Material::GiantKelp);
 check(fixed.count==1U&&fixed.water==full_water,"filled kelp control manufactured a displacement vacancy");
 capture(full,dir,"kelp-full-control");
 World one(config(1)),four(config(4));waterfall(one);waterfall(four);write_waterfall_recipe(dir);
 const auto initial=inspect(one,Material::GiantKelp,512,512);capture(one,dir,"kelp-waterfall-before",512,512);
 unsigned workers=0;
 for(unsigned i=0;i<2048;++i){const auto a=one.tick();const auto b=four.tick();(void)a;workers=std::max(workers,b.worker_threads_observed);}
 const auto grown=inspect(one,Material::GiantKelp,512,512);result("stream-fed-kelp",grown);
 check(!one.has_failed()&&!four.has_failed(),"native wet habitat World failed");
 check(grown.aerial_height()>=256&&grown.roles[3]>=32U&&grown.roles[5]>=32U,
  "finite Water streams did not produce tall differentiated kelp");
 check(grown.water==initial.water&&inspect(four,Material::GiantKelp,512,512).water==initial.water,
  "stream-fed kelp changed exact Water quantity");
 check(one.physical_state_hash()==four.physical_state_hash(),"stream-fed kelp differs between one and four workers");
 check(workers>=2U,"parallel aquatic qualification observed no parallel participation");
 capture(one,dir,"kelp-waterfall-mature",512,512);
 const auto saved=one.save_physical_state();auto loaded=World::restore_physical_state(config(),saved);
 check(bool(loaded),"wet habitat save failed to restore");
 for(unsigned i=0;i<128;++i){const auto a=one.tick();const auto b=loaded->tick();(void)a;(void)b;}
 check(one.physical_state_hash()==loaded->physical_state_hash(),"wet habitat continuation changed after reload");
 std::cout<<"MEGAFLORA_COLONY_WET_REPLAY bytes="<<saved.size()<<" workers_observed="<<workers<<'\n';
}
void renaissance_ground(const std::filesystem::path&dir){
 for(const auto m:{Material::FernBracken,Material::BambooReed}){
  World one(config(1)),four(config(4));
  for(auto*w:{&one,&four}){
   prepare(*w,512,512);rect(*w,1,448,510,48,Material::PackedEarth);
   w->set(128,447,m);w->set(384,447,m);
  }
  const auto budget=potential(one,512);
  const auto name=m==Material::FernBracken?"fern-bracken":"bamboo-reed";
  capture(one,dir,std::string(name)+"-start",512,512);
  unsigned observed=0;
  for(unsigned tick=1;tick<=3072;++tick){
   const auto a=one.tick();const auto b=four.tick();(void)a;
   observed=std::max(observed,b.worker_threads_observed);
   if(tick==128U||tick==512U||tick==3072U)
    capture(one,dir,std::string(name)+"-"+std::to_string(tick),512,512);
  }
  check(!one.has_failed()&&!four.has_failed(),"new rooted colony failed native execution");
  const auto s=inspect(one,m,512,512);result(name,s);
  check(s.count>=512U&&s.roles[1]>=128U&&s.roles[5]>=64U,"new rooted family lacks substantial real anatomy");
  check(s.aerial_height()>=(m==Material::FernBracken?64:128),"new rooted family did not reach its developmental scale");
  if(m==Material::BambooReed)check(s.roles[7]>=128U,"bamboo has no physical culm sheath mass");
  check(potential(one,512)<=budget,"development counter was counted as growth fuel");
  check(one.physical_state_hash()==four.physical_state_hash(),"new colony differs across worker counts");
  check(observed>=2U,"new colony worker comparison had no parallel work");
  const auto saved=one.save_physical_state();auto loaded=World::restore_physical_state(config(),saved);
  check(bool(loaded),"high-byte colony continuation failed to restore");
  std::uint64_t visits=0;
  for(unsigned tick=0;tick<256U;++tick){visits+=one.tick().visited_cells;const auto a=loaded->tick();(void)a;}
  check(one.physical_state_hash()==loaded->physical_state_hash(),"development byte changed during continuation");
  check(visits==0U,"mature new rooted colony did not become scheduler quiet");
  std::cout<<"MEGAFLORA_COLONY_RENAISSANCE "<<name<<" workers="<<observed<<" saved_bytes="<<saved.size()<<" rest_visits="<<visits<<'\n';
 }
}
void renaissance_surface_and_hanging(const std::filesystem::path&dir){
 World lily(config());prepare(lily,512,512);
 rect(lily,1,425,510,1,Material::Wall);rect(lily,1,420,510,5,Material::Water);
 lily.set(256,419,Material::WaterLily);lily.set(255,419,Material::NanoFeed);
 const auto wet=inspect(lily,Material::WaterLily,512,512).water,budget=potential(lily,512);
 capture(lily,dir,"water-lily-start",512,512);advance(lily,2048);
 const auto pads=inspect(lily,Material::WaterLily,512,512);result("water-lily",pads);
 capture(lily,dir,"water-lily-2048",512,512);
 check(pads.roles[5]>=24U&&pads.aerial_width()>=24,"water lily did not make a broad surface pad colony");
 check(pads.water==wet,"water lily changed exact Water quantity");
 check(potential(lily,512)<=budget,"water lily manufactured finite nutrients");
 World hanging(config());prepare(hanging,512,512);
 rect(hanging,160,78,192,2,Material::Wood);
 hanging.set(256,80,Material::HangingEpiphyte);
 hanging.set(255,80,Material::NanoFeed);hanging.set(257,80,Material::NanoFeed);
 const auto hanging_budget=potential(hanging,512);
 capture(hanging,dir,"epiphyte-start",512,512);advance(hanging,2048);
 const auto drape=inspect(hanging,Material::HangingEpiphyte,512,512);result("hanging-epiphyte",drape);
 check(drape.count>=128U&&drape.roles[5]>=32U&&drape.aerial_height()>=40,"epiphyte did not produce a substantial real drape");
 check(potential(hanging,512)<=hanging_budget,"epiphyte created energy from its host");
 unsigned host=0;for(int y=78;y<80;++y)for(int x=160;x<352;++x)host+=hanging.stored_material(x,y)==Material::Wood;
 check(host==384U,"epiphyte consumed the structural host");
 capture(hanging,dir,"epiphyte-2048",512,512);
 rect(hanging,1,120,510,3,Material::Glass);advance(hanging,512);
 unsigned below=0,above=0;
 for(int y=1;y<511;++y)for(int x=1;x<511;++x)if(hanging.stored_material(x,y)==Material::HangingEpiphyte){above+=y<120;below+=y>122;}
 check(below==0U&&above!=0U,"epiphyte severing failed directed structural dependence");
 capture(hanging,dir,"epiphyte-cut",512,512);

 World humus(config());prepare(humus,512,512);
 rect(humus,180,76,152,4,Material::Wood);rect(humus,240,77,33,3,Material::PackedEarth);
 humus.set(256,80,Material::HangingEpiphyte);
 const auto humus_budget=potential(humus,512);advance(humus,3072);
 const auto long_drape=inspect(humus,Material::HangingEpiphyte,512,512);result("humus-fed-epiphyte",long_drape);
 capture(humus,dir,"epiphyte-humus-3072",512,512);
 check(long_drape.roles[1]>=16U&&long_drape.count>=2048U&&long_drape.roles[5]>=1000U&&
  long_drape.aerial_height()>=192&&long_drape.aerial_height()<=400,
  "real finite humus did not fund a substantial hanging organism");
 check(potential(humus,512)<=humus_budget,"epiphyte holdfast manufactured nutrient potential");
 check(advance(humus,256)==0U,"mature humus-fed epiphyte did not rest");
}

}
int main(int argc,char**argv){
 try{
  std::filesystem::path dir;if(argc>1){dir=argv[1];std::filesystem::create_directories(dir);}
  const std::string group=argc>2?argv[2]:"";
  check(group.empty()||group=="ground"||group=="wet"||group=="vine"||group=="recovery"||
    group=="kelp"||group=="renaissance-ground"||group=="surface-hanging","unknown colony test group");
  if(group.empty()||group=="ground")ground_forms(dir);
  if(group.empty()||group=="wet")reed_and_fern(dir);
  if(group.empty()||group=="vine")vine_severing(dir);
  if(group.empty()||group=="recovery"){recovery(Material::MeadowGrass,dir);recovery(Material::MarshReed,dir);}
  if(group.empty()||group=="kelp")kelp_habitats(dir);
  if(group.empty()||group=="renaissance-ground")renaissance_ground(dir);
  if(group.empty()||group=="surface-hanging")renaissance_surface_and_hanging(dir);
  std::cout<<"MEGAFLORA_COLONIES PASS checks="<<checks<<'\n';return 0;
 }catch(const std::exception&e){std::cerr<<"MEGAFLORA_COLONIES FAIL checks="<<checks<<" reason="<<e.what()<<'\n';return 1;}
}
