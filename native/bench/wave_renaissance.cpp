// WAVEFLOW RENAISSANCE II: uncapped native cost and exact identity of Wave Water.
//
// One process measures one scene under one profile for several worker counts,
// interleaved so that slow drift of the machine reaches every count equally.
// Every run of an exact mode must end in the same physical state hash; a
// mismatch is reported and fails the process. Not part of engine builds.
//
// usage: wave_renaissance SCENE [key=value ...]
//   SCENE    flood | slosh | deep | rooms | glug | curtain | light | settled |
//            bodies | mixed | canvas (file=PATH)
//   profile  game (shipped default) | hyb | raw | fast        default game
//   workers  comma list                                       default 6
//   ticks=N  measured ticks   warm=N  ticks before them       default 240 / 60
//   repeat=N interleaved passes over the worker list          default 2
//   csv=PATH one row per measured tick      full=1 reference solve
//   detail=1 job balance and work counts (adds clock reads)
//   w.FIELD / ws.FIELD override Wave and spill fields
//   head=16  level Water as Busy Worlds does (counted under "other"); settling=180 likewise
//   trace=N  print solved chunks, movement and time every N ticks
//   view=X,Y,W,H the camera for w.lod=1 (distance detail); default: the left end of the scene
//   hashes=N also print the hash every N ticks (identity comparison of builds)
#include "cybersand/world.hpp"

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
using Clock = std::chrono::steady_clock;

