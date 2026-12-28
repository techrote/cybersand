// A civil-defence headquarters under a limestone hill. Three hands, one after another, and each can still be told from the others:
//   the first cast a very thick shell in a pit cut out of the rock and stood it on springs, clear of the walls on every side;
//   the water opened the rock underneath, so that part of the raft now hangs over a cavern and one corner has cracked and settled;
//   the people who came later live where it is warm and dry, weld plate over what leaks and prop what moves.
// The landform is rock, pit, cavern and ways in. The shell, its rooms, its springs and its props are modules like any other.
namespace den {
constexpr P SEEP = look(58, 39), WASH = look(58, 52), WELD = look(62, 45), ROLL = look(62, 33), TREAD = look(62, 44), ENAMEL = look(63, 43), FLOW = look(256, 81),
    SOAKED = look(43, 51), LOAM = look(214, 58), DECKING = look(81, 55), GROUT = 31, STREAK = look(69, 48), BOUGH = look(83, 56);
constexpr int kRoof = 34, kFirst = 50, kSlab = 12, kRaft = 40;       // thicknesses and heights every shell of the programme was cast to
}
struct Den {
    int form = 0, L = 0, yard = 0;
    int u0 = 0, u1 = 0, top = 0, pit = 0, gap = 26, mount = 50;       // the shell between u0 and u1, its roof, and the floor the pit was dug to
    int c0 = 0, lip = 0, lake = 0, bed = 0;                          // the cavern, from its far end to the edge of the rock that still bears
    int hole = 0, neck = 0;                                          // where its roof has fallen in, and half the width of that
    int pillar = 0;                                                  // one stands of itself
    int gate = 0, sill = 0, hall = 0;                                // the way in: its portal, the floor there, and the floor it reaches the shell on
    int wing0 = 0, wing1 = 0, wing = 0, sump = 0;                    // a gallery off the lowest level, its floor, and the flooded cave that broke into its end
    int fault0 = 0, fault1 = 0;                                      // the block of limestone lies between two faults
    int rift = 0, swell = 0, roof_b = 0;                                                    // where a cleft opens at the top of the hill, for halls that were cut across it; how much wider its near side grows below the second one
    std::array<int, 2> hall_u0{}, hall_u1{}, hall_f{};                // two halls above one another, and where each comes out of the hill
    double slant = 0.4;                                              // cells the cleft moves over for each row down
    int shaft = 0, half = 0, floor0 = 0;                             // a round shaft: its middle, half its clear width, and where its floor lies
    uint64_t seed = 0;
};
double corner_share(int w) noexcept { return w >= 700 ? 0.235 : w >= 500 ? 0.26 : 0.36; }      // of a shell's length: its end compartment, and the one that goes when the ground does
int rift_at(const Den& q, int y) noexcept { return q.rift + R((y - q.yard) * q.slant); }
int rift_half(const Den& q, int y, int side) noexcept { return (side < 0 ? R(q.swell * smooth(clamp01((y - q.roof_b) / 58.0))) : 0) + 42 + R((y - q.yard) * 0.095 + noise1(q.seed, y, 74, side < 0 ? 310 : 311) * 15 + noise1(q.seed, y, 17, side < 0 ? 312 : 313) * 5); }
Den den_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 260));
    Den q;
    q.seed = t.seed; q.L = t.len();
    q.form = t.shape == "drift" ? 1 : t.shape == "silo" ? 2 : 0;
    const double wide = r.range(0.36, 0.40), at = r.range(0.25, 0.29), deep = r.range(0, 1), under = r.range(0.75, 0.78), stands = r.range(0.49, 0.51);
    q.yard = std::clamp(t.top() - 50, 236, 256);
    const int w = std::clamp(R(q.L * wide), 380, 1040), h = 266 + R(deep * 20);
    q.u0 = std::max(R(q.L * at), 250); q.u1 = q.u0 + w;
    q.top = q.yard + 58; q.pit = q.top + h + q.mount;
    q.lip = q.u0 + R(w * under); q.pillar = q.u0 + R(w * stands);
    q.lake = std::min(water_table(s.seed), 912); q.bed = std::min(q.lake + 84, 996);
    const int reach = r.in(130, 190), beside = r.in(84, 100);
    q.neck = std::clamp(R(q.L * 0.026), 44, 74); q.hole = q.u0 - q.gap - beside; q.c0 = std::max(60, q.hole - q.neck - reach);
    q.hall = q.top + den::kRoof + den::kFirst;
    q.gate = std::min(R(q.L * 0.92), q.u1 + 760); q.sill = std::clamp(t.toe(), q.hall - 64, q.hall + 30);
    const int room_ = q.gate - q.u1 - 60;
    q.wing = q.pit - q.mount - den::kRaft; q.wing0 = q.u1 + q.gap; q.wing1 = q.wing0 + std::clamp(room_ * 45 / 100, 60, 300); q.sump = q.wing1 + std::clamp(room_ * 26 / 100, 60, 190);
    q.fault0 = q.c0 - 60; q.fault1 = std::min(q.L - 60, q.gate - 96);
    const int pier = q.u0 + R(w * corner_share(w)) + 23;
    if (q.pillar - pier < 140 || q.lip - q.pillar < 90) q.pillar = -9999;             // a short shell has no room for it
    if (room_ < 330) q.wing0 = q.wing1 = 0;                          // nor a short hill for a second gallery
    if (q.form == 1) {                                               // halls in a hill, the newest deepest, and a cleft across all of them
        q.yard = std::clamp(t.top() - 110, 196, 226);
        q.rift = R(q.L * r.range(0.25, 0.30));
        q.slant = std::clamp((q.L - 310.0 - q.rift) / 610.0, 0.3, 0.62);
        const int inward = std::clamp(R(q.L * 0.13), 130, 330);
        q.hall_f = {q.yard + 158, q.yard + 284};
        q.hall_u1 = {R(q.L * 0.62), R(q.L * 0.80)};
        for (std::size_t i = 0; i < 2; ++i) q.hall_u0[i] = std::max(50, rift_at(q, q.hall_f[i]) - rift_half(q, q.hall_f[i], -1) - inward - static_cast<int>(i) * 40);
        const int wide_ = std::clamp(R(q.L * 0.30), 330, 780), corner = R(wide_ * corner_share(wide_));
        q.top = q.hall_f[1] + 66; q.pit = q.top + 258 + q.mount; q.roof_b = q.hall_f[1] + 14;
        const int brink = rift_at(q, q.pit + 6) + rift_half(q, q.pit + 6, 1);          // the crack comes over open water, with room left for a pier
        q.u0 = brink - 84 - corner; q.u1 = std::min(q.u0 + wide_, q.L - 90); q.swell = std::max(0, corner - 18);
        q.gate = q.hall_u1[1]; q.sill = q.hall_f[1]; q.fault0 = 30; q.fault1 = std::min(q.L - 30, q.gate + 60);
    }
    if (q.form == 2) {                                               // a shaft for one great machine that was never delivered
        q.yard = std::clamp(t.top() - 20, 252, 320);
        q.shaft = R(q.L * r.range(0.34, 0.40)); q.half = std::clamp(R(q.L * 0.046), 74, 116);
        q.floor0 = std::min(q.lake + 60, 972); q.neck = 0;
        q.c0 = std::max(60, q.shaft - q.half - std::clamp(R(q.L * 0.21), 150, 540)); q.lip = q.shaft + q.half + std::clamp(R(q.L * 0.10), 110, 270); q.hole = q.shaft - q.half - 110;
        q.pillar = -9999; q.fault0 = q.c0 - 70;
        const int wide_ = std::clamp(R(q.L * 0.16), 300, 470);
        q.top = q.yard + 134; q.u0 = std::min(q.shaft + q.half + std::clamp(R(q.L * 0.16), 190, 420), q.L - wide_ - 236); q.u1 = q.u0 + wide_; q.pit = q.top + 206 + q.mount;
        q.hall = q.top + den::kRoof + den::kFirst; q.gate = q.u1 + 90; q.fault1 = std::min(q.L - 40, q.u1 + 260);
    }
    return q;
}
void plan_shelter(const Settings& s, Site& t) {
    const Den q = den_of(s, t);
    const Lay lay{t, !t.right};
    const auto L = static_cast<double>(q.L);
    if (q.form == 1) {
        const double a = q.hall_u1[0], b = q.hall_u1[1], fa = q.hall_f[0], fb = q.hall_f[1];
        lay.natural({{0, static_cast<double>(t.top()), 1}, {L * 0.16, q.yard + 34.0, 0.7}, {q.rift + 0.0, q.yard + 0.0, 0.3}, {(q.rift + a) / 2, q.yard + 46.0, 0.6}, {a - 14, fa - 70, 0.2}, {a + 50, fa - 2, 0.2}, {(a + b) / 2 + 20, fa + 34, 0.4}, {b - 14, fb - 74, 0.2}, {b + 60, fb + 0.0, 0.2}, {L, std::max(static_cast<double>(t.toe()), fb - 20), 1}});
        for (std::size_t i = 0; i < 2; ++i) lay.cut(q.hall_u1[i], std::min(q.L - 20, q.hall_u1[i] + 92), q.hall_f[i]);
        t.anchors = {{"shaft", lay.x(q.rift), q.yard}, {"water", lay.x(rift_at(q, q.lake)), q.lake}, {"main", lay.x(q.gate), q.sill}};
        return;
    }
    if (q.form == 2) {
        lay.natural({{0, static_cast<double>(t.top()), 1}, {q.shaft - q.half - 150.0, q.yard + 2.0, 0.3}, {q.shaft + q.half + 150.0, q.yard + 2.0, 0.3}, {(q.u0 + q.u1) / 2.0, q.yard - 8.0, 0.3}, {q.u1 + 146.0, q.yard + 4.0, 0.2}, {L, static_cast<double>(t.toe()), 1}});
        lay.cut(q.shaft - q.half - 120, q.shaft + q.half + 170, q.yard);
        t.anchors = {{"shaft", lay.x(q.shaft), q.yard}, {"water", lay.x(q.hole), q.lake}, {"main", lay.x(q.gate), q.yard}};
        return;
    }
    lay.natural({{0, static_cast<double>(t.top()), 1}, {q.hole - 120.0, q.yard - 2.0, 0.5}, {q.u0 + 60.0, q.yard - 18.0, 0.2}, {(q.u0 + q.u1) / 2.0, q.yard - 30.0, 0.15}, {q.u1 - 60.0, q.yard - 14.0, 0.2}, {q.u1 + (q.gate - q.u1) * 0.55, q.yard + 14.0, 0.5}, {q.gate - 6.0, q.sill - 62.0, 0.3}, {q.gate + 40.0, q.sill + 0.0, 0.2}, {L, static_cast<double>(std::max(t.toe(), q.sill - 10)), 1}});
    lay.cut(q.gate, std::min(q.L - 20, q.gate + 150), q.sill);
    t.anchors = {{"shaft", lay.x((q.u0 + q.u1) / 2), q.yard}, {"water", lay.x(q.hole), q.lake}, {"main", lay.x(q.gate), q.sill}};
}

