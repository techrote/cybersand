#include "native_probe_common.hpp"
#include <map>

void rr002_phase(unsigned phase,std::uint64_t duration) noexcept {
    if(phase<phase_ns.size()){phase_ns[phase]+=duration;++phase_calls[phase];}
}
struct Witness {Payload payload;Role role;CellSchedule clock;};
using Inventory=std::map<std::pair<int,int>,Witness>;
Inventory inventory(const Registry& registry) {
    Inventory result;
    for(const auto& shard:registry.shards())if(shard.owns_inventory()) {
        const auto bounds=shard.bounds();
        for(std::size_t at=0;at<shard.area();++at)if(shard.occupied(at)) {
            const auto key=std::pair{static_cast<int>(bounds.x+at%bounds.width),static_cast<int>(bounds.y+at/bounds.width)};
            require(!result.contains(key),"one owner per original lattice cell");
            result.emplace(key,Witness{shard.payload(at),shard.role(at),shard.schedule(at)});
        }
    }
    return result;
}
bool equivalent(const Inventory& a,const Inventory& b) {
    if(a.size()!=b.size())return false;
    for(const auto& [key,value]:a) {
        const auto found=b.find(key);if(found==b.end())return false;const auto& other=found->second;
        if(value.payload!=other.payload||value.role!=other.role||value.clock.incarnation!=other.clock.incarnation||
           value.clock.birth_tick!=other.clock.birth_tick||value.clock.next_due_tick!=other.clock.next_due_tick)return false;
    }
    return true;
}
std::size_t charged_area(const Registry& registry) {
    std::size_t total=0;
    for(const auto& shard:registry.shards())if(shard.phase()!=Phase::Empty&&shard.phase()!=Phase::Retired)total+=shard.area();
    return total;
}
int main(int argc,char** argv) {
 try {
    require(argc==2,"usage: native_area_quota_probe cycles");
    const unsigned cycles=std::stoul(argv[1]);require(cycles>=1&&cycles<=8,"bounded cycles");
    Limits limits;limits.max_area=16384;limits.max_total_area=65536;limits.max_shards=16;limits.max_shapes=512;
    Registry registry(limits);std::cout<<std::setprecision(17);
    for(unsigned cycle=0;cycle<cycles;++cycle) {
        std::array<Handle,4> parents;
        for(unsigned index=0;index<parents.size();++index) {
            accepted(registry.prepare({static_cast<std::int32_t>(index*128),0,128,128},7,parents[index]),"four sparse bounding boxes admitted");
            auto* shard=registry.find(parents[index]);
            for(unsigned y=48;y<80;++y)for(unsigned x=48;x<80;++x)if(x%4<2&&y%4<2)
                accepted(shard->set_cell(y*128+x,{Material::Wood,0,0,200},Role::Structural,7),"sparse structural population");
            activate(registry,parents[index]);
            require(shard->geometry().islands==64&&shard->counts().structural==256,"known disconnected inventory");
        }
        require(charged_area(registry)==65536,"four boxes consume exactly M4 total local area");
        const auto before=inventory(registry);require(before.size()==1024,"sparse material census");
        auto* parent=registry.find(parents[0]);const auto digest=parent->payload_digest();const auto revision=parent->geometry().revision;
        const auto retained_before=registry.memory_usage().retained_bytes;
        std::size_t first_refusal_retained=0;
        for(unsigned attempt=0;attempt<8;++attempt) {
            Handle child;const auto start=Clock::now();const auto outcome=registry.prepare_fragment(parents[0],10+attempt,child);
            const auto elapsed_ns=elapsed(start);
            require(outcome==Outcome::Capacity,"area quota rejects a fragment despite free owner slots");
            require(equivalent(before,inventory(registry))&&parent->payload_digest()==digest&&parent->geometry().revision==revision&&
                    parent->phase()==Phase::Active,"refused fragment preserves material and mechanical publication");
            const auto memory=registry.memory_usage();
            if(attempt==0)first_refusal_retained=memory.retained_bytes;
            else require(memory.retained_bytes==first_refusal_retained,"repeated refusals do not keep growing retained storage");
            std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"area_capacity_refusal\",\"attempt\":"<<attempt
              <<",\"owners\":4,\"free_owner_slots\":12,\"charged_local_cells\":"<<charged_area(registry)
              <<",\"structural_cells\":"<<registry.inventory_counts().structural<<",\"parent_islands\":"<<parent->geometry().islands
              <<",\"prepare_ns\":"<<elapsed_ns<<",\"retained_bytes\":"<<memory.retained_bytes<<",\"ok\":true}\n";
        }
        const auto retired_handle=parents[3];auto* retired=registry.find(retired_handle);
        for(std::size_t at=0;at<retired->area();++at)if(retired->occupied(at))
            accepted(retired->set_cell(at,{Material::Empty,0,0,200},Role::Empty,20),"explicit deletion of one sparse parent");
        accepted(registry.rebuild_geometry(retired_handle,20),"empty parent geometry");acknowledge(*retired);
        accepted(registry.retire(retired_handle),"empty parent retirement");
        require(registry.find(retired_handle)==nullptr&&charged_area(registry)==49152,"retirement releases admission area");
        const auto remaining=inventory(registry);require(remaining.size()==768,"explicitly removed256 cells are not conserved");
        Handle child;const auto start=Clock::now();accepted(registry.prepare_fragment(parents[0],21,child),"same split admitted after area recovery");
        const auto recovered_prepare_ns=elapsed(start);const auto child_area=registry.find(child)->area();
        accepted(registry.reserve_physics(child),"synthetic child physics reservation");
        accepted(registry.commit_fragment(parents[0],child,21),"transfer after capacity recovery");
        acknowledge(*parent);activate_committed(registry,child);
        require(equivalent(remaining,inventory(registry)),"recovered split preserves payload roles and clocks");
        require(parent->area()==16384&&parent->geometry().islands==63,"parent retains its sparse original bounding box");
        const auto area_after=charged_area(registry),retained_after=registry.memory_usage().retained_bytes;
        Counts disposed;accepted(registry.reset(registry.session()+1,cycle+2,disposed),"reset after area study");
        require(disposed.structural==768&&registry.inventory_counts().total()==0,"exact reset census");
        std::cout<<"{\"cycle\":"<<cycle<<",\"event\":\"cycle_summary\",\"owners_before\":4,\"limit_owners\":16"
          <<",\"occupied_before\":1024,\"charged_before\":65536,\"refusals\":8,\"explicitly_deleted_cells\":256"
          <<",\"child_area\":"<<child_area<<",\"charged_after_recovery\":"<<area_after
          <<",\"recovered_prepare_ns\":"<<recovered_prepare_ns<<",\"retained_before_refusal\":"<<retained_before
          <<",\"retained_after_first_refusal\":"<<first_refusal_retained<<",\"retained_after_recovery\":"<<retained_after
          <<",\"after_reset_retained_bytes\":"<<registry.memory_usage().retained_bytes<<",\"ok\":true}\n";
    }
    return 0;
 }catch(const std::exception& error){std::cerr<<error.what()<<'\n';return 1;}
}
