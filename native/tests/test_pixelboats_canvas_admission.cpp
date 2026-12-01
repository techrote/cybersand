#include "cybersand/prepared_world.hpp"
#include "cybersand/workbench_authoring_patch.hpp"
#include "cybersand/workbench_canvas.hpp"

#include <array>
#include <iostream>
#include <memory>
#include <stdexcept>

namespace {
using namespace cybersand;
int checks=0;
void require(bool okay,const char* label) { ++checks; if (!okay) throw std::runtime_error(label); }
normalization::FinalSetupInput input_for(std::uint32_t width,std::uint32_t height) {
    normalization::FinalSetupInput input;
    input.mass_bits=8;
    input.setup.domain={0,0,width,height};
    input.cells={{8,height/2,Material::Water,255,0,input.ambient_temperature},
        {width-10,height/2,Material::Water,255,0,input.ambient_temperature},
        {width-1,height-1,Material::Wall,0,0,input.ambient_temperature}};
    return input;
}
}
int main() try {
    using namespace cybersand;
    constexpr std::array<std::array<std::uint32_t,2>,7> presets{{
        {512,512},{768,512},{2048,512},{1024,1024},{2048,1024},{4096,1024},{8192,1024}}};
    for (const auto& extent:presets) {
        const auto input=input_for(extent[0],extent[1]);
        const normalization::PreparationLimits limits{std::size_t{extent[0]}*extent[1],
            std::max(extent[0],extent[1])};
        const auto prepared=normalization::PreparedSetup::prepare(input,
            normalization::WaterQuantityRegime::WaveStored16,normalization::NormalizationOptIn::None,limits);
        require(std::holds_alternative<normalization::PreparedSetup>(prepared),"real setup normalization refused admitted canvas");
        require(std::get<normalization::PreparedSetup>(prepared).final_cells().size()==3,
            "far-edge tuples lost during normalization");
    }
    const auto input=input_for(8192,1024);
    require(std::holds_alternative<normalization::Refusal>(normalization::PreparedSetup::prepare(input,
        normalization::WaterQuantityRegime::WaveStored16,normalization::NormalizationOptIn::None)),
        "ordinary default preparation silently expanded beyond1024");
    const normalization::PreparationLimits limits{workbench_canvas::kMaximumCells,8192};
    require(std::holds_alternative<normalization::Refusal>(normalization::PreparedSetup::prepare(input_for(8192,2048),
        normalization::WaterQuantityRegime::WaveStored16,normalization::NormalizationOptIn::None,limits)),
        "over-area sparse setup bypassed finite canvas budget");
    require(std::holds_alternative<normalization::Refusal>(normalization::PreparedSetup::prepare(input_for(8193,1024),
        normalization::WaterQuantityRegime::WaveStored16,normalization::NormalizationOptIn::None,limits)),
        "over-side sparse setup bypassed finite canvas budget");
    auto config=std::make_unique<WorldConfig>();
    config->wave_flow.enabled=true;
    config->worker_threads=1;
    config->maximum_chunk_count=660;
    config->active_chunk_capacity=660;
    config->active_core_capacity=2640;
    config->backend=SimulationBackend::PhasedInPlace;
    auto candidate=PreparedWorldBuilder::prepare(*config,input,normalization::NormalizationOptIn::None,limits);
    require(std::holds_alternative<PreparedWorld>(candidate),"actual native principal candidate construction refused");
    auto world=std::get<PreparedWorld>(std::move(candidate)).take_world();
    require(world->chunk_count()==660,"principal finite reservation plus halo is incomplete");
    require(world->stored_material(8191,1023)==Material::Wall,"far corner authored material missing");
    auto patch_input=input;
    const std::array<workbench_authoring::Cell,1> patch{{{{8180,800},Material::Empty,Material::Concrete}}};
    require(workbench_authoring::stage(*world,patch_input,patch,{},workbench_authoring::Operation::Build).changed==1,
        "bounded structural authoring refused the principal far end");
    world->set_simulation_region(RectI64{0,0,8192,1024});
    const auto water=world->quantity_ledger().water_visible;
    (void)world->tick();
    require(world->completed_tick_index()==1 && !world->has_failed(),"principal initial active-core schedule refused");
    require(world->quantity_ledger().water_visible==water,"principal admission step lost Water");
    std::cout<<"PIXELBOATS_CANVAS_ADMISSION PASS checks="<<checks
        <<" presets=7 principal_native_ticks=1 width=8192 height=1024 chunks="<<world->chunk_count()
        <<" scope=construction_and_initial_schedule_not_voyage\n";
    return 0;
} catch (const std::exception& error) {
    std::cerr<<"PIXELBOATS_CANVAS_ADMISSION FAIL "<<error.what()<<'\n'; return 1;
}
