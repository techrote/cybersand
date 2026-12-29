#pragma once
#include "cybersand/material.hpp"
#include "cybersand/megaflora_work_census.hpp"
#include <array>
#include <cstdint>
namespace cybersand::megaflora {
enum class Role : std::uint8_t { Anchor, Root, Stem, Branch, Twig, Foliage, Dead, Dormant };
// Anchor has no parent. Its bit3 records established growth; planners receive
// an Anchor with parent bits normalized to zero. Other roles use all three
// parent bits for the exact Moore neighbour that supports them.
inline constexpr std::array<int,8> kDx{0,1,1,1,0,-1,-1,-1};
inline constexpr std::array<int,8> kDy{-1,-1,0,1,1,1,0,-1};
[[nodiscard]] constexpr Role role(std::uint8_t b) noexcept { return static_cast<Role>(b&7U); }
[[nodiscard]] constexpr std::uint8_t parent(std::uint8_t b) noexcept { return (b>>3U)&7U; }
[[nodiscard]] constexpr std::uint8_t phase(std::uint8_t b) noexcept { return b>>6U; }
[[nodiscard]] constexpr std::uint8_t encode(Role r,unsigned p,unsigned f) noexcept {
 return static_cast<std::uint8_t>(static_cast<unsigned>(r)|((p&7U)<<3U)|((f&3U)<<6U));
}
[[nodiscard]] constexpr std::uint8_t direction(int dx,int dy) noexcept {
 // Exact Moore mapping; invalid offsets, including the centre, retain zero.
 if(dx< -1||dx>1||dy< -1||dy>1) return 0;
 constexpr std::array<std::uint8_t,9> directions{7,0,1,6,0,2,5,4,3};
 return directions[static_cast<std::size_t>((dy+1)*3+dx+1)];
}
[[nodiscard]] constexpr std::uint32_t hash(int x,int y,std::uint32_t salt=0) noexcept {
 auto h=static_cast<std::uint32_t>(x)*0x9e3779b9U^static_cast<std::uint32_t>(y)*0x85ebca6bU^salt;
 h^=h>>16U; h*=0x7feb352dU; h^=h>>15U; h*=0x846ca68bU; return h^(h>>16U);
}
[[nodiscard]] constexpr bool is_flora(Material m) noexcept {
 return static_cast<unsigned>(m)>=167U&&static_cast<unsigned>(m)<=197U;
}
// MEGAFLORA-002 uses the existing uint16 state_a carrier: low byte is finite
// nutrient credit; high byte is bounded developmental state, never fuel.
// This changes no Cell size, sidecar allocation, or serialized field width.
[[nodiscard]] constexpr std::uint8_t energy(std::uint16_t raw) noexcept {
 return static_cast<std::uint8_t>(raw & 255U);
}
[[nodiscard]] constexpr std::uint8_t development(std::uint16_t raw) noexcept {
 return static_cast<std::uint8_t>(raw >> 8U);
}
[[nodiscard]] constexpr std::uint16_t pack(unsigned credit,unsigned stage) noexcept {
 return static_cast<std::uint16_t>((credit & 255U) | ((stage & 255U) << 8U));
}
[[nodiscard]] constexpr bool is_woody(Material m) noexcept {
 return (m>=Material::BroadOak&&m<=Material::LatticeTree)||
        (m>=Material::GiantRedwood&&m<=Material::UmbrellaAcacia);
}
[[nodiscard]] constexpr bool is_colony(Material m) noexcept {
 return (m>=Material::MeadowGrass&&m<=Material::FloatingFern)||
        (m>=Material::FernBracken&&m<=Material::HangingEpiphyte);
}
[[nodiscard]] constexpr bool is_aquatic(Material m) noexcept {
 return m==Material::GiantKelp||m==Material::FloatingFern||m==Material::FanCoral||
        m==Material::WaterLily||m==Material::SpiralCoral;
}
[[nodiscard]] constexpr bool is_fungus(Material m) noexcept {
 return m==Material::MycoNetwork||m==Material::TowerFungus||
        m==Material::ShelfFungus||m==Material::PuffballColony;
}
// A conservative projection of the current planners, not persistent dormancy.
// These non-root roles have no buds for any local neighbourhood. A visit must
// still inspect visible hazards and its exact parent before it can do no work.
// Reclassification uses the live tuple each time; differentiation needs no
// side metadata or wake protocol. The planner property test guards this seam.
[[nodiscard]] constexpr bool has_terminal_growth_plan(
    Material m,std::uint8_t state,std::uint8_t extent) noexcept {
 if(!is_flora(m)) return false;
 const auto tissue=role(state);
 if(tissue==Role::Dead||tissue==Role::Dormant) return true;
 if(is_woody(m)) return phase(state)==3U&&
     (tissue==Role::Foliage||(tissue==Role::Branch&&extent==0U));
 return !is_colony(m)&&tissue==Role::Foliage;
}
struct Neighbour { Material material{Material::Empty}; std::uint8_t energy{},state{},development{}; };
struct Context {
 Material species{Material::Empty}; int x{},y{}; std::uint8_t energy{},state{};
 std::array<Neighbour,9> cells{};
 std::uint8_t development{};
 [[nodiscard]] const Neighbour& at(int dx,int dy) const noexcept {
  return cells[static_cast<std::size_t>((dy+1)*3+dx+1)];
 }
};
struct Bud {
 std::int8_t dx{},dy{}; Role role{Role::Stem};
 std::uint8_t phase{},weight{1}; Material species{Material::Empty};
 std::uint8_t development{};
 // Planner-declared remaining useful packet demand; never exceeds kernel cap.
 std::uint8_t max_packet{16};
};
struct Plan { std::array<Bud,4> buds{}; std::uint8_t count{}; bool aquatic{}; };
[[nodiscard]] constexpr unsigned soil_credit(Material m) noexcept {
 return m==Material::PackedEarth?64U:m==Material::RichLoam?96U:m==Material::Ash?16U:m==Material::NanoWaste?8U:0U;
}
[[nodiscard]] constexpr bool wet(Material m) noexcept { return m==Material::Water||m==Material::Brine; }
inline constexpr unsigned kContactHot=1U,kContactChemical=2U,kContactWet=4U,
    kContactInhibited=8U,kContactSupport=16U,kContactFlora=32U,kContactWoody=64U;
// One immutable byte for each possible material ID. This is executable data,
// never per-World or per-cell storage. It projects existing contact laws and
// descriptor state; depleted timber is still checked from the live tuple.
inline constexpr auto kContactFlags=[] {
 std::array<std::uint8_t,kMaterialCapacity> flags{};
 for(unsigned id=0;id<flags.size();++id) {
  const auto m=static_cast<Material>(id);
  const auto state=material_definition(m).state;
  flags[id]=static_cast<std::uint8_t>(
   ((m==Material::Fire||m==Material::Lava||m==Material::Spark||m==Material::MoltenGlass)?kContactHot:0U)|
   ((m==Material::Acid||m==Material::ToxicSludge)?kContactChemical:0U)|
   (wet(m)?kContactWet:0U)|(m==Material::InhibitorCell?kContactInhibited:0U)|
   ((!is_flora(m)&&m!=Material::Empty&&m!=Material::Dust&&
     (state==MaterialState::Solid||state==MaterialState::Powder))?kContactSupport:0U)|
   (is_flora(m)?kContactFlora:0U)|(is_woody(m)?kContactWoody:0U));
 }
 return flags;
}();
[[nodiscard]] constexpr unsigned contact_flags(Material m) noexcept {
 return kContactFlags[static_cast<std::uint16_t>(m)];
}
} // namespace cybersand::megaflora
