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
bool independent_square_sweep(Pos from_q,Pos to_q,Pos obstacle){
    // Independent continuous unit-square diagnostic; deliberately not the
    // implementation's snapped-prefix/contact predicate.
    long double enter=0,leave=1;
    for(int axis=0;axis<2;++axis){
        const long double begin=axis?from_q.y:from_q.x;
        const long double end=axis?to_q.y:to_q.x;
        const long double centre_coordinate=(axis?obstacle.y:obstacle.x)*256.0L+128;
        const long double low=centre_coordinate-256,high=centre_coordinate+256;
        const auto delta=end-begin;
        if(delta==0){if(begin<=low||begin>=high)return false;continue;}
        auto a=(low-begin)/delta,b=(high-begin)/delta;
        if(a>b)std::swap(a,b);
        enter=std::max(enter,a);leave=std::min(leave,b);
        if(enter>=leave)return false;
    }
    return enter<leave;
}
Pos actual_single_material(World& world,Material material){
    Pos found{-1,-1};unsigned count=0;
    for(int y=0;y<64;++y)for(int x=0;x<64;++x)if(world.stored_material(x,y)==material){
        found={x,y};++count;
        check(world.stored_state_a(x,y)==0&&world.stored_state_b(x,y)==0&&
            world.stored_temperature(x,y)==200,"contact control exact actual payload");
        check(world.transient_obstacle_at(x,y)==0,"contact control outside protected occupancy");
    }
    check(count==1,"contact control complete one-cell material census");return found;
}
void contact_support_case(unsigned geometry,Material material,Contact contact,RestSupport rest){
    World world;setup(world);
    std::vector<Pos> obstacles;
    for(int x=0;x<64;++x)obstacles.push_back({x,60});
    auto wall=[&](int x,int y){world.set(x,y,Material::Wall);obstacles.push_back({x,y});};
    Pos initial{8,8};Velocity velocity{2048,0};const char* label="thin_side_wall";
    if(geometry==0){for(int y=0;y<=40;++y)wall(12,y);}
    else if(geometry==1){
        label="thin_ceiling";initial={8,20};velocity={0,-2048};
        for(int x=4;x<=16;++x)wall(x,16);
    }else if(geometry==2){
        label="one_cell_vertical_gap";initial={13,4};velocity={0,2048};
        for(int y=0;y<=50;++y){wall(12,y);wall(14,y);}
    }else{
        label="corner_sweep_diagnostic";wall(12,10);velocity={2048,1792};
    }
    world.set(initial.x,initial.y,material);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,600+geometry,64,64,1,contact,PeerSupport::provisional,rest);
    const auto expected=inventory(world);const auto start=world.completed_tick_index();
    check(lane.admit(initial,velocity)==Admission::accepted,"contact control actual native claim");
    const Pos attempted{initial.x*256+128+velocity.x,
        initial.y*256+128+std::min(velocity.y+gravity,speed_cap)};
    bool intended_square_contact=false;
    for(const auto& obstacle:obstacles)
        intended_square_contact|=independent_square_sweep(centre(initial),attempted,obstacle);
    interval(world,lane,1);
    const auto first=lane.completed();const auto first_at=actual_single_material(world,material);
    const bool first_contact=first.stats.contacts!=0;
    const bool unsupported_first=world.stored_material(first_at.x,first_at.y+1)==Material::Empty;
    bool observed_square_crossing=false;
    for(const auto& obstacle:obstacles)
        observed_square_crossing|=independent_square_sweep(centre(initial),centre(first_at),obstacle);
    if(geometry<=1){
        check(first_contact&&unsupported_first,"actual side/ceiling hit lacks downward support");
        if(rest==RestSupport::immediate_contact_control)
            check(first.motion.empty()&&first.stats.deposited==1,"historical contact control strands unsupported matter");
        else check(first.motion.size()==1&&first.motion[0].v.x==0&&first.motion[0].v.y==0&&
            first.stats.deposited==0&&first.stats.unsupported_contacts==1,
            "successor retains zeroed motion after unsupported contact");
    }
    if(geometry==2)check(!first_contact&&first.motion.size()==1&&first_at.x==13,
        "strict finite tangency passes the exactly one-cell gap");
    for(unsigned i=1;i<160&&lane.active();++i){
        interval(world,lane,1);validate_claims(world,lane.completed());
        check(inventory(world)==expected,"contact continuation exact complete census");
    }
    const auto final=lane.completed();const auto final_at=actual_single_material(world,material);
    check(final.motion.empty()&&final.stats.revoked==0&&final.stats.admitted==1&&final.stats.deposited==1,
        "contact control lifecycle closes without lost claims/material");
    if(rest==RestSupport::completed_hard_below&&geometry<=2)
        check(final_at.y==59&&world.stored_material(final_at.x,60)==Material::Wall,
            "successor continues to actual lower hard support");
    if(rest==RestSupport::immediate_contact_control&&geometry<=1)
        check(final_at==first_at&&final_at.y<59&&unsupported_first,"historical unsupported deposit preserved");
    check(inventory(world)==expected&&world.completed_tick_index()==start+final.stats.intervals,
        "contact support exact material and native semantic time");
    check(final.stats.launch_x+final.stats.contact_x+final.stats.revoked_x==0&&
        final.stats.launch_y+final.stats.gravity_y+final.stats.clamp_y+
        final.stats.contact_y+final.stats.revoked_y==0,"contact momentum ledger includes all dissipation and clamp");

    std::cout<<"{\"case\":\"renaissance-native-contact-support\",\"scope\":\"actual_world_motion_only\","
        <<"\"geometry\":\""<<label<<"\",\"material\":"<<unsigned(material)
        <<",\"contact\":\""<<(contact==Contact::finite?"finite":"point")
        <<"\",\"rest_law\":\""<<(rest==RestSupport::completed_hard_below?"completed_hard_below":"immediate_contact_control")
        <<"\",\"status\":\"PASS\",\"historical_unsupported_deposit\":"<<
            ((geometry<=1&&rest==RestSupport::immediate_contact_control)?"true":"false")
        <<",\"first_position\":["<<first_at.x<<","<<first_at.y<<"],\"final_position\":["<<final_at.x<<","<<final_at.y
        <<"],\"first_active\":"<<first.motion.size()<<",\"first_contact\":"<<(first_contact?"true":"false")
        <<",\"first_below_empty\":"<<(unsupported_first?"true":"false")
        <<",\"independent_attempted_square_contact\":"<<(intended_square_contact?"true":"false")
        <<",\"contact_without_attempted_square_overlap\":"<<((first_contact&&!intended_square_contact)?"true":"false")
        <<",\"observed_snapped_sweep_overlap\":"<<(observed_square_crossing?"true":"false")
        <<",\"first_projection_or_contact_residual_q\":["<<centre(first_at).x-attempted.x<<","<<centre(first_at).y-attempted.y
        <<"],\"completed_intervals\":"<<final.stats.intervals<<",\"contacts\":"<<final.stats.contacts
        <<",\"unsupported_contacts\":"<<final.stats.unsupported_contacts
        <<",\"qualified_support_contacts\":"<<final.stats.qualified_support_contacts
        <<",\"withdrawn_support_contacts\":"<<final.stats.withdrawn_support_contacts
        <<",\"contact_dissipation_q\":["<<final.stats.contact_x<<","<<final.stats.contact_y
        <<"],\"gravity_impulse_q\":"<<final.stats.gravity_y<<",\"vertical_clamp_q\":"<<final.stats.clamp_y
        <<",\"general_rigid_ccd\":false}\n";
}
void corrected_gravity_ballistic(){
    for(unsigned workers:{1U,4U}) for(unsigned segments:{1U,4U,16U}){
        cybersand::WorldConfig config;config.worker_threads=workers;
        World world(config);setup(world);
        world.set(8,8,Material::RedBrick);
        world.set_temperature(8,8,200);
        os::Coordinator coordinator(world,configuration());
        const auto expected_inventory=inventory(world);
        Lane lane(world,700+workers*20+segments,64,64,1,Contact::finite,
            PeerSupport::provisional,RestSupport::completed_hard_below,
            GravityLaw::original_60_residual);
        check(lane.admit({8,8},{0,0})==Admission::accepted,"corrected gravity admission");
        std::array<unsigned,2> crossings{};unsigned crossing_count=0;int last_y=8;
        for(unsigned interval_index=1;interval_index<=15;++interval_index){
            interval(world,lane,segments);
            const auto observation=lane.completed();
            validate_claims(world,observation);
            check(observation.motion.size()==1,"corrected gravity live ballistic claim");
            const auto at=floor_cell(observation.motion.front().q);
            if(at.y!=last_y){
                check(at.y==last_y+1&&crossing_count<crossings.size(),"corrected gravity monotone cell crossing");
                crossings[crossing_count++]=interval_index;last_y=at.y;
            }
            check(lane.gravity_residual()==(64U*interval_index)%15U,"corrected gravity bounded rational residual");
            check(observation.stats.contact_y==0&&observation.stats.clamp_y==0&&observation.stats.revoked_y==0,
                "corrected gravity unobstructed momentum controls");
        }
        const auto final=lane.completed();
        check(final.motion.size()==1&&final.motion.front().v.y==64,
            "corrected gravity exact 15-interval velocity");
        check(final.stats.gravity_y==64&&lane.gravity_residual()==0,
            "corrected gravity exact mean acceleration");
        check(crossing_count==2&&crossings[0]==8&&crossings[1]==14&&last_y==10,
            "corrected gravity q256 subcell crossing schedule");
        check(inventory(world)==expected_inventory,"corrected gravity conservative native inventory");
        std::cout<<"{\"case\":\"renaissance-native-corrected-gravity\",\"status\":\"PASS\","
            <<"\"workers_requested\":"<<workers<<",\"segments\":"<<segments
            <<",\"intervals\":15,\"gravity_q\":\"64/15\",\"final_velocity_q\":64,"
            <<"\"final_residual\":0,\"cell_crossings\":[8,14],\"final_cell_y\":10,"
            <<"\"contact_impulse_q\":0,\"clamp_impulse_q\":0,\"revoked_impulse_q\":0}\n";
    }
    // Historical q9 remains an explicit control and is intentionally different.
    cybersand::WorldConfig config;config.worker_threads=1;
    World world(config);setup(world);
    world.set(8,8,Material::RedBrick);
    world.set_temperature(8,8,200);
    os::Coordinator coordinator(world,configuration());
    Lane historical(world,799,64,64,1,Contact::finite);
    check(historical.admit({8,8},{0,0})==Admission::accepted,"historical gravity admission");
    for(unsigned i=0;i<15;++i)interval(world,historical,4);
    const auto control=historical.completed();
    check(control.motion.size()==1&&control.motion.front().v.y==135&&
        control.stats.gravity_y==135&&floor_cell(control.motion.front().q).y==12,
        "historical q9 control identity");
    std::cout<<"{\"case\":\"renaissance-native-historical-gravity-control\",\"status\":\"PASS\","
        <<"\"intervals\":15,\"gravity_q_per_interval\":9,\"final_velocity_q\":135,"
        <<"\"final_cell_y\":12}\n";
}

