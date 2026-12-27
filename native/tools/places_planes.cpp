// Writes the four planes of one GEN Places window to files, for looking at outside the game.
// places_planes OUT SEED X WIDTH [key=value ...]
#include "cybersand/generation_places.hpp"

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <map>
#include <string>
#include <vector>

using namespace cybersand::generation::places;
int main(int argc, char** argv) {
    if (argc < 5) { std::cerr << "places_planes OUT SEED X WIDTH [key=value ...]\n"; return 2; }
    const std::string out = argv[1];
    Settings s;
    s.seed = std::strtoull(argv[2], nullptr, 10);
    const int x = std::atoi(argv[3]), w = std::atoi(argv[4]);
    std::map<std::string, double*> keys{{"waterworks", &s.families[0]}, {"hillside", &s.families[1]}, {"buried", &s.families[2]}, {"wild", &s.families[3]}, {"power", &s.families[4]}, {"crossing", &s.families[5]}, {"harbour", &s.families[6]}, {"colliery", &s.families[7]},
        {"masonry", &s.eras[0]}, {"civic", &s.eras[1]}, {"concrete", &s.eras[2]}, {"relief", &s.relief}, {"scale", &s.scale}, {"wear", &s.wear},
        {"cladding", &s.cladding}, {"water", &s.water}, {"skyline", &s.skyline}, {"depth", &s.depth}, {"mixing", &s.mixing}, {"rock", &s.rock}};
    for (int i = 5; i < argc; ++i) {
        const std::string a = argv[i];
        const auto e = a.find('=');
        if (a.rfind("pin", 0) == 0 && e != std::string::npos) {                       // pin3=family,form,era  with -1 for whatever is left open
            Settings::Pin p;
            p.index = std::atoll(a.substr(3, e - 3).c_str());
            if (std::sscanf(a.c_str() + e + 1, "%d,%d,%d", &p.family, &p.form, &p.era) != 3) return 2;
            s.pins.push_back(p);
            continue;
        }
        if (e == std::string::npos || !keys.contains(a.substr(0, e))) { std::cerr << "unknown " << a << '\n'; return 2; }
        *keys[a.substr(0, e)] = std::atof(a.c_str() + e + 1);
    }
    const auto begin = std::chrono::steady_clock::now();
    const Plan plan(s);
    const auto planes = plan.raster({x, 0, w, kDepth});
    const auto done = std::chrono::steady_clock::now();
    std::cout << out << " raster ms " << std::chrono::duration<double, std::milli>(done - begin).count();
    // Written as the Workbench on this branch reads it: ID in the low byte, look in the high one.
    const auto narrow = [](Paint v) { if (id_of(v) > 255U) { std::cerr << "ID " << id_of(v) << " needs the wide format\n"; std::exit(3); } return static_cast<std::uint16_t>(id_of(v) | look_of(v) << 8U); };
    std::vector<std::uint16_t> play;
    play.reserve(planes[0].size());
    for (const auto v : planes[0]) play.push_back(narrow(v));
    std::ofstream(out + ".play", std::ios::binary).write(reinterpret_cast<const char*>(play.data()), static_cast<std::streamsize>(play.size() * 2));
    const char* names[] = {"", ".scripted.rects", ".effects.rects", ".background.rects"};
    for (std::size_t p = 1; p < kPlanes; ++p) {
        auto r = rectangles(planes[p], w, kDepth);
        for (auto& q : r) q.paint = narrow(q.paint);
        std::cout << (p == 1 ? " rects" : "/") << ' ' << r.size();
        std::ofstream(out + names[p], std::ios::binary).write(reinterpret_cast<const char*>(r.data()), static_cast<std::streamsize>(r.size() * sizeof(Rectangle)));
    }
    std::ofstream(out + ".meta.json") << "{\"w\":" << w << ",\"h\":" << kDepth << ",\"depth\":{\"scripted\":0,\"effects\":0.2,\"background\":0.8},\"fog\":0.25}";
    for (const auto& d : plan.districts(x, x + w)) std::cout << "\n  " << d.index << ' ' << family_name(d.family) << ' ' << form_name(d.family, d.form) << ' ' << era_name(d.era) << ' ' << d.x0 << ".." << d.x1 << " ground " << d.y0 << ".." << d.y1;
    std::cout << '\n';
}
