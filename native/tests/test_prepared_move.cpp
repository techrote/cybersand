#include "cybersand/prepared_world.hpp"

#include <algorithm>
#include <chrono>
#include <iostream>
#include <stdexcept>
#include <string_view>
#if defined(__linux__)
#include <sys/resource.h>
#endif

namespace {
using namespace cybersand;
using namespace cybersand::normalization;
int checks=0;
void check(bool value,const char* message) {
    ++checks;
    if (!value) throw std::runtime_error(message);
}
FinalSetupInput fixture() {
    FinalSetupInput input;
    input.setup.domain={0,0,64,64};
    input.setup.seed=37;
    input.cells={{20,22,Material::Water,255,0,200},
        {10,31,Material::Wall,0,0,200},
        {21,22,Material::Water,128,0,213},
        {8,12,Material::Empty,0,0,200},
        {7,12,Material::Empty,0,0,214},
        {22,22,Material::Water,100,0,215}};
    return input;
}
void same(const PreparedSetup& left,const PreparedSetup& right) {
    check(left.mass_bits()==right.mass_bits() && left.seed()==right.seed() &&
        left.ambient_temperature()==right.ambient_temperature(),"setup scalar metadata changed");
    check(left.setup_descriptor()==right.setup_descriptor(),"setup descriptor fields changed");
    check(left.setup_hash()==right.setup_hash(),"prepared setup identity changed");
    check(left.native_payload_hash()==right.native_payload_hash(),"native tuple payload identity changed");
    check(std::ranges::equal(left.final_cells(),right.final_cells()),"canonical tuples changed");
    check(left.normalization_receipt().has_value()==right.normalization_receipt().has_value(),
        "normalization receipt presence changed");
    if (left.normalization_receipt()) {
        const auto& a=*left.normalization_receipt();const auto& b=*right.normalization_receipt();
        check(a.receipt_hash()==b.receipt_hash() && a.totals()==b.totals(),"normalization receipt/totals changed");
        check(a.setup_before_hash()==b.setup_before_hash() && a.setup_after_hash()==b.setup_after_hash() &&
            a.payload_before_hash()==b.payload_before_hash() && a.payload_after_hash()==b.payload_after_hash(),
            "normalization before/after identities changed");
    }
}
void pair(FinalSetupInput input,WaterQuantityRegime regime,NormalizationOptIn opt,
          PreparationLimits limits={},bool expect_refusal=false) {
    const auto original=input.cells;
    auto movable=input;
    const auto* original_storage=movable.cells.data();
    auto retained=PreparedSetup::prepare(input,regime,opt,limits);
    auto moved=PreparedSetup::prepare(std::move(movable),regime,opt,limits);
    check(input.cells==original,"lvalue caller payload was mutated");
    check(retained.index()==moved.index(),"move path changed acceptance");
    check(std::holds_alternative<Refusal>(moved)==expect_refusal,"unexpected setup acceptance");
    if (const auto* refusal=std::get_if<Refusal>(&retained)) {
        const auto& other=std::get<Refusal>(moved);
        check(refusal->code==other.code && refusal->material==other.material && refusal->detail==other.detail,
            "move path changed refusal code/material/detail");
    } else {
        same(std::get<PreparedSetup>(retained),std::get<PreparedSetup>(moved));
        check(movable.cells.empty(),"exclusive construction payload was not consumed");
        if (opt==NormalizationOptIn::None)
            check(std::get<PreparedSetup>(moved).final_cells().data()==original_storage,
                "no-normalization ownership transfer allocated another tuple vector");
    }
}
void builder_pair(FinalSetupInput input,WorldConfig config,NormalizationOptIn opt,bool refused=false) {
    const auto source=input.cells;
    auto consumable=input;
    auto first=PreparedWorldBuilder::prepare(config,input,opt);
    auto second=PreparedWorldBuilder::prepare(config,std::move(consumable),opt);
    check(input.cells==source,"World builder mutated retained caller input");
    check(first.index()==second.index(),"World builder move changed acceptance");
    check(std::holds_alternative<ConstructionRefusal>(second)==refused,"unexpected World acceptance");
    if (const auto* a=std::get_if<ConstructionRefusal>(&first)) {
        const auto& b=std::get<ConstructionRefusal>(second);
        check(a->outcome_kind()==b.outcome_kind() && a->request_scope()==b.request_scope() &&
            a->request_hash()==b.request_hash() && a->failure_detail()==b.failure_detail(),
            "World refusal request identity changed");
        check(a->policy_refusal().has_value()==b.policy_refusal().has_value(),"World refusal kind changed");
        if (a->policy_refusal()) {
            const auto& x=*a->policy_refusal();const auto& y=*b.policy_refusal();
            check(x.code==y.code && x.material==y.material && x.detail==y.detail,"World refusal detail changed");
        }
        return;
    }
    auto& a=std::get<PreparedWorld>(first);auto& b=std::get<PreparedWorld>(second);
    same(a.setup(),b.setup());
    check(consumable.cells.empty(),"World builder did not consume disposable payload");
    check(a.world().physical_state_hash()==b.world().physical_state_hash(),"constructed physical state changed");
    auto wa=a.take_world();auto wb=b.take_world();
    wa->set_simulation_region(RectI64{0,0,64,64});wb->set_simulation_region(RectI64{0,0,64,64});
    for (int tick=0;tick<8;++tick) {
        (void)wa->tick();(void)wb->tick();
        check(wa->physical_state_hash()==wb->physical_state_hash(),"actual continuation differs after move preparation");
    }
}
int measure(bool consume) {
    const auto started=std::chrono::steady_clock::now();
    FinalSetupInput input;input.setup.domain={0,0,8192,1024};
    // A populated principal-canvas-sized construction payload. This benchmark
    // isolates tuple ownership and does not claim a vessel/world throughput.
    constexpr std::size_t count=3'525'000;
    input.cells.reserve(count);
    for (std::size_t i=0;i<count;++i)
        input.cells.push_back({static_cast<std::int64_t>(i%8192),static_cast<std::int64_t>(i/8192),Material::Wall,0,0,200});
    const PreparationLimits limits{8U*1024U*1024U,8192};
    auto result=consume ? PreparedSetup::prepare(std::move(input),WaterQuantityRegime::WaveStored16,NormalizationOptIn::None,limits)
        : PreparedSetup::prepare(input,WaterQuantityRegime::WaveStored16,NormalizationOptIn::None,limits);
    check(std::holds_alternative<PreparedSetup>(result),"populated memory witness refused");
    const auto& setup=std::get<PreparedSetup>(result);
    long peak_kib=0;
#if defined(__linux__)
    rusage usage{};getrusage(RUSAGE_SELF,&usage);peak_kib=usage.ru_maxrss;
#endif
    const auto elapsed=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-started).count();
    std::cout<<"PREPARED_MOVE_MEMORY mode="<<(consume?"consume":"retain")<<" cells="<<count
        <<" tuple_bytes="<<sizeof(FinalSetupCell)<<" input_cells_after="<<input.cells.size()
        <<" peak_rss_kib="<<peak_kib<<" elapsed_usec="<<elapsed
        <<" setup_sha256="<<Sha256::hex(setup.setup_hash())<<'\n';
    return 0;
}
}
int main(int argc,char** argv) try {
    if (argc==2 && std::string_view(argv[1])=="--measure-copy") return measure(false);
    if (argc==2 && std::string_view(argv[1])=="--measure-move") return measure(true);
    auto input=fixture();
    pair(input,WaterQuantityRegime::Fractional,NormalizationOptIn::None);
    pair(input,WaterQuantityRegime::WholeCell,NormalizationOptIn::WaterNormalizeV1);
    pair(input,WaterQuantityRegime::WholeCell,NormalizationOptIn::None,{},true);
    pair(input,WaterQuantityRegime::WaveStored16,NormalizationOptIn::None);
    input.setup.kind=setup::SetupKind::MicroScenario;
    input.setup.definition_schema=2;
    input.setup.coverage=setup::SetupCoverage::RegisteredDefinitionAndPayload;
    const std::array<std::uint8_t,3> identity{7,12,23};
    input.setup.definition_digest=Sha256::of(identity);
    pair(input,WaterQuantityRegime::WaveStored16,NormalizationOptIn::None);
    input.cells[0].state_a=600;
    pair(input,WaterQuantityRegime::WaveStored16,NormalizationOptIn::None);
    pair(input,WaterQuantityRegime::Fractional,NormalizationOptIn::None,{},true);
    for (int kind=0;kind<12;++kind) {
        input=fixture();
        if(kind==0) input.mass_bits=2;
        if(kind==1) input.setup.domain.width=8193;
        if(kind==2) input.cells.push_back(input.cells.front());
        if(kind==3) input.cells[0].x=-1;
        if(kind==4) input.cells[0].material=static_cast<Material>(65535);
        if(kind==5) input.cells[0].state_a=0;
        if(kind==6) input.cells[0].state_b=13;
        if(kind==7) input.cells[1].state_a=256;
        if(kind==8) input.cells[3].state_a=1;
        if(kind==9) input.cells[0].y=64;
        const auto regime=kind==10 ? static_cast<WaterQuantityRegime>(7) : WaterQuantityRegime::Fractional;
        const auto opt=kind==11 ? static_cast<NormalizationOptIn>(7) : NormalizationOptIn::None;
        pair(input,regime,opt,{},true);
    }
    pair(fixture(),WaterQuantityRegime::Fractional,NormalizationOptIn::None,{2,64},true);
    WorldConfig config;config.worker_threads=1;config.wave_flow.enabled=true;
    config.maximum_chunk_count=128;config.active_chunk_capacity=128;config.active_core_capacity=512;
    builder_pair(fixture(),config,NormalizationOptIn::None);
    input=fixture();input.cells.push_back(input.cells.front());
    builder_pair(input,config,NormalizationOptIn::None,true);
    input=fixture();input.mass_bits=7;
    builder_pair(input,config,NormalizationOptIn::None,true);
    config.wave_flow.enabled=false;
    builder_pair(fixture(),config,NormalizationOptIn::WaterNormalizeV1);
    std::cout<<"PREPARED_MOVE PASS checks="<<checks<<" actual_native_ticks=32\n";
    return 0;
} catch(const std::exception& error) {
    std::cerr<<"PREPARED_MOVE FAIL "<<error.what()<<'\n';return 1;
}