void completed_support_withdrawal(){
    World world;setup(world);world.set(8,17,Material::RedBrick);world.set(8,18,Material::Wall);
    os::Coordinator coordinator(world,configuration());
    Lane lane(world,650,64,64,1,Contact::finite);
    auto expected=inventory(world);const auto start=world.completed_tick_index();
    check(lane.admit({8,17},{0,512})==Admission::accepted&&lane.begin_interval(1),
        "completed support withdrawal starts actual motion");
    check(lane.stats().contacts==1&&lane.stats().qualified_support_contacts==1,
        "pre-native collision actually observed hard support");
    // Deliberate owner-test injection at the same boundary where a native
    // kernel can remove support. This is not exposed to ordinary app callers.
    world.set(8,18,Material::Empty);--expected[1];(void)world.tick();
    check(lane.finish_interval(),"complete actual native interval after support withdrawal");
    const auto first=lane.completed();
    check(first.motion.size()==1&&first.stats.deposited==0&&first.stats.revoked==0&&
        first.stats.withdrawn_support_contacts==1&&first.motion[0].v.x==0&&first.motion[0].v.y==0,
        "completed frontier rechecks actual support instead of retiring suspended material");
    for(unsigned i=0;i<160&&lane.active();++i){
        interval(world,lane,1);check(inventory(world)==expected,"withdrawn-support complete explicit-sink census");
    }
    check(lane.active()==0&&lane.stats().deposited==1&&lane.stats().revoked==0&&
        actual_single_material(world,Material::RedBrick)==Pos{8,59}&&
        world.completed_tick_index()==start+lane.stats().intervals,"withdrawn support continues to real lower terrain");
    std::cout<<"{\"case\":\"renaissance-native-completed-support-withdrawal\",\"status\":\"PASS\","
        <<"\"scope\":\"actual_world_controlled_native-boundary_mutation\",\"wall_sink\":1,"
        <<"\"first_active\":1,\"withdrawn_support_contacts\":1,\"final_position\":[8,59],"
        <<"\"completed_intervals\":"<<lane.stats().intervals<<",\"automatic_wake\":false}\n";
}

