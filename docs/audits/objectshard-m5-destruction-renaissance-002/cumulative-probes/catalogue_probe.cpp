// Disposable interface compatibility probe. No World/native-law execution.
#include "cybersand/material.hpp"
#include "cybersand/material_capabilities.hpp"
#include "cybersand/material_audition.hpp"
#include "cybersand/liquid_policy_catalogue.hpp"
#include "cybersand/object_shard.hpp"
#include "cybersand/object_shard_microfragment.hpp"
#include "cybersand/paint_fill_planner.hpp"
#include "cybersand/quantity_ledger.hpp"
#include <array>
#include <cstdio>
#include <cstdlib>
#include <type_traits>

using namespace cybersand;
using namespace cybersand::object_shard;
namespace {
unsigned checks{}, failures{}, high_refused{}, valid_count{}, hard_count{};
void check(bool value, const char* text, int line) {
    ++checks;
    if (!value) { ++failures; std::fprintf(stderr,"FAIL %d: %s\n",line,text); }
}
#define CHECK(x) check((x), #x, __LINE__)
}
int main() {
    CHECK(sizeof(Material)==1);
    CHECK(sizeof(detail::PrecisionStorage)==8 && alignof(detail::PrecisionStorage)==8);
    CHECK(std::is_trivially_copyable_v<detail::PrecisionStorage>);
    CHECK(!valid_material(10) && !valid_material(256));
    CHECK(kQuantityMaterialSlots==256 && kMicrofragmentSlots==4 &&
        kMicrofragmentAtoms==64 && kMicrofragmentShapes==16);
    Registry registry; Handle handle;
    CHECK(registry.prepare({0,0,4,4},1,handle)==Outcome::Accepted);
    auto* shard=registry.find(handle);
    CHECK(shard!=nullptr);
    CHECK(shard->set_cell(5,{Material::RedBrick,0,0,200},Role::Structural,1)==Outcome::Accepted);
    const auto before=shard->payload_digest();
    QuantityLedgerSnapshot ledger;
    FragmentCapture capture; capture.bounds={0,0,1,1}; capture.component_digest=1;
    capture.atoms.push_back({0,0,{Material::RedBrick,0,0,200},Role::Structural,{1,2,1}});
    CHECK(microfragment_detail::eligible(capture));
    for (unsigned id=0;id<256;++id) {
        const auto material=static_cast<Material>(id);
        detail::PrecisionStorage cell;
        cell.set_material(material); cell.set_state_a(65530); cell.set_state_b(231); cell.set_epoch(203);
        CHECK(static_cast<unsigned>(cell.material_value())==id);
        CHECK(cell.state_a_value()==65530 && cell.state_b_value()==231 && cell.epoch_value()==203);
        CHECK(valid_material(id)==(id<kMaterialDefinitions.size() && id!=10));
        if (valid_material(id)) {
            ++valid_count; ledger.material_cells[id]=id+1;
            CHECK(ledger.material_cells[id]==id+1);
            if (material_capability_catalogue::hard_surface(id)) ++hard_count;
        }
        capture.atoms[0].payload.material=material;
        CHECK(microfragment_detail::eligible(capture)==(material==Material::RedBrick));
        if (id>=132 && valid_material(id)) {
            CHECK(!structural_material_supported(material));
            const auto outcome=shard->set_cell(5,{material,65530,231,-1234},Role::Structural,1);
            CHECK(outcome==Outcome::Unsupported);
            CHECK(shard->payload_digest()==before && shard->payload(5)==Payload({Material::RedBrick,0,0,200}));
            if (outcome==Outcome::Unsupported) ++high_refused;
        }
    }
    std::array<std::int32_t,9> sample{};
    sample[4]=static_cast<int>(kLastMaterial);
    const auto fill=paint_fill::plan(1,1,0,0,3,3,sample.data(),sample.size(),512,512,9);
    std::printf("{\"schema\":\"cybersand.m5.catalogue-interface-probe.v1\",\"checks\":%u,\"failures\":%u,"
        "\"definitions\":%zu,\"valid_ids\":%u,\"last_id\":%u,\"cell_bytes\":%zu,\"material_bytes\":%zu,"
        "\"census_slots\":%zu,\"audition_density_slots\":%zu,\"liquid_catalogue_descriptors\":%u,"
        "\"hard_capability_count\":%u,\"new_structural_ids_conservatively_refused\":%u,"
        "\"paint_fill_max_id\":%d,\"last_id_fill_accepted\":%s,\"last_id_fill_reason\":\"%s\",\"descriptors\":[",
        checks,failures,kMaterialDefinitions.size(),valid_count,static_cast<unsigned>(kLastMaterial),
        sizeof(detail::PrecisionStorage),sizeof(Material),kQuantityMaterialSlots,
        MaterialAuditionProfile{}.density.size(),liquid_policy_catalogue::kMaterialDescriptorCount,
        hard_count,high_refused,paint_fill::kMaxMaterialId,
        fill.outcome==paint_fill::Outcome::accepted?"true":"false",paint_fill::error(fill.outcome));
    for (std::size_t id=0;id<kMaterialDefinitions.size();++id) {
        const auto& d=kMaterialDefinitions[id];
        std::printf("%s[%zu,\"%.*s\",%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u]",
            id?",":"",id,static_cast<int>(d.name.size()),d.name.data(),static_cast<unsigned>(d.state),d.density,
            d.rgba[0],d.rgba[1],d.rgba[2],d.rgba[3],d.movable,d.valid,d.current_rule_available,
            static_cast<unsigned>(d.kernel),d.initial_state_a,d.initial_state_b,d.maximum_write_radius,
            static_cast<unsigned>(d.density_motion),d.accepts_density_exchange,
            static_cast<unsigned>(d.lateral_flow),d.viscosity_index);
    }
    std::puts("]}");
    return failures?EXIT_FAILURE:EXIT_SUCCESS;
}
