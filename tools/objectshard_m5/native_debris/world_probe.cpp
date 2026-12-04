// Actual World integration candidate; never builds into ordinary Workbench.
#include "lab.hpp"
#include "cybersand/world.hpp"
#include <array>
#include <iostream>
#include <stdexcept>
using namespace m5_debris;
struct WorldHost {
    cybersand::World& world;
    Cell read(Pos p)const {return {world.stored_state_a(p.x,p.y),world.stored_temperature(p.x,p.y),static_cast<std::uint8_t>(world.stored_material(p.x,p.y)),world.stored_state_b(p.x,p.y)};}
    bool protected_at(Pos p)const {return world.transient_obstacle_at(p.x,p.y)!=0;}
    // Existing authoritative relocation, never two material-bearing copies.
    bool relocate(Pos a,Pos b,Cell c){
        if(world.has_failed()||world.is_tick_in_progress()||protected_at(a)||protected_at(b)||read(a)!=c||read(b).material)return false;
        try {
            if(!world.relocate_stored_cell(a.x,a.y,b.x,b.y))return false;
            if(read(b)!=c||read(a).material){world.quarantine_external_coupling();return false;}
            return true;
        }catch(...){world.quarantine_external_coupling();return false;}
    }
    // No World-to-off-grid debit/credit seam has been qualified.
    bool take(Pos,Cell){return false;}
    bool put(Pos,Cell){return false;}
};
static void require(bool b){if(!b)throw std::runtime_error("World probe failed");}
static auto census(cybersand::World& w){auto c=w.material_census({0,0,64,64},1024*1024);require(c.complete);return c.material_cells;}
int main(){
    using cybersand::Material;
    for(unsigned workers:{1U,2U,4U,6U})for(unsigned seg:{1U,2U,4U,8U,16U}){
        cybersand::WorldConfig cfg;cfg.worker_threads=workers;
        cybersand::World w(cfg);w.reserve_region({0,0,64,64});w.configure_transient_obstacles({0,0,64,64});
        for(int x=0;x<64;++x)w.set(x,48,Material::Wall);
        for(int y=0;y<48;++y)w.set(40,y,Material::Wall);
        w.set(8,8,Material::Wood);w.set(12,8,Material::RedBrick);w.set(16,8,Material::SteelPlate);
        w.set(20,8,Material::RedBrick);require(w.set_transient_obstacle(20,8,1));
        WorldHost host{w};Lab lab(host,Mode::lattice,64,64,3);
        auto before=census(w);const auto generation=w.material_audition_world_id();
        require(lab.admit({20,8},{})==Admission::occupied);
        require(lab.admit({8,8},{})==Admission::accepted);
        require(lab.admit({12,8},{2048,0})==Admission::accepted);
        Velocity v{};require(inherited_velocity(16,8,15,8,60,0,3,v));
        require(lab.admit({16,8},v)==Admission::accepted);
        for(int t=0;t<120;++t){
            require(!w.has_failed()&&!w.is_tick_in_progress()&&w.material_audition_world_id()==generation&&w.completed_tick_index()==std::uint64_t(t));
            require(lab.advance(seg));(void)w.tick();require(w.completed_tick_index()==std::uint64_t(t+1));require(census(w)==before);
        }
        require(lab.pieces().empty()&&lab.ledger().retired==3);
        require(w.stored_material(8,8)==Material::Empty);
        std::cout<<"{\"case\":\"world-lattice\",\"workers_requested\":"<<workers<<",\"segments\":"<<seg<<",\"intervals\":120,\"retired\":3,\"status\":\"PASS\"}\n";
    }
}
