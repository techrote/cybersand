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
    Material::LatticeTree,Material::GiantRedwood,Material::BanyanTree,
    Material::WeepingWillow,Material::UmbrellaAcacia};

void local_boundaries_and_species() {
    // Enumerate every byte, including externally authored dormant states, at
    // negative coordinates and signed numeric boundaries under UBSan/ASan.
    constexpr std::array coordinates{std::numeric_limits<int>::min(),-129,-128,
        -65,-43,-24,-1,0,1,12,24,43,64,127,128,255,1023,
        std::numeric_limits<int>::max()};
    std::array<std::uint64_t,species.size()> fingerprints{};
    for (unsigned s=0;s<species.size();++s) {
        std::uint64_t digest=1469598103934665603ULL;
        for(unsigned extent:{0U,1U,2U,7U,31U,127U,255U})
        for (unsigned b=0;b<256U;++b) for (int x:coordinates) {
            Context c{};
            c.species=species[s]; c.x=x;
            c.y=coordinates[(b+s)%coordinates.size()];
            c.energy=255U; c.state=static_cast<std::uint8_t>(b);
            c.development=static_cast<std::uint8_t>(extent);
            const auto plan=woody_plan(c);
            require(plan.count<=4U,"planner exceeded fixed proposal capacity");
            require(!plan.aquatic,"woody planner requested Water displacement");
            for (unsigned i=0;i<plan.count;++i) {
                const auto& bud=plan.buds[i];
                require(bud.dx>=-1&&bud.dx<=1&&bud.dy>=-1&&bud.dy<=1&&
                    (bud.dx!=0||bud.dy!=0),"proposal escaped Moore neighborhood");
                require(bud.phase<4U,"child escaped compact phase field");
                require(bud.max_packet<=16U,"planner exceeded bounded nutrient packet");
                if (bud.role==Role::Foliage&&bud.phase==3U)
                    require(bud.weight==0U,"terminal leaf retained a packet-siphoning weight");
                require(bud.species==Material::Empty||bud.species==c.species,
                    "planner silently crossed species identity");
                for (unsigned j=0;j<i;++j)
                    require(bud.dx!=plan.buds[j].dx||bud.dy!=plan.buds[j].dy,
                        "duplicate proposal could double-charge a cell");
                digest=(digest^static_cast<std::uint64_t>((bud.dx+1)+3*(bud.dy+1)+
                    9*static_cast<int>(bud.role)+72*bud.phase+288*bud.weight+
                    65536*static_cast<int>(bud.development)))*1099511628211ULL;
            }
            if (role(c.state)==Role::Dead||role(c.state)==Role::Dormant||
                ((role(c.state)==Role::Foliage||role(c.state)==Role::Root||
                  (role(c.state)==Role::Branch&&extent==0U))&&phase(c.state)==3U))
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
        fill=fill||(bud.role==Role::Branch&&bud.phase==3U&&
                    bud.development>0U&&bud.development<=16U&&bud.weight>0U);
    }
    require(fill,"oak bole has no paid bounded cambium sleeve");
    for(int bearing:{-1,1}) {
        Context spire{}; spire.species=Material::SpireTree; spire.x=20; spire.y=100;
        // The previous step was vertical. Its adjacent predecessor still
        // carries the preceding diagonal bearing in its own exact parent bits.
        spire.state=encode(Role::Branch,4U,0U);
        spire.cells[7]={Material::SpireTree,16U,
            encode(Role::Branch,direction(-bearing,1),0U)};
        const auto continuation=woody_plan(spire);
        require(continuation.count>0U&&continuation.buds[0].dx==bearing&&
            continuation.buds[0].dy<=0&&continuation.buds[0].role==Role::Branch,
            "spire forgot its outward bearing after a vertical branch step");
    }
}

void bounded_extents_and_variation() {
    for(auto tree:species) {
        std::array<bool,256> heights{};
        unsigned variants=0;
        for(int x=10;x<42;++x) {
            Context seed{}; seed.species=tree; seed.x=x; seed.y=640;
            seed.state=encode(Role::Anchor,0U,0U);
            const auto plan=woody_plan(seed);
            require(plan.count>0U&&plan.buds[0].role==Role::Stem&&plan.buds[0].development>0U,
                "default woody seed omitted an explicit finite leader extent");
            const auto extent=plan.buds[0].development;
            if(!heights[extent]) {heights[extent]=true;++variants;}
            const auto replay=woody_plan(seed);
            require(replay.buds[0].development==extent,"identical seed changed deterministic morphology");
        }
        require(variants>=8U,"seed positions lack meaningful dimensional variation");
        for(unsigned initial:{1U,8U,31U,255U}) {
            Context sleeve{}; sleeve.species=tree; sleeve.x=32; sleeve.y=32;
            sleeve.state=encode(Role::Branch,direction(-1,0),3U);
            sleeve.development=static_cast<std::uint8_t>(initial);
            for(unsigned left=initial;left>0U;--left) {
                const auto plan=woody_plan(sleeve);
                require(plan.count==1U&&plan.buds[0].dx==1&&plan.buds[0].dy==0,
                    "radial cambium escaped its single finite outward front");
                require(plan.buds[0].development==left-1U&&plan.buds[0].phase==3U,
                    "radial cambium reset or increased its extent");
                require(plan.buds[0].max_packet==std::min(16U,left-1U),
                    "finite sleeve asked for credits beyond its remaining paid cells");
                sleeve.development=plan.buds[0].development; ++sleeve.x;
            }
            require(woody_plan(sleeve).count==0U,"depleted cambium reopened a sleeve");
        }
        Context leaf{}; leaf.species=tree; leaf.x=32; leaf.y=32;
        leaf.state=encode(Role::Foliage,4U,0U); leaf.development=1U;
        const auto terminal=woody_plan(leaf);
        for(unsigned i=0;i<terminal.count;++i)
            require(terminal.buds[i].role==Role::Foliage&&terminal.buds[i].phase==3U&&
                terminal.buds[i].development==0U&&terminal.buds[i].weight==0U,
                "last leaf layer did not become unfunded terminal tissue");
        for(int bearing:{-1,1}) {
            Context axis{}; axis.species=tree; axis.x=80; axis.y=200;
            axis.state=encode(Role::Branch,4U,1U);
            axis.development=static_cast<std::uint8_t>(woody_detail::axis_pack(31U,bearing));
            for(unsigned remaining=31U;remaining>1U;--remaining) {
                const auto plan=woody_plan(axis);
                require(plan.count>0U&&plan.buds[0].role==Role::Branch,
                    "bounded secondary axis prematurely lost its continuation");
                const auto& next=plan.buds[0];
                require((next.development&127U)==remaining-1U&&
                        ((next.development&128U)!=0U)==(bearing>0),
                    "secondary axis lost extent or inherited bearing through vertical growth");
                axis.x+=next.dx; axis.y+=next.dy; axis.development=next.development;
                axis.state=encode(next.role,direction(-next.dx,-next.dy),next.phase);
            }
            const auto end=woody_plan(axis);
            require(end.count>0U&&end.buds[0].role==Role::Twig,
                "exhausted secondary axis restarted its woody countdown");
        }
    }
    for(auto tree:{Material::BanyanTree,Material::MangroveTree}) {
        Context prop{}; prop.species=tree; prop.x=32; prop.y=32;
        prop.state=encode(Role::Branch,0U,2U);
        prop.development=static_cast<std::uint8_t>(woody_detail::axis_pack(88U,1));
        const auto suspended=woody_plan(prop);
        require(suspended.count>0U&&suspended.buds[0].role==Role::Branch&&
            suspended.buds[0].dx==0&&suspended.buds[0].dy==1&&
            (suspended.buds[0].development&127U)==87U,
            "aerial prop shaft did not spend a bounded ordinary axis step");
        prop.cells[7].material=Material::PackedEarth;
        const auto rooted=woody_plan(prop);
        require(rooted.count>0U&&rooted.buds[0].role==Role::Root&&rooted.buds[0].weight==0U,
            "prop shaft did not transition locally to finite substrate uptake");
    }
}
void differentiated_children_keep_bounded_relay() {
    Context source{}; source.species=Material::BroadOak; source.x=64; source.y=64;
    source.state=encode(Role::Twig,6U,0U);
    source.development=static_cast<std::uint8_t>(woody_detail::axis_pack(11U,1));
    const auto has_port=[](const Plan& plan,int dx,int dy) {
        for(unsigned i=0;i<plan.count;++i) if(plan.buds[i].dx==dx&&plan.buds[i].dy==dy) return true;
        return false;
    };
    require(!has_port(woody_plan(source),1,0),"retained child port invented an absent leaf");
    source.cells[5]={Material::BroadOak,0U,encode(Role::Foliage,6U,0U),6U};
    const auto retained=woody_plan(source);
    bool exact=false;
    for(unsigned i=0;i<retained.count;++i) {
        const auto& b=retained.buds[i];
        if(b.dx==1&&b.dy==0) exact=b.role==Role::Foliage&&b.phase==0U&&b.development==6U&&
            b.weight==1U&&b.max_packet==8U;
    }
    require(exact,"differentiated axis lost an existing exact child's opaque state or bounded supply");
    source.cells[5].material=Material::BlueConifer;
    require(!has_port(woody_plan(source),1,0),"retained relay crossed species ownership");
    source.cells[5].material=Material::BroadOak;
    source.cells[5].state=encode(Role::Foliage,2U,0U);
    require(!has_port(woody_plan(source),1,0),"retained relay adopted another parent's child");
    source.cells[5].state=encode(Role::Foliage,6U,3U);
    require(!has_port(woody_plan(source),1,0),"terminal foliage acquired a retained supply port");
    source.cells[5]={};
    source.cells[3]={Material::BroadOak,0U,encode(Role::Foliage,2U,0U),6U};
    require(!has_port(woody_plan(source),-1,0),"retained relay adopted its own structural parent");
    Context changed{}; changed.species=Material::BlueConifer; changed.x=180; changed.y=468;
    changed.state=encode(Role::Branch,4U,2U); changed.development=1U;
    changed.cells[0]={Material::BlueConifer,7U,encode(Role::Twig,3U,0U),3U};
    const auto continued=woody_plan(changed);
    bool preserved=false;
    for(unsigned i=0;i<continued.count;++i) {
        const auto& b=continued.buds[i];
        if(b.dx==-1&&b.dy==-1) preserved=b.role==Role::Twig&&b.phase==0U&&b.development==3U&&b.weight>0U;
    }
    require(preserved,"same-port continuation reset or abandoned an already-owned organ counter");
    changed.cells[0].material=Material::BroadOak;
    const auto foreign=woody_plan(changed);
    require(foreign.count>0U&&foreign.buds[0].development!=3U,
        "same-port continuation adopted a foreign species counter");
}
} // namespace

int main() {
    try {
        local_boundaries_and_species(); local_environment_and_hierarchy();
        bounded_extents_and_variation();
        differentiated_children_keep_bounded_relay();
        std::cout<<"MEGAFLORA_WOODY_PLANNER checks="<<checks<<" PASS\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr<<"MEGAFLORA_WOODY_PLANNER FAIL: "<<error.what()<<'\n';
        return 1;
    }
}
