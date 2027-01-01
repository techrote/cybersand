// WAVEFLOW RENAISSANCE II: what a World may be asked while it runs. Live changes of the
// Wave law, quiet rest, distance detail, and saving in the middle of all of it.
#include "cybersand/wave_character.hpp"
#include "cybersand/world.hpp"

#include <cstdio>
#include <functional>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;

namespace {

void require(bool ok, const std::string& what) { if (!ok) throw std::runtime_error(what); }

void gameplay(WaveFlowConfig& wave) { // the shipped default
    wave.enabled = true; wave.substeps = 2; wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
    wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2; wave.damp_shift = 16;
    wave.calm_damp_shift = 8; wave.calm = 128; wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
    wave.spill.enabled = true; wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4; wave.spill.full_face = 1;
    wave.spill.fall = 3; wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
    wave.spill.launch_budget = 128;
}
WorldConfig config(int workers, const std::function<void(WaveFlowConfig&)>& change = {}) {
    WorldConfig cfg;
    cfg.maximum_chunk_count = 1024; cfg.active_chunk_capacity = 1024; cfg.active_core_capacity = 4096; cfg.initial_chunk_reserve = 256;
    cfg.worker_threads = static_cast<std::uint32_t>(workers);
    cfg.parallel_job_threshold = 2;
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 1; request[22] = 0;
    cfg.liquid_solver_policy = *LiquidSolverPolicy::decode(std::span<const std::int32_t>(request)).policy;
    gameplay(cfg.wave_flow);
    cfg.ballistic_water.enabled = true;
    if (change) change(cfg.wave_flow);
    return cfg;
}
void fill(World& w, int x0, int y0, int width, int height, Material m) {
    for (int y = y0; y < y0 + height; ++y) for (int x = x0; x < x0 + width; ++x) w.set(x, y, m);
}
// Three basins in a row, 1,024 cells apart; each holds a pool with a raised block and a
// hole in its floor over a lower pool.
constexpr int kWidth = 3072, kHeight = 384;
void basins(World& w) {
    fill(w, 0, kHeight - 8, kWidth, 8, Material::Wall);
    for (int n = 0; n < 3; ++n) {
        const int x = n * 1024;
        fill(w, x, 40, 8, kHeight - 40, Material::Wall); fill(w, x + 1016, 40, 8, kHeight - 40, Material::Wall);
        fill(w, x + 8, 200, 500, 8, Material::Wall); fill(w, x + 200, 200, 5, 8, Material::Empty);
        fill(w, x + 8, 120, 480, 80, Material::Water); fill(w, x + 8, 90, 120, 30, Material::Water);
        fill(w, x + 8, 340, 1008, 36, Material::Water);
    }
}
std::uint64_t total(const World& w) {
    const auto l = w.quantity_ledger();
    return l.water_visible + l.water_overfill + l.water_ballistic;
}
void run(World& w, int ticks) { for (int n = 0; n < ticks; ++n) (void)w.tick(); }
bool same_water(const World& a, const World& b) {
    for (int y = 0; y < kHeight; ++y) for (int x = 0; x < kWidth; ++x)
        if (a.get(x, y) != b.get(x, y) || a.liquid_mass(x, y) != b.liquid_mass(x, y) || a.wave_flow_flux(x, y) != b.wave_flow_flux(x, y)) return false;
    return true;
}
void view(World& w, int x) {
    const RectI64 rect{x, 0, 256, 256};
    require(w.set_wave_interests(std::span<const RectI64>(&rect, 1)), "interest refused");
}

void retuning_keeps_water_and_motion() {
    World w(config(3));
    basins(w);
    run(w, 40);
    const auto water = total(w);
    std::vector<std::int32_t> flux;
    for (int y = 90; y < 200; ++y) for (int x = 8; x < 480; ++x) flux.push_back(w.wave_flow_flux(x, y));
    auto next = w.config().wave_flow;
    next.coast = 96; next.spill.launch_speed = 400; next.substeps = 3; next.flux_smoothing = 0;
    std::string why;
    require(w.retune_wave(next, &why), "a valid law was refused: " + why);
    require(w.config().wave_flow == next, "the applied law is not the one asked for");
    std::size_t n = 0;
    bool moving = false;
    for (int y = 90; y < 200; ++y) for (int x = 8; x < 480; ++x) { moving = moving || flux[n] != 0; require(w.wave_flow_flux(x, y) == flux[n++], "retuning touched the motion"); }
    require(moving, "the case holds no motion");
    require(total(w) == water, "retuning changed the Water");
    run(w, 60);
    require(total(w) == water, "Water drifted after retuning");
    // Smoothing needs storage this World dropped nothing of; on again must work too.
    next.flux_smoothing = 32;
    require(w.retune_wave(next, &why), why);
    run(w, 30);
    require(total(w) == water, "Water drifted after smoothing came back");
}
void retuning_is_deterministic() {
    std::uint64_t first = 0;
    for (const int workers : {1, 2, 5}) {
        World w(config(workers));
        basins(w);
        for (int n = 0; n < 120; ++n) { // a ramp: the law moves a little before every tick
            auto next = w.config().wave_flow;
            next.coast = 32 + n; next.spill.launch_budget = 128 - n / 2; next.damp_shift = n < 60 ? 16 : 9;
            require(w.retune_wave(next), "ramp step refused");
            (void)w.tick();
        }
        const auto hash = w.physical_state_hash();
        if (first == 0) first = hash;
        require(hash == first, "a ramp gives another World with " + std::to_string(workers) + " workers");
    }
}
void retuning_refuses_cleanly() {
    World w(config(2));
    basins(w);
    run(w, 10);
    const auto before = w.physical_state_hash();
    const auto law = w.config().wave_flow;
    const auto refused = [&](const std::function<void(WaveFlowConfig&)>& change, const std::string& part) {
        auto next = law;
        change(next);
        std::string why;
        require(!w.retune_wave(next, &why), "accepted: " + part);
        require(why.find(part) != std::string::npos, "the reason does not say '" + part + "': " + why);
        require(w.physical_state_hash() == before && w.config().wave_flow == law, "a refusal changed the World: " + part);
    };
    refused([](auto& l) { l.enabled = false; }, "rebuilt World");
    refused([](auto& l) { l.hybrid.enabled = 1; }, "Hybrid");
    refused([](auto& l) { l.gain = 9999; }, "gain");
    refused([](auto& l) { l.rest_ripple = -1; }, "rest_ripple");
    refused([](auto& l) { l.lod = 1; l.lod_far = l.lod_near - 1; }, "distance detail");
    require(w.retune_wave(law) && w.physical_state_hash() == before, "asking for the present law changed the World");
    World plain{WorldConfig{}};
    std::string why;
    require(!plain.retune_wave(law, &why) && !why.empty(), "a World without Wave accepted a Wave law");
}
void quiet_rest_ends_small_waves_only() {
    const auto pool = [](int ripple, int bump) {
        auto w = std::make_unique<World>(config(2, [&](auto& l) { l.rest_ripple = ripple; l.rest_ripple_ticks = 60; }));
        fill(*w, 0, 200, 392, 8, Material::Wall); fill(*w, 0, 100, 4, 100, Material::Wall); fill(*w, 388, 100, 4, 100, Material::Wall);
        fill(*w, 4, 152, 384, 48, Material::Water); fill(*w, 4, 152 - bump, 32, bump, Material::Water);
        return w;
    };
    auto quiet = pool(160, 2), lively = pool(0, 2);
    run(*quiet, 6000); run(*lively, 6000);
    require(quiet->wave_flow_diagnostics().last_solved_chunks == 0, "a small ripple is still solved after 6,000 ticks");
    require(lively->wave_flow_diagnostics().last_solved_chunks != 0, "the shipped law came to rest; the option would be pointless");
    require(total(*quiet) == total(*lively), "quiet rest changed the Water");
    // A wave above the limit has to arrive untouched.
    auto a = pool(32, 16), b = pool(0, 16);
    run(*a, 300); run(*b, 300);
    for (int y = 100; y < 200; ++y) for (int x = 0; x < 392; ++x) require(a->liquid_mass(x, y) == b->liquid_mass(x, y), "quiet rest met a visible wave");
}
void all_near_is_the_exact_law() {
    World off(config(3)), near(config(4, [](auto& l) { l.lod = 1; l.lod_near = 65536; l.lod_far = 65536; }));
    basins(off); basins(near);
    view(near, 0);
    for (int n = 0; n < 30; ++n) {
        run(off, 4); run(near, 4);
        require(same_water(off, near), "distance detail changed Water that is near, tick " + std::to_string(off.tick_index()));
    }
}
void tiers_follow_distance_and_reason() {
    World w(config(3, [](auto& l) { l.lod = 1; l.lod_near = 300; l.lod_far = 1100; l.lod_band = 128; l.lod_hold = 20; l.lod_lively = 0; }));
    basins(w);
    view(w, 100);
    const auto water = total(w);
    run(w, 10);
    require(w.wave_tier(2200, 360) == 0, "freshly written Water has to be near at first");
    run(w, 60);
    require(w.wave_tier(200, 150) == 0 && w.wave_tier(1200, 150) == 1 && w.wave_tier(2500, 360) == 2,
            "tiers by distance are " + std::to_string(w.wave_tier(200, 150)) + " " + std::to_string(w.wave_tier(1200, 150)) + " " + std::to_string(w.wave_tier(2500, 360)));
    const auto counts = w.wave_flow_diagnostics();
    require(counts.last_tier_chunks[0] != 0 && counts.last_tier_chunks[1] != 0 && counts.last_tier_chunks[2] != 0, "a tier is missing from the counts");
    fill(w, 2300, 200, 6, 8, Material::Empty); // a breach far away
    (void)w.tick();
    require(w.wave_tier(2300, 150) == 0, "a breach far away is not near");
    run(w, 60);
    require(w.wave_tier(2300, 150) == 2, "the breach is near for ever");
    w.configure_transient_obstacles({0, 0, kWidth, kHeight});
    for (int n = 0; n < 40; ++n) {
        w.clear_transient_obstacles();
        for (int y = 330; y < 350; ++y) for (int x = 2500 + n; x < 2530 + n; ++x) (void)w.set_transient_obstacle(x, y, 1);
        (void)w.tick();
    }
    require(w.wave_tier(2540, 360) == 0, "Water around a moving body is not near");
    w.clear_transient_obstacles();
    view(w, 2400); // the camera jumps
    (void)w.tick();
    require(w.wave_tier(2200, 150) == 0, "Water in view is not near");
    run(w, 200);
    require(w.wave_tier(200, 150) != 0, "Water left behind is still near");
    require(total(w) == water, "a tier lost or made Water");
    view(w, 0); // three corners of the World, more than once
    for (const int x : {2800, 0, 1400, 2800, 100}) { view(w, x); run(w, 25); }
    require(total(w) == water, "changing tiers lost or made Water");
}
void strong_flow_stays_coarse() {
    World w(config(2, [](auto& l) { l.lod = 1; l.lod_near = 100; l.lod_far = 200; l.lod_hold = 5; l.lod_lively = 300; }));
    fill(w, 0, 300, 2048, 8, Material::Wall); fill(w, 1000, 60, 8, 240, Material::Wall); fill(w, 2040, 60, 8, 240, Material::Wall);
    fill(w, 1008, 60, 500, 240, Material::Water); fill(w, 1508, 60, 8, 240, Material::Wall);
    const RectI64 overflowing{INT64_MAX, 0, 1, 1};
    require(!w.set_wave_interests({&overflowing, 1}), "overflowing interest accepted");
    const RectI64 remote{INT64_MIN, 0, 1, 1};
    require(w.set_wave_interests({&remote, 1}), "remote interest refused");
    (void)w.tick();
    view(w, -4000);
    run(w, 20);
    fill(w, 1508, 60, 8, 240, Material::Empty); // the dam goes, far from everything
    run(w, 40);
    require(w.wave_tier(1480, 280) == 1, "a dam breach far away is under law " + std::to_string(w.wave_tier(1480, 280)));
    const auto water = total(w);
    // With every stretch far, a tick with no due tasks must still
    // advance the phase. Otherwise this active pool freezes forever.
    run(w, 9000);
    const auto mid = w.wave_flow_diagnostics();
    run(w, 4);
    require(mid.last_solved_chunks == 0 || w.wave_flow_diagnostics().rounds > mid.rounds,
            "far-only cadence stopped advancing");
    run(w, 24000 - 9004); // lead's full window at half speed or less
    require(total(w) == water, "distant breach changed Water quantity");
    require(w.wave_flow_diagnostics().last_solved_chunks == 0, "far Water is still solved long after the breach");
}
void crumbs_are_booked_and_bounded() {
    const auto make = [](int workers, int limit) {
        auto w = std::make_unique<World>(config(workers, [&](auto& l) { l.lod = 1; l.lod_near = 0; l.lod_far = 0; l.lod_band = 0; l.lod_hold = 0; l.lod_lively = 0; l.lod_crumb = 32; l.lod_crumb_limit = limit; }));
        basins(*w);
        view(*w, -6000);
        return w;
    };
    auto w = make(3, 1000);
    const auto water = total(*w);
    run(*w, 600);
    const auto d = w->wave_flow_diagnostics();
    require(d.crumb_units != 0, "nothing was given up, so the case proves nothing");
    require(total(*w) + d.crumb_units == water, "the loss is not the one that was reported");
    require(d.crumb_units <= water / 1000, "more was given up than the limit allows");
    auto other = make(1, 1000);
    run(*other, 600);
    require(other->physical_state_hash() == w->physical_state_hash(), "what is given up depends on the workers");
    require(d.crumb_limit == water / 1000, "displayed allowance differs from the enforced budget");
    const auto law = w->config().wave_flow;
    require(w->retune_wave(config(3).wave_flow), "could not disable detail after loss");
    auto back = World::restore_physical_state(config(2), w->save_physical_state());
    require(back->physical_state_hash() == w->physical_state_hash() && back->wave_flow_diagnostics().crumb_units == d.crumb_units,
            "turning detail off and saving erased loss");
    for (auto* world : {w.get(), back.get()}) {
        require(world->retune_wave(law), "could not resume detail");
        view(*world, -6000);
        run(*world, 120);
        require(total(*world) + world->wave_flow_diagnostics().crumb_units == water && water - total(*world) <= water / 1000,
                "resuming detail reopened the budget");
    }
    require(back->physical_state_hash() == w->physical_state_hash(), "lossy continuation diverged");
    auto none = make(3, 0);
    run(*none, 300);
    require(total(*none) == water, "a limit of zero lost Water");
}
void saves_carry_the_options() {
    const std::vector<std::pair<std::string, std::function<void(WaveFlowConfig&)>>> laws{
        {"quiet rest", [](auto& l) { l.rest_ripple = 64; l.rest_ripple_ticks = 30; }},
        {"distance detail", [](auto& l) { l.lod = 1; l.lod_near = 300; l.lod_far = 1100; l.lod_hold = 15; l.lod_far_period = 3; }},
        {"both, with a loss", [](auto& l) { l.rest_ripple = 200; l.lod = 1; l.lod_near = 300; l.lod_far = 1100; l.lod_hold = 15; l.lod_crumb = 24; }},
        {"neither", [](auto&) {}}};
    for (const auto& [name, law] : laws) {
        World w(config(3, law));
        basins(w);
        view(w, 100);
        run(w, 95); // an odd tick, so that a coarse round is pending
        const auto bytes = w.save_physical_state();
        auto back = World::restore_physical_state(config(2), bytes);
        require(back->config().wave_flow == w.config().wave_flow, name + ": the law did not come back");
        require(back->physical_state_hash() == w.physical_state_hash(), name + ": the restored World differs");
        for (int n = 0; n < 40; ++n) {
            (void)w.tick(); (void)back->tick();
            require(back->physical_state_hash() == w.physical_state_hash(), name + ": the restored World parted after " + std::to_string(n + 1) + " ticks");
        }
        auto broken = bytes;
        broken[broken.size() / 2] ^= 1U;
        bool refused = false;
        try { (void)World::restore_physical_state(config(2), broken); } catch (const std::invalid_argument&) { refused = true; }
        require(refused, name + ": a damaged save was accepted");
    }
}
void unsupported_pairs_are_refused() {
    bool refused = false;
    try { World w(config(1, [](auto& l) { l.lod = 1; l.hybrid.enabled = 1; l.spill.launch_budget = 0; })); }
    catch (const std::invalid_argument&) { refused = true; }
    require(refused, "distance detail with Hybrid was accepted");
}

void character_directions_are_valid_laws() {
    WaveFlowConfig base;
    gameplay(base);
    require(shape_wave(base, {}) == base, "no direction is not the base law");
    World w(config(1));
    fill(w, 0, 100, 200, 8, Material::Wall); fill(w, 40, 60, 60, 40, Material::Water);
    std::vector<WaveFlowConfig> laws{base};
    for (const auto field : {&WaveCharacter::life, &WaveCharacter::flow, &WaveCharacter::spray, &WaveCharacter::glug, &WaveCharacter::rest})
        for (const int value : {-100, -40, -1, 1, 40, 100}) {
            WaveCharacter character;
            character.*field = value;
            const auto law = shape_wave(base, character);
            std::string why;
            require(w.retune_wave(law, &why), "a direction gives an invalid law: " + why);
            (void)w.tick();
            if (std::abs(value) == 100 && !(field == &WaveCharacter::rest && value < 0)) require(!(law == base), "a direction at its end changes nothing");
            if (std::abs(value) == 100) laws.push_back(law);
        }
    WaveFlowConfig fast = base; // the Fast Lip reference
    fast.coast = 256; fast.substeps = 3; fast.spill.launch_speed = 512; fast.spill.launch_budget = 1024;
    WaveFlowConfig plain; // the qualified law without spill
    plain.enabled = true;
    laws.push_back(fast); laws.push_back(plain);
    for (const auto& a : laws) for (const auto& b : laws) {
        require(blend_waves(a, b, 0) == a && blend_waves(a, b, 1000) == b, "a blend does not end at its ends");
        for (int n = 100; n < 1000; n += 200) {
            std::string why;
            require(w.retune_wave(blend_waves(a, b, n), &why), "a blend gives an invalid law: " + why);
        }
    }
    const auto half = blend_waves(base, fast, 500);
    require(half.coast > 80 && half.coast < 100 && half.spill.launch_speed == 384, "a half blend is not half way");
    run(w, 30);
}

} // namespace

