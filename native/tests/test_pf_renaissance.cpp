// PRESSUREFLOW-PERFORMANCE-RENAISSANCE-001 regressions.
//  * P2a: a fixed-point gas pass keeps the head cache warm. Reference,
//    cached and cached_dormant stay exactly equivalent at every tick while
//    native body masks move through open air, Water and past sealed pockets,
//    with one and four workers.
//  * G2/G3/G4 approximate gas modes: deterministic across worker counts,
//    closed gas/Water ledgers, live labels only, save/restore continuity with
//    the same execution configuration, and refusal outside the admitted ranges.
//  * B2 pressure bulk transport: exact Water conservation and ledger closure,
//    worker-count determinism, trapped air resisting deep pressure in a
//    diving bell, restore continuity and refusals.
#include "cybersand/world.hpp"

#include <algorithm>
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
// B2 pressure bulk transport: a 64x64 diving bell under a deep pool.
std::unique_ptr<World> bell(bool gas, std::uint32_t workers, bool bulk) {
    auto config = base_config(2, workers);
    if (!gas) {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = 3; request[22] = 2;
        const auto at = request.size() - 2U;
        request[at] = 1;
        request.insert(request.begin() + static_cast<std::ptrdiff_t>(at) + 1, {3, 1, 2, 0, 32});
        config.liquid_solver_policy = *LiquidSolverPolicy::decode(std::span<const std::int32_t>(request)).policy;
    }
    config.pressure_bulk_transport = bulk;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);
    fill(*w, 0, 0, 2, 120, Material::Wall);
    fill(*w, 126, 0, 2, 120, Material::Wall);
    fill(*w, 2, 24, 124, 96, Material::Water);
    fill(*w, 48, 40, 32, 2, Material::Wall);        // bell roof
    fill(*w, 48, 40, 2, 60, Material::Wall);        // bell walls, open below y=100
    fill(*w, 78, 40, 2, 60, Material::Wall);
    fill(*w, 50, 42, 28, 50, Material::Empty);      // trapped air
    return w;
}

std::uint64_t water_in(const World& w) { return w.water_quantity({50, 42, 28, 58}); }

void bulk_transport_conserves_and_resists() {
    auto one = bell(true, 1, true), four = bell(true, 4, true), open = bell(false, 4, true);
    const auto water = one->water_quantity({0, 0, 128, 128});
    const auto start_inside = water_in(*one);
    for (int tick = 1; tick <= 400; ++tick) {
        for (auto* w : {one.get(), four.get(), open.get()}) (void)w->tick();
        check(!one->has_failed() && !four->has_failed() && !open->has_failed(), "bulk transport quarantined");
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk transport differs between one and four workers at tick " + std::to_string(tick));
        for (auto* w : {one.get(), open.get()}) {
            check(w->water_quantity({0, 0, 128, 128}) == water, "bulk transport changed the Water quantity");
            const auto q = w->quantity_ledger();
            std::uint64_t produced = q.baseline_water, consumed = 0;
            for (const auto& flow : q.kinds) { produced += flow.produced; consumed += flow.consumed; }
            check(q.water_visible + q.water_overfill == produced - consumed, "bulk Water ledger did not close");
        }
        const auto g = one->gas_ledger();
        check(g.created + g.absorbed == g.vented + g.collapsed + g.amount_live, "bulk gas balance does not close");
    }
    // Deep pressure pushes Water up into the bell; trapped air resists it.
    check(water_in(*open) > start_inside, "pressure never lifted Water into the gas-free bell");
    check(water_in(*one) + 4U * 255U < water_in(*open), "trapped air did not resist the rising Water");
    check(!one->gas_compartments().empty(), "the bell's air was not kept as a pocket");
    // Restore continuity with the same execution configuration.
    const auto bytes = one->save_physical_state();
    auto restored = World::restore_physical_state(one->config(), bytes);
    for (int tick = 0; tick < 40; ++tick) {
        (void)one->tick(); (void)restored->tick();
        check(one->physical_state_hash() == restored->physical_state_hash(), "restored bulk transport diverged");
    }
    // Refusals: no Wave beside it, PressureFlow Water required.
    bool refused = false;
    try { auto c = base_config(2, 1); c.pressure_bulk_transport = true; c.wave_flow.enabled = true; World w(c); }
    catch (const std::invalid_argument&) { refused = true; }
    check(refused, "bulk transport accepted wave_flow");
    refused = false;
    try { WorldConfig c; c.pressure_bulk_transport = true; World w(c); } catch (const std::invalid_argument&) { refused = true; }
    check(refused, "bulk transport accepted a non-PressureFlow Water policy");
}
// B2 owner feedback (2026-12-04): a body must stay whole (no holes or thin
// interior cells left by fast lateral flux), and pressure must still push
// Water through a channel under a divider.
std::unique_ptr<World> vessels(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);
    fill(*w, 0, 0, 2, 120, Material::Wall);
    fill(*w, 126, 0, 2, 120, Material::Wall);
    fill(*w, 62, 8, 4, 104, Material::Wall);    // divider, open below y = 112
    fill(*w, 2, 24, 60, 96, Material::Water);   // high left chamber
    fill(*w, 66, 96, 60, 24, Material::Water);  // low right chamber
    fill(*w, 80, 10, 24, 24, Material::Water);  // a block falling into it
    return w;
}

