#include "reactive.hpp"

#include <chrono>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using namespace cybersand::coupling_lab::reactive;
using Clock=std::chrono::steady_clock;
std::uint64_t assertions=0, cases=0;
void require(bool value,const char* message) {
    ++assertions;
    if(!value) throw std::runtime_error(message);
}
bool close(double a,double b,double tolerance=1e-9) {return std::abs(a-b)<=tolerance;}
World make_world(int width=128,int height=128) {
    WorldConfig config;
    config.worker_threads=1;
    config.backend=SimulationBackend::SerialInPlace;
    World world(config);
    world.reserve_region({0,0,width,height});
    world.reserve_temperature_region({0,0,width,height});
    world.configure_transient_obstacles({0,0,width,height},true);
    return world;
}
std::int64_t sum_energy(const World& w,const Body& b,std::span<const Point> points) {
    auto total=b.energy;
    for(const auto p:points) total+=w.stored_temperature(p.x,p.y);
    return total;
}
void pass(const char* name) {
    ++cases;
    std::cout<<"{\"kind\":\"case\",\"lane\":\"reactive\",\"name\":\""<<name<<"\",\"passed\":true}\n";
}

void heat_and_mask_accounting() {
    auto world=make_world();
    Body body;
    body.units=body.initial_units=16;
    body.energy=6400;
    std::array<Point,16> points{};
    for(std::size_t i=0;i<points.size();++i) {
        points[i]={static_cast<std::int64_t>(i)+10,10};
        world.set(points[i].x,points[i].y,Material::Fire);
        world.set_temperature(points[i].x,points[i].y,2000);
    }
    const auto initial=sum_energy(world,body,points);
    std::uint64_t probes=0,writes=0;
    double previous=body.temperature(), maximum_cooling_step=0;
    std::vector<double> temperatures{previous};
    for(int step=0;step<96;++step) {
        std::array<Contact,16> samples{};
        for(std::size_t i=0;i<samples.size();++i) samples[i]=capture(world,points[i],1);
        const auto r=exchange_heat(world,body,samples,1);
        require(!r.refused && r.probes<=32 && r.writes<=32,"bounded thermal step");
        require(sum_energy(world,body,points)==initial,"equal opposite integer heat exchange");
        require(body.temperature()>=200 && body.temperature()<=2000,"pair exchange stays inside initial thermal envelope");
        maximum_cooling_step=std::max(maximum_cooling_step,previous-body.temperature());
        require(expose(body,1.0/60.0),"fixed thermal exposure");
        probes+=r.probes;writes+=r.writes;previous=body.temperature();
        if(step%8==7) temperatures.push_back(previous);
    }
    require(body.ignited && body.strength_milli<1000,"heated body ignites and weakens");
    world.set_temperature(40,40,3000);
    require(world.set_transient_obstacle(40,40,1),"body mask setup");
    const std::array<Contact,1> hidden{{capture(world,{40,40},1)}};
    const auto before=body.energy;
    const auto skipped=exchange_heat(world,body,hidden,1);
    require(world.temperature(40,40)==200 && world.stored_temperature(40,40)==3000,
            "visible thermal field hides occupied stored matter");
    require(skipped.skipped_masked==1 && body.energy==before,"masked stored heat is not ghost contact");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"finite_heat_body\","
        <<"\"source_temperature_units\":2000,\"body_temperature_units\":"<<body.temperature()
        <<",\"maximum_cooling_step_units\":"<<maximum_cooling_step
        <<",\"energy_residual\":"<<sum_energy(world,body,points)-initial
        <<",\"ignited\":true,\"strength_milli\":"<<body.strength_milli
        <<",\"probes\":"<<probes<<",\"affected_cells\":"<<writes
        <<",\"temperature_samples\":[";
    for(std::size_t i=0;i<temperatures.size();++i) std::cout<<(i?",":"")<<temperatures[i];
    std::cout<<"]}\n";
    pass("finite_heat_conservation_ignition_and_mask");
}

