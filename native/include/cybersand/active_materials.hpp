#pragma once

// Provisional active materials (draft PR #963): behaviour profiles for the
// NaniteSwarm, SynthAnt, FuseWire and ScaffoldFoam materials. Installed with
// World::set_behaviour_profiles(active_material_profiles()) — the Godot
// launch flag `--active-materials` does this. Tuning is provisional.

#include <array>

#include "cybersand/behaviours.hpp"

namespace cybersand {

// Every Signal material couples to the others: an excited neighbour of any of
// these triggers a pulse (circuits across materials).
[[nodiscard]] constexpr MaterialSet signal_materials() noexcept {
    MaterialSet set{};
    set.add(Material::FuseWire).add(Material::TripwireGel).add(Material::PulsarMoss)
        .add(Material::HiveComb).add(Material::GateWax).add(Material::Mycelium)
        .add(Material::WetSenseMoss).add(Material::ExtruderNode).add(Material::ArcCoil);
    return set;
}

[[nodiscard]] constexpr MaterialSet with_signals(MaterialSet set) noexcept {
    const auto signals = signal_materials();
    for (std::size_t i = 0; i < set.bits.size(); ++i) set.bits[i] |= signals.bits[i];
    return set;
}

[[nodiscard]] constexpr std::array<BehaviourProfile, 40> active_material_profiles() noexcept {
    std::array<BehaviourProfile, 40> rows{};

    // Nanite swarm: flying flock drawn to Metal, scattering from heat.
    auto& nanite = rows[0];
    nanite.material = Material::NaniteSwarm;
    nanite.primitives = kBehaveWander | kBehaveSeek | kBehaveAlign;
    nanite.flies = true;
    nanite.attract.add(Material::Metal);
    nanite.repel.add_classes(kClassHot);
    nanite.move_chance_log2 = 1;
    nanite.turn_chance_log2 = 3;
    nanite.sense_radius = 24;
    nanite.probes = 3;

    // Synth-ant: surface crawler that gathers loose Sand into mounds and
    // keeps away from heat and liquids.
    auto& ant = rows[1];
    ant.material = Material::SynthAnt;
    ant.primitives = kBehaveWander | kBehaveSeek | kBehaveCarry;
    ant.carry = Material::Sand;
    ant.deposit_at.add(Material::Sand);
    ant.repel.add_classes(kClassHot | kClassLiquid);
    ant.sense_radius = 4;
    ant.probes = 2;
    ant.move_chance_log2 = 1;
    ant.turn_chance_log2 = 4;
    ant.pickup_chance_log2 = 1;
    ant.pickup_max_neighbours = 0;  // take strays, build onto heaps

    // Fuse wire: heat or a Spark sends a pulse along the wire; where the
    // pulse touches Gunpowder or anything combustible it lights it.
    auto& fuse = rows[2];
    fuse.material = Material::FuseWire;
    fuse.primitives = kBehaveSignal;
    fuse.signal_trigger = with_signals(MaterialSet{}.add_classes(kClassHot));
    fuse.signal_target.add(Material::Gunpowder).add_classes(kClassCombustible);
    fuse.signal_product = Material::Fire;
    fuse.refractory = 6;

    // Scaffold foam: self-supporting structure; cantilevers reach 6 cells and
    // anything cut off from support collapses.
    auto& foam = rows[3];
    foam.material = Material::ScaffoldFoam;
    foam.primitives = kBehaveLattice;
    foam.span = 6;

    // Rust mite: eats Rust and leaves Metal behind (repair swarm). Multiplies
    // while fed; with no Rust left the colony starves into Dust.
    auto& mite = rows[4];
    mite.material = Material::RustMite;
    mite.primitives = kBehaveWander | kBehaveSeek | kBehaveMetabolise | kBehaveReplicate;
    mite.attract.add(Material::Rust);
    mite.repel.add_classes(kClassHot);
    mite.food.add(Material::Rust);
    mite.food_waste = Material::Metal;
    mite.food_energy = 40;
    mite.starve_chance_log2 = 3;
    mite.replicate_energy = 200;
    mite.move_chance_log2 = 1;

    // Firefighter drone: flies toward heat and snuffs Fire into Smoke. Fire is
    // its fuel; once the fires are out the drones run down and drop as Dust.
    auto& drone = rows[5];
    drone.material = Material::FirefighterDrone;
    drone.primitives = kBehaveWander | kBehaveSeek | kBehaveMetabolise;
    drone.flies = true;
    drone.attract.add_classes(kClassHot);
    drone.sense_radius = 16;
    drone.probes = 3;
    drone.food.add(Material::Fire);
    drone.food_waste = Material::Smoke;
    drone.food_energy = 24;
    drone.starve_chance_log2 = 4;

    // Tripwire gel: any agent touching it sends a pulse; the pulse lights
    // touching Gunpowder or combustibles (traps, alarms, chain charges).
    auto& trip = rows[6];
    trip.material = Material::TripwireGel;
    trip.primitives = kBehaveSignal;
    trip.signal_trigger = with_signals(MaterialSet{}.add_classes(kClassAgent));
    trip.signal_target.add(Material::Gunpowder).add_classes(kClassCombustible);
    trip.signal_product = Material::Fire;
    trip.refractory = 10;

    // Brine coral: a supported reef that grows into Brine and drinks it (the
    // pool level falls as the reef grows). Unsupported growth falls; starved
    // coral crumbles to Sand. Salt waste was tried: it walled the coral in
    // and stopped growth. (No Water is created: Water is ledger-owned.)
    auto& coral = rows[7];
    coral.material = Material::BrineCoral;
    coral.primitives = kBehaveLattice | kBehaveMetabolise | kBehaveReplicate;
    coral.span = 3;
    coral.food.add(Material::Brine);
    coral.food_waste = Material::Empty;
    coral.food_energy = 30;
    coral.starve_chance_log2 = 6;
    coral.remains = Material::Sand;
    coral.replicate_energy = 150;
    coral.replicate_into.add(Material::Brine);

    // Pulsar moss: a clock. Every blob pulses every 60 ticks and drives any
    // touching circuit material.
    auto& pulsar = rows[8];
    pulsar.material = Material::PulsarMoss;
    pulsar.primitives = kBehaveSignal;
    pulsar.autofire_period = 60;
    pulsar.signal_trigger = signal_materials();
    pulsar.refractory = 8;

    // Hive comb: a spawner. Each pulse (its own slow clock or a circuit)
    // hatches synth-ants into empty cells beside it.
    auto& hive = rows[9];
    hive.material = Material::HiveComb;
    hive.primitives = kBehaveSignal;
    hive.autofire_period = 240;
    hive.signal_trigger = signal_materials();
    hive.signal_target.add(Material::Empty);
    hive.signal_product = Material::SynthAnt;
    hive.refractory = 20;

    // Gate wax: a switch. Each gate cell relays pulses only while it touches
    // Metal or a creature (an AND gate with a moving or placeable key); keep
    // gates short or lay the key along them.
    auto& gate = rows[10];
    gate.material = Material::GateWax;
    gate.primitives = kBehaveSignal;
    gate.signal_trigger = signal_materials();
    gate.signal_enable.add(Material::Metal).add_classes(kClassAgent);
    gate.refractory = 4;

    // Mycelium: a living wire. It spreads only by digesting touching Wood into
    // more mycelium (never into air), conducts pulses, and once the Wood is
    // gone slowly starves to Dust. (Eat-to-Dust plus Replicate was tried: it
    // ate its own growth medium and stalled.)
    auto& myc = rows[11];
    myc.material = Material::Mycelium;
    myc.primitives = kBehaveSignal | kBehaveMetabolise;
    myc.signal_trigger = with_signals(MaterialSet{}.add_classes(kClassHot));
    myc.refractory = 6;
    myc.food.add(Material::Wood);
    myc.food_waste = Material::Mycelium;
    myc.food_energy = 8;
    myc.starve_chance_log2 = 7;

    // Hunter wasp: a flying predator. It hunts any other creature (agent
    // class), multiplies while prey lasts and starves to Dust without it,
    // giving predator-prey cycles with ants, mites, nanites and drones.
    auto& wasp = rows[12];
    wasp.material = Material::HunterWasp;
    wasp.primitives = kBehaveWander | kBehaveSeek | kBehaveMetabolise | kBehaveReplicate;
    wasp.flies = true;
    wasp.attract.add_classes(kClassAgent);
    wasp.repel.add_classes(kClassHot);
    wasp.sense_radius = 12;
    wasp.probes = 3;
    wasp.food.add_classes(kClassAgent);
    wasp.food_waste = Material::Empty;
    wasp.food_energy = 60;
    wasp.starve_chance_log2 = 3;
    wasp.replicate_energy = 230;
    wasp.move_chance_log2 = 1;

    // Wet-sense moss: a flood sensor. Any liquid touching it sends a pulse
    // into the circuit.
    auto& wet = rows[13];
    wet.material = Material::WetSenseMoss;
    wet.primitives = kBehaveSignal;
    wet.signal_trigger = with_signals(MaterialSet{}.add_classes(kClassLiquid));
    wet.refractory = 12;

    // Extruder node: each pulse extrudes Scaffold foam into the empty cells
    // around it, so circuits can build (and, with foam's support rule, the
    // builds stay physical).
    auto& extruder = rows[14];
    extruder.material = Material::ExtruderNode;
    extruder.primitives = kBehaveSignal;
    extruder.signal_trigger = signal_materials();
    extruder.signal_target.add(Material::Empty);
    extruder.signal_product = Material::ScaffoldFoam;
    extruder.refractory = 10;

    // Arc coil: each pulse throws Sparks into the empty cells around it.
    // Sparks are hot, so they jump a pulse across a small gap to fuse wire,
    // light Gunpowder or ignite fuel: wireless links and igniters.
    auto& arc = rows[15];
    arc.material = Material::ArcCoil;
    arc.primitives = kBehaveSignal;
    arc.signal_trigger = signal_materials();
    arc.signal_target.add(Material::Empty);
    arc.signal_product = Material::Spark;
    arc.refractory = 16;

    // Self-clumping powders (Clump primitive).
    // Cling sand: the owner's favourite ENDAMPEN accident kept as its own
    // material. Grains bound sideways to resting grains hold, so diagonal
    // staircase beams and short overhangs stand and crumble away slowly.
    auto& cling = rows[16];
    cling.material = Material::ClingSand;
    cling.primitives = kBehaveClump;
    cling.clump_reach = 2;
    cling.crumble_chance_log2 = 14;  // one loss can drop everything above it, so keep it rare
    cling.clump_slide_log2 = 4;

    // Magnet grit: loose resting grains creep toward each other and gather
    // into lumps.
    auto& grit = rows[17];
    grit.material = Material::MagnetGrit;
    grit.primitives = kBehaveClump;
    grit.clump_reach = 1;
    grit.gather_radius = 12;
    grit.clump_slide_log2 = 2;

    // Tar pellets: stick to walls, ceilings and each other, and drip off
    // slowly.
    auto& tar = rows[18];
    tar.material = Material::TarPellet;
    tar.primitives = kBehaveClump;
    tar.clump_reach = 1;
    tar.clump_any = true;
    tar.crumble_chance_log2 = 10;
    tar.clump_slide_log2 = 6;

    // Frost bloom: diffusion-limited aggregation. Jittering grains freeze on
    // touching the frozen crystal, growing branching snowflake trees.
    auto& frost = rows[19];
    frost.material = Material::FrostBloom;
    frost.primitives = kBehaveClump;
    frost.clump_freeze = true;

    // Plant-like growth (Grow primitive). Weights are {+x, down, -x, up}.
    const auto grower = [&](std::size_t i, Material m, std::array<std::uint8_t, 4> weights,
                            std::uint8_t chance_log2, std::uint8_t branch_log2) -> BehaviourProfile& {
        auto& row = rows[i];
        row.material = m;
        row.primitives = kBehaveGrow;
        row.grow_weights = weights;
        row.grow_chance_log2 = chance_log2;
        row.branch_chance_log2 = branch_log2;
        return row;
    };
    // Vine creeper: climbs and creeps along surfaces (must touch something).
    grower(20, Material::VineCreeper, {3, 1, 3, 4}, 2, 4).grow_hug = true;
    // Bramble tree: grows upward and branches often into a small tree.
    grower(21, Material::BrambleTree, {2, 0, 2, 6}, 2, 2);
    // Root tendril: spreads downward through Sand and Dust only.
    {
        auto& root = grower(22, Material::RootTendril, {1, 5, 1, 0}, 2, 3);
        root.grow_into.add(Material::Sand).add(Material::Dust);
        root.grow_into_empty = false;
    }
    // Brine kelp: rises through Brine and stops at the surface.
    {
        auto& kelp = grower(23, Material::BrineKelp, {1, 0, 1, 8}, 1, 5);
        kelp.grow_into.add(Material::Brine);
        kelp.grow_into_empty = false;
    }
    // Lichen crust: a thin crust spreading over surfaces.
    {
        auto& lichen = grower(24, Material::LichenCrust, {4, 1, 4, 1}, 3, 2);
        lichen.grow_hug = true;
        lichen.crowd_max = 1;
    }
    // Quartz needle: grows almost straight up, with rare side steps.
    grower(25, Material::QuartzNeedle, {1, 0, 1, 12}, 1, 4);
    // Stalactite: hangs straight down from where it is seeded (a ceiling).
    grower(26, Material::Stalactite, {0, 1, 0, 0}, 3, 0);
    // Mold bloom: grows out in every direction into a small rosette.
    grower(27, Material::MoldBloom, {1, 1, 1, 1}, 1, 1).crowd_max = 1;

    // Second plant set.
    // Weeping willow: grows up, then its last 20 cells droop down and out.
    {
        auto& willow = grower(28, Material::WeepingWillow, {2, 0, 2, 6}, 2, 3);
        willow.late_below = 20;
        willow.late_weights = {2, 5, 2, 0};
    }
    // Firework bloom: a burst of branches whose tips are Gunpowder buds.
    {
        auto& bloom = grower(29, Material::FireworkBloom, {2, 0, 2, 5}, 1, 1);
        bloom.grow_end = Material::Gunpowder;
    }
    // Magma vine: grows only through Lava (a heat-loving kelp).
    {
        auto& magma = grower(30, Material::MagmaVine, {2, 1, 2, 3}, 2, 3);
        magma.grow_into.add(Material::Lava);
        magma.grow_into_empty = false;
    }
    // Strangler fig: grows only through Wood, hollowing trees from inside.
    {
        auto& fig = grower(31, Material::StranglerFig, {2, 2, 2, 3}, 2, 3);
        fig.grow_into.add(Material::Wood);
        fig.grow_into_empty = false;
    }
    // Frost fern: feathery frost that creeps only along Ice.
    {
        auto& fern = grower(32, Material::FrostFern, {3, 2, 3, 2}, 2, 2);
        fern.grow_hug = true;
        fern.hug_set.add(Material::Ice);
    }
    // Seed-pod tree: its branch tips drop game Seeds, which sprout Plants.
    {
        auto& pod = grower(33, Material::SeedPodTree, {2, 0, 2, 5}, 2, 2);
        pod.grow_end = Material::Seed;
    }
    // Shoot reed: shoots straight up, fast, unbranched.
    grower(34, Material::ShootReed, {0, 0, 0, 1}, 0, 0);
    // Sea fan: a flat fan spreading sideways and up through Brine.
    {
        auto& fan = grower(35, Material::SeaFan, {4, 0, 4, 3}, 2, 2);
        fan.grow_into.add(Material::Brine);
        fan.grow_into_empty = false;
    }
    // Third plant set.
    // Hanging ivy: drapes down from where it is seeded, branching.
    grower(36, Material::HangingIvy, {1, 4, 1, 0}, 2, 3);
    // Cactus: a short upright stem with occasional arms.
    grower(37, Material::Cactus, {1, 0, 1, 8}, 2, 4);
    // Dune grass: upright branching tufts (owner: hugging Sand stopped it
    // after one cell, since blades leave the Sand at once).
    grower(38, Material::DuneGrass, {1, 0, 1, 6}, 1, 2).crowd_max = 1;
    // Mushroom: a stalk whose last 12 cells spread out and droop into a
    // downward fan / dome cap (owner feedback: the flat cap read wrong).
    {
        auto& shroom = grower(39, Material::Mushroom, {0, 0, 0, 1}, 1, 1);
        shroom.late_below = 12;
        shroom.late_weights = {3, 2, 3, 0};
        shroom.crowd_max = 2;
    }

    return rows;
}

}  // namespace cybersand