// ---- the rock
// Thick quiet beds, let down between two faults into whatever the country is made of. One in eight is pale; water moves along the seams.
struct Stone { P body, seam, back; };
const Stone& stone_bed(uint64_t seed, int i) noexcept {
    static constexpr std::array<Stone, 8> bed{{{ink::FACET, ink::HEARTH, ink::DEEP}, {ink::MARBLE, ink::FACET, ink::SOOT}, {ink::DEEP, ink::FACET, ink::BASALT}, {ink::FACET, ink::DEEP, ink::DEEP}, {den::GROUT, ink::MARBLE, ink::SOOT}, {ink::DEEP, ink::MARBLE, ink::BASALT}, {ink::FACET, ink::HEARTH, ink::DEEP}, {den::GROUT, ink::DEEP, ink::SOOT}}};
    return bed[static_cast<std::size_t>(fmod_(i + static_cast<int>(hash(seed, 0, 0, 261) % 8), 8))];
}
constexpr int kStone = 62;                                           // from seam to seam, on the whole: no two beds are equally thick
struct Course { int i, in, left; };                                  // which bed, how far into it, how much of it is left below
Course course(uint64_t seed, double s) noexcept {
    const auto floor_ = [&](int i) { return i * kStone + R((unit(hash(seed, i, 0, 300)) - 0.5) * 46); };
    const int y = I(s);
    int i = fdiv(y, kStone);
    if (y < floor_(i)) --i; else if (y >= floor_(i + 1)) ++i;
    return {i, y - floor_(i), floor_(i + 1) - y};
}
P stone_at(uint64_t seed, const Course& c) noexcept {
    const Stone& b = stone_bed(seed, c.i);
    return c.left <= 3 ? b.seam : b.body == ink::MARBLE && c.in < 18 ? den::GROUT : b.body;
}
int den_fault(const Den& q, bool far, int y) noexcept { return far ? q.fault1 - (y - q.yard) * 30 / 100 : q.fault0 + (y - q.yard) * 22 / 100; }
void limestone(const Kit& k, const Den& q) {
    const Geo geo = k.land.geo();
    const uint64_t seed = k.land.s.seed;
    k.c.each(PLAY, k.c.x0, k.c.y0, k.c.w, k.c.h, [&](int x, int y, P& v, std::uint8_t& tag) {
        const int u = k.p.flip ? k.p.ox - 1 - x : x - k.p.ox;
        if (tag != Ground || u < 0 || u >= q.L || y - k.land.natural(x) < k.land.soil(x) + 14) return;
        const int a = den_fault(q, false, y), b = den_fault(q, true, y);
        if (u < a || u > b) return;
        v = u < a + 5 || u > b - 5 ? ink::COALROCK : u < a + 8 || u > b - 8 ? ink::MARBLE : stone_at(seed, course(seed, bed_at(geo, x, y).s));
    });
    k.c.each(REAR, k.c.x0, k.c.y0, k.c.w, k.c.h, [&](int x, int y, P& v, std::uint8_t&) {
        const int qx = fdiv(x, 8) * 8, qy = fdiv(y, 4) * 4 + 2, u = k.p.flip ? k.p.ox - 1 - x : x - k.p.ox, uq = k.p.flip ? k.p.ox - 1 - qx : qx - k.p.ox;
        if (u < 0 || u >= q.L || v == 0 || qy - std::max(k.land.natural(qx), k.land.natural(qx + 7)) - 3 < k.land.soil(qx) || uq < den_fault(q, false, qy) || uq > den_fault(q, true, qy)) return;
        v = stone_bed(seed, course(seed, bed_at(geo, qx, qy).s).i).back;
    });
}
// The cavern. Its roof is rock until it reaches the pit; from there the raft is its roof.
int den_roof(const Den& q, int u) noexcept {
    if (q.form == 2) {                                               // a hall of its own, highest where the shaft goes through it
        const double t = clamp01(std::min((u - q.c0) / 150.0, (q.lip - u) / 150.0));
        return R(mixd(q.lake - 30, u < q.shaft ? q.yard + 292 : q.pit + 34, std::sqrt(t)) + noise1(q.seed, u, 70, 262) * 20 + noise1(q.seed, u, 15, 263) * 5);
    }
    const double t = clamp01((u - q.c0) / static_cast<double>(q.u0 - q.gap - q.c0)), rise = std::sqrt(clamp01(t * 3.2));
    const double dome = clamp01(1 - std::abs(u - q.hole) / (q.neck + 130.0)), y = mixd(q.lake - 26, q.pit + 6, rise) - smooth(dome) * (q.pit - q.yard - 210);
    return R(y + noise1(q.seed, u, 58, 262) * 13 + noise1(q.seed, u, 15, 263) * 5);
}
int den_floor(const Den& q, int u) noexcept {
    const double bed = q.bed + noise1(q.seed, u, 70, 264) * 7;
    const double bank = q.lake - 40 + (u - q.c0) * 1.3, cliff = q.pit + std::max(0, q.lip - u) * 1.9 + noise1(q.seed, u, 27, 265) * 12;
    if (q.form == 2) return R(std::min({bed, std::max(bank, static_cast<double>(q.lake - 40)), std::max(q.lake - 60 + (q.lip - u) * 1.5, static_cast<double>(q.lake - 60))}));
    const double heap = q.lake - 30 + std::abs(u - q.hole - 30) * 0.5 + noise1(q.seed, u, 9, 266) * 4;
    return R(std::min({bed, std::max(bank, static_cast<double>(q.lake - 40)), std::max(cliff, q.pit + 0.0), heap}));
}
int den_shaft(const Den& q, int y, int side) noexcept {              // the wall of the sinkhole on one side, by row. On the other the pit lies open to it
    if (side > 0 && q.form == 0) return y >= q.top - 8 ? q.u0 - q.gap + 30 : y >= q.top - 26 ? q.u0 - q.gap - 16 : q.u0 - q.gap - 14 - R((q.top - 26 - y) * 0.3 + noise1(q.seed, y, 9, 268) * 5);
    const double t = clamp01((y - q.yard) / 60.0);
    return q.hole + side * R(q.neck + 26 * (1 - t) * (1 - t) + noise1(q.seed, y, 31, side < 0 ? 267 : 268) * 9 + noise1(q.seed, y, 8, side < 0 ? 269 : 270) * 3);
}
double den_light(const Den& q, int u, int y) noexcept {              // how much of the daylight that falls in lands here
    const double v = y - q.yard, l = q.hole - q.neck * 0.8 + v * 0.02, e = q.hole + q.neck * 0.9 + v * 0.14, m = (l + e) / 2, half = (e - l) / 2;
    return clamp01(1.3 - std::abs(u - m) / half) * clamp01(1.55 - v / 900);
}
P den_skin(const Den& q, int u, int y) noexcept {                    // what water leaves on rock it runs over
    const double n = noise2(q.seed, u, y, 37, 60, 277);
    return n > 0.3 ? den::FLOW : n > -0.05 ? ink::MARBLE : 0;
}
// Daylight that falls in has nothing to stand on but the water that falls with it: single drops, each bright enough to be seen by.
template<class F> void falling_light(const Kit& k, uint64_t seed, int y0, int y1, int n, F lit) {       // lit(y): the middle of the light and half its width
    for (int i = 0; i < n; ++i) {
        const auto h = hash(seed, i, 0, 320);
        const int y = y0 + (y1 - y0) * i / n + static_cast<int>(h % 9U);
        const auto [m, half] = lit(y);
        k.p.box(REAR, R(m + (unit(mix(h)) - 0.5) * 2 * half), y, 1, 4 + static_cast<int>(h >> 9 & 7U), ink::WHITE);
    }
}
void cavern(const Kit& k, const Den& q) {
    const int a = q.c0, b = q.lip, edge = q.form == 0 ? q.u0 - q.gap : b;
    if (!k.sees(a - 60, q.yard - 60, b - a + 120, kDepth)) return;
    // Far off, across the water: a wall in folds, its beds running on, and the light coming down it.
    constexpr std::array<P, 6> tone{ink::COALROCK, ink::BASALT, ink::DEEP, ink::DEEP, ink::FACET, den::GROUT};
    for (int c = fdiv(a - 24, 4) * 4; c < b + 30; c += 4) for (int y = q.yard + 40; y < q.lake + 40; y += 4) {
        const double fold = noise2(q.seed, c, y, 30, 190, 271) * 0.75 + noise2(q.seed, c, y, 130, 46, 272) * 0.5, light = den_light(q, c, y) + noise2(q.seed, c, y, 15, 60, 273) * 0.22;
        const int t = 1 + static_cast<int>(fold > -0.05) - static_cast<int>(fold < -0.5) + static_cast<int>(fold > 0.55) + static_cast<int>(light > 0.45) + static_cast<int>(light > 0.45 && fold > 0) + static_cast<int>(light > 0.8 && fold > 0.2);
        k.p.box(MID, c, y, 4, 4, tone[static_cast<std::size_t>(std::clamp(t, 0, 5))]);
    }
    for (int c = fdiv(a - 24, 8) * 8; c < b + 30; c += 8) k.p.box(MID, c, q.lake - 13 + R(noise1(q.seed, c, 50, 279) * 6), 8, 60, ink::COALROCK);        // the far shore
    // Nearer: what is left of the pit floor behind the raft, the walls on either hand, and stone that has grown up out of the lake.
    for (int c = fdiv(a, 4) * 4; c < b + 4; c += 4) {
        const bool under = c >= edge;
        const int near = q.u0 + R((q.u1 - q.u0) * 0.27);
        const int top = under ? q.pit : den_roof(q, c) - 6, bottom = std::min(den_floor(q, c) + 4, q.lake + 40);
        if (bottom <= top) continue;
        if (c >= q.hole - q.neck && c < edge && q.neck > 0) { k.p.box(REAR, c, q.pit, 4, bottom - q.pit, 0); continue; }
        const double wing = 1 - std::min((c - a) / 100.0, (b - c) / 110.0);
        const int shelf = top + R(under ? std::min(30.0, (c - near) * 0.5) + noise1(q.seed, c, 52, 280) * 22 + noise1(q.seed, c, 13, 281) * 8 : 20 + noise1(q.seed, c, 40, 280) * 16 + noise1(q.seed, c, 12, 281) * 6);
        const int torn = under && c < near + 60 ? R((16 + noise1(q.seed, c, 47, 327) * 15 + noise1(q.seed, c, 11, 328) * 6) * clamp01((near + 60 - c) / 70.0)) : 0;
        k.p.box(REAR, c, top - torn, 4, bottom - top + torn, 0);
        if (torn > 5) k.p.box(REAR, c, top - torn - 4, 4, 4, ink::DEEP);
        if (shelf > top + 5) k.p.box(REAR, c, top, 4, shelf - top, ink::BASALT).box(REAR, c, shelf - 4, 4, 4, ink::DEEP);
        if (wing > 0) { const int y = R(mixd(bottom, shelf, clamp01(wing * 1.4 + noise1(q.seed, c, 18, 282) * 0.2))); k.p.box(REAR, c, y, 4, bottom - y, ink::BASALT).box(REAR, c, y, 4, 5, ink::DEEP); }
    }
    for (int i = 0; i < 7; ++i) {
        const auto h = hash(q.seed, i, 0, 283);
        const int c = a + 90 + (b - a - 180) * i / 7 + static_cast<int>(h % 70U), wide = 13 + static_cast<int>(h >> 8 & 15U), high = 40 + static_cast<int>(h >> 12 & 127U);
        if (std::abs(c - q.pillar) < 90 || h % 5 == 0) continue;
        for (int y = q.lake - high; y < q.lake + 30; y += 3) { const double t = (y - q.lake + high) / (high + 30.0); const int half = R(wide * (0.2 + 0.8 * t * t) + noise1(h, y, 9, 284) * 2); k.p.box(REAR, c - half, y, 2 * half, 3, ink::COALROCK).box(REAR, c - half, y, 2, 3, den_light(q, c - half, y) > 0.3 ? ink::FACET : ink::DEEP); }
    }
    for (int u = a; u < b; ++u) {
        const int top = u < edge - (q.neck > 0 ? edge - q.hole + q.neck : 0) ? den_roof(q, u) : q.pit, bottom = den_floor(q, u), under = std::abs(den_floor(q, u + 1) - den_floor(q, u - 1)) + 7;
        if (bottom <= top) continue;
        const P hang = u < q.hole - q.neck || q.neck == 0 ? den_skin(q, u, top) : 0, lie = bottom > q.lake - 24 ? ink::FACET : den_light(q, u, bottom) > 0.35 ? ink::MOSSD : den_skin(q, u, bottom);
        if (hang != 0) k.p.box(PLAY, u, top - 5, 1, 5, hang, Ground);
        if (lie != 0) k.p.box(PLAY, u, bottom, 1, bottom > q.lake - 24 ? under : 5, lie, Ground);
        k.p.clear(u, top, 1, bottom - top);
        if (k.land.s.water > 0 && bottom > q.lake && top < q.lake) k.p.box(PLAY, u, q.lake, 1, bottom - q.lake, ink::WATER, Wet);
    }
    const int down = q.pit + 4, spur = den_roof(q, q.hole - q.neck - 8) - 6;
    if (q.neck > 0) for (int y = q.yard - 50; y < down; ++y) {                       // the hole itself: its far side is lit at the top and green where that lasts
        const int l = den_shaft(q, y, -1), e = den_shaft(q, y, 1), w = e - l, v = y - q.yard;
        if (const P skin = v > 26 && y < spur ? den_skin(q, l, y) : 0; skin != 0) k.p.box(PLAY, l - 5, y, 5, 1, v < 170 ? ink::MOSSD : skin, Ground);
        k.p.clear(l, y, w, 1);
        for (int u = fdiv(l, 4) * 4; u < std::min(e, edge); u += 4) {
            const double n = noise2(q.seed, u, y, 13, 26, 285);
            const int from = std::max(u, l), to = std::min({u + 4, e, edge}), wall = u - l + R(n * 16);
            k.p.box(REAR, from, y, to - from, 1, v < 6 + n * 4 ? P{0} : v + n * 34 < 50 ? (n > 0.35 ? ink::MOSSF : ink::MOSSD) : wall < 12 ? ink::DEEP : wall < 30 && v < 210 && n > -0.2 ? ink::MOSSD : wall < 24 ? ink::BASALT : P{0});
        }
    }
    if (q.neck > 0) falling_light(k, q.seed, q.yard + 26, q.lake - 40, 46, [&](int y) { const double v = y - q.yard; return std::pair{q.hole + 6 + v * 0.05, q.neck * 0.5 + v * 0.05}; });
    // One pillar the water left. A piece of the old pit floor still lies on it, and a spring still stands on that.
    if (q.pillar > 0) for (int y = q.pit; y < q.bed + 10; ++y) {
        const double t = (y - q.pit) / static_cast<double>(q.bed - q.pit), waist = 25 + 130 * (t - 0.5) * (t - 0.5) + 8 * clamp01(1 - t * 9);
        const int l = q.pillar - R(waist + noise1(q.seed, y, 34, 274) * 9 + noise1(q.seed, y, 7, 286) * 2), e = q.pillar + R(waist + noise1(q.seed, y, 27, 275) * 8);
        for (int u = l; u < e; ++u) k.p.box(PLAY, u, y, 1, 1, u < l + 7 + R(noise1(q.seed, y, 13, 287) * 4) ? den::FLOW : u > e - 6 ? ink::DEEP : fmod_(y + R(noise1(q.seed, u, 40, 288) * 5), 71) < 3 ? ink::FACET : noise2(q.seed, u, y, 26, 40, 289) > 0.25 ? den::GROUT : ink::MARBLE, Ground);
    }
    // Stone hangs where the roof is wet, never under the raft.
    for (int u = fdiv(a, 9) * 9; u < edge; u += 9) {
        const auto h = hash(q.seed, u, 0, 276);
        const int top = den_roof(q, u + 2), len = h % 3 == 0 ? 8 + static_cast<int>(h >> 8 & 31U) : 0;
        if (len == 0 || den_floor(q, u) - top < len + 30 || (q.neck > 0 && u > q.hole - q.neck - 6)) continue;
        for (int i = 0; i < len; ++i) { const int half = 1 + (len - i) * 4 / 40; k.p.box(PLAY, u + 2 - half, top - 6 + i, 2 * half, 1, den::FLOW, Ground); }
    }
}

// ---- the shell
// One corner has gone down with the rock that bore it. What belongs to it is drawn through a hand that leans, and stops at the crack.
struct Split {
    int at = 0, top = 0, foot = 0; uint64_t seed = 0;
    [[nodiscard]] int left(int y) const noexcept { return at + R(noise1(seed, y, 41, 280) * 8 + noise1(seed, y, 11, 281) * 3); }
    [[nodiscard]] int right(int y) const noexcept { return left(y) + 3 + std::max(0, foot - y) * 6 / std::max(1, foot - top); }       // it opens upwards
};
struct Hand {
    const Kit& k; int at = 0, run = 0, drop = 0; const Split* split = nullptr;       // run: cells to a row of fall, towards smaller u
    [[nodiscard]] int off(int u) const noexcept { return run == 0 ? drop : drop + fdiv(at - u, run); }
    const Hand& box(int q, int u, int y, int w, int h, P v, std::uint8_t t = Built) const noexcept {
        if (run == 0) { k.p.box(q, u, y + drop, w, h, v, t); return *this; }
        const int clip = split == nullptr ? 1 << 28 : split->at - 12;
        for (int a = u; a < u + w;) {
            const int o = off(a);
            if (a >= clip) { for (int v_ = y + o; v_ < y + o + h; ++v_) if (a < split->left(v_)) k.p.box(q, a, v_, 1, 1, v, t); ++a; continue; }
            int e = a + 1;
            while (e < std::min(u + w, clip) && off(e) == o) ++e;
            k.p.box(q, a, y + o, e - a, h, v, t);
            a = e;
        }
        return *this;
    }
    const Hand& clear(int u, int y, int w, int h) const noexcept { return box(PLAY, u, y, w, h, 0); }
    const Hand& line(int q, double x0, double y0, double x1, double y1, double t, P v) const { k.p.line(q, x0, y0 + off(R(x0)), x1, y1 + off(R(x1)), t, v); return *this; }
    const Hand& disc(int q, double x, double y, double r, P v) const { k.p.disc(q, x, y + off(R(x)), r, v); return *this; }
    const Hand& ring(int q, double x, double y, double r, double t, P v) const { k.p.ring(q, x, y + off(R(x)), r, t, v); return *this; }
};
enum class Fate : std::uint8_t { Lived, Shut, Lost };
struct Ward { int u0, u1, top, floor; Fate fate; std::string use; bool leans = false; };
struct Shell {
    int u0 = 0, u1 = 0, top = 0, foot = 0, wall = 30, round = 44, crack = 0, mount = 50, camp0 = 0, camp1 = 0;
    std::vector<int> ceil, floor;                                    // of each level
    struct Party { int u; bool sealed, patched; };
    std::vector<Party> cross;                                        // walls between compartments: where, given up for good or not, a cistern's old pipe hole in it or not
    std::vector<Ward> ward;
    std::vector<int> rests;                                          // pairs: from here to here the ground under it bears
    uint64_t seed = 0;
    Split split{};
    [[nodiscard]] bool propped(int u) const noexcept { for (std::size_t i = 0; i + 1 < rests.size(); i += 2) if (rests[i + 1] - rests[i] < 9 && std::abs(rests[i] + 2 - u) < 62) return true; return false; }        // something taller stands here instead
    [[nodiscard]] bool rests_at(int u) const noexcept { if (rests.empty()) return true; for (std::size_t i = 0; i + 1 < rests.size(); i += 2) if (u >= rests[i] && u <= rests[i + 1]) return true; return false; }
};
constexpr int kCross = 18;
// How deep in the concrete a cell lies, or less than nothing outside it.
int cast_depth(const Shell& q, int u, int y) noexcept {
    const int l = u - q.u0, e = q.u1 - 1 - u, t = y - q.top, f = q.foot - 1 - y;
    int d = std::min({l, e, t, f, l + f - 14, e + f - 14});
    const int side = std::min(l, e);
    if (side < q.round && t < q.round) { const double a = q.round - side - 0.5, b = q.round - t - 0.5; d = std::min(d, I(q.round - std::sqrt(a * a + b * b))); }
    return d;
}
P cast_paint(const Shell& q, int u, int y, int d) noexcept {
    if (d == 8 || d == 9) return ink::ASPHALT;                       // tanked between two pours
    if (d == 14 && fmod_(u + y, 9) < 3) return ink::RUST;            // the outer mat of bars
    if (fmod_(y - q.top, 62) == 0) return ink::SOOT;                 // where one day's pour ended
    return d < 8 ? ink::CONC : ink::BOARD;
}
void finish(const Hand& h, const Shell& q, const Ward& w, uint64_t seed) {        // what every room was given when it was new, and what has become of that
    const int ww = w.u1 - w.u0, hh = w.floor - w.top, dado = std::min(18, hh / 3);
    const P wall = w.fate == Fate::Lived ? ink::BONE : w.fate == Fate::Shut ? ink::PALE : den::SEEP;
    h.box(REAR, w.u0, w.top, ww, hh, wall).box(REAR, w.u0, w.top, ww, 5, ink::SOOT);
    h.box(REAR, w.u0, w.floor - dado, ww, dado, w.fate == Fate::Lost ? ink::SOOT : ink::BAND).box(REAR, w.u0, w.floor - dado - 2, ww, 2, w.fate == Fate::Lost ? den::SEEP : ink::BRASS);
    for (int a = fdiv(w.u0 - q.u0, 56) * 56 + q.u0 + 56; a < w.u1 - 8; a += 56) h.box(REAR, a, w.top, 9, hh, w.fate == Fate::Lost ? ink::SOOT : ink::BOARD).box(REAR, a, w.top, 2, hh, ink::CONC);        // the ribs keep one measure through the whole shell
    Rng r(seed);
    if (w.fate == Fate::Lived) for (int i = 0; i < ww / 90; ++i) { const int a = w.u0 + r.in(4, std::max(5, ww - 40)), pw = r.in(16, 34), y = w.top + r.in(8, std::max(9, hh / 2)), ph = r.in(10, 22); h.box(REAR, a, y, pw, ph, i % 2 == 0 ? ink::PALE : den::WASH); }
    if (w.fate == Fate::Lost) for (int a = w.u0 + r.in(0, 20); a < w.u1 - 20; a += r.in(40, 90)) { const int pw = r.in(12, 30); h.box(REAR, a, w.floor - dado, pw, dado, ink::BAND); }          // paint that has held here and there
    h.box(REAR, w.u0, w.floor - 2, ww, 2, ink::IRON);
}
void haunches(const Hand& h, const Ward& w, int size) {              // corners were cast thick
    for (int i = 0; i < size; ++i) h.box(PLAY, w.u0 + i, w.top, 1, size - i, ink::BOARD).box(PLAY, w.u1 - 1 - i, w.top, 1, size - i, ink::BOARD);
}
void steel_door(const Hand& h, int u, int w, int floor, P skin) {    // as thick as the wall it stands in, and it bears like the wall
    h.box(PLAY, u, floor - 32, w, 32, skin).box(PLAY, u - 2, floor - 35, w + 4, 3, ink::MATTE).box(PLAY, u, floor - 32, 2, 32, ink::EDGE).box(PLAY, u + w - 2, floor - 32, 2, 32, ink::IRON);
    h.box(PLAY, u + 3, floor - 17, w - 6, 2, ink::IRON).box(PLAY, u + w / 2 - 1, floor - 25, 2, 18, ink::SCORED);
}
// A coil round a damper, between two plates. Where the rock has gone from under it the coil hangs open, with whatever still clings to it.
void spring(const Kit& k, int c, int y, int h, bool bears, P paint, uint64_t seed) {
    if (!k.sees(c - 34, y - 4, 68, h + 60)) return;
    const int half = 20, turns = 4, len = bears ? h - 10 : h + 4 + static_cast<int>(seed % 9);
    k.p.box(PLAY, c - half - 4, y, 2 * half + 8, 5, ink::MATTE).box(PLAY, c - half - 4, y, 2 * half + 8, 1, ink::EDGE);
    if (bears) k.p.box(PLAY, c - 7, y + 5, 14, h / 2, ink::SCORED).box(PLAY, c - 7, y + 5, 2, h / 2, ink::EDGE).box(PLAY, c - 5, y + 5 + h / 2, 10, h - 10 - h / 2, ink::EDGE);
    else k.p.box(PLAY, c - 7, y + 5, 14, h / 3, ink::RUST).box(PLAY, c - 4, y + 5 + h / 3, 8, 3, ink::IRON);
    for (int i = 0; i < turns; ++i) {
        const double a = y + 5 + len * static_cast<double>(i) / turns, b = y + 5 + len * (i + 0.5) / turns, e = y + 5 + len * (i + 1.0) / turns;
        k.p.line(REAR, c + half, b, c - half, e, 4, ink::IRON).line(PLAY, c - half, a + 2, c + half, b + 2, 5, paint);
        k.p.box(PLAY, c - half - 3, R(a), 5, 5, paint).box(PLAY, c + half - 2, R(b), 5, 5, paint);
        if (!bears) k.p.line(PLAY, c + half, b + 2, c - half, e + 2, 3, paint);
    }
    const int foot = y + 5 + len;
    k.p.box(PLAY, c - half - 4, foot, 2 * half + 8, 5, ink::MATTE);
    if (!bears && seed % 3 != 0) { k.p.box(PLAY, c - half - 2, foot + 5, 2 * half - 6, 12, ink::BOARD).box(PLAY, c - half + 4, foot + 17, 16, 5, den::WASH); for (int i = 0; i < 4; ++i) k.p.box(PLAY, c - half + 2 + i * 7, foot + 17, 1, 8 + static_cast<int>(seed >> (i * 3) & 7U), ink::RUST); }
}
void welded(const Hand& h, int u, int y, int w, int t) {           // plate over a crack, bolted because nobody trusted the weld
    h.box(PLAY, u, y, w, t, den::WELD).box(PLAY, u, y, w, 1, ink::EDGE);
    for (int a = u + 3; a < u + w - 2; a += 7) h.box(PLAY, a, y + t / 2, 2, 2, ink::IRON);
}
void rubble(const Hand& h, int u, int w, int floor, int high, uint64_t seed) {
    for (int a = 0; a < w; ++a) {
        const double t = 2.0 * (a + 0.5) / w - 1;
        const int up = std::max(0, R(high * (1 - t * t) + noise1(seed, a, 9, 282) * high * 0.25));
        for (int v = 0; v < up; v += 4) h.box(PLAY, u + a, floor - up + v, 1, std::min(4, up - v), noise2(seed, a, v, 9, 7, 283) > 0.1 ? ink::BOARD : noise2(seed, a, v, 5, 4, 284) > 0 ? den::WASH : ink::COBBLE);
    }
}