void thermal_rejected_shortcuts() {
    auto world=make_world();
    Body body;
    world.set(10,10,Material::Fire);
    const std::array<Contact,1> samples{{capture(world,{10,10},1)}};
    const auto original=body.energy;
    auto r=exchange_heat(world,body,samples,1);
    require(r.transfers==0 && body.energy==original,"native Fire ID is not a numerical heat reservoir");
    std::cout<<"{\"kind\":\"negative\",\"lane\":\"reactive\","
        <<"\"name\":\"fire_id_as_numeric_temperature\",\"rejected\":true,"
        <<"\"native_temperature_units\":"<<world.stored_temperature(10,10)
        <<",\"body_energy_change\":"<<body.energy-original<<"}\n";
    const auto hash=world.physical_state_hash();
    r=exchange_heat(world,body,samples,2);
    require(r.refused && hash==world.physical_state_hash(),"wrong epoch refuses before mutation");
    std::array<Contact,2> duplicates{{samples[0],samples[0]}};
    r=exchange_heat(world,body,duplicates,1);
    require(r.refused && body.energy==original,"duplicate heat sample refuses");
    Limits budget;budget.probes=0;
    r=exchange_heat(world,body,samples,1,budget);
    require(r.refused && world.physical_state_hash()==hash,"over budget refuses");
    auto invalid=body;invalid.energy=std::numeric_limits<std::int64_t>::max();
    r=exchange_heat(world,invalid,samples,1);
    require(r.refused && world.physical_state_hash()==hash,"invalid energy refuses without overflow");
    world.set_temperature(10,10,1000);
    r=exchange_heat(world,body,samples,1);
    require(r.refused && body.energy==original,"changed cell witness refuses");
    pass("stale_duplicate_capacity_and_numeric_refusals");
}

