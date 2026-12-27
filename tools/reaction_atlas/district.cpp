// Run with the same source file against the prerequisite and candidate World.
// Independent 72 x 52 pockets, integer positions. No viewport, scripts or Rapier.
#include "cybersand/world.hpp"
#include <cstdio>

namespace {
using M = cybersand::Material;
struct Pocket {
    cybersand::World world;
    int x, y;
    explicit Pocket(int shift) : x(8 + 11 * shift), y(8 + 3 * shift) {
        if (shift == -1) { x = 50; y = 61; }
        fill(-1, -1, 74, 1, M::Wall);
        fill(-1, 52, 74, 1, M::Wall);
        fill(-1, 0, 1, 52, M::Wall);
        fill(72, 0, 1, 52, M::Wall);
    }
    void fill(int left, int top, int width, int height, M m) {
        for (int i = left; i < left + width; ++i)
            for (int j = top; j < top + height; ++j)
                world.set(x + i, y + j, m);
    }
    int count(M m) const {
        int total = 0;
        for (int i = 0; i < 72; ++i)
            for (int j = 0; j < 52; ++j)
                total += world.get(x + i, y + j) == m;
        return total;
    }
    void step(int n) { while (n-- > 0) (void)world.tick(); }
};

void fire(M fuel) {
    int lost = 0, lit = 0;
    for (int shift = 0; shift < 24; ++shift) {
        Pocket b(shift);
        b.fill(15, 30, 30, 1, fuel);
        b.fill(14, 30, 1, 1, M::Fire);
        b.step(96);
        lit += b.world.stored_state_b(b.x + 15, b.y + 30) != 0;
        b.step(600);
        lost += 30 - b.count(fuel);
    }
    std::printf("fire %-20s %d/24 lit at 96, %d/720 consumed by 696\n",
                material_definition(fuel).name.data(), lit, lost);
}

void acid(M bed) {
    Pocket b(0);
    b.fill(0, 20, 72, 32, bed);
    b.fill(23, 19, 16, 1, M::Acid);
    b.step(180);
    std::printf("acid %-20s lost %d, remaining acid %d\n",
                material_definition(bed).name.data(), 72*32 - b.count(bed), b.count(M::Acid));
}

void lava(M bed) {
    Pocket b(0);
    b.fill(0, 45, 72, 7, bed);
    b.fill(8, 44, 56, 1, M::Lava);
    b.step(900);
    std::printf("lava %-20s liquid %d, granite %d\n",
                material_definition(bed).name.data(), b.count(M::Lava), b.count(M::GraniteBlock));
}

void atlas(int shift, bool active) {
    Pocket door(shift), flowers(shift);
    door.fill(0, 30, 72, 10, M::Wall);
    door.fill(34, 12, 4, 18, M::Wood);
    door.fill(0, 10, 72, 2, M::Wall);
    if (active) door.fill(33, 27, 1, 3, M::GreyGoo);
    door.step(600);
    flowers.fill(0, 44, 72, 8, M::RedBrick);
    for (int i = 8; i <= 64; i += 8) flowers.fill(i, 43, 1, 1, M::BloomClimber);
    if (active)
        for (int i = 6; i <= 54; i += 16) flowers.fill(i, 40, 1, 1, M::Bloomboing);
    flowers.step(600);
    std::printf("(%d,%d) %s R41D wood lost %d/72, R33C climber %d\n",
                door.x, door.y, active ? "active" : "control", 72 - door.count(M::Wood), flowers.count(M::BloomClimber));
}
}  // namespace

int main() {
    for (M m : {M::Wood, M::Cardboard, M::OakLog, M::MossWall}) fire(m);
    for (M m : {M::Concrete, M::RedBrick, M::GlazedLining, M::ChemicalGlass,
                M::PackedEarth, M::ReinforcedConcrete, M::SteelPlate}) acid(m);
    for (M m : {M::Concrete, M::Sand, M::Wall, M::Firebrick}) lava(m);
    for (int shift = -1; shift < 6; ++shift) {
        atlas(shift, false);
        atlas(shift, true);
    }
}
