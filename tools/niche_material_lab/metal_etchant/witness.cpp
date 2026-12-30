#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/material_lifecycle.hpp"
#include <array>
#include <cstdio>
#include <chrono>
#include <algorithm>
#include <cstdlib>
#include <vector>
using namespace cybersand;
using namespace cybersand::object_shard;
namespace chem=material_lifecycle;
using M=Material;
void require(bool ok,const char* msg){if(!ok){std::fprintf(stderr,"FAIL %s\n",msg);std::exit(1);}}
Config small(){Config c;c.scenario=0;c.world_bounds={0,0,128,96};return c;}
Result discover(Coordinator& c){
  Result r;
  const auto bound=3*c.config().world_bounds.area()/c.config().discovery_budget+128;
  for(unsigned a=0;a<bound;++a){r=c.prepare_next();if(r.outcome==Outcome::Accepted)return r;
    if(r.outcome!=Outcome::Busy&&r.outcome!=Outcome::Anchored)break;}
  std::fprintf(stderr,"discovery refused %s (%s)\n",outcome_name(r.outcome),r.detail);return r;
}
void activate(Coordinator& c,Handle h){
  for(auto kind:{AckKind::PhysicsReserved,AckKind::TerrainInstalled,AckKind::BodyActivated}){
    const auto s=c.snapshot();const auto& p=s.promotion;const auto* shard=c.registry().find(p.shard);
    require(p.present&&shard!=nullptr&&p.shard==h,"prepared owner");
    const auto& g=shard->geometry();
    require(c.acknowledge({h,p.transaction,h.generation,p.payload_digest,g.revision,g.mask_digest,g.shape_digest,kind,
      kind==AckKind::TerrainInstalled?p.terrain:std::span<const TerrainReceipt>{}}).outcome==Outcome::Accepted,"activate owner");
  }
  require(c.registry().find(h)->phase()==Phase::Active&&!c.paused(),"active inventory");
}
std::vector<PoseSample> poses(Coordinator& c){
  std::vector<PoseSample> out;
  for(auto& b:c.snapshot().bodies)if(b.has_body){out.push_back(b.pose);++out.back().pose_serial;out.back().sleeping=true;}
  return out;
}
void settle_receipt(Coordinator& c,Handle h){
  for(auto& b:c.snapshot().bodies)if(b.shard==h&&b.geometry_pending){
    const auto* s=c.registry().find(h);const auto& g=s->geometry();
    const auto kind=s->counts().structural?AckKind::GeometryInstalled:AckKind::BodyRetired;
    require(c.acknowledge({h,b.transaction,b.body_generation,s->payload_digest(),g.revision,g.mask_digest,g.shape_digest,kind,{}}).outcome==Outcome::Accepted,"geometry acknowledgement");
    return;
  }
}
auto count(Coordinator& c,M m){
  std::uint64_t n=c.world().quantity_ledger().material_cells[static_cast<std::uint16_t>(m)];
  for(auto& s:c.registry().shards())if(s.owns_inventory())for(std::size_t i=0;i<s.area();++i)
      n+=s.occupied(i)&&s.payload(i).material==m;
  for(auto& a:c.registry().fragment_hold().inventory())n+=a.payload.material==m;
  for(auto& f:c.registry().microfragments())for(auto& a:f.inventory())n+=a.payload.material==m;
  return n;
}
void balance(Coordinator& c){
  const auto& a=c.accounting();
  for(std::uint16_t i=1;i<kQuantityMaterialSlots;++i){
    const auto expected=static_cast<std::int64_t>(a.setup_created[i])+a.authored_created[i]-a.authored_destroyed[i]+a.world_tick_delta[i]+a.created[i]-a.destroyed[i]-a.expired[i]-a.reset_disposed[i];
    require(static_cast<std::int64_t>(count(c,static_cast<M>(i)))==static_cast<std::int64_t>(expected),"native owner inventory balance, wide IDs");
  }
}
void step(Coordinator& c,World& world){
  require(c.accept_motion(poses(c)).outcome==Outcome::Accepted,"owner motion");
  require(c.begin_owner_world_tick().outcome==Outcome::Accepted,"owner pre-tick");
  (void)world.tick();
  require(c.after_owner_world_tick().outcome==Outcome::Accepted,"owner after tick");
}
void verify_contact(M target,M source,bool detached,unsigned debit,bool removed){
  constexpr std::int64_t x=31,y=31;
  WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
  wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;wc.maximum_chunk_count=128;
  wc.wave_flow.enabled=false;World world(wc);const RectI64 domain{0,0,128,96};
  world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
  world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
  Coordinator c(world,small());Handle h{};
  const Payload stock{target,0,0,200},wall{M::Wall,0,0,200};
  require(c.edit(x,y,stock).outcome==Outcome::Accepted,"place specimen");
  if(detached){auto r=discover(c);require(r.outcome==Outcome::Accepted,"discover specimen");h=r.shard;activate(c,h);
    require(c.world().transient_obstacle_at(x,y)!=0&&c.inspect_world(x,y).material==M::Empty,"actual owner mask");}
  require(c.edit(x,y-1,wall).outcome==Outcome::Accepted,"anchor wall");
  for(int dx:{-1,1})require(c.edit(x+dx,y+1,wall).outcome==Outcome::Accepted,"side wall");
  for(int dx:{-1,0,1})require(c.edit(x+dx,y+2,wall).outcome==Outcome::Accepted,"floor wall");
  const auto earliest=c.world().completed_tick_index()+1;
  auto selected=earliest;
  // Control samples the exact same neighbour under the same RNG. Not arbitrary
  // probability success: choosing a witnessed lane and RNG roll lets us test
  // the accepted transaction and its no-op counterpart on this tick.
  for(;selected<earliest+4096;++selected){
    const auto o=chem::kNeighbours[chem::random(selected,x,y+1,40U)%8];
    if(chem::lane_due(selected,x,y+1,2,191)&&o.x==0&&o.y==-1&&chem::random(selected,x,y+1,41U)<=63)break;
  }
  require(selected<earliest+4096,"matching contact tick");
  while(c.world().completed_tick_index()+1<selected)step(c,world);
  require(c.edit(x,y+1,{source,255,0,200}).outcome==Outcome::Accepted,"paint contact source");
  require(count(c,target)==1&&count(c,source)==1,"source/target counts before");
  const auto authored=c.accounting().authored_destroyed;
  step(c,world);
  const auto src=c.inspect_world(x,y+1);
  const auto remains=count(c,target);
  require(src.material==source&&src.state_a==255-debit,"source identity and debit");
  require(remains==(removed?0U:1U),"selective specimen outcome");
  require(c.accounting().authored_destroyed==authored,"not counted as author edit");
  if(!removed){
    auto after=c.inspect_world(x,y);
    if(detached){const auto* shard=c.registry().find(h);
      unsigned seen=0;for(std::size_t i=0;i<shard->area();++i)if(shard->occupied(i)&&shard->payload(i).material==target){after=shard->payload(i);++seen;}
      require(seen==1,"one actual occupied detached cell");
    }
    std::printf("protected payload target=%u m=%u a=%u b=%u temp=%d\n",(unsigned)target,(unsigned)after.material,(unsigned)after.state_a,(unsigned)after.state_b,(int)after.temperature);
    if(source==M::Acid&&debit)require(after.material==target&&after.state_a==chem::kEtched,"ordinary Acid retained staged etch");
    else require(after==stock,"non-target payload unchanged");
  }
  balance(c);
  if(detached&&removed)settle_receipt(c,h);
  balance(c);
  std::printf("contact %s source=%u target=%u tick=%llu roll=%u target_cells=1->%llu source_a=255->%u\n",
    detached?"detached":"ground",(unsigned)source,(unsigned)target,(unsigned long long)selected,
    (unsigned)chem::random(selected,x,y+1,41U),(unsigned long long)remains,(unsigned)src.state_a);
}
bool equal(chem::AcidBite a,chem::AcidBite b){return a.accepted==b.accepted&&a.target==b.target&&a.target_a==b.target_a&&a.target_b==b.target_b&&a.acid==b.acid&&a.acid_a==b.acid_a;}
void finite(){
  for(auto [m,expected]:std::array<std::pair<M,unsigned>,3>{{{M::RustedSteel,8},{M::Copper,4},{M::SteelPlate,2}}}){
    unsigned remaining=255,bites=0;
    while(remaining){auto b=chem::acid_bite(M::MetalEtchant,m,0,0,remaining,0,255);require(b.accepted&&b.target==M::Empty,"accepted etchant debit");
      require(b.acid_a<remaining,"strict finite source strength");remaining=b.acid_a;++bites;
      require(bites<=8,"bounded");}
    require(bites==expected,"tier bite capacity");require(!chem::acid_bite(M::MetalEtchant,m,0,0,0,0,255).accepted,"zero strength no bite");
    std::printf("finite source target=%u accepted=%u\n",(unsigned)m,bites);
  }
  unsigned checked=0;
  for(unsigned m=0;m<static_cast<unsigned>(M::MetalEtchant);++m)if(valid_material(m))
    for(auto a:{0U,192U})for(auto strength:{24U,48U,128U,255U})for(auto roll:{0U,63U,127U,255U}){
      auto material=static_cast<M>(m);
      require(equal(chem::acid_bite(material,a,17,strength,roll,0),chem::acid_bite(M::Acid,material,a,17,strength,roll,0)),"legacy broad decision unchanged");
      ++checked;
    }
  std::printf("legacy decision parity %u sampled tuples\n",checked);
}

