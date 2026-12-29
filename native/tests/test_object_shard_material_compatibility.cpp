// Actual native owner boundary: schema-5 authoring is not fragment admission.
#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/megaflora.hpp"
#include <cstdio>
#include <stdexcept>

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
namespace mm=material_mechanical;
namespace mf=megaflora;
unsigned checks{};
void require(bool ok,const char* what) {
    ++checks;
    if (!ok) throw std::runtime_error(what);
}
Config small() {
    Config c;
    c.scenario=0;
    c.world_bounds={0,0,128,96};
    return c;
}
void native_owner() {
    Coordinator c(small());
    const auto water=c.world().config().water_experiment_policy.maximum();
    unsigned authored=0;
    for (unsigned id=1; id<kMaterialDefinitions.size(); ++id) {
        if (!valid_material(static_cast<std::uint16_t>(id))) continue;
        const auto m=static_cast<Material>(id);
        const auto& d=material_definition(m);
        const bool flora=mf::is_flora(m);
        const auto a=static_cast<std::uint16_t>(flora?mf::pack(79,3):
            m==Material::Water?water:d.initial_state_a);
        const auto b=static_cast<std::uint8_t>(flora?mf::encode(mf::Role::Stem,4,0):d.initial_state_b);
        const Payload p{m,a,b,213};
        const auto x=8+static_cast<int>(id%32),y=8+static_cast<int>(id/32);
        const auto before=c.accounting().authored_created[id];
        const auto population=c.world().quantity_ledger().material_cells[id];
        require(c.edit(x,y,p).outcome==Outcome::Accepted,"catalogue native edit rejected");
        require(c.inspect_world(x,y)==p,"native owner tuple mismatch");
        require(c.accounting().authored_created[id]==before+1,"missing native authored credit");
        require(c.edit(x,y,p).outcome==Outcome::Accepted,"idempotent edit rejected");
        require(c.accounting().authored_created[id]==before+1,"duplicate native authored credit");
        require(c.world().quantity_ledger().material_cells[id]==population+1,"native population mismatch");
        if (flora) require(!mm::structural_capture_eligible(p),"stateful flora admitted to rigid capture");
        ++authored;
    }
    unsigned expected=0;
    for (std::size_t id=1;id<kMaterialDefinitions.size();++id) expected+=valid_material(static_cast<std::uint16_t>(id)) ? 1U : 0U;
    require(authored==expected && expected==327,"valid non-empty catalogue count");
    const Payload p{Material::BroadOak,mf::pack(79,3),mf::encode(mf::Role::Stem,4,0),213};
    require(c.edit(70,40,p).outcome==Outcome::Accepted,"flora high-byte initial");
    auto hotter=p;hotter.temperature=234;
    const auto ledger=c.accounting().authored_created;
    const auto destroyed=c.accounting().authored_destroyed;
    require(c.edit(70,40,hotter).outcome==Outcome::Accepted,"temperature-only native edit refused");
    require(c.inspect_world(70,40)==hotter,"temperature-only edit did not preserve state");
    for (const auto bad:{Payload{static_cast<Material>(10),0,0,200},
        Payload{Material::Wood,256,0,200},Payload{Material::Water,0,0,200},
        Payload{Material::Water,static_cast<std::uint16_t>(water+1),0,200}}) {
        require(c.edit(70,40,bad).outcome==Outcome::Unsupported,"invalid native tuple admitted");
        require(c.inspect_world(70,40)==hotter,"refused edit mutated World");
        require(c.accounting().authored_created==ledger&&c.accounting().authored_destroyed==destroyed,
            "refused edit changed authored ledger");
    }
    std::printf("NATIVE_OWNER authored=%u full-flora-state=31\n",authored);
}
void persisted_owner() {
    WorldConfig config;
    config.chunk_size=64;
    config.worker_threads=1;
    World w(config);
    const RectI64 region{0,0,64,64};
    w.reserve_region(region);
    w.reserve_temperature_region(region);
    w.set_simulation_region(region);
    // Initialize the exact owner, then author valid developmental tuples.
    (void)w.tick();
    for (unsigned id=167;id<198;++id) {
        const auto x=static_cast<int>(id-160);
        const auto m=static_cast<Material>(id);
        const auto a=mf::pack(79,3);
        const auto b=mf::encode(mf::Role::Stem,4,0);
        require(w.set_cell_state(x,10,m,a,b),"flora native set failed");
        w.set_temperature(x,10,213);
    }
    const auto bytes=w.save_physical_state();
    require(!bytes.empty(),"empty native physical save");
    auto restored=World::restore_physical_state(config,bytes);
    require(bool(restored),"native restore failed");
    require(restored->physical_state_hash()==w.physical_state_hash(),"native save/reopen physical hash");
    require(restored->save_physical_state()==bytes,"noncanonical native save/reopen");
    for (unsigned id=167;id<198;++id) {
        const auto x=static_cast<int>(id-160);
        const Payload p{static_cast<Material>(id),mf::pack(79,3),mf::encode(mf::Role::Stem,4,0),213};
        require(mm::inspect_stored<Payload>(*restored,x,10)==p,"restored developmental payload mismatch");
    }
    restored->configure_transient_obstacles(region);
    require(restored->set_transient_obstacle(7,10,1),"native mask setup");
    require(restored->get(7,10)==Material::Wall,"mask not visible");
    require(mm::inspect_stored<Payload>(*restored,7,10)==Payload{Material::BroadOak,mf::pack(79,3),mf::encode(mf::Role::Stem,4,0),213},
        "visible occupancy replaced stored material identity");
    std::puts("PERSISTED_OWNER species=31 mask=exact");
}
void wave_refusal() {
    WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
    wc.maximum_chunk_count=128;wc.worker_threads=1;wc.wave_flow.enabled=true;wc.wave_flow.substeps=2;
    World w(wc);
    const RectI64 domain{0,0,128,96};
    w.reserve_region({-32,-32,192,160});w.reserve_temperature_region({-32,-32,192,160});
    w.set_simulation_region(domain);w.configure_transient_obstacles(domain,true);(void)w.tick();
    Coordinator c(w,small());
    const auto mass=w.config().water_experiment_policy.maximum();
    const auto before=c.inspect_world(30,30);
    const auto ledger=c.accounting().authored_created;
    require(c.edit(30,30,{Material::Water,mass,1,321}).outcome==Outcome::Unsupported,
        "coherent Wave Water edit must refuse before setter");
    require(c.inspect_world(30,30)==before && c.accounting().authored_created==ledger,
        "Wave refusal mutated tuple or ledger");
    require(c.edit(30,30,{Material::Water,mass,0,213}).outcome==Outcome::Accepted,"valid Wave Water");
    require(c.inspect_world(30,30)==Payload{Material::Water,mass,0,213},"valid Wave Water payload");
}
}
int main() {
    try {
        native_owner();
        persisted_owner();
        wave_refusal();
        std::printf("{\"test\":\"object_shard_material_compatibility\",\"checks\":%u,\"failures\":0}\n",checks);
        return 0;
    } catch (const std::exception& e) {
        std::fprintf(stderr,"FAIL after %u checks: %s\n",checks,e.what());
        return 1;
    }
}
