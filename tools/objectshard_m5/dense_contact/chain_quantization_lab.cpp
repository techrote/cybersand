// OBJECTSHARD-DENSE-CONTACT-RESEARCH-001 offline chain-response lab.
// Research only; production is unchanged. Uses the production headers:
//   simultaneous continuous response  native_contact::chain_response_axes
//   production quantization           native_contact::quantize_chain_response
// and compares a candidate momentum-exact split quantization and a
// sequential pairwise baseline on (a) replayed real refusals/samples and
// (b) a deterministic randomized adverse suite.
//
// Input (stdin, from flatten_witness.py): one record per line
//   outcome n m comx comy I bvx bvy bw cx cy px py nx ny ax ay  v0x v0y ... v(n-1)x v(n-1)y
// Usage: chain_quantization_lab [fuzz_cases] < records.txt
#include "cybersand/object_shard_native_contact.hpp"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <string>
#include <vector>

namespace nc = cybersand::object_shard::native_contact;
namespace os = cybersand::object_shard;
using Vec = os::contact::Vec;

namespace {
struct Case {
    int production_outcome{-1};
    os::MassProperties mass{};
    nc::Velocity body{};
    Vec com{},center{},normal{},axis{};
    std::vector<Vec> v;
};

// Lattice encodings used by production: x in q256/interval (60/256 cells/s),
// y in 15ths of q256 (1/64 cells/s).
constexpr double kX = 256.0 / 60.0, kY = 64.0;
double qx(double v) { return v * kX; }
double qy(double v) { return v * kY; }

struct Evaluation {
    bool accepted{}, tension{}, body_tension{}, energy_ok{};
    double energy_before{}, energy_after{}, momentum_error_x{}, momentum_error_y{}, max_quanta{};
    nc::Velocity rigid{};
};

// Production's own admission checks for a given set of lattice velocities.
Evaluation evaluate(const Case& c, const std::vector<Vec>& after, const std::vector<Vec>& desired) {
    Evaluation e;
    Vec impulse{};
    for (std::size_t i = 0; i < after.size(); ++i) {
        impulse.x += after[i].x - c.v[i].x; impulse.y += after[i].y - c.v[i].y;
        e.max_quanta = std::max({e.max_quanta, std::abs(qx(after[i].x) - qx(desired[i].x)),
                                 std::abs(qy(after[i].y) - qy(desired[i].y)) / 15.0});
    }
    if (after.size() > 1) {
        double suffix = 0;
        for (std::size_t i = after.size(); i > 0; --i) {
            suffix += (after[i - 1].x - c.v[i - 1].x) * c.axis.x + (after[i - 1].y - c.v[i - 1].y) * c.axis.y;
            if (suffix < 0) e.tension = true;
        }
    }
    e.body_tension = impulse.x * c.normal.x + impulse.y * c.normal.y < 0;
    const double torque = (c.center.x - c.com.x) * impulse.y - (c.center.y - c.com.y) * impulse.x;
    const nc::Velocity unrounded{c.body.x - impulse.x / c.mass.mass, c.body.y - impulse.y / c.mass.mass,
                                 c.body.angular - torque / c.mass.inertia};
    e.rigid = {static_cast<float>(unrounded.x), static_cast<float>(unrounded.y), static_cast<float>(unrounded.angular)};
    const auto energy = nc::energy_check(c.mass, c.body, unrounded, e.rigid, c.v, after);
    e.energy_ok = energy.admissible; e.energy_before = energy.before; e.energy_after = energy.after;
    // Total momentum (carriers + body) error from binary32 storage only.
    e.momentum_error_x = std::abs((e.rigid.x - c.body.x) * c.mass.mass + impulse.x);
    e.momentum_error_y = std::abs((e.rigid.y - c.body.y) * c.mass.mass + impulse.y);
    e.accepted = !e.tension && !e.body_tension && e.energy_ok;
    return e;
}

// Candidate: momentum-exact split. Along the chain axis, each maximal run of
// equal desired velocity (a merged block of the simultaneous solution) keeps
// its exact integer sum of lattice quanta when its impulse is internal
// (sum desired == sum before); a run touching the body rounds its sum to the
// nearest integer and the body takes the exact reciprocal. The run's quanta
// are floor values plus one quantum given to the FRONT members (furthest along
// the axis), so neighbours only ever separate, never close. The component
// perpendicular to the axis is rounded to nearest (production leaves it at
// its lattice value because the chain axis is cardinal).
std::vector<Vec> split_quantize(const Case& c, const std::vector<Vec>& desired, bool body_block_first, int body_round = 0) {
    const bool x_axis = c.axis.x != 0;
    const double scale = x_axis ? kX : kY * 1.0;  // y lattice is 1/64 (15ths of q256)
    const std::size_t n = desired.size();
    std::vector<Vec> out(n);
    std::vector<double> d(n), b(n);
    for (std::size_t i = 0; i < n; ++i) {
        d[i] = (x_axis ? desired[i].x : desired[i].y) * scale;
        b[i] = (x_axis ? c.v[i].x : c.v[i].y) * scale;
        const double perpendicular = x_axis ? desired[i].y : desired[i].x;
        const double p = x_axis ? std::llround(qy(perpendicular)) / kY : std::llround(qx(perpendicular)) / kX;
        if (x_axis) out[i].y = p; else out[i].x = p;
    }
    const double sign = x_axis ? c.axis.x : c.axis.y;  // +1 or -1
    std::size_t first = 0;
    while (first < n) {
        std::size_t last = first;
        while (last + 1 < n && std::abs(d[last + 1] - d[first]) <= 1e-9 * (1 + std::abs(d[first]))) ++last;
        double sum_d = 0, sum_b = 0;
        for (std::size_t i = first; i <= last; ++i) { sum_d += d[i]; sum_b += b[i]; }
        // Internal runs: desired sum equals the lattice sum before (integer).
        const bool touches_body = body_block_first && first == 0;
        // body_round: 0 nearest, -1 floor, +1 ceil of the body-touching run's sum.
        const long long target = !touches_body ? std::llround(sum_b) :
            body_round < 0 ? static_cast<long long>(std::floor(sum_d)) :
            body_round > 0 ? static_cast<long long>(std::ceil(sum_d)) : std::llround(sum_d);
        const std::size_t count = last - first + 1;
        // Work in the axis-signed frame so "faster along the axis" is larger.
        const long long signed_target = static_cast<long long>(sign) * target;
        const long long base = static_cast<long long>(std::floor(static_cast<double>(signed_target) / count));
        long long extra = signed_target - base * static_cast<long long>(count);
        for (std::size_t k = 0; k < count; ++k) {
            // Front members (largest index, furthest along the axis) get +1.
            const std::size_t i = last - k;
            const long long value = base + (extra > 0 ? 1 : 0);
            if (extra > 0) --extra;
            const double lattice_value = static_cast<double>(sign * value) / scale;
            if (x_axis) out[i].x = lattice_value; else out[i].y = lattice_value;
        }
        first = last + 1;
    }
    return out;
}

// Sequential pairwise baseline: from the body outward, each approaching
// adjacent pair (and body->first) merges inelastically once (unit masses,
// body by its effective mass), one pass, no re-iteration.
std::vector<Vec> sequential_pairwise(const Case& c, int& still_approaching) {
    std::vector<Vec> v = c.v;
    const auto along = [&](Vec a) { return a.x * c.axis.x + a.y * c.axis.y; };
    for (std::size_t i = 0; i + 1 < v.size(); ++i) {
        const double rear = along(v[i]), front = along(v[i + 1]);
        if (rear > front) {
            const double common = 0.5 * (rear + front);
            v[i].x += (common - rear) * c.axis.x; v[i].y += (common - rear) * c.axis.y;
            v[i + 1].x += (common - front) * c.axis.x; v[i + 1].y += (common - front) * c.axis.y;
        }
    }
    still_approaching = 0;
    for (std::size_t i = 0; i + 1 < v.size(); ++i) still_approaching += along(v[i]) > along(v[i + 1]) + 1e-12;
    return v;
}

double kinetic(const std::vector<Vec>& v) { double e = 0; for (auto a : v) e += .5 * (a.x * a.x + a.y * a.y); return e; }

struct Tally {
    long cases{}, invalid{}, production_ok{}, production_split_ok{}, split_ok{}, rescued{}, lost{}, both{};
    long combined_ok{}, combined_body_variant{};
    long integrated_ok{}, integrated_changed_acceptance{}, integrated_fallback{};
    double production_ns{}, split_ns{};
    long split_tension{}, split_body_tension{}, split_energy{};
    long sequential_residual_approach{};
    double split_max_quanta{}, split_max_momentum{}, split_max_energy_gain{-1e300}, production_max_quanta{};
    double sequential_max_energy_gap{};
};

void run_case(const Case& c, Tally& t, bool verbose, const char* label) {
    ++t.cases;
    const auto response = nc::chain_response_axes(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v);
    if (!response.valid) { ++t.invalid; return; }
    std::vector<Vec> desired(response.native_velocities.begin(), response.native_velocities.begin() + c.v.size());
    const auto production = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, false);
    const auto jam = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, true);
    const bool p_ok = production.outcome == nc::QuantizationOutcome::Accepted;
    // Integrated production path (OBJECTSHARD-SPLIT-ROUNDING-001).
    const auto integrated = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, false,
        std::span<const double>(response.impulses.data(), c.v.size()));
    const bool i_ok = integrated.outcome == nc::QuantizationOutcome::Accepted;
    t.integrated_ok += i_ok;
    t.integrated_fallback += i_ok && integrated.selected_candidate == 6;
    if (p_ok) {
        bool same = integrated.outcome == production.outcome && integrated.selected_candidate == production.selected_candidate;
        for (std::size_t i = 0; i < c.v.size() && same; ++i)
            same = integrated.encoded[i].x == production.encoded[i].x && integrated.encoded[i].y == production.encoded[i].y &&
                integrated.encoded[i].residual == production.encoded[i].residual;
        t.integrated_changed_acceptance += !same;
    }
    const bool j_ok = jam.outcome == nc::QuantizationOutcome::Accepted;
    const bool body_first = response.impulses[0] > 0;
    auto split = split_quantize(c, desired, body_first);
    auto s = evaluate(c, split, desired);
    // Body-touching run: also try floor and ceil of its integer sum.
    bool body_variant = false;
    for (int r : {-1, 1}) {
        if (s.accepted || !body_first) break;
        auto alt = split_quantize(c, desired, true, r);
        auto e = evaluate(c, alt, desired);
        if (e.accepted) { split = alt; s = e; body_variant = true; }
    }
    t.combined_ok += p_ok || s.accepted;
    if (!p_ok && !s.accepted && !verbose) {
        std::printf("{\"unresolved\":true,\"n\":%zu,\"lambda0\":%.6g,\"production\":%u,\"tension\":%d,\"body_tension\":%d,\"energy\":[%.10g,%.10g],\"axis\":[%g,%g],\"normal\":[%.4f,%.4f],\"body\":[%.3f,%.3f,%.3f],\"mass\":%.2f}\n",
            c.v.size(), response.impulses[0], unsigned(production.outcome), s.tension, s.body_tension, s.energy_before, s.energy_after,
            c.axis.x, c.axis.y, c.normal.x, c.normal.y, c.body.x, c.body.y, c.body.angular, c.mass.mass);
    }
    t.combined_body_variant += body_variant;
    t.production_ok += p_ok; t.production_split_ok += j_ok; t.split_ok += s.accepted;
    t.rescued += !p_ok && s.accepted; t.lost += p_ok && !s.accepted; t.both += p_ok && s.accepted;
    t.split_tension += s.tension; t.split_body_tension += s.body_tension; t.split_energy += !s.energy_ok;
    if (s.accepted) {
        t.split_max_quanta = std::max(t.split_max_quanta, s.max_quanta);
        t.split_max_momentum = std::max({t.split_max_momentum, s.momentum_error_x, s.momentum_error_y});
        t.split_max_energy_gain = std::max(t.split_max_energy_gain, s.energy_after - s.energy_before);
    }
    if (p_ok) t.production_max_quanta = std::max(t.production_max_quanta, production.maximum_error * kX);
    int approaching = 0;
    const auto seq = sequential_pairwise(c, approaching);
    t.sequential_residual_approach += approaching > 0;
    t.sequential_max_energy_gap = std::max(t.sequential_max_energy_gap,
        std::abs((kinetic(seq)) - (response.energy_after - (.5 * c.mass.mass * (response.rigid.x * response.rigid.x +
            response.rigid.y * response.rigid.y) + .5 * c.mass.inertia * response.rigid.angular * response.rigid.angular))));
    if (verbose) {
        std::printf("{\"label\":\"%s\",\"n\":%zu,\"lambda0\":%.6g,\"continuous_energy\":[%.10g,%.10g],"
            "\"production\":%u,\"production_jam_split\":%u,\"split\":{\"accepted\":%s,\"tension\":%s,\"body_tension\":%s,"
            "\"energy_before\":%.10g,\"energy_after\":%.10g,\"max_quanta_from_desired\":%.4g,\"momentum_error\":[%.3g,%.3g]},"
            "\"sequential_one_pass_still_approaching\":%d,\"split_axis_quanta\":[",
            label, c.v.size(), response.impulses[0], response.energy_before, response.energy_after,
            unsigned(production.outcome), unsigned(jam.outcome), s.accepted ? "true" : "false", s.tension ? "true" : "false",
            s.body_tension ? "true" : "false", s.energy_before, s.energy_after, s.max_quanta, s.momentum_error_x,
            s.momentum_error_y, approaching);
        for (std::size_t i = 0; i < split.size(); ++i)
            std::printf("%s%.0f", i ? "," : "", c.axis.x != 0 ? qx(split[i].x) : qy(split[i].y));
        std::printf("]}\n");
    }
}