// ---- what the rooms are for. Each use is drawn once; its fate decides who has been there since.
void lamp_on(const Hand& h, int u, int y, bool lit) { h.box(REAR, u - 1, y, 2, 4, ink::IRON).box(REAR, u - 6, y + 4, 12, 3, ink::MATTE).box(REAR, u - 4, y + 7, 8, 2, lit ? ink::LAMP : ink::PANE); }
void duct(const Hand& h, int u, int y, int w, int t) { h.box(REAR, u, y, w, t, ink::ZINC).box(REAR, u, y, w, 2, ink::EDGE).box(REAR, u, y + t - 1, w, 1, ink::IRON); for (int a = u + 14; a < u + w - 4; a += 32) h.box(REAR, a, y - 1, 3, t + 2, ink::MATTE); }
void bunks(const Hand& h, int u, int floor, int n, int tiers, Fate f, uint64_t seed) {
    constexpr std::array<P, 4> blanket{ink::OXIDE, ink::NAVY, den::ENAMEL, ink::BONE};
    for (int i = 0; i < n; ++i) {
        const int a = u + i * 42;
        if (f == Fate::Lost && hash(seed, i, 0, 285) % 3 == 0) { h.line(REAR, a, floor - 3, a + 30, floor - 22, 2, ink::RUST).line(REAR, a + 6, floor - 2, a + 38, floor - 8, 3, ink::RUST); continue; }
        const P bar = f == Fate::Lost ? ink::RUST : ink::MATTE;
        h.box(REAR, a, floor - tiers * 15 - 3, 2, tiers * 15 + 1, bar).box(REAR, a + 34, floor - tiers * 15 - 3, 2, tiers * 15 + 1, bar);
        for (int t = 0; t < tiers; ++t) {
            const int y = floor - 8 - t * 15;
            const auto g = hash(seed, i, t, 286);
            h.box(REAR, a, y, 36, 2, bar);
            if (f == Fate::Lived) h.box(REAR, a + 2, y - 4, 32, 4, blanket[g % 4]).box(REAR, a + 3, y - 5, 7, 2, ink::PALE);
            else if (f == Fate::Shut) h.box(REAR, a + 2, y - 3, 32, 3, ink::PALE).box(REAR, a + 26, y - 7, 8, 4, ink::NAVY);
            else if (g % 2 == 0) h.box(REAR, a + 4, y - 2, 20, 2, ink::TAR);
        }
    }
}
void diesel(const Hand& h, int u, int floor, bool runs, uint64_t seed) {          // 132 long: engine, flywheel, alternator, on one bed
    h.box(REAR, u, floor - 9, 132, 9, ink::BOARD).box(REAR, u, floor - 10, 132, 2, ink::HAZARD);
    h.box(REAR, u + 4, floor - 42, 74, 32, den::ENAMEL).box(REAR, u + 4, floor - 42, 74, 3, ink::EDGE).box(REAR, u + 4, floor - 17, 74, 3, ink::MATTE);
    for (int i = 0; i < 5; ++i) {
        const int a = u + 8 + i * 14;
        if (!runs && i > 1 && (seed >> i & 1U) != 0U) { h.box(REAR, a, floor - 44, 10, 10, ink::OBSIDIAN); continue; }
        h.box(REAR, a, floor - 54, 10, 13, ink::MATTE).box(REAR, a, floor - 54, 10, 2, ink::EDGE).box(REAR, a + 3, floor - 60, 4, 6, ink::BRASS).box(REAR, a + 1, floor - 33, 8, 10, ink::NAVY);
    }
    h.box(REAR, u + 6, floor - 66, 72, 7, runs ? ink::RUST : ink::BARE).box(REAR, u + 6, floor - 66, 72, 1, ink::EDGE);
    h.disc(REAR, u + 87, floor - 27, 20, ink::MATTE).ring(REAR, u + 87, floor - 27, 20, 4, ink::OXIDE).disc(REAR, u + 87, floor - 27, 4, ink::EDGE);
    h.box(REAR, u + 98, floor - 46, 30, 36, ink::NAVY).box(REAR, u + 98, floor - 46, 30, 3, ink::EDGE).box(REAR, u + 102, floor - 38, 22, 2, ink::MATTE).box(REAR, u + 102, floor - 33, 22, 2, ink::MATTE).box(REAR, u + 102, floor - 28, 22, 2, ink::MATTE);
    if (runs) h.box(REAR, u + 108, floor - 54, 12, 8, ink::MATTE).box(REAR, u + 110, floor - 52, 8, 4, ink::LGREEN);
}
void wall_map(const Hand& h, int u, int y, int w, int hh, bool torn, uint64_t seed) {          // the country it was built to govern
    h.box(REAR, u - 4, y - 4, w + 8, hh + 8, ink::OAK).box(REAR, u, y, w, hh, den::ENAMEL);
    for (int b = 0; b < hh; b += 4) for (int a = 0; a < w;) {
        const auto land = [&](int c) { return noise2(seed, c, b, w * 0.42, hh * 0.7, 287) + noise2(seed, c, b, 15, 11, 288) * 0.3 > -0.08; };
        int e = a + 4;
        const bool on = land(a);
        while (e < w && land(e) == on) e += 4;
        e = std::min(e, w);
        if (on) h.box(REAR, u + a, y + b, e - a, std::min(4, hh - b), torn && b > hh / 2 ? ink::PALE : ink::BONE);
        a = e;
    }
    for (int a = w / 6; a < w; a += w / 6) h.box(REAR, u + a, y, 1, hh, ink::MATTE);
    for (int b = hh / 4; b < hh; b += hh / 4) h.box(REAR, u, y + b, w, 1, ink::MATTE);
    Rng r(seed);
    for (int i = 0; i < 7; ++i) { const int a = r.in(8, w - 10), b = r.in(6, hh - 8); h.box(REAR, u + a, y + b, 4, 4, ink::OXIDE); if (i % 3 == 0) h.ring(REAR, u + a + 2, y + b + 2, 11, 1, ink::OXIDE); }
}
void grow(const Hand& h, int u, int floor, int w, int lamp, bool lit, uint64_t seed) {          // tubs of black soil under one hung lamp
    h.box(REAR, u, floor - 16, w, 11, ink::RUST).box(REAR, u + 2, floor - 17, w - 4, 4, den::LOAM).box(REAR, u + 3, floor - 5, 3, 5, ink::IRON).box(REAR, u + w - 6, floor - 5, 3, 5, ink::IRON);
    for (int a = u + 4; a < u + w - 5; a += 6) { const int up = 6 + static_cast<int>(hash(seed, a, 0, 289) % 13); h.box(REAR, a + 1, floor - 17 - up, 2, up, ink::MOSSD).box(REAR, a - 1, floor - 18 - up, 6, 4, hash(seed, a, 1, 289) % 4 == 0 ? ink::MOSSF : ink::MOSS).box(REAR, a, floor - 13 - up / 2, 5, 3, ink::MOSS); }
    h.box(REAR, u + w / 2, lamp - 12, 1, 12, ink::IRON).box(REAR, u + 5, lamp, w - 10, 3, ink::MATTE).box(REAR, u + 8, lamp + 3, w - 16, 2, lit ? ink::LAMP : ink::PANE);
}
void tins(const Hand& h, int u, int floor, int w, int high, uint64_t seed) {      // supplies, exactly as they were stacked
    for (int a = u; a + 26 <= u + w; a += 30) {
        const int n = std::max(1, (high - static_cast<int>(hash(seed, a, 0, 290) % 14)) / 13);
        for (int i = 0; i < n; ++i) h.box(REAR, a, floor - 13 * (i + 1), 26, 12, i % 3 == 2 ? ink::SILVER : ink::OAK).box(REAR, a, floor - 13 * (i + 1), 26, 1, ink::TAR).box(REAR, a + 8, floor - 13 * i - 9, 10, 4, ink::BONE);
    }
}
void fit(const Hand& h, const Ward& w, uint64_t seed) {
    const int ww = w.u1 - w.u0, hh = w.floor - w.top, f = w.floor - 2, c = (w.u0 + w.u1) / 2;
    const bool lived = w.fate == Fate::Lived, lost = w.fate == Fate::Lost;
    Rng r(seed);
    const auto lights = [&](int every, int drop) { const int n = std::max(1, ww / every); for (int i = 0; i < n; ++i) { const int a = w.u0 + ww * (2 * i + 1) / (2 * n); lamp_on(h, a, w.top + drop, lived && (n < 2 || i % 2 == 0)); } };
    h.box(REAR, w.u0, w.top + 8, ww, 3, lived ? ink::CABLE : ink::RUBBER).box(REAR, w.u0, w.top + 12, ww, 2, lost ? ink::RUST : ink::PIPE);
    if (w.use == "generators") {
        const int bay = 148, n = std::max(1, (ww - 8) / bay), a0 = w.u0 + (ww - n * bay) / 2 + 8;
        h.box(REAR, w.u0, w.top + 22, ww, 7, ink::MATTE).box(REAR, w.u0, w.top + 22, ww, 1, ink::EDGE).box(REAR, c - 30, w.top + 16, 26, 14, ink::SIGNAL).box(REAR, c - 18, w.top + 30, 1, 26, ink::IRON).box(REAR, c - 21, w.top + 56, 7, 6, ink::IRON);
        for (int i = 0; i < n; ++i) {
            const int a = a0 + i * bay;
            diesel(h, a, f, i == 0 && !lost, seed + static_cast<uint64_t>(i));
            h.box(REAR, a + 30, w.top + 5, 9, hh - 73, ink::RUST).box(REAR, a + 30, w.top + 5, 2, hh - 73, ink::EDGE).box(REAR, a + 26, w.top + 34, 17, 34, ink::BARE).box(REAR, a + 26, w.top + 34, 17, 2, ink::EDGE);
        }
        if (lived && hh > 118) {                                     // warmest room of all: people sleep on a gallery over the engine
            const int g = w.top + 62, gw = std::min(84, ww * 36 / 100), gu = w.u1 - gw;
            h.box(REAR, gu, g, gw, 4, den::DECKING).box(REAR, gu, g + 4, gw, 3, ink::RUST).box(REAR, gu, g, 3, f - g, ink::RUST);
            h.box(REAR, gu + 6, g - 30, gw - 8, 2, ink::OAK).box(REAR, gu + 8, g - 28, 17, 22, ink::OXIDE).box(REAR, gu + 27, g - 28, 15, 24, den::ENAMEL).box(REAR, gu + 47, g - 28, gw - 53, 19, ink::BONE);
            h.box(REAR, gu + 6, g - 5, 26, 5, ink::NAVY).box(REAR, gu + 36, g - 9, 12, 9, ink::OAK);
            h.line(REAR, w.u0, w.top + 46, gu + 6, w.top + 36, 1, ink::RUBBER);
            for (int i = 0; i < 5; ++i) h.box(REAR, w.u0 + 14 + i * 15, w.top + 46 - i * 1, 9, 9 + i * 5 % 7, i % 3 == 0 ? ink::PALE : i % 3 == 1 ? ink::NAVY : ink::OXIDE);
            lamp_on(h, gu + gw - 14, w.top + 34, true); lamp_on(h, a0 + 58, w.top + 58, true);
        } else if (lived) { lamp_on(h, a0 + 60, w.top + 24, true); }
    } else if (w.use == "map") {
        const int mw = ww * 62 / 100, mh = std::min(hh - 56, 74), mu = w.u0 + (ww - mw) * 2 / 3;
        wall_map(h, mu, w.top + 14, mw, mh, lost, seed);
        for (int i = 0; i < 4; ++i) { const int a = mu + mw * (2 * i + 1) / 8; h.disc(REAR, a, w.top + 8, 5, ink::PALE).ring(REAR, a, w.top + 8, 5, 1, ink::IRON).line(REAR, a, w.top + 8, a + 2, w.top + 5, 1, ink::IRON); }
        const int rows = 2;
        for (int j = 0; j < rows; ++j) { const int up = (rows - 1 - j) * 13; h.box(REAR, w.u0 + 8 + j * 30, f - up, ww - 16 - 60 * j, std::max(1, up), ink::SOOT); }
        for (int a = w.u0 + 20; a < w.u1 - 40; a += 44) { h.box(REAR, a, f - 15, 34, 3, ink::OAK).box(REAR, a + 2, f - 12, 30, 12, ink::TAR).box(REAR, a + 5, f - 20, 8, 5, ink::MATTE).box(REAR, a + 20, f - 18, 6, 3, ink::OXIDE); }
        h.box(REAR, w.u0 + 6, w.top + 22, 34, 30, ink::MATTE).box(REAR, w.u0 + 9, w.top + 26, 28, 18, ink::PANE).box(REAR, w.u0 + 4, w.top + 52, 38, 4, ink::BOARD);       // whoever listened, listened from here
        lights(70, 5);
    } else if (w.use == "filter") {
        duct(h, w.u0, w.top + 10, ww, 13);
        for (int a = w.u0 + 12; a + 30 < w.u1 - 6; a += 38) { h.box(REAR, a + 11, w.top + 23, 6, hh - 58, ink::ZINC).box(REAR, a, f - 32, 28, 30, den::ENAMEL).box(REAR, a, f - 32, 28, 3, ink::EDGE).box(REAR, a, f - 19, 28, 2, ink::MATTE).box(REAR, a + 24, f - 32, 4, 30, ink::NAVY).disc(REAR, a + 12, f - 25, 3, ink::PALE); }
        if (lived) lamp_on(h, c, w.top + 24, false);
    } else if (w.use == "entry") {
        h.box(REAR, w.u0, f - 1, ww, 3, ink::HAZARD);
        for (int a = w.u0 + 10; a + 12 < c - 6; a += 14) h.box(REAR, a, f - 30, 12, 28, ink::NAVY).box(REAR, a, f - 30, 12, 1, ink::EDGE).box(REAR, a + 8, f - 18, 2, 4, ink::BRASS);
        for (int a = c + 6; a < w.u1 - 22; a += 22) h.box(REAR, a, w.top + 14, 2, 12, ink::COPPER).box(REAR, a - 3, w.top + 26, 8, 2, ink::BRASS).box(REAR, a - 8, f - 26, 1, 24, ink::PALE);
        if (lived) lamp_on(h, w.u1 - 24, w.top + 12, true);
    } else if (w.use == "dorm") {
        const int n = std::max(1, (ww - 14) / 42), tiers = std::clamp((hh - 14) / 15, 2, 4);
        bunks(h, w.u0 + (ww - n * 42 + 6) / 2, f, n, tiers, w.fate, seed);
        if (lived) lamp_on(h, w.u0 + ww / 3, w.top + 12, true); else if (!lost) lights(90, 5);
    } else if (w.use == "mess") {
        for (int a = w.u0 + 50; a + 46 < w.u1; a += 58) h.box(REAR, a, f - 15, 42, 3, ink::PINE).box(REAR, a + 5, f - 12, 3, 12, ink::IRON).box(REAR, a + 34, f - 12, 3, 12, ink::IRON).box(REAR, a - 4, f - 8, 50, 2, ink::OAK).box(REAR, a + 10, f - 19, 4, 4, ink::BONE).box(REAR, a + 26, f - 18, 5, 3, ink::COPPER);
        h.box(REAR, w.u0 + 6, f - 26, 34, 26, ink::IRON).box(REAR, w.u0 + 6, f - 28, 34, 3, ink::MATTE).box(REAR, w.u0 + 11, f - 18, 10, 8, lived ? ink::LAMP : ink::OBSIDIAN).box(REAR, w.u0 + 26, w.top + 5, 6, hh - 35, ink::RUST).disc(REAR, w.u0 + 16, f - 31, 5, ink::COPPER);
        if (lived) lamp_on(h, w.u0 + ww * 2 / 3, w.top + 14, true);
    } else if (w.use == "garden") {
        for (int a = w.u0 + 10, i = 0; a + 50 < w.u1 - 2; a += 58, ++i) grow(h, a, f, 50, w.top + std::max(18, hh - 62), lived && i % 2 == 0, seed + static_cast<uint64_t>(i));
        h.box(REAR, w.u0, w.top + 18, ww, 3, den::STREAK);
    } else if (w.use == "store") {
        if (lost) { for (int a = w.u0 + 14; a < w.u1 - 30; a += r.in(40, 70)) h.box(REAR, a, f - 13, 26, 12, ink::TAR); }
        else tins(h, w.u0 + 10, f, ww - 18, hh - 18, seed);
        if (!lost) lights(110, 5);
    } else if (w.use == "stair") {
        const int run = std::max(20, ww - 16);
        for (int y = w.top, i = 0; y < w.floor - 4; y += 31, ++i) { const int e = std::min(31, w.floor - y); h.line(REAR, i % 2 == 0 ? w.u0 + 8 : w.u0 + 8 + run, y + 1, i % 2 == 0 ? w.u0 + 8 + run * e / 31 : w.u0 + 8 + run - run * e / 31, y + e, 5, ink::BOARD).line(REAR, i % 2 == 0 ? w.u0 + 8 : w.u0 + 8 + run, y - 9, i % 2 == 0 ? w.u0 + 8 + run * e / 31 : w.u0 + 8 + run - run * e / 31, y + e - 10, 1, ink::OXIDE); }
        if (lived) lamp_on(h, c, w.top + 6, false);
    } else if (w.use == "cistern") {
        h.box(REAR, w.u0, w.top, ww, hh, den::ENAMEL).box(REAR, w.u0, w.top, ww, 6, ink::SOOT);
        h.box(REAR, w.u1 - 13, w.top, 1, hh, ink::SCORED).box(REAR, w.u1 - 6, w.top, 1, hh, ink::SCORED);
        for (int y = w.top + 4; y < w.floor; y += 6) h.box(REAR, w.u1 - 12, y, 6, 1, ink::SCORED);
        if (h.k.land.s.water > 0) h.box(PLAY, w.u0, w.top + hh * 24 / 100, ww, hh - hh * 24 / 100, ink::WATER, Wet);
    }
}
void cast_shell(const Kit& k, const Shell& q) {
    if (!k.sees(q.u0 - 40, q.top - 40, q.u1 - q.u0 + 80, q.foot - q.top + 160)) return;
    const Hand sound{k}, sunk{k, q.crack, 18, 6, &q.split};
    // the body, cell by cell, because its corners are round and one of them has sunk
    k.c.each(PLAY, k.p.flip ? k.p.ox - q.u1 : k.p.ox + q.u0, q.top - 2, q.u1 - q.u0, q.foot - q.top + 40, [&](int x, int y, P& v, std::uint8_t& tag) {
        const int u = k.p.flip ? k.p.ox - 1 - x : x - k.p.ox, l = q.crack > 0 ? q.split.left(y) : q.u0;
        if (q.crack > 0 && u >= l && u < q.split.right(y)) return;
        const int yy = u < l ? y - sunk.off(u) : y, d = cast_depth(q, u, yy);
        if (d < 0) return;
        v = cast_paint(q, u, yy, d); tag = Built;
    });
    for (std::size_t i = 0; i < q.ward.size(); ++i) {
        const Ward& w = q.ward[i];
        const Hand& h = w.leans ? sunk : sound;
        h.clear(w.u0, w.top, w.u1 - w.u0, w.floor - w.top);
        finish(h, q, w, hash(q.seed, static_cast<int64_t>(i), 0, 291));
        if (!w.leans) haunches(h, w, 9); else fit(h, w, hash(q.seed, static_cast<int64_t>(i), 1, 291));
    }
    if (q.crack == 0) return;
    const Ward &high = q.ward[0], &mid = q.ward[1], &low = q.ward[q.floor.size() - 1];
    const int hole = high.u0 + (high.u1 - high.u0) * 2 / 5, wide = std::min(64, (high.u1 - high.u0) / 3);
    sunk.clear(hole, high.floor, wide, den::kSlab).box(REAR, hole, high.floor, wide, den::kSlab, ink::SOOT);                                // a floor has gone through
    for (int i = 0; i < 6; ++i) sunk.line(PLAY, hole - 2, high.floor + 3 + i % 2 * 5, hole + 6 + i * 2, high.floor + 14 + i * 3, 1, ink::RUST).line(PLAY, hole + wide + 1, high.floor + 3 + i % 2 * 5, hole + wide - 7 - i, high.floor + 12 + i * 2, 1, ink::RUST);
    rubble(sunk, hole - 16, wide + 34, mid.floor, 19, q.seed);
    sunk.line(PLAY, hole + 10, mid.floor - 12, hole + wide - 6, mid.floor - 26, 8, ink::BOARD);
    if (k.land.s.water <= 0) return;
    // In a short ward the floor rises less than 15 cells before the crack.
    // Stop at the sill's elevation so the puddle tapers into the floor.
    const int level = low.floor + std::max(sunk.off(low.u0) - 15, sunk.off(low.u1 - 14));
    for (int u = low.u0; u < low.u1 - 14; ++u) { const int f = low.floor + sunk.off(u); if (f > level) k.p.box(PLAY, u, level, 1, f - level, ink::WATER, Wet); }
}
void plug(const Hand& h, int u, int w, int floor, int high, bool plate, uint64_t seed) {        // newer, paler, and cast against whatever boards there were
    if (plate) { const int m = u + w / 2; h.box(PLAY, m - 2, floor - high, 4, high, ink::RUST).box(PLAY, m - 3, floor - high, 6, 3, ink::IRON).box(PLAY, m - 3, floor - 3, 6, 3, ink::IRON); return; }
    h.box(PLAY, u, floor - high, w, high, ink::PALE).box(PLAY, u, floor - high, w, 2, ink::SOOT);
    for (int y = floor - high + 9; y < floor - 2; y += 9) h.box(PLAY, u, y, w, 1, den::WASH);
    if (w > 14) h.box(PLAY, u + w / 2 - 3, floor - high / 2 - 3, 6, 6, ink::RUST).box(PLAY, u + 2 + static_cast<int>(seed % 5), floor - 8, 4, 4, ink::OAK);
}

