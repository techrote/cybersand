#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <filesystem>
#include <fstream>
#include <string>
#include <stdexcept>

namespace {
using namespace cybersand;
std::uint64_t assertions = 0;
std::filesystem::path capture_directory;
void require(bool value, const char* why) {
    ++assertions;
    if (!value) throw std::runtime_error(why);
}
WorldConfig configuration(std::uint32_t workers = 1) {
    WorldConfig c;
    c.worker_threads = workers;
    c.parallel_job_threshold = 1;
    c.maximum_chunk_count = 128;
    c.active_chunk_capacity = 128;
    c.active_core_capacity = 512;
    return c;
}
void rect(World& w, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) w.set(xx, yy, material);
}
void prepare(World& w, int side = 256) {
    w.reserve_region({0, 0, side, side});
    w.set_simulation_region(RectI64{0, 0, side, side});
    rect(w, 0, 0, side, 1, Material::Wall);
    rect(w, 0, side - 1, side, 1, Material::Wall);
    rect(w, 0, 0, 1, side, Material::Wall);
    rect(w, side - 1, 0, 1, side, Material::Wall);
}
void ticks(World& w, int n) { for (int i = 0; i < n; ++i) (void)w.tick(); }
std::uint64_t count(const World& w, Material material, int side = 256) {
    std::uint64_t n = 0;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x)
        n += w.stored_material(x, y) == material;
    return n;
}
std::uint64_t growth_potential(const World& w, int side = 256) {
    std::uint64_t value = 0;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x) {
        const auto m = w.stored_material(x, y);
        if (m >= Material::BranchVine && m <= Material::LivingSpore)
            value += 1U + w.stored_state_a(x, y);
    }
    return value;
}
std::uint64_t water_quantity(const World& w, int side = 256) {
    std::uint64_t value = 0;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x)
        if (w.stored_material(x, y) == Material::Water) value += w.stored_state_a(x, y);
    return value;
}
void enclosed_pair(World& w, Material left, Material right,
                   std::uint8_t left_a, std::uint8_t right_a) {
    prepare(w);
    rect(w, 62, 62, 6, 5, Material::Wall);
    require(w.set_cell_state(64, 64, left, left_a, 0), "left pair state");
    require(w.set_cell_state(65, 64, right, right_a, 0), "right pair state");
}
void capture_cells(const World& w, const std::string& label) {
    if (capture_directory.empty()) return;
    std::filesystem::create_directories(capture_directory);
    std::ofstream out(capture_directory / (label + ".ppm"), std::ios::binary);
    if (!out) throw std::runtime_error("native capture output unavailable");
    out << "P6\n256 256\n255\n";
    for (int y = 0; y < 256; ++y) for (int x = 0; x < 256; ++x) {
        const auto& rgba = MaterialRules::descriptor(w.stored_material(x, y)).rgba;
        for (int channel = 0; channel < 3; ++channel) out.put(static_cast<char>(rgba[channel]));
    }
    if (!out) throw std::runtime_error("native capture output truncated");
}
void finite_growth_and_distinct_forms() {
    constexpr std::array plants{Material::BranchVine, Material::TideKelp,
        Material::ShoreCreeper, Material::BloomClimber, Material::LumenCoral, Material::Mycelium};
    std::array<std::uint64_t, plants.size()> silhouettes{};
    for (std::size_t n = 0; n < plants.size(); ++n) {
        World w(configuration()); prepare(w);
        rect(w, 1, 162, 254, 1, Material::Wall);
        rect(w, 1, 161, 254, 1, Material::PackedEarth);
        require(w.set_cell_state(64, 160, plants[n], 64, 0), "growth root");
        w.set(65, 160, Material::Water); w.set(66, 160, Material::Wall);
        const auto water = water_quantity(w), potential = growth_potential(w);
        for (int step = 0; step < 384; ++step) {
            (void)w.tick();
            if (step == 127) capture_cells(w, "flora-" + std::to_string(static_cast<unsigned>(plants[n])) + "-tick128");
            if (step % 16 == 0) {
                require(growth_potential(w) <= potential, "plant minted growth energy");
                require(water_quantity(w) == water, "growth changed exact Water quantity");
            }
        }
        capture_cells(w, "flora-" + std::to_string(static_cast<unsigned>(plants[n])) + "-tick384");
        const auto cells = count(w, plants[n]);
        require(cells > 1U, "flora did not form a growing specimen");
        if (plants[n] == Material::ShoreCreeper)
            require(cells >= 32U, "shore creeper abandoned substrate at a wet obstruction");
        require(cells <= 65U, "flora exceeded initial finite budget");
        std::uint64_t energy = 0, fingerprint = 1469598103934665603ULL;
        int min_x = 256, min_y = 256, max_x = -1, max_y = -1;
        for (int y = 0; y < 256; ++y) for (int x = 0; x < 256; ++x) {
            if (w.stored_material(x, y) == plants[n]) {
                energy += w.stored_state_a(x, y);
                min_x = std::min(min_x, x); max_x = std::max(max_x, x);
                min_y = std::min(min_y, y); max_y = std::max(max_y, y);
                fingerprint = (fingerprint ^ static_cast<std::uint64_t>(y * 256 + x)) * 1099511628211ULL;
            }
        }
        require(energy == 0U, "mature flora retained endless growth work");
        const auto after = w.content_hash(); ticks(w, 80);
        require(w.content_hash() == after, "exhausted flora kept changing");
        silhouettes[n] = fingerprint;
        std::cout << "LIVING_FORM id=" << static_cast<unsigned>(plants[n])
                  << " cells=" << cells << " width=" << max_x - min_x + 1
                  << " height=" << max_y - min_y + 1
                  << " potential=" << growth_potential(w) << '\n';
    }
    for (std::size_t a = 0; a < silhouettes.size(); ++a)
        for (std::size_t b = a + 1; b < silhouettes.size(); ++b)
            require(silhouettes[a] != silhouettes[b], "flora are renamed identical growth laws");
}
void blocked_dry_inhibited_and_dormant() {
    for (const auto m : {Material::BranchVine, Material::TideKelp, Material::ShoreCreeper,
                         Material::BloomClimber, Material::LumenCoral, Material::Mycelium}) {
        World w(configuration()); prepare(w);
        rect(w, 63, 63, 3, 3, Material::Wall);
        require(w.set_cell_state(64, 64, m, 8, 0), "blocked root");
        // Vine, kelp, creeper and climber wait asleep with their energy. Coral sets
        // hard at once; unfed mycelium starves slowly.
        const bool waits = m != Material::LumenCoral && m != Material::Mycelium;
        ticks(w, m == Material::Mycelium ? 1200 : 48);
        require(w.stored_state_a(64, 64) == (waits ? 8U : 0U) && count(w, m) == 1U, "blocked growth policy changed");
        const auto frozen = w.content_hash(); ticks(w, 128);
        require(w.content_hash() == frozen, "blocked mature material was not stable");
    }
    World dry(configuration()); prepare(dry);
    require(dry.set_cell_state(64, 64, Material::TideKelp, 8, 0), "dry kelp");
    ticks(dry, 48);
    require(count(dry, Material::TideKelp) == 1U && dry.stored_state_a(64, 64) == 8,
            "isolated dry TideKelp escaped environmental limit");
    rect(dry, 63, 65, 4, 1, Material::Wall); dry.set(66, 64, Material::Wall);
    dry.set(65, 64, Material::Water); ticks(dry, 48);
    require(count(dry, Material::TideKelp) > 1U, "watered TideKelp did not wake with its energy");
    World inhibited(configuration()); prepare(inhibited);
    require(inhibited.set_cell_state(64, 64, Material::BranchVine, 8, 0), "inhibited root");
    inhibited.set(65, 64, Material::InhibitorCell); ticks(inhibited, 48);
    require(count(inhibited, Material::BranchVine) == 1U &&
            inhibited.stored_state_a(64, 64) == 8, "inhibited root grew or lost its energy");
    inhibited.set(65, 64, Material::Empty); ticks(inhibited, 48);
    require(count(inhibited, Material::BranchVine) > 1U, "released root did not grow");

    // Enclosed quiet poison cannot supply unrelated activity to hide starvation.
    // Multiple coordinates exercise every four-tick phase; masked controls stay exact.
    for (int phase = 0; phase < 16; ++phase) for (bool masked : {false, true}) {
        World w(configuration()); prepare(w);
        const int x = 64 + phase;
        rect(w, x - 1, 63, 4, 3, Material::Wall);
        require(w.set_cell_state(x, 64, Material::LumenCoral, 0, 0), "mature quiet root");
        ticks(w, 32);
        w.configure_transient_obstacles({0, 0, 256, 256});
        w.set(x + 1, 64, Material::ToxicSludge);
        if (masked) require(w.set_transient_obstacle(x + 1, 64, 1), "masked poison");
        ticks(w, 32);
        if (masked) {
            require(w.stored_material(x, 64) == Material::LumenCoral, "masked hazard leaked");
            w.clear_transient_obstacles(); ticks(w, 8);
        }
        require(w.stored_material(x, 64) != Material::LumenCoral, "mature hazard slept before due lane");
    }
}
void mycelium_fruiting_budget() {
    World w(configuration()); prepare(w);
    require(w.set_cell_state(64, 64, Material::Mycelium, 8, 64), "finite fruiting bud");
    bool spore_seen = false;
    for (int step = 0; step < 48 && !spore_seen; ++step) {
        (void)w.tick();
        require(growth_potential(w) <= 9U, "fruiting minted growth energy");
        spore_seen = count(w, Material::LivingSpore) > 0U;
    }
    require(spore_seen, "fruit body failed to release a real daughter spore");
    require(w.stored_material(64, 63) == Material::Mycelium &&
            w.stored_material(63, 62) == Material::Mycelium &&
            w.stored_material(65, 62) == Material::Mycelium,
            "fruit body did not form a connected stalk and cap");
    World blocked(configuration()); prepare(blocked);
    rect(blocked, 63, 63, 3, 3, Material::Wall);
    require(blocked.set_cell_state(64, 64, Material::Mycelium, 8, 64), "blocked fruit bud");
    ticks(blocked, 48);
    require(blocked.stored_state_a(64, 64) == 0U && count(blocked, Material::Mycelium) == 1U,
            "blocked fruit did not terminate locally");
}
void spore_and_pollinator() {
    World w(configuration()); prepare(w);
    w.set(64, 65, Material::PackedEarth);
    require(w.set_cell_state(64, 64, Material::LivingSpore, 24, 3), "spore genotype");
    ticks(w, 16);
    require(count(w, Material::BloomClimber) > 0, "spore did not preserve bloom genotype");
    require(growth_potential(w) <= 25, "germination replenished spent growth budget");
    World airborne(configuration()); prepare(airborne);
    require(airborne.set_cell_state(64, 64, Material::LivingSpore, 2, 0), "airborne spore");
    ticks(airborne, 24);
    require(count(airborne, Material::LivingSpore) == 0, "moving spore evaded carried lifetime");
    World pollen(configuration());
    enclosed_pair(pollen, Material::Bloomboing, Material::BloomClimber, 200, 32);
    ticks(pollen, 8);
    require((pollen.stored_state_b(64, 64) & 2U) != 0U, "pollinator failed finite pollen collection");
    require(pollen.stored_state_a(65, 64) <= 24U, "pollen not debited from flower");
    pollen.set(63, 64, Material::Empty);
    bool delivered = false;
    for (int step = 0; step < 80 && !delivered; ++step) {
        (void)pollen.tick(); delivered = count(pollen, Material::LivingSpore) != 0;
    }
    require(delivered, "carried pollen never delivered a real spore");
}
void critter_feeding_extinction_and_recycling() {
    for (const auto m : {Material::Nibblebyte, Material::Bloomboing,
                         Material::Lanternsnail, Material::Coilviper}) {
        World w(configuration()); prepare(w);
        rect(w, 63, 63, 3, 3, Material::Wall);
        require(w.set_cell_state(64, 64, m, 2, 0), "short-lived critter");
        ticks(w, 24);
        require(count(w, m) == 0U && w.stored_material(64, 64) == Material::NanoWaste,
                "contained critter failed finite extinction");
    }
    World graze(configuration());
    enclosed_pair(graze, Material::Nibblebyte, Material::BranchVine, 40, 0);
    ticks(graze, 8);
    require(count(graze, Material::BranchVine) == 0U && count(graze, Material::Nibblebyte) == 1U &&
            count(graze, Material::NanoWaste) == 1U, "grazer did not open a plant gap");
    World prey(configuration());
    enclosed_pair(prey, Material::Coilviper, Material::Nibblebyte, 40, 40);
    ticks(prey, 8);
    require(count(prey, Material::Nibblebyte) == 0U && count(prey, Material::Coilviper) == 1U,
            "selective predator missed grazer");
    World recycle(configuration());
    enclosed_pair(recycle, Material::Lanternsnail, Material::NanoWaste, 10, 0);
    ticks(recycle, 24);
    require(count(recycle, Material::Lanternsnail) == 0U && count(recycle, Material::NanoFeed) == 1U,
            "finite recycling cost or product wrong");
    const auto feed = count(recycle, Material::NanoFeed); ticks(recycle, 128);
    require(count(recycle, Material::NanoFeed) == feed, "extinct recycler minted feed");
}
void mask_boundary_and_water() {
    World w(configuration(4)); prepare(w);
    w.configure_transient_obstacles({0, 0, 256, 256});
    require(w.set_cell_state(127, 127, Material::LumenCoral, 32, 0), "boundary root");
    w.set(128, 126, Material::Water);
    const auto water_a = w.stored_state_a(128, 126);
    for (int y = 126; y <= 128; ++y) for (int x = 126; x <= 128; ++x)
        if (x != 127 || y != 127) require(w.set_transient_obstacle(x, y, 1), "body mask");
    ticks(w, 160);
    require(w.stored_material(128, 126) == Material::Water &&
            w.stored_state_a(128, 126) == water_a, "growth overwrote masked Water");
    require(count(w, Material::LumenCoral) == 1U && w.stored_state_a(127, 127) == 0U,
            "masked perimeter did not contain growth");
    w.clear_transient_obstacles(); ticks(w, 16);
    require(water_quantity(w) == water_a, "mask release changed Water quantity");
    World eater(configuration()); prepare(eater);
    rect(eater, 63, 63, 4, 3, Material::Wall);
    require(eater.set_cell_state(64, 64, Material::Nibblebyte, 3, 0), "water control grazer");
    require(eater.set_cell_state(65, 64, Material::Water, 17, 0), "partial Water control");
    ticks(eater, 40);
    require(water_quantity(eater) == 17U, "grazer consumed fractional Water");
}
void selective_negative_controls_and_wave_water() {
    for (const auto& pair : std::array<std::pair<Material, Material>, 4>{{
            {Material::Coilviper, Material::Bloomboing},
            {Material::Coilviper, Material::BranchVine},
            {Material::Nibblebyte, Material::Wood},
            {Material::Lanternsnail, Material::BranchVine}}}) {
        World w(configuration());
        enclosed_pair(w, pair.first, pair.second, 32,
                      pair.second == Material::Bloomboing ? 32 : 0);
        ticks(w, 8);
        require(count(w, pair.second) == 1U, "critter consumed an excluded food target");
    }
    auto a = configuration(1), b = configuration(4);
    a.wave_flow.enabled = true; b.wave_flow.enabled = true;
    World one(a), four(b);
    for (auto* w : {&one, &four}) {
        prepare(*w);
        rect(*w, 16, 200, 224, 2, Material::Wall);
        rect(*w, 16, 64, 1, 138, Material::Wall);
        rect(*w, 239, 64, 1, 138, Material::Wall);
        rect(*w, 17, 184, 222, 16, Material::Water);
        require(w->set_cell_state(32, 199, Material::Water, 1000, 0), "wide Wave Water control");
        for (int i = 0; i < 6; ++i)
            w->set(32 + i * 32, 183, static_cast<Material>(150 + i));
        w->set(64, 182, Material::Nibblebyte);
        w->set(128, 182, Material::Lanternsnail);
        w->set(160, 182, Material::Bloomboing);
        w->set(192, 182, Material::Coilviper);
    }
    const auto water = water_quantity(one);
    for (int tick = 0; tick < 128; ++tick) {
        (void)one.tick(); (void)four.tick();
        require(water_quantity(one) == water && water_quantity(four) == water,
                "living cohort changed Wave Water quantity");
        require(one.physical_state_hash() == four.physical_state_hash(),
                "mixed Wave/living 1/4-worker state diverged");
    }
    require(four.physical_state_format_version() == 0U,
            "test must not claim unsupported Wave physical continuation");
}
void populate(World& w) {
    prepare(w, 512);
    rect(w, 1, 402, 510, 2, Material::Wall);
    rect(w, 1, 401, 510, 1, Material::PackedEarth);
    for (int bay = 0; bay < 4; ++bay) {
        const int x = 48 + bay * 128;
        w.set(x, 400, Material::BranchVine); w.set(x + 16, 400, Material::LumenCoral);
        w.set(x + 32, 400, Material::Mycelium); w.set(x + 12, 380, Material::LivingSpore);
        w.set(x + 20, 398, Material::Nibblebyte); w.set(x + 24, 398, Material::Coilviper);
        w.set(x + 28, 398, Material::Lanternsnail); w.set(x + 26, 398, Material::NanoWaste);
        w.set(x + 30, 395, Material::Bloomboing); w.set(x + 29, 395, Material::BloomClimber);
    }
}
void parity_and_exact_continuation() {
    World one(configuration(1)), four(configuration(4));
    populate(one); populate(four);
    std::uint32_t observed_workers = 0;
    for (int step = 0; step < 192; ++step) {
        (void)one.tick();
        observed_workers = std::max(observed_workers, four.tick().worker_threads_observed);
        require(one.physical_state_hash() == four.physical_state_hash(), "1/4-worker living state diverged");
    }
    require(observed_workers >= 2U, "four-worker fixture did not observe concurrent worker participation");
    std::cout << "LIVING_WORKERS configured=4 observed=" << observed_workers << '\n';
    const auto bytes = four.save_physical_state();
    auto restored = World::restore_physical_state(configuration(4), bytes);
    require(restored->physical_state_hash() == four.physical_state_hash(), "new material state restore failed");
    for (int step = 0; step < 128; ++step) {
        (void)four.tick(); (void)restored->tick();
        require(restored->physical_state_hash() == four.physical_state_hash(), "living continuation diverged");
    }
}
} // namespace
int main(int argc, char** argv) {
    try {
        if (argc > 2) throw std::runtime_error("usage: test_material_renaissance_living [capture-directory]");
        if (argc == 2) capture_directory = argv[1];
        finite_growth_and_distinct_forms();
        blocked_dry_inhibited_and_dormant();
        mycelium_fruiting_budget();
        spore_and_pollinator();
        critter_feeding_extinction_and_recycling();
        mask_boundary_and_water();
        selective_negative_controls_and_wave_water();
        parity_and_exact_continuation();
        std::cout << "MATERIAL_RENAISSANCE_LIVING: PASS assertions=" << assertions << '\n';
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "MATERIAL_RENAISSANCE_LIVING: FAIL " << e.what() << '\n';
        return 1;
    }
}
