#pragma once

// Composable material behaviour primitives (opt-in, default none).
//
// Each primitive is a reusable mechanism; future materials compose them through
// a BehaviourProfile row instead of each needing a hand-written kernel. Roles
// select materials through MaterialSet, which matches by material class (any
// hot, liquid, powder, solid, gas or agent material) as well as by explicit
// material, so a new material joins existing interactions by class without a
// pairwise rule for every other material.
//
// Profiles are supplied at runtime with World::set_behaviour_profiles (none by
// default, so with no profiles every existing rule and fixture is unchanged).
// A profiled material runs its primitives in place of its own rule kernel.
//
// Per-cell state ownership for a profiled material (its kernel is replaced):
//   state_a bits 0-7    energy (Metabolise / Replicate), else free
//   state_a bits 8-9    heading 0..3 = +x, +y, -x, -y (agent primitives)
//   state_a bit  10     carrying one grain of `carry` (Carry)
//   state_a bit  11     stuck/blocked memory (agent turn hint)
//   state_b             Signal: 0 rest, 1/2 excited (tick parity), 3.. refractory
//                       Lattice (if no Signal): support distance, 0 = grounded
// Signal and Lattice both use state_b and are mutually exclusive in one profile.
// Grow also owns state_b and runs alone. Carry cannot compose with life-cycle
// primitives: its single cargo bit cannot preserve a grain through starvation.
// Absorption and profiles cannot own the same material simultaneously.
// Clump owns state_b bit 0 (frozen) and runs alone (no Signal/Lattice/agents).
// Water quantity is ledger-accounted, so set_behaviour_profiles rejects rows
// that would create or destroy Water (food, waste, products, replicate_into).

#include <array>
#include <cstdint>

#include "cybersand/material.hpp"

namespace cybersand {

enum MaterialClass : std::uint8_t {
    kClassHot = 1U << 0U,       // Fire, Lava, Spark, MoltenGlass
    kClassLiquid = 1U << 1U,
    kClassPowder = 1U << 2U,
    kClassSolid = 1U << 3U,     // static solids (not Empty)
    kClassGas = 1U << 4U,
    kClassAgent = 1U << 5U,
    kClassCombustible = 1U << 6U,
};

// A set of materials: explicit members plus whole classes.
struct MaterialSet {
    std::array<std::uint64_t, kMaterialCapacity / 64> bits{};
    std::uint8_t classes = 0U;
    constexpr bool operator==(const MaterialSet&) const = default;

    constexpr MaterialSet& add(Material m) noexcept {
        const auto id = static_cast<unsigned>(m);
        if (id >= kMaterialCapacity) return *this;
        bits[id >> 6U] |= std::uint64_t{1} << (id & 63U);
        return *this;
    }
    constexpr MaterialSet& add_classes(std::uint8_t c) noexcept {
        classes = static_cast<std::uint8_t>(classes | c);
        return *this;
    }
    [[nodiscard]] constexpr bool empty() const noexcept {
        for (const auto word : bits) if (word != 0U) return false;
        return classes == 0U;
    }
};

enum BehaviourPrimitive : std::uint16_t {
    // Structural
    kBehaveLattice = 1U << 0U,     // holds while supported within `span` cells of ground
    // Signalling
    kBehaveSignal = 1U << 1U,      // excitable medium: pulses relay cell to cell
    // Agents (move as a unit; crawl on surfaces unless `flies`)
    kBehaveWander = 1U << 2U,      // persistent random walk
    kBehaveSeek = 1U << 3U,        // turn toward `attract`, away from `repel`
    kBehaveAlign = 1U << 4U,       // adopt neighbours' majority heading (flocking)
    kBehaveCarry = 1U << 5U,       // pick up `carry` grains, deposit beside `deposit_at`
    // Life cycle
    kBehaveMetabolise = 1U << 6U,  // eat `food` for energy, starve into `remains`
    kBehaveReplicate = 1U << 7U,   // spend energy to copy itself into empty space
    // Granular
    kBehaveClump = 1U << 8U,       // self-clumping powder (hold, crumble, gather, stick, freeze)
    kBehaveGrow = 1U << 9U,        // plant-like tip growth (static; state_b = remaining length)
};

struct BehaviourProfile {
    constexpr bool operator==(const BehaviourProfile&) const = default;
    Material material = Material::Empty;
    std::uint16_t primitives = 0U;

    // Lattice
    std::uint8_t span = 3;               // max support distance before collapse

