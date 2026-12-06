// MEGAFLORA-LIVING-LANDSCAPES-ADMISSION-CLOSURE-007 prospective science.
// The original executable and historical refusal remain unchanged.
// The historical fixed-time executable and all native biological laws remain
// unchanged. This observer calls its actual recipe, configuration and cut.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main
#include <set>

namespace {
constexpr unsigned kQuietUpdates = 256;
constexpr unsigned kHistoricalPostDamageUpdates = 16384 - 8192 + 1;
constexpr unsigned kMaturityWatchdog = 16384;

template<class T> void little(std::ostream& out, T value) {
 const auto bits=static_cast<std::uint64_t>(value);
 for(std::size_t i=0;i<sizeof(T);++i) out.put(static_cast<char>((bits>>(i*8))&255U));
}
void dense(const World& w,const Case& c,const std::filesystem::path& dir,const std::string& stem) {
 std::ofstream cells(dir/(stem+".cells"),std::ios::binary);
 cells.write("CYMF1\0",6);
 for(const std::int64_t value:{0,0,c.width,c.height}) little(cells,value);
 for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) {
  little(cells,static_cast<std::uint8_t>(w.stored_material(x,y)));
  little(cells,w.stored_state_a(x,y));little(cells,w.stored_state_b(x,y));
  little(cells,w.stored_temperature(x,y));
 }
 require(bool(cells),"recovery dense tuple write failed");
 const auto state=w.save_physical_state();
 std::ofstream saved(dir/(stem+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(state.data()),static_cast<std::streamsize>(state.size()));
 require(bool(saved),"recovery physical snapshot write failed");
}
struct Site {
 int x,y;Material original;std::uint8_t state;
 bool occupied=false,ever=false;
 Material previous_material=Material::Empty;std::uint8_t previous_state=0;
};
struct SiteCounts {
 std::uint64_t occupied=0,same_material=0,same_role=0,same_parent=0;
 std::uint64_t arrivals=0,departures=0,ever=0;
};
SiteCounts site_counts(const World& w,std::vector<Site>& sites,unsigned tick,std::ostream& transitions) {
 SiteCounts count;
 for(std::size_t index=0;index<sites.size();++index) {
  auto& site=sites[index];
  const auto material=w.stored_material(site.x,site.y);
  const auto state=w.stored_state_b(site.x,site.y);
  if(material!=site.previous_material||state!=site.previous_state) {
   transitions<<tick<<','<<index<<','<<static_cast<unsigned>(site.previous_material)<<','
              <<static_cast<unsigned>(site.previous_state)<<','<<static_cast<unsigned>(material)<<','
              <<static_cast<unsigned>(state)<<'\n';
  }
  const bool occupied=mf::is_flora(material);
  count.occupied+=occupied;count.arrivals+=occupied&&!site.occupied;
  count.departures+=!occupied&&site.occupied;
  count.same_material+=occupied&&material==site.original;
  count.same_role+=occupied&&material==site.original&&mf::role(state)==mf::role(site.state);
  count.same_parent+=occupied&&material==site.original&&mf::role(state)==mf::role(site.state)&&
                     (mf::role(state)==mf::Role::Anchor||mf::parent(state)==mf::parent(site.state));
  site.occupied=occupied;site.ever=site.ever||occupied;count.ever+=site.ever;
  site.previous_material=material;site.previous_state=state;
 }
 return count;
}
}

