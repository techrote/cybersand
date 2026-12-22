#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
std::string current_case;
std::uint64_t assertions = 0;

void require(bool condition, const std::string& message) {
    ++assertions;
    if (!condition) throw std::runtime_error(current_case + ": " + message);
}

void step(World& world, int ticks) {
    for (int i = 0; i < ticks; ++i) (void)world.tick();
}

void rectangle(World& world, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) world.set(xx, yy, material);
}

void vessel(World& world, int x, int y, int width, int height) {
    rectangle(world, x, y, width, 1, Material::Wall);
    rectangle(world, x, y + height - 1, width, 1, Material::Wall);
    rectangle(world, x, y, 1, height, Material::Wall);
    rectangle(world, x + width - 1, y, 1, height, Material::Wall);
}

void pair_vessel(World& world, Material left, Material right, int x = 10, int y = 10) {
    rectangle(world, x - 1, y - 1, 4, 3, Material::Wall);
    world.set(x, y, left);
    world.set(x + 1, y, right);
}

std::uint64_t population(const World& world, Material material) {
    return world.quantity_ledger().material_cells[static_cast<std::uint8_t>(material)];
}

std::uint64_t budget(const World& world, Material material, RectI64 region) {
    std::uint64_t value = 0;
    for (auto y = region.y; y < region.y + region.height; ++y)
        for (auto x = region.x; x < region.x + region.width; ++x)
            if (world.stored_material(x, y) == material) value += world.stored_state_a(x, y);
    return value;
}

void descriptor_boundaries() {
    static_assert(static_cast<unsigned>(Material::FuelGas) == 132U);
    static_assert(static_cast<unsigned>(Material::GreyGoo) == 149U);
    static_assert(sizeof(Material) == 1U);
    require(!valid_material(10), "historical invalid slot became paintable");
    require(static_cast<unsigned>(Material::HeatShieldTile) == 131U, "old tail moved");
    for (unsigned id = 132; id <= 149; ++id) {
        const auto material = static_cast<Material>(id);
        const auto& definition = MaterialRules::descriptor(material);
        require(valid_material(static_cast<std::uint16_t>(id)) && definition.current_rule_available,
                "new material has no admitted descriptor");
        require(definition.maximum_write_radius <= 1U, "new write radius exceeded local contract");
    }
}

void gas_transport_ignition_and_expiry() {
    World rise;
    vessel(rise, 0, 0, 32, 32);
    rise.set(15, 16, Material::FuelGas);
    step(rise, 1);
    require(rise.stored_material(15, 15) == Material::FuelGas, "FuelGas did not rise into free air");
    World fall;
    vessel(fall, 0, 0, 32, 32);
    fall.set(15, 16, Material::FlammableVapour);
    step(fall, 1);
    require(fall.stored_material(15, 17) == Material::FlammableVapour, "heavy vapour did not pool downward");
    World sealed;
    pair_vessel(sealed, Material::FuelGas, Material::Wall);
    step(sealed, 2048);
    require(sealed.stored_material(10, 10) == Material::FuelGas, "sealed fuel inherited Smoke expiry");
    World vapour;
    pair_vessel(vapour, Material::FlammableVapour, Material::Wall);
    step(vapour, 1400);
    require(population(vapour, Material::FlammableVapour) == 0U, "blocked vapour did not expire");
    for (const auto gas : {Material::FuelGas, Material::FlammableVapour}) {
        World hot;
        pair_vessel(hot, gas, Material::Lava);
        step(hot, 8);
        require(population(hot, gas) == 0U && population(hot, Material::Fire) != 0U,
                "hot fuel did not ignite");
    }
}

