#include "cybersand/megaflora_fungal.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <set>
#include <stdexcept>
namespace {
using namespace cybersand;
using namespace cybersand::megaflora;
std::uint64_t checks=0;
void require(bool value,const char* why){++checks;if(!value)throw std::runtime_error(why);}
constexpr std::array species{Material::MycoNetwork,Material::TowerFungus,Material::FanCoral,
    Material::PrismFlora,Material::WeaveFlora,Material::LanternBloom,Material::ShelfFungus,
    Material::PuffballColony,Material::SpiralCoral,Material::LivingLattice};
Context context(Material m,int x,int y,Role r,unsigned parent_direction,unsigned f,unsigned d=0) {
    Context c;c.species=m;c.x=x;c.y=y;c.energy=160;c.state=encode(r,parent_direction,f);
    c.development=static_cast<std::uint8_t>(d);
    for(int dx=-1;dx<=1;++dx)c.cells[static_cast<unsigned>(6+dx+1)].material=Material::PackedEarth;
    return c;
}
bool same(const Plan& a,const Plan& b) {
    if(a.count!=b.count||a.aquatic!=b.aquatic)return false;
    for(unsigned i=0;i<a.count;++i){const auto& x=a.buds[i];const auto& y=b.buds[i];
        if(x.dx!=y.dx||x.dy!=y.dy||x.role!=y.role||x.phase!=y.phase||x.weight!=y.weight||
            x.species!=y.species||x.development!=y.development||x.max_packet!=y.max_packet)return false;}
    return true;
}
void locality_and_carried_state() {
    constexpr std::array positions{-129,-65,-25,-1,0,1,7,8,12,16,20,24,32,63,64,128,
        std::numeric_limits<int>::min(),std::numeric_limits<int>::max()};
    constexpr std::array development_values{0U,1U,7U,16U,63U,127U,255U};
    for(const auto m:species)for(int xy:positions)for(unsigned state=0;state<256;++state)
        for(unsigned d:development_values) {
            auto c=context(m,xy,xy,Role::Anchor,0,0,d);c.state=static_cast<std::uint8_t>(state);
            const auto plan=fungal_plan(c);
            require(plan.count<=4U,"planner exceeds fixed four-bud capacity");
            for(unsigned i=0;i<plan.count;++i){const auto& bud=plan.buds[i];
                require(bud.dx>=-1&&bud.dx<=1&&bud.dy>=-1&&bud.dy<=1&&(bud.dx||bud.dy),
                    "planner leaves source Moore neighbourhood");
                require(bud.phase<4U,"planner exceeds carried two-bit phase");
                require(bud.species==Material::Empty||is_flora(bud.species),"planner nominates nonflora child");
                require(bud.max_packet<=16U,"fungal port exceeds the finite packet ceiling");
                if(bud.weight==0U)require(bud.max_packet==0U,"terminal tissue requests parked resource");
                for(unsigned j=0;j<i;++j)require(bud.dx!=plan.buds[j].dx||bud.dy!=plan.buds[j].dy,
                    "duplicate destination spends resource twice");
            }
            c.energy=0;require(same(plan,fungal_plan(c)),"depletion rewires local topology");
            c.energy=255;require(same(plan,fungal_plan(c)),"refeeding rewires local topology");
            if(role(c.state)==Role::Dead||role(c.state)==Role::Dormant||role(c.state)==Role::Foliage)
                require(plan.count==0U,"terminal tissue propagates");
            require(fungal_color(m,c.energy,c.state,xy,xy)[3]==255U,"opaque tissue became transparent");
        }
}
void finite_cap_surfaces_and_flesh() {
    for(const auto m:{Material::TowerFungus,Material::ShelfFungus,Material::PuffballColony})
        for(unsigned f=0;f<4;++f)for(int side:{-1,1}) {
            auto c=context(m,side,0,Role::Branch,direction(-side,0),f,1);
            unsigned steps=0,flesh_cells=0;int farthest=1;
            for(;steps<256;++steps){
                const auto plan=fungal_plan(c);const Bud* next=nullptr;
                for(unsigned i=0;i<plan.count;++i){const auto& bud=plan.buds[i];
                    if(bud.role==Role::Branch)next=&bud;
                    if(bud.role==Role::Twig){
                        require(bud.dy==1&&bud.development>0U,"cap lacks a paid flesh strip");
                        flesh_cells+=1U+bud.development;
                    }
                }
                if(next==nullptr)break;
                require(next->dx==side&&next->dy>=0,"cap surface doubled back or lost its bearing");
                c.x+=next->dx;c.y+=next->dy;c.state=encode(next->role,direction(-next->dx,-next->dy),next->phase);
                c.development=next->development;farthest=side*c.x;
            }
            require(steps<96U,"cap remains an unbounded cavern-spanning line");
            require(farthest>=14&&farthest<=80,"cap lacks substantial finite lateral extent");
            require(flesh_cells>static_cast<unsigned>(farthest)*2U,"cap is only a skeletal contour");
        }
}
void variable_stalks_and_fruiting() {
    std::set<unsigned> heights,widths,fruit_gaps;
    for(int x=0;x<256;++x){
        const auto plan=fungal_plan(context(Material::TowerFungus,x,429,Role::Anchor,0,0));
        for(unsigned i=0;i<plan.count;++i)if(plan.buds[i].role==Role::Stem){
            heights.insert(plan.buds[i].development);widths.insert(plan.buds[i].phase);
        }
    }
    require(heights.size()>32U&&widths.size()==4U,"individual fungi share a repeated stalk/cap template");
    int previous=-1;unsigned fruits=0;
    for(int x=0;x<512;++x){
        auto c=context(Material::MycoNetwork,x,430,Role::Root,6,0);
        const auto plan=fungal_plan(c);
        for(unsigned i=0;i<plan.count;++i)if(plan.buds[i].species==Material::TowerFungus){
            if(previous>=0)fruit_gaps.insert(static_cast<unsigned>(x-previous));
            previous=x;++fruits;
        }
    }
    require(fruits>=10U&&fruit_gaps.size()>4U,"mycelial fruit positions remain a fixed lattice");
    auto root=context(Material::MycoNetwork,25,100,Role::Root,6,0);
    for(auto& n:root.cells)n.material=Material::Empty;
    for(const auto& bud:fungal_plan(root).buds)
        require(bud.role!=Role::Root||bud.dx==0,"mycelial runner ignores substrate loss");
}
void differentiated_alien_contracts() {
    for(int side:{-1,1}) {
        const auto c=context(Material::FanCoral,75,79,Role::Branch,4,side<0?2U:0U,20);
        const auto plan=fungal_plan(c);
        require(plan.count>0U&&plan.buds[0].dx==side&&plan.buds[0].dy==-1,
                "coral antler lost its carried lateral bearing");
    }
    auto prism=context(Material::PrismFlora,73,60,Role::Branch,5,0,0);
    require(fungal_plan(prism).buds[0].dx==-1,"prismatic facet did not return inward");
    // A pendant has two thick sides and a finite bottom. This walks its left
    // living outline, not an image or an inferred whole-organism object.
    auto lantern=context(Material::LanternBloom,0,0,Role::Twig,0,0,0);
    unsigned steps=0;int min_x=0;
    for(;steps<64;++steps){
        const auto plan=fungal_plan(lantern);require(plan.count!=0U,"lantern outline vanished");
        const auto bud=plan.buds[0];lantern.x+=bud.dx;lantern.y+=bud.dy;
        min_x=std::min(min_x,lantern.x);
        lantern.state=encode(bud.role,direction(-bud.dx,-bud.dy),bud.phase);lantern.development=bud.development;
        if(bud.role==Role::Foliage)break;
    }
    require(steps<32U&&lantern.x==0&&lantern.y>=20&&min_x<=-5,
            "lantern lacks a finite substantial closed pendant");
    const auto spiral=fungal_plan(context(Material::SpiralCoral,4,4,Role::Branch,6,0,0));
    require(spiral.count>0U&&spiral.buds[0].dx==0&&spiral.buds[0].dy==-1&&
        spiral.buds[0].phase==1U,"spiral did not turn its carried heading");
}
void tissue_appearance() {
    const auto color=[](Material m,Role r,unsigned f){return fungal_color(m,0,encode(r,0,f),17,29);};
    require(color(Material::TowerFungus,Role::Stem,0)==color(Material::TowerFungus,Role::Twig,1),
        "Tower sidewall does not share its cream stalk anatomy");
    require(color(Material::TowerFungus,Role::Twig,0)!=color(Material::TowerFungus,Role::Twig,1),
        "Tower gills and structural sidewall lost their visible distinction");
    const auto rim=color(Material::LanternBloom,Role::Twig,1),flesh=color(Material::LanternBloom,Role::Twig,3);
    require(rim[0]>flesh[0]+50U&&rim[1]>flesh[1]+50U,"Lantern flesh lost its darker enclosed volume");
    require(color(Material::LanternBloom,Role::Twig,0)==color(Material::LanternBloom,Role::Foliage,0),
        "Lantern suspension neck lost its green structural color");
    require(color(Material::PrismFlora,Role::Branch,0)!=color(Material::PrismFlora,Role::Twig,2),
        "Prism facets and internal crystal body became indistinguishable");
}
}
int main(){try{
    locality_and_carried_state();finite_cap_surfaces_and_flesh();variable_stalks_and_fruiting();
    differentiated_alien_contracts();tissue_appearance();
    std::cout<<"MEGAFLORA_FUNGAL_PLANNER PASS checks="<<checks<<'\n';return 0;
}catch(const std::exception& e){std::cerr<<"MEGAFLORA_FUNGAL_PLANNER FAIL "<<e.what()<<'\n';return 1;}}
