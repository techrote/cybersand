#include "cybersand/megaflora_woody.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace {
using namespace cybersand;
using namespace cybersand::megaflora;
unsigned checks=0;
void require(bool condition,const char* message) {
    ++checks;
    if (!condition) throw std::runtime_error(message);
}
constexpr std::array species{Material::BroadOak,Material::SpireTree,
    Material::BlueConifer,Material::DrywoodTree,Material::MangroveTree,
    Material::LatticeTree};

void local_boundaries_and_species() {
    // Enumerate every byte, including externally authored dormant states, at
    // negative coordinates and signed numeric boundaries under UBSan/ASan.
    constexpr std::array coordinates{std::numeric_limits<int>::min(),-129,-128,
        -65,-43,-24,-1,0,1,12,24,43,64,127,128,255,1023,
        std::numeric_limits<int>::max()};
    std::array<std::uint64_t,species.size()> fingerprints{};
    for (unsigned s=0;s<species.size();++s) {
        std::uint64_t digest=1469598103934665603ULL;
        for (unsigned b=0;b<256U;++b) for (int x:coordinates) {
            Context c{};
            c.species=species[s]; c.x=x;
            c.y=coordinates[(b+s)%coordinates.size()];
            c.energy=255U; c.state=static_cast<std::uint8_t>(b);
            const auto plan=woody_plan(c);
            require(plan.count<=4U,"planner exceeded fixed proposal capacity");
            require(!plan.aquatic,"woody planner requested Water displacement");
            for (unsigned i=0;i<plan.count;++i) {
                const auto& bud=plan.buds[i];
                require(bud.dx>=-1&&bud.dx<=1&&bud.dy>=-1&&bud.dy<=1&&
                    (bud.dx!=0||bud.dy!=0),"proposal escaped Moore neighborhood");
                require(bud.phase<4U,"child escaped compact phase field");
                if (bud.role==Role::Foliage&&bud.phase==3U)
                    require(bud.weight==0U,"terminal leaf retained a packet-siphoning weight");
                require(bud.species==Material::Empty||bud.species==c.species,
                    "planner silently crossed species identity");
                for (unsigned j=0;j<i;++j)
                    require(bud.dx!=plan.buds[j].dx||bud.dy!=plan.buds[j].dy,
                        "duplicate proposal could double-charge a cell");
                digest=(digest^static_cast<std::uint64_t>((bud.dx+1)+3*(bud.dy+1)+
                    9*static_cast<int>(bud.role)+72*bud.phase+288*bud.weight))*1099511628211ULL;
            }
            if (role(c.state)==Role::Dead||role(c.state)==Role::Dormant||
                ((role(c.state)==Role::Foliage||role(c.state)==Role::Root||
                  role(c.state)==Role::Branch)&&phase(c.state)==3U))
                require(plan.count==0U,"terminal tissue reopened an unbounded generation");
            const auto color=woody_color(c.species,c.energy,c.state,c.x,c.y);
            require(color[3]==255U,"opaque woody color lost alpha");
        }
        fingerprints[s]=digest;
    }
    for (unsigned a=0;a<species.size();++a)
        for (unsigned b=a+1;b<species.size();++b)
            require(fingerprints[a]!=fingerprints[b],"two tree families have identical laws");
}

void local_environment_and_hierarchy() {
    for (auto tree:species) {
        Context anchor{}; anchor.species=tree;
        anchor.state=encode(Role::Anchor,0U,0U);
        const auto plan=woody_plan(anchor);
        bool stem=false,root=false;
        for (unsigned i=0;i<plan.count;++i) {
            stem=stem||plan.buds[i].role==Role::Stem;
            root=root||plan.buds[i].role==Role::Root;
        }
        require(stem&&root,"tree seed lacks upward and downward structure");
        const auto wood=woody_color(tree,0U,encode(Role::Stem,4U,0U),1,1);
        const auto leaves=woody_color(tree,0U,encode(Role::Foliage,4U,0U),1,1);
        require(wood!=leaves,"tree hierarchy has no wood/foliage color separation");
    }
    Context left{}; left.species=Material::BroadOak; left.x=10; left.y=4;
    left.state=encode(Role::Root,0U,0U);
    left.cells[3].material=Material::Water;
    Context right=left;
    right.cells[3].material=Material::Empty; right.cells[5].material=Material::Water;
    const auto lp=woody_plan(left),rp=woody_plan(right);
    require(lp.count>0U&&rp.count>0U&&lp.buds[0].dx==-1&&rp.buds[0].dx==1,
        "root ignored asymmetric local moisture cue");
    Context terminal{}; terminal.species=Material::BroadOak;
    terminal.state=encode(Role::Foliage,4U,3U);
    for (unsigned energy:{0U,1U,32U,255U}) {
        terminal.energy=static_cast<std::uint8_t>(energy);
        require(woody_plan(terminal).count==0U,"refueling mature foliage reopened growth");
    }
    Context thick{}; thick.species=Material::BroadOak; thick.y=14;
    thick.state=encode(Role::Stem,4U,0U);
    const auto thickness=woody_plan(thick);
    bool fill=false;
    for (unsigned i=0;i<thickness.count;++i) {
        const auto& bud=thickness.buds[i];
        fill=fill||(bud.role==Role::Branch&&bud.phase==3U&&bud.weight==0U);
    }
    require(fill,"oak bole has no paid terminal thickening tissue");
    for(int bearing:{-1,1}) {
        Context spire{}; spire.species=Material::SpireTree; spire.x=20; spire.y=100;
        // The previous step was vertical. Its adjacent predecessor still
        // carries the preceding diagonal bearing in its own exact parent bits.
        spire.state=encode(Role::Branch,4U,0U);
        spire.cells[7]={Material::SpireTree,16U,
            encode(Role::Branch,direction(-bearing,1),0U)};
        const auto continuation=woody_plan(spire);
        require(continuation.count>0U&&continuation.buds[0].dx==bearing&&
            continuation.buds[0].dy==-1&&continuation.buds[0].role==Role::Branch,
            "spire forgot its outward bearing after a vertical branch step");
    }
}
} // namespace

int main() {
    try {
        local_boundaries_and_species(); local_environment_and_hierarchy();
        std::cout<<"MEGAFLORA_WOODY_PLANNER checks="<<checks<<" PASS\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr<<"MEGAFLORA_WOODY_PLANNER FAIL: "<<error.what()<<'\n';
        return 1;
    }
}
