#include "cybersand/material_mechanical_compat.hpp"
#include "cybersand/material_rules.hpp"
#include <cstdio>
#include <limits>

namespace {
using namespace cybersand;
namespace mm = material_mechanical;
struct Payload {
    Material material{};
    std::uint16_t state_a{};
    std::uint8_t state_b{};
    std::int16_t temperature{};
};
unsigned checks{}, failures{};
void check(bool okay, const char* expression, int line) {
    ++checks;
    if (!okay) { ++failures; std::fprintf(stderr,"FAIL %d: %s\n",line,expression); }
}
#define CHECK(x) check((x), #x, __LINE__)
}
int main() {
    CHECK(kMaterialDefinitions.size() == 310);
    CHECK(mm::metadata_complete());
    CHECK(sizeof(detail::PrecisionStorage) == 8);
    unsigned valid{}, liquids{}, gases{}, structural{}, cargo{}, product{}, flora{}, compact{};
    for (unsigned i=0; i<=std::numeric_limits<std::uint16_t>::max(); ++i) {
        const auto id=static_cast<std::uint16_t>(i);
        const auto d=mm::descriptor(id);
        CHECK(bool(d.definition) == valid_material(id));
        if (!d.definition) { CHECK(!d.liquid && !d.structural && !d.cargo && !d.product); continue; }
        ++valid;
        const auto m=static_cast<Material>(id);
        CHECK(d.definition == &material_definition(m));
        CHECK(d.hard_surface == material_capability_catalogue::hard_surface(static_cast<std::uint16_t>(m)));
        CHECK(d.granular_support == material_capability_catalogue::granular_support(static_cast<std::uint16_t>(m)));
        CHECK(bool(d.liquid) == (d.definition->state == MaterialState::Liquid));
        if (d.liquid) { ++liquids; CHECK(d.liquid->material_id==id && d.definition->name==d.liquid->name); }
        gases += d.definition->state == MaterialState::Gas;
        structural += d.structural; cargo += d.cargo; product += d.product; compact += d.compact_material;
        flora += id>=167 && id<=197;
        CHECK(mm::native_state_width(m, 65535) == (m==Material::Water || (id>=167 && id<=197)));
        CHECK(mm::native_state_width(m, 255));
        // Anything hard that stays where it is put can break loose, but for what grows and what copies.
        CHECK(d.structural == (MaterialRules::is_hard_surface(m) && !d.definition->movable &&
            d.definition->kernel!=RuleKernel::Megaflora && d.definition->kernel!=RuleKernel::Cloner));
        CHECK(mm::structural_capture_eligible(Payload{m,255,255,-1234}) == d.structural);
        CHECK(!mm::structural_capture_eligible(Payload{m,256,0,200}));
        CHECK(mm::native_return_eligible(Payload{m,255,255,-1234}) == (d.structural || d.cargo || d.product));
        CHECK(mm::native_return_eligible(Payload{m,256,0,200}) ==
              (m == Material::Stone || m == Material::Rust || m == Material::Ash ||
               m == Material::AlloyFilings || m == Material::Cullet));
        CHECK(!mm::native_return_eligible(Payload{m,310,0,200}));
        CHECK(mm::compact_atom_eligible(Payload{m,0,0,200}) == d.compact_material);
        CHECK(!mm::compact_atom_eligible(Payload{m,1,0,200}));
        CHECK(!mm::compact_atom_eligible(Payload{m,0,1,200}));
        CHECK(!mm::compact_atom_eligible(Payload{m,0,0,201}));
        // Real compact storage, not an emulated Cell. Preserve epoch separately.
        auto cell=detail::PrecisionStorage::for_material(m);
        for (std::uint16_t a : {std::uint16_t{0},std::uint16_t{255},std::uint16_t{256},std::uint16_t{65535}}) {
            const auto b=static_cast<std::uint8_t>(m==Material::Water ? cell.delay_mask() : 213);
            cell.set_state_a(a); cell.set_state_b(b); cell.set_epoch(239);
            CHECK(cell.material_value()==m && cell.state_a_value()==a && cell.state_b_value()==b && cell.epoch_value()==239);
        }
    }
    CHECK(valid==309 && liquids==16 && structural==210 && cargo==1 && product==8 && flora==31 && compact==1);
    CHECK(mm::descriptor(7).definition->density != mm::descriptor(43).definition->density);
    CHECK(mm::current_descriptor(mm::kDescriptorIdentity));
    auto stale=mm::kDescriptorIdentity; stale.slots=132; CHECK(!mm::current_descriptor(stale));
    stale=mm::kDescriptorIdentity; stale.catalogue[0]^=1; CHECK(!mm::current_descriptor(stale));
    stale=mm::kDescriptorIdentity; stale.liquid_matrix[31]^=1; CHECK(!mm::current_descriptor(stale));
    CHECK(mm::native_edit_eligible(Payload{Material::BroadOak,0xabcd,17,200},255,8,false,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Wood,256,0,200},255,8,false,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Water,0,0,200},255,8,false,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Water,256,0,200},255,8,false,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Water,128,9,200},255,8,false,false));
    CHECK(mm::native_edit_eligible(Payload{Material::Water,128,8,200},255,8,false,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Water,128,0,200},255,8,true,false));
    CHECK(!mm::native_edit_eligible(Payload{Material::Water,255,1,200},255,8,false,true));
    CHECK(mm::native_edit_eligible(Payload{Material::Water,255,0,200},255,8,true,true));
    std::printf("{\"test\":\"material_mechanical_descriptor\",\"checks\":%u,\"failures\":%u,\"valid\":%u,\"liquids\":%u,\"gases\":%u,\"structural\":%u,\"flora\":%u,\"compact_material\":%u}\n",checks,failures,valid,liquids,gases,structural,flora,compact);
    return failures ? 1 : 0;
}
