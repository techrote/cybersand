#include "cybersand/material_rules.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <type_traits>
using namespace cybersand;
#include "projection-exact.inc"
static_assert(sizeof(Material) == 1);
static_assert(sizeof(RuleKernel) == 1);
static_assert(sizeof(kMaterialKernels) == 256);
static_assert(std::is_const_v<decltype(kMaterialKernels)>);
static_assert(kMaterialKernels[10] == RuleKernel::None);
static_assert(kMaterialKernels[198] == RuleKernel::None);
static_assert(kMaterialKernels[255] == RuleKernel::None);
int main() {
  std::size_t checks=0, valid=0, botanical=0, fallback=0;
  if (MaterialRules::descriptors().size()!=198) return 1;
  std::cout << "id,name,valid,kernel,descriptor_pointer_equal,projected_kernel_equal,reserved_fallback_equal\n";
  for (unsigned i=0;i!=256;++i) {
    const auto material=static_cast<Material>(i);
    const auto& compiled=MaterialRules::descriptor(material);
    const auto& inlined=material_definition(material);
    const auto projected=kMaterialKernels[i];
    const bool pointer_equal=&compiled==&inlined;
    const bool kernel_equal=compiled.kernel==projected;
    const bool reserved_expected=i==10 || i>=198;
    const bool reserved_equal=(&compiled==&material_definition(static_cast<Material>(10)))==reserved_expected;
    if (!pointer_equal || !kernel_equal || !reserved_equal) return 2;
    if (compiled.valid != valid_material(i)) return 3;
    if (reserved_expected && (compiled.valid || compiled.kernel!=RuleKernel::None)) return 4;
    checks+=4; valid+=compiled.valid; botanical+=compiled.kernel==RuleKernel::Megaflora; fallback+=reserved_expected;
    std::cout << i << ',' << compiled.name << ',' << compiled.valid << ',' << static_cast<unsigned>(compiled.kernel) << ',' << pointer_equal << ',' << kernel_equal << ',' << reserved_equal << '\n';
  }
  if (valid!=197 || botanical!=31 || fallback!=59) return 5;
  std::cerr << "PASS checks=" << checks+4 << " byte_entries=256 catalogue_slots=198 valid_slots=" << valid << " botanical=" << botanical << " invalid_fallback=" << fallback << '\n';
}
