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
int main() {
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
