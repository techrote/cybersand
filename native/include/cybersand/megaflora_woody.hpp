#pragma once
#include "cybersand/megaflora.hpp"
#include <algorithm>

namespace cybersand::megaflora {
// Pure radius-one morphology. The existing state_a high byte carries a finite
// developmental extent, separately from its low-byte nutrient packet. World
// owns every paid write, support edge, source debit and wakeup. No tree object,
// unbounded recursion, allocation or distant geometry query is involved.
namespace woody_detail {
struct Traits {
    unsigned stem_units, vertical_stride, bole_radius, branch_extent;
    unsigned twig_extent, leaf_extent, root_extent, branch_interval, crown_phase;
};
[[nodiscard]] constexpr Traits traits(Material m) noexcept {
    switch(m) {
        case Material::SpireTree:      return {190,3, 7,64,12, 9, 88,17,1};
        case Material::BlueConifer:    return {172,1, 6,52, 8, 8, 72, 9,0};
        case Material::DrywoodTree:    return { 98,1, 7,49, 9, 5, 80,16,1};
        case Material::MangroveTree:   return {108,1, 7,66,10,10, 96,15,1};
        case Material::LatticeTree:    return {188,1, 3,43, 8, 5, 72,14,0};
        case Material::GiantRedwood:   return {222,3,14,76,14,10,112,15,1};
        case Material::BanyanTree:     return {164,1,10,92,12,12,112,12,1};
        case Material::WeepingWillow:  return {132,1, 8,70,22, 6, 88,12,1};
        case Material::UmbrellaAcacia: return {108,1, 7,99, 9, 8, 88, 8,2};
        default:                      return {142,1, 8,73,12,11, 88,12,1};
    }
}
[[nodiscard]] inline unsigned band(int coordinate,unsigned period) noexcept {
    const auto r=coordinate%static_cast<int>(period);
    return static_cast<unsigned>(r<0?r+static_cast<int>(period):r);
}
inline void append(Plan& p,int dx,int dy,Role kind,unsigned stage,
                   unsigned weight=1U,unsigned extent=0U) noexcept {
    if(p.count>=p.buds.size()||(dx==0&&dy==0)||dx< -1||dx>1||dy< -1||dy>1) return;
    for(unsigned i=0;i<p.count;++i)
        if(p.buds[i].dx==dx&&p.buds[i].dy==dy) return;
    auto& b=p.buds[p.count++];
    b.dx=static_cast<std::int8_t>(dx); b.dy=static_cast<std::int8_t>(dy);
    b.role=kind; b.phase=static_cast<std::uint8_t>(stage&3U);
    b.development=static_cast<std::uint8_t>(std::min(extent,255U));
    b.weight=static_cast<std::uint8_t>(
        ((kind==Role::Foliage||kind==Role::Branch)&&stage==3U&&extent==0U)?0U:weight);
}
[[nodiscard]] inline int outward(const Context& c) noexcept {
    int bearing=-kDx[parent(c.state)];
    if(bearing==0) {
        const auto& prior=c.at(kDx[parent(c.state)],kDy[parent(c.state)]);
        if(prior.material==c.species&&role(prior.state)!=Role::Anchor)
            bearing=-kDx[parent(prior.state)];
    }
    return bearing!=0?bearing:((hash(c.x,c.y,921U)&1U)!=0U?-1:1);
}
[[nodiscard]] inline bool whorl(const Context& c,unsigned interval,unsigned salt) noexcept {
    // A deterministic phase per height band removes equally spaced rungs.
    return band(c.y,interval)==hash(c.x,c.y/static_cast<int>(interval),salt)%interval;
}
[[nodiscard]] inline unsigned varied(unsigned value,const Context& c,unsigned salt) noexcept {
    const unsigned spread=std::max(1U,value/3U);
    return std::clamp(value-value/6U+hash(c.x,c.y,salt)%spread,1U,255U);
}
inline void roots(Plan& p,const Context& c,const Traits& t) noexcept {
    const unsigned stage=phase(c.state);
    if(stage>=3U) return;
    unsigned soil_neighbours=0U;
    for(unsigned i=0;i<c.cells.size();++i)
        if(i!=4U&&soil_credit(c.cells[i].material)!=0U) ++soil_neighbours;
    const auto root_bud=[&](int dx,int dy,unsigned child_stage,unsigned extent) {
        // Roots exploit a finite bed without eating its final local mineral
        // islands. Those islands remain real support, and removing them still
        // invalidates the ordinary exact-parent root graph.
        if(soil_credit(c.at(dx,dy).material)!=0U&&soil_neighbours<=2U) return;
        append(p,dx,dy,Role::Root,child_stage,0U,extent);
    };
    const unsigned n=c.development?c.development:t.root_extent/(stage+1U);
    if(n<=1U) { root_bud(0,1,3U,0U); return; }
    int side=outward(c);
    const bool lw=wet(c.at(-1,0).material)||wet(c.at(-1,1).material);
    const bool rw=wet(c.at(1,0).material)||wet(c.at(1,1).material);
    if(lw!=rw) side=lw?-1:1;
    const bool buttress=c.species==Material::MangroveTree||c.species==Material::BanyanTree;
    const bool spread=buttress||stage>0U||band(c.y,4U)==0U;
    root_bud(spread?side:0,1,stage,n-1U);
    // Every entered soil cell contributes only its existing finite credit.
    if(stage<2U&&whorl(c,stage==0U?7U:11U,932U))
        root_bud(-side,1,stage+1U,std::min(n,stage==0U?34U:16U));
    if(spread&&c.at(side,1).material!=Material::Empty&&soil_credit(c.at(side,1).material)==0U)
        root_bud(0,1,std::min(2U,stage+1U),std::min(n-1U,24U));
}
inline void canopy(Plan& p,const Context& c,const Traits& t) noexcept {
    if(phase(c.state)>=3U) return;
    const unsigned n=c.development?c.development:std::max(1U,(3U-phase(c.state))*t.leaf_extent/3U);
    const bool dry=c.species==Material::DrywoodTree;
    const bool narrow=c.species==Material::SpireTree||c.species==Material::GiantRedwood;
    const bool flat=c.species==Material::UmbrellaAcacia;
    const bool hanging=c.species==Material::WeepingWillow;
    const int side=outward(c);
    const unsigned next=n>1U?n-1U:0U,stage=next?0U:3U;
    if(dry&&n<t.leaf_extent/2U&&(hash(c.x,c.y,933U)&3U)!=0U) return;
    // Connected fronts form overlapping lobes, all through paid local writes.
    append(p,side,0,Role::Foliage,stage,2U,next);
    append(p,-side,0,Role::Foliage,stage,2U,next);
    const unsigned vertical=flat&&n>1U?n/2U-1U:next;
    if(!hanging||band(c.y,3U)==0U)
        append(p,0,-1,Role::Foliage,vertical?0U:3U,narrow?3U:1U,vertical);
    if(!narrow||band(c.x,3U)!=0U)
        append(p,0,1,Role::Foliage,vertical?0U:3U,hanging?3U:1U,vertical);
    else append(p,side,-1,Role::Foliage,stage,1U,next);
}
inline void cambium(Plan& p,const Context& c) noexcept {
    // Branch phase3/dev0 remains terminal. A positive extent is a bounded
    // radial sleeve; each child receives one less remaining paid layer.
    if(c.development==0U) return;
    append(p,-kDx[parent(c.state)],-kDy[parent(c.state)],Role::Branch,3U,
        c.development>1U?2U:0U,c.development-1U);
}
inline void twigs(Plan& p,const Context& c,const Traits& t) noexcept {
    const bool willow=c.species==Material::WeepingWillow;
    const bool dry=c.species==Material::DrywoodTree;
    const bool lattice=c.species==Material::LatticeTree;
    const int side=outward(c),dy=willow?1:-1;
    const unsigned n=c.development?c.development:std::max(1U,t.twig_extent*(4U-phase(c.state))/4U);
    if(n>1U) append(p,willow&&band(c.y,4U)!=0U?0:side,dy,Role::Twig,
        std::min<unsigned>(2U,phase(c.state)),8U,n-1U);
    if(!dry||(hash(c.x,c.y,923U)&3U)==0U) {
        const unsigned lobe=varied(t.leaf_extent,c,934U);
        if(n<=1U||whorl(c,lattice?7U:willow?5U:4U,935U)) {
            append(p,side,0,Role::Foliage,0U,3U,lobe);
            append(p,-side,dy,Role::Foliage,0U,3U,lobe);
            if(n<=1U) append(p,0,dy,Role::Foliage,0U,3U,lobe);
        }
    }
}
} // namespace woody_detail

[[nodiscard]] inline Plan woody_plan(const Context& c) noexcept {
    using namespace woody_detail;
    Plan p{};
    if(!is_woody(c.species)) return p;
    const auto t=traits(c.species); const auto kind=role(c.state);
    const unsigned stage=phase(c.state); const int side=outward(c);
    const bool conifer=c.species==Material::BlueConifer;
    const bool spire=c.species==Material::SpireTree||c.species==Material::GiantRedwood;
    const bool dry=c.species==Material::DrywoodTree;
    const bool mangrove=c.species==Material::MangroveTree;
    const bool banyan=c.species==Material::BanyanTree;
    const bool willow=c.species==Material::WeepingWillow;
    const bool acacia=c.species==Material::UmbrellaAcacia;
    const bool lattice=c.species==Material::LatticeTree;
    if(kind==Role::Dead||kind==Role::Dormant) return p;
    if(kind==Role::Anchor) {
        const unsigned height=varied(t.stem_units,c,936U+static_cast<unsigned>(c.species));
        append(p,0,-1,Role::Stem,0U,64U,height);
        append(p,0,1,Role::Root,0U,0U,t.root_extent);
        if(mangrove||banyan) {
            append(p,-1,-1,Role::Stem,0U,16U,height*3U/4U);
            append(p,1,-1,Role::Stem,0U,16U,height*3U/4U);
        } else {
            append(p,-1,1,Role::Root,0U,0U,t.root_extent);
            append(p,1,1,Role::Root,0U,0U,t.root_extent);
        }
        return p;
    }
    if(kind==Role::Root) { roots(p,c,t); return p; }
    if(kind==Role::Foliage) { canopy(p,c,t); return p; }
    if(kind==Role::Twig) { twigs(p,c,t); return p; }
    if(kind==Role::Branch&&stage==3U) { cambium(p,c); return p; }
    if(kind==Role::Stem) {
        // Zero-counter authored/legacy stems have one bounded remaining phase.
        // New stems convert to distal tissue before zero, so they never reset.
        const unsigned n=c.development?c.development:std::max(1U,t.stem_units*(4U-stage)/4U);
        const unsigned maturity=std::min(3U,(t.stem_units-std::min(n,t.stem_units))*4U/t.stem_units);
        const unsigned next=n-(band(c.y,t.vertical_stride)==0U?1U:0U);
        if(next==0U) {
            append(p,0,-1,Role::Twig,0U,8U,t.twig_extent);
            append(p,-1,-1,Role::Branch,1U,8U,t.branch_extent/2U);
            append(p,1,-1,Role::Branch,1U,8U,t.branch_extent/2U);
            return p;
        }
        int lean=0;
        if(dry&&band(c.y,7U)==0U) lean=(hash(c.x/8,c.y/13,937U)&1U)?1:-1;
        if((mangrove||banyan)&&stage==0U&&n>t.stem_units*3U/4U&&-kDx[parent(c.state)]!=0) lean=side;
        append(p,lean,-1,Role::Stem,maturity,64U,next);
        if(maturity>=t.crown_phase&&whorl(c,t.branch_interval,938U)) {
            unsigned extent=t.branch_extent;
            if(conifer||spire) extent=std::max(12U,t.branch_extent*std::min(n,t.stem_units)/t.stem_units);
            else if(acacia) extent=std::max(36U,extent*(4U-maturity)/2U);
            append(p,-1,-1,Role::Branch,0U,5U,varied(extent,c,939U));
            append(p,1,-1,Role::Branch,0U,5U,varied(extent,c,940U));
            if(mangrove&&maturity==1U) append(p,side,1,Role::Root,1U,0U,32U);
        } else {
            const unsigned radial=std::max(1U,t.bole_radius*std::min(n,t.stem_units)/t.stem_units);
            append(p,-1,0,Role::Branch,3U,2U,radial);
            append(p,1,0,Role::Branch,3U,2U,radial);
        }
        return p;
    }
    if(kind!=Role::Branch) return p;
    const unsigned initial=std::max(6U,t.branch_extent/(stage+1U));
    const unsigned n=c.development?c.development:initial;
    int dx=side,dy=-1;
    if(conifer) dy=stage==0U?(band(c.x,4U)==0U?1:0):-1;
    else if(spire) dy=band(c.x,3U)==0U?0:-1;
    else if(acacia) dy=stage==0U?(band(c.x,7U)==0U?-1:0):-1;
    else if(willow&&stage>=1U) dy=1;
    else if(mangrove||banyan) dy=band(c.x,4U)==0U?-1:0;
    else if(dry) dy=band(c.x,5U)==0U?0:-1;
    else if(lattice) dy=band(c.x,16U)<8U?-1:1;
    else dy=stage==0U?(band(c.x,3U)==0U?-1:0):-1;
    if(n<=1U) {
        append(p,dx,dy,Role::Twig,0U,8U,t.twig_extent);
        if(!dry) append(p,0,willow?1:-1,Role::Foliage,0U,3U,t.leaf_extent);
        return p;
    }
    append(p,dx,dy,Role::Branch,stage,16U,n-1U);
    if(stage<2U&&whorl(c,stage==0U?11U:13U,941U+stage)) {
        const unsigned secondary=std::max(8U,initial*(stage==0U?2U:1U)/3U);
        append(p,0,willow&&stage>0U?1:-1,Role::Branch,stage+1U,5U,varied(secondary,c,942U));
    } else if(!dry&&whorl(c,willow?6U:conifer?3U:7U,943U))
        append(p,0,willow?1:-1,Role::Twig,0U,3U,t.twig_extent);
    // Paid perpendicular sleeves taper from major limbs to distal branches.
    const unsigned girth=stage==0U?std::min(4U,1U+n/24U):stage==1U?1U:0U;
    if(girth>0U) {
        append(p,0,1,Role::Branch,3U,1U,girth-1U);
        append(p,0,-1,Role::Branch,3U,1U,girth-1U);
    }
    if((banyan||mangrove)&&stage==0U&&whorl(c,13U,944U)) append(p,0,1,Role::Root,1U,0U,32U);
    return p;
}

[[nodiscard]] inline std::array<std::uint8_t,4> woody_color(
    Material material,std::uint8_t energy,std::uint8_t state,int x,int y) noexcept {
    std::array<int,3> wood{108,74,43},leaf{69,149,57};
    switch(material) {
        case Material::SpireTree: wood={105,74,49}; leaf={113,167,71}; break;
        case Material::BlueConifer: wood={96,79,60}; leaf={47,130,116}; break;
        case Material::DrywoodTree: wood={146,112,72}; leaf={174,156,68}; break;
        case Material::MangroveTree: wood={114,77,43}; leaf={46,150,91}; break;
        case Material::LatticeTree: wood={70,105,151}; leaf={108,205,188}; break;
        case Material::GiantRedwood: wood={143,77,52}; leaf={45,122,73}; break;
        case Material::BanyanTree: wood={133,102,71}; leaf={70,159,78}; break;
        case Material::WeepingWillow: wood={116,94,61}; leaf={124,173,74}; break;
        case Material::UmbrellaAcacia: wood={119,84,49}; leaf={131,159,64}; break;
        default: break;
    }
    const auto tissue=role(state); auto rgb=tissue==Role::Foliage?leaf:wood;
    const int grain=static_cast<int>(hash(x,y,924U)%11U)-5;
    const int lobe=tissue==Role::Foliage?static_cast<int>(hash(x/7,y/5,945U)%27U)-13:
        static_cast<int>(hash(x/2,y/13,946U)%17U)-8;
    for(auto& channel:rgb) {
        if(tissue==Role::Root) channel=channel*3/4;
        if(tissue==Role::Twig) channel+=5;
        if(tissue==Role::Dead||tissue==Role::Dormant) channel=channel*2/3;
        if(tissue==Role::Foliage&&energy>0U) channel+=5;
        channel=std::clamp(channel+grain+lobe,0,255);
    }
    return {static_cast<std::uint8_t>(rgb[0]),static_cast<std::uint8_t>(rgb[1]),static_cast<std::uint8_t>(rgb[2]),255U};
}
} // namespace cybersand::megaflora