void bulk_transport_keeps_bodies_whole_and_transmits() {
    auto one = vessels(1), four = vessels(4);
    const RectI64 left{2, 0, 60, 120};
    const auto before = one->water_quantity(left);
    for (int tick = 1; tick <= 300; ++tick) {
        (void)one->tick(); (void)four->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk vessels differ between one and four workers at tick " + std::to_string(tick));
    }
    check(before - one->water_quantity(left) >= 600U * 255U, "pressure did not push Water under the divider");
    int holes = 0, thin = 0;
    for (int y = 1; y < 119; ++y)
        for (int x = 3; x < 125; ++x) {
            if (one->get(x - 1, y) != Material::Water || one->get(x + 1, y) != Material::Water ||
                one->get(x, y - 1) != Material::Water || one->get(x, y + 1) != Material::Water) continue;
            if (one->get(x, y) == Material::Empty) ++holes;
            else if (one->get(x, y) == Material::Water && one->liquid_mass(x, y) < 128U) ++thin;
        }
    check(holes <= 4, "bulk Water body has " + std::to_string(holes) + " interior holes");
    check(thin <= 16, "bulk Water body has " + std::to_string(thin) + " thin interior cells");
}
// B2 ballistic pour: sideways-moving falling-stream Water leaves as Ballistic
// Water. Grid plus in-flight Water is conserved, worker counts agree, and the
// option is refused without bulk transport.
std::unique_ptr<World> pour_scene(std::uint32_t workers, std::uint8_t pour, bool inertia = false) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    config.pressure_bulk_ballistic_pour = pour;
    config.pressure_bulk_inertia = inertia;
    config.ballistic_water.enabled = true;
    config.ballistic_water.capacity = 4096;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);
    fill(*w, 0, 40, 48, 2, Material::Wall);     // platform with an open edge at x = 48
    fill(*w, 0, 16, 48, 24, Material::Water);
    return w;
}

void bulk_ballistic_pour_conserves() {
    auto one = pour_scene(1, 8), four = pour_scene(4, 8), off = pour_scene(1, 0);
    const auto total = [](const World& w) {
        return w.water_quantity({0, 0, 128, 128}) + w.ballistic_water_snapshot().in_flight_quantity;
    };
    const auto water = total(*one);
    for (int tick = 1; tick <= 200; ++tick) {
        for (auto* w : {one.get(), four.get(), off.get()}) (void)w->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "ballistic pour differs between one and four workers at tick " + std::to_string(tick));
        check(total(*one) == water, "ballistic pour changed grid plus in-flight Water");
    }
    check(one->ballistic_water_snapshot().ledger.launched_parcels >
              off->ballistic_water_snapshot().ledger.launched_parcels + 50U,
          "ballistic pour launched no stream Water");
    bool refused = false;
    try { auto c = base_config(2, 1); c.pressure_bulk_ballistic_pour = 8; World w(c); }
    catch (const std::invalid_argument&) { refused = true; }
    check(refused, "ballistic pour accepted without bulk transport");
}
// B2 owner feedback (2026-12-04): falling Water must accelerate under
// gravity (a free block must not slide down one row per tick like a wall),
// stay whole while it falls, and spread after it lands.
std::unique_ptr<World> drop_scene(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 64, 256};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 248, 64, 8, Material::Wall);
    fill(*w, 24, 8, 16, 32, Material::Water);
    return w;
}