void corrosion_release_deposit() {
    auto world=make_world();
    Body body;
    body.units=body.initial_units=20;
    body.energy=8003;
    body.position={10,10};body.velocity={3,-2};body.angle=0.5;body.angular_velocity=2;
    const auto initial_energy=body.energy;
    require(world.set_cell_state(12,10,Material::Acid,120,0),"acid reservoir fixture");
    require(world.set_cell_state(13,10,Material::Acid,120,0),"second acid reservoir fixture");
    for(int step=0;step<5;++step) {
        const std::array<Contact,2> samples{{capture(world,{12,10},1),capture(world,{13,10},1)}};
        const auto r=corrode(world,body,samples,1);
        require(!r.refused && r.transfers==2 && r.writes==2,"bounded acid release");
        require(body.accounted_units()==20,"source plus pending material quantity");
    }
    require(body.units==10 && body.pending_count==10 && body.shape_dirty,"damage marks rigid shape rebuild");
    require(world.stored_material(12,10)==Material::Empty && world.stored_material(13,10)==Material::Empty,
            "acid consumed finite native strength");
    std::int64_t pending_energy=0;
    for(std::size_t i=0;i<body.pending_count;++i) {
        const auto& p=body.pending[i];
        require(p.body_id==body.id && p.generation==body.generation && p.ordinal==i,"released identity");
        const auto offset=p.position-body.position;
        require(close(p.velocity.x,body.velocity.x-body.angular_velocity*offset.y) &&
                close(p.velocity.y,body.velocity.y+body.angular_velocity*offset.x),"rigid point velocity transfer");
        require(close(p.position.x,12.5+static_cast<double>(i%2)) && close(p.position.y,10.5),
                "rotated local release transform");
        pending_energy+=p.energy;
    }
    require(body.energy+pending_energy==initial_energy,"released energy stays accounted");
    const std::array<Point,10> destinations{{{12,10},{13,10},{12,11},{13,11},{11,10},
        {14,10},{11,11},{14,11},{12,9},{13,9}}};
    const std::span<const Point> blocked(destinations.data(),8);
    for(const auto p:blocked) world.set(p.x,p.y,Material::Wall);
    auto result=deposit(world,body,blocked);
    require(result.transfers==0 && body.pending_count==10,"blocked release keeps pending ownership");
    for(const auto p:blocked) world.set(p.x,p.y,Material::Empty);
    std::int64_t emitted_energy=0,quantization=0;
    Vec uninstalled_momentum;
    double maximum_displacement=0;
    for(int batch=0;batch<2;++batch) {
        const std::span<const Point> free(destinations.data()+batch*8,batch==0?8U:2U);
        result=deposit(world,body,free);
        emitted_energy+=result.emitted_energy;quantization+=result.quantization_energy;
        uninstalled_momentum=uninstalled_momentum+result.uninstalled_momentum;
        maximum_displacement=std::max(maximum_displacement,result.maximum_displacement);
    }
    require(body.pending_count==0 && body.emitted_units==10 && body.accounted_units()==20,"debris complete quantity");
    require(body.energy+emitted_energy==initial_energy,"body and emitted heat ledger");
    std::int64_t native_energy=0;
    for(const auto p:destinations) {
        require(world.stored_material(p.x,p.y)==Material::Dust,"actual deposited native product");
        native_energy+=world.stored_temperature(p.x,p.y); // declared destination capacity 1
    }
    require(body.energy+native_energy+quantization==initial_energy,"native deposited energy matches next-step heat sampler");
    require(close(uninstalled_momentum.x,20) && close(uninstalled_momentum.y,40),"uninstalled solid-cell momentum reported");
    require(maximum_displacement<=2,"nearby raster deposit displacement explicit");
    require(world.set_cell_state(50,50,Material::Acid,48,0),"invalid body control acid");
    auto invalid=body;invalid.velocity.x=std::numeric_limits<double>::quiet_NaN();
    const std::array<Contact,1> acid{{capture(world,{50,50},1)}};
    const auto before=world.physical_state_hash();
    require(corrode(world,invalid,acid,1).refused && world.physical_state_hash()==before,
            "invalid body must not debit chemical source");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"corrode_return_to_pixels\","
        <<"\"initial_units\":20,\"rigid_units\":"<<body.units<<",\"cellular_debris_units\":"<<body.emitted_units
        <<",\"pending_units\":0,\"material_residual\":"<<static_cast<std::int64_t>(body.accounted_units())-20
        <<",\"energy_residual\":"<<body.energy+emitted_energy-initial_energy
        <<",\"thermal_quantization_residue\":"<<quantization
        <<",\"uninstalled_native_momentum\":["<<uninstalled_momentum.x<<","<<uninstalled_momentum.y
        <<"],\"maximum_deposition_displacement\":"<<maximum_displacement
        <<",\"native_deposit_heat_capacity\":1,\"acid_strength_consumed\":240}\n";
    pass("corrosion_transform_velocity_identity_and_blocked_release");
}

void attachments_tear_and_identity() {
    auto world=make_world();
    world.set(8,10,Material::Plant);
    Body body;body.position={10.5,10.5};
    std::array<Attachment,1> links{{attach(body,capture(world,{8,10},1),{0,0},12,20,2)}};
    body.position.x+=0.25;
    auto result=attachments(world,body,links,1,1.0/60.0);
    require(!result.refused && result.body_impulse.x<0,"stretched vine returns restoring impulse");
    require(close(result.body_impulse.x+result.cellular_reaction.x,0) &&
            close(result.body_impulse.y+result.cellular_reaction.y,0),"equal opposite attachment ledger");
    auto half_links=links;
    const auto half=attachments(world,body,half_links,1,1.0/120.0);
    require(close(result.body_impulse.x,2*half.body_impulse.x),"fixed-state attachment impulse scales with dt");
    body.position.x+=3;
    result=attachments(world,body,links,1,1.0/60.0);
    require(result.torn==1 && result.torn_mask==1 && length(result.body_impulse)==0,"overextended vine tears without force spike");
    const std::array<Contact,1> torn{{links[0].cell}};
    const auto released=crush(world,torn,1,2);
    require(released.transfers==1 && world.stored_material(8,10)==Material::Dust,"explicit tear proposal returns foliage to native debris");
    world.set(8,10,Material::Plant);
    links[0]=attach(body,capture(world,{8,10},1),{0,0});
    body.generation+=1;
    result=attachments(world,body,links,1,1.0/60.0);
    require(result.orphaned==1 && !links[0].active && length(result.body_impulse)==0,"new body generation retires old anchor");
    links[0]=attach(body,capture(world,{8,10},1),{0,0});
    body.shape_revision+=1;
    result=attachments(world,body,links,1,1.0/60.0);
    require(result.orphaned==1,"damaged shape retires local anchor conservatively");
    links[0]=attach(body,capture(world,{8,10},1),{0,0});
    world.set(8,10,Material::Dust);
    result=attachments(world,body,links,1,1.0/60.0);
    require(result.orphaned==1,"native cell replacement retires anchor");
    world.set(8,10,Material::Plant);
    links[0]=attach(body,capture(world,{8,10},1),{0,0});
    links[0].damping=std::numeric_limits<double>::quiet_NaN();
    result=attachments(world,body,links,1,1.0/60.0);
    require(result.refused && links[0].active,"invalid spring input refuses before mutation");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"vegetation_attachment_tear\","
        <<"\"attachments_per_body\":1,\"stretch_impulse_x\":"<<2*half.body_impulse.x
        <<",\"reaction_residual\":0,\"torn_cells\":1,\"shape_change_orphaned\":1}\n";
    pass("attachment_impulse_tearing_and_owner_identity");
}

