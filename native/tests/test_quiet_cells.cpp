// A visit that would find nothing to do may be left out. A World that counts events makes
// every visit; one that does not leaves those out, and both must be the same World at
// every tick, whatever is poured, burnt, dug or set down in it. The kept copy of the
// looks, which writes only what changed, is held against the whole copy beside it.
#include "cybersand/world.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
constexpr int W = 256, H = 192;
std::uint64_t checks = 0;
void check(bool value, const std::string& label) { ++checks; if (!value) throw std::runtime_error(label); }

struct Dice {
    std::uint64_t state;
    int operator()(int below) noexcept {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17;
        return static_cast<int>((state >> 11) % static_cast<std::uint64_t>(below));
    }
};

std::unique_ptr<World> make(unsigned workers) {
    WorldConfig c;
    c.chunk_size = 64; c.activity_block_size = 16; c.scheduling_core_size = 32; c.worker_threads = workers; c.parallel_job_threshold = 1;
    c.maximum_chunk_count = 256; c.active_chunk_capacity = 256; c.active_core_capacity = 1024;
    c.physics_diagnostics.enabled = true;
    auto w = std::make_unique<World>(c);
    w->reserve_region({0, 0, W, H}); w->set_simulation_region(RectI64{0, 0, W, H}); w->configure_transient_obstacles({0, 0, W, H}, true);
    return w;
}

const std::array<Material, 14> kPoured{Material::Water, Material::Sand, Material::Stone, Material::Dust, Material::Gunpowder, Material::Coal,
    Material::Cullet, Material::Oil, Material::Acid, Material::Lava, Material::FuelGas, Material::CrystalSolution, Material::Brine, Material::Fire};

void edit(World& w, Dice dice, int amount) {
    for (int n = 0; n < amount; ++n) {
        const int x = 4 + dice(W - 40), y = 4 + dice(H - 30), a = 2 + dice(30), b = 1 + dice(12), what = dice(20);
        const auto m = what < 14 ? kPoured[static_cast<std::size_t>(what)] : what < 17 ? Material::Empty : Material::Concrete;
        for (int j = y; j < y + b; ++j) for (int i = x; i < x + a; ++i) {
            w.set(i, j, m);
            if (m == Material::Concrete) (void)w.set_finish(i, j, static_cast<std::uint8_t>(1 + dice(2)));
        }
    }
}

void both_are_the_same_world() {
    std::uint64_t slower = 0, quicker = 0;
    for (const unsigned workers : {1U, 4U}) for (const std::uint64_t seed : {5ULL, 71ULL, 902ULL}) {
        auto full = make(workers), quick = make(workers);
        quick->count_physics(false);
        for (auto* w : {full.get(), quick.get()}) {
            for (int x = 0; x < W; ++x) for (int y = H - 4; y < H; ++y) w->set(x, y, Material::Wall);
            for (int y = 0; y < H; ++y) for (int k = 0; k < 3; ++k) { w->set(k, y, Material::Wall); w->set(W - 1 - k, y, Material::Wall); }
            edit(*w, Dice{seed * 7919}, 60);
        }
        const std::string where = "seed " + std::to_string(seed) + ", " + std::to_string(workers) + " workers, tick ";
        std::vector<std::uint8_t> kept(static_cast<std::size_t>(W * H)), whole(kept);
        for (int tick = 0; tick < 400; ++tick) {
            if (tick % 50 == 49) for (auto* w : {full.get(), quick.get()}) edit(*w, Dice{seed * 31 + static_cast<std::uint64_t>(tick)}, 4);
            if (tick % 40 == 20) for (auto* w : {full.get(), quick.get()}) { // Something heavy is set down, and moved.
                w->clear_transient_obstacles();
                for (int y = 0; y < 8; ++y) for (int x = 0; x < 30; ++x)
                    if (w->stored_material(60 + tick / 4 + x, 120 + y) == Material::Empty) (void)w->set_transient_obstacle(60 + tick / 4 + x, 120 + y, 1);
            }
            (void)full->tick(); (void)quick->tick();
            check(!full->has_failed() && !quick->has_failed(), where + std::to_string(tick) + ": a World failed");
            check(full->state_hash() == quick->state_hash() && full->content_hash() == quick->content_hash(), where + std::to_string(tick) + ": the Worlds part");
            if (!quick->refresh_finishes({0, 0, W, H}, kept, false)) {
                std::fill(kept.begin(), kept.end(), std::uint8_t{0});
                check(tick == 0 && quick->refresh_finishes({0, 0, W, H}, kept, true), "only the first copy is asked for whole");
            }
            quick->copy_finishes({0, 0, W, H}, whole);
            check(kept == whole, where + std::to_string(tick) + ": the kept looks are the looks");
        }
        for (int x = 0; x < W; ++x) for (int y = 0; y < H; ++y) (++slower, quicker += quick->stored_material(x, y) != Material::Empty);
    }
    check(quicker > slower / 20, "there was something to look at");
}
}

int main() {
    try { both_are_the_same_world(); }
    catch (const std::exception& error) { std::cerr << "FAIL " << error.what() << '\n'; return 1; }
    std::cout << "quiet cells: " << checks << " checks passed\n";
}
