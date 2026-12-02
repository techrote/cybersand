// Diagnostic copy of the retained scale driver. This apparatus reports optional
// internal work and is never the byte-frozen diagnostics-off acceptance driver.
#if !defined(CYBERSAND_NATIVE_WORK_PROFILE)
#error This diagnostic driver requires CYBERSAND_NATIVE_WORK_PROFILE in every translation unit.
#endif

#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/megaflora_woody.hpp"
#include "cybersand/megaflora_colonies.hpp"
#include "cybersand/megaflora_fungal.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <vector>

// Actual native World workload. Seeds and finite environment are painted once.
// The one later edit is the recorded cut in cut-recovery. Snapshot census,
// captures, hashes, CSV and replay never enter the native tick timer.
// Energy does NOT encode dormancy. Exact per-cell sleep/wakeup counters are
// unavailable and remain null; scheduler observations are separate.
namespace {
using namespace cybersand;
namespace mf=cybersand::megaflora;
using Clock=std::chrono::steady_clock;
constexpr std::array<const char*,31> kNames{
 "broad-oak","spire-tree","blue-conifer","drywood-tree","mangrove-tree","lattice-tree",
 "meadow-grass","marsh-reed","bramble-shrub","climbing-vine","carpet-moss","giant-kelp",
 "floating-fern","myco-network","tower-fungus","fan-coral","prism-flora","weave-flora","lantern-bloom",
 "giant-redwood","banyan-tree","weeping-willow","umbrella-acacia","fern-bracken","bamboo-reed",
 "water-lily","hanging-epiphyte","shelf-fungus","puffball-colony","spiral-coral","living-lattice"};
struct Options {
 std::filesystem::path output;
 std::string selected,source_label="unrecorded",profile="all";
 unsigned workers=1; double seconds=20.0; bool captures=true,observe_wakes=false;
};
struct Case {
 std::string name,kind;
 int width=1024,height=1024,scale=0;
 unsigned ticks=2048,cut_tick=0;
 Material species=Material::BroadOak; bool replay=false;
};
struct Row {int x,y,w,h;Material material;};
struct Bounds {
 int minx=std::numeric_limits<int>::max(),miny=std::numeric_limits<int>::max(),maxx=-1,maxy=-1;
 void add(int x,int y){minx=std::min(minx,x);miny=std::min(miny,y);maxx=std::max(maxx,x);maxy=std::max(maxy,y);}
 int width()const{return maxx<0?0:maxx-minx+1;}
 int height()const{return maxy<0?0:maxy-miny+1;}
};
struct Census {
 std::array<std::uint64_t,31> species{}; std::array<std::uint64_t,8> roles{};
 std::array<Bounds,31> bounds{}; Bounds all,aerial,roots;
 std::uint64_t flora=0,funded=0,energy=0,water=0,soil_potential=0,feed_potential=0;
 std::uint64_t planned_cells=0,frontier_cells=0,frontier_ports=0,funded_frontier_cells=0;
 std::uint64_t aquatic_frontier_ports=0,root_frontier_ports=0,inhibited_cells=0;
 std::uint64_t raw_frontier_ports=0,relay_sources=0,resource_contacts=0;
};
void require(bool condition,const char* reason){if(!condition)throw std::runtime_error(reason);}
std::uint64_t physics_count(const World&w,PhysicsEvent event){
 const auto* totals=w.physics_diagnostics();
 if(totals==nullptr)return 0;
 require(totals->overflow==0,"physics observation overflow; wake counts incomplete");
 std::uint64_t count=0;
 for(const auto&entry:totals->entries)
  if((entry.key>>24U)==static_cast<unsigned>(event))count+=entry.count;
 return count;
}
std::uint64_t nanos(Clock::time_point a,Clock::time_point b){
 return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(b-a).count());
}
bool safe_label(const std::string&v){
 return !v.empty()&&std::all_of(v.begin(),v.end(),[](unsigned char c){
  return (c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='-'||c=='_'||c=='.';
 });
}
Options parse(int argc,char**argv){
 require(argc>=2,"usage: megaflora_scale output-directory [--workers N] [--case NAME] [--profile all|specimen|landscape|stress|botanical] [--seconds N] [--source-label LABEL] [--no-captures] [--observe-wakes]");
 Options o;o.output=argv[1];
 for(int i=2;i<argc;++i){
  const std::string flag=argv[i];
  if(flag=="--no-captures"){o.captures=false;continue;}
  if(flag=="--observe-wakes"){o.observe_wakes=true;continue;}
  require(i+1<argc,"option requires a value");const std::string value=argv[++i];
  if(flag=="--workers")o.workers=static_cast<unsigned>(std::stoul(value));
  else if(flag=="--case")o.selected=value;
  else if(flag=="--profile")o.profile=value;
  else if(flag=="--seconds")o.seconds=std::stod(value);
  else if(flag=="--source-label")o.source_label=value;
  else throw std::runtime_error("unknown option: "+flag);
 }
 require(o.workers>=1&&o.workers<=16,"workers must be 1..16");
 require(std::isfinite(o.seconds)&&o.seconds>=0.25&&o.seconds<=600,"native seconds per case must be 0.25..600");
 require(safe_label(o.source_label),"source label must be a simple identifier");
 require(o.profile=="all"||o.profile=="specimen"||o.profile=="landscape"||o.profile=="stress"||o.profile=="botanical","invalid profile");
 return o;
}
std::vector<Case> cases(){
 std::vector<Case> out;
 // Scale is a nominal tier, not literal vertical clearance, an asserted
 // organism size or a changed physiology parameter. Placement includes a
 // 32-row ground margin; exact clearance and species extents are reported.
 for(const auto m:{Material::BroadOak,Material::SpireTree,Material::BrambleShrub,
                    Material::MarshReed,Material::TowerFungus,Material::WeaveFlora})
  for(const int s:{64,128,256,512})
   out.push_back({"specimen-"+std::string(kNames[static_cast<unsigned>(m)-167U])+"-"+std::to_string(s),
                  "specimen",2*s+64,std::max(256,s+96),s,2048,0,m,false});
 out.push_back({"isolated-2048x1024","isolated",2048,1024,0,2048,0,Material::SpireTree,false});
 out.push_back({"grove-2048x1024","grove",2048,1024,0,2048,0,Material::BroadOak,true});
 out.push_back({"forest-2048x1024","forest",2048,1024,0,2048,0,Material::BroadOak,false});
 out.push_back({"wetland-2048x1024","wetland",2048,1024,0,2048,0,Material::MarshReed,false});
 out.push_back({"colony-front-2048x1024","colony-front",2048,1024,0,2048,0,Material::MeadowGrass,false});
 out.push_back({"wide-forest-8192x1024","forest",8192,1024,0,2048,0,Material::BroadOak,false});
 out.push_back({"wide-colony-front-8192x1024","colony-front",8192,1024,0,2048,0,Material::MeadowGrass,false});
 out.push_back({"long-run-2048x1024","long-run",2048,1024,0,8192,0,Material::BroadOak,true});
 out.push_back({"dense-front-2048x1024","dense-front",2048,1024,0,4096,0,Material::MeadowGrass,false});
 out.push_back({"cut-recovery-2048x1024","cut-recovery",2048,1024,0,4096,1024,Material::BroadOak,true});
 out.push_back({"rested-cut-recovery-2048x1024","rested-cut-recovery",2048,1024,0,16384,8192,Material::BroadOak,true});
 for(const auto extent:std::array<std::array<int,2>,6>{{{512,512},{1024,512},{1024,1024},{2048,1024},{4096,1024},{8192,1024}}}){
  const auto suffix=std::to_string(extent[0])+"x"+std::to_string(extent[1]);
  out.push_back({"botanical-monument-"+suffix,"botanical-monument",extent[0],extent[1],0,32768,0,Material::GiantRedwood,false});
  out.push_back({"botanical-forest-"+suffix,"botanical-forest",extent[0],extent[1],0,32768,0,Material::BroadOak,false});
  out.push_back({"botanical-fungal-"+suffix,"botanical-fungal",extent[0],extent[1],0,8192,0,Material::MycoNetwork,false});
 }
 // Retain the historical 8192-tick pre-cut requirement above. This additional
 // declared window measures slower monumental maturity without relabelling a
 // failed historical window or calling active tissue dormant.
 out.push_back({"botanical-rested-cut-recovery-2048x1024","rested-cut-recovery",2048,1024,0,49152,32768,Material::BroadOak,true});
 return out;
}
bool stress(const Case&c){return c.kind=="long-run"||c.kind=="dense-front"||c.kind=="cut-recovery"||c.kind=="rested-cut-recovery";}
WorldConfig config(const Options&o){
 WorldConfig cfg;cfg.worker_threads=o.workers;
 cfg.physics_diagnostics.enabled=o.observe_wakes;
 cfg.maximum_chunk_count=2048;cfg.active_chunk_capacity=2048;cfg.active_core_capacity=8192;
 return cfg;
}
void paint(World&w,std::vector<Row>&rows,int x,int y,int width,int height,Material m){
 require(width>0&&height>0,"invalid benchmark rectangle");rows.push_back({x,y,width,height,m});
 for(int j=y;j<y+height;++j)for(int i=x;i<x+width;++i)w.set(i,j,m);
}
std::vector<Row> seed_environment(World&w,const Case&c){
 std::vector<Row> rows;
 auto fill=[&](int x,int y,int width,int height,Material m){paint(w,rows,x,y,width,height,m);};
 auto seed=[&](int x,int y,Material m){fill(x,y,1,1,m);};
 fill(0,0,c.width,1,Material::Wall);fill(0,c.height-1,c.width,1,Material::Wall);
 fill(0,1,1,c.height-2,Material::Wall);fill(c.width-1,1,1,c.height-2,Material::Wall);
 const bool botanical=c.kind.starts_with("botanical-");
 const int ground=botanical?c.height-176:(c.scale?c.scale+32:800);
 const int depth=botanical?160:32;
 fill(1,ground,c.width-2,depth,Material::PackedEarth);fill(1,ground+depth,c.width-2,1,Material::Wall);
 // Finite stores are present in the exact ordinary-paint recipe artifact.
 for(int x=8;x<c.width-8;x+=16)seed(x,ground+2,Material::NutrientVein);
 if(botanical){
  if(c.kind=="botanical-monument")seed(c.width/2,ground-1,Material::GiantRedwood);
  else if(c.kind=="botanical-fungal"){
   for(int x=96;x<c.width-80;x+=384){seed(x,ground-1,Material::MycoNetwork);seed(x+64,ground-1,Material::TowerFungus);}
  }else{
   constexpr std::array<Material,6> trees{Material::GiantRedwood,Material::BanyanTree,Material::BroadOak,Material::WeepingWillow,Material::BlueConifer,Material::UmbrellaAcacia};
   for(int x=128;x<c.width-80;x+=256){
    // Real raised catchments separate slow tree leaders from fast understory.
    fill(x-42,ground-20,84,20,Material::PackedEarth);
    seed(x,ground-21,trees[static_cast<unsigned>(x/256)%trees.size()]);
    seed(x+104,ground-1,(x/256)%2?Material::FernBracken:Material::BrambleShrub);
    seed(x-88,ground-1,Material::CarpetMoss);
   }
  }
 }else if(c.kind=="specimen"){
  const int x=c.width/2;
  if(c.species==Material::MarshReed){
   fill(x-12,ground-1,25,1,Material::Water);seed(x,ground-1,c.species);
  }else{
   seed(x,ground-1,c.species);
   if(c.species==Material::TowerFungus){seed(x-1,ground-1,Material::Wood);seed(x+1,ground-1,Material::Wood);}
   if(c.species==Material::WeaveFlora)seed(x+1,ground-1,Material::NanoFeed);
  }
 }else if(c.kind=="isolated")seed(c.width/2,ground-1,c.species);
 else if(c.kind=="wetland"){
  // Shallow surface Water permits real displacement. Full sealed pools have
  // their own refusal control in test_megaflora; no Water is deleted here.
  fill(1,ground-1,c.width-2,1,Material::Water);
  for(int x=16;x<c.width-16;x+=32){
   const auto m=static_cast<Material>(x%128==16?171:x%128==48?174:x%128==80?178:179);
   seed(x,m==Material::FloatingFern?ground-2:ground-1,m);
  }
 }else if(c.kind=="colony-front"||c.kind=="dense-front"){
  const int step=c.kind=="dense-front"?2:48;
  for(int x=8;x<c.width-8;x+=step){
   constexpr std::array<Material,4> species{Material::MeadowGrass,Material::BrambleShrub,Material::CarpetMoss,Material::ClimbingVine};
   seed(x,ground-1,species[static_cast<unsigned>(x/step)%species.size()]);
  }
  for(int x=96;x<c.width-32;x+=256)fill(x,ground-96,2,96,Material::Stone);
 }else{
  const int spacing=c.kind=="grove"?192:64;
  for(int x=48;x<c.width-32;x+=spacing){
   seed(x,ground-1,static_cast<Material>(167+(x/spacing)%6));
   if(c.kind!="grove")seed(x+24,ground-1,Material::MeadowGrass);
  }
 }
 return rows;
}
void write_recipe(const std::filesystem::path&path,const Case&c,const std::vector<Row>&rows){
 std::ofstream out(path);out<<c.width<<' '<<c.height<<' '<<rows.size()<<'\n';
 for(const auto&r:rows)out<<r.x<<' '<<r.y<<' '<<r.w<<' '<<r.h<<' '<<static_cast<unsigned>(r.material)<<'\n';
 require(bool(out),"recipe write failed");
}
mf::Plan planned(const mf::Context&ctx){
 if(mf::is_woody(ctx.species))return mf::woody_plan(ctx);
 if(mf::is_colony(ctx.species))return mf::colony_plan(ctx);
 return mf::fungal_plan(ctx);
}
Census census(const World&w,const Case&c){
 Census out;
 for(int y=0;y<c.height;++y)for(int x=0;x<c.width;++x){
  const auto m=w.stored_material(x,y);const auto a=w.stored_state_a(x,y);
  if(m==Material::Water)out.water+=a;
  out.soil_potential+=mf::soil_credit(m);
  if(m==Material::NanoFeed)out.feed_potential+=192;
  if(m==Material::NutrientVein)out.feed_potential+=a;
  if(!mf::is_flora(m))continue;
  const auto b=w.stored_state_b(x,y);const auto role=mf::role(b);
  ++out.flora;++out.species[static_cast<unsigned>(m)-167U];++out.roles[static_cast<unsigned>(role)];
  out.bounds[static_cast<unsigned>(m)-167U].add(x,y);out.all.add(x,y);
  (role==mf::Role::Root?out.roots:out.aerial).add(x,y);
  out.funded+=mf::energy(a)!=0U;out.energy+=mf::energy(a);
  mf::Context ctx;ctx.species=m;ctx.x=x;ctx.y=y;ctx.energy=mf::energy(a);ctx.development=mf::development(a);
  ctx.state=role==mf::Role::Anchor?mf::encode(role,0,mf::phase(b)):b;
  bool inhibited=false,empty_neighbour=false,resource=false;
  for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
   auto&n=ctx.cells[static_cast<std::size_t>((dy+1)*3+dx+1)];
   n.material=w.stored_material(x+dx,y+dy);n.energy=mf::energy(w.stored_state_a(x+dx,y+dy));n.development=mf::development(w.stored_state_a(x+dx,y+dy));n.state=w.stored_state_b(x+dx,y+dy);
   if(dx==0&&dy==0)continue;
   inhibited=inhibited||n.material==Material::InhibitorCell;
   empty_neighbour=empty_neighbour||n.material==Material::Empty;
   resource=resource||n.material==Material::NanoFeed||(n.material==Material::NutrientVein&&n.energy!=0U);
  }
  const auto plan=planned(ctx);out.planned_cells+=plan.count!=0U;out.inhibited_cells+=inhibited;out.resource_contacts+=resource;
  unsigned ports=0;bool relay=false;
  for(unsigned i=0;i<plan.count&&i<plan.buds.size();++i){
   const auto&bud=plan.buds[i];const auto&n=ctx.at(bud.dx,bud.dy);
   const bool soil=bud.role==mf::Role::Root&&mf::soil_credit(n.material)!=0U;
   const bool water=plan.aquatic&&n.material==Material::Water&&empty_neighbour;
   // Morphological snapshot, not a second admission law: contact/hazard
   // timing, masks, support retirement and canopy differentiation are omitted.
   const bool vacant=n.material==Material::Empty||soil||water;
   out.raw_frontier_ports+=vacant;
   if(vacant&&!inhibited){++ports;out.root_frontier_ports+=soil;out.aquatic_frontier_ports+=water;}
   relay=relay||(bud.weight!=0U&&bud.role!=mf::Role::Root&&mf::energy(a)!=0U&&n.energy==0U&&
    n.material==(bud.species==Material::Empty?m:bud.species)&&mf::role(n.state)==bud.role&&
    mf::phase(n.state)==bud.phase&&mf::parent(n.state)==mf::direction(-bud.dx,-bud.dy));
  }
  out.frontier_ports+=ports;out.frontier_cells+=ports!=0U;out.funded_frontier_cells+=ports!=0U&&mf::energy(a)!=0U;out.relay_sources+=relay;
 }
 return out;
}
void bounds_json(std::ostream&out,const Bounds&b){
 if(b.maxx<0){out<<"null";return;}
 out<<"{\"x\":"<<b.minx<<",\"y\":"<<b.miny<<",\"width\":"<<b.width()<<",\"height\":"<<b.height()<<'}';
}
void snapshot_json(std::ostream&out,const World&w,const Case&c,const Census&s,unsigned tick,const TickStats&last){
 out<<"{\"case\":\""<<c.name<<"\",\"tick\":"<<tick<<",\"flora_cells\":"<<s.flora
  <<",\"funded_tissue\":"<<s.funded<<",\"zero_energy_tissue\":"<<s.flora-s.funded<<",\"stored_resource\":"<<s.energy
  <<",\"dormant_cells\":null,\"cell_wakeups\":null,\"planned_cells\":"<<s.planned_cells
  <<",\"candidate_frontier_cells\":"<<s.frontier_cells<<",\"funded_candidate_frontier_cells\":"<<s.funded_frontier_cells
  <<",\"candidate_frontier_ports\":"<<s.frontier_ports<<",\"raw_candidate_frontier_ports\":"<<s.raw_frontier_ports
  <<",\"soil_candidate_ports\":"<<s.root_frontier_ports<<",\"water_candidate_ports\":"<<s.aquatic_frontier_ports
  <<",\"inhibited_cells\":"<<s.inhibited_cells<<",\"potential_relay_sources\":"<<s.relay_sources
  <<",\"resource_contact_cells\":"<<s.resource_contacts<<",\"water_quantity\":"<<s.water
  <<",\"soil_credit_potential\":"<<s.soil_potential<<",\"feed_credit_potential\":"<<s.feed_potential
  <<",\"active_chunks\":"<<w.active_chunk_count()<<",\"active_blocks\":";
 if(tick==0)out<<"null";else out<<last.active_blocks_after;
 out<<",\"last_tick_visits\":"<<last.visited_cells<<",\"resident_chunks\":"<<w.chunk_count()
  <<",\"resident_cell_bytes\":"<<w.resident_cell_bytes()<<",\"owned_storage_estimate_bytes\":"<<w.current_resident_storage_bytes()
  <<",\"reservation_estimate_bytes\":"<<w.current_resident_reservation_bytes()<<",\"bounds\":";bounds_json(out,s.all);
 out<<",\"aerial_bounds\":";bounds_json(out,s.aerial);out<<",\"root_bounds\":";bounds_json(out,s.roots);
 out<<",\"species\":[";
 for(unsigned i=0;i<s.species.size();++i){if(i)out<<',';out<<"{\"id\":"<<167U+i<<",\"count\":"<<s.species[i]<<",\"bounds\":";bounds_json(out,s.bounds[i]);out<<'}';}
 out<<"],\"roles\":[";for(unsigned i=0;i<s.roles.size();++i)out<<(i?",":"")<<s.roles[i];
 out<<"],\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec<<"\"}\n";
}
void capture(const World&w,const Case&c,const std::filesystem::path&path){
 std::vector<std::uint8_t> rgba(static_cast<std::size_t>(c.width)*c.height*4U);
 w.copy_rgba({0,0,c.width,c.height},rgba,static_cast<std::size_t>(c.width)*4U);
 std::ofstream out(path,std::ios::binary);out<<"P6\n"<<c.width<<' '<<c.height<<"\n255\n";
 std::vector<std::uint8_t> row(static_cast<std::size_t>(c.width)*3U);
 for(int y=0;y<c.height;++y){
  for(int x=0;x<c.width;++x)for(unsigned k=0;k<3;++k)row[static_cast<std::size_t>(x)*3U+k]=rgba[(static_cast<std::size_t>(y)*c.width+x)*4U+k];
  out.write(reinterpret_cast<const char*>(row.data()),static_cast<std::streamsize>(row.size()));
 }
 require(bool(out),"native capture write failed");
}
std::uint64_t cut(World&w,const Case&c){
 std::uint64_t cells=0;
 for(int y=789;y<=791;++y)for(int x=c.width/8;x<c.width*7/8;++x)
  if(mf::is_flora(w.stored_material(x,y))){w.set(x,y,Material::Empty);++cells;}
 return cells;
}
void csv_header(std::ostream&out){
 out<<"tick,native_ns,visited_cells,moved_cells,active_chunks_before,active_chunks_after,active_blocks_after,dirty_chunks,scheduled_cores,chunk_allocations,temperature_field_allocations,deferred_events,observed_workers";
 for(unsigned i=0;i<SchedulerGeometry::kPhaseCount;++i)out<<",phase_"<<i<<"_jobs";
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
 for(const auto name:kNativeWorkProfileColumns)out<<",work_"<<name;
 for(unsigned i=0;i<SchedulerGeometry::kPhaseCount;++i)out<<",work_phase_"<<i<<"_execute_ns";
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
 out<<",botanical_cache_hits,botanical_cache_certifications,botanical_cache_invalidated_slots";
#endif
 out<<'\n';
}
void csv_row(std::ostream&out,const TickStats&s,std::uint64_t ns){
 out<<s.tick<<','<<ns<<','<<s.visited_cells<<','<<s.moved_cells<<','<<s.active_chunks_before<<','<<s.active_chunks_after<<','<<s.active_blocks_after<<','<<s.dirty_chunks<<','<<s.scheduled_cores<<','<<s.chunk_allocations<<','<<s.temperature_field_allocations<<','<<s.deferred_events<<','<<s.worker_threads_observed;
 for(const auto jobs:s.phase_jobs)out<<','<<jobs;
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
 for(const auto value:s.native_work.values())out<<','<<value;
 for(const auto value:s.native_work.phase_execute_ns)out<<','<<value;
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE) && defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
 out<<','<<s.botanical_cache_hits<<','<<s.botanical_cache_certifications<<','<<s.botanical_cache_invalidated_slots;
