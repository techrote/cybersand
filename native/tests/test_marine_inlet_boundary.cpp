#include "cybersand/world.hpp"
#include <cstdio>
#include <stdexcept>

// 010B receiver admission: unsupported inlet velocity must preserve both
// reservoir and native custody. Original CP13 marine specimens stay unchanged.
namespace {
using namespace cybersand;
unsigned checks{};
void require(bool value,const char* why) {
    ++checks;
    if (!value) throw std::runtime_error(why);
}
void specimen(bool bulk) {
    WorldConfig config;
    auto words=LiquidSolverPolicy::default_request();
    words[21]=3;
    const auto decoded=LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
    require(decoded.accepted(),"PF configuration refused");
    config.liquid_solver_policy=*decoded.policy;
    config.pressure_bulk_transport=bulk;
    World world(config);
    const RectI64 region{0,0,64,64};
    world.reserve_region(region);
    world.set_simulation_region(region);
    world.configure_transient_obstacles(region);
    const auto limit=PressureFlowParameters::kFlowScale*(bulk?PressureFlowParameters::kBulkFlowCells:1);
    for (const auto flow : {limit+1,-limit-1,32767,-32768}) {
        const auto before=world.physical_state_hash();
        const auto ledger=world.quantity_ledger();
        const auto received=world.deposit_water_quantity(20,20,100,static_cast<std::int16_t>(flow));
        std::printf("INLET_OBSERVATION bulk=%u requested=%d admitted=%u stored_flow=%d\n",
            bulk?1U:0U,flow,received,world.pressure_cell(20,20).flow);
        require(received==0,"out-of-domain inlet quantity accepted");
        require(world.physical_state_hash()==before && world.quantity_ledger()==ledger,
            "inlet refusal changed native state or quantity ledger");
    }
    require(world.deposit_water_quantity(20,20,100,static_cast<std::int16_t>(limit))==100,
        "positive admitted boundary refused");
    require(world.pressure_cell(20,20).flow==limit,"admitted positive boundary changed");
    require(world.withdraw_water_quantity(20,20,100)==100,"admitted Water cannot return to reservoir");
    require(world.deposit_water_quantity(20,20,100,static_cast<std::int16_t>(-limit))==100,
        "negative admitted boundary refused");
    require(world.pressure_cell(20,20).flow==-limit,"admitted negative boundary changed");
    const auto bytes=world.save_physical_state();
    auto restored=World::restore_physical_state(config,bytes);
    require(restored->physical_state_hash()==world.physical_state_hash(),"admitted inlet is not persistable");
}
}
int main() {
    try {
        specimen(false);
        specimen(true);
        std::printf("{\"test\":\"marine_inlet_boundary\",\"checks\":%u,\"failures\":0}\n",checks);
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr,"FAIL after %u checks: %s\n",checks,error.what());
        return 1;
    }
}
