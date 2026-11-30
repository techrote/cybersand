#include "native_probe_common.hpp"
#include <map>

void rr002_phase(unsigned phase,std::uint64_t duration) noexcept {
    if(phase<phase_ns.size()){phase_ns[phase]+=duration;++phase_calls[phase];}
}
struct Motion {Handle handle;double x{},y{},angle{},vx{},vy{},omega{};};
struct Witness {Payload payload;Role role;CellSchedule clock;};
using Inventory=std::map<std::pair<int,int>,Witness>;
using Motions=std::map<std::uint64_t,Motion>;
struct Totals {long double mass{},px{},py{},angular{},energy{};};

Inventory inventory(const Registry& registry) {
    Inventory result;
    for(const auto& shard:registry.shards())if(shard.owns_inventory()) {
        const auto bounds=shard.bounds();
        for(std::size_t at=0;at<shard.area();++at)if(shard.occupied(at)) {
            const auto key=std::pair{static_cast<int>(bounds.x+at%bounds.width),static_cast<int>(bounds.y+at/bounds.width)};
            require(!result.contains(key),"single material owner per original lattice cell");
            result.emplace(key,Witness{shard.payload(at),shard.role(at),shard.schedule(at)});
        }
    }
    return result;
}
bool equal_inventory(const Inventory& a,const Inventory& b) {
    if(a.size()!=b.size())return false;
    for(const auto& [key,value]:a) {
        const auto found=b.find(key);if(found==b.end())return false;
        const auto& other=found->second;
        if(value.payload!=other.payload||value.role!=other.role||value.clock.incarnation!=other.clock.incarnation||
            value.clock.birth_tick!=other.clock.birth_tick||value.clock.next_due_tick!=other.clock.next_due_tick)return false;
    }
    return true;
}
Totals aggregate(const Registry& registry,const Motions& states) {
    Totals result;
    for(const auto& [id,state]:states) {
        const auto* shard=registry.find(state.handle);require(shard&&shard->owns_inventory(),"motion belongs to live authority");
        const auto& mass=shard->geometry().mass;const auto c=std::cos(state.angle),s=std::sin(state.angle);
        const long double x=state.x+c*mass.com_x-s*mass.com_y,y=state.y+s*mass.com_x+c*mass.com_y;
        result.mass+=mass.mass;result.px+=mass.mass*state.vx;result.py+=mass.mass*state.vy;
        result.angular+=mass.inertia*state.omega+mass.mass*(x*state.vy-y*state.vx);
        result.energy+=.5L*mass.mass*(state.vx*state.vx+state.vy*state.vy)+.5L*mass.inertia*state.omega*state.omega;
    }
    return result;
}
Totals cell_oracle(const Inventory& cells,const Motion& initial,double com_x,double com_y) {
    Totals result;const long double c=std::cos(initial.angle),s=std::sin(initial.angle);
    for(const auto& [key,value]:cells)if(value.role==Role::Structural||value.role==Role::Cargo) {
        const long double lx=key.first+.5L,ly=key.second+.5L;
        const auto dx=c*(lx-com_x)-s*(ly-com_y),dy=s*(lx-com_x)+c*(ly-com_y);
        const auto vx=initial.vx-initial.omega*dy,vy=initial.vy+initial.omega*dx;
        const auto x=initial.x+c*lx-s*ly,y=initial.y+s*lx+c*ly;
        ++result.mass;result.px+=vx;result.py+=vy;
        result.angular+=x*vy-y*vx+initial.omega/6.L;
        result.energy+=.5L*(vx*vx+vy*vy)+initial.omega*initial.omega/12.L;
    }
    return result;
}
double compare(const Totals& actual,const Totals& oracle) {
    const std::array<long double,5> a{actual.mass,actual.px,actual.py,actual.angular,actual.energy};
    const std::array<long double,5> b{oracle.mass,oracle.px,oracle.py,oracle.angular,oracle.energy};
    long double worst=0;
    for(unsigned i=0;i<a.size();++i)worst=std::max(worst,std::abs(a[i]-b[i])/std::max(1.L,std::abs(b[i])));
    require(worst<1e-10L,"unit-cell momentum/energy closure; floating arithmetic tolerance");
    return static_cast<double>(worst);
}
void print_totals(const Totals& value) {
    std::cout<<"{\"mass\":"<<value.mass<<",\"px\":"<<value.px<<",\"py\":"<<value.py
      <<",\"angular_world_origin\":"<<value.angular<<",\"kinetic_energy\":"<<value.energy<<'}';
}