#endif
 out<<'\n';
}
void replay(World&w,const WorldConfig&cfg,std::ostream&out){
 const auto begin=Clock::now();const auto saved=w.save_physical_state();const auto save_ns=nanos(begin,Clock::now());
 const auto load_begin=Clock::now();auto loaded=World::restore_physical_state(cfg,saved);const auto load_ns=nanos(load_begin,Clock::now());
 require(bool(loaded),"scale replay restore refused");
 const bool initial=w.physical_state_hash()==loaded->physical_state_hash();
 // Outside scale measurement; no census/hash is inserted into this loop.
 for(unsigned i=0;i<64;++i){const auto a=w.tick();const auto b=loaded->tick();(void)a;(void)b;}
 const bool equal=w.physical_state_hash()==loaded->physical_state_hash();
 out<<"{\"save_bytes\":"<<saved.size()<<",\"save_ns\":"<<save_ns<<",\"restore_ns\":"<<load_ns
  <<",\"continuation_ticks\":64,\"initial_physical_equal\":"<<(initial?"true":"false")
  <<",\"continued_physical_equal\":"<<(equal?"true":"false")<<"}\n";
 require(initial&&equal&&!w.has_failed()&&!loaded->has_failed(),"scale save/reload continuation mismatch");
}
double percentile(std::vector<std::uint64_t>v,double fraction){
 if(v.empty())return 0;
 std::sort(v.begin(),v.end());
 return static_cast<double>(v[static_cast<std::size_t>(std::ceil(fraction*v.size()))-1U])/1e6;
}
bool run(const Options&o,const Case&c){
 const auto process_begin=Clock::now();const auto dir=o.output/c.name;std::filesystem::create_directories(dir);
 const auto cfg=config(o);World w(cfg);w.reserve_region({0,0,c.width,c.height});w.set_simulation_region(RectI64{0,0,c.width,c.height});
 const auto rows=seed_environment(w,c);write_recipe(dir/"seed-recipe.rects",c,rows);
 std::ofstream ticks(dir/"ticks.csv"),snapshots(dir/"snapshots.jsonl"),events(dir/"events.jsonl");
 require(bool(ticks)&&bool(snapshots)&&bool(events),"cannot open raw evidence files");csv_header(ticks);
 const auto initial=census(w,c);TickStats latest{};snapshot_json(snapshots,w,c,initial,0,latest);
 const auto initial_owned=w.current_resident_storage_bytes();
 const auto initial_wakes=physics_count(w,PhysicsEvent::BlockWake);
 const auto initial_sleeps=physics_count(w,PhysicsEvent::BlockSleep);
 if(o.captures)capture(w,c,dir/"tick-0.ppm");
 std::uint64_t native_ns=0,visits=0,moved=0,quiet_ticks=0,max_visits=0,max_blocks=0,max_active_chunks=0;
 std::uint64_t late_ns=0,late_visits=0,cut_cells=0;
 unsigned observed=0,completed=0,late_ticks=0,last_snapshot=0;bool budget=false;
 std::vector<std::uint64_t> durations,active_durations,rest_durations;durations.reserve(c.ticks);
 std::uint64_t active_ns=0,rest_ns=0,active_visits=0;
 for(unsigned tick=1;tick<=c.ticks;++tick){
  if(c.cut_tick!=0&&tick==c.cut_tick){
   if(c.kind=="rested-cut-recovery")require(latest.active_blocks_after==0,"rested cut fixture has not reached sleep");
   const auto wakes_before=physics_count(w,PhysicsEvent::BlockWake);
   cut_cells=cut(w,c);
   events<<"{\"before_tick\":"<<tick<<",\"kind\":\"cut\",\"changed_flora_cells\":"<<cut_cells
    <<",\"active_blocks_before_cut\":"<<latest.active_blocks_after
    <<",\"direct_edit_block_wakes\":"<<(o.observe_wakes?std::to_string(physics_count(w,PhysicsEvent::BlockWake)-wakes_before):"null")
    <<",\"rect\":["<<c.width/8<<",789,"<<c.width*3/4<<",3]}\n";
  }
  const auto begin=Clock::now();latest=w.tick();const auto elapsed=nanos(begin,Clock::now());
  require(!w.has_failed(),"World failed during scale campaign");
  completed=tick;native_ns+=elapsed;visits+=latest.visited_cells;moved+=latest.moved_cells;
  quiet_ticks+=latest.visited_cells==0;observed=std::max(observed,latest.worker_threads_observed);
  max_visits=std::max(max_visits,latest.visited_cells);max_blocks=std::max(max_blocks,latest.active_blocks_after);max_active_chunks=std::max(max_active_chunks,latest.active_chunks_after);
  durations.push_back(elapsed);csv_row(ticks,latest,elapsed);
  if(latest.visited_cells==0&&latest.active_blocks_after==0){rest_durations.push_back(elapsed);rest_ns+=elapsed;}
  else{active_durations.push_back(elapsed);active_ns+=elapsed;active_visits+=latest.visited_cells;}
  if(tick>c.ticks*3U/4U){++late_ticks;late_ns+=elapsed;late_visits+=latest.visited_cells;}
  if(tick==64||tick==256||tick==1024||tick==4096||tick==c.ticks){
   const auto sample=census(w,c);snapshot_json(snapshots,w,c,sample,tick,latest);last_snapshot=tick;
   require(sample.water==initial.water,"exact Water quantity changed in hazard-free scale fixture");
   if(o.captures&&(tick==256||tick==c.ticks))capture(w,c,dir/("tick-"+std::to_string(tick)+".ppm"));
  }
  if(static_cast<double>(native_ns)/1e9>=o.seconds&&tick<c.ticks){budget=true;break;}
 }
 const auto final=census(w,c);if(last_snapshot!=completed)snapshot_json(snapshots,w,c,final,completed,latest);
 require(final.water==initial.water,"final exact Water quantity changed");
 if(o.captures&&budget)capture(w,c,dir/("tick-"+std::to_string(completed)+"-budget.ppm"));
 ticks.flush();snapshots.flush();events.flush();require(bool(ticks)&&bool(snapshots)&&bool(events),"raw evidence write failed");
 const auto final_hash=w.content_hash();const auto owned=w.current_resident_storage_bytes();const auto cells=w.resident_cell_bytes();
 const auto block_wakes=physics_count(w,PhysicsEvent::BlockWake)-initial_wakes;
 const auto block_sleeps=physics_count(w,PhysicsEvent::BlockSleep)-initial_sleeps;
 if(c.replay&&!budget){std::ofstream out(dir/"replay.json");replay(w,cfg,out);require(bool(out),"replay evidence write failed");}
 std::ofstream summary(dir/"summary.json");
 auto write=[&](std::ostream&out){
  out<<std::setprecision(12)<<"{\"case\":\""<<c.name<<"\",\"source_label\":\""<<o.source_label
   <<"\",\"width\":"<<c.width<<",\"height\":"<<c.height<<",\"nominal_scale_tier\":"<<c.scale
   <<",\"specimen_seed_x\":"<<(c.kind=="specimen"?std::to_string(c.width/2):"null")
   <<",\"specimen_seed_y\":"<<(c.kind=="specimen"?std::to_string(c.scale+31):"null")
   <<",\"specimen_ground_y\":"<<(c.kind=="specimen"?std::to_string(c.scale+32):"null")
   <<",\"specimen_empty_rows_above_seed\":"<<(c.kind=="specimen"?std::to_string(c.scale+30):"null")
   <<",\"specimen_seed_inclusive_upward_span\":"<<(c.kind=="specimen"?std::to_string(c.scale+31):"null")
   <<",\"planned_ticks\":"<<c.ticks<<",\"completed_ticks\":"<<completed<<",\"completed_window\":"<<(!budget?"true":"false")
   <<",\"native_budget_seconds\":"<<o.seconds<<",\"native_seconds\":"<<static_cast<double>(native_ns)/1e9
   <<",\"semantic_ticks_per_second\":"<<(native_ns?static_cast<double>(completed)*1e9/static_cast<double>(native_ns):0)
   <<",\"tick_p50_ms\":"<<percentile(durations,0.50)<<",\"tick_p95_ms\":"<<percentile(durations,0.95)
   <<",\"tick_max_ms\":"<<static_cast<double>(*std::max_element(durations.begin(),durations.end()))/1e6
   <<",\"active_ticks\":"<<active_durations.size()<<",\"active_native_seconds\":"<<static_cast<double>(active_ns)/1e9
   <<",\"active_ticks_per_second\":"<<(active_ns?static_cast<double>(active_durations.size())*1e9/active_ns:0)
   <<",\"active_tick_p50_ms\":"<<percentile(active_durations,0.5)<<",\"active_tick_p95_ms\":"<<percentile(active_durations,0.95)
   <<",\"active_visited_cells\":"<<active_visits<<",\"rest_ticks\":"<<rest_durations.size()
   <<",\"rest_native_seconds\":"<<static_cast<double>(rest_ns)/1e9
   <<",\"rest_tick_p50_ms\":"<<percentile(rest_durations,0.5)<<",\"rest_tick_p95_ms\":"<<percentile(rest_durations,0.95)
   <<",\"configured_workers\":"<<o.workers<<",\"observed_workers\":"<<observed<<",\"parallel_job_threshold\":"<<cfg.parallel_job_threshold
   <<",\"activity_block_size\":"<<cfg.activity_block_size<<",\"scheduling_core_size\":"<<cfg.scheduling_core_size
   <<",\"active_core_capacity\":"<<cfg.active_core_capacity<<",\"active_chunk_capacity\":"<<cfg.active_chunk_capacity
   <<",\"maximum_chunk_count\":"<<cfg.maximum_chunk_count<<",\"pre_growth_owned_storage_estimate_bytes\":"<<initial_owned
   <<",\"visited_cells\":"<<visits<<",\"moved_cells\":"<<moved<<",\"zero_visit_ticks\":"<<quiet_ticks
   <<",\"max_tick_visits\":"<<max_visits<<",\"max_active_blocks\":"<<max_blocks<<",\"max_active_chunks\":"<<max_active_chunks
   <<",\"late_window_ticks\":"<<late_ticks<<",\"late_native_seconds\":"<<static_cast<double>(late_ns)/1e9<<",\"late_visited_cells\":"<<late_visits
   <<",\"initial_flora\":"<<initial.flora<<",\"final_flora\":"<<final.flora<<",\"final_candidate_frontier_cells\":"<<final.frontier_cells
   <<",\"final_funded_candidate_frontier_cells\":"<<final.funded_frontier_cells<<",\"dormant_cells\":null,\"cell_wakeups\":null"
   <<",\"final_flora_in_sleeping_blocks_when_all_sleep\":"<<(latest.active_blocks_after==0?std::to_string(final.flora):"null")
   <<",\"final_active_blocks\":"<<latest.active_blocks_after
   <<",\"physics_diagnostics_enabled\":"<<(o.observe_wakes?"true":"false")
   <<",\"block_wakes_excluding_setup\":"<<(o.observe_wakes?std::to_string(block_wakes):"null")
   <<",\"block_sleeps_excluding_setup\":"<<(o.observe_wakes?std::to_string(block_sleeps):"null")
   <<",\"cut_cells\":"<<cut_cells<<",\"exact_water_conserved\":true,\"resident_cell_bytes\":"<<cells<<",\"owned_storage_estimate_bytes\":"<<owned
   <<",\"final_bounds\":";bounds_json(out,final.all);out<<",\"final_aerial_bounds\":";bounds_json(out,final.aerial);
  out<<",\"content_hash\":\""<<std::hex<<final_hash<<std::dec<<"\",\"process_seconds\":"<<static_cast<double>(nanos(process_begin,Clock::now()))/1e9
   <<",\"native_capture_only\":true,\"owner_physical_acceptance\":false,\"disposition\":\"Draft-HOLD\"}\n";
 };
 write(summary);require(bool(summary),"summary write failed");std::cout<<"MEGAFLORA_SCALE_RESULT ";write(std::cout);std::cout.flush();
 return !budget;
}
void metadata(const Options&o){
 std::ofstream out(o.output/"measurement-contract.txt");
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
 out<<"Native work profile ENABLED. Diagnostic timers/counters and larger job-local TickStats are included in cost; compare overhead separately.\n"
  <<"begin_ns includes epoch/event/pressure/Wave subintervals. job_sum_ns overlaps across workers and is not elapsed tick time or CPU utilization.\n"
  <<"phase_execute_ns includes dispatch/barrier waiting. No exact hardware cache, branch or bandwidth counters are inferred.\n";
#endif
 out<<"MEGAFLORA-001 retained recipes and MEGAFLORA-002 botanical scale workload; Draft/HOLD; no owner physical acceptance.\n"
  <<"Source label supplied by caller: "<<o.source_label<<". Retain binary/source SHA externally.\n"
  <<"Scale is a nominal tier, not literal clearance or an asserted organism size; physiology does not change with the tier. Actual organism extent is measured.\n"
  <<"Specimen ground is tier+32, seed is (width/2,tier+31), and the top interior row is y=1. Empty rows above the seed are tier+30; the seed-inclusive upward span is tier+31.\n"
  <<"Landscape cases have nominal tier 0 and null specimen placement/clearance fields.\n"
  <<"All initial flora placements are single-cell ordinary painted seeds. Exact rows: seed-recipe.rects.\n"
  <<"Native tick timing excludes setup, CSV, census, captures, save/reload and hashes.\n"
  <<"Native time budget can truncate a case; completed_window=false is not qualification.\n"
  <<"Late window is the final quarter of requested ticks, not the completed subset.\n"
  <<"Active/rest windows are separate. A rest tick requires zero visits and zero remaining active blocks; no late-quarter assumption implies maturity.\n"
  <<"visited_cells counts kernel visits across all materials, not unique active flora cells.\n"
  <<"active_blocks/chunks are World scheduler observations. Exact per-cell sleep/wake counters are unavailable.\n"
  <<"funded/zero_energy tissue are resource observations, not dormancy. dormant_cells/cell_wakeups are null.\n"
  <<"When all resident activity blocks sleep, the final flora-in-sleeping-blocks count equals the full flora census. Otherwise it is null.\n"
  <<"Optional --observe-wakes enables existing PhysicsTotals and reports exact BlockWake/BlockSleep events excluding setup; overflow refuses.\n"
  <<"Observed timings include diagnostic overhead and must remain separate from the default diagnostics-off performance campaign.\n"
  <<"Candidate frontier is a snapshot pure-planner observation: Empty, credited soil Root, or aquatic Water with source-local Empty vacancy.\n"
  <<"It omits contact/thermal timing, masks, support retirement and canopy differentiation; not authoritative admission or scheduler activity.\n"
  <<"Funded subset has positive stored energy. Relay/contact fields are separate observations.\n"
  <<"Owned storage estimate excludes allocator metadata, OS stacks and unsupported backend extensions; it is not RSS.\n"
  <<"All cases retain capacity for 2048 chunks and 8192 cores. Fixed scheduler reserves dominate small-case memory; pre-growth storage is reported separately.\n"
  <<"Default Current/FreeMass laws and scheduler geometry remain. Configured workers differ from observed participation.\n"
  <<"PPM is actual native RGBA, not Godot presentation or owner physical evidence.\n"
  <<"Replay runs64 untimed additional ticks on source and restore and compares physical hash at both boundaries.\n";
 require(bool(out),"measurement contract write failed");
}
}
int main(int argc,char**argv){
 try{
  const auto o=parse(argc,argv);std::filesystem::create_directories(o.output);metadata(o);
  unsigned selected=0,complete=0;
  for(const auto&c:cases()){
   if(!o.selected.empty()&&o.selected!=c.name)continue;
   if(o.profile=="botanical"&&!c.name.starts_with("botanical-"))continue;
   if(o.profile!="botanical"&&c.name.starts_with("botanical-"))continue;
   if(o.profile=="specimen"&&c.kind!="specimen")continue;
   if(o.profile=="landscape"&&(c.kind=="specimen"||stress(c)))continue;
   if(o.profile=="stress"&&!stress(c))continue;
   ++selected;complete+=run(o,c);
  }
  require(selected!=0,"no case selected");
  std::cout<<"MEGAFLORA_SCALE_CAMPAIGN {\"selected\":"<<selected<<",\"complete\":"<<complete<<",\"budget_truncated\":"<<selected-complete<<"}\n";
  return complete==selected?0:2;
 }catch(const std::exception&e){std::cerr<<"MEGAFLORA_SCALE_FAIL "<<e.what()<<'\n';return 1;}
}
