// Writes the four planes of one GEN Places window to files, for looking at outside the game.
// places_planes OUT SEED X WIDTH [key=value ...]
#include "cybersand/generation_places.hpp"

#include <chrono>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <map>
#include <string>

using namespace cybersand::generation::places;
int main(int argc, char** argv) {
    if (argc < 5) { std::cerr << "places_planes OUT SEED X WIDTH [key=value ...]\n"; return 2; }
    const std::string out = argv[1];
    Settings s;
    s.seed = std::strtoull(argv[2], nullptr, 10);
    const int x = std::atoi(argv[3]), w = std::atoi(argv[4]);
    std::map<std::string, double*> keys{{"waterworks", &s.families[0]}, {"hillside", &s.families[1]}, {"buried", &s.families[2]}, {"wild", &s.families[3]},
        {"masonry", &s.eras[0]}, {"civic", &s.eras[1]}, {"concrete", &s.eras[2]}, {"relief", &s.relief}, {"scale", &s.scale}, {"wear", &s.wear},
        {"cladding", &s.cladding}, {"water", &s.water}};
    for (int i = 5; i < argc; ++i) {
        const std::string a = argv[i];
        const auto e = a.find('=');
        if (e == std::string::npos || !keys.contains(a.substr(0, e))) { std::cerr << "unknown " << a << '\n'; return 2; }
        *keys[a.substr(0, e)] = std::atof(a.c_str() + e + 1);
    }
    const auto begin = std::chrono::steady_clock::now();
    const Plan plan(s);
    const auto planes = plan.raster({x, 0, w, kDepth});
    const auto done = std::chrono::steady_clock::now();
    std::cout << out << " raster ms " << std::chrono::duration<double, std::milli>(done - begin).count();
    std::ofstream(out + ".play", std::ios::binary).write(reinterpret_cast<const char*>(planes[0].data()), static_cast<std::streamsize>(planes[0].size() * 2));
    const char* names[] = {"", ".scripted.rects", ".effects.rects", ".background.rects"};
    for (std::size_t p = 1; p < kPlanes; ++p) {
        const auto r = rectangles(planes[p], w, kDepth);
        std::cout << (p == 1 ? " rects" : "/") << ' ' << r.size();
        std::ofstream(out + names[p], std::ios::binary).write(reinterpret_cast<const char*>(r.data()), static_cast<std::streamsize>(r.size() * sizeof(Rectangle)));
    }
    std::ofstream(out + ".meta.json") << "{\"w\":" << w << ",\"h\":" << kDepth << ",\"depth\":{\"scripted\":0,\"effects\":0.2,\"background\":0.8},\"fog\":0.25}";
    for (const auto& d : plan.districts(x, x + w)) std::cout << "\n  " << family_name(d.family) << ' ' << era_name(d.era) << ' ' << d.x0 << ".." << d.x1 << " ground " << d.y0 << ".." << d.y1;
    std::cout << '\n';
}
