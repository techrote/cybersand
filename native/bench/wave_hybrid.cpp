// WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015) matched comparison apparatus.
// Runs one synthetic fixture on the real native World for one Water law and
// reports drawdown, section flow, surface serration, wave and timing metrics.
// Not part of engine builds.
//
// usage: wave_hybrid SCENE variant=V [key=value ...]
//   SCENE   lip | tank | plug | wedge | ramp | vessels | lab006 | canvas | showcase
//           showcase: the 1024x1024 Water Lab "Wave Hybrid showcase" (exact
//           authored edits of setup-wave-hybrid-eval.json); mirror=1 flips it in x.
//           Writes showcase=PATH (per-sample regions) and holeflow=PATH (per tick).
//   variant raw | game | game_norel | fast | fast_norel | in | pf | fm | hyb | hyb_*
//   keys    ticks=N every=N workers=N depth=N csv=PATH profile=PATH frames=PREFIX
//           frameevery=N open=T (tick the gate/plug opens) hash=1
//           w.FIELD=N / ws.FIELD=N / h.FIELD=N override Wave, spill and hybrid fields
//           (h.slot=N: DISCHARGE-005 drain slot)
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <map>
#include <memory>
#include <span>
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
struct Scene {
    int width = 0, height = 0;
    std::vector<Rect> rects;
    std::vector<Rect> gate;      // removed at tick `open`
    int lip = -1, ledge = -1;    // lip column (first open column) and ledge top row
    int bed_left = 0;            // first water column on the ledge
    int probe_a = -1, probe_b = -1; // wave probes (tank) / chamber split (vessels)
    int floor = -1;              // flat floor row for profiles
};

Scene make_scene(const std::string& name) {
    Scene s;
    const auto W = Material::Wall, Wt = Material::Water;
    if (name == "lip") {
        // Finite reservoir on a ledge with an abrupt drop; a removable side
        // wall at the lip. Optional gentle bed bumps (bumps=1).
        s.width = 640; s.height = 480; s.ledge = 220; s.lip = 320; s.bed_left = 4;
        const int depth = static_cast<int>(num("depth", 96));
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.height - 8, s.width, 8, W});
        s.rects.push_back({0, s.ledge, s.lip, s.height - s.ledge, W}); // solid under the ledge
        if (num("bumps", 0) != 0)
            for (int x = 40; x < s.lip - 8; x += 56) s.rects.push_back({x, s.ledge - 1, 12, 1, W});
        s.rects.push_back({4, s.ledge - depth, s.lip - 4, depth, Wt});
        s.gate.push_back({s.lip, s.ledge - depth - 16, 2, depth + 16, W});
        s.floor = s.ledge;
    } else if (name == "tank") {
        // Closed returning-wave tank: level pool plus a raised block at one end.
        s.width = 392; s.height = 160; s.floor = 152;
        const int depth = static_cast<int>(num("depth", 48)), bump = static_cast<int>(num("bump", 8));
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.floor, s.width, s.height - s.floor, W});
        s.rects.push_back({4, s.floor - depth, s.width - 8, depth, Wt});
        s.rects.push_back({4, s.floor - depth - bump, 32, bump, Wt});
        s.probe_a = 4 + 96; s.probe_b = s.width - 4 - 16;
        s.bed_left = 4; s.lip = s.width - 4;
    } else if (name == "plug") {
        // Plughole: a deep tank on a floor with a 4-cell drain into a basin.
        s.width = 256; s.height = 480; s.ledge = 200; s.floor = 200;
        const int depth = static_cast<int>(num("depth", 96));
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.height - 8, s.width, 8, W});
        s.rects.push_back({0, s.ledge, s.width / 2 - 2, 4, W});
        s.rects.push_back({s.width / 2 + 2, s.ledge, s.width / 2 - 2, 4, W});
        s.rects.push_back({4, s.ledge - depth, s.width - 8, depth, Wt});
        s.gate.push_back({s.width / 2 - 2, s.ledge, 4, 4, W});
        s.bed_left = 4; s.lip = s.width - 4;
    } else if (name == "wedge") {
        // Inclined free surface over a flat bed: a wedge released in a long tank.
        s.width = 640; s.height = 160; s.floor = 152;
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.floor, s.width, s.height - s.floor, W});
        const int top = static_cast<int>(num("depth", 64)), run = 256;
        for (int x = 4; x < 4 + run; ++x) {
            const int hgt = top * (4 + run - x) / run;
            if (hgt > 0) s.rects.push_back({x, s.floor - hgt, 1, hgt, Wt});
        }
        s.bed_left = 4; s.lip = s.width - 4;
    } else if (name == "ramp") {
        // Level surface over a ramp bed: must stay quiet.
        s.width = 392; s.height = 200; s.floor = 192;
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.floor, s.width, s.height - s.floor, W});
        for (int x = 4; x < s.width - 4; ++x) {
            const int bed = (x - 4) / 4; // rises 1 per 4 columns
            if (bed > 0) s.rects.push_back({x, s.floor - bed, 1, bed, W});
            const int surface = s.floor - 110;
            if (s.floor - bed > surface) s.rects.push_back({x, surface, 1, s.floor - bed - surface, Wt});
        }
        s.bed_left = 4; s.lip = s.width - 4;
    } else if (name == "vessels") {
        // Communicating vessels through a submerged bottom channel.
        s.width = 200; s.height = 300; s.floor = 292;
        s.rects.push_back({0, 0, 4, s.height, W});
        s.rects.push_back({s.width - 4, 0, 4, s.height, W});
        s.rects.push_back({0, s.floor, s.width, s.height - s.floor, W});
        s.rects.push_back({98, 16, 4, s.floor - 16 - 8, W}); // divider, 8-high channel under it
        s.rects.push_back({4, s.floor - 200, 94, 200, Wt});
        s.rects.push_back({102, s.floor - 40, 94, 40, Wt});
        s.probe_a = 98;
        s.bed_left = 4; s.lip = s.width - 4;
    } else if (name == "lab006") {
        // Water Lab "lip-006" (workbench_water_renaissance_scenes.gd), exact edits.
        s.width = 512; s.height = 512; s.ledge = 224; s.lip = 248; s.bed_left = 8; s.floor = 224;
        for (const auto& e : std::vector<std::array<int, 5>>{{0,504,512,8,58},{0,0,8,504,58},{504,0,8,504,58},{8,224,240,8,58},
                                                             {8,64,200,160,3},{240,360,160,8,58},{8,456,496,48,3}})
            s.rects.push_back({e[0], e[1], e[2], e[3], static_cast<Material>(e[4])});
    } else if (name == "showcase") {
        // DISCHARGE-005: godot/fixtures/water_fidelity/setup-wave-hybrid-eval.json edits, in order.
        s.width = 1024; s.height = 1024; s.ledge = 420; s.lip = 400; s.bed_left = 8; s.floor = 420;
        const bool mirror = num("mirror", 0) != 0;
        for (const auto& e : std::vector<std::array<int, 5>>{
                 {0,0,1024,8,58},{0,1016,1024,8,58},{0,0,8,1024,58},{1016,0,8,1024,58},{8,960,1008,56,3},
                 {8,420,392,8,58},{8,250,392,170,3},{560,96,448,8,58},{560,296,448,8,58},{560,96,8,208,58},
                 {1000,96,8,208,58},{568,216,432,80,3},{568,180,60,36,3},{560,460,8,168,58},{800,460,8,168,58},
                 {560,620,118,8,58},{682,620,126,8,58},{568,500,232,120,3},{600,880,408,8,58},{1000,740,8,140,58},
                 {860,760,140,120,3},{852,730,8,150,58}})
            s.rects.push_back({mirror ? 1024 - e[0] - e[2] : e[0], e[1], e[2], e[3], static_cast<Material>(e[4])});
        if (mirror) { s.bed_left = 624; s.lip = 1016; }
    } else if (name == "canvas") {
        // Authored Workbench canvas (width height, then x y w h material rows).
        // Drainage is reported for the upper half of the canvas.
        std::ifstream in(str("file", "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"));
        require(static_cast<bool>(in >> s.width >> s.height), "canvas header");
        int x = 0, y = 0, w = 0, h = 0, m = 0;
        while (in >> x >> y >> w >> h >> m) s.rects.push_back({x, y, w, h, static_cast<Material>(m)});
        s.ledge = s.height / 2;
    } else {
        throw std::runtime_error("unknown scene " + name);
    }
    return s;
}

