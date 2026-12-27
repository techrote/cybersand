// Ground: soils follow the surface, beds do not. Beds fold, slide past each other at faults and are cut by dykes,
// and a hillside or an excavation simply exposes whatever lies there.
struct Bed { P body, seam, fleck; int lamina; };
// Four rock suites. A seed keeps one, so a whole country is built on the same kind of ground.
using Suite = std::array<Bed, 7>;
constexpr std::array<Suite, 4> kCover{{
    {{{ink::CLAY, ink::HEARTH, ink::EARTH, 13}, {ink::HEARTH, ink::COALROCK, ink::CLAY, 0}, {ink::CHALK, ink::COALROCK, ink::COALROCK, 17}, {ink::EARTH, ink::PEAT, ink::DRESS, 0},
        {ink::FACET, ink::DEEP, ink::DRESS, 0}, {ink::PEAT, ink::COALROCK, ink::EARTH, 7}, {ink::HEARTH, ink::CLAY, ink::MARBLE, 19}}},
    {{{ink::HEARTH, ink::COALROCK, ink::CLAY, 0}, {ink::COALROCK, ink::PEAT, ink::BASALT, 6}, {ink::FACET, ink::DEEP, ink::DRESS, 0}, {ink::PEAT, ink::COALROCK, ink::EARTH, 7},
        {ink::DEEP, ink::COALROCK, ink::FACET, 0}, {ink::EARTH, ink::COALROCK, ink::PEAT, 9}, {ink::HEARTH, ink::DEEP, ink::FACET, 21}}},
    {{{ink::CHALK, ink::COALROCK, ink::COALROCK, 15}, {ink::CLAY, ink::HEARTH, ink::EARTH, 13}, {ink::FACET, ink::DEEP, ink::DRESS, 0}, {ink::MARBLE, ink::CLAY, ink::CHALK, 23},
        {ink::EARTH, ink::PEAT, ink::DRESS, 0}, {ink::HEARTH, ink::CLAY, ink::MARBLE, 19}, {ink::PEAT, ink::COALROCK, ink::EARTH, 7}}},
    {{{ink::BASALT, ink::RUST, ink::DEEP, 0}, {ink::HEARTH, ink::COALROCK, ink::DEEP, 0}, {ink::EARTH, ink::RUST, ink::BASALT, 11}, {ink::PEAT, ink::COALROCK, ink::DEEP, 8},
        {ink::CLAY, ink::RUST, ink::BASALT, 9}, {ink::BASALT, ink::COALROCK, ink::DEEP, 0}, {ink::DEEP, ink::BASALT, ink::FACET, 0}}}}};
constexpr std::array<Bed, 5> kDeep{{{ink::DEEP, ink::BASALT, ink::FACET, 0}, {ink::DEEP, ink::COALROCK, ink::FACET, 0}, {ink::BASALT, ink::COALROCK, ink::DEEP, 0},
    {ink::DEEP, ink::COALROCK, ink::BASALT, 0}, {ink::COALROCK, ink::BASALT, ink::DEEP, 0}}};

