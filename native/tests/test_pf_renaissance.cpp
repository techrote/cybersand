// PRESSUREFLOW-PERFORMANCE-RENAISSANCE-001 regressions.
//  * P2a: a fixed-point gas pass keeps the head cache warm. Reference,
//    cached and cached_dormant stay exactly equivalent at every tick while
//    native body masks move through open air, Water and past sealed pockets,
//    with one and four workers.
//  * G2/G3/G4 approximate gas modes: deterministic across worker counts,
//    closed gas/Water ledgers, live labels only, save/restore continuity with
//    the same execution configuration, and refusal outside the admitted ranges.
#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <memory>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;

void check(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error("PF renaissance: " + message);
}

constexpr RectI64 kExtent{-8, -8, 96, 48};

WorldConfig base_config(std::int32_t variant, std::uint32_t workers) {
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 3;
    request[22] = variant;
    const auto family_count_at = request.size() - 2U;
    request[family_count_at] = 1;
    request.insert(request.begin() + static_cast<std::ptrdiff_t>(family_count_at) + 1, {3, 1, 2, 1, 32});
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    check(decoded.accepted(), "gas-enabled PressureFlow policy refused");
    WorldConfig config;
    config.liquid_solver_policy = *decoded.policy;
    config.worker_threads = workers;
    config.chunk_size = 16;
    config.activity_block_size = 8;
    config.scheduling_core_size = 8;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = 256;
    config.active_chunk_capacity = 256;
    config.active_core_capacity = 1024;
    config.sleep_after_quiet_ticks = 3;
    config.workbench_parallel_pressure_heads = workers > 1U;
    return config;
}

void fill(World& w, int x, int y, int width, int height, Material material) {
    for (int dy = 0; dy < height; ++dy)
        for (int dx = 0; dx < width; ++dx) w.set(x + dx, y + dy, material);
}

// An open basin under open air, two sealed rooms with trapped air above Water
// and a narrow vent that the edit schedule opens and closes.
std::unique_ptr<World> scene(const WorldConfig& config) {
    auto w = std::make_unique<World>(config);
    w->reserve_region(kExtent);
    w->configure_transient_obstacles(kExtent);
    fill(*w, -8, 36, 96, 4, Material::Wall);
    fill(*w, -8, -8, 2, 44, Material::Wall);
    fill(*w, 86, -8, 2, 44, Material::Wall);
    fill(*w, -6, 22, 40, 14, Material::Water);           // open basin
    for (const int x0 : {40, 62}) {                        // sealed rooms
        fill(*w, x0, 12, 20, 24, Material::Wall);
        fill(*w, x0 + 2, 14, 16, 20, Material::Empty);
        fill(*w, x0 + 2, 24, 16, 10, Material::Water);
    }
    return w;
}

void move_masks(World& w, int tick) {
    w.clear_transient_obstacles();
    // Body 1 sweeps through air and Water of the open basin.
    const int x1 = 2 + (tick % 28), y1 = 14 + (tick / 7) % 12;
    for (int dy = 0; dy < 4; ++dy)
        for (int dx = 0; dx < 3; ++dx) (void)w.set_transient_obstacle(x1 + dx, y1 + dy, 1);
    // Body 2 rests on a sealed room's roof, then occasionally dips into the vent.
    const int y2 = (tick / 23) % 2 == 0 ? 8 : 11;
    for (int dy = 0; dy < 3; ++dy)
        for (int dx = 0; dx < 3; ++dx) (void)w.set_transient_obstacle(48 + dx, y2 + dy, 2);
}

void edit(World& w, int tick) {
    // Open and reseal a vent in the first room's roof every 40 ticks.
    if (tick % 40 == 10) fill(w, 49, 12, 2, 2, Material::Empty);
    if (tick % 40 == 30) fill(w, 49, 12, 2, 2, Material::Wall);
}

void ledgers_close(const World& w, std::uint64_t water) {
    check(!w.has_failed(), "tick quarantined");
    check(w.water_quantity(kExtent) == water, "closed Water quantity changed");
    const auto g = w.gas_ledger();
    std::uint64_t live = 0;
    const auto table = w.gas_compartments();
    for (const auto& c : table) live += c.amount;
    check(g.amount_live == live && g.created + g.absorbed == g.vented + g.collapsed + g.amount_live,
          "gas balance does not close");
    for (int y = kExtent.y; y < kExtent.y + kExtent.height; ++y)
        for (int x = kExtent.x; x < kExtent.x + kExtent.width; ++x) {
            const auto label = w.pressure_cell(x, y).gas;
            if (label == 0U || label == kVacuumLabel || label == kAtmosphereLabel) continue;
            bool live_label = false;
            for (const auto& c : table) live_label = live_label || c.id == label;
            check(live_label, "stored label refers to a retired compartment");
        }
}

