// Source-matched native cumulative reconciliation witness. The same fixture is
// built against frozen #912 and the candidate. --require-parallel-epoch is a
// candidate-only dispatch witness; it is never applied to the historical source.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using Clock = std::chrono::steady_clock;
void require(bool ok, const char* why) {
    if (!ok) throw std::runtime_error(why);
}
WorldConfig settings(unsigned workers, const std::string& family) {
    WorldConfig c;
    c.chunk_size = 32;
    c.activity_block_size = 32;
    c.scheduling_core_size = 32;
    c.initial_chunk_reserve = 1;
    c.maximum_chunk_count = c.active_chunk_capacity = 128;
    c.active_core_capacity = 512;
    // Botanical expansion is intentionally not bounded by the seed directory.
    // Keep the original 128-chunk negative capacity observation in campaign 47470762506.
    // This larger fixture-only budget leaves the production defaults untouched.
    if (family == "flora") {
        c.maximum_chunk_count = c.active_chunk_capacity = 512;
        c.active_core_capacity = 2048;
    }
    c.worker_threads = workers;
    c.parallel_job_threshold = 1;
    c.sleep_after_quiet_ticks = 1;
    c.interaction_policy.mercury_exchange_period = 30;
    if (family == "wave") c.wave_flow.enabled = true;
    if (family == "pressure") {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = 3;
        const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        require(decoded.accepted(), "pressure construction refusal");
        c.liquid_solver_policy = *decoded.policy;
    }
    return c;
}
void fill(World& w, int x, int y, int width, int height, Material m) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) w.set(xx, yy, m);
}
void seed(World& w, const std::string& family) {
    // Exactly 64 dense-directory slots: exercise the donor's dispatch threshold.
    w.reserve_region({-128, -128, 256, 256});
    require(w.chunk_count() == 64, "directory cohort is not 64 chunks");
    w.set(-320, -320, Material::Wall);
    w.set(320, 320, Material::Copper);
    require(w.chunk_count() == 66, "sparse outlier admission failed");
    if (family == "quiet") return;
    fill(w, -2, -2, 5, 6, Material::Wall);
    w.set(0, 0, Material::Mercury);
    w.set(0, 1, Material::Sand);
    if (family == "flora") {
        fill(w, -96, 48, 192, 10, Material::PackedEarth);
        w.set(-64, 47, Material::BroadOak);
        w.set(0, 47, Material::GiantRedwood);
        w.set(64, 47, Material::MycoNetwork);
        w.set(-63, 49, Material::NutrientVein);
    } else {
        fill(w, -100, 40, 80, 1, Material::Wall);
        fill(w, -100, 16, 1, 24, Material::Wall);
        fill(w, -21, 16, 1, 24, Material::Wall);
        fill(w, -99, 20, 78, 16, Material::Water);
        fill(w, 16, 45, 72, 1, Material::Wall);
        fill(w, 16, 16, 24, 6, Material::Sand);
        fill(w, 48, 28, 16, 3, Material::Oil);
    }
}
void edit(World& w, const std::string& family, unsigned step) {
    // Membership insertion, repeated reserve (possible rehash), excluded
    // overdue deadline, re-entry, and edits immediately around two wraps.
    if (step == 25 && family != "quiet") w.set_simulation_region(RectI64{64, 64, 32, 32});
    if (step == 36 && family != "quiet") w.set_simulation_region(std::nullopt);
    if (step == 254) w.set(-320, -320, Material::Copper);
    if (step == 255) w.set(320, 320, Material::Wall);
    if (step == 256) w.set(352, 320, Material::Copper);
    if (step == 257) w.reserve_region({-128, -128, 256, 256});
    if (step == 510) w.set(320, 320, Material::Empty);
    if (step == 511) w.set(-320, -320, Material::Empty);
    if (step == 512 && family == "flora") {
        w.set(0, 47, Material::Acid);
        w.set(-63, 49, Material::Empty);
    }
}
bool checkpoint(unsigned step) {
    constexpr std::array<unsigned, 20> rows{1,2,3,24,25,29,30,35,36,37,100,
        254,255,256,257,258,510,511,512,520};
    return std::find(rows.begin(), rows.end(), step) != rows.end();
}
void replacement(const WorldConfig& c) {
    // A populated traversal cache must not survive destructive clear or point
    // into the previous World after either move operation.
    for (unsigned i = 0; i < 8; ++i) {
        World a(c);
        a.reserve_region({0,0,64,64});
        a.set(0,0,Material::Sand);
        (void)a.tick();
        const auto physical = a.physical_state_hash();
        World b(std::move(a));
        require(b.physical_state_hash() == physical, "move construction changed physical state");
        World d(c);
        d.set(9,9,Material::Copper);
        (void)d.tick();
        d = std::move(b);
        require(d.physical_state_hash() == physical, "move assignment changed physical state");
        (void)d.tick();
        d.clear();
        require(d.chunk_count() == 0 && d.tick_index() == 0, "clear retained old residency");
        d.set(-64,-64,Material::Wall);
        World control(c);
        control.set(-64,-64,Material::Wall);
        (void)d.tick();
        (void)control.tick();
        require(d.physical_state_hash() == control.physical_state_hash(),
                "clear/replacement changed subsequent physical state");
    }
}
void restored_deadline(const WorldConfig& c) {
    // PressureFlow's save format carries pending block deadlines, unlike the
    // derived chunk lower bound. Check a restore while the deadline is asleep.
    World live(c);
    fill(live, -2, -2, 5, 6, Material::Wall);
    live.set(0,0,Material::Mercury);
    live.set(0,1,Material::Sand);
    for (unsigned step = 1; step <= 10; ++step) (void)live.tick();
    const auto saved = live.save_physical_state();
    auto restored = World::restore_physical_state(c, saved);
    require(restored->save_physical_state() == saved, "restore changed canonical save bytes");
    for (unsigned step = 11; step <= 70; ++step) {
        if (step == 25) {
            live.set_simulation_region(RectI64{64,64,32,32});
            restored->set_simulation_region(RectI64{64,64,32,32});
        }
        if (step == 36) {
            live.set_simulation_region(std::nullopt);
            restored->set_simulation_region(std::nullopt);
        }
        (void)live.tick();
        (void)restored->tick();
        require(live.physical_state_hash() == restored->physical_state_hash(),
                "restored delayed interaction diverged");
    }
}
void run(unsigned workers, const std::string& family, bool witness) {
    auto c = settings(workers, family);
    World w(c);
    seed(w, family);
    std::vector<double> timing;
    timing.reserve(520);
    for (unsigned step = 1; step <= 520; ++step) {
        edit(w, family, step);
        const auto before = w.worker_pool_diagnostics();
        const auto start = Clock::now();
        const auto stats = w.tick();
        const auto end = Clock::now();
        if (step > 20)
            timing.push_back(std::chrono::duration<double,std::milli>(end-start).count());
        require(stats.tick == step && !w.has_failed(), "tick failed");
        if (witness && workers > 1 && family == "quiet" && (step == 256 || step == 511)) {
            const auto after = w.worker_pool_diagnostics();
            require(after.completed_dispatches > before.completed_dispatches &&
                    after.completed_tasks >= before.completed_tasks + 16,
                    "parallel epoch dispatch was not observed");
        }
        if (checkpoint(step))
            std::cout << "TRACE," << family << ',' << step << ','
                      << w.state_hash() << ',' << w.physical_state_hash() << ','
                      << w.content_hash() << ',' << stats.visited_cells << ','
                      << stats.moved_cells << ',' << stats.active_blocks_after << '\n';
    }
    std::sort(timing.begin(), timing.end());
    const auto q = [&](std::size_t pct) { return timing[(timing.size()-1)*pct/100]; };
    std::cout << "TIMING," << family << ',' << workers << ',' << timing.size() << ','
              << q(50) << ',' << q(95) << ',' << q(99) << '\n';
    if (family == "quiet") replacement(c);
    if (family == "pressure") restored_deadline(c);
}
}
int main(int argc, char** argv) {
    try {
        require(argc == 3 || argc == 4, "usage: native005 workers quiet|pressure|wave|flora [--require-parallel-epoch]");
        const auto workers = static_cast<unsigned>(std::stoul(argv[1]));
        const std::string family(argv[2]);
        require(workers == 1 || workers == 2 || workers == 4, "unsupported worker count");
        require(family == "quiet" || family == "pressure" || family == "wave" || family == "flora", "unknown family");
        const bool witness = argc == 4;
        require(!witness || std::string(argv[3]) == "--require-parallel-epoch", "unknown switch");
        run(workers, family, witness);
        std::cout << "NATIVE005 PASS\n";
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "NATIVE005 FAIL: " << e.what() << '\n';
        return 1;
    }
}