void bulk_falls_accelerate_and_stay_whole() {
    auto one = drop_scene(1), four = drop_scene(4);
    const RectI64 all{0, 0, 64, 248};
    const auto water = one->water_quantity(all);
    const auto lowest = [](const World& w) {
        for (int y = 247; y >= 0; --y)
            for (int x = 0; x < 64; ++x) if (w.get(x, y) == Material::Water) return y;
        return -1;
    };
    for (int tick = 1; tick <= 300; ++tick) {
        (void)one->tick(); (void)four->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk fall differs between one and four workers at tick " + std::to_string(tick));
        check(one->water_quantity(all) == water, "bulk fall changed the Water quantity at tick " + std::to_string(tick));
        if (tick == 50) {
            // One row per tick would put the block's lowest row at 89.
            check(lowest(*one) >= 39 + 100, "falling Water did not accelerate (lowest row " +
                  std::to_string(lowest(*one)) + ")");
            int cells = 0;
            for (int y = 0; y < 248; ++y)
                for (int x = 0; x < 64; ++x) cells += one->get(x, y) == Material::Water ? 1 : 0;
            check(cells >= 16 * 32 - 8, "the falling block broke up (" + std::to_string(cells) + " cells)");
        }
    }
    int top = 248;
    for (int y = 0; y < 248 && top == 248; ++y)
        for (int x = 0; x < 64; ++x) if (one->get(x, y) == Material::Water) { top = y; break; }
    check(248 - top <= 16, "the landed block still stands " + std::to_string(248 - top) + " rows tall");
}
// B2 owner feedback (2026-12-04): Water standing on a shelf that ends at an
// open lip must not hold a full-height wall there. The face leaves at its
// Torricelli speed (one cell per tick at most), the body behind spreads with
// half Ballistic Water's gravity, and the drawdown reaches the far wall.
std::unique_ptr<World> ledge_scene(std::uint32_t workers, int depth = 50, bool inertia = false) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    config.pressure_bulk_inertia = inertia;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 192, 160};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 152, 192, 8, Material::Wall);
    fill(*w, 40, 120, 120, 4, Material::Wall);   // shelf, open at x = 40
    fill(*w, 156, 40, 4, 80, Material::Wall);    // far wall
    fill(*w, 40, 120 - depth, 116, depth, Material::Water);
    return w;
}

void bulk_open_face_draws_down() {
    auto one = ledge_scene(1), four = ledge_scene(4);
    const RectI64 all{0, 0, 192, 152}, shelf{40, 0, 116, 120};
    const auto water = one->water_quantity(all);
    std::unique_ptr<World> restored;
    for (int tick = 1; tick <= 120; ++tick) {
        (void)one->tick(); (void)four->tick();
        if (restored != nullptr) {
            (void)restored->tick();
            check(one->physical_state_hash() == restored->physical_state_hash(),
                  "restored open face diverged at tick " + std::to_string(tick));
        }
        check(one->physical_state_hash() == four->physical_state_hash(),
              "open face differs between one and four workers at tick " + std::to_string(tick));
        check(one->water_quantity(all) == water, "open face changed the Water quantity at tick " + std::to_string(tick));
        // Mid-pour save/restore continuity.
        if (tick == 60) restored = World::restore_physical_state(one->config(), one->save_physical_state());
    }
    // The one-cell-per-tick body kept about 4624 cells on the shelf and the
    // far column full (50 rows) at tick 120.
    const auto left = one->water_quantity(shelf) / 255U;
    check(left <= 4000U, "the open face drained too slowly (" + std::to_string(left) + " cells left)");
    int far = 0;
    for (int y = 0; y < 120; ++y) far += one->get(150, y) == Material::Water ? 1 : 0;
    check(far <= 45, "the drawdown never reached the far wall (" + std::to_string(far) + " rows)");
}


