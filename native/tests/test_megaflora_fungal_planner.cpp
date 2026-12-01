#include "cybersand/megaflora_fungal.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace {
using namespace cybersand;
using namespace cybersand::megaflora;
std::uint64_t checks = 0;
void require(bool value, const char* why) {
    ++checks;
    if (!value) throw std::runtime_error(why);
}
constexpr std::array species{Material::MycoNetwork, Material::TowerFungus,
    Material::FanCoral, Material::PrismFlora, Material::WeaveFlora, Material::LanternBloom};
Context context(Material material, int x, int y, Role r, unsigned parent_direction,
                unsigned f, unsigned energy = 160) {
    Context c;
    c.species=material; c.x=x; c.y=y; c.energy=static_cast<std::uint8_t>(energy);
    c.state=encode(r,parent_direction,f);
    for (int dx=-1; dx<=1; ++dx) c.cells[static_cast<unsigned>(6+dx+1)].material=Material::PackedEarth;
    return c;
}
bool same(const Plan& a, const Plan& b) {
    if (a.count != b.count || a.aquatic != b.aquatic) return false;
    for (unsigned i=0; i<a.count; ++i) {
        const auto& x=a.buds[i]; const auto& y=b.buds[i];
        if(x.dx!=y.dx||x.dy!=y.dy||x.role!=y.role||x.phase!=y.phase||
           x.weight!=y.weight||x.species!=y.species) return false;
    }
    return true;
}
void locality_and_carried_state() {
    constexpr std::array positions{-129,-65,-25,-1,0,1,7,8,12,16,20,24,32,63,64,128,
        std::numeric_limits<int>::min(),std::numeric_limits<int>::max()};
    for (const auto m:species) for (int xy:positions)
        for (unsigned state=0;state<256;++state) {
            auto c=context(m,xy,xy,Role::Anchor,0,0);
            c.state=static_cast<std::uint8_t>(state);
            const auto plan=fungal_plan(c);
            require(plan.count<=4U,"planner exceeds fixed four-bud capacity");
            for (unsigned i=0;i<plan.count;++i) {
                const auto& b=plan.buds[i];
                require(b.dx>=-1&&b.dx<=1&&b.dy>=-1&&b.dy<=1&&(b.dx||b.dy),
                        "planner leaves source Moore neighbourhood");
                require(b.phase<4U,"planner exceeds carried two-bit phase");
                require(b.species==Material::Empty||is_flora(b.species),
                        "planner nominates a nonflora child");
                for(unsigned j=0;j<i;++j)
                    require(b.dx!=plan.buds[j].dx||b.dy!=plan.buds[j].dy,
                            "duplicate destination spends resource twice");
            }
            // Resource routing must survive depletion/refeeding: choosing a
            // different topology from a would strand established children.
            c.energy=0;
            require(same(plan,fungal_plan(c)),"depletion rewires local topology");
            c.energy=255;
            require(same(plan,fungal_plan(c)),"refeeding rewires local topology");
            const auto r=role(c.state);
            if(r==Role::Dead||r==Role::Dormant||r==Role::Foliage)
                require(plan.count==0U,"terminal tissue attempts propagation");
            const auto rgba=fungal_color(m,c.energy,c.state,xy,xy);
            require(rgba[3]==255U,"native opaque tissue acquired transparency");
        }
}
void different_morphogenetic_contracts() {
    auto tower=context(Material::TowerFungus,64,64,Role::Stem,4,0);
    const auto cap=fungal_plan(tower);
    require(cap.count==3U&&cap.buds[0].role==Role::Branch&&
            cap.buds[0].dx==-1&&cap.buds[1].dx==1&&
            cap.buds[2].role==Role::Foliage,"tower does not differentiate a broad cap");
    tower.y=65;
    const auto stalk=fungal_plan(tower);
    require(stalk.count==3U&&stalk.buds[0].dy==-1&&
            stalk.buds[1].weight==0U&&stalk.buds[2].weight==0U,
            "tower width must cost cells without routing fuel into inert filler");

    const auto seed=fungal_plan(context(Material::MycoNetwork,24,99,Role::Anchor,0,0));
    require(seed.count==4U&&seed.buds[0].role==Role::Root&&seed.buds[0].dx==-1&&
            seed.buds[0].dy==1&&seed.buds[1].role==Role::Root&&seed.buds[1].dx==1&&
            seed.buds[1].dy==1,"mycelial seed does not enter finite soil before lateral spread");
    auto network=context(Material::MycoNetwork,24,100,Role::Root,6,0);
    const auto fruits=fungal_plan(network);
    bool found_fruit=false;
    for(unsigned i=0;i<fruits.count;++i)
        found_fruit=found_fruit||fruits.buds[i].species==Material::TowerFungus;
    require(found_fruit,"fertile network lacks an aerial fruiting proposal");
    for(auto& n:network.cells) n.material=Material::Empty;
    network.x=25;
    require(fungal_plan(network).count==0U,"mycelial runner ignores substrate loss");

    // A vertical step must not randomly flip a coral antler's lateral bearing.
    for(int side:{-1,1}) {
        auto antler=context(Material::FanCoral,75,79,Role::Branch,4,
                            side<0?2U:0U);
        const auto branch=fungal_plan(antler);
        require(branch.count>=1U&&branch.buds[0].dx==side&&branch.buds[0].dy==-1,
                "coral antler lost its carried left/right bearing");
    }
    auto prism=context(Material::PrismFlora,73,60,Role::Branch,5,0);
    require(fungal_plan(prism).buds[0].dx==-1,"prismatic facet did not turn inward");
    auto weave=context(Material::WeaveFlora,73,64,Role::Stem,5,0);
    const auto junction=fungal_plan(weave);
    require(junction.count==2U&&junction.buds[0].dx!=junction.buds[1].dx,
            "weaving junction has no divergent strands");

    // Walk the finite left lantern outline. Its final pixel meets the centre;
    // the runtime retains just one parent rather than creating a support cycle.
    int x=0,y=0;
    auto lantern=context(Material::LanternBloom,x,y,Role::Twig,0,0);
    for(unsigned step=0;step<4;++step) {
        lantern.x=x; lantern.y=y;
        const auto contour=fungal_plan(lantern);
        require(contour.count!=0U,"lantern pendant terminated before closing");
        const auto b=contour.buds[0];
        x+=b.dx; y+=b.dy;
        lantern.state=encode(b.role,direction(-b.dx,-b.dy),b.phase);
    }
    require(x==0&&y==4&&role(lantern.state)==Role::Foliage,
            "lantern outline does not close with finite terminal tissue");
}
}
int main() {
    try {
        locality_and_carried_state();
        different_morphogenetic_contracts();
        std::cout<<"MEGAFLORA_FUNGAL_PLANNER PASS checks="<<checks<<'\n';
        return 0;
    } catch(const std::exception& e) {
        std::cerr<<"MEGAFLORA_FUNGAL_PLANNER FAIL "<<e.what()<<'\n';
        return 1;
    }
}