#include "world_ballistic_qualification.inc"
#include "owner_contact_qualification.inc"
#include "sleep_load_qualification.inc"
#include "lever_tie_qualification.inc"
}
int main(){
    try{
        owner_contact_protocol_contract();
        sleep_load_ledger_contract();
        lever_tie_contract();
        targeted_mutation_and_aba();watch_lifetime_and_foreign_thread();completed_watch_replacement();explicit_support_wake();bounded_batch_wake();
        for(const auto contact:{Contact::point,Contact::finite})for(unsigned workers:{1U,2U,4U,6U})simultaneous_materials(workers,contact);
        simultaneous_population(64);simultaneous_population(256);simultaneous_population(1024);
        for(auto material:{Material::RedBrick,Material::Wood,Material::SteelPlate})
            for(unsigned geometry:{0U,1U})
                for(auto rest:{RestSupport::immediate_contact_control,RestSupport::completed_hard_below})
                    contact_support_case(geometry,material,Contact::finite,rest);
        for(auto contact:{Contact::point,Contact::finite})
            for(unsigned geometry:{2U,3U})
                for(auto rest:{RestSupport::immediate_contact_control,RestSupport::completed_hard_below})
                    contact_support_case(geometry,Material::RedBrick,contact,rest);
        corrected_gravity_ballistic();completed_support_withdrawal();
        ballistic_segment_and_worker_contract();ballistic_independent_admission_phase();
        std::cout<<"{\"case\":\"renaissance-native-owner-total\",\"status\":\"PASS\",\"checks\":"<<checks<<"}\n";
    }catch(const std::exception& e){std::cerr<<"RENAISSANCE_NATIVE_FAILURE: "<<e.what()<<'\n';return 1;}
}