// Owner feedback (2026-12-04, ADAPTIVE-SPILL-HYDRODYNAMICS-001): Water should
// carry sideways inertia to an edge. With pressure_bulk_inertia a deep shelf
// drains faster than without, Water exceeds one cell per tick sideways, and
// that state stays exact across workers, quantity and save/restore.
void bulk_inertia_carries_water_over_the_edge() {
    auto one = ledge_scene(1, 100, true), four = ledge_scene(4, 100, true);
    const RectI64 all{0, 0, 192, 152}, shelf{40, 0, 116, 120};
    const auto water = one->water_quantity(all);
    std::unique_ptr<World> restored;
    bool fast = false;
    for (int tick = 1; tick <= 120; ++tick) {
        (void)one->tick(); (void)four->tick();
        if (restored != nullptr) {
            (void)restored->tick();
            check(one->physical_state_hash() == restored->physical_state_hash(),
                  "restored bulk inertia diverged at tick " + std::to_string(tick));
        }
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk inertia differs between one and four workers at tick " + std::to_string(tick));
        check(one->water_quantity(all) == water, "bulk inertia changed the Water quantity at tick " + std::to_string(tick));
        for (int y = 0; y < 152 && !fast; ++y)
            for (int x = 0; x < 192 && !fast; ++x) {
                const auto flow = one->pressure_cell(x, y).flow;
                fast = flow > PressureFlowParameters::kFlowScale || flow < -PressureFlowParameters::kFlowScale;
            }
        // Save/restore while Water may hold more than one cell per tick of velocity.
        if (tick == 60) restored = World::restore_physical_state(one->config(), one->save_physical_state());
    }
    check(fast, "bulk inertia never moved Water faster than one cell per tick");
    // Without inertia this shelf keeps about 6192 cells at tick 120.
    const auto left = one->water_quantity(shelf) / 255U;
    check(left <= 5600U, "bulk inertia drained no faster (" + std::to_string(left) + " cells left)");
    bool refused = false;
    try { auto c = base_config(2, 1); c.pressure_bulk_inertia = true; World w(c); }
    catch (const std::invalid_argument&) { refused = true; }
    check(refused, "bulk inertia accepted without bulk transport");
}

// Inertia with ballistic pour: open faces throw Ballistic Water with coyote
// time and face columns peel off as blobs. Grid plus in-flight Water stays
// exact, workers agree, and a save taken while coyote parcels fly restores
// to the same continuation.
void bulk_inertia_pour_conserves_and_restores() {
    auto one = pour_scene(1, 8, true), four = pour_scene(4, 8, true);
    const auto total = [](const World& w) {
        return w.water_quantity({0, 0, 128, 128}) + w.ballistic_water_snapshot().in_flight_quantity;
    };
    const auto water = total(*one);
    std::unique_ptr<World> restored;
    for (int tick = 1; tick <= 160; ++tick) {
        (void)one->tick(); (void)four->tick();
        if (restored != nullptr) {
            (void)restored->tick();
            check(one->physical_state_hash() == restored->physical_state_hash(),
                  "restored inertia pour diverged at tick " + std::to_string(tick));
        }
        check(one->physical_state_hash() == four->physical_state_hash(),
              "inertia pour differs between one and four workers at tick " + std::to_string(tick));
        check(total(*one) == water, "inertia pour changed grid plus in-flight Water at tick " + std::to_string(tick));
        if (tick == 40) {
            check(one->ballistic_parcel_count() > 0U, "inertia pour had no Water in flight to save");
            restored = World::restore_physical_state(one->config(), one->save_physical_state());
        }
    }
    check(one->ballistic_water_snapshot().ledger.launched_parcels > 50U, "inertia pour launched no face or stream Water");
}