struct GrowthObservation {
    std::uint64_t hash=0;
    std::uint32_t grown=0,spent=0,max_probes=0;
    std::vector<Point> path;
};
GrowthObservation grow_around_body(bool output) {
    auto world=make_world();
    for(int y=44;y<53;++y) for(int x=10;x<25;++x)
        require(world.set_transient_obstacle(x,y,1),"rectangular coherent obstacle");
    Point tip{12,57};
    require(world.set_cell_state(tip.x,tip.y,Material::Plant,48,0),"finite living tip");
    GrowthObservation result;result.path.push_back(tip);
    for(int step=0;step<48;++step) {
        const auto r=grow(world,tip,1);
        require(!r.refused && r.probes<=4 && r.writes<=2,"growth local budget");
        result.grown+=r.grown;result.spent+=r.spent;result.max_probes=std::max(result.max_probes,static_cast<std::uint32_t>(r.probes));
        tip=r.next;
        if(r.grown) result.path.push_back(tip);
    }
    require(result.grown==48 && result.spent==48 && world.stored_state_a(tip.x,tip.y)==0,"finite growth accounting");
    for(int y=44;y<53;++y) for(int x=10;x<25;++x)
        require(world.stored_material(x,y)==Material::Empty,"growth does not cross occupied hull");
    require(tip.x>=25 && tip.y<44,"growth routes around coherent obstacle");
    require(grow(world,tip,1).writes==0,"exhausted growth stops");
    result.hash=world.physical_state_hash();
    if(output) {
        std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"growth_around_wreckage\","
            <<"\"budget_initial\":48,\"budget_spent\":"<<result.spent<<",\"new_cells\":"<<result.grown
            <<",\"maximum_probes_per_step\":"<<result.max_probes
            <<",\"occupied_rectangle\":[10,44,15,9],\"path\":[";
        for(std::size_t i=0;i<result.path.size();++i) std::cout<<(i?",":"")<<"["<<result.path[i].x<<","<<result.path[i].y<<"]";
        std::cout<<"]}\n";
    }
    return result;
}