Case random_case(std::mt19937_64& rng) {
    std::uniform_int_distribution<int> length(1, 24), axis_pick(0, 3), qx_d(-48, 48), qy_d(-1200, 1200);
    std::uniform_real_distribution<double> unit(-1, 1), mass_d(4, 400);
    Case c;
    const int a = axis_pick(rng);
    c.axis = a == 0 ? Vec{1, 0} : a == 1 ? Vec{-1, 0} : a == 2 ? Vec{0, 1} : Vec{0, -1};
    // Normal within 70 degrees of the axis (production requires alignment > 0).
    const double angle = std::atan2(c.axis.y, c.axis.x) + 1.2 * unit(rng);
    c.normal = {std::cos(angle), std::sin(angle)};
    c.mass = {mass_d(rng), 0, 0, 0};
    c.mass.inertia = c.mass.mass * (4 + 60 * std::abs(unit(rng)));
    c.com = {100 + 10 * unit(rng), 100 + 10 * unit(rng)};
    c.center = {100 + 8 * unit(rng), 100 + 8 * unit(rng)};
    // Moving supports: body velocity and spin are random, not just pushes.
    c.body = {6 * unit(rng), 6 * unit(rng), 0.6 * unit(rng)};
    const int n = length(rng);
    // Base velocity around a common drift so runs actually merge.
    const int drift_x = qx_d(rng), drift_y = qy_d(rng);
    for (int i = 0; i < n; ++i) {
        const int x = drift_x + static_cast<int>(6 * unit(rng));
        const int y = drift_y + static_cast<int>(90 * unit(rng));
        c.v.push_back({x / kX, y / kY});
    }
    return c;
}
}  // namespace

