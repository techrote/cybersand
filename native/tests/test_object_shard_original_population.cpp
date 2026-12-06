// Real native World and Registry preparation; no synthetic physical ack.
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
using namespace cybersand;
using namespace cybersand::object_shard;
struct Point {int x,y;};
struct Terrain {int m,x,y,w,h;};
void must(bool b,const char* why){if(!b)throw std::runtime_error(why);}
Config cfg(){Config c;c.scenario=0;c.world_bounds={0,0,192,128};c.limits.max_shards=16;c.limits.max_area=16384;c.limits.max_total_area=24576;c.limits.max_shapes=512;return c;}
void reserve(World& w){w.reserve_region({0,0,192,128});w.reserve_temperature_region({0,0,192,128});w.set_simulation_region(RectI64{0,0,192,128});w.configure_transient_obstacles({0,0,192,128},true);}
WorldConfig wc(unsigned workers){WorldConfig c;c.worker_threads=workers;c.maximum_chunk_count=128;c.active_chunk_capacity=128;c.active_core_capacity=1024;return c;}
void adverse(){
    World w(wc(1));reserve(w);
    bool rejected=false;try{Coordinator ordinary(w,cfg());}catch(const std::invalid_argument&){rejected=true;}must(rejected,"Ordinary tick-zero attachment admitted");
    auto conf=cfg();OriginalInitialFixture f;f.origin_x=64;f.origin_y=32;f.material=Material::Wood;f.indices={32*192+64,32*192+64};conf.original_initial=f;
    rejected=false;try{Coordinator dup(w,conf);}catch(const std::invalid_argument&){rejected=true;}must(rejected,"Duplicate original input admitted");
    conf.original_initial->indices={32*192+64};
    rejected=false;try{Coordinator standalone(conf);}catch(const std::invalid_argument&){rejected=true;}must(rejected,"Standalone scientific attachment admitted");
    Coordinator c(w,conf);
    must(c.edit(64,32,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted,"Adverse source edit");
    bool admitted=false;
    for(int i=0;i<64;++i){auto r=c.prepare_next();if(r.outcome==Outcome::Accepted){admitted=true;break;}}
    must(!admitted && w.stored_material(64,32)==Material::RedBrick && w.completed_tick_index()==0,"Wrong original material acquired");
    std::cout<<"ORIGINAL_NEGATIVE_CONTROL {\"ordinary_zero_tick\":true,\"duplicate_cell\":true,\"standalone\":true,\"wrong_material\":true}\n";
}
int main(){
  try{
    adverse();std::cout<<std::setprecision(17);
    std::string id,digest;unsigned count=0;int material,workers,n,ox,oy,segments,intervals,regions,blocked;double angle,vx,vy,omega;
    while(std::cin>>id>>digest>>material>>workers>>n>>ox>>oy>>angle>>vx>>vy>>omega>>segments>>intervals>>regions>>blocked){
        must(n>=1&&n<=64&&regions>=1&&regions<=6,"Input bounds");
        std::vector<Terrain> terrain(static_cast<std::size_t>(regions));for(auto& t:terrain)must(bool(std::cin>>t.m>>t.x>>t.y>>t.w>>t.h),"Terrain row truncated");
        std::vector<Point> points(static_cast<std::size_t>(n));for(auto& q:points)must(bool(std::cin>>q.x>>q.y),"Cell row truncated");
        World w(wc(static_cast<unsigned>(workers)));reserve(w);
        for(auto t:terrain)for(int y=t.y;y<t.y+t.h;++y)for(int x=t.x;x<t.x+t.w;++x)w.set(x,y,static_cast<Material>(t.m));
        auto conf=cfg();OriginalInitialFixture f;f.origin_x=ox;f.origin_y=oy;f.material=static_cast<Material>(material);f.angle=angle;f.vx=vx;f.vy=vy;f.omega=omega;
        for(auto q:points)f.indices.push_back(static_cast<std::uint32_t>((oy+q.y)*192+ox+q.x));
        conf.original_initial=f;
        Coordinator c(w,conf);
        for(auto q:points)must(c.edit(ox+q.x,oy+q.y,{f.material,0,0,200}).outcome==Outcome::Accepted,"Actual World cell authoring refused");
        Result r;for(int attempt=0;attempt<256;++attempt){r=c.prepare_next();if(r.outcome==Outcome::Accepted)break;}
        if(r.outcome!=Outcome::Accepted){std::cerr<<"case "<<id<<" outcome "<<static_cast<int>(r.outcome)<<'\n';must(false,"Original precommit capture refused");}
        const auto* s=c.registry().find(r.shard);must(s&&s->phase()==Phase::Prepared&&!s->owns_inventory(),"Not a nonauthoritative prepared Registry carrier");
        const auto b=s->bounds();const auto& m=s->geometry().mass;
        const auto proof=c.m4_owner_readback();must(proof.tick==0&&proof.copied_count==1&&proof.active_count==0&&proof.promotion_pending,"Unexpected precommit frontier");
        const auto pose=proof.bodies[0].pose;
        std::cout<<"ORIGINAL_PREPARED {\"case_id\":\""<<id<<"\",\"fixture_sha256\":\""<<digest<<"\",\"tick\":"<<w.completed_tick_index()<<",\"captured_tick\":"<<s->captured_tick()<<",\"owns_inventory\":false,\"body_count\":"<<proof.active_count
            <<",\"handle\":["<<r.shard.session<<","<<r.shard.id<<","<<r.shard.generation<<"],\"bounds\":["<<b.x<<","<<b.y<<","<<b.width<<","<<b.height<<"],\"mass\":["<<m.mass<<","<<m.com_x<<","<<m.com_y<<","<<m.inertia<<"],\"pose\":["<<pose.x<<","<<pose.y<<","<<pose.rotation<<","<<pose.vx<<","<<pose.vy<<","<<pose.angular_velocity<<"],\"atoms\":[";
        bool first=true;
        for(std::size_t i=0;i<s->area();++i)if(s->occupied(i)){
            const auto p=s->payload(i);const auto k=s->schedule(i);
            if(!first)std::cout<<',';first=false;
            std::cout<<"["<<i<<","<<static_cast<unsigned>(p.material)<<","<<p.state_a<<","<<static_cast<unsigned>(p.state_b)<<","<<p.temperature<<","<<static_cast<unsigned>(s->role(i))<<","<<k.incarnation<<","<<k.birth_tick<<","<<k.next_due_tick<<"]";
        }
        std::cout<<"],\"rectangles\":[";first=true;for(const auto& rect:s->geometry().shapes){if(!first)std::cout<<',';first=false;std::cout<<"["<<rect.x<<","<<rect.y<<","<<rect.width<<","<<rect.height<<"]";}
        std::cout<<"],\"stored_source_before_cancel\":[";
        first=true;for(auto q:points){const auto p=c.inspect_world(ox+q.x,oy+q.y);if(!first)std::cout<<',';first=false;std::cout<<"["<<q.x<<","<<q.y<<","<<static_cast<unsigned>(p.material)<<","<<p.state_a<<","<<static_cast<unsigned>(p.state_b)<<","<<p.temperature<<"]";}
        const auto cancel=c.cancel(r.transaction);must(cancel.outcome==Outcome::Cancelled,"Precommit cancellation failed");
        bool unchanged=true;for(auto q:points)unchanged=unchanged && c.inspect_world(ox+q.x,oy+q.y)==Payload{f.material,0,0,200};
        must(unchanged&&w.completed_tick_index()==0&&c.registry().inventory_counts().total()==0,"Cancel mutated source or consumed time");
        std::cout<<"],\"cancelled\":true,\"source_unchanged\":true,\"world_tick_after_cancel\":"<<w.completed_tick_index()<<"}\n";
        ++count;
    }
    must(std::cin.eof()&&count==405,"Incomplete original population");
    std::cout<<"ORIGINAL_PRECOMMIT_RESULT {\"cases\":"<<count<<",\"matched_executions\":0,\"physical_acknowledgements\":0}\n";return 0;
  }catch(const std::exception& e){std::cerr<<"FAIL "<<e.what()<<'\n';return 1;}
}