void roots_crush_and_regrowth() {
    auto world=make_world();
    for(int x=10;x<22;++x) world.set(x,20,Material::PackedEarth);
    Point root{12,16};
    require(world.set_cell_state(root.x,root.y,Material::Plant,20,0),"finite root tip");
    std::uint32_t grown=0;
    for(int step=0;step<20;++step) {const auto r=grow(world,root,1,1);root=r.next;grown+=r.grown;}
    require(root.x>=22 && root.y>20,"root follows local free corridor around terrain");
    require(world.stored_material(12,20)==Material::PackedEarth,"root does not overwrite terrain");
    std::array<Contact,8> foliage{};
    for(int i=0;i<8;++i) {
        world.set(40+i,40,Material::Plant);
        require(world.set_transient_obstacle(40+i,40,1),"heavy proxy occupancy");
        foliage[static_cast<std::size_t>(i)]=capture(world,{40+i,40},1);
    }
    require(world.set_transient_obstacle(49,40,1),"empty cell under moving proxy for regrowth witness");
    Limits limit;limit.writes=3;
    const auto masked=crush(world,foliage,1,2,limit);
    require(masked.transfers==0 && masked.deferred==8 && masked.skipped_masked==8,
            "native masked foliage writes explicitly defer");
    world.clear_transient_obstacles();
    for(int i=0;i<8;++i) foliage[static_cast<std::size_t>(i)]=capture(world,{40+i,40},2);
    const auto r=crush(world,foliage,2,2,limit);
    require(r.transfers==3 && r.deferred==5,"crushing work cap explicit backlog");
    std::uint32_t dust=0,plants=0;
    for(int x=40;x<48;++x) {dust+=world.stored_material(x,40)==Material::Dust;plants+=world.stored_material(x,40)==Material::Plant;}
    require(dust==3 && plants==5 && dust+plants==8,"crushed foliage material quantity");
    Point regrowth{49,43};
    require(world.set_cell_state(regrowth.x,regrowth.y,Material::Plant,8,0),"new finite regrowth budget");
    for(int i=0;i<8;++i) regrowth=grow(world,regrowth,-1).next;
    require(regrowth.y<40,"regrowth after occupancy removed");
    require(world.stored_material(49,40)==Material::Plant,"growth enters the actual vacated occupancy cell");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"roots_foliage_and_regrowth\","
        <<"\"root_growth_cells\":"<<grown<<",\"crush_contacts\":8,\"crushed_cells\":3,"
        <<"\"deferred_cells\":5,\"masked_writes_deferred\":8,\"quantity_residual\":0,\"new_regrowth_budget\":8}\n";
    pass("root_terrain_heavy_proxy_crush_and_regrowth");
}

void gel_proxy_controls() {
    auto world=make_world();
    world.set(10,10,Material::Paste);world.set(10,9,Material::Sand);world.set(10,11,Material::Wall);
    auto r=gel_bridge(world,{10,10},{10,9});
    require(r.transfers==0,"single floor insufficient for opposing-anchor gel");
    world.set(9,10,Material::Wall);world.set(11,10,Material::Wall);
    r=gel_bridge(world,{10,10},{10,9});
    require(r.transfers==1 && r.probes<=6 && r.writes==2,"bounded gel bridge transaction");
    require(world.stored_material(10,10)==Material::Cement && world.stored_material(10,9)==Material::Dust,
            "gel and feed retain two cells as scar and waste");
    world.set(20,20,Material::Paste);world.set(20,19,Material::Water);world.set(19,20,Material::Wall);world.set(21,20,Material::Wall);
    r=gel_bridge(world,{20,20},{20,19});
    require(r.transfers==0 && world.stored_material(20,19)==Material::Water,"gel never consumes Water");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"gel_opposing_anchors\","
        <<"\"single_floor_conversions\":0,\"opposing_anchor_conversions\":1,\"water_consumed\":0,\"quantity_residual\":0}\n";
    pass("morph_gel_like_local_anchor_and_feed_controls");
}