// ---- what holds it up now
struct Free {                                          // draws only where nothing stands yet, so a prop ends against what it holds
    const Kit& k;
    const Free& box(int u, int y, int w, int h, P v) const {
        if (w > 0 && h > 0) k.c.each(PLAY, k.p.flip ? k.p.ox - u - w : k.p.ox + u, y, w, h, [&](int, int, P& to, std::uint8_t& tag) { if (tag == Air || tag == Wet) { to = v; tag = Built; } });
        return *this;
    }
    const Free& bar(double x0, double y0, double x1, double y1, int t, P v) const {
        const int a = R(std::min(y0, y1)), b = R(std::max(y0, y1));
        for (int y = a; y < b; ++y) box(R(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0) - t / 2.0), y, t, 1, v);
        return *this;
    }
};
void shore(const Kit& k, int u, int w, int y, int h, int kind, int reach, uint64_t seed) {        // reach: how far to the side a raking shore bears
    if (!k.sees(u - 40 - std::abs(reach), y - h - 20, w + 80 + 2 * std::abs(reach), h + 40)) return;
    const Free f{k};
    const int top = y - h, c = u + w / 2;
    if (kind == 1) {                                                 // the authority's own repair: one battered pier, cast in lifts, with a head to spread the load
        for (int v = top; v < y; ++v) {
            const double t = (v - top) / static_cast<double>(h);
            const int half = R(w * (0.30 + 0.16 * t)) + std::max(0, (reach != 0 ? 14 : 26) - (v - top));
            const int lift = fmod_(v - top, 38);
            f.box(c - half, v, 5, 1, ink::PALE).box(c + half - 6, v, 6, 1, ink::SOOT).box(c - half, v, 2 * half, 1, lift == 0 ? ink::SOOT : lift < 3 ? den::WASH : ink::CONC);
        }
        if (reach != 0) {                                            // a corbel cast on later for what hangs beside it, and packing to take up the gap
            const int d = reach < 0 ? -1 : 1, root = c + d * R(w * 0.28), tip = c + reach, l = std::min(root, tip), len = std::abs(tip - root);
            for (int a = 0; a < len; ++a) { const int u_ = d < 0 ? root - 1 - a : root + a, deep = 46 - a * 30 / len; f.box(u_, top + 34, 1, deep, a % 24 < 2 ? ink::SOOT : a < 4 ? ink::PALE : ink::CONC); }
            f.box(l + (d < 0 ? 0 : len - 4), top + 34, 4, 16, ink::PALE);
            const int m = d < 0 ? l + 4 : l + len - 48;
            f.box(m, top + 28, 44, 6, ink::OAK).box(m, top + 14, 13, 14, den::BOUGH).box(m + 31, top + 14, 13, 14, den::BOUGH).box(m + 17, top + 14, 10, 14, ink::RUST).box(m - 3, top + 7, 50, 7, ink::OAK).box(m + 4, top, 36, 7, den::BOUGH);
        }
        stencil(k, c - 14, top + (reach != 0 ? 82 : 52), 2, 4, ink::BONE, seed);
        return;
    }
    if (kind == 4) {                                                 // a raking shore, as against a bombed house. Its wedges have shaken loose: it waits
        f.box(c - 24, y - 12, 48, 12, ink::GABION).box(c - 17, y - 22, 34, 10, den::BOUGH);
        const double x0 = c, y0 = y - 22, x1 = c + reach, y1 = top + 34;
        const auto on = [&](double t) { return std::pair{mixd(x0, x1, t), mixd(y0, y1, t)}; };
        for (int j = 0; j < 3; ++j) { const auto [a, b] = on(j / 3.0); const auto [d, e] = on((j + 1) / 3.0); f.bar(d, e, a, b, 12, j == 1 ? den::ROLL : j == 0 ? ink::RUST : ink::OXIDE); }
        for (int j = 1; j < 3; ++j) { const auto [a, b] = on(j / 3.0); k.p.box(PLAY, R(a) - 9, R(b) - 7, 18, 14, den::WELD); for (int i = 0; i < 2; ++i) k.p.box(PLAY, R(a) - 6 + i * 10, R(b) - 4, 2, 2, ink::IRON).box(PLAY, R(a) - 6 + i * 10, R(b) + 3, 2, 2, ink::IRON); }
        f.box(R(x1) - 22, R(y1) - 8, 44, 8, den::BOUGH).box(R(x1) - 16, R(y1) - 13, 32, 5, ink::OAK);
        return;
    }
    if (kind == 5) {                                                 // girders let into the rock, and packing driven in over them until the weight came on
        const int out = c + reach;
        k.p.box(PLAY, c - 58, top + 10, 58, 12, den::ROLL).box(PLAY, c - 58, top + 24, 58, 12, ink::OXIDE).box(PLAY, c - 64, top + 4, 8, 38, den::WELD);
        f.box(c, top + 10, out - c, 12, den::ROLL).box(c, top + 24, out - c - 10, 12, ink::OXIDE).box(c, top + 22, out - c - 4, 2, ink::IRON);
        for (int a = c + 10; a < out - 12; a += 16) k.p.box(PLAY, a, top + 26, 2, 8, ink::IRON).box(PLAY, a, top + 13, 2, 6, ink::SCORED);
        f.box(out - 34, top - 6, 30, 16, den::BOUGH).box(out - 64, top - 6, 22, 16, ink::OAK);
        k.p.line(PLAY, c - 4, y + 8, out - 24, top + 36, 9, ink::RUST).box(PLAY, c - 10, y - 4, 12, 18, den::WELD);
        return;
    }
    if (kind == 2) {                                                 // timber sets with a cap, and laths behind
        const int n = std::max(1, w / 36);
        f.box(u, top, w, 7, ink::OAK).box(u, y - 6, w, 6, ink::TAR);
        for (int i = 0; i <= n; ++i) { const int a = u + 3 + (w - 14) * i / n; f.box(a, top + 7, 8, h - 13, i % 2 == 0 ? ink::OAK : ink::SILVER); if (i < n && i % 2 == 0) f.bar(a + 8, y - 8, a + (w - 14) / n, top + 8, 4, ink::PINE); }
        return;
    }
    // Salvage: a trestle of whatever was long enough for legs, spliced where it was not; then a crib of timber built up to meet the concrete.
    // The legs are stout for the weight they stand under, and no match for that weight dropped on them.
    const int crib = kind != 0 ? 8 : h < 96 ? h - 6 : std::min(46, h / 4), foot = kind == 0 ? 18 : 6, leg = 11, first = top + crib;
    const double wide = kind == 0 ? w * 0.5 + h * 0.07 : w * 0.5, narrow = kind == 0 ? w * 0.36 : w * 0.5;
    const auto at = [&](int v, int side) { const double t = clamp01((v - first) / static_cast<double>(y - foot - first)); return c + side * R(mixd(narrow, wide, t)) - leg / 2; };
    if (kind != 0 || h >= 96) f.box(at(y - foot, -1) - 8, y - foot, leg + 16, foot, kind == 0 ? ink::GABION : ink::BOARD).box(at(y - foot, 1) - 8, y - foot, leg + 16, foot, kind == 0 ? ink::GABION : ink::BOARD);
    constexpr std::array<P, 4> stock{ink::RUST, den::ROLL, ink::OXIDE, ink::BARE};
    if (kind != 0 || h >= 96) for (int v = first, i = 0; v < y - foot; ++i) {
        const int len = std::min(y - foot - v, 44 + static_cast<int>(hash(seed, i, 0, 293) % 22)), end = v + len;
        const P a = stock[hash(seed, i, 1, 293) % 4], b = stock[hash(seed, i, 2, 293) % 4];
        f.bar(at(v, -1) + leg / 2.0, v, at(end, -1) + leg / 2.0, end, leg, a).bar(at(v, 1) + leg / 2.0, v, at(end, 1) + leg / 2.0, end, leg, b);
        const int l = at(end, -1) + leg, e = at(end, 1);
        if (len > 24) { k.p.line(REAR, at(v, 1), v, l, end - 4, 3, ink::IRON).line(REAR, at(v, -1) + leg, v, e, end - 4, 3, i % 2 == 0 ? ink::MATTE : ink::RUST); }
        f.box(l, end - 6, e - l, 6, ink::RUST);
        k.p.box(PLAY, l - leg - 2, end - 9, leg + 4, 9, den::WELD).box(PLAY, e - 2, end - 9, leg + 4, 9, den::WELD);
        v = end;
    }
    if (kind != 0) { f.box(u, top, w, 8, ink::RUST); return; }
    if (h < 96) f.box(u, y - 6, w, 6, ink::BOARD);                  // short: packing and nothing else
    const int cw = 2 * R(narrow) + leg + 14, cu = c - cw / 2;
    for (int v = first - 8, i = 0; v > top - 24; v -= 8, ++i) {
        if (i % 2 == 0) f.box(cu - 5, v, cw + 10, 8, i % 4 == 0 ? ink::OAK : ink::TAR);
        else f.box(cu, v, 22, 8, den::BOUGH).box(cu + cw - 22, v, 22, 8, den::BOUGH).box(c - 8, v, 16, 8, ink::SILVER);
    }
}
// Two floors of whatever was at hand, hung from the raft, with the only light in the cave.
void camp(const Kit& k, int u, int y, int w, int drop, int deep, uint64_t seed) {
    if (!k.sees(u - 40, y - 4, w + 80, std::max(deep, drop) + 180)) return;
    Rng r(seed);
    const int f = y + drop, hut = std::min(w * 46 / 100, 92), low = f + 50, lw = w * 48 / 100, lu = u + std::max(6, w * 30 / 100);
    for (const int a : {u + 5, u + hut + 6, u + w - 8}) k.p.box(PLAY, a, y, 3, drop, ink::BARE).box(PLAY, a - 4, y, 11, 4, den::WELD).box(PLAY, a - 2, y + drop / 3, 7, 5, ink::RUST);
    k.p.box(PLAY, u, f, w, 4, den::DECKING).box(PLAY, u, f + 4, w, 4, ink::RUST).box(PLAY, u, f, w, 1, ink::OAK);
    for (int a = u + 14; a < u + w - 6; a += 26) k.p.box(PLAY, a, f + 8, 5, 3, ink::TAR);
    const Hand h{k};
    // the hut
    const int top = f - 42;
    k.p.box(REAR, u + 2, top, hut, 42, ink::SILVER).box(REAR, u + 2, f - 13, hut, 13, ink::TAR).box(PLAY, u, top - 1, 4, 43, ink::OAK).box(PLAY, u + hut, top - 1, 4, 14, ink::OAK).line(PLAY, u - 8, top - 6, u + hut + 12, top, 4, ink::CORR);
    k.p.box(REAR, u + 9, f - 22, 20, 20, ink::IRON).box(REAR, u + 12, f - 17, 9, 8, ink::LAMP).box(REAR, u + 16, top - 26, 5, 24 + 20, ink::RUST);
    bunks(h, u + hut - 42, f - 1, 1, 2, Fate::Lived, r.next());
    lamp_on(h, u + hut / 2 + 6, top + 3, true);
    rail(k, REAR, u + hut + 6, f, w - hut - 8, 12);
    k.p.box(REAR, u + hut + 14, f - 16, 14, 16, ink::NAVY).box(REAR, u + hut + 14, f - 16, 14, 2, ink::EDGE).box(REAR, u + hut + 32, f - 12, 16, 12, ink::OAK);
    // the garden below it, over the water it drinks
    for (const int a : {lu + 4, lu + lw - 7}) k.p.box(PLAY, a, f + 8, 3, low - f - 8, ink::BARE);
    k.p.box(PLAY, lu, low, lw, 5, den::DECKING).box(PLAY, lu, low + 5, lw, 3, ink::RUST).box(PLAY, lu, low, lw, 1, ink::OAK);
    for (int a = lu + 10; a + 40 < lu + lw; a += 48) grow(h, a, low, 40, low - 36, a < lu + 30, r.next());
    ladder(k, REAR, lu - 12, f - 4, low - f + 8);
    k.p.box(REAR, u + w - 14, y, 4, deep, den::STREAK);           // drawn off the lake, up to the rooms above
}
void blast_lock(const Kit& k, int u, int y, int w, int h) {
    if (!k.sees(u - 20, y - h - 30, w + 40, h + 60)) return;
    constexpr int t = 18;
    const Hand q{k};
    k.p.box(PLAY, u, y - h - 18, w, h + 30, ink::BOARD).box(PLAY, u, y - h - 18, w, 7, ink::CONC).box(PLAY, u + 8, y - h - 11, w - 16, 2, ink::ASPHALT);
    for (int a = u + 6; a < u + w - 4; a += 9) k.p.box(PLAY, a, y - h - 6, 3, 1, ink::RUST);
    k.p.clear(u + t, y - h, w - 2 * t, h);
    k.p.box(REAR, u, y - h, w, h, ink::PALE).box(REAR, u, y - h, w, 5, ink::SOOT).box(REAR, u, y - 18, w, 18, ink::BAND).box(REAR, u, y - 20, w, 2, ink::BRASS).box(REAR, u, y - 2, w, 2, ink::HAZARD);
    const int m = u + w / 2;
    k.p.box(PLAY, m - 16, y - h, 11, h - 31, ink::BOARD).box(PLAY, m - 16, y - 33, 11, 3, ink::HAZARD).box(PLAY, m + 8, y - 12, 10, 12, ink::BOARD).box(PLAY, m + 8, y - 13, 10, 2, ink::HAZARD);       // nothing passes in a straight line
    for (const int a : {m - 32, m + 28}) k.p.disc(REAR, a, y - h + 15, 7, ink::MATTE).ring(REAR, a, y - h + 15, 7, 2, ink::OXIDE);
    steel_door(q, u, t, y, den::WELD); steel_door(q, u + w - t, t, y, den::WELD);
    lamp_on(q, m + 30, y - h + 4, false);
}
void air_shaft(const Kit& k, int c, int y, int ground, int up, bool stack, uint64_t seed) {
    if (!k.sees(c - 60, ground - up - 40, 120, y - ground + up + 60)) return;
    constexpr int in = 9, t = 8;
    if (y > ground + 20) {
        const int roof = y - den::kRoof;
        k.p.box(PLAY, c - in - t, ground - 4, 2 * (in + t), roof - ground - 6, ink::BOARD).box(PLAY, c - in, roof - 10, 2 * in, 10, 0).clear(c - in, ground - 4, 2 * in, y - ground + 4);
        k.p.box(REAR, c - in, ground - 4, 2 * in, y - ground + 4, ink::SOOT).box(REAR, c - 5, ground - 4, 10, y - ground + 4, stack ? ink::RUST : ink::ZINC).box(REAR, c - 5, ground - 4, 2, y - ground + 4, ink::EDGE);
        for (int v = ground + 20; v < y - 6; v += 30) k.p.box(REAR, c - 7, v, 14, 3, ink::MATTE);
    }
    if (stack) {
        k.p.box(PLAY, c - 22, ground - 13, 44, 17, ink::BOARD).box(PLAY, c - 24, ground - 15, 48, 4, ink::CONC).box(PLAY, c - 7, ground - up - 34, 14, up + 20, ink::RUST).box(PLAY, c - 7, ground - up - 34, 3, up + 20, ink::BARE).box(PLAY, c - 12, ground - up - 44, 24, 4, ink::MATTE).box(PLAY, c - 2, ground - up - 40, 4, 8, ink::IRON);
        k.p.line(REAR, c, ground - up - 10, c - 40, ground, 1, ink::IRON).line(REAR, c, ground - up - 10, c + 40, ground, 1, ink::IRON);
        return;
    }
    // Cast as thick as the shell itself: a stem, and a cap that a wheel could roll over.
    const int cap = ground - up;
    k.p.box(PLAY, c - 26, cap + 10, 52, up - 6, ink::BOARD).box(PLAY, c - 26, cap + 10, 5, up - 6, ink::CONC).box(PLAY, c - 32, ground - 6, 64, 12, ink::BOARD);
    k.p.box(REAR, c - 26, cap + 4, 52, 12, ink::SOOT);
    for (const int a : {-24, -8, 8, 20}) k.p.box(PLAY, c + a, cap + 2, 5, 10, ink::MATTE);
    k.p.arc(PLAY, c, cap + 4, 48, 20, 0, ink::BOARD, -1, 0).arc(PLAY, c, cap + 4, 48, 20, 4, ink::CONC, -1, 0).box(PLAY, c - 48, cap + 1, 96, 4, ink::CONC);
    k.p.runs(PLAY, c - 48, cap - 10, 96, up + 8, {ink::BOARD, ink::CONC}, den::SEEP, 0.4, seed);
}

