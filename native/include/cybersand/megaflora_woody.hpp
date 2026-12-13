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
        case Material::SpireTree:      return {190,3, 7,88,14,15, 88,17,1};
        case Material::BlueConifer:    return {172,1, 6,58,10,13, 72,11,0};
        case Material::DrywoodTree:    return { 98,1, 7,49, 9, 5, 80,16,1};
        case Material::MangroveTree:   return {132,1, 7,72,12,16, 96,15,1};
        case Material::LatticeTree:    return {188,1, 3,43, 8, 8, 72,14,0};
        case Material::GiantRedwood:   return {222,3,14,100,16,17,112,17,1};
        case Material::BanyanTree:     return {164,1,10,98,15,20,112,15,1};
        case Material::WeepingWillow:  return {148,1, 8,76,30,12, 88,14,1};
        case Material::UmbrellaAcacia: return {116,1, 7,99,11,13, 88,10,2};
        default:                      return {184,1,10,88,16,20, 96,17,1};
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
    if(kind==Role::Branch&&stage==3U)
        b.max_packet=static_cast<std::uint8_t>(std::min(16U,extent));
    else if(kind==Role::Foliage)
        b.max_packet=static_cast<std::uint8_t>(std::min(16U,2U*extent*(extent+1U)));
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
// Active boughs and twigs use seven extent bits and one inherited bearing bit.
// This retains a branch's handedness through several vertical cells. Stems,
// roots, foliage and phase-three cambium retain an unsigned full-byte extent.
[[nodiscard]] constexpr unsigned axis_pack(unsigned extent,int side) noexcept {
    return std::min(extent,127U)|(side>0?128U:0U);
}
[[nodiscard]] inline unsigned axis_extent(const Context& c,unsigned fallback) noexcept {
    return c.development==0U?std::min(fallback,127U):c.development&127U;
}
[[nodiscard]] inline int axis_side(const Context& c) noexcept {
    return c.development==0U?outward(c):(c.development&128U)!=0U?1:-1;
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
    if(!dry&&n<=2U&&hash(c.x,c.y,947U)%11U==0U) return;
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
    const bool upright=phase(c.state)==2U;
    const int side=axis_side(c),dy=willow&&!upright?1:-1;
    const unsigned n=axis_extent(c,std::max(1U,t.twig_extent*(4U-phase(c.state))/4U));
    int dx=side;
    if(upright) dx=band(c.y,7U)==0U?side:0;
    else if(willow) dx=band(c.y,6U)==0U?side:0;
    else if(c.species==Material::UmbrellaAcacia||c.species==Material::BlueConifer||
            c.species==Material::SpireTree||c.species==Material::GiantRedwood)
        dx=band(c.y,4U)==0U?side:0;
    else if(!dry&&!lattice) dx=band(c.y,3U)==0U?side:0;
    if(n>1U) append(p,dx,dy,Role::Twig,
        std::min<unsigned>(2U,phase(c.state)),8U,axis_pack(n-1U,side));
    if(!dry||(hash(c.x,c.y,923U)&3U)==0U) {
        const unsigned lobe=varied(t.leaf_extent,c,934U);
        if(n<=1U||((upright||willow||n<=t.twig_extent/2U)&&
                whorl(c,lattice?7U:6U,935U))) {
            append(p,side,0,Role::Foliage,0U,3U,lobe);
            append(p,-side,dy,Role::Foliage,0U,3U,lobe);
            if(n<=1U) append(p,0,dy,Role::Foliage,0U,3U,lobe);
        }
    }
}
inline void retain_canopy_children(Plan& p,const Context& c) noexcept {
    const auto kind=role(c.state);
    if(!(kind==Role::Stem||kind==Role::Twig||(kind==Role::Branch&&phase(c.state)<3U))) return;
    // Differentiating a leaf or twig changes its growth law, but its existing
    // exact children still depend on that cell. Retain their supply in spare
    // ports only; this cannot author an absent child or reset its development.
    const unsigned first=hash(c.x,c.y,949U)&7U;
    for(unsigned i=0;i<8U;++i) {
        const unsigned d=(first+i)&7U;
        const int dx=kDx[d],dy=kDy[d];
        if(d==parent(c.state)) continue;
        const auto& child=c.at(dx,dy); const auto child_role=role(child.state);
        if(child.material!=c.species||parent(child.state)!=direction(-dx,-dy)||
            child.development==0U||phase(child.state)>=3U||
            (child_role!=Role::Foliage&&child_role!=Role::Twig)) continue;
        bool declared=false;
        for(unsigned port=0;port<p.count;++port) {
            auto& bud=p.buds[port];
            if(bud.dx!=dx||bud.dy!=dy) continue;
            declared=true;
            // An existing exact child can occupy the correct port with an
            // older extent after differentiation. Continue that same organ;
            // never reset it to the replacement law's fresh counter.
            if(bud.role==child_role) {
                bud.phase=phase(child.state); bud.development=child.development;
                if(child_role==Role::Foliage)
                    bud.max_packet=static_cast<std::uint8_t>(
                        std::min(16U,2U*child.development*(child.development+1U)));
            }
            break;
        }
        if(declared||p.count>=p.buds.size()) continue;
        const auto previous=p.count;
        append(p,dx,dy,child_role,phase(child.state),1U,child.development);
        if(p.count>previous) p.buds[p.count-1U].max_packet=
            std::min<std::uint8_t>(8U,p.buds[p.count-1U].max_packet);
    }
}
} // namespace woody_detail