    // Signal
    MaterialSet signal_trigger{};        // touching one of these excites a resting cell
    std::uint8_t refractory = 4;         // updates spent recovering after a pulse
    MaterialSet signal_target{};         // an excited cell converts touching members ...
    Material signal_product = Material::Empty;  // ... into this (Empty = no output)
    // A trigger or enable member that is itself a Signal material counts only
    // while it is excited (circuits couple across materials); any other member
    // counts by presence.
    MaterialSet signal_enable{};         // non-empty: rest cells fire only while touching one
    std::uint16_t autofire_period = 0;   // >0: rest cells self-fire every N ticks (clock)

    // Agents
    std::uint8_t move_chance_log2 = 0;   // move 1 update in 2^n (cadence; anti-jitter)
    std::uint8_t turn_chance_log2 = 3;   // random turn 1 update in 2^n
    bool flies = false;                  // no surface needed, no gravity
    MaterialSet attract{};
    MaterialSet repel{};
    std::uint8_t sense_radius = 6;       // probe distance for Seek
    std::uint8_t probes = 2;             // probes per update (bounded work)

    // Carry
    Material carry = Material::Empty;    // the one material it picks up
    MaterialSet deposit_at{};            // drops carried grains when touching these
    std::uint8_t pickup_chance_log2 = 2;
    // Only pick up grains with at most this many same-material 4-neighbours
    // (0 = isolated grains only: the classic clustering rule; 4 = any grain).
    std::uint8_t pickup_max_neighbours = 4;

    // Metabolise / Replicate
    MaterialSet food{};
    Material food_waste = Material::Empty;  // what eaten food becomes
    std::uint8_t food_energy = 48;
    std::uint8_t starve_chance_log2 = 5;    // lose 1 energy 1 update in 2^n
    Material remains = Material::Dust;      // what a starved agent becomes
    std::uint8_t replicate_energy = 160;    // needs this much; parent and child split it
    std::uint8_t initial_energy = 96;
    std::uint8_t initial_growth = 24; // bounded Grow tip state for existing material IDs
    // Replicate also grows into touching members of this set (default: Empty
    // only). Lets static colonies such as coral grow into a liquid.
    MaterialSet replicate_into{};
    bool replicate_into_empty = true;    // false: grows only by replacing replicate_into

    // Clump (a powder: falls and slides unless one of these holds it)
    std::uint8_t clump_reach = 0;        // 1-2: over a gap, holds if a same grain within reach sideways rests on anything
    std::uint8_t crumble_chance_log2 = 0;  // held grains let go 1 update in 2^n (0 = never; up to 14)
    std::uint8_t clump_slide_log2 = 0;   // slides diagonally only 1 update in 2^n
    bool clump_any = false;              // also sticks to any non-empty side or ceiling (tar)
    std::uint8_t gather_radius = 0;      // >0: resting loose grains creep toward same grains
    bool clump_freeze = false;           // diffusion-limited aggregation: freeze on touching the frozen cluster