int main(int argc,char** argv) {
 try {
  require(argc==5,"usage: megaflora_recovery_protocols OUTPUT WORKERS SOURCE fixed-time-disturbance|matched-post-damage");
  Options o;o.output=argv[1];o.workers=static_cast<unsigned>(std::stoul(argv[2]));o.source_label=argv[3];o.captures=false;
  const std::string mode=argv[4];
  require(o.workers==1||o.workers==4,"recovery workers must preserve original one/four population");
  require(safe_label(o.source_label),"invalid recovery source label");
  const bool fixed=mode=="fixed-time-disturbance";
  require(fixed||mode=="matched-post-damage","invalid recovery protocol");
  require(!std::filesystem::exists(o.output),"recovery output must be new");
  std::filesystem::create_directories(o.output);
  const auto population=cases();
  const auto found=std::find_if(population.begin(),population.end(),[](const Case& c){return c.name=="rested-cut-recovery-2048x1024";});
  require(found!=population.end(),"historical recovery fixture missing");
  const auto c=*found;
  require(c.width==2048&&c.height==1024&&c.ticks==16384&&c.cut_tick==8192&&c.kind=="rested-cut-recovery",
          "historical recovery registration changed");
  World w(config(o));w.reserve_region({0,0,c.width,c.height});w.set_simulation_region(RectI64{0,0,c.width,c.height});
  write_recipe(o.output/"seed-recipe.rects",c,seed_environment(w,c));
  std::ofstream ticks(o.output/"ticks.csv"),snapshots(o.output/"snapshots.jsonl"),events(o.output/"events.jsonl");
  std::ofstream positions(o.output/"erased-sites.csv"),removed_file(o.output/"removed-sites.csv"),transitions(o.output/"site-events.csv");
  require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(positions)&&bool(removed_file)&&bool(transitions),"cannot open recovery evidence");
  csv_header(ticks);
  positions<<"tick,occupied,same_material,same_material_role,same_material_role_parent,arrivals,departures,ever_occupied\n";
  removed_file<<"x,y,material,state_b\n";
  transitions<<"tick,site,before_material,before_state_b,after_material,after_state_b\n";
  const auto initial=census(w,c);TickStats latest{};snapshot_json(snapshots,w,c,initial,0,latest);
  unsigned first_inactive=0,first_quiet=0,streak=0,qualifying_start=0,cut_tick=0,last_active_after_cut=0;
  unsigned end_tick=c.ticks,completed=0;
  bool historical_guard=false;
  std::uint64_t removed=0,total_arrivals=0,total_departures=0,peak_occupied=0,native_ns=0;
  std::vector<Site> sites;
  SiteCounts last_sites;
  std::vector<std::uint64_t> quiet_tuples;
  auto tuple_at=[&](int x,int y) {
   return std::uint64_t(static_cast<std::uint8_t>(w.stored_material(x,y)))|
    (std::uint64_t(w.stored_state_a(x,y))<<8U)|
    (std::uint64_t(w.stored_state_b(x,y))<<24U)|
    (std::uint64_t(static_cast<std::uint16_t>(w.stored_temperature(x,y)))<<32U);
  };
  auto capture_quiet=[&]() {
   quiet_tuples.clear();quiet_tuples.reserve(std::size_t(c.width)*c.height);
   for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x) quiet_tuples.push_back(tuple_at(x,y));
  };
  std::ofstream quiet_checks(o.output/"quiet-checks.csv");
  require(bool(quiet_checks),"cannot open literal quiet evidence");
  quiet_checks<<"tick,tuples_compared,stable\n";
  std::set<unsigned> checkpoints{8191,8192,8293,8294,8549,8550,16384};
  for(unsigned tick=1;tick<=end_tick;++tick) {
   if(tick==8192) {
    historical_guard=latest.active_blocks_after==0;
    events<<"{\"before_tick\":8192,\"kind\":\"historical-precondition-observation\",\"active_blocks\":"
          <<latest.active_blocks_after<<",\"previous_moved_cells\":"<<latest.moved_cells
          <<",\"historical_guard_passes\":"<<(historical_guard?"true":"false")<<",\"historical_cut_executed\":false}\n";
   }
   if(cut_tick==0&&((fixed&&tick==8192)||(!fixed&&streak>=kQuietUpdates))) {
    require(fixed||(latest.active_blocks_after==0&&latest.visited_cells==0&&streak>=kQuietUpdates),"mature intervention did not follow sustained quiet");
    cut_tick=tick;qualifying_start=fixed?0:tick-kQuietUpdates;
    end_tick=cut_tick+kHistoricalPostDamageUpdates-1;
    checkpoints.insert(cut_tick-1);checkpoints.insert(cut_tick);checkpoints.insert(end_tick);
    dense(w,c,o.output,"tick-"+std::to_string(cut_tick-1));
    dense(w,c,o.output,"pre-cut");
    for(int y=789;y<=791;++y) for(int x=256;x<1792;++x) {
     const auto material=w.stored_material(x,y);
     if(mf::is_flora(material)) {
      const auto state=w.stored_state_b(x,y);
      sites.push_back({x,y,material,state});
      removed_file<<x<<','<<y<<','<<static_cast<unsigned>(material)<<','<<static_cast<unsigned>(state)<<'\n';
     }
    }
    removed=cut(w,c);require(removed==sites.size()&&removed>0,"recovery cut differed from actual erased sites");
    dense(w,c,o.output,"immediately-after-cut");
    events<<"{\"before_tick\":"<<tick<<",\"kind\":\"prospective-cut\",\"changed_flora_cells\":"
          <<removed<<",\"consecutive_zero_work_rest\":"<<(fixed?0:streak)<<",\"qualifying_start_tick\":"<<qualifying_start
          <<",\"rect\":[256,789,1536,3],\"planned_final_tick\":"<<end_tick
          <<",\"planned_post_damage_updates\":"<<(end_tick-cut_tick+1)<<",\"owner_adjudication_required\":false}\n";
    streak=0;
   }
   if(!fixed&&!cut_tick&&streak==0&&latest.active_blocks_after==0) capture_quiet();
   const auto begin=Clock::now();latest=w.tick();const auto elapsed=nanos(begin,Clock::now());native_ns+=elapsed;
   require(!w.has_failed(),"World failed during recovery observation");csv_row(ticks,latest,elapsed);completed=tick;
   if(!first_inactive&&latest.active_blocks_after==0) first_inactive=tick;
   const bool quiet=latest.active_blocks_after==0&&latest.visited_cells==0;
   if(!first_quiet&&quiet) first_quiet=tick;
   if(!fixed&&!cut_tick&&quiet) {
    require(quiet_tuples.size()==std::size_t(c.width)*c.height,"quiet update lacks pre-update literal witness");
    std::size_t i=0;
    for(int y=0;y<c.height;++y) for(int x=0;x<c.width;++x,++i)
     require(quiet_tuples[i]==tuple_at(x,y),"stored tuple changed during zero-work update");
    quiet_checks<<tick<<','<<quiet_tuples.size()<<",1\n";
    if(streak==0) dense(w,c,o.output,"quiet-start");
   }
   if(!quiet&&!cut_tick) quiet_tuples.clear();
   streak=quiet?streak+1:0;
   if(cut_tick) {
    if(!quiet) last_active_after_cut=tick;
    last_sites=site_counts(w,sites,tick,transitions);total_arrivals+=last_sites.arrivals;total_departures+=last_sites.departures;
    peak_occupied=std::max(peak_occupied,last_sites.occupied);
    positions<<tick<<','<<last_sites.occupied<<','<<last_sites.same_material<<','<<last_sites.same_role<<','
             <<last_sites.same_parent<<','<<last_sites.arrivals<<','<<last_sites.departures<<','<<last_sites.ever<<'\n';
   }
   if(checkpoints.contains(tick)||tick==64||tick==256||tick==1024||tick==4096||tick==end_tick) {
    const auto observed=census(w,c);require(observed.water==initial.water,"exact Water changed during recovery");
    snapshot_json(snapshots,w,c,observed,tick,latest);
    if(checkpoints.contains(tick)||tick==end_tick) dense(w,c,o.output,"tick-"+std::to_string(tick));
   }
   require(cut_tick!=0||fixed||tick<kMaturityWatchdog||streak>=kQuietUpdates,"sustained maturity was not observed within registered watchdog");
   if(!cut_tick&&!fixed&&tick==kMaturityWatchdog&&streak>=kQuietUpdates) end_tick=tick+1;
  }
  const auto final=census(w,c);require(cut_tick!=0&&final.water==initial.water,"incomplete recovery observation");
  std::ofstream result(o.output/"recovery.json");
  result<<std::setprecision(17)<<"{\"schema\":\"cybersand.megaflora-007.recovery-observer.v1\",\"source_label\":\""<<o.source_label
        <<"\",\"protocol\":\""<<mode<<"\",\"configured_workers\":"<<o.workers<<",\"completed_ticks\":"<<completed
        <<",\"historical_precondition_passes\":"<<(historical_guard?"true":"false")<<",\"historical_cut_executed\":false"
        <<",\"first_inactive_boundary\":"<<first_inactive<<",\"first_zero_work_rest_tick\":"<<first_quiet
        <<",\"qualifying_start_tick\":"<<qualifying_start<<",\"cut_before_tick\":"<<cut_tick
        <<",\"post_damage_updates\":"<<(completed-cut_tick+1)<<",\"historical_post_damage_updates\":"<<kHistoricalPostDamageUpdates
        <<",\"removed_flora_cells\":"<<removed<<",\"erased_sites_occupied_at_end\":"<<last_sites.occupied
        <<",\"erased_sites_same_material_role_at_end\":"<<last_sites.same_role<<",\"erased_sites_ever_occupied\":"<<last_sites.ever
        <<",\"erased_site_arrivals\":"<<total_arrivals<<",\"erased_site_departures\":"<<total_departures
        <<",\"maximum_erased_sites_occupied\":"<<peak_occupied<<",\"last_active_tick_after_cut\":"<<last_active_after_cut
        <<",\"final_consecutive_zero_work_rest_ticks\":"<<streak<<",\"final_flora\":"<<final.flora
        <<",\"final_stored_resource\":"<<final.energy<<",\"final_funded_candidate_frontier_cells\":"<<final.funded_frontier_cells
        <<",\"native_nanoseconds_with_observer_effects\":"<<native_ns<<",\"content_hash\":\""<<std::hex<<w.content_hash()<<std::dec
        <<"\",\"timing_is_primary_performance_evidence\":false,\"organism_lineage_established\":false"
        <<",\"original_requirement_changed\":false,\"owner_adjudication_required\":false}\n";
  quiet_checks.flush();require(bool(quiet_checks),"quiet witness write failed");
  ticks.flush();snapshots.flush();events.flush();positions.flush();removed_file.flush();transitions.flush();result.flush();
  require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(positions)&&bool(removed_file)&&bool(transitions)&&bool(result),"recovery output write failed");
  std::cout<<"RECOVERY_PROTOCOL_COMPLETE mode="<<mode<<" cut="<<cut_tick<<" completed="<<completed<<"\n";
  return 0;
 } catch(const std::exception& error) {std::cerr<<"RECOVERY_PROTOCOL_FAIL "<<error.what()<<'\n';return 1;}
}
