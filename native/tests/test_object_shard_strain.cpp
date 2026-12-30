// General strength: any drawing stands as drawn, and gives where it is weakest once support goes or weight comes.
#include "cybersand/object_shard_strain.hpp"
#include <chrono>
#include <cstdio>
using namespace cybersand; using object_shard::StrainField;
namespace {
int checks = 0, failures = 0;
void check(bool ok, const char* what) { ++checks; if (!ok) { ++failures; std::printf("FAIL %s\n", what); } }
struct Sheet {
    int w, h; std::vector<Material> cells; StrainField field;
    Sheet(int w_, int h_) : w(w_), h(h_), cells(static_cast<std::size_t>(w_) * static_cast<std::size_t>(h_), Material::Empty) {}
    void rect(int x, int y, int rw, int rh, Material m) { for (int j = y; j < y + rh; ++j) for (int i = x; i < x + rw; ++i) { cells[static_cast<std::size_t>(j) * static_cast<std::size_t>(w) + static_cast<std::size_t>(i)] = m; if (field.ready()) field.touch(i, j); } }
    void answer() {
        field.answer([&](std::int64_t x, std::int64_t y, std::array<Material, 64>& out) {
            float loose = 0.F;
            for (int j = 0; j < 8; ++j) for (int i = 0; i < 8; ++i) { const auto m = cells[(static_cast<std::size_t>(y) + static_cast<std::size_t>(j)) * static_cast<std::size_t>(w) + static_cast<std::size_t>(x) + static_cast<std::size_t>(i)]; out[static_cast<std::size_t>(j * 8 + i)] = m;
                if (m != Material::Empty && kMaterialDefinitions[static_cast<std::uint8_t>(m)].movable) loose += object_shard::strain_weight(m); }
            return loose; });
    }
    void start() { field.configure(0, 0, w, h); answer(); }
    int run(int n) { int broke = 0; for (int i = 0; i < n && broke == 0; ++i) { answer(); broke = static_cast<int>(field.fractures().size()); } return broke; }
};
constexpr auto C = Material::ReinforcedConcrete;
}
// Test the same loading and joint positions as test_workbench_destruction_bays.
// Here nothing can hit another bay, so a secondary fracture isolates the load model.
void shared_bays(bool both) {
    Sheet s(768,512);
    s.rect(0,496,768,16,Material::GraniteBlock);
    s.rect(80,160,16,336,C); s.rect(352,160,16,336,Material::SteelPlate); s.rect(660,160,16,336,C);
    s.rect(80,152,596,8,C); s.rect(80,112,112,40,Material::SteelPlate);
    if (both) s.rect(564,112,112,40,Material::SteelPlate);
    s.start();
    s.rect(80,196,16,10,Material::Empty);
    if (both) s.rect(660,196,16,10,Material::Empty);
    s.answer(); s.answer();
    int west=0, east=0;
    for (const auto& f:s.field.fractures()) {
        check(f.upright && f.y==152,"break the loaded span, leaving the pier whole");
        if (f.x<352) ++west;
        if (f.x>=368) ++east;
        s.rect(static_cast<int>(f.x),static_cast<int>(f.y),f.upright ? 2 : f.width,f.upright ? f.width : 2,Material::Empty);
    }
    check(west==1 && east==int(both),"independent loaded arms release in the same answer");
    s.field.taken();
    check(s.run(40)==0,"no late failure after the weight comes off");
}

// An isolated corner toggles only in the reference, forcing a graph rebuild.
// Neither its load nor its routing can reach the loaded portal.
void unchanged_routes_still_feel_the_load() {
    Sheet kept(512,512), fresh(512,512);
    for (auto* s : {&kept,&fresh}) {
        s->rect(96,160,16,352,C); s->rect(352,160,16,352,C);
        s->rect(96,144,272,16,C);
        s->start();
    }
    bool failed=false;
    for (int i=0; i<32; ++i) {
        fresh.rect(0,0,1,1,i%2==0 ? C : Material::Empty);
        for (auto* s : {&kept,&fresh}) {
            if (i==2) s->rect(140,120,100,24,Material::Water);
            if (i==3) s->rect(242,146,3,3,Material::Empty);
            if (i==4) s->rect(242,146,3,3,C);
            if (i==5) s->rect(247,146,1,3,Material::Empty);
            if (i==8) s->field.strike(272,144,20000.F);
            if (i==18) s->rect(352,256,16,1,Material::Empty);
            s->field.taken();
            s->answer();
        }
        if (i==4) check(kept.field.graph_builds()==1, "reweigh a hollowed block with unchanged sides");
        if (i==5) check(kept.field.graph_builds()==2, "rebuild the exact section after cutting its face");
        const auto a=kept.field.fractures(), b=fresh.field.fractures();
        check(kept.field.worst()==fresh.field.worst() && a.size()==b.size(),"same stress with or without route reuse");
        for (std::size_t j=0; j<std::min(a.size(),b.size()); ++j)
            check(a[j].x==b[j].x && a[j].y==b[j].y && a[j].upright==b[j].upright && a[j].stress==b[j].stress,
                "same failure and ordering under changing loads");
        failed = failed || !a.empty();
    }
    check(failed,"an overloaded portal still releases");
}

