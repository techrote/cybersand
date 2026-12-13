// PRESSUREFLOW-PERFORMANCE-RENAISSANCE-001 native World::tick benchmark.
// Not part of engine builds. One driver byte stream is compiled against a
// baseline and a candidate source tree; the per-checkpoint physical hash
// stream must be identical for an exact optimization.
//
// The authored canvases under native/bench/data/pf_renaissance were exported
// from godot/scripts/workbench_setup.gd (WorkbenchSetup.rectangles) with the
// headless Godot 4.7 exporter documented in the PF renaissance audit. Body
// masks are a scripted native-input approximation of barrels, not Rapier.
//
// Build the pre-renaissance baseline with -DPF_RENAISSANCE_BASELINE.
// usage: pf_renaissance_bench SCENE [key=value ...]
//   SCENE: my-canvas | bench-canvas | stress-canvas | reservoir-lab (data files)
//          reservoir | dambreak | vessels | deep | rain | rooms (synthetic)
//   data=DIR workers=N ticks=T warmup=W gas=0|1 variant=0|1|2|fm c2048=0|1
//   bodies=0|1 edits=0|1 camera=0|1 verify=K (hash every K ticks; 0=final only)
//   w=W h=H (synthetic extent) csv=PATH (per-tick rows) fine=0|1 ballistic=0|1
//   pour=0..32 (B2 ballistic pour) inertia=0|1 (B2 inertia) gasdump=1 (dump: trapped gas in red)
//   framedir=DIR frameevery=N (PGM + parcels every N ticks) [framefrom=A frameto=B parcelvel=1]
//   bcap=N facerel=0|1 (Ballistic Water capacity, WCX face release)
#include "cybersand/world.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
using Clock = std::chrono::steady_clock;