void resin_and_aerogel() {
    World resin;
    pair_vessel(resin, Material::Resin, Material::Wall);
    require(resin.set_cell_state(10, 10, Material::Resin, 8, 0), "resin fixture refused");
    step(resin, 40);
    require(resin.stored_material(10, 10) == Material::CuredResin, "blocked resin cure starved");
    World accelerator;
    pair_vessel(accelerator, Material::Resin, Material::CuredResin);
    require(accelerator.set_cell_state(10, 10, Material::Resin, 16, 0), "accelerator fixture refused");
    step(accelerator, 20);
    require(accelerator.stored_material(10, 10) == Material::CuredResin, "cured neighbour failed to accelerate cure");
    World uncatalysed;
    pair_vessel(uncatalysed, Material::Resin, Material::Wall);
    require(uncatalysed.set_cell_state(10, 10, Material::Resin, 16, 0), "uncatalysed fixture refused");
    step(uncatalysed, 20);
    require(uncatalysed.stored_material(10, 10) == Material::Resin,
            "equal-budget control cured without the accelerating neighbour");
    World sorb;
    pair_vessel(sorb, Material::Aerogel, Material::Oil);
    step(sorb, 8);
    require(population(sorb, Material::Oil) == 0U &&
            (sorb.stored_material(10, 10) == Material::Resin || sorb.stored_material(10, 10) == Material::CuredResin),
            "Aerogel did not sorb its finite oil payload");
    World masked;
    pair_vessel(masked, Material::Aerogel, Material::Oil);
    masked.configure_transient_obstacles({0, 0, 128, 128});
    require(masked.set_transient_obstacle(11, 10, 1), "oil mask fixture refused");
    step(masked, 128);
    require(masked.stored_material(10, 10) == Material::Aerogel && masked.stored_material(11, 10) == Material::Oil,
            "Aerogel read through a body mask");
    masked.clear_transient_obstacles();
    step(masked, 8);
    require(population(masked, Material::Oil) == 0U, "unmasked sorption did not reawaken");
}

void finite_growth_and_long_idle() {
    World no_feed;
    vessel(no_feed, 0, 0, 128, 128);
    no_feed.set(63, 100, Material::NanoSeed);
    step(no_feed, 512);
    require(population(no_feed, Material::NanoSeed) == 1U && population(no_feed, Material::Branchite) == 0U,
            "NanoSeed grew without feed");
    no_feed.set(63, 101, Material::NanoFeed);
    rectangle(no_feed, 62, 102, 3, 1, Material::Wall);
    step(no_feed, 8);
    require(population(no_feed, Material::NanoSeed) == 0U && population(no_feed, Material::NanoWaste) == 1U,
            "seed activation did not spend exactly one feed");
    auto previous = budget(no_feed, Material::Branchite, {0, 0, 128, 128}) + population(no_feed, Material::Branchite);
    for (int tick = 0; tick < 512; ++tick) {
        step(no_feed, 1);
        const auto value = budget(no_feed, Material::Branchite, {0, 0, 128, 128}) + population(no_feed, Material::Branchite);
        require(value <= previous, "branch division created growth budget");
        require(population(no_feed, Material::Branchite) <= 49U, "one feed produced an unbounded colony");
        previous = value;
    }
    require(population(no_feed, Material::Branchite) >= 8U, "seed did not produce a useful branch silhouette");
    World blocked;
    rectangle(blocked, 62, 62, 3, 3, Material::Wall);
    blocked.set(63, 63, Material::Branchite);
    step(blocked, 4096);
    require(blocked.stored_state_a(63, 63) == 32U && population(blocked, Material::Branchite) == 1U,
            "blocked tip burned or multiplied its retained budget");
    blocked.set(63, 62, Material::Empty);
    step(blocked, 8);
    require(blocked.stored_material(63, 62) == Material::Branchite, "long-idle growth did not reawaken");
    World mask;
    rectangle(mask, 62, 62, 3, 3, Material::Wall);
    mask.set(63, 63, Material::Branchite);
    mask.set(63, 62, Material::Empty);
    mask.configure_transient_obstacles({0, 0, 128, 128});
    require(mask.set_transient_obstacle(63, 62, 1), "growth mask refused");
    step(mask, 64);
    require(mask.stored_material(63, 62) == Material::Empty, "growth overwrote masked Empty");
    mask.clear_transient_obstacles();
    step(mask, 8);
    require(mask.stored_material(63, 62) == Material::Branchite, "unmasked tip did not resume");
}