// ---- the pit, and the ways into it
void gallery(const Kit& k, int u0, int y0, int u1, int y1, int high, Fate fate, uint64_t seed) {        // cast against the rock, a rib to every fourth yard
    if (u1 - u0 < 12 || !k.sees(u0 - 10, std::min(y0, y1) - high - 30, u1 - u0 + 20, std::abs(y1 - y0) + high + 60)) return;
    const P wall = fate == Fate::Lost ? den::SEEP : fate == Fate::Shut ? ink::PALE : ink::BOARD;
    for (int u = u0; u < u1; ++u) {
        const int f = R(mixd(y0, y1, (u + 0.5 - u0) / (u1 - u0))), t = f - high, in = fmod_(u - u0, 52);
        k.p.box(PLAY, u, t - 11, 1, 11, in < 9 ? ink::CONC : ink::BOARD).box(PLAY, u, f, 1, 9, ink::BOARD).box(PLAY, u, t - 8, 1, 1, ink::ASPHALT);
        k.p.clear(u, t, 1, high);
        k.p.box(REAR, u, t, 1, high, in < 9 ? ink::BOARD : wall).box(REAR, u, t, 1, 4, ink::SOOT);
        if (in >= 9) k.p.box(REAR, u, f - 14, 1, 14, fate == Fate::Lost ? ink::SOOT : ink::BAND);
        k.p.box(REAR, u, t + 6, 1, 3, ink::RUBBER).box(REAR, u, f - 2, 1, 2, ink::IRON);
    }
    if (fate == Fate::Lived) for (int a = u0 + 60; a < u1 - 30; a += 210) lamp_on(Hand{k}, a, R(mixd(y0, y1, static_cast<double>(a - u0) / (u1 - u0))) - high + 3, hash(seed, a, 0, 326) % 2 == 0);
}
void pit_walls(const Kit& k, const Den& q) {
    const int l = q.u0 - q.gap, e = q.u1 + q.gap;
    if (!k.sees(l - 90, q.yard, e - l + 180, q.pit - q.yard + 40)) return;
    // Cover: earth, then rubble to burst a bomb in, then a slab, and a hand's breadth of nothing over the roof.
    const int from = q.neck > 0 ? l - 14 : l - 44;                   // on one side the edge of the slab stands in the open now
    for (int u = from; u < e + 44; ++u) { const int d = q.neck > 0 ? e + 43 - u : std::min(u - l + 44, e + 43 - u), t = q.top - 42 + (d < 30 ? (30 - d) / 3 : 0); k.p.box(PLAY, u, t, 1, q.top - 26 - t, ink::COBBLE); }
    k.p.box(PLAY, from, q.top - 26, e + 44 - from, 18, ink::BOARD).box(PLAY, from, q.top - 26, e + 44 - from, 3, ink::CONC);
    if (q.neck > 0) for (int i = 0; i < 6; ++i) k.p.box(PLAY, from - 6 - i * 5 % 13, q.top - 23 + i * 3, 8 + i * 5 % 13, 1, ink::RUST).box(PLAY, from + i * 2 - 2, q.top - 14 + i, 4, 2, 0);
    for (int u = from + 8; u < e + 40; u += 9) k.p.box(PLAY, u, q.top - 12, 3, 1, ink::RUST).box(PLAY, u + 4, q.top - 20, 3, 1, ink::RUST);
    k.p.clear(l, q.top - 8, e - l, q.pit - q.top + 8).box(REAR, l, q.top - 8, e - l, q.pit - q.top + 8, ink::SOOT);
    if (q.neck > 0) for (int y = q.top - 8; y < q.pit; y += 3) { const int in = R(22 + noise1(q.seed, y, 61, 333) * 16 + noise1(q.seed, y, 14, 334) * 6); k.p.box(REAR, l, y, in, 3, 0).box(REAR, l + in, y, 4, 3, ink::DEEP); }
    for (int y = q.top - 8; y < q.pit; ++y) {                        // the rock was cut to a line, bolted and sprayed
        const int a = 5 + R(noise1(q.seed, y, 13, 295) * 2), b = 5 + R(noise1(q.seed, y, 15, 296) * 2);
        if (q.neck == 0) k.p.box(PLAY, l - 5, y, a, 1, den::GROUT);
        k.p.box(PLAY, e + 5 - b, y, b, 1, den::GROUT);
    }
    for (int y = q.top + 24; y < q.pit - 10; y += 46) for (const int side : {0, 1}) { if (side == 0 && q.neck > 0) continue; const double u = side ? e + 4 : l - 4, d = side ? 1 : -1; k.p.line(PLAY, u, y, u + d * 58, y + 20, 2, ink::SCORED).box(PLAY, side ? e - 2 : l - 3, y - 5, 5, 11, ink::IRON); }
    k.p.box(PLAY, q.lip - 10, q.pit, e - q.lip + 10, 7, ink::BOARD);
    for (int i = 0; i < 5; ++i) k.p.box(PLAY, q.lip - 18 - i * 3, q.pit + 1 + i, 9 + i, 1, ink::RUST);
}
// Lime was burned here long before anybody was afraid of the sky. The pit cut the old drift in two; the shell stands in the gap.
void old_drift(const Kit& k, const Den& q) {
    const int w = q.u1 - q.u0, b = q.hole - q.neck + 12, a = b - 170, f = q.top + 156, high = 42;
    if (!k.sees(a - 20, q.top - 20, q.u0 + w / 3 - a + 40, q.pit - q.top + 40)) return;
    for (int u = a; u < b; ++u) {
        const int in = fmod_(u, 34), t = f - high - 1, wall = den_shaft(q, f - 20, -1), torn = u - wall + 6 + static_cast<int>(hash(q.seed, u / 6, 0, 330) % 11);
        if (torn > 14) break;
        if (torn < 9) k.p.box(PLAY, u, t - 9, 1, 9, in < 5 ? den::SOAKED : ink::RED);
        k.p.box(PLAY, u, f, 1, 6, ink::RED).clear(u, t, 1, high + 1);
        k.p.box(REAR, u, t, 1, high + 1, in < 5 ? ink::RED : ink::KILN).box(REAR, u, f - 2, 1, 1, ink::SCORED);
    }
    for (int u = a + 30; u < b - 26; u += 34) k.p.box(REAR, u, f - high + 1, 4, high - 1, ink::OAK).box(REAR, u - 5, f - high + 1, 14, 4, ink::OAK);
    k.p.box(REAR, a + 92, f - 17, 26, 11, ink::RUST).disc(REAR, a + 98, f - 5, 4, ink::IRON).disc(REAR, a + 112, f - 5, 4, ink::IRON);
    rubble(Hand{k}, a - 12, 46, f, 38, q.seed);
    k.p.box(PLAY, a - 8, f - high - 10, 8, high + 16, ink::RED);
    // Its back wall still runs on across the hole for a way.
    for (int u = q.hole - q.neck + 8; u < q.u0 - q.gap; ++u) { const int off = std::min(u - q.hole + q.neck - 8, q.u0 - q.gap - u), up = high + 8 - R(off * 1.1) - static_cast<int>(hash(q.seed, u / 5, 0, 331) % 9); if (up > 5) k.p.box(REAR, u, f - up, 1, up + 4, up > high ? ink::RED : ink::KILN); }
    // Behind the corner, for whoever sees it go: the rest of the drift, the boards the wall was cast against, and the bolts.
    const int l = q.u0 + 6, e = q.u0 + w * 25 / 100, t = q.top - 8, h = q.pit - q.mount - q.top + 4;
    for (int u = l + 24; u < e; u += 48) for (int y = t + 26; y < t + h - 20; y += 46) k.p.box(MID, u, y, 7, 7, ink::IRON).box(MID, u + 2, y + 2, 3, 3, ink::EDGE);
    for (int u = l; u < e; ++u) { const int gone = static_cast<int>(hash(q.seed, u / 6, 0, 332) % 13) - (u - l) / 2, up = std::max(0, gone); k.p.box(MID, u, f - high - 12 + up, 1, high + 24 - 2 * up, ink::RED).box(MID, u, f - high + up / 2, 1, high - up, ink::KILN).box(MID, u, f - 3, 1, 2, ink::SCORED); }
    for (int u = l + 8; u < e; u += 34) k.p.box(MID, u, f - high, 5, high, ink::OAK).box(MID, u - 6, f - high, 17, 5, ink::OAK);
    for (int u = l + 40; u < l + 130; u += 15) k.p.box(MID, u, f + 26, 4, t + h - f - 30, ink::PINE);
    for (int y = f + 30; y < t + h - 12; y += 12) k.p.box(MID, l + 40, y, 90, 10, ink::SILVER);
}
void ways_in(const Kit& k, const Den& q) {
    const int from = q.u1 + q.gap + 136;
    gallery(k, from, q.hall, q.gate - 10, q.sill, 44, Fate::Lived, q.seed);
    k.p.box(PLAY, q.u1, q.hall, q.gap + 2, 5, den::TREAD).box(PLAY, q.u1 + 9, q.hall + 5, 6, 3, ink::RUBBER);
    rail(k, REAR, q.u1, q.hall, q.gap, 12);
    // The portal is thicker than it is high, and what stands before it is there to be hit first.
    const int g = q.gate, s = q.sill;
    if (k.sees(g - 60, s - 110, 240, 160)) {
        k.p.poly(PLAY, {{g - 34.0, s - 84.0}, {g + 10.0, s - 84.0}, {g + 22.0, s - 56.0}, {g + 22.0, s + 12.0}, {g - 34.0, s + 12.0}}, ink::BOARD).box(PLAY, g - 38, s - 88, 78, 9, ink::CONC).box(PLAY, g + 10, s - 60, 46, 10, ink::BOARD).box(PLAY, g + 10, s - 60, 46, 3, ink::CONC);
        k.p.clear(g - 34, s - 42, 60, 42).box(REAR, g - 34, s - 42, 60, 42, ink::SOOT);
        k.p.box(PLAY, g - 4, s - 42, 7, 42, ink::RUST).box(PLAY, g - 4, s - 42, 2, 42, ink::BARE).box(PLAY, g - 4, s - 22, 7, 2, ink::IRON);
        // Keep the blast deflector on the level forecourt, even when the
        // entrance is tight against the neighbouring district.
        const int foot = std::min(g + 90, q.L - 52);
        k.p.poly(PLAY, {{foot + 2.0, s - 50.0}, {foot + 14.0, s - 50.0}, {foot + 32.0, s + 10.0}, {foot + 0.0, s + 10.0}}, ink::BOARD).box(PLAY, foot, s - 54, 16, 5, ink::CONC);
        k.p.runs(PLAY, g - 38, s - 80, 60, 90, {ink::BOARD, ink::CONC}, den::SEEP, 0.4, q.seed);
        k.p.box(REAR, g + 26, s - 50, 16, 3, ink::MATTE);
    }
    if (q.wing1 == 0) return;
    // Off the lowest level ran one more gallery. Its end met the cave, and it was given up behind two bulkheads.
    gallery(k, q.wing0, q.wing, q.wing1, q.wing, 56, Fate::Shut, q.seed);
    gallery(k, q.wing1, q.wing, q.sump - 36, q.wing, 56, Fate::Lost, q.seed);
    k.p.box(PLAY, q.wing0, q.wing - 67, 10, 76, ink::BOARD);
    if (!k.sees(q.u1, q.wing - 260, q.L - q.u1, 340)) return;
    const int head = std::max(q.hall, q.sill) + 34, sole = q.wing + 44, level = (head + q.wing) / 2 - 6;          // water came down the fault and hollowed it
    for (int y = head; y < sole; ++y) {
        const double t = (y - head) / static_cast<double>(sole - head), swell = 1 - (2 * t - 1) * (2 * t - 1);
        // On a short hill the fault can cross the dry store, even severing
        // its bulkhead. The flooded end opens only beyond that partition.
        const int half = R(10 + 34 * swell * (0.6 + 0.4 * t) + noise1(q.seed, y, 33, 297) * 11 + noise1(q.seed, y, 9, 298) * 3);
        const int m = std::max(q.wing1 + 16 + half, den_fault(q, true, y) - 58 - R(26 * t));
        const int l = y > q.wing - 52 && y < q.wing ? std::min(m - half, q.sump - 38) : m - half, w = m + half - l;
        if (y < q.wing - 52 || y >= q.wing) k.p.box(PLAY, l - 6, y, 6, 1, y > level - 10 ? ink::FACET : den_skin(q, l, y) != 0 ? den::FLOW : ink::FACET, Ground);
        k.p.box(PLAY, l + w, y, 7, 1, ink::MARBLE, Ground).clear(l, y, w, 1).box(REAR, l, y, w, 1, y / 26 % 2 == 0 ? ink::BASALT : ink::DEEP);
        if (k.land.s.water > 0 && y >= level) k.p.box(PLAY, l, y, w, 1, ink::WATER, Wet);
    }
    for (int i = 0; i < 3; ++i) { const auto roll = hash(q.seed, i, 1, 299); const int u = den_fault(q, true, head) - 76 + i * 13 + static_cast<int>(roll % 7U), len = 6 + static_cast<int>(roll >> 8 & 15U); k.p.box(PLAY, u, head - 3, 4, 6 + len / 2, den::FLOW, Ground).box(PLAY, u + 1, head, 2, 4 + len, den::FLOW, Ground); }
    // The broken gallery and the cave meet, so they share a waterline.
    const int fill = std::max(level, q.wing - 56);
    if (k.land.s.water > 0) k.c.each(PLAY, k.p.flip ? k.p.ox - q.sump + 30 : k.p.ox + q.wing1, fill, q.sump - 30 - q.wing1, q.wing - fill, [](int, int, P& v, std::uint8_t& tag) { if (tag == Air) { v = ink::WATER; tag = Wet; } });
}
void landing(const Kit& k, const Den& q) {
    // Whoever lives under the raft keeps a boat.
    const int from = std::max(q.pillar, q.lip - 260);
    if (!k.sees(from - 100, q.pit, q.lip - from + 160, kDepth)) return;
    int b = q.lip; while (b > from && den_floor(q, b) < q.lake - 6) --b;
    k.p.box(PLAY, b - 40, q.lake - 9, 62, 4, den::DECKING).box(PLAY, b - 36, q.lake - 5, 4, 34, ink::TAR).box(PLAY, b - 8, q.lake - 5, 4, 24, ink::TAR).box(REAR, b - 40, q.lake - 21, 1, 12, ink::OAK);
    for (int v = 0; v < 8; ++v) k.p.box(REAR, b - 92 + v, q.lake - 7 + v, 44 - 2 * v, 1, v < 2 ? ink::OAK : ink::OXIDE);
    ladder(k, REAR, b + 4, q.pit + 30, q.lake - 39 - q.pit);
}
// The guardhouse stood too near. Half of it is still at the edge.
void gatehouse(const Kit& k, const Den& q) {
    const int e = q.u0 - q.gap - 40, u = e + 22, y = k.finished(u + 40) + 2;
    if (!k.sees(q.hole - 180, y - 100, 560, kDepth)) return;
    k.p.box(PLAY, u - 14, y - 4, 104, 12, ink::BOARD).box(PLAY, u + 72, y - 50, 9, 48, ink::BOARD).box(PLAY, u + 16, y - 50, 7, 48, ink::BOARD).box(PLAY, u - 6, y - 60, 96, 11, ink::CONC);
    k.p.box(REAR, u + 23, y - 49, 49, 45, ink::SOOT).box(REAR, u + 32, y - 40, 30, 15, ink::PANE).box(REAR, u + 23, y - 18, 49, 14, ink::BAND);
    for (int i = 0; i < 4; ++i) k.p.box(PLAY, u - 14 - 5 - i * 2, y - 58 + i * 3, 13 + i * 2, 1, ink::RUST);
    const int c = q.hole + 2, f = den_floor(q, c) + 4;               // and the other half, far down, where the light still finds it
    k.p.poly(PLAY, {{c - 40.0, f + 8.0}, {c - 30.0, f - 34.0}, {c - 20.0, f - 32.0}, {c - 27.0, f + 10.0}}, ink::BOARD).poly(PLAY, {{c - 44.0, f - 34.0}, {c - 41.0, f - 46.0}, {c + 42.0, f - 20.0}, {c + 39.0, f - 8.0}}, ink::CONC).poly(PLAY, {{c + 22.0, f - 14.0}, {c + 34.0, f - 11.0}, {c + 30.0, f + 12.0}, {c + 20.0, f + 12.0}}, ink::BOARD);
    for (int i = 0; i < 4; ++i) k.p.line(PLAY, c + 40, f - 17 + i * 3, c + 52 + i * 2, f - 16 + i * 4, 1, ink::RUST);
    tree(k.c, REAR, k.x(c + 62), den_floor(q, c + 62) + 2, 40, 62, hash(q.seed, 1, 0, 321), ink::CHAR, ink::MOSSD, ink::MOSSF);
    for (int m = c - 80; m < c + 104; m += 5) { const auto g = hash(q.seed, m, 0, 322); const int at = den_floor(q, m); if (at > q.lake - 3 || g % 4 == 0) continue; k.p.box(PLAY, m, at - 1 - static_cast<int>(g >> 5 & 1U), 5, 4, g % 3 == 0 ? ink::MOSSF : ink::MOSSD, Ground).box(REAR, m + 1, at - 5 - static_cast<int>(g >> 8 & 7U), 1, 10, ink::MOSS); }
    {   // what stood under the corner before
        const int a = q.u0 + 34, w = q.lake;
        k.p.line(REAR, a, w + 40, a + 66, w - 58, 9, ink::RUST).line(REAR, a + 44, w + 44, a + 100, w - 34, 9, ink::BARE).line(REAR, a + 26, w - 4, a + 74, w + 6, 5, ink::RUST).line(REAR, a + 50, w - 38, a + 96, w - 28, 5, ink::RUST).line(REAR, a + 34, w - 12, a + 92, w - 28, 3, ink::IRON);
    }
    {   // and one of the springs that went with it
        const int a = q.hole + 96, g = std::min(den_floor(q, a), q.lake + 10);
        for (int i = 0; i < 5; ++i) k.p.line(REAR, a + i * 13, g + 4, a + i * 13 + 8, g - 26, 5, ink::RUST).line(REAR, a + i * 13 + 8, g - 26, a + i * 13 + 13, g + 4, 3, ink::RUST);
        k.p.box(REAR, a - 6, g - 28, 5, 36, ink::MATTE);
    }
    for (int i = -3; i < 6; ++i) { const int a = q.hole + i * 58 + 20; if ((a > q.hole - q.neck - 24 && a < q.u0 - q.gap) || (a > u - 20 && a < u + 100)) continue; const int g = k.finished(a); k.p.box(REAR, a, g - 26, 3, 30, ink::CONC).box(REAR, a - (i % 2 == 0 ? 5 : 0), g - 28, 6, 3, ink::CONC); }
}

