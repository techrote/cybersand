// WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015): native contract of the opt-in
// hybrid Wave candidate. Exact conservation, worker-count determinism,
// typed refusal, explicit persistence refusal, edits/region pause, and that
// a hybrid-off World keeps the Wave law byte for byte.
#include "cybersand/world.hpp"

#include <cstdint>
#include <cstdio>
#include <functional>
#include <optional>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;

namespace {
int failures = 0, tests = 0;
void check(bool ok, const std::string& what) {
    if (!ok) { ++failures; std::printf("FAIL %s\n", what.c_str()); }
}

WorldConfig config(std::uint32_t workers, bool hybrid, std::int32_t slot = 0) {
    WorldConfig c;
    c.maximum_chunk_count = 128;
    c.active_chunk_capacity = 128;
    c.initial_chunk_reserve = 64;
    c.worker_threads = workers;
    c.parallel_job_threshold = 2;
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 1;
    request[22] = 0;
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    if (!decoded.accepted()) throw std::runtime_error("policy refused");
    c.liquid_solver_policy = *decoded.policy;
    auto& w = c.wave_flow;
    w.enabled = true; w.substeps = 2; w.deep_gain = 32; w.floor_gain = 1024; w.flux_smoothing = 64;
    w.coast = 32; w.damp_shift = 16; w.calm_damp_shift = 8; w.calm = 128; w.stick = 128; w.sleep_after = 90;
    w.spill.enabled = true; w.spill.draw = 127; w.spill.deep_draw = 64; w.spill.launch_budget = 0;
    w.hybrid.enabled = hybrid ? 1 : 0;
    w.hybrid.slot = slot;
    return c;
}

void rect(World& w, int x, int y, int width, int height, Material m) {
    for (int yy = y; yy < y + height; ++yy) for (int xx = x; xx < x + width; ++xx) w.set(xx, yy, m);
}

// Reservoir on a ledge that spans chunk seams, released over a drop, with a
// floor drain and a submerged channel: brink, curtain, drain and pressure paths.
void build(World& w) {
    rect(w, 0, 0, 4, 300, Material::Wall);
    rect(w, 296, 0, 4, 300, Material::Wall);
    rect(w, 0, 292, 300, 8, Material::Wall);
    rect(w, 0, 140, 150, 4, Material::Wall);
    rect(w, 4, 80, 146, 60, Material::Water);
    rect(w, 200, 200, 4, 92, Material::Wall);
    rect(w, 204, 240, 92, 52, Material::Water);
}

std::uint64_t total(const World& w) {
    const auto l = w.quantity_ledger();
    return l.water_visible + l.water_overfill + l.water_ballistic;
}

struct Run { std::vector<std::uint64_t> hashes; std::uint64_t quantity = 0; };

Run run(std::uint32_t workers, bool hybrid, int ticks, const std::function<void(World&, int)>& edit = {},
        std::int32_t slot = 0) {
    World w(config(workers, hybrid, slot));
    build(w);
    Run r;
    for (int t = 0; t < ticks; ++t) {
        if (edit) edit(w, t);
        // Owner edits may legitimately add or erase Water; each tick must conserve.
        const auto start = total(w);
        (void)w.tick();
        if (t % 20 == 19) r.hashes.push_back(w.state_hash() ^ (w.physical_state_hash() * 31U));
        check(total(w) == start, "quantity conserved at tick " + std::to_string(t) + (hybrid ? " (hybrid)" : ""));
        if (total(w) != start) break;
    }
    r.quantity = total(w);
    return r;
}

void test(const char* name, const std::function<void()>& body) {
    ++tests;
    const auto before = failures;
    try { body(); } catch (const std::exception& e) { check(false, std::string(name) + ": threw " + e.what()); }
    std::printf("%s %s\n", failures == before ? "PASS" : "FAIL", name);
}
} // namespace