void repair_and_morphology_require_resources() {
    for (const auto gel : {Material::MorphGel, Material::RepairGel}) {
        World fed;
        pair_vessel(fed, gel, Material::NanoFeed);
        step(fed, 8);
        require(fed.stored_material(10, 10) == (gel == Material::MorphGel ? Material::Branchite : Material::ScarTissue),
                "supported gel did not transform");
        // Repair Gel builds its feed into the scar; Morph Gel still leaves waste.
        require(population(fed, Material::NanoFeed) == 0U &&
                    population(fed, Material::NanoWaste) == (gel == Material::MorphGel ? 1U : 0U),
                "gel conversion did not pay feed cost");
        World starved;
        pair_vessel(starved, gel, Material::Wall);
        step(starved, 64);
        require(starved.stored_material(10, 10) == gel, "starved gel fabricated structural material");
        World inhibition;
        pair_vessel(inhibition, gel, Material::NanoFeed);
        inhibition.set(10, 9, Material::InhibitorCell);
        step(inhibition, 32);
        require(inhibition.stored_material(10, 10) == gel && population(inhibition, Material::NanoFeed) == 1U,
                "inhibited gel spent feed");
    }
    World unsupported;
    vessel(unsupported, 0, 0, 32, 32);
    unsupported.set(10, 29, Material::RepairGel);
    unsupported.set(11, 29, Material::NanoFeed);
    step(unsupported, 8);
    require(population(unsupported, Material::ScarTissue) == 0U, "single floor support counted as a bridged crack");
}

void signals_propagate_refract_inhibit_and_exhaust() {
    for (const bool stop : {false, true}) {
        World circuit;
        for (int x = 10; x <= 30; ++x) circuit.set(x, 10, Material::Synaptech);
        require(circuit.set_cell_state(9, 10, Material::PulseCell, 1, 0), "pulse fixture refused");
        if (stop) circuit.set(20, 9, Material::InhibitorCell);
        bool reached_far = false;
        bool saw_refractory = false;
        for (int tick = 0; tick < 192; ++tick) {
            step(circuit, 1);
            reached_far = reached_far || circuit.stored_state_a(30, 10) != 0U;
            saw_refractory = saw_refractory || circuit.stored_state_b(10, 10) != 0U;
        }
        require(reached_far != stop, "refractory wave propagation/inhibitory stop is wrong");
        require(saw_refractory, "signalling lacked an actual refractory state");
        require(circuit.stored_state_a(9, 10) == 0U && circuit.stored_state_b(9, 10) == 0U,
                "one-unit pulse source did not exhaust and close its pulse phase");
        for (int x = 10; x <= 30; ++x)
            require(circuit.stored_state_a(x, 10) == 0U && circuit.stored_state_b(x, 10) == 0U,
                    "unpowered straight circuit failed to settle");
    }
    World recharge;
    pair_vessel(recharge, Material::PulseCell, Material::NanoFeed);
    require(recharge.set_cell_state(10, 10, Material::PulseCell, 0, 0), "depleted pulse fixture refused");
    step(recharge, 8);
    require(recharge.stored_state_a(10, 10) > 0U && population(recharge, Material::NanoWaste) == 1U,
            "pulse refuelling did not consume the supplied resource");
    World grains;
    pair_vessel(grains, Material::ConductiveGranules, Material::Synaptech);
    require(grains.set_cell_state(10, 10, Material::ConductiveGranules, 0, 12), "charged granule fixture refused");
    bool fired = false;
    for (int tick = 0; tick < 64; ++tick) {
        step(grains, 1);
        fired = fired || grains.stored_state_a(11, 10) != 0U;
    }
    require(fired, "charged granular wire did not excite Synaptech");
}

