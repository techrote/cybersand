// WAVEFLOW RENAISSANCE II: the row shortcuts of Wave Water change nothing.
//
// 1. Every vector kernel returns exactly what its portable version returns.
// 2. Random Worlds, solved with the shortcuts and with the literal full solve,
//    hold the same physical state after every tick: rooms, shafts, thin floors,
//    lids, Oil, Sand, overfill, moving bodies, edits, paused regions, and the
//    whole range of laws. `test_wave_rows seeds=N first=N ticks=N` widens it.
#include "cybersand/world.hpp"
#include "../src/wave_rows.hpp"

#include <array>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
namespace rows = cybersand::detail::wave_rows;

namespace {

void require(bool ok, const std::string& what) { if (!ok) throw std::runtime_error(what); }

using Rng = std::mt19937_64;
int pick(Rng& rng, int low, int high) { return low + static_cast<int>(rng() % static_cast<std::uint64_t>(high - low + 1)); }

void kernels_agree() {
    const auto fast = rows::select(true), plain = rows::select(false);
    if (!fast.vector) { std::printf("kernels: no vector path on this processor\n"); return; }
    Rng rng(7);
    for (int round = 0; round < 40'000; ++round) {
        const int columns = pick(rng, 0, 3) == 0 ? 32 : 64;
        std::array<std::uint64_t, 72> cells{};
        std::array<std::uint8_t, 72> meta{}, meta2{}, marks{};
        for (auto& cell : cells) {
            const auto kind = pick(rng, 0, 9);
            const std::uint64_t material = kind < 6 ? 3U : kind == 6 ? 16U : kind == 7 ? 0U : static_cast<std::uint64_t>(pick(rng, 0, 300));
            const std::uint64_t mass = kind < 4 ? 255U : static_cast<std::uint64_t>(pick(rng, 0, kind == 5 ? 65535 : 400));
            cell = material | (mass << 16U) | (rng() << 32U);
        }
        for (auto& m : meta) m = static_cast<std::uint8_t>(pick(rng, 0, 3) != 0 ? (pick(rng, 0, 5) << 5) | 21 : pick(rng, 0, 255));
        for (auto& m : marks) m = static_cast<std::uint8_t>(rng());
        meta2 = meta;
        const auto a = fast.classify(cells.data(), meta.data(), columns, 3, 16, 255, 4), b = plain.classify(cells.data(), meta.data(), columns, 3, 16, 255, 4);
        require(a.water == b.water && a.oil == b.oil && a.empty == b.empty && a.exact == b.exact && a.full == b.full, "classify disagrees");

        const auto every = columns == 64 ? ~std::uint64_t{0} : (std::uint64_t{1} << columns) - 1U;
        const auto some = rng() & (pick(rng, 0, 1) != 0 ? every : rng()) & every, others = rng();
        std::array<std::int32_t, 64> e1{}, l1{}, o1{}, h1{}, base{};
        for (auto& v : base) v = pick(rng, -2'000'000, 2'000'000);
        for (std::size_t k = 0; k < 64; ++k) { e1[k] = pick(rng, -9999, 9999); l1[k] = pick(rng, 0, 9999); o1[k] = pick(rng, 0, 99); h1[k] = pick(rng, 0, 1 << 26); }
        auto e2 = e1, l2 = l1, o2 = o1, h2 = h1;
        const auto x = fast.tally(cells.data(), some, others, round, 255, e1.data(), l1.data(), o1.data(), columns);
        const auto y = plain.tally(cells.data(), some, others, round, 255, e2.data(), l2.data(), o2.data(), columns);
        require(x.over == y.over && x.hollow == y.hollow && e1 == e2 && l1 == l2 && o1 == o2, "tally disagrees");
        const auto rise = pick(rng, 0, 2'000'000);
        fast.pool_heads(h1.data(), meta.data(), base.data(), rise, 1 << 20, marks.data(), some, columns);
        plain.pool_heads(h2.data(), meta2.data(), base.data(), rise, 1 << 20, marks.data(), some, columns);
        require(h1 == h2 && meta == meta2, "pool_heads disagrees");
        fast.dry_cells(h1.data(), meta.data(), some, others, 8, columns);
        plain.dry_cells(h2.data(), meta2.data(), some, others, 8, columns);
        require(h1 == h2 && meta == meta2, "dry_cells disagrees");

        std::array<std::int32_t, 64> flux{}, out1{}, out2{}, d1{}, d2{};
        std::array<std::uint32_t, 64> key{};
        for (auto& v : flux) v = pick(rng, 0, 2) == 0 ? 0 : pick(rng, -600'000, 600'000);
        for (auto& v : key) v = static_cast<std::uint32_t>(rng());
        const auto phase = static_cast<std::uint32_t>(rng());
        const auto incoming = pick(rng, -200, 200);
        require(fast.transfers(flux.data(), key.data(), phase, 12, incoming, out1.data(), d1.data(), columns) ==
                    plain.transfers(flux.data(), key.data(), phase, 12, incoming, out2.data(), d2.data(), columns) && out1 == out2 && d1 == d2,
                "transfers disagrees");

        const auto held = fast.contents(cells.data(), 3), same = plain.contents(cells.data(), 3);
        require(held.water == same.water && held.empty == same.empty, "contents disagrees");
        std::array<std::uint16_t, 64> bodies{};
        for (auto& body : bodies) body = pick(rng, 0, 1) != 0 ? 0U : static_cast<std::uint16_t>(rng());
        require(fast.covered(bodies.data()) == plain.covered(bodies.data()), "covered disagrees");
    }
    std::printf("kernels: 40000 random rows agree\n");
}

struct Case { WorldConfig config; int width = 0, height = 0, bodies = 0; bool regions = false; };

Case make_case(Rng& rng) {
    Case c;
    auto& cfg = c.config;
    const auto side = pick(rng, 0, 9);
    cfg.chunk_size = side < 2 ? 64 : side == 2 ? 256 : 128;
    c.width = cfg.chunk_size * pick(rng, 2, side == 2 ? 2 : 4);
    c.height = cfg.chunk_size * pick(rng, 2, side == 2 ? 2 : 5);
    cfg.worker_threads = static_cast<std::uint32_t>(pick(rng, 1, 3));
    cfg.parallel_job_threshold = 2;
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 1; request[22] = 0;
    cfg.liquid_solver_policy = *LiquidSolverPolicy::decode(std::span<const std::int32_t>(request)).policy;
    auto& wave = cfg.wave_flow;
    wave.enabled = true;
    const auto law = pick(rng, 0, 9);
    wave.substeps = static_cast<std::uint8_t>(pick(rng, 1, 3));
    if (law != 0) { // around the shipped gameplay law
        wave.gain = pick(rng, 8, 128); wave.deep_gain = pick(rng, 0, 2) == 0 ? 0 : pick(rng, 8, 128); wave.floor_gain = pick(rng, 0, 1) * 1024;
        wave.flux_smoothing = pick(rng, 0, 4) * 16; wave.coast = pick(rng, 0, 256); wave.empty_pour_shift = pick(rng, 1, 3);
        wave.damp_shift = pick(rng, 5, 16); wave.calm_damp_shift = pick(rng, 2, 8); wave.calm = pick(rng, 0, 1024); wave.stick = pick(rng, 0, 1024);
        wave.active_rows = pick(rng, 0, 2) == 0 ? pick(rng, 1, 32) : 32; wave.stiffness = pick(rng, 32, 512);
        wave.level_shift = pick(rng, 1, 4); wave.rest_head = pick(rng, 0, 3); wave.sleep_after = pick(rng, 10, 90);
        wave.gain_confined = pick(rng, 2, 16); wave.flow_share_shift = pick(rng, 1, 2); wave.body_push_by_mass = pick(rng, 0, 1);
        wave.spill.enabled = law > 1;
        wave.spill.fall = pick(rng, 1, 8); wave.spill.share_shift = pick(rng, 1, 2); wave.spill.draw = pick(rng, 0, 127);
        wave.spill.deep_draw = pick(rng, 0, 1) * 64; wave.spill.draw_head = pick(rng, 0, 1) * 255; wave.spill.stream = pick(rng, 0, 255);
        if (law < 7) {
            wave.spill.sheet_rate = pick(rng, 0, 1) * 64; wave.spill.coyote_ticks = pick(rng, 0, 4); wave.spill.full_face = pick(rng, 0, 1);
            wave.spill.launch_budget = 128;
            cfg.ballistic_water.enabled = wave.spill.enabled;
        } else {
            wave.spill.launch_budget = 0;
            wave.hybrid.enabled = 1;
            wave.hybrid.slot = pick(rng, 0, 1) * 8;
            wave.hybrid.compress_deep = pick(rng, 0, 1) != 0 ? 4 : 65535;
            wave.hybrid.gravity = pick(rng, 1, 16);
        }
    }
    if (pick(rng, 0, 3) == 0 && wave.hybrid.enabled == 0) { // distance detail, at the scale of these small Worlds
        wave.lod = 1;
        wave.lod_near = pick(rng, 0, 120); wave.lod_far = wave.lod_near + pick(rng, 0, 200); wave.lod_band = pick(rng, 0, 64);
        wave.lod_hold = pick(rng, 0, 12); wave.lod_lively = pick(rng, 0, 1) * pick(rng, 1, 2000); wave.lod_far_period = pick(rng, 1, 4);
        wave.lod_crumb = pick(rng, 0, 1) * pick(rng, 1, 64); wave.lod_crumb_limit = pick(rng, 0, 20000);
    }
    if (pick(rng, 0, 3) == 0) { wave.rest_ripple = pick(rng, 1, 400); wave.rest_ripple_ticks = pick(rng, 1, 30); }
    c.bodies = pick(rng, 0, 2) == 0 ? pick(rng, 1, 3) : 0;
    c.regions = pick(rng, 0, 7) == 0;
    return c;
}

struct Rect { int x, y, w, h; Material m; };

std::vector<Rect> make_scene(Rng& rng, const Case& c) {
    std::vector<Rect> scene;
    const auto W = c.width, H = c.height;
    scene.push_back({0, 0, 4, H, Material::Wall});
    scene.push_back({W - 4, 0, 4, H, Material::Wall});
    if (pick(rng, 0, 5) != 0) scene.push_back({0, H - 4, W, 4, Material::Wall});
    const int parts = pick(rng, 4, 26);
    for (int n = 0; n < parts; ++n) {
        const int kind = pick(rng, 0, 9);
        const int x = pick(rng, 4, W - 20), y = pick(rng, 2, H - 10);
        const int w = pick(rng, 1, W - 8 - x + 4), h = pick(rng, 1, H - 6 - y + 2);
        if (kind < 4) scene.push_back({x, y, w, h, Material::Water});
        else if (kind < 7) scene.push_back({x, y, w, pick(rng, 1, 14), Material::Wall});            // floors and lids
        else if (kind < 8) scene.push_back({x, y, pick(rng, 1, 8), h, Material::Wall});              // shafts
        else if (kind < 9) scene.push_back({x, y, pick(rng, 1, 12), pick(rng, 1, 20), Material::Empty}); // necks
        else {
            // Things that fall, float, burn, melt or dissolve beside the Water.
            constexpr Material others[] = {Material::Oil, Material::Sand, Material::Lava, Material::Acid, Material::Steam, Material::Wood, Material::Fire, Material::Oil};
            scene.push_back({x, y, std::min(w, 60), pick(rng, 1, 12), others[static_cast<std::size_t>(pick(rng, 0, 7))]});
        }
    }
    return scene;
}

int worlds_stopped = 0;

void run_seed(std::uint64_t seed, int ticks) {
    Rng rng(seed);
    const auto c = make_case(rng);
    const auto scene = make_scene(rng, c);
    World quick(c.config), full(c.config);
    require(full.set_wave_full_solve(true), "full solve refused");
    const auto both = [&](const auto& act) { act(quick); act(full); };
    const auto settling = pick(rng, 0, 2) == 0 ? static_cast<std::uint32_t>(pick(rng, 1, 40)) : 0U;
    both([&](World& w) {
        for (const auto& r : scene)
            for (int y = r.y; y < r.y + r.h && y < c.height; ++y) for (int x = r.x; x < r.x + r.w && x < c.width; ++x) w.set(x, y, r.m);
        if (c.bodies != 0) w.configure_transient_obstacles({0, 0, c.width, c.height});
        (void)w.set_wave_settling(settling);
    });
    Rng own(seed ^ 0x5bd1e9955bd1e995ULL); // drawn apart, so that older seeds keep their Worlds
    const bool levels = pick(own, 0, 2) == 0;
    if (levels) { // Busy Worlds level Water, and other liquids beside it, inside a chosen region
        const auto readiness = static_cast<std::uint8_t>(pick(own, 1, 32));
        const bool oil = pick(own, 0, 3) == 0, acid = pick(own, 0, 3) == 0;
        both([&](World& w) {
            w.set_simulation_region(RectI64{0, 0, c.width, c.height});
            require(w.set_head_flow(Material::Water, readiness), "head flow refused");
            if (oil) require(w.set_head_flow(Material::Oil, readiness), "head flow refused");
            if (acid) require(w.set_head_flow(Material::Acid, readiness), "head flow refused");
        });
    }
    std::vector<std::array<int, 6>> bodies;
    for (int n = 0; n < c.bodies; ++n)
        bodies.push_back({pick(rng, 4, c.width - 40), pick(rng, 2, c.height - 30), pick(rng, 2, 60), pick(rng, 1, 40), pick(rng, -2, 2), pick(rng, -2, 2)});
    for (int tick = 0; tick < ticks; ++tick) {
        if (pick(rng, 0, 9) == 0) { // an edit: dig, build, pour or overfill
            const int kind = pick(rng, 0, 4), x = pick(rng, 4, c.width - 12), y = pick(rng, 1, c.height - 12);
            const int w = pick(rng, 1, 8), h = pick(rng, 1, 10), mass = pick(rng, 1, 3000);
            both([&](World& world) {
                for (int yy = y; yy < y + h; ++yy) for (int xx = x; xx < x + w; ++xx) {
                    if (kind == 4) { if (world.get(xx, yy) == Material::Water) (void)world.set_cell_state(xx, yy, Material::Water, static_cast<std::uint16_t>(mass), 0); }
                    else world.set(xx, yy, kind == 0 ? Material::Empty : kind == 1 ? Material::Wall : Material::Water);
                }
            });
        }
        if (c.config.wave_flow.lod != 0 && tick % 11 == 0) { // the camera wanders, or jumps
            const RectI64 view{pick(rng, -200, c.width), pick(rng, -200, c.height), 64, 64};
            both([&](World& w) { require(w.set_wave_interests(std::span<const RectI64>(&view, 1)), "interest refused"); });
        }
        if (c.regions && tick % 17 == 5) {
            const RectI64 region{pick(rng, 0, c.width / 2), pick(rng, 0, c.height / 2), pick(rng, 64, c.width), pick(rng, 64, c.height)};
            const bool clear = pick(rng, 0, 2) == 0;
            both([&](World& w) { w.set_simulation_region(clear ? std::nullopt : std::optional<RectI64>(region)); });
        }
        if (c.bodies != 0) {
            for (auto& b : bodies) {
                if (pick(rng, 0, 3) == 0) continue;
                b[0] = std::clamp(b[0] + b[4], 0, c.width - b[2]); b[1] = std::clamp(b[1] + b[5], 0, c.height - b[3]);
                if (pick(rng, 0, 40) == 0) { b[4] = -b[4]; b[5] = -b[5]; }
            }
            const bool gone = pick(rng, 0, 12) == 0;
            both([&](World& w) {
                w.clear_transient_obstacles();
                if (gone) return;
                std::uint16_t id = 1;
                for (const auto& b : bodies) {
                    for (int y = b[1]; y < b[1] + b[3]; ++y) for (int x = b[0]; x < b[0] + b[2]; ++x) (void)w.set_transient_obstacle(x, y, id);
                    ++id;
                }
            });
        }
        // A World may refuse to go on (a mass its carrier cannot hold). Both must, or neither.
        std::string stopped[2];
        int which = 0;
        both([&](World& w) { try { (void)w.tick(); } catch (const std::exception& error) { stopped[which] = error.what(); } ++which; });
        require(stopped[0] == stopped[1], "seed " + std::to_string(seed) + " tick " + std::to_string(tick) + ": one World stopped (" +
                                              stopped[0] + "), the other did not (" + stopped[1] + ")");
        if (!stopped[0].empty()) { ++worlds_stopped; return; }
        bool pushes = true;
        for (std::uint16_t id = 1; id <= c.bodies; ++id)
            pushes = pushes && quick.transient_contact_impulse_x(id) == full.transient_contact_impulse_x(id) &&
                     quick.transient_contact_impulse_y(id) == full.transient_contact_impulse_y(id);
        const auto x1 = quick.wave_flow_diagnostics(), x2 = full.wave_flow_diagnostics();
        const bool counted = quick.head_flow_moves() == full.head_flow_moves() && x1.moved_units == x2.moved_units && x1.spill_units == x2.spill_units && x1.relief_units == x2.relief_units &&
            x1.spill_faces == x2.spill_faces && x1.last_falling_units == x2.last_falling_units && x1.last_falling_cells == x2.last_falling_cells &&
            x1.launched_units == x2.launched_units && x1.launch_deferrals == x2.launch_deferrals;
        if (quick.physical_state_hash() == full.physical_state_hash() && pushes && counted) continue;
        std::string where = !pushes ? "body push" : !counted ? "counters" : "derived state only";
        for (int y = 0; y < c.height; ++y) for (int x = 0; x < c.width; ++x)
            if (quick.get(x, y) != full.get(x, y) || quick.liquid_mass(x, y) != full.liquid_mass(x, y) || quick.wave_flow_flux(x, y) != full.wave_flow_flux(x, y)) {
                where = "first at " + std::to_string(x) + "," + std::to_string(y) + ": mass " + std::to_string(quick.liquid_mass(x, y)) + " / " +
                        std::to_string(full.liquid_mass(x, y)) + " flux " + std::to_string(quick.wave_flow_flux(x, y)) + " / " + std::to_string(full.wave_flow_flux(x, y));
                y = c.height; break;
            }
        throw std::runtime_error("seed " + std::to_string(seed) + " tick " + std::to_string(tick) + " differs from the full solve, " + where +
            " (chunk " + std::to_string(c.config.chunk_size) + ", spill " + std::to_string(c.config.wave_flow.spill.enabled) + ", fall " +
            std::to_string(c.config.wave_flow.spill.fall) + ", hybrid " + std::to_string(c.config.wave_flow.hybrid.enabled) + ", bodies " +
            std::to_string(c.bodies) + ", regions " + std::to_string(c.regions) + ")");
    }
}

} // namespace

int main(int argc, char** argv) {
    long long seeds = 130, first = 1, ticks = 60; // seed 127 once kept a landed cell's speed
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        if (a.rfind("seeds=", 0) == 0) seeds = std::stoll(a.substr(6));
        else if (a.rfind("first=", 0) == 0) first = std::stoll(a.substr(6));
        else if (a.rfind("ticks=", 0) == 0) ticks = std::stoll(a.substr(6));
    }
    int failures = 0;
    try { kernels_agree(); } catch (const std::exception& e) { std::printf("FAIL %s\n", e.what()); ++failures; }
    for (auto seed = first; seed < first + seeds; ++seed) {
        try { run_seed(static_cast<std::uint64_t>(seed), static_cast<int>(ticks)); }
        catch (const std::exception& e) { std::printf("FAIL %s\n", e.what()); if (++failures > 12) break; }
    }
    std::printf("WAVE_ROWS: seeds %lld..%lld of %lld ticks; %d failures; %d stopped alike\n", first, first + seeds - 1, ticks, failures, worlds_stopped);
    return failures == 0 ? 0 : 1;
}
