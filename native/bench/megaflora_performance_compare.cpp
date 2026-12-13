// Identical apparatus bytes compile against both native implementations.
// Observers affect caches: diagnostic timings are not primary speed evidence.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>
namespace {
using namespace cybersand;
namespace mf=cybersand::megaflora;
using Clock=std::chrono::steady_clock;
constexpr RectI64 bounds{-256,-128,512,256};
struct Options {
 std::filesystem::path output;
 std::string scenario="species";
 unsigned workers=1,ticks=1024,trace_every=16;
 int chunk_size=128;
};
void require(bool ok,const char* reason){if(!ok)throw std::runtime_error(reason);}
unsigned integer(const std::string& text){
 std::size_t used=0;const auto value=std::stoul(text,&used);
 require(used==text.size()&&value<=65536,"invalid bounded integer");return static_cast<unsigned>(value);
}
Options parse(int argc,char**argv){
 require(argc>=2,"usage: megaflora_performance_compare OUTPUT [--scenario species|woody|fungal|wetland|dormant-wake|mixed] [--workers N] [--chunk-size N] [--ticks N] [--trace-every N]");
 Options o;o.output=argv[1];
 for(int i=2;i<argc;++i){
  const std::string flag=argv[i];require(i+1<argc,"missing option value");const std::string value=argv[++i];
  if(flag=="--scenario")o.scenario=value;
  else if(flag=="--workers")o.workers=integer(value);
  else if(flag=="--chunk-size")o.chunk_size=static_cast<int>(integer(value));
  else if(flag=="--ticks")o.ticks=integer(value);
  else if(flag=="--trace-every")o.trace_every=integer(value);
  else throw std::runtime_error("unknown option: "+flag);
 }
 const std::array<std::string,6> names{"species","woody","fungal","wetland","dormant-wake","mixed"};
 require(std::find(names.begin(),names.end(),o.scenario)!=names.end(),"unknown scenario");
 require(o.workers>=1&&o.workers<=16,"workers must be 1..16");
 require(o.ticks>=1&&o.ticks<=65536,"ticks must be 1..65536");
 require(o.trace_every>=1&&o.trace_every<=256,"trace stride must be 1..256");
 require(o.chunk_size==32||o.chunk_size==48||o.chunk_size==128,"chunk size must be 32, 48 or 128");
 require(!std::filesystem::exists(o.output),"output must be new; evidence is immutable");return o;
}
WorldConfig config(const Options&o){
 WorldConfig c;c.worker_threads=o.workers;c.chunk_size=o.chunk_size;
 c.activity_block_size=16;c.scheduling_core_size=16;c.parallel_job_threshold=1;
 c.maximum_chunk_count=512;c.active_chunk_capacity=512;c.active_core_capacity=2048;return c;
}
void rect(World&w,int x,int y,int width,int height,Material m){
 for(int j=y;j<y+height;++j)for(int i=x;i<x+width;++i)w.set(i,j,m);
}
void cell(World&w,int x,int y,Material m,std::uint16_t a,std::uint8_t b){require(w.set_cell_state(x,y,m,a,b),"fixture tuple admission failed");}
void setup(World&w,const Options&o){
 w.reserve_region(bounds);w.set_simulation_region(bounds);
 rect(w,-256,-128,512,1,Material::Wall);rect(w,-256,127,512,1,Material::Wall);
 rect(w,-256,-127,1,254,Material::Wall);rect(w,255,-127,1,254,Material::Wall);
 if(o.scenario=="dormant-wake"){
  for(int x:{-129,-128,-1,0,127,128}){
   w.set(x,81,Material::Wall);cell(w,x,80,Material::BroadOak,0,mf::encode(mf::Role::Anchor,0,0));
   for(int y=79;y>=-64;--y)cell(w,x,y,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0));
  }
  for(const auto m:{Material::MycoNetwork,Material::ShelfFungus,Material::TowerFungus}){
   const int x=176+16*(static_cast<int>(m)%3);w.set(x,81,Material::Wall);
   cell(w,x,80,m,0,mf::encode(mf::Role::Anchor,0,0));
  }
  return;
 }
 rect(w,-255,80,510,40,Material::PackedEarth);
 for(int x=-248;x<248;x+=16)w.set(x,83,Material::NutrientVein);
 if(o.scenario=="species"){
  for(unsigned id=167;id<=197;++id){
   const int x=-240+static_cast<int>(id-167)*16;const auto m=static_cast<Material>(id);
   if(m==Material::HangingEpiphyte){
    rect(w,x-3,-72,7,2,Material::Wall);w.set(x,-70,m);
    w.set(x-1,-70,Material::NanoFeed);w.set(x+1,-70,Material::NanoFeed);
   }else if(mf::is_aquatic(m)||m==Material::MarshReed){
    rect(w,x-5,80,11,1,Material::Wall);rect(w,x-4,79,9,1,Material::Water);w.set(x,m==Material::MarshReed?79:78,m);
   }else{
    w.set(x,79,m);if(mf::is_fungus(m)){w.set(x-1,79,Material::Wood);w.set(x+1,79,Material::NanoFeed);}
   }
  }
 }else if(o.scenario=="woody"){
  constexpr std::array<Material,6> trees{Material::GiantRedwood,Material::BroadOak,Material::BanyanTree,Material::WeepingWillow,Material::BlueConifer,Material::UmbrellaAcacia};
  for(unsigned i=0;i<trees.size();++i)w.set(-208+static_cast<int>(i)*80,79,trees[i]);
 }else if(o.scenario=="fungal"){
  constexpr std::array<Material,6> fungi{Material::MycoNetwork,Material::TowerFungus,Material::ShelfFungus,Material::PuffballColony,Material::SpiralCoral,Material::LivingLattice};
  for(unsigned i=0;i<fungi.size();++i){const int x=-208+static_cast<int>(i)*80;w.set(x,79,fungi[i]);w.set(x-1,79,Material::Wood);w.set(x+1,79,Material::NanoFeed);}
 }else if(o.scenario=="wetland"){
  rect(w,-255,80,510,1,Material::Wall);rect(w,-254,79,508,1,Material::Water);
  constexpr std::array<Material,6> plants{Material::MarshReed,Material::GiantKelp,Material::FloatingFern,Material::WaterLily,Material::SpiralCoral,Material::FanCoral};
  for(unsigned i=0;i<plants.size();++i)w.set(-208+static_cast<int>(i)*80,78,plants[i]);
 }else{
  rect(w,-232,-96,56,32,Material::Sand);rect(w,-144,-96,64,32,Material::Water);
  rect(w,-48,-80,32,16,Material::Smoke);rect(w,32,-96,48,32,Material::Oil);
  rect(w,112,-96,32,16,Material::Steam);w.set(176,79,Material::BroadOak);
  w.set(208,79,Material::MycoNetwork);w.set(209,79,Material::NanoFeed);
 }
}
std::string event(World&w,const Options&o,unsigned tick){
 if(tick==128&&o.scenario=="dormant-wake"){w.set(-128,0,Material::Empty);return "support-cut";}
 if(tick==254){
  w.set(-130,79,Material::NanoFeed);w.set(126,79,Material::NutrientVein);
  w.set(175,80,Material::Wood);w.set(191,80,Material::CharredTimber);w.set(207,80,Material::Driftwood);
  return "finite-donors-before-wrap";
 }
 if(tick==255){
  w.configure_transient_obstacles(bounds);
  require(w.set_transient_obstacle(-130,79,1),"donor mask refused");
  require(w.set_transient_obstacle(126,79,1),"vein mask refused");
  require(w.set_transient_obstacle(175,80,1),"wood mask refused");return "mask-donors-at-wrap";
 }
 if(tick==257){w.clear_transient_obstacles();return "unmask-after-wrap";}
 if(tick==509){w.set(128,80,Material::Empty);w.set_temperature(-255,-127,201);return "root-erasure-and-thermal-edit";}
 if(tick==510){w.set(-240,-120,Material::Sand);return "paint-at-wrap";}
 if(tick==511){w.set(-240,-120,Material::Empty);return "erase-after-wrap";}
 if(tick==640){w.set_simulation_region(RectI64{-256,-128,256,256});return "exclude-right-half";}
 if(tick==671){w.set(240,-96,Material::Sand);w.set(127,79,Material::NanoFeed);return "edit-excluded-region";}
 if(tick==704){w.set_simulation_region(bounds);return "reenter-region";}
 if(tick==900){w.set(-129,32,Material::Fire);w.set(0,32,Material::Acid);return "local-hazards";}
 return "none";
}
template<class Integer>void little(std::ostream&out,Integer value){
 const auto bits=static_cast<std::uint64_t>(value);for(std::size_t i=0;i<sizeof(Integer);++i)out.put(static_cast<char>((bits>>(i*8))&255U));
}
void snapshot(World&w,const Options&o,unsigned tick){
 const auto stem="tick-"+std::to_string(tick);std::ofstream tuples(o.output/(stem+".cells"),std::ios::binary);
 tuples.write("CYMF1\0",6);little(tuples,bounds.x);little(tuples,bounds.y);little(tuples,bounds.width);little(tuples,bounds.height);
 // Dense material/state_a/state_b/temperature projection, including Empty.
 // Epochs, activity and pending state are covered by the exact CYPS bytes.
 for(std::int64_t y=bounds.y;y<bounds.y+bounds.height;++y)for(std::int64_t x=bounds.x;x<bounds.x+bounds.width;++x){
  little(tuples,static_cast<std::uint8_t>(w.stored_material(x,y)));little(tuples,w.stored_state_a(x,y));
  little(tuples,w.stored_state_b(x,y));little(tuples,w.stored_temperature(x,y));
 }
 require(bool(tuples),"tuple snapshot write failed");const auto state=w.save_physical_state();
 std::ofstream saved(o.output/(stem+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(state.data()),static_cast<std::streamsize>(state.size()));require(bool(saved),"physical snapshot write failed");
}
bool boundary(unsigned tick){
 constexpr std::array<unsigned,26> points{0,1,127,128,129,253,254,255,256,257,258,508,509,510,511,512,639,640,671,703,704,765,832,833,900,901};
 return std::find(points.begin(),points.end(),tick)!=points.end();
}
bool bytes_at(unsigned tick,unsigned last){
 constexpr std::array<unsigned,13> points{0,128,254,255,256,257,509,510,511,704,832,900,1024};
 return tick==last||std::find(points.begin(),points.end(),tick)!=points.end();
}
void capture(World&w,const Options&o){
 std::vector<std::uint8_t> rgba(static_cast<std::size_t>(bounds.width*bounds.height)*4);
 w.copy_rgba(bounds,rgba,static_cast<std::size_t>(bounds.width)*4);std::ofstream ppm(o.output/"final.ppm",std::ios::binary);
 ppm<<"P6\n"<<bounds.width<<' '<<bounds.height<<"\n255\n";
 for(std::size_t i=0;i<rgba.size();i+=4)for(unsigned j=0;j<3;++j)ppm.put(static_cast<char>(rgba[i+j]));
 require(bool(ppm),"capture write failed");
}
void run(const Options&o){
 std::filesystem::create_directories(o.output);const auto cfg=config(o);World w(cfg);setup(w,o);
 std::ofstream trace(o.output/"trace.csv");
 trace<<"tick,event,physical_hash,content_hash,visited_cells,moved_cells,active_blocks,scheduled_cores,observed_workers,native_ns,restored_physical_equal\n";
 std::unique_ptr<World> restored;std::uint64_t total_ns=0,observations=0;
 auto observe=[&](unsigned tick,const std::string&name,const TickStats&s,std::uint64_t ns){
  const auto physical=w.physical_state_hash();const bool equal=!restored||physical==restored->physical_state_hash();
  trace<<tick<<','<<name<<','<<std::hex<<physical<<','<<w.content_hash()<<std::dec<<','<<s.visited_cells<<','<<s.moved_cells
       <<','<<s.active_blocks_after<<','<<s.scheduled_cores<<','<<s.worker_threads_observed<<','<<ns<<','<<(equal?1:0)<<'\n';
  require(equal,"restored continuation physical hash differs");++observations;if(bytes_at(tick,o.ticks))snapshot(w,o,tick);
 };
 observe(0,"setup",{},0);
 for(unsigned tick=1;tick<=o.ticks;++tick){
  const auto name=event(w,o,tick);if(restored)require(event(*restored,o,tick)==name,"replay event mismatch");
  const auto begin=Clock::now();const auto stats=w.tick();
  const auto ns=static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-begin).count());
  total_ns+=ns;require(!w.has_failed(),"World failed");
  if(restored){(void)restored->tick();require(!restored->has_failed(),"restored World failed");}
  if(tick==832){const auto saved=w.save_physical_state();restored=World::restore_physical_state(cfg,saved);
   require(bool(restored),"restoration refused");require(saved==restored->save_physical_state(),"restore/reserialize bytes differ");}
  if(tick%o.trace_every==0||boundary(tick)||bytes_at(tick,o.ticks)||name!="none")observe(tick,name,stats,ns);
 }
 require(bool(trace),"trace write failed");capture(w,o);std::ofstream summary(o.output/"summary.json");
 summary<<"{\"schema\":\"cybersand.megaflora-performance.trajectory.v1\",\"scenario\":\""<<o.scenario
        <<"\",\"workers\":"<<o.workers<<",\"chunk_size\":"<<o.chunk_size<<",\"ticks\":"<<o.ticks
        <<",\"trace_every\":"<<o.trace_every<<",\"observations\":"<<observations<<",\"native_ns\":"<<total_ns
        <<",\"restored_continuation\":"<<(restored?"true":"false")
        <<",\"scope\":\"Exact differential diagnostic; observer-bearing timing is not a speed claim\"}\n";
 require(bool(summary),"summary write failed");
 std::cout<<"MEGAFLORA_TRAJECTORY_PASS scenario="<<o.scenario<<" ticks="<<o.ticks<<" observations="<<observations<<'\n';
}
}
int main(int argc,char**argv){try{run(parse(argc,argv));return 0;}catch(const std::exception&e){std::cerr<<"MEGAFLORA_TRAJECTORY_FAIL "<<e.what()<<'\n';return 1;}}