void grey_goo_consumes_with_finite_budget() {
    World goo;
    rectangle(goo, 0, 0, 24, 24, Material::Wood);
    vessel(goo, 0, 0, 24, 24);
    require(goo.set_cell_state(12, 12, Material::GreyGoo, 64, 0), "goo fixture refused");
    auto previous = std::uint64_t{64};
    std::uint64_t maximum_population = 1;
    for (int tick = 0; tick < 1024; ++tick) {
        step(goo, 1);
        const auto value = budget(goo, Material::GreyGoo, {0, 0, 24, 24});
        require(value <= previous, "goo replication replenished its lifetime budget");
        previous = value;
        maximum_population = std::max(maximum_population, population(goo, Material::GreyGoo));
        require(maximum_population <= 64U, "goo population exceeded initial finite budget");
    }
    require(maximum_population > 1U && population(goo, Material::GreyGoo) == 0U,
            "goo did not both replicate and become extinct");
    World inhibition;
    pair_vessel(inhibition, Material::GreyGoo, Material::Wood);
    inhibition.set(10, 9, Material::InhibitorCell);
    step(inhibition, 128);
    require(inhibition.stored_material(11, 10) == Material::Wood && population(inhibition, Material::GreyGoo) == 0U,
            "inhibition failed to contain and exhaust goo");
}

void travelling_lifetimes_and_closed_signal_loop() {
    for (const auto material : {Material::FlammableVapour, Material::MorphGel, Material::GreyGoo, Material::Resin}) {
        World expired;
        pair_vessel(expired, material, Material::Wall);
        require(expired.set_cell_state(10, 10, material, 0, 0), "zero-budget fixture refused");
        step(expired, 1);
        require(population(expired, material) == 0U, "zero-budget cell retained a travelling grace period");
        const int period = material == Material::GreyGoo ? 6 : material == Material::Resin ? 4 : 8;
        for (int x = 10; x < 14; ++x) {
            World deadline;
            pair_vessel(deadline, material, Material::Lava, x, 10);
            require(deadline.set_cell_state(x, 10, material, 1, static_cast<std::uint8_t>(period - 1)),
                    "last-visit hot-contact fixture refused");
            step(deadline, 1);
            require(population(deadline, material) == 0U, "pending heat postponed an exhausted travelling countdown");
        }
        for (const std::uint32_t workers : {1U, 4U}) {
            WorldConfig config;
            config.worker_threads = workers;
            config.parallel_job_threshold = 1;
            World mobile(config);
            vessel(mobile, 0, 0, 64, 256);
            require(mobile.set_cell_state(31, 2, material, 16, 0), "mobile lifetime fixture refused");
            step(mobile, 3);
            auto restored = World::restore_physical_state(config, mobile.save_physical_state());
            for (int tick = 3; tick < period * 16; ++tick) {
                step(mobile, 1);
                step(*restored, 1);
                require(mobile.physical_state_hash() == restored->physical_state_hash(),
                        "evolved travelling age failed save/continuation");
            }
            require(population(mobile, material) == 0U,
                    "moving lifetime chased coordinate phases for material " + std::to_string(static_cast<unsigned>(material)));
        }
    }
    World granule;
    vessel(granule, 0, 0, 64, 256);
    require(granule.set_cell_state(31, 2, Material::ConductiveGranules, 0, 16), "travelling charge fixture refused");
    step(granule, 32);
    for (int y = 0; y < 256; ++y) for (int x = 0; x < 64; ++x)
        if (granule.stored_material(x, y) == Material::ConductiveGranules)
            require(granule.stored_state_b(x, y) == 0U, "moving charge did not decay within admitted visit budget");

    World loop;
    for (int x = 5; x <= 29; ++x) {
        loop.set(x, 5, Material::Synaptech);
        loop.set(x, 29, Material::Synaptech);
    }
    for (int y = 6; y < 29; ++y) {
        loop.set(5, y, Material::Synaptech);
        loop.set(29, y, Material::Synaptech);
    }
    require(loop.set_cell_state(4, 5, Material::PulseCell, 1, 0), "loop pulse fixture refused");
    require(loop.set_cell_state(6, 5, Material::Synaptech, 0, 12), "loop one-way starting refractory fixture refused");
    std::uint64_t active_late_ticks = 0;
    for (int tick = 0; tick < 1024; ++tick) {
        step(loop, 1);
        if (tick >= 768 && budget(loop, Material::Synaptech, {0, 0, 32, 32}) != 0U) ++active_late_ticks;
        require(population(loop, Material::Synaptech) == 96U, "signal loop changed material population");
    }
    require(loop.stored_state_a(4, 5) == 0U && loop.stored_state_b(4, 5) == 0U,
            "closed loop received unlimited source pulses");
    std::cout << "SIGNAL_LOOP source_pulses=1 late_active_ticks=" << active_late_ticks
              << " late_window=256 population=96\n";
    loop.set(30, 17, Material::InhibitorCell);
    step(loop, 512);
    require(budget(loop, Material::Synaptech, {0, 0, 32, 32}) == 0U,
            "inhibitory break failed to extinguish circulating waves");
}