int main(int argc,char** argv) {
 try {
    require(argc==5,"usage: native_lifecycle_probe bbox slots cycles recover_capacity");
    const unsigned width=std::stoul(argv[1]),slots=std::stoul(argv[2]),cycles=std::stoul(argv[3]);
    const bool recover=std::stoul(argv[4])!=0;
    require((width==32||width==128)&&(slots==16||slots==64)&&cycles>=1&&cycles<=8,"bounded lifecycle controls");
    Limits limits;limits.max_area=16384;limits.max_total_area=65536;limits.max_shapes=512;limits.max_shards=slots;
    Registry registry(limits);
    std::cout<<std::setprecision(17);
    for(unsigned cycle=0;cycle<cycles;++cycle) {
        Fixture f;f.width=f.height=width;f.mask.resize(width*width);
        const unsigned offset=(width-32)/2;
        for(unsigned y=0;y<32;++y)for(unsigned x=0;x<32;++x)
            if(x%4<2&&y%4<2)f.mask[(y+offset)*width+x+offset]=1;
        const auto parent_handle=populate(registry,f);activate(registry,parent_handle);
        auto* parent=registry.find(parent_handle);
        for(unsigned index=0;index<4;++index) {
            accepted(parent->set_cell((offset+2)*width+offset+2+8*index,{Material::Sand,0,0,220},Role::Cargo,8),"cargo addition");
            accepted(parent->set_cell((offset+6)*width+offset+2+8*index,{Material::Smoke,0,0,260},Role::Product,8),"product addition");
        }
        accepted(registry.rebuild_geometry(parent_handle,8),"carrier mass rebuild");acknowledge(*parent);
        check_geometry(*parent,f.mask);
        const auto initial_inventory=inventory(registry);
        const auto initial_mass=parent->geometry().mass;
        const Motion initial{parent_handle,100,200,.37,3,-2,.75};
        Motions states{{parent_handle.id,initial}};
        double worst=compare(aggregate(registry,states),cell_oracle(initial_inventory,initial,initial_mass.com_x,initial_mass.com_y));
        unsigned splits=0,refusals=0,retirements=0;
        std::uint64_t prepare_total=0,commit_total=0,retire_total=0;
        std::size_t peak=registry.memory_usage().retained_bytes;
        bool cancellation_done=false;
        for(unsigned operation=0;operation<160&&parent->geometry().islands>1;++operation) {
            const auto before_cells=inventory(registry);
            const auto before_digest=parent->payload_digest();
            const auto before_revision=parent->geometry().revision;
            const auto old_mass=parent->geometry().mass;const auto old_motion=states.at(parent_handle.id);
            Handle child_handle;auto begin=Clock::now();
            const auto prepared=registry.prepare_fragment(parent_handle,10+operation,child_handle);
            const auto prepare_ns=elapsed(begin);prepare_total+=prepare_ns;
            require(equal_inventory(before_cells,inventory(registry)),"preparation never transfers inventory");
            if(prepared==Outcome::Capacity) {
                ++refusals;
                require(parent->payload_digest()==before_digest&&parent->geometry().revision==before_revision&&parent->phase()==Phase::Active,
                    "capacity refusal preserves active parent");
                std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"capacity\",\"active_owners\":"<<states.size()
                  <<",\"parent_islands\":"<<parent->geometry().islands<<",\"prepare_ns\":"<<prepare_ns<<",\"ok\":true}\n";
                if(!recover)break;
                auto victim=states.begin();if(victim->first==parent_handle.id)++victim;
                require(victim!=states.end(),"capacity recovery has a child to explicitly erase");
                const auto retired_handle=victim->second.handle;auto* retired=registry.find(retired_handle);
                const auto removed_mass=retired->geometry().mass.mass;
                const auto removed_count=retired->counts().total();
                begin=Clock::now();
                for(std::size_t at=0;at<retired->area();++at)if(retired->occupied(at))
                    accepted(retired->set_cell(at,{Material::Empty,0,0,200},Role::Empty,10+operation),"explicit authored deletion");
                accepted(registry.rebuild_geometry(retired_handle,10+operation),"empty geometry");acknowledge(*retired);
                accepted(registry.retire(retired_handle),"storage retirement after synthetic physical retirement");
                const auto retire_ns=elapsed(begin);retire_total+=retire_ns;++retirements;
                states.erase(victim);require(registry.find(retired_handle)==nullptr,"old retired handle invalid");
                worst=std::max(worst,compare(aggregate(registry,states),cell_oracle(inventory(registry),initial,initial_mass.com_x,initial_mass.com_y)));
                std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"authored_retirement\",\"deleted_mass\":"<<removed_mass
                  <<",\"deleted_carriers\":"<<removed_count<<",\"retire_ns\":"<<retire_ns<<",\"retained_bytes\":"<<registry.memory_usage().retained_bytes
                  <<",\"ok\":true}\n";
                continue;
            }
            accepted(prepared,"fragment preparation");
            if(!cancellation_done) {
                accepted(registry.reserve_physics(child_handle),"cancel control reservation");
                require(registry.cancel_precommit(child_handle)==Outcome::Cancelled,"precommit cancellation");
                require(equal_inventory(before_cells,inventory(registry))&&parent->payload_digest()==before_digest,"cancel leaves source exact");
                require(registry.find(child_handle)==nullptr,"cancelled handle invalid");cancellation_done=true;
                continue;
            }
            const auto* child=registry.find(child_handle);const auto child_bounds=child->bounds(),parent_bounds=parent->bounds();
            const auto child_mass=child->geometry().mass;
            const double dx=child_bounds.x-parent_bounds.x,dy=child_bounds.y-parent_bounds.y;
            const auto c=std::cos(old_motion.angle),s=std::sin(old_motion.angle);
            const auto com_dx=dx+child_mass.com_x-old_mass.com_x,com_dy=dy+child_mass.com_y-old_mass.com_y;
            Motion child_motion=old_motion;child_motion.handle=child_handle;
            child_motion.x+=c*dx-s*dy;child_motion.y+=s*dx+c*dy;
            child_motion.vx-=old_motion.omega*(s*com_dx+c*com_dy);
            child_motion.vy+=old_motion.omega*(c*com_dx-s*com_dy);
            accepted(registry.reserve_physics(child_handle),"synthetic child physics reservation");
            begin=Clock::now();accepted(registry.commit_fragment(parent_handle,child_handle,10+operation),"fragment commit");
            const auto commit_ns=elapsed(begin);commit_total+=commit_ns;
            auto& changed_parent=states.at(parent_handle.id);const auto new_mass=parent->geometry().mass;
            const auto parent_dx=new_mass.com_x-old_mass.com_x,parent_dy=new_mass.com_y-old_mass.com_y;
            changed_parent.vx-=old_motion.omega*(s*parent_dx+c*parent_dy);
            changed_parent.vy+=old_motion.omega*(c*parent_dx-s*parent_dy);
            acknowledge(*parent);activate_committed(registry,child_handle);states.emplace(child_handle.id,child_motion);
            require(equal_inventory(before_cells,inventory(registry)),"fragment transfer preserves payloads, roles and clocks exactly");
            require(parent->bounds().width==width&&parent->bounds().height==width,"parent local origin/bounds retained");
            const auto physical=aggregate(registry,states),reference=cell_oracle(inventory(registry),initial,initial_mass.com_x,initial_mass.com_y);
            worst=std::max(worst,compare(physical,reference));++splits;
            peak=std::max(peak,registry.memory_usage().retained_bytes);
            std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"split\",\"split\":"<<splits<<",\"active_owners\":"<<states.size()
              <<",\"parent_islands\":"<<parent->geometry().islands<<",\"parent_area\":"<<parent->area()<<",\"child_area\":"<<child->area()
              <<",\"prepare_ns\":"<<prepare_ns<<",\"commit_ns\":"<<commit_ns<<",\"retained_bytes\":"<<registry.memory_usage().retained_bytes
              <<",\"relative_closure_error\":"<<compare(physical,reference)<<",\"totals\":";print_totals(physical);
            std::cout<<",\"ok\":true}\n";
        }
        const auto remaining=registry.inventory_counts();const auto remaining_islands=parent->geometry().islands;
        const auto remaining_owners=states.size();Counts disposed;auto begin=Clock::now();
        accepted(registry.reset(registry.session()+1,cycle+2,disposed),"whole-session reset");const auto reset_ns=elapsed(begin);
        require(disposed.structural==remaining.structural&&disposed.products==remaining.products&&disposed.cargo==remaining.cargo,"reset census exact");
        for(const auto& [id,state]:states)require(registry.find(state.handle)==nullptr,"reset invalidates every old handle");
        require(registry.inventory_counts().total()==0,"reset removes all inventory authority");
        std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"cycle_summary\",\"bbox\":"<<width<<",\"slots\":"<<slots
          <<",\"capacity_recovery\":"<<(recover?"true":"false")<<",\"splits\":"<<splits<<",\"capacity_refusals\":"<<refusals
          <<",\"retirements\":"<<retirements<<",\"remaining_owners\":"<<remaining_owners<<",\"remaining_parent_islands\":"<<remaining_islands
          <<",\"prepare_total_ns\":"<<prepare_total<<",\"commit_total_ns\":"<<commit_total<<",\"retire_total_ns\":"<<retire_total
          <<",\"reset_ns\":"<<reset_ns<<",\"peak_registry_retained_bytes\":"<<peak<<",\"after_reset_retained_bytes\":"<<registry.memory_usage().retained_bytes
          <<",\"disposed_structural\":"<<disposed.structural<<",\"disposed_cargo\":"<<disposed.cargo<<",\"disposed_products\":"<<disposed.products
          <<",\"worst_relative_closure_error\":"<<worst<<",\"ok\":true}\n";
    }
    return 0;
 }catch(const std::exception& error){std::cerr<<error.what()<<'\n';return 1;}
}
