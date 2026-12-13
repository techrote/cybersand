#include "cybersand/world.hpp"
#include "cybersand/material_mechanical_compat.hpp"
#include "cybersand/megaflora.hpp"
#include <cstdio>
#include <stdexcept>

// 010B additive Wave save compatibility. Original CP13 fixtures stay unchanged.
// This exercises the cumulative botanical state and derived mask reset range
// absent from the older donor's catalogue; it is not a botanical performance run.
namespace {
using namespace cybersand;
namespace mf = megaflora;
unsigned checks{};
void require(bool value, const char* why) {
    ++checks;
    if (!value) throw std::runtime_error(why);
}
struct Payload {
    Material material{};
    std::uint16_t state_a{};
    std::uint8_t state_b{};
    std::int16_t temperature{};
    bool operator==(const Payload&) const = default;
};
void continuation(bool wave) {
    WorldConfig config;
    config.worker_threads = 1;
    config.wave_flow.enabled = wave;
    config.wave_flow.substeps = 2;
    World source(config);
    const RectI64 domain{0,0,128,64};
    source.reserve_region(domain);
    source.reserve_temperature_region(domain);
    source.set_simulation_region(domain);
    source.configure_transient_obstacles(domain);
    if (wave) {
        source.enable_granular_arrival_witness(true);
        source.enable_transient_granular_wrenches(true);
        source.set(120,28,Material::Sand);
    }
    (void)source.tick();
    for (unsigned id=167; id<198; ++id) {
        const auto material=static_cast<Material>(id);
        const auto a=mf::pack(79,3);
        const auto b=mf::encode(mf::Role::Stem,4,0);
        require(a>255,"fixture omitted botanical high-byte state");
        require(source.set_cell_state(2+3*(id-167),10,material,a,b),"botanical authoring refused");
        source.set_temperature(2+3*(id-167),10,213);
    }
    if (wave) {
        require(source.stored_material(120,29)==Material::Sand,"actual arrival fixture did not fall");
        for (int x=119; x<=121; ++x)
            require(source.set_transient_obstacle(x,30,17),"actual body mask refused");
    }
    const auto before=source.physical_state_hash();
    const auto bytes=source.save_physical_state();
    require(source.physical_state_format_version()==(wave?6U:2U),"unrelated physical format changed");
    require(source.physical_state_hash()==before,"capture changed authoritative state");
    auto restored=World::restore_physical_state(config,bytes);
    require(restored->physical_state_hash()==before,"restored physical hash differs");
    require(restored->save_physical_state()==bytes,"canonical physical bytes differ");
    for (unsigned id=167; id<198; ++id) {
        const Payload expected{static_cast<Material>(id),mf::pack(79,3),mf::encode(mf::Role::Stem,4,0),213};
        require(material_mechanical::inspect_stored<Payload>(*restored,2+3*(id-167),10)==expected,
            "full botanical tuple narrowed on restore");
    }
    for (unsigned tick=0; tick<8; ++tick) {
        (void)source.tick();
        (void)restored->tick();
        require(source.physical_state_hash()==restored->physical_state_hash(),"cumulative resumed trajectory differs");
        require(source.quantity_ledger()==restored->quantity_ledger(),"cumulative resumed quantity differs");
        if (wave && tick==0) {
            require(source.transient_arrival_count(17)==1 && restored->transient_arrival_count(17)==1,
                "first resumed body contact lost preceding native arrival");
            source.clear_transient_contact_observations();
            restored->clear_transient_contact_observations();
            require(source.transient_arrival_count(17)==0 && restored->transient_arrival_count(17)==0,
                "restored mask failed to reconstruct observation reset range");
        }
    }
    std::printf("CUMULATIVE_CHECKPOINT wave=%u species=31 resumed_ticks=8 exact_payload=true exact_hash=true bytes=%zu\n",
        wave?1U:0U,bytes.size());
}
}
int main() {
    try {
        require(kMaterialDefinitions.size()==198,"cumulative catalogue slot count changed");
        require(sizeof(detail::PrecisionStorage)==8,"Cell storage size changed");
        continuation(false);
        continuation(true);
        std::printf("{\"test\":\"wave_cumulative_material_checkpoint\",\"checks\":%u,\"failures\":0}\n",checks);
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr,"FAIL after %u checks: %s\n",checks,error.what());
        return 1;
    }
}