void exact_water_quantity_for_every_new_identity() {
    for (unsigned id = 132; id <= 149; ++id) {
      for (const int orientation : {0, 1, 2}) {
        World world;
        int water_x = 11, water_y = 10;
        if (orientation == 0) {
            pair_vessel(world, static_cast<Material>(id), Material::Water);
        } else {
            rectangle(world, 9, 9, 3, 4, Material::Wall);
            water_x = 10;
            water_y = orientation == 1 ? 11 : 10;
            world.set(10, orientation == 1 ? 10 : 11, static_cast<Material>(id));
            world.set(water_x, water_y, Material::Water);
        }
        require(world.set_cell_state(water_x, water_y, Material::Water, 7, 0), "fractional Water fixture refused");
        const auto before = world.quantity_ledger();
        step(world, 512);
        const auto after = world.quantity_ledger();
        require(after.water_visible == before.water_visible && after.water_overfill == before.water_overfill,
                "new material changed exact fractional Water quantity at ID " + std::to_string(id));
        require(after.kinds == before.kinds, "new material created a Water source/sink at ID " + std::to_string(id));
      }
    }
}

void populate_cross_core(World& world) {
    for (int row = 0; row < 3; ++row) for (int column = 0; column < 4; ++column) {
        const int x = 64 * column + 63;
        const int y = 64 * row + 55;
        vessel(world, x - 20, y - 20, 40, 40);
        world.set(x, y, Material::Branchite);
        world.set(x - 5, y + 15, Material::NanoSeed);
        world.set(x - 5, y + 16, Material::NanoFeed);
        rectangle(world, x - 6, y + 17, 3, 1, Material::Wall);
        world.set(x + 5, y + 15, Material::Resin);
        for (int dx = -8; dx <= 8; ++dx) world.set(x + dx, y + 5, Material::Synaptech);
        world.set(x - 9, y + 5, Material::PulseCell);
        world.set(x + 10, y + 10, Material::GreyGoo);
        world.set(x + 11, y + 10, Material::Wood);
    }
}

void parallel_masks_and_exact_continuation() {
    WorldConfig one_config;
    one_config.parallel_job_threshold = 1;
    WorldConfig four_config = one_config;
    four_config.worker_threads = 4;
    World one(one_config);
    World four(four_config);
    populate_cross_core(one);
    populate_cross_core(four);
    for (int tick = 0; tick < 192; ++tick) {
        step(one, 1);
        step(four, 1);
        require(one.physical_state_hash() == four.physical_state_hash(),
                "1/4-worker divergence at tick " + std::to_string(tick));
    }
    const auto bytes = one.save_physical_state();
    auto restored = World::restore_physical_state(four_config, bytes);
    require(restored->physical_state_hash() == one.physical_state_hash(), "save round trip lost state or identity");
    for (int tick = 0; tick < 128; ++tick) {
        step(one, 1);
        step(*restored, 1);
        require(restored->physical_state_hash() == one.physical_state_hash(), "restored continuation diverged");
    }
    World catalogue;
    for (unsigned id = 132; id <= 149; ++id) {
        const int x = static_cast<int>((id - 132U) * 5U);
        pair_vessel(catalogue, static_cast<Material>(id), Material::Wall, x + 1, 10);
    }
    const auto all_bytes = catalogue.save_physical_state();
    auto all = World::restore_physical_state(one_config, all_bytes);
    require(all->physical_state_hash() == catalogue.physical_state_hash(), "catalogue save omitted a new identity");
    for (unsigned id = 132; id <= 149; ++id) {
        const int x = static_cast<int>((id - 132U) * 5U) + 1;
        require(all->stored_material(x, 10) == static_cast<Material>(id), "round-trip ID changed");
    }
}

