// Cumulative native/material seam: directory-parallel literal epochs, dormant
// botanical state, ordinary liquids, region transitions and supported Restore
// all exercise the same World. Retain the independent donor fixtures unchanged.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string_view>

namespace {
using namespace cybersand;
namespace mf = megaflora;
unsigned checks = 0;
void require(bool ok, const char* message) {
    ++checks;
    if (!ok) throw std::runtime_error(message);
}
constexpr RectI64 domain{-32, -32, 320, 256}; // 10 x 8 directory, above 64-slot threshold
WorldConfig config(unsigned workers, bool wave) {
    WorldConfig c;
    c.chunk_size = 32;
    c.activity_block_size = 16;
    c.scheduling_core_size = 16;
    c.sleep_after_quiet_ticks = 16;
    c.worker_threads = workers;
    c.parallel_job_threshold = 1;
    c.active_chunk_capacity = c.maximum_chunk_count = 128;
    c.active_core_capacity = 512;
    c.wave_flow.enabled = wave;
    return c;
}
void rect(World& w, int x, int y, int width, int height, Material material) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) w.set(xx, yy, material);
}
void seed(World& w) {
    w.reserve_region(domain);
    w.set_simulation_region(domain);
    rect(w, -32, 223, 320, 1, Material::Wall);
    rect(w, -32, -32, 1, 256, Material::Wall);
    rect(w, 287, -32, 1, 256, Material::Wall);
    rect(w, -31, 160, 318, 12, Material::PackedEarth);
    for (int x : {-17, 15, 47, 79, 111, 143, 175, 207, 239, 271}) {
        w.set(x, 159, Material::Wall);
        require(w.set_cell_state(x, 158, Material::BroadOak, 0,
            mf::encode(mf::Role::Anchor, 1, 0)), "anchor admission");
        for (int y = 157; y >= 151; --y)
            require(w.set_cell_state(x, y, Material::BroadOak, 0,
                mf::encode(mf::Role::Stem, 4, 0)), "stem admission");
        w.set(x + 1, 161, Material::NutrientVein);
    }
    rect(w, -20, 40, 55, 18, Material::Water);
    rect(w, 65, 40, 35, 8, Material::Oil);
    rect(w, 150, 35, 55, 9, Material::Sand);
    rect(w, -25, 100, 105, 1, Material::Wall);
    // Resident outside the ordered dense window, excluded until explicitly
    // admitted; the native sparse epoch-clear path must still be exact.
    w.set(330, 15, Material::Copper);
}
void edit(World& w, unsigned t) {
    if (t == 254 || t == 255 || t == 256 || t == 510 || t == 511)
        w.set(330, 15, (t & 1U) ? Material::Copper : Material::Wall);
    if (t == 255) w.set(15, 152, Material::Acid);
    if (t == 256) w.set(16, 153, Material::NanoFeed);
    if (t == 500) w.set_simulation_region(RectI64{-32, -32, 160, 256});
    if (t == 510) w.set(175, 153, Material::Empty);
    if (t == 511) w.set(176, 154, Material::NutrientVein);
    if (t == 520) w.set_simulation_region(domain);
    if (t == 600) rect(w, 76, 100, 4, 1, Material::Empty);
}
void same(const World& a, const World& b, const TickStats& x, const TickStats& y) {
    require(!a.has_failed() && !b.has_failed(), "World failed");
    require(x.tick == y.tick && x.visited_cells == y.visited_cells &&
        x.moved_cells == y.moved_cells && x.active_blocks_after == y.active_blocks_after,
        "native work trajectory differs");
    require(a.state_hash() == b.state_hash(), "literal World state differs");
    require(a.physical_state_hash() == b.physical_state_hash(), "physical epoch/activity differs");
}
void run(bool wave) {
    auto one = std::make_unique<World>(config(1, wave));
    auto four = std::make_unique<World>(config(4, wave));
    seed(*one); seed(*four);
    std::unique_ptr<World> restored;
    unsigned observed_workers = 0;
    std::uint64_t cleared = 0, skipped = 0;
    for (unsigned t = 1; t <= 768; ++t) {
        edit(*one, t); edit(*four, t);
        if (restored) edit(*restored, t);
        const auto a = one->tick(), b = four->tick();
        require(a.tick == t, "tick did not advance exactly once");
        same(*one, *four, a, b);
        observed_workers = std::max(observed_workers, b.worker_threads_observed);
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        cleared += b.native_work.epoch_clear_chunks;
        skipped += b.native_work.epoch_skip_chunks;
#endif
        if (restored) {
            const auto c = restored->tick();
            same(*four, *restored, b, c);
        }
        if (t == 254 || t == 511 || t == 768) {
            if (!wave) {
                require(four->physical_state_format_version() != 0U, "supported non-Wave Restore disappeared");
                const auto bytes = four->save_physical_state();
                require(bytes == one->save_physical_state(), "worker-dependent save bytes");
                restored = World::restore_physical_state(config(4, false), bytes);
                require(restored->save_physical_state() == bytes, "noncanonical restored bytes");
                require(restored->physical_state_hash() == four->physical_state_hash(), "restored hash differs");
            } else {
                require(four->physical_state_format_version() == 0U, "Wave persistence contract changed");
            }
        }
    }
    require(observed_workers > 1, "parallel fixture never observed multiple workers");
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    require(cleared > 0 && skipped > 0, "both literal epoch clear and certified skip must execute");
#endif
    std::cout << "CUMULATIVE_NATIVE_MATERIAL family=" << (wave ? "wave" : "cellular")
        << " ticks=768 observed_workers=" << observed_workers
        << " epoch_clear_chunks=" << cleared << " epoch_skip_chunks=" << skipped
        << " physical=" << four->physical_state_hash() << '\n';
}
}
int main() {
    try {
        run(false);
        run(true);
        std::cout << "CUMULATIVE_NATIVE_MATERIAL PASS checks=" << checks << '\n';
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "CUMULATIVE_NATIVE_MATERIAL FAIL checks=" << checks << " reason=" << e.what() << '\n';
        return 1;
    }
}
