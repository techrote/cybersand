// Separate functional observer: original late cut, no native-law change.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main

namespace {
template<class T> void late_little(std::ostream&out,T value){
 const auto bits=static_cast<std::uint64_t>(value);
 for(std::size_t i=0;i<sizeof(T);++i)out.put(static_cast<char>((bits>>(i*8))&255U));
}
void late_state(const World&w,const Case&c,const std::filesystem::path&dir,unsigned tick){
 // Identical CYMF1 tuple layout and supported physical-state method as the
 // retained independent maturity observer; all cells, including Empty, count.
 require(std::filesystem::space(dir).available>=64U*1024U*1024U,"insufficient free space for next late-cut snapshot");
 const auto stem="tick-"+std::to_string(tick);
 std::ofstream cells(dir/(stem+".cells"),std::ios::binary);
 cells.write("CYMF1\0",6);
 for(const std::int64_t value:{0,0,c.width,c.height})late_little(cells,value);
 for(int y=0;y<c.height;++y)for(int x=0;x<c.width;++x){
  late_little(cells,static_cast<std::uint8_t>(w.stored_material(x,y)));
  late_little(cells,w.stored_state_a(x,y));late_little(cells,w.stored_state_b(x,y));
  late_little(cells,w.stored_temperature(x,y));
 }
 cells.flush();require(bool(cells),"late-cut literal tuple write failed");
 const auto state=w.save_physical_state();
 std::ofstream saved(dir/(stem+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(state.data()),static_cast<std::streamsize>(state.size()));
 saved.flush();require(bool(saved),"late-cut physical snapshot write failed");
}
bool late_checkpoint(unsigned tick){
 return tick==0||tick==8191||tick==8293||tick==32767||tick==32768||tick==32769||
        tick==33458||tick==33459||tick==49152;
}
struct LateTuple {
 std::uint8_t material=0;std::uint16_t a=0;std::uint8_t b=0;std::int16_t temperature=0;
 bool operator==(const LateTuple&)const=default;
};
LateTuple late_tuple(const World&w,int x,int y){
 return {static_cast<std::uint8_t>(w.stored_material(x,y)),w.stored_state_a(x,y),
         w.stored_state_b(x,y),w.stored_temperature(x,y)};
}
bool late_flora(const LateTuple&t){return mf::is_flora(static_cast<Material>(t.material));}
unsigned late_credit(const LateTuple&t){return late_flora(t)?mf::energy(t.a):0U;}
void late_tuple_json(std::ostream&out,const LateTuple&t){
 out<<'['<<static_cast<unsigned>(t.material)<<','<<t.a<<','<<static_cast<unsigned>(t.b)<<','<<t.temperature<<']';
}
constexpr int late_x=255,late_y=788,late_width=1538,late_height=5;
using LateFrame=std::vector<LateTuple>;
std::size_t late_index(int x,int y){
 require(x>=late_x&&x<late_x+late_width&&y>=late_y&&y<late_y+late_height,"late-cut observation escaped radius-one frame");
 return static_cast<std::size_t>(y-late_y)*late_width+static_cast<std::size_t>(x-late_x);
}
LateFrame late_frame(const World&w){
 LateFrame out;out.reserve(static_cast<std::size_t>(late_width)*late_height);
 for(int y=late_y;y<late_y+late_height;++y)for(int x=late_x;x<late_x+late_width;++x)out.push_back(late_tuple(w,x,y));
 return out;
}
void late_neighbours(std::ostream&out,const LateFrame&frame,int x,int y){
 out<<'[';bool first=true;
 for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
  if(!first)out<<',';
  first=false;late_tuple_json(out,frame[late_index(x+dx,y+dy)]);
 }
 out<<']';
}
struct LateSite {int x=0,y=0;LateTuple original{};unsigned first_return=0;};
}