// Deterministic regression witnesses (exit 1 on any failure).
int witnesses() {
    int failures = 0;
    auto expect = [&](bool ok, const char* what) { if (!ok) { std::printf("WITNESS_FAIL %s\n", what); ++failures; } };
    // W1: reduced Loaded Levers tick-203 refusal (2 segments). A 56-unit body
    // touches the rear of an 8-carrier -x chain without pushing it (lambda0 0);
    // the rear carrier (-28 q) catches six at -22 q; the front one (-26 q)
    // separates. Exact common velocity -160/7 q is off-lattice.
    Case w;
    w.mass = {56, 12.5, 5, 527.33331298828125};
    w.body = {-1.9088273048400879, 0.54378104209899902, -0.24819536507129669};
    w.com = {254.95513312994245, 150.04250076593175}; w.center = {251.5, 153.5};
    w.normal = {-0.9795691253830171, 0.20110775369525369}; w.axis = {-1, 0};
    const int qxs[8] = {-28, -22, -22, -22, -22, -22, -22, -26};
    const double y15[8] = {176, 651, 784, 979, 702, 900, 1229, 1229};
    for (int i = 0; i < 8; ++i) w.v.push_back({qxs[i] / kX, y15[i] / kY});
    const auto r = nc::chain_response_axes(w.mass, w.body, w.com, w.center, w.normal, w.axis, w.v);
    expect(r.valid && r.impulses[0] == 0, "W1 continuous response valid, body not pushing");
    std::vector<Vec> desired(r.native_velocities.begin(), r.native_velocities.begin() + 8);
    expect(std::abs(qx(desired[0].x) + 160.0 / 7.0) < 1e-9 && r.energy_after < r.energy_before, "W1 exact merge -160/7 q, dissipative");
    const auto p = nc::quantize_chain_response(w.mass, w.body, w.com, w.center, w.normal, w.axis, w.v, desired, false);
    const auto j = nc::quantize_chain_response(w.mass, w.body, w.com, w.center, w.normal, w.axis, w.v, desired, true);
    expect(p.outcome == nc::QuantizationOutcome::Energy && j.outcome == nc::QuantizationOutcome::Energy,
        "W1 production and jam split refuse with Energy (contact_quantization_adds_energy)");
    const auto sp = split_quantize(w, desired, false);
    const auto e = evaluate(w, sp, desired);
    long long sum = 0; for (auto v : sp) sum += std::llround(qx(v.x));
    expect(e.accepted && sum == -186 && std::llround(qx(sp[0].x)) == -22 && std::llround(qx(sp[6].x)) == -23 &&
        std::llround(qx(sp[7].x)) == -26 && e.energy_after < e.energy_before, "W1 split: -22,-23x6,-26, momentum exact, dissipative");
    expect(e.momentum_error_x < 1e-4, "W1 body unchanged beyond float storage");
    // W2: adverse control, separating chain (front faster): no merge, split
    // reproduces the input exactly.
    Case sep = w; for (int i = 0; i < 8; ++i) sep.v[i].x = (-20 - 2 * i) / kX;
    sep.body = {0, 0, 0};
    const auto rs = nc::chain_response_axes(sep.mass, sep.body, sep.com, sep.center, sep.normal, sep.axis, sep.v);
    std::vector<Vec> ds(rs.native_velocities.begin(), rs.native_velocities.begin() + 8);
    const auto ss = split_quantize(sep, ds, rs.impulses[0] > 0);
    bool same = rs.valid; for (int i = 0; i < 8; ++i) same = same && ss[i].x == sep.v[i].x && ss[i].y == sep.v[i].y;
    expect(same, "W2 separating chain unchanged");
    // W3: adverse control, a real push (body overtakes the rear carrier):
    // production accepts and production-first never consults the split.
    Case push = sep; push.body = {-9.0, 0.5, 0.0};
    for (int i = 0; i < 8; ++i) push.v[i].x = -22 / kX;
    const auto rp = nc::chain_response_axes(push.mass, push.body, push.com, push.center, push.normal, push.axis, push.v);
    std::vector<Vec> dp(rp.native_velocities.begin(), rp.native_velocities.begin() + 8);
    const auto pp = nc::quantize_chain_response(push.mass, push.body, push.com, push.center, push.normal, push.axis, push.v, dp, false);
    const auto spp = evaluate(push, split_quantize(push, dp, rp.impulses[0] > 0), dp);
    expect(rp.valid && rp.impulses[0] > 0 && (pp.outcome == nc::QuantizationOutcome::Accepted || spp.accepted) && !spp.tension && !spp.body_tension,
        "W3 real push resolves without tension or pulling the body");
    std::printf("{\"witnesses\":3,\"failures\":%d}\n", failures);
    return failures ? 1 : 0;
}

