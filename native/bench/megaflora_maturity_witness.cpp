// Supplementary observer for the unchanged original early-cut authored World.
// Reuse the original recipe, census, native configuration and cut operation.
// The original apparatus and its tick-8192 refusal remain byte-for-byte intact.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main

namespace {
template<class T> void witness_little(std::ostream&out,T value){
 const auto bits=static_cast<std::uint64_t>(value);
 for(std::size_t i=0;i<sizeof(T);++i)out.put(static_cast<char>((bits>>(i*8))&255U));
}
void witness_state(const World&w,const Case&c,const std::filesystem::path&dir,unsigned tick){
 const auto stem="tick-"+std::to_string(tick);
 std::ofstream cells(dir/(stem+".cells"),std::ios::binary);
 cells.write("CYMF1\0",6);
 for(const std::int64_t value:{0,0,c.width,c.height})witness_little(cells,value);
 for(int y=0;y<c.height;++y)for(int x=0;x<c.width;++x){
  witness_little(cells,static_cast<std::uint8_t>(w.stored_material(x,y)));
  witness_little(cells,w.stored_state_a(x,y));witness_little(cells,w.stored_state_b(x,y));
  witness_little(cells,w.stored_temperature(x,y));
 }
 require(bool(cells),"maturity literal tuple write failed");
 const auto state=w.save_physical_state();
 std::ofstream saved(dir/(stem+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(state.data()),static_cast<std::streamsize>(state.size()));
 require(bool(saved),"maturity physical snapshot write failed");
}
bool witness_checkpoint(unsigned tick){
 // Observe both sides of the original refusal and the independently observed
 // rest boundary. These checkpoints are observation times, never biology edits.
 return tick==8191||tick==8192||tick==8293||tick==8294||tick==8549||tick==8550||tick==16384;
}
}

int main(int argc,char**argv){
 try{
  require(argc==5,"usage: megaflora_maturity_witness OUTPUT WORKERS SOURCE_LABEL observe|rested-successor");
  Options o;o.output=argv[1];o.workers=static_cast<unsigned>(std::stoul(argv[2]));o.source_label=argv[3];
  o.captures=false;const std::string mode=argv[4];
  require(o.workers==1||o.workers==4,"maturity workers must be original one/four population");
  require(safe_label(o.source_label),"invalid source label");
  require(mode=="observe"||mode=="rested-successor","invalid supplementary maturity mode");
  require(!std::filesystem::exists(o.output),"maturity evidence output must be new");
  std::filesystem::create_directories(o.output);
  const auto population=cases();const auto found=std::find_if(population.begin(),population.end(),[](const Case&c){
   return c.name=="rested-cut-recovery-2048x1024";
  });
  require(found!=population.end(),"original early-cut fixture missing");
  const auto c=*found;
  require(c.width==2048&&c.height==1024&&c.ticks==16384&&c.cut_tick==8192&&c.kind=="rested-cut-recovery",
          "original early-cut registration changed");
  const auto cfg=config(o);World w(cfg);w.reserve_region({0,0,c.width,c.height});
  w.set_simulation_region(RectI64{0,0,c.width,c.height});
  write_recipe(o.output/"seed-recipe.rects",c,seed_environment(w,c));
  const auto initial=census(w,c);TickStats latest{};
  std::ofstream ticks(o.output/"ticks.csv"),snapshots(o.output/"snapshots.jsonl"),events(o.output/"events.jsonl");
  require(bool(ticks)&&bool(snapshots)&&bool(events),"cannot open maturity observers");csv_header(ticks);
  snapshot_json(snapshots,w,c,initial,0,latest);
  bool original_guard=false;unsigned first_inactive=0,first_quiet=0,quiet_streak=0,cut_tick=0;
  unsigned last_active_after_cut=0;std::uint64_t removed=0,regrown=0,peak_regrown=0,water=initial.water;
  std::vector<std::pair<int,int>> removed_sites;
  for(unsigned tick=1;tick<=c.ticks;++tick){
   if(tick==8192){
    original_guard=latest.active_blocks_after==0;
    events<<"{\"before_tick\":8192,\"kind\":\"original-precondition-observation\",\"active_blocks\":"
          <<latest.active_blocks_after<<",\"previous_moved_cells\":"<<latest.moved_cells
          <<",\"original_guard_passes\":"<<(original_guard?"true":"false")<<",\"original_cut_executed\":false}\n";
   }
   if(mode=="rested-successor"&&cut_tick==0&&tick>8192&&quiet_streak>=256){
    require(latest.active_blocks_after==0&&latest.visited_cells==0,"supplementary cut did not follow observed rest");
    for(int y=789;y<=791;++y)for(int x=c.width/8;x<c.width*7/8;++x)
     if(mf::is_flora(w.stored_material(x,y)))removed_sites.push_back({x,y});
    cut_tick=tick;removed=cut(w,c);
    require(removed==removed_sites.size()&&removed>0,"supplementary cut removed no living tissue");
    events<<"{\"before_tick\":"<<tick<<",\"kind\":\"supplementary-rested-cut\",\"changed_flora_cells\":"
          <<removed<<",\"consecutive_zero_work_rest\":"<<quiet_streak
          <<",\"rect\":[256,789,1536,3],\"owner_adjudication_required\":true}\n";
    quiet_streak=0;
   }
   const auto begin=Clock::now();latest=w.tick();const auto elapsed=nanos(begin,Clock::now());
   require(!w.has_failed(),"World failed during supplementary maturity witness");csv_row(ticks,latest,elapsed);
   if(!first_inactive&&latest.active_blocks_after==0)first_inactive=tick;
   const bool quiet=latest.active_blocks_after==0&&latest.visited_cells==0;
   if(!first_quiet&&quiet)first_quiet=tick;
   quiet_streak=quiet?quiet_streak+1:0;
   if(cut_tick){
    if(!quiet)last_active_after_cut=tick;
    regrown=0;for(const auto&site:removed_sites)regrown+=mf::is_flora(w.stored_material(site.first,site.second));
    peak_regrown=std::max(peak_regrown,regrown);
   }
   if(witness_checkpoint(tick)||tick==64||tick==256||tick==1024||tick==4096){
    const auto observed=census(w,c);require(observed.water==water,"exact Water changed in maturity witness");
    snapshot_json(snapshots,w,c,observed,tick,latest);
    if(witness_checkpoint(tick))witness_state(w,c,o.output,tick);
   }
  }
  const auto final=census(w,c);require(final.water==water,"final exact Water changed");
  require(mode!="rested-successor"||cut_tick!=0,"supplementary rest threshold was not reached");
  std::ofstream result(o.output/"maturity.json");
  result<<"{\"schema\":\"cybersand.material-closure-003.maturity-witness.v1\",\"source_label\":\""<<o.source_label
        <<"\",\"mode\":\""<<mode<<"\",\"configured_workers\":"<<o.workers
        <<",\"completed_ticks\":16384,\"original_precondition_passes\":"<<(original_guard?"true":"false")
        <<",\"original_cut_executed\":false,\"first_inactive_boundary\":"<<first_inactive
        <<",\"first_zero_work_rest_tick\":"<<first_quiet<<",\"supplementary_cut_before_tick\":"<<cut_tick
        <<",\"removed_flora_cells\":"<<removed<<",\"erased_sites_with_flora_at_end\":"<<regrown
        <<",\"maximum_erased_sites_with_flora\":"<<peak_regrown<<",\"last_active_tick_after_cut\":"<<last_active_after_cut
        <<",\"final_consecutive_zero_work_rest_ticks\":"<<quiet_streak<<",\"final_flora\":"<<final.flora
        <<",\"final_stored_resource\":"<<final.energy<<",\"final_funded_candidate_frontier_cells\":"<<final.funded_frontier_cells
        <<",\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec
        <<"\",\"timing_is_primary_performance_evidence\":false,\"original_failure_replaced\":false,\"owner_adjudication_required\":true}\n";
  ticks.flush();snapshots.flush();events.flush();result.flush();
  require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(result),"maturity evidence write failed");
  std::cout<<"MATURITY_SUPPLEMENT_COMPLETE original_guard="<<(original_guard?"passed":"failed")
           <<" first_quiet="<<first_quiet<<" supplementary_cut="<<cut_tick<<"\n";
  return 0;
 }catch(const std::exception&e){std::cerr<<"MATURITY_SUPPLEMENT_FAIL "<<e.what()<<'\n';return 1;}
}
