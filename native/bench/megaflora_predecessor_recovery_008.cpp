// A separately registered delayed-cut cost comparison, not protocol B.
// Each role includes its own immutable original scale apparatus. The timing
// arm calls that apparatus unchanged; literal observations run separately.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main

namespace {
constexpr unsigned kDelayedCut=32768, kEnd=49152, kQuiet=256, kMatchedEnd=40960;

std::uint64_t stored_tuple(const World& w,int x,int y) {
 return std::uint64_t(static_cast<std::uint8_t>(w.stored_material(x,y)))|
  (std::uint64_t(w.stored_state_a(x,y))<<8U)|
  (std::uint64_t(w.stored_state_b(x,y))<<24U)|
  (std::uint64_t(static_cast<std::uint16_t>(w.stored_temperature(x,y)))<<32U);
}

void literal_cells(const std::filesystem::path& path,const std::vector<std::uint64_t>& cells) {
 std::ofstream out(path,std::ios::binary);
 for(const auto cell:cells) for(unsigned shift=0;shift<64;shift+=8) out.put(static_cast<char>(cell>>shift));
 require(bool(out),"delayed-cut literal witness write failed");
}

bool witness(const Options& o,const Case& c) {
 const auto dir=o.output/c.name;std::filesystem::create_directories(dir);
 World w(config(o));w.reserve_region({0,0,c.width,c.height});w.set_simulation_region(RectI64{0,0,c.width,c.height});
 write_recipe(dir/"seed-recipe.rects",c,seed_environment(w,c));
 std::ofstream ticks(dir/"ticks.csv"),checks(dir/"quiet-checks.csv"),events(dir/"events.jsonl"),snapshots(dir/"snapshots.jsonl");
 require(bool(ticks)&&bool(checks)&&bool(events)&&bool(snapshots),"cannot open delayed-cut witness");
 csv_header(ticks);checks<<"tick,tuples_compared,stable\n";
 TickStats latest{};const auto initial=census(w,c);snapshot_json(snapshots,w,c,initial,0,latest);
 std::vector<std::uint64_t> baseline;
 unsigned verified=0,completed=0;std::uint64_t native_ns=0,removed=0;
 bool budget=false;
 for(unsigned tick=1;tick<=c.ticks;++tick) {
  if(tick==kDelayedCut-kQuiet) {
   baseline.reserve(std::size_t(c.width)*c.height);
   for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) baseline.push_back(stored_tuple(w,x,y));
   literal_cells(dir/"quiet-start.cells",baseline);
  }
  if(tick==kDelayedCut) {
   require(verified==kQuiet&&latest.visited_cells==0&&latest.active_blocks_after==0,
           "delayed cut lacks 256 literal unchanged zero-work updates");
   std::vector<std::uint64_t> before_cut;before_cut.reserve(baseline.size());
   for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) before_cut.push_back(stored_tuple(w,x,y));
   require(before_cut==baseline,"delayed-cut literal boundaries differ");
   literal_cells(dir/"pre-cut.cells",before_cut);
   removed=cut(w,c);require(removed>0,"delayed-cut fixture removed no biological tissue");
   events<<"{\"before_tick\":"<<tick<<",\"kind\":\"cut\",\"changed_flora_cells\":"<<removed
         <<",\"active_blocks_before_cut\":"<<latest.active_blocks_after
         <<",\"direct_edit_block_wakes\":null,\"rect\":[256,789,1536,3]}\n";
  }
  const auto begin=Clock::now();latest=w.tick();const auto elapsed=nanos(begin,Clock::now());
  native_ns+=elapsed;completed=tick;require(!w.has_failed(),"World failed during delayed-cut witness");
  csv_row(ticks,latest,elapsed);
  if(tick>=kDelayedCut-kQuiet&&tick<kDelayedCut) {
   require(latest.visited_cells==0&&latest.active_blocks_after==0,
           "delayed cut has an active update in the preceding 256-update interval");
   std::size_t index=0;
   for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x,++index)
    require(baseline[index]==stored_tuple(w,x,y),"stored tuple changed during delayed-cut quiet witness");
   checks<<tick<<','<<baseline.size()<<",1\n";++verified;
  }
  if(tick==64||tick==256||tick==1024||tick==4096||tick==kMatchedEnd||tick==c.ticks) {
   const auto sample=census(w,c);snapshot_json(snapshots,w,c,sample,tick,latest);
   require(sample.water==initial.water,"delayed-cut witness changed exact Water quantity");
  }
  if(static_cast<double>(native_ns)/1e9>=o.seconds&&tick<c.ticks){budget=true;break;}
 }
 const auto final=census(w,c);require(final.water==initial.water,"delayed-cut final Water quantity differs");
 std::ofstream result(dir/"witness.json");
 result<<"{\"schema\":\"cybersand.megaflora-008.predecessor-recovery-witness.v1\",\"source_label\":\""<<o.source_label
       <<"\",\"configured_workers\":"<<o.workers<<",\"completed_ticks\":"<<completed
       <<",\"completed_window\":"<<(!budget?"true":"false")<<",\"verified_quiet_updates\":"<<verified
       <<",\"quiet_first_tick\":32512,\"quiet_last_tick\":32767,\"cut_before_tick\":32768"
       <<",\"cut_cells\":"<<removed<<",\"native_nanoseconds_with_observer_effects\":"<<native_ns
       <<",\"final_flora\":"<<final.flora<<",\"final_stored_resource\":"<<final.energy
       <<",\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec
       <<"\",\"timing_is_primary_performance_evidence\":false,\"original_requirement_changed\":false}\n";
 ticks.flush();checks.flush();events.flush();snapshots.flush();result.flush();
 require(bool(ticks)&&bool(checks)&&bool(events)&&bool(snapshots)&&bool(result),"delayed-cut witness write failed");
 return !budget;
}
}