void native_fire_evidence() {
    // Retain the failed first specimen: fleeting contact is not guaranteed
    // ignition, and ignition state is not the same as a changed material ID.
    auto fleeting=make_world();
    fleeting.set_simulation_region(RectI64{0,0,64,64});
    for(int x=10;x<26;++x) fleeting.set(x,30,Material::Wood);
    require(fleeting.set_cell_state(9,30,Material::Fire,250,0),"free native fire fixture");
    std::uint32_t fleeting_changed=0;
    for(int step=0;step<256;++step) (void)fleeting.tick();
    for(int x=10;x<26;++x) fleeting_changed+=fleeting.stored_material(x,30)!=Material::Wood;
    std::cout<<"{\"kind\":\"negative\",\"lane\":\"reactive\",\"name\":\"fleeting_fire_conversion_assumption\","
        <<"\"rejected\":true,\"native_ticks\":256,\"changed_wood_sites\":"<<fleeting_changed<<"}\n";

    auto world=make_world();
    world.set_simulation_region(RectI64{0,0,64,64});
    std::array<Point,16> wood{};
    std::size_t index=0;
    for(int y=29;y<=31;++y) for(int x=19;x<=21;++x)
        if(x!=20 || y!=30) wood[index++]={x,y};
    for(int x=22;x<30;++x) wood[index++]={x,30};
    require(index==wood.size(),"retained fire wood inventory");
    for(const auto p:wood) world.set(p.x,p.y,Material::Wood);
    require(world.set_cell_state(20,30,Material::Fire,250,0),"retained native fire fixture");
    std::array<bool,16> ignited{},transformed{};
    for(int step=0;step<1024;++step) {
        (void)world.tick();
        for(std::size_t i=0;i<wood.size();++i) {
            const auto p=wood[i];
            ignited[i]=ignited[i] || world.stored_state_b(p.x,p.y)>0;
            transformed[i]=transformed[i] || world.stored_material(p.x,p.y)!=Material::Wood;
        }
    }
    std::uint32_t ignitions=0,changes=0,occupied=0;
    for(std::size_t i=0;i<wood.size();++i) {
        ignitions+=ignited[i];changes+=transformed[i];
        occupied+=world.stored_material(wood[i].x,wood[i].y)!=Material::Empty;
    }
    require(ignitions>0 && changes>0,"retained native fire ignites and consumes wood");
    std::cout<<"{\"kind\":\"specimen\",\"lane\":\"reactive\",\"name\":\"native_fire_wood_contact\","
        <<"\"native_ticks\":1024,\"initial_wood_cells\":16,\"ever_ignited_cells\":"<<ignitions
        <<",\"ever_transformed_cells\":"<<changes<<",\"occupied_original_sites_at_end\":"<<occupied
        <<",\"scope\":\"native_material_reactions_only_no_rigid_solver\"}\n";
    pass("actual_native_fire_material_evidence");
}

void determinism() {
    const auto a=grow_around_body(true),b=grow_around_body(false);
    require(a.hash==b.hash && a.path==b.path && a.spent==b.spent,"fixed schedule native and proxy replay determinism");
    std::cout<<"{\"kind\":\"determinism\",\"lane\":\"reactive\","
        <<"\"same_host_fixed_schedule\":true,\"hash\":"<<a.hash<<",\"comparisons\":2,\"cross_platform_claim\":false}\n";
    pass("same_host_fixed_schedule_growth_determinism");
}

