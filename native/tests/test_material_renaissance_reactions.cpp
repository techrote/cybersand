// MATERIALS-REACTIONS-LIGHT-28: what boiling, quenching, burning out and corroding leave behind.
// Prints the measurements the guide quotes; fails when a rule a player relies on is broken.
#include "cybersand/material_lifecycle.hpp"
#include "cybersand/world.hpp"
#include "cybersand/liquid_policy_catalogue.hpp"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <span>
#include <vector>

using namespace cybersand;
namespace {
int checks = 0, failures = 0;
void check(bool ok, const char* text, int line) { ++checks; if (!ok) { ++failures; std::printf("FAIL %d: %s\n", line, text); } }
#define CHECK(v) check((v), #v, __LINE__)
constexpr int W = 96, H = 72, SKY = -900;   // open rooms keep what rises out of them
void fill(World& w, int x, int y, int width, int height, Material m) {
    for (int j = y; j < y + height; ++j) for (int i = x; i < x + width; ++i) w.set(i, j, m);
}
int count(const World& w, Material m) { return static_cast<int>(w.quantity_ledger().material_cells[static_cast<std::size_t>(m)]); }
int count(const World& w, Material m, int x0, int y0, int x1, int y1) {
    int n = 0; for (int y = y0; y < y1; ++y) for (int x = x0; x < x1; ++x) n += w.stored_material(x, y) == m; return n;
}
void run(World& w, int ticks) { for (int i = 0; i < ticks; ++i) (void)w.tick(); }
World room(WorldConfig c = {}, bool roof = true) {
    World w(c); w.reserve_region({0, roof ? 0 : SKY, W, roof ? H : H - SKY});
    fill(w, 0, 0, 2, H, Material::Wall); fill(w, W - 2, 0, 2, H, Material::Wall); fill(w, 0, H - 2, W, 2, Material::Wall);
    if (roof) fill(w, 0, 0, W, 2, Material::Wall);
    return w;
}
// The account must close to the quantum in every state the World can be in.
bool closes(const World& w) {
    const auto& v = w.vapour_tally();
    return v.boiled + v.from_ice_and_brine == v.returned + v.lost + w.vapour_carried();
}
std::vector<std::int32_t> request(std::optional<int> viscosity = std::nullopt, int block_version = 2) {
    auto words = LiquidSolverPolicy::default_request();
    words[21] = 2;
    if (viscosity) {
        words.back() = 1;
        words.insert(words.end(), {3,block_version,1,*viscosity});
    }
    return words;
}
std::vector<WorldConfig> solvers() {
    std::vector<WorldConfig> out(3);
    out[1].wave_flow.enabled = true;
    const auto words = request(std::nullopt); // whole-cell Water
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
    CHECK(decoded.accepted()); if (decoded.accepted()) out[2].liquid_solver_policy = *decoded.policy;
    return out;
}

void steam() {
    // How long one breath of it lasts, and what comes back, in the open and under a cold roof.
    for (const bool roof : {false, true}) {
        auto w = room({}, roof);
        fill(w, 40, 55, 16, 6, Material::Steam);
        for (int y = 55; y < 61; ++y) for (int x = 40; x < 56; ++x) (void)w.set_cell_state(x, y, Material::Steam, 180, 255);
        int half = 0, gone = 0;
        for (int t = 1; t <= 900 && gone == 0; ++t) { run(w, 1); const int n = count(w, Material::Steam); if (!half && n <= 48) half = t; if (n == 0) gone = t; }
        const auto back = w.vapour_tally().returned, lost = w.vapour_tally().lost;
        std::printf("steam %s: half gone after %.1f s, all after %.1f s; %.0f%% came down as Water\n", roof ? "under a roof" : "in the open", half / 60.0, gone / 60.0,
                    100.0 * static_cast<double>(back) / static_cast<double>(back + lost));
        CHECK(gone > 180);                         // the old rule: exactly 180 ticks
        if (roof) CHECK(back * 100 > (back + lost) * 45); else CHECK(back * 100 < (back + lost) * 20);
    }
    // A boiler in a shut room runs dry. The old rule handed every cell back for ever.
    for (std::size_t s = 0; s < solvers().size(); ++s) {
        auto w = room(solvers()[s]);
        fill(w, 30, 50, 2, 12, Material::Wall); fill(w, 60, 50, 2, 12, Material::Wall); fill(w, 30, 62, 32, 2, Material::KilnShelf);
        fill(w, 32, 56, 28, 6, Material::Water);
        const auto start = w.quantity_ledger().water_visible;
        int minutes = 0; bool closed = true;
        for (; minutes < 20 && w.quantity_ledger().water_visible * 10 > start; ++minutes)
            for (int t = 0; t < 1800; ++t) {
                if (t % 12 == 0) for (int x = 34; x < 58; x += 4) if (w.stored_material(x, 61) == Material::Water) (void)w.set_cell_state(x, 61, Material::Fire, 60, 0);
                run(w, 1); if (t % 600 == 0) closed = closed && closes(w);
            }
        const auto& v = w.vapour_tally();
        std::printf("boiler, solver %zu: down to a tenth after %.1f min; boiled %llu returned %llu lost %llu carried %llu\n", s, minutes / 2.0,
                    static_cast<unsigned long long>(v.boiled), static_cast<unsigned long long>(v.returned),
                    static_cast<unsigned long long>(v.lost), static_cast<unsigned long long>(w.vapour_carried()));
        CHECK(closed && closes(w)); CHECK(minutes < 20); CHECK(v.returned < v.boiled); CHECK(v.painted_returned == 0);
    }
    // A part of a cell gives back no more than that part.
    auto w = room();
    fill(w, 20, 30, 5, 5, Material::Wall); (void)w.set_cell_state(22, 32, Material::Water, 40, 0); w.set(22, 31, Material::Fire);
    for (int t = 0; t < 900; ++t) run(w, 1);
    CHECK(closes(w) && w.vapour_tally().boiled <= 40 && w.vapour_tally().returned <= w.vapour_tally().boiled);
    // A condenser takes all of it.
    auto c = room(); fill(c, 30, 20, 30, 2, Material::CondenserFin);
    for (int x = 34; x < 56; ++x) (void)c.set_cell_state(x, 30, Material::Steam, 180, 255);
    run(c, 400); std::printf("condenser fin: %.0f%% came back\n", 100.0 * static_cast<double>(c.vapour_tally().returned) / (22.0 * 255.0));
    CHECK(c.vapour_tally().returned >= 22 * 255 * 9 / 10);
}

void smoke() {
    const auto last = [](bool dense) {
        auto w = room({}, false);
        if (dense) fill(w, 30, 40, 24, 16, Material::Smoke); else for (int i = 0; i < 16; ++i) w.set(12 + 5 * i, 50, Material::Smoke);
        const int start = count(w, Material::Smoke); int t = 0;
        while (count(w, Material::Smoke) * 10 > start && t < 3000) { run(w, 1); ++t; }
        return t / 60.0;
    };
    const double wisp = last(false), cloud = last(true);
    auto w = room(); fill(w, 20, 40, 56, 16, Material::Smoke); int t = 0; run(w, 120);
    while (count(w, Material::Smoke, 0, 0, W, 24) > 300 && t < 4000) { run(w, 1); ++t; }
    std::printf("smoke: wisps nine tenths gone after %.1f s, an open cloud after %.1f s, a ceiling plume still thick for %.1f s\n", wisp, cloud, 2.0 + t / 60.0);
    CHECK(wisp < 5.0 && wisp < cloud && t > 120);
}

int thickness(const World& w, int x) { int n = 0; for (int y = 0; y < H; ++y) n += w.stored_material(x, y) == Material::LavaCrust; return n; }
double mean_crust(const World& w) { double n = 0; for (int x = 24; x < 72; ++x) n += thickness(w, x); return n / 48.0; }
World pool() {
    auto w = room(); fill(w, 18, 40, 4, 30, Material::Firebrick); fill(w, 74, 40, 4, 30, Material::Firebrick); fill(w, 18, 66, 60, 4, Material::Firebrick);
    fill(w, 22, 46, 52, 20, Material::Lava); return w;
}
void lava() {
    auto splash = pool(); fill(splash, 22, 42, 52, 1, Material::Water); run(splash, 600);
    const double skin = mean_crust(splash); const int core = count(splash, Material::Lava);
    auto pour = pool(); std::vector<double> grown;
    for (int t = 0; t < 1200; ++t) {
        if (t % 6 == 0) for (int x = 22; x < 74; ++x) if (pour.stored_material(x, 34) == Material::Empty) pour.set(x, 34, Material::Water);
        run(pour, 1); if (t == 120 || t == 480 || t == 1199) grown.push_back(mean_crust(pour));
    }
    std::printf("crust: splash %.1f cells with %d of 1040 cells still molten; steady pour %.1f, %.1f, %.1f cells after 2, 8, 20 s\n", skin, core, grown[0], grown[1], grown[2]);
    CHECK(skin >= 0.7 && skin < 3.0); CHECK(core > 800);
    CHECK(grown[0] < grown[1] && grown[1] < grown[2] && grown[2] > 2.0 * skin);
    CHECK(count(pour, Material::Lava) > 300);                               // a hot heart under all that Water
    int touching = 0;
    for (int y = 1; y < H - 1; ++y) for (int x = 1; x < W - 1; ++x) if (pour.stored_material(x, y) == Material::Lava)
        for (int k = -1; k <= 1; ++k) touching += pour.stored_material(x + k, y - 1) == Material::Water;
    CHECK(touching < 12);                                                   // the crust keeps them apart
    // Breaking it shows the melt. The Water that came down again is taken off first.
    for (int y = 0; y < H; ++y) for (int x = 0; x < W; ++x)
        if (splash.stored_material(x, y) == Material::Water || splash.stored_material(x, y) == Material::Steam) splash.set(x, y, Material::Empty);
    for (int x = 40; x < 48; ++x) for (int y = 0; y < H; ++y) if (splash.stored_material(x, y) == Material::LavaCrust) splash.set(x, y, Material::Empty);
    int open = 0; for (int x = 40; x < 48; ++x) for (int y = 30; y < 66; ++y) if (splash.stored_material(x, y) != Material::Empty) { open += splash.stored_material(x, y) == Material::Lava; break; }
    CHECK(open >= 6);
    // Fresh Lava over a skin melts it again.
    const int before = count(splash, Material::LavaCrust); fill(splash, 24, 34, 48, 5, Material::Lava); run(splash, 900);
    std::printf("reheated: %d of %d crust cells left after fresh Lava on top\n", count(splash, Material::LavaCrust), before);
    CHECK(count(splash, Material::LavaCrust) * 3 < before);
    // It dams a spill.
    auto flow = [](bool wet) {
        auto w = room(); fill(w, 2, 60, 92, 10, Material::Firebrick); fill(w, 4, 44, 12, 16, Material::Lava);
        if (wet) fill(w, 30, 52, 6, 8, Material::Water);
        run(w, 900); int far = 0; for (int x = 0; x < W; ++x) if (w.stored_material(x, 59) == Material::Lava || w.stored_material(x, 58) == Material::Lava) far = x; return far;
    };
    const int dry = flow(false), wet = flow(true); std::printf("spill runs to x %d dry, %d into a puddle\n", dry, wet); CHECK(wet < dry);
}

struct Eaten { int smoke, fire, gone, etched; };
Eaten eat(Material target, int ticks = 900) {
    auto w = room(); fill(w, 20, 40, 56, 20, target); fill(w, 24, 34, 48, 6, Material::Acid);
    const int start = count(w, target); Eaten e{}; std::vector<char> seen(W * H);
    for (int t = 0; t < ticks; ++t) {
        run(w, 1); e.smoke = std::max(e.smoke, count(w, Material::Smoke)); e.fire = std::max(e.fire, count(w, Material::Fire));
    }
    for (int y = 0; y < H; ++y) for (int x = 0; x < W; ++x) e.etched += w.stored_material(x, y) == target && w.stored_state_a(x, y) == material_lifecycle::kEtched;
    e.gone = start - count(w, target); return e;
}
void acid() {
    for (const auto m : {Material::Concrete, Material::RedBrick, Material::SteelPlate, Material::PackedEarth, Material::MagnesiumPlate,
                         Material::EnamelSteel, Material::GlazedLining, Material::ChemicalGlass}) {
        const auto e = eat(m);
        std::printf("acid on %-16.*s %4d cells gone, %3d etched, most smoke at once %3d, most fire %3d\n", static_cast<int>(material_definition(m).name.size()), material_definition(m).name.data(), e.gone, e.etched, e.smoke, e.fire);
        if (m == Material::EnamelSteel || m == Material::GlazedLining || m == Material::ChemicalGlass) CHECK(e.gone == 0);
        else CHECK(e.gone > 0);
        if (material_lifecycle::etches(m)) CHECK(e.etched > 0);
        if (m == Material::MagnesiumPlate) CHECK(e.fire > 0); else CHECK(e.fire == 0);
        if (m == Material::Concrete || m == Material::RedBrick || m == Material::PackedEarth) CHECK(e.smoke == 0);
        if (m == Material::SteelPlate) CHECK(e.smoke > 0 && e.smoke < 60);
    }
    // The two-stage bite keeps what a wall withstands: cells eaten by one cell of Acid.
    using namespace material_lifecycle;
    for (const auto m : {Material::Concrete, Material::RedBrick, Material::SteelPlate}) {
        CHECK(etches(m) && 2U * ((corrosion(m).cost + 1U) / 2U) - corrosion(m).cost <= 1U);
        const auto first = acid_bite(m, 0, 0, 255, 0, 0); CHECK(first.accepted && first.target == m && first.target_a == kEtched && first.acid == Material::Acid);
        const auto second = acid_bite(m, first.target_a, 0, first.acid_a, 0, 255); CHECK(second.accepted && second.target == Material::Empty);
        CHECK(!acid_bite(m, 0, 0, 255, 255, 0).accepted || corrosion(m).threshold >= 127U);
    }
    CHECK(!acid_bite(Material::EnamelSteel, 0, 0, 255, 0, 0).accepted && !acid_bite(Material::Wall, 0, 0, 255, 0, 0).accepted);
}

void kit() {
    auto w = room(); fill(w, 20, 30, 20, 1, Material::PoweredLouvre); (void)w.set_cell_state(19, 30, Material::Metal, 0, 200);
    run(w, 60); CHECK(w.stored_state_a(22, 30) > 200); w.set(19, 30, Material::Empty); run(w, 600); CHECK(w.stored_state_a(22, 30) == 0 && w.stored_state_a(39, 30) == 0);
    auto g = room(); fill(g, 20, 30, 20, 10, Material::ShadeGlass); fill(g, 20, 40, 20, 2, Material::Lava); fill(g, 18, 42, 24, 2, Material::Firebrick); fill(g, 18, 38, 2, 4, Material::Firebrick); fill(g, 40, 38, 2, 4, Material::Firebrick);
    run(g, 300); CHECK(g.stored_state_a(30, 39) > 200 && g.stored_state_a(30, 31) < g.stored_state_a(30, 39));
    auto s = room(); fill(s, 20, 30, 4, 4, Material::SentryPlate); fill(s, 24, 30, 6, 1, Material::PoweredLouvre); s.set(20, 29, Material::Fire); run(s, 120);
    CHECK(count(s, Material::SentryTripped) == 16 && s.stored_state_a(25, 30) > 200);
    auto l = room(); fill(l, 20, 40, 20, 4, Material::LadleLining); fill(l, 22, 36, 16, 4, Material::Lava); fill(l, 20, 36, 2, 4, Material::Firebrick); fill(l, 38, 36, 2, 4, Material::Firebrick);
    run(l, 900); CHECK(count(l, Material::LadleLining) == 80 && l.stored_state_a(30, 40) > 200 && count(l, Material::Lava) == 64);
    fill(l, 22, 45, 16, 1, Material::Water);
    auto e = room(); fill(e, 20, 40, 20, 4, Material::EnamelSteel); fill(e, 20, 39, 20, 1, Material::Fire); for (int t = 0; t < 40; ++t) { fill(e, 20, 39, 20, 1, Material::Fire); run(e, 4); }
    fill(e, 20, 36, 20, 4, Material::Water); run(e, 60); CHECK(count(e, Material::SteelPlate) > 0);
}
}
int main() {
    steam(); smoke(); lava(); acid(); kit();
    std::printf("reactions: %d checks, %d failures\n", checks, failures);
    return failures ? 1 : 0;
}
