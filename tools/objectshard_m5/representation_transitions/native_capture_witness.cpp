// Read-only native Registry witness. No World debit, no physical adapter.
#include "cybersand/object_shard.hpp"
#include "transfer_contract.hpp"
#include <algorithm>
#include <array>
#include <cstdlib>
#include <iostream>
#include <optional>
#include <vector>
using namespace cybersand;
using namespace cybersand::object_shard;
struct Item {
    std::size_t index;
    Payload payload;
    Role role;
    CellSchedule schedule;
};
struct Capture {
    Handle source;
    std::uint64_t world, material, topology, geometry, mask, shape, digest;
    std::vector<Item> items;
};
// Candidate extraction independent of destination slots. Compare against legacy
// Registry partition before considering a production refactor; do not install it.
std::optional<Capture> capture(const Shard& s) {
    if (!s.owns_inventory() || s.phase()!=Phase::Active || s.geometry_dirty() ||
        s.applied_physics_revision()!=s.geometry().revision || !s.geometry().split_pending ||
        s.area()>16384) return {};
    auto b=s.bounds(); auto n=s.area();
    std::vector<unsigned> labels(n);
    std::vector<unsigned> queue; queue.reserve(n);
    unsigned largest=0,second=0,lc=0,sc=0;
    auto neighbors=[&](unsigned i,auto visit){
        if(i%b.width)visit(i-1);
        if(i%b.width+1<b.width)visit(i+1);
        if(i>=b.width)visit(i-b.width);
        if(i+b.width<n)visit(i+b.width);
    };
    for(unsigned i=0;i<n;++i) if(s.structural(i)&&!labels[i]){
        unsigned root=i+1;queue.clear();queue.push_back(i);labels[i]=root;
        for(std::size_t h=0;h<queue.size();++h)neighbors(queue[h],[&](unsigned k){
            if(s.structural(k)&&!labels[k]){labels[k]=root;queue.push_back(k);}
        });
        unsigned count=static_cast<unsigned>(queue.size());
        if(count>lc){second=largest;sc=lc;largest=root;lc=count;}
        else if(count>sc){second=root;sc=count;}
    }
    if(!second)return {};
    queue.clear();for(unsigned i=0;i<n;++i)if(s.structural(i))queue.push_back(i);
    for(std::size_t h=0;h<queue.size();++h)neighbors(queue[h],[&](unsigned k){
        if(!labels[k]){labels[k]=labels[queue[h]];queue.push_back(k);}
    });
    Capture c{s.handle(),s.world_incarnation(),s.material_revision(),s.topology_revision(),
        s.geometry().revision,s.geometry().mask_digest,s.geometry().shape_digest,s.payload_digest(),{}};
    for(unsigned i=0;i<n;++i)if(s.occupied(i)&&labels[i]==second)
        c.items.push_back({i,s.payload(i),s.role(i),s.schedule(i)});
    return c;
}
unsigned checks=0;
void check(bool ok){++checks;if(!ok){std::cerr<<"FAIL native Registry witness "<<checks<<"\n";std::exit(1);}}
void activate(Registry& r,Handle h){
    check(r.finish_preparation(h)==Outcome::Accepted);
    check(r.reserve_physics(h)==Outcome::Accepted);
    check(r.commit(h)==Outcome::Accepted);
    check(r.advance(h,Phase::CommittedInactive,Phase::TerrainInstalled)==Outcome::Accepted);
    check(r.advance(h,Phase::TerrainInstalled,Phase::MaskApplied)==Outcome::Accepted);
    check(r.advance(h,Phase::MaskApplied,Phase::ReadyToActivate)==Outcome::Accepted);
    auto* s=r.find(h);auto& g=s->geometry();
    check(s->acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest)==Outcome::Accepted);
    check(r.advance(h,Phase::ReadyToActivate,Phase::Active)==Outcome::Accepted);
}
int main(){
    Limits limits;limits.max_shards=16;limits.max_area=16384;limits.max_total_area=65536;limits.max_shapes=512;
    Registry r(limits);Handle parent;check(r.prepare({20,30,8,3},1,parent)==Outcome::Accepted);
    auto* p=r.find(parent);check(p!=nullptr);
    for(auto i:{0,1,2,3,4,5,6,7})check(p->set_cell(i,{Material::Wood,static_cast<std::uint16_t>(i),0,200},Role::Structural,1)==Outcome::Accepted);
    activate(r,parent);
    // Ordinary admission accepts only structural inventory. Populate cargo and
    // product roles after activation and sever via real Registry batch erasure.
    const std::array<std::uint32_t,3> cut{3,4,5};
    check(r.erase_structural_batch(parent,cut,2)==Outcome::Accepted);
    check(p->set_cell(14,{Material::Sand,0,0,205},Role::Cargo,2)==Outcome::Accepted);
    check(p->set_cell(15,{Material::Fire,0,3,500},Role::Product,2)==Outcome::Accepted);
    check(r.rebuild_geometry(parent,2)==Outcome::Accepted);
    const auto& changed=p->geometry();
    check(p->acknowledge_geometry(changed.revision,changed.mask_digest,changed.shape_digest)==Outcome::Accepted);
    check(changed.split_pending && changed.islands==2);
    std::vector<Handle> blockers;
    for(int i=0;i<15;++i){Handle h;check(r.prepare({100+i*2,30,1,1},1,h)==Outcome::Accepted);
        check(r.find(h)->set_cell(0,{Material::Wood,0,0,200},Role::Structural,1)==Outcome::Accepted);
        activate(r,h);blockers.push_back(h);}
    p=r.find(parent);const auto total=r.inventory_counts().total();const auto digest=p->payload_digest();
    Handle child;check(r.prepare_fragment(parent,2,child)==Outcome::Capacity);
    auto c=capture(*p);check(c.has_value());check(!c->items.empty());
    check(p->payload_digest()==digest&&r.inventory_counts().total()==total);
    auto* blocker=r.find(blockers.back());check(blocker->set_cell(0,{Material::Empty,0,0,200},Role::Empty,2)==Outcome::Accepted);
    check(r.rebuild_geometry(blockers.back(),2)==Outcome::Accepted);check(r.retire(blockers.back())==Outcome::Accepted);
    check(r.prepare_fragment(parent,3,child)==Outcome::Accepted);
    const auto* legacy=r.find(child);check(legacy!=nullptr);
    const auto pb=p->bounds(), cb=legacy->bounds();
    unsigned found=0;
    for(std::size_t i=0;i<legacy->area();++i)if(legacy->occupied(i)){
        auto index=static_cast<std::size_t>(cb.y-pb.y+i/cb.width)*pb.width+static_cast<std::size_t>(cb.x-pb.x+i%cb.width);
        auto it=std::find_if(c->items.begin(),c->items.end(),[&](const Item& x){return x.index==index;});
        check(it!=c->items.end());check(it->payload==legacy->payload(i));check(it->role==legacy->role(i));
        const auto& a=it->schedule;const auto& b=legacy->schedule(i);
        check(a.incarnation==b.incarnation&&a.birth_tick==b.birth_tick&&a.next_due_tick==b.next_due_tick);++found;
    }
    check(found==c->items.size());check(r.cancel_precommit(child)==Outcome::Cancelled);
    check(p->payload_digest()==digest);check(r.inventory_counts().total()==total-1);
    std::cout<<"native Registry capture checks="<<checks<<"; no actual World or physics mutation\n";
}