std::uint64_t new_liquid_lateral_moves(Material material, std::int32_t viscosity,
                                       std::uint32_t workers) {
    WorldConfig config;
    config.worker_threads = workers;
    config.parallel_job_threshold = 1;
    World world(config);
    for (int bay = 0; bay < 96; ++bay) {
        const int x = (bay % 16) * 10, y = (bay / 16) * 16;
        vessel(world, x, y, 5, 3);
        world.set(x + 2, y + 1, material);
    }
    MaterialAuditionProfile profile;
    profile.profile_id = "renaissance-viscosity";
    profile.viscosity[static_cast<std::size_t>(material)] = viscosity;
    const auto identity = world.material_audition_world_id();
    const auto tick = world.completed_tick_index();
    require(world.apply_material_audition(identity, world.material_audition_revision(), profile).applied(),
            "new liquid viscosity was not admitted");
    require(world.material_audition_world_id() == identity && world.completed_tick_index() == tick,
            "applying viscosity reset the native World");
    const auto revision = world.material_audition_revision();
    const auto before_refusal = world.physical_state_hash();
    profile.viscosity[static_cast<std::size_t>(material)] = 256;
    require(world.apply_material_audition(identity, revision, profile).outcome == MaterialAuditionOutcome::InvalidValue,
            "out-of-range viscosity was accepted");
    require(world.material_audition_revision() == revision && world.physical_state_hash() == before_refusal,
            "refused viscosity partially changed the World");
    step(world, 1);
    std::uint64_t moved = 0;
    for (int bay = 0; bay < 96; ++bay)
        moved += world.stored_material((bay % 16) * 10 + 2, (bay / 16) * 16 + 1) != material;
    return moved;
}

void new_liquid_viscosity_actual_consumer_and_negative_control() {
    for (unsigned id = 132; id <= 149; ++id) {
        const auto material = static_cast<Material>(id);
        const bool liquid = material == Material::Resin || material == Material::MorphGel ||
                            material == Material::RepairGel || material == Material::GreyGoo;
        require(material_audition_supports_viscosity(material) == liquid,
                "new viscosity capability has no corresponding lateral consumer");
    }
    for (const auto material : {Material::Resin, Material::MorphGel, Material::RepairGel, Material::GreyGoo}) {
        const auto fast = new_liquid_lateral_moves(material, 0, 1);
        const auto medium = new_liquid_lateral_moves(material, 128, 1);
        const auto slow = new_liquid_lateral_moves(material, 255, 1);
        require(fast > medium && medium > slow,
                "new liquid viscosity did not change actual lateral movement monotonically");
        require(new_liquid_lateral_moves(material, 0, 4) == fast &&
                new_liquid_lateral_moves(material, 128, 4) == medium &&
                new_liquid_lateral_moves(material, 255, 4) == slow,
                "new liquid viscosity changed with worker configuration");

        WorldConfig config;
        config.worker_threads = 4;
        config.parallel_job_threshold = 1;
        World fall_fast(config), fall_slow(config);
        for (auto* world : {&fall_fast, &fall_slow}) {
            for (int bay = 0; bay < 16; ++bay) {
                vessel(*world, bay * 10, 0, 5, 48);
                world->set(bay * 10 + 2, 2, material);
            }
            MaterialAuditionProfile profile;
            profile.profile_id = "renaissance-fall-control";
            profile.viscosity[static_cast<std::size_t>(material)] = world == &fall_fast ? 0 : 255;
            require(world->apply_material_audition(world->material_audition_world_id(),
                    world->material_audition_revision(), profile).applied(), "vertical control refused");
        }
        step(fall_fast, 12);
        step(fall_slow, 12);
        bool identical = true;
        for (int y = 0; y < 48; ++y)
            for (int x = 0; x < 160; ++x)
                identical = identical && fall_fast.stored_material(x, y) == fall_slow.stored_material(x, y) &&
                            fall_fast.stored_state_a(x, y) == fall_slow.stored_state_a(x, y) &&
                            fall_fast.stored_state_b(x, y) == fall_slow.stored_state_b(x, y) &&
                            fall_fast.stored_temperature(x, y) == fall_slow.stored_temperature(x, y);
        require(identical, "lateral-only viscosity altered an unobstructed vertical fall");
        require(fall_fast.stored_material(2, 14) == material, "vertical negative control did not actually fall");
        std::cout << "VISCOSITY_CONSUMER material_id=" << static_cast<unsigned>(material)
                  << " bays=96 ticks=1 moves_nu0=" << fast << " moves_nu128=" << medium
                  << " moves_nu255=" << slow << " worker_parity=1 vertical_control_ticks=12 vertical_identical=1\n";
    }
}

