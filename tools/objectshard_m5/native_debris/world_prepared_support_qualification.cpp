// Additional actual-World control for prepared support accounting. The original
// engine specimens, reducers and native support-withdrawal probe stay unchanged.
#include "world_lane.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <iostream>
#include <stdexcept>

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace os=cybersand::object_shard;
namespace {
std::uint64_t checks{},cases{};
// Like the unchanged original World probe, include the complete resident halo
// authority in the independent census, not only the 64x64 visible fixture.
constexpr std::size_t census_cells=1048576;
void check(bool ok,const char* reason){++checks;if(!ok)throw std::runtime_error(reason);}
enum class Support { retained,withdrawn,absent };

void run(Support support,unsigned segments,unsigned workers){
    cybersand::WorldConfig config;config.worker_threads=workers;World world(config);
    world.reserve_region({0,0,64,64});world.reserve_temperature_region({0,0,64,64});
    world.set_simulation_region(cybersand::RectI64{0,0,64,64});
    world.configure_transient_obstacles({0,0,64,64},true);
    for(int x=0;x<64;++x)world.set(x,60,Material::Wall);
    world.set(8,17,Material::RedBrick);
    if(support!=Support::absent)world.set(8,18,Material::Wall);
    (void)world.tick();
    os::Config owner;owner.scenario=0;owner.world_bounds={0,0,64,64};
    owner.limits.max_area=4096;owner.limits.max_total_area=4096;
    os::Coordinator coordinator(world,owner);
    Lane lane(world,701,64,64,1,Contact::finite,PeerSupport::provisional,
        RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    auto census=world.material_census({0,0,64,64},census_cells);
    check(census.complete,"complete initial actual World census");
    auto expected=census.material_cells;
    const auto start=world.completed_tick_index();
    check(lane.admit({8,17},{0,512})==Admission::accepted,"real native carrier admitted");
    check(lane.begin_interval(segments),"prepared-support motion commits");
    check(world.completed_tick_index()==start,"motion commit adds no native tick");
    const auto committed=lane.stats();
    const std::uint64_t supported=support==Support::absent?0:1;
    check(committed.updates==1&&committed.qualified_support_contacts==supported&&
        committed.prepared_support_contacts==supported,"support counted once only when actually certified");
    check(committed.contacts==supported&&committed.contact_events>=committed.contacts,
        "carrier and raw contact accounting agree on actual support presence");
    check(!lane.begin_interval(segments)&&lane.stats().updates==committed.updates&&
        lane.stats().qualified_support_contacts==committed.qualified_support_contacts&&
        lane.stats().prepared_support_contacts==committed.prepared_support_contacts&&
        lane.stats().contact_events==committed.contact_events,
        "pending retry cannot recount an already committed support event");
    bool refused=false;try{(void)lane.completed();}catch(const std::logic_error&){refused=true;}
    check(refused,"pending native interval is not a completed observation");
    if(support==Support::withdrawn){
        // Same controlled native-boundary mutation used by the original
        // withdrawal probe, now exercising the prepared ballistic contact path.
        world.set(8,18,Material::Empty);--expected[static_cast<unsigned>(Material::Wall)];
    }
    (void)world.tick();check(lane.finish_interval(),"actual native interval completes");
    const auto first=lane.completed(true);
    check(first.stats.revoked==0&&first.stats.qualified_support_contacts==supported&&
        first.stats.prepared_support_contacts==supported,"completion preserves witnessed support history");
    if(support==Support::retained){
        check(first.motion.empty()&&first.stats.deposited==1&&first.stats.withdrawn_support_contacts==0&&
            world.stored_material(8,17)==Material::RedBrick&&world.stored_material(8,18)==Material::Wall,
            "real retained hard support permits actual deposition");
    }else{
        check(first.motion.size()==1&&first.stats.deposited==0&&
            first.stats.withdrawn_support_contacts==(support==Support::withdrawn?1U:0U),
            "absent or withdrawn support retains the actual live carrier");
        if(support==Support::withdrawn)
            check(first.motion[0].v.x==0&&first.motion[0].v.y==0,
                "withdrawal retains the existing stopped motion at that completed frontier");
    }
    for(unsigned interval=0;interval<160&&lane.active();++interval){
        check(lane.begin_interval(segments),"unsupported carrier continues through native motion");
        (void)world.tick();check(lane.finish_interval(),"continued native interval completes");
        const auto actual=world.material_census({0,0,64,64},census_cells);
        check(actual.complete&&actual.material_cells==expected,"complete material custody survives continued fall");
    }
    const int final_y=support==Support::retained?17:59;
    check(lane.active()==0&&lane.stats().deposited==1&&lane.stats().revoked==0&&
        world.stored_material(8,final_y)==Material::RedBrick&&
        world.stored_state_a(8,final_y)==0&&world.stored_state_b(8,final_y)==0&&
        world.stored_temperature(8,final_y)==200&&
        world.completed_tick_index()==start+lane.stats().intervals,
        "one exact payload deposits on real hard support with exact native time");
    const auto final=world.material_census({0,0,64,64},census_cells);
    check(final.complete&&final.material_cells==expected,"final complete World census closes");
    ++cases;
}
}
int main(){
    try{
        for(unsigned workers:{1U,4U})for(unsigned segments:{1U,4U,16U})
            for(auto support:{Support::retained,Support::withdrawn,Support::absent})run(support,segments,workers);
        std::cout<<"{\"case\":\"010b-prepared-support-accounting\",\"status\":\"PASS\",\"cases\":"
            <<cases<<",\"checks\":"<<checks<<",\"material_custody\":\"PASS\",\"pending_retry\":\"REFUSED\","
            <<"\"withdrawn_support_retained\":true,\"absent_support_not_counted\":true}\n";
    }catch(const std::exception& error){
        std::cerr<<"PREPARED_SUPPORT_FAILURE "<<error.what()<<" cases="<<cases<<" checks="<<checks<<'\n';return 1;
    }
}
