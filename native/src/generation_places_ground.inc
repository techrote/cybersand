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
constexpr std::array<std::array<Bed, 5>, 3> kDeep{{
    {{{ink::DEEP, ink::BASALT, ink::FACET, 0}, {ink::DEEP, ink::COALROCK, ink::FACET, 0}, {ink::BASALT, ink::COALROCK, ink::DEEP, 0}, {ink::DEEP, ink::COALROCK, ink::BASALT, 0}, {ink::COALROCK, ink::BASALT, ink::DEEP, 0}}},
    {{{ink::DEEP, ink::FACET, ink::FACET, 0}, {ink::FACET, ink::DEEP, ink::DEEP, 0}, {ink::DEEP, ink::FACET, ink::DRESS, 0}, {ink::DEEP, ink::DEEP, ink::FACET, 0}, {ink::FACET, ink::DEEP, ink::DRESS, 0}}},
    {{{ink::BASALT, ink::DEEP, ink::COALROCK, 0}, {ink::HEARTH, ink::COALROCK, ink::DEEP, 0}, {ink::DEEP, ink::HEARTH, ink::BASALT, 0}, {ink::BASALT, ink::HEARTH, ink::DEEP, 0}, {ink::DEEP, ink::BASALT, ink::HEARTH, 0}}}}};

// The ground's own seed, and how high its rock stands. Only geology takes this; it cannot be asked with a bare seed.
struct Geo { uint64_t seed; double rise; operator uint64_t() const noexcept { return seed; } };
struct Beds {                                          // where a cell lies in the rock, independent of the surface
    double s; int fault; bool gouge;
};
Beds bed_at(const Geo& seed, int x, int y) noexcept {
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
constexpr int kDykes = 1900;
bool has_dyke(const Geo& seed, int q) noexcept { return hash(seed, q, 0, 40) % 5 >= 2; }
double dyke_x(const Geo& seed, int q, int y) noexcept {
    const auto h = hash(seed, q, 0, 40);
    return q * 1900 + unit(mix(h)) * 1500 + (y - 700) * ((h >> 9 & 1U) ? 0.28 : -0.22) + noise1(seed, y, 64, 41 + static_cast<uint64_t>(q & 7)) * 9;
}
// The old land surface under the cover beds. Some countries stand on it, others are buried deep above it.
double basement(const Geo& seed, int x) noexcept {
    return 610 - seed.rise + unit(hash(seed, 0, 0, 47)) * 220 + noise1(seed, x, 900, 48) * 105 + noise1(seed, x, 310, 36) * 34 + noise1(seed, x, 77, 37) * 9;
}
int cover_pitch(const Geo& seed) noexcept { return 34 + static_cast<int>(hash(seed, 0, 0, 49) % 30); }
double bed_floor(const Geo& seed, int q, bool deep) noexcept { const int pitch = deep ? 74 : cover_pitch(seed); return q * pitch + (unit(hash(seed, q, deep, 42)) - 0.5) * pitch * 0.92; }
int bed_index(const Geo& seed, double s, bool deep) noexcept {
    int i = fdiv(I(s), deep ? 74 : cover_pitch(seed));
    if (s < bed_floor(seed, i, deep)) --i; else if (s >= bed_floor(seed, i + 1, deep)) ++i;
    return i;
}
const Bed& cover_bed(const Geo& seed, int i) noexcept { return kCover[hash(seed, 0, 0, 46) % kCover.size()][static_cast<std::size_t>(fmod_(i * 3 + static_cast<int>(hash(seed, 0, 0, 43) % 7), 7))]; }
P bed_paint(const Geo& seed, int x, int y) noexcept {
    // Dykes: young, steep, and indifferent to the beds.
    const int d = fdiv(x, kDykes);
    for (int q = d - 1; q <= d + 1; ++q) {
        const auto h = hash(seed, q, 0, 40);
        if (!has_dyke(seed, q)) continue;
        const double at = dyke_x(seed, q, y);
        const double half = 5 + unit(mix(h ^ 7)) * 7, away = std::abs(x - at);
        if (away < half) return away > half - 1.2 ? ink::COALROCK : ink::BASALT;
        if (away < half + 3) return ink::HEARTH;
    }
    const Beds b = bed_at(seed, x, y);
    if (b.gouge) return ink::COALROCK;
    const double base = basement(seed, x);
    const bool deep = y > base;
    if (deep) {                                                                                        // veins: short, straight, in families that all lean the same way
        const double lean = unit(hash(seed, 0, 0, 59)) - 0.5, across = x + y * lean * 1.6, along_ = y - x * lean;
        const int q = fdiv(I(across), 47);
        const auto h = hash(seed, q, fdiv(I(along_), 130), 60);
        if (h % 5 == 0) {
            const double t = (along_ - fdiv(I(along_), 130) * 130.0) / 130, off = across - q * 47 - 12 - static_cast<double>(h >> 8U & 15U) - noise1(seed, along_, 23, 61) * 3;
            const double wide = 1.7 * (1 - std::abs(2 * t - 1));
            if (std::abs(off) < wide) return h % 3 == 0 ? ink::RUST : ink::FACET;
        }
    }
    if (deep && y < base + 5) return noise2(seed, x, y, 5, 4, 39) > -0.1 ? ink::FACET : ink::HEARTH;            // the shingle of that old shore
    const double tilt = (unit(hash(seed, 0, 0, 57)) - 0.5) * 1.5;                                       // how the old rock was stood on end
    const double s = deep ? y + (x + noise1(seed, y, 130, 38) * 90) * tilt : b.s;
    const int i = bed_index(seed, s, deep);
    const double in = s - bed_floor(seed, i, deep), left = bed_floor(seed, i + 1, deep) - s;
    const Bed& bed = deep ? kDeep[hash(seed, 0, 1, 58) % kDeep.size()][hash(seed, i, 1, 43) % 5] : cover_bed(seed, i);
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
    const P solid = bed_paint(geo(), x, y);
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
            c.box(REAR, x, y, 1, 1, y < qn + 3 ? ink::MOSSD : d < qc ? ink::PEAT : behind(bed_paint(land.geo(), qx, qy)));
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
int water_table(uint64_t seed) noexcept { return 900 + static_cast<int>(hash(seed, 0, 0, 189) % 80); }
void draw_caves(const Land& land, Canvas& c) {
    const Geo seed = land.geo();
    for (int j = fdiv(c.x0, 390) - 1; j * 390 < c.x0 + c.w + 400; ++j) {
        Rng r(hash(seed, j, 0, 190));
        const int cx = j * 390 + r.in(0, 300);
        const double roll = r.u();
        const int rx = r.in(40, 150), ry = r.in(9, 24), deep = r.in(60, 420), beside = r.in(-70, 70), lift = r.in(-10, 14);
        const int y = land.natural(cx) + deep, i = bed_index(seed, bed_at(seed, cx, y).s, false);
        const P body = cover_bed(seed, i).body;
        if (y > basement(seed, cx) - 20 || (body != ink::CHALK && body != ink::MARBLE) || roll > 0.7) continue;
        const int at = R((bed_floor(seed, i, false) + bed_floor(seed, i + 1, false)) / 2 - bed_at(seed, cx, y).s) + y;
        cave(land, c, cx, at, rx, ry);
        if (roll < 0.3) cave(land, c, cx + beside, at + lift, rx * 2 / 3, ry + 9);
    }
    // One water table under the whole country: whatever lies open below it is flooded to the same height.
    const int table = water_table(seed);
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