void powders_and_structural_products_have_scoped_behavior() {
    for (const auto powder : {Material::Ash, Material::ConductiveGranules, Material::NanoFeed, Material::NanoWaste}) {
        World falling;
        vessel(falling, 0, 0, 32, 32);
        falling.set(15, 16, powder);
        step(falling, 1);
        require(falling.stored_material(15, 17) == powder && population(falling, powder) == 1U,
                "new powder did not execute existing granular transport exactly once");
        World blocked;
        pair_vessel(blocked, powder, Material::Wall);
        step(blocked, 128);
        require(blocked.stored_material(10, 10) == powder && population(blocked, powder) == 1U,
                "blocked powder manufactured or lost material");
    }
    for (const auto solid : {Material::CuredResin, Material::ScarTissue, Material::InhibitorCell}) {
        World inert;
        pair_vessel(inert, solid, Material::NanoFeed);
        step(inert, 128);
        require(inert.stored_material(10, 10) == solid && inert.stored_material(11, 10) == Material::NanoFeed,
                "structural or inhibitory product consumed feed autonomously");
    }
    World waste;
    pair_vessel(waste, Material::NanoSeed, Material::NanoWaste);
    step(waste, 512);
    require(waste.stored_material(10, 10) == Material::NanoSeed &&
            waste.stored_material(11, 10) == Material::NanoWaste && population(waste, Material::Branchite) == 0U,
            "NanoWaste was accepted as fresh feed");
    World uncharged;
    pair_vessel(uncharged, Material::ConductiveGranules, Material::Synaptech);
    for (int tick = 0; tick < 64; ++tick) {
        step(uncharged, 1);
        require(uncharged.stored_state_a(11, 10) == 0U && uncharged.stored_state_b(10, 10) == 0U,
                "unpowered granules manufactured signal charge");
    }
    World heat;
    pair_vessel(heat, Material::Aerogel, Material::Lava);
    step(heat, 8);
    require(population(heat, Material::Aerogel) == 0U && population(heat, Material::Ash) == 1U,
            "Aerogel did not produce its declared heat residue");
}
}

int main() {
    try {
        const std::array<std::pair<const char*, void(*)()>, 12> cases{{
            {"descriptor_boundaries", descriptor_boundaries},
            {"gas_transport_ignition_and_expiry", gas_transport_ignition_and_expiry},
            {"resin_and_aerogel", resin_and_aerogel},
            {"finite_growth_and_long_idle", finite_growth_and_long_idle},
            {"repair_and_morphology_require_resources", repair_and_morphology_require_resources},
            {"signals_propagate_refract_inhibit_and_exhaust", signals_propagate_refract_inhibit_and_exhaust},
            {"grey_goo_consumes_with_finite_budget", grey_goo_consumes_with_finite_budget},
            {"travelling_lifetimes_and_closed_signal_loop", travelling_lifetimes_and_closed_signal_loop},
            {"exact_water_quantity_for_every_new_identity", exact_water_quantity_for_every_new_identity},
            {"parallel_masks_and_exact_continuation", parallel_masks_and_exact_continuation},
            {"new_liquid_viscosity_actual_consumer_and_negative_control", new_liquid_viscosity_actual_consumer_and_negative_control},
            {"powders_and_structural_products_have_scoped_behavior", powders_and_structural_products_have_scoped_behavior},
        }};
        for (const auto& [name, run] : cases) {
            current_case = name;
            run();
            std::cout << "PASS " << name << '\n';
        }
        std::cout << "PASS MATERIAL-RENAISSANCE-001 exotic contracts assertions=" << assertions << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "FAIL " << error.what() << '\n';
        return 1;
    }
}
