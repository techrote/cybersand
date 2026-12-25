// Liquids that fall, slide and find their level faster than a cell a tick: what
// they gain, that nothing is lost or made, that a wall still holds them, and that
// one worker and several leave the same World. With nothing chosen, nothing changes.
#include "cybersand/world.hpp"
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>

namespace {
using namespace cybersand;
std::uint64_t checks = 0;
void check(bool value, const std::string& label) { ++checks; if (!value) throw std::runtime_error(label); }
constexpr int W = 256, H = 192;

std::unique_ptr<World> basin(std::uint32_t workers, bool wave = false) {
    WorldConfig c;
    c.chunk_size = 32; c.activity_block_size = 16; c.scheduling_core_size = 32; c.worker_threads = workers; c.parallel_job_threshold = 1;
    c.maximum_chunk_count = 256; c.active_chunk_capacity = 256; c.active_core_capacity = 1024;
    if (wave) { c.wave_flow.enabled = true; c.wave_flow.substeps = 2; }
    auto w = std::make_unique<World>(c);
    w->reserve_region({0, 0, W, H}); w->set_simulation_region(RectI64{0, 0, W, H}); w->configure_transient_obstacles({0, 0, W, H}, true);
    return w;
}
void fill(World& w, int x, int y, int a, int b, Material m) { for (int j = y; j < y + b; ++j) for (int i = x; i < x + a; ++i) w.set(i, j, m); }
int count(const World& w, Material m, int x, int y, int a, int b) { int n = 0; for (int j = y; j < y + b; ++j) for (int i = x; i < x + a; ++i) n += w.stored_material(i, j) == m; return n; }
void bounds(World& w) { fill(w, 0, H - 4, W, 4, Material::Wall); fill(w, 0, 0, 3, H, Material::Wall); fill(w, W - 3, 0, 3, H, Material::Wall); }

// Two arms joined under a wall. A tank beside them has no way out.
void arms(World& w, Material m) {
    bounds(w);
    fill(w, 60, 30, 3, 150, Material::Wall); fill(w, 120, 30, 3, 158, Material::Wall);
    fill(w, 3, 80, 57, 108, m); fill(w, 60, 180, 60, 8, m);
    fill(w, 160, 60, 60, 3, Material::Wall); fill(w, 160, 60, 3, 60, Material::Wall); fill(w, 217, 60, 3, 60, Material::Wall); fill(w, 160, 117, 60, 3, Material::Wall);
    fill(w, 163, 90, 54, 27, m);
}

void finds_its_level() {
    for (const auto m : {Material::Oil, Material::Acid, Material::Lava, Material::Brine}) {
        std::uint64_t one_worker = 0;
        for (const std::uint32_t workers : {1U, 4U}) {
            auto plain = basin(workers), quick = basin(workers);
            arms(*plain, m); arms(*quick, m);
            check(quick->set_head_flow(m, 12) && quick->set_swift_fall(m, 5, 6), "liquid accepted");
            const auto before = count(*quick, m, 0, 0, W, H);
            for (int t = 0; t < 260; ++t) { (void)plain->tick(); (void)quick->tick(); }
            const auto gap = [&](const World& w) { return count(w, m, 30, 0, 1, H) - count(w, m, 90, 0, 1, H); };
            check(gap(*plain) > 60, "left alone, the arms stay apart");
            check(std::abs(gap(*quick)) <= 4, "the arms balance: " + std::to_string(gap(*quick)));
            check(count(*quick, m, 163, 63, 54, 54) == 54 * 27, "the closed tank keeps what it holds");
            check(count(*quick, m, 0, 0, W, H) == before, "nothing lost or made");
            check(quick->head_flow_moves() > 1000 && plain->head_flow_moves() == 0, "moves are counted");
            if (workers == 1) one_worker = quick->state_hash(); else check(quick->state_hash() == one_worker, "workers do not matter");
        }
    }
}

void a_moving_wall_holds_it() {
    auto w = basin(4); bounds(*w);
    fill(*w, 3, 120, 97, 68, Material::Acid);
    check(w->set_head_flow(Material::Acid, 32), "accepted");
    for (int t = 0; t < 90; ++t) {
        w->clear_transient_obstacles();
        for (int y = 60; y < H - 4; ++y) for (int x = 100; x < 104; ++x) check(w->set_transient_obstacle(x, y, 9), "gate");
        (void)w->tick();
    }
    check(count(*w, Material::Acid, 104, 0, W - 104, H) == 0, "a gate that only a body makes is a wall too");
    w->clear_transient_obstacles();
    for (int t = 0; t < 200; ++t) (void)w->tick();
    check(count(*w, Material::Acid, 180, 0, 1, H) > 15, "and lets go when it is taken away");
}

void water_only_on_wave() {
    auto plain = basin(1);
    check(!plain->set_head_flow(Material::Water, 8), "Water's own law keeps it");
    check(!plain->set_head_flow(Material::Wall, 8) && !plain->set_head_flow(Material::Oil, 33) && plain->head_flow(Material::Oil) == 0, "only liquids, within range");
    std::uint64_t one_worker = 0;
    for (const std::uint32_t workers : {1U, 4U}) {
        auto w = basin(workers, true); arms(*w, Material::Water);
        const auto mass = w->water_quantity({0, 0, W, H});
        check(w->set_head_flow(Material::Water, 16), "Wave Flow lends its Water");
        for (int t = 0; t < 420; ++t) (void)w->tick();
        const auto gap = count(*w, Material::Water, 30, 0, 1, H) - count(*w, Material::Water, 90, 0, 1, H);
        check(std::abs(gap) <= 5, "Water balances: " + std::to_string(gap));
        check(w->water_quantity({0, 0, W, H}) == mass, "to the last unit");
        if (workers == 1) one_worker = w->state_hash(); else check(w->state_hash() == one_worker, "workers do not matter to Water");
    }
}

void off_is_off() {
    auto never = basin(4), undone = basin(4);
    arms(*never, Material::Oil); arms(*undone, Material::Oil);
    check(undone->set_head_flow(Material::Oil, 9) && undone->set_swift_fall(Material::Oil, 6, 6) && undone->set_head_flow(Material::Oil, 0) && undone->set_swift_fall(Material::Oil, 0, 0), "set and unset");
    for (int t = 0; t < 80; ++t) { (void)never->tick(); (void)undone->tick(); check(never->state_hash() == undone->state_hash(), "off leaves the World as it was"); }
}

void comes_to_rest() {
    auto w = basin(4); arms(*w, Material::Oil);
    check(w->set_head_flow(Material::Oil, 12) && w->set_swift_fall(Material::Oil, 5, 6), "accepted");
    for (int t = 0; t < 1500; ++t) (void)w->tick();
    const auto moves = w->head_flow_moves();
    for (int t = 0; t < 60; ++t) (void)w->tick();
    check(w->head_flow_moves() == moves, "a level body is left alone");
}
}

int main() try {
    finds_its_level(); a_moving_wall_holds_it(); water_only_on_wave(); off_is_off(); comes_to_rest();
    std::cout << "quick liquids: " << checks << " checks passed\n";
    return 0;
} catch (const std::exception& error) { std::cerr << "FAIL " << error.what() << '\n'; return 1; }
