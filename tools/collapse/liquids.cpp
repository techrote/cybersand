// How each liquid law falls, levels, balances and holds air, and what a tick costs.
// Build against native/src (see docs/operations/collapse-theatre.md). One line a case.
#include "cybersand/world.hpp"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <functional>
#include <memory>
#include <span>
#include <string>
#include <vector>
using namespace cybersand;
constexpr int W = 384, H = 256;
struct Law { std::string name; Material material; int family; bool gas; int fall, level, head = 0; }; // family 0 cellular, 1 wave, 2 pressure
std::unique_ptr<World> open(const Law& law) {
    WorldConfig c;
    c.chunk_size = 64; c.activity_block_size = 16; c.scheduling_core_size = 32; c.worker_threads = 6; c.parallel_job_threshold = 2;
    c.maximum_chunk_count = 256; c.active_chunk_capacity = 256; c.active_core_capacity = 4096; c.sleep_after_quiet_ticks = 8;
    if (law.family == 1) { c.wave_flow.enabled = true; c.wave_flow.substeps = 2; }
    if (law.family == 2) {
        auto r = LiquidSolverPolicy::default_request(); r[21] = 3; r[22] = 2; const auto at = r.size() - 2U; r[at] = 1;
        r.insert(r.begin() + static_cast<std::ptrdiff_t>(at) + 1, {3, 1, 2, law.gas ? 1 : 0, 32});
        c.liquid_solver_policy = *LiquidSolverPolicy::decode(std::span<const std::int32_t>(r)).policy;
        c.pressure_bulk_transport = true; c.pressure_bulk_inertia = true; c.pressure_gas_cadence = law.gas ? 4 : 1; c.workbench_parallel_pressure_heads = true;
    }
    auto w = std::make_unique<World>(c);
    w->reserve_region({0, 0, W, H}); w->set_simulation_region(RectI64{0, 0, W, H});
    if (law.fall > 1 || law.level > 1) w->set_swift_fall(law.material, static_cast<std::uint8_t>(law.fall), static_cast<std::uint8_t>(law.level));
    if (law.head) w->set_head_flow(law.material, static_cast<std::uint8_t>(law.head));
    return w;
}
void fill(World& w, int x, int y, int a, int b, Material m) { for (int j = y; j < y + b; ++j) for (int i = x; i < x + a; ++i) w.set(i, j, m); }
int count(const World& w, Material m, int x, int y, int a, int b) { int n = 0; for (int j = y; j < y + b; ++j) for (int i = x; i < x + a; ++i) n += w.stored_material(i, j) == m; return n; }
int depth(const World& w, Material m, int x) { int n = 0; for (int y = 0; y < H; ++y) n += w.stored_material(x, y) == m; return n; }
// Ticks until done, and the middle and slowest tick in microseconds.
void play(const Law& law, const char* scene, int limit, const std::function<void(World&)>& build, const std::function<bool(const World&)>& done, const std::function<std::string(const World&)>& tail = {}) {
    auto w = open(law); fill(*w, 0, H - 6, W, 6, Material::Wall); fill(*w, 0, 0, 4, H, Material::Wall); fill(*w, W - 4, 0, 4, H, Material::Wall); build(*w);
    std::vector<double> cost; int took = -1;
    for (int t = 1; t <= limit; ++t) {
        const auto a = std::chrono::steady_clock::now(); (void)w->tick();
        cost.push_back(std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - a).count());
        if (done(*w)) { took = t; break; }
    }
    const auto water = w->water_quantity({0, 0, W, H}); const int left = count(*w, law.material, 0, 0, W, H);
    std::sort(cost.begin(), cost.end());
    std::printf("%-26s %-9s %s%5d ticks  tick med %5.0f us  p99 %5.0f us %s\n", law.name.c_str(), scene, took < 0 ? "NOT in " : "       ", took < 0 ? limit : took,
        cost[cost.size() / 2], cost[cost.size() * 99 / 100], ((tail ? tail(*w) : std::string{}) + (law.family ? " mass " + std::to_string(water) : " cells " + std::to_string(left))).c_str());
}
int main(int argc, char** argv) {
    const std::vector<Law> laws{
        {"oil, as it is", Material::Oil, 0, false, 0, 0}, {"oil, swift", Material::Oil, 0, false, 5, 6}, {"oil, swift with head", Material::Oil, 0, false, 5, 6, 12},
        {"acid, as it is", Material::Acid, 0, false, 0, 0}, {"acid, swift", Material::Acid, 0, false, 5, 6}, {"acid, swift with head", Material::Acid, 0, false, 5, 6, 16},
        {"lava, as it is", Material::Lava, 0, false, 0, 0}, {"lava, swift", Material::Lava, 0, false, 4, 2}, {"lava, swift with head", Material::Lava, 0, false, 4, 2, 4},
        {"water on Wave Flow", Material::Water, 1, false, 0, 0}, {"water on Wave with head", Material::Water, 1, false, 0, 0, 16},
        {"water on PressureFlow", Material::Water, 2, false, 0, 0}, {"water on PF with air", Material::Water, 2, true, 0, 0}};
    for (const auto& law : laws) {
        if (argc > 1 && law.name.find(argv[1]) == std::string::npos) continue;
        const auto m = law.material;
        play(law, "fall", 900, [&](World& w) { fill(w, 160, 20, 60, 40, m); }, [&](const World& w) { return count(w, m, 4, 0, W - 8, 170) == 0; });
        play(law, "level", 3000, [&](World& w) { fill(w, 4, 130, 90, 120, m); }, [&](const World& w) { const int a = depth(w, m, 10), b = depth(w, m, W - 12); return b > 0 && a - b <= 3; },
            [&](const World& w) { return "left " + std::to_string(depth(w, m, 10)) + " right " + std::to_string(depth(w, m, W - 12)); });
        play(law, "U-tube", 3000, [&](World& w) { fill(w, 60, 60, 4, 176, Material::Wall); fill(w, 4, 100, 56, 150, m); fill(w, 124, 60, 4, 190, Material::Wall); fill(w, 64, 236, 60, 14, m); },
            [&](const World& w) { return depth(w, m, 30) - depth(w, m, 95) <= 4; }, [&](const World& w) { return "left " + std::to_string(depth(w, m, 30)) + " right " + std::to_string(depth(w, m, 95)); });
        play(law, "diving bell", 900, [&](World& w) { fill(w, 4, 60, W - 8, 190, m); fill(w, 150, 120, 60, 4, Material::Wall); fill(w, 150, 120, 4, 90, Material::Wall); fill(w, 206, 120, 4, 90, Material::Wall); fill(w, 154, 124, 52, 80, Material::Empty); },
            [&](const World&) { return false; }, [&](const World& w) { return "air kept " + std::to_string(count(w, Material::Empty, 154, 124, 52, 86) * 100 / (52 * 80)) + "%"; });
    }
}
