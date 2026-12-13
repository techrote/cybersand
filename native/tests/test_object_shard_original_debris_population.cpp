// Exact original authored World, actual R5 debris lane. No solver time,
// rigid-body schedule equivalence, or invented blocked-destination input.
#include "cybersand/object_shard_coordinator.hpp"
#include "../../tools/objectshard_m5/native_debris/world_lane.hpp"
#include <iostream>
#include <iomanip>
#include <stdexcept>
#include <string>
#include <vector>
using namespace cybersand;
namespace os=cybersand::object_shard;
namespace d=m5_debris;
namespace lane=d::world_v2;
struct Point{int x,y;};
struct Terrain{int m,x,y,w,h;};
void require(bool b,const char* msg){if(!b)throw std::runtime_error(msg);}
void claims(World& w,const lane::Lane& motion,unsigned material,bool rational){
    const auto obs=motion.completed(rational);const auto& s=obs.stats;
    std::cout<<"{\"tick\":"<<obs.completed_tick<<",\"active\":"<<obs.motion.size()
        <<",\"admitted\":"<<s.admitted<<",\"deposited\":"<<s.deposited<<",\"revoked\":"<<s.revoked
        <<",\"gravity_q\":"<<s.gravity_y<<",\"launch_q\":["<<s.launch_x<<','<<s.launch_y<<']';
    if(rational)std::cout<<",\"contacts\":"<<s.contacts<<",\"momentum\":["<<s.gravity_y<<','<<s.clamp_y<<','<<s.contact_x<<','<<s.contact_y<<','<<s.revoked_x<<','<<s.revoked_y<<']';
    if(rational)std::cout<<",\"peer_policy\":\""<<motion.contact_law()<<"\",\"peer_work\":["
        <<s.peer_projection_passes<<','<<s.peer_pair_queries<<','<<s.peer_projection_cells<<','<<s.peer_sweep_impulses<<','
        <<s.peer_position_corrections<<','<<s.peer_maximum_position_correction_q<<','<<s.peer_path_misses<<','<<s.peer_contact_holds<<']';
    std::cout<<",\"claims\":[";
    bool first=true;
    for(const auto& p:obs.motion){
        const auto c=lane::floor_cell(p.q);const auto actual=w.stored_payload(c.x,c.y);
        if(!first)std::cout<<',';first=false;
        std::cout<<"["<<p.id<<','<<c.x<<','<<c.y<<','<<p.v.x<<','<<p.v.y<<','<<unsigned(actual.material)<<','<<actual.state_a<<','<<unsigned(actual.state_b)<<','<<actual.temperature<<','<<w.transient_obstacle_at(c.x,c.y);
        if(rational)std::cout<<','<<p.q.x<<','<<p.q.y<<','<<int(p.residual.velocity)<<','<<p.residual.position;
        std::cout<<']';
    }
    const auto counts=w.quantity_ledger().material_cells;
    std::cout<<"],\"counts\":["<<counts[1]<<','<<counts[2]<<','<<counts[material]<<"]}";
}
int main(int argc,char** argv){
 try {
    require(argc==1||(argc==2&&std::string(argv[1])=="--rational-gravity"),"Unknown motion law argument");
    const bool rational=argc==2;
    if(rational){
        for(int v0=-d::speed_cap;v0<=d::speed_cap;++v0){
            d::RationalMotionResidual residual{};int v=v0,old=v0*15;
            std::int64_t pos=0,exact=0;
            for(int t=1;t<=1200;++t){
                const int next=std::min(old+64,d::speed_cap*15),remaining=d::speed_cap*15-old;
                exact+=old+64<=d::speed_cap*15?(old+next)*64LL:d::speed_cap*1920LL-remaining*remaining;
                const auto step=d::rational_vertical_step(v,d::speed_cap,residual);v=step.velocity;pos+=step.displacement;
                require(v*15+residual.velocity==next&&pos*1920+residual.position==exact,"Exact rational integration");
                require(std::abs(int(residual.velocity))<=7&&std::abs(int(residual.position))<=960,"Rational remainder bound");
                if(v0*15+64*t<=d::speed_cap*15)require(exact==1920LL*v0*t+4096LL*t*t,"Independent analytic ballistic integral");
                old=next;
            }
        }
        std::cout<<"RATIONAL_MOTION_ARITHMETIC_PASS 4916400\n";
    }
    std::cout<<std::setprecision(17);
    std::string id,digest;int m,workers,n,ox,oy,segments,intervals,regions,blocked;double angle,vx,vy,omega;int count=0;
    while(std::cin>>id>>digest>>m>>workers>>n>>ox>>oy>>angle>>vx>>vy>>omega>>segments>>intervals>>regions>>blocked){
        require(n>0&&n<=64&&regions>0&&regions<=6,"Original input bound");
        std::vector<Terrain> terrain(static_cast<std::size_t>(regions));for(auto& t:terrain)require(bool(std::cin>>t.m>>t.x>>t.y>>t.w>>t.h),"Terrain input truncated");
        std::vector<Point> points(static_cast<std::size_t>(n));for(auto& p:points)require(bool(std::cin>>p.x>>p.y),"Cell input truncated");
        WorldConfig wc;wc.worker_threads=static_cast<unsigned>(workers);wc.maximum_chunk_count=128;wc.active_chunk_capacity=128;wc.active_core_capacity=1024;
        World w(wc);w.reserve_region({0,0,192,128});w.reserve_temperature_region({0,0,192,128});
        w.set_simulation_region(RectI64{0,0,192,128});w.configure_transient_obstacles({0,0,192,128},true);
        for(auto t:terrain)for(int y=t.y;y<t.y+t.h;++y)for(int x=t.x;x<t.x+t.w;++x)w.set(x,y,static_cast<Material>(t.m));
        os::Config cfg;cfg.scenario=0;cfg.world_bounds={0,0,192,128};cfg.limits.max_shards=16;cfg.limits.max_area=16384;cfg.limits.max_total_area=24576;cfg.limits.max_shapes=512;
        os::OriginalInitialFixture f;f.origin_x=ox;f.origin_y=oy;f.material=static_cast<Material>(m);f.angle=angle;f.vx=vx;f.vy=vy;f.omega=omega;
        for(auto p:points)f.indices.push_back(static_cast<std::uint32_t>((oy+p.y)*192+ox+p.x));
        cfg.original_initial=f;os::Coordinator c(w,cfg);
        for(auto p:points)require(c.edit(ox+p.x,oy+p.y,{f.material,0,0,200}).outcome==os::Outcome::Accepted,"Native original authoring refused");
        const auto initial=c.m4_owner_readback();require(initial.tick==0&&initial.active_count==0&&!initial.promotion_pending,"Wrong initial native frontier");
        std::cout<<"ORIGINAL_DEBRIS_NATIVE {\"case_id\":\""<<id<<"\",\"fixture_sha256\":\""<<digest<<"\",\"initial_tick\":"<<w.completed_tick_index()<<",\"authored_cells\":[";
        bool first=true;
        for(auto p:points){const auto a=w.stored_payload(ox+p.x,oy+p.y);if(!first)std::cout<<',';first=false;
            std::cout<<"["<<ox+p.x<<','<<oy+p.y<<','<<unsigned(a.material)<<','<<a.state_a<<','<<unsigned(a.state_b)<<','<<a.temperature<<','<<w.transient_obstacle_at(ox+p.x,oy+p.y)<<"]";}
        // The entire actual initial material plane is hashed independently in
        // the reducer from the coordinate list, not a source-specified label.
        std::cout<<"],\"world_nonempty\":[";
        first=true;for(int y=0;y<128;++y)for(int x=0;x<192;++x){const auto mat=w.stored_material(x,y);if(mat==Material::Empty)continue;
            if(!first)std::cout<<',';first=false;std::cout<<'['<<x<<','<<y<<','<<unsigned(mat)<<']';}
        std::cout<<"],\"q_scale\":"<<d::Q<<",\"gravity_q\":"<<(rational?64.0/15.0:double(d::gravity));
        if(rational)std::cout<<",\"gravity_ratio\":[64,15],\"motion_law\":\"original_60_ballistic\"";
        if(angle!=0||omega!=0){
            std::cout<<",\"admission\":\"REFUSED_ANGULAR_RIGID_STATE\",\"rows\":[],\"final_tick\":"<<w.completed_tick_index()<<"}\n";++count;continue;
        }
        d::Velocity v{};require(d::inherited_velocity(0,0,0,0,vx,vy,0,v),"Original velocity domain");
        lane::Lane motion(w,initial.session,192,128,4096,lane::Contact::finite,
            lane::PeerSupport::provisional,lane::RestSupport::completed_hard_below,
            rational?lane::GravityLaw::original_60_ballistic:lane::GravityLaw::historical_q9);
        std::vector<lane::Adoption> requests;requests.reserve(points.size());
        for(auto p:points){int x=ox+p.x,y=oy+p.y;const auto a=w.stored_payload(x,y);
            requests.push_back({{x,y},{a.state_a,a.temperature,static_cast<std::uint8_t>(a.material),a.state_b},v,w.stored_mutation_witness(x,y)});}
        const auto admitted=motion.adopt_material_batch(w.material_audition_world_id(),0,requests);
        require(admitted==d::Admission::accepted,"Actual native debris adoption refused");
        std::cout<<",\"admission\":\"ADMITTED_DISTINCT_LAW\",\"initial\":";claims(w,motion,static_cast<unsigned>(m),rational);std::cout<<",\"rows\":[";
        first=true;bool complete=true;
        if(!blocked)for(int i=0;i<intervals;++i){
            // Native composition only. No solver invocation or manufactured
            // physical acknowledgement. Exactly one real World tick.
            for(int k=0;k<segments;++k)require(c.accept_motion({}).outcome==os::Outcome::Accepted,"Empty native composition refused");
            require(c.begin_owner_world_tick().outcome==os::Outcome::Accepted,"Native tick begin");
            const auto began=motion.begin_interval(static_cast<unsigned>(segments));
            if(!began)std::cerr<<"NATIVE_HOLD case="<<id<<" interval="<<i<<" sweep_holds="<<motion.stats().peer_sweep_holds
                <<" peer_holds="<<motion.stats().peer_contact_holds<<" owner_holds="<<motion.stats().owner_contact_holds<<'\n';
            require(began,"Debris tick begin");
            (void)w.tick();
            require(c.after_owner_world_tick().outcome==os::Outcome::Accepted,"Native tick after");
            require(motion.finish_interval(),"Debris tick finish");
            if(!first)std::cout<<',';first=false;claims(w,motion,static_cast<unsigned>(m),rational);
        }
        std::cout<<"],\"final_tick\":"<<w.completed_tick_index()<<",\"execution\":\""<<(blocked?"PREPARATION_ONLY_OBSTRUCTION_UNSPECIFIED":"COMPLETED_DISTINCT_NATIVE_LAW")<<"\"}\n";++count;
    }
    require(std::cin.eof()&&count==405,"Original population incomplete");std::cout<<"ORIGINAL_DEBRIS_NATIVE_RESULT {\"cases\":"<<count<<",\"matched_executions\":0}\n";return 0;
 } catch(const std::exception& e){std::cerr<<"FAIL "<<e.what()<<'\n';return 1;}
}