struct Beds {                                          // where a cell lies in the rock, independent of the surface
    double s; int fault; bool gouge;
};
Beds bed_at(uint64_t seed, int x, int y) noexcept {
    // Leaning faults every several hundred cells; the block between two faults has one slip.
    const double lean = 0.32, u = x - (y - 560) * lean;
    const int j = fdiv(I(u), 830);
    const auto edge = [&](int q) { return q * 830.0 + unit(hash(seed, q, 0, 30)) * 520; };
    int block = j;
    if (u < edge(j)) --block;
    const double near = std::min(std::abs(u - edge(block)), std::abs(edge(block + 1) - u));
    const double slip = (unit(hash(seed, block, 0, 31)) - 0.5) * 92;
    const double drag = near < 60 ? (1 - near / 60) * (1 - near / 60) * slip * 0.35 : 0;
    const double fold = noise1(seed, x, 760, 32) * 74 + noise1(seed, x, 235, 33) * 17 + noise1(seed, x, 41, 34) * 2.4;
    return {y + fold + slip - drag, block, near < 1.6 + noise1(seed, y, 19, 35)};
}
P bed_paint(uint64_t seed, int x, int y) noexcept {
    // Dykes: young, steep, and indifferent to the beds.
    const int d = fdiv(x, 1900);
    for (int q = d - 1; q <= d + 1; ++q) {
        const auto h = hash(seed, q, 0, 40);
        if (h % 5 < 2) continue;
        const double at = q * 1900 + unit(mix(h)) * 1500 + (y - 700) * ((h >> 9 & 1U) ? 0.28 : -0.22) + noise1(seed, y, 64, 41 + static_cast<uint64_t>(q & 7)) * 9;
        const double half = 5 + unit(mix(h ^ 7)) * 7, away = std::abs(x - at);
        if (away < half) return away > half - 1.2 ? ink::COALROCK : ink::BASALT;
        if (away < half + 3) return ink::HEARTH;
    }
    const Beds b = bed_at(seed, x, y);
    if (b.gouge) return ink::COALROCK;
    const double base = 770 + noise1(seed, x, 520, 36) * 46 + noise1(seed, x, 77, 37) * 9;          // old land surface under the cover beds
    const bool deep = y > base;
    if (deep && y < base + 5) return noise2(seed, x, y, 5, 4, 39) > -0.1 ? ink::FACET : ink::HEARTH;            // the shingle of that old shore
    const double s = deep ? y + (x + noise1(seed, y, 130, 38) * 90) * 0.55 : b.s;
    const int pitch = deep ? 74 : 45;
    int i = fdiv(I(s), pitch);
    const auto floor_ = [&](int q) { return q * pitch + (unit(hash(seed, q, deep, 42)) - 0.5) * pitch * 0.92; };
    if (s < floor_(i)) --i; else if (s >= floor_(i + 1)) ++i;
    const double in = s - floor_(i), left = floor_(i + 1) - s;
    const Bed& bed = deep ? kDeep[hash(seed, i, 1, 43) % kDeep.size()] : kCover[hash(seed, 0, 0, 46) % kCover.size()][static_cast<std::size_t>(fmod_(i * 3 + static_cast<int>(hash(seed, 0, 0, 43) % 7), 7))];
    if (left < 1.5) return bed.seam;
    if (bed.lamina > 0 && fmod_(I(in), bed.lamina) == bed.lamina - 1 && noise2(seed, x, i * 97.0 + I(in), 21, 1, 44) > -0.25) return bed.seam;
    if (noise2(seed, x, y, 7, 3.4, 45) > 0.86) return bed.fleck;
    return bed.body;
}
P Land::geology(int x, int y, int ground, int cover) const noexcept {
    const int d = y - ground;
    if (d < 4) return ink::TURF;
    if (d < cover) {
        if (d < 9) return ink::PEAT;
        if (noise2(s.seed, x, y, 8, 5, 50) > 0.72) return ink::FACET;                  // stones in the soil
        return noise2(s.seed, x, y, 74, 13, 51) > 0.34 ? ink::CLAY : ink::EARTH;
    }
    const P solid = bed_paint(s.seed, x, y);
    const int broken = 16 + R(noise1(s.seed, x, 60, 52) * 7);
    if (d < cover + broken) {                                                            // rock loosens towards the soil
        const double t = (d - cover) / static_cast<double>(broken);
        if (noise2(s.seed, x, y, 11, 6, 53) > t * 1.7 - 0.55) return ink::EARTH;
    }
    return solid;
}
// The same rock further back: darker, simpler, still continuous with what is in front of it.
P behind(P v) noexcept {
    switch (v) {
    case ink::CLAY: case ink::EARTH: return ink::PEAT;
    case ink::PEAT: case ink::TURF: return ink::CHAR;
    case ink::CHALK: case ink::MARBLE: case ink::DRESS: case ink::FACET: return ink::DEEP;
    case ink::HEARTH: return ink::SOOT;
    case ink::DEEP: return ink::BASALT;
    default: return ink::COALROCK;
    }
}
P made_ground(uint64_t seed, int x, int y, int d) noexcept {                         // tipped and rolled in layers
    if (d < 4) return ink::TURF;
    if (fmod_(d, 13) == 12 && noise1(seed, x, 40, 60) > -0.4) return ink::PEAT;
    const double n = noise2(seed, x, y, 6, 4, 61);
    return n > 0.62 ? ink::COBBLE : n < -0.7 ? ink::RED : ink::EARTH;
}
void draw_ground(const Land& land, Canvas& c) {
    for (int x = c.x0; x < c.x0 + c.w; ++x) {
        const int n = land.natural(x), f = land.finished(x), cover = land.soil(x);
        for (int y = std::max(c.y0, f); y < c.y0 + c.h; ++y) {
            const bool fill = y < n;
            c.box(PLAY, x, y, 1, 1, fill ? made_ground(land.s.seed, x, y, y - f) : land.geology(x, y, n, cover), fill ? Fill : Ground);
        }
        const int qx = fdiv(x, 8) * 8, qn = std::max(land.natural(qx), land.natural(qx + 7)) + 3, qc = land.soil(qx);
        for (int y = std::max(c.y0, qn); y < c.y0 + c.h; ++y) {
            const int qy = fdiv(y, 8) * 8 + 4;
            const int d = qy - qn;
            c.box(REAR, x, y, 1, 1, y < qn + 3 ? ink::MOSSD : d < qc ? ink::PEAT : behind(bed_paint(land.s.seed, qx, qy)));
        }
    }
}
// Water opens rock long before anybody digs: low rooms and hanging stone.
void cave(const Land& land, Canvas& c, int cx, int cy, int rx, int ry) {
    const auto seed = land.s.seed;
    for (int x = std::max(c.x0, cx - rx); x < std::min(c.x0 + c.w, cx + rx); ++x) {
        const double t = (x + 0.5 - cx) / rx, k = std::sqrt(1 - t * t);
        const int top = cy - R(ry * k * (1 + 0.35 * noise1(seed, x, 34, 191)) + noise1(seed, x, 7, 192) * 3), bottom = cy + R(ry * 0.8 * k + noise1(seed, x, 21, 193) * 4);
        if (bottom <= top) continue;
        c.box(PLAY, x, top, 1, bottom - top, 0);
        const auto drop = [&](int u) { const auto h = hash(seed, u, cy, 194); return h % 11 == 0 ? 3 + static_cast<int>(h >> 8 & 15U) : 0; };
        const int hang = std::max(drop(x), drop(x - 1) / 2), stand = std::max(drop(x + 5) / 3, drop(x + 4) / 5);      // each drip builds a foot below it
        c.box(PLAY, x, top, 1, std::min(hang, bottom - top), ink::MARBLE, Ground);
        c.box(PLAY, x, bottom - std::min(stand, bottom - top), 1, std::min(stand, bottom - top), ink::MARBLE, Ground);
    }
}
void draw_caves(const Land& land, Canvas& c) {
    const auto seed = land.s.seed;
    for (int j = fdiv(c.x0, 470) - 1; j * 470 < c.x0 + c.w + 200; ++j) {
        Rng r(hash(seed, j, 0, 190));
        if (!r.chance(0.6)) continue;
        const bool big = r.chance(0.35);
        const int cx = j * 470 + r.in(0, 330), rx = big ? r.in(170, 270) : r.in(46, 130), ry = big ? r.in(28, 40) : r.in(12, 26);
        cave(land, c, cx, r.in(936, 968), rx, ry);
        if (big) cave(land, c, cx + r.in(-60, 60), 946, rx / 2, ry + 12);
    }
    // One water table under the whole country, so every deep cave is flooded to the same height.
    constexpr int table = 954;
    if (land.s.water > 0) c.each(PLAY, c.x0, table, c.w, kDepth - table, [](int, int, P& v, std::uint8_t& tag) { if (tag == Air) { v = ink::WATER; tag = Wet; } });
}
// Turf, moss and scree on whatever ground is still open to the sky once everything is built.
void dress_ground(const Land& land, Canvas& c) {
    const auto seed = land.s.seed;
    for (int x = c.x0; x < c.x0 + c.w; ++x) {
        const int f = land.finished(x);
        if (!c.has(x, f) || (c.tag[c.at(x, f)] != Ground && c.tag[c.at(x, f)] != Fill)) continue;
        if (c.has(x, f - 1) && c.tag[c.at(x, f - 1)] != Air) continue;
        const double wet = noise1(seed, x, 120, 70);
        const P green = wet > 0.25 ? ink::MOSSF : wet > -0.45 ? ink::MOSSD : ink::MOSSDRY;
        const int tuft = R(1.6 + noise1(seed, x, 7, 71) * 1.8);
        c.box(PLAY, x, f, 1, 2 + (hash(seed, x, 0, 72) % 3 == 0), green, Ground);
        c.box(REAR, x, f - tuft, 1, tuft, green);
    }
}
