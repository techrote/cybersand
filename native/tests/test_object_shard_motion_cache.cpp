#include "cybersand/object_shard_contact.hpp"

#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <utility>

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
std::uint64_t checks{},failures{};
void check(bool okay,const char* expression,int line) {
    ++checks;if (!okay) {++failures;std::fprintf(stderr,"FAIL %d: %s\n",line,expression);}
}
#define CHECK(x) check((x),#x,__LINE__)

// Independent linear public-payload oracle. It does not inspect the occupied
// bitmask, its cache or geometry's structural rectangle cover.
Rect expected_bounds(const Shard& shard) {
    const auto b=shard.bounds();
    unsigned left=b.width,top=b.height,right=0,bottom=0;
    for (std::size_t at=0;at<shard.area();++at) {
        if (shard.payload(at).material==Material::Empty) continue;
        const auto x=static_cast<unsigned>(at%b.width),y=static_cast<unsigned>(at/b.width);
        left=std::min(left,x);top=std::min(top,y);
        right=std::max(right,x+1);bottom=std::max(bottom,y+1);
    }
    if (!right || !bottom) return {};
    return {static_cast<std::uint16_t>(left),static_cast<std::uint16_t>(top),
        static_cast<std::uint16_t>(right-left),static_cast<std::uint16_t>(bottom-top)};
}
void exact(const Shard& shard) {
    const auto bounds=expected_bounds(shard);
    const auto revision=shard.material_revision(),digest=shard.payload_digest();
    for (unsigned repeat=0;repeat<8;++repeat) CHECK(shard.local_occupied_bounds()==bounds);
    CHECK(shard.material_revision()==revision && shard.payload_digest()==digest);
    const auto domain=contact::motion_domain(shard);
    const auto& mass=shard.geometry().mass;
    if (!bounds.width || mass.mass<=0) {CHECK(!domain.valid);return;}
    CHECK(domain.valid);
    CHECK(domain.reference.x==mass.com_x && domain.reference.y==mass.com_y);
    const auto b=shard.bounds();
    const auto left=std::max(0,static_cast<int>(bounds.x)-1);
    const auto top=std::max(0,static_cast<int>(bounds.y)-1);
    const auto right=std::min(static_cast<int>(b.width),bounds.x+bounds.width+1);
    const auto bottom=std::min(static_cast<int>(b.height),bounds.y+bounds.height+1);
    double largest=0;
    for (const auto x:{left,right}) for (const auto y:{top,bottom})
        largest=std::max(largest,std::hypot(x-mass.com_x,y-mass.com_y));
    const auto diagonal=std::hypot(right-left,bottom-top);
    const auto tolerance=3*std::numeric_limits<double>::epsilon();
    CHECK(std::abs(domain.radius-largest)<=tolerance*largest);
    CHECK(std::abs(domain.rotation_radius-diagonal)<=tolerance*diagonal);
}
void activate(Registry& registry,Handle handle) {
    CHECK(registry.finish_preparation(handle)==Outcome::Accepted);
    CHECK(registry.reserve_physics(handle)==Outcome::Accepted);
    CHECK(registry.commit(handle)==Outcome::Accepted);
    CHECK(registry.advance(handle,Phase::CommittedInactive,Phase::TerrainInstalled)==Outcome::Accepted);
    CHECK(registry.advance(handle,Phase::TerrainInstalled,Phase::MaskApplied)==Outcome::Accepted);
    CHECK(registry.advance(handle,Phase::MaskApplied,Phase::ReadyToActivate)==Outcome::Accepted);
    auto* shard=registry.find(handle);const auto& g=shard->geometry();
    CHECK(shard->acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest)==Outcome::Accepted);
    CHECK(registry.advance(handle,Phase::ReadyToActivate,Phase::Active)==Outcome::Accepted);
}
void product_and_mass_frontiers() {
    Registry registry;Handle handle;CHECK(registry.prepare({-200,51,13,11},1,handle)==Outcome::Accepted);
    auto* shard=registry.find(handle);exact(*shard);
    for (unsigned y=3;y<9;++y) for (unsigned x=2;x<11;++x)
        CHECK(shard->set_cell(y*13+x,{Material::RedBrick,0,0,200},Role::Structural,1)==Outcome::Accepted);
    activate(registry,handle);exact(*shard);
    const Rect initial{2,3,9,6};CHECK(shard->local_occupied_bounds()==initial);
    const auto geometry=shard->geometry().revision;
    for (const std::size_t at:{0U,12U,130U,142U}) {
        CHECK(shard->set_cell(at,{Material::Fire,40,0,200},Role::Product,2)==Outcome::Accepted);
        CHECK(!shard->geometry_dirty() && shard->geometry().revision==geometry);exact(*shard);
        CHECK(shard->set_cell(at,{Material::Smoke,12,7,-100},Role::Product,3)==Outcome::Accepted);exact(*shard);
        CHECK(shard->set_due(at,9)==Outcome::Accepted);exact(*shard);
        CHECK(shard->set_cell(at,{Material::Empty,0,0,200},Role::Empty,4)==Outcome::Accepted);exact(*shard);
        CHECK(shard->local_occupied_bounds()==initial);
    }
    // Occupancy is unchanged when a Product becomes Cargo, but mass/COM
    // changes after geometry rebuild. Motion reference must stay freshly read.
    CHECK(shard->set_cell(0,{Material::Fire,40,0,200},Role::Product,5)==Outcome::Accepted);exact(*shard);
    const auto old_reference=contact::motion_domain(*shard).reference;
    CHECK(shard->set_cell(0,{Material::Sand,0,0,200},Role::Cargo,6)==Outcome::Accepted);exact(*shard);
    CHECK(registry.rebuild_geometry(handle,6)==Outcome::Accepted);exact(*shard);
    const auto new_reference=contact::motion_domain(*shard).reference;
    CHECK(old_reference.x!=new_reference.x && old_reference.y!=new_reference.y);
    const auto before=shard->local_occupied_bounds();
    CHECK(shard->set_cell(143,{Material::Wood,0,0,200},Role::Structural,6)==Outcome::Unsupported);
    CHECK(shard->local_occupied_bounds()==before);exact(*shard);
    CHECK(shard->set_cell(0,{Material::Sand,0,0,200},Role::Cargo,6)==Outcome::Accepted);exact(*shard);
    for (std::size_t at=0;at<shard->area();++at)
        CHECK(shard->set_cell(at,{Material::Empty,0,0,200},Role::Empty,7)==Outcome::Accepted);
    exact(*shard);CHECK(registry.rebuild_geometry(handle,7)==Outcome::Accepted);
    CHECK(registry.retire(handle)==Outcome::Accepted);exact(*shard);
    Handle fresh;CHECK(registry.prepare({7,9,3,5},8,fresh)==Outcome::Accepted);
    CHECK(fresh.generation!=handle.generation);exact(*registry.find(fresh));
    CHECK(registry.find(fresh)->set_cell(14,{Material::Wood,0,0,200},Role::Structural,8)==Outcome::Accepted);
    auto* fresh_storage=registry.find(fresh);exact(*fresh_storage);
    CHECK(registry.cancel_precommit(fresh)==Outcome::Cancelled);exact(*fresh_storage);
}
void changing_sparse_population() {
    Registry registry;Handle handle;CHECK(registry.prepare({99,-99,17,13},1,handle)==Outcome::Accepted);
    auto* shard=registry.find(handle);std::uint32_t state=0x853c49e6U;
    for (unsigned step=0;step<1024;++step) {
        state=state*1664525U+1013904223U;const auto at=static_cast<std::size_t>(state%221U);
        state=state*1664525U+1013904223U;const auto choice=(state>>13)%4U;
        const std::array<Role,4> roles{Role::Empty,Role::Structural,Role::Product,Role::Cargo};
        const std::array<Material,4> materials{Material::Empty,Material::RedBrick,Material::Fire,Material::Sand};
        CHECK(shard->set_cell(at,{materials[choice],0,0,200},roles[choice],step+1)==Outcome::Accepted);
        exact(*shard);
    }
    CHECK(registry.finish_preparation(handle)==Outcome::Unsupported);exact(*shard);
}
void partial_commit_and_move() {
    Registry registry;Handle handle;CHECK(registry.prepare({19,21,8,8},1,handle)==Outcome::Accepted);
    auto* shard=registry.find(handle);
    for (std::size_t at=0;at<64;++at)
        CHECK(shard->set_cell(at,{Material::RedBrick,0,0,200},Role::Structural,1)==Outcome::Accepted);
    CHECK(registry.finish_preparation(handle)==Outcome::Accepted);
    CHECK(registry.reserve_physics(handle)==Outcome::Accepted);CHECK(registry.commit(handle)==Outcome::Accepted);exact(*shard);
    const std::array<std::uint32_t,3> actual{18,19,27};
    CHECK(registry.quarantine_partial_commit(handle,actual)==Outcome::Quarantined);exact(*shard);
    const Rect partial{2,2,2,2};CHECK(shard->local_occupied_bounds()==partial);
    Registry moved(std::move(registry));auto* moved_storage=moved.find(handle);exact(*moved_storage);
    Counts disposed;CHECK(moved.reset(2,2,disposed)==Outcome::Accepted);CHECK(disposed.total()==3);exact(*moved_storage);

    Registry storage;Handle another;CHECK(storage.prepare({0,0,4,4},1,another)==Outcome::Accepted);
    auto* original=storage.find(another);
    CHECK(original->set_cell(3,{Material::Wood,0,0,200},Role::Structural,1)==Outcome::Accepted);exact(*original);
    Shard transferred(std::move(*original));exact(*original);exact(transferred);
    Shard assigned;assigned=std::move(transferred);exact(transferred);exact(assigned);
}
void fragment_and_large_bounds() {
    Registry registry;Handle parent;CHECK(registry.prepare({10,20,9,5},5,parent)==Outcome::Accepted);
    auto* source=registry.find(parent);
    for (unsigned y=0;y<5;++y) for (unsigned x=0;x<9;++x) if (x<5||(x>6&&y<2))
        CHECK(source->set_cell(y*9+x,{Material::Wood,0,0,200},Role::Structural,5)==Outcome::Accepted);
    activate(registry,parent);exact(*source);Handle child;
    CHECK(registry.prepare_fragment(parent,5,child)==Outcome::Accepted);exact(*registry.find(child));
    CHECK(registry.reserve_physics(child)==Outcome::Accepted);
    CHECK(registry.commit_fragment(parent,child,5)==Outcome::Accepted);exact(*source);exact(*registry.find(child));

    Limits limits;limits.max_area=65536;limits.max_total_area=65536;
    for (const auto bounds:{Bounds{0,0,65535,1},Bounds{0,0,1,65535},Bounds{0,0,256,256}}) {
        Registry large(limits);Handle h;CHECK(large.prepare(bounds,1,h)==Outcome::Accepted);auto* s=large.find(h);
        CHECK(s->set_cell(0,{Material::Wood,0,0,200},Role::Structural,1)==Outcome::Accepted);
        activate(large,h);exact(*s);
        CHECK(s->set_cell(s->area()-1,{Material::Fire,10,0,200},Role::Product,1)==Outcome::Accepted);
        exact(*s);
        const Rect whole{0,0,bounds.width,bounds.height};CHECK(s->local_occupied_bounds()==whole);
    }
}
}
int main() {
    product_and_mass_frontiers();changing_sparse_population();partial_commit_and_move();fragment_and_large_bounds();
    std::printf("{\"test\":\"object_shard_exact_occupied_bounds\",\"checks\":%llu,\"failures\":%llu}\n",
        static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures));
    return failures?EXIT_FAILURE:EXIT_SUCCESS;
}
