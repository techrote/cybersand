#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <stdexcept>
#include <string_view>
#include <vector>
using namespace cybersand;
using namespace cybersand::object_shard;
static unsigned checks=0,failures=0;
static void check(bool ok,const char* name,int line) {++checks;if(!ok){++failures;std::fprintf(stderr,"FAIL %d %s\n",line,name);}}
#define CHECK(x) check((x),#x,__LINE__)
struct BodySeed {std::uint16_t width,height;unsigned mass;std::vector<Rect> rectangles;PoseSample before,actual;};
namespace cybersand::object_shard {
// Test-only setup imports the retained material geometry through real Registry
// transitions. It does not assert actual external physics installation/receipts.
struct CoordinatorTestAccess {
 static Handle seed(Coordinator& c,const BodySeed& input) {
  Handle h{};const auto tick=c.world_->completed_tick_index();
  if(c.registry_.prepare({0,0,input.width,input.height},tick,h)!=Outcome::Accepted)throw std::runtime_error("prepare");
  auto* s=c.registry_.find(h);std::size_t first=0;bool found=false;
  for(const auto& r:input.rectangles)for(unsigned y=r.y;y<r.y+r.height;++y)for(unsigned x=r.x;x<r.x+r.width;++x){
   const auto at=y*input.width+x;CHECK(s->set_cell(at,{Material::Wood,0,0,200},Role::Structural,tick)==Outcome::Accepted);
   if(!found){first=at;found=true;}
  }
  CHECK(c.registry_.finish_preparation(h)==Outcome::Accepted);
  while(s->geometry().revision<input.before.geometry_revision){
   CHECK(s->set_cell(first,{},Role::Empty,tick)==Outcome::Accepted);
   CHECK(s->set_cell(first,{Material::Wood,0,0,200},Role::Structural,tick)==Outcome::Accepted);
   CHECK(c.registry_.rebuild_geometry(h,tick)==Outcome::Accepted);
  }
  CHECK(s->geometry().revision==input.before.geometry_revision);
  CHECK(s->geometry().shapes==input.rectangles);
  CHECK(s->counts().structural==input.mass);
  CHECK(c.registry_.reserve_physics(h)==Outcome::Accepted);
  CHECK(c.registry_.commit(h)==Outcome::Accepted);
  const auto& g=s->geometry();CHECK(s->acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest)==Outcome::Accepted);
  for(const auto& phases:{std::pair{Phase::CommittedInactive,Phase::TerrainInstalled},std::pair{Phase::TerrainInstalled,Phase::MaskApplied},std::pair{Phase::MaskApplied,Phase::ReadyToActivate},std::pair{Phase::ReadyToActivate,Phase::Active}})
   CHECK(c.registry_.advance(h,phases.first,phases.second)==Outcome::Accepted);
  auto& body=c.bodies_[h.id-1];body.shard=h;body.body_generation=1;body.has_body=true;body.pose=input.before;body.pose.shard=h;body.previous_pose=body.pose;
  c.accounting_.setup_created[static_cast<std::size_t>(Material::Wood)]+=input.mass;
  return h;
 }
 static void establish_mask(Coordinator& c){CHECK(c.rebuild_mask(false)==Outcome::Accepted);}
};
}
static std::vector<BodySeed> old_case() {return {BodySeed{50,46,947,{{1,3,3,1},{1,4,4,1},{1,5,6,1},{1,6,7,1},{1,7,9,1},{1,8,10,1},{1,9,12,1},{1,10,13,1},{1,11,15,1},{1,12,16,1},{1,13,12,20},{37,26,1,1},{37,27,2,1},{37,28,4,1},{37,29,5,1},{37,30,7,1},{37,31,8,1},{37,32,10,1},{1,33,47,1},{1,34,48,11}},{ {},1,6,812,172.99270629882801,419.00006103515602,2.052979835e-05,0.0080502871423999995,3.5132623450000002e-05,0.00060049555032000001,false},{ {},1,6,813,172.99188232421901,418.99996948242199,-1.8685532269999999e-05,0.55279821157455,0.36503013968468001,0.017931019887330001,false}},BodySeed{4,3,2,{{1,1,2,1}},{ {},1,1,812,251,462.00085449218801,-1.9379999999999999e-11,-1.6e-13,0,-2.2e-13,false},{ {},1,1,813,251,462.00085449218801,-1.9379999999999999e-11,-1.6e-13,0,-2.2e-13,false}},BodySeed{47,34,637,{{1,1,45,1},{2,2,44,1},{4,3,42,1},{5,4,41,1},{6,5,40,1},{8,6,38,1},{9,7,37,1},{11,8,35,1},{12,9,34,1},{14,10,32,1},{15,11,31,1},{17,12,29,1},{34,13,12,12},{35,25,11,1},{37,26,9,1},{38,27,8,1},{40,28,6,1},{41,29,5,1},{43,30,3,1},{44,31,2,1},{45,32,1,1}},{ {},1,1,812,176.14567565918,419.99841308593801,-1.8368707970000002e-05,0.53188896179198997,-0.56139355897902998,0.066965892910960001,false},{ {},1,1,813,176.14567565918,419.99841308593801,-1.8368707970000002e-05,0.53188896179198997,-0.56139355897902998,0.066965892910960001,false}}};}
static std::vector<BodySeed> coupled_case() {return {BodySeed{50,46,947,{{1,3,3,1},{1,4,4,1},{1,5,6,1},{1,6,7,1},{1,7,9,1},{1,8,10,1},{1,9,12,1},{1,10,13,1},{1,11,15,1},{1,12,16,1},{1,13,12,20},{37,26,1,1},{37,27,2,1},{37,28,4,1},{37,29,5,1},{37,30,7,1},{37,31,8,1},{37,32,10,1},{1,33,47,1},{1,34,48,11}},{ {},1,6,477,173,415.79867553710898,-1.1189756321528e-07,0,0,0,false},{ {},1,6,478,173.21640014648401,415.97097778320301,0.0087328189983964001,-15.9478359222412,81.429000854492202,1.8698161840438801,false}},BodySeed{4,3,2,{{1,1,2,1}},{ {},1,1,477,251,440.95932006835898,0,0,226.17825317382801,0,false},{ {},1,1,478,251,441.90341186523398,0,0,226.733810424805,0,false}},BodySeed{47,34,637,{{1,1,45,1},{2,2,44,1},{4,3,42,1},{5,4,41,1},{6,5,40,1},{8,6,38,1},{9,7,37,1},{11,8,35,1},{12,9,34,1},{14,10,32,1},{15,11,31,1},{17,12,29,1},{34,13,12,12},{35,25,11,1},{37,26,9,1},{38,27,8,1},{40,28,6,1},{41,29,5,1},{43,30,3,1},{44,31,2,1},{45,32,1,1}},{ {},1,1,477,176.00001525878901,416.74957275390602,2.6486262072467102e-07,1.3479710105457301e-05,228.39910888671901,2.6867613200920502e-07,false},{ {},1,1,478,176.16207885742199,416.99865722656199,0.0065658930689096503,23.708950042724599,108.86281585693401,1.8979086875915501,false}}};}
static std::vector<BodySeed> fixed_case(){return {BodySeed{50,44,947,{{1,1,3,1},{1,2,4,1},{1,3,6,1},{1,4,7,1},{1,5,9,1},{1,6,10,1},{1,7,12,1},{1,8,13,1},{1,9,15,1},{1,10,16,1},{1,11,12,20},{37,24,1,1},{37,25,2,1},{37,26,4,1},{37,27,5,1},{37,28,7,1},{37,29,8,1},{37,30,10,1},{1,31,47,1},{1,32,48,11}},{ {},1,1,541,173,421.61654663085898,0,0,0,0,false},{ {},1,1,542,172.99990844726599,421.57101440429699,-1.0210794243903401e-05,0.17105886340141299,0.00042760439100675301,0.0130608845502138,false}},BodySeed{47,34,637,{{1,1,45,1},{2,2,44,1},{4,3,42,1},{5,4,41,1},{6,5,40,1},{8,6,38,1},{9,7,37,1},{11,8,35,1},{12,9,34,1},{14,10,32,1},{15,11,31,1},{17,12,29,1},{34,13,12,12},{35,25,11,1},{37,26,9,1},{38,27,8,1},{40,28,6,1},{41,29,5,1},{43,30,3,1},{44,31,2,1},{45,32,1,1}},{ {},1,1,541,176,419.50897216796898,0,0,16.162397384643601,0,false},{ {},1,1,542,175.998779296875,419.57650756835898,-4.07000661653001e-05,-1.8650643825530999,5.0732522010803196,-0.349828600883484,false}},BodySeed{4,3,2,{{1,1,2,1}},{ {},1,1,541,251,462.00085449218801,-5.62674074000569e-11,0,0,0,false},{ {},1,1,542,251,462.00091552734398,-2.9320251088149599e-11,-1.12409925812074e-09,0,-1.5114677287542099e-09,false}}};}
static void exercise(int mode){
 const bool coupled=mode>=2;auto definitions=mode==3 ? fixed_case() : coupled ? coupled_case() : old_case();
 WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;World world(wc);
 const RectI64 domain{0,0,512,512};world.reserve_region({-32,-32,576,576});world.reserve_temperature_region({-32,-32,576,576});
 world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);
 for(int y=464;y<512;++y)for(int x=0;x<512;++x)world.set(x,y,Material::Wall);
 for(int y=0;y<512;++y)for(int x:{0,1,2,509,510,511})world.set(x,y,Material::Wall);
 const unsigned target_tick=mode==3 ? 127U : coupled ? 119U : 126U;
 for(unsigned t=0;t<target_tick;++t)(void)world.tick();
 Config config;config.scenario=0;config.world_bounds={0,0,512,512};Coordinator c(world,config);
 std::vector<PoseSample> original,actual;
 for(const auto& seed:definitions){const auto h=CoordinatorTestAccess::seed(c,seed);auto before=seed.before;before.shard=h;original.push_back(before);auto next=seed.actual;next.shard=h;actual.push_back(next);}
 CoordinatorTestAccess::establish_mask(c);bool authored=true;
 const auto quantity=static_cast<std::uint16_t>(world.config().water_experiment_policy.maximum());
 for(int y=304;y<464;++y)for(int x=96;x<352;++x)if(!world.transient_obstacle_at(x,y))
  authored=c.edit(x,y,{Material::Water,quantity,0,200}).outcome==Outcome::Accepted && authored;
 if(!coupled){
  // Conservative authored holes match the observed rejection source and ten
  // reservations. The original flowing Water payload was never captured.
  for(int x:{173,174,175})authored=c.edit(x,421,{}).outcome==Outcome::Accepted && authored;
  for(int x=210;x<216;++x)authored=c.edit(x,400,{}).outcome==Outcome::Accepted && authored;
 }
 CHECK(authored);const auto before=world.quantity_ledger();const auto revision=c.world_material_revision();const auto tick=world.completed_tick_index();
 std::vector<std::uint16_t> mask;mask.reserve(512*512);for(int y=0;y<512;++y)for(int x=0;x<512;++x)mask.push_back(world.transient_obstacle_at(x,y));
 const auto refused=c.accept_motion(actual);const auto proof=c.motion_diagnostic();
 CHECK(refused.outcome==Outcome::DestinationUnavailable);CHECK(proof.recoverable && proof.contact_history_pending && !proof.material_committed && !proof.occupancy_committed && !proof.composition_attempted);
 CHECK(world.quantity_ledger()==before && c.world_material_revision()==revision && world.completed_tick_index()==tick);
 bool same=true;std::size_t at=0;for(int y=0;y<512;++y)for(int x=0;x<512;++x,++at)same=same && world.transient_obstacle_at(x,y)==mask[at];CHECK(same);
 auto corrected=actual;for(auto& p:corrected)++p.pose_serial;
 const std::array<std::uint64_t,2> members{original[0].shard.id,original[mode==3 ? 1 : 2].shard.id};
 for(std::size_t n=0;n<corrected.size();++n)if(n==0 || (coupled && n==(mode==3 ? 1U : 2U))){
  corrected[n].x=original[n].x;corrected[n].y=original[n].y;corrected[n].rotation=original[n].rotation;
  corrected[n].vx=0;corrected[n].vy=0;corrected[n].angular_velocity=0;corrected[n].sleeping=false;
 }
 if(mode==0)corrected[0].y=418.998994;
 const auto result=coupled ? c.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePoseGroup,members) :
  c.constrain_motion(corrected,mode==0 ? MotionConstraintPolicy::StaticTerrainMonotoneUpward : MotionConstraintPolicy::PreviousNativePose);
 CHECK(result.outcome==(mode==0 ? Outcome::DestinationUnavailable : Outcome::Accepted));
 const auto final=c.motion_diagnostic();CHECK(world.quantity_ledger()==before && world.completed_tick_index()==tick && !world.has_failed());
 if(mode==0){CHECK(final.recoverable && final.contact_history_pending && c.world_material_revision()==revision);}
 else{CHECK(final.contact_history_committed && !final.contact_history_pending && !c.paused());CHECK(final.contact_history_constrained_count==(coupled ? 2U : 1U));}
 if(coupled){CHECK(final.contact_history_constrained_owners[0]==members[0] && final.contact_history_constrained_owners[1]==members[1]);const auto poses=c.m4_owner_readback();const auto outsider=mode==3 ? 2 : 1;CHECK(poses.bodies[outsider].pose.x==actual[outsider].x && poses.bodies[outsider].pose.y==actual[outsider].y && poses.bodies[outsider].pose.vy==actual[outsider].vy);}
 std::printf("ERODED_NATIVE {\"mode\":%d,\"initial_outcome\":\"%s\",\"source\":[%lld,%lld],\"initial_planned\":%u,\"initial_probes\":%u,\"constraint_outcome\":\"%s\",\"constraint_predicate\":\"%s\",\"final_source\":[%lld,%lld],\"journal_segments\":%u,\"constrained_owners\":%u,\"water_cells\":%llu,\"water_quantity\":%llu,\"relocated\":%llu,\"native_ticks_consumed\":0}\n",mode,outcome_name(refused.outcome),(long long)proof.source_x,(long long)proof.source_y,proof.planned_relocations,proof.relocation_probes,outcome_name(result.outcome),final.predicate,(long long)final.source_x,(long long)final.source_y,final.contact_history_segments,final.contact_history_constrained_count,(unsigned long long)before.material_cells[3],(unsigned long long)(before.water_visible+before.water_overfill+before.water_ballistic),(unsigned long long)c.metrics().relocated_cells);
}
int main(){try{exercise(3);}catch(const std::exception& e){std::fprintf(stderr,"EXCEPTION %s\n",e.what());++failures;}std::printf("ERODED_NATIVE_SUMMARY {\"checks\":%u,\"failures\":%u}\n",checks,failures);return failures ? 1 : 0;}
