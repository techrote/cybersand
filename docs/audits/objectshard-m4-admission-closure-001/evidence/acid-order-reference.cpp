#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/object_shard_m4_mutable_adapter.hpp"
#include "cybersand/object_shard_contact.hpp"
#include "cybersand/object_shard_mutation.hpp"
#include "cybersand/material_lifecycle.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <limits>
#include <stdexcept>
#include <string_view>
#include <vector>
#include <thread>

// Test-only friend seam. These mutations execute real World APIs while command
// admission is paused, modelling an erroneous/stale external owner. Production
// callers have no mutable World access through Coordinator.
namespace cybersand::object_shard {
struct MutationJournalTestAccess {
    static void generations(MutationJournal& journal,std::uint64_t material,std::uint64_t topology) {
        journal.revision_=material;journal.topology_revision_=topology;
    }
};
struct CoordinatorTestAccess {
    static Bounds acid_scan_bounds(const Coordinator& coordinator) { return coordinator.config_.world_bounds; }
    static World& world(Coordinator& coordinator) { return *coordinator.world_; }
    static Registry& registry(Coordinator& coordinator) { return coordinator.registry_; }
    static BodyView* body(Coordinator& coordinator,Handle handle) { return coordinator.body(handle); }
    static std::span<const Exposure> exposures(const Coordinator& coordinator) { return coordinator.exposures_; }
    static std::uint64_t next_exposure(const Coordinator& coordinator) { return coordinator.next_exposure_; }
    static auto remove_exposure_capacity(Coordinator& coordinator) {
        decltype(coordinator.exposures_) previous;
        previous.swap(coordinator.exposures_);return previous;
    }
    static std::size_t ingress_fences(const Coordinator& coordinator) { return coordinator.ingress_fences_.size(); }
    static bool pocket_fenced(const Coordinator& coordinator,Handle handle,std::uint32_t cell) {
        return coordinator.pocket_fenced(handle,cell);
    }
    static void remove_ingress_history_capacity(Coordinator& coordinator) {
        decltype(coordinator.ingress_fences_) empty;
        coordinator.ingress_fences_.swap(empty);
    }
    static auto restrict_ingress_history_capacity(Coordinator& coordinator) {
        auto bounded=coordinator.ingress_fences_;
        bounded.swap(coordinator.ingress_fences_);return bounded;
    }
    template<class T> static void restore_ingress_history_capacity(Coordinator& coordinator,T& previous) {
        coordinator.ingress_fences_.swap(previous);
    }
    static auto remove_relocation_capacity(Coordinator& coordinator) {
        decltype(coordinator.relocations_) previous;
        previous.swap(coordinator.relocations_);
        return previous;
    }
    template<class T> static void restore_relocation_capacity(Coordinator& coordinator, T& previous) {
        coordinator.relocations_.swap(previous);
    }
};
}

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
std::uint64_t checks{}, failures{};
void check(bool pass, const char* description, int line) {
    ++checks;
    if (!pass) { ++failures; std::fprintf(stderr, "FAIL %d: %s\n", line, description); }
}
#define CHECK(expression) check((expression), #expression, __LINE__)