// ---- the other two kinds of shelter
// A hall is one long vault cut in from the hillside. The first were bricked, the next were cast; both were divided by walls with doors.
void hall_run(const Kit& k, int u0, int u1, int f, int high, bool cast, int broken, uint64_t seed) {       // broken: -1 its left end is torn off, 1 its right, 0 neither
    if (u1 - u0 < 20 || !k.sees(u0 - 20, f - high - 30, u1 - u0 + 40, high + 60)) return;
    const int t = cast ? 13 : 12;
    const P body = cast ? ink::BOARD : ink::RED, rib = cast ? ink::CONC : den::SOAKED;
    for (int u = u0; u < u1; ++u) {
        const int torn = broken < 0 ? u0 + 3 + static_cast<int>(hash(seed, u / 5, 0, 314) % 13) - u : broken > 0 ? u - u1 + 4 + static_cast<int>(hash(seed, u / 5, 1, 314) % 13) : 0;
        const int in = fmod_(u - u0, cast ? 56 : 38), y = f - high;
        if (torn <= 0) k.p.box(PLAY, u, y - t, 1, t, in < 8 ? rib : body);
        k.p.box(PLAY, u, f, 1, t - 2, torn > 3 ? P{0} : cast ? ink::BOARD : in < 8 ? den::SOAKED : ink::RED);
        if (cast && torn <= 0) k.p.box(PLAY, u, y - 5, 1, 1, in % 9 < 3 ? ink::RUST : ink::BOARD).box(PLAY, u, y - t + 3, 1, 1, ink::ASPHALT);
        k.p.clear(u, y, 1, high).box(REAR, u, y, 1, high, in < 8 ? rib : cast ? ink::BOARD : ink::KILN).box(REAR, u, y, 1, 5, ink::SOOT);
    }
    for (int u = u0 + 40; u < u1 - 20; u += 170) lamp_on(Hand{k}, u, f - high + 2, false);
}
void headwall(const Kit& k, int g, int s, int high, bool cast) {     // where a hall comes out of the hill
    if (!k.sees(g - 60, s - high - 60, 240, high + 90)) return;
    const P body = cast ? ink::BOARD : ink::RED, cap = cast ? ink::CONC : ink::DRESS;
    k.p.poly(PLAY, {{g - 34.0, s - high - 40.0}, {g + 8.0, s - high - 40.0}, {g + 20.0, s - high - 12.0}, {g + 20.0, s + 12.0}, {g - 34.0, s + 12.0}}, body).box(PLAY, g - 38, s - high - 45, 60, 8, cap);
    if (cast) k.p.box(PLAY, g + 10, s - high - 15, 42, 10, body).box(PLAY, g + 10, s - high - 15, 42, 3, cap);
    k.p.clear(g - 34, s - high, 56, high).box(REAR, g - 34, s - high, 56, high, ink::SOOT);
    k.p.box(PLAY, g - 4, s - high, 8, high, cast ? ink::RUST : ink::TAR).box(PLAY, g - 4, s - high / 2, 8, 2, ink::IRON);
    k.p.runs(PLAY, g - 38, s - high - 36, 60, high + 40, {body, cap}, cast ? den::SEEP : den::SOAKED, 0.4, k.seed ^ static_cast<uint64_t>(g));
}
void rift(const Kit& k, const Den& q) {
    if (!k.sees(q.rift - 340, q.yard - 60, R((kDepth - q.yard) * q.slant) + 640, kDepth)) return;
    constexpr std::array<P, 5> tone{ink::COALROCK, ink::BASALT, ink::DEEP, ink::FACET, den::GROUT};
    for (int y = fdiv(q.yard - 60, 4) * 4; y < q.bed + 8; y += 4) {
        const int m = rift_at(q, y), l = m - rift_half(q, y, -1) - 40, e = m + rift_half(q, y, 1) + 40;
        if (y > q.yard - 8) for (int u = fdiv(l, 4) * 4; u < e; u += 4) {
            const double fold = noise2(q.seed, u - m, y, 26, 170, 271) * 0.8 + noise2(q.seed, u, y, 90, 40, 272) * 0.4, light = clamp01(1.5 - (y - q.yard) / 330.0) * clamp01(1.3 - std::abs(u - m + 10) / 46.0) + noise2(q.seed, u, y, 13, 50, 273) * 0.2;
            k.p.box(MID, u, y, 4, 4, tone[static_cast<std::size_t>(std::clamp(1 + static_cast<int>(fold > 0) - static_cast<int>(fold < -0.5) + static_cast<int>(light > 0.4) + static_cast<int>(light > 0.7 && fold > 0), 0, 4))]);
        }
    }
    for (int y = q.yard - 60; y < q.bed + 6; ++y) {
        const int m = rift_at(q, y), l = m - rift_half(q, y, -1), e = m + rift_half(q, y, 1), v = y - q.yard;
        for (const int side : {0, 1}) { const P skin = v < 20 ? 0 : y > q.lake - 24 ? ink::FACET : v < 190 && noise2(q.seed, side, y, 1, 30, 315) > 0 ? ink::MOSSD : den_skin(q, side ? e : l, y); if (skin != 0) k.p.box(PLAY, side ? e : l - 6, y, 6, 1, skin, Ground); }
        k.p.clear(l, y, e - l, 1).box(REAR, l, y, e - l, 1, 0);
        const int fringe = 7 + R(noise1(q.seed, y, 23, 316) * 7);
        k.p.box(REAR, l, y, fringe + 6, 1, v < 150 ? ink::MOSSD : ink::BASALT).box(REAR, e - fringe, y, fringe, 1, ink::BASALT);
        if (y >= q.lake && k.land.s.water > 0) k.p.box(PLAY, l, y, e - l, 1, ink::WATER, Wet);
    }
    falling_light(k, q.seed, q.yard + 10, q.yard + 330, 26, [&](int y) { return std::pair{rift_at(q, y) - 6.0, 12.0}; });
    const int m = rift_at(q, q.bed);
    k.p.box(PLAY, m - rift_half(q, q.bed, -1) - 8, q.bed + 4, rift_half(q, q.bed, -1) + rift_half(q, q.bed, 1) + 20, 14, ink::FACET, Ground);
}
// Water marks. It comes out where a seam or a fault meets something built, runs down from there and nowhere else.
bool weeps(const Kit& k, const Den& q, int u, int y) {               // is the rock at this place letting water through
    const int b = den_fault(q, true, y), a = den_fault(q, false, y);
    if (std::abs(u - a) < 16 || std::abs(u - b) < 16) return true;
    const Course c = course(k.land.s.seed, bed_at(k.land.geo(), k.x(u), y).s);
    return c.left < 5;
}
void weep_under(const Kit& k, const Den& q, int u0, int y0, int u1, int y1, int high) {        // a gallery: along its crown
    if (k.land.s.water <= 0 || !k.sees(u0 - 40, std::min(y0, y1) - high - 20, u1 - u0 + 80, std::abs(y1 - y0) + high + 40)) return;
    for (int u = u0; u < u1; ++u) {
        const int t = R(mixd(y0, y1, (u + 0.5 - u0) / (u1 - u0))) - high;
        int near = 99;
        for (int d = -24; d <= 24; d += 4) if (weeps(k, q, u + d, t - 16)) near = std::min(near, std::abs(d));
        if (near > 24) continue;
        const auto h = hash(q.seed, u / 3, 0, 323);
        const int run = R(high * (1.05 - near / 26.0) * (0.35 + 0.65 * unit(h)));
        k.p.box(REAR, u, t + 4, 1, std::max(0, std::min(run, high - 6)), den::SEEP);
        if (hash(q.seed, u, 0, 324) % 9 == 0) k.p.box(PLAY, u, t, 1, 3 + static_cast<int>(h >> 12 & 7U), den::FLOW, Ground);
        k.c.each(PLAY, k.x(u), t - 11, 1, 11, [&](int, int, P& v, std::uint8_t&) { if (v == ink::BOARD) v = den::SEEP; });
    }
}
void weep_down(const Kit& k, const Den& q, int u, int dir, int y0, int y1, int deep) {         // a pit wall: below every seam that opens on it
    if (k.land.s.water <= 0 || !k.sees(u - deep - 8, y0, 2 * deep + 16, y1 - y0)) return;
    int since = 999;
    for (int y = y0; y < y1; ++y) {
        since = weeps(k, q, u - dir * 10, y) ? 0 : since + 1;
        const int left = 70 - since;
        if (left <= 0) continue;
        k.p.box(PLAY, dir > 0 ? u - 5 : u, y, 5, 1, left > 40 ? den::FLOW : den::SEEP);
        const int w = std::min(deep, 2 + left / 5 + R(noise1(q.seed, y, 13, 325) * 3));
        k.p.box(REAR, dir > 0 ? u : u - w, y, w, 1, den::SEEP);
    }
}
struct Bay_ { int u0, u1; const char* use; const char* fate; };
std::vector<Bay_> hall_bays(const Den& q, std::size_t i) {           // rooms of one hall, on either side of the cleft
    const int f = q.hall_f[i], l = std::min(rift_at(q, f) - rift_half(q, f, -1), rift_at(q, f - 60) - rift_half(q, f - 60, -1)) - 24, e = std::max(rift_at(q, f) + rift_half(q, f, 1), rift_at(q, f - 60) + rift_half(q, f - 60, 1)) + 24;
    static constexpr std::array<std::array<const char*, 5>, 2> near{{{"garden", "mess", "dorm", "garden", "dorm"}, {"filter", "generators", "store", "mess", "filter"}}};
    std::vector<Bay_> out;
    for (int u = q.hall_u0[i] + 14, n = 0; u + 90 < l; ++n) { const int w = std::min(l - u, 150 + static_cast<int>(hash(q.seed, n, static_cast<int64_t>(i), 317) % 60)); out.push_back({u, u + w, i == 0 ? "dorm" : "store", n == 0 ? "shut" : i == 0 ? "lost" : "shut"}); u += w + kCross; }
    int n = 0;
    for (int u = q.hall_u1[i] - 60; u - 90 > e; ++n) { const int w = std::min(u - e, 170 + static_cast<int>(hash(q.seed, n, static_cast<int64_t>(i) + 2, 317) % 90)); out.push_back({u - w, u, near[i][static_cast<std::size_t>(n % 5)], u - w - e < 100 ? "lost" : "lived"}); u -= w + kCross; }
    return out;
}
void hill_halls(const Kit& k, const Den& q) {
    rift(k, q);
    const int fa = q.hall_f[0], fb = q.hall_f[1], la = rift_at(q, fa - 30), wl = rift_half(q, fa - 30, -1) + 16, wr = rift_half(q, fa - 30, 1) + 16;
    hall_run(k, q.hall_u0[0], la - wl + 24, fa, 64, false, 1, q.seed); hall_run(k, la + wr - 24, q.hall_u1[0] - 20, fa, 64, false, -1, q.seed ^ 3);
    hall_run(k, q.hall_u0[1], q.hall_u1[1] - 20, fb, 76, true, 0, q.seed ^ 5);       // this one still spans the cleft, whole
    for (std::size_t i = 0; i < 2; ++i) {
        const int f = q.hall_f[i], high = i == 0 ? 64 : 76;
        k.p.box(PLAY, q.hall_u0[i] - 10, f - high - 12, 12, high + 22, i == 0 ? ink::RED : ink::BOARD);
        for (const auto& b : hall_bays(q, i)) for (const int u : {b.u0 - kCross, b.u1}) if (u > q.hall_u0[i] + 6 && u < q.hall_u1[i] - 50) { k.p.box(PLAY, u, f - high, kCross, high, i == 0 ? ink::RED : ink::BOARD); steel_door(Hand{k}, u, kCross, f, b.fate[0] == 's' ? den::WELD : ink::MATTE); }
        headwall(k, q.hall_u1[i], f, i == 0 ? 46 : 52, i == 1);
    }
    // a footbridge where the brick hall was torn in two: planks on two cables
    const int a = la - wl + 10, b = la + wr - 10;
    for (int u = a; u < b; u += 4) { const double t = (u + 2.0 - a) / (b - a); const int y = fa + R(9 * 4 * t * (1 - t)); k.p.box(PLAY, u, y, 4, 3, u / 4 % 4 == 0 ? ink::SILVER : ink::OAK).box(REAR, u, y - 13, 4, 1, ink::RUBBER); if (u / 4 % 5 == 0) k.p.box(REAR, u, y - 13, 1, 13, ink::OAK); }
    // the stair down to the shell
    const int c = q.u1 - 110;
    k.p.box(PLAY, c - 26, fb + 9, 52, q.top - fb - 9, ink::BOARD).clear(c - 17, fb, 34, q.top - fb + 1).box(REAR, c - 17, fb, 34, q.top - fb, ink::PALE);
    ladder(k, REAR, c - 12, fb, q.top - fb);
}
void round_shaft(const Kit& k, const Den& q) {
    const int l = q.shaft - q.half, e = q.shaft + q.half, t = 30, top = q.yard;
    if (!k.sees(std::min(l - 200, q.c0 - 40), top - 120, std::max(e + 300, q.lip + 60) - std::min(l - 200, q.c0 - 40), kDepth + 120)) return;
    for (int y = top - 8; y < q.floor0 + 34; ++y) {                  // cast in rings, one lift on the next
        const int lift = fmod_(y - top, 48);
        const P v = lift == 0 ? ink::SOOT : lift < 7 ? ink::CONC : ink::BOARD;
        k.p.box(PLAY, l - t, y, t, 1, v).box(PLAY, e, y, t, 1, v).box(PLAY, l - t + 7, y, 2, 1, ink::ASPHALT).box(PLAY, e + t - 9, y, 2, 1, ink::ASPHALT);
        if (y % 11 < 3) k.p.box(PLAY, l - 7, y, 1, 1, ink::RUST).box(PLAY, e + 6, y, 1, 1, ink::RUST);
    }
    k.p.box(PLAY, l - t, q.floor0, e - l + 2 * t, 34, ink::BOARD).clear(l, top - 8, e - l, q.floor0 - top + 8);
    for (int a = 0; a < e - l; a += 4) {                             // the far wall is half a cylinder: ribs crowd together towards its sides
        const double v = (a + 2.0) / (e - l) * 2 - 1, turn = std::sqrt(std::max(0.0, 1 - v * v));
        k.p.box(REAR, l + a, top - 8, 4, q.floor0 - top + 8, turn < 0.45 ? ink::SOOT : turn < 0.8 ? ink::BOARD : ink::CONC);
    }
    for (int y = top + 40; y < q.floor0 - 10; y += 48) k.p.box(REAR, l, y, e - l, 3, ink::SOOT);
    for (int i = 1; i < 8; ++i) { const double v = -1 + i / 4.0, x = v * (1.5 - 0.5 * v * v); k.p.box(REAR, q.shaft + R(x * q.half) - 1, top, 2, q.floor0 - top, ink::MATTE); }
    if (k.land.s.water > 0) k.p.box(PLAY, l, q.lake - 46, e - l, q.floor0 - q.lake + 46, ink::WATER, Wet);
    // Rings that hold it open where it goes through soft ground, and plate over the seam that weeps in the cavern.
    for (int y = top + 30; y < q.pit; y += 90) k.p.box(PLAY, l - t - 12, y, 12, 22, ink::CONC).box(PLAY, e + t, y, 12, 22, ink::CONC);
    for (int y = q.pit + 70; y < q.lake - 60; y += 96) { k.p.box(PLAY, l - t - 5, y, 5, 34, den::WELD).box(PLAY, e + t, y + 30, 5, 34, den::WELD); }
    // Nothing outside holds it now, so it was strutted off the walls of the cavern, the way a gutted house is held off its neighbour.
    for (int i = 0; i < 2; ++i) for (const int side : {0, 1}) {
        const int y = q.yard + 392 + i * 118 + side * 26, d = side ? 1 : -1, from = side ? e + t : l - t;
        int to = from;
        while (std::abs(to - from) < 700 && den_roof(q, to) < y - 8 && den_floor(q, to) > y + 8 && to > q.c0 + 2 && to < q.lip - 2) to += d;
        if (std::abs(to - from) < 60 || std::abs(to - from) > 640 || y > q.lake - 40) continue;
        const int a = std::min(from, to), b = std::max(from, to);
        truss(k, PLAY, a, y, b - a, 24, 30, i % 2 == 0 ? ink::RUST : ink::OXIDE, ink::MATTE);
        k.p.box(PLAY, side ? a : b - 10, y - 12, 10, 34, den::BOUGH).box(PLAY, side ? b - 8 : a - 4, y - 10, 12, 30, den::BOUGH);
        k.p.line(PLAY, side ? a + 8 : b - 8, y + 62, side ? a + 60 : b - 60, y + 22, 6, ink::RUST).box(PLAY, side ? a : b - 8, y + 56, 8, 14, den::WELD);
    }
    // The lid ran on rails. It stopped here.
    const int slid = q.half * 11 / 10, w = 2 * q.half + 76;
    k.p.box(PLAY, l - t - 60, top - 8, 60, 16, ink::BOARD).box(PLAY, e + t, top - 8, 190, 16, ink::BOARD).box(PLAY, e + t, top - 12, 188, 4, den::ROLL).box(PLAY, l - t, top - 12, t, 4, den::ROLL);
    k.p.poly(PLAY, {{l - 38.0 + slid, top - 16.0}, {l - 24.0 + slid, top - 56.0}, {l - 52.0 + slid + w, top - 56.0}, {l - 38.0 + slid + w, top - 16.0}}, ink::BOARD).box(PLAY, l - 24 + slid, top - 60, w - 28, 6, ink::CONC).box(PLAY, l - 38 + slid, top - 24, w, 5, ink::CONC);
    for (int a = l - 20 + slid; a < l - 60 + slid + w; a += 34) k.p.disc(PLAY, a + 8, top - 15, 6, ink::RUST);
    k.p.runs(PLAY, l - 38 + slid, top - 56, w, 44, {ink::BOARD, ink::CONC}, den::SEEP, 0.4, q.seed);
    falling_light(k, q.seed, top - 4, top + 120, 16, [&](int y) { return std::pair{q.shaft - q.half * 0.5 + (y - top) * 0.2, q.half * 0.4}; });
}
// Floors for people and instruments, hung in the shaft from four springs so that the ground could move without them.
struct Rack { int u0, u1, top; std::vector<int> deck; };
void hung_rack(const Kit& k, const Rack& q, uint64_t seed) {
    const int foot = q.deck.back();
    if (!k.sees(q.u0 - 60, q.top - 20, q.u1 - q.u0 + 120, foot - q.top + 60)) return;
    const int first = q.deck.front() - 58;
    for (const int side : {0, 1}) {
        const int c = side ? q.u1 - 12 : q.u0 + 12, wall = side ? q.u1 + 16 : q.u0 - 16, d = side ? 1 : -1;
        k.p.box(PLAY, std::min(c - 20, wall), q.top - 14, std::abs(wall - c) + 20 + (side ? 0 : 0), 14, ink::BOARD).line(PLAY, c - d * 8, q.top - 2, wall, q.top + 26, 7, ink::BOARD);
        spring(k, c, q.top, first - q.top - 5, true, ink::OXIDE, hash(seed, side, 0, 318));
        k.p.box(PLAY, c - 5, first, 10, foot - first + 8, ink::MATTE).box(PLAY, c - 5, first, 2, foot - first + 8, ink::EDGE);
    }
    k.p.box(PLAY, q.u0, first - 1, q.u1 - q.u0, 9, ink::MATTE).box(PLAY, q.u0, first - 1, q.u1 - q.u0, 2, ink::EDGE);
    for (std::size_t i = 0; i < q.deck.size(); ++i) {
        const int y = q.deck[i];
        k.p.box(PLAY, q.u0, y, q.u1 - q.u0, 8, ink::MATTE).box(PLAY, q.u0, y, q.u1 - q.u0, 2, den::TREAD);
        for (int a = q.u0 + 18; a < q.u1 - 10; a += 22) k.p.box(PLAY, a, y + 4, 8, 2, ink::IRON);
        k.p.box(PLAY, q.u0 - 9, y + 1, 9, 5, ink::RUBBER).box(PLAY, q.u1, y + 1, 9, 5, ink::RUBBER);      // it may sway so far and no farther
    }
}

