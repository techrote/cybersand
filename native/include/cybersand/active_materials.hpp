#pragma once

// Provisional active materials (draft PR #963): behaviour profiles for the
// NaniteSwarm, SynthAnt, FuseWire and ScaffoldFoam materials. Installed with
// World::set_behaviour_profiles(active_material_profiles()) — the Godot
// launch flag `--active-materials` does this. Tuning is provisional.

#include <array>

#include "cybersand/behaviours.hpp"

namespace cybersand {

[[nodiscard]] constexpr std::array<BehaviourProfile, 4> active_material_profiles() noexcept {
    std::array<BehaviourProfile, 4> rows{};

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

    return rows;
}

}  // namespace cybersand