Payload empty() { return {Material::Empty, 0, 0, 200}; }
Config small_config() {
    Config config;
    config.scenario = 0;
    config.world_bounds = {0, 0, 128, 96};
    return config;
}
void make_supported(Coordinator& coordinator, std::int64_t x = 30, std::int64_t y = 30,
        Material material = Material::Wood, std::uint8_t burn = 0) {
    for (int row = 0; row < 3; ++row) for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + row,
            {material, static_cast<std::uint16_t>(170 + row * 3 + column), burn,
             static_cast<std::int16_t>(400 + row * 3 + column)}).outcome == Outcome::Accepted);
    for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + 3, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
}
void erase_support(Coordinator& coordinator, std::int64_t x = 30, std::int64_t y = 30) {
    for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + 3, empty()).outcome == Outcome::Accepted);
}
Result discover(Coordinator& coordinator) {
    Result result;
    // Initial discovery and a deliberately tiny budget can span many calls.
    // This is a work limit per call, never an implicit component-size limit.
    const auto maximum_attempts = 3 * coordinator.config().world_bounds.area() /
        coordinator.config().discovery_budget + 128;
    for (unsigned attempt = 0; attempt < maximum_attempts; ++attempt) {
        result = coordinator.prepare_next();
        if (result.outcome == Outcome::Accepted) return result;
        if (result.outcome != Outcome::Busy && result.outcome != Outcome::Anchored) break;
    }
    std::fprintf(stderr, "Discovery result: %s (%s)\n", outcome_name(result.outcome), result.detail);
    return result;
}
Acknowledgement ack_for(Coordinator& coordinator, AckKind kind) {
    const auto snapshot = coordinator.snapshot();
    const auto& promotion = snapshot.promotion;
    const auto* shard = coordinator.registry().find(promotion.shard);
    CHECK(promotion.present && shard != nullptr);
    if (!shard) return {};
    const auto& geometry = shard->geometry();
    return {promotion.shard, promotion.transaction, promotion.shard.generation,
        promotion.payload_digest, geometry.revision, geometry.mask_digest,
        geometry.shape_digest, kind, kind == AckKind::TerrainInstalled ? promotion.terrain : std::span<const TerrainReceipt>{}};
}
bool activate(Coordinator& coordinator, Handle expected) {
    for (const auto kind : {AckKind::PhysicsReserved, AckKind::TerrainInstalled, AckKind::BodyActivated}) {
        const auto ack = ack_for(coordinator, kind);
        CHECK(ack.shard == expected);
        const auto result = coordinator.acknowledge(ack);
        CHECK(result.outcome == Outcome::Accepted);
        if (result.outcome != Outcome::Accepted) return false;
    }
    CHECK(!coordinator.paused());
    const auto* shard = coordinator.registry().find(expected);
    CHECK(shard != nullptr && shard->phase() == Phase::Active && shard->owns_inventory());
    return shard != nullptr && shard->phase() == Phase::Active;
}
std::vector<PoseSample> next_poses(Coordinator& coordinator) {
    std::vector<PoseSample> poses;
    for (const auto& body : coordinator.snapshot().bodies) if (body.has_body) {
        poses.push_back(body.pose);
        ++poses.back().pose_serial;
    }
    return poses;
}
std::uint64_t world_population(Coordinator& coordinator, Material material) {
    return coordinator.world().quantity_ledger().material_cells[static_cast<std::uint8_t>(material)];
}
std::uint64_t owned_population(Coordinator& coordinator, Material material) {
    auto count = world_population(coordinator, material);
    for (const auto& shard : coordinator.registry().shards()) if (shard.owns_inventory())
        for (std::size_t at = 0; at < shard.area(); ++at)
            count += shard.occupied(at) && shard.payload(at).material == material;
    return count;
}
void check_population_balance(Coordinator& coordinator) {
    const auto& accounting = coordinator.accounting();
    auto actual = coordinator.world().quantity_ledger().material_cells;
    for (const auto& shard : coordinator.registry().shards()) if (shard.owns_inventory())
        for (std::size_t at = 0; at < shard.area(); ++at) if (shard.occupied(at))
            ++actual[static_cast<std::uint8_t>(shard.payload(at).material)];
    bool balanced = true;
    for (std::size_t index = 1; index < kQuantityMaterialSlots; ++index) {
        const auto expected = static_cast<std::int64_t>(accounting.setup_created[index]) +
            static_cast<std::int64_t>(accounting.authored_created[index]) -
            static_cast<std::int64_t>(accounting.authored_destroyed[index]) +
            accounting.world_tick_delta[index] + static_cast<std::int64_t>(accounting.created[index]) -
            static_cast<std::int64_t>(accounting.destroyed[index]) -
            static_cast<std::int64_t>(accounting.expired[index]) -
            static_cast<std::int64_t>(accounting.reset_disposed[index]);
        if (static_cast<std::int64_t>(actual[index]) != expected) {
            balanced = false;
            std::fprintf(stderr, "Population imbalance material %zu: actual %llu, accounted %lld\n", index,
                static_cast<unsigned long long>(actual[index]), static_cast<long long>(expected));
        }
    }
    CHECK(balanced);
}
Acknowledgement geometry_ack(Coordinator& coordinator, Handle handle, AckKind kind = AckKind::GeometryInstalled) {
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    for (const auto& body : coordinator.snapshot().bodies) if (body.shard == handle) {
        const auto& geometry = shard->geometry();
        return {handle, body.transaction, body.body_generation, shard->payload_digest(),
            geometry.revision, geometry.mask_digest, geometry.shape_digest, kind, {}};
    }
    CHECK(false);
    return {};
}
void install_geometry(Coordinator& coordinator) {
    std::vector<Handle> pending;
    for (const auto& body : coordinator.snapshot().bodies)
        if (body.geometry_pending) pending.push_back(body.shard);
    for (const auto handle : pending) {
        const auto* shard = coordinator.registry().find(handle);
        CHECK(shard != nullptr);
        const auto kind = shard->counts().structural == 0 ? AckKind::BodyRetired : AckKind::GeometryInstalled;
        CHECK(coordinator.acknowledge(geometry_ack(coordinator, handle, kind)).outcome == Outcome::Accepted);
    }
}
void sleeping_step(Coordinator& coordinator) {
    auto poses = next_poses(coordinator);
    for (auto& pose : poses) pose.sleeping = true;
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    install_geometry(coordinator);
}
TransferRequest transfer_request(Coordinator& coordinator, Handle handle, std::uint32_t cell,
        std::int64_t world_x, std::int64_t world_y, Payload expected) {
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr && cell < shard->area());
    for (const auto& body : coordinator.snapshot().bodies) if (body.shard == handle) {
        TransferRequest request{handle, coordinator.next_transaction(), body.body_generation,
            shard->geometry().revision, body.pose.pose_serial, cell, shard->schedule(cell).incarnation,
            world_x, world_y, expected};
        request.world_witness = coordinator.world_witness(world_x, world_y);
        return request;
    }
    CHECK(false);
    return {};
}
Handle single_wood(Coordinator& coordinator, int x, int y, std::uint8_t burn) {
    CHECK(coordinator.edit(x, y, {Material::Wood, 77, burn, 510}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome == Outcome::Accepted) CHECK(activate(coordinator, prepared.shard));
    return prepared.shard;
}
Handle open_pocket(Coordinator& coordinator, int clear_width = 1, int center = 31) {
    const int left = center - clear_width / 2 - 1, right = left + clear_width + 1;
    for (int x : {left, right})
        CHECK(coordinator.edit(x, 31, {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
    for (int x = left; x <= right; ++x)
        CHECK(coordinator.edit(x, 32, {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(center, 33, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(center, 33, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome == Outcome::Accepted) CHECK(activate(coordinator, prepared.shard));
    return prepared.shard;
}

void acid_contact_scan_preserves_row_major_source_debits() {
    namespace chemistry=material_lifecycle;
    for(const bool phased:{false,true})for(const bool horizontal:{false,true})for(const bool decoy_first:{false,true}) {
        WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=phased?SimulationBackend::PhasedInPlace:SimulationBackend::SerialInPlace;
        wc.worker_threads=phased?4U:1U;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
        wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World world(wc);const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
        Coordinator c(world,small_config());

        const std::int64_t x=horizontal?25:27,y=31;
        const auto dx=horizontal?1:0,dy=horizontal?0:1;
        const Payload wood{Material::Wood,71,0,900},wall{Material::Wall,0,0,200};
        const auto promote=[&](std::int64_t px,std::int64_t py) {
            CHECK(c.edit(px,py,wood).outcome==Outcome::Accepted);
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return Handle{};
            return prepared.shard;
        };
        Handle target{},decoy{};
        if(decoy_first) {decoy=promote(x+3*dx,y+3*dy);target=promote(x,y);}
        else {target=promote(x,y);decoy=promote(x+3*dx,y+3*dy);}
        if(!target.id || !decoy.id)return;
        // The decoy's contact envelope includes only the later source. An
        // incorrect per-body scan would let it debit that source before the
        // earlier source whenever the decoy occupies the first body slot.
        const std::array<std::array<std::int64_t,2>,2> sources{{{x-dx,y-dy},{x+dx,y+dy}}};
        for(const auto source:sources)for(int oy=-1;oy<=1;++oy)for(int ox=-1;ox<=1;++ox) {
            const auto px=source[0]+ox,py=source[1]+oy;
            if((!ox&&!oy) || (px==x&&py==y))continue;
            CHECK(c.edit(px,py,wall).outcome==Outcome::Accepted);
        }
        const auto scan=CoordinatorTestAccess::acid_scan_bounds(c);
        CHECK(scan.area()>0 && scan.area()<=c.config().world_bounds.area());
        for(const auto source:sources)
            CHECK(source[0]>=scan.x && source[1]>=scan.y && source[0]<scan.x+scan.width && source[1]<scan.y+scan.height);
        const auto step=[&] {
            auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
            if(c.accept_motion(poses).outcome!=Outcome::Accepted ||
                c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
            (void)world.tick();return c.after_owner_world_tick().outcome==Outcome::Accepted;
        };
        auto selected=world.completed_tick_index()+1;const auto end=selected+1024;
        for(;selected<end;++selected) {
            bool offered=true;
            for(const auto source:sources) {
                const auto offset=chemistry::kNeighbours[chemistry::random(selected,source[0],source[1],40)%8];
                offered=offered && chemistry::lane_due(selected,source[0],source[1],2,191) &&
                    source[0]+offset.x==x && source[1]+offset.y==y;
            }
            if(offered)break;
        }
        CHECK(selected<end);if(selected==end)return;
        while(world.completed_tick_index()+1<selected) {const auto progressed=step();CHECK(progressed);if(!progressed)return;}
        CHECK(c.edit(sources[0][0],sources[0][1],{Material::Acid,48,0,220}).outcome==Outcome::Accepted);
        CHECK(c.edit(sources[1][0],sources[1][1],{Material::Acid,72,0,330}).outcome==Outcome::Accepted);
        const auto authored=c.accounting().authored_destroyed;
        CHECK(step());CHECK(world.completed_tick_index()==selected);
        CHECK(c.inspect_world(sources[0][0],sources[0][1])==Payload(Material::Acid,24,0,220));
        CHECK(c.inspect_world(sources[1][0],sources[1][1])==Payload(Material::Acid,72,0,330));
        CHECK(owned_population(c,Material::Wood)==1 && owned_population(c,Material::Acid)==2);
        CHECK(c.registry().find(target)->counts().structural==0 && c.registry().find(decoy)->counts().structural==1);
        CHECK(c.accounting().destroyed[static_cast<unsigned>(Material::Wood)]==1 && c.accounting().authored_destroyed==authored);
        install_geometry(c);check_population_balance(c);
        std::uint64_t digest=1469598103934665603ULL;
        const auto word=[&](std::uint64_t value){for(unsigned i=0;i<8;++i){digest^=(value>>(i*8))&255U;digest*=1099511628211ULL;}};
        const auto payload=[&](Payload value){word(static_cast<unsigned>(value.material));word(value.state_a);word(value.state_b);word(static_cast<std::uint16_t>(value.temperature));};
        for(std::int64_t py=domain.y;py<domain.y+domain.height;++py)
            for(std::int64_t px=domain.x;px<domain.x+domain.width;++px)payload(c.inspect_world(px,py));
        for(const auto& shard:c.registry().shards())if(shard.owns_inventory()) {
            word(shard.handle().id);word(shard.handle().generation);word(shard.material_revision());word(shard.geometry().revision);
            word(shard.geometry().mask_digest);word(shard.geometry().shape_digest);
            for(std::size_t at=0;at<shard.area();++at){payload(shard.payload(at));word(static_cast<unsigned>(shard.role(at)));word(shard.schedule(at).incarnation);}
        }
        const auto& account=c.accounting();
        for(std::size_t at=1;at<kQuantityMaterialSlots;++at) {
            word(account.authored_created[at]);word(account.authored_destroyed[at]);word(account.destroyed[at]);
            word(account.promoted[at]);word(static_cast<std::uint64_t>(account.world_tick_delta[at]));
        }
        std::printf("ACID_ROW_MAJOR backend=%s axis=%s decoy_first=%s tick=%llu first_strength=%u later_strength=%u receipt_digest=%016llx\n",
            phased?"phased-wave":"serial",horizontal?"horizontal":"vertical",decoy_first?"true":"false",
            static_cast<unsigned long long>(selected),static_cast<unsigned>(c.inspect_world(sources[0][0],sources[0][1]).state_a),
            static_cast<unsigned>(c.inspect_world(sources[1][0],sources[1][1]).state_a),
            static_cast<unsigned long long>(digest));
    }
}


}
int main(){acid_contact_scan_preserves_row_major_source_debits();std::printf("ACID_ORDER_REFERENCE checks=%llu failures=%llu\n",static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures));return failures?1:0;}