void scheduler_witness(){
  const auto make=[](unsigned workers) {
    WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
    wc.backend=SimulationBackend::PhasedInPlace;wc.worker_threads=workers;wc.parallel_job_threshold=1;
    wc.maximum_chunk_count=128;wc.wave_flow.enabled=false;
    return World(wc);
  };
  World one=make(1),many=make(4);
  constexpr std::array<M,6> stock={M::RustedSteel,M::Copper,M::SteelPlate,M::Concrete,M::EnamelSteel,M::Wood};
  for(auto* w:{&one,&many}){
    w->reserve_region({0,0,224,224});w->set_simulation_region(RectI64{0,0,224,224});
    for(int j=0;j<6;++j)for(int i=0;i<6;++i){
      const auto x=30+i*32,y=31+j*32; // crosses actual chunk boundaries
      w->set(x,y-2,M::Wall);
      for(int dx:{-1,1})w->set(x+dx,y,M::Wall);
      for(int dx:{-1,0,1})w->set(x+dx,y+1,M::Wall);
      w->set(x,y-1,stock[i]);w->set(x,y,M::MetalEtchant);
    }
  }
  unsigned observed=0;
  for(int t=1;t<=1000;++t){
    (void)one.tick();const auto report=many.tick();observed=std::max(observed,report.worker_threads_observed);
    if(t!=100&&t!=1000)continue;
    unsigned diffs=0;
    for(int y=0;y<224;++y)for(int x=0;x<224;++x){
      diffs+=one.stored_material(x,y)!=many.stored_material(x,y)||
        one.stored_state_a(x,y)!=many.stored_state_a(x,y)||one.stored_state_b(x,y)!=many.stored_state_b(x,y);
    }
    require(!diffs,"worker parity in wide material/A/B tuples");
    std::printf("scheduler t%d tuple_diffs=%u observed_workers=%u\n",t,diffs,observed);
  }
  for(int j=0;j<6;++j)for(int i=0;i<6;++i){
    const auto x=30+i*32,y=31+j*32;
    auto after=many.stored_material(x,y-1);
    require(after==(i<3?M::Empty:stock[i]),"unforced native lane eventually selects contact; negatives intact");
    require(many.stored_material(x,y)==M::MetalEtchant&&many.stored_state_a(x,y)==255-(i<3?chem::etchant_corrosion(stock[i]).cost:0),"exact one debit per target");
  }
  require(observed>1,"multiple actual workers");
  std::puts("scheduler contact pockets 18 targeted removals, 18 intact controls");
}
void cost_sample(M source,bool reactive){
  std::array<double,3> samples{};
  for(auto& timing:samples){
    WorldConfig cfg;cfg.worker_threads=1;cfg.wave_flow.enabled=false;World w(cfg);
    for(int j=-1;j<=64;++j)for(int i=-1;i<=64;++i)
      w.set(i+8,j+8,(i<0||i==64||j<0||j==64)?M::Wall:
        (reactive&&j%2==0?M::SteelPlate:source));
    auto begin=std::chrono::steady_clock::now();
    for(int i=0;i<80;++i)(void)w.tick();
    timing=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-begin).count()/80;
  }
  std::sort(samples.begin(),samples.end());
  std::printf("dense %s %s ms/tick min=%.5f median=%.5f max=%.5f\n",
      source==M::Acid?"acid":"etchant",reactive?"steel-contact":"sealed-liquid",samples[0],samples[1],samples[2]);
}

int main(){
  static_assert(sizeof(M)==2);
  require(!MaterialRules::is_hard_surface(M::MetalEtchant),"non-structural liquid");
  finite();
  for(bool d:{false,true}){
    verify_contact(M::RustedSteel,M::MetalEtchant,d,32,true);
    verify_contact(M::Copper,M::MetalEtchant,d,64,true);
    verify_contact(M::SteelPlate,M::MetalEtchant,d,128,true);
    verify_contact(M::Concrete,M::MetalEtchant,d,0,false);
    verify_contact(M::EnamelSteel,M::MetalEtchant,d,0,false);
    verify_contact(M::Wood,M::MetalEtchant,d,0,false);
    verify_contact(M::Concrete,M::Acid,d,36,false);
  }
  scheduler_witness();
  cost_sample(M::Acid,false);cost_sample(M::MetalEtchant,false);cost_sample(M::Acid,true);cost_sample(M::MetalEtchant,true);
  std::puts("actual native selective world + detached coordinator contact PASS");
}