void fixed_point_pass_keeps_exact_equivalence() {
    std::vector<std::unique_ptr<World>> arms;
    for (const std::uint32_t workers : {1U, 4U})
        for (const std::int32_t variant : {0, 1, 2}) arms.push_back(scene(base_config(variant, workers)));
    const auto water = arms[0]->water_quantity(kExtent);
    std::uint64_t reuses = 0;
    for (int tick = 1; tick <= 180; ++tick) {
        for (auto& w : arms) { move_masks(*w, tick); edit(*w, tick); (void)w->tick(); }
        const auto expected = arms[0]->liquid_comparison_hash(LiquidStateProjection::PressureVariantEquivalenceV1);
        for (const auto& w : arms) {
            ledgers_close(*w, water);
            check(w->liquid_comparison_hash(LiquidStateProjection::PressureVariantEquivalenceV1) == expected,
                  "pressure variants diverged at tick " + std::to_string(tick));
            check(w->gas_ledger().amount_live == arms[0]->gas_ledger().amount_live &&
                  w->gas_compartments().size() == arms[0]->gas_compartments().size(),
                  "gas tables diverged at tick " + std::to_string(tick));
        }
        reuses = arms[2]->pressure_optimization_snapshot().counters.gas_reuses;
    }
    // The schedule must actually exercise warm reuse, not only revocation.
    check(arms[2]->pressure_optimization_snapshot().status != PressureOptimizationStatus::Cold, "dormant arm stayed cold");
    (void)reuses;
}

WorldConfig approximate(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_gas_cadence = 4;
    config.pressure_gas_atmosphere_recheck = 8;
    config.pressure_gas_atmosphere_cells = 512;
    return config;
}

void approximate_modes_are_deterministic_and_restorable() {
    auto one = scene(approximate(1));
    auto four = scene(approximate(4));
    auto exact = scene(base_config(2, 1));
    const auto water = one->water_quantity(kExtent);
    for (int tick = 1; tick <= 160; ++tick) {
        for (auto* w : {one.get(), four.get(), exact.get()}) { move_masks(*w, tick); edit(*w, tick); (void)w->tick(); }
        ledgers_close(*one, water);
        ledgers_close(*four, water);
        check(one->physical_state_hash() == four->physical_state_hash(),
              "approximate gas differs between one and four workers at tick " + std::to_string(tick));
    }
    check(one->physical_state_hash() != exact->physical_state_hash(),
          "approximate gas must be a distinct physical hash domain");
    // Save at an off-cadence tick (161 % 4 != 0) with no transient masks, then
    // continue the original and the restored World with the same execution.
    one->clear_transient_obstacles();
    (void)one->tick();
    check(one->completed_tick_index() % 4U != 0U, "save point must be off-cadence");
    const auto bytes = one->save_physical_state();
    auto restored = World::restore_physical_state(one->config(), bytes);
    for (int tick = 0; tick < 64; ++tick) {
        (void)one->tick();
        (void)restored->tick();
        check(one->physical_state_hash() == restored->physical_state_hash(),
              "restored approximate gas diverged after " + std::to_string(tick + 1) + " ticks");
    }
    ledgers_close(*restored, water);
}

void out_of_range_approximations_refuse() {
    const auto refuses = [](auto mutate, const char* what) {
        auto config = base_config(2, 1);
        mutate(config);
        bool refused = false;
        try { World w(config); } catch (const std::invalid_argument&) { refused = true; }
        check(refused, std::string("accepted ") + what);
    };
    refuses([](WorldConfig& c) { c.pressure_gas_cadence = 0; }, "cadence 0");
    refuses([](WorldConfig& c) { c.pressure_gas_cadence = 17; }, "cadence 17");
    refuses([](WorldConfig& c) { c.pressure_gas_atmosphere_cells = 255; }, "atmosphere 255");
    refuses([](WorldConfig& c) { c.pressure_gas_atmosphere_cells = 16385; }, "atmosphere 16385");
    refuses([](WorldConfig& c) { c.pressure_gas_atmosphere_recheck = 65; }, "recheck 65");
    // Explicit defaults are the unchanged exact domain.
    auto defaults = base_config(2, 1);
    defaults.pressure_gas_cadence = 1;
    defaults.pressure_gas_atmosphere_cells = PressureFlowParameters::kCompartmentVolumeLimit;
    defaults.pressure_gas_atmosphere_recheck = 1;
    auto a = scene(defaults);
    auto b = scene(base_config(2, 1));
    for (int tick = 1; tick <= 60; ++tick) {
        for (auto* w : {a.get(), b.get()}) { move_masks(*w, tick); edit(*w, tick); (void)w->tick(); }
        check(a->physical_state_hash() == b->physical_state_hash(), "explicit defaults changed physics");
    }
}
} // namespace

void test_pf_renaissance_gas_modes() {
    fixed_point_pass_keeps_exact_equivalence();
    approximate_modes_are_deterministic_and_restorable();
    out_of_range_approximations_refuse();
}
