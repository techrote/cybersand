// Ground: soils follow the surface, beds do not. Beds fold, slide past each other at faults and are cut by dykes,
// and a hillside or an excavation simply exposes whatever lies there.
struct Bed { P body, seam, fleck; int lamina; };
constexpr std::array<Bed, 7> kCover{{
    {ink::CLAY, ink::HEARTH, ink::EARTH, 13}, {ink::HEARTH, ink::COALROCK, ink::CLAY, 0}, {ink::CHALK, ink::COALROCK, ink::COALROCK, 17},
    {ink::EARTH, ink::PEAT, ink::DRESS, 0}, {ink::FACET, ink::DEEP, ink::DRESS, 0}, {ink::PEAT, ink::COALROCK, ink::EARTH, 7},
    {ink::HEARTH, ink::CLAY, ink::GYPSUM, 19}}};
constexpr std::array<Bed, 4> kDeep{{{ink::DEEP, ink::BASALT, ink::FACET, 0}, {ink::BASALT, ink::COALROCK, ink::DEEP, 0},
    {ink::DEEP, ink::COALROCK, ink::OBSIDIAN, 0}, {ink::FACET, ink::DEEP, ink::DEEP, 0}}};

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
    if (deep && y < base + 3) return ink::CHALK;
    const double s = deep ? y + (x + noise1(seed, y, 130, 38) * 90) * 0.55 : b.s;
    const int pitch = deep ? 74 : 45;
    int i = fdiv(I(s), pitch);
    const auto floor_ = [&](int q) { return q * pitch + (unit(hash(seed, q, deep, 42)) - 0.5) * pitch * 0.62; };
    if (s < floor_(i)) --i; else if (s >= floor_(i + 1)) ++i;
    const double in = s - floor_(i), left = floor_(i + 1) - s;
    const Bed& bed = deep ? kDeep[hash(seed, i, 1, 43) % kDeep.size()] : kCover[(static_cast<uint64_t>(fmod_(i, 7)) * 3 + hash(seed, fdiv(i, 7), 0, 43)) % kCover.size()];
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
    case ink::CLAY: case ink::EARTH: case ink::PEAT: case ink::TURF: return ink::CHAR;
    case ink::CHALK: case ink::GYPSUM: case ink::DRESS: case ink::FACET: return ink::DEEP;
    case ink::HEARTH: return ink::OBSIDIAN;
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
        const int qx = fdiv(x, 4) * 4, qn = std::min(land.natural(qx), land.natural(qx + 3)) + 3, qc = land.soil(qx);
        for (int y = std::max(c.y0, qn); y < c.y0 + c.h; ++y) {
            const int qy = fdiv(y, 4) * 4 + 2;
            const int d = qy - qn;
            c.box(REAR, x, y, 1, 1, d < qc ? ink::CHAR : behind(bed_paint(land.s.seed, qx, qy)));
        }
    }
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
