#pragma once
#include "cybersand/material.hpp"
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
 for(std::uint8_t i=0;i<8;++i) if(kDx[i]==dx&&kDy[i]==dy) return i;
 return 0;
}
[[nodiscard]] constexpr std::uint32_t hash(int x,int y,std::uint32_t salt=0) noexcept {
 auto h=static_cast<std::uint32_t>(x)*0x9e3779b9U^static_cast<std::uint32_t>(y)*0x85ebca6bU^salt;
 h^=h>>16U; h*=0x7feb352dU; h^=h>>15U; h*=0x846ca68bU; return h^(h>>16U);
}
[[nodiscard]] constexpr bool is_flora(Material m) noexcept {
 return static_cast<unsigned>(m)>=167U&&static_cast<unsigned>(m)<=185U;
}
struct Neighbour { Material material{Material::Empty}; std::uint8_t energy{},state{}; };
struct Context {
 Material species{Material::Empty}; int x{},y{}; std::uint8_t energy{},state{};
 std::array<Neighbour,9> cells{};
 [[nodiscard]] const Neighbour& at(int dx,int dy) const noexcept {
  return cells[static_cast<std::size_t>((dy+1)*3+dx+1)];
 }
};
struct Bud {
 std::int8_t dx{},dy{}; Role role{Role::Stem};
 std::uint8_t phase{},weight{1}; Material species{Material::Empty};
};
struct Plan { std::array<Bud,4> buds{}; std::uint8_t count{}; bool aquatic{}; };
[[nodiscard]] constexpr unsigned soil_credit(Material m) noexcept {
 return m==Material::PackedEarth?64U:m==Material::Ash?16U:m==Material::NanoWaste?8U:0U;
}
[[nodiscard]] constexpr bool wet(Material m) noexcept { return m==Material::Water||m==Material::Brine; }
} // namespace cybersand::megaflora
