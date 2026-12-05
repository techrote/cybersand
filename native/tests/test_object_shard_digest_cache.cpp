#include "cybersand/object_shard.hpp"
#include <array>
#include <cstdio>
#include <cstdlib>
#include <utility>
#include <vector>
namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
std::uint64_t checks{},failures{};
void check(bool okay,const char* expression,int line) {
    ++checks;if (!okay) {++failures;std::fprintf(stderr,"FAIL %d: %s\n",line,expression);}
}
#define CHECK(x) check((x),#x,__LINE__)
// Independent public-observation reader: canonical little-endian word bytes.
std::uint64_t reference(const Shard& shard) {
    std::vector<std::uint8_t> bytes;
    auto append=[&](std::uint64_t word) {
        for (unsigned byte=0;byte<8;++byte) bytes.push_back(static_cast<std::uint8_t>(word>>(8*byte)));
    };
    const auto b=shard.bounds();append(static_cast<std::uint64_t>(b.x));append(static_cast<std::uint64_t>(b.y));
    append(b.width);append(b.height);
    for (std::size_t at=0;at<shard.area();++at) {
        const auto p=shard.payload(at);const auto s=shard.schedule(at);
        append(static_cast<std::uint8_t>(p.material));append(p.state_a);append(p.state_b);
        append(static_cast<std::uint16_t>(p.temperature));append(static_cast<std::uint8_t>(shard.role(at)));
        append(s.incarnation);append(s.birth_tick);append(s.next_due_tick);
    }
    std::uint64_t digest=1469598103934665603ULL;
    for (auto byte:bytes) digest=(digest^byte)*1099511628211ULL;
    return digest;
}
void exact(const Shard& shard) {
    const auto expected=reference(shard);
    for (unsigned repeat=0;repeat<8;++repeat) CHECK(shard.payload_digest()==expected);
}
void activate(Registry& r,Handle h) {
    auto* s=r.find(h);CHECK(r.finish_preparation(h)==Outcome::Accepted);
    CHECK(r.reserve_physics(h)==Outcome::Accepted);CHECK(r.commit(h)==Outcome::Accepted);
    CHECK(r.advance(h,Phase::CommittedInactive,Phase::TerrainInstalled)==Outcome::Accepted);
    CHECK(r.advance(h,Phase::TerrainInstalled,Phase::MaskApplied)==Outcome::Accepted);
    CHECK(r.advance(h,Phase::MaskApplied,Phase::ReadyToActivate)==Outcome::Accepted);
    const auto& g=s->geometry();CHECK(s->acknowledge_geometry(g.revision,g.mask_digest,g.shape_digest)==Outcome::Accepted);
    CHECK(r.advance(h,Phase::ReadyToActivate,Phase::Active)==Outcome::Accepted);
}
void mutations_and_refusals() {
    Registry r;Handle h;CHECK(r.prepare({-39,13,8,8},31,h)==Outcome::Accepted);
    auto* s=r.find(h);exact(*s);auto digest=s->payload_digest();
    CHECK(s->set_cell(17,{Material::Wood,65535,211,-1234},Role::Structural,31)==Outcome::Accepted);
    CHECK(s->payload_digest()!=digest);exact(*s);
    const auto revision=s->material_revision();digest=s->payload_digest();
    CHECK(s->set_due(17,33)==Outcome::Accepted);
    CHECK(s->material_revision()==revision); // Revision-only cache is incorrect.
    CHECK(s->payload_digest()!=digest);exact(*s);digest=s->payload_digest();
    CHECK(s->set_due(17,33)==Outcome::Accepted);CHECK(s->payload_digest()==digest);
    CHECK(s->set_due(17,31)==Outcome::Stale);CHECK(s->payload_digest()==digest);
    CHECK(s->set_cell(64,{Material::Wood,0,0,200},Role::Structural,31)==Outcome::Unsupported);
    CHECK(s->payload_digest()==digest);exact(*s);
    CHECK(s->set_cell(17,s->payload(17),s->role(17),31)==Outcome::Accepted);CHECK(s->payload_digest()==digest);
    CHECK(s->set_cell(17,s->payload(17),s->role(17),31,true)==Outcome::Accepted);
    CHECK(s->payload_digest()!=digest);exact(*s);activate(r,h);exact(*s);
    for (unsigned n=0;n<96;++n) {
        const auto at=static_cast<std::size_t>((n*13)%64),tick=static_cast<std::uint64_t>(32+n);
        CHECK(s->set_cell(at,{Material::Wood,static_cast<std::uint16_t>(n*131),
            static_cast<std::uint8_t>(n),static_cast<std::int16_t>(-1200+n)},Role::Structural,tick)==Outcome::Accepted);
        exact(*s);CHECK(s->set_due(at,tick+2)==Outcome::Accepted);exact(*s);
    }
    for (std::size_t at=0;at<64;++at) {
        CHECK(s->set_cell(at,{Material::Empty,0,0,200},Role::Empty,200)==Outcome::Accepted);exact(*s);
    }
    CHECK(r.rebuild_geometry(h,200)==Outcome::Accepted);CHECK(r.retire(h)==Outcome::Accepted);
    CHECK(s->area()==0);exact(*s);
    Handle replacement;CHECK(r.prepare({81,-17,4,4},201,replacement)==Outcome::Accepted);
    CHECK(replacement.generation!=h.generation);exact(*r.find(replacement));
    auto* replaced=r.find(replacement);CHECK(r.cancel_precommit(replacement)==Outcome::Cancelled);exact(*replaced);
}
void partial_commit_and_reset() {
    Registry r;Handle h;CHECK(r.prepare({0,0,4,4},1,h)==Outcome::Accepted);auto* s=r.find(h);
    for (std::size_t at=0;at<16;++at) CHECK(s->set_cell(at,{Material::RedBrick,0,0,200},Role::Structural,1)==Outcome::Accepted);
    CHECK(r.finish_preparation(h)==Outcome::Accepted);CHECK(r.reserve_physics(h)==Outcome::Accepted);
    CHECK(r.commit(h)==Outcome::Accepted);exact(*s);const auto before=s->payload_digest();
    const std::array<std::uint32_t,3> actual{0,7,15};
    CHECK(r.quarantine_partial_commit(h,actual)==Outcome::Quarantined);
    CHECK(s->payload_digest()!=before);CHECK(s->counts().total()==3);exact(*s);
    Counts disposed;CHECK(r.reset(2,2,disposed)==Outcome::Accepted);CHECK(disposed.total()==3);exact(*s);
}
void fragment_clock_and_move() {
    Registry r;Handle parent;CHECK(r.prepare({10,20,9,5},5,parent)==Outcome::Accepted);auto* p=r.find(parent);
    for (std::size_t y=0;y<5;++y) for (std::size_t x=0;x<9;++x) if (x<5||(x>6&&y<2)) {
        const auto at=y*9+x;CHECK(p->set_cell(at,{Material::Wood,0,static_cast<std::uint8_t>(at),200},Role::Structural,5)==Outcome::Accepted);
        CHECK(p->set_due(at,70+at)==Outcome::Accepted);
    }
    activate(r,parent);exact(*p);Handle child;CHECK(r.prepare_fragment(parent,5,child)==Outcome::Accepted);
    auto* staged=r.find(child);CHECK(staged!=nullptr);exact(*staged);const auto before=p->payload_digest();
    CHECK(r.reserve_physics(child)==Outcome::Accepted);CHECK(r.commit_fragment(parent,child,5)==Outcome::Accepted);
    CHECK(p->payload_digest()!=before);exact(*p);exact(*staged);
    Registry moved(std::move(r));exact(*moved.find(parent));exact(*moved.find(child));
}
void moved_storage_observation() {
    Registry r;Handle h;CHECK(r.prepare({17,-4,4,4},1,h)==Outcome::Accepted);
    auto* original=r.find(h);
    CHECK(original->set_cell(3,{Material::Wood,0,0,200},Role::Structural,1)==Outcome::Accepted);
    exact(*original);
    // Public C++ move operations transfer vector storage. A read of the valid
    // moved-from value must hash its remaining bounds and empty carrier area,
    // rather than return the cached digest of material now in another object.
    Shard moved(std::move(*original));
    CHECK(original->area()==0);CHECK(moved.area()==16);exact(*original);exact(moved);
    Shard assigned;assigned=std::move(moved);
    CHECK(moved.area()==0);CHECK(assigned.area()==16);exact(moved);exact(assigned);
}
}
int main() {
    mutations_and_refusals();partial_commit_and_reset();fragment_clock_and_move();moved_storage_observation();
    std::printf("{\"test\":\"object_shard_exact_digest_cache\",\"checks\":%llu,\"failures\":%llu}\n",
        static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures));
    return failures?EXIT_FAILURE:EXIT_SUCCESS;
}