namespace {
void require(bool ok, const std::string& what) {
    if (!ok) throw std::runtime_error(what);
}
std::string hex(std::uint64_t x) {
    std::ostringstream s; s << std::hex << std::setfill('0') << std::setw(16) << x; return s.str();
}
struct Fnv {
    std::uint64_t v = 14695981039346656037ULL;
    void add(std::uint64_t x) { for (int i = 0; i < 8; ++i) { v ^= (x >> (i * 8)) & 255U; v *= 1099511628211ULL; } }
};
struct Args {
    std::map<std::string, std::string> kv;
    std::string get(const std::string& k, const std::string& d) const { auto it = kv.find(k); return it == kv.end() ? d : it->second; }
    long long num(const std::string& k, long long d) const { auto it = kv.find(k); return it == kv.end() ? d : std::stoll(it->second); }
};
constexpr auto kWater = static_cast<Material>(3);
constexpr auto kWall = static_cast<Material>(58);
constexpr auto kEmpty = static_cast<Material>(0);

struct Scene {
    int width = 0, height = 0;
    std::vector<std::array<int, 5>> rects;
    std::vector<std::pair<int, int>> actors;
    std::pair<int, int> edit{-1, -1};
    std::array<int, 4> probe{0, 0, 0, 0};  // region whose Water quantity is reported
};

Scene load_canvas(const std::string& path) {
    std::ifstream in(path);
    require(static_cast<bool>(in), "canvas file missing: " + path);
    Scene s;
    require(static_cast<bool>(in >> s.width >> s.height), "canvas header");
    std::string line; std::getline(in, line);
    while (std::getline(in, line)) {
        if (line.empty()) continue;
        if (line[0] == 'A') {
            const auto at = line.find("\"spawn\":[");
            require(at != std::string::npos, "actor spawn");
            double x = 0, y = 0;
            require(std::sscanf(line.c_str() + at + 9, "%lf,%lf", &x, &y) == 2, "actor spawn numbers");
            s.actors.emplace_back(static_cast<int>(x), static_cast<int>(y));
            continue;
        }
        std::istringstream r(line);
        std::array<int, 5> rect{};
        require(static_cast<bool>(r >> rect[0] >> rect[1] >> rect[2] >> rect[3] >> rect[4]), "rect row");
        s.rects.push_back(rect);
    }
    return s;
}

void box(Scene& s, int x0, int y0, int x1, int y1, int material) {
    s.rects.push_back({x0, y0, x1 - x0, y1 - y0, material});
}

Scene synthetic(const std::string& name, int w, int h) {
    Scene s; s.width = w; s.height = h;
    const int W = 58, Wt = 3;
    box(s, 0, h - 8, w, h, W); box(s, 0, 16, 4, h - 8, W); box(s, w - 4, 16, w, h - 8, W);
    if (name == "reservoir") {
        // Large settled reservoir with three connected basins under one surface.
        box(s, 4, h * 2 / 5, w - 4, h - 8, Wt);
        for (int k = 1; k < 4; ++k) box(s, k * w / 4 - 3, h * 3 / 5, k * w / 4 + 3, h - 40, W);
        s.edit = {w / 2, h * 3 / 4};
    } else if (name == "dambreak") {
        // Tall Water column released into an empty floor; strongly active.
        box(s, 4, h / 6, w / 3, h - 8, Wt);
        box(s, w / 3, h / 6, w / 3 + 4, h - 120, W); // gate open below: active release
        s.edit = {w / 3 + 2, h - 200};
    } else if (name == "vessels") {
        // Communicating vessels: chambers joined by narrow bottom channels.
        const int n = std::max(4, w / 128);
        const int pitch = (w - 8) / n;
        for (int k = 0; k < n; ++k) {
            const int x0 = 4 + k * pitch;
            const int level = h / 6 + (k * 7919 % 5) * h / 10;
            box(s, x0 + 4, level, x0 + pitch - 4, h - 8, Wt);
            if (k + 1 < n) {
                box(s, x0 + pitch - 4, 32, x0 + pitch, h - 24, W);
                box(s, x0 + pitch - 4, h - 24 + (k % 3), x0 + pitch, h - 8 - 4, 0);
            }
        }
        s.edit = {4 + pitch, h - 18};
        s.probe = {4, 16, pitch - 4, h - 24};  // first chamber: how fast it drains toward equal levels
    } else if (name == "deep") {
        // Deep narrow liquid columns: long vertical runs.
        box(s, 4, 64, w / 2, h - 8, Wt);
        box(s, w / 2, 64, w / 2 + 8, h - 40, W);
        box(s, w / 2 + 8, h / 2, w - 4, h - 8, Wt);
        s.edit = {w / 2 + 4, h - 60};
    } else if (name == "rain") {
        box(s, 4, h * 3 / 5, w - 4, h - 8, Wt);
        s.edit = {w / 2, h * 4 / 5};
    } else if (name == "rooms") {
        // Sealed rooms with partially filled Water and trapped air (gas lane).
        const int rw = 96, rh = 96;
        for (int y0 = 64; y0 + rh < h - 16; y0 += rh + 16)
            for (int x0 = 16; x0 + rw < w - 16; x0 += rw + 16) {
                box(s, x0, y0, x0 + rw, y0 + 4, W); box(s, x0, y0 + rh - 4, x0 + rw, y0 + rh, W);
                box(s, x0, y0, x0 + 4, y0 + rh, W); box(s, x0 + rw - 4, y0, x0 + rw, y0 + rh, W);
                const int fill = 20 + ((x0 * 31 + y0 * 17) % 50);
                box(s, x0 + 4, y0 + rh - 4 - fill, x0 + rw - 4, y0 + rh - 4, Wt);
                box(s, x0 + rw / 2 - 2, y0 + 4, x0 + rw / 2 + 2, y0 + rh - 4 - fill - 8, W);
            }
        s.edit = {16 + 96 / 2, 64 + 2};
    } else if (name == "wall") {
        // Waterwall: a tall open-sided block of Water standing on the floor
        // (WAVE-WATERWALL-001 "reservoir"); probe = the source footprint.
        box(s, 4, h - 8 - 160, 204, h - 8, Wt);
        s.probe = {4, 0, 200, h - 8};
    } else if (name == "falls") {
        // Platform-edge waterfall into a basin (WAVE-WATERWALL-001 "falls");
        // probe = the platform water.
        box(s, 4, 200, 224, 204, W);
        box(s, 4, 140, 224, 200, Wt);
        box(s, 380, h - 68, 384, h - 8, W);
        s.probe = {4, 0, 220, 200};
    } else if (name == "drop") {
        // A tall free block of Water released in mid-air over a floor;
        // probe = the block's starting footprint.
        box(s, 200, 40, 280, 340, Wt);
        s.probe = {200, 0, 80, 360};
    } else if (name == "ledge") {
        // Open-sided Water standing on a shelf that ends at a lip over a
        // drop (the owner's tilted-tank waterwall); probe = the shelf water.
        box(s, 160, 300, 600, 304, W);
        box(s, 596, 120, 600, 300, W);
        box(s, 160, 160, 596, 300, Wt);
        s.probe = {160, 0, 436, 300};
    } else if (name == "bell") {
        // Diving bell: an inverted container whose trapped air is pushed on by
        // a deep pool. With air-pocket pressure the inside level stays well
        // below the outside surface; without it, Water fills the bell.
        box(s, 4, h / 4, w - 4, h - 8, Wt);
        const int x0 = w / 2 - w / 8, x1 = w / 2 + w / 8, top = h / 3, mouth = h * 3 / 4;
        box(s, x0, top, x1, top + 4, W);
        box(s, x0, top, x0 + 4, mouth, W);
        box(s, x1 - 4, top, x1, mouth, W);
        box(s, x0 + 4, top + 4, x1 - 4, mouth - 8, 0);
        s.probe = {x0 + 4, top + 4, x1 - x0 - 8, mouth - top - 4};
        s.edit = {w / 2, top + 2};
    } else {
        throw std::runtime_error("unknown scene " + name);
    }
    for (int k = 0; k < 8; ++k) s.actors.emplace_back(w * (2 * k + 1) / 16, h / 8);
    return s;
}

WorldConfig make_config(const Args& a, int w, int h) {
    WorldConfig cfg;
    cfg.worker_threads = static_cast<std::uint32_t>(a.num("workers", 6));
    const auto cols = static_cast<std::size_t>((w + 127) / 128 + 2), rows = static_cast<std::size_t>((h + 127) / 128 + 2);
    cfg.maximum_chunk_count = std::max<std::size_t>(128, cols * rows);
    cfg.active_chunk_capacity = cfg.maximum_chunk_count;
    cfg.active_core_capacity = std::max<std::size_t>(1024, cfg.maximum_chunk_count * 4);
    cfg.initial_chunk_reserve = cfg.maximum_chunk_count;
    cfg.parallel_job_threshold = 2;
    cfg.backend = SimulationBackend::PhasedInPlace;
    cfg.workbench_parallel_pressure_heads = true;
    if (a.num("fine", 0) != 0) {
        cfg.scheduling_core_size = 32;
        cfg.active_core_capacity = std::max(cfg.active_core_capacity, cols * rows * 16);
    }
    if (a.num("ballistic", 1) != 0) {
        cfg.ballistic_water.enabled = true;
        cfg.ballistic_water.capacity = static_cast<std::uint32_t>(a.num("bcap", 8192));
        cfg.ballistic_water.face_release = a.num("facerel", 1) != 0;
    }
#ifndef PF_RENAISSANCE_BASELINE  // main before the renaissance has no gas-mode fields
    cfg.pressure_gas_cadence = static_cast<std::uint8_t>(a.num("gascad", 1));
    cfg.pressure_gas_atmosphere_cells = static_cast<std::uint32_t>(a.num("atm", 16384));
    cfg.pressure_gas_atmosphere_recheck = static_cast<std::uint8_t>(a.num("recheck", 0));
#else
    require(a.num("gascad", 1) == 1 && a.num("atm", 16384) == 16384 && a.num("recheck", 0) == 0,
            "baseline build has no approximate gas modes");
#endif
    if (a.kv.count("budget")) cfg.pressure_optimization.head_repair_cell_budget = static_cast<std::uint64_t>(std::stoull(a.get("budget", "0")));
    cfg.pressure_gas_compartment_capacity = static_cast<std::uint16_t>(a.num("c2048", 0) != 0 ? 2048 : 1024);
    const auto variant = a.get("variant", "2");
    if (variant == "wave") cfg.wave_flow.enabled = true;  // contextual bulk-law reference
    // Mirrors accepted gameplay and #922's Fast Lip reference; balanced is exploratory.
    if (variant == "wavegame" || variant == "wavefast" || variant == "wavebalanced" ||
        variant == "wavebalanced256") {
        auto& wave = cfg.wave_flow;
        wave.enabled = true; wave.substeps = 2; wave.gain = 32; wave.deep_gain = 32; wave.floor_gain = 1024;
        wave.flux_smoothing = 16; wave.coast = 32; wave.empty_pour_shift = 2; wave.damp_shift = 16;
        wave.calm_damp_shift = 8; wave.calm = 128; wave.stick = 128; wave.sleep_after = 90; wave.body_push_by_mass = 1;
        wave.spill.enabled = true; wave.spill.sheet_rate = 64; wave.spill.coyote_ticks = 4; wave.spill.full_face = 1;
        wave.spill.fall = 3; wave.spill.draw = 127; wave.spill.draw_head = 255; wave.spill.deep_draw = 64;
        wave.spill.launch_budget = 128;
        if (variant == "wavefast") {
            wave.coast = 256; wave.substeps = 3; wave.spill.launch_speed = 512; wave.spill.launch_budget = 1024;
        } else if (variant == "wavebalanced" || variant == "wavebalanced256") {
            wave.coast = 128; wave.spill.launch_speed = 384;
            wave.spill.launch_budget = variant == "wavebalanced256" ? 256 : 512;
        }
        cfg.inertial_signed_vertical = false;
        cfg.ballistic_water.enabled = true;
        cfg.ballistic_water.face_release = false;
        cfg.ballistic_water.capacity = static_cast<std::uint32_t>(a.num("bcap", wave.spill.launch_budget > 256 ? 32768 : 4096));
    }
    if (cfg.wave_flow.enabled) {
        // w.FIELD=N / ws.FIELD=N override Wave and Wave spill settings (bench sweeps).
        auto& wave = cfg.wave_flow;
        if (a.kv.count("w.active_rows")) wave.active_rows = static_cast<std::int32_t>(a.num("w.active_rows", 0));
        if (a.kv.count("w.gain")) wave.gain = static_cast<std::int32_t>(a.num("w.gain", 0));
        if (a.kv.count("w.gain_confined")) wave.gain_confined = static_cast<std::int32_t>(a.num("w.gain_confined", 0));
        if (a.kv.count("w.stiffness")) wave.stiffness = static_cast<std::int32_t>(a.num("w.stiffness", 0));
        if (a.kv.count("w.damp_shift")) wave.damp_shift = static_cast<std::int32_t>(a.num("w.damp_shift", 0));
        if (a.kv.count("w.coast")) wave.coast = static_cast<std::int32_t>(a.num("w.coast", 0));
        if (a.kv.count("w.level_shift")) wave.level_shift = static_cast<std::int32_t>(a.num("w.level_shift", 0));
        if (a.kv.count("w.sleep_after")) wave.sleep_after = static_cast<std::int32_t>(a.num("w.sleep_after", 0));
        if (a.kv.count("w.wake_peak")) wave.wake_peak = static_cast<std::int32_t>(a.num("w.wake_peak", 0));
        if (a.kv.count("w.rest_head")) wave.rest_head = static_cast<std::int32_t>(a.num("w.rest_head", 0));
        if (a.kv.count("w.stick")) wave.stick = static_cast<std::int32_t>(a.num("w.stick", 0));
        if (a.kv.count("w.calm")) wave.calm = static_cast<std::int32_t>(a.num("w.calm", 0));
        if (a.kv.count("w.calm_damp_shift")) wave.calm_damp_shift = static_cast<std::int32_t>(a.num("w.calm_damp_shift", 0));
        if (a.kv.count("w.maximum_mass")) wave.maximum_mass = static_cast<std::int32_t>(a.num("w.maximum_mass", 0));
        if (a.kv.count("w.empty_pour_shift")) wave.empty_pour_shift = static_cast<std::int32_t>(a.num("w.empty_pour_shift", 0));
        if (a.kv.count("w.flow_share_shift")) wave.flow_share_shift = static_cast<std::int32_t>(a.num("w.flow_share_shift", 0));
        if (a.kv.count("w.adhesion_shift")) wave.adhesion_shift = static_cast<std::int32_t>(a.num("w.adhesion_shift", 0));
        if (a.kv.count("w.deep_gain")) wave.deep_gain = static_cast<std::int32_t>(a.num("w.deep_gain", 0));
        if (a.kv.count("w.flux_smoothing")) wave.flux_smoothing = static_cast<std::int32_t>(a.num("w.flux_smoothing", 0));
        if (a.kv.count("w.floor_gain")) wave.floor_gain = static_cast<std::int32_t>(a.num("w.floor_gain", 0));
        if (a.kv.count("w.body_push")) wave.body_push = static_cast<std::int32_t>(a.num("w.body_push", 0));
        if (a.kv.count("w.body_push_by_mass")) wave.body_push_by_mass = static_cast<std::int32_t>(a.num("w.body_push_by_mass", 0));
        if (a.kv.count("w.substeps")) wave.substeps = static_cast<std::uint8_t>(a.num("w.substeps", 1));
        if (a.kv.count("ws.fall")) wave.spill.fall = static_cast<std::int32_t>(a.num("ws.fall", 0));
        if (a.kv.count("ws.share_shift")) wave.spill.share_shift = static_cast<std::int32_t>(a.num("ws.share_shift", 0));
        if (a.kv.count("ws.draw")) wave.spill.draw = static_cast<std::int32_t>(a.num("ws.draw", 0));
        if (a.kv.count("ws.deep_draw")) wave.spill.deep_draw = static_cast<std::int32_t>(a.num("ws.deep_draw", 0));
        if (a.kv.count("ws.draw_head")) wave.spill.draw_head = static_cast<std::int32_t>(a.num("ws.draw_head", 0));
        if (a.kv.count("ws.stream")) wave.spill.stream = static_cast<std::int32_t>(a.num("ws.stream", 0));
        if (a.kv.count("ws.launch_min")) wave.spill.launch_min = static_cast<std::int32_t>(a.num("ws.launch_min", 0));
        if (a.kv.count("ws.launch_budget")) wave.spill.launch_budget = static_cast<std::int32_t>(a.num("ws.launch_budget", 0));
        if (a.kv.count("ws.launch_speed")) wave.spill.launch_speed = static_cast<std::int32_t>(a.num("ws.launch_speed", 0));
        if (a.kv.count("ws.stream_share")) wave.spill.stream_share = static_cast<std::int32_t>(a.num("ws.stream_share", 0));
        if (a.kv.count("ws.catch_falling")) wave.spill.catch_falling = static_cast<std::int32_t>(a.num("ws.catch_falling", 0));
        if (a.kv.count("ws.stream_draw")) wave.spill.stream_draw = static_cast<std::int32_t>(a.num("ws.stream_draw", 0));
        if (a.kv.count("ws.sheet_rate")) wave.spill.sheet_rate = static_cast<std::int32_t>(a.num("ws.sheet_rate", 0));
        if (a.kv.count("ws.coyote_ticks")) wave.spill.coyote_ticks = static_cast<std::int32_t>(a.num("ws.coyote_ticks", 0));
        if (a.kv.count("ws.full_face")) wave.spill.full_face = static_cast<std::int32_t>(a.num("ws.full_face", 0));
    }
#ifndef PF_RENAISSANCE_BASELINE
    if (variant == "bulk") { cfg.wave_flow.enabled = true; cfg.bulk_pressure_pockets = true; }
    if (variant == "b2") {
        cfg.pressure_bulk_transport = true;
        cfg.pressure_bulk_ballistic_pour = static_cast<std::uint8_t>(a.num("pour", 0));
        cfg.pressure_bulk_inertia = a.num("inertia", 0) != 0;
        if (a.num("massbits", 8) != 8)
            cfg.water_experiment_policy = WaterExperimentPolicy(static_cast<std::uint8_t>(a.num("massbits", 8)));
    }
#endif
    if (variant != "fm" && variant != "wave" && variant != "wavegame" && variant != "wavefast" && variant != "wavebalanced" && variant != "wavebalanced256") {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = 3;
        request[22] = (variant == "bulk" || variant == "b2") ? 2 : std::stoi(variant);
        const auto family_count_at = request.size() - 2U;
        request[family_count_at] = 1;
        request.insert(request.begin() + static_cast<std::ptrdiff_t>(family_count_at) + 1,
                       {3, 1, 2, (a.num("gas", 0) != 0 || variant == "bulk") ? 1 : 0, 32});
        const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
        require(decoded.accepted(), "pressure policy refused");
        cfg.liquid_solver_policy = *decoded.policy;
    }
    return cfg;
}

// Untimed diagnostics. Visible grid mass is a spatial proxy, not the full
// conserved ledger; overfill and ballistic quantity are reported separately.
void hydro_sample(const World& world, const Scene& scene, long long tick) {
    std::uint64_t mass = 0, mx = 0, my = 0, mxx = 0, myy = 0, upper = 0, left = 0, probe_mass = 0;
    std::uint64_t right_of_source = 0, below_source = 0, boundary_mass = 0;
    const auto& p = scene.probe;
    int minx = scene.width, maxx = -1, miny = scene.height, maxy = -1;
    for (int y = 0; y < scene.height; ++y) for (int x = 0; x < scene.width; ++x) {
        if (world.get(x,y) != kWater) continue;
        const auto q = static_cast<std::uint64_t>(world.liquid_mass(x,y));
        if (!q) continue;
        mass += q; mx += q * static_cast<std::uint64_t>(x); my += q * static_cast<std::uint64_t>(y);
        mxx += q * static_cast<std::uint64_t>(x) * static_cast<std::uint64_t>(x);
        myy += q * static_cast<std::uint64_t>(y) * static_cast<std::uint64_t>(y);
        if (x >= p[0] + p[2]) right_of_source += q;
        if (y >= p[1] + p[3]) below_source += q;
        if (x == 0 || y == 0 || x == scene.width-1 || y == scene.height-1) boundary_mass += q;
        if (y < scene.height / 2) upper += q;
        if (x < scene.width / 2) left += q;
        if (x >= p[0] && x < p[0] + p[2] && y >= p[1] && y < p[1] + p[3]) probe_mass += q;
        minx = std::min(minx,x); maxx = std::max(maxx,x);
        miny = std::min(miny,y); maxy = std::max(maxy,y);
    }
    const auto q = world.quantity_ledger();
    std::uint64_t produced = q.baseline_water, consumed = 0;
    for (const auto& flow : q.kinds) { produced += flow.produced; consumed += flow.consumed; }
    require(produced >= consumed && q.water_visible + q.water_overfill + q.water_ballistic == produced - consumed,
            "hydro quantity ledger did not close at tick " + std::to_string(tick));
    std::vector<BallisticParcel> parcels(world.ballistic_parcel_count());
    require(world.copy_ballistic_parcels(parcels) == parcels.size(), "parcel snapshot incomplete");
    double max_abs_vx = 0.0, max_abs_vy = 0.0;
    for (const auto& parcel : parcels) {
        max_abs_vx = std::max(max_abs_vx, std::abs(static_cast<double>(parcel.vx)) / BallisticWaterConfig::kQ);
        max_abs_vy = std::max(max_abs_vy, std::abs(static_cast<double>(parcel.vy)) / BallisticWaterConfig::kQ);
    }
    const double cx = mass ? static_cast<double>(mx)/mass : 0.0;
    const double cy = mass ? static_cast<double>(my)/mass : 0.0;
    const double spread_x = mass ? std::sqrt(std::max(0.0, static_cast<double>(mxx)/mass - cx*cx)) : 0.0;
    const double spread_y = mass ? std::sqrt(std::max(0.0, static_cast<double>(myy)/mass - cy*cy)) : 0.0;
    std::cout << "HYDRO tick=" << tick << " grid_mass=" << mass << " upper_mass=" << upper << " left_mass=" << left
              << " probe_mass=" << probe_mass << " max_abs_vx=" << max_abs_vx << " max_abs_vy=" << max_abs_vy
              << " spread_x=" << spread_x << " spread_y=" << spread_y
              << " right_of_source_mass=" << right_of_source << " below_source_mass=" << below_source
              << " boundary_grid_mass=" << boundary_mass
              << " cx=" << (mass ? static_cast<double>(mx)/mass : -1.0) << " cy=" << (mass ? static_cast<double>(my)/mass : -1.0)
              << " width=" << (mass ? maxx-minx+1 : 0) << " height=" << (mass ? maxy-miny+1 : 0)
              << " visible=" << q.water_visible << " overfill=" << q.water_overfill << " ballistic=" << q.water_ballistic
              << " parcels=" << world.ballistic_parcel_count() << " produced=" << produced << " consumed=" << consumed << '\n';
}

double pct(std::vector<double> v, double p) {
    if (v.empty()) return 0;
    std::sort(v.begin(), v.end());
    const auto i = static_cast<std::size_t>(std::min<double>(static_cast<double>(v.size() - 1), std::ceil(p * static_cast<double>(v.size())) - 1));
    return v[i];
}

std::uint64_t gas_digest(const World& w) {
    Fnv f;
    const auto gas = w.gas_compartments();
    f.add(gas.size());
    for (const auto& c : gas) {
        f.add(c.id); f.add(c.generation); f.add(c.amount); f.add(c.volume);
        f.add(static_cast<std::uint64_t>(c.anchor_x)); f.add(static_cast<std::uint64_t>(c.anchor_y)); f.add(c.revision);
        f.add(static_cast<std::uint64_t>(c.gauge));
    }
    return f.v;
}
} // namespace

