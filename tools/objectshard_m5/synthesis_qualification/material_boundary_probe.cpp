// Compile the current ObjectShard interface against either authenticated
// catalogue. This checks value/storage compatibility, not cumulative physics.
#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/object_shard_microfragment.hpp"
#include <array>
#include <iostream>

using namespace cybersand;
namespace os=object_shard;
namespace mm=material_mechanical;

static_assert(sizeof(Material)==1 && sizeof(detail::PrecisionStorage)==8);
static_assert(alignof(detail::PrecisionStorage)==8);
static_assert(os::OwnerReadback::kBodySlots==16 && os::Limits{}.compact_slots==4);
static_assert(os::kMicrofragmentAtoms==64 && os::kMicrofragmentShapes==16);
static_assert(os::Limits{}.compact_slots*os::kMicrofragmentAtoms==256);
static_assert(os::kMicrofragmentSlots==16 && os::kMicrofragmentTotalAtoms==1024 && os::kMicrofragmentTotalShapes==256);

struct FastWorld {
    mutable unsigned reads{};
    os::Payload stored_payload(std::int64_t,std::int64_t) const {
        ++reads;return {Material::Sand,42,3,-9};
    }
};
struct ScalarWorld {
    mutable unsigned reads{};
    Material stored_material(std::int64_t,std::int64_t) const {++reads;return Material::Sand;}
    std::uint16_t stored_state_a(std::int64_t,std::int64_t) const {++reads;return 42;}
    std::uint8_t stored_state_b(std::int64_t,std::int64_t) const {++reads;return 3;}
    std::int16_t stored_temperature(std::int64_t,std::int64_t) const {++reads;return -9;}
};

int main() {
    unsigned checks=0,failures=0;
    auto check=[&](bool ok){++checks;if(!ok)++failures;};
    constexpr std::array<unsigned,14> structural{1,7,31,40,43,57,58,62,63,64,66,70,71,72};
    check(mm::metadata_complete());check(!valid_material(10));
    auto stale=mm::kDescriptorIdentity;stale.catalogue[0]^=1;
    check(!mm::current_descriptor(stale));
    stale=mm::kDescriptorIdentity;++stale.slots;check(!mm::current_descriptor(stale));
    unsigned structural_count=0,compact_count=0,valid_count=0,wide_count=0;
    for(unsigned id=0;id<256;++id) {
        const auto m=static_cast<Material>(id);
        const bool expected_structural=std::find(structural.begin(),structural.end(),id)!=structural.end();
        check(os::structural_material_supported(m)==expected_structural);
        check(mm::descriptor(id).structural==expected_structural);
        structural_count+=expected_structural;
        check(mm::descriptor(id).compact_material==(id==43));
        compact_count+=mm::descriptor(id).compact_material;
        valid_count+=valid_material(id);
        wide_count+=mm::native_state_width(m,65535);
        for(const auto a:std::array<std::uint16_t,4>{0,255,256,65535})
            for(const auto b:std::array<std::uint8_t,2>{0,255})
                for(const auto t:std::array<std::int16_t,3>{-32768,200,32767}) {
                    os::Payload p{m,a,b,t};
                    check(mm::structural_capture_eligible(p)==(expected_structural&&a<=255));
                    check(mm::compact_atom_eligible(p)==(id==43&&a==0&&b==0&&t==200));
                    check(mm::native_return_eligible(p)==((expected_structural||id==2||id==4||id==6)&&a<=255));
                    detail::PrecisionStorage cell;
                    cell.set_material(m);cell.set_state_a(a);cell.set_state_b(b);cell.set_epoch(193);
                    check(cell.material_value()==m && cell.state_a_value()==a &&
                        cell.state_b_value()==b && cell.epoch_value()==193);
                }
    }
    FastWorld fast;ScalarWorld scalar;const os::Payload expected{Material::Sand,42,3,-9};
    check(mm::inspect_stored<os::Payload>(fast,1,2)==expected && fast.reads==1);
    check(mm::inspect_stored<os::Payload>(scalar,1,2)==expected && scalar.reads==4);
    std::cout<<"{\"ok\":"<<(failures?"false":"true")<<",\"checks\":"<<checks
        <<",\"failures\":"<<failures<<",\"descriptor_slots\":"<<mm::kDescriptorIdentity.slots
        <<",\"valid_materials\":"<<valid_count<<",\"structural_materials\":"<<structural_count
        <<",\"compact_materials\":"<<compact_count<<",\"wide_native_materials\":"<<wide_count
        <<",\"persistent_cell_bytes\":"<<sizeof(detail::PrecisionStorage)<<",\"descriptors\":[";
    for(unsigned id=0;id<kMaterialDefinitions.size();++id) {
        if(id)std::cout<<',';
        std::cout<<"{\"id\":"<<id<<",\"name\":\""<<kMaterialDefinitions[id].name
            <<"\",\"valid\":"<<(valid_material(id)?"true":"false")<<'}';
    }
    std::cout<<"]}\n";
    return failures?1:0;
}