double percentile(std::vector<double> samples,double p) {
    std::sort(samples.begin(),samples.end());
    return samples[static_cast<std::size_t>(p*static_cast<double>(samples.size()-1))];
}
void benchmarks() {
    auto world=make_world(128,128);
    constexpr int bodies=64,probes=16,repetitions=80;
    std::array<Body,bodies> body{};
    std::array<std::array<Point,probes>,bodies> points{};
    for(int b=0;b<bodies;++b) for(int p=0;p<probes;++p) {
        points[static_cast<std::size_t>(b)][static_cast<std::size_t>(p)]={8+(b%8)*14+p%4,8+(b/8)*14+p/4};
        const auto q=points[static_cast<std::size_t>(b)][static_cast<std::size_t>(p)];world.set(q.x,q.y,Material::Fire);
    }
    std::vector<double> thermal_times;thermal_times.reserve(repetitions);
    std::uint64_t work_probes=0,work_writes=0;
    for(int run=0;run<repetitions;++run) {
        for(int b=0;b<bodies;++b) {
            body[static_cast<std::size_t>(b)].energy=12800;
            for(const auto q:points[static_cast<std::size_t>(b)]) world.set_temperature(q.x,q.y,2000);
        }
        const auto start=Clock::now();
        for(int b=0;b<bodies;++b) {
            std::array<Contact,probes> samples{};
            for(int p=0;p<probes;++p) samples[static_cast<std::size_t>(p)]=capture(world,points[static_cast<std::size_t>(b)][static_cast<std::size_t>(p)],1);
            const auto r=exchange_heat(world,body[static_cast<std::size_t>(b)],samples,1);
            if(r.refused) throw std::runtime_error("thermal benchmark refused");
            work_probes+=r.probes;work_writes+=r.writes;
        }
        thermal_times.push_back(std::chrono::duration<double,std::micro>(Clock::now()-start).count());
    }
    std::cout<<"{\"kind\":\"benchmark\",\"lane\":\"reactive\",\"name\":\"active_heat_capture_validate_apply\","
        <<"\"bodies\":"<<bodies<<",\"probes_per_body\":"<<probes<<",\"repetitions\":"<<repetitions
        <<",\"median_us\":"<<percentile(thermal_times,.5)<<",\"p95_us\":"<<percentile(thermal_times,.95)
        <<",\"probes_total\":"<<work_probes<<",\"affected_cells_total\":"<<work_writes
        <<",\"fixture_reset_timed\":false,\"world_tick_timed\":false,\"rapier_timed\":false}\n";
    std::array<Attachment,8> anchors{};
    Body tether;tether.position={64,64};
    for(int i=0;i<8;++i) {
        world.set(55,60+i,Material::Plant);
        anchors[static_cast<std::size_t>(i)]=attach(tether,capture(world,{55,60+i},1),{0,0},12,100,8);
    }
    tether.position.x+=.25;
    std::vector<double> spring_times;spring_times.reserve(repetitions);
    Vec sink;
    for(int run=0;run<repetitions;++run) {
        const auto start=Clock::now();
        for(int b=0;b<bodies;++b) {
            const auto r=attachments(world,tether,anchors,1,1.0/60.0);
            if(r.refused) throw std::runtime_error("attachment benchmark refused");
            sink=sink+r.body_impulse;
        }
        spring_times.push_back(std::chrono::duration<double,std::micro>(Clock::now()-start).count());
    }
    std::cout<<"{\"kind\":\"benchmark\",\"lane\":\"reactive\",\"name\":\"eight_attachments_validate_wrench\","
        <<"\"bodies\":"<<bodies<<",\"probes_per_body\":8,\"repetitions\":"<<repetitions
        <<",\"median_us\":"<<percentile(spring_times,.5)<<",\"p95_us\":"<<percentile(spring_times,.95)
        <<",\"probes_total\":"<<bodies*8*repetitions<<",\"affected_cells_total\":0,\"impulse_sink_x\":"<<sink.x
        <<",\"world_tick_timed\":false,\"rapier_timed\":false}\n";
}
}

int main(int argc,char** argv) {
    std::cout<<std::setprecision(10);
    bool tests=true,bench=true;
    for(int i=1;i<argc;++i) {
        const std::string arg(argv[i]);
        if(arg=="--no-bench") bench=false;
        else if(arg=="--bench-only") tests=false;
        else {std::cerr<<"unknown argument: "<<arg<<'\n';return 2;}
    }
    try {
        if(tests) {
            heat_and_mask_accounting();thermal_rejected_shortcuts();corrosion_release_deposit();
            attachments_tear_and_identity();roots_crush_and_regrowth();gel_proxy_controls();
            native_fire_evidence();determinism();
        }
        if(bench) benchmarks();
        std::cout<<"{\"kind\":\"summary\",\"lane\":\"reactive\",\"passed\":true,\"cases\":"<<cases
            <<",\"assertions\":"<<assertions<<",\"production_changes\":false,\"real_rapier_executed\":false}\n";
        return 0;
    } catch(const std::exception& e) {
        std::cerr<<"reactive failure: "<<e.what()<<'\n';
        std::cout<<"{\"kind\":\"summary\",\"lane\":\"reactive\",\"passed\":false,\"cases\":"<<cases
            <<",\"assertions\":"<<assertions<<"}\n";
        return 1;
    }
}