int main(int argc, char** argv) {
    try {
        require(argc >= 2, "usage: pf_renaissance_bench SCENE [key=value ...]");
        const std::string name = argv[1];
        Args a;
        for (int i = 2; i < argc; ++i) {
            const std::string s = argv[i];
            const auto eq = s.find('=');
            require(eq != std::string::npos, "bad argument " + s);
            a.kv[s.substr(0, eq)] = s.substr(eq + 1);
        }
        const bool file_scene = name.find("canvas") != std::string::npos || name.find("-lab") != std::string::npos;
        Scene scene = file_scene ? load_canvas(a.get("data", "native/bench/data/pf_renaissance") + "/" + name + ".txt")
                                 : synthetic(name, static_cast<int>(a.num("w", 1024)), static_cast<int>(a.num("h", 1024)));
        if (file_scene && name == "my-canvas") scene.edit = {333, 236};
        if (file_scene && name == "stress-canvas") scene.edit = {1600, 900};
        if (file_scene && name == "reservoir-lab") scene.edit = {58, 240};
        if (file_scene && name == "bench-canvas") scene.edit = {512, 470};
        if (a.kv.count("probe_x") || a.kv.count("probe_y") || a.kv.count("probe_w") || a.kv.count("probe_h")) {
            const auto x = a.num("probe_x", -1), y = a.num("probe_y", -1);
            const auto w = a.num("probe_w", -1), h = a.num("probe_h", -1);
            require(x >= 0 && y >= 0 && x < scene.width && y < scene.height &&
                    w > 0 && h > 0 && w <= scene.width-x && h <= scene.height-y, "invalid hydro probe rectangle");
            scene.probe = {static_cast<int>(x),static_cast<int>(y),static_cast<int>(w),static_cast<int>(h)};
        }
        // Native-only magnified authored start, preserving material proportions and probe.
        // Never enlarge the interactive Workbench's admitted extent.
        const auto scale = a.num("scale", 1);
        require(scale == 1 || scale == 2, "scale outside 1..2");
        if (scale == 2) {
            require(scene.width <= 2048 && scene.height <= 2048, "scale base extent too large");
            scene.width *= 2; scene.height *= 2;
            for (auto& r : scene.rects) for (int i = 0; i < 4; ++i) r[static_cast<std::size_t>(i)] *= 2;
            for (auto& actor : scene.actors) { actor.first *= 2; actor.second *= 2; }
            if (scene.edit.first >= 0) { scene.edit.first *= 2; scene.edit.second *= 2; }
            for (auto& value : scene.probe) value *= 2;
        }
        const auto cfg = make_config(a, scene.width, scene.height);
        World world(cfg);
        if (a.num("campaign", 0) != 0) {
            const auto& actual = world.config();
            const auto& w = actual.wave_flow;
            std::cout << "CONFIG wave=" << w.enabled << " rounds=" << static_cast<int>(w.substeps)
                      << " coast=" << w.coast << " spill=" << w.spill.enabled
                      << " speed=" << w.spill.launch_speed << " budget=" << w.spill.launch_budget
                      << " pressure=" << world.pressure_flow_enabled() << " bulk=" << actual.pressure_bulk_transport
                      << " pour=" << static_cast<int>(actual.pressure_bulk_ballistic_pour) << " inertia=" << actual.pressure_bulk_inertia
                      << " ballistic=" << actual.ballistic_water.enabled << " capacity=" << actual.ballistic_water.capacity
                      << " face=" << actual.ballistic_water.face_release << '\n';
        }
        const RectI64 extent{0, 0, scene.width, scene.height};
        world.reserve_region(extent);
        for (const auto& r : scene.rects)
            for (int y = r[1]; y < r[1] + r[3]; ++y)
                for (int x = r[0]; x < r[0] + r[2]; ++x)
                    world.set(x, y, static_cast<Material>(r[4]));
        world.configure_transient_obstacles(extent, true);
        world.set_simulation_region(extent);
        const bool bodies = a.num("bodies", 0) != 0, edits = a.num("edits", 0) != 0, camera = a.num("camera", 0) != 0;
        const bool rain = name == "rain";
        const auto ticks = a.num("ticks", 600), warmup = a.num("warmup", 60), verify = a.num("verify", 0);
        std::ofstream csv;
        if (a.kv.count("csv")) {
            csv.open(a.get("csv", ""));
            csv << "tick,ns,prep_ns,gas_ns,head_ns,visited,moved,active_chunks,active_blocks,workers\n";
        }
        std::vector<double> samples, prep, gas, head;
        Fnv stream;
        std::uint64_t lcg = 0x9E3779B97F4A7C15ULL;
        const auto total = warmup + ticks;
        const auto hydro = a.num("hydro", 0);
        require(hydro >= 0, "hydro sample interval must be nonnegative");
        if (hydro > 0) hydro_sample(world, scene, 0);
        const auto wall_start = Clock::now();
        double measured_wall = 0;
        for (long long t = 1; t <= total; ++t) {
            // ---- untimed host inputs at the tick boundary ----
            if (camera) {
                const int span = std::max(1, scene.width - 960);
                const int step = static_cast<int>(t % 240);
                const int off = (step <= 120 ? step : 240 - step) * span / 120;
                world.set_simulation_region(RectI64{off, 0, std::min(960, scene.width), scene.height});
            }
            if (bodies) {
                world.clear_transient_obstacles();
                std::uint16_t id = 1;
                for (const auto& [ax, ay] : scene.actors) {
                    const int y = std::min(scene.height - 40, ay + static_cast<int>(std::min<long long>(t, 2000)) * 2);
                    const int x = std::clamp(ax + static_cast<int>(40.0 * std::sin(static_cast<double>(t) * 0.03 + id)), 12, scene.width - 12);
                    for (int dy = -12; dy <= 12; ++dy)
                        for (int dx = -7; dx <= 7; ++dx)
                            (void)world.set_transient_obstacle(x + dx, y + dy, id);
                    if (++id > 8) break;
                }
            }
            if (edits && scene.edit.first >= 0 && t % 32 == 0) {
                const auto m = (t / 32) % 2 == 0 ? kWall : kEmpty;
                for (int dy = -5; dy <= 5; ++dy)
                    for (int dx = -5; dx <= 5; ++dx)
                        if (dx * dx + dy * dy <= 25) world.set(scene.edit.first + dx, scene.edit.second + dy, m);
            }
            if (rain) {
                for (int k = 0; k < 24; ++k) {
                    lcg = lcg * 6364136223846793005ULL + 1442695040888963407ULL;
                    const auto x = static_cast<std::int64_t>(8 + (lcg >> 33) % static_cast<std::uint64_t>(scene.width - 16));
                    if (world.get(x, 40) == kEmpty) world.set(x, 40, kWater);
                }
            }
            const auto before = world.pressure_flow_enabled() ? world.pressure_optimization_snapshot().counters : PressureOptimizationCounters{};
            const auto t0 = Clock::now();
            const auto stats = world.tick();
            const auto t1 = Clock::now();
            require(!world.has_failed(), "World failed at tick " + std::to_string(t));
            const auto after = world.pressure_flow_enabled() ? world.pressure_optimization_snapshot().counters : PressureOptimizationCounters{};
            const double ns = static_cast<double>(std::chrono::duration_cast<std::chrono::nanoseconds>(t1 - t0).count());
            const double p = static_cast<double>(after.preparation_nanoseconds - before.preparation_nanoseconds);
            const double g = static_cast<double>(after.gas_nanoseconds - before.gas_nanoseconds);
            const double hd = static_cast<double>(after.head_nanoseconds - before.head_nanoseconds);
            if (t > warmup) {
                samples.push_back(ns); prep.push_back(p); gas.push_back(g); head.push_back(hd);
                measured_wall += ns;
            }
            if (csv.is_open())
                csv << t << ',' << static_cast<std::uint64_t>(ns) << ',' << static_cast<std::uint64_t>(p) << ','
                    << static_cast<std::uint64_t>(g) << ',' << static_cast<std::uint64_t>(hd) << ',' << stats.visited_cells << ','
                    << stats.moved_cells << ',' << stats.active_chunks_after << ',' << stats.active_blocks_after << ','
                    << stats.worker_threads_observed << '\n';
            if (a.kv.count("framedir") && t % static_cast<int>(a.num("frameevery", 15)) == 0 &&
                t >= a.num("framefrom", 0) && t <= a.num("frameto", 1LL << 40)) {
                // framedir=DIR frameevery=N: PGM per N ticks (0 Empty, 1 solid,
                // 2..255 Water mass) plus in-flight Ballistic Water positions.
                const auto maximum = static_cast<int>(cfg.water_experiment_policy.maximum());
                std::vector<unsigned char> g(static_cast<std::size_t>(scene.width) * static_cast<std::size_t>(scene.height), 0);
                for (int y = 0; y < scene.height; ++y)
                    for (int x = 0; x < scene.width; ++x) {
                        const auto m = world.get(x, y);
                        g[static_cast<std::size_t>(y) * static_cast<std::size_t>(scene.width) + static_cast<std::size_t>(x)] =
                            m == kEmpty ? 0 : m == kWater ? static_cast<unsigned char>(2 + 253 * std::min<int>(world.liquid_mass(x, y), maximum) / maximum) : 1;
                    }
                char name[64];
                std::snprintf(name, sizeof name, "/native_%04d", static_cast<int>(t));
                std::ofstream img(a.get("framedir", "") + name + ".pgm", std::ios::binary);
                img << "P5\n" << scene.width << ' ' << scene.height << "\n255\n";
                img.write(reinterpret_cast<const char*>(g.data()), static_cast<std::streamsize>(g.size()));
                std::vector<BallisticParcel> parcels(world.ballistic_parcel_count());
                (void)world.copy_ballistic_parcels(parcels);
                std::ofstream pp(a.get("framedir", "") + name + ".parcels");
                for (const auto& parcel : parcels) {
                    pp << static_cast<double>(parcel.x) / BallisticWaterConfig::kQ << ' ' << static_cast<double>(parcel.y) / BallisticWaterConfig::kQ
                       << ' ' << parcel.quantity;
                    if (a.num("parcelvel", 0) != 0)
                        pp << ' ' << static_cast<double>(parcel.vx) / BallisticWaterConfig::kQ << ' '
                           << static_cast<double>(parcel.vy) / BallisticWaterConfig::kQ;
                    pp << '\n';
                }
            }
            if (hydro > 0 && (t % hydro == 0 || t == total)) hydro_sample(world, scene, t);
            if ((verify > 0 && t % verify == 0) || t == total) {
                const auto h = world.physical_state_hash();
                stream.add(h);
                if (world.pressure_flow_enabled()) {
                    stream.add(gas_digest(world));
                    const auto g = world.gas_ledger();
                    require(g.amount_live + g.vented + g.collapsed == g.created + g.absorbed, "gas ledger did not close");
                }
                const auto q = world.quantity_ledger();
                std::uint64_t produced = q.baseline_water, consumed = 0;
                for (const auto& flow : q.kinds) { produced += flow.produced; consumed += flow.consumed; }
                require(produced >= consumed && q.water_visible + q.water_overfill + q.water_ballistic == produced - consumed,
                        "Water quantity ledger did not close at tick " + std::to_string(t));
                if (verify > 0) std::cerr << "CHECK tick=" << t << " hash=" << hex(h) << " visible=" << q.water_visible
                                          << " overfill=" << q.water_overfill << " ballistic=" << q.water_ballistic << '\n';
            }
        }
        const auto wall = std::chrono::duration<double>(Clock::now() - wall_start).count();
        const auto ms = [](double v) { return v / 1e6; };
        double mean = 0, mp = 0, mg = 0, mh = 0;
        for (std::size_t i = 0; i < samples.size(); ++i) { mean += samples[i]; mp += prep[i]; mg += gas[i]; mh += head[i]; }
        const auto n = static_cast<double>(std::max<std::size_t>(1, samples.size()));
        std::cout << std::fixed << std::setprecision(3)
                  << "RESULT scene=" << name << " w=" << scene.width << " h=" << scene.height
                  << " workers=" << cfg.worker_threads << " variant=" << a.get("variant", "2") << " gas=" << a.num("gas", 0)
                  << " bodies=" << bodies << " edits=" << edits << " camera=" << camera << " fine=" << a.num("fine", 0) << " gascad=" << a.num("gascad", 1) << " atm=" << a.num("atm", 16384) << " recheck=" << a.num("recheck", 0)
                  << " ticks=" << ticks
                  << " mean_ms=" << ms(mean / n) << " p50_ms=" << ms(pct(samples, 0.5)) << " p95_ms=" << ms(pct(samples, 0.95))
                  << " p99_ms=" << ms(pct(samples, 0.99)) << " max_ms=" << ms(pct(samples, 1.0))
                  << " prep_ms=" << ms(mp / n) << " gas_ms=" << ms(mg / n) << " head_ms=" << ms(mh / n)
                  << " kernel_ms=" << ms((mean - mp) / n)
                  << " tps=" << (measured_wall > 0 ? static_cast<double>(samples.size()) / (measured_wall / 1e9) : 0)
                  << " wall_s=" << wall << " stream=" << hex(stream.v)
                  << " final_hash=" << hex(world.physical_state_hash()) << '\n';
        if (a.num("ledger", 0) != 0) {
            const auto l = world.ballistic_water_snapshot().ledger;
            std::cout << "LEDGER launched=" << l.launched_parcels << " deposited=" << l.deposited_parcels
                      << " writes=" << l.deposit_writes << " column=" << l.column_deposits << " deferred=" << l.deferred_deposits
                      << " forced=" << l.forced_deposits << " refused=" << l.refused_launches << " entries=" << l.surface_entries
                      << " terrain=" << l.terrain_contacts << '\n';
        }
        if (a.kv.count("dump")) {
            // Binary PPM of the final cells: Water shaded by mass, walls grey.
            // In-flight Ballistic Water is drawn pale over the cells.
            std::vector<unsigned char> pixels(static_cast<std::size_t>(scene.width) * static_cast<std::size_t>(scene.height) * 3U);
            const auto maximum = static_cast<int>(cfg.water_experiment_policy.maximum());
            for (int y = 0; y < scene.height; ++y)
                for (int x = 0; x < scene.width; ++x) {
                    const auto m = world.get(x, y);
                    unsigned char px[3] = {10, 12, 20};
                    if (m == kWater) {
                        const int mass = std::min<int>(world.liquid_mass(x, y), maximum);
                        const int shade = 40 + 215 * mass / maximum;
                        px[0] = static_cast<unsigned char>(shade / 5); px[1] = static_cast<unsigned char>(shade / 2);
                        px[2] = static_cast<unsigned char>(shade);
                    } else if (m != kEmpty) { px[0] = px[1] = px[2] = 110; }
                    else if (a.num("gasdump", 0) != 0) {
                        // gasdump=1: Empty cells in a trapped gas pocket in red.
                        const auto g = world.pressure_cell(x, y).gas;
                        if (g != 0U && g != kAtmosphereLabel && g != kVacuumLabel) { px[0] = 255; px[1] = 40; px[2] = 40; }
                    }
                    std::copy(px, px + 3, pixels.begin() + (static_cast<std::ptrdiff_t>(y) * scene.width + x) * 3);
                }
            std::vector<BallisticParcel> parcels(world.ballistic_parcel_count());
            (void)world.copy_ballistic_parcels(parcels);
            for (const auto& parcel : parcels) {
                const auto px = static_cast<int>(parcel.x / BallisticWaterConfig::kQ), py = static_cast<int>(parcel.y / BallisticWaterConfig::kQ);
                if (px < 0 || py < 0 || px >= scene.width || py >= scene.height) continue;
                auto* p = &pixels[(static_cast<std::size_t>(py) * static_cast<std::size_t>(scene.width) + static_cast<std::size_t>(px)) * 3U];
                p[0] = 170; p[1] = 220; p[2] = 255;
            }
            std::ofstream img(a.get("dump", ""), std::ios::binary);
            img << "P6" << '\n' << scene.width << ' ' << scene.height << '\n' << 255 << '\n';
            img.write(reinterpret_cast<const char*>(pixels.data()), static_cast<std::streamsize>(pixels.size()));
        }
        if (a.kv.count("rowdump")) {
            // rowdump=y:x0:x1 prints material/mass/overfill/flow along one row.
            int ry = 0, rx0 = 0, rx1 = 0;
            require(std::sscanf(a.get("rowdump", "").c_str(), "%d:%d:%d", &ry, &rx0, &rx1) == 3, "rowdump=y:x0:x1");
            for (int x = rx0; x <= rx1; ++x) {
                const auto m = world.get(x, ry);
                const auto p = world.pressure_cell(x, ry);
                std::cout << x << ':' << (m == kWater ? "W" : m == kEmpty ? "E" : "#") << world.liquid_mass(x, ry) << '/'
                          << p.overfill << '/' << p.flow << ' ';
            }
            std::cout << '\n';
        }
        if (a.num("ostat", 0) != 0 && world.pressure_flow_enabled()) {
            // Where overfill sits: by what is directly above the cell.
            const auto maximum = static_cast<std::int64_t>(cfg.water_experiment_policy.maximum());
            std::int64_t sum[4] = {0, 0, 0, 0}, cells[4] = {0, 0, 0, 0};
            for (int y = 1; y < scene.height; ++y)
                for (int x = 0; x < scene.width; ++x) {
                    if (world.get(x, y) != kWater) continue;
                    const auto o = static_cast<std::int64_t>(world.pressure_cell(x, y).overfill);
                    if (o == 0) continue;
                    const auto up = world.get(x, y - 1);
                    const int k = up == kEmpty ? 0 : up != kWater ? 1 : world.liquid_mass(x, y - 1) < maximum ? 2 : 3;
                    sum[k] += o; ++cells[k];
                }
            {
                auto gas = world.gas_compartments();
                std::sort(gas.begin(), gas.end(), [](const auto& l, const auto& r) { return l.volume > r.volume; });
                std::cout << "GSTAT compartments=" << gas.size();
                for (std::size_t i = 0; i < gas.size() && i < 4; ++i)
                    std::cout << " [vol=" << gas[i].volume << " amount=" << gas[i].amount << " gauge=" << gas[i].gauge << ']';
                std::cout << '\n';
            }
            const auto b = world.ballistic_water_snapshot().ledger;
            std::cout << "BSTAT launched=" << b.launched_quantity << '/' << b.launched_parcels << " face=" << b.face_releases
                      << " injected=" << b.injected_parcels << " refused=" << b.refused_launches << '\n';
            std::int64_t notches = 0;
            for (int y = 1; y + 1 < scene.height; ++y)
                for (int x = 1; x + 1 < scene.width; ++x)
                    if (world.get(x, y) == kEmpty && world.get(x - 1, y) == kWater && world.get(x + 1, y) == kWater &&
                        world.get(x, y + 1) == kWater) ++notches;
            std::cout << "NSTAT notches=" << notches << '\n';
            std::cout << "OSTAT above_empty=" << sum[0] << '/' << cells[0] << " above_solid=" << sum[1] << '/' << cells[1]
                      << " above_partial=" << sum[2] << '/' << cells[2] << " above_full=" << sum[3] << '/' << cells[3] << '\n';
        }
        if (scene.probe[2] > 0) {
            // Mean fill of the probe region in full-cell units (maximum per cell).
            const auto quantity = world.water_quantity(RectI64{scene.probe[0], scene.probe[1], scene.probe[2], scene.probe[3]});
            const auto maximum = static_cast<double>(cfg.water_experiment_policy.maximum());
            std::cout << "PROBE water_cells=" << static_cast<double>(quantity) / maximum
                      << " capacity_cells=" << scene.probe[2] * scene.probe[3] << '\n';
        }
        if (world.pressure_flow_enabled()) {
            const auto snap = world.pressure_optimization_snapshot();
            const auto& c = snap.counters;
            std::cout << "COUNTERS status=" << static_cast<int>(snap.status) << " budget=" << snap.head_repair_cell_budget
                      << " fallbacks=" << c.reference_fallbacks << " fallback_cells=" << c.fallback_resident_cells
                      << " cols=" << c.columns_recomputed << " rows=" << c.rows_recomputed
                      << " base_w=" << c.base_cells_written << " final_w=" << c.final_cells_written
                      << " wake_scan=" << snap.wake_segments_scanned << " wake_skip=" << snap.wake_segments_skipped
                      << " wake_resets=" << snap.wake_resets << " index_rebuilds=" << c.index_rebuilds
                      << " gas_ref=" << c.gas_reference_passes << " gas_reuse=" << c.gas_reuses
                      << " water_calls=" << c.water_material_calls << " cert_saved=" << c.certificate_saved_calls << '\n';
            const auto ledger = world.gas_ledger();
            const auto comps = world.gas_compartments();
            std::uint64_t pocket_volume = 0;
            for (const auto& comp : comps) pocket_volume += comp.volume;
            std::cout << "GASSTATE compartments=" << comps.size() << " pocket_volume=" << pocket_volume
                      << " live=" << ledger.amount_live << " created=" << ledger.created << " vented=" << ledger.vented
                      << " collapsed=" << ledger.collapsed << " absorbed=" << ledger.absorbed
                      << " water=" << world.water_quantity(RectI64{0, 0, scene.width, scene.height}) << '\n';
            std::cout << "GAS seed_cells=" << c.gas_seed_cells << " seed_probes=" << c.gas_seed_probes
                      << " bfs_cells=" << c.gas_bfs_cells << " bfs_probes=" << c.gas_bfs_probes << " bfs_nodes=" << c.gas_bfs_nodes
                      << " member_validations=" << c.gas_member_validations << " member_stamps=" << c.gas_member_stamps
                      << " component_reuses=" << c.gas_component_reuses << " cache_build_cells=" << c.gas_cache_build_cells
                      << " proof_checks=" << c.gas_component_proof_checks << " member_builds=" << c.gas_member_builds
                      << " relabel=" << c.gas_relabel_cells << " identity_nodes=" << c.gas_identity_nodes
                      << " stamp_clear=" << c.gas_stamp_clear_cells << " invalidation_pairs=" << c.gas_invalidation_pairs
                      << " fallbacks=" << c.gas_capacity_fallbacks << "/" << c.gas_budget_fallbacks << "/" << c.gas_restart_fallbacks << '\n';
        }
    } catch (const std::exception& e) {
        std::cerr << "PF_RENAISSANCE_BENCH_FAIL " << e.what() << '\n';
        return 1;
    }
}
