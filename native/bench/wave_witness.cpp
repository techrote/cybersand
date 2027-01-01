// WAVEFLOW RENAISSANCE II behavioural witness: what Water looks like, tick by tick.
//
// Runs one scene on the real native World under a named profile and writes what
// a player would see as numbers (per-tick CSV, distributions) and as pictures.
// tools/water_renaissance/witness.py turns two sets of these into a verdict.
// Uses only the public World API. Not part of engine builds.
//
// usage: wave_witness SCENE [key=value ...]      wave_witness list
//   profile  game (shipped default) | hyb | raw | fast          default game
//   workers=N  ticks=N   default 2 workers and the scene's own length
//   perturb=N  0 none; 1-9 and 11-16 are small changes of the start (see perturb())
//   csv=PATH   one row per tick          dist=PATH   histograms over the run
//   frames=PREFIX  frameevery=N  crop=x,y,w,h        PPM pictures
//   look=engine    draw cells with World::copy_rgba, whose stable speckle turns a
//                  part-full cell into a hole; the default shades them instead
//   spacetime=PATH  the first surface span over time, one picture row per tick
//   phys=N     physical_state_hash every N ticks (0 never)      default 25
//   headflow=N  level connected Water inside the fixture (Busy Worlds uses 16)
//   settling=N  let undisturbed Water lose its waves after N ticks (0, as shipped)
//   w.FIELD / ws.FIELD override Wave and spill fields
//   dump=x,y,w,h dumptick=N   print stored mass around a place
//
// Every column of the CSV is explained once, in COLUMNS below.
#include "cybersand/wave_character.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <bit>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <deque>
#include <fstream>
#include <map>
#include <memory>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;

