#include "cybersand/megaflora_colonies.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>

namespace {
using namespace cybersand;
using namespace cybersand::megaflora;
std::uint64_t checks = 0;
void require(bool value, const char* why) {
    ++checks;
    if (!value) throw std::runtime_error(why);
}
bool equal(const Plan& a, const Plan& b) {
    if (a.count != b.count || a.aquatic != b.aquatic) return false;
    for (unsigned i = 0; i < a.count; ++i) {
        const auto& x = a.buds[i]; const auto& y = b.buds[i];
        if (x.dx != y.dx || x.dy != y.dy || x.role != y.role ||
            x.phase != y.phase || x.weight != y.weight || x.species != y.species ||
            x.development != y.development || x.max_packet != y.max_packet) return false;
    }
    return true;
}
bool port(const Plan& p, int dx, int dy) {
    for (unsigned i = 0; i < p.count; ++i)
        if (p.buds[i].dx == dx && p.buds[i].dy == dy) return true;
    return false;
}
void bounded_deterministic_contract() {
    constexpr std::array species{Material::MeadowGrass, Material::MarshReed,
        Material::BrambleShrub, Material::ClimbingVine, Material::CarpetMoss,
        Material::GiantKelp, Material::FloatingFern, Material::FernBracken,
        Material::BambooReed, Material::WaterLily, Material::HangingEpiphyte};
    constexpr std::array substrate{Material::Empty, Material::PackedEarth,
        Material::Water, Material::Glass, Material::Wood, Material::InhibitorCell};
    for (auto m : species) for (unsigned state = 0; state < 256U; ++state)
        for (unsigned scene = 0; scene < 6U; ++scene) {
            Context c; c.species = m; c.x = static_cast<int>(state) - 128;
            c.y = 155 - static_cast<int>(state); c.energy = static_cast<std::uint8_t>(state);
            c.state = static_cast<std::uint8_t>(state);
            c.development=static_cast<std::uint8_t>((state*13U+scene*19U)&255U);
            for (unsigned i = 0; i < 9U; ++i) c.cells[i].material = substrate[(i + scene) % 6U];
            c.cells[4] = Neighbour{m, c.energy, c.state,c.development};
            const auto p = colony_plan(c);
            require(p.count <= 4U, "unbounded proposal count");
            require(equal(p, colony_plan(c)), "planner depends on uncontrolled random state");
            const auto tint = colony_color(m,c.energy,c.state,c.x,c.y);
            require(tint[3] == 255U, "native colony projection lost tissue opacity");
            if (role(c.state) == Role::Dead || role(c.state) == Role::Dormant)
                require(p.count == 0U, "terminal tissue continued planning growth");
            for (unsigned i = 0; i < p.count; ++i) {
                const auto& b = p.buds[i];
                require(b.dx >= -1 && b.dx <= 1 && b.dy >= -1 && b.dy <= 1,
                        "proposal exceeded native write radius");
                require(b.dx != 0 || b.dy != 0, "planner proposed replacing its source");
                require(b.phase < 4U, "phase exceeds compact state domain");
                require(b.max_packet<=16U,"planner exceeds bounded native nutrient packet");
                require(b.species == Material::Empty || b.species == m,
                        "colony unexpectedly manufactured another species");
                for (unsigned j = 0; j < i; ++j)
                    require(p.buds[j].dx != b.dx || p.buds[j].dy != b.dy,
                            "duplicate child port can receive resource twice");
            }
        }
}
void ecology_boundaries() {
    Context fern; fern.species = Material::FloatingFern;
    fern.state = encode(Role::Anchor,0,0); fern.energy = 255U;
    auto p = colony_plan(fern);
    require(!port(p,-1,0) && !port(p,1,0), "dry fern invented an airborne surface mat");
    fern.cells[6].material = Material::Water;
    p = colony_plan(fern);
    require(port(p,-1,0) && !port(p,1,0), "fern ignored asymmetric real water support");
    fern.cells[8].material = Material::Brine;
    p = colony_plan(fern);
    require(port(p,-1,0) && port(p,1,0) && p.aquatic, "wet fern lost surface expansion");
    for (unsigned i = 0; i < p.count; ++i) if (p.buds[i].dy == 0)
        require(p.buds[i].role == Role::Branch && p.buds[i].weight > 0U,
                "surface runner cannot receive parent resource");

    Context deep; deep.species = Material::MeadowGrass; deep.x = 71; deep.y = 100;
    deep.state = encode(Role::Root,0,3); deep.energy = 64U;
    for (auto& n : deep.cells) n.material = Material::PackedEarth;
    deep.cells[1] = Neighbour{deep.species,8U,encode(Role::Root,0,2)};
    deep.cells[4] = Neighbour{deep.species,deep.energy,deep.state};
    require(colony_plan(deep).count == 0U,
            "deep holdfast treated a parent root as exposed topsoil and branched forever");

    Context vine; vine.species = Material::ClimbingVine; vine.x = 20; vine.y = 40;
    vine.state = encode(Role::Stem,4,0); vine.energy = 255U;
    vine.cells[5].material = Material::Glass;
    const auto attached = colony_plan(vine);
    bool ascending = false;
    for (unsigned i = 0; i < attached.count; ++i) ascending |= attached.buds[i].dy < 0;
    require(ascending, "wall-attached vine lost its climbing path");
    vine.cells[5].material = Material::Empty;
    const auto detached = colony_plan(vine);
    bool bridge = false;
    for (unsigned i = 0; i < detached.count; ++i)
        bridge |= detached.buds[i].role == Role::Branch && detached.buds[i].dy == 0;
    require(bridge, "vine cannot start a bounded bridge after losing external attachment");
    for (unsigned i = 0; i < detached.count; ++i) {
        const auto& bud = detached.buds[i];
        if (bud.role != Role::Branch) continue;
        const auto index = static_cast<std::size_t>((bud.dy+1)*3+bud.dx+1);
        vine.cells[index] = Neighbour{vine.species,12U,
            encode(Role::Branch,direction(-bud.dx,-bud.dy),bud.phase),bud.development};
        const auto continuing = colony_plan(vine);
        bool retained = false;
        for (unsigned j = 0; j < continuing.count; ++j)
            retained |= continuing.buds[j].dx == bud.dx && continuing.buds[j].dy == bud.dy &&
                continuing.buds[j].role == Role::Branch && continuing.buds[j].phase == bud.phase &&
                continuing.buds[j].development == bud.development;
        require(retained,"vine rewrote its existing bridge port as another tissue role");
    }
    for (const auto species : {Material::MarshReed, Material::GiantKelp}) {
        Context dry; dry.species = species; dry.energy = 255U;
        dry.state = encode(Role::Anchor,0,0);
        dry.cells[7].material = Material::PackedEarth;
        require(colony_plan(dry).count == 0U,"aquatic seed initiated a dry aerial colony");
        dry.cells[6].material = Material::Water;
        require(colony_plan(dry).count > 0U,"wet contact did not admit an aquatic seed");
    }
    for (const auto tissue : {Role::Stem, Role::Branch, Role::Twig}) {
        Context kelp; kelp.species = Material::GiantKelp; kelp.energy = 255U;
        kelp.x = 64; kelp.y = 96; kelp.state = encode(tissue,4,tissue == Role::Stem ? 2U : 0U);
        require(colony_plan(kelp).count == 0U,"kelp front extended into unbounded dry air");
        kelp.cells[3].material = Material::Water;
        const auto wet_plan = colony_plan(kelp);
        require(wet_plan.count > 0U,"wet kelp front lost active growth");
        const auto child = wet_plan.buds[0];
        const auto index = static_cast<std::size_t>((child.dy+1)*3+child.dx+1);
        kelp.cells[3].material = Material::Empty;
        kelp.cells[index] = Neighbour{kelp.species,0U,
            encode(child.role,direction(-child.dx,-child.dy),child.phase)};
        const auto dry_plan = colony_plan(kelp);
        require(dry_plan.count == 1U && port(dry_plan,child.dx,child.dy),
                "dry kelp stranded an exact existing child or admitted a new dry port");
        kelp.cells[index].state = encode(child.role,direction(child.dx,child.dy),child.phase);
        require(colony_plan(kelp).count == 0U,"kelp adopted a neighbouring colony as its own child");
        kelp.cells[3].material = Material::Brine;
        require(colony_plan(kelp).count > 0U,"restored wet contact did not wake kelp morphology");
    }
    Context bridge_kelp; bridge_kelp.species = Material::GiantKelp;
    bridge_kelp.energy = 255U; bridge_kelp.x = 50; bridge_kelp.y = 99;
    for (unsigned dry_steps = 0; dry_steps < 3U; ++dry_steps) {
        bridge_kelp.state = encode(Role::Stem,4,dry_steps);
        const auto plan = colony_plan(bridge_kelp);
        if (dry_steps == 2U) {
            require(plan.count == 0U,"kelp dry bridge wrapped its finite phase budget");
        } else {
            require(plan.count == 1U && plan.buds[0].role == Role::Stem &&
                    plan.buds[0].phase == dry_steps+1U,"kelp bridge lost its finite dry-step debit");
        }
    }
    bridge_kelp.state = encode(Role::Stem,4,2);
    bridge_kelp.cells[0].material = Material::Water;
    bridge_kelp.cells[1].material = Material::Glass;
    const auto avoided = colony_plan(bridge_kelp);
    bool around = false;
    for (unsigned i = 0; i < avoided.count; ++i)
        around |= avoided.buds[i].role == Role::Stem && avoided.buds[i].dx != 0 &&
                  avoided.buds[i].dy == -1 && avoided.buds[i].phase == 0U;
    require(around,"wet kelp cannot turn locally around a blocked upward port");
}

void second_generation_development() {
    // Phase-three legacy leaf endpoints are complete anatomy, not sinks for
    // the default sixteen-credit transport packet.
    for(const auto species:{Material::MeadowGrass,Material::MarshReed,Material::BrambleShrub,
            Material::CarpetMoss,Material::GiantKelp,Material::FloatingFern}) {
        Context leaf;leaf.species=species;leaf.energy=64U;leaf.x=80;leaf.y=100;
        leaf.state=encode(Role::Foliage,6,2);leaf.cells[3].material=Material::Water;
        const auto growing=colony_plan(leaf);
        for(unsigned i=0;i<growing.count;++i) if(growing.buds[i].role==Role::Foliage) {
            require(growing.buds[i].max_packet<=4U,"short legacy leaf reserves a full transport packet");
            if(growing.buds[i].phase==3U)
                require(growing.buds[i].weight==0U && growing.buds[i].max_packet==0U,
                    "terminal legacy leaf parks finite developmental resources");
        }
        leaf.state=encode(Role::Foliage,6,3);
        require(colony_plan(leaf).count==0U,"legacy phase-three leaf is not terminal");
    }
    for(const auto species:{Material::FernBracken,Material::BambooReed,Material::HangingEpiphyte}) {
        for(unsigned left:{0U,1U,17U,64U,255U}) {
            Context c;c.species=species;c.x=97;c.y=110;c.energy=64U;
            c.state=encode(Role::Stem,4,0);c.development=static_cast<std::uint8_t>(left);
            const auto p=colony_plan(c);
            unsigned leaders=0;
            for(unsigned i=0;i<p.count;++i) {
                const auto& b=p.buds[i];
                if(b.role==Role::Stem) {
                    ++leaders;
                    const bool epiphyte=species==Material::HangingEpiphyte;
                    require(left>0U && b.development==(epiphyte?left:left-1U),
                        "developmental axis did not debit its finite segment extent");
                    if(epiphyte) require(b.phase==1U && b.max_packet==8U,
                        "long epiphyte segment lost its bounded substep or packet demand");
                }
            }
            require(leaders==(left>0U?1U:0U),"finite axis wrapped or lost its next segment");
        }
    }
    Context second_step;second_step.species=Material::HangingEpiphyte;
    second_step.state=encode(Role::Stem,0,1);second_step.development=17U;
    bool next_segment=false;
    const auto descent=colony_plan(second_step);
    for(unsigned i=0;i<descent.count;++i) if(descent.buds[i].role==Role::Stem) {
        next_segment=true;
        require(descent.buds[i].phase==0U && descent.buds[i].development==16U,
            "epiphyte second substep failed to debit its finite developmental unit");
    }
    require(next_segment,"epiphyte lost its finite next segment");
    for(const auto species:{Material::FloatingFern,Material::WaterLily}) {
        Context c;c.species=species;c.energy=96U;c.state=encode(Role::Branch,6,0);
        c.cells[5]=Neighbour{species,0U,encode(Role::Branch,6,0),0U};
        c.cells[8]=Neighbour{species,8U,encode(Role::Root,0,1),3U};
        const auto retained=colony_plan(c);
        require(port(retained,1,0),"root displacement disconnected an exact surface-runner nutrient port");
        require(!port(retained,-1,0),"surface-runner retention admitted new dry spread");
        c.cells[5].state=encode(Role::Branch,2,0);
        require(!port(colony_plan(c),1,0),"surface-runner retention adopted a competing plant");
    }
    Context wall_vine;wall_vine.species=Material::ClimbingVine;wall_vine.x=128;wall_vine.y=150;
    wall_vine.state=encode(Role::Stem,4,1);wall_vine.energy=80U;
    for(unsigned slot:{2U,5U,8U})wall_vine.cells[slot].material=Material::Glass;
    const auto canopy=colony_plan(wall_vine);
    bool outside=false;
    for(unsigned i=0;i<canopy.count;++i) if(canopy.buds[i].role==Role::Foliage) {
        outside|=canopy.buds[i].dx<0;
        require(canopy.buds[i].dx<0,"wall vine attempted its leaf canopy inside the backing wall");
    }
    require(outside,"wall vine did not expose a leaf canopy away from its support");
    for(const auto species:{Material::ClimbingVine,Material::FernBracken,Material::BambooReed,Material::WaterLily,Material::HangingEpiphyte}) {
        Context leaf;leaf.species=species;leaf.energy=32U;leaf.state=encode(Role::Foliage,6,0);leaf.development=1U;
        const auto p=colony_plan(leaf);
        require(p.count!=0U,"last developmental leaflet was skipped instead of paid");
        for(unsigned i=0;i<p.count;++i) if(p.buds[i].role==Role::Foliage)
            require(p.buds[i].development==0U && p.buds[i].weight==0U && p.buds[i].max_packet==0U,
                "completed leaflet continues receiving finite resource packets");
    }
    Context detached_vine;detached_vine.species=Material::ClimbingVine;detached_vine.energy=96U;
    detached_vine.state=encode(Role::Twig,0,0);
    for(unsigned left:{0U,1U,32U,72U}) {
        detached_vine.development=static_cast<std::uint8_t>(left);
        const auto p=colony_plan(detached_vine);
        unsigned axes=0U;
        for(unsigned i=0;i<p.count;++i) if(p.buds[i].role==Role::Twig) {
            ++axes;
            require(left>0U && p.buds[i].development==left-1U,
                "hanging vine axis did not debit its finite extent");
        }
        require(axes==(left>0U?1U:0U),"hanging vine became an unbounded axis");
    }
    Context epiphyte;epiphyte.species=Material::HangingEpiphyte;epiphyte.energy=224U;
    epiphyte.state=encode(Role::Anchor,0,0);epiphyte.cells[1].material=Material::Wood;
    for(const auto host:{Material::Wood,Material::BroadOak,Material::Stone}) {
        epiphyte.cells[1].material=host;
        const auto p=colony_plan(epiphyte);
        for(unsigned i=0;i<p.count;++i)require(p.buds[i].role!=Role::Root,
            "epiphyte fabricated a nutrient holdfast from structural host material");
    }
    epiphyte.cells[1].material=Material::PackedEarth;
    const auto holdfast=colony_plan(epiphyte);
    require(holdfast.buds[0].role==Role::Root && holdfast.buds[0].development<=16U,
        "epiphyte did not prioritize a finite real humus holdfast");
    Context bamboo;bamboo.species=Material::BambooReed;bamboo.energy=48U;
    bamboo.state=encode(Role::Stem,4,0);bamboo.development=71U;
    const auto cane=colony_plan(bamboo);
    require(port(cane,-1,0)&&port(cane,1,0),"bamboo culm lost physical sheath width");
    for(unsigned i=0;i<cane.count;++i) if(cane.buds[i].dy==0)
        require(cane.buds[i].role==Role::Dormant&&cane.buds[i].weight==0U,
                "bamboo sheath became an unbounded growing axis");
    Context lily;lily.species=Material::WaterLily;lily.energy=255U;lily.state=encode(Role::Anchor,0,0);
    require(colony_plan(lily).count==0U,"water lily ignored dry germination refusal");
    lily.cells[6].material=Material::Water;
    const auto pads=colony_plan(lily);
    require(port(pads,-1,0)&&!port(pads,1,0),"water lily ignored asymmetric real liquid support");
    require(pads.aquatic,"water lily bypassed conserved aquatic admission");
    Context bracken;bracken.species=Material::FernBracken;bracken.energy=255U;bracken.state=encode(Role::Anchor,0,0);
    unsigned different=0;
    for(int x=20;x<40;++x) {
        bracken.x=x;const auto a=colony_plan(bracken);
        bracken.x=x+1;const auto b=colony_plan(bracken);
        different+=!equal(a,b);
    }
    require(different>=15U,"fern individuals retained identical developmental silhouettes");
}

} // namespace

int main() {
    try {
        bounded_deterministic_contract(); ecology_boundaries(); second_generation_development();
        std::cout << "MEGAFLORA_COLONY_PLANS: PASS checks=" << checks << '\n';
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "MEGAFLORA_COLONY_PLANS: FAIL " << e.what() << '\n';
        return 1;
    }
}