namespace {

std::map<std::string, std::string> g;
long long num(const std::string& k, long long d) { auto it = g.find(k); return it == g.end() ? d : std::stoll(it->second); }
std::string str(const std::string& k, const std::string& d) { auto it = g.find(k); return it == g.end() ? d : it->second; }
void require(bool ok, const std::string& what) { if (!ok) throw std::runtime_error(what); }

struct Rect { int x, y, w, h; Material m; };
struct Hull { int w, h; double x0, y0, dx, dy; int turn; };
struct Scene {
    int width = 0, height = 0;
    std::vector<Rect> rects, gate; // the gate opens after `open` ticks
    std::vector<Hull> hulls;       // moving bodies, reversed every `turn` ticks
    int open = 5;
};

Scene make_scene(const std::string& name) {
    Scene s;
    const auto W = Material::Wall, Wt = Material::Water;
    const auto box = [&](int w, int h) {
        s.width = w; s.height = h;
        s.rects.push_back({0, 0, 8, h, W}); s.rects.push_back({w - 8, 0, 8, h, W});
        s.rects.push_back({0, h - 8, w, 8, W});
    };
    if (name == "flood") { // two deep reservoirs burst into one downstream pool
        box(3072, 768);
        s.rects.push_back({8, 160, 900, 600, Wt}); s.rects.push_back({2164, 160, 900, 600, Wt});
        s.rects.push_back({932, 580, 1208, 180, Wt});
        for (const int x : {908, 2140}) { s.rects.push_back({x, 100, 24, 660, W}); s.gate.push_back({x, 180, 24, 400, W}); }
    } else if (name == "slosh") { // broad pool, raised at one end
        box(2048, 512);
        s.rects.push_back({8, 264, 2032, 240, Wt}); s.rects.push_back({8, 184, 500, 80, Wt});
    } else if (name == "deep") { // tall narrow shafts joined low down
        box(1024, 1536);
        for (int k = 0; k < 7; ++k) s.rects.push_back({136 + k * 128, 200, 8, 1240, W});
        for (int k = 0; k < 8; ++k) s.rects.push_back({k == 0 ? 8 : 144 + (k - 1) * 128, k % 2 ? 900 : 300, k == 0 ? 128 : k == 7 ? 104 : 120, k % 2 ? 628 : 1228, Wt});
    } else if (name == "rooms") { // stacked rooms that leak through small holes
        box(1536, 1024);
        for (int r = 0; r < 7; ++r) for (int c = 0; c < 8; ++c) {
            const int x = 8 + c * 190, y = 40 + r * 136;
            s.rects.push_back({x, y + 128, 190, 8, W}); s.rects.push_back({x + 182, y, 8, 128, W});
            s.rects.push_back({x, y + 40 + (c * 13 + r * 7) % 40, 182, 88 - (c * 13 + r * 7) % 40, Wt});
            s.gate.push_back({x + 30 + (c * 37 + r * 53) % 120, y + 128, 3 + (c + r) % 5, 8, W});
        }
    } else if (name == "glug") { // sealed vessels that drain through tight necks
        box(1024, 768);
        for (int k = 0; k < 4; ++k) {
            const int x = 40 + k * 240, neck = 3 + 2 * k;
            s.rects.push_back({x, 60, 200, 8, W}); s.rects.push_back({x, 60, 8, 260, W}); s.rects.push_back({x + 192, 60, 8, 260, W});
            s.rects.push_back({x, 312, 200, 8, W}); s.rects.push_back({x + 8, 100, 184, 212, Wt});
            s.gate.push_back({x + 100 - neck / 2, 312, neck, 8, W});
        }
    } else if (name == "curtain") { // tall falls from ledges
        box(1024, 1536);
        for (int k = 0; k < 3; ++k) {
            const int y = 260 + k * 420, left = k % 2 ? 420 : 8;
            s.rects.push_back({left, y, 596, 12, W}); s.rects.push_back({left, y - 150, 588, 150, Wt});
            s.rects.push_back({k % 2 ? 412 : 604, y - 200, 8, 200, W});
            s.gate.push_back({k % 2 ? 412 : 604, y - 200, 8, 200, W});
        }
        s.rects.push_back({8, 1428, 1008, 100, Wt});
    } else if (name == "light" || name == "settled") { // a big level lake, touched in one corner or not at all
        box(4096, 768);
        s.rects.push_back({8, 260, 4080, 500, Wt});
        if (name == "light") s.rects.push_back({40, 200, 60, 60, Wt});
    } else if (name == "bodies") { // hulls and gates moving through a pool
        box(2048, 640);
        s.rects.push_back({8, 300, 2032, 332, Wt});
        for (int k = 0; k < 6; ++k) s.hulls.push_back({90, 36, 60.0 + 320.0 * k, 280.0 + 6 * k, k % 2 ? -1.1 : 0.9, 0.05 * (k - 3), 150});
        for (int k = 0; k < 4; ++k) s.hulls.push_back({12, 180, 200.0 + 480.0 * k, 260.0, 0.0, 1.0, 90});
    } else if (name == "mixed") { // a huge scene: lakes, falls, shafts, rooms and air
        box(6144, 2048);
        for (int k = 0; k < 6; ++k) {
            const int x = 40 + k * 1010, y = 420 + (k % 3) * 340;
            s.rects.push_back({x, y, 780, 12, W}); s.rects.push_back({x, y - 220, 8, 220, W}); s.rects.push_back({x + 772, y - 220, 8, 220, W});
            s.rects.push_back({x + 8, y - 190, 764, 190, Wt});
            if (k % 2 == 0) s.gate.push_back({x + 772, y - 220, 8, 200, W});
            else s.gate.push_back({x + 300, y, 6, 12, W});
            s.rects.push_back({x + 80, 1500, 700, 540, k % 2 ? Wt : W});
        }
        s.rects.push_back({8, 1700, 6128, 340, Wt});
        s.hulls.push_back({120, 40, 2600.0, 1680.0, 1.2, 0.0, 240});
    } else if (name == "canvas") {
        std::ifstream in(str("file", "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"));
        require(static_cast<bool>(in >> s.width >> s.height), "canvas header");
        int x = 0, y = 0, w = 0, h = 0, m = 0;
        while (in >> x >> y >> w >> h >> m) s.rects.push_back({x, y, w, h, static_cast<Material>(m)});
    } else {
        throw std::runtime_error("unknown scene " + name);
    }
    return s;
}

// Mirrors CyberNativeCellWorld::select_gameplay_water, the shipped default.
void gameplay(WaveFlowConfig& wave) {
    wave.enabled = true; wave.substeps = 2; wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
    wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2; wave.damp_shift = 16;
    wave.calm_damp_shift = 8; wave.calm = 128; wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
    wave.spill.enabled = true; wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4; wave.spill.full_face = 1;
    wave.spill.fall = 3; wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
    wave.spill.launch_budget = 128;
}

#define WAVE_FIELDS(X) X(active_rows) X(gain) X(gain_confined) X(stiffness) X(damp_shift) X(coast) \
    X(level_shift) X(sleep_after) X(wake_peak) X(rest_head) X(stick) X(calm) X(calm_damp_shift) \
    X(maximum_mass) X(empty_pour_shift) X(flow_share_shift) X(adhesion_shift) X(deep_gain) \
    X(flux_smoothing) X(floor_gain) X(rest_ripple) X(rest_ripple_ticks) \
    X(lod) X(lod_near) X(lod_far) X(lod_band) X(lod_hold) X(lod_lively) X(lod_far_period) X(lod_crumb) X(lod_crumb_limit)
#define SPILL_FIELDS(X) X(fall) X(share_shift) X(draw) X(deep_draw) X(draw_head) X(stream) X(launch_min) \
    X(launch_budget) X(launch_speed) X(stream_share) X(catch_falling) X(stream_draw) X(sheet_rate) \
    X(coyote_ticks) X(full_face)

WorldConfig make_config(const std::string& profile, const Scene& s, int workers) {
    WorldConfig cfg;
    const auto cols = static_cast<std::size_t>((s.width + 127) / 128 + 2), rows = static_cast<std::size_t>((s.height + 127) / 128 + 2);
    cfg.maximum_chunk_count = std::max<std::size_t>(128, cols * rows);
    cfg.active_chunk_capacity = cfg.maximum_chunk_count;
    cfg.active_core_capacity = std::max<std::size_t>(1024, cfg.maximum_chunk_count * 4);
    cfg.initial_chunk_reserve = cfg.maximum_chunk_count;
    cfg.worker_threads = static_cast<std::uint32_t>(workers);
    cfg.parallel_job_threshold = 2;
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 1; request[22] = 0;
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    require(decoded.accepted(), "policy refused");
    cfg.liquid_solver_policy = *decoded.policy;
    auto& wave = cfg.wave_flow;
    if (profile == "raw") wave.enabled = true;
    else gameplay(wave);
    if (profile == "game" || profile == "fast") cfg.ballistic_water.enabled = true;
    if (profile == "fast") {
        wave.coast = 256; wave.substeps = 3; wave.spill.launch_speed = 512; wave.spill.launch_budget = 1024;
        cfg.ballistic_water.capacity = 32768;
    } else if (profile == "hyb") {
        wave.spill.launch_budget = 0; wave.spill.sheet_rate = 0; wave.spill.full_face = 0; wave.spill.coyote_ticks = 0;
        wave.hybrid.enabled = 1; wave.flux_smoothing = 64;
    } else require(profile == "raw" || profile == "game", "unknown profile " + profile);
#define SET_WAVE(F) if (g.count("w." #F)) wave.F = static_cast<std::int32_t>(num("w." #F, 0));
#define SET_SPILL(F) if (g.count("ws." #F)) wave.spill.F = static_cast<std::int32_t>(num("ws." #F, 0));
    WAVE_FIELDS(SET_WAVE)
    SPILL_FIELDS(SET_SPILL)
    if (g.count("w.substeps")) wave.substeps = static_cast<std::uint8_t>(num("w.substeps", 1));
    return cfg;
}

double pct(std::vector<double> v, double p) {
    if (v.empty()) return 0;
    std::sort(v.begin(), v.end());
    return v[std::min(v.size() - 1, static_cast<std::size_t>(p * static_cast<double>(v.size())))];
}
// Counters newer than the baseline this bench is also built against.
template <class T> double pool_rows(const T& d) { if constexpr (requires { d.pool_rows; }) return static_cast<double>(d.pool_rows); else return 0; }
template <class T> double column_flow(const T& d) { if constexpr (requires { d.last_column_flow; }) return static_cast<double>(d.last_column_flow); else return 0; }
template <class T> double pool_columns(const T& d) { if constexpr (requires { d.pool_columns; }) return static_cast<double>(d.pool_columns); else return 0; }
double mean(const std::vector<double>& v) {
    double sum = 0; for (const auto x : v) sum += x;
    return v.empty() ? 0 : sum / static_cast<double>(v.size());
}

struct Run {
    std::vector<double> tick, prepare, column, flux, apply, merge, launch, masks, solved;
    WaveFlowDiagnostics work{};
    std::uint32_t participants = 0;
    std::uint64_t hash = 0, water = 0;
    long long repeats = 0;
};

void run_once(const Scene& s, const std::string& profile, int workers, long long warm, long long ticks, Run& out, std::FILE* csv) {
    World w(make_config(profile, s, workers));
    w.reserve_region({0, 0, s.width, s.height});
    for (const auto* list : {&s.rects, &s.gate}) for (const auto& r : *list)
        for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, r.m);
    if (num("settling", 0) != 0) w.set_wave_settling(static_cast<std::uint32_t>(num("settling", 0)));
    if (num("full", 0) != 0) w.set_wave_full_solve(true);
    if (num("head", 0) != 0) w.set_simulation_region(RectI64{0, 0, s.width, s.height}); // head flow works inside one
    if (num("head", 0) != 0) require(num("head", 0) > 0 && num("head", 0) <= 255 && w.set_head_flow(Material::Water, static_cast<std::uint8_t>(num("head", 0))), "head flow refused");
    const bool detail = num("detail", 0) != 0;
    w.set_wave_task_timings(detail);
    if (!s.hulls.empty()) w.configure_transient_obstacles({0, 0, s.width, s.height});
    if (num("w.lod", 0) != 0) {
        RectI64 view{0, 0, 1536, 768};
        long long x = 0, y = 0, width = 1536, height = 768;
        if (g.count("view")) require(std::sscanf(str("view", "").c_str(), "%lld,%lld,%lld,%lld", &x, &y, &width, &height) == 4, "view=X,Y,W,H");
        view = {x, y, width, height};
        require(w.set_wave_interests(std::span<const RectI64>(&view, 1)), "view refused");
    }
    const auto start = w.quantity_ledger();
    const auto total = start.water_visible + start.water_overfill + start.water_ballistic;
    const auto hashes = num("hashes", 0);
    const auto ms = [](std::uint64_t a, std::uint64_t b) { return static_cast<double>(a - b) / 1e6; };
    WaveFlowDiagnostics first{};
    for (long long t = 0; t < warm + ticks; ++t) {
        if (t == s.open) for (const auto& r : s.gate)
            for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, Material::Empty);
        const auto before = w.wave_flow_diagnostics();
        if (t == warm) first = before;
        const auto t0 = Clock::now();
        if (!s.hulls.empty()) {
            w.clear_transient_obstacles();
            std::uint16_t id = 1;
            for (const auto& h : s.hulls) {
                const auto phase = t % (2 * h.turn);
                const auto travel = static_cast<double>(phase < h.turn ? phase : 2 * h.turn - phase);
                const int x0 = static_cast<int>(h.x0 + h.dx * travel), y0 = static_cast<int>(h.y0 + h.dy * travel);
                for (int y = y0; y < y0 + h.h; ++y) for (int x = x0; x < x0 + h.w; ++x)
                    if (x >= 0 && y >= 0 && x < s.width && y < s.height) (void)w.set_transient_obstacle(x, y, id);
                ++id;
            }
        }
        const auto t1 = Clock::now();
        const auto stats = w.tick();
        const auto t2 = Clock::now();
        if (hashes > 0 && (t + 1) % hashes == 0)
            std::printf("hash tick=%lld workers=%d %016llx\n", t + 1, workers, static_cast<unsigned long long>(w.physical_state_hash()));
        if (num("trace", 0) > 0 && (t + 1) % num("trace", 0) == 0) {
            const auto d = w.wave_flow_diagnostics();
            std::printf("trace tick=%lld ms=%.3f solved=%u moved=%llu parcels=%zu flow=%.0f tiers=%u/%u/%u crumbs=%llu\n", t + 1, std::chrono::duration<double, std::milli>(t2 - t1).count(),
                        d.last_solved_chunks, static_cast<unsigned long long>(d.moved_units - before.moved_units), w.ballistic_parcel_count(), column_flow(d), d.last_tier_chunks[0], d.last_tier_chunks[1], d.last_tier_chunks[2],
                        static_cast<unsigned long long>(d.crumb_units));
        }
        if (t < warm) continue;
        const auto d = w.wave_flow_diagnostics();
        out.masks.push_back(std::chrono::duration<double, std::milli>(t1 - t0).count());
        out.tick.push_back(std::chrono::duration<double, std::milli>(t2 - t1).count());
        out.prepare.push_back(ms(d.prepare_nanoseconds, before.prepare_nanoseconds));
        out.column.push_back(ms(d.column_nanoseconds, before.column_nanoseconds));
        out.flux.push_back(ms(d.flux_nanoseconds, before.flux_nanoseconds));
        out.apply.push_back(ms(d.apply_nanoseconds, before.apply_nanoseconds));
        out.merge.push_back(ms(d.merge_nanoseconds, before.merge_nanoseconds));
        out.launch.push_back(ms(d.launch_nanoseconds, before.launch_nanoseconds));
        out.solved.push_back(static_cast<double>(d.last_solved_chunks));
        out.participants = std::max(out.participants, stats.worker_threads_observed);
        if (csv != nullptr)
            std::fprintf(csv, "%d,%lld,%lld,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%u,%u,%llu\n", workers, out.repeats, t, out.tick.back(),
                         out.prepare.back(), out.column.back(), out.flux.back(), out.apply.back(), out.merge.back(), out.launch.back(),
                         d.last_solved_chunks, stats.worker_threads_observed, static_cast<unsigned long long>(d.last_falling_cells));
    }
    const auto last = w.wave_flow_diagnostics();
    out.work = last;
    out.work.column_job_max_ns -= first.column_job_max_ns; out.work.column_job_sum_ns -= first.column_job_sum_ns;
    out.work.flux_job_max_ns -= first.flux_job_max_ns; out.work.flux_job_sum_ns -= first.flux_job_sum_ns;
    out.work.apply_job_max_ns -= first.apply_job_max_ns; out.work.apply_job_sum_ns -= first.apply_job_sum_ns;
    out.work.column_rows -= first.column_rows; out.work.deep_rows -= first.deep_rows;
    out.work.internal_faces -= first.internal_faces; out.work.moved_units -= first.moved_units;
    out.work.columns_reused -= first.columns_reused;
    const auto end = w.quantity_ledger();
    // An authored canvas can hold materials that consume or give off Water.
    if (g.count("file") == 0 && num("w.lod_crumb", 0) == 0)
        require(end.water_visible + end.water_overfill + end.water_ballistic == total, "Water quantity drifted");
    out.water = total;
    const auto hash = w.physical_state_hash();
    require(out.repeats == 0 || out.hash == hash, "the same worker count gave two different states");
    out.hash = hash;
    ++out.repeats;
}

} // namespace

