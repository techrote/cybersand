#pragma once
#include "cybersand/megaflora.hpp"
namespace cybersand::megaflora {
namespace fungal_detail {
[[nodiscard]] constexpr int mod(int value,int period) noexcept {
    const int remainder=value%period; return remainder<0?remainder+period:remainder;
}
struct Builder {
    Plan plan;
    void add(int dx,int dy,Role tissue,unsigned phase_value,unsigned weight,
             unsigned development_value=0U,Material species=Material::Empty,
             unsigned packet_demand=16U) noexcept {
        if(plan.count>=plan.buds.size()||(dx==0&&dy==0)) return;
        for(unsigned i=0;i<plan.count;++i)
            if(plan.buds[i].dx==dx&&plan.buds[i].dy==dy) return;
        plan.buds[plan.count++]={static_cast<std::int8_t>(dx),static_cast<std::int8_t>(dy),
            tissue,static_cast<std::uint8_t>(phase_value&3U),static_cast<std::uint8_t>(weight),
            species,static_cast<std::uint8_t>(development_value),
            static_cast<std::uint8_t>(weight==0U?0U:packet_demand<16U?packet_demand:16U)};
    }
};
[[nodiscard]] constexpr bool substrate(Material material) noexcept {
    return soil_credit(material)!=0U||material==Material::Wood||material==Material::OakTimber||
        material==Material::CharredTimber||material==Material::Driftwood||
        material==Material::Mycelium||is_flora(material);
}
// Paid catchments: phase 1 is a finite descending feeder, phase 2 a bounded
// lateral runner. Myco phase 0 alone follows an entire continuous fertile bank.
inline void roots(Builder& b,const Context& c,int heading,bool colony) noexcept {
    const unsigned f=phase(c.state),d=c.development;
    if(f==1U) {if(d!=0U)b.add(0,1,Role::Root,1,2,d-1U);return;}
    const auto variation=hash(c.x,c.y,0x4d59434fU);
    const int feeder_position=static_cast<int>(hash(c.x/8,0,0x524f4f54U)%5U)+1;
    if(mod(c.x,8)==feeder_position)b.add(0,1,Role::Root,1,3,8U+(variation%17U));
    if(colony&&f==0U) {
        const int fruit_position=4+static_cast<int>(hash(c.x/32,0,0x46525549U)%25U);
        const auto& above=c.at(0,-1);
        if(mod(c.x,32)==fruit_position&&(above.material==Material::Empty||
            (above.material==Material::TowerFungus&&parent(above.state)==4U)))
            b.add(0,-1,Role::Stem,(variation>>4U)&3U,16,36U+(variation%61U),Material::TowerFungus);
    }
    if(f==2U&&d==0U)return;
    const unsigned next=f==2U?d-1U:0U;
    if(substrate(c.at(heading,0).material)||substrate(c.at(heading,1).material))
        b.add(heading,0,Role::Root,f,4,next);
    else if(substrate(c.at(heading,-1).material))b.add(heading,-1,Role::Root,f,4,next);
}
// A finite integer parabola carries the umbrella's upper surface. Each surface
// cell pays for its downward flesh strip; the rim terminates even with excess
// feed. Development is geometry, never fuel, and no neighbourhood is searched.
inline void cap(Builder& b,const Context& c,int heading,unsigned radius,
                unsigned depth,bool round) noexcept {
    const unsigned d=c.development;
    if(d>radius)return;
    const unsigned drop=d*d*depth/(radius*radius),next=d+1U;
    const unsigned next_drop=next*next*depth/(radius*radius);
    if(d<radius)b.add(heading,static_cast<int>(next_drop-drop),Role::Branch,phase(c.state),20,next);
    else b.add(heading,1,Role::Foliage,2,0);
    unsigned flesh=depth>drop?depth-drop:1U;
    if(round)flesh=2U*flesh+1U;
    b.add(0,1,Role::Twig,0,8,flesh,Material::Empty,flesh);
    if((hash(c.x,c.y,0x43415053U)&15U)==0U)b.add(0,-1,Role::Foliage,2,0);
}
[[nodiscard]] constexpr bool deadwood_habitat(Material material) noexcept {
    return material==Material::Wood||material==Material::CharredTimber||
        material==Material::Driftwood||soil_credit(material)!=0U;
}
// A Shelf runner carries host side in the development high bit and remaining
// 0..127 vertical extent below it. Paid inward roots enter finite wood residue;
// outward caps attach to the exact runner that grew them.
inline void shelf_surface(Builder& b,const Context& c) noexcept {
    const unsigned remaining=c.development&127U,side_bit=c.development&128U;
    const int host_side=side_bit!=0U?1:-1;
    const auto& above=c.at(0,-1);
    const bool own_above=above.material==Material::ShelfFungus&&role(above.state)==Role::Root&&
        phase(above.state)==3U&&parent(above.state)==4U;
    if(remaining>0U&&(deadwood_habitat(c.at(host_side,-1).material)||own_above))
        b.add(0,-1,Role::Root,3,4,side_bit|(remaining-1U));
    const auto& inward=c.at(host_side,0);
    if(deadwood_habitat(inward.material)||(inward.material==Material::ShelfFungus&&
        role(inward.state)==Role::Root&&parent(inward.state)==direction(-host_side,0)))
        b.add(host_side,0,Role::Root,2,3,12U);
    if(remaining%19U==3U)
        b.add(-host_side,0,Role::Branch,(hash(c.x,c.y,194U)>>3U)&3U,16,1U);
}
inline void anchor_roots(Builder& b,unsigned reach,Material species=Material::Empty) noexcept {
    b.add(-1,1,Role::Root,2,3,reach,species);
    b.add(1,1,Role::Root,2,3,reach,species);
}
} // namespace fungal_detail
// Radius-one development; roles/parents remain compact and the existing
// carrier's high byte holds bounded progress. World owns all resource debit,
// admission, support, Water movement and scheduler sleep.
[[nodiscard]] inline Plan fungal_plan(const Context& c) noexcept {
    using namespace fungal_detail;
    Builder b;b.plan.aquatic=is_aquatic(c.species);
    const auto r=role(c.state);const unsigned f=phase(c.state),d=c.development;
    const int px=kDx[parent(c.state)],py=kDy[parent(c.state)];
    const int heading=px==0?((hash(c.x,c.y,180U)&1U)?1:-1):-px;
    const auto variation=hash(c.x,c.y,static_cast<unsigned>(c.species)*17U);
    if(r==Role::Dead||r==Role::Dormant||r==Role::Foliage)return b.plan;
    if(r==Role::Root) {
        if(c.species==Material::ShelfFungus&&f==3U)shelf_surface(b,c);
        else roots(b,c,heading,c.species==Material::MycoNetwork);
        return b.plan;
    }
    switch(c.species) {
    case Material::MycoNetwork:
        if(r==Role::Anchor) {
            b.add(-1,1,Role::Root,0,4,0);b.add(1,1,Role::Root,0,4,0);
            b.add(0,1,Role::Root,1,2,16);
            b.add(0,-1,Role::Stem,(variation>>3U)&3U,16,48U+(variation%81U),Material::TowerFungus);
        }
        break;
    case Material::TowerFungus:case Material::PuffballColony:case Material::ShelfFungus: {
        const bool puff=c.species==Material::PuffballColony,shelf=c.species==Material::ShelfFungus;
        if(r==Role::Anchor) {
            anchor_roots(b,48U+(variation%65U),Material::MycoNetwork);
            const unsigned form=(variation>>4U)&3U;
            const unsigned height=shelf?2U:puff?24U+form*8U+(variation%7U):
                form==3U?160U+(variation%48U):form==2U?112U+(variation%49U):48U+(variation%65U);
            b.add(0,-1,Role::Stem,form,24,height);
        } else if(r==Role::Stem) {
            if(d==0U) {
                b.add(-1,0,Role::Branch,f,16,1);b.add(1,0,Role::Branch,f,16,1);
                const bool left_host=deadwood_habitat(c.at(-1,-1).material);
                const bool right_host=deadwood_habitat(c.at(1,-1).material);
                if(shelf&&(left_host||right_host))
                    b.add(0,-1,Role::Root,3,4,(left_host?0U:128U)|(96U+(variation%32U)));
                else b.add(0,-1,Role::Foliage,2,0);
            } else {
                // Monumental Towers spend two paid vertical cells per counter
                // unit, extending a bounded byte to 320–414 cells. This changes
                // development cadence only: neither cell is free.
                const unsigned next=d-((!puff&&!shelf&&f==3U&&(c.y&1)!=0)?0U:1U);
                b.add(0,-1,Role::Stem,f,28,next);
                b.add(-1,0,Role::Twig,1,2,1U+f,Material::Empty,1U+f);
                b.add(1,0,Role::Twig,1,2,1U+f,Material::Empty,1U+f);
            }
        } else if(r==Role::Branch) {
            cap(b,c,heading,shelf?16U+f*8U:puff?16U+f*8U:20U+f*20U,
                shelf?3U+f:puff?8U+f*4U:6U+f*3U,puff);
        } else if(r==Role::Twig) {
            if(f==1U) {
                if(d>0U)b.add(heading,0,d==1U?Role::Foliage:Role::Twig,1,d==1U?0U:3U,
                    d-1U,Material::Empty,d-1U);
            } else if(d>0U)b.add(0,1,d==1U?Role::Foliage:Role::Twig,0,d==1U?0U:4U,
                d-1U,Material::Empty,d-1U);
        }
        break;
    }
    case Material::FanCoral:
        if(r==Role::Anchor) {
            anchor_roots(b,64U+(variation%65U));
            b.add(0,-1,Role::Stem,(variation>>5U)&3U,24,72U+(variation%89U));
        } else if(r==Role::Stem) {
            const int lean=d%17U==0U?((variation&1U)!=0U?1:-1):0;
            if(d>0U)b.add(lean,-1,Role::Stem,f,24,d-1U);
            if(d%21U==0U)b.add(-1,-1,Role::Branch,2,12,38U+(variation%51U));
            else b.add(-1,0,Role::Foliage,0,0);
            if(d%23U==11U)b.add(1,-1,Role::Branch,0,12,42U+((variation>>7U)%53U));
            else b.add(1,0,Role::Foliage,0,0);
        } else if(r==Role::Branch) {
            const int side=f>=2U?-1:1,outward=px!=0?heading:side;
            const unsigned next_phase=(outward<0?2U:0U)|((f+1U)&1U);
            if(d>0U)b.add(d%3U!=0U?outward:0,-1,Role::Branch,next_phase,18,d-1U);
            if(d%7U==0U)b.add(outward,0,Role::Twig,outward<0?2U:0U,9,
                20U+(d%19U),Material::Empty,8U);
            b.add(-outward,0,Role::Foliage,1,0);
            b.add(0,1,Role::Foliage,1,0);
        } else if(r==Role::Twig) {
            const int side=f>=2U?-1:1;
            if((f&1U)!=0U) {
                if(d>0U)for(int dy=-1;dy<=1;++dy)
                    b.add(side,dy,d==1U?Role::Foliage:Role::Twig,f,d==1U?0U:8U,
                        d-1U,Material::Empty,4U);
            } else {
                if(d>0U)b.add(d%3U==0U?side:0,-1,d==1U?Role::Foliage:Role::Twig,
                    f,d==1U?0U:8U,d-1U,Material::Empty,8U);
                if(d%9U==0U) {
                    b.add(side,0,Role::Twig,f|1U,8,9U+(variation%9U),Material::Empty,4U);
                    b.add(-side,0,Role::Twig,(f^2U)|1U,8,6U+((variation>>7U)%7U),Material::Empty,4U);
                }
                else b.add(side,0,Role::Foliage,2,0);
                if(d%3U==0U)b.add(-side,0,Role::Foliage,2,0);
            }
        }
        break;
    case Material::PrismFlora:
        if(r==Role::Anchor) {
            anchor_roots(b,48U+(variation%49U));
            b.add(0,-1,Role::Stem,(variation>>4U)&3U,24,96U+(variation%113U));
        } else if(r==Role::Stem) {
            const int lean=d%23U==0U?((variation&1U)!=0U?1:-1):0;
            if(d>0U)b.add(lean,-1,Role::Stem,f,24,d-1U);
            // Unequal facets alternate along a wandering axis. Each branch
            // carries its radius class through depletion and later refueling.
            if(d%71U==0U) {
                const unsigned form=(variation>>2U)&1U;
                b.add(-1,0,Role::Branch,form*2U,16,26U+form*12U);
            } else b.add(-1,0,Role::Twig,1,3,2U+f,Material::Empty,2U+f);
            if(d%71U==29U) {
                const unsigned form=(variation>>4U)&1U;
                b.add(1,0,Role::Branch,form*2U,16,26U+form*12U);
            } else b.add(1,0,Role::Twig,1,3,2U+f,Material::Empty,2U+f);
        } else if(r==Role::Branch) {
            const unsigned radius=20U+12U*(f>>1U);
            if(d>0U)b.add(heading,d>radius?0:-1,Role::Branch,f,20,d-1U);
            else if((f&1U)==0U)b.add(-heading,-1,Role::Branch,f|1U,20,radius);
            else b.add(0,-1,Role::Twig,3,8,8U+(variation%7U));
            const unsigned fill=(f&1U)!=0U?d:d<radius?radius-d:0U;
            const int inward=(f&1U)!=0U?heading:-heading;
            if(fill>0U)b.add(inward,0,Role::Twig,2,9,fill-1U,Material::Empty,fill-1U);
            if((d&7U)==0U)b.add(0,-1,Role::Foliage,3,0);
        } else if(r==Role::Twig&&d>0U) {
            if(f==3U) {
                b.add(0,-1,d==1U?Role::Foliage:Role::Twig,3,d==1U?0U:8U,
                    d-1U,Material::Empty,d>4U?16U:d-1U);
                if(d>4U){b.add(-1,0,Role::Foliage,3,0);b.add(1,0,Role::Foliage,3,0);}
            } else b.add(heading,0,d==1U?Role::Foliage:Role::Twig,f,d==1U?0U:8U,
                d-1U,Material::Empty,d-1U);
        }
        break;
    case Material::WeaveFlora:case Material::LivingLattice: {
        const bool lattice=c.species==Material::LivingLattice;
        const unsigned length=lattice?192U:160U;
        if(r==Role::Anchor) {
            anchor_roots(b,48U+(variation%65U));
            const unsigned pattern=(variation>>7U)&1U;
            b.add(-1,-1,Role::Stem,pattern,16,length-1U);
            b.add(1,-1,Role::Stem,pattern|2U,16,length-1U);
        } else if(r==Role::Stem) {
            // Two persistent leaders weave beside one another. They spread
            // before oscillating, so neither immediately collides with its
            // sibling at the first turn. Exact contacts never reparent cells.
            const int side=f>=2U?1:-1;
            const unsigned age=d<length?length-1U-d:0U;
            const unsigned spread=lattice?32U+8U*(f&1U):16U+4U*(f&1U);
            int dx=side;
            if(age>=spread)dx=lattice?0:(age&1U)==0U?0:((age-spread)%32U<16U?-side:side);
            if(d>0U)b.add(dx,-1,Role::Stem,f,24,d-1U);
            // Cross-braces begin only after both leaders have spread. Their
            // carried extent remains inside that span, preventing an early
            // brace from occupying the opposing leader's future axis.
            if(age>=spread&&d%(lattice?37U:24U)==(side<0?12U:17U))
                b.add(-side,-1,Role::Branch,f,10,2U*spread-20U);
            else if(age>=spread&&d%31U==0U)b.add(side,-1,Role::Branch,f,10,lattice?20U:16U);
            else if(d%12U==6U)b.add(side,0,Role::Twig,side<0?0U:2U,8,
                lattice?10U+(variation%5U):6U+(variation%4U),Material::Empty,4U);
            b.add(-side,0,Role::Foliage,lattice?2U:3U,0);
            b.add(side,0,Role::Foliage,lattice?2U:3U,0);
        } else if(r==Role::Branch) {
            const int side=!lattice&&d%12U==0U?-heading:heading;
            if(d>0U)b.add(side,-1,Role::Branch,f,18,d-1U);
            if(d%8U==4U)b.add(-side,0,Role::Twig,side>0?0U:2U,7,
                lattice?7U+(variation%4U):5U,Material::Empty,4U);
            b.add(-side,1,Role::Foliage,lattice?2U:3U,0);
        } else if(r==Role::Twig&&d>0U) {
            const int side=f>=2U?1:-1;
            const auto next=d==1U?Role::Foliage:Role::Twig;
            for(int dy=-1;dy<=1;++dy)b.add(side,dy,next,f,d==1U?0U:5U,d-1U,Material::Empty,4U);
        }
        break;
    }
    case Material::LanternBloom:
        if(r==Role::Anchor) {
            anchor_roots(b,48U+(variation%49U));
            b.add(0,-1,Role::Stem,(variation>>3U)&3U,24,128U+(variation%81U));
        } else if(r==Role::Stem) {
            const int lean=d%19U==0U?((variation&1U)!=0U?1:-1):0;
            if(d>0U)b.add(lean,-1,Role::Stem,f,24,d-1U);
            // Alternating unequal shoulders avoid a street-lamp silhouette
            // while preserving stable, carried developmental ports.
            if(d%47U==0U)b.add(-1,0,Role::Branch,f,12,14U+(variation%29U));
            else b.add(-1,0,Role::Foliage,0,0);
            if(d%59U==23U)b.add(1,0,Role::Branch,f,12,16U+((variation>>5U)%29U));
            else b.add(1,0,Role::Foliage,0,0);
        } else if(r==Role::Branch) {
            if(d>0U)b.add(heading,d%6U==0U?1:0,Role::Branch,f,20,d-1U);
            else b.add(0,1,Role::Twig,0,20,(variation%3U)*64U+4U+((variation>>9U)%24U),Material::Empty,4U);
            if(d>5U&&d%19U==7U)
                b.add(0,1,Role::Twig,0,10,((variation>>4U)%3U)*64U+2U+((variation>>12U)%15U),Material::Empty,4U);
            else b.add(0,1,Role::Foliage,0,0);
            b.add(0,-1,Role::Foliage,0,0);
        } else if(r==Role::Twig) {
            if(f==0U) {
                if((d&63U)!=0U)b.add(0,1,Role::Twig,0,20,d-1U,Material::Empty,4U);
                else {
                    b.add(-1,1,Role::Twig,1,12,(d&192U)+1U,Material::Empty,4U);
                    b.add(1,1,Role::Twig,2,12,(d&192U)+1U,Material::Empty,4U);
                }
            }
            else if(f==3U) {
                if(d>0U)b.add(heading,0,Role::Twig,3,8,d-1U,Material::Empty,d-1U);
            } else {
                const int side=f==1U?-1:1;
                const unsigned age=d&63U,style=d>>6U;
                const unsigned height=22U+style*6U,width=6U+style*2U;
                if(age<height) {
                    const int dx=age<width?side:age<height-width?0:-side;
                    b.add(dx,1,age==height-1U?Role::Foliage:Role::Twig,f,age==height-1U?0U:12U,
                        d+1U,Material::Empty,4U);
                    const unsigned half_extent=age<width?age:age>height-width?height-age:width;
                    if(half_extent>0U)b.add(-side,0,Role::Twig,3,8,
                        half_extent-1U,Material::Empty,half_extent-1U);
                }
            }
        }
        break;
    case Material::SpiralCoral:
        if(r==Role::Anchor) {
            anchor_roots(b,48U+(variation%49U));
            b.add(0,-1,Role::Stem,(variation>>4U)&3U,24,96U+(variation%81U));
        } else if(r==Role::Stem) {
            if(d>0U)b.add(0,-1,Role::Stem,f,24,d-1U);
            if(d%43U==0U)b.add(-1,0,Role::Branch,0,12,14U+(variation%23U));
            else b.add(-1,0,Role::Twig,0,3,2U+f,Material::Empty,2U+f);
            if(d%47U==19U)b.add(1,0,Role::Branch,0,12,16U+((variation>>7U)%21U));
            else b.add(1,0,Role::Twig,0,3,2U+f,Material::Empty,2U+f);
        } else if(r==Role::Branch) {
            const int dx=-px,dy=-py;
            if(d>0U)b.add(dx,dy,Role::Branch,f,20,d-1U);
            else if(f<3U)b.add(dy,-dx,Role::Branch,f+1U,20,16U-f*3U+(variation%5U));
            b.add(-dy,dx,Role::Twig,0,3,2U+(variation%3U),Material::Empty,4U);
            b.add(dy,-dx,Role::Twig,0,3,2U+((variation>>4U)%3U),Material::Empty,4U);
        } else if(r==Role::Twig&&d>0U) {
            b.add(-px,-py,d==1U?Role::Foliage:Role::Twig,0,d==1U?0U:4U,
                d-1U,Material::Empty,d-1U);
        }
        break;
    default:break;
    }
    return b.plan;
}
[[nodiscard]] inline std::array<std::uint8_t,4> fungal_color(
    Material species,std::uint8_t credit,std::uint8_t state,int x,int y) noexcept {
    const auto r=role(state);const unsigned f=phase(state);
    if(r==Role::Dead)return {91,70,76,255};
    const int grain=static_cast<int>(hash(x,y,185U)&15U)-7;
    std::array<int,3> rgb{134,97,162};
    switch(species) {
    case Material::MycoNetwork:
        rgb=r==Role::Root?std::array<int,3>{129,104,160}:std::array<int,3>{172,140,194};break;
    case Material::TowerFungus:
        rgb=r==Role::Stem||((r==Role::Twig||r==Role::Foliage)&&f==1U)?std::array<int,3>{215,198,157}:
            r==Role::Twig?std::array<int,3>{157,84,130}:std::array<int,3>{213,106,169};break;
    case Material::ShelfFungus:
        rgb=r==Role::Root?std::array<int,3>{121,96,87}:r==Role::Twig?std::array<int,3>{184,124,72}:
            std::array<int,3>{239,174,99};break;
    case Material::PuffballColony:
        rgb=r==Role::Root?std::array<int,3>{118,111,132}:r==Role::Twig?std::array<int,3>{178,170,191}:
            std::array<int,3>{226,220,235};break;
    case Material::FanCoral:
        rgb=r==Role::Root?std::array<int,3>{126,81,94}:r==Role::Twig||r==Role::Foliage?
            std::array<int,3>{255,176,138}:std::array<int,3>{225,106,109};break;
    case Material::PrismFlora:
        rgb=r==Role::Foliage?std::array<int,3>{210,250,255}:r==Role::Twig?std::array<int,3>{61,139,182}:
            std::array<int,3>{93,196,220};break;
    case Material::WeaveFlora:
        rgb=r==Role::Foliage?std::array<int,3>{197,244,147}:((x^y)&4)?std::array<int,3>{82,187,158}:
            std::array<int,3>{107,153,219};break;
    case Material::LanternBloom:
        rgb=r==Role::Twig&&f==3U?std::array<int,3>{173,121,67}:
            (r==Role::Twig&&f!=0U)||(r==Role::Foliage&&f!=0U)?std::array<int,3>{247,205,114}:
            std::array<int,3>{88,133,127};break;
    case Material::SpiralCoral:
        rgb=r==Role::Foliage?std::array<int,3>{189,239,231}:r==Role::Root?std::array<int,3>{77,131,138}:
            std::array<int,3>{92,202,198};break;
    case Material::LivingLattice:
        rgb=r==Role::Twig||r==Role::Foliage?std::array<int,3>{204,244,130}:std::array<int,3>{98,166,204};break;
    default:return material_definition(species).rgba;
    }
    const int pulse=credit>0U?7:0;std::array<std::uint8_t,4> out{0,0,0,255};
    for(unsigned i=0;i<3;++i) {
        const int value=rgb[i]+grain+pulse;
        out[i]=static_cast<std::uint8_t>(value<0?0:value>255?255:value);
    }
    return out;
}
} // namespace cybersand::megaflora
