// Actual native World/witness qualification. Explicit World authoring below is
// fixture setup, not a Registry transfer receipt. The actual-engine Renaissance
// specimen separately proves source debit, destination credit and selected-Rapier
// ownership. This executable verifies the sparse motion lease implementation.
#include "world_lane.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <array>
#include <iostream>
#include <memory>
#include <numeric>
#include <stdexcept>
#include <thread>

using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace os=cybersand::object_shard;
namespace {
std::uint64_t checks{};
void check(bool ok,const char* label){++checks;if(!ok)throw std::runtime_error(label);}
os::Config configuration(int width=64,int height=64){
    os::Config cfg;cfg.scenario=0;cfg.world_bounds={0,0,static_cast<std::uint16_t>(width),static_cast<std::uint16_t>(height)};
    cfg.limits.max_area=4096;cfg.limits.max_total_area=4096;return cfg;
}
void setup(World& world,int width=64,int height=64){
    world.reserve_region({0,0,width,height});world.reserve_temperature_region({0,0,width,height});
    world.set_simulation_region(cybersand::RectI64{0,0,width,height});
    world.configure_transient_obstacles({0,0,width,height},true);
    for(int x=0;x<width;++x)world.set(x,height-4,Material::Wall);
    (void)world.tick();
}
auto inventory(World& world,int width=64,int height=64){
    auto census=world.material_census({0,0,width,height},1048576);
    check(census.complete,"complete native inventory");return census.material_cells;
}
void interval(World& world,Lane& lane,unsigned segments=4,unsigned* observed_workers=nullptr){
    const auto before=world.completed_tick_index();
    check(lane.begin_interval(segments),"begin native motion interval");
    check(world.completed_tick_index()==before,"motion adds no native tick");
    const auto started=std::chrono::steady_clock::now();
    const auto stats=world.tick();
    const auto native_ns=static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now()-started).count());
    check(lane.finish_interval(native_ns),"finish native motion interval");
    if(observed_workers)*observed_workers=std::max(*observed_workers,stats.worker_threads_observed);
    check(world.completed_tick_index()==before+1,"exactly one native semantic tick");
}
void validate_claims(World& world,const Observation& observation){
    std::unordered_map<std::uint64_t,bool> ids,positions;
    for(const auto& p:observation.motion){
        const auto at=floor_cell(p.q);
        check(ids.emplace(p.id,true).second,"unique live motion identity");
        check(positions.emplace(static_cast<std::uint64_t>(at.y)*4096+static_cast<std::uint64_t>(at.x),true).second,
            "unique live motion coordinate");
        check(static_cast<unsigned>(world.stored_material(at.x,at.y))==p.cell.material &&
            world.stored_state_a(at.x,at.y)==p.cell.a && world.stored_state_b(at.x,at.y)==p.cell.b &&
            world.stored_temperature(at.x,at.y)==p.cell.temperature,"exact live native payload");
        check(world.transient_obstacle_at(at.x,at.y)==0,"live claim not protected occupancy");
        check(world.stored_mutation_witness(at.x,at.y).available(),"live claim real native mutation witness");
    }
}
void simultaneous_materials(unsigned workers,Contact contact){
    cybersand::WorldConfig config;config.worker_threads=workers;
    World world(config);setup(world);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,101+workers,64,64,8,contact);
    auto expected=inventory(world);
    unsigned workers_observed{};
    constexpr std::array<Material,3> materials{Material::RedBrick,Material::Wood,Material::SteelPlate};
    for(unsigned n=0;n<materials.size();++n){
        const auto earlier=lane.completed();
        check(lane.before_managed_edit(),"witnessed further credit admission");
        const Pos at{8+static_cast<int>(n)*16,8};world.set(at.x,at.y,materials[n]);
        ++expected[static_cast<unsigned>(materials[n])];
        const Cell payload{0,200,static_cast<std::uint8_t>(materials[n]),0};
        check(lane.adopt_material(world.material_audition_world_id(),world.completed_tick_index(),at,payload,{0,256})==Admission::accepted,
            "later material claim adopts while earlier claims active");
        const auto after=lane.completed();
        check(after.motion.size()==earlier.motion.size()+1,"simultaneous population grows");
        for(std::size_t i=0;i<earlier.motion.size();++i){
            const auto& a=earlier.motion[i];const auto& b=after.motion[i];
            check(a.id==b.id&&a.q==b.q&&a.cell==b.cell&&a.v.x==b.v.x&&a.v.y==b.v.y,
                "unrelated credit preserves exact earlier motion");
        }
        check(after.stats.revoked==0,"later credit revokes no unaffected claim");
        validate_claims(world,after);check(inventory(world)==expected,"explicit added inputs exact inventory");
        interval(world,lane,4,&workers_observed);interval(world,lane,4,&workers_observed);
    }
    check(lane.active()==3,"all three material populations simultaneously active");
    for(unsigned t=0;t<160&&lane.active();++t){interval(world,lane,4,&workers_observed);validate_claims(world,lane.completed());check(inventory(world)==expected,"ongoing mixed material conservation");}
    check(lane.active()==0&&lane.stats().deposited==3&&lane.stats().revoked==0,"three materials naturally deposit without revocation");
    check(inventory(world)==expected,"settled complete per-material inventory");
    std::cout<<"{\"case\":\"renaissance-native-simultaneous-materials\",\"scope\":\"actual_world_motion_only\",\"status\":\"PASS\",\"workers_requested\":"
        <<workers<<",\"workers_observed_peak\":"<<workers_observed<<",\"contact\":\""<<(contact==Contact::finite?"finite":"point")<<"\",\"peak_active\":3,\"deposited\":3,\"revoked\":0}\n";
}
void targeted_mutation_and_aba(){
    World world;setup(world);world.set(8,8,Material::RedBrick);world.set(24,8,Material::SteelPlate);
    os::Coordinator coordinator(world,configuration());Lane lane(world,201,64,64,8,Contact::finite);
    check(lane.admit({8,8},{256,128})==Admission::accepted&&lane.admit({24,8},{0,256})==Admission::accepted,"ABA setup admissions");
    const auto before=lane.completed();const auto hard=world.hard_surface_revision();
    const auto witness=world.stored_mutation_witness(8,8);
    check(lane.before_managed_edit(),"targeted owner boundary");
    world.set(8,8,Material::Wall);world.set(8,8,Material::RedBrick);
    check(world.hard_surface_revision()==hard,"hard-to-hard ABA bypasses coarse topology counter");
    check(world.stored_mutation_witness(8,8)!=witness,"actual journal witnesses equal-payload ABA");
    check(lane.reconcile_owner_mutations(),"targeted ABA reconciliation");
    const auto after=lane.completed();
    check(after.motion.size()==1&&after.motion[0].id==before.motion[1].id&&after.motion[0].v.y==256,
        "only replaced payload loses old motion claim");
    check(after.stats.revoked==1,"exactly one ABA revocation");
    check(world.stored_material(8,8)==Material::RedBrick,"ABA revocation never deletes replaced matter");
    check(lane.admit({8,8},{})==Admission::accepted,"fresh explicit claim on current ABA material");
    const auto fresh=lane.completed().motion.back().id;
    check(fresh>before.motion[0].id,"fresh admission has new motion identity");
    world.set_temperature(8,8,201);world.set_temperature(8,8,200);
    check(lane.reconcile_owner_mutations()&&lane.active()==1&&lane.stats().revoked==2,"temperature ABA also revokes only changed claim");
    check(world.set_transient_obstacle(24,8,1),"actual protected occupancy installation");
    check(lane.reconcile_owner_mutations()&&lane.active()==0&&lane.stats().revoked==3,"masking revokes claim without material deletion");
    check(world.stored_material(24,8)==Material::SteelPlate,"masked material retained");
    std::cout<<"{\"case\":\"renaissance-native-targeted-aba\",\"status\":\"PASS\",\"payload_aba\":1,\"temperature_aba\":1,\"protected_claim\":1}\n";
}
void watch_lifetime_and_foreign_thread(){
    World world;setup(world);world.set(8,8,Material::RedBrick);
    auto coordinator=std::make_unique<os::Coordinator>(world,configuration());
    Lane lane(world,301,64,64,2,Contact::finite);check(lane.admit({8,8},{0,256})==Admission::accepted,"lifetime setup");
    const auto before=lane.completed();const auto hash=world.physical_state_hash();
    bool refused=false;
    std::thread foreign([&]{
        refused=!lane.before_external_edit()&&!lane.before_managed_edit()&&!lane.reconcile_owner_mutations()&&
            !lane.begin_interval()&&!lane.finish_interval()&&lane.admit({8,8},{})==Admission::held;
    });foreign.join();
    check(refused&&world.physical_state_hash()==hash&&lane.completed().motion[0].id==before.motion[0].id,
        "foreign thread cannot mutate claims or World");
    const auto witness=world.stored_mutation_witness(8,8);coordinator.reset();
    check(!world.stored_mutation_frontier().available(),"disposed watch unavailable");
    coordinator=std::make_unique<os::Coordinator>(world,configuration());
    check(world.stored_mutation_witness(8,8).watch_generation>witness.watch_generation,"reattachment has fresh watch generation");
    check(!lane.reconcile_owner_mutations()&&lane.active()==0&&lane.stats().revoked==1,"same-World watch ABA refuses old motion");
    check(world.physical_state_hash()==hash,"watch ABA affects no matter");
    std::cout<<"{\"case\":\"renaissance-native-watch-lifetime\",\"status\":\"PASS\",\"foreign_thread_refused\":true,\"watch_aba_refused\":true}\n";
}
void completed_watch_replacement(){
    World world;setup(world);world.set(8,8,Material::RedBrick);
    auto coordinator=std::make_unique<os::Coordinator>(world,configuration());
    Lane lane(world,302,64,64,1,Contact::finite);
    check(lane.admit({8,8},{0,256})==Admission::accepted&&lane.begin_interval(),"pending watch-replacement setup");
    const auto before_tick=world.completed_tick_index();
    (void)world.tick();const auto completed_hash=world.physical_state_hash();
    coordinator.reset();coordinator=std::make_unique<os::Coordinator>(world,configuration());
    check(!lane.finish_interval()&&lane.held()&&!lane.interval_pending()&&lane.active()==0,
        "replacement after actual tick returns failure with completed frontier retained");
    check(world.completed_tick_index()==before_tick+1&&lane.stats().intervals==1&&
        world.physical_state_hash()==completed_hash,"watch-replacement failure does not invent World rollback");
    bool refused=false;try{(void)lane.completed();}catch(const std::logic_error&){refused=true;}
    check(refused,"held completed cohort is not published as healthy");
    std::cout<<"{\"case\":\"renaissance-native-completed-watch-replacement\",\"status\":\"PASS\",\"actual_tick_retained\":true,\"healthy_completion_refused\":true}\n";
}
void explicit_support_wake(){
    World world;setup(world);world.set(8,16,Material::Wood);world.set(8,18,Material::Wall);
    os::Coordinator coordinator(world,configuration());Lane lane(world,401,64,64,1,Contact::finite);
    check(lane.admit({8,16},{})==Admission::accepted,"wake initial admission");
    const auto original=lane.completed().motion.front().id;
    for(unsigned i=0;i<40&&lane.active();++i)interval(world,lane);
    check(lane.active()==0&&world.stored_material(8,17)==Material::Wood,"supported claim naturally retired");
    check(lane.before_managed_edit(),"support edit boundary");world.set(8,18,Material::Empty);
    check(lane.reconcile_owner_mutations()&&lane.active()==0,"support edit does not invent automatic wake");
    const auto expected=inventory(world);
    const Adoption fresh{{8,17},Cell{0,200,7,0},{},world.stored_mutation_witness(8,17)};
    check(lane.adopt_material_batch(world.material_audition_world_id(),world.completed_tick_index(),std::span(&fresh,1))==Admission::accepted,
        "fresh exact native admission after support removal");
    check(lane.completed().motion.front().id>original,"support wake fresh motion identity");
    for(unsigned i=0;i<160&&lane.active();++i){interval(world,lane);check(inventory(world)==expected,"wake preserves complete material inventory");}
    check(lane.active()==0&&lane.stats().deposited==2&&world.stored_material(8,59)==Material::Wood,"readmitted Wood falls and deposits on lower support");
    std::cout<<"{\"case\":\"renaissance-native-explicit-support-wake\",\"status\":\"PASS\",\"admissions\":2,\"depositions\":2,\"automatic_wake\":false}\n";
}
void bounded_batch_wake(){
    World world;setup(world);world.set(8,8,Material::RedBrick);world.set(16,8,Material::Wood);world.set(24,8,Material::SteelPlate);
    os::Coordinator coordinator(world,configuration());Lane lane(world,402,64,64,3,Contact::finite);
    check(lane.admit({8,8},{0,128})==Admission::accepted,"batch wake earlier active claim");
    const auto original=lane.completed().motion.front();const auto expected=inventory(world);
    std::array<Adoption,2> requests{{
        {{16,8},Cell{0,200,7,0},{},world.stored_mutation_witness(16,8)},
        {{24,8},Cell{0,200,62,0},{},world.stored_mutation_witness(24,8)}}};
    const auto world_id=world.material_audition_world_id(),tick=world.completed_tick_index();
    auto duplicate=requests;duplicate[1]=duplicate[0];
    check(lane.adopt_material_batch(world_id,tick,duplicate)==Admission::occupied&&lane.active()==1,
        "duplicate fresh wake cell refuses whole motion batch");
    world.set(24,8,Material::Wall);world.set(24,8,Material::SteelPlate);
    check(lane.adopt_material_batch(world_id,tick,requests)==Admission::unsupported&&lane.active()==1,
        "late stale witness refuses without admitting valid earlier prefix");
    requests[1].witness=world.stored_mutation_witness(24,8);
    check(lane.adopt_material_batch(world_id,tick+1,requests)==Admission::invalid&&lane.active()==1,
        "future native wake frontier refuses");
    check(lane.adopt_material_batch(world_id,tick,requests)==Admission::accepted&&lane.active()==3,
        "complete fresh current native cohort admitted");
    const auto observed=lane.completed();
    check(observed.motion.front().id==original.id&&observed.motion.front().v.y==original.v.y&&
        observed.motion.front().q==original.q,"fresh batch preserves earlier native motion exactly");
    check(lane.stats().admitted==3&&lane.stats().revoked==0&&inventory(world)==expected,
        "fresh motion changes no material and counts one exact cohort");
    std::cout<<"{\"case\":\"renaissance-native-bounded-batch-wake\",\"status\":\"PASS\",\"new_claims\":2,\"preserved_claims\":1,\"material_writes\":0}\n";
}
void simultaneous_population(std::size_t population){
    constexpr int width=256,height=256;
    World world;setup(world,width,height);os::Coordinator coordinator(world,configuration(width,height));
    Lane lane(world,500+population,width,height,population,Contact::finite);
    auto expected=inventory(world,width,height);std::size_t offset=0;
    std::uint64_t loaded=0,peak=0;std::vector<std::uint64_t> times,motion_times,native_times,publication_times;
    while(offset<population){
        check(lane.before_managed_edit(),"population witnessed credit boundary");
        const auto batch=std::min<std::size_t>(64,population-offset);
        for(std::size_t i=0;i<batch;++i){const auto index=offset+i;world.set(8+static_cast<int>(index%120)*2,8+static_cast<int>(index/120)*2,Material::RedBrick);++expected[43];}
        for(std::size_t i=0;i<batch;++i){const auto index=offset+i;
            check(lane.adopt_material(world.material_audition_world_id(),world.completed_tick_index(),
                {8+static_cast<int>(index%120)*2,8+static_cast<int>(index/120)*2},Cell{0,200,43,0},{})==Admission::accepted,"successive population claim");}
        offset+=batch;peak=std::max<std::uint64_t>(peak,lane.active());
        // All credit batches share one completed frontier. Sustained activity
        // below is measured separately from this explicit authoring/adoption.
    }
    check(lane.active()==population,"all requested claims simultaneously active");
    check(lane.admit({0,0},{})==Admission::capacity,"active population cap refuses without mutation");
    for(unsigned i=0;i<48;++i){
        const auto active=lane.active();const auto started=std::chrono::steady_clock::now();interval(world,lane);
        if(active){
            ++loaded;times.push_back(static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-started).count()));
            motion_times.push_back(lane.stats().motion_ns);native_times.push_back(lane.stats().native_ns);publication_times.push_back(lane.stats().publication_ns);
        }
        check(inventory(world,width,height)==expected,"loaded population exact custody");validate_claims(world,lane.completed());
    }
    check(lane.stats().revoked==0&&loaded==48,"sustained loaded population without revocation");
    std::sort(times.begin(),times.end());
    const auto sum=std::accumulate(times.begin(),times.end(),std::uint64_t{});
    auto percentile=[](std::vector<std::uint64_t>& values,unsigned percent){
        std::sort(values.begin(),values.end());return values[(values.size()*percent+99)/100-1];
    };
    std::cout<<"{\"case\":\"renaissance-native-simultaneous-population\",\"scope\":\"actual_world_motion_only\",\"status\":\"PASS\",\"peak_active\":"<<peak
        <<",\"final_active\":"<<lane.active()<<",\"loaded_intervals\":"<<loaded<<",\"relocations\":"<<lane.stats().relocations
        <<",\"whole_interval_p50_ns\":"<<percentile(times,50)<<",\"whole_interval_p95_ns\":"<<percentile(times,95)
        <<",\"whole_interval_p99_ns\":"<<percentile(times,99)<<",\"whole_interval_worst_ns\":"<<times.back()
        <<",\"completed_intervals_per_second\":"<<(static_cast<double>(loaded)*1e9/static_cast<double>(sum))
        <<",\"nested_motion_p50_ns\":"<<percentile(motion_times,50)<<",\"nested_native_tick_p50_ns\":"<<percentile(native_times,50)
        <<",\"nested_publication_p50_ns\":"<<percentile(publication_times,50)
        <<",\"sparse_storage_lower_bound\":"<<lane.storage_lower_bound()<<"}\n";
}
}
int main(){
    try{
        targeted_mutation_and_aba();watch_lifetime_and_foreign_thread();completed_watch_replacement();explicit_support_wake();bounded_batch_wake();
        for(const auto contact:{Contact::point,Contact::finite})for(unsigned workers:{1U,2U,4U,6U})simultaneous_materials(workers,contact);
        simultaneous_population(64);simultaneous_population(256);simultaneous_population(1024);
        std::cout<<"{\"case\":\"renaissance-native-owner-total\",\"status\":\"PASS\",\"checks\":"<<checks<<"}\n";
    }catch(const std::exception& e){std::cerr<<"RENAISSANCE_NATIVE_FAILURE: "<<e.what()<<'\n';return 1;}
}