LiquidSolverPolicy policy_for(const std::string& variant) {
    auto request = LiquidSolverPolicy::default_request();
    if (variant.rfind("in", 0) == 0) {
        request[21] = 4;
        request[request.size() - 2U] = 1;
        request.insert(request.end() - 1, {4, 2, 1, static_cast<std::int32_t>(num("in_damping", 1))});
    } else if (variant.rfind("pf", 0) == 0) {
        request[21] = 3;
        request[22] = static_cast<std::int32_t>(num("pf_variant", variant == "pf" ? 0 : 2));
        const auto family_count_at = request.size() - 2U;
        request[family_count_at] = 1;
        request.insert(request.begin() + static_cast<std::ptrdiff_t>(family_count_at) + 1,
                       {3, 1, 2, static_cast<std::int32_t>(num("gas", 0)), 32});
    } else {
        request[21] = 1;
        request[22] = 0;
    }
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    require(decoded.accepted(), "policy refused: " + decoded.refusal.message());
    return *decoded.policy;
}

void gameplay(WaveFlowConfig& wave) {
    // Mirrors select_gameplay_water (pf_renaissance_bench `wavegame`).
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
    X(flux_smoothing) X(floor_gain)
#define SPILL_FIELDS(X) X(fall) X(share_shift) X(draw) X(deep_draw) X(draw_head) X(stream) X(launch_min) \
    X(launch_budget) X(launch_speed) X(stream_share) X(catch_falling) X(stream_draw) X(sheet_rate) \
    X(coyote_ticks) X(full_face)

WorldConfig make_config(const std::string& variant, const Scene& s) {
    WorldConfig cfg;
    const auto cols = static_cast<std::size_t>((s.width + 127) / 128 + 2), rows = static_cast<std::size_t>((s.height + 127) / 128 + 2);
    cfg.maximum_chunk_count = std::max<std::size_t>(128, cols * rows);
    cfg.active_chunk_capacity = cfg.maximum_chunk_count;
    cfg.active_core_capacity = std::max<std::size_t>(1024, cfg.maximum_chunk_count * 4);
    cfg.initial_chunk_reserve = cfg.maximum_chunk_count;
    cfg.worker_threads = static_cast<std::uint32_t>(num("workers", 6));
    cfg.parallel_job_threshold = 2;
    cfg.liquid_solver_policy = policy_for(variant);
    if (variant.rfind("in", 0) == 0) cfg.maximum_rule_radius = 3;
    if (variant == "in_signed") cfg.inertial_signed_vertical = true;
    if (variant.rfind("pfb", 0) == 0) {
        // PF bulk transport; pfb = owner reference (pour 8 + inertia), pfb_nopour = inertia only.
        cfg.pressure_bulk_transport = true;
        cfg.pressure_bulk_ballistic_pour = static_cast<std::uint8_t>(variant == "pfb" ? num("pour", 8) : 0);
        cfg.pressure_bulk_inertia = num("inertia", 1) != 0;
        cfg.ballistic_water.enabled = variant == "pfb";
        cfg.ballistic_water.capacity = 32768;
        cfg.workbench_parallel_pressure_heads = true;
    }
    if (variant == "pf") cfg.workbench_parallel_pressure_heads = true;
    auto& wave = cfg.wave_flow;
    const bool norel = variant.find("norel") != std::string::npos;
    if (variant == "raw") wave.enabled = true;
    if (variant.rfind("game", 0) == 0 || variant.rfind("fast", 0) == 0) {
        gameplay(wave);
        if (variant.rfind("fast", 0) == 0) {
            wave.coast = 256; wave.substeps = 3; wave.spill.launch_speed = 512; wave.spill.launch_budget = 1024;
        }
        if (norel) {
            // Supplementary releases disabled: no throws, no sheet shedding, no full face.
            wave.spill.launch_budget = 0; wave.spill.sheet_rate = 0; wave.spill.full_face = 0;
            wave.spill.coyote_ticks = 0; wave.spill.stream_draw = 0;
        } else {
            cfg.ballistic_water.enabled = true;
            cfg.ballistic_water.face_release = false;
            cfg.ballistic_water.capacity = static_cast<std::uint32_t>(wave.spill.launch_budget > 256 ? 32768 : 4096);
        }
    }
    if (variant.rfind("hyb", 0) == 0) {
        // Hybrid candidate: gameplay Wave tuning with supplementary releases off.
        gameplay(wave);
        wave.spill.launch_budget = 0; wave.spill.sheet_rate = 0; wave.spill.full_face = 0;
        wave.spill.coyote_ticks = 0; wave.spill.stream_draw = 0;
        wave.hybrid.enabled = 1;
        wave.flux_smoothing = 64;
    }
    if (wave.enabled) {
#define SET_WAVE(F) if (g.count("w." #F)) wave.F = static_cast<std::int32_t>(num("w." #F, 0));
#define SET_SPILL(F) if (g.count("ws." #F)) wave.spill.F = static_cast<std::int32_t>(num("ws." #F, 0));
        WAVE_FIELDS(SET_WAVE)
        SPILL_FIELDS(SET_SPILL)
        if (g.count("w.substeps")) wave.substeps = static_cast<std::uint8_t>(num("w.substeps", 1));
        if (g.count("ws.enabled")) wave.spill.enabled = num("ws.enabled", 1) != 0;
#define SET_HYB(F) if (g.count("h." #F)) wave.hybrid.F = static_cast<std::int32_t>(num("h." #F, 0));
        WAVE_HYBRID_FIELDS(SET_HYB)
        if (g.count("h.slot")) wave.hybrid.slot = static_cast<std::int32_t>(num("h.slot", 0)); // DISCHARGE-005
    }
    if (num("ballistic", -1) == 0) cfg.ballistic_water.enabled = false;
    return cfg;
}

struct Parcels { std::vector<BallisticParcel> list; };

// Water quantity, grid plus parcels, inside a cell rectangle.
std::uint64_t quantity(const World& w, const Parcels& p, int x0, int y0, int x1, int y1) {
    std::uint64_t q = w.water_quantity({x0, y0, x1 - x0, y1 - y0});
    for (const auto& parcel : p.list) {
        const auto cx = parcel.x / BallisticWaterConfig::kQ, cy = parcel.y / BallisticWaterConfig::kQ;
        if (cx >= x0 && cx < x1 && cy >= y0 && cy < y1) q += parcel.quantity;
    }
    return q;
}

// Mass-equivalent column height (cells) and occupied height above `floor`.
void profile(const World& w, const Scene& s, int x0, int x1, std::vector<double>& mass_h, std::vector<int>& occ_h) {
    mass_h.assign(static_cast<std::size_t>(x1 - x0), 0.0);
    occ_h.assign(static_cast<std::size_t>(x1 - x0), 0);
    for (int x = x0; x < x1; ++x) {
        std::uint64_t q = 0; int top = s.floor;
        for (int y = s.floor - 1; y >= 0; --y) {
            const auto m = w.get(x, y);
            if (m == Material::Water) { q += w.liquid_mass(x, y); top = y; }
            else if (m != Material::Empty) break;
        }
        mass_h[static_cast<std::size_t>(x - x0)] = static_cast<double>(q) / 255.0;
        occ_h[static_cast<std::size_t>(x - x0)] = s.floor - top;
    }
}

// Short-wave residual: height minus a 9-column centred moving average,
// over columns whose height exceeds two cells.
double serration(const std::vector<double>& h, std::vector<double>* residual = nullptr) {
    const int n = static_cast<int>(h.size());
    double sum2 = 0; int count = 0;
    if (residual) residual->assign(h.size(), 0.0);
    for (int i = 4; i < n - 4; ++i) {
        if (h[static_cast<std::size_t>(i)] < 2.0) continue;
        double avg = 0; for (int k = -4; k <= 4; ++k) avg += h[static_cast<std::size_t>(i + k)];
        avg /= 9.0;
        const double r = h[static_cast<std::size_t>(i)] - avg;
        if (residual) (*residual)[static_cast<std::size_t>(i)] = r;
        sum2 += r * r; ++count;
    }
    return count ? std::sqrt(sum2 / count) : 0.0;
}

// Lag (columns) maximising the correlation of two residual profiles.
int best_lag(const std::vector<double>& a, const std::vector<double>& b) {
    double best = 0; int lag_best = 0;
    for (int lag = -6; lag <= 6; ++lag) {
        double c = 0;
        for (int i = 0; i < static_cast<int>(a.size()); ++i) {
            const int j = i + lag;
            if (j < 0 || j >= static_cast<int>(b.size())) continue;
            c += a[static_cast<std::size_t>(i)] * b[static_cast<std::size_t>(j)];
        }
        if (c > best) { best = c; lag_best = lag; }
    }
    return lag_best;
}

// Top of the contiguous Water column standing on row `floor` in column x
// (scanning upward to row y0); `floor` when the cell above the floor is dry.
// Airborne droplets above a gap are not part of the column.
int water_top(const World& w, int x, int y0, int floor) {
    int top = floor;
    for (int y = floor - 1; y >= y0; --y) { if (w.get(x, y) != Material::Water) break; top = y; }
    return top;
}

// Showcase regions (unmirrored coordinates; mx() maps a column when mirrored).
struct ShowcaseStats {
    double reservoir = 0, curtain = 0, plug_tank = 0, under_plug = 0, bottom = 0, receiver = 0, wave_tank = 0;
    int lip_rise = 0;      // cells the brink stands above the reservoir surface 32-64 columns upstream
    int plug_jet = 0;      // cells Water rises above the plughole tank's median surface near the hole
    int plug_dimple = 0;   // cells the surface dips at the hole below that median
    int bottom_spike = 0;  // cells Water rises above the bottom pool's median surface
    double bottom_rough = 0; // RMS of bottom-pool surface minus its 9-column mean (left of the shelf)
    double probe_l = 0, probe_r = 0; // wave tank mass heights near each end
    double plug_rough = 0; // plughole tank surface RMS minus its 9-column mean, away from the hole
    int plug_width = 0;    // columns holding Water in mid-air below the hole (rows 700-780): stream plus fan
    int curtain_run = 0, plug_run = 0;  // longest vertical run of full cells in the open-air bands
    double curtain_over = 0, plug_over = 0; // overfill (mass above one full cell) in those bands, cells
};

ShowcaseStats showcase_stats(const World& w, const Parcels& p, bool mirror) {
    const auto mx = [&](int x) { return mirror ? 1023 - x : x; };
    const auto q = [&](int x0, int y0, int x1, int y1) {
        const int a = mirror ? 1024 - x1 : x0, b = mirror ? 1024 - x0 : x1;
        return static_cast<double>(quantity(w, p, a, y0, b, y1)) / 255.0;
    };
    ShowcaseStats r;
    r.reservoir = q(8, 0, 400, 420);
    r.curtain = q(400, 0, 560, 960);
    r.plug_tank = q(568, 300, 800, 620);
    r.under_plug = q(600, 628, 852, 880);
    r.bottom = q(8, 888, 1016, 1016);
    r.receiver = q(860, 700, 1000, 880);
    r.wave_tank = q(568, 104, 1000, 296);
    {   // brink rise: surface at the last 8 columns vs the surface 32-64 columns upstream
        double up = 0; int n = 0;
        for (int x = 336; x < 368; ++x) { const int t = water_top(w, mx(x), 0, 420); if (t < 420) { up += t; ++n; } }
        if (n) {
            int brink = 420;
            for (int x = 392; x < 400; ++x) brink = std::min(brink, water_top(w, mx(x), 0, 420));
            r.lip_rise = brink < 420 ? static_cast<int>(std::lround(up / n)) - brink : 0;
        }
    }
    {   // plughole tank surface near the hole (columns 640-720) vs its median surface
        std::vector<int> tops;
        for (int x = 568; x < 800; ++x) { const int t = water_top(w, mx(x), 300, 620); if (t < 620) tops.push_back(t); }
        if (!tops.empty()) {
            std::vector<int> sorted = tops; std::sort(sorted.begin(), sorted.end());
            const int median = sorted[sorted.size() / 2];
            int highest = 620, lowest = 0;
            for (int x = 640; x < 720; ++x) {
                const int t = water_top(w, mx(x), 300, 620);
                if (t < 620) { highest = std::min(highest, t); lowest = std::max(lowest, t); }
                else lowest = 620;
            }
            r.plug_jet = highest < 620 ? std::max(0, median - highest) : 0;
            std::vector<double> surface;
            for (int x = 572; x < 796; ++x) {
                if (x >= 656 && x < 704) continue;
                surface.push_back(static_cast<double>(620 - water_top(w, mx(x), 300, 620)));
            }
            r.plug_rough = serration(surface);
            r.plug_dimple = std::max(0, lowest - median);
        }
    }
    {   // bottom pool surface left of the shelf (columns 8-592)
        std::vector<double> h;
        for (int x = 8; x < 592; ++x) h.push_back(static_cast<double>(1016 - water_top(w, mx(x), 628, 1016)));
        // (the falling curtain joins the pool only where it touches the surface)
        std::vector<double> sorted = h; std::sort(sorted.begin(), sorted.end());
        const double median = sorted[sorted.size() / 2];
        double peak = 0; for (const auto v : h) peak = std::max(peak, v - median);
        r.bottom_spike = static_cast<int>(peak);
        r.bottom_rough = serration(h);
    }
    {   // wave tank probes: mass height near each end
        const auto col = [&](int x) {
            std::uint64_t m = 0; for (int y = 104; y < 296; ++y) if (w.get(mx(x), y) == Material::Water) m += w.liquid_mass(mx(x), y);
            return static_cast<double>(m) / 255.0;
        };
        r.probe_l = col(660); r.probe_r = col(980);
    }
    {   // standing columns in open air: the curtain band below the ledge and the plughole stream
        const auto band = [&](int x0, int x1, int y0, int y1, int& run_max, double& over) {
            std::uint64_t ov = 0;
            for (int x = x0; x < x1; ++x) {
                int run = 0;
                for (int y = y0; y < y1; ++y) {
                    if (w.get(mx(x), y) == Material::Water) {
                        const auto m = w.liquid_mass(mx(x), y);
                        if (m >= 255) { ++run; run_max = std::max(run_max, run); } else run = 0;
                        if (m > 255) ov += m - 255U;
                    } else run = 0;
                }
            }
            over = static_cast<double>(ov) / 255.0;
        };
        band(400, 560, 120, 900, r.curtain_run, r.curtain_over);
        band(640, 720, 628, 872, r.plug_run, r.plug_over);
        for (int x = 600; x < 852; ++x) {
            bool any = false;
            for (int y = 700; y < 780 && !any; ++y) any = w.get(mx(x), y) == Material::Water;
            r.plug_width += any ? 1 : 0;
        }
    }
    return r;
}

void write_frame(const World& w, const Scene& s, const Parcels& p, const std::string& prefix, long long t) {
    char path[1024];
    std::snprintf(path, sizeof(path), "%s-t%06lld.ppm", prefix.c_str(), t);
    std::ofstream out(path, std::ios::binary);
    out << "P6\n" << s.width << ' ' << s.height << "\n255\n";
    std::vector<std::uint8_t> img(static_cast<std::size_t>(s.width) * static_cast<std::size_t>(s.height) * 3U, 0);
    for (int y = 0; y < s.height; ++y) for (int x = 0; x < s.width; ++x) {
        auto* px = &img[(static_cast<std::size_t>(y) * static_cast<std::size_t>(s.width) + static_cast<std::size_t>(x)) * 3U];
        const auto m = w.get(x, y);
        if (m == Material::Water) {
            const auto q = std::min<int>(255, w.liquid_mass(x, y));
            px[0] = static_cast<std::uint8_t>(20); px[1] = static_cast<std::uint8_t>(60 + q * 120 / 255);
            px[2] = static_cast<std::uint8_t>(90 + q * 165 / 255);
        } else if (m == Material::Empty) { px[0] = px[1] = px[2] = 12; }
        else { px[0] = px[1] = px[2] = 110; }
    }
    for (const auto& parcel : p.list) {
        const auto x = parcel.x / BallisticWaterConfig::kQ, y = parcel.y / BallisticWaterConfig::kQ;
        if (x < 0 || y < 0 || x >= s.width || y >= s.height) continue;
        auto* px = &img[(static_cast<std::size_t>(y) * static_cast<std::size_t>(s.width) + static_cast<std::size_t>(x)) * 3U];
        px[0] = 255; px[1] = 200; px[2] = 60;
    }
    out.write(reinterpret_cast<const char*>(img.data()), static_cast<std::streamsize>(img.size()));
}

double pct(std::vector<double> v, double p) {
    if (v.empty()) return 0;
    std::sort(v.begin(), v.end());
    return v[std::min(v.size() - 1, static_cast<std::size_t>(p * static_cast<double>(v.size())))];
}

} // namespace

