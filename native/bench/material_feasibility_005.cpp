// Separate experimental native apparatus; uses the existing World and census.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main
#include <memory>

namespace {
std::uint64_t potential(const Census&s){return s.energy+s.soil_potential+s.feed_potential;}
std::vector<Row> mixed(World&w,const Case&c){
 std::vector<Row> rows;
 auto fill=[&](int x,int y,int a,int b,Material m){paint(w,rows,x,y,a,b,m);};
 auto seed=[&](int x,int y,Material m){fill(x,y,1,1,m);};
 fill(0,0,c.width,1,Material::Wall);fill(0,c.height-1,c.width,1,Material::Wall);
 fill(0,1,1,c.height-2,Material::Wall);fill(c.width-1,1,1,c.height-2,Material::Wall);
 const int g=c.height-160;
 fill(1,g,c.width-2,64,Material::PackedEarth);fill(1,g+64,c.width-2,1,Material::Wall);
 for(int x=8;x<c.width-8;x+=16)seed(x,g+2,Material::NutrientVein);
 constexpr std::array<Material,4> trees{Material::BroadOak,Material::GiantRedwood,Material::BanyanTree,Material::WeepingWillow};
 for(int x=127;x<c.width-64;x+=128){
  seed(x,g-1,trees[static_cast<unsigned>(x/128)%trees.size()]);
  seed(x-40,g-1,Material::MeadowGrass);seed(x+32,g-1,Material::MycoNetwork);
  seed(x+31,g-1,Material::NanoFeed);
 }
 // Distinct aquatic habitat with no initial Water overwritten by seeds.
 const int a=c.height-7;
 fill(1,a+5,c.width-2,1,Material::Wall);fill(1,a,c.width-2,5,Material::Water);
 for(int x=127;x<c.width-16;x+=256){seed(x,a-1,Material::WaterLily);seed(x-1,a-1,Material::NanoFeed);}
 require(rows.size()<=32768,"rectangle cap exceeded");return rows;
}
std::uint64_t links(const World&w,const Case&c,int chunk){
 std::uint64_t result=0;
 for(int y=1;y<c.height-1;++y)for(int x=1;x<c.width-1;++x){
  const auto m=w.stored_material(x,y);if(!mf::is_flora(m))continue;
  const auto s=w.stored_state_b(x,y);if(mf::role(s)==mf::Role::Anchor)continue;
  const auto p=mf::parent(s);const int px=x+mf::kDx[p],py=y+mf::kDy[p];
  if((x/chunk!=px/chunk||y/chunk!=py/chunk)&&w.stored_material(px,py)==m)++result;
 }
 return result;
}
struct Site{int x=-1,y=-1;Material material=Material::Empty;};
Site cut_site(const World&w,const Case&c){
 // Witness a local woody link with both a same-species parent and child.
 for(int y=2;y<c.height-2;++y)for(int x=2;x<c.width-2;++x){
  const auto m=w.stored_material(x,y);if(!mf::is_woody(m))continue;
  const auto s=w.stored_state_b(x,y);const auto role=mf::role(s);
  if(role!=mf::Role::Stem&&role!=mf::Role::Branch)continue;
  const auto p=mf::parent(s);
  if(w.stored_material(x+mf::kDx[p],y+mf::kDy[p])!=m)continue;
  for(unsigned k=0;k<8;++k){
   const int cx=x+mf::kDx[k],cy=y+mf::kDy[k];
   if(w.stored_material(cx,cy)!=m)continue;
   const auto cs=w.stored_state_b(cx,cy);if(mf::role(cs)==mf::Role::Anchor)continue;
   const auto cp=mf::parent(cs);
   if(cx+mf::kDx[cp]==x&&cy+mf::kDy[cp]==y)return{x,y,m};
  }
 }
 return {};
}
std::string rss(){
 std::ifstream in("/proc/self/status");std::string line;
 while(std::getline(in,line))if(line.starts_with("VmRSS:")){
  const auto i=line.find_first_of("0123456789");
  if(i!=std::string::npos)return line.substr(i,line.find_first_not_of("0123456789",i)-i);
 }
 return "null";
}
}
int main(int argc,char**argv){
 try{
  require(argc==8,"usage: feasibility OUTPUT WIDTH HEIGHT TICKS WORKERS SECONDS none|active-cut|rested-cut");
  Options o;o.output=argv[1];o.workers=static_cast<unsigned>(std::stoul(argv[5]));o.seconds=std::stod(argv[6]);o.captures=false;
  const int width=std::stoi(argv[2]),height=std::stoi(argv[3]);const unsigned planned_ticks=static_cast<unsigned>(std::stoul(argv[4]));
  const std::string protocol=argv[7];
  require((width==512&&height==512)||(width==1024&&height==1024)||((width==2048||width==4096||width==8192)&&height==1024),"unregistered extent");
  require(planned_ticks>0&&planned_ticks<=32768&&o.workers>=1&&o.workers<=4&&o.seconds>=1&&o.seconds<=600,"unregistered budget");
  require(protocol=="none"||protocol=="active-cut"||protocol=="rested-cut","unknown protocol");
  require(!std::filesystem::exists(o.output),"fresh output required");std::filesystem::create_directories(o.output);
  const Case c{"mixed-aquatic-"+std::to_string(width)+"x"+std::to_string(height),"mixed-aquatic",width,height,0,planned_ticks,0,Material::BroadOak,false};
  const auto cfg=config(o);const auto rss_before=rss();auto owner=std::make_unique<World>(cfg);World&w=*owner;
  w.reserve_region({0,0,width,height});w.set_simulation_region(RectI64{0,0,width,height});
  write_recipe(o.output/"seed-recipe.rects",c,mixed(w,c));
  std::ofstream ticks(o.output/"ticks.csv"),snapshots(o.output/"snapshots.jsonl"),events(o.output/"events.jsonl");
  require(bool(ticks)&&bool(snapshots)&&bool(events),"cannot open evidence");csv_header(ticks);
  const auto initial=census(w,c);TickStats latest{};snapshot_json(snapshots,w,c,initial,0,latest);
  auto last_potential=potential(initial);require(initial.water>0,"missing Water");
  unsigned completed=0,quiet=0,first_rest=0,max_quiet=0,observed=0,cut_tick=0;
  std::uint64_t elapsed=0,edit_ns=0,wake_visits=0,wake_blocks=0,peak_links=0,peak_flora=initial.flora,peak_owned=0;
  unsigned reoccupied=0,same_species=0;Site site;std::vector<std::uint64_t> times,active,rest;
  const auto wall_begin=Clock::now();
  auto sample=[&](unsigned t){
   const auto s=census(w,c);require(s.water==initial.water,"Water changed");
   require(potential(s)<=last_potential,"sampled finite potential increased");last_potential=potential(s);
   peak_flora=std::max(peak_flora,s.flora);peak_owned=std::max(peak_owned,static_cast<std::uint64_t>(w.current_resident_storage_bytes()));
   const auto n=links(w,c,cfg.chunk_size);peak_links=std::max(peak_links,n);
   snapshot_json(snapshots,w,c,s,t,latest);
   events<<"{\"tick\":"<<t<<",\"finite_potential\":"<<last_potential<<",\"cross_chunk_same_species_parent_links\":"<<n<<",\"rss_kib\":"<<rss()<<"}\n";
  };
  for(unsigned t=1;t<=planned_ticks;++t){
   if(!cut_tick&&((protocol=="active-cut"&&t==257)||(protocol=="rested-cut"&&quiet>=256))&&planned_ticks-t>=128){
    site=cut_site(w,c);
    if(site.x>=0){
     sample(t-1);const auto begin=Clock::now();w.set(site.x,site.y,Material::Empty);edit_ns=nanos(begin,Clock::now());
     require(w.stored_material(site.x,site.y)==Material::Empty,"edit refused");cut_tick=t;
     events<<"{\"kind\":\"severance\",\"before_tick\":"<<t<<",\"x\":"<<site.x<<",\"y\":"<<site.y<<",\"material\":"<<static_cast<unsigned>(site.material)<<",\"prior_zero_work_streak\":"<<quiet<<",\"edit_ns\":"<<edit_ns<<"}\n";quiet=0;
    }
   }
   const auto start=Clock::now();latest=w.tick();const auto ns=nanos(start,Clock::now());
   require(!w.has_failed(),"World failed");csv_row(ticks,latest,ns);times.push_back(ns);elapsed+=ns;completed=t;
   observed=std::max(observed,latest.worker_threads_observed);
   const bool zero=latest.visited_cells==0&&latest.active_blocks_after==0;
   if(zero){rest.push_back(ns);++quiet;if(!first_rest)first_rest=t;}else{active.push_back(ns);quiet=0;}
   max_quiet=std::max(max_quiet,quiet);
   if(cut_tick==t){wake_visits=latest.visited_cells;wake_blocks=latest.active_blocks_after;}
   if(cut_tick){const auto m=w.stored_material(site.x,site.y);reoccupied+=mf::is_flora(m);same_species+=m==site.material;}
   if(t==64||t==128||t==256||t%512==0||t==cut_tick||t==planned_ticks)sample(t);
   if(elapsed>=o.seconds*1e9)break;
  }
  sample(completed);const auto final=census(w,c);const auto hash=w.physical_state_hash();const auto rss_live=rss();
  const auto owned=w.current_resident_storage_bytes(),resident=w.resident_cell_bytes();const auto wall_ns=nanos(wall_begin,Clock::now());
  const auto retire=Clock::now();owner.reset();const auto retire_ns=nanos(retire,Clock::now());const auto rss_after=rss();
  const bool complete=completed==planned_ticks,growth=peak_flora>initial.flora,recovery=cut_tick&&same_species>0;
  const bool rested_cut=protocol=="rested-cut"&&cut_tick&&wake_visits>0;
  std::ofstream out(o.output/"summary.json");
  out<<std::setprecision(12)<<"{\"schema\":\"cybersand.material-feasibility-005.v1\",\"protocol\":\""<<protocol
   <<"\",\"width\":"<<width<<",\"height\":"<<height<<",\"planned_ticks\":"<<planned_ticks<<",\"completed_ticks\":"<<completed<<",\"completed_window\":"<<(complete?"true":"false")
   <<",\"configured_workers\":"<<o.workers<<",\"observed_workers\":"<<observed<<",\"native_p50_ms\":"<<percentile(times,.5)<<",\"native_p95_ms\":"<<percentile(times,.95)<<",\"native_p99_ms\":"<<percentile(times,.99)
   <<",\"active_p99_ms\":"<<percentile(active,.99)<<",\"rest_p99_ms\":"<<(rest.empty()?"null":std::to_string(percentile(rest,.99)))
   <<",\"native_ticks_per_second\":"<<(elapsed?completed*1e9/elapsed:0)<<",\"observed_wall_ticks_per_second\":"<<(wall_ns?completed*1e9/wall_ns:0)
   <<",\"initial_flora\":"<<initial.flora<<",\"peak_flora\":"<<peak_flora<<",\"final_flora\":"<<final.flora<<",\"final_frontier_cells\":"<<final.frontier_cells<<",\"peak_cross_chunk_parent_links\":"<<peak_links
   <<",\"initial_water\":"<<initial.water<<",\"final_water\":"<<final.water<<",\"initial_potential\":"<<potential(initial)<<",\"final_potential\":"<<potential(final)
   <<",\"first_zero_work_tick\":"<<first_rest<<",\"max_zero_work_streak\":"<<max_quiet<<",\"rest_ticks\":"<<rest.size()
   <<",\"cut_before_tick\":"<<cut_tick<<",\"edit_ns\":"<<edit_ns<<",\"post_edit_first_tick_visits\":"<<wake_visits<<",\"post_edit_first_tick_blocks\":"<<wake_blocks
   <<",\"cut_site_flora_occupied_ticks\":"<<reoccupied<<",\"cut_site_same_species_ticks\":"<<same_species
   <<",\"same_species_reoccupation_observed\":"<<(recovery?"true":"false")<<",\"rested_cut_wake_observed\":"<<(rested_cut?"true":"false")
   <<",\"resident_cell_bytes\":"<<resident<<",\"final_owned_storage_estimate_bytes\":"<<owned<<",\"peak_sampled_owned_storage_estimate_bytes\":"<<peak_owned
   <<",\"rss_before_kib\":"<<rss_before<<",\"rss_live_kib\":"<<rss_live<<",\"rss_after_retire_kib\":"<<rss_after<<",\"retirement_ns\":"<<retire_ns
   <<",\"physical_hash\":\""<<std::hex<<hash<<std::dec<<"\",\"disposition\":\"Draft/HOLD\"}\n";
  ticks.flush();snapshots.flush();events.flush();out.flush();require(bool(ticks)&&bool(snapshots)&&bool(events)&&bool(out),"evidence write failed");
  return !complete||!growth||(protocol!="none"&&!recovery)||(protocol=="rested-cut"&&!rested_cut)?2:0;
 }catch(const std::exception&e){std::cerr<<"FEASIBILITY005 FAIL "<<e.what()<<'\n';return 1;}
}