// Same short brace. Strength scales capacity, bending acts on leverage
// only, and a zero-transfer seam disconnects even within one 8-cell block.
void authored_brace() {
    using namespace object_shard;
    const auto stress=[](float strength,float bend,float transfer,bool horizontal) {
        Sheet s(128,96);
        s.rect(24,32,horizontal ? 24 : 8,horizontal ? 8 : 24,C);
        StructuralPlan plan; plan.authored=true;
        plan.defaults.bending=bend;
        plan.defaults.strength=strength;
        StructuralRule fixed; fixed.fixed=true;
        plan.regions.push_back({{24,32,8,8},fixed});
        StructuralRule side; side.transfer=transfer;
        plan.regions.push_back({{35,32,13,8},side});
        plan.compile({0,0,128,96},[&](auto x,auto y) {return s.cells[static_cast<std::size_t>(y*128 + x)];});
        s.field.configure(0,0,128,96,&plan);
        s.answer();
        const auto result=horizontal ? s.field.route(44,32) : s.field.route(24,52);
        check(result.complete==(transfer>0 || !horizontal),"seam connectivity reaches only its own support");
        return result.limit_stress;
    };
    const auto normal=stress(1,1,1,true);
    check(normal>0.F && stress(2,1,1,true)==normal/2.F,"twice the strength halves utilization");
    check(stress(1,0.5F,1,true)<normal,"horizontal leverage changes bending stress");
    check(stress(1,0.5F,1,false)==stress(1,1,1,false),"a vertical load has no bending term");
    check(stress(1,1,0.5F,true)>normal,"a thinner connection has less reserve");
    check(stress(1,1,0,true)==0.F,"a zero-transfer seam cannot carry load");
}

int main() {
    authored_brace();
    shared_bays(false); shared_bays(true);
    unchanged_routes_still_feel_the_load();
    { Sheet s(512, 512); s.rect(0, 480, 512, 32, Material::GraniteBlock); s.rect(100, 200, 16, 280, C); s.rect(300, 200, 16, 280, C); s.rect(100, 184, 216, 16, C); s.start();
      check(s.run(40) == 0, "a portal stands as drawn"); s.rect(300, 300, 16, 8, Material::Empty); const auto n = s.run(60); check(n > 0, "one leg gone, the beam breaks");
      if (n > 0) { const auto f = s.field.fractures()[0]; check(f.x < 200 && f.y < 480, "it breaks by the leg that is left"); } }
    { Sheet s(512, 512); s.rect(0, 480, 512, 32, Material::GraniteBlock); s.rect(40, 100, 16, 380, C); s.rect(40, 100, 200, 12, C); s.start(); check(s.run(40) == 0, "a long bracket stands as drawn");
      s.rect(180, 60, 60, 40, Material::SteelPlate); check(s.run(60) > 0, "steel put on its end breaks it"); }
    { Sheet s(512, 512); s.rect(0, 480, 512, 32, Material::GraniteBlock); s.rect(40, 100, 16, 380, C); s.rect(200, 100, 16, 380, C); s.rect(40, 100, 176, 8, C); s.start(); check(s.run(20) == 0, "a tray stands empty");
      s.rect(56, 20, 144, 80, Material::Water); const bool water = s.run(60) > 0; s.rect(56, 20, 144, 80, Material::Mercury); check(water || s.run(60) > 0, "it breaks under what is poured in"); }
    { Sheet s(512, 512); s.rect(0, 0, 512, 512, Material::GraniteBlock); s.rect(60, 200, 390, 200, Material::Empty); s.start(); check(s.run(60) == 0, "a cave roof stands"); s.rect(60, 60, 390, 134, Material::Empty); s.rect(200, 30, 100, 30, Material::Mercury); check(s.run(100) >= 0, "a thin roof answers"); }
    { Sheet s(512, 512); s.rect(0, 480, 512, 32, Material::GraniteBlock); s.rect(240, 100, 32, 380, Material::Ice); s.start(); s.rect(200, 20, 112, 80, Material::SteelPlate); const auto ice = s.run(60); Sheet t(512, 512); t.rect(0, 480, 512, 32, Material::GraniteBlock); t.rect(240, 100, 32, 380, Material::SteelPlate); t.start(); t.rect(200, 20, 112, 80, Material::SteelPlate); const auto steel = t.run(60); std::printf("COLUMN ice broke %d, steel %d, steel feels %.2f\n", ice, steel, static_cast<double>(t.field.worst())); for (const auto& f : t.field.fractures()) std::printf("  at %lld,%lld %s %.2f\n", static_cast<long long>(f.x), static_cast<long long>(f.y), f.upright ? "upright" : "level", static_cast<double>(f.stress)); check(ice > 0 && steel == 0, "ice gives under what steel carries"); }
    for (const bool cut : {false, true}) { // The load that breaks the ice above, arriving while the World comes to rest, and after someone has touched it.
      Sheet s(512, 512); s.rect(0, 480, 512, 32, Material::GraniteBlock); s.rect(240, 100, 32, 380, Material::Ice); s.start(); s.field.settle(8);
      if (cut) s.field.settled();
      s.rect(200, 20, 112, 80, Material::SteelPlate); const auto broke = s.run(60); std::printf("SETTLE cut %d broke %d\n", cut, broke);
      check((broke > 0) == cut, cut ? "a cut ends the settling" : "what a new World settles into is what it is meant to be"); }
    for (int size : {1024, 2048}) { Sheet s(size, size); s.rect(0, size - 96, size, 96, Material::GraniteBlock);
      for (int x = 40; x + 120 < size; x += 160) for (int y = size - 96 - 40; y > size / 3; y -= 40) { s.rect(x, y, 120, 8, C); s.rect(x, y + 8, 8, 32, C); s.rect(x + 112, y + 8, 8, 32, C); }
      s.start(); check(s.run(5) == 0, "a city stands"); const auto t = std::chrono::steady_clock::now(); for (int i = 0; i < 10; ++i) { s.field.touch(50, size - 100); s.answer(); }
      std::printf("TIME %d by %d: %.2f ms an answer, %zu nodes, worst %.2f\n", size, size, std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count() / 10., s.field.nodes(), static_cast<double>(s.field.worst())); }
    std::printf("STRAIN checks %d failures %d\n", checks, failures); return failures != 0;
}