// Ballistic pour restores at any tick, with and without inertia. Parcels
// advance before the bulk pass, so they may not read last tick's unsaved
// falling-run bits, and a cell that loses its Water also loses its saved-only-
// for-Water fall speed. (Restores at ticks 10, 20, 30 and 50 diverged at once.)
void bulk_pour_restores_at_any_tick() {
    for (const bool inertia : {false, true}) {
        auto w = pour_scene(1, 8, inertia);
        std::unique_ptr<World> restored;
        int restored_at = 0;
        for (int tick = 1; tick <= 110; ++tick) {
            (void)w->tick();
            if (restored != nullptr) {
                (void)restored->tick();
                check(w->physical_state_hash() == restored->physical_state_hash(),
                      std::string(inertia ? "inertia" : "plain") + " pour restored at tick " + std::to_string(restored_at) +
                          " diverged at tick " + std::to_string(tick));
            }
            if (tick % 10 == 0 && tick <= 100) {
                restored = World::restore_physical_state(w->config(), w->save_physical_state());
                restored_at = tick;
            }
        }
    }
}

// Owner feedback (2026-12-04): with inertia and ballistic pour, a pool over a
// drain grew a tall one-cell spike and a fountain over the drain, and the
// waterfall's landing grew a spout. Parcels passing through falling Water
// landed inside it and their remainder climbed the falling column. Now that
// remainder joins the Water it hit as overfill, and a drain's falling column
// beside a pool is not an open face. Exact across workers and quantity.
std::unique_ptr<World> drain_scene(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    config.pressure_bulk_ballistic_pour = 8;
    config.pressure_bulk_inertia = true;
    config.ballistic_water.enabled = true;
    config.ballistic_water.capacity = 4096;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);    // lower basin floor
    fill(*w, 0, 0, 2, 120, Material::Wall);
    fill(*w, 126, 0, 2, 120, Material::Wall);
    fill(*w, 2, 70, 124, 4, Material::Wall);     // upper pool floor ...
    fill(*w, 61, 70, 6, 4, Material::Empty);     // ... with a six-cell drain
    fill(*w, 2, 40, 124, 30, Material::Water);
    return w;
}

void bulk_inertia_drain_keeps_surface() {
    auto one = drain_scene(1), four = drain_scene(4);
    const auto total = [](const World& w) {
        return w.water_quantity({0, 0, 128, 128}) + w.ballistic_water_snapshot().in_flight_quantity;
    };
    const auto water = total(*one);
    int worst = 0;
    for (int tick = 1; tick <= 300; ++tick) {
        (void)one->tick(); (void)four->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "inertia drain differs between one and four workers at tick " + std::to_string(tick));
        check(total(*one) == water, "inertia drain changed grid plus in-flight Water at tick " + std::to_string(tick));
        // Tallest Water over the drain above the pool surface 20+ cells away.
        int ref = 0, n = 0;
        for (const int x : {30, 35, 40, 88, 93, 98})
            for (int y = 0; y < 70; ++y)
                if (one->get(x, y) == Material::Water) { ref += y; ++n; break; }
        if (n == 0) continue;
        ref /= n;
        for (int x = 54; x < 74; ++x)
            for (int y = 0; y < 70; ++y)
                if (one->get(x, y) == Material::Water) { worst = std::max(worst, ref - y); break; }
    }
    // Before: a 60-row spike, and a third of all deposit writes climbed a column.
    check(worst <= 12, "a spike stood " + std::to_string(worst) + " rows over the drain");
    const auto l = one->ballistic_water_snapshot().ledger;
    check(l.deposit_writes > 1000U, "inertia drain deposited too little Ballistic Water to judge");
    check(l.column_deposits * 20U < l.deposit_writes,
          "landing Water still climbed columns (" + std::to_string(l.column_deposits) + " of " +
              std::to_string(l.deposit_writes) + " writes)");
}
} // namespace

void test_pf_renaissance_gas_modes() {
    fixed_point_pass_keeps_exact_equivalence();
    approximate_modes_are_deterministic_and_restorable();
    out_of_range_approximations_refuse();
    bulk_transport_conserves_and_resists();
    bulk_transport_keeps_bodies_whole_and_transmits();
    bulk_ballistic_pour_conserves();
    bulk_falls_accelerate_and_stay_whole();
    bulk_open_face_draws_down();
    bulk_inertia_carries_water_over_the_edge();
    bulk_inertia_pour_conserves_and_restores();
    bulk_pour_restores_at_any_tick();
    bulk_inertia_drain_keeps_surface();
}
