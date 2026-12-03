// Functional witness; unchanged original scale fixture, no timing claim.
#define main cybersand_retained_scale_main
#include "megaflora_scale.cpp"
#undef main
namespace {
constexpr std::array<unsigned,13> kLiteralTicks{
 0,64,254,255,256,257,1024,4096,8192,16384,21246,21247,32768};
template<class Integer> void literal_little(std::ostream& out,Integer value) {
 const auto bits=static_cast<std::uint64_t>(value);
 for(std::size_t i=0;i<sizeof(Integer);++i)out.put(static_cast<char>((bits>>(i*8U))&255U));
}
void literal_checkpoint(World& w,const Case& c,const std::filesystem::path& dir,
 unsigned tick,const TickStats& last) {
 require(!w.has_failed()&&w.tick_index()==tick&&w.completed_tick_index()==tick,
  "checkpoint is not a healthy completed boundary");
 const auto stem="tick-"+std::to_string(tick);
 const auto tuple_pending=dir/(stem+".cells.pending"), tuple_path=dir/(stem+".cells");
 {
  std::ofstream out(tuple_pending,std::ios::binary);require(bool(out),"cannot open tuples");
  out.write("CYMF1\0",6);
  literal_little(out,std::int64_t{0});literal_little(out,std::int64_t{0});
  literal_little(out,static_cast<std::int64_t>(c.width));
  literal_little(out,static_cast<std::int64_t>(c.height));
  // Every authored-domain tuple, including Empty and latent state/temperature.
  for(std::int64_t y=0;y<c.height;++y)for(std::int64_t x=0;x<c.width;++x) {
   literal_little(out,static_cast<std::uint8_t>(w.stored_material(x,y)));
   literal_little(out,w.stored_state_a(x,y));literal_little(out,w.stored_state_b(x,y));
   literal_little(out,w.stored_temperature(x,y));
  }
  out.flush();require(bool(out),"tuple checkpoint write failed");
 }
 std::filesystem::rename(tuple_pending,tuple_path);
 // Complete CYPS also covers epochs/activity/deadlines, every resident halo.
 const auto saved=w.save_physical_state();
 const auto save_pending=dir/(stem+".cyps.pending"),save_path=dir/(stem+".cyps");
 {
  std::ofstream out(save_pending,std::ios::binary);
  out.write(reinterpret_cast<const char*>(saved.data()),static_cast<std::streamsize>(saved.size()));
  out.flush();require(bool(out),"CYPS checkpoint write failed");
 }
 std::filesystem::rename(save_pending,save_path);
 const auto sample=census(w,c);
 {
  std::ofstream out(dir/(stem+".census.json"));snapshot_json(out,w,c,sample,tick,last);
  out.flush();require(bool(out),"census checkpoint write failed");
 }
 {
  std::ofstream out(dir/(stem+".state.json"));
  out<<"{\"tick\":"<<tick<<",\"physical_hash_version\":"<<w.physical_state_hash_version()
   <<",\"physical_hash\":\""<<std::hex<<w.physical_state_hash()
   <<"\",\"state_hash\":\""<<w.state_hash()<<"\",\"content_hash\":\""<<w.content_hash()
   <<std::dec<<"\",\"dense_tuple_cells\":"<<static_cast<std::uint64_t>(c.width)*c.height
   <<",\"dense_tuple_bytes\":"<<std::filesystem::file_size(tuple_path)
   <<",\"saved_state_bytes\":"<<saved.size()<<",\"save_format_version\":"
   <<w.physical_state_format_version()<<",\"observed_workers_last_tick\":"
   <<last.worker_threads_observed<<"}\n";
  out.flush();require(bool(out),"state checkpoint receipt failed");
 }
 std::cout<<"LARGE_FOREST_LITERAL_CHECKPOINT tick="<<tick<<" flora="<<sample.flora
  <<" physical="<<std::hex<<w.physical_state_hash()<<std::dec<<'\n'<<std::flush;
}
int literal_main(int argc,char**argv) {
 require(argc==2,"usage: large_forest_literal output-directory");
 const std::filesystem::path dir(argv[1]);
 require(!std::filesystem::exists(dir),"refusing existing evidence directory");
 std::filesystem::create_directories(dir);
 const auto registry=cases();
 const auto found=std::find_if(registry.begin(),registry.end(),[](const Case& c) {
  return c.name=="botanical-forest-8192x1024";
 });
 require(found!=registry.end(),"original largest forest absent");
 const auto& c=*found;
 require(c.kind=="botanical-forest"&&c.width==8192&&c.height==1024&&
  c.ticks==32768&&c.cut_tick==0&&c.species==Material::BroadOak&&!c.replay,
  "original largest forest conditions changed");
 Options options;options.workers=1;options.observe_wakes=false;
 const auto cfg=config(options);
 require(cfg.worker_threads==1&&cfg.maximum_chunk_count==2048&&
  cfg.active_chunk_capacity==2048&&cfg.active_core_capacity==8192,
  "original execution capacities changed");
 World w(cfg);w.reserve_region({0,0,c.width,c.height});
 w.set_simulation_region(RectI64{0,0,c.width,c.height});
 const auto rows=seed_environment(w,c);write_recipe(dir/"seed-recipe.rects",c,rows);
 std::ofstream ticks(dir/"ticks.csv");require(bool(ticks),"cannot open work ledger");
 csv_header(ticks);TickStats latest{};
 literal_checkpoint(w,c,dir,0,latest);
 const auto initial_water=census(w,c).water;
 unsigned observed=0,active_ticks=0,rest_ticks=0,final_rest=0;
 std::uint64_t visits=0,moved=0;
 for(unsigned tick=1;tick<=c.ticks;++tick) {
  latest=w.tick();
  require(!w.has_failed()&&latest.tick==tick&&w.completed_tick_index()==tick,
   "World did not complete original tick");
  // Original CSV schema, native_ns is literal zero, never a timing sample.
  csv_row(ticks,latest,0);
  observed=std::max(observed,latest.worker_threads_observed);
  visits+=latest.visited_cells;moved+=latest.moved_cells;
  if(latest.visited_cells==0&&latest.active_blocks_after==0){++rest_ticks;++final_rest;}
  else {++active_ticks;final_rest=0;}
  if((tick&255U)==0U){ticks.flush();require(bool(ticks),"work ledger flush failed");}
  if(std::find(kLiteralTicks.begin(),kLiteralTicks.end(),tick)!=kLiteralTicks.end()) {
   literal_checkpoint(w,c,dir,tick,latest);
   require(census(w,c).water==initial_water,"exact Water changed in hazard-free fixture");
  }
 }
 ticks.flush();require(bool(ticks),"work ledger write failed");
 const auto final=census(w,c);
 require(final.flora==812661&&w.content_hash()==0x417c0de03731a2d1ULL,
  "original final largest-forest population/content changed");
 require(observed==1&&active_ticks+rest_ticks==c.ticks&&final.water==initial_water,
  "incomplete original window or worker/Water mismatch");
 // Additional supported native continuation after the original window.
 {
  std::ofstream out(dir/"post-window-replay.json");replay(w,cfg,out);out.flush();
  require(bool(out),"post-window replay write failed");
 }
 std::ofstream out(dir/"summary.json");
 out<<"{\"schema\":1,\"status\":\"passed\",\"case\":\""<<c.name
  <<"\",\"width\":"<<c.width<<",\"height\":"<<c.height
  <<",\"requested_ticks\":"<<c.ticks<<",\"completed_original_ticks\":"<<c.ticks
  <<",\"configured_workers\":1,\"observed_workers\":"<<observed<<",\"checkpoints\":[";
 for(std::size_t i=0;i<kLiteralTicks.size();++i)out<<(i?",":"")<<kLiteralTicks[i];
 out<<"],\"active_ticks\":"<<active_ticks<<",\"rest_ticks\":"<<rest_ticks
  <<",\"final_consecutive_rest_ticks\":"<<final_rest<<",\"visited_cells\":"<<visits
  <<",\"moved_cells\":"<<moved<<",\"final_flora\":"<<final.flora
  <<",\"post_window_replay_ticks\":64,\"native_timing_measured\":false"
  <<",\"original_600_second_performance_gate_executed\":false"
  <<",\"scope\":\"FUNCTIONAL_LITERAL_STATE_ONLY_NOT_PERFORMANCE_OR_ADMISSION\"}\n";
 out.flush();require(bool(out),"summary write failed");
 std::cout<<"LARGE_FOREST_LITERAL_PASS ticks=32768 workers=1 checkpoints="
  <<kLiteralTicks.size()<<'\n'<<std::flush;return 0;
}
}
int main(int argc,char**argv) {
 try{return literal_main(argc,argv);}
 catch(const std::exception& error){
  std::cerr<<"LARGE_FOREST_LITERAL_FAIL "<<error.what()<<'\n';return 1;
 }
}
