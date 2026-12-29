// MATERIAL-EXPANSION-23 and authored looks: the rules a World must keep whatever the scene.
#include "cybersand/world.hpp"
#include "cybersand/material_baseline.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/material_expansion.hpp"
#include "cybersand/material_appearance.hpp"
#include "cybersand/material_mechanical_compat.hpp"
#include <cstdio>
#include <vector>
using namespace cybersand;
namespace {
int checks = 0, failures = 0;
void check(bool ok, const char* text, int line) { ++checks; if (!ok) { ++failures; std::printf("FAIL %d: %s\n", line, text); } }
#define CHECK(v) check((v), #v, __LINE__)
constexpr int N = 64;
World world() { WorldConfig c; World w(c); w.reserve_region({0, 0, N, N}); return w; }
void fill(World& w, int x, int y, int width, int height, Material m) {
    for (int j = y; j < y + height; ++j) for (int i = x; i < x + width; ++i) w.set(i, j, m); }
int count(const World& w, Material m) { int n = 0; for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) n += w.stored_material(x, y) == m; return n; }
void run(World& w, int ticks) { for (int i = 0; i < ticks; ++i) w.tick(); }
constexpr std::uint8_t kSoot = 1, kPale = 2, kTarred = 3;

void looks() {
    static_assert(material_finish::fits(Material::ReinforcedConcrete, kSoot) && !material_finish::fits(Material::SteelPlate, kSoot));
    static_assert(material_finish::valid_value(58) && material_finish::valid_value(58 | 1 << 16) &&
                  !material_finish::valid_value(62 | 1 << 16) && !material_finish::valid_value(58 | 250 << 16));
    static_assert(material_finish::from_legacy(58 | 1 << 8) == (58 | 1 << 16));
    auto w = world();
    CHECK(!w.set_finish(5, 5, kSoot));                       // nothing there to dress
    w.set(5, 5, Material::ReinforcedConcrete);
    const auto plain_hash = w.physical_state_hash();
    CHECK(w.stored_finish(5, 5) == 0 && w.set_finish(5, 5, kSoot) && w.stored_finish(5, 5) == kSoot);
    CHECK(!w.set_finish(5, 5, kTarred) && w.stored_finish(5, 5) == kSoot);   // another base's look is refused
    CHECK(w.physical_state_hash() == plain_hash);            // appearance is not physics
    w.set(5, 5, Material::ReinforcedConcrete);
    CHECK(w.stored_finish(5, 5) == 0);                       // the plain material painted over it is plain
    // the look never comes back to a place it once was
    w.set_finish(5, 5, kPale); w.set(5, 5, Material::Empty); w.set(5, 5, Material::ReinforcedConcrete); CHECK(w.stored_finish(5, 5) == 0);
    w.set_finish(5, 5, kPale); w.set(5, 5, Material::RedBrick); CHECK(w.stored_finish(5, 5) == 0);
    w.set(5, 5, Material::ReinforcedConcrete); CHECK(w.stored_finish(5, 5) == 0);
    w.set_finish(5, 5, kPale); CHECK(w.set_cell_state(5, 5, Material::ReinforcedConcrete, 0, 0) && w.stored_finish(5, 5) == 0);
    // burning changes state, not identity, so it keeps its look; what it becomes does not
    auto f = world(); fill(f, 0, 40, N, 2, Material::Wall); fill(f, 20, 36, 10, 4, Material::OakTimber);
    for (int y = 36; y < 40; ++y) for (int x = 20; x < 30; ++x) CHECK(f.set_finish(x, y, kTarred));
    const auto revision = f.finish_revision(); (void)f.set_cell_state(25, 35, Material::Fire, 240, 0); f.set(24, 35, Material::Lava);
    bool burning = false, stray = false;
    for (int t = 0; t < 900; ++t) { f.tick(); for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) {
        const auto look = f.stored_finish(x, y); if (look == 0) continue;
        stray = stray || f.stored_material(x, y) != Material::OakTimber; burning = burning || f.stored_state_b(x, y) != 0; } }
    CHECK(burning && !stray && f.finish_revision() > revision && count(f, Material::OakTimber) < 40);
    // one value carries both, and an older plane without looks means exactly what it did
    std::vector<std::uint8_t> plane(material_baseline::byte_count(512, 512));
    plane[0] = 58; plane[2] = kSoot; plane[3] = 58;
    plane[6] = 45; plane[7] = 1; // Stock 301, with an independent finish byte.
    material_baseline::validate(plane, 512, 512);
    CHECK(material_baseline::decode(plane, 0) == (58U | 1U << 16U) && material_baseline::decode(plane, 2) == 301U);
    plane[3] = 62; plane[5] = kSoot;
    bool refused = false; try { material_baseline::validate(plane, 512, 512); } catch (const std::invalid_argument&) { refused = true; } CHECK(refused);
}
void signals_and_gates() {
    // both sides are needed, in any order, within about two seconds
    for (int arm = 0; arm < 4; ++arm) {
        auto w = world(); fill(w, 10, 30, 10, 1, Material::Synaptech); w.set(20, 30, Material::PairCell); fill(w, 21, 30, 10, 1, Material::Synaptech); w.set(20, 31, Material::PairCell); w.set(20, 32, Material::PairCell); w.set(20, 33, Material::MemoryMesh);
        if (arm & 1) w.set(9, 30, Material::PulseCell);
        if (arm & 2) w.set(31, 30, Material::PulseCell);
        run(w, 200); CHECK((w.stored_state_b(20, 33) != 0) == (arm == 3));
    }
    // a plug sealed against glass still breaks it, and only when it is told to
    for (const bool told : {false, true}) {
        auto g = world(); fill(g, 10, 20, 30, 10, Material::Wall); fill(g, 20, 24, 12, 2, Material::ShatterPanel); g.set(19, 24, Material::GlowPlug); fill(g, 12, 24, 7, 1, Material::Synaptech); if (told) g.set(11, 24, Material::PulseCell);
        run(g, 200); CHECK((count(g, Material::ShatterPanel) == 24) == !told);
    }
    // a load cell feels a body above or below it, once for each visit, and not one that is too far or beside it
    {
        auto p = world(); fill(p, 0, 40, N, 1, Material::Wall); p.set(20, 40, Material::LoadCell); p.set(20, 41, Material::Synaptech); p.configure_transient_obstacles({0, 0, N, N});
        int visits = 0; bool live = false; run(p, 64);
        for (int t = 0; t < 2100; ++t) {
            const int phase = t / 300; if (t % 300 == 0) { p.clear_transient_obstacles(); const int bx = phase == 3 ? 24 : 18, by = phase == 1 ? 14 : phase == 6 ? 60 : 30; if (phase != 2 && phase != 5) for (int y = by - 4; y < by; ++y) for (int x = bx; x < bx + 5; ++x) CHECK(p.set_transient_obstacle(x, y, 1)); }
            (void)p.tick(); const bool now = p.stored_state_a(20, 40) != 0; visits += now && !live; live = now;
        }
        CHECK(visits == 3);     // phases 0, 4 (above) and 6 (below). 1 is too high, 2 and 5 are empty, 3 is beside it
    }
    // with a glass lens under it, it sees a body anywhere below in the room, and still not above, beside or out of range
    for (const bool lens : {false, true}) for (const int where : {0, 1, 2}) {
        auto p = world(); p.set(20, 4, Material::LoadCell); p.set(20, 3, Material::Synaptech); if (lens) p.set(20, 5, Material::Glass); p.configure_transient_obstacles({0, 0, N, N});
        const int bx = where == 1 ? 26 : 18; for (int y = N - 12; y < N - 8; ++y) for (int x = bx; x < bx + 5; ++x) CHECK(p.set_transient_obstacle(x, where == 2 ? y - (N - 12) + 16 : y, 1));
        bool live = false; for (int t = 0; t < 120; ++t) { (void)p.tick(); live = live || p.stored_state_a(20, 4) != 0; }
        CHECK(live == (where == 2 || (lens && where == 0)));
    }
    // a shutter with a body pressed into its slats: shut it stays whole, open it leaves nothing behind
    for (const bool open : {false, true}) {
        auto p = world(); fill(p, 20, 10, 4, 1, Material::ShutterCell); fill(p, 18, 31, 9, 1, Material::Wall); p.set(22, 9, Material::Synaptech); p.set(22, 8, Material::ThermoCell); p.set(21, 7, Material::Wall); p.set(23, 7, Material::Wall);
        run(p, 400); CHECK(count(p, Material::ShutterSlat) == 80);     // a new head starts let down
        p.configure_transient_obstacles({0, 0, N, N}); for (int y = 20; y < 26; ++y) for (int x = 22; x < 30; ++x) CHECK(p.set_transient_obstacle(x, y, 1));
        run(p, 200); CHECK(count(p, Material::ShutterSlat) == 80); if (open) p.set(22, 7, Material::Lava);
        run(p, 400); CHECK(count(p, Material::ShutterSlat) == (open ? 0 : 80));
    }
    // a lamp fades after a pulse; beside a mesh that remembers one it stays lit, asleep, until an Inhibitor clears the mesh
    for (const bool mesh : {false, true}) {
        auto l = world(); fill(l, 10, 30, 10, 1, Material::Synaptech); l.set(20, 30, mesh ? Material::MemoryMesh : Material::Synaptech); fill(l, 21, 27, 7, 6, Material::SignalLamp); l.set(9, 30, Material::ThermoCell); fill(l, 7, 31, 3, 1, Material::Wall); fill(l, 7, 29, 1, 2, Material::Wall); l.set(8, 30, Material::Lava);
        const auto lit = [&] { int n = 0; for (int y = 27; y < 33; ++y) for (int x = 21; x < 28; ++x) n += l.stored_state_a(x, y) >= 90; return n; };
        run(l, 24); const int early = lit(); run(l, 1200); CHECK(early > 0 && lit() == (mesh ? 42 : 0)); l.set(8, 30, Material::Empty); run(l, 400); CHECK(l.tick().active_blocks_after == 0);
        l.set(20, 29, Material::InhibitorCell); run(l, 600); CHECK(lit() == 0);
    }
    // a sense gives one pulse for one arrival and arms again after it has gone
    auto s = world(); fill(s, 0, 40, N, 1, Material::Wall); s.set(20, 39, Material::ThermoCell); int pulses = 0; bool on = false;
    for (int t = 0; t < 900; ++t) { if (t == 50 || t == 600) s.set(19, 39, Material::Lava); if (t == 200) s.set(19, 39, Material::Empty); s.tick();
        const bool live = expansion::signals(Material::ThermoCell, s.stored_state_a(20, 39), s.stored_state_b(20, 39)); pulses += live && !on; on = live; }
    CHECK(pulses == 2);
    CHECK(project_visual_state(Material::DelayCell, 4, 0) == 255 && project_visual_state(Material::DelayCell, 12, 0) == 96 && project_visual_state(Material::DelayCell, 0, 0) == 0);
}
void conservation() {
    // grain through a sieve: the same number comes out, and it never takes a liquid
    auto w = world(); fill(w, 0, 50, N, 1, Material::Wall); fill(w, 19, 20, 1, 12, Material::Wall); fill(w, 30, 20, 1, 12, Material::Wall); fill(w, 20, 30, 10, 2, Material::PowderSieve); fill(w, 20, 24, 10, 6, Material::Sand);
    run(w, 600); CHECK(count(w, Material::Sand) == 60 && count(w, Material::PowderSieve) == 20);
    auto l = world(); fill(l, 0, 50, N, 1, Material::Wall); fill(l, 19, 20, 1, 12, Material::Wall); fill(l, 30, 20, 1, 12, Material::Wall); fill(l, 20, 30, 10, 2, Material::PowderSieve); fill(l, 20, 24, 10, 6, Material::Brine);
    run(l, 300); int below = 0; for (int y = 32; y < 50; ++y) for (int x = 0; x < N; ++x) below += l.stored_material(x, y) == Material::Brine; CHECK(below == 0 && count(l, Material::Brine) == 60);
    // stored heat only falls once its source is gone; stored cold only falls without ice
    auto h = world(); fill(h, 20, 20, 8, 8, Material::Hearthstone); (void)h.set_cell_state(24, 24, Material::Hearthstone, 240, 0); int last = 240; bool rose = false;
    for (int t = 0; t < 600; ++t) { h.tick(); int sum = 0; for (int y = 20; y < 28; ++y) for (int x = 20; x < 28; ++x) sum += h.stored_state_a(x, y); rose = rose || sum > last; last = sum; } CHECK(!rose && last > 0);
    // every litre that is boiled, thawed or cleaned is in the ledger
    auto q = world(); fill(q, 0, 50, N, 1, Material::Wall); fill(q, 10, 40, 1, 10, Material::Wall); fill(q, 40, 40, 1, 10, Material::Wall); fill(q, 11, 44, 29, 6, Material::Water); fill(q, 20, 46, 6, 4, Material::Hearthstone);
    for (int y = 46; y < 50; ++y) for (int x = 20; x < 26; ++x) (void)q.set_cell_state(x, y, Material::Hearthstone, 240, 0);
    fill(q, 30, 45, 1, 5, Material::ChillStone); run(q, 400); CHECK(q.quantity_ledger().water_visible > 0 && !q.has_failed()); (void)q.quantity_ledger();
    // the bank cannot feed itself round a loop of wire
    auto b = world(); fill(b, 20, 20, 10, 1, Material::Metal); fill(b, 20, 21, 1, 6, Material::Metal); fill(b, 29, 21, 1, 6, Material::Metal); fill(b, 20, 27, 10, 1, Material::Metal); b.set(24, 20, Material::ChargeBank); b.set(24, 19, Material::PulseCell); run(b, 1500);
    CHECK(b.stored_state_a(24, 20) <= 192);
}
void exposed_materials() {
    // The flame begins beside a one-cell edge with seven empty neighbours.
    // Compare across translations. A fire on one side must not tunnel through a wall.
    int caught = 0, lost = 0;
    for (int offset = 0; offset < 12; ++offset) {
        auto w = world();
        fill(w, 8 + offset, 30, 16, 1, Material::Wood);
        w.set(7 + offset, 30, Material::Fire);
        fill(w, 24 + offset, 0, 2, 64, Material::RedBrick);
        fill(w, 26 + offset, 30, 8, 1, Material::Wood);
        run(w, 96);
        caught += w.stored_state_b(8 + offset, 30) != 0;
        run(w, 600);
        lost += 24 - count(w, Material::Wood);
        for (int x = 26 + offset; x < 34 + offset; ++x)
            CHECK(w.get(x, 30) == Material::Wood && w.stored_state_b(x, 30) == 0);
    }
    CHECK(caught >= 9 && lost >= 144);
    for (auto liquid : {Material::Water, Material::Brine}) {
        auto w = world();
        fill(w, 12, 29, 6, 3, Material::Wall);
        CHECK(w.set_cell_state(14, 30, Material::Wood, 0, 96));
        w.set(15, 30, liquid);
        run(w, 12);
        CHECK(w.get(14, 30) == Material::CharredTimber && w.stored_state_b(14, 30) == 0 &&
              w.stored_state_a(14, 30) != 0);
        w.set(15, 30, Material::Fire);
        run(w, 32);
        CHECK(w.stored_state_b(14, 30) == 0);
    }
    for (auto floor : {Material::Concrete, Material::Firebrick}) {
        auto w = world();
        fill(w, 0, 44, 64, 1, floor);
        fill(w, 10, 43, 44, 1, Material::Lava);
        w.set(9, 43, Material::Wall); w.set(54, 43, Material::Wall);
        run(w, 500);
        CHECK(count(w, floor == Material::Concrete ? Material::LavaCrust : Material::Lava) == 44);
    }
    const auto corrosion = [](Material floor) {
        auto w = world();
        fill(w, 9, 18, 46, 22, Material::GlazedLining);
        fill(w, 10, 20, 44, 19, floor);
        fill(w, 10, 19, 44, 1, Material::Acid);
        run(w, 500);
        return 44 * 19 - count(w, floor);
    };
    CHECK(corrosion(Material::ChemicalGlass) == 0);
    const auto reinforced = corrosion(Material::ReinforcedConcrete);
    const auto plain = corrosion(Material::Concrete);
    const auto brick = corrosion(Material::RedBrick);
    CHECK(reinforced > 0 && reinforced < plain && plain < brick && brick < corrosion(Material::PackedEarth));
    for (bool defective : {false, true}) {
        auto seam = world();
        fill(seam, 12, 28, 8, 3, Material::ChemicalGlass);
        fill(seam, 15, 29, 2, 1, Material::Acid);
        if (defective) seam.set(15, 30, Material::Wood);
        fill(seam, 0, 40, 64, 1, Material::Wall);
        bool leaked = false;
        for (int tick = 0; tick < 240; ++tick) {
            (void)seam.tick();
            for (int x = 0; x < N; ++x) leaked |= seam.get(x, 39) == Material::Acid;
        }
        CHECK(leaked == defective);
        CHECK(seam.get(15, 30) != Material::Wood && count(seam, Material::ChemicalGlass) == (defective ? 21 : 22));
    }
}
void allotment_and_alarm() {
    for (auto bed : {Material::SpentLoam, Material::RichLoam, Material::RedBrick}) {
        auto w = world();
        fill(w, 16, 42, 6, 2, bed);
        w.set(18, 41, Material::TrellisBud);
        w.set(16, 41, Material::Wall);
        run(w, 500);
        CHECK(count(w, Material::TrellisBud) == 1 && w.stored_state_b(18, 41) == 0);
        w.set(17, 41, Material::Water);
        run(w, 950);
        if (bed == Material::RedBrick) { CHECK(count(w, Material::TrellisBud) == 1); continue; }
        CHECK(count(w, Material::TrellisBud) == 13 && w.stored_state_a(18, 29) == 12);
        w.set(17, 41, Material::Empty);
        run(w, 1500);
        CHECK(w.stored_state_b(18, 29) == 0 && count(w, Material::TrellisBud) == 13);
        w.set(18, 39, Material::Glass);
        w.set(17, 41, Material::Water);
        run(w, 500);
        CHECK(w.stored_state_b(18, 40) == 255 && w.stored_state_b(18, 38) == 0 &&
              w.get(18, 39) == Material::Glass);
    }
    // Spark -> Metal -> armed relay -> wet trip -> lamp. A dry trip, a
    // disconnected feed and a flooded-before-arming relay never light the lamp.
    for (int variant = 0; variant < 4; ++variant) {
        auto w = world();
        fill(w, 16, 30, 8, 1, Material::Metal);
        w.set(24, 30, Material::LatchRelay);
        w.set(25, 30, Material::SignalLamp);
        fill(w, 23, 31, 4, 2, Material::Wall);
        if (variant == 2) w.set(20, 30, Material::Glass);
        // Offset the pool so the live wire cannot flash it to steam and dry the relay.
        if (variant == 3) w.set(25, 31, Material::Water);
        w.set(15, 30, Material::Spark);
        run(w, 160);
        CHECK(w.stored_state_b(24, 30) == (variant < 2 ? 1U : 0U));
        CHECK(w.stored_state_a(25, 30) == 0U);
        if (variant != 1) w.set(25, 31, Material::Water);
        run(w, 24);
        CHECK((w.stored_state_a(25, 30) != 0U) == (variant == 0));
        run(w, 240);
        CHECK(w.stored_state_a(25, 30) == 0U);
        if (variant == 0) {
            CHECK(w.stored_state_b(24, 30) == 2U);
            // Drying resets the spent relay. Inhibition clears an arm, so even a
            // new flood cannot light the lamp until the next dry pulse.
            w.set(25, 31, Material::Wall);
            run(w, 40);
            CHECK(w.stored_state_b(24, 30) == 0U);
            for (bool inhibit : {true, false}) {
                w.set(15, 30, Material::Spark);
                run(w, 160);
                CHECK(w.stored_state_b(24, 30) == 1U);
                if (inhibit) {
                    w.set(24, 29, Material::InhibitorCell);
                    run(w, 12);
                    w.set(24, 29, Material::Empty);
                }
                w.set(25, 31, Material::Brine);
                run(w, 24);
                CHECK((w.stored_state_a(25, 30) != 0U) == !inhibit);
                w.set(25, 31, Material::Wall);
                run(w, 240);
            }
        }
    }
}
void stock_in_rubble() {
    namespace mm = material_mechanical;
    for (auto stock : {Material::AluminiumPanel, Material::Copper, Material::GoldLeaf, Material::BrassPanel,
                       Material::PaintedSteel, Material::Wood, Material::DarkGlass, Material::RedBrick,
                       Material::ReinforcedConcrete}) {
        auto w = world();
        fill(w, 0, 40, 64, 1, Material::Wall);
        const auto product = mm::crumb(stock);
        CHECK(w.set_cell_state(32, 18, product, mm::crumb_origin(stock), mm::crumb_state(stock)));
        run(w, 90);
        CHECK(w.get(32, 39) == product && count(w, product) == 1);
        CHECK(project_visual_state(product, w.stored_state_a(32, 39), w.stored_state_b(32, 39)) ==
              static_cast<std::uint8_t>(stock));
    }
    for (auto m : {Material::AluminiumPanel, Material::Copper, Material::GoldLeaf, Material::BrassPanel})
        CHECK(mm::crumb(m) == Material::AlloyFilings);
    CHECK(mm::crumb(Material::DarkGlass) == Material::Cullet && mm::crumb(Material::Wood) == Material::Ash);
    for (std::uint16_t id = 0; id < kMaterialDefinitions.size(); ++id) {
        const auto stock = static_cast<Material>(id);
        if (mm::structural_supported(stock))
            CHECK(mm::shard_product(mm::crumb(stock)) && material_definition(mm::crumb(stock)).state == MaterialState::Powder);
    }
}
#include "workshop.inc"
#include "compounds.inc"
void acid_and_rest() {
    auto w = world(); fill(w, 10, 30, 30, 10, Material::GlazedLining); fill(w, 14, 26, 20, 10, Material::Acid); run(w, 600); CHECK(count(w, Material::GlazedLining) == 300 - 20 * 6);
    // idle cells sleep: a wall of every fixed addition does no work and changes nothing
    auto i = world();
    int x = 2;
    for (std::uint16_t id = 198; id <= 328; ++id) {
        const auto m = static_cast<Material>(id);
        if (material_definition(m).state != MaterialState::Solid || m == Material::ShutterCell ||
            m == Material::ShutterSlat || m == Material::SwollenClay) continue;
        const auto col = x % 60, row = 4 + x / 60 * 4;
        if (m == Material::LavaCrust) {
            // Fresh crust is hot and can drop if unsupported. This test
            // measures an idle wall, so start with a supported cold sample.
            CHECK(i.set_cell_state(col, row, m, 0, 0));
            i.set(col, row + 1, Material::Wall);
        } else {
            i.set(col, row, m);
        }
        x += 3;
    }
    run(i, 64); const auto stats = i.tick(); CHECK(stats.active_blocks_after == 0 && stats.moved_cells == 0);
}
}  // namespace
int main() { looks(); signals_and_gates(); conservation(); exposed_materials(); allotment_and_alarm(); stock_in_rubble(); workshop(); envelope_stock(); test_compounds(); acid_and_rest(); std::printf("MATERIAL_EXPANSION: %d checks, %d failures\n", checks, failures); return failures != 0; }