namespace {

// The plain meaning of each per-tick number. "cells" of Water are units / 255.
constexpr const char* COLUMNS =
    "tick,"          // completed ticks since the start
    "open,"          // 1 once the gate has opened
    "total,"         // all Water in the World in units: resting, falling, overfill and parcels
    "moved,"         // cells the World reports as changed in this tick; 0 means nothing moved
    "solved,"        // chunks the solver visited (cost, never judged)
    "parcels,"       // ballistic parcels in flight
    "parcel_units,"  // Water they carry
    "source,"        // cells of Water still in the vessel
    "out,"           // outlet throughput: cells of Water the vessel lost in this tick
    "air,"           // cells of Water in the open air below the outlet
    "wet_rows,"      // share of the open-air rows that hold any Water: 1 is an unbroken fall
    "width,"         // mean number of wet cells across a wet open-air row
    "packets,"       // separate packets in the stream: runs of wet rows with dry rows between them
    "gate_mass,"     // cells of Water in a six-row window under the outlet, the depth Water falls per tick
    "blobs,"         // detached pieces of Water in the open air (8-connected, 32 units or more, parcels included)
    "blobs_big,"     // those of 8 cells or more
    "blob_max,"      // cells in the largest detached piece
    "beads,"         // dense packets in the open air: connected cells five eighths full or more; the stream around them holds half
    "bead_share,"    // share of the airborne Water that is in such cells
    "curtain_run,"   // longest unbroken vertical run of cells at least three eighths full in the open air
    "reach,"         // columns from the outlet within which 99% of the airborne Water lies
    "over,"          // cells of Water held above one full cell anywhere (pressure stored as overfill)
    "over_max,"      // units in the fullest single cell
    "rough,"         // surface roughness: RMS of the surface minus its own 9-column mean, in cells
    "teeth,"         // surface teeth per 100 columns: crests standing a cell above both sides 3 columns away
    "stalk,"         // tallest thin column above the median surface within 12 columns, in cells
    "cut_cells,"     // nearly empty cells under the surface beside nearly full ones (dark cuts)
    "cut_run,"       // tallest such cut in rows
    "seam,"          // cells less than nine tenths full, three rows or more under the surface
    "front,"         // furthest wet column of the first surface span, from its start
    "bore,"          // furthest column of that span where the Water is at least 4 cells deep
    "uneven,"        // highest minus lowest column of Water in that span, in cells
    "p0,p1,p2,p3,"   // Water height in cells at the scene's probes (0 when unused)
    "under_body,"    // cells of Water stored under moving bodies
    "caught,"        // parcels hanging inside a moving body
    "sunk,"          // parcels held inside standing Water, unable to join it
    "cells,phys";    // hash of every cell and parcel; the World's own physical hash

std::map<std::string, std::string> g;
long long num(const std::string& k, long long d) { auto it = g.find(k); return it == g.end() ? d : std::stoll(it->second); }
std::string str(const std::string& k, const std::string& d) { auto it = g.find(k); return it == g.end() ? d : it->second; }
void require(bool ok, const std::string& what) { if (!ok) throw std::runtime_error(what); }

struct Rect { int x, y, w, h; Material m; };
struct Box { int x = 0, y = 0, w = 0, h = 0; };
// A body that follows straight legs: at tick t0 it stands at (x0,y0), at t1 at (x1,y1).
struct Leg { int t0; double x0, y0; int t1; double x1, y1; };
struct Hull { int w, h; std::vector<Leg> legs; bool present_outside = true; };
// A stretch of surface standing on a bed. `down` is the side the outlet is on.
// `hanging` spans lie on a shelf: the surface is looked for from above and
// measured from the fixed row `bed`, whatever the shape underneath.
struct Span { int x0, x1, bed, top, down; bool hanging = false; };
struct Scene {
    int width = 0, height = 0, ticks = 600, open = 20;
    std::vector<Rect> rects, gate; // the gate is removed after `open` ticks, -1 never
    std::vector<Hull> hulls;
    Box source, air, stream;       // stream: the part of `air` straight under the outlet
    int outlet = 0;                // column spray is measured from
    std::vector<Span> spans;
    std::vector<Box> probes;       // Water height averaged over the box's columns
    bool quiet = false;            // a negative control: nothing may move
};

constexpr auto W = Material::Wall;
constexpr auto Wt = Material::Water;

void walls(Scene& s, int w, int h, int side = 4, int bottom = 8) {
    s.width = w; s.height = h;
    s.rects.push_back({0, 0, side, h, W}); s.rects.push_back({w - side, 0, side, h, W});
    s.rects.push_back({0, h - bottom, w, bottom, W});
}

// A vessel over a deep basin that drains through a neck `neck` wide and `len` long.
Scene vessel(int neck, int len, bool lid) {
    Scene s;
    walls(s, 240, 720);
    const int floor = 200, left = 40, right = 200, mid = 120;
    s.rects.push_back({left - 8, 40, 8, floor - 40 + 8, W}); s.rects.push_back({right, 40, 8, floor - 40 + 8, W});
    s.rects.push_back({left, floor, right - left, 8, W});
    if (len > 8) s.rects.push_back({mid - neck / 2 - 6, floor + 8, neck + 12, len - 8, W});
    if (lid) s.rects.push_back({left, 52, right - left, 8, W});
    s.rects.push_back({left, 60, right - left, 140, Wt});
    s.gate.push_back({mid - neck / 2, floor, neck, len, W});
    s.source = {left, 0, right - left, floor + len};
    s.air = {4, floor + len, 232, 600 - floor - len};
    s.stream = {mid - neck / 2 - 2, floor + len, neck + 4, 600 - floor - len};
    s.outlet = mid;
    s.spans.push_back({left, right, floor, 0, 0});
    s.probes = {{left, 0, 40, floor}, {mid - 4, 0, 8, floor}};
    s.ticks = neck <= 3 ? 1600 : 1200;
    return s;
}

// A reservoir on a ledge beside a long drop.
Scene ledge(int depth) {
    Scene s;
    walls(s, 640, 560);
    const int top = 220, lip = 320;
    s.rects.push_back({0, top, lip, 560 - top, W});
    s.rects.push_back({4, top - depth, lip - 4, depth, Wt});
    s.gate.push_back({lip, top - depth - 16, 2, depth + 16, W});
    s.source = {0, 0, lip, top};
    s.air = {lip, top - depth, 316, 440 - top + depth};
    s.stream = {lip, top, 40, 440 - top};
    s.outlet = lip;
    s.spans.push_back({4, lip - 8, top, 0, 1});
    s.probes = {{lip - 4, 0, 4, top}, {lip - 64, 0, 32, top}, {8, 0, 32, top}};
    s.ticks = 1200;
    return s;
}

// A closed tank 640 long with a raised block at either end.
Scene crossing(bool left, bool right) {
    Scene s;
    walls(s, 648, 160);
    s.rects.push_back({4, 104, 640, 48, Wt});
    if (left) s.rects.push_back({4, 96, 40, 8, Wt});
    if (right) s.rects.push_back({604, 96, 40, 8, Wt});
    s.spans.push_back({4, 644, 152, 0, 0});
    s.probes = {{100, 0, 4, 152}, {322, 0, 4, 152}, {544, 0, 4, 152}};
    s.source = {0, 0, 648, 152};
    s.ticks = 900; s.open = 0;
    return s;
}

Scene make_scene(const std::string& name) {
    Scene s;
    if (name == "glug3") return vessel(3, 8, false);
    if (name == "glug5") return vessel(5, 8, false);
    if (name == "glug9") return vessel(9, 8, false);
    if (name == "glug16") return vessel(16, 8, false);
    if (name == "glug5seal") return vessel(5, 8, true);
    if (name == "glug5long") return vessel(5, 48, false);
    if (name == "funnel") { // a cone narrows to a neck 5 wide
        s = vessel(5, 8, false);
        for (int y = 0; y < 64; ++y) { s.rects.push_back({40, 136 + y, 1 + y * 77 / 64, 1, W}); s.rects.push_back({199 - y * 77 / 64, 136 + y, 1 + y * 77 / 64, 1, W}); }
        return s;
    }
    if (name == "lowhead") { // shallow Water over a neck 5 wide: the last third of every drain, held longer
        s = vessel(5, 8, false);
        for (auto& r : s.rects) if (r.m == Wt) r = {40, 184, 160, 16, Wt};
        return s;
    }
    if (name == "baffle") { // staggered shelves inside the vessel's throat
        s = vessel(5, 8, false);
        s.rects.push_back({40, 150, 74, 6, W}); s.rects.push_back({120, 150, 80, 6, W});
        s.rects.push_back({40, 176, 90, 6, W}); s.rects.push_back({136, 176, 64, 6, W});
        s.spans = {{40, 112, 150, 0, 1}, {122, 200, 150, 0, -1}};
        for (const int y : {156, 182}) s.rects.push_back({40, y, 160, y == 156 ? 20 : 18, Material::Empty});
        return s;
    }
    if (name == "slot") { // a slot 5 high low in a side wall
        walls(s, 480, 720);
        s.rects.push_back({4, 200, 164, 8, W}); s.rects.push_back({164, 40, 8, 168, W}); s.rects.push_back({4, 60, 160, 140, Wt});
        s.gate.push_back({164, 194, 8, 5, W});
        s.source = {0, 0, 172, 208}; s.outlet = 172; s.air = {172, 194, 304, 446}; s.stream = {172, 208, 40, 430};
        s.spans.push_back({4, 164, 200, 0, 1});
        s.probes = {{4, 0, 40, 200}, {156, 0, 8, 200}};
        s.ticks = 1200;
        return s;
    }
    if (name == "chain") { // three rooms that leak into each other through holes 4 wide
        walls(s, 240, 720);
        for (int k = 0; k < 3; ++k) {
            const int y = 100 + k * 110, hole = k % 2 ? 84 : 150;
            s.rects.push_back({4, y, hole - 4, 8, W}); s.rects.push_back({hole + 4, y, 232 - hole, 8, W});
        }
        s.rects.push_back({4, 40, 232, 60, Wt}); s.gate.push_back({150, 100, 4, 8, W});
        s.source = {0, 0, 240, 328}; s.outlet = 152; s.air = {4, 328, 232, 300}; s.stream = {146, 328, 12, 300};
        s.spans.push_back({4, 120, 210, 108, 0}); s.spans.push_back({100, 236, 320, 218, 0});
        s.probes = {{8, 0, 40, 100}, {20, 108, 40, 102}, {180, 218, 40, 102}};
        s.ticks = 1600;
        return s;
    }
    if (name == "neckshut") { s = vessel(5, 8, false); s.open = -1; s.ticks = 200; s.quiet = true; return s; }
    if (name == "neckblock") { // the neck is open, but a body stands in it
        s = vessel(5, 8, false); s.ticks = 200; s.quiet = true;
        s.hulls.push_back({5, 8, {{0, 118, 200, 100000, 118, 200}}});
        return s;
    }
    if (name == "shutter") { // a body closes and opens the neck again and again
        s = vessel(5, 8, false); s.ticks = 900;
        Hull h{20, 4, {}};
        for (int k = 0; k < 6; ++k) { h.legs.push_back({60 + k * 150, 110, 208, 120 + k * 150, 110, 208}); h.legs.push_back({121 + k * 150, 150, 208, 209 + k * 150, 150, 208}); }
        s.hulls.push_back(h);
        return s;
    }
    if (name == "ledge") return ledge(96);
    if (name == "ledge12") { s = ledge(12); s.ticks = 900; return s; }
    if (name == "gateshut") { s = ledge(96); s.open = -1; s.ticks = 200; s.quiet = true; return s; }
    if (name == "tank" || name == "still") { // the returning wave of #1015
        walls(s, 392, 160);
        s.rects.push_back({4, 104, 384, 48, Wt});
        if (name == "tank") s.rects.push_back({4, 96, 32, 8, Wt});
        s.spans.push_back({4, 388, 152, 0, 0});
        s.probes = {{8, 0, 8, 152}, {98, 0, 4, 152}, {370, 0, 4, 152}};
        s.source = {0, 0, 392, 152};
        s.ticks = name == "tank" ? 1200 : 200; s.open = 0; s.quiet = name == "still";
        return s;
    }
    if (name == "cross") return crossing(true, true);
    if (name == "crossleft") return crossing(true, false);
    if (name == "crossright") return crossing(false, true);
    if (name == "vessels") { // two shafts joined by a low channel
        walls(s, 200, 300);
        s.rects.push_back({98, 16, 4, 268, W});
        s.rects.push_back({4, 92, 94, 200, Wt}); s.rects.push_back({102, 252, 94, 40, Wt});
        s.source = {0, 0, 98, 292};
        s.probes = {{4, 0, 94, 292}, {102, 0, 94, 292}};
        s.spans.push_back({102, 196, 292, 0, 0}); s.spans.push_back({4, 98, 292, 0, 0});
        s.ticks = 1500; s.open = 0;
        return s;
    }
    if (name == "pools") { // a tank that fills three pools, each spilling into the next
        walls(s, 560, 560);
        s.rects.push_back({4, 140, 170, 8, W}); s.rects.push_back({4, 40, 166, 100, Wt});
        s.gate.push_back({170, 20, 4, 120, W});
        for (int k = 0; k < 3; ++k) {
            const int x = 160 + k * 110, y = 230 + k * 90;
            s.rects.push_back({x, y, 130, 8, W}); s.rects.push_back({x, y - 80, 6, 80, W}); s.rects.push_back({x + 124, y - 18, 6, 18, W});
            s.probes.push_back({x + 40, y - 84, 60, 84});
            s.spans.push_back({x + 40, x + 116, y, y - 84, 1});
        }
        s.source = {0, 0, 170, 140}; s.outlet = 510;
        s.air = {510, 392, 46, 110}; s.stream = {510, 410, 46, 92};
        s.ticks = 1500;
        return s;
    }
    if (name == "sheet") { // a shallow sheet runs along a floor into a deep pool
        walls(s, 720, 240);
        s.rects.push_back({4, 120, 396, 112, W}); s.rects.push_back({400, 120, 316, 112, Wt});
        s.rects.push_back({4, 60, 116, 60, Wt}); s.rects.push_back({120, 30, 4, 84, W});
        s.gate.push_back({120, 114, 4, 6, W});
        s.source = {0, 0, 120, 120};
        s.spans.push_back({128, 396, 120, 0, 1}); s.spans.push_back({404, 716, 232, 0, 0});
        s.probes = {{360, 0, 24, 120}, {392, 0, 8, 120}, {400, 0, 8, 232}, {520, 0, 32, 232}};
        s.ticks = 1200;
        return s;
    }
    if (name == "plug") { // a wide tank over a small drain
        walls(s, 256, 480);
        s.rects.push_back({0, 200, 126, 4, W}); s.rects.push_back({130, 200, 126, 4, W});
        s.rects.push_back({4, 104, 248, 96, Wt});
        s.gate.push_back({126, 200, 4, 4, W});
        s.source = {0, 0, 256, 204}; s.air = {4, 204, 248, 160}; s.stream = {124, 204, 8, 160}; s.outlet = 128;
        s.spans.push_back({4, 252, 200, 0, 0});
        s.probes = {{126, 0, 4, 200}, {20, 0, 40, 200}};
        s.ticks = 1500;
        return s;
    }
    if (name == "hull") { // a half-sunk hull crosses a pool, stops, and waits
        walls(s, 640, 240);
        s.rects.push_back({4, 132, 632, 100, Wt});
        s.hulls.push_back({60, 24, {{0, 40, 120, 20, 40, 120}, {21, 40, 120, 420, 520, 120}, {421, 520, 120, 100000, 520, 120}}});
        s.spans.push_back({4, 636, 232, 0, 0});
        s.source = {0, 0, 640, 232};
        s.probes = {{12, 0, 8, 232}, {300, 0, 8, 232}, {620, 0, 8, 232}};
        s.ticks = 900; s.open = 20;
        return s;
    }
    if (name == "plunge") { // a block drops into a pool, rests under water and is pulled out
        walls(s, 400, 240);
        s.rects.push_back({4, 132, 392, 100, Wt});
        s.hulls.push_back({48, 48, {{0, 176, 40, 20, 176, 40}, {21, 176, 40, 90, 176, 160}, {91, 176, 160, 250, 176, 160}, {251, 176, 160, 330, 176, 40}, {331, 176, 40, 100000, 176, 40}}});
        s.spans.push_back({4, 396, 232, 0, 0});
        s.source = {0, 0, 400, 232};
        s.air = {4, 0, 392, 120}; s.stream = {176, 0, 48, 120}; s.outlet = 200;
        s.probes = {{12, 0, 8, 232}, {240, 0, 8, 232}, {380, 0, 8, 232}};
        s.ticks = 900; s.open = 20;
        return s;
    }
    if (name == "dam") { // a tall block collapses onto a dry floor
        walls(s, 1040, 240);
        s.rects.push_back({4, 72, 128, 160, Wt}); s.gate.push_back({132, 40, 4, 192, W});
        s.source = {0, 0, 132, 232};
        s.air = {136, 40, 900, 150}; s.stream = {136, 40, 64, 150}; s.outlet = 132;
        s.spans.push_back({140, 1036, 232, 0, 1}); s.spans.push_back({4, 132, 232, 0, 1});
        s.probes = {{100, 0, 24, 232}, {200, 0, 24, 232}, {600, 0, 24, 232}, {1000, 0, 24, 232}};
        s.ticks = 900;
        return s;
    }
    if (name == "wedge") { // a sloping surface is let go
        walls(s, 640, 160);
        for (int x = 4; x < 260; ++x) if (const int hgt = 64 * (260 - x) / 256; hgt > 0) s.rects.push_back({x, 152 - hgt, 1, hgt, Wt});
        s.spans.push_back({4, 636, 152, 0, 1});
        s.source = {0, 0, 260, 152};
        s.probes = {{8, 0, 16, 152}, {250, 0, 16, 152}, {600, 0, 16, 152}};
        s.ticks = 900; s.open = 0;
        return s;
    }
    if (name == "splash") { // a block of Water drops into a pool that then has to come to rest
        walls(s, 400, 220);
        s.rects.push_back({4, 164, 392, 48, Wt}); s.rects.push_back({120, 40, 32, 32, Wt});
        s.spans.push_back({4, 396, 212, 0, 0});
        s.source = {0, 0, 400, 212};
        s.air = {4, 0, 392, 150}; s.stream = {120, 0, 32, 150}; s.outlet = 136;
        s.probes = {{8, 0, 16, 212}, {132, 0, 8, 212}, {372, 0, 16, 212}};
        s.ticks = 4000; s.open = 0;
        return s;
    }
    if (name == "puddle") { // a little Water dropped on a dry flat floor
        walls(s, 400, 120);
        s.rects.push_back({180, 60, 40, 12, Wt});
        s.spans.push_back({4, 396, 112, 0, 0});
        s.source = {0, 0, 400, 112};
        s.probes = {{196, 0, 8, 112}, {60, 0, 40, 112}};
        s.ticks = 4000; s.open = 0;
        return s;
    }
    if (name == "silly" || name == "adv2") { // the owner's own canvases
        const std::string file = "native/bench/data/pf_renaissance/" + std::string(name == "silly" ? "water-silly" : "water-silly-adv2") + "-canvas.txt";
        std::ifstream in(str("file", file));
        require(static_cast<bool>(in >> s.width >> s.height), "canvas header: run from the repository root or pass file=PATH");
        const int cw = s.width, ch = s.height;
        walls(s, cw + 16, ch + 8, 8, 8); // the canvas edge holds Water, as the Workbench frame does
        int x = 0, y = 0, w = 0, h = 0, m = 0;
        while (in >> x >> y >> w >> h >> m) s.rects.push_back({x + 8, y, w, h, static_cast<Material>(m)});
        s.source = {384, 0, 460, 420};
        s.spans.push_back({400, 820, 420, 0, -1, true});
        s.probes = {{392, 0, 8, 420}, {560, 0, 40, 420}, {780, 0, 40, 420}};
        if (name == "silly") { s.air = {8, 384, 374, 520}; s.stream = {362, 384, 20, 520}; s.outlet = 382; }  // off the open end of the shelf
        else { s.air = {700, 676, 130, 26}; s.stream = {756, 676, 20, 26}; s.outlet = 765; }                 // under the slot in the lower floor
        s.ticks = 900; s.open = 0;
        return s;
    }
    throw std::runtime_error("unknown scene " + name);
}

constexpr const char* SCENES[] = {
    "glug3", "glug5", "glug9", "glug16", "glug5seal", "glug5long", "funnel", "lowhead", "baffle", "slot", "chain", "shutter", "ledge", "ledge12", "tank", "cross",
    "crossleft", "crossright", "vessels", "pools", "sheet", "plug", "hull", "plunge", "dam", "wedge", "splash", "puddle",
    "silly", "adv2", "neckshut", "neckblock", "gateshut", "still"};

// Mirrors CyberNativeCellWorld::select_gameplay_water, the shipped default.
void gameplay(WaveFlowConfig& wave) {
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
    X(flux_smoothing) X(floor_gain) X(rest_ripple) X(rest_ripple_ticks) \
    X(lod) X(lod_near) X(lod_far) X(lod_band) X(lod_hold) X(lod_lively) X(lod_far_period) X(lod_crumb) X(lod_crumb_limit)
#define SPILL_FIELDS(X) X(fall) X(share_shift) X(draw) X(deep_draw) X(draw_head) X(stream) X(launch_min) \
    X(launch_budget) X(launch_speed) X(stream_share) X(catch_falling) X(stream_draw) X(sheet_rate) \
    X(coyote_ticks) X(full_face)

// The same profile table as wave_renaissance.cpp, so cost and character name the same laws.
WorldConfig make_config(const std::string& profile, int width, int height, int workers) {
    WorldConfig cfg;
    const auto cols = static_cast<std::size_t>((width + 127) / 128 + 2), rows = static_cast<std::size_t>((height + 127) / 128 + 2);
    cfg.maximum_chunk_count = std::max<std::size_t>(128, cols * rows);
    cfg.active_chunk_capacity = cfg.maximum_chunk_count;
    cfg.active_core_capacity = std::max<std::size_t>(1024, cfg.maximum_chunk_count * 4);
    cfg.initial_chunk_reserve = cfg.maximum_chunk_count;
    cfg.worker_threads = static_cast<std::uint32_t>(workers);
    cfg.parallel_job_threshold = 2;
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 1; request[22] = 0;
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    require(decoded.accepted(), "policy refused");
    cfg.liquid_solver_policy = *decoded.policy;
    auto& wave = cfg.wave_flow;
    if (profile == "raw") wave.enabled = true;
    else gameplay(wave);
    if (profile == "game" || profile == "fast") cfg.ballistic_water.enabled = true;
    if (profile == "fast") {
        wave.coast = 256; wave.substeps = 3; wave.spill.launch_speed = 512; wave.spill.launch_budget = 1024;
        cfg.ballistic_water.capacity = 32768;
    } else if (profile == "hyb") {
        wave.spill.launch_budget = 0; wave.spill.sheet_rate = 0; wave.spill.full_face = 0; wave.spill.coyote_ticks = 0;
        wave.hybrid.enabled = 1; wave.flux_smoothing = 64;
    } else require(profile == "raw" || profile == "game", "unknown profile " + profile);
#define SET_WAVE(F) if (g.count("w." #F)) wave.F = static_cast<std::int32_t>(num("w." #F, 0));
#define SET_SPILL(F) if (g.count("ws." #F)) wave.spill.F = static_cast<std::int32_t>(num("ws." #F, 0));
    WAVE_FIELDS(SET_WAVE)
    SPILL_FIELDS(SET_SPILL)
    if (g.count("w.substeps")) wave.substeps = static_cast<std::uint8_t>(num("w.substeps", 1));
    // c.life, c.flow, c.spray, c.glug, c.rest: the understandable directions, -100 to 100.
    wave = shape_wave(wave, {static_cast<std::int32_t>(num("c.life", 0)), static_cast<std::int32_t>(num("c.flow", 0)),
                             static_cast<std::int32_t>(num("c.spray", 0)), static_cast<std::int32_t>(num("c.glug", 0)),
                             static_cast<std::int32_t>(num("c.rest", 0))});
    return cfg;
}

// Small changes of the start that a player would never notice. They tell apart
// what the law decides from what chance decides. 1-9 set the tolerances,
// 11-16 are kept back to test them.
struct Start { int ox = 0, oy = 0, late = 0; std::vector<std::pair<int, int>> add, remove; }; // add/remove: per mille of the source's width
Start perturb(long long n) {
    switch (n) {
    case 0: return {};
    case 1: return {0, 0, 0, {{310, 1}}, {}};
    case 2: return {0, 0, 0, {}, {{620, 1}}};
    case 3: return {1, 0, 0, {}, {}};
    case 4: return {37, 0, 0, {}, {}};
    case 5: return {0, 1, 0, {}, {}};
    case 6: return {0, 0, 1, {{850, 1}}, {}};
    case 7: return {0, 0, 0, {{150, 1}, {700, 1}}, {}};
    case 8: return {64, 19, 0, {}, {}};
    case 9: return {2, 0, 0, {}, {{440, 1}}};
    case 11: return {5, 0, 0, {}, {}};
    case 12: return {0, 0, 0, {{520, 1}}, {}};
    case 13: return {0, 0, 0, {}, {{270, 1}}};
    case 14: return {0, 7, 1, {}, {}};
    case 15: return {90, 0, 0, {{930, 1}}, {}};
    case 16: return {0, 0, 0, {{60, 1}, {480, 1}}, {}};
    default: throw std::runtime_error("unknown perturbation");
    }
}

struct Hist {
    const char* name; std::vector<double> edges; std::vector<double> count;
    Hist(const char* n, std::vector<double> e) : name(n), edges(std::move(e)), count(edges.size() + 1, 0.0) {}
    void add(double v, double weight = 1) {
        count[static_cast<std::size_t>(std::upper_bound(edges.begin(), edges.end(), v) - edges.begin())] += weight;
    }
};
std::vector<double> steps(double from, double to, double by) { std::vector<double> v; for (int k = 0; from + k * by <= to + 1e-9; ++k) v.push_back(std::round((from + k * by) * 1000) / 1000); return v; }

struct Hash { // order-dependent 64-bit mix, good enough to notice any changed cell
    std::uint64_t h = 0x9e3779b97f4a7c15ULL;
    void add(std::uint64_t v) { h = std::rotl(h ^ v, 27) * 0x9fb21c651e98df25ULL; h ^= h >> 29; }
};

struct Grid { // one tick, copied out of the World
    int w = 0, h = 0;
    std::vector<World::StoredCellValue> cell;
    std::vector<std::uint16_t> body;    // body standing on the cell, 0 none
    std::vector<std::uint16_t> flying;  // units in parcels over the cell
    [[nodiscard]] std::size_t at(int x, int y) const { return static_cast<std::size_t>(y) * static_cast<std::size_t>(w) + static_cast<std::size_t>(x); }
    [[nodiscard]] int mass(int x, int y) const { const auto i = at(x, y); return cell[i].material == Wt && body[i] == 0 ? cell[i].state_a : 0; }
    [[nodiscard]] bool water(int x, int y) const { const auto i = at(x, y); return cell[i].material == Wt && body[i] == 0; }
    [[nodiscard]] bool solid(int x, int y) const { const auto i = at(x, y); return body[i] != 0 || (cell[i].material != Wt && cell[i].material != Material::Empty); }
    std::vector<int> units;             // Water to be seen over the cell: resting, falling and flying
    [[nodiscard]] int wet(int x, int y) const { return units[at(x, y)]; }
};

// The visible surface of one column: rows of Water standing on the bed without a
// gap, the topmost one counted by how full it is. Falling Water that touches the
// surface joins it, so spans keep clear of landing places.
double surface_height(const Grid& v, int x, const Span& s, int* bed_out = nullptr, int* top_out = nullptr) {
    int y = s.bed - 1, bed = 0, top = 0;
    if (s.hanging) {
        const auto deep = [&](int at) { for (int k = 0; k < 4; ++k) if (at + k >= s.bed || !v.water(x, at + k)) return false; return true; };
        for (top = s.top; top < s.bed && !deep(top);) ++top;
        for (bed = top; bed < s.bed && v.water(x, bed);) ++bed;
    } else {
        while (y > s.top && v.solid(x, y)) --y;
        bed = y + 1;
        while (y >= s.top && v.water(x, y)) --y;
        top = y + 1;
    }
    if (bed_out) *bed_out = bed;
    if (top_out) *top_out = top;
    if (top >= bed) return 0;
    return static_cast<double>(s.bed - top - 1) + std::min(255, v.mass(x, top)) / 255.0;
}

void write_ppm(const std::string& path, int w, int h, const std::vector<std::uint8_t>& rgb) {
    std::ofstream out(path, std::ios::binary);
    require(static_cast<bool>(out), "cannot write " + path);
    out << "P6\n" << w << ' ' << h << "\n255\n";
    out.write(reinterpret_cast<const char*>(rgb.data()), static_cast<std::streamsize>(rgb.size()));
}

void write_frame(const World& w, int ox, int oy, const Grid& v, Box crop, const std::string& prefix, long long t) {
    std::vector<std::uint8_t> drawn;
    if (str("look", "") == "engine") {
        drawn.resize(static_cast<std::size_t>(crop.w) * static_cast<std::size_t>(crop.h) * 4U);
        w.copy_rgba({ox + crop.x, oy + crop.y, crop.w, crop.h}, drawn, static_cast<std::size_t>(crop.w) * 4U);
    }
    std::vector<std::uint8_t> rgb;
    rgb.reserve(static_cast<std::size_t>(crop.w) * static_cast<std::size_t>(crop.h) * 3U);
    for (int y = crop.y; y < crop.y + crop.h; ++y) for (int x = crop.x; x < crop.x + crop.w; ++x) {
        const auto i = v.at(x, y);
        std::array<int, 3> c{14, 16, 24};
        if (v.body[i] != 0) c = {196, 120, 60};
        else if (!drawn.empty()) { const auto* p = &drawn[(static_cast<std::size_t>(y - crop.y) * static_cast<std::size_t>(crop.w) + static_cast<std::size_t>(x - crop.x)) * 4U]; c = {p[0], p[1], p[2]}; }
        else if (v.cell[i].material == Wt) { const int q = std::min<int>(255, v.cell[i].state_a); c = {16 + q / 12, 44 + q / 2, 84 + q * 160 / 255}; }
        else if (v.cell[i].material != Material::Empty) c = {112, 108, 104};
        if (v.flying[i] != 0 && v.body[i] == 0 && v.cell[i].material == Material::Empty) { // as in the game, parcels show only in open air
            const int q = std::min<int>(255, v.flying[i]); c = {90 + q / 3, 160 + q / 4, 215 + q / 7}; }
        for (const int k : c) rgb.push_back(static_cast<std::uint8_t>(std::min(255, k)));
    }
    char tail[32]; std::snprintf(tail, sizeof tail, "-t%05lld.ppm", t);
    write_ppm(prefix + tail, crop.w, crop.h, rgb);
}

double rms_minus_mean(const std::vector<double>& h, std::vector<double>& residual) {
    const int n = static_cast<int>(h.size());
    residual.assign(h.size(), 0.0);
    double sum = 0; int count = 0;
    for (int i = 4; i < n - 4; ++i) {
        double mean = 0, low = 1e9;
        for (int k = -4; k <= 4; ++k) { mean += h[static_cast<std::size_t>(i + k)]; low = std::min(low, h[static_cast<std::size_t>(i + k)]); }
        if (low < 2.0) continue; // the front of a spill is a step, not a ripple
        const double r = h[static_cast<std::size_t>(i)] - mean / 9.0;
        residual[static_cast<std::size_t>(i)] = r;
        sum += r * r; ++count;
    }
    return count ? std::sqrt(sum / count) : 0.0;
}

} // namespace

int main(int argc, char** argv) {
    try {
        require(argc >= 2, "usage: wave_witness SCENE [key=value ...]");
        const std::string name = argv[1];
        if (name == "list") { for (const auto* s : SCENES) std::printf("%s\n", s); return 0; }
        for (int i = 2; i < argc; ++i) {
            const std::string a = argv[i];
            const auto eq = a.find('=');
            require(eq != std::string::npos, "bad argument " + a);
            g[a.substr(0, eq)] = a.substr(eq + 1);
        }
        const auto s = make_scene(name);
        const auto start = perturb(num("perturb", 0));
        const auto profile = str("profile", "game");
        const long long ticks = num("ticks", s.ticks), open = s.open < 0 ? -1 : s.open + start.late;
        World w(make_config(profile, s.width + start.ox, s.height + start.oy, static_cast<int>(num("workers", 2))));
        w.reserve_region({0, 0, s.width + start.ox, s.height + start.oy});
        const auto put = [&](int x, int y, Material m) { w.set(x + start.ox, y + start.oy, m); };
        for (const auto* list : {&s.rects, &s.gate}) for (const auto& r : *list)
            for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) put(x, y, r.m);
        for (const bool adding : {true, false}) for (const auto& [at, unused] : adding ? start.add : start.remove) {
            (void)unused;
            const auto read = [&](int x, int y) { return w.get(x + start.ox, y + start.oy); };
            bool done = false; // the first place at or after that share of the width where Water has air above it
            for (int k = 0; k < s.source.w && !done; ++k) {
                const int x = s.source.x + (s.source.w * at / 1000 + k) % s.source.w;
                for (int y = s.source.y + 1; y < s.source.y + s.source.h; ++y) {
                    if (read(x, y) != Wt) continue;
                    if (read(x, y - 1) == Material::Empty) { put(x, adding ? y - 1 : y, adding ? Wt : Material::Empty); done = true; }
                    break;
                }
            }
            if (!done && adding) { // a sealed vessel has no free surface: take a cell from its middle instead
                put(s.source.x + s.source.w * at / 1000, s.source.y + s.source.h / 2, Material::Empty);
            }
        }
        if (const auto head = num("headflow", 0); head != 0) {
            w.set_simulation_region(RectI64{0, 0, s.width + start.ox, s.height + start.oy});
            require(head > 0 && head <= 255 && w.set_head_flow(Wt, static_cast<std::uint8_t>(head)), "headflow refused");
        }
        if (num("settling", 0) != 0) (void)w.set_wave_settling(static_cast<std::uint32_t>(num("settling", 0)));
        if (g.count("view")) { // distance detail (w.lod=1): what someone looks at
            long long x = 0, y = 0, width = 1, height = 1;
            require(std::sscanf(str("view", "").c_str(), "%lld,%lld,%lld,%lld", &x, &y, &width, &height) == 4, "view=x,y,w,h");
            const RectI64 view{x, y, width, height};
            require(w.set_wave_interests(std::span<const RectI64>(&view, 1)), "view refused");
        }
        if (!s.hulls.empty()) w.configure_transient_obstacles({0, 0, s.width + start.ox, s.height + start.oy});

        std::FILE* csv = g.count("csv") ? std::fopen(str("csv", "").c_str(), "w") : nullptr;
        require(csv != nullptr || g.count("csv") == 0, "cannot write the CSV");
        if (csv) std::fprintf(csv, "%s\n", COLUMNS);
        Box crop{0, 0, s.width, s.height};
        if (g.count("crop")) require(std::sscanf(str("crop", "").c_str(), "%d,%d,%d,%d", &crop.x, &crop.y, &crop.w, &crop.h) == 4, "crop=x,y,w,h");

        // Distributions over the whole run, each defined where it is filled in.
        Hist blob_cells("blob_cells", {2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64, 96, 128, 192, 256, 384, 512, 1024});
        Hist blob_aspect("blob_aspect", {0.25, 0.34, 0.51, 0.76, 1.01, 1.34, 1.51, 2.01, 2.51, 3.01, 4.01, 5.01, 6.01, 8.01, 12.01, 16.01, 24.01, 48.01});
        Hist blob_gap("blob_gap", {2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64, 96, 128, 192});
        Hist bead_cells("bead_cells", blob_cells.edges), bead_aspect("bead_aspect", blob_aspect.edges), bead_gap("bead_gap", blob_gap.edges);
        Hist packet_rows("packet_rows", {2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64, 96, 128, 192, 256, 384});
        Hist spray("spray", steps(8, 400, 8));
        Hist ripple("ripple", steps(-1.5, 1.5, 0.1));

        std::vector<BallisticParcel> parcels;
        Grid v; v.w = s.width; v.h = s.height;
        v.cell.resize(static_cast<std::size_t>(s.width) * static_cast<std::size_t>(s.height));
        v.body.assign(v.cell.size(), 0); v.flying.assign(v.cell.size(), 0); v.units.assign(v.cell.size(), 0);
        struct Piece { int x0, y0, x1, y1, n; };
        std::vector<Piece> pieces;
        std::vector<std::uint8_t> seen(v.cell.size(), 0);
        std::vector<int> stack;
        std::vector<double> h, residual;
        std::deque<std::vector<double>> past;
        std::vector<std::uint8_t> spacetime;
        double before_source = -1;
        std::uint64_t moved = 0, first_total = 0, over_capacity = 0;
        std::uint32_t solved = 0;
        long long last_moved = -1;
        Hash chain;
        const long long frame_every = num("frameevery", 50), phys_every = num("phys", 25);

        for (long long t = 0; t <= ticks; ++t) {
            // Observe the state after t ticks.
            w.copy_stored_cells({start.ox, start.oy, s.width, s.height}, v.cell);
            std::fill(v.flying.begin(), v.flying.end(), std::uint16_t{0});
            parcels.resize(w.ballistic_parcel_count());
            parcels.resize(w.copy_ballistic_parcels(parcels));
            std::uint64_t parcel_units = 0;
            int caught = 0, sunk = 0;
            for (const auto& p : parcels) {
                parcel_units += p.quantity;
                const auto x = p.x / BallisticWaterConfig::kQ - start.ox, y = p.y / BallisticWaterConfig::kQ - start.oy;
                if (p.x < 0 || p.y < 0 || x < 0 || y < 0 || x >= s.width || y >= s.height) continue;
                const auto i = v.at(static_cast<int>(x), static_cast<int>(y));
                caught += v.body[i] != 0; sunk += v.body[i] == 0 && v.cell[i].material == Wt;
                auto& f = v.flying[i];
                f = static_cast<std::uint16_t>(std::min<std::uint32_t>(65535U, f + p.quantity));
            }
            const auto ledger = w.quantity_ledger();
            const auto total = ledger.water_visible + ledger.water_overfill + ledger.water_ballistic;
            if (t == 0) first_total = total;
            require(total == first_total, "Water quantity drifted at tick " + std::to_string(t));

            Hash cells;
            double over = 0, under = 0; int over_max = 0;
            for (std::size_t i = 0; i < v.cell.size(); ++i) {
                const auto& c = v.cell[i];
                cells.add(static_cast<std::uint64_t>(c.material) << 32U | static_cast<std::uint64_t>(c.state_a) << 8U | c.state_b);
                if (c.material != Wt) continue;
                if (c.state_a > 255) over += c.state_a - 255;
                over_max = std::max<int>(over_max, c.state_a);
                if (v.body[i] != 0) under += c.state_a;
            }
            for (const auto& p : parcels) {
                cells.add(static_cast<std::uint64_t>(p.x - start.ox * 256LL)); cells.add(static_cast<std::uint64_t>(p.y - start.oy * 256LL));
                cells.add(static_cast<std::uint64_t>(static_cast<std::uint32_t>(p.vx)) << 32U | static_cast<std::uint32_t>(p.vy));
                cells.add(static_cast<std::uint64_t>(p.quantity) << 32U | p.age);
            }
            chain.add(cells.h);
            const bool opened = open >= 0 && t > open;

            // The vessel and its outlet.
            std::uint64_t src = 0;
            for (int y = s.source.y; y < s.source.y + s.source.h; ++y) for (int x = s.source.x; x < s.source.x + s.source.w; ++x) {
                const auto i = v.at(x, y);
                if (v.cell[i].material == Wt) src += v.cell[i].state_a;
                src += v.flying[i];
            }
            for (std::size_t i = 0; i < v.units.size(); ++i) v.units[i] = (v.cell[i].material == Wt && v.body[i] == 0 ? v.cell[i].state_a : 0) + v.flying[i];
            const double source = static_cast<double>(src) / 255.0, out = before_source < 0 ? 0 : before_source - source;
            before_source = source;

            // The open air: fall, packets, detached pieces and spray.
            double air = 0, width = 0, reach = 0, gate_mass = 0, bead_share = 0; int beads = 0, wet_rows = 0, packets = 0, curtain_run = 0, blobs = 0, big = 0, blob_max = 0;
            if (s.air.w > 0) {
                const auto& a = s.air;
                std::vector<double> by_distance(static_cast<std::size_t>(s.width) + 1, 0.0);
                for (int y = a.y; y < a.y + a.h; ++y) {
                    int across = 0;
                    for (int x = a.x; x < a.x + a.w; ++x) {
                        const int m = v.wet(x, y);
                        if (m == 0) continue;
                        ++across; air += m;
                        by_distance[static_cast<std::size_t>(std::abs(x - s.outlet))] += m;
                        if (opened) spray.add(std::abs(x - s.outlet), m / 255.0); // cells of airborne Water by columns from the outlet
                    }
                    if (across) { ++wet_rows; width += across; }
                }
                if (wet_rows) width /= wet_rows;
                double sum = 0;
                for (std::size_t d = 0; d < by_distance.size() && air > 0; ++d) { sum += by_distance[d]; if (sum >= 0.99 * air) { reach = static_cast<double>(d); break; } }
                for (int x = a.x; x < a.x + a.w; ++x) {
                    int run = 0;
                    for (int y = a.y; y < a.y + a.h; ++y) { run = v.mass(x, y) >= 96 ? run + 1 : 0; curtain_run = std::max(curtain_run, run); }
                }
                // Packets: runs of wet rows in the band straight under the outlet.
                int run = 0; const auto& b = s.stream;
                for (int y = b.y; y <= b.y + b.h; ++y) {
                    int m = 0;
                    if (y < b.y + b.h) for (int x = b.x; x < b.x + b.w; ++x) m += v.wet(x, y);
                    if (m >= 16) { ++run; if (y < b.y + 6) gate_mass += m; continue; }
                    if (run > 0) { ++packets; if (opened && y < b.y + b.h && y - run > b.y) packet_rows.add(run); } // whole packets only: rows from top to bottom
                    run = 0;
                }
                // Detached pieces, then dense packets inside the stream. Both are
                // 8-connected and touch neither the outlet's row nor the bottom of the open air.
                const auto collect = [&](int least) {
                    std::fill(seen.begin() + static_cast<std::ptrdiff_t>(v.at(0, a.y)), seen.begin() + static_cast<std::ptrdiff_t>(v.at(0, a.y + a.h - 1)) + s.width, std::uint8_t{0});
                    pieces.clear();
                    const auto is_wet = [&](int x, int y) { return v.wet(x, y) >= least; };
                    for (int y = a.y; y < a.y + a.h; ++y) for (int x = a.x; x < a.x + a.w; ++x) {
                        if (!is_wet(x, y) || seen[v.at(x, y)] != 0) continue;
                        Piece p{x, y, x, y, 0}; bool attached = false;
                        stack.assign(1, static_cast<int>(v.at(x, y))); seen[v.at(x, y)] = 1;
                        while (!stack.empty()) {
                            const int i = stack.back(); stack.pop_back();
                            const int cx = i % s.width, cy = i / s.width;
                            ++p.n; p.x0 = std::min(p.x0, cx); p.x1 = std::max(p.x1, cx); p.y0 = std::min(p.y0, cy); p.y1 = std::max(p.y1, cy);
                            for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx) {
                                const int nx = cx + dx, ny = cy + dy;
                                if (nx < 0 || ny < 0 || nx >= s.width || ny >= s.height) continue;
                                if (nx < a.x || nx >= a.x + a.w || ny < a.y || ny >= a.y + a.h) { attached = attached || is_wet(nx, ny); continue; }
                                const auto j = v.at(nx, ny);
                                if (seen[j] == 0 && is_wet(nx, ny)) { seen[j] = 1; stack.push_back(static_cast<int>(j)); }
                            }
                        }
                        if (!attached) pieces.push_back(p);
                    }
                };
                const auto record = [&](Hist& sizes, Hist& aspect, Hist& gaps) {
                    if (opened) for (const auto& p : pieces) {
                        sizes.add(p.n); // cells in one piece
                        if (p.n >= 3) aspect.add(static_cast<double>(p.y1 - p.y0 + 1) / (p.x1 - p.x0 + 1)); // its height over its width, from 3 cells up
                        int gap = 1 << 20; // pieces are in order of their top row: rows down to the next piece below that overlaps it in x
                        auto q = std::upper_bound(pieces.begin(), pieces.end(), p.y1, [](int y, const Piece& other) { return y < other.y0; });
                        for (; q != pieces.end(); ++q) if (q->x0 <= p.x1 && q->x1 >= p.x0) { gap = q->y0 - p.y1 - 1; break; }
                        if (gap < 1 << 20 && gap > 0) gaps.add(gap);
                    }
                };
                collect(32);
                for (const auto& p : pieces) { ++blobs; big += p.n >= 8; blob_max = std::max(blob_max, p.n); }
                record(blob_cells, blob_aspect, blob_gap);
                collect(160);
                beads = static_cast<int>(pieces.size());
                record(bead_cells, bead_aspect, bead_gap);
                double dense = 0;
                for (int y = a.y; y < a.y + a.h; ++y) for (int x = a.x; x < a.x + a.w; ++x) if (const int m = v.wet(x, y); m >= 160) dense += m;
                bead_share = air > 0 ? dense / air : 0;
            }

            // The surface: roughness, teeth, stalks and dark cuts over all spans; ripples over the first.
            double rough2 = 0, stalk = 0, teeth = 0; double uneven = 0; int columns = 0, cut_cells = 0, cut_run = 0, front = 0, bore = 0, seam = 0;
            for (std::size_t k = 0; k < s.spans.size(); ++k) {
                const auto& sp = s.spans[k];
                h.assign(static_cast<std::size_t>(sp.x1 - sp.x0), 0.0);
                for (int x = sp.x0; x < sp.x1; ++x) {
                    int bed = 0, top = 0;
                    auto& here = h[static_cast<std::size_t>(x - sp.x0)];
                    here = surface_height(v, x, sp, &bed, &top);
                    // Under a body there is no surface to see: carry the last one across.
                    if (x > sp.x0 && top > 0 && v.body[v.at(x, top - 1)] != 0) here = h[static_cast<std::size_t>(x - sp.x0 - 1)];
                    if (k == 0 && top < bed) front = x - sp.x0 + 1;
                    if (k == 0 && bed - top >= 4) bore = x - sp.x0 + 1;
                    int run = 0;
                    for (int y = top + 3; y < bed; ++y) { // a cut lies at least 3 rows under the surface
                        int left = 0, right = 0;
                        seam += v.water(x, y) && v.mass(x, y) < 230;
                        if (v.mass(x, y) <= 32) for (int d = 1; d <= 3; ++d) {
                            if (x - d >= 0) left = std::max(left, v.mass(x - d, y));
                            if (x + d < s.width) right = std::max(right, v.mass(x + d, y));
                        }
                        if (left >= 192 && right >= 192) { ++cut_cells; ++run; cut_run = std::max(cut_run, run); } else run = 0;
                    }
                }
                const double r = rms_minus_mean(h, residual);
                const int n = static_cast<int>(h.size());
                rough2 += r * r * n; columns += n;
                bool in_tooth = false;
                for (int i = 3; i < n - 3; ++i) {
                    const double here = h[static_cast<std::size_t>(i)], l = h[static_cast<std::size_t>(i - 3)], rr = h[static_cast<std::size_t>(i + 3)];
                    const bool tooth = std::min(l, rr) >= 2 && here >= l + 1 && here >= rr + 1;
                    if (tooth && !in_tooth) teeth += 1;
                    in_tooth = tooth;
                }
                std::array<double, 25> near{};
                for (int i = 12; i < n - 12; ++i) {
                    const double here = h[static_cast<std::size_t>(i)];
                    if (here <= stalk) continue;
                    std::copy_n(h.begin() + (i - 12), 25, near.begin());
                    std::nth_element(near.begin(), near.begin() + 12, near.end());
                    if (near[12] >= 2) stalk = std::max(stalk, here - near[12]);
                }
                if (k != 0) continue;
                const auto [low, high] = std::minmax_element(h.begin(), h.end());
                uneven = *high - *low;
                if (g.count("spacetime")) for (const double q : residual) { // red above, blue below the local mean; full colour at one cell
                    const int c = static_cast<int>(std::clamp(q, -1.0, 1.0) * 255.0);
                    spacetime.push_back(static_cast<std::uint8_t>(std::max(0, c))); spacetime.push_back(0); spacetime.push_back(static_cast<std::uint8_t>(std::max(0, -c)));
                }
                // Ripple speed: the shift that best lines up 48 columns of the residual with
                // the same columns 8 ticks earlier, in columns per tick, positive towards the
                // outlet. Counted only where the ripple is at least a tenth of a cell and the
                // match is better than 0.7.
                constexpr int kDelay = 8, kWindow = 48, kLag = 12;
                past.push_back(residual);
                if (past.size() > kDelay) {
                    const auto& old = past.front();
                    for (int a = kLag; opened && a + kWindow + kLag <= n; a += kWindow) {
                        double e = 0; for (int i = a; i < a + kWindow; ++i) e += residual[static_cast<std::size_t>(i)] * residual[static_cast<std::size_t>(i)];
                        if (e < 0.01 * kWindow) continue;
                        std::array<double, 2 * kLag + 1> c{}; int best = 0;
                        for (int lag = -kLag; lag <= kLag; ++lag) {
                            double dot = 0, eo = 0;
                            for (int i = a; i < a + kWindow; ++i) { const double o = old[static_cast<std::size_t>(i - lag)]; dot += residual[static_cast<std::size_t>(i)] * o; eo += o * o; }
                            c[static_cast<std::size_t>(lag + kLag)] = eo > 0.0025 * kWindow ? dot / std::sqrt(e * eo) : 0;
                            if (c[static_cast<std::size_t>(lag + kLag)] > c[static_cast<std::size_t>(best)]) best = lag + kLag;
                        }
                        if (c[static_cast<std::size_t>(best)] < 0.7 || best == 0 || best == 2 * kLag) continue;
                        const double l = c[static_cast<std::size_t>(best - 1)], m = c[static_cast<std::size_t>(best)], rr = c[static_cast<std::size_t>(best + 1)];
                        const double fine = l - 2 * m + rr < -1e-9 ? 0.5 * (l - rr) / (l - 2 * m + rr) : 0;
                        ripple.add((best - kLag + fine) / kDelay * (sp.down < 0 ? -1 : 1));
                    }
                    past.pop_front();
                }
            }
            const double rough = columns ? std::sqrt(rough2 / columns) : 0;
            if (columns) teeth *= 100.0 / columns;
            std::array<double, 4> probe{};
            for (std::size_t k = 0; k < s.probes.size() && k < probe.size(); ++k) {
                std::uint64_t q = 0; const auto& p = s.probes[k];
                for (int y = p.y; y < p.y + p.h; ++y) for (int x = p.x; x < p.x + p.w; ++x) q += static_cast<std::uint64_t>(v.mass(x, y));
                probe[k] = static_cast<double>(q) / 255.0 / p.w;
            }
            if (t > 0 && moved > 0) last_moved = t;
            const bool hash_now = phys_every > 0 && (t % phys_every == 0 || t == ticks);
            if (csv) std::fprintf(csv, "%lld,%d,%llu,%llu,%u,%zu,%llu,%.3f,%.4f,%.3f,%.4f,%.3f,%d,%.3f,%d,%d,%d,%d,%.4f,%d,%.0f,%.3f,%d,%.4f,%.3f,%.2f,%d,%d,%d,%d,%d,%.3f,%.4f,%.4f,%.4f,%.4f,%.3f,%d,%d,%016llx,%016llx\n",
                t, opened ? 1 : 0, static_cast<unsigned long long>(total), static_cast<unsigned long long>(moved), solved, parcels.size(),
                static_cast<unsigned long long>(parcel_units), source, out, air / 255.0, s.air.h ? static_cast<double>(wet_rows) / s.air.h : 0.0, width, packets,
                gate_mass / 255.0, blobs, big, blob_max, beads, bead_share, curtain_run, reach, over / 255.0, over_max, rough, teeth, stalk, cut_cells, cut_run, seam, front, bore, uneven,
                probe[0], probe[1], probe[2], probe[3], under / 255.0, caught, sunk, static_cast<unsigned long long>(cells.h),
                static_cast<unsigned long long>(hash_now ? w.physical_state_hash() : 0));
            if (g.count("frames") && t % frame_every == 0) write_frame(w, start.ox, start.oy, v, crop, str("frames", ""), t);
            if (g.count("dump") && t == num("dumptick", 300)) {
                Box d; require(std::sscanf(str("dump", "").c_str(), "%d,%d,%d,%d", &d.x, &d.y, &d.w, &d.h) == 4, "dump=x,y,w,h");
                for (int y = d.y; y < d.y + d.h; ++y) {
                    std::printf("%4d|", y);
                    for (int x = d.x; x < d.x + d.w; ++x) if (v.solid(x, y)) std::printf("   #"); else if (v.wet(x, y)) std::printf("%4d", v.wet(x, y)); else std::printf("   .");
                    std::printf("\n");
                }
            }
            if (t == ticks) break;

            // Advance: open the gate, move the bodies, run one tick.
            if (t == open) for (const auto& r : s.gate)
                for (int y = r.y; y < r.y + r.h; ++y) for (int x = r.x; x < r.x + r.w; ++x) put(x, y, Material::Empty);
            if (!s.hulls.empty()) {
                w.clear_transient_obstacles();
                std::fill(v.body.begin(), v.body.end(), std::uint16_t{0});
                std::uint16_t id = 1;
                for (const auto& hull : s.hulls) {
                    for (const auto& leg : hull.legs) {
                        if (t < leg.t0 || t > leg.t1) continue;
                        const double f = leg.t1 > leg.t0 ? static_cast<double>(t - leg.t0) / (leg.t1 - leg.t0) : 0;
                        const int x0 = static_cast<int>(std::floor(leg.x0 + (leg.x1 - leg.x0) * f)), y0 = static_cast<int>(std::floor(leg.y0 + (leg.y1 - leg.y0) * f));
                        for (int y = std::max(0, y0); y < std::min(s.height, y0 + hull.h); ++y) for (int x = std::max(0, x0); x < std::min(s.width, x0 + hull.w); ++x)
                            if (w.set_transient_obstacle(x + start.ox, y + start.oy, id)) v.body[v.at(x, y)] = id;
                        break;
                    }
                    ++id;
                }
            }
            const auto stats = w.tick();
            moved = stats.moved_cells;
            const auto d = w.wave_flow_diagnostics();
            solved = d.last_solved_chunks; over_capacity = d.capacity_refusals;
        }
        if (csv) std::fclose(csv);
        if (g.count("spacetime") && !s.spans.empty()) write_ppm(str("spacetime", ""), s.spans[0].x1 - s.spans[0].x0, static_cast<int>(ticks + 1), spacetime);
        if (g.count("dist")) {
            std::FILE* f = std::fopen(str("dist", "").c_str(), "w");
            require(f != nullptr, "cannot write the distributions");
            std::fprintf(f, "measure,from,count\n"); // each bin runs from `from` to the next row's
            for (const auto* d : {&blob_cells, &blob_aspect, &blob_gap, &bead_cells, &bead_aspect, &bead_gap, &packet_rows, &spray, &ripple})
                for (std::size_t i = 0; i < d->count.size(); ++i) std::fprintf(f, "%s,%g,%g\n", d->name, i == 0 ? -1e9 : d->edges[i - 1], d->count[i]);
            std::fclose(f);
        }
        std::printf("%-9s %-4s perturb=%lld ticks=%lld water=%llu last_moved=%lld refused_chunks=%llu cells=%016llx phys=%016llx\n", name.c_str(), profile.c_str(),
                    num("perturb", 0), ticks, static_cast<unsigned long long>(first_total), last_moved, static_cast<unsigned long long>(over_capacity),
                    static_cast<unsigned long long>(chain.h), static_cast<unsigned long long>(w.physical_state_hash()));
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "error: %s\n", error.what());
        return 1;
    }
}