int main(int argc, char** argv) {
    const std::vector<std::pair<const char*, void (*)()>> tests{
        {"retuning keeps Water and motion", retuning_keeps_water_and_motion},
        {"a ramp is the same for any worker count", retuning_is_deterministic},
        {"retuning refuses cleanly", retuning_refuses_cleanly},
        {"quiet rest ends small waves only", quiet_rest_ends_small_waves_only},
        {"all near is the exact law", all_near_is_the_exact_law},
        {"tiers follow distance and reason", tiers_follow_distance_and_reason},
        {"strong flow stays coarse", strong_flow_stays_coarse},
        {"crumbs are booked and bounded", crumbs_are_booked_and_bounded},
        {"saves carry the options", saves_carry_the_options},
        {"unsupported pairs are refused", unsupported_pairs_are_refused},
        {"character directions are valid laws", character_directions_are_valid_laws},
    };
    int failures = 0, ran = 0;
    for (std::size_t n = 0; n < tests.size(); ++n) {
        if (argc > 1 && std::stoul(argv[1]) != n) continue;
        ++ran;
        try { tests[n].second(); std::printf("ok   %s\n", tests[n].first); }
        catch (const std::exception& error) { std::printf("FAIL %s: %s\n", tests[n].first, error.what()); ++failures; }
        std::fflush(stdout);
    }
    std::printf("WAVE_OPTIONS: %d tests; %d failures\n", ran, failures);
    return failures == 0 ? 0 : 1;
}