int main(int argc,char** argv) {
 try {
  require(argc==5,"usage: predecessor-recovery OUTPUT SOURCE WORKERS timing|witness");
  Options o;o.output=argv[1];o.source_label=argv[2];o.workers=static_cast<unsigned>(std::stoul(argv[3]));
  o.seconds=600;o.captures=false;o.observe_wakes=false;
  require(o.workers==1||o.workers==4,"predecessor comparison only registers workers 1 and 4");
  const std::string mode=argv[4];require(mode=="timing"||mode=="witness","unregistered predecessor mode");
  const auto population=cases();
  const auto original=std::find_if(population.begin(),population.end(),[](const Case& c){return c.name=="rested-cut-recovery-2048x1024";});
  require(original!=population.end(),"original predecessor fixture missing");
  require(original->width==2048&&original->height==1024&&original->ticks==16384&&original->cut_tick==8192
          &&original->kind=="rested-cut-recovery","original predecessor registration differs");
  Case delayed=*original;delayed.name="botanical-rested-cut-recovery-2048x1024";delayed.ticks=kEnd;delayed.cut_tick=kDelayedCut;
  std::filesystem::create_directories(o.output);
  std::ofstream contract(o.output/"supplementary-contract.json");
  contract<<"{\"schema\":\"cybersand.megaflora-008.predecessor-recovery.v1\",\"mode\":\""<<mode
          <<"\",\"workers\":"<<o.workers<<",\"ticks\":49152,\"cut_before_tick\":32768"
          <<",\"quiet_updates\":256,\"matched_post_damage_first_tick\":32768,\"matched_post_damage_last_tick\":40960"
          <<",\"matched_post_damage_updates\":8193,\"native_budget_seconds\":600"
          <<",\"delayed_fixed_time_experiment\":true,\"protocol_b\":false,\"original_requirement_changed\":false}\n";
  contract.flush();require(bool(contract),"predecessor contract write failed");
  return (mode=="timing"?run(o,delayed):witness(o,delayed))?0:3;
 } catch(const std::exception& error) {std::cerr<<"PREDECESSOR_RECOVERY_FAIL "<<error.what()<<'\n';return 1;}
}
