#include "world_lane.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <iostream>
#include <fstream>
#include <string>
#include <stdexcept>
#include <vector>
using namespace m5_debris;using namespace m5_debris::world_v2;
using cybersand::World;using cybersand::Material;
namespace os=cybersand::object_shard;
namespace {
std::uint64_t checks{},cases{};
void check(bool value,const char* reason){++checks;if(!value)throw std::runtime_error(reason);}
#include "sweep_prefix_science.inc"
void setup(World& world){world.reserve_region({0,0,192,192});world.reserve_temperature_region({0,0,192,192});world.set_simulation_region(cybersand::RectI64{0,0,192,192});world.configure_transient_obstacles({0,0,192,192},true);(void)world.tick();}
os::Config config(){os::Config result;result.scenario=0;result.world_bounds={0,0,192,192};result.limits.max_area=4096;result.limits.max_total_area=4096;return result;}
void interval(World& world,Lane& lane,unsigned segments){const auto tick=world.completed_tick_index();check(lane.begin_interval(segments),"peer motion interval begins");check(world.completed_tick_index()==tick,"motion consumes no independent native time");(void)world.tick();check(lane.finish_interval(),"peer motion interval finishes");}
void custody(World& world,const Observation& observation,std::size_t count){
    check(observation.motion.size()==count&&observation.stats.revoked==0&&observation.stats.deposited==0,"all original claims retained");
    std::vector<std::uint64_t> positions;
    for(const auto& piece:observation.motion){const auto at=floor_cell(piece.q);check(world.stored_material(at.x,at.y)==Material::RedBrick&&world.transient_obstacle_at(at.x,at.y)==0&&world.stored_mutation_witness(at.x,at.y).available(),"actual material and unprotected witnessed custody");positions.push_back(std::uint64_t(at.y)*192+std::uint64_t(at.x));}
    std::sort(positions.begin(),positions.end());check(std::adjacent_find(positions.begin(),positions.end())==positions.end(),"unique carrier ownership");
    check(world.quantity_ledger().material_cells[static_cast<unsigned>(Material::RedBrick)]==count,"complete material census");
}
void uniform_cluster(int vx,int vy,unsigned segments,unsigned workers,bool reverse){
    cybersand::WorldConfig configuration;configuration.worker_threads=workers;World world(configuration);setup(world);
    std::vector<Pos> initial;for(int y=0;y<3;++y)for(int x=0;x<3;++x){initial.push_back({80+x,80+y});world.set(80+x,80+y,Material::RedBrick);}
    if(reverse)std::reverse(initial.begin(),initial.end());
    os::Coordinator coordinator(world,config());
    Lane lane(world,1,192,192,9,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    for(const auto at:initial)check(lane.admit(at,{vx,vy})==Admission::accepted,"uniform cluster admitted");
    for(std::int64_t tick=1;tick<=20;++tick){interval(world,lane,segments);const auto view=lane.completed(true);custody(world,view,9);check(view.stats.contacts==0,"equal-velocity peers have no closing contact");
        for(std::size_t i=0;i<initial.size();++i){const auto& p=view.motion[i];check(p.id==i+1&&p.v.x==vx&&p.q.x==centre(initial[i]).x+vx*tick,"uniform x translation and identity");check(15*p.v.y+p.residual.velocity==15*vy+64*tick,"uniform exact accelerated velocity");check(std::int64_t(p.q.y)*1920+p.residual.position==std::int64_t(centre(initial[i]).y)*1920+std::int64_t(vy)*tick*1920+4096*tick*tick,"uniform exact analytical trajectory");}
    }++cases;
}
void pair(Pos first,Velocity a,Pos second,Velocity b,unsigned segments,unsigned workers){
    cybersand::WorldConfig configuration;configuration.worker_threads=workers;World world(configuration);setup(world);world.set(first.x,first.y,Material::RedBrick);world.set(second.x,second.y,Material::RedBrick);os::Coordinator coordinator(world,config());
    Lane lane(world,2,192,192,2,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit(first,a)==Admission::accepted&&lane.admit(second,b)==Admission::accepted,"pair admitted");interval(world,lane,segments);const auto view=lane.completed(true);custody(world,view,2);
    std::int64_t px=0,py=0;for(const auto& piece:view.motion){px+=piece.v.x;py+=15*piece.v.y+piece.residual.velocity;}
    check(px==a.x+b.x&&py==15*(a.y+b.y)+128,"pair exactly conserves both momentum components after exact external gravity");
    check(view.stats.peer_impulse_events>0,"actual reciprocal peer impulse");
    const auto old_energy=std::int64_t(a.x)*a.x*225+std::int64_t(b.x)*b.x*225+
        std::int64_t(15*a.y+64)*(15*a.y+64)+std::int64_t(15*b.y+64)*(15*b.y+64);
    std::int64_t energy=0;for(const auto& p:view.motion)energy+=std::int64_t(p.v.x)*p.v.x*225+std::int64_t(15*p.v.y+p.residual.velocity)*(15*p.v.y+p.residual.velocity);
    check(energy<=old_energy,"pair contact never adds kinetic energy");++cases;
}
void integer_projection(){
    for(unsigned count=1;count<=6;++count){unsigned combinations=1;for(unsigned i=0;i<count;++i)combinations*=5;
        for(unsigned code=0;code<combinations;++code){auto digits=code;std::array<std::int64_t,6> input{},output{};std::array<PeerVelocityBlock,6> scratch{};for(unsigned i=0;i<count;++i){input[i]=int(digits%5)-2;digits/=5;}
            check(project_peer_velocities(std::span(input.data(),count),std::span(output.data(),count),std::span(scratch.data(),count)),"bounded integer projection");
            std::int64_t momentum=0,before=0,after=0;for(unsigned i=count;i>0;--i){momentum+=output[i-1]-input[i-1];check(momentum>=0,"independent no-tension suffix control");before+=input[i-1]*input[i-1];after+=output[i-1]*output[i-1];if(i<count)check(output[i-1]<=output[i],"independent outgoing separation");}
            check(momentum==0&&after<=before,"independent exact momentum and energy control");
        }
    }
}
void crossing_custody(){
    World world;setup(world);world.set(79,80,Material::RedBrick);world.set(80,79,Material::RedBrick);os::Coordinator coordinator(world,config());
    Lane lane(world,3,192,192,2,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,GravityLaw::original_60_ballistic);
    check(lane.admit({79,80},{512,0})==Admission::accepted&&lane.admit({80,79},{0,512})==Admission::accepted,"crossing controls admitted");
    interval(world,lane,4);const auto view=lane.completed(true);custody(world,view,2);
    check(view.stats.peer_sweep_impulses>0&&view.stats.peer_contact_holds==0,"actual noncollinear swept contact resolved");
    check(view.motion[0].v.x+view.motion[1].v.x==512,"crossing exact x momentum");
    check(15*(view.motion[0].v.y+view.motion[1].v.y)+view.motion[0].residual.velocity+view.motion[1].residual.velocity==15*512+128,"crossing exact y momentum and gravity");
    check(view.motion[0].v.x==256&&view.motion[1].v.x==256,"frictionless canonical unit-square corner impulse");
    ++cases;
}
#include "frontier005_science.inc"
}
int main(){try{frontier005_science();sweep_prefix_science();integer_projection();crossing_custody();for(unsigned workers:{1U,4U})for(unsigned segments:{1U,4U,16U}){
    for(int vx:{-512,0,512})for(int vy:{-256,0,256})for(bool reverse:{false,true})uniform_cluster(vx,vy,segments,workers,reverse);
    pair({80,80},{512,0},{81,80},{-512,0},segments,workers);pair({80,80},{768,0},{81,80},{256,0},segments,workers);pair({80,80},{0,-512},{80,79},{0,0},segments,workers);
    }std::cout<<"{\"case\":\"definitive004-native-peer-v2\",\"status\":\"PASS\",\"cases\":"<<cases<<",\"checks\":"<<checks<<"}\n";}
catch(const std::exception& error){std::cerr<<"NATIVE_PEER_FAILURE "<<error.what()<<" cases="<<cases<<" checks="<<checks<<'\n';return 1;}}