// ---- modules
Draw make_cast_shell(Placing& p) {
    Rng r(p.seed);
    const int room_ = p.room > 0 ? p.room : p.in("height") + p.in("springs");
    Shell q;
    q.seed = r.next();
    q.u0 = p.u; q.u1 = p.u + p.w; q.mount = p.in("springs"); q.foot = p.y - q.mount; q.top = p.y - room_;
    q.wall = p.in("wall"); q.round = p.in("corner"); q.rests = p.points;
    const int w = p.w, n = std::max(2, p.in("levels"));
    int left = q.foot - den::kRaft - q.top - den::kRoof - den::kFirst - (n - 1) * den::kSlab;
    if (w < 200 || left < (n - 1) * 40) return {};
    int y = q.top + den::kRoof;
    for (int i = 0; i < n; ++i) {                                    // each level a little higher than the one above it
        const int rest = n - 1 - i, h = i == 0 ? den::kFirst : rest == 0 ? left : left * 9 / (10 * rest + 10) + 1;
        if (i > 0) left -= h;
        q.ceil.push_back(y); q.floor.push_back(y + h); y += h + den::kSlab;
    }
    // Compartments. What they were for is the programme's; what has become of them follows from where the ground has gone.
    struct Col { double share; const char* kind; };
    std::vector<Col> col;
    if (w >= 700) col = {{corner_share(w), "corner"}, {0.235, "map"}, {0.115, "core"}, {0.175, "living"}, {0.24, "hall"}};
    else if (w >= 500) col = {{corner_share(w), "corner"}, {0.30, "map"}, {0.14, "core"}, {0.30, "hall"}};
    else col = {{corner_share(w), "corner"}, {0.20, "core"}, {0.44, "hall"}};
    const bool settles = !q.rests.empty() && !q.rests_at(q.u0 + 20) && p.num("settled") > 0;
    std::vector<int> edge{q.u0};
    double at = 0;
    for (std::size_t i = 0; i < col.size(); ++i) { at += col[i].share; const int jog = i == 0 ? 0 * r.in(0, 1) : r.in(-8, 8); edge.push_back(i + 1 == col.size() ? q.u1 : q.u0 + R(w * at) + jog); }
    if (settles) { q.crack = edge[1]; q.split = {q.crack, q.top, q.foot, r.next()}; }
    const int top = n - 1;
    const auto C = [&](int i) { return q.ceil[static_cast<std::size_t>(i)]; };
    const auto F = [&](int i) { return q.floor[static_cast<std::size_t>(i)]; };
    for (std::size_t i = 0; i < col.size(); ++i) {
        const std::string kind = col[i].kind;
        const int a = i == 0 ? q.u0 + q.wall : edge[i] + (settles && i == 1 ? 14 : 0) + kCross, b = i + 1 == col.size() ? q.u1 - q.wall : edge[i + 1] + (settles && i == 0 ? 12 : 0);
        const auto add = [&](int from, int to, Fate f, const char* use) { q.ward.push_back({a, b, C(from), F(to), f, use, settles && i == 0}); };
        if (i > 0) { const std::string before = col[i - 1].kind; q.cross.push_back({a - kCross, before == "map", before == "core"}); }
        if (kind == "corner") for (int j = 0; j < n; ++j) add(j, j, settles ? Fate::Lost : Fate::Shut, j == top ? "store" : "dorm");
        else if (kind == "map") { add(0, std::min(1, top - 1), Fate::Shut, "map"); for (int j = 2; j < n; ++j) add(j, j, Fate::Shut, j == top ? "store" : "dorm"); if (top < 2) add(top, top, Fate::Shut, "store"); }
        else if (kind == "core") { add(0, top - 1, Fate::Lived, "stair"); add(top, top, Fate::Lived, "cistern"); }
        else if (kind == "living") { add(0, 0, Fate::Lived, "filter"); for (int j = 1; j < top; ++j) add(j, j, Fate::Lived, "mess"); add(top, top, Fate::Lived, "garden"); }
        else { add(0, 0, Fate::Lived, "entry"); add(1, top, Fate::Lived, "generators"); }
    }
    p.top = q.top;
    for (const auto& g : q.ward) if (!g.leans) p.offer("room", Up, g.u0, g.floor, g.u1, g.floor, {g.use, g.fate == Fate::Lived ? "lived" : g.fate == Fate::Shut ? "shut" : "lost"}, g.floor - g.top);
    if (!q.rests.empty()) {                                         // the widest stretch with nothing under it, on the side where people live: they took its springs away
        int last = 0, best = 0;
        for (std::size_t i = 0; i + 1 < q.rests.size(); i += 2) { if (q.rests[i + 1] - q.rests[i] < 9) continue; if (last > 0 && q.rests[i] - last > best) { best = q.rests[i] - last; q.camp0 = last + 12; q.camp1 = std::min(last + 230, q.rests[i] - 48); } last = q.rests[i + 1]; }
        const int below = std::max(200, p.back);
        if (q.camp1 - q.camp0 < 90) q.camp0 = q.camp1 = 0;
        else p.offer("under", Down, q.camp0, q.foot, q.camp1, q.foot, {"raft"}, below);
    }
    p.offer("deck", Up, q.u0 + q.round, q.top, q.u1 - q.round, q.top, {"roof"}, 40);
    for (const auto& g : q.ward) if (g.use == "filter" || g.use == "generators") { const int c = g.use == "filter" ? (g.u0 + g.u1) / 2 : g.u0 + 44; p.offer("vent", Up, c - 17, C(0), c + 17, C(0), {g.use}); }
    const bool buried = p.on == "pit";
    return [q, buried](const Kit& k) {
        cast_shell(k, q);
        if (buried) for (const auto& c : q.cross) k.p.box(PLAY, c.u, q.top - 8, kCross, 8, ink::RUBBER);     // the cover bears on the walls, through strips that give
        if (buried) k.p.box(PLAY, q.u1 - q.round - 24, q.top - 8, 24, 8, ink::RUBBER);
        const Hand h{k};
        steel_door(h, q.u1 - q.wall, q.wall, q.floor.front(), den::WELD);
        plug(h, q.u1 - q.wall, q.wall, q.floor.back(), 34, false, q.seed);                                   // where the lowest gallery was closed
        for (const auto& c : q.cross) for (std::size_t j = 0; j < q.floor.size(); ++j) {
            const int f = q.floor[j];
            const bool base = j + 1 == q.floor.size();
            if (&c == &q.cross.front() && (q.crack > 0 || !c.patched)) { if (q.crack == 0) steel_door(h, c.u, kCross, f, ink::MATTE); continue; }
            if (c.sealed) { if (!base) plug(h, c.u, kCross, f, 32, false, q.seed + j); }
            else if (base && c.patched) {                            // a pipe went through here once; now a plate keeps the cistern out of the next room
                h.box(PLAY, c.u, f - 46, kCross, 34, 0).box(REAR, c.u, f - 46, kCross, 34, ink::SOOT).box(PLAY, c.u + 7, f - 49, 4, 40, ink::RUST).box(PLAY, c.u + 11, f - 47, 2, 3, ink::IRON).box(PLAY, c.u + 11, f - 15, 2, 3, ink::IRON);
                if (k.land.s.water > 0) h.box(PLAY, c.u, f - 46, 7, 34, ink::WATER, Wet);
            } else steel_door(h, c.u, kCross, f, j % 2 == 0 ? ink::MATTE : den::WELD);
        }
        if (q.crack > 0) for (std::size_t e = 0; e + 1 < q.floor.size(); ++e) welded(h, q.crack - 13, q.floor[e] + 4, 32, 5);
        for (int u = q.u0 + 46; u < q.u1 - 30; u += 76) {
            const bool bears = q.rests_at(u - 14) && q.rests_at(u + 14);
            const int low = q.crack > 0 && u < q.crack - 14 ? 6 + fdiv(q.crack - u, 18) : 0;
            const uint64_t luck = hash(q.seed, u, 0, 292);
            if (q.crack > 0 && u < q.crack + 8) continue;             // these went down with the corner
            if (q.propped(u) || (!bears && (q.rests_at(u - 44) || q.rests_at(u + 44)))) continue;
            if (!bears && (luck % 7 == 0 || (u > q.camp0 - 24 && u < q.camp1 + 24))) continue;                      // lost altogether
            spring(k, u, q.foot + low, q.mount, bears, bears ? ink::OXIDE : ink::RUST, luck);
        }
    };
}
Draw make_ward(Placing& p) {
    Ward w{p.u, p.u + p.w, p.y - std::max(24, p.room), p.y, Fate::Lived, "dorm", false};
    std::vector<std::string> tags;
    for (const auto& s : p.a.sockets) if (s.role == p.on && s.y0 == p.y && p.u >= s.u0 && p.u + p.w <= s.u1) tags = s.tags;
    const auto& use = p.word_of("use"), & fate = p.word_of("fate");
    static const std::array<const char*, 12> uses{"generators", "map", "filter", "entry", "dorm", "mess", "garden", "store", "stair", "cistern", "bare", "auto"};
    for (const auto& t : tags) { if (t == "shut") w.fate = Fate::Shut; if (t == "lost") w.fate = Fate::Lost; for (const auto* u : uses) if (t == u) w.use = t; }
    if (use != "auto") w.use = use;
    if (fate != "auto") w.fate = fate == "lived" ? Fate::Lived : fate == "shut" ? Fate::Shut : Fate::Lost;
    const uint64_t s = p.seed;
    const auto has = [&](const char* t) { return std::find(tags.begin(), tags.end(), t) != tags.end(); };
    const bool plain_ = has("cast") || has("hung"), brick = has("brick");
    p.top = w.top;
    return [=](const Kit& k) {
        if (!k.sees(w.u0 - 130, w.top - 40, w.u1 - w.u0 + 260, w.floor - w.top + 60)) return;
        const int ww = w.u1 - w.u0;
        if (plain_) { Shell own; own.u0 = w.u0; finish(Hand{k}, own, w, s); }
        if (brick) { k.p.box(REAR, w.u0, w.top + 5, ww, w.floor - w.top - 5, w.fate == Fate::Lived ? ink::LIME : w.fate == Fate::Shut ? ink::KILN : den::SOAKED).box(REAR, w.u0, w.floor - 16, ww, 16, w.fate == Fate::Lived ? ink::GLAZE : ink::KILN); for (int u = w.u0 + 30; u < w.u1 - 10; u += 38) k.p.box(REAR, u, w.top, 8, w.floor - w.top, ink::RED); }
        fit(Hand{k}, w, s);
    };
}
Draw make_shore(Placing& p) {
    const auto& n = p.word_of("kind");
    const int u = p.u, w = p.w, y = p.y, h = p.room > 0 ? p.room : p.in("height"), kind = n == "crib" ? 0 : n == "cast" ? 1 : n == "timber" ? 2 : n == "steel" ? 3 : n == "raker" ? 4 : 5, reach = p.in("reach");
    if (h < 24) return {};
    const uint64_t s = p.seed;
    p.top = y - h; p.bears(u + w / 2, y - h / 2);
    return [=](const Kit& k) { shore(k, u, w, y, h, kind, reach, s); };
}
Draw make_camp(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, drop = std::min(p.in("drop"), p.room - 60);
    if (drop < 50) return {};
    const int deep = p.room + 12;
    const uint64_t s = p.seed;
    p.a.taken.push_back({u, y, w, drop + 60}); p.bears(u + 7, y + drop / 2);
    return [=](const Kit& k) { camp(k, u, y, w, drop, deep, s); };
}
Draw make_lock(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = p.in("height");
    p.top = y - h - 18;
    p.offer("deck", Up, u + 6, y - h - 18, u + w - 6, y - h - 18, {"roof"});
    return [=](const Kit& k) { blast_lock(k, u, y, w, h); };
}
Draw make_air_shaft(Placing& p) {
    const auto& n = p.word_of("head");
    std::vector<std::string> tags;
    for (const auto& s : p.a.sockets) if (s.role == p.on && s.y0 == p.y && p.u >= s.u0 && p.u + p.w <= s.u1) tags = s.tags;
    const bool stack = n == "stack" || (n == "auto" && std::find(tags.begin(), tags.end(), "generators") != tags.end());
    const int c = p.u + p.w / 2, y = p.y, ground = p.k.finished(c), up = p.in("height");
    const uint64_t s = p.seed;
    p.top = std::min(ground, y) - up;
    return [=](const Kit& k) { air_shaft(k, c, y, std::min(ground, y), up, stack, s); };
}
Draw make_plug(Placing& p) {
    const auto& n = p.word_of("kind");
    const int u = p.u, w = p.w, y = p.y, h = p.room > 0 ? p.room : 40;
    const uint64_t s = p.seed;
    const bool plate = n == "plate";
    const int t = std::min(p.in("thick"), w), a = u + (w - t) / 2;
    p.top = y - h; p.covers(u + w / 2, y - h / 2);
    return [=](const Kit& k) { plug(Hand{k}, a, t, y, h, plate, s); };
}
Draw make_rack(Placing& p) {
    Rng r(p.seed);
    const int drop = p.in("springs"), n = std::max(1, std::min(p.in("decks"), (p.room - drop - 70) / 58)), pitch = (p.room - drop - 40) / n;
    if (p.room < 200 || pitch < 50) return {};
    Rack q{p.u, p.u + p.w, p.y - p.room, {}};
    for (int i = 0; i < n; ++i) q.deck.push_back(q.top + drop + 62 + std::min(pitch, 78) * i);
    static constexpr std::array<const char*, 7> use{"filter", "mess", "dorm", "store", "store", "dorm", "dorm"};
    for (int i = 0; i < n; ++i) { const int f = q.deck[static_cast<std::size_t>(i)], up = i == 0 ? 50 : f - q.deck[static_cast<std::size_t>(i - 1)] - 8; p.offer("room", Up, q.u0 + 17, f, q.u1 - 17, f, {use[static_cast<std::size_t>(i % 7)], i * 3 < n ? "lived" : i * 3 < 2 * n ? "shut" : "lost", "hung"}, up); }
    p.top = q.top; p.bears(q.u0 + 12, q.top + drop / 2); p.bears(q.u1 - 12, q.top + drop / 2);
    const uint64_t s = r.next();
    return [q, s](const Kit& k) { hung_rack(k, q, s); };
}
void land_hill(const Kit& k, const Den& q, std::vector<Socket>* out) {
    if (out == nullptr) {
        limestone(k, q);
        k.p.clear(q.u0 - q.gap, q.top - 26, q.u1 - q.u0 + 2 * q.gap, q.pit - q.top + 26).box(REAR, q.u0 - q.gap, q.top - 26, q.u1 - q.u0 + 2 * q.gap, q.pit - q.top + 26, ink::SOOT);
        for (int u = q.u0 - q.gap; u < q.u1 + q.gap; ++u) { const double t = 2.0 * (u + 0.5 - q.u0 + q.gap) / (q.u1 - q.u0 + 2 * q.gap) - 1; const int c = q.top - 30 + R(24 * t * t * t * t + noise1(q.seed, u, 31, 319) * 4); k.p.box(PLAY, u, q.top - 60, 1, c - q.top + 60, ink::FACET, Ground).box(PLAY, u, c - 4, 1, 4, den::GROUT); if (fmod_(u, 44) == 7) k.p.line(PLAY, u, c, u + t * 12, c - 34, 2, ink::SCORED).box(PLAY, u - 4, c - 2, 9, 4, ink::IRON); }
        k.p.box(PLAY, q.u0 + 40, q.pit, q.u1 + q.gap - q.u0 - 40, 7, ink::BOARD);
        hill_halls(k, q);
    }
    offer(out, "pit", Up, q.u0, q.pit, q.u1, q.pit, {"cut"}, q.pit - q.top, q.lake - q.pit + q.mount);
    const int edge = rift_at(q, q.pit + 6) + rift_half(q, q.pit + 6, 1);
    const int prop = q.u0 + R((q.u1 - q.u0) * corner_share(q.u1 - q.u0)) + 23;
    if (out != nullptr) out->back().points = {prop - 2, prop + 2, edge + 14, q.u1 - 1};
    offer(out, "void", Up, prop - 36, q.bed + 6, prop + 36, q.bed + 6, {"crack"}, q.bed + 6 - q.pit + q.mount);
    for (std::size_t i = 0; i < 2; ++i) for (const auto& b : hall_bays(q, i)) offer(out, "room", Up, b.u0, q.hall_f[i], b.u1, q.hall_f[i], {b.use, b.fate, i == 0 ? "brick" : "cast"}, i == 0 ? 64 : 76);
    const int f = q.hall_f[1], m = rift_at(q, f + 12), l = m - rift_half(q, f + 12, -1), e = m + rift_half(q, f + 12, 1);
    offer(out, "under", Down, l + 14, f + 11, std::min(e - 10, q.u0 - 30), f + 11, {"bridge"}, q.lake - f);
    offer(out, "slope", Up, 8, q.yard, q.rift - 80, q.yard, {"open"}); offer(out, "slope", Up, q.rift + 80, q.yard, q.hall_u1[0] - 60, q.yard, {"flank"}); offer(out, "slope", Up, q.hall_u1[1] + 110, q.sill, q.L - 8, q.sill, {"open"});
    offer(out, "ground", Up, q.hall_u1[1] + 30, q.sill, std::min(q.L - 24, q.hall_u1[1] + 90), q.sill, {"forecourt"});
}
void land_shaft(const Kit& k, const Den& q, std::vector<Socket>* out) {
    const int l = q.shaft - q.half, e = q.shaft + q.half, floor = q.hall;
    if (out == nullptr) {
        limestone(k, q);
        cavern(k, q);
        round_shaft(k, q);
        k.p.clear(q.u0 - q.gap, q.top - 10, q.u1 - q.u0 + 2 * q.gap, q.pit - q.top + 10).box(REAR, q.u0 - q.gap, q.top - 10, q.u1 - q.u0 + 2 * q.gap, q.pit - q.top + 10, ink::SOOT);
        k.p.frame(PLAY, q.u0 - q.gap - 9, q.top - 28, q.u1 - q.u0 + 2 * q.gap + 18, q.pit - q.top + 37, 9, den::GROUT).box(PLAY, q.u0 - q.gap - 9, q.top - 28, q.u1 - q.u0 + 2 * q.gap + 18, 18, ink::BOARD);
        gallery(k, e, floor, q.u0 - q.gap - 130, floor, 44, Fate::Lived, q.seed);
        k.p.clear(e, floor - 40, 31, 40).box(REAR, e, floor - 44, 31, 44, ink::SOOT); steel_door(Hand{k}, e + 8, 16, floor, den::WELD); k.p.box(PLAY, e - 11, floor, 19, 4, den::TREAD);
        k.p.box(PLAY, q.u0 - q.gap, floor, q.gap, 5, den::TREAD);
        const int c = q.u1 + q.gap + 60;                             // the way down
        gallery(k, q.u1 + q.gap, floor, c + 24, floor, 44, Fate::Lived, q.seed);
        k.p.box(PLAY, c - 30, q.yard - 4, 60, floor - 44 - q.yard + 4, ink::BOARD).clear(c - 20, q.yard - 4, 40, floor - q.yard + 4).box(REAR, c - 20, q.yard - 4, 40, floor - q.yard + 4, ink::PALE).box(PLAY, c + 20, floor - 54, 10, 62, ink::BOARD).box(PLAY, q.u1, floor, q.gap + 2, 5, den::TREAD);
        fit(Hand{k}, {c - 20, c + 20, q.yard, floor, Fate::Shut, "stair", false}, q.seed);
        k.p.box(PLAY, c - 44, q.yard - 46, 88, 46, ink::BOARD).box(PLAY, c - 50, q.yard - 58, 100, 13, ink::CONC).clear(c - 30, q.yard - 40, 60, 40).box(REAR, c - 30, q.yard - 40, 60, 40, ink::SOOT).box(PLAY, c - 44, q.yard - 32, 14, 32, ink::RUST).box(REAR, c + 4, q.yard - 34, 18, 9, ink::PANE);
        // Seat both jambs over the narrower stair lining on uneven ground.
        for (int a : {c - 44, c + 20}) k.p.box(PLAY, a, q.yard - 2, 24, 5, ink::CONC);
    }
    offer(out, "shaft", Up, l + 14, q.lake - 84, e - 14, q.lake - 84, {"cage"}, q.lake - 84 - floor + 150);          // its first floor is level with the tunnel
    offer(out, "pit", Up, q.u0, q.pit, q.u1, q.pit, {"cut"}, q.pit - q.top);
    offer(out, "ground", Up, q.u0 - q.gap - 136, floor, q.u0 - q.gap, floor, {"lock"}, 80);
    offer(out, "slope", Up, 8, q.yard, q.shaft - q.half - 170, q.yard, {"open"}); offer(out, "slope", Up, q.u0, q.yard, q.u1, q.yard, {"berm"}); offer(out, "slope", Up, q.u1 + 180, q.yard, q.L - 8, q.yard, {"flank"});
}
void land_shelter(const Kit& k, std::vector<Socket>* out) {
    const Den q = den_of(k.land.s, k.site);
    const int w = q.u1 - q.u0, foot = q.pit - q.mount;
    if (q.form == 1) { land_hill(k, q, out); return; }
    if (q.form == 2) { land_shaft(k, q, out); return; }
    if (out == nullptr) {
        limestone(k, q);
        pit_walls(k, q);
        cavern(k, q);
        old_drift(k, q);
        ways_in(k, q);
        gatehouse(k, q);
        landing(k, q);
    }
    offer(out, "pit", Up, q.u0, q.pit, q.u1, q.pit, {"cut"}, q.pit - q.top, q.lake - foot);
    const int prop = q.u0 + R(w * corner_share(w)) + 23, late = q.u0 + R(w * (corner_share(w) + 0.15)), next = q.pillar > 0 ? q.pillar - 105 : q.lip - 50;
    const bool room_for_late = late - prop >= 100 && late <= next;
    if (out != nullptr) {
        auto& bears = out->back().points;
        bears = {prop - 2, prop + 2};
        if (room_for_late) bears.insert(bears.end(), {late - 2, late + 2});
        if (q.pillar > 0) bears.insert(bears.end(), {q.pillar - 52, q.pillar + 52});
        bears.insert(bears.end(), {q.lip + 6, q.u1 - 1});
    }
    const auto hollow = [&](int c, int half, const char* tag) { int y = 0; for (int u = c - half; u <= c + half; u += 4) y = std::max(y, den_floor(q, u)); offer(out, "void", Up, c - half, y + 5, c + half, y + 5, {tag}, y + 5 - foot); };
    hollow(prop, 42, "crack");
    if (room_for_late) hollow(late, 32, "late");
    offer(out, "ground", Up, q.u1 + q.gap, q.hall, q.u1 + q.gap + 138, q.hall, {"lock"}, 80);
    if (q.wing1 > 0) offer(out, "room", Up, q.wing0 + 10, q.wing, q.wing1 - 16, q.wing, {"store", "shut"}, 56);
    {   // where the way in goes through the fault it is timbered
        const int u = den_fault(q, true, q.sill - 20) - 70, f = R(mixd(q.hall, q.sill, (u + 0.5 - q.u1 - q.gap - 136) / (q.gate - q.u1 - q.gap - 146.0)));
        if (u > q.u1 + q.gap + 190 && u + 110 < q.gate - 40) offer(out, "ground", Up, u, f, u + 110, f, {"fault"}, 44);
    }
    if (q.wing1 > 0) offer(out, "opening", Up, q.wing1 - 14, q.wing, q.wing1 + 4, q.wing, {"bulkhead"}, 56);
    offer(out, "slope", Up, 8, k.site.y0, q.hole - q.neck - 50, k.site.y1, {"open"});
    offer(out, "slope", Up, q.u0 + 40, q.yard, q.u1 - 40, q.yard, {"berm"});
    offer(out, "slope", Up, q.u1 + 40, q.yard, q.gate - 40, q.yard, {"flank"});
    offer(out, "ground", Up, q.gate + 60, q.sill, std::min(q.L - 24, q.gate + 146), q.sill, {"forecourt"});
}
void end_shelter(const Kit& k) {
    const Den q = den_of(k.land.s, k.site);
    if (q.form == 0) {
        weep_under(k, q, q.u1 + q.gap + 140, q.hall, q.gate - 40, q.sill, 44); if (q.wing1 > 0) weep_under(k, q, q.wing0 + 12, q.wing, q.wing1 - 20, q.wing, 56);
        weep_down(k, q, q.u1 + q.gap, -1, q.top - 4, q.pit, 20);
    } else if (q.form == 1) { weep_down(k, q, q.u1 + q.gap, -1, q.top, q.pit, 20); for (std::size_t i = 0; i < 2; ++i) {
        const int f = q.hall_f[i], high = i == 0 ? 64 : 76, l = rift_at(q, f - 30) - rift_half(q, f - 30, -1), e = rift_at(q, f - 30) + rift_half(q, f - 30, 1);
        weep_under(k, q, q.hall_u0[i] + 8, f, l - 12, f, high); weep_under(k, q, i == 0 ? e + 12 : l, f, q.hall_u1[i] - 40, f, high);
    } }
    else { weep_down(k, q, q.u0 - q.gap, 1, q.top, q.pit, 20); weep_down(k, q, q.u1 + q.gap, -1, q.top, q.pit, 20); }
}
const Planners& shelter_planners() { static const Planners all{{"cast-shell", make_cast_shell}, {"ward", make_ward}, {"shore", make_shore}, {"cave-camp", make_camp}, {"blast-lock", make_lock}, {"air-shaft", make_air_shaft}, {"cast-plug", make_plug}, {"spring-rack", make_rack}}; return all; }
void add_shelter(Catalogue& c) {
    add_module(c, "cast-shell", "A thick cast shell on springs: rooms behind walls that were meant to survive", {"pit", "ground", "deck"}, {"room", "vent", "deck", "under", "face"}, 200, 1100, span(420, 900),
        {number("levels", 3, 3, 2, 5, "Floors"), number("height", 262, 284, 160, 440, "Roof to raft, where nothing above limits it"), number("wall", 28, 34, 16, 48, "Thickness of the outer walls"), number("corner", 38, 52, 0, 90, "How far its upper corners are rounded"), number("springs", 50, 50, 16, 90, "Height of what it stands on"), number("settled", 1, 1, 0, 1, "0 keeps an end whole that has lost the ground under it")});
    add_module(c, "ward", "What a room is for, and who has been there since", {"room", "ground", "deck"}, {}, 30, 700, span(120, 240), {choice("use", {"auto", "generators", "map", "filter", "entry", "dorm", "mess", "garden", "store", "stair", "cistern", "bare"}, "auto: what the room was cast for"), choice("fate", {"auto", "lived", "shut", "lost"}, "auto: as the room is")});
    add_module(c, "shore", "What holds up something that has lost its footing: a crib of salvage, a cast pier, timber sets or steel", {"void", "ground", "deck", "room", "opening"}, {}, 20, 160, span(60, 84), {number("height", 60, 120, 24, 400, "Where nothing above decides it"), choice("kind", {"crib", "cast", "timber", "steel", "raker", "bracket"}, "Who built it, and in what hurry"), number("reach", 0, 0, -400, 400, "How far to the side a raker, a bracket or the corbel of a pier reaches: positive towards the low side")});
    add_module(c, "cave-camp", "Platforms hung under something large by people who live on what they can carry", {"under"}, {}, 90, 260, span(140, 200), {number("drop", 84, 104, 50, 200, "How far below its hangers the upper floor lies")});
    add_module(c, "blast-lock", "Two doors that are never in line, and a baffle between them", {"ground", "deck"}, {"deck"}, 90, 220, span(120, 138), {number("height", 46, 50, 38, 80, "Clear height inside")});
    add_module(c, "air-shaft", "A lined shaft from a room up to open air, and what keeps the weather and the blast out of it", {"vent", "ground", "deck"}, {}, 26, 60, span(34, 34), {number("height", 34, 52, 12, 160, "Of its head above the ground"), choice("head", {"auto", "cowl", "stack"}, "auto: a stack over machines, a cowl over everything else")});
    add_module(c, "spring-rack", "Floors hung in a shaft from great springs, clear of its walls", {"shaft"}, {"room"}, 90, 300, span(140, 220), {number("decks", 5, 7, 1, 12, "Floors, where there is depth for them"), number("springs", 80, 96, 40, 160, "Length of what it hangs from")});
    add_module(c, "cast-plug", "Closes an opening for good, or for as long as it lasts", {"opening"}, {}, 4, 60, span(10, 10), {number("thick", 9, 11, 3, 60, "Of the plug"), choice("kind", {"cast", "plate"}, "New concrete between old jambs, or corroding plate")});
    add_landform(c, "shelter", "A deep civil-defence shell in rock that water has opened", {"hanging", "drift", "silo"}, {"pit", "slope", "ground"}, 268, 400, 1.8, {});
}
constexpr std::string_view kShelterShipped = R"json({"kinds":{
"bunker":{"title":"Bunker in a cave","weight":0,"landform":"shelter","variants":{
 "hanging":{"title":"Over the cavern","shape":"hanging","rules":[
  {"id":"shell","module":"cast-shell","on":"pit","take":"fill"},
  {"id":"fit","module":"ward","on":"room","take":"all"},
  {"id":"first-pier","module":"shore","on":"void","of":"crack","take":"fill","set":{"kind":"cast","reach":[-98,-92]}},
  {"id":"late-crib","module":"shore","on":"void","of":"late","take":"fill","set":{"kind":"crib"}},
  {"id":"lock","module":"blast-lock","on":"ground","of":"lock","take":"fill"},
  {"id":"timbers","module":"shore","on":"ground","of":"fault","take":"fill","set":{"kind":"timber"}},
  {"id":"bulkhead","module":"cast-plug","on":"opening","of":"bulkhead","take":"fill"},
  {"id":"air","module":"air-shaft","on":"vent","take":"all"},
  {"id":"camp","module":"cave-camp","on":"under","take":"fill"},
  {"id":"mast","module":"pylon","on":"slope","of":"berm","align":"end","set":{"height":[120,150]}},
  {"id":"growth","module":"scrub","on":"slope","of":["open","flank"],"take":"pack","dense":0.3,"gap":[20,90],"set":{"dead":0.5}}]},
 "drift":{"title":"Halls in a hill","shape":"drift","rules":[
  {"id":"shell","module":"cast-shell","on":"pit","take":"fill"},
  {"id":"fit","module":"ward","on":"room","take":"all"},
  {"id":"first-pier","module":"shore","on":"void","of":"crack","take":"fill","set":{"kind":"cast","reach":[-98,-92]}},
  {"id":"camp","module":"cave-camp","on":"under","of":"bridge","take":"fill","set":{"drop":[70,84]}},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.4,"gap":[10,70],"set":{"dead":0.4}}]},
 "silo":{"title":"Round shaft","shape":"silo","rules":[
  {"id":"rack","module":"spring-rack","on":"shaft","take":"fill","set":{"springs":88}},
  {"id":"capsule","module":"cast-shell","on":"pit","take":"fill","set":{"levels":2,"wall":[26,30]}},
  {"id":"fit","module":"ward","on":"room","take":"all"},
  {"id":"lock","module":"blast-lock","on":"ground","of":"lock","take":"fill"},
  {"id":"air","module":"air-shaft","on":"vent","take":"all"},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.3,"gap":[20,90],"set":{"dead":0.5}}]}}}}
})json";