int main(int argc, char** argv) {
    try {
        require(argc >= 2, "usage: wave_hybrid SCENE variant=V [key=value ...]");
        const std::string name = argv[1];
        for (int i = 2; i < argc; ++i) {
            const std::string a = argv[i];
            const auto eq = a.find('=');
            require(eq != std::string::npos, "bad argument " + a);
            g[a.substr(0, eq)] = a.substr(eq + 1);
        }
        const auto variant = str("variant", "raw");
        const auto s = make_scene(name);
        World w(make_config(variant, s));
        for (const auto& r : s.rects)
            for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, r.m);
        for (const auto& r : s.gate)
            for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, r.m);
        const long long ticks = num("ticks", 1500), every = num("every", 10), open = num("open", 20);
        require(ticks >= 0 && every > 0 && open >= -1, "invalid ticks, sample interval or opening tick");
        const auto baseline_tick = std::max(0LL, open);
        const auto workers = num("workers", 6);
        const auto ledger0 = w.quantity_ledger();
        const std::uint64_t total0 = ledger0.water_visible + ledger0.water_overfill + ledger0.water_ballistic;
        std::FILE* csv = nullptr;
        if (g.count("csv")) {
            csv = std::fopen(str("csv", "").c_str(), "w");
            require(csv != nullptr, "could not open CSV output");
        }
        std::FILE* prof = nullptr;
        if (g.count("profile")) prof = std::fopen(str("profile", "").c_str(), "w");
        if (csv) std::fprintf(csv, "tick,total_drift,upstream,up_m32,up_m16,up_m4,beyond,below,parcels,parcel_units,"
                                   "serration,serration_occ,lag,probe_a,probe_b,left,tick_us\n");
        Parcels p;
        std::vector<double> mass_h, prev_res, res;
        std::vector<int> occ_h;
        std::vector<double> tick_us, active_us;
        double half_tick = -1, ninety_tick = -1, serr_sum = 0, serr_peak = 0; int serr_n = 0;
        int lag_up = 0, lag_down = 0;
        std::uint64_t upstream0 = 0;
        std::uint64_t peak_parcels = 0, peak_parcel_units = 0;
        double probe_max = -1e9, probe_min = 1e9, quiet_moved = 0;
        std::vector<double> probe_series;
        const int x_hi = s.lip > 0 ? s.lip : s.width - 4;
        double show_res0 = 0, show_plug0 = 0, show_res_half = -1, show_plug_half = -1, show_jet_sum = 0, show_dimple_sum = 0, show_rough_sum = 0;
        int show_lip_max = 0, show_jet_max = 0, show_spike_max = 0, show_n = 0, show_crun_max = 0, show_prun_max = 0;
        double show_crun_sum = 0, show_prun_sum = 0, show_cover_max = 0, show_prough_sum = 0, show_pwidth_sum = 0;
        std::FILE* showcsv = g.count("showcase") ? std::fopen(str("showcase", "").c_str(), "w") : nullptr;
        if (showcsv) std::fprintf(showcsv, "tick,reservoir,curtain,plug_tank,under_plug,bottom,receiver,wave_tank,lip_rise,plug_jet,"
                                           "plug_dimple,bottom_spike,bottom_rough,probe_l,probe_r,tick_us,curtain_run,curtain_over,plug_run,plug_over\n");
        std::FILE* holecsv = g.count("holeflow") ? std::fopen(str("holeflow", "").c_str(), "w") : nullptr;
        if (holecsv) std::fprintf(holecsv, "tick,plug_tank,tick_us,solved_chunks,falling_cells\n");
        std::vector<double> hole_out;
        double prev_plug = -1;
        for (long long t = 0; t <= ticks; ++t) {
            if (t == open) {
                for (const auto& r : s.gate)
                    for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) w.set(x, y, Material::Empty);
            }
            const bool sample = t % every == 0 || t == ticks || t == baseline_tick;
            if (sample) {
                p.list.resize(w.ballistic_parcel_count());
                p.list.resize(w.copy_ballistic_parcels(p.list));
                std::uint64_t parcel_units = 0;
                for (const auto& parcel : p.list) parcel_units += parcel.quantity;
                peak_parcels = std::max<std::uint64_t>(peak_parcels, p.list.size());
                peak_parcel_units = std::max(peak_parcel_units, parcel_units);
                const auto l = w.quantity_ledger();
                const std::int64_t drift = static_cast<std::int64_t>(l.water_visible + l.water_overfill + l.water_ballistic) -
                                           static_cast<std::int64_t>(total0);
                std::uint64_t upstream = 0, m32 = 0, m16 = 0, m4 = 0, beyond = 0, below = 0;
                double pa = 0, pb = 0, left = 0;
                if (name == "lip" || name == "plug" || name == "canvas" || name == "lab006") {
                    const int top = s.ledge; // above the ledge/tank floor
                    upstream = quantity(w, p, 0, 0, (name == "lip" || name == "lab006") ? s.lip : s.width, top);
                    if (name == "canvas") upstream = quantity(w, p, 0, 0, s.width, s.ledge);
                    if (name == "lip") {
                        m32 = quantity(w, p, 0, 0, s.lip - 32, top);
                        m16 = quantity(w, p, 0, 0, s.lip - 16, top);
                        m4 = quantity(w, p, 0, 0, s.lip - 4, top);
                        beyond = quantity(w, p, s.lip, 0, s.lip + 24, s.ledge + 4);
                    }
                    below = quantity(w, p, 0, s.ledge + 4, s.width, s.height);
                    if (t == baseline_tick) upstream0 = upstream;
                    if (t > baseline_tick && upstream0 > 0) {
                        if (half_tick < 0 && upstream * 2 <= upstream0) half_tick = static_cast<double>(t - baseline_tick);
                        if (ninety_tick < 0 && upstream * 10 <= upstream0) ninety_tick = static_cast<double>(t - baseline_tick);
                    }
                }
                double serr = 0, serr_occ = 0; int lag = 0;
                if (s.floor > 0) {
                    profile(w, s, s.bed_left, x_hi, mass_h, occ_h);
                    serr = serration(mass_h, &res);
                    std::vector<double> occd(occ_h.begin(), occ_h.end());
                    serr_occ = serration(occd);
                    if (!prev_res.empty() && t > open) {
                        lag = best_lag(prev_res, res);
                        if (serr > 0.5) { if (lag < 0) ++lag_up; else if (lag > 0) ++lag_down; }
                    }
                    prev_res = res;
                    if (t > open) { serr_sum += serr; ++serr_n; serr_peak = std::max(serr_peak, serr); }
                    if (prof) {
                        std::fprintf(prof, "%lld", t);
                        for (const auto v : mass_h) std::fprintf(prof, ",%.2f", v);
                        std::fprintf(prof, "\n");
                    }
                }
                if (s.probe_a > 0 && name == "tank") {
                    pa = mass_h[static_cast<std::size_t>(s.probe_a - s.bed_left)];
                    pb = mass_h[static_cast<std::size_t>(s.probe_b - s.bed_left)];
                    probe_series.push_back(pb);
                    if (t > 200) { probe_max = std::max(probe_max, pb); probe_min = std::min(probe_min, pb); }
                }
                if (name == "vessels") {
                    left = static_cast<double>(quantity(w, p, 4, 0, 98, s.floor)) / 255.0 / 94.0;
                    pa = left;
                    pb = static_cast<double>(quantity(w, p, 102, 0, 196, s.floor)) / 255.0 / 94.0;
                    probe_series.push_back(pa - pb);
                }
                if (csv)
                    std::fprintf(csv, "%lld,%lld,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%zu,%.1f,%.3f,%.3f,%d,%.2f,%.2f,%.2f,%.1f\n",
                                 t, static_cast<long long>(drift), static_cast<double>(upstream) / 255.0,
                                 static_cast<double>(m32) / 255.0, static_cast<double>(m16) / 255.0, static_cast<double>(m4) / 255.0,
                                 static_cast<double>(beyond) / 255.0, static_cast<double>(below) / 255.0,
                                 p.list.size(), static_cast<double>(parcel_units) / 255.0, serr, serr_occ, lag, pa, pb, left,
                                 tick_us.empty() ? 0.0 : tick_us.back());
                require(drift == 0, "water quantity drift at tick " + std::to_string(t) + ": " + std::to_string(drift));
                if (g.count("dump") && t == num("dumptick", 300)) {
                    int dx = 0, dy = 0, dw = 0, dh = 0;
                    require(std::sscanf(str("dump", "").c_str(), "%d,%d,%d,%d", &dx, &dy, &dw, &dh) == 4, "dump=x,y,w,h");
                    std::printf("mass (tick %lld), then right-face flux in units/round\n", t);
                    for (int y = dy; y < dy + dh; ++y) {
                        std::printf("%4d|", y);
                        for (int x = dx; x < dx + dw; ++x) {
                            const auto m = w.get(x, y);
                            if (m == Material::Water) std::printf("%4d", static_cast<int>(w.liquid_mass(x, y)));
                            else std::printf("%4s", m == Material::Empty ? "." : "#");
                        }
                        std::printf("   ");
                        for (int x = dx; x < dx + dw; ++x) std::printf("%4d", w.wave_flow_flux(x, y) / 4096);
                        std::printf("\n");
                    }
                }
                if (name == "showcase") {
                    const auto st = showcase_stats(w, p, num("mirror", 0) != 0);
                    if (t == baseline_tick) { show_res0 = st.reservoir; show_plug0 = st.plug_tank; }
                    if (t > baseline_tick) {
                        if (show_res_half < 0 && st.reservoir * 2 <= show_res0) show_res_half = static_cast<double>(t - baseline_tick);
                        if (show_plug_half < 0 && st.plug_tank * 2 <= show_plug0) show_plug_half = static_cast<double>(t - baseline_tick);
                        show_lip_max = std::max(show_lip_max, st.lip_rise);
                        show_jet_max = std::max(show_jet_max, st.plug_jet);
                        show_jet_sum += st.plug_jet; show_dimple_sum += st.plug_dimple; ++show_n;
                        show_spike_max = std::max(show_spike_max, st.bottom_spike);
                        show_rough_sum += st.bottom_rough;
                        show_crun_max = std::max(show_crun_max, st.curtain_run); show_prun_max = std::max(show_prun_max, st.plug_run);
                        show_crun_sum += st.curtain_run; show_prun_sum += st.plug_run;
                        show_cover_max = std::max(show_cover_max, st.curtain_over);
                        show_prough_sum += st.plug_rough; show_pwidth_sum += st.plug_width;
                    }
                    if (showcsv)
                        std::fprintf(showcsv, "%lld,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%d,%d,%d,%d,%.3f,%.2f,%.2f,%.1f,%d,%.1f,%d,%.1f\n", t,
                                     st.reservoir, st.curtain, st.plug_tank, st.under_plug, st.bottom, st.receiver, st.wave_tank,
                                     st.lip_rise, st.plug_jet, st.plug_dimple, st.bottom_spike, st.bottom_rough, st.probe_l, st.probe_r,
                                     tick_us.empty() ? 0.0 : tick_us.back(), st.curtain_run, st.curtain_over, st.plug_run, st.plug_over);
                }
                if (g.count("frames") && t % num("frameevery", 50) == 0) write_frame(w, s, p, str("frames", "f"), t);
            }
            if (t == ticks) break;
            const auto t0 = Clock::now();
            const auto stats = w.tick();
            const double us = std::chrono::duration<double, std::micro>(Clock::now() - t0).count();
            tick_us.push_back(us);
            if (t > open) active_us.push_back(us);
            if (name == "showcase") {
                Parcels none;
                const bool mirror = num("mirror", 0) != 0;
                const double plug = static_cast<double>(quantity(w, none, mirror ? 224 : 568, 300, mirror ? 456 : 800, 620)) / 255.0;
                if (prev_plug >= 0 && t > open) hole_out.push_back(prev_plug - plug);
                prev_plug = plug;
                if (holecsv) {
                    const auto d = w.wave_flow_diagnostics();
                    std::fprintf(holecsv, "%lld,%.2f,%.1f,%u,%llu\n", t + 1, plug, us, d.last_solved_chunks,
                                 static_cast<unsigned long long>(d.last_falling_cells));
                }
            }
            if ((name == "ramp" || name == "tank") && t >= ticks - 100) quiet_moved += static_cast<double>(stats.moved_cells);
            if (name == "plug" && t < open && t >= open - 10) quiet_moved += static_cast<double>(stats.moved_cells);
        }
        const auto l = w.quantity_ledger();
        const std::int64_t drift = static_cast<std::int64_t>(l.water_visible + l.water_overfill + l.water_ballistic) -
                                   static_cast<std::int64_t>(total0);
        // Wave tank: amplitude envelope of the far probe in successive 100-tick windows.
        std::string envelope;
        if (name == "tank" && probe_series.size() > 20) {
            const std::size_t win = static_cast<std::size_t>(std::max<long long>(1, 100 / every));
            for (std::size_t i = 0; i + win <= probe_series.size(); i += win) {
                double lo = 1e9, hi = -1e9;
                for (std::size_t k = i; k < i + win; ++k) { lo = std::min(lo, probe_series[k]); hi = std::max(hi, probe_series[k]); }
                char b[32]; std::snprintf(b, sizeof(b), "%s%.2f", envelope.empty() ? "" : "/", hi - lo);
                envelope += b;
            }
        }
        std::string vessel;
        if (name == "vessels") {
            char b[128];
            double minimum = 1e9; long long first_cross = -1;
            for (std::size_t i = 0; i < probe_series.size(); ++i) {
                minimum = std::min(minimum, probe_series[i]);
                if (first_cross < 0 && probe_series[i] <= 0.5) first_cross = static_cast<long long>(i) * every;
            }
            std::snprintf(b, sizeof(b), " level_diff_final=%.2f level_diff_min=%.2f equalise_tick=%lld",
                          probe_series.back(), minimum, first_cross);
            vessel = b;
        }
        if (w.wave_flow_enabled()) {
            const auto d = w.wave_flow_diagnostics();
            const auto per = [&](std::uint64_t ns) { return static_cast<double>(ns) / 1000.0 / static_cast<double>(std::max<std::uint64_t>(1, d.ticks)); };
            std::printf("passes_us_per_tick prepare=%.0f column=%.0f flux=%.0f apply+reconcile=%.0f merge=%.0f launch=%.0f solved_chunks_last=%u\n",
                        per(d.prepare_nanoseconds), per(d.column_nanoseconds), per(d.flux_nanoseconds), per(d.apply_nanoseconds),
                        per(d.merge_nanoseconds), per(d.launch_nanoseconds), d.last_solved_chunks);
        }
        std::printf("scene=%s variant=%s workers=%lld ticks=%lld half_drain=%.0f ninety_drain=%.0f serr_mean=%.3f serr_peak=%.3f "
                    "lag_up=%d lag_down=%d peak_parcels=%llu peak_parcel_cells=%.1f drift=%lld median_us=%.0f p95_us=%.0f "
                    "active_median_us=%.0f quiet_moved=%.0f env=%s%s hash=%016llx\n",
                    name.c_str(), variant.c_str(), workers, ticks, half_tick, ninety_tick, serr_n ? serr_sum / serr_n : 0.0,
                    serr_peak, lag_up, lag_down, static_cast<unsigned long long>(peak_parcels),
                    static_cast<double>(peak_parcel_units) / 255.0, static_cast<long long>(drift), pct(tick_us, 0.5),
                    pct(tick_us, 0.95), pct(active_us, 0.5), quiet_moved, envelope.c_str(), vessel.c_str(),
                    static_cast<unsigned long long>(w.state_hash()));
        if (name == "showcase") {
            // Hole flow smoothness: mean outflow and its tick-to-tick RMS change over ticks 100-500 after opening.
            double mean = 0, rough = 0; int n = 0;
            for (std::size_t i = 100; i < std::min<std::size_t>(hole_out.size(), 500); ++i) {
                mean += hole_out[i];
                if (i > 100) { const double dlt = hole_out[i] - hole_out[i - 1]; rough += dlt * dlt; }
                ++n;
            }
            if (n) { mean /= n; rough = std::sqrt(rough / std::max(1, n - 1)); }
            std::printf("showcase reservoir_half=%.0f plug_half=%.0f lip_rise_max=%d plug_jet_max=%d plug_jet_mean=%.2f "
                        "plug_dimple_mean=%.2f hole_out_mean=%.2f hole_out_jitter=%.2f bottom_spike_max=%d bottom_rough_mean=%.3f "
                        "curtain_run_max=%d curtain_run_mean=%.1f plug_run_max=%d plug_run_mean=%.1f curtain_over_max=%.1f plug_rough_mean=%.3f plug_width_mean=%.1f\n",
                        show_res_half, show_plug_half, show_lip_max, show_jet_max, show_n ? show_jet_sum / show_n : 0.0,
                        show_n ? show_dimple_sum / show_n : 0.0, mean, rough, show_spike_max, show_n ? show_rough_sum / show_n : 0.0,
                        show_crun_max, show_n ? show_crun_sum / show_n : 0.0, show_prun_max, show_n ? show_prun_sum / show_n : 0.0, show_cover_max,
                        show_n ? show_prough_sum / show_n : 0.0, show_n ? show_pwidth_sum / show_n : 0.0);
        }
        if (showcsv) std::fclose(showcsv);
        if (holecsv) std::fclose(holecsv);
        if (csv) std::fclose(csv);
        if (prof) std::fclose(prof);
        return 0;
    } catch (const std::exception& e) {
        std::fprintf(stderr, "error: %s\n", e.what());
        return 1;
    }
}
