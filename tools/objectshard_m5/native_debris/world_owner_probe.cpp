// Supplementary actual-World scheduler qualification. No material-transfer
// receipt is generated here; integrated Registry debit is a separate gate.
#include "world_lane.hpp"
#include <array>
#include <iostream>
#include <stdexcept>

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace {
unsigned checks{};
void check(bool value,const char* what) {
    ++checks;if(!value)throw std::runtime_error(what);
}
void setup(World& world) {
    world.reserve_region({0,0,64,64});
    world.configure_transient_obstacles({0,0,64,64});
    for(int x=0;x<64;++x)world.set(x,48,Material::Wall);
}
auto inventory(World& world) {
    const auto census=world.material_census({0,0,64,64},1024*1024);
    check(census.complete,"complete native census");return census.material_cells;
}
void pending_frontier() {
    World world;setup(world);world.set(8,8,Material::RedBrick);
    Lane lane(world,1,64,64,1,Contact::finite);
    const auto initial=inventory(world);
    const Cell payload{0,200,43,0};
    const auto world_id=world.material_audition_world_id();
    const auto before=world.physical_state_hash();
    check(lane.adopt_material(world_id+1,0,{8,8},payload,{0,512})==Admission::invalid,"stale World adoption");
    check(lane.adopt_material(world_id,1,{8,8},payload,{0,512})==Admission::invalid,"stale tick adoption");
    check(lane.adopt_material(world_id,0,{8,8},Cell{0,201,43,0},{0,512})==Admission::unsupported,"changed payload adoption");
    check(lane.adopt_material(world_id,0,{8,8},payload,{0,512})==Admission::accepted,"credited material motion adoption");
    const auto admission=lane.completed();
    check(admission.completed_tick==0 && admission.motion.size()==1,"same-frontier admission publication");
    check(admission.motion.front().q==centre({8,8}) && admission.motion.front().v.x==0 &&
        admission.motion.front().v.y==512,"admission publishes exact occupied centre and inherited velocity");
    check(lane.stats().launch_y==512 && admission.stats.launch_y==512,"published admission launch ledger");
    check(world.physical_state_hash()==before,"motion adoption changes no material");
    check(lane.begin_interval(2),"begin motion interval");
    check(world.completed_tick_index()==0,"motion must not tick native World");
    check(lane.interval_pending(),"pending frontier state");
    check(!lane.begin_interval(2),"duplicate begin refuses");
    check(lane.admit({8,10},{})==Admission::held,"pending admission refuses");
    check(!lane.before_external_edit(),"pending external edit refuses");
    check(!lane.finish_interval()&&lane.interval_pending(),"no-tick completion refuses without replay");
    bool refused=false;try{(void)lane.completed();}catch(const std::logic_error&){refused=true;}
    check(refused,"unfinished motion is not publishable");
    (void)world.tick();
    check(lane.finish_interval(),"actual native frontier completes");
    check(!lane.finish_interval(),"duplicate completion refuses");
    check(world.completed_tick_index()==1&&lane.stats().intervals==1,"one semantic interval");
    check(lane.stats().updates==1&&lane.stats().gravity_y==gravity,"motion applied once");
    check(inventory(world)==initial,"frontier complete material inventory");
    check(lane.completed().motion.front().q==centre({8,10}),"actual occupied-centre publication");
    std::cout<<"{\"case\":\"synthesis-native-owner-frontier\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"native_ticks\":1,\"motion_updates\":1}\n";
}
void admitted_segments() {
    for(unsigned segments=1;segments<=16;++segments) {
        World world;setup(world);world.set(8,8,Material::RedBrick);
        Lane lane(world,20+segments,64,64,1,Contact::finite);
        check(lane.admit({8,8},{0,512})==Admission::accepted,"segment-domain admission");
        check(!lane.begin_interval(0)&&!lane.begin_interval(17),"invalid segment domain refuses before mutation");
        check(lane.begin_interval(segments),"every admitted mechanical segment count");
        check(world.completed_tick_index()==0,"segments do not add native ticks");
        (void)world.tick();check(lane.finish_interval(),"segment-domain completed frontier");
        check(lane.stats().updates==1&&lane.stats().gravity_y==gravity&&lane.stats().intervals==1,
            "segments do not repeat motion or gravity");
    }
    std::cout<<"{\"case\":\"synthesis-native-segment-domain\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"segment_counts\":16,\"native_ticks_each\":1}\n";
}
void matched_scheduler(unsigned workers,unsigned segments,Contact contact) {
    cybersand::WorldConfig cfg;cfg.worker_threads=workers;
    World reference(cfg),external(cfg);setup(reference);setup(external);
    for(auto* world:{&reference,&external}) {
        world->set(8,8,Material::Wood);world->set(12,8,Material::RedBrick);world->set(16,8,Material::SteelPlate);
    }
    Lane a(reference,2,64,64,3,contact),b(external,2,64,64,3,contact);
    for(auto* lane:{&a,&b}) {
        check(lane->admit({8,8},{0,512})==Admission::accepted,"matched wood");
        check(lane->admit({12,8},{256,0})==Admission::accepted,"matched brick");
        check(lane->admit({16,8},{-256,-256})==Admission::accepted,"matched steel");
    }
    const auto initial=inventory(external);
    for(unsigned i=0;i<120;++i) {
        check(a.advance(segments),"reference wrapper interval");
        check(b.begin_interval(segments),"external motion interval");
        check(external.completed_tick_index()==i,"external pre-tick frontier");
        (void)external.tick();check(b.finish_interval(),"external completed frontier");
        check(reference.physical_state_hash()==external.physical_state_hash(),"exact World trajectory parity");
        check(inventory(external)==initial,"external inventory conservation");
        auto oa=a.completed(),ob=b.completed();
        check(oa.motion.size()==ob.motion.size(),"matched published population");
        for(std::size_t j=0;j<oa.motion.size();++j) {
            const auto& p=oa.motion[j];const auto& q=ob.motion[j];
            check(p.id==q.id&&p.cell==q.cell&&p.q==q.q&&p.v.x==q.v.x&&p.v.y==q.v.y&&p.parked==q.parked,
                "matched occupied position and motion");
        }
        check(oa.stats.relocations==ob.stats.relocations&&oa.stats.contacts==ob.stats.contacts&&
            oa.stats.deposited==ob.stats.deposited&&oa.stats.revoked==ob.stats.revoked,
            "matched motion lifecycle");
    }
    check(b.stats().deposited==3&&b.active()==0,"natural motion retirement");
    std::cout<<"{\"case\":\"synthesis-native-owner-parity\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"workers_requested\":"
        <<workers<<",\"segments\":"<<segments<<",\"contact\":\""<<(contact==Contact::finite?"finite":"point")
        <<"\",\"native_ticks\":120,\"deposited\":3}\n";
}
void stale_frontiers() {
    {
        World world;setup(world);world.set(8,8,Material::RedBrick);
        Lane lane(world,3,64,64,1,Contact::finite);auto initial=inventory(world);
        check(lane.admit({8,8},{0,512})==Admission::accepted&&lane.begin_interval(),"missed frontier setup");
        (void)world.tick();(void)world.tick();
        check(!lane.finish_interval()&&lane.held()&&lane.active()==0,"missed frontier holds and revokes motion");
        check(inventory(world)==initial,"missed frontier never destroys matter");
    }
    {
        World world;setup(world);world.set(8,8,Material::RedBrick);
        Lane lane(world,4,64,64,1,Contact::finite);
        check(lane.admit({8,8},{0,512})==Admission::accepted&&lane.begin_interval(),"replacement setup");
        world.clear();
        check(!lane.finish_interval()&&lane.held()&&lane.active()==0,"changed World invalidates pending claim");
    }
    {
        World world;setup(world);world.set(8,8,Material::RedBrick);
        Lane lane(world,5,64,64,1,Contact::finite);
        check(lane.admit({8,8},{512,0})==Admission::accepted,"ABA setup");
        check(lane.before_external_edit(),"owner fences identical-payload replacement");
        world.set(8,8,Material::Wall);world.set(8,8,Material::RedBrick);
        check(lane.begin_interval(),"empty claim frontier after ABA");
        (void)world.tick();check(lane.finish_interval(),"ABA completion");
        check(lane.stats().revoked==1&&lane.stats().relocations==0&&world.stored_material(8,8)==Material::RedBrick,
            "old claim cannot move identical new payload");
    }
    std::cout<<"{\"case\":\"synthesis-native-owner-refusal\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"cases\":3}\n";
}
void compact_release() {
    std::array<unsigned,2> suspended{};
    for(unsigned control=0;control<2;++control) {
        World world;setup(world);
        for(int y=8;y<11;++y)for(int x=8;x<11;++x)world.set(x,y,Material::RedBrick);
        // This historical peer-contact comparison fixes the original rest
        // law; the Renaissance completed-support law has separate controls.
        Lane lane(world,6+control,64,64,9,Contact::finite,control?
            PeerSupport::immediate_deposit_control:PeerSupport::provisional,
            RestSupport::immediate_contact_control);
        for(int y=8;y<11;++y)for(int x=8;x<11;++x)
            check(lane.admit({x,y},{0,512})==Admission::accepted,"compact component motion admission");
        const auto initial=inventory(world);
        for(unsigned tick=0;tick<240;++tick) {
            check(lane.begin_interval(),"compact component interval");
            (void)world.tick();check(lane.finish_interval(),"compact component completed frontier");
            check(inventory(world)==initial,"compact exact material inventory");
        }
        for(int y=0;y<20;++y)for(int x=0;x<64;++x)
            if(world.stored_material(x,y)==Material::RedBrick)++suspended[control];
        check(lane.active()==0&&lane.stats().deposited==9,"compact natural motion retirement");
        if(!control)check(lane.stats().peer_contacts>0,"active peer contact witnessed");
    }
    check(suspended[0]==0,"provisional active-peer contact cannot become permanent suspension");
    check(suspended[1]==6,"retained immediate-deposit negative control");
    std::cout<<"{\"case\":\"synthesis-native-compact-release\",\"scope\":\"actual_world\",\"status\":\"PASS\",\"cells\":9,\"intervals\":240,\"candidate_suspended\":"
        <<suspended[0]<<",\"historical_control_suspended\":"<<suspended[1]<<"}\n";
}
}
int main() {
    try {
        pending_frontier();stale_frontiers();compact_release();admitted_segments();
        for(const auto contact:{Contact::point,Contact::finite})
            for(const unsigned workers:{1U,2U,4U,6U})
                for(const unsigned segments:{1U,2U,4U,8U,16U})matched_scheduler(workers,segments,contact);
        std::cout<<"{\"case\":\"synthesis-native-owner-total\",\"status\":\"PASS\",\"checks\":"<<checks<<"}\n";
    }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}
}