    // Grow: a tip (state_b > 0, its remaining length; painted cells start
    // with the definition's initial_state_b) grows one cell into a weighted
    // random direction, the child inherits length - 1, and the parent
    // becomes inert stem. A tip with no open weighted direction goes dormant
    // (sleeps) and resumes when its surroundings change.
    std::array<std::uint8_t, 4> grow_weights{1, 1, 1, 1};  // +x, down, -x, up
    std::uint8_t grow_chance_log2 = 2;
    std::uint8_t branch_chance_log2 = 0;  // a second child 1 growth in 2^n (0 = never)
    std::uint8_t crowd_max = 0;           // max same 8-neighbours of a new cell beyond the tip's own stem
    bool grow_hug = false;                // new cells must touch a non-empty non-self cell
    MaterialSet grow_into{};              // also grows by replacing these
    bool grow_into_empty = true;
    // Once remaining length <= late_below (0 = never), use late_weights
    // instead (e.g. grow up, then droop like a willow).
    std::uint8_t late_below = 0;
    std::array<std::uint8_t, 4> late_weights{0, 1, 0, 0};
    Material grow_end = Material::Empty;  // last cell of a branch becomes this (fruit, buds); Empty = plant
    MaterialSet hug_set{};                // non-empty: grow_hug only counts these surfaces
};

inline constexpr std::size_t kMaxBehaviourProfiles = 40;
inline constexpr std::uint8_t kNoBehaviour = 0xFFU;

// State helpers (see the ownership table above).
[[nodiscard]] constexpr std::uint8_t behaviour_energy(std::uint16_t a) noexcept {
    return static_cast<std::uint8_t>(a & 0xFFU);
}
[[nodiscard]] constexpr std::uint8_t behaviour_heading(std::uint16_t a) noexcept {
    return static_cast<std::uint8_t>((a >> 8U) & 3U);
}
[[nodiscard]] constexpr bool behaviour_carrying(std::uint16_t a) noexcept {
    return (a & (1U << 10U)) != 0U;
}
[[nodiscard]] constexpr std::uint16_t behaviour_state(std::uint8_t energy, std::uint8_t heading,
                                                      bool carrying, bool stuck = false) noexcept {
    return static_cast<std::uint16_t>(energy | ((heading & 3U) << 8U) |
                                      (carrying ? (1U << 10U) : 0U) | (stuck ? (1U << 11U) : 0U));
}
inline constexpr std::uint8_t kSignalRest = 0U;
[[nodiscard]] constexpr bool signal_excited(std::uint8_t b) noexcept { return b == 1U || b == 2U; }

[[nodiscard]] constexpr std::uint64_t behaviour_profile_fingerprint(const BehaviourProfile& p) noexcept {
    std::uint64_t hash = 1469598103934665603ULL;
    const auto add = [&hash](std::uint64_t value) {
        for (unsigned i = 0; i < 8U; ++i) { hash ^= value & 255U; hash *= 1099511628211ULL; value >>= 8U; }
    };
    add(static_cast<std::uint64_t>(p.material));
    add(static_cast<std::uint64_t>(p.primitives));
    add(static_cast<std::uint64_t>(p.span));
    add(static_cast<std::uint64_t>(p.refractory));
    add(static_cast<std::uint64_t>(p.signal_product));
    add(static_cast<std::uint64_t>(p.autofire_period));
    add(static_cast<std::uint64_t>(p.move_chance_log2));
    add(static_cast<std::uint64_t>(p.turn_chance_log2));
    add(static_cast<std::uint64_t>(p.flies));
    add(static_cast<std::uint64_t>(p.sense_radius));
    add(static_cast<std::uint64_t>(p.probes));
    add(static_cast<std::uint64_t>(p.carry));
    add(static_cast<std::uint64_t>(p.pickup_chance_log2));
    add(static_cast<std::uint64_t>(p.pickup_max_neighbours));
    add(static_cast<std::uint64_t>(p.food_waste));
    add(static_cast<std::uint64_t>(p.food_energy));
    add(static_cast<std::uint64_t>(p.starve_chance_log2));
    add(static_cast<std::uint64_t>(p.remains));
    add(static_cast<std::uint64_t>(p.replicate_energy));
    add(static_cast<std::uint64_t>(p.initial_energy));
    add(static_cast<std::uint64_t>(p.initial_growth));
    add(static_cast<std::uint64_t>(p.replicate_into_empty));
    add(static_cast<std::uint64_t>(p.clump_reach));
    add(static_cast<std::uint64_t>(p.crumble_chance_log2));
    add(static_cast<std::uint64_t>(p.clump_slide_log2));
    add(static_cast<std::uint64_t>(p.clump_any));
    add(static_cast<std::uint64_t>(p.gather_radius));
    add(static_cast<std::uint64_t>(p.clump_freeze));
    add(static_cast<std::uint64_t>(p.grow_chance_log2));
    add(static_cast<std::uint64_t>(p.branch_chance_log2));
    add(static_cast<std::uint64_t>(p.crowd_max));
    add(static_cast<std::uint64_t>(p.grow_hug));
    add(static_cast<std::uint64_t>(p.grow_into_empty));
    add(static_cast<std::uint64_t>(p.late_below));
    add(static_cast<std::uint64_t>(p.grow_end));
    add(p.signal_trigger.classes); for (const auto word : p.signal_trigger.bits) add(word);
    add(p.signal_target.classes); for (const auto word : p.signal_target.bits) add(word);
    add(p.signal_enable.classes); for (const auto word : p.signal_enable.bits) add(word);
    add(p.attract.classes); for (const auto word : p.attract.bits) add(word);
    add(p.repel.classes); for (const auto word : p.repel.bits) add(word);
    add(p.deposit_at.classes); for (const auto word : p.deposit_at.bits) add(word);
    add(p.food.classes); for (const auto word : p.food.bits) add(word);
    add(p.replicate_into.classes); for (const auto word : p.replicate_into.bits) add(word);
    add(p.grow_into.classes); for (const auto word : p.grow_into.bits) add(word);
    add(p.hug_set.classes); for (const auto word : p.hug_set.bits) add(word);
    for (const auto weight : p.grow_weights) add(weight);
    for (const auto weight : p.late_weights) add(weight);
    return hash;
}

}  // namespace cybersand
