#pragma once

#include "cybersand/behaviours.hpp"

namespace cybersand {

// Bounded opt-in fixtures on existing IDs. This is a development evaluation
// profile, not a catalogue, a default material law, or the donor's 40-material
// portfolio. Configure before painting these materials; removal while occupied
// refuses rather than reinterpreting their compact state.
[[nodiscard]] constexpr std::array<BehaviourProfile, 7> behaviour_evaluation_profiles() noexcept {
    std::array<BehaviourProfile, 7> rows{};
    rows[0].material = Material::Rust;
    rows[0].primitives = kBehaveLattice;
    rows[0].span = 3;
    rows[1].material = Material::Paste;
    rows[1].primitives = kBehaveSignal;
    rows[1].signal_trigger.add(Material::Metal);
    rows[1].signal_target.add(Material::Wood);
    rows[1].signal_product = Material::Fire;
    rows[2].material = Material::Mite;
    rows[2].primitives = kBehaveWander | kBehaveCarry;
    rows[2].carry = Material::Sand;
    rows[2].deposit_at.add(Material::Sand);
    rows[3].material = Material::Seed;
    rows[3].primitives = kBehaveMetabolise | kBehaveReplicate;
    rows[3].food.add(Material::Wood);
    rows[3].starve_chance_log2 = 3;
    rows[4].material = Material::Cobblestone;
    rows[4].primitives = kBehaveGrow;
    rows[4].grow_weights = {1, 0, 1, 4};
    rows[4].initial_growth = 24;
    rows[5].material = Material::Stone;
    rows[5].primitives = kBehaveClump;
    rows[5].clump_reach = 2;
    rows[5].crumble_chance_log2 = 10;
    rows[6].material = Material::CopperPipe;
    rows[6].primitives = kBehaveWander | kBehaveSeek | kBehaveAlign;
    rows[6].flies = true;
    rows[6].sense_radius = 2; // within the unchanged multiworker read domain
    rows[6].repel.add_classes(kClassHot);
    return rows;
}

}  // namespace cybersand
