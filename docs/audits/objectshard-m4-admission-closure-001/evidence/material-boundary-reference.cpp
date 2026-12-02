#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/material_lifecycle.hpp"
#include <algorithm>
#include <cstdio>
#include <vector>

// Independent runtime-linked public-API control. No source is injected between
// World tick and owner completion, and no production chemistry law is changed.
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

void displacement_matrix() {
    for (const bool phased : {false,true})
        for (const auto material : {Material::Water,Material::Oil,Material::Sand,
                Material::Acid,Material::Lava,Material::Fire}) {
            WorldConfig wc;
            wc.backend=phased ? SimulationBackend::PhasedInPlace : SimulationBackend::SerialInPlace;
            wc.worker_threads=phased ? 4 : 1;
            World owner(wc);const RectI64 domain{0,0,128,96};
            owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
            owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
            Coordinator attached(owner,small_config());
            make_supported(attached);erase_support(attached);
            const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
            if (prepared.outcome!=Outcome::Accepted) continue;
            CHECK(activate(attached,prepared.shard));
            std::vector<Payload> expected;
            for (int row=0;row<3;++row) for (int column=0;column<3;++column) {
                const auto index=row*3+column;
                const auto state_b=material==Material::Water ?
                    index%(owner.config().water_experiment_policy.coherence_ticks()+1) : 73+index;
                const Payload payload{material,static_cast<std::uint16_t>(100+index),
                    static_cast<std::uint8_t>(state_b),static_cast<std::int16_t>(250+17*index)};
                CHECK(attached.edit(30+column,34+row,payload).outcome==Outcome::Accepted);
                CHECK(attached.inspect_world(30+column,34+row)==payload);
                expected.push_back(payload);
            }
            const auto tick=owner.completed_tick_index();
            const auto before=owner.quantity_ledger();
            const auto* shard=attached.registry().find(prepared.shard);CHECK(shard!=nullptr);
            if (!shard) continue;
            const auto payload_digest=shard->payload_digest();
            const auto geometry_revision=shard->geometry().revision;
            const auto relocated=attached.metrics().relocated_cells;
            auto poses=next_poses(attached);CHECK(poses.size()==1);
            if (poses.size()!=1) continue;
            poses[0].y+=1.5;
            CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
            const auto after=owner.quantity_ledger();
            CHECK(after.material_cells==before.material_cells);
            CHECK(after.water_visible==before.water_visible && after.water_overfill==before.water_overfill &&
                after.water_ballistic==before.water_ballistic);
            CHECK(attached.metrics().relocated_cells>=relocated+3);
            CHECK(owner.completed_tick_index()==tick && !owner.has_failed() && !attached.paused());
            CHECK(shard->payload_digest()==payload_digest && shard->geometry().revision==geometry_revision &&
                shard->applied_physics_revision()==geometry_revision && shard->counts().cargo==0);
            std::vector<Payload> observed;bool separated=true;
            for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
                const auto payload=attached.inspect_world(x,y);
                if (payload.material!=material) continue;
                observed.push_back(payload);separated=separated && owner.transient_obstacle_at(x,y)==0;
            }
            const auto order=[](const Payload& a,const Payload& b){return a.temperature<b.temperature;};
            std::sort(observed.begin(),observed.end(),order);std::sort(expected.begin(),expected.end(),order);
            CHECK(observed==expected && separated);
            CHECK(owned_population(attached,Material::Wood)==9 && world_population(attached,material)==9);
            check_population_balance(attached);
            if(material==Material::Water) {
                const auto policy_limit=owner.config().water_experiment_policy.coherence_ticks();
                CHECK(policy_limit<255);
                const auto unchanged=owner.quantity_ledger().material_cells;
                CHECK(attached.edit(70,40,{Material::Water,100,static_cast<std::uint8_t>(policy_limit+1),200}).outcome==Outcome::Unsupported);
                CHECK(attached.inspect_world(70,40).material==Material::Empty);
                CHECK(owner.quantity_ledger().material_cells==unchanged);
                check_population_balance(attached);
            }
            std::printf("MATERIAL_DISPLACEMENT backend=%s material=%u cells=%zu moved=%llu exact_tuple=true native_tick_unchanged=true\n",
                phased?"phased":"serial",static_cast<unsigned>(material),observed.size(),
                static_cast<unsigned long long>(attached.metrics().relocated_cells-relocated));
        }
}
void protected_reaction_matrix() {
    namespace chemistry=material_lifecycle;
    constexpr int x=31,y=31;
    for (const bool phased:{false,true}) for (const bool detached:{false,true})
        for (const auto source_material:{Material::Acid,Material::Lava,Material::Water}) {
            WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
            wc.backend=phased?SimulationBackend::PhasedInPlace:SimulationBackend::SerialInPlace;
            wc.worker_threads=phased?4U:1U;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
            wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
            World world(wc);const RectI64 domain{0,0,128,96};
            world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
            world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
            Coordinator c(world,small_config());
            const Payload target{source_material==Material::Water?Material::Wood:Material::Wall,71,0,900};
            const Payload wall{Material::Wall,0,0,200};
            CHECK(c.edit(x,y,target).outcome==Outcome::Accepted);
            Handle handle{};
            if(detached) {
                const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
                if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))continue;
                handle=prepared.shard;
                CHECK(c.inspect_world(x,y).material==Material::Empty);
                CHECK(world.transient_obstacle_at(x,y)>=Coordinator::kFirstMutableBodyId);
            }
            CHECK(c.edit(x,y-1,wall).outcome==Outcome::Accepted);
            for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)
                if((dx||dy) && !(dx==0 && dy==-1))
                    CHECK(c.edit(x+dx,y+1+dy,wall).outcome==Outcome::Accepted);
            const auto step=[&] {
                auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
                if(c.accept_motion(poses).outcome!=Outcome::Accepted || c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
                (void)world.tick();return c.after_owner_world_tick().outcome==Outcome::Accepted;
            };
            auto selected=world.completed_tick_index()+1;
            if(source_material!=Material::Water) {
                const bool acid=source_material==Material::Acid;
                const auto end=selected+512;
                for(;selected<end;++selected) {
                    const auto offset=chemistry::kNeighbours[chemistry::random(selected,x,y+1,acid?40:20)%8];
                    if(chemistry::lane_due(selected,x,y+1,acid?2:4,acid?191:190) && offset.x==0 && offset.y==-1)break;
                }
                CHECK(selected<end);if(selected==end)continue;
            }
            while(world.completed_tick_index()+1<selected)CHECK(step());
            const auto strength=static_cast<std::uint16_t>(source_material==Material::Acid?48:
                source_material==Material::Water?world.config().water_experiment_policy.maximum():0);
            const Payload source{source_material,strength,0,200};
            CHECK(c.edit(x,y+1,source).outcome==Outcome::Accepted);
            const auto before=world.quantity_ledger();
            const auto walls=owned_population(c,Material::Wall),wood=owned_population(c,Material::Wood);
            const auto destroyed=c.accounting().destroyed;
            CHECK(step());CHECK(world.completed_tick_index()==selected);
            Payload actual=c.inspect_world(x,y);
            if(detached) {
                const auto* shard=c.registry().find(handle);CHECK(shard!=nullptr);if(!shard)continue;
                const auto bounds=shard->bounds();
                actual=shard->payload(static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x));
            }
            CHECK(actual==target);
            CHECK(owned_population(c,Material::Wall)==walls && owned_population(c,Material::Wood)==wood);
            CHECK(world.quantity_ledger().material_cells==before.material_cells);
            CHECK(world.quantity_ledger().water_visible==before.water_visible &&
                world.quantity_ledger().water_overfill==before.water_overfill &&
                world.quantity_ledger().water_ballistic==before.water_ballistic);
            CHECK(c.accounting().destroyed==destroyed && c.accounting().external_ignitions==0);
            CHECK(world_population(c,source_material)==1);
            if(source_material==Material::Acid)CHECK(c.inspect_world(x,y+1)==source);
            CHECK(c.after_owner_world_tick().outcome==Outcome::Stale);
            check_population_balance(c);
            std::printf("PROTECTED_REACTION backend=%s ownership=%s source=%u target=%u tick=%llu target_tuple_unchanged=true source_quantity_unchanged=true\n",
                phased?"phased-wave":"serial",detached?"coherent":"native",static_cast<unsigned>(source_material),
                static_cast<unsigned>(target.material),static_cast<unsigned long long>(selected));
        }
}
}
int main() {
    displacement_matrix();protected_reaction_matrix();
    std::printf("MATERIAL_BOUNDARY_REFERENCE checks=%llu failures=%llu\n",
        static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures));
    return failures?1:0;
}