int main(int argc,char**argv){
 try{
  require(argc==4,"usage: megaflora_late_cut_witness OUTPUT WORKERS SOURCE_LABEL");
  Options o;o.output=argv[1];o.workers=static_cast<unsigned>(std::stoul(argv[2]));o.source_label=argv[3];o.captures=false;
  require(o.workers==1||o.workers==4,"late-cut worker population differs");require(safe_label(o.source_label),"invalid source label");
  require(!std::filesystem::exists(o.output),"late-cut evidence output must be new");std::filesystem::create_directories(o.output);
  const auto population=cases();const auto found=std::find_if(population.begin(),population.end(),[](const Case&c){return c.name=="botanical-rested-cut-recovery-2048x1024";});
  require(found!=population.end(),"original late-cut case missing");const auto c=*found;
  require(c.width==2048&&c.height==1024&&c.ticks==49152&&c.cut_tick==32768&&c.kind=="rested-cut-recovery"&&c.replay,
          "original late-cut registration changed");
  const auto cfg=config(o);World w(cfg);w.reserve_region({0,0,c.width,c.height});w.set_simulation_region(RectI64{0,0,c.width,c.height});
  write_recipe(o.output/"seed-recipe.rects",c,seed_environment(w,c));
  const auto initial=census(w,c);TickStats latest{};
  std::ofstream ticks(o.output/"ticks.csv"),snapshots(o.output/"snapshots.jsonl"),events(o.output/"events.jsonl");
  std::ofstream erased(o.output/"erased-sites.csv"),occupancy(o.output/"occupancy.csv"),transitions(o.output/"site-transitions.jsonl");
  require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(erased)&&bool(occupancy)&&bool(transitions),"cannot open late-cut evidence");
  csv_header(ticks);erased<<"x,y,material,state_a,state_b,temperature,stored_credit\n";
  occupancy<<"tick,erased_sites,occupied_flora,stored_credit,different_original_species,empty_to_flora,flora_to_empty,flora_to_flora,other_material_changes\n";
  snapshot_json(snapshots,w,c,initial,0,latest);late_state(w,c,o.output,0);
  std::vector<LateSite> sites;LateFrame previous;
  unsigned quiet_before=0,pre_cut_quiet=0,last_active_after_cut=0;
  std::uint64_t removed=0,removed_credit=0,occupied=0,site_credit=0,peak=0,unique=0,birth_transitions=0,death_transitions=0;
  for(unsigned tick=1;tick<=c.ticks;++tick){
   if(tick==c.cut_tick){
    require(latest.active_blocks_after==0,"rested cut fixture has not reached sleep");pre_cut_quiet=quiet_before;
    for(int y=789;y<=791;++y)for(int x=c.width/8;x<c.width*7/8;++x){
     const auto tuple=late_tuple(w,x,y);if(!late_flora(tuple))continue;
     sites.push_back({x,y,tuple,0});removed_credit+=late_credit(tuple);
     erased<<x<<','<<y<<','<<static_cast<unsigned>(tuple.material)<<','<<tuple.a<<','<<static_cast<unsigned>(tuple.b)<<','<<tuple.temperature<<','<<late_credit(tuple)<<'\n';
    }
    removed=cut(w,c);require(removed==sites.size()&&removed>0,"late-cut erased-site inventory differs");
    previous=late_frame(w);
    for(const auto&site:sites)require(previous[late_index(site.x,site.y)].material==static_cast<std::uint8_t>(Material::Empty),"original cut left living tissue at an erased site");
    events<<"{\"before_tick\":32768,\"kind\":\"cut\",\"changed_flora_cells\":"<<removed
          <<",\"active_blocks_before_cut\":"<<latest.active_blocks_after<<",\"direct_edit_block_wakes\":null,\"rect\":[256,789,1536,3]}\n";
   }
   latest=w.tick();require(!w.has_failed(),"World failed in late-cut observer");csv_row(ticks,latest,0);
   const bool quiet=latest.visited_cells==0&&latest.active_blocks_after==0;
   if(tick<c.cut_tick)quiet_before=quiet?quiet_before+1:0;
   else{
    if(!quiet)last_active_after_cut=tick;
    auto current=late_frame(w);occupied=0;site_credit=0;
    std::uint64_t different=0,births=0,deaths=0,taxa=0,other=0;
    for(auto&site:sites){
     const auto&before=previous[late_index(site.x,site.y)];const auto&after=current[late_index(site.x,site.y)];
     const bool was=late_flora(before),now=late_flora(after);
     if(now){++occupied;site_credit+=late_credit(after);different+=after.material!=site.original.material;if(site.first_return==0){site.first_return=tick;++unique;}}
     if(before.material==after.material)continue;
     const bool birth=before.material==static_cast<std::uint8_t>(Material::Empty)&&now;
     const bool death=was&&after.material==static_cast<std::uint8_t>(Material::Empty);
     births+=birth;deaths+=death;taxa+=was&&now;other+=!birth&&!death&&!(was&&now);
     transitions<<"{\"tick\":"<<tick<<",\"x\":"<<site.x<<",\"y\":"<<site.y<<",\"before\":";late_tuple_json(transitions,before);
     transitions<<",\"after\":";late_tuple_json(transitions,after);
     transitions<<",\"before_neighbourhood\":";late_neighbours(transitions,previous,site.x,site.y);
     transitions<<",\"after_neighbourhood\":";late_neighbours(transitions,current,site.x,site.y);
     transitions<<",\"tick_boundary_observation_only\":true}\n";
    }
    birth_transitions+=births;death_transitions+=deaths;peak=std::max(peak,occupied);
    occupancy<<tick<<','<<removed<<','<<occupied<<','<<site_credit<<','<<different<<','<<births<<','<<deaths<<','<<taxa<<','<<other<<'\n';
    previous=std::move(current);
   }
   if(late_checkpoint(tick)||tick==64||tick==256||tick==1024||tick==4096){
    const auto sample=census(w,c);require(sample.water==initial.water,"Water changed in late-cut observer");snapshot_json(snapshots,w,c,sample,tick,latest);
    if(late_checkpoint(tick))late_state(w,c,o.output,tick);
   }
   if(tick%256U==0U||late_checkpoint(tick)){
    ticks.flush();snapshots.flush();events.flush();erased.flush();occupancy.flush();transitions.flush();
    require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(erased)&&bool(occupancy)&&bool(transitions),"late-cut raw evidence write failed");
    require(std::filesystem::space(o.output).available>=64U*1024U*1024U,"insufficient free space at late-cut evidence flush");
   }
  }
  const auto final=census(w,c);const auto content=w.content_hash();require(final.water==initial.water,"final Water changed");
  std::ofstream endpoint(o.output/"site-final.csv");endpoint<<"x,y,original_material,first_return_tick,material,state_a,state_b,temperature,stored_credit\n";
  for(const auto&site:sites){const auto t=late_tuple(w,site.x,site.y);endpoint<<site.x<<','<<site.y<<','<<static_cast<unsigned>(site.original.material)<<','<<site.first_return<<','<<static_cast<unsigned>(t.material)<<','<<t.a<<','<<static_cast<unsigned>(t.b)<<','<<t.temperature<<','<<late_credit(t)<<'\n';}
  endpoint.flush();require(bool(endpoint),"late-cut endpoint write failed");
  std::ofstream restored(o.output/"replay.json");replay(w,cfg,restored);restored.flush();require(bool(restored),"late-cut original Restore observer write failed");
  std::ofstream result(o.output/"late-cut.json");
  result<<"{\"schema\":\"cybersand.material-closure-003.late-cut-witness.v1\",\"source_label\":\""<<o.source_label
        <<"\",\"configured_workers\":"<<o.workers<<",\"completed_ticks\":49152,\"cut_before_tick\":32768,\"original_guard_passes\":true"
        <<",\"consecutive_pre_cut_quiet_ticks\":"<<pre_cut_quiet<<",\"removed_flora_cells\":"<<removed<<",\"erased_stored_credit\":"<<removed_credit
        <<",\"erased_sites_with_flora_at_end\":"<<occupied<<",\"maximum_erased_sites_with_flora\":"<<peak<<",\"unique_erased_sites_observed_with_flora\":"<<unique
        <<",\"empty_to_flora_tick_boundary_transitions\":"<<birth_transitions<<",\"flora_to_empty_tick_boundary_transitions\":"<<death_transitions
        <<",\"erased_sites_final_stored_credit\":"<<site_credit<<",\"last_active_tick_after_cut\":"<<last_active_after_cut
        <<",\"final_flora\":"<<final.flora<<",\"final_stored_resource\":"<<final.energy<<",\"final_funded_candidate_frontier_cells\":"<<final.funded_frontier_cells
        <<",\"content_hash\":\""<<std::hex<<content<<std::dec<<"\",\"native_tick_timing_measured\":false,\"complete_internal_birth_ledger\":false,\"original_admission_changed\":false,\"physical_owner_acceptance\":false}\n";
  result.flush();require(bool(result),"late-cut result write failed");
  std::cout<<"LATE_CUT_OBSERVER_COMPLETE removed="<<removed<<" occupied_end="<<occupied<<" unique_occupied="<<unique<<" transitions="<<birth_transitions<<'\n';
  return 0;
 }catch(const std::exception&e){std::cerr<<"LATE_CUT_OBSERVER_FAIL "<<e.what()<<'\n';return 1;}
}
