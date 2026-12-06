#pragma once

// Provisional active materials (draft PR #963): behaviour profiles for the
// NaniteSwarm, SynthAnt, FuseWire and ScaffoldFoam materials. Installed with
// World::set_behaviour_profiles(active_material_profiles()) — the Godot
// launch flag `--active-materials` does this. Tuning is provisional.

#include <array>

#include "cybersand/behaviours.hpp"

namespace cybersand {

[[nodiscard]] constexpr std::array<BehaviourProfile, 8> active_material_profiles() noexcept {
    std::array<BehaviourProfile, 8> rows{};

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
    fuse.signal_trigger.add_classes(kClassHot);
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
    trip.signal_trigger.add_classes(kClassAgent);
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

    return rows;
}

}  // namespace cybersand