int main(int argc, char** argv) {
    try {
        require(argc >= 2, "usage: wave_renaissance SCENE [key=value ...]");
        const std::string name = argv[1];
        for (int i = 2; i < argc; ++i) {
            const std::string a = argv[i];
            const auto eq = a.find('=');
            require(eq != std::string::npos, "bad argument " + a);
            g[a.substr(0, eq)] = a.substr(eq + 1);
        }
        const auto s = make_scene(name);
        const auto profile = str("profile", "game");
        const auto ticks = num("ticks", 240), warm = num("warm", 60), repeat = num("repeat", 2);
        std::vector<int> workers;
        for (std::string list = str("workers", "6"); !list.empty();) {
            const auto comma = list.find(',');
            workers.push_back(std::stoi(list.substr(0, comma)));
            list = comma == std::string::npos ? "" : list.substr(comma + 1);
        }
        std::FILE* csv = g.count("csv") ? std::fopen(str("csv", "").c_str(), "w") : nullptr;
        if (csv) std::fprintf(csv, "workers,pass,tick,tick_ms,prepare_ms,column_ms,flux_ms,apply_ms,merge_ms,launch_ms,solved_chunks,participants,falling_cells\n");
        std::vector<Run> runs(workers.size());
        for (long long r = 0; r < repeat; ++r)
            for (std::size_t k = 0; k < workers.size(); ++k) {
                const auto at = r % 2 == 0 ? k : workers.size() - 1 - k; // forward, then reverse
                run_once(s, profile, workers[at], warm, ticks, runs[at], csv);
            }
        if (csv) std::fclose(csv);
        bool same = true;
        for (std::size_t k = 0; k < workers.size(); ++k) {
            const auto& r = runs[k];
            same = same && r.hash == runs[0].hash;
            std::printf("%-8s %-4s w=%-2d used=%-2u tick mean=%7.3f p50=%7.3f p95=%7.3f p99=%7.3f | prep=%6.3f col=%6.3f flux=%6.3f apply=%6.3f merge=%6.3f launch=%6.3f other=%6.3f mask=%6.3f | chunks=%5.0f cells=%llu hash=%016llx\n",
                        name.c_str(), profile.c_str(), workers[k], r.participants, mean(r.tick), pct(r.tick, 0.5), pct(r.tick, 0.95), pct(r.tick, 0.99),
                        mean(r.prepare), mean(r.column), mean(r.flux), mean(r.apply), mean(r.merge), mean(r.launch),
                        mean(r.tick) - mean(r.prepare) - mean(r.column) - mean(r.flux) - mean(r.apply) - mean(r.merge) - mean(r.launch),
                        mean(r.masks), mean(r.solved), static_cast<unsigned long long>(r.water / 255U), static_cast<unsigned long long>(r.hash));
            if (num("detail", 0) != 0) {
                const auto per = [&](std::uint64_t v) { return static_cast<double>(v) / static_cast<double>(ticks); };
                std::printf("    longest/total job ms per tick: col %.3f/%.3f flux %.3f/%.3f apply %.3f/%.3f; per tick: rows %.0f (deep %.0f) faces %.0f moved %.0f reused columns %.0f\n",
                            per(r.work.column_job_max_ns) / 1e6, per(r.work.column_job_sum_ns) / 1e6, per(r.work.flux_job_max_ns) / 1e6,
                            per(r.work.flux_job_sum_ns) / 1e6, per(r.work.apply_job_max_ns) / 1e6, per(r.work.apply_job_sum_ns) / 1e6,
                            per(r.work.column_rows), per(r.work.deep_rows), per(r.work.internal_faces), per(r.work.moved_units), per(r.work.columns_reused));
                if (pool_rows(r.work) > 0)
                    std::printf("    pools per tick over the whole run: rows %.0f columns %.0f\n", pool_rows(r.work) / static_cast<double>(ticks + warm),
                                pool_columns(r.work) / static_cast<double>(ticks + warm));
            }
        }
        if (!same) { std::printf("FAIL: worker counts disagree\n"); return 2; }
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "error: %s\n", error.what());
        return 1;
    }
}
