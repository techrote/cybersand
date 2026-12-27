// Writes the four planes of one GEN Places window to files, for looking at outside the game.
// places_planes OUT SEED X WIDTH [key=value ...]
//   key: a setting, a shipped kind or era, or kind.NAME for any kind; pin3=KIND,VARIANT,era by number or name, -1 for whatever is
//   left open; sky=N gives that many rows above the ordinary ones; catalogue=FILE adds an author's document; dark=1 puts every light out; parts=1 lists what stands where.
// places_planes --describe [FILE]      prints everything there is to build with
#include "cybersand/generation_places.hpp"
#include "cybersand/material_finish.hpp"

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <iterator>
#include <array>
#include <map>
#include <string>
#include <vector>

using namespace cybersand::generation::places;
namespace {
std::string read(const std::string& path) { std::ifstream in(path, std::ios::binary); if (!in) { std::cerr << "cannot read " << path << '\n'; std::exit(2); } return {std::istreambuf_iterator<char>(in), {}}; }
}
int main(int argc, char** argv) try {
    if (argc > 1 && std::string(argv[1]) == "--describe") { std::cout << describe_catalogue(*(argc > 2 ? extend_catalogue(shipped_catalogue(), read(argv[2])) : shipped_catalogue())) << '\n'; return 0; }
    if (argc < 5) { std::cerr << "places_planes OUT SEED X WIDTH [key=value ...]\n"; return 2; }
    const std::string out = argv[1];
    Settings s;
    s.seed = std::strtoull(argv[2], nullptr, 10);
    const int x = std::atoi(argv[3]), w = std::atoi(argv[4]);
    std::map<std::string, double*> keys{{"waterworks", &s.families[0]}, {"hillside", &s.families[1]}, {"buried", &s.families[2]}, {"wild", &s.families[3]}, {"power", &s.families[4]}, {"crossing", &s.families[5]}, {"harbour", &s.families[6]}, {"colliery", &s.families[7]},
        {"masonry", &s.eras[0]}, {"civic", &s.eras[1]}, {"concrete", &s.eras[2]}, {"relief", &s.relief}, {"scale", &s.scale}, {"wear", &s.wear},
        {"cladding", &s.cladding}, {"water", &s.water}, {"skyline", &s.skyline}, {"depth", &s.depth}, {"mixing", &s.mixing}, {"rock", &s.rock}};
    bool dark = false, list = false;
    s.catalogue = shipped_catalogue();
    for (int i = 5; i < argc; ++i) if (const std::string a = argv[i]; a.rfind("catalogue=", 0) == 0) s.catalogue = extend_catalogue(s.catalogue, read(a.substr(10)));
    for (int i = 5; i < argc; ++i) {
        const std::string a = argv[i];
        const auto e = a.find('=');
        if (a.rfind("pin", 0) == 0 && e != std::string::npos) {                       // pin3=family,form,era  with -1 for whatever is left open
            Settings::Pin p;
            p.index = std::atoll(a.substr(3, e - 3).c_str());
            std::array<std::string, 3> v{"-1", "-1", "-1"};
            std::size_t n = 0, from = e + 1;
            while (n < 3) { const auto to = a.find(',', from); v[n++] = a.substr(from, to == std::string::npos ? to : to - from); if (to == std::string::npos) break; from = to + 1; }
            const auto count = [](const std::string& q) { return !q.empty() && (q[0] == '-' || (q[0] >= '0' && q[0] <= '9')); };
            p.family = count(v[0]) ? std::atoi(v[0].c_str()) : kind_index(*s.catalogue, v[0]);
            p.form = count(v[1]) ? std::atoi(v[1].c_str()) : variant_index(*s.catalogue, p.family, v[1]);
            p.era = count(v[2]) ? std::atoi(v[2].c_str()) : v[2] == "masonry" ? 0 : v[2] == "civic" ? 1 : 2;
            if ((!count(v[0]) && p.family < 0) || (!count(v[1]) && p.form < 0)) { std::cerr << "unknown " << a << '\n'; return 2; }
            s.pins.push_back(p);
            continue;
        }
        if (a.rfind("catalogue=", 0) == 0) continue;
        if (a == "dark=1") { dark = true; continue; }
        if (a == "parts=1") { list = true; continue; }
        if (a.rfind("edition=", 0) == 0) { s.edition = a.substr(8); continue; }
        if (a.rfind("sky=", 0) == 0) { s.sky = std::atoi(a.c_str() + 4); continue; }
        if (a.rfind("kind.", 0) == 0 && e != std::string::npos) { s.kinds[a.substr(5, e - 5)] = std::atof(a.c_str() + e + 1); continue; }
        if (e == std::string::npos || !keys.contains(a.substr(0, e))) { std::cerr << "unknown " << a << '\n'; return 2; }
        *keys[a.substr(0, e)] = std::atof(a.c_str() + e + 1);
    }
    const auto begin = std::chrono::steady_clock::now();
    const Plan plan(s);
    const int high = kDepth + s.sky;
    auto planes = plan.raster({x, -s.sky, w, high});
    if (dark) for (auto& plane : planes) for (auto& v : plane) {                      // lit glass becomes dark glass, lamps their fittings
        const int id = id_of(v), look = look_of(v);
        if (id == 72 && (look == 28 || look == 29 || look == 15)) v = 72U | 13U << 16U; else if ((id >= 77 && id <= 80) || id == 231) v = 62U | 5U << 16U;
    }
    const auto done = std::chrono::steady_clock::now();
    std::cout << out << " raster ms " << std::chrono::duration<double, std::milli>(done - begin).count();
    // Written as the Workbench reads it: ID low, ID high, finish for Play; ID and finish << 16 for the rectangles behind it.
    const auto known = [](Paint v) { if (!cybersand::material_finish::valid_value(v)) { std::cerr << "no such material and finish: " << id_of(v) << " / " << (v >> 16U) << '\n'; std::exit(3); } return v; };
    std::vector<std::uint8_t> play;
    play.reserve(planes[0].size() * 3);
    for (const auto v : planes[0]) { (void)known(v); for (const unsigned at : {0U, 8U, 16U}) play.push_back(static_cast<std::uint8_t>(v >> at & 255U)); }
    std::ofstream(out + ".play", std::ios::binary).write(reinterpret_cast<const char*>(play.data()), static_cast<std::streamsize>(play.size()));
    const char* names[] = {"", ".scripted.rects", ".effects.rects", ".background.rects"};
    for (std::size_t p = 1; p < kPlanes; ++p) {
        auto r = rectangles(planes[p], w, high);
        for (const auto& q : r) (void)known(q.paint);
        std::cout << (p == 1 ? " rects" : "/") << ' ' << r.size();
        std::ofstream(out + names[p], std::ios::binary).write(reinterpret_cast<const char*>(r.data()), static_cast<std::streamsize>(r.size() * sizeof(Rectangle)));
    }
    std::ofstream(out + ".meta.json") << "{\"paint\":2,\"w\":" << w << ",\"h\":" << high << ",\"sky\":" << s.sky << ",\"depth\":{\"scripted\":0,\"effects\":0.2,\"background\":0.8},\"fog\":0.25}";
    for (const auto& d : plan.districts(x, x + w)) std::cout << "\n  " << d.index << ' ' << d.kind << ' ' << d.variant << ' ' << era_name(d.era) << ' ' << d.x0 << ".." << d.x1 << " ground " << d.y0 << ".." << d.y1;
    std::cout << '\n';
    if (list) for (const auto& p : plan.parts(x, x + w)) std::cout << "    " << p.id << ' ' << p.module << " on " << p.on << ' ' << p.x - x << ',' << p.y + s.sky << ' ' << p.width << 'x' << p.height << (p.bearing.empty() ? "" : " bears " + std::to_string(p.bearing[0].x) + "," + std::to_string(p.bearing[0].y)) << (p.cover.empty() ? "" : " cover " + std::to_string(p.cover[0].x) + "," + std::to_string(p.cover[0].y)) << '\n';
} catch (const std::exception& error) { std::cerr << error.what() << '\n'; return 1; }