int main(int argc, char** argv) {
    if (argc > 1 && std::string(argv[1]) == "--witness") return witnesses();
    const long fuzz = argc > 1 ? std::atol(argv[1]) : 200000;
    Tally real;
    std::string line;
    char buffer[65536];
    long index = 0;
    while (std::fgets(buffer, sizeof buffer, stdin)) {
        Case c; int n = 0;
        char* p = buffer;
        auto next = [&]() { return std::strtod(p, &p); };
        c.production_outcome = static_cast<int>(next()); n = static_cast<int>(next());
        if (n <= 0 || n > 64) continue;
        c.mass.mass = next(); c.mass.com_x = next(); c.mass.com_y = next(); c.mass.inertia = next();
        c.body = {next(), next(), next()};
        c.com = {next(), next()}; c.center = {next(), next()};
        next(); next();  // source cell
        c.normal = {next(), next()}; c.axis = {next(), next()};
        for (int i = 0; i < n; ++i) c.v.push_back({next(), next()});
        char label[32]; std::snprintf(label, sizeof label, "real-%ld-prod%d", index++, c.production_outcome);
        run_case(c, real, true, label);
    }
    Tally synthetic;
    std::mt19937_64 rng(20261217);
    for (long i = 0; i < fuzz; ++i) run_case(random_case(rng), synthetic, false, "fuzz");
    // Cost: production quantization vs split on chains of n = 1..64.
    {
        std::mt19937_64 timing(7);
        for (int n : {1, 4, 16, 64}) {
            std::vector<Case> cases;
            while (cases.size() < 2000) { auto c = random_case(timing); c.v.resize(1); while ((int)c.v.size() < n) c.v.push_back(c.v.back()); cases.push_back(c); }
            double prod = 0, split = 0, cont = 0; long counted = 0;
            for (const auto& c : cases) {
                const auto a = std::chrono::steady_clock::now();
                const auto response = nc::chain_response_axes(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v);
                const auto b = std::chrono::steady_clock::now();
                if (!response.valid) continue;
                std::vector<Vec> desired(response.native_velocities.begin(), response.native_velocities.begin() + n);
                const auto q = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, false);
                const auto d = std::chrono::steady_clock::now();
                const auto sp = split_quantize(c, desired, response.impulses[0] > 0);
                const auto e = evaluate(c, sp, desired);
                const auto f = std::chrono::steady_clock::now();
                (void)q; (void)e; ++counted;
                cont += std::chrono::duration<double, std::nano>(b - a).count();
                prod += std::chrono::duration<double, std::nano>(d - b).count();
                split += std::chrono::duration<double, std::nano>(f - d).count();
            }
            std::printf("{\"timing_n\":%d,\"chains\":%ld,\"continuous_ns\":%.0f,\"production_quantize_ns\":%.0f,\"split_quantize_and_check_ns\":%.0f}\n",
                n, counted, cont / counted, prod / counted, split / counted);
            // Integrated worst case: chains the incumbent refuses, so all
            // candidates plus up to three fallback evaluations run.
            double inc = 0, integ = 0, worst = 0; long refused = 0;
            for (const auto& c : cases) {
                const auto response = nc::chain_response_axes(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v);
                if (!response.valid) continue;
                std::vector<Vec> desired(response.native_velocities.begin(), response.native_velocities.begin() + n);
                const auto a = std::chrono::steady_clock::now();
                const auto q = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, false);
                const auto b = std::chrono::steady_clock::now();
                if (q.outcome == nc::QuantizationOutcome::Accepted) continue;
                const auto w = nc::quantize_chain_response(c.mass, c.body, c.com, c.center, c.normal, c.axis, c.v, desired, false,
                    std::span<const double>(response.impulses.data(), n));
                const auto d = std::chrono::steady_clock::now();
                (void)w; ++refused;
                inc += std::chrono::duration<double, std::nano>(b - a).count();
                const double this_ns = std::chrono::duration<double, std::nano>(d - b).count();
                integ += this_ns; worst = std::max(worst, this_ns);
            }
            if (refused) std::printf("{\"timing_refused_n\":%d,\"chains\":%ld,\"incumbent_ns\":%.0f,\"integrated_ns\":%.0f,\"integrated_max_ns\":%.0f}\n",
                n, refused, inc / refused, integ / refused, worst);
        }
    }
    auto report = [](const char* name, const Tally& t) {
        std::printf("{\"set\":\"%s\",\"cases\":%ld,\"continuous_invalid\":%ld,\"production_accepted\":%ld,"
            "\"production_with_jam_split_accepted\":%ld,\"split_accepted\":%ld,\"split_rescues_production_refusal\":%ld,"
            "\"split_refuses_production_acceptance\":%ld,\"split_tension\":%ld,\"split_body_tension\":%ld,\"split_energy_refusal\":%ld,"
            "\"split_max_quanta_from_desired\":%.4g,\"production_max_x_quanta_from_desired\":%.4g,\"split_max_momentum_error\":%.3g,"
            "\"split_max_energy_change_when_accepted\":%.6g,\"sequential_one_pass_leaves_approach\":%ld,"
            "\"production_then_split_accepted\":%ld,\"split_needed_body_floor_or_ceil\":%ld,"
            "\"integrated_accepted\":%ld,\"integrated_fallback_selected\":%ld,\"integrated_changed_incumbent_acceptance\":%ld}\n",
            name, t.cases, t.invalid, t.production_ok, t.production_split_ok, t.split_ok, t.rescued, t.lost, t.split_tension,
            t.split_body_tension, t.split_energy, t.split_max_quanta, t.production_max_quanta, t.split_max_momentum,
            t.split_max_energy_gain, t.sequential_residual_approach, t.combined_ok, t.combined_body_variant,
            t.integrated_ok, t.integrated_fallback, t.integrated_changed_acceptance);
    };
    report("real", real);
    report("fuzz", synthetic);
}
