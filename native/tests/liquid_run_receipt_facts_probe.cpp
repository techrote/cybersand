#include "cybersand/prepared_world.hpp"
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string_view>
using namespace cybersand;
using namespace cybersand::setup;
void demand(bool b,const char* m) { if(!b)throw std::runtime_error(m); }
void dump(std::string_view name,const World& w,const SetupDescriptor& setup,bool normalized=false) {
    const auto facts=receipt::capture_native_facts(w,setup);
    const auto& q=w.quantity_ledger();
    demand(TransportPolicy::materials==81 && TransportPolicy::packed_size==39529,"transport schema changed");
    const auto request=w.liquid_solver_policy().envelope();
    demand(request.size()==67 && request[19]==15,"current liquid catalogue count differs");
    demand(w.completed_tick_index()==0 && w.physical_state_hash_version()==2,"fixture is not tick-zero v2");
    for(int y=0;y<8;++y)for(int x=0;x<8;++x) {
        const bool cell=normalized && x==2 && y==1;
        demand(w.stored_material(x,y)==(cell?Material::Water:Material::Empty),"fixture material tuple changed");
        demand(w.stored_state_a(x,y)==(cell?255:0) && w.stored_state_b(x,y)==0 && w.stored_temperature(x,y)==200,"fixture a/b/temperature tuple changed");
    }
    const auto& n=q.kinds[static_cast<std::size_t>(QuantityKind::SetupNormalization)];
    demand(q.baseline_water==(normalized?255U:0U) && q.water_visible==(normalized?255U:0U) && q.water_overfill==0 && n.produced==(normalized?127U:0U) && n.consumed==(normalized?127U:0U),"fixture quantity tuple changed");
    std::cout << "{\"name\":\""<<name<<"\",\"physical_hash\":"<<w.physical_state_hash()
        <<",\"hash_version\":"<<w.physical_state_hash_version()<<",\"payload_sha256\":\""<<Sha256::hex(facts.values().prepared_native_payload)
        <<"\",\"policy_sha256\":\""<<Sha256::hex(w.liquid_solver_policy().policy_hash())
        <<"\",\"checkpoint_sha256\":\""<<Sha256::hex(Sha256::of(w.save_physical_state()))
        <<"\",\"transport_materials\":"<<w.config().transport_policy.horizontal.size()
        <<",\"transport_words\":"<<TransportPolicy::packed_size<<",\"liquid_assignments\":"<<request[19]
        <<",\"liquid_request_words\":"<<request.size()<<",\"baseline_water\":"<<q.baseline_water
        <<",\"water_visible\":"<<q.water_visible<<",\"normalization_produced\":"<<n.produced
        <<",\"normalization_consumed\":"<<n.consumed<<",\"cells\":"<<(normalized?"[[2,1,3,255,0,200]]":"[]")<<"}\n";
}
int main() {
    try {
        SetupDescriptor setup;setup.seed=7;setup.domain={0,0,8,8};
        { auto w=std::make_unique<World>();dump("empty",*w,setup); }
        { auto w=std::make_unique<World>();w->set_simulation_region(RectI64{0,0,8,8});dump("selected",*w,setup); }
        { auto config=std::make_unique<WorldConfig>();auto words=LiquidSolverPolicy::default_request();words[21]=3;
          auto admitted=LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));demand(admitted.accepted(),"pressure fixture refused");
          config->liquid_solver_policy=*admitted.policy;auto w=std::make_unique<World>(*config);dump("pressure",*w,setup); }
        { normalization::FinalSetupInput input;input.setup=setup;input.cells={{1,1,Material::Water,127,0,200},{2,1,Material::Water,128,0,200}};
          auto config=std::make_unique<WorldConfig>();auto result=std::make_unique<PreparedWorldBuilder::Result>(PreparedWorldBuilder::prepare(*config,input,normalization::NormalizationOptIn::WaterNormalizeV1));
          demand(std::holds_alternative<PreparedWorld>(*result),"normalized fixture refused");dump("normalized",std::get<PreparedWorld>(*result).world(),setup,true); }
    }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}
}