int main() {
    test("hybrid conserves and is identical for 1, 2, 4 and 6 workers", [] {
        const auto one = run(1, true, 240);
        for (const std::uint32_t workers : {2U, 4U, 6U}) {
            const auto other = run(workers, true, 240);
            check(other.hashes == one.hashes, "hybrid trace differs with " + std::to_string(workers) + " workers");
        }
    });
    test("hybrid changes the law and hybrid-off keeps it", [] {
        const auto on = run(4, true, 120), off = run(4, false, 120);
        check(on.hashes != off.hashes, "hybrid had no effect");
        // Default-constructed hybrid block is off: the config compares equal to
        // a World that never mentions it, so every earlier hash path is unchanged.
        auto plain = config(1, false);
        WaveHybridConfig zero{};
        check(plain.wave_flow.hybrid == zero && zero.enabled == 0, "hybrid default is not off");
    });
    test("hybrid survives edits and a paused region", [] {
        const auto edits = [](World& w, int t) {
            if (t == 30) rect(w, 150, 120, 2, 20, Material::Wall);   // block the brink
            if (t == 60) rect(w, 150, 120, 2, 20, Material::Empty);  // reopen it
            if (t == 90) rect(w, 60, 60, 10, 10, Material::Water);   // paint into the air
            if (t == 100) w.set_simulation_region(RectI64{0, 0, 128, 300});
            if (t == 140) w.set_simulation_region(std::nullopt);
        };
        const auto a = run(1, true, 200, edits), b = run(6, true, 200, edits);
        check(a.hashes == b.hashes, "edited hybrid trace differs between 1 and 6 workers");
    });
    test("hybrid refuses invalid tuning and reports no continuation", [] {
        const auto refuses = [](const std::function<void(WorldConfig&)>& change) {
            auto c = config(1, true);
            change(c);
            try { World w(c); } catch (const std::invalid_argument&) { return true; }
            return false;
        };
        check(refuses([](WorldConfig& c) { c.wave_flow.spill.enabled = false; }), "hybrid without spill admitted");
        check(refuses([](WorldConfig& c) { c.wave_flow.hybrid.enabled = 2; }), "hybrid enabled=2 admitted");
        check(refuses([](WorldConfig& c) { c.wave_flow.hybrid.gravity = 0; }), "zero gravity admitted");
        check(refuses([](WorldConfig& c) { c.wave_flow.hybrid.vmax = 300; }), "vmax above 255 admitted");
        check(refuses([](WorldConfig& c) { c.wave_flow.hybrid.share_shift = 3; }), "share shift 3 admitted");
        check(refuses([](WorldConfig& c) { c.wave_flow.hybrid.compress = 0; }), "zero compress admitted");
        World hybrid(config(1, true)), plain(config(1, false));
        check(hybrid.physical_state_format_version() == 0U, "hybrid World claims exact persistence");
        bool refused = false;
        try { (void)hybrid.save_physical_state(); } catch (const std::logic_error&) { refused = true; }
        check(refused, "Hybrid transport wrote an unrestorable format-zero checkpoint");
        check(plain.physical_state_format_version() == 6U, "plain Wave World lost its continuation format");
    });
    test("hybrid drains a ledge faster than the matched spill law", [] {
        const auto upstream = [](bool hybrid) {
            World w(config(4, hybrid));
            build(w);
            for (int t = 0; t < 300; ++t) (void)w.tick();
            return w.water_quantity({0, 0, 150, 140});
        };
        const auto with = upstream(true), without = upstream(false);
        std::printf("  ledge Water after 300 ticks: hybrid %llu, spill %llu units\n",
                    static_cast<unsigned long long>(with), static_cast<unsigned long long>(without));
        check(with < without, "hybrid did not drain the ledge faster");
    });
    test("congested opposing reservoirs conserve across long chunk chains", [] {
        const auto trace = [](std::uint32_t workers) {
            World w(config(workers, true));
            rect(w, 0, 0, 4, 196, Material::Wall);
            rect(w, 636, 0, 4, 196, Material::Wall);
            rect(w, 0, 188, 640, 8, Material::Wall);
            rect(w, 124, 0, 4, 180, Material::Wall);
            rect(w, 512, 0, 4, 180, Material::Wall);
            rect(w, 128, 176, 188, 4, Material::Wall);
            rect(w, 324, 176, 188, 4, Material::Wall);
            rect(w, 4, 35, 120, 153, Material::Water);
            rect(w, 516, 55, 120, 133, Material::Water);
            rect(w, 124, 180, 392, 8, Material::Water);
            std::vector<std::uint64_t> hashes;
            for (int t = 0; t < 260; ++t) {
                if (t == 60) rect(w, 316, 176, 8, 4, Material::Wall);
                if (t == 120) rect(w, 316, 176, 8, 4, Material::Empty);
                if (t == 160) w.set_simulation_region(RectI64{0, 0, 320, 196});
                if (t == 200) w.set_simulation_region(std::nullopt);
                const auto before = total(w);
                (void)w.tick();
                check(total(w) == before, "congested throughflow quantity at tick " + std::to_string(t));
                if (t % 20 == 19) hashes.push_back(w.state_hash() ^ (w.physical_state_hash() * 31U));
            }
            return hashes;
        };
        const auto one = trace(1), six = trace(6);
        check(one == six, "congested chain worker parity");
    });
    test("hybrid with generic Ballistic Water conserves and is deterministic", [] {
        const auto trace = [](std::uint32_t workers) {
            auto cfg = config(workers, true);
            cfg.ballistic_water.enabled = true;
            World w(cfg);
            build(w);
            const auto before = total(w);
            const auto launched = w.launch_ballistic_water(20, 80, 20 * 256 + 128, 78 * 256 + 128, 128, -128, 0, 64);
            check(launched.outcome == BallisticLaunchOutcome::Launched && launched.quantity == 64U, "supplementary parcel launch");
            check(total(w) == before, "parcel handoff quantity");
            std::vector<std::uint64_t> hashes;
            for (int t = 0; t < 120; ++t) {
                (void)w.tick();
                check(total(w) == before, "hybrid plus parcel quantity at tick " + std::to_string(t));
                if (t % 20 == 19) hashes.push_back(w.state_hash() ^ (w.physical_state_hash() * 31U));
            }
            return hashes;
        };
        const auto one = trace(1), six = trace(6);
        check(one == six, "hybrid plus parcel worker parity");
    });
    // DISCHARGE-005 drain slot.
    test("drain slot 0 is the #1015 identity and slot 8 is a new one", [] {
        World plain(config(1, true)), zero(config(1, true, 0)), eight(config(1, true, 8));
        build(plain); build(zero); build(eight);
        check(plain.state_hash() == zero.state_hash() && plain.physical_state_hash() == zero.physical_state_hash(),
              "slot 0 changed the hybrid identity");
        check(eight.state_hash() != plain.state_hash(), "slot 8 shares the slot-0 identity");
        World nine(config(1, true, 9));
        check(eight.physical_state_hash() != plain.physical_state_hash() &&
              eight.physical_state_hash() != nine.physical_state_hash(), "physical hash omits drain slot");
        const auto refuses = [](std::int32_t slot) {
            try { World w(config(1, true, slot)); } catch (const std::invalid_argument&) { return true; }
            return false;
        };
        check(refuses(-1) && refuses(33) && !refuses(32), "slot bounds 0..32");
    });
    test("drain slot conserves and is identical for 1, 2, 4 and 6 workers, with edits", [] {
        const auto edits = [](World& w, int t) {
            if (t == 30) rect(w, 150, 120, 2, 20, Material::Wall);
            if (t == 60) rect(w, 150, 120, 2, 20, Material::Empty);
            if (t == 90) rect(w, 60, 60, 10, 10, Material::Water);
            if (t == 100) w.set_simulation_region(RectI64{0, 0, 128, 300});
            if (t == 140) w.set_simulation_region(std::nullopt);
        };
        const auto one = run(1, true, 240, edits, 8);
        for (const std::uint32_t workers : {2U, 4U, 6U})
            check(run(workers, true, 240, edits, 8).hashes == one.hashes,
                  "slot trace differs with " + std::to_string(workers) + " workers");
        check(run(4, true, 240, edits, 8).hashes != run(4, true, 240, edits, 0).hashes, "slot 8 had no effect");
    });
    test("drain slot keeps a plughole stream narrow and the ledge pour unchanged", [] {
        // A deep tank with a 4-cell floor drain over a shelf, beside a reservoir
        // ledge over a drop. Measured in both orientations (mirror is x -> 383 - x).
        struct Result { int spread = 0; int jet = 0; std::uint64_t ledge = 0; };
        const auto trial = [](std::int32_t slot, bool mirror) {
            World w(config(4, true, slot));
            const auto r = [&](int x, int y, int width, int height, Material m) {
                rect(w, mirror ? 384 - x - width : x, y, width, height, m);
            };
            r(0, 0, 4, 400, Material::Wall); r(380, 0, 4, 400, Material::Wall); r(0, 392, 384, 8, Material::Wall);
            r(0, 120, 120, 4, Material::Wall); r(4, 40, 116, 80, Material::Water);           // ledge, brink at x 120
            r(180, 60, 4, 124, Material::Wall); r(376, 60, 4, 124, Material::Wall);          // tank walls
            r(180, 180, 96, 4, Material::Wall); r(280, 180, 100, 4, Material::Wall);         // floor, drain x 276..279
            r(184, 100, 192, 80, Material::Water);
            const auto mx = [&](int x) { return mirror ? 383 - x : x; };
            Result best;
            for (int t = 0; t < 240; ++t) {
                (void)w.tick();
                if (t < 120) continue;
                int spread = 0;   // columns holding Water in mid-air below the drain (the pool stays below row 300)
                for (int x = 240; x < 316; ++x) {
                    bool any = false;
                    for (int y = 190; y < 290 && !any; ++y) any = w.get(mx(x), y) == Material::Water;
                    spread += any ? 1 : 0;
                }
                // Water standing above the tank's surface right over the drain.
                int surface = 180, over = 180;
                for (int y = 60; y < 180; ++y) if (w.get(mx(230), y) == Material::Water) { surface = y; break; }
                for (int x = 270; x < 286; ++x)
                    for (int y = 60; y < 180; ++y) if (w.get(mx(x), y) == Material::Water) { over = std::min(over, y); break; }
                best.spread = std::max(best.spread, spread);
                best.jet = std::max(best.jet, surface - over);
            }
            best.ledge = w.water_quantity({mirror ? 264 : 0, 0, 120, 120});
            return best;
        };
        for (const bool mirror : {false, true}) {
            const auto a = trial(0, mirror), b = trial(8, mirror);
            std::printf("  %s: spread %d -> %d columns, jet %d -> %d cells, ledge %llu -> %llu units\n",
                        mirror ? "mirrored" : "upright", a.spread, b.spread, a.jet, b.jet,
                        static_cast<unsigned long long>(a.ledge), static_cast<unsigned long long>(b.ledge));
            check(b.spread * 2 <= a.spread, "slot did not narrow the drain stream");
            check(b.jet * 4 <= a.jet && b.jet <= 12, "slot left a jet above the drain");
            check(b.ledge <= a.ledge + a.ledge / 10 && a.ledge <= b.ledge + b.ledge / 10, "slot changed the open ledge pour");
        }
    });
    std::printf("WAVE_HYBRID: %d tests; %d failures\n", tests, failures);
    return failures == 0 ? 0 : 1;
}