[[nodiscard]] inline Plan woody_generated_plan(const Context& c) noexcept {
    using namespace woody_detail;
    Plan p{};
    if(!is_woody(c.species)) return p;
    // Terminal and specialised organs do not need active-axis bearings or
    // species flags. Dispatch them before computing that unused work.
    const auto kind=role(c.state);
    const unsigned stage=phase(c.state);
    if(kind==Role::Dead||kind==Role::Dormant) return p;
    if(kind==Role::Branch&&stage==3U) { cambium(p,c); return p; }
    const auto t=traits(c.species);
    if(kind==Role::Root) { roots(p,c,t); return p; }
    if(kind==Role::Foliage) { canopy(p,c,t); return p; }
    if(kind==Role::Twig) { twigs(p,c,t); return p; }
    const int side=kind==Role::Branch?axis_side(c):outward(c);
    const bool conifer=c.species==Material::BlueConifer;
    const bool spire=c.species==Material::SpireTree||c.species==Material::GiantRedwood;
    const bool dry=c.species==Material::DrywoodTree;
    const bool mangrove=c.species==Material::MangroveTree;
    const bool banyan=c.species==Material::BanyanTree;
    const bool willow=c.species==Material::WeepingWillow;
    const bool acacia=c.species==Material::UmbrellaAcacia;
    const bool lattice=c.species==Material::LatticeTree;
    if(kind==Role::Anchor) {
        const unsigned height=varied(t.stem_units,c,936U+static_cast<unsigned>(c.species));
        append(p,0,-1,Role::Stem,0U,40U,height);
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
    if(kind==Role::Stem) {
        // Zero-counter authored/legacy stems have one bounded remaining phase.
        // New stems convert to distal tissue before zero, so they never reset.
        const unsigned n=c.development?c.development:std::max(1U,t.stem_units*(4U-stage)/4U);
        const unsigned maturity=std::min(3U,(t.stem_units-std::min(n,t.stem_units))*4U/t.stem_units);
        const unsigned next=n-(band(c.y,t.vertical_stride)==0U?1U:0U);
        if(next==0U) {
            const unsigned apex=willow?10U:acacia?5U:t.twig_extent*2U;
            const unsigned crown_arm=willow?t.branch_extent*3U/4U:acacia?t.branch_extent/2U:t.twig_extent+8U;
            append(p,0,-1,Role::Twig,2U,12U,axis_pack(apex,side));
            append(p,-1,-1,Role::Branch,willow||acacia?0U:1U,6U,axis_pack(crown_arm,-1));
            append(p,1,-1,Role::Branch,willow||acacia?0U:1U,6U,axis_pack(crown_arm,1));
            return p;
        }
        int lean=0;
        if(dry&&band(c.y,7U)==0U) lean=(hash(c.x/8,c.y/13,937U)&1U)?1:-1;
        if((mangrove||banyan)&&stage==0U&&n>t.stem_units*3U/4U&&-kDx[parent(c.state)]!=0) lean=side;
        append(p,lean,-1,Role::Stem,maturity,40U,next);
        if(maturity>=t.crown_phase&&whorl(c,t.branch_interval,938U)) {
            unsigned extent=t.branch_extent;
            if(conifer||spire) extent=std::max(12U,t.branch_extent*std::min(n,t.stem_units)/t.stem_units);
            else if(acacia) extent=std::max(36U,extent*(4U-maturity)/3U);
            else extent=std::max(18U,extent*(std::min(n,t.stem_units)+t.stem_units/4U)/t.stem_units);
            append(p,-1,-1,Role::Branch,0U,8U,axis_pack(varied(extent,c,939U),-1));
            append(p,1,-1,Role::Branch,0U,8U,axis_pack(varied(extent,c,940U),1));
        } else {
            const unsigned radial=std::max(1U,t.bole_radius*std::min(n,t.stem_units)/t.stem_units);
            append(p,-1,0,Role::Branch,3U,2U,radial);
            append(p,1,0,Role::Branch,3U,2U,radial);
        }
        return p;
    }
    if(kind!=Role::Branch) return p;
    const unsigned initial=std::max(6U,t.branch_extent/(stage+1U));
    const unsigned n=axis_extent(c,initial);
    if((banyan||mangrove)&&stage==2U) {
        // A descending, paid vascular shaft becomes an absorbing root only
        // when its immediate front reaches real finite substrate. Its above-
        // ground cells use ordinary bounded downstream packets, not soil credit.
        if(soil_credit(c.at(0,1).material)!=0U)
            append(p,0,1,Role::Root,1U,0U,t.root_extent/2U);
        else if(n>1U) append(p,0,1,Role::Branch,2U,12U,axis_pack(n-1U,side));
        append(p,-1,0,Role::Branch,3U,1U,n>32U?1U:0U);
        append(p,1,0,Role::Branch,3U,1U,n>32U?1U:0U);
        return p;
    }
    int dx=side,dy=-1;
    if(conifer||spire) {
        if(stage==0U) dy=band(c.x,conifer?5U:7U)==0U?(conifer?1:-1):0;
        else dx=band(c.y,3U)==0U?side:0;
    } else if(acacia) dy=band(c.x,stage==0U?9U:4U)==0U?-1:0;
    else if(willow&&stage>=1U) {dx=band(c.y,7U)==0U?side:0;dy=1;}
    else if(mangrove||banyan) {
        if(stage==0U) dy=band(c.x,6U)==0U?-1:0;
        else dx=band(c.y,4U)==0U?side:0;
    }
    else if(dry) dy=band(c.x,5U)==0U?0:-1;
    else if(lattice) dy=band(c.x,16U)<8U?-1:1;
    else if(stage==0U) {
        if(n>t.branch_extent*2U/3U) dx=band(c.y,3U)==0U?0:side;
        else dy=band(c.x,n>t.branch_extent/3U?3U:7U)==0U?-1:0;
    } else dx=band(c.y,stage==1U?3U:2U)==0U?side:0;
    if(n<=1U) {
        append(p,dx,dy,Role::Twig,0U,8U,axis_pack(t.twig_extent,side));
        if(!dry) append(p,0,willow?1:-1,Role::Foliage,0U,3U,t.leaf_extent);
        return p;
    }
    append(p,dx,dy,Role::Branch,stage,16U,axis_pack(n-1U,side));
    if(stage<2U&&!(stage==1U&&(banyan||mangrove))&&whorl(c,stage==0U?13U:17U,941U+stage)) {
        const unsigned secondary=std::max(8U,std::min(initial,n+12U)*(stage==0U?2U:1U)/3U);
        const int fork_side=hash(c.x,c.y,948U)%5U==0U?-side:side;
        append(p,dx==0?-fork_side:0,willow?1:-1,Role::Branch,stage+1U,7U,
            axis_pack(varied(secondary,c,942U),fork_side));
    } else if(!dry&&whorl(c,willow?9U:conifer?5U:11U,943U))
        append(p,dx==0?-side:0,willow?1:-1,Role::Twig,0U,4U,axis_pack(t.twig_extent,side));
    if((banyan||mangrove)&&stage==0U&&whorl(c,banyan?17U:23U,944U))
        append(p,0,1,Role::Branch,2U,5U,axis_pack(banyan?112U:88U,side));
    // Paid perpendicular sleeves taper from major limbs to distal branches.
    const unsigned girth=stage==0U?std::min(4U,1U+n/24U):stage==1U?1U:0U;
    if(girth>0U) {
        append(p,0,1,Role::Branch,3U,1U,girth-1U);
        append(p,0,-1,Role::Branch,3U,1U,girth-1U);
    }
    return p;
}

[[nodiscard]] inline Plan woody_plan(const Context& c) noexcept {
    auto plan=woody_generated_plan(c);
    if(is_woody(c.species)) woody_detail::retain_canopy_children(plan,c);
    return plan;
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
