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
            x.phase != y.phase || x.weight != y.weight || x.species != y.species) return false;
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
        Material::GiantKelp, Material::FloatingFern};
    constexpr std::array substrate{Material::Empty, Material::PackedEarth,
        Material::Water, Material::Glass, Material::Wood, Material::InhibitorCell};
    for (auto m : species) for (unsigned state = 0; state < 256U; ++state)
        for (unsigned scene = 0; scene < 6U; ++scene) {
            Context c; c.species = m; c.x = static_cast<int>(state) - 128;
            c.y = 155 - static_cast<int>(state); c.energy = static_cast<std::uint8_t>(state);
            c.state = static_cast<std::uint8_t>(state);
            for (unsigned i = 0; i < 9U; ++i) c.cells[i].material = substrate[(i + scene) % 6U];
            c.cells[4] = Neighbour{m, c.energy, c.state};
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
            encode(Role::Branch,direction(-bud.dx,-bud.dy),bud.phase)};
        const auto continuing = colony_plan(vine);
        bool retained = false;
        for (unsigned j = 0; j < continuing.count; ++j)
            retained |= continuing.buds[j].dx == bud.dx && continuing.buds[j].dy == bud.dy &&
                continuing.buds[j].role == Role::Branch && continuing.buds[j].phase == bud.phase;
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
}
} // namespace

int main() {
    try {
        bounded_deterministic_contract(); ecology_boundaries();
        std::cout << "MEGAFLORA_COLONY_PLANS: PASS checks=" << checks << '\n';
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "MEGAFLORA_COLONY_PLANS: FAIL " << e.what() << '\n';
        return 1;
    }
}
