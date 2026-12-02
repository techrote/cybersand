// Pinned-runtime observational probe. No changes to native laws.
#include "cybersand/world.hpp"
#include "cybersand/demo_snapshot.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
using namespace cybersand;
namespace os = cybersand::object_shard;
static unsigned checks=0, failures=0;
void expect(bool v,const char* label){++checks;if(!v){++failures;std::cerr<<"FAIL "<<label<<"\n";}}
void tuple(const World& w,int x,int y){
    std::cout<<"["<<unsigned(w.stored_material(x,y))<<","<<w.stored_state_a(x,y)<<","<<unsigned(w.stored_state_b(x,y))<<","<<w.stored_temperature(x,y)<<"]";
}
void row(const char* scene,const char* backend,int sample,const World& w,int x,int y,int xx,int yy){
    std::cout<<"{\"scene\":\""<<scene<<"\",\"backend\":\""<<backend<<"\",\"sample\":"<<sample
        <<",\"tick\":"<<w.completed_tick_index()<<",\"a\":";
    tuple(w,x,y);std::cout<<",\"b\":";tuple(w,xx,yy);std::cout<<"}\n";
}
WorldConfig config(int mode){
    WorldConfig c;c.chunk_size=32;c.activity_block_size=16;c.scheduling_core_size=32;
    c.backend=mode==0?SimulationBackend::SerialInPlace:SimulationBackend::PhasedInPlace;
    c.worker_threads=mode==0?1:4;c.parallel_job_threshold=1;
    c.maximum_chunk_count=128;c.wave_flow.enabled=mode==2;c.wave_flow.substeps=2;
    if(mode==3){
        auto words=LiquidSolverPolicy::default_request();
        auto n=static_cast<std::size_t>(words[LiquidSolverPolicy::kHeaderWords]);
        for(std::size_t i=0;i<n;++i){
            auto at=LiquidSolverPolicy::kHeaderWords+1U+3U*i;
            if(words[at]==static_cast<std::int32_t>(Material::Water)){
                words[at+1]=static_cast<std::int32_t>(LiquidSolverFamily::PressureFlowV1);words[at+2]=0;
            }
        }
        auto decoded=LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
        if(!decoded.accepted())throw std::runtime_error("pressure policy refused");
        c.liquid_solver_policy=*decoded.policy;
    }
    return c;
}
const char* mode_name(int m){return std::array{"serial","phased4","phased4-wave","phased4-pressure"}[m];}
void setup(World& w){
    w.reserve_region({-32,-32,128,128});
    w.reserve_temperature_region({-32,-32,128,128});
    w.set_simulation_region(RectI64{0,0,64,64});
}
void enclosure(World& w,int x,int y){
    for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=2;++dx)
        if(dy!=0||dx==-1||dx==2)w.set(x+dx,y+dy,Material::Wall);
}
void matrix(int mode){
    constexpr std::array mats{Material::Wood,Material::Wall,Material::Stone,Material::Metal,
        Material::Ice,Material::Water,Material::Steam,Material::Lava,Material::Fire,
        Material::Smoke,Material::Sand,Material::Oil,Material::MoltenGlass,Material::Insulation};
    // All specimens share one World but are isolated by thick separation and
    // closed walls. Rows record actual tuples; reaction results are observations.
    World w(config(mode));setup(w);
    constexpr std::array<int,3> temps{-400,200,900};
    for(std::size_t i=0;i<mats.size();++i)for(int j=0;j<6;++j){
        int index=int(i)*6+j,x=3+(index%12)*5,y=3+(index/12)*5;
        enclosure(w,x,y);
        w.set(x,y,mats[i]);w.set(x+1,y,j<3?mats[i]:Material::Wall);
        w.set_temperature(x,y,static_cast<std::int16_t>(temps[j%3]));
        w.set_temperature(x+1,y,200);
        expect(w.stored_temperature(x,y)==temps[j%3],"matrix initial temperature admitted");
        expect(w.stored_material(x,y)==mats[i],"matrix initial material admitted");
    }
    for(int t=0;t<=32;++t){
        if(t>0)(void)w.tick();
        if(t==0||t==1||t==4||t==16||t==32)
            for(std::size_t i=0;i<mats.size();++i)for(int j=0;j<6;++j){
                int index=int(i)*6+j,x=3+(index%12)*5,y=3+(index/12)*5;
                row("material-matrix",mode_name(mode),index,w,x,y,x+1,y);
            }
    }
    expect(w.completed_tick_index()==32&&!w.has_failed(),"matrix completed");
}
void transitions(int mode){
    World w(config(mode));setup(w);
    w.set(8,8,Material::Wood);w.set_temperature(8,8,900);
    row("direct-before",mode_name(mode),0,w,8,8,9,8);
    w.set(8,8,Material::Metal);
    row("direct-replace",mode_name(mode),0,w,8,8,9,8);
    expect(w.stored_temperature(8,8)==900,"direct material replacement retains coordinate temperature");
    (void)w.set_cell_state(8,8,Material::Empty,0,0);
    row("direct-empty",mode_name(mode),0,w,8,8,9,8);
    expect(w.stored_temperature(8,8)==900,"set_cell_state Empty retains coordinate temperature");
    w.configure_transient_obstacles({0,0,64,64},true);
    expect(w.set_transient_obstacle(8,8,1),"mask installed");
    expect(w.temperature(8,8)==200&&w.stored_temperature(8,8)==900,"masked ambient is not stored authority");
    w.clear_transient_obstacles();
    w.set(20,31,Material::Sand);w.set_temperature(20,31,-470);
    for(int t=0;t<=6;++t){if(t)(void)w.tick();row("sand-cross-chunk",mode_name(mode),t,w,20,31,20,31+t);}
    unsigned found=0;for(int y=25;y<45;++y)for(int x=16;x<25;++x)
        if(w.stored_material(x,y)==Material::Sand){++found;expect(w.stored_temperature(x,y)==-470,"whole Sand movement carries temperature");}
    expect(found==1&&w.stored_material(20,31)==Material::Empty,"Sand actually moved");
    expect(w.stored_temperature(20,31)==200,"whole-move vacated cell ambient");
    w.set(40,20,Material::Water);w.set_temperature(40,20,900);
    w.set(39,20,Material::Wall);w.set(41,20,Material::Wall);
    w.set(39,21,Material::Wall);w.set(41,21,Material::Wall);
    w.set(39,22,Material::Wall);w.set(40,22,Material::Wall);w.set(41,22,Material::Wall);
    for(int t=0;t<=16;++t){if(t)(void)w.tick();row("water-transport",mode_name(mode),t,w,40,20,40,21);}
    w.clear();expect(w.stored_temperature(8,8)==200&&w.stored_material(8,8)==Material::Empty,"reset retires storage");
}
void numerical_rocket(int mode){
    for(int temp:{600,601}){
        World w(config(mode));setup(w);
        for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)
            if(dx||dy)w.set(20+dx,20+dy,Material::Wall);
        (void)w.set_cell_state(20,20,Material::Rocket,0,static_cast<std::uint8_t>(Material::Sand));
        w.set_temperature(20,20,static_cast<std::int16_t>(temp));
        row("rocket-threshold-before",mode_name(mode),temp,w,20,20,21,20);
        (void)w.tick();row("rocket-threshold-after",mode_name(mode),temp,w,20,20,21,20);
        expect((w.stored_state_a(20,20)!=0)==(temp>600),"strict numerical Rocket threshold");
    }
}
void finite_snapshot(){
    WorldConfig c;World w(c);
    w.set(5,6,Material::Wood);w.set_temperature(5,6,-32768);
    w.set_temperature(7,8,32767);
    std::vector<std::uint8_t> payload(demo::kPayloadBytes);
    demo::copy_level(w,payload);
    auto restored=demo::reconstruct(c,payload);
    row("CYSD1-before","default",0,w,5,6,7,8);
    row("CYSD1-restored","default",0,*restored,5,6,7,8);
    expect(restored->stored_temperature(5,6)==-32768&&restored->stored_temperature(7,8)==32767,
           "CYSD1 retains signed extrema including nonambient Empty");
    auto h=restored->content_hash();restored->set_temperature(7,8,32766);
    expect(h!=restored->content_hash(),"content hash observes temperature");
    const auto beforeHash=restored->physical_state_hash();
    const auto physical=restored->save_physical_state();
    auto resumed=World::restore_physical_state(c,physical);
    row("CYPS-restored","default",0,*resumed,5,6,7,8);
    expect(resumed->physical_state_hash()==beforeHash,"physical checkpoint exact hash");
    expect(resumed->stored_temperature(5,6)==-32768&&resumed->stored_temperature(7,8)==32766,"physical checkpoint thermal extrema");

}
void shard_probe(){
    os::Config c;c.scenario=0;c.world_bounds={0,0,128,96};
    os::Coordinator co(c);
    for(int dy=0;dy<3;++dy)for(int dx=0;dx<3;++dx)
        expect(co.edit(30+dx,30+dy,{Material::Wood,200,0,static_cast<std::int16_t>(300+100*dx+10*dy)}).outcome==os::Outcome::Accepted,"authored shard specimen");
    for(int dx=0;dx<3;++dx)expect(co.edit(30+dx,33,{Material::Wall,0,0,200}).outcome==os::Outcome::Accepted,"support");
    for(int dx=0;dx<3;++dx)expect(co.edit(30+dx,33,{Material::Empty,0,0,200}).outcome==os::Outcome::Accepted,"remove support");
    os::Result prepared;
    for(unsigned i=0;i<1024;++i){prepared=co.prepare_next();if(prepared.outcome==os::Outcome::Accepted)break;
        if(prepared.outcome!=os::Outcome::Busy&&prepared.outcome!=os::Outcome::Anchored)break;}
    expect(prepared.outcome==os::Outcome::Accepted,"promotion preparation");
    if(prepared.outcome!=os::Outcome::Accepted)return;
    for(auto kind:{os::AckKind::PhysicsReserved,os::AckKind::TerrainInstalled,os::AckKind::BodyActivated}){
        const auto s=co.snapshot();const auto p=s.promotion;
        const auto* shard=co.registry().find(p.shard);if(!shard)throw std::runtime_error("missing shard");
        const auto& g=shard->geometry();
        os::Acknowledgement a{p.shard,p.transaction,p.shard.generation,p.payload_digest,g.revision,g.mask_digest,g.shape_digest,kind,
            kind==os::AckKind::TerrainInstalled?p.terrain:std::span<const os::TerrainReceipt>{}};
        const auto r=co.acknowledge(a);expect(r.outcome==os::Outcome::Accepted,"promotion acknowledgement");
        if(r.outcome!=os::Outcome::Accepted)return;
    }
    auto* s=co.registry().find(prepared.shard);if(!s)throw std::runtime_error("missing active shard");
    std::vector<std::pair<std::size_t,os::Payload>> initial;
    for(std::size_t i=0;i<s->area();++i)if(s->occupied(i))initial.push_back({i,s->payload(i)});
    expect(initial.size()==9,"owned structural cells");
    // Existing promotion transfers material authority but generic write_cell
    // leaves coordinate temperature untouched. Record both domains; do not
    // mistake this legacy numerical residue for a second energy owner.
    for(int dy=0;dy<3;++dy)for(int dx=0;dx<3;++dx){
        const int x=30+dx,y=30+dy;
        row("promotion-world-residue","coordinator",0,co.world(),x,y,x,y);
        expect(co.world().stored_material(x,y)==Material::Empty,"promoted source inventory retired");
        expect(co.world().stored_temperature(x,y)==300+100*dx+10*dy,"legacy coordinate temperature residue after promotion");
    }
    for(int t=0;t<=16;++t){
        if(t){
            std::vector<os::PoseSample> poses;
            for(const auto& b:co.snapshot().bodies)if(b.has_body){poses.push_back(b.pose);++poses.back().pose_serial;
                poses.back().sleeping=t<=8;if(t>8)poses.back().x+=.15;}
            const auto r=co.step(poses);expect(r.outcome==os::Outcome::Accepted,"native coordinator step");
            if(r.outcome!=os::Outcome::Accepted)return;
        }
        s=co.registry().find(prepared.shard);if(!s)throw std::runtime_error("lost active shard");
        for(const auto& [i,p]:initial){const auto v=s->payload(i);
            std::cout<<"{\"scene\":\"shard-owner\",\"sample\":"<<t<<",\"local\":"<<i<<",\"tuple\":["<<unsigned(v.material)<<","<<v.state_a<<","<<unsigned(v.state_b)<<","<<v.temperature<<"]}\n";
            expect(v==p,"unreacted shard payload exact across sleeping and sampled motion");}
    }
}
int main(){
    try{
        for(int mode=0;mode<4;++mode){matrix(mode);transitions(mode);numerical_rocket(mode);}
        finite_snapshot();shard_probe();
    }catch(const std::exception& e){++failures;std::cerr<<"EXCEPTION "<<e.what()<<"\n";}
    std::cout<<"{\"checks\":"<<checks<<",\"failures\":"<<failures<<"}\n";
    return failures?1:0;
}
