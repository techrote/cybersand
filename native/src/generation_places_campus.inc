// A company that kept its first headquarters and built its laboratories through the roof of it. The stone house still stands
// at the foot; a truss gathers the new columns on to its piers; deep laboratory floors with a service storey in every ceiling;
// then a gap where the frame is bare, because the board did not want to sit on top of the fume ducts; then the board. What makes
// it all work - ducts, lifts, cooling, every later addition - hangs on a concrete spine at the side nobody was meant to look at.
namespace campus {
constexpr P FLOAT = look(72, 34), JADE = look(72, 35), CLEAR = look(71, 60), PORCELAIN = look(70, 59), SHEET = look(114, 32), FROST = look(114, 46), WELD = look(62, 45),
    ROLL = look(62, 33), TREAD = look(62, 44), AGG = look(58, 52), SEEP = look(58, 39), SPUN = look(119, 42), RIVET = look(119, 49), ENAMEL = look(63, 43), FOAMED = 262, BOARDED = 107,
    LOAMY = look(214, 58), BARK = look(46, 37), LEAF = look(97, 38), CHARRED = look(81, 55), PARQUET = look(81, 54);
enum class Use : std::uint8_t { Clean, Wet, Server, Grow, Archive, Office, Board, Canteen, Plant, Strip, Sealed, Cold, Tunnel, Count };
constexpr int kSlab = 8, kCore = 72;
bool lifts(int a, int b) { return b - a <= 84; }            // a bay this narrow holds lifts and stairs, not rooms

// Column lines over a length: one narrow bay for the lifts, the rest as even as they come.
std::vector<int> grid_of(int a, int b, int bay, double core) {
    std::vector<int> c;
    if (core < 0 || b - a < kCore + 90) { const int n = std::max(1, R((b - a) / static_cast<double>(bay))); for (int i = 0; i <= n; ++i) c.push_back(a + (b - a) * i / n); return c; }
    const int k = a + R((b - a - kCore) * core), l = std::max(1, R((k - a) / static_cast<double>(bay))), r = std::max(1, R((b - k - kCore) / static_cast<double>(bay)));
    if (k - a > 40) for (int i = 0; i < l; ++i) c.push_back(a + (k - a) * i / l);
    c.push_back(k); c.push_back(k + kCore);
    if (b - k - kCore > 40) for (int i = 1; i <= r; ++i) c.push_back(k + kCore + (b - k - kCore) * i / r);
    return c;
}
// ---- what carries
struct Stock { P body, light, shade; };
constexpr Stock kConcrete{ink::CONC, ink::PALE, ink::SOOT}, kRaw{ink::BOARD, ink::CONC, ink::SOOT}, kDark{ink::SOOT, ink::BOARD, ink::SOOT}, kStone{ink::DRESS, ink::DRESS, ink::FACET}, kFloorStone{ink::DRESS, ink::DRESS, ink::DEEP};
void pillar(const Kit& k, int c, int y0, int y1, int w, const Stock& s) {
    if (y1 <= y0) return;
    k.p.box(PLAY, c - w / 2, y0, w, y1 - y0, s.body).box(PLAY, c - w / 2, y0, 2, y1 - y0, s.light).box(PLAY, c - w / 2 + w - 2, y0, 2, y1 - y0, s.shade);
}
void plate(const Kit& k, int u0, int u1, int y, int t, const Stock& s) { k.p.box(PLAY, u0, y, u1 - u0, t, s.body).box(PLAY, u0, y, u1 - u0, 2, s.light).box(PLAY, u0, y + t - 1, u1 - u0, 1, s.shade); }
// A door in a wall that carries is a cast leaf the full thickness of the wall: the weight goes through it. Cut it and there is a way through, and less wall.
void leaf_in(const Kit& k, int c, int w, int floor, P paint) {
    k.p.box(PLAY, c - w / 2, floor - 38, w, 38, ink::BOARD).box(PLAY, c - w / 2, floor - 40, w, 2, paint).box(PLAY, c - w / 2, floor - 38, 2, 38, paint).box(PLAY, c - w / 2 + w - 2, floor - 38, 2, 38, paint).box(PLAY, c - 3, floor - 31, 6, 9, paint).box(PLAY, c - w / 2 + 4, floor - 16, 4, 2, ink::EDGE);
}
// One storey of the double facade, seen on edge: a cassette as high as the floor, glass outside, a rail inside, rungs between to walk
// along for cleaning. It hangs from the slab over it by one bracket and ends two cells above the next, so it carries nothing and leaves whole.
constexpr int kSkin = 17;
void hung(const Kit& k, int edge, int side, int top, int bottom, P glass, int louvre) {
    const auto put = [&](int a, int y, int w, int h, P v) { k.p.box(PLAY, side < 0 ? edge - a - w : edge + a, y, w, h, v); };
    put(0, top + 2, 5, 5, ink::EDGE);
    const Covering cover(k.c);
    const int foot = bottom - 3, n = std::max(2, (foot - top) / 24);
    put(5, top - 1, 2, foot - top + 1, ink::ZINC); put(14, top - 1, 3, foot - top + 1, glass);
    put(14, top - 1, 3, 12 + louvre, FROST); put(14, foot - 5, 3, 5, FROST);
    put(5, top - 1, 12, 3, FROST); put(5, foot - 3, 12, 3, FROST);
    for (int i = 1; i < n; ++i) put(7, top + (foot - top) * i / n, 7, 2, ink::ZINC);
}

// ---- rooms, against their back wall
struct Span { int a, b; [[nodiscard]] int w() const { return b - a; } [[nodiscard]] int m() const { return (a + b) / 2; } };
struct Bay {
    int u, y, w, h;
    std::vector<Span> open{};                           // where no column stands in front of it
    [[nodiscard]] int f() const { return y + h; }
    [[nodiscard]] std::vector<Span> spans(int least) const { std::vector<Span> q; for (const auto& e : open) if (e.w() >= least) q.push_back(e); if (q.empty()) q.push_back({u, u + w}); return q; }
};
std::vector<Span> between(int a, int b, const std::vector<int>& col, int wide) {
    std::vector<Span> q;
    int from = a;
    for (const int c : col) if (c > a - wide && c < b + wide) { if (c - wide / 2 - from > 20) q.push_back({from, c - wide / 2}); from = std::max(from, c + wide / 2); }
    if (b - from > 20) q.push_back({from, b});
    return q;
}
void back(const Kit& k, const Bay& a, P wall, P low, int deep, P skirt) { k.p.box(REAR, a.u, a.y, a.w, a.h, wall).box(REAR, a.u, a.f() - deep, a.w, deep, low).box(REAR, a.u, a.f() - 2, a.w, 2, skirt); }
// Glass from floor to ceiling: the sky is behind it.
void glazed(const Kit& k, int u, int y, int w, int h, P glass, P bar, int step = 26) {
    k.p.box(REAR, u, y, w, h, glass);
    for (int a = 0; a <= w - 2; a += step) k.p.box(REAR, u + a, y, 2, h, bar);
    k.p.box(REAR, u, y, w, 2, bar).box(REAR, u, y + h - 3, w, 3, bar);
}
void duct(const Kit& k, int u, int y, int w, int t, P skin, int every = 46) {
    k.p.box(REAR, u, y, w, t, skin);
    for (int a = every / 2; a < w - 3; a += every) k.p.box(REAR, u + a, y - 1, 2, t + 2, ink::MATTE);
}
void riser_duct(const Kit& k, int u, int y, int h, int t, P skin, int every = 52) {
    k.p.box(REAR, u, y, t, h, skin).box(REAR, u + t - 2, y, 2, h, ink::MATTE);
    for (int a = every / 2; a < h - 3; a += every) k.p.box(REAR, u - 1, y + a, t + 2, 2, ink::MATTE);
}
// The storey inside the ceiling: whatever a laboratory needs comes in from the spine along here, and nobody has to stop work for it.
void service_zone(const Kit& k, const Bay& a, uint64_t seed) {
    if (a.w < 12) return;
    Rng r(seed);
    k.p.box(REAR, a.u, a.y, a.w, a.h, ink::MATTE).box(REAR, a.u, a.y, a.w, 2, ink::IRON);
    const int t = r.in(12, 16), from = r.in(0, 2);
    duct(k, a.u, a.y + 4, a.w, t, SHEET);
    pipe_h(k, REAR, a.u, a.y + t + 7, a.w, 4, from == 0 ? ink::OXIDE : from == 1 ? ink::CUPIPE : ENAMEL, 38);
    for (int u = a.u + r.in(10, 26); u < a.u + a.w - 12; u += r.in(40, 66)) k.p.box(REAR, u, a.y + 4 + t, 8, a.h - t - 4, SHEET).box(REAR, u, a.y + 4 + t, 1, a.h - t - 4, ink::EDGE);
}
void clean_room(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 8;
    back(k, a, PORCELAIN, ink::MATTE, 8, ink::IRON);
    k.p.box(REAR, a.u, f, a.w, 2, ink::GRATE).box(REAR, a.u, a.y, a.w, 9, FROST).box(REAR, a.u, a.y + 9, a.w, 1, ink::MATTE).box(REAR, a.u, a.y + 19, a.w, 2, SHEET);
    for (int u = a.u + 8; u < a.u + a.w - 20; u += 30) k.p.box(REAR, u + 5, a.y + 8, 8, 1, ink::COOL).box(REAR, u + 8, f + 2, 2, 6, ink::EDGE);
    for (int u = a.u + 9, i = 0; u < a.u + a.w - 30; ++i) {
        const int w = std::min(r.in(30, 58), a.u + a.w - 6 - u), h = std::min(r.in(34, 56), f - a.y - 28), gap = r.in(7, 16);
        const bool yellow = r.chance(0.55);
        k.p.box(REAR, u, f - h, w, h, i % 3 == 1 ? FROST : ink::BONE).box(REAR, u, f - h, w, 3, SHEET).box(REAR, u + w - 1, f - h, 1, h, ink::MATTE).box(REAR, u + w * 2 / 3, f - h + 3, 1, h - 3, ink::MATTE).box(REAR, u, f - 5, w, 5, ENAMEL);
        k.p.box(REAR, u + 5, f - h + 9, w / 2, 11, ink::MATTE).box(REAR, u + 6, f - h + 10, w / 2 - 2, 9, yellow ? ink::AMBER : ink::FLUTE).box(REAR, u + w - 6, f - h - 6, 2, 6, ink::IRON).box(REAR, u + w - 6, f - h - 8, 2, 3, i % 4 == 2 ? ink::LRED : ink::LGREEN);
        if (i % 2 == 0) k.p.box(REAR, u + w / 2 - 5, a.y + 21, 10, 7, ENAMEL).box(REAR, u + w / 2 - 5, a.y + 21, 10, 1, ink::EDGE);
        u += w + gap;
    }
}
void hood(const Kit& k, int u, int y, int f, bool on) {        // a fume cupboard: cabinet, slab of slate, sash, and its own duct up
    k.p.box(REAR, u, f - 14, 28, 14, ink::BONE).box(REAR, u + 13, f - 12, 1, 11, ink::MATTE).box(REAR, u + 27, f - 14, 1, 14, ink::MATTE).box(REAR, u - 1, f - 16, 30, 2, ink::SLATE).box(REAR, u, f - 38, 28, 22, SHEET).box(REAR, u + 2, f - 36, 24, 20, ink::RUBBER).box(REAR, u + 2, f - 36, 24, 11, on ? ink::FLUTE : JADE)
        .box(REAR, u + 2, f - 25, 24, 1, ink::EDGE).poly(REAR, {{u + 0.0, f - 38.0}, {u + 8.0, f - 47.0}, {u + 20.0, f - 47.0}, {u + 28.0, f - 38.0}}, FROST).box(REAR, u + 10, y, 8, f - 47 - y, ink::ZINC).box(REAR, u + 10, y, 1, f - 47 - y, ink::EDGE).box(REAR, u + 17, y, 1, f - 47 - y, ink::MATTE).box(REAR, u + 5, f - 20, 3, 4, ink::COPPER).box(REAR, u + 14, f - 21, 2, 5, ink::BONE).box(REAR, u + 19, f - 19, 4, 3, JADE);
    if (on) k.p.box(REAR, u + 9, f - 37, 10, 1, ink::WHITE);
}
void island(const Kit& k, int u, int f, int w, uint64_t seed) {   // a bench one can walk round, with the shelf of bottles down its middle
    Rng r(seed);
    k.p.box(REAR, u, f - 15, w, 2, ink::SLATE).box(REAR, u + 2, f - 13, w - 4, 12, ink::BONE);
    for (int a = 2; a < w - 4; a += 13) k.p.box(REAR, u + a, f - 13, 1, 12, ink::MATTE).box(REAR, u + a + 5, f - 10, 3, 1, ink::MATTE);
    for (int a = 4; a < w; a += std::max(20, w - 10)) k.p.box(REAR, u + a, f - 44, 2, 29, ink::EDGE);
    for (const int v : {24, 33, 42}) k.p.box(REAR, u + 3, f - v, w - 6, 1, ink::EDGE);
    for (const int v : {24, 33, 42}) for (int a = u + 7; a < u + w - 8; a += r.in(3, 7)) { const int h = r.in(2, 6), t = r.in(2, 3); k.p.box(REAR, a, f - v - h, t, h, r.pick(std::array<P, 7>{ink::COPPER, JADE, ink::BONE, ink::BONE, ink::AMBER, ENAMEL, JADE})); }
    const int m = u + w * r.in(20, 70) / 100;
    k.p.box(REAR, m, f - 22, 10, 7, ink::MATTE).box(REAR, m + 1, f - 21, 8, 5, ENAMEL).box(REAR, m + 2, f - 20, 4, 1, ink::COOL).box(REAR, m + 16, f - 19, 8, 4, FROST).box(REAR, m + 18, f - 25, 2, 6, ink::MATTE).box(REAR, m + 17, f - 27, 6, 3, ink::MATTE);
}
void wet_lab(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2, wall = a.y + 12;
    back(k, a, ink::BOARD, ink::TERRAZZO, 3, ink::IRON);
    k.p.box(REAR, a.u, f - 42, a.w, 28, PORCELAIN).box(REAR, a.u, f - 43, a.w, 1, ENAMEL);
    duct(k, a.u, a.y, a.w, 12, SHEET, 58);
    const int half = std::min(a.w * 6 / 10, 170), side = r.in(0, 1), h0 = side ? a.u + a.w - half : a.u, i0 = side ? a.u : a.u + half;
    for (int u = h0 + 6, i = 0; u + 30 < h0 + half; u += 34, ++i) hood(k, u, wall, f, i == 1);
    if (a.w - half > 50) {
        const int w = a.w - half - 14;
        island(k, i0 + 7, f, std::min(w, 96), r.next());
        if (w > 130) { k.p.box(REAR, i0 + 112, f - 46, 26, 46, FROST).box(REAR, i0 + 112, f - 46, 26, 2, SHEET).box(REAR, i0 + 115, f - 42, 20, 26, FLOAT).box(REAR, i0 + 115, f - 34, 20, 1, ink::EDGE).box(REAR, i0 + 115, f - 26, 20, 1, ink::EDGE); }
        for (int u = i0 + 14; u < i0 + w; u += 44) k.p.box(REAR, u, wall, 1, 7, ink::IRON).box(REAR, u - 7, wall + 7, 15, 2, ENAMEL).box(REAR, u - 2, wall + 9, 5, 1, ink::WHITE);
    }
}
void server_floor(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 7;
    back(k, a, ink::MATTE, ink::IRON, 7, ink::IRON);
    k.p.box(REAR, a.u, f, a.w, 2, ink::GRATE).box(REAR, a.u, a.y + 8, a.w, 4, ink::GRATE).box(REAR, a.u, a.y + 6, a.w, 2, ink::RUBBER);
    const int h = std::min(54, a.h - 24);
    for (int u = a.u + 8; u < a.u + a.w - 20;) {
        const int n = r.in(3, 6);
        for (int i = 0; i < n && u < a.u + a.w - 18; ++i, u += 14) {
            k.p.box(REAR, u, f - h, 13, h, i % 3 == 2 ? ENAMEL : ink::NAVY).box(REAR, u, f - h, 13, 2, ink::SCORED).box(REAR, u + 2, f - h + 6, 9, h - 12, ink::RUBBER);
            for (int q = 0; q < 3; ++q) { const int at = r.in(8, h - 12); const P v = r.chance(0.75) ? ink::LGREEN : ink::LAMBER; k.p.box(REAR, u + 3 + q * 3, f - h + at, 1, 2, v); }
        }
        k.p.box(REAR, u + 2, f - 44, 13, 44, ink::FLUTE).box(REAR, u + 2, f - 46, 13, 2, SHEET).box(REAR, u + 6, f - 47, 5, 1, ink::COOL);
        u += 20;
    }
}
void grow_lab(const Kit& k, const Bay& a, uint64_t seed) {      // trays under their own light: the one room that is bright all night
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ENAMEL, PORCELAIN, 9, ink::IRON);
    pipe_h(k, REAR, a.u, a.y + 5, a.w, 4, ink::CUPIPE, 60);
    const int tiers = std::max(2, (a.h - 20) / 22);
    for (int u = a.u + 8; u + 34 < a.u + a.w;) {
        const int w = std::min(r.in(52, 78), a.u + a.w - 8 - u);
        for (int i = 0; i < tiers; ++i) {
            const int y = f - 8 - i * 22, tall = r.in(4, 9);
            k.p.box(REAR, u, y, w, 3, SHEET).box(REAR, u + 2, y - 2, w - 4, 2, LOAMY).box(REAR, u, y - 20, w, 2, SHEET);
            for (int v = u + 10; v + 8 < u + w; v += 26) k.p.box(REAR, v, y - 18, 8, 1, ink::WHITE);
            for (int v = u + 3; v < u + w - 6; v += 8) { const int t = tall + static_cast<int>(hash(seed, v, y) % 4) - 1; k.p.box(REAR, v, y - 2 - t, 7, t, i % 2 == 0 ? LEAF : ink::MOSS).box(REAR, v + 2, y - 3 - t, 3, 1, ink::MOSSF); }
        }
        k.p.box(REAR, u - 1, f - 8 - tiers * 22, 2, 8 + tiers * 22, ink::EDGE).box(REAR, u + w - 1, f - 8 - tiers * 22, 2, 8 + tiers * 22, ink::EDGE);
        u += w + 18;
    }
}
void archive(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2, h = std::min(a.h - 16, 78);
    back(k, a, k.s.era == Era::Masonry ? ink::KILN : ink::BOARD, ink::SOOT, 10, ink::IRON);
    for (int u = a.u + 6; u + 36 < a.u + a.w;) {
        const int n = r.in(2, 4);
        for (int i = 0; i < n && u + 34 < a.u + a.w; ++i, u += 33) {
            k.p.box(REAR, u, f - h, 32, h, ink::TAR).box(REAR, u, f - h, 32, 2, ink::SILVER);
            for (int y = f - h + 4; y + 13 < f; y += 14) for (int v = u + 3; v < u + 28;) { const int w = r.in(5, 9), t = r.in(8, 11); if (r.chance(0.86)) k.p.box(REAR, v, y + 12 - t, std::min(w, u + 29 - v), t, r.pick(std::array<P, 5>{ink::SILVER, ink::BONE, ink::SOOT, ink::RUST, ink::SILVER})); v += w + 1; }
            k.p.ring(REAR, u + 16, f - 32, 5, 1, ink::BRASS);
        }
        k.p.box(REAR, u + 5, a.y + 6, 1, 12, ink::IRON).box(REAR, u + 2, a.y + 18, 7, 2, ink::BRASS).box(REAR, u + 4, a.y + 20, 3, 1, ink::LAMP);
        u += 22;
    }
}
void plant_pot(const Kit& k, int u, int f, int h) { k.p.box(REAR, u - 3, f - 7, 7, 7, ink::BONE).box(REAR, u, f - h, 1, h - 7, ink::CHAR).box(REAR, u - 5, f - h - 2, 11, h / 3, LEAF).box(REAR, u - 3, f - h - 5, 7, 4, LEAF).box(REAR, u - 4, f - h - 1, 3, 2, ink::MOSS); }
void offices(const Kit& k, const Bay& a, uint64_t seed, bool sky) {
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ink::BOARD, ENAMEL, 3, ink::IRON);
    if (sky) glazed(k, a.u, a.y + 9, a.w, a.h - 12, FLOAT, FROST, 34);
    k.p.box(REAR, a.u, a.y, a.w, 9, ink::BONE);
    for (int u = a.u + 12; u + 24 < a.u + a.w; u += 52) k.p.box(REAR, u, a.y + 9, 24, 2, SHEET).box(REAR, u + 8, a.y + 11, 8, 1, r.chance(0.4) ? ink::COOL : ink::FLUTE);
    for (int u = a.u + 8, i = 0; u + 44 < a.u + a.w; ++i) {
        const int n = r.in(1, 3);
        for (int q = 0; q < n && u + 40 < a.u + a.w; ++q, u += 37) k.p.box(REAR, u, f - 14, 36, 2, ink::PINE).box(REAR, u + 2, f - 12, 2, 12, ink::MATTE).box(REAR, u + 32, f - 12, 2, 12, ink::MATTE).box(REAR, u, f - 24, 1, 10, ENAMEL).box(REAR, u + 8, f - 23, 12, 7, ink::MATTE).box(REAR, u + 9, f - 22, 10, 5, ink::RUBBER).box(REAR, u + 11, f - 21, 4, 1, q == 1 ? ink::COOL : ENAMEL).box(REAR, u + 24, f - 9, 8, 7, ink::NAVY).box(REAR, u + 30, f - 17, 2, 9, ink::NAVY);
        if (i % 2 == 0) plant_pot(k, u + 7, f, r.in(18, 28));
        u += r.in(16, 34);
    }
}
void board_room(const Kit& k, const Bay& a, uint64_t seed, bool sky) {
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ink::WALNUT, CHARRED, 4, SPUN);
    k.p.box(REAR, a.u, a.y, a.w, 6, ink::BONE);
    const auto bays_ = a.spans(60);
    for (std::size_t i = 0; i < bays_.size(); ++i) {
        const auto& q = bays_[i];
        const int m = q.m(), w = q.w();
        const std::size_t what = bays_.size() == 1 ? 0 : (i + 1) % 3;
        if (what != 2 && sky) glazed(k, q.a + 3, a.y + 6, w - 6, a.h - 10, FLOAT, SPUN, (w - 8) / 3); else for (int u = q.a + 12; u < q.b; u += 26) k.p.box(REAR, u, a.y + 6, 1, a.h - 8, SPUN);
        if (what == 0) {                                 // the table
            const int half = std::min(w / 2 - 8, 58);
            k.p.box(REAR, m - half, f - 17, 2 * half, 3, ink::MARBLE).box(REAR, m - half + 14, f - 14, 6, 12, SPUN).box(REAR, m + half - 20, f - 14, 6, 12, SPUN);
            for (int u = m - half + 4; u + 10 < m + half; u += 18) k.p.box(REAR, u, f - 25, 8, 14, ink::RUBBER).box(REAR, u + 3, f - 11, 2, 9, ink::EDGE);
            k.p.box(REAR, m - half / 2, a.y + 6, 1, 14, SPUN).box(REAR, m + half / 2, a.y + 6, 1, 14, SPUN).box(REAR, m - half / 2 - 10, a.y + 20, half + 20, 3, SPUN).box(REAR, m - half / 2 - 8, a.y + 23, half + 16, 1, ink::LIT);
        } else if (what == 1) {                          // the chairman's end: two chairs, a table between them, the view
            for (const int e : {-32, 16}) k.p.box(REAR, m + e, f - 12, 18, 10, ENAMEL).box(REAR, m + (e < 0 ? e : e + 14), f - 22, 4, 12, ENAMEL).box(REAR, m + e, f - 2, 18, 2, ink::MATTE);
            k.p.box(REAR, m - 8, f - 10, 16, 2, ink::MARBLE).box(REAR, m - 1, f - 8, 2, 8, SPUN);
            plant_pot(k, q.b - 14, f, r.in(24, 32));
        } else {                                         // the founder, and a model of what he paid for
            k.p.box(REAR, m - 15, a.y + 14, 30, 34, SPUN).box(REAR, m - 13, a.y + 16, 26, 30, ink::NAVY).disc(REAR, m, a.y + 26, 5, ink::BONE).box(REAR, m - 8, a.y + 33, 16, 13, ink::RUBBER).box(REAR, m - 6, a.y + 10, 12, 1, ink::LIT);
            k.p.box(REAR, q.a + 6, f - 14, 26, 14, CHARRED).box(REAR, q.a + 6, f - 15, 26, 1, SPUN).box(REAR, q.a + 13, f - 23, 14, 8, ink::DRESS).box(REAR, q.a + 15, f - 35, 10, 12, JADE).box(REAR, q.a + 12, f - 43, 10, 6, FROST).box(REAR, q.a + 26, f - 37, 3, 22, ink::SOOT);
        }
    }
}
void canteen(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2, kitchen = std::min(a.w * 4 / 10, 90), u0 = a.u + kitchen;
    back(k, a, ink::BONE, ink::TILE, 26, ink::IRON);
    k.p.box(REAR, a.u, a.y, kitchen, a.h, PORCELAIN).box(REAR, a.u + 6, f - 17, kitchen - 12, 15, FROST).box(REAR, a.u + 4, f - 19, kitchen - 8, 2, SHEET).poly(REAR, {{a.u + 8.0, f - 40.0}, {a.u + kitchen - 8.0, f - 40.0}, {a.u + kitchen - 22.0, f - 54.0}, {a.u + 22.0, f - 54.0}}, SPUN).box(REAR, a.u + kitchen / 2 - 5, a.y, 10, a.h - 54, ink::ZINC).box(REAR, a.u + 14, f - 40, kitchen - 28, 1, ink::LIT);
    for (int u = a.u + 10; u + 12 < u0; u += 15) k.p.box(REAR, u, f - 24, 9, 5, u % 2 ? ink::COPPER : ink::MATTE);
    for (int u = u0 + 14; u + 40 < a.u + a.w; u += r.in(54, 66)) k.p.box(REAR, u, f - 15, 38, 2, ink::PINE).box(REAR, u + 18, f - 13, 2, 13, ink::MATTE).box(REAR, u - 7, f - 10, 10, 2, ENAMEL).box(REAR, u + 35, f - 10, 10, 2, ENAMEL).box(REAR, u - 3, f - 8, 1, 8, ink::MATTE).box(REAR, u + 40, f - 8, 1, 8, ink::MATTE).box(REAR, u + 18, a.y, 1, 22, ink::IRON).box(REAR, u + 13, a.y + 22, 11, 3, ENAMEL).box(REAR, u + 15, a.y + 25, 7, 1, ink::LIT);
}
void chiller(const Kit& k, int u, int f, int w, int h) {
    k.p.box(REAR, u, f - 4, w, 4, ink::DRESS).box(REAR, u, f - h, w, h - 4, FROST).box(REAR, u, f - h, w, 2, SHEET).box(REAR, u + w - 2, f - h, 2, h - 4, ink::MATTE);
    k.p.arc(REAR, u + w / 2.0, f - h * 0.62, w / 2.0 - 5, h * 0.2, 0, ROLL).box(REAR, u + 5, f - h / 3, w - 12, h / 3 - 7, ink::MATTE);
    for (int y = f - h / 3 + 2; y < f - 8; y += 3) k.p.box(REAR, u + 6, y, w - 14, 1, ink::ZINC);
    k.p.box(REAR, u + w - 9, f - h + 5, 4, 4, ink::LGREEN);
}
void plant_floor(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ink::SOOT, ink::MATTE, 6, ink::IRON);
    duct(k, a.u, a.y + 5, a.w, std::min(18, a.h / 4), SHEET, 60);
    pipe_h(k, REAR, a.u, a.y + 8 + std::min(18, a.h / 4), a.w, 6, ink::OXIDE, 44);
    for (int u = a.u + 8, i = r.in(0, 2); u + 40 < a.u + a.w; ++i) {
        if (i % 3 == 0) { const int w = std::min(r.in(50, 66), a.u + a.w - 6 - u); chiller(k, u, f, w, std::min(44, a.h - 34)); u += w + r.in(10, 18); }
        else if (i % 3 == 1) { const int h = std::min(48, a.h - 30); for (const int e : {0, 24}) { k.p.box(REAR, u + e + 2, f - 5, 16, 5, ink::DRESS).box(REAR, u + e, f - h, 20, h - 5, ROLL).arc(REAR, u + e + 10, f - h, 10, 5, 0, ink::EDGE, -1, 0).box(REAR, u + e + 7, a.y + 26, 5, a.h - 26 - h, ink::PIPE); } u += 58; }
        else { motor(k, u, f, ENAMEL); pipe_v(k, REAR, u + 33, a.y + 24, a.h - 50, 6, ink::PIPE); u += 62; }
    }
}
void stripped(const Kit& k, const Bay& a, uint64_t seed) {        // half taken out for the next tenant, and stopped there
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ink::BOARD, ink::SOOT, 4, ink::IRON);
    const int kept = a.w * r.in(18, 34) / 100;
    k.p.box(REAR, a.u + a.w - kept, a.y, kept, a.h - 2, BOARDED);
    for (int y = a.y; y < f; y += 9) k.p.box(REAR, a.u + a.w - kept - static_cast<int>(hash(seed, y) % 13), y, 14, 9, BOARDED);
    for (int u = a.u + 10; u < a.u + a.w - kept - 6; u += 24) k.p.box(REAR, u, a.y, 1, a.h - 2, ink::ZINC);                 // studs of a wall that was never closed
    k.p.box(REAR, a.u, a.y + 14, a.w * 6 / 10, 1, ink::ZINC).line(REAR, a.u + a.w * 6 / 10, a.y + 14, a.u + a.w * 6 / 10 + 26, a.y + 34, 1, ink::ZINC);
    for (int i = 0; i < 4; ++i) { const int u = a.u + r.in(14, std::max(15, a.w - 30)), e = r.in(16, 40), d = r.in(10, 26); sag(k, REAR, u, a.y, u + e, a.y, d, ink::RUBBER); }
    const int s = a.u + r.in(16, std::max(17, a.w / 2));
    for (int i = 0; i < 5; ++i) k.p.box(REAR, s + i % 2, f - 3 - i * 3, 46, 3, i % 2 ? BOARDED : ink::PALE);
    ladder(k, REAR, s + 60, f - 52, 52);
    k.p.box(REAR, s + 84, f - 26, 1, 26, ink::IRON).box(REAR, s + 80, f - 29, 9, 4, ink::SIGNAL).box(REAR, s + 81, f - 28, 7, 2, ink::LAMP);
}
void sealed_floor(const Kit& k, const Bay& a, uint64_t seed) {      // welded shut from the outside; what is in it has set
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, WELD, ink::MATTE, 5, ink::IRON);
    for (int u = a.u; u < a.u + a.w; u += 6) { const int h = R(a.h * (0.2 + 0.16 * noise1(seed, u, 60, 3) + 0.07 * noise1(seed, u, 17, 4))); k.p.box(REAR, u, f - h, 6, h, FOAMED); }
    for (int u = a.u + r.in(20, 40); u + 40 < a.u + a.w; u += r.in(90, 130)) k.p.box(REAR, u, f - 48, 34, 48, ink::MATTE).frame(REAR, u, f - 48, 34, 48, 2, ink::HAZARD).line(REAR, u - 5, f - 40, u + 39, f - 12, 4, ink::RUST).line(REAR, u - 5, f - 12, u + 39, f - 40, 4, ink::RUST);
    k.p.box(REAR, a.u + a.w / 2, a.y + 8, 8, 5, ink::MATTE).box(REAR, a.u + a.w / 2 + 2, a.y + 10, 4, 3, ink::LRED);
    if (a.w > 190 && a.h > 50) {
        const int u = a.u + 50, w = 26, t = 27, y = a.f();
        k.p.box(PLAY, u - 7, y - 3, w + 14, 3, 210).box(PLAY, u - 7, y - 12, 3, 9, 210).box(PLAY, u + w + 4, y - 12, 3, 9, 210);
        k.p.box(PLAY, u, y - 3 - t, 3, t, CLEAR).box(PLAY, u + w - 3, y - 3 - t, 3, t, CLEAR).box(PLAY, u, y - 6, w, 3, CLEAR).box(PLAY, u, y - 3 - t, w, 3, CLEAR).box(PLAY, u + 3, y - t + 8, w - 6, t - 14, 12, Wet);
        k.p.box(REAR, u + w / 2 - 2, a.y, 4, a.h - t - 3, SHEET);
    }
}
void cold_store(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2, h = std::min(a.h - 26, 58);
    back(k, a, PORCELAIN, TREAD, 4, ink::IRON);
    pipe_h(k, REAR, a.u, a.y + 6, a.w, 5, SHEET, 40);
    for (int u = a.u + 10, i = 0; u + 26 < a.u + a.w; u += 32, ++i) {
        const int t = h - (i * 5) % 14;
        k.p.box(REAR, u + 3, f - 6, 3, 6, ink::IRON).box(REAR, u + 18, f - 6, 3, 6, ink::IRON).box(REAR, u, f - t, 24, t - 5, FROST).arc(REAR, u + 12, f - t, 12, 7, 0, FROST, -1, 0).box(REAR, u, f - t, 2, t - 5, ink::EDGE).box(REAR, u + 21, f - t, 3, t - 5, ink::ZINC).box(REAR, u, f - t / 2, 24, 2, ENAMEL)
            .box(REAR, u + 10, a.y + 11, 3, a.h - 13 - t - 5, SHEET).box(REAR, u + 5, f - t / 2 + 6, 9, 6, ink::MATTE).box(REAR, u + 6, f - t / 2 + 7, 7, 4, i % 3 == 0 ? ink::COOL : ink::RUBBER);
    }
}
void wind_hall(const Kit& k, const Bay& a, uint64_t seed) {        // two storeys and one instrument: a tunnel of air with a window in it, standing where no column hides it
    Rng r(seed);
    const int f = a.f() - 2, m = a.y + a.h * 58 / 100;
    back(k, a, ink::SOOT, ink::MATTE, 8, ink::IRON);
    for (int u = a.u + 30; u < a.u + a.w - 10; u += 62) k.p.box(REAR, u, a.y, 5, a.h, ink::SOOT);
    const double l = a.u + 6, w = a.w - 12, big = std::min(56.0, a.h * 0.29), small = big * 0.44;
    const auto X = [&](double q) { return l + w * q; };
    struct Ring { double at, r; };
    constexpr std::array<Ring, 6> body{{{0, 0.94}, {0.40, 1}, {0.60, 0.44}, {0.86, 0.44}, {0.94, 0.9}, {1, 0.9}}};
    for (const int band : {0, 1, 2}) {                              // round: light above, its own colour, shade below
        std::vector<Pt> q;
        const double hi = band == 0 ? -1 : band == 1 ? -0.8 : 0.5, lo = band == 2 ? 1 : band == 1 ? 0.5 : -0.8;
        for (const auto& e : body) q.push_back({X(e.at), m + big * e.r * hi});
        for (auto e = body.rbegin(); e != body.rend(); ++e) q.push_back({X(e->at), m + big * e->r * lo});
        k.p.poly(REAR, std::span<const Pt>(q), band == 0 ? FROST : band == 1 ? ink::BONE : ink::ZINC);
    }
    for (const auto& e : {Ring{0.07, 0.95}, Ring{0.40, 1}, Ring{0.50, 0.72}, Ring{0.595, 0.45}, Ring{0.865, 0.45}, Ring{0.94, 0.9}}) k.p.box(REAR, R(X(e.at)) - 2, R(m - big * e.r) - 4, 4, R(2 * big * e.r) + 8, ENAMEL).box(REAR, R(X(e.at)) - 2, R(m - big * e.r) - 4, 1, R(2 * big * e.r) + 8, ink::EDGE);
    const int t0 = R(X(0.63)), t1 = R(X(0.83)), s = R(small);       // the window
    k.p.box(REAR, t0 - 3, m - s + 2, t1 - t0 + 6, 2 * s - 4, ink::MATTE).box(REAR, t0, m - s + 5, t1 - t0, 2 * s - 10, FLOAT).box(REAR, t0 + 6, m - s + 6, t1 - t0 - 12, 1, ink::WHITE);
    const int c = (t0 + t1) / 2;
    k.p.poly(REAR, {{c - 17.0, m + 1.0}, {c - 9.0, m - 5.0}, {c + 18.0, m - 1.0}, {c + 18.0, m + 1.0}, {c - 9.0, m + 5.0}}, ink::SIGNAL).box(REAR, c - 1, m + 3, 2, s - 5, ink::EDGE);
    const double o = X(0.235), fan = big * 0.66;                    // the fan, seen through the inspection port
    k.p.disc(REAR, o, m, fan + 4, ENAMEL).disc(REAR, o, m, fan, ink::IRON);
    for (const auto& [dx, dy] : {std::pair{0.0, 1.0}, std::pair{0.866, 0.5}, std::pair{0.866, -0.5}}) k.p.line(REAR, o - dx * fan * 0.9, m - dy * fan * 0.9, o + dx * fan * 0.9, m + dy * fan * 0.9, 6, FROST);
    k.p.disc(REAR, o, m, 7, ENAMEL).disc(REAR, o, m, 3, ink::EDGE);
    for (const auto& e : {Ring{0.07, 0.95}, Ring{0.40, 1}, Ring{0.63, 0.44}, Ring{0.83, 0.44}}) k.p.line(REAR, X(e.at) - 11, f, X(e.at), m + big * e.r + 2, 4, ENAMEL).line(REAR, X(e.at) + 11, f, X(e.at), m + big * e.r + 2, 4, ENAMEL);
    k.p.box(REAR, t0 - 6, f - 14, 30, 12, ink::BONE).box(REAR, t0 - 4, f - 24, 11, 8, ink::MATTE).box(REAR, t0 + 10, f - 24, 11, 8, ink::MATTE).box(REAR, t0 - 3, f - 23, 9, 2, ink::COOL).box(REAR, t0 + 11, f - 22, 5, 1, ink::LGREEN);
    gantry(k, a.u, a.y + 12, a.w, r.in(a.w / 4, a.w * 3 / 4));
}
void fit(const Kit& k, const Bay& a, Use use, uint64_t seed, bool sky) {
    if (!k.sees(a.u - 60, a.y - 60, a.w + 120, a.h + 120) || a.w < 20 || a.h < 30) return;
    switch (use) {
    case Use::Clean: clean_room(k, a, seed); break;
    case Use::Wet: wet_lab(k, a, seed); break;
    case Use::Server: server_floor(k, a, seed); break;
    case Use::Grow: grow_lab(k, a, seed); break;
    case Use::Archive: archive(k, a, seed); break;
    case Use::Office: offices(k, a, seed, sky); break;
    case Use::Board: board_room(k, a, seed, sky); break;
    case Use::Canteen: canteen(k, a, seed); break;
    case Use::Plant: plant_floor(k, a, seed); break;
    case Use::Strip: stripped(k, a, seed); break;
    case Use::Sealed: sealed_floor(k, a, seed); break;
    case Use::Cold: cold_store(k, a, seed); break;
    case Use::Tunnel: wind_hall(k, a, seed); break;
    case Use::Count: break;
    }
}

// ---- a stack of floors: slabs across column lines, a lift bay, rooms, and a skin that only hangs
struct Stack {
    std::vector<int> col;
    int y = 0, n = 0, pitch = 96, service = 0, wide = 20, left = 0, right = 0, lift = -1;
    P glass = 0; bool face_l = true, face_r = true, shell = false;
    Stock frame = kConcrete;
    double shut0 = 0, shut1 = 0;                        // share of the left part behind finished facade, at the lowest storey and at the highest
    std::vector<std::array<Use, 2>> use;
    std::vector<std::array<bool, 2>> tall;              // runs on into the storey above
    std::vector<Use> other;                             // who has the far end of a floor that is too long for one
    uint64_t seed = 0;
    [[nodiscard]] int level(int i) const { return y - i * pitch; }
    [[nodiscard]] int thick(int i) const { return std::max(12, wide - i * 2); }
};
int lift_bay(const std::vector<int>& c) { for (std::size_t i = 0; i + 1 < c.size(); ++i) if (lifts(c[i], c[i + 1])) return static_cast<int>(i); return -1; }
void flight(const Kit& k, int u0, int y0, int u1, int y1) {       // switchbacks between two sides, dark, so that a tall shaft stays one dark thing
    const int n = std::max(1, R((y1 - y0) / 26.0));
    for (int i = 0; i < n; ++i) {
        const int a = y0 + (y1 - y0) * i / n, b = y0 + (y1 - y0) * (i + 1) / n;
        const bool there = i % 2 == 0;
        k.p.line(REAR, there ? u0 : u1, a + 2, there ? u1 : u0, b + 2, 4, ink::MATTE).line(REAR, there ? u0 : u1, a, there ? u1 : u0, b, 1, ink::SCORED).box(REAR, there ? std::max(u0, u1) - 3 : std::min(u0, u1) - 3, b, 7, 3, ink::MATTE);
    }
}
// Lifts and stairs between two walls. The shaft is open from top to bottom; a ledge at every floor is all there is to step on to.
void shaft_between(const Kit& k, int a, int b, int w, int top, int floor, uint64_t seed) {
    const int l = a + w / 2, r = b - w / 2;
    k.p.box(REAR, l, top, r - l, floor - top, ink::MATTE).box(REAR, l + 4, top, 1, floor - top, ink::SCORED).box(REAR, l + 24, top, 1, floor - top, ink::SCORED).box(REAR, l + 28, top, r - l - 28, floor - top, ink::SOOT);
    const int m = l + 30, h = floor - top;
    flight(k, m + 2, top, r - 5, floor);
    if (seed % 3 == 0) k.p.box(REAR, l + 14, top, 1, h / 2, ink::RUBBER).box(REAR, l + 3, top + h / 2, 23, 40, FROST).box(REAR, l + 14, top + h / 2 + 2, 1, 36, ink::MATTE).box(REAR, l + 12, top + h / 2 + 5, 5, 2, ink::MATTE);
}
// Finished facade. Nothing here but surface, so it lies behind the frame. Glass has a blind band across the service storey;
// metal is closed but for one long window at the height of somebody sitting.
void facade_field(const Kit& k, int u, int y, int w, int h, int service, P skin, uint64_t seed, int mark = 0) {
    if (w < 20) return;
    if (skin == SHEET) {
        k.p.box(REAR, u, y, w, h, FROST);
        for (int a = 44; a < w - 6; a += 44) k.p.box(REAR, u + a, y, 1, h, ink::MATTE).box(REAR, u + a + 1, y, 1, h, ink::EDGE);
        const int v = y + h * 38 / 100, t = std::max(16, h * 3 / 10);
        k.p.box(REAR, u, v - 2, w, t + 4, ink::MATTE).box(REAR, u, v, w, t, FLOAT).box(REAR, u, v + t + 2, w, 1, SPUN);
        for (int a = 0; a < w - 20; a += 44) { const auto g = hash(seed, u + a, y) % 100; if (g < 9) k.p.box(REAR, u + a + 2, v, 40, t, ink::LIT); else if (g < 30) k.p.box(REAR, u + a + 2, v, 40, t / 2, ink::FLUTE); k.p.box(REAR, u + a, v, 2, t, ink::MATTE); }
        if (mark > 0 && mark + 60 < u + w) { const int c = mark, m = y + h / 2; k.p.box(REAR, c - 42, y, 85, h, FROST).box(REAR, c - 43, y, 1, h, ink::MATTE).box(REAR, c + 43, y, 1, h, ink::MATTE).ring(REAR, c, m, std::min(27, h / 2 - 7), 6, SPUN); }        // the ring from the square, the size of a bus
        return;
    }
    k.p.box(REAR, u, y, w, h, skin).box(REAR, u, y, w, 5 + service, SHEET);
    for (int q = y + 6; q < y + 3 + service; q += 5) k.p.box(REAR, u, q, w, 2, ink::MATTE);
    for (int a = 0; a <= w - 2; a += 22) {
        const auto g = hash(seed, u + a, y) % 100;
        if (g < 3 && a + 22 <= w) k.p.box(REAR, u + a + 2, y + service + 5, 20, h - service - 14, ink::AMBER);
        else if (g < 24 && a + 22 <= w) k.p.box(REAR, u + a + 2, y + service + 5, 20, static_cast<int>(12 + g), ink::FLUTE);                      // a blind left half down
        k.p.box(REAR, u + a, y + service + 5, 2, h - service - 5, ink::ZINC);
    }
    k.p.box(REAR, u, y + h - 9, w, 9, SHEET).box(REAR, u, y + h - 10, w, 1, SPUN);
}
void stack(const Kit& k, const Stack& q) {
    if (!k.sees(q.left - 20, q.level(q.n) - 20, q.right - q.left + 40, q.n * q.pitch + 40)) return;
    const Stock& frame = q.frame, slab = q.shell ? kRaw : kConcrete;
    const auto C = [&](int i) { return q.col[static_cast<std::size_t>(i)]; };
    const int last = static_cast<int>(q.col.size()) - 1, zones = q.lift >= 0 ? 2 : 1;
    const auto run = [&](int z) { return z == 0 ? std::pair{q.left, q.lift >= 0 ? C(q.lift) : q.right} : std::pair{C(q.lift + 1), q.right}; };
    for (int i = 0; i < q.n; ++i) {
        const auto I_ = static_cast<std::size_t>(i);
        const int floor = q.level(i), top = q.level(i + 1), w = q.thick(i);
        for (int z = 0; z < zones; ++z) {
            const auto Z = static_cast<std::size_t>(z);
            const auto [a, b] = run(z);
            if (b - a < 30) { plate(k, a, b, top, kSlab, slab); continue; }
            const bool up = q.tall[I_][Z], over = i > 0 && q.tall[I_ - 1][Z];
            const uint64_t h = hash(q.seed, i, z, 7);
            if (q.shell) {                               // floors and columns, and what the last shift left
                Rng r(h);
                const int y = top + kSlab, d = floor - y, w0 = r.in(70, 120), at = a + r.in(0, std::max(0, b - a - w0));
                const double roll = r.u();
                k.p.box(REAR, a, y, b - a, 4, ink::SOOT);
                for (int u = a + 20; u < b - 6; u += 34) k.p.box(REAR, u, y + 4, 1, d - 4, ink::IRON);                              // props of the next pour
                if (roll < 0.34) {                       // a tarpaulin, tied at the top, torn at the foot
                    for (int u = at; u < std::min(at + w0, b); u += 6) k.p.box(REAR, u, y + 2, 6, d - 12 - R(8 + 8 * noise1(h, u, 19, 12)), (u / 6) % 5 == 0 ? ink::MATTE : ENAMEL);
                } else if (roll < 0.6) { k.p.box(REAR, at, y + 4, std::min(w0, b - at), d - 4, ink::MESH).box(REAR, at, floor - 12, std::min(w0, b - at), 1, ink::SIGNAL); }
                else if (roll < 0.85) for (int e = 0; e < 4; ++e) k.p.box(REAR, at + e % 2 * 3, floor - 4 - e * 5, 54, 4, e % 2 ? ink::SILVER : ink::BARE);
                k.p.box(REAR, a, floor - 13, b - a, 1, ink::SIGNAL);
            } else if (!over) {
                const int y = up ? q.level(i + 2) + kSlab : top + kSlab, s = q.service, high = floor - y - (s > 0 ? s + 3 : 0);
                const int most = z == 0 && q.glass != 0 ? R((b - a) * mixd(q.shut0, q.shut1, q.n > 1 ? static_cast<double>(i) / (q.n - 1) : 0) / 22.0) * 22 : 0;
                const int seen = up && q.lift < 0 && last > 0 ? std::min(most, (C(1) - a) / 2) : most;                                    // nobody hides the best thing in the house
                if (s > 0) service_zone(k, {a, y, b - a, s}, hash(h, 1));
                int party = 0;                           // the column a long floor is divided at
                if (!up && b - a > 330) for (const int c : q.col) if (c > a + 110 && c < b - 110 && std::abs(c - (a + b) / 2 - (h % 2 == 0 ? 60 : -60)) < std::abs(party - (a + b) / 2 - (h % 2 == 0 ? 60 : -60))) party = c;
                const int from_ = a + (z == 0 ? std::min(seen, b - a) : 0), high_ = y + (s > 0 ? s + 3 : 0);
                if (party > 0) {
                    fit(k, {a, high_, party - a, high, between(from_, party, q.col, w + 2)}, q.use[I_][Z], hash(h, 2), z == 1 || q.face_l);
                    fit(k, {party, high_, b - party, high, between(std::max(from_, party), b, q.col, w + 2)}, q.other[I_], hash(h, 4), z == 1 || q.face_l);
                } else fit(k, {a, high_, b - a, high, between(from_, b, q.col, w + 2)}, q.use[I_][Z], hash(h, 2), z == 1 || q.face_l);
                if (seen > 0) { facade_field(k, a, y, std::min(seen, b - a), floor - y, s, q.glass, hash(h, 3), i == 0 && q.col.size() > 2 ? (C(0) + C(1)) / 2 : 0); k.p.box(REAR, a + std::min(seen, b - a), y, 3, floor - y, ink::IRON); }
                if (s > 0) {                             // the ceiling hangs from the slab and touches no column
                    int from = a + 4;
                    const auto piece = [&](int e) { if (e - from > 24) { k.p.box(PLAY, from, y + s, e - from, 2, FROST); for (int v = from + 8; v < e - 4; v += 46) k.p.box(PLAY, v, y, 2, s, ink::EDGE); } };
                    for (int c = 0; c <= last; ++c) if (C(c) > a - 4 && C(c) < b + 4) { piece(C(c) - w / 2 - 3); from = C(c) + w / 2 + 3; }
                    piece(b - 4);
                }
            }
            if (!up) plate(k, a, b, top, i + 1 == q.n ? kSlab + 3 : kSlab, slab);
            else {                                       // a tall room keeps a gallery at its outer end and a ledge at the lifts
                const int e = z == 0 ? a : b;
                const int near = z == 0 ? C(0) + w / 2 + 34 : C(last) - w / 2 - 34;
                plate(k, std::min(e, near), std::max(e, near), top, kSlab, slab);
                rail(k, REAR, std::min(e, near), top, std::abs(near - e));
            }
        }
        if (q.lift >= 0) {
            const int a = C(q.lift), b = C(q.lift + 1), core = std::max(14, w - 2);
            shaft_between(k, a, b, core, top, floor, hash(q.seed, i, 0, 8));
            for (const int c : {a, b}) { pillar(k, c, top, floor, core, kDark); if (!q.shell) leaf_in(k, c, core, floor, ENAMEL); }
            k.p.box(PLAY, a + core / 2, top, 22, 5, ink::SOOT).box(PLAY, a + core / 2, top, 22, 1, ink::EDGE);
        }
        for (int c = 0; c <= last; ++c) if (q.lift < 0 || (c != q.lift && c != q.lift + 1)) { const auto z = static_cast<std::size_t>(q.lift >= 0 && c > q.lift); pillar(k, C(c), q.tall[I_][z] ? top : top + kSlab, floor, w, frame); }
        if (q.shell && i + 1 == q.n) for (int c = 0; c <= last; ++c) for (const int e : {-6, -1, 4}) k.p.box(PLAY, C(c) + e, top - 15 - static_cast<int>(hash(q.seed, c, e) % 7U), 2, 24, ink::RUST);                   // starter bars for a storey that never came
        if (q.glass != 0 && q.face_l) hung(k, q.left, -1, top, floor, q.glass == SHEET ? FROST : q.glass, q.service);
        if (q.glass != 0 && q.face_r) hung(k, q.right, 1, top, floor, q.glass == SHEET ? FROST : q.glass, q.service);
    }
}
std::vector<int> lines_for(const Placing& p, int in, int bay, double core) { return p.points.size() >= 2 ? p.points : grid_of(p.u + in, p.u + p.w - in, bay, core); }
Draw make_storeys(Placing& p) {
    Rng r(p.seed);
    Stack q;
    q.wide = p.in("column"); q.pitch = p.in("pitch"); q.service = p.in("service"); q.y = p.y; q.seed = r.next();
    if (q.pitch - q.service < 60) q.service = 0;
    q.col = lines_for(p, 14, p.in("bay"), p.num("lifts"));
    q.lift = lift_bay(q.col);
    q.left = q.col.front() - q.wide / 2 - p.in("left"); q.right = q.col.back() + q.wide / 2 + p.in("right");
    const auto& face = p.word_of("face"); const auto& sides = p.word_of("sides");
    const auto& skeleton = p.word_of("frame");
    q.frame = face == "shell" ? kRaw : skeleton == "dark" ? kDark : skeleton == "pale" ? Stock{ink::PALE, ink::PALE, ink::CONC} : kConcrete;
    q.glass = face == "jade" ? JADE : face == "clear" ? FLOAT : face == "ribbed" ? ink::FLUTE : face == "sheet" ? SHEET : 0;
    q.face_l = sides != "right"; q.face_r = sides != "left"; q.shell = face == "shell";
    q.shut0 = p.num("shut_low"); q.shut1 = p.num("shut_high");
    q.n = p.in("storeys");
    const int roof = std::max(p.ceiling(q.left, q.right, p.y), p.lid() + 24);
    while (q.n > 0 && q.level(q.n) < roof) --q.n;
    if (q.n < 1) return {};
    static const std::map<std::string, std::vector<Use>> programs{{"research", {Use::Clean, Use::Wet, Use::Server, Use::Strip, Use::Wet, Use::Cold, Use::Clean, Use::Office}}, {"corporate", {Use::Office, Use::Board, Use::Canteen, Use::Office, Use::Archive}},
        {"tenants", {Use::Strip, Use::Office, Use::Cold, Use::Archive, Use::Canteen, Use::Server}}, {"growing", {Use::Grow, Use::Cold, Use::Wet, Use::Clean}}, {"works", {Use::Plant, Use::Archive, Use::Server, Use::Cold, Use::Canteen}}};
    const auto& pool = programs.at(p.word_of("program"));
    int great = p.in("hall"), bright = p.in("glow"), shut = p.in("sealed");
    std::size_t at = static_cast<std::size_t>(r.next() % pool.size());
    q.use.resize(static_cast<std::size_t>(q.n)); q.tall.assign(static_cast<std::size_t>(q.n), {false, false});
    for (auto& f : q.use) for (auto& u : f) { u = pool[at % pool.size()]; ++at; }                                          // in turn, so no floor repeats its neighbour
    for (int i = 0; i < q.n; ++i) q.other.push_back(pool[(at + static_cast<std::size_t>(i)) % pool.size()] == q.use[static_cast<std::size_t>(i)][0] ? Use::Office : pool[(at + static_cast<std::size_t>(i)) % pool.size()]);
    const std::size_t open = q.lift >= 0 && q.right - q.col[static_cast<std::size_t>(q.lift) + 1] > 170 ? 1 : 0;           // great rooms go on the working side, where nothing covers them
    if (great > 0 && great < q.n) { const auto i = static_cast<std::size_t>(great - 1); q.tall[i][open] = true; q.use[i][open] = Use::Tunnel; }
    if (bright > 0 && bright <= q.n) q.use[static_cast<std::size_t>(bright - 1)][great == bright || great + 1 == bright ? 1 - open : open] = Use::Grow;
    if (shut > 0 && shut <= q.n) q.use[static_cast<std::size_t>(shut - 1)][1] = Use::Sealed;
    if (p.word_of("program") == "corporate") { q.use.back() = {Use::Board, Use::Archive}; if (q.n > 1) q.use[static_cast<std::size_t>(q.n) - 2][0] = Use::Office; }       // directors sit at the top
    const int top = q.level(q.n);
    p.top = top;
    p.offer("pier", Up, q.left, top, q.right, top, {}, 0, 0, q.col);
    p.offer("deck", Up, q.left + 4, top, q.right - 4, top, {"roof"});
    if (!q.shell) p.offer("face", Left, q.left - 1, top + 14, q.left - 1, p.y - 20, {q.glass != 0 && q.face_l ? "glazed" : "bare"});
    if (!q.shell) p.offer("face", Right, q.right + 1, top + 14, q.right + 1, p.y - 20, {q.glass != 0 && q.face_r ? "glazed" : "bare"});
    for (int i = 1; i <= q.n; ++i) { if (!q.shell || i % 2 == 1) p.offer("landing", Right, q.right, q.level(i) - 40, q.right, q.level(i), {q.shell ? "shell" : "floor"}); p.offer("landing", Left, q.left, q.level(i) - 40, q.left, q.level(i)); }
    for (const int c : q.col) p.bears(c, p.y - 24);
    p.covers(q.left - 2, q.level(1) + 4); p.covers(q.right + 2, q.level(1) + 4);
    const bool grounded = p.on == "ground";
    return [=](const Kit& k) { stack(k, q); if (grounded) { plate(k, q.left - 6, q.right + 6, q.y, 9, kConcrete); for (const int c : q.col) footing(k, c - q.wide / 2, q.y + 9, q.wide, ink::CONC, ink::PALE); } };
}

// ---- a storey that is all truss. It gathers columns that no longer stand over each other, and lets the floors above reach out past the ones below.
Draw make_transfer(Placing& p) {
    const int h = p.in("height"), post = p.in("post"), deep = 10;
    std::vector<int> col = lines_for(p, 14, 120, p.num("lifts"));
    if (p.y - h < p.lid() + 40) return {};
    const int first = col.front(), last = col.back(), rise = p.in("strut");
    int out = p.in("left"), away = p.in("right");
    if (out < 50 || !p.clear(first - out - 10, p.y - h, out - 12, h + std::max(rise, 12) + 12)) out = 0;
    if (away < 50 || !p.clear(last + 22, p.y - h, away - 12, h + std::max(rise, 12) + 12)) away = 0;
    if (out > 0) col.insert(col.begin(), first - out + 10);
    if (away > 0) col.push_back(last + away - 10);
    const int l = col.front() - 12, e = col.back() + 12, y = p.y, lift = lift_bay(col);
    const uint64_t s = p.seed;
    p.top = y - h;
    p.offer("pier", Up, l, y - h, e, y - h, {}, 0, 0, col); p.offer("deck", Up, l + 2, y - h, e - 2, y - h, {"roof"});
    if (out > 0) p.offer("under", Down, l + 6, y + deep, first - out / 3, y + deep, {"reach"}, rise);
    p.offer("landing", Right, e, y - h - 40, e, y - h);
    p.bears(first, y - h / 2); p.bears(last, y - h / 2);
    if (out > 0) p.bears(first - out / 2, y + rise / 2);
    return [=](const Kit& k) {
        if (!k.sees(l - 20, y - h - 10, e - l + 40, h + rise + 40)) return;
        const auto C = [&](std::size_t i) { return col[i]; };
        const Bay room_{l + 2, y - h + deep, e - l - 4, h - deep};
        fit(k, room_, Use::Plant, s, false);
        k.p.box(REAR, l, y - h + deep, 2, h - deep, ink::IRON);
        plate(k, l, e, y - h, deep, kConcrete);
        if (out > 0) plate(k, l, first, y, deep, kConcrete);
        if (away > 0) plate(k, last, e, y, deep, kConcrete);
        for (std::size_t i = 0; i < col.size(); ++i) pillar(k, C(i), y - h + deep, y, static_cast<int>(i) == lift || static_cast<int>(i) == lift + 1 ? std::max(14, post) : post, static_cast<int>(i) == lift || static_cast<int>(i) == lift + 1 ? kDark : kConcrete);
        for (std::size_t i = 0; i + 1 < col.size(); ++i) {
            if (static_cast<int>(i) == lift) continue;
            const double a = C(i), b = C(i + 1), m = (a + b) / 2;
            for (const auto& [x0, x1] : {std::pair{a, m}, std::pair{b, m}}) k.p.line(PLAY, x0, y - h + deep, x1, y - 2, 9, ink::CONC).line(PLAY, x0, y - h + deep - 3, x1, y - 5, 2, ink::PALE);
            k.p.box(PLAY, R(m) - 12, y - 7, 24, 7, ink::BOARD).box(PLAY, R(m) - 12, y - 7, 24, 1, ink::EDGE);
        }
        const auto rake = [&](double foot, double head) {       // the strut that holds the reach up
            k.p.line(PLAY, foot, y + rise, head, y + deep - 2, 24, ink::CONC).line(PLAY, foot + (foot < head ? 6 : -6), y + rise + 5, head + (foot < head ? 6 : -6), y + deep - 2, 3, ink::SOOT).line(PLAY, foot - (foot < head ? 8 : -8), y + rise - 6, head - (foot < head ? 8 : -8), y + deep - 2, 3, ink::PALE);
            k.p.box(PLAY, R(head) - 18, y + deep - 2, 36, 12, ink::BOARD).box(PLAY, R(head) - 18, y + deep + 9, 36, 1, ink::IRON).box(PLAY, R(head) - 18, y + deep - 2, 36, 1, ink::EDGE);
        };
        if (out > 0 && rise > 0) rake(first - 6, col.front() + 4);
        if (away > 0 && rise > 0) rake(last + 6, col.back() - 4);
    };
}

// ---- a storey without floors: what holds the building up, left in view
Draw make_waist(Placing& p) {
    const int h = p.in("height"), wide = p.in("column"), y = p.y, garden = p.in("garden"), lobby = p.in("lobby");
    const std::vector<int> col = lines_for(p, 14, 130, p.num("lifts"));
    if (y - h < p.lid() + 40) return {};
    const int lift = lift_bay(col), l = col.front() - wide / 2 - 6, e = col.back() + wide / 2 + 6;
    const uint64_t s = p.seed;
    p.top = y - h;
    p.offer("pier", Up, l, y - h, e, y - h, {}, 0, 0, col); p.offer("deck", Up, l + 2, y - h, e - 2, y - h, {"roof"});
    p.offer("landing", Right, e, y - 40, e, y);
    const bool grounded = p.on == "ground", deep = grounded && p.num("cellar") > 0.5;
    if (deep) p.offer("cellar", Down, l, y + 9, e, y + 9, {}, 0, 0, col);
    for (const int c : col) p.bears(c, y - h / 2);
    return [=](const Kit& k) {
        if (!k.sees(l - 30, y - h - 10, e - l + 60, h + (grounded ? 500 : 40))) return;
        const auto C = [&](std::size_t i) { return col[i]; };
        for (std::size_t i = 0; i + 1 < col.size(); ++i) if (static_cast<int>(i) != lift) {     // the far row of columns and its ties
            const int a = C(i) + 34, b = C(i + 1) - 34;
            for (const int c : {a, b}) k.p.box(REAR, c - 5, y - h + 10, 10, h - 10, ink::MATTE).box(REAR, c - 5, y - h + 10, 1, h - 10, ink::SCORED);
            k.p.line(REAR, a, y - h + 12, b, y - 4, 3, ink::IRON).line(REAR, b, y - h + 12, a, y - 4, 3, ink::IRON);
        }
        if (lift >= 0) {
            const int a = C(static_cast<std::size_t>(lift)), b = C(static_cast<std::size_t>(lift) + 1);
            shaft_between(k, a, b, 20, y - h, y - h / 2, 1); shaft_between(k, a, b, 20, y - h / 2, y, 0);
            if (lobby > 0 && lift > 0) {                 // the sky lobby: a glass room beside the lifts, and the garden outside it
                const int u = C(static_cast<std::size_t>(lift) - 1) + wide / 2 + 8, w = a - 9 - u;
                glazed(k, u, y - 66, w, 66, FLOAT, SPUN, 30);
                k.p.box(REAR, u + 4, y - 60, w - 8, 1, ink::LIT).box(REAR, u + w / 2 - 20, y - 15, 40, 13, ink::MARBLE).box(REAR, u + w / 2 - 22, y - 17, 44, 2, SPUN).box(PLAY, u - 6, y - 74, w + 8, 6, ink::CONC).box(PLAY, u - 6, y - 74, w + 8, 1, ink::PALE).box(PLAY, u - 6, y - 68, 5, 68, ink::EDGE);
            }
            for (const int c : {a, b}) { pillar(k, c, y - h, y, 20, kDark); leaf_in(k, c, 20, y, ENAMEL); }
        }
        for (std::size_t i = 0; i < col.size(); ++i) if (lift < 0 || (static_cast<int>(i) != lift && static_cast<int>(i) != lift + 1)) {
            pillar(k, C(i), y - h, y, wide, kConcrete);
            for (const int v : {y - 9, y - h / 2 - 5, y - h + 10}) k.p.box(PLAY, C(i) - wide / 2 - 4, v, wide + 8, 9, ink::BOARD).box(PLAY, C(i) - wide / 2 - 4, v, wide + 8, 1, ink::EDGE).box(PLAY, C(i) - wide / 2 - 4, v + 8, wide + 8, 1, ink::MATTE);
        }
        plate(k, l, e, y - h, 10, kConcrete);
        if (grounded) plate(k, l - 10, e + 10, y, 9, kConcrete);
        if (grounded && !deep) for (const int c : col) footing(k, c - wide / 2, y + 9, wide, ink::CONC, ink::PALE);
        for (int i = 0; i < garden; ++i) { const int u = l + 30 + static_cast<int>(hash(s, i, 0, 5) % static_cast<uint64_t>(std::max(1, (e - l) / 2 - 40))); k.p.box(REAR, u - 16, y - 8, 32, 8, ink::PALE); tree(k.c, REAR, k.x(u), y - 6, 30, 44 + static_cast<int>(hash(s, i, 0, 6) % 18), hash(s, i, 0, 7), BARK, LEAF, ink::MOSS); }
    };
}

// ---- the top does work: it throws away the heat of everything below it
Draw make_crown(Placing& p) {
    const std::vector<int> col = lines_for(p, 14, 120, -1);
    const int y = p.y, h = p.in("height"), low = p.in("low"), pad = p.in("pad"), mast = std::min(p.in("mast"), p.y - p.lid() - 40), l = col.front() - 14, e = col.back() + 14;
    if (y - h < p.lid() + 16) return {};
    const bool bare = p.word_of("screen") == "frame", none = p.word_of("screen") == "none";
    const uint64_t s = p.seed;
    const int lift = lift_bay(col);
    p.top = y - h;
    if (pad >= 60) p.offer("deck", Up, l - pad + 4, y - 26, l + 18, y - 26, {"pad"});
    return [=](const Kit& k) {
        if (!k.sees(l - pad - 30, y - std::max(h, mast) - 40, e - l + pad + 60, std::max(h, mast) + 80)) return;
        const auto edge = [&](double u) { return y - mixd(low, h, clamp01((u - l) / (e - l))); };       // the cut of the screen: low over the landing pad, high over the towers
        k.p.box(PLAY, l, y - 9, 6, 9, ink::PALE).box(PLAY, e - 6, y - 9, 6, 9, ink::PALE);
        // cooling towers: a tall box, a fan stack on it, and louvres where the air goes in
        const int n = std::max(1, (e - l - 60) / 84), step = (e - l - 40) / n;
        for (int i = 0; i < n && !none; ++i) {
            const int u = l + 26 + i * step, w = std::min(66, step - 12), t = std::clamp(R(y - edge(u) - 26), 22, 70);
            k.p.box(REAR, u, y - t, w, t, ink::ZINC).box(REAR, u, y - t, w, 2, ink::EDGE).box(REAR, u + w - 2, y - t, 2, t, ink::MATTE).poly(REAR, {{u + 8.0, y - t + 0.0}, {u + 13.0, y - t - 13.0}, {u + w - 13.0, y - t - 13.0}, {u + w - 8.0, y - t + 0.0}}, ink::SCORED).box(REAR, u + 13, y - t - 14, w - 26, 2, ink::IRON);
            for (int v = y - t / 2; v < y - 5; v += 4) k.p.box(REAR, u + 3, v, w - 8, 2, ink::MATTE);
            pipe_v(k, REAR, u + w + 2, y - t + 6, t - 6, 6, ink::OXIDE);
        }
        if (!none) {
            for (const int c : col) { const int v = R(edge(c)); k.p.box(PLAY, c - 4, v, 8, y - v, FROST).box(PLAY, c + 2, v, 2, y - v, ink::ZINC); }
            for (std::size_t i = 0; i + 1 < col.size(); ++i) k.p.line(PLAY, col[i], edge(col[i]) + 3, col[i + 1], edge(col[i + 1]) + 3, 6, FROST);
            if (!bare) for (int u = l + 4; u < e - 6; u += 9) { const int v = R(edge(u)) + 6; k.p.box(REAR, u, v, 5, std::max(0, y - 14 - v), (hash(s, u) % 9) == 0 ? ink::ZINC : FROST); }
            for (const double q : {0.36, 0.7}) k.p.line(REAR, l, y - low * q, e, y - h * q, 2, ink::MATTE);
        }
        if (mast > 0 && lift >= 0) { const int m = (col[static_cast<std::size_t>(lift)] + col[static_cast<std::size_t>(lift) + 1]) / 2; lattice(k, REAR, m, y, 13, m, y - mast + 40, 5, 9, ink::EDGE, ink::SCORED, 2); k.p.box(REAR, m - 1, y - mast, 2, 44, ink::EDGE).box(REAR, m - 1, y - mast - 2, 3, 3, ink::LRED); }
        if (pad >= 60) {                                 // a landing pad on brackets, clear of everything taller
            const int a = l - pad, v = y - 26;
            plate(k, a, l + 20, v, 7, kConcrete);
            k.p.box(PLAY, l, v + 7, 14, 19, ink::CONC).line(PLAY, a + 30, v + 4, l + 4, y - 7, 7, ink::SCORED).box(PLAY, a, v - 1, 8, 1, ink::EDGE);
            k.p.line(REAR, a - 12, v - 4, a, v + 3, 1, ink::EDGE).box(REAR, a + 4, v - 3, 3, 3, ink::LAMBER).box(REAR, l + 8, v - 3, 3, 3, ink::LAMBER);
        }
    };
}

void goods(const Kit& k, const Bay& a, uint64_t seed);        // below
// ---- the spine: a shaft of raw concrete that everything else hangs on or runs through
Draw make_riser(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, stacks = p.in("stacks");
    int h = std::min(p.in("height"), y - p.lid() - 40 - (stacks > 0 ? p.in("flue") : 0));
    if (h < 160) return {};
    std::vector<int> links;                             // the floors of whatever stands on its left
    std::vector<bool> plank;                             // only a way across, with nothing to serve yet
    int dock = 0, from = 0;                              // a goods floor below ground, if there is one to join
    for (const auto& s : p.a.sockets) if (s.role == "landing" && s.facing == Right && s.u0 < u + 4 && s.u0 > u - 60 && s.y1 > y + 50 && s.y1 < y + 160) { dock = s.y1; from = s.u0; }
    for (const auto& s : p.a.sockets) if (s.role == "landing" && s.facing == Right && s.u0 < u + 4 && s.u0 > u - 400 && s.y1 < y - 40 && s.y1 > y - h + 30) { links.push_back(s.y1); links.push_back(s.u0); plank.push_back(std::find(s.tags.begin(), s.tags.end(), "shell") != s.tags.end()); }
    const uint64_t s = p.seed;
    const int flue = p.in("flue"), top = y - h;
    p.top = top - (stacks > 0 ? flue : 0);
    p.offer("face", Right, u + w, top + 30, u + w, y - 40, {"spine"}); p.offer("deck", Up, u + 6, top, u + w - 6, top, {"spine-top"});
    p.bears(u + 7, y - 30); p.bears(u + w - 7, y - 30);
    return [=](const Kit& k) {
        if (!k.sees(u - 420, top - flue - 20, w + 480, h + flue + 500)) return;
        const int wall = 18, split = u + wall + 40;
        k.p.box(REAR, u + wall, top + 8, 40, h - 8, ink::MATTE).box(REAR, split, top + 8, u + w - wall - split, h - 8, ink::BOARD);
        k.p.box(REAR, u + wall + 5, top + 8, 2, h - 8, ink::SCORED).box(REAR, u + wall + 34, top + 8, 2, h - 8, ink::SCORED);
        for (int v = top + 60, i = 0; v < y - 20; v += 76, ++i) {              // a landing every two flights, a slit of window over it, and the goods lift in the open half
            const int c = (split + u + w - wall) / 2;
            k.p.box(PLAY, split, v, u + w - split, 6, ink::BOARD).box(PLAY, split, v, u + w - split, 1, ink::PALE);
            k.p.box(REAR, split, v + 6, u + w - wall - split, 3, ink::SOOT).box(REAR, c - 4, v + 18, 8, 34, ink::MATTE).box(REAR, c - 2, v + 20, 4, 30, hash(s, i, 0, 9) % 9 == 0 ? ink::LIT : ink::PANE);
            const auto g = hash(s, i, 0, 10) % 7;
            if (g < 2) { k.p.box(REAR, split + 4, v + 14, u + w - wall - split - 8, 48, ink::MATTE); for (int b = v + 16; b < v + 60; b += 5) k.p.box(REAR, split + 5, b, u + w - wall - split - 10, 3, ink::ZINC); }           // air in
            else if (g == 2) k.p.box(REAR, split + 6, v + 34, u + w - wall - split - 12, 40, WELD).frame(REAR, split + 6, v + 34, u + w - wall - split - 12, 40, 2, ink::RUST).box(REAR, split + 6, v + 32, u + w - wall - split - 12, 2, ink::HAZARD);
            if (i % 5 == 2) k.p.box(REAR, u + wall + 4, v + 8, 34, 54, ink::ZINC).frame(REAR, u + wall + 4, v + 8, 34, 54, 3, ink::SIGNAL).box(REAR, u + wall + 20, v + 11, 1, 48, ink::MATTE).box(REAR, u + wall + 17, v + 12, 7, 1, i == 2 ? ink::LAMP : ink::MATTE).box(REAR, u + wall + 20, top + 8, 1, v - top, ink::RUBBER);
        }
        for (const int c : {u + wall / 2, u + w - wall / 2}) pillar(k, c, top, y, wall, kDark);
        for (int v = top + 90; v < y - 60; v += 152) k.p.box(PLAY, u + w - wall, v, wall, 30, WELD).box(PLAY, u + w - wall, v, wall, 1, ink::EDGE);
        plate(k, u - 4, u + w + 4, top, 9, kRaw);
        if (k.sees(u, top, w, h)) k.p.runs(REAR, split, top + 9, u + w - wall - split, h * 7 / 10, {ink::BOARD}, SEEP, 0.55, s).runs(REAR, split, y - h / 2, u + w - wall - split, h / 2, {ink::BOARD}, ink::SOOT, 0.5, s + 1);
        for (int v = top + 38; v < y; v += 38) k.p.box(PLAY, u + 2, v, wall - 4, 1, ink::IRON).box(PLAY, u + w - wall + 2, v, wall - 4, 1, ink::IRON);         // day joints of the slipform
        for (std::size_t i = 0; i + 1 < links.size(); i += 2) {               // a bridge to every floor, and what runs over it
            const int v = links[i], a = links[i + 1];
            k.p.box(PLAY, a, v, u - a + 1, 7, ink::BOARD).box(PLAY, a, v, u - a + 1, 1, ink::PALE);
            if (plank[i / 2]) rail(k, REAR, a, v, u - a); else { duct(k, a, v - 30, u - a, 13, SHEET, 24); k.p.box(REAR, a, v - 14, u - a, 2, ink::RUBBER); }
        }
        // outside: what was too big, too hot or too late to go in
        const int x = u + w;
        riser_duct(k, x + 4, top + 46, h - 90, 24, SHEET); riser_duct(k, x + 32, top + h / 3, h * 2 / 3 - 20, 16, ink::ZINC); pipe_v(k, REAR, x + 52, top + h / 2, h / 2 - 6, 7, ink::OXIDE, 44);
        for (int v = top + 70; v < y - 20; v += 76) k.p.box(REAR, x, v, 60, 3, ink::IRON).line(REAR, x, v + 18, x + 40, v + 3, 2, ink::IRON);
        k.p.poly(REAR, {{x + 0.0, top + 20.0}, {x + 16.0, top + 20.0}, {x + 28.0, top + 46.0}, {x + 4.0, top + 46.0}, {x + 0.0, top + 40.0}}, SHEET);
        for (int i = 0; i < stacks; ++i) {
            const int c = u + 16 + i * (w - 32) / std::max(1, stacks - 1), t = flue * (100 - i * 13) / 100;
            k.p.box(PLAY, c - 7, top - t, 14, t, i % 2 ? ink::ZINC : ink::PIPE).box(PLAY, c - 7, top - t, 2, t, ink::EDGE).box(PLAY, c + 5, top - t, 2, t, ink::MATTE).box(PLAY, c - 9, top - t, 18, 4, ink::SCORED);
        }
        if (dock > 0) {
            k.p.clear(from, y + 9, u + w - from, dock - y - 9);
            goods(k, {from, y + 9, u + w - from, dock - y - 9}, hash(s, 77));
            k.p.box(PLAY, from, dock, u + w - from + 14, 9, ink::CONC).box(PLAY, from, dock, u + w - from + 14, 2, ink::PALE);
        }
        if (std::abs(k.finished(u + w / 2) - y) < 8) for (const int c : {u, u + w - wall}) { const int rock = k.rock(c + wall / 2) + 30; k.p.box(PLAY, c, y, wall, std::max(120, rock - y), ink::SOOT).box(PLAY, c - 8, y + std::max(120, rock - y), wall + 16, 10, ink::BOARD); if (dock > 0) leaf_in(k, c + wall / 2, wall, dock, ENAMEL); }
    };
}

// ---- the first headquarters: stone piers, round arches, bronze, and one great room
struct House { int u, w, y, hall, n, storey, wing, lift; std::vector<int> col, side; bool deep; uint64_t seed; };
void arcade(const Kit& k, int a, int b, int top, int rise, int slab) {         // solid stone over a round arch; the thrust goes into the piers
    const double m = (a + b) / 2.0, half = (b - a) / 2.0;
    for (int u = a; u < b; ++u) {
        const double t = (u + 0.5 - m) / half, v = top + slab + rise * (1 - std::sqrt(std::max(0.0, 1 - t * t))) + 4;
        k.p.box(PLAY, u, top + slab, 1, std::max(1, R(v) - top - slab), ink::DRESS).box(PLAY, u, R(v), 1, 6, ink::FACET);
    }
}
void round_window(const Kit& k, int u, int y, int w, int h, P glass) {
    const int rise = w / 2;
    k.p.box(REAR, u - 3, y + rise, w + 6, h - rise, ink::DRESS).arc(REAR, u + w / 2.0, y + rise, w / 2.0 + 3, rise + 3, 0, ink::DRESS, -1, 0).box(REAR, u, y + rise, w, h - rise, glass).arc(REAR, u + w / 2.0, y + rise, w / 2.0, rise, 0, glass, -1, 0);
    for (int a = w / 4; a < w - 2; a += w / 4) k.p.box(REAR, u + a, y + rise / 3, 2, h - rise / 3, ink::BRONZE);
    for (int b = rise; b < h; b += 26) k.p.box(REAR, u, y + b, w, 2, ink::BRONZE);
    k.p.box(REAR, u - 5, y + h, w + 10, 4, ink::DRESS);
}
void house(const Kit& k, const House& q) {
    const int um = q.u + q.wing, end = q.u + q.w, top = q.y - q.hall - q.n * q.storey, last = static_cast<int>(q.col.size()) - 1;
    if (!k.sees(q.u - 40, top - 90, q.w + 80, q.y - top + 200)) return;
    const auto C = [&](int i) { return q.col[static_cast<std::size_t>(i)]; };
    const Stock& floor_ = kFloorStone;
    const int crown = q.y - q.hall;
    // the great room, warm, and lit by what hangs in it
    k.p.box(REAR, um, crown, q.w - q.wing, q.hall, ink::LIME).box(REAR, um, q.y - 26, q.w - q.wing, 26, ink::MARBLE).box(REAR, um, q.y - 28, q.w - q.wing, 2, ink::BRONZE).box(REAR, um, q.y - 3, q.w - q.wing, 3, ink::SLATE);
    const int door = q.lift > 1 ? q.lift - 1 : last - 1, odd = static_cast<int>(hash(q.seed, 1, 0, 9) % 3U);
    for (int i = 0; i < last; ++i) if (i != q.lift) {
        const int a = C(i) + 14, b = C(i + 1) - 14, w = b - a, m = (a + b) / 2;
        const bool lamp = i != 0 || last < 4;
        if (i == door) {                                 // the way in: bronze leaves as tall as a tram, and glass over them
            round_window(k, a + w / 2 - w * 34 / 100, crown + 30, w * 68 / 100, q.hall - 33, ink::PANE);
            k.p.box(REAR, m - w * 34 / 100, q.y - 66, w * 68 / 100, 63, ink::BRONZE).box(REAR, m - 1, q.y - 66, 2, 63, ink::MATTE).box(REAR, m - w * 34 / 100, q.y - 70, w * 68 / 100, 4, ink::DRESS);
            for (const int e : {m - w * 34 / 100 + 5, m + 5}) for (const int v : {60, 40, 20}) k.p.box(REAR, e, q.y - v, w * 34 / 100 - 10, 15, RIVET);
        } else if (i > q.lift && i % 3 == odd) {         // a machine the firm began with, kept under glass
            k.p.box(REAR, a + 4, q.y - 14, w - 8, 11, ink::MARBLE).box(REAR, a + 4, q.y - 15, w - 8, 2, ink::BRASS).ring(REAR, m, q.y - 52, 36, 6, ink::OXIDE).box(REAR, m - 34, q.y - 53, 68, 3, ink::OXIDE).box(REAR, m - 1, q.y - 86, 3, 68, ink::OXIDE).disc(REAR, m, q.y - 52, 6, ink::BRASS).box(REAR, m - 44, q.y - 30, 88, 5, ink::IRON).box(REAR, m + 26, q.y - 46, 22, 16, ENAMEL).box(REAR, m + 26, q.y - 46, 22, 2, ink::BRASS);
        } else round_window(k, a + w / 2 - w * 3 / 10, crown + 32, w * 6 / 10, q.hall - 68, ink::PANE);
        if (lamp) k.p.box(REAR, m - 1, crown + 8, 2, 32, ink::BRONZE).disc(REAR, m, crown + 48, 9, ink::BRONZE).disc(REAR, m, crown + 48, i == door ? 7 : 5, ink::LIT);
        if (i == 0 && last >= 4) {                       // later: a counter, a gate, a screen
            k.p.box(REAR, a, q.y - 20, w * 6 / 10, 17, ENAMEL).box(REAR, a, q.y - 22, w * 6 / 10, 2, FROST).box(REAR, a + w * 7 / 10, q.y - 34, 3, 31, ink::EDGE).box(REAR, b - 12, q.y - 34, 3, 31, ink::EDGE).box(REAR, a + w * 7 / 10, q.y - 34, b - 9 - a - w * 7 / 10, 3, FROST).box(REAR, a + 14, q.y - 28, 12, 6, ink::MATTE).box(REAR, a + 16, q.y - 26, 7, 2, ink::COOL);
        } else for (const int e : {a + 5, b - 9}) k.p.box(REAR, e, q.y - 52, 4, 10, ink::BRONZE).box(REAR, e + 1, q.y - 56, 2, 4, ink::LIT);
    }
    // the floors over it, older rooms with smaller windows
    static constexpr std::array<Use, 3> old{Use::Archive, Use::Canteen, Use::Board};
    for (int j = 0; j < q.n; ++j) for (int z = 0; z < 2; ++z) {
        const int f = crown - j * q.storey, a = z == 0 ? um : C(q.lift + 1), b = z == 0 ? (q.lift >= 0 ? C(q.lift) : end) : end;
        if (z == 1 && q.lift < 0) continue;
        Kit own(k); own.s.era = Era::Masonry;
        if (z == 0) {
            const int v = f - q.storey + kSlab, d = q.storey - kSlab;
            const P face = k.site.era == Era::Masonry ? look(43, 50) : k.site.era == Era::Civic ? ink::DRESS : ink::LIME;             // stone, or brick with stone round the windows, as the money allowed
            k.p.box(REAR, a, v, b - a, d, face).box(REAR, a, v + d - 7, b - a, 3, ink::PALE);
            for (int c = a + 36, i = 0; c + 20 < b; c += 33, ++i) k.p.box(REAR, c - 2, v + 8, 18, d - 20, ink::PALE).box(REAR, c, v + 10, 14, d - 24, hash(q.seed, i, j, 6) % 6 == 0 ? ink::AMBER : ink::PANE).box(REAR, c + 6, v + 10, 2, d - 24, ink::BRONZE).box(REAR, c, v + 10 + (d - 24) / 3, 14, 1, ink::BRONZE);
            continue;
        }
        fit(own, {a, f - q.storey + kSlab, b - a, q.storey - kSlab, between(a, b, q.col, 26)}, old[(hash(q.seed, 0, 0, 3) + static_cast<uint64_t>(j)) % old.size()], hash(q.seed, j, z, 4), false);
    }
    // what carries it
    plate(k, q.u - 8, end + 8, q.y, 9, floor_);
    for (int j = 0; j <= q.n; ++j) {
        const int v = crown - j * q.storey;
        if (q.lift < 0) plate(k, um, end, v, kSlab + 1, floor_); else { plate(k, um, C(q.lift), v, kSlab + 1, floor_); plate(k, C(q.lift + 1), end, v, kSlab + 1, floor_); }
    }
    for (int i = 0; i < last; ++i) if (i != q.lift) arcade(k, C(i) + 12, C(i + 1) - 12, crown, (C(i + 1) - C(i)) * 36 / 100, 9);
    for (int i = 0; i <= last; ++i) if (q.lift < 0 || (i != q.lift && i != q.lift + 1)) {
        pillar(k, C(i), crown + 9, q.y, 28, kStone); pillar(k, C(i), top + 9, crown, 24, kStone);
        k.p.box(PLAY, C(i) - 18, q.y - 15, 36, 15, ink::DRESS).box(PLAY, C(i) - 18, crown + 58, 36, 7, ink::DRESS).box(PLAY, C(i) - 18, crown + 65, 36, 1, ink::DEEP);
        for (int v = crown + 84; v < q.y - 24; v += 30) k.p.box(PLAY, C(i) - 15, v, 30, 5, ink::SCORED).box(PLAY, C(i) - 15, v, 30, 1, ink::EDGE);        // hooped in steel, for a load nobody drew them for
    }
    if (q.lift >= 0) {                                   // the new shaft went straight through; the floors were sawn to let it pass
        const int a = C(q.lift), b = C(q.lift + 1);
        for (int j = 0; j <= q.n; ++j) shaft_between(k, a, b, 26, j == 0 ? crown : crown - j * q.storey, j == 0 ? q.y : crown - (j - 1) * q.storey, hash(q.seed, j, 0, 5));
        for (const int c : {a, b}) { pillar(k, c, top, q.y, 26, kRaw); leaf_in(k, c, 26, q.y, ENAMEL); for (int j = 0; j < q.n; ++j) leaf_in(k, c, 26, crown - j * q.storey, ENAMEL); }
        k.p.box(PLAY, a - 14, top, b - a + 28, 9, ink::BOARD);
    }
    for (const auto& [x, w] : {std::pair{um - 14, 26}, std::pair{end - 12, 26}}) k.p.box(PLAY, x, top - 5, w, 14, ink::DRESS).box(PLAY, x, top - 6, w, 2, ink::PALE).box(PLAY, x + 4, top - 18, w - 8, 13, ink::DRESS).box(PLAY, x, crown + 1, w, 6, ink::DRESS);
    // the wing: what the whole place looked like before
    if (q.wing > 60) {
        const int low = q.y - q.hall * 62 / 100, mid = q.y - q.hall * 30 / 100, a = q.u, w = q.wing + 14;
        k.p.box(REAR, a, low, q.wing, q.y - low, ink::LIME).box(REAR, a, q.y - 14, q.wing, 14, ink::MARBLE);
        for (std::size_t i = 0; i + 1 < q.side.size(); ++i) { const int c = q.side[i] + 11, e = q.side[i + 1] - 11; round_window(k, c + (e - c) / 2 - 13, low + 14, 26, q.y - low - 40, ink::AMBER); }
        plate(k, a, um + 6, low, 9, floor_);
        (void)mid;
        for (const int c : q.side) if (c < um - 10) { pillar(k, c, low + 9, q.y, 20, kStone); k.p.box(PLAY, c - 13, q.y - 10, 26, 10, ink::DRESS); }
        k.p.box(PLAY, a - 8, low - 5, 26, 14, ink::DRESS).box(PLAY, a - 8, low - 6, 26, 2, ink::PALE);
        const double h = 58, in = 26;                   // a copper mansard, and the lantern over its stair
        k.p.poly(REAR, {{a + 4.0, low - 1.0}, {a + in, low - h}, {a + w - 10.0, low - h}, {a + w - 10.0, low - 1.0}}, CHARRED);
        k.p.line(PLAY, a + 2, low - 3, a + in, low - h, 8, ink::VERDI).box(PLAY, a + R(in) - 5, R(low - h) - 6, q.wing - R(in) + 8, 8, ink::VERDI).box(PLAY, a + R(in) - 5, R(low - h) - 7, q.wing - R(in) + 8, 1, ink::LEAD);
        for (int c = a + 50; c < um - 20; c += 48) k.p.box(REAR, c - 10, low - 44, 20, 30, ink::VERDI).box(REAR, c - 7, low - 40, 14, 24, ink::AMBER).box(REAR, c - 1, low - 40, 1, 24, ink::BRONZE);
        for (int c = a + 40; c < um - 10; c += 66) k.p.box(PLAY, c, low - R(h) + 2, 6, R(h) - 2, ink::CHAR);
    }
}
Draw make_headquarters(Placing& p) {
    Rng r(p.seed);
    House q{};
    q.u = p.u; q.w = p.w; q.y = p.y; q.hall = p.in("hall"); q.n = p.in("storeys"); q.storey = p.in("storey"); q.wing = std::min(p.in("wing"), p.w / 3); q.seed = r.next(); q.deep = p.on == "ground" && p.num("cellar") > 0.5;
    if (q.wing < 60) q.wing = 0;
    const int um = q.u + q.wing, end = q.u + q.w, top = q.y - q.hall - q.n * q.storey;
    if (top < p.lid() + 40) return {};
    q.col = grid_of(um + 14, end - 14, p.in("bay"), p.num("lifts")); q.lift = lift_bay(q.col);
    if (q.wing > 0) for (int i = 0, n = std::max(1, R(q.wing / 64.0)); i <= n; ++i) q.side.push_back(q.u + 10 + (q.wing - 4) * i / n);
    p.top = top;
    p.offer("pier", Up, um, top, end, top, {"main"}, 0, 0, q.col); p.offer("deck", Up, um + 16, top, end - 16, top, {"main"});
    p.offer("face", Right, end, top + 10, end, p.y - 40);
    for (int j = 0; j <= q.n; ++j) p.offer("landing", Right, end, q.y - q.hall - j * q.storey - 40, end, q.y - q.hall - j * q.storey);
    if (q.deep) p.offer("cellar", Down, um, p.y + 9, end, p.y + 9, {}, 0, 0, q.col);
    for (const int c : q.col) p.bears(c, p.y - 40);
    const bool grounded = p.on == "ground";
    return [=](const Kit& k) {
        house(k, q);
        if (grounded) { if (!q.deep) for (const int c : q.col) footing(k, c - 14, q.y + 9, 28, ink::DRESS, ink::DRESS); for (const int c : q.side) footing(k, c - 9, q.y + 9, 18, ink::DRESS, ink::DRESS); }
    };
}

// ---- under it: strongrooms and a goods floor, a hall for dropping things in, the heat store, and a raft on piles
void goods(const Kit& k, const Bay& a, uint64_t seed) {
    Rng r(seed);
    const int f = a.f() - 2;
    back(k, a, ink::BOARD, ink::SOOT, 12, ink::IRON);
    k.p.box(REAR, a.u, f - 14, a.w, 2, ink::HAZARD);
    duct(k, a.u, a.y + 6, a.w, 13, ink::ZINC, 64); k.p.box(REAR, a.u, a.y + 23, a.w, 3, ink::RUBBER);
    for (int u = a.u + 12; u + 40 < a.u + a.w; u += r.in(58, 90)) {
        const int n = r.in(1, 3);
        for (int i = 0; i < n; ++i) k.p.box(REAR, u + i * 2, f - (i + 1) * 15, 34 - i * 4, 14, i % 2 ? ink::SILVER : FROST).box(REAR, u + i * 2, f - i * 15 - 2, 34 - i * 4, 2, ink::TAR).box(REAR, u + i * 2 + 15, f - (i + 1) * 15, 3, 14, r.chance(0.3) ? ink::SIGNAL : ink::ZINC);
        if (r.chance(0.3) && u + 84 < a.u + a.w) k.p.box(REAR, u + 46, f - 14, 20, 10, ink::SIGNAL).box(REAR, u + 48, f - 27, 2, 13, ink::MATTE).box(REAR, u + 60, f - 27, 2, 13, ink::MATTE).box(REAR, u + 47, f - 29, 17, 2, ink::MATTE).box(REAR, u + 42, f - 34, 2, 32, ink::SCORED).box(REAR, u + 32, f - 4, 11, 2, ink::SCORED).disc(REAR, u + 50, f - 3, 3, ink::RUBBER).disc(REAR, u + 62, f - 3, 3, ink::RUBBER);
        k.p.box(REAR, u + 12, a.y + 26, 1, 8, ink::IRON).box(REAR, u + 6, a.y + 34, 13, 3, ENAMEL).box(REAR, u + 10, a.y + 37, 5, 1, ink::LAMP);
    }
}
void strongroom(const Kit& k, const Bay& a, uint64_t seed) {     // left behind by the bank that lent the money
    const int f = a.f() - 2, r = std::min(30, a.h / 2 - 8);
    back(k, a, ink::DEEP, ink::SOOT, 8, ink::IRON);
    for (int u = a.u; u < a.u + a.w; u += 44) k.p.box(REAR, u, a.y, 4, a.h, ink::SOOT);
    const int c = a.u + std::min(a.w / 2, 74), m = f - r - 2;
    k.p.disc(REAR, c, m, r + 7, ink::SCORED).disc(REAR, c, m, r, WELD).ring(REAR, c, m, r, 3, ink::EDGE).ring(REAR, c, m, r * 0.55, 2, ink::BRASS).disc(REAR, c, m, 4, SPUN);
    for (int i = 0; i < 8; ++i) { constexpr std::array<std::pair<double, double>, 8> at{{{1, 0}, {0.707, 0.707}, {0, 1}, {-0.707, 0.707}, {-1, 0}, {-0.707, -0.707}, {0, -1}, {0.707, -0.707}}}; const auto [x, y] = at[static_cast<std::size_t>(i)]; k.p.box(REAR, R(c + x * (r - 7)) - 2, R(m + y * (r - 7)) - 2, 4, 4, ink::EDGE); }
    k.p.box(REAR, c + r + 14, f - 50, 2, 10, ink::BRASS).box(REAR, c + r + 12, f - 54, 6, 4, ink::LIT);
    if (a.w > 180) archive(k, {c + r + 26, a.y, a.u + a.w - c - r - 26, a.h}, seed);
}
void drop_hall(const Kit& k, const Bay& a, int m, uint64_t seed) {      // a tower of rails, a weight on a rope, and a bed of blocks that has been hit many times
    Rng r(seed);
    const int f = a.f();
    k.p.box(REAR, a.u, a.y, a.w, a.h, ink::BOARD).box(REAR, a.u, f - 12, a.w, 12, ink::MATTE).box(REAR, a.u, f - 14, a.w, 2, ink::IRON);
    for (int u = a.u + 12; u < a.u + a.w; u += 40) k.p.box(REAR, u, a.y, 6, a.h - 14, ink::SOOT);
    for (int v = a.y + 20; v < f - 24; v += 11) { k.p.box(REAR, m + 34, v, 5, 1, ink::HAZARD); if (v % 3 == 0) k.p.box(REAR, m - 40, v, 5, 1, ink::SCORED); }
    for (const int e : {-34, 28}) k.p.box(REAR, m + e, a.y, 6, a.h - 12, ink::SCORED).box(REAR, m + e, a.y, 2, a.h - 12, ink::EDGE);
    k.p.box(REAR, m - 38, a.y + 22, 80, 7, ENAMEL).box(REAR, m - 38, a.y + 22, 80, 1, ink::EDGE).box(REAR, m - 1, a.y + 29, 2, 22, ink::RUBBER);
    k.p.poly(REAR, {{m - 20.0, a.y + 52.0}, {m + 20.0, a.y + 52.0}, {m + 26.0, a.y + 62.0}, {m + 26.0, a.y + 86.0}, {m + 12.0, a.y + 98.0}, {m - 12.0, a.y + 98.0}, {m - 26.0, a.y + 86.0}, {m - 26.0, a.y + 62.0}}, WELD).box(REAR, m - 26, a.y + 70, 52, 5, ink::SIGNAL);
    for (int i = 0; i < 4; ++i) for (int u = m - 60 + i * 7; u < m + 58 - i * 7; u += 17) if (r.chance(0.9 - i * 0.14)) k.p.box(REAR, u, f - 24 - i * 10, 16, 9, i % 2 ? ink::SILVER : ink::PINE);
    const int e0 = a.u + 40, e1 = m - 84;
    if (e1 - e0 > 60) {                                  // what earlier drops left, kept and numbered
        k.p.box(REAR, e0, f - 100, 3, 88, ink::SCORED).box(REAR, e1 - 3, f - 100, 3, 88, ink::SCORED);
        for (int i = 0; i < 3; ++i) {
            const int y = f - 16 - i * 30;
            k.p.box(REAR, e0, y, e1 - e0, 3, ink::RUST).box(REAR, e0, y, e1 - e0, 1, ink::EDGE);
            for (int u = e0 + 6; u + 22 < e1; u += r.in(28, 36)) { const double t = r.range(10, 20), l = r.range(-4, 4); k.p.poly(REAR, {{u + 0.0, y + 0.0}, {u + 1.0 + l, y - t}, {u + 17.0 + l, y - t - l * 0.7}, {u + 20.0, y + 0.0}}, i == 1 ? ink::ZINC : WELD).box(REAR, u + 2, y - R(t * 0.5), 16, 2, ink::SIGNAL); }
        }
    }
    // the booth it is watched from
    const int b = a.u + a.w - 74;
    if (b > m + 50) { k.p.box(REAR, b, a.y + 44, 66, 44, ink::PALE).box(REAR, b, a.y + 44, 66, 4, SHEET).box(REAR, b + 5, a.y + 54, 56, 19, ink::MATTE).box(REAR, b + 6, a.y + 55, 54, 17, ink::FLUTE).box(REAR, b + 14, a.y + 57, 12, 2, ink::COOL).box(REAR, b, a.y + 88, 66, 3, ink::SCORED).line(REAR, b + 4, a.y + 91, b + 60, a.y + 116, 3, ink::IRON); flight(k, b + 4, a.y + 92, b + 66, f - 12); }
}
Draw make_deep(Placing& p) {
    const std::vector<int> col = lines_for(p, 14, 130, p.num("lifts"));
    const int y = p.y, a = col.front() - 26, b = col.back() + 26, one = p.in("upper"), two = p.in("hall"), lift = lift_bay(col);
    const double wet = p.num("water") * p.k.land.s.water;
    const uint64_t s = p.seed;
    if (y + one + two > 860) return {};
    p.top = y;
    p.offer("landing", Right, b + 14, y + one - 40, b + 14, y + one, {"goods"});
    return [=](const Kit& k) {
        const int f1 = y + one, f2 = f1 + two;
        if (!k.sees(a - 30, y, b - a + 60, f2 - y + 160)) return;
        const auto C = [&](std::size_t i) { return col[i]; };
        k.p.clear(a, y, b - a, f2 - y).box(REAR, a, y, b - a, f2 - y, ink::SOOT);
        const auto L_ = static_cast<std::size_t>(std::max(0, lift));
        const int la = lift >= 0 ? C(L_) : b, lb = lift >= 0 ? C(L_ + 1) : b;
        strongroom(k, {a, y, la - a, one}, hash(s, 1));
        drop_hall(k, {a, f1 + kSlab, la - a, two - kSlab}, lift > 1 ? (C(L_ / 2) + C(L_ / 2 + 1)) / 2 : lift < 0 ? (C(0) + C(1)) / 2 : (a + la) / 2, hash(s, 4));
        if (lift >= 0) {
            goods(k, {lb, y, b - lb, one}, hash(s, 2));
            const Bay store{lb, f1 + kSlab, b - lb, two - kSlab};
            back(k, store, ink::BOARD, ink::SOOT, 16, ink::IRON);
            for (int u = lb + 40; u < b; u += 62) k.p.box(REAR, u, store.y, 5, store.h, ink::SOOT);
            for (const int v : {10, 24}) pipe_h(k, REAR, lb, store.y + v, b - lb, 8, v == 10 ? ink::OXIDE : ENAMEL, 52);
            for (std::size_t i = L_ + 1; i + 1 < col.size(); ++i) {           // a day of heat, kept in water: the only thing down here that moves by itself once it is let out
                const int u = C(i) + 24, w = C(i + 1) - 24 - u, t = std::min(two * 62 / 100, 124), v = f2 - t;
                if (w < 40) continue;
                k.p.box(PLAY, u - 9, v + 5, 9, 4, ink::SCORED).box(PLAY, u + w, v + 5, 9, 4, ink::SCORED);         // tied to the columns, so a hole in the side stays a hole
                k.p.box(PLAY, u, v, 5, t, ROLL).box(PLAY, u + w - 5, v, 5, t, ROLL).box(PLAY, u, f2 - 5, w, 5, ROLL).box(PLAY, u, v, 2, t, ink::EDGE);
                for (int e = v + 16; e < f2 - 8; e += 26) k.p.box(PLAY, u - 1, e, 7, 3, ink::SCORED).box(PLAY, u + w - 6, e, 7, 3, ink::SCORED);
                k.p.box(REAR, u + 5, v, w - 10, t, ink::MATTE).box(REAR, u + w / 2 - 4, store.y + 30, 8, v - store.y - 24, ENAMEL);
                if (wet > 0.05) k.p.box(PLAY, u + 5, v + 12, w - 10, t - 17, ink::WATER, Wet);
                ladder(k, REAR, u - 14, v - 6, t + 4);
            }
        }
        plate(k, a, la, f1, kSlab + 1, kConcrete); if (lift >= 0) plate(k, lb, b, f1, kSlab + 1, kConcrete);
        for (std::size_t i = 0; i < col.size(); ++i) {
            const bool core = static_cast<int>(i) == lift || static_cast<int>(i) == lift + 1;
            pillar(k, C(i), y, f2, core ? 28 : 32, core ? kDark : kStone);
            if (core) { leaf_in(k, C(i), 28, f1, ENAMEL); leaf_in(k, C(i), 28, f2, ENAMEL); } else k.p.box(PLAY, C(i) - 21, f2 - 12, 42, 12, ink::DRESS);
        }
        if (lift >= 0) { shaft_between(k, la, lb, 28, y, f1, 1); shaft_between(k, la, lb, 28, f1, f1 + two / 2, 1); shaft_between(k, la, lb, 28, f1 + two / 2, f2, 1); }
        k.p.box(PLAY, a - 14, y - 9, 14, f2 - y + 9, SEEP).box(PLAY, b, y - 9, 14, f2 - y + 9, SEEP);
        leaf_in(k, b + 7, 14, f1, ENAMEL);
        k.p.box(PLAY, a - 22, f2, b - a + 44, 28, ink::CONC).box(PLAY, a - 22, f2, b - a + 44, 2, ink::PALE).box(PLAY, a - 22, f2 + 28, b - a + 44, 4, ink::SOOT);
        for (const int c : col) for (const int e : {-15, 5}) k.p.box(PLAY, c + e, f2 + 32, 10, 74, ink::CONC).box(PLAY, c + e, f2 + 32, 2, 74, ink::PALE);
    };
}

// ---- what was bolted on afterwards. Every tenant brought its own machine and its own steel, and nobody took the last one away
Draw make_retrofit(Placing& p) {
    if (p.side == 0) return {};
    const int d = p.side < 0 ? 1 : -1, out = p.in("out"), n = p.in("boxes"), y = p.y, x = p.u;       // d: which way is away from the wall
    struct Box { int y, w, h, kind; };
    std::vector<Box> box;
    Rng r(p.seed);
    int v = y - 20, last = -1, roof = p.lid() + 30;
    for (const auto& f : p.a.sockets) if (f.role == "face" && f.u0 == x && f.y0 <= y && f.y1 >= y) roof = std::max(roof, f.y0 - 10);         // no higher than the wall it hangs on
    for (int i = 0; i < n; ++i) { int kind = r.in(0, 5); if (kind == last) kind = (kind + 1) % 6; const bool large = r.chance(0.35); const int h = kind == 1 || kind == 4 ? r.in(30, 40) : kind == 2 ? (large ? r.in(84, 112) : r.in(50, 66)) : large ? r.in(66, 92) : r.in(34, 46), w = R(out * (large ? r.range(0.86, 1) : r.range(0.42, 0.7))); if (v - h < roof) break; box.push_back({v, w, h, kind}); v -= h + r.in(8, 40); last = kind; }
    if (box.empty() || !p.clear(d > 0 ? x + 2 : x - out - 2, v, out, y - v)) return {};
    p.top = v;
    p.a.taken.push_back({d > 0 ? x + 1 : x - out - 1, v, out, y - v});
    for (const auto& b : box) p.bears(x + d * 6, b.y + 2);
    const uint64_t s = p.seed;
    return [=](const Kit& k) {
        if (!k.sees(d > 0 ? x - 8 : x - out - 20, v - 20, out + 28, y - v + 60)) return;
        const auto put = [&](int q, int a, int t, int w, int h, P ink_) { k.p.box(q, d > 0 ? x + a : x - a - w, t, w, h, ink_); };
        for (std::size_t i = 0; i < box.size(); ++i) {
            const auto& b = box[i];
            const uint64_t g = hash(s, static_cast<int64_t>(i), 0, 3);
            const P steel = g % 3 == 0 ? ink::OXIDE : g % 3 == 1 ? ink::RUST : ENAMEL;
            const int top = b.y - b.h;
            k.p.line(PLAY, x + d * (b.w - 8), b.y + 3, x, b.y + 8 + b.w * 0.5, 5, steel);
            put(PLAY, 0, b.y, b.w, 6, steel); put(PLAY, 0, b.y, b.w, 1, ink::EDGE);
            if (b.kind == 0 || b.kind == 3) {            // a room: a site hut that stayed, or a rented glass box
                const bool hut = b.kind == 0;
                const P skin = hut ? (g >> 8 & 1U) != 0U ? ink::CORR : ink::BONE : FROST;
                put(REAR, 0, top, b.w, b.h, hut ? ink::SOOT : ink::PALE);
                put(PLAY, 0, top, b.w + 3, 3, skin); put(PLAY, b.w - 3, top + 3, 3, b.h - 3, skin);
                put(REAR, 8, top + 10, b.w - 20, b.h - 24, hut ? ink::PANE : FLOAT); put(REAR, 8, top + 10, b.w - 20, 1, ink::EDGE); put(REAR, b.w / 2, top + 10, 1, b.h - 24, ink::EDGE);
                if (g % 4 == 0) { put(REAR, 10, top + 7, 12, 1, ink::LAMP); }
                put(REAR, 5, b.y - 12, b.w / 2, 2, ink::PINE); put(REAR, 7, b.y - 10, 2, 10, ink::MATTE);
            } else if (b.kind == 1 || b.kind == 4) {     // condensers in a rack
                put(PLAY, b.w - 3, top, 3, b.h, steel); put(PLAY, 0, top, b.w, 2, steel);
                for (int a = 5; a + 24 < b.w - 2; a += 27) { put(REAR, a, top + 6, 24, b.h - 8, ink::ZINC); const double c = x + d * (a + 12.0); k.p.disc(REAR, c, top + 6 + (b.h - 8) * 0.42, 9, ink::MATTE).ring(REAR, c, top + 6 + (b.h - 8) * 0.42, 9, 2, SHEET).box(REAR, R(c) - 1, top + b.h - 14, 2, 8, ink::CUPIPE); }
                put(REAR, 0, b.y - 5, b.w - 6, 3, ink::CUPIPE);
            } else if (b.kind == 2) {                    // a tank in straps
                const int w = std::min(b.w - 8, 62);
                put(REAR, 6, top, w, b.h, ROLL); put(REAR, 6, top, 2, b.h, ink::EDGE); put(REAR, 4 + w, top, 2, b.h, ink::MATTE);
                for (const int e : {8, b.h / 2, b.h - 12}) put(PLAY, 0, top + e, w + 8, 3, steel);
                k.p.arc(REAR, x + d * (6 + w / 2.0), top, w / 2.0, 7, 0, ink::EDGE, -1, 0);
                put(REAR, 0, top + b.h * 2 / 3, 8, 5, ink::OXIDE);
            } else {                                     // a duct that comes out, goes round something, and goes back in
                put(REAR, 0, top, b.w - 6, 18, SHEET); put(REAR, b.w - 24, top, 18, b.h, SHEET); put(REAR, 0, b.y - 18, b.w - 6, 18, SHEET);
                for (int a = 10; a < b.w - 26; a += 18) { put(REAR, a, top - 1, 2, 20, ink::MATTE); put(REAR, a, b.y - 19, 2, 20, ink::MATTE); }
                put(REAR, b.w - 25, top + 18, 20, 2, ink::MATTE); put(REAR, b.w - 25, b.y - 20, 20, 2, ink::MATTE); put(PLAY, b.w - 5, b.y - 6, 5, 6, steel);
            }
        }
    };
}
// ---- the corner of the old house that nobody built over: a stone drum, a copper dome, a lantern
Draw make_cupola(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = p.in("height"), drum_ = h * 42 / 100;
    if (p.ceiling(u, u + w, y) > y - h - 30 || w < 70) return {};
    const uint64_t s = p.seed;
    p.top = y - h - 20; p.bears(u + 6, y - 12); p.bears(u + w - 6, y - 12);
    return [=](const Kit& k) {
        if (!k.sees(u - 14, y - h - 50, w + 28, h + 60)) return;
        const double m = u + w / 2.0, r = w / 2.0, e = y - drum_, rise = h - drum_;
        k.p.box(REAR, u + 4, R(e), w - 8, drum_, ink::LIME).arc(REAR, m, e, r - 6, rise - 6, 0, CHARRED, -1, 0);
        const int n = std::max(2, w / 30);
        for (int i = 0; i < n; ++i) { const int c = u + 12 + (w - 24) * (2 * i + 1) / (2 * n); round_window(k, c - 7, y - drum_ + 10, 14, drum_ - 20, hash(s, i) % 3 == 0 ? ink::AMBER : ink::PANE); }
        k.p.box(PLAY, u, R(e), 12, drum_, ink::DRESS).box(PLAY, u + w - 12, R(e), 12, drum_, ink::DRESS).box(PLAY, u - 5, R(e) - 6, w + 10, 9, ink::DRESS).box(PLAY, u - 5, R(e) + 2, w + 10, 1, ink::DEEP);
        k.p.arc(PLAY, m, e - 4, r - 1, rise - 4, 9, ink::VERDI, -1, 0).box(PLAY, R(m) - 13, R(e - rise) - 1, 26, 8, ink::VERDI);
        for (const double q : {-0.62, -0.3, 0.3, 0.62}) k.p.line(REAR, m + q * r, e - 6, m + q * 12, e - rise + 8, 2, ink::VERDI);
        k.p.box(PLAY, R(m) - 11, R(e - rise) - 20, 4, 20, ink::BRONZE).box(PLAY, R(m) + 7, R(e - rise) - 20, 4, 20, ink::BRONZE).box(REAR, R(m) - 7, R(e - rise) - 20, 14, 20, ink::LIT).box(PLAY, R(m) - 14, R(e - rise) - 25, 28, 5, ink::VERDI).box(PLAY, R(m) - 1, R(e - rise) - 46, 2, 21, ink::BRONZE);
    };
}
Draw make_workshops(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = p.in("height"), n = std::max(2, R(w / p.num("bay"))), deep = 26;
    if (p.ceiling(u, u + w, y) > y - h - deep - 6) return {};
    const uint64_t s = p.seed;
    p.top = y - h - deep; p.bears(u + 5, y - 14); p.covers(u + w / 2, y - h / 2);
    return [=](const Kit& k) {
        if (!k.sees(u - 10, y - h - deep - 10, w + 20, h + deep + 90)) return;
        k.p.box(REAR, u, y - h, w, h, ink::KILN).box(REAR, u, y - 12, w, 12, ink::BLUE).box(PLAY, u - 4, y, w + 8, 7, ink::DRESS);
        for (int i = 0; i < n; ++i) {
            const int a = u + w * i / n, b = u + w * (i + 1) / n, m = (a + b) / 2, g = static_cast<int>(hash(s, i) % 5U);
            k.p.poly(REAR, {{a + 0.0, y - h + 0.0}, {a + 0.0, y - h - deep + 0.0}, {b + 0.0, y - h + 0.0}}, ink::KILN).box(REAR, a + 3, y - h - deep + 6, 3, deep - 6, ink::PANE);
            if (g == 0) { k.p.box(REAR, m - 17, y - 44, 34, 44, ink::TAR).box(REAR, m - 1, y - 44, 2, 44, ink::IRON).box(REAR, m - 19, y - 47, 38, 3, ink::BLUE); }
            else { k.p.box(REAR, a + 12, y - h + 8, b - a - 20, h - 30, ink::BLUE).box(REAR, a + 14, y - h + 10, b - a - 24, h - 34, g == 1 ? ink::AMBER : ink::PANE); for (int c = a + 22; c < b - 10; c += 8) k.p.box(REAR, c, y - h + 10, 1, h - 34, ink::IRON); k.p.box(REAR, a + 14, y - h + 10 + (h - 34) / 2, b - a - 24, 1, ink::IRON); }
            k.p.line(PLAY, a, y - h - deep + 2, b, y - h + 2, 4, ink::SLATE).box(PLAY, a, y - h - deep, 3, deep, ink::IRON);
        }
        for (int i = 0; i <= n; ++i) { const int c = std::min(u + w * i / n, u + w - 9); k.p.box(PLAY, c, y - h, 9, h, ink::BRICK).box(PLAY, c, y - h, 9, 3, ink::BLUE).box(PLAY, c - 2, y - 6, 13, 6, ink::BLUE).box(PLAY, c - 2, y + 7, 13, std::clamp(k.rock(c + 4) - y, 14, 60), ink::DRESS); }
        k.p.box(PLAY, u, y - h, w, 4, ink::IRON);
    };
}
// A crane that climbed the lift shaft with the building, and was still up there when the money stopped
Draw make_climber(Placing& p) {
    const int c = p.u + p.w / 2, y = p.y, h = std::min(p.in("height"), p.y - p.lid() - 70), reach = p.in("reach"), d = reach < 0 ? -1 : 1, out = std::abs(reach);
    if (h < 40) return {};
    const uint64_t s = p.seed;
    p.top = y - h - 44; p.bears(c, y - h / 2);
    return [=](const Kit& k) {
        const int top = y - h, back_ = out * 36 / 100;
        if (!k.sees(c - out - 20, top - 60, 2 * out + 40, h + 130)) return;
        const auto put = [&](int q, int a, int v, int w, int t, P ink_) { k.p.box(q, d > 0 ? c + a : c - a - w, v, w, t, ink_); };
        for (const int e : {-10, 7}) k.p.box(PLAY, c + e, top, 3, h, ENAMEL).box(PLAY, c + e, top, 1, h, ink::EDGE);
        for (int v = 0, i = 0; v + 17 <= h; v += 17, ++i) k.p.line(PLAY, i % 2 ? c - 9 : c + 9, y - v - 1, i % 2 ? c + 9 : c - 9, y - v - 18, 2, ENAMEL).box(PLAY, c - 9, y - v - 18, 18, 1, ENAMEL);
        k.p.box(PLAY, c - 14, y - 7, 28, 7, ink::BOARD).box(PLAY, c - 13, top - 6, 26, 7, ink::SCORED);
        put(PLAY, -back_, top - 16, back_ + out, 4, ENAMEL); put(PLAY, -back_, top - 16, back_ + out, 1, ink::EDGE); put(PLAY, -8, top - 13, 16, 7, ink::SCORED);
        for (int a = 14; a < out - 8; a += 16) k.p.line(PLAY, c + d * a, top - 15, c + d * (a + 8), top - 27, 2, ENAMEL).line(PLAY, c + d * (a + 8), top - 27, c + d * (a + 16), top - 15, 2, ENAMEL);
        put(PLAY, 4, top - 30, out - 16, 4, ENAMEL);
        put(PLAY, -5, top - 44, 4, 30, ENAMEL); put(PLAY, 1, top - 44, 4, 30, ENAMEL); put(PLAY, -5, top - 46, 10, 3, ink::SCORED);
        k.p.line(REAR, c, top - 44, c + d * out * 0.7, top - 28, 1, ink::IRON).line(REAR, c, top - 44, c - d * back_, top - 15, 1, ink::IRON);
        put(PLAY, -back_ + 2, top - 13, 24, 22, ink::BOARD); put(PLAY, -back_ + 2, top - 13, 24, 1, ink::PALE);
        put(REAR, 12, top - 13, 20, 20, ink::BONE); put(REAR, 15, top - 10, 14, 10, ink::PANE);
        const int hook = out * static_cast<int>(52 + hash(s, 1) % 34U) / 100, drop = std::min(46, h - 6);
        put(REAR, hook - 5, top - 13, 11, 3, ink::SIGNAL); put(REAR, hook, top - 10, 1, drop, ink::IRON); put(REAR, hook - 16, top - 10 + drop, 33, 3, ink::RUST); put(REAR, hook - 18, top - 7 + drop, 37, 4, ink::SILVER); put(REAR, hook + 1, top - 17, 2, 2, ink::LRED);
        put(REAR, out - 4, top - 19, 3, 3, ink::LRED);
    };
}
// Site cabins that came for a season, stacked where there was room
Draw make_cabins(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, high = p.in("high");
    const uint64_t s = p.seed;
    struct Hut { int u, y, w, h; uint64_t g; };
    std::vector<Hut> hut;
    Rng r(s);
    int top = y;
    for (int a = u + 4; a + 44 < u + w;) {
        const int b = std::min(r.in(48, 82), u + w - 4 - a), n = r.in(1, high), h = r.in(32, 38);
        for (int i = 0, v = y; i < n; ++i) { const int in = i == 0 ? 0 : r.in(0, 12), t = b - in - (i == 0 ? 0 : r.in(0, 8)); const uint64_t g = r.next(); if (p.ceiling(a, a + b, y) > v - h - 6) break; hut.push_back({a + in, v, t, h, g}); v -= h; top = std::min(top, v); }
        a += b + r.in(8, 40);
    }
    if (hut.empty()) return {};
    p.top = top;
    for (const auto& q : hut) p.covers(q.u + q.w / 2, q.y - q.h / 2);
    return [=](const Kit& k) {
        if (!k.sees(u - 10, top - 10, w + 20, y - top + 14)) return;
        for (const auto& q : hut) {
            const P skin = q.g % 4 == 0 ? ink::BONE : q.g % 4 == 1 ? ink::CORR : q.g % 4 == 2 ? ENAMEL : ink::ZINC;
            const int v = q.y - q.h;
            k.p.box(REAR, q.u, v, q.w, q.h, ink::SOOT).box(REAR, q.u + 6, q.y - 13, q.w / 2, 2, ink::PINE).box(REAR, q.u + 8, q.y - 11, 2, 9, ink::IRON).box(REAR, q.u + q.w - 20, v + 9, 12, 12, ink::PANE).box(REAR, q.u + 8, v + 9, q.w / 2 - 6, 11, q.g % 7 == 0 ? ink::LIT : ink::PANE);
            k.p.box(PLAY, q.u, v, q.w, 3, skin).box(PLAY, q.u, v, q.w, 1, ink::EDGE).box(PLAY, q.u, v + 3, 3, q.h - 3, skin).box(PLAY, q.u + q.w - 3, v + 3, 3, q.h - 3, skin).box(PLAY, q.u + 3, q.y - 3, q.w - 6, 3, ink::PINE);
        }
    };
}
Draw make_garden(Placing& p) {                         // earth on a roof: a few long boxes, hedge, and trees that stay small
    const int u = p.u, w = p.w, y = p.y, h = p.in("height");
    const uint64_t s = p.seed;
    p.top = y - h;
    return [=](const Kit& k) {
        if (!k.sees(u - 20, y - h - 20, w + 40, h + 24)) return;
        Rng r(s);
        for (int a = u + 4; a + 40 < u + w;) {
            const int b = std::min(r.in(50, 110), u + w - 4 - a), t = r.in(18, h), at = r.in(14, std::max(15, b - 14));
            const uint64_t g = r.next();
            const bool tall = r.chance(0.7), low = r.chance(0.6);
            if (tall) tree(k.c, REAR, k.x(a + at), y - 6, t * 7 / 10, t, g, BARK, LEAF, ink::MOSS);
            k.p.box(REAR, a, y - 8, b, 8, ink::PALE).box(REAR, a, y - 8, b, 1, ink::EDGE).box(REAR, a + 2, y - 11, b - 4, 3, LEAF);
            if (low) k.p.box(REAR, a + 4, y - 17, b / 3, 7, LEAF).box(REAR, a + 6, y - 19, b / 3 - 5, 2, ink::MOSS);
            a += b + r.in(10, 34);
        }
    };
}
Draw make_ring(Placing& p) {
    const int c = p.u + p.w / 2, y = p.y, h = p.in("height");
    p.top = y - h;
    return [=](const Kit& k) { const double r = (h - 10) / 2.0; k.p.box(PLAY, c - 16, y - 10, 32, 10, ink::DRESS).box(PLAY, c - 20, y - 3, 40, 3, ink::DRESS).ring(PLAY, c, y - 9 - r, r, 7, SPUN); };
}
// ---- the double facade by itself, for any wall that wants a better face
Draw make_curtain(Placing& p) {
    if (p.side == 0) return {};
    const int pitch = p.in("pitch"), x = p.u, foot = p.y;
    int n = p.in("storeys"), roof = p.lid() + 20;
    for (const auto& f : p.a.sockets) if (f.role == "face" && f.u0 == x && f.y0 <= foot && f.y1 >= foot) roof = std::max(roof, f.y0 - 10);
    while (n > 0 && foot - n * pitch < roof) --n;
    if (n < 1 || !p.clear(p.side < 0 ? x + 1 : x - kSkin - 1, foot - n * pitch, kSkin, n * pitch)) return {};
    const int out = -p.side, top = foot - n * pitch;                       // a host on its left has it stand out to the right
    const auto& face = p.word_of("face");
    const P skin = face == "jade" ? JADE : face == "clear" ? FLOAT : face == "ribbed" ? ink::FLUTE : FROST;
    p.top = top;
    p.a.taken.push_back({out > 0 ? x : x - kSkin, top, kSkin, n * pitch});
    for (int i = 1; i <= n; ++i) p.bears(x + out * 2, foot - i * pitch + 4);
    return [=](const Kit& k) { if (k.sees(x - kSkin - 4, top - 4, 2 * kSkin + 8, n * pitch + 8)) for (int i = 1; i <= n; ++i) hung(k, x, out, foot - i * pitch, foot - (i - 1) * pitch, skin, 0); };
}
// ---- a glasshouse, wherever there is a roof to put one on
Draw make_glasshouse(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = p.in("height");
    if (p.ceiling(u, u + w, y) > y - h - 6) return {};
    const uint64_t s = p.seed;
    p.top = y - h; p.covers(u + w / 2, y - h / 2);
    return [=](const Kit& k) {
        if (!k.sees(u - 4, y - h - 10, w + 8, h + 12)) return;
        const double m = u + w / 2.0, r = w / 2.0, rise = std::min(h * 0.55, r);
        const int e = y - h + R(rise);
        k.p.box(REAR, u + 2, e, w - 4, y - e, JADE).arc(REAR, m, e, r - 2, rise - 2, 0, JADE, -1, 0);
        for (int a = u + 16; a < u + w - 8; a += 24) { const double q = (a - m) / r; k.p.box(REAR, a, e - R(rise * std::sqrt(std::max(0.0, 1 - q * q))), 1, y - e + R(rise * std::sqrt(std::max(0.0, 1 - q * q))), FROST); }
        for (int i = 0, n = std::max(1, w / 46); i < n; ++i) { const int c = u + (w * (2 * i + 1)) / (2 * n) + static_cast<int>(hash(s, i) % 9) - 4, t = std::min(h - 12, 34 + static_cast<int>(hash(s, i, 1) % 14)); tree(k.c, REAR, k.x(c), y - 6, 24, t, hash(s, i, 2), BARK, LEAF, ink::MOSS); }
        k.p.box(REAR, u + 4, y - 10, w - 8, 10, ink::PALE).box(REAR, u + 4, y - 11, w - 8, 2, LEAF);
        k.p.arc(PLAY, m, e, r, rise, 4, FROST, -1, 0).box(PLAY, u, e, 4, y - e, FROST).box(PLAY, u + w - 4, e, 4, y - e, FROST).box(PLAY, u - 2, y - 9, 8, 9, ink::PALE).box(PLAY, u + w - 6, y - 9, 8, 9, ink::PALE);
    };
}
} // namespace campus

// ---- the ground: a plot for the tower, a strip beside it for the spine, a sunk yard for deliveries, a square in front
struct Plots { int g, sink, a, b, strip, yard, end, square; };
Plots plots_of(const Site& t) {
    Rng r(hash(t.seed, 0, 0, 320));
    Plots q{};
    const int L = t.len();
    q.g = std::clamp((t.y0 + t.y1) / 2, 430, 500);
    const int plot = std::min(R(given(t, "plot", r.range(860, 900))), L * 46 / 100), strip = 150, yard = std::min(R(given(t, "yard", r.range(230, 330))), L / 5);
    q.a = R((L - plot - strip - yard) * given(t, "lean", r.range(0.44, 0.6)));
    q.b = q.a + plot; q.strip = q.b + strip; q.yard = q.strip; q.end = q.yard + yard;
    q.sink = R(given(t, "sink", 84));
    q.square = std::max(40, q.a - R(given(t, "square", r.range(230, 330))));
    return q;
}
void plan_campus(const Settings&, Site& t) {
    const Plots q = plots_of(t);
    const Lay lay{t, !t.right};
    lay.natural({{0, static_cast<double>(t.top()), 1}, {std::max(24.0, q.square - 300.0), q.g + 0.0, 0.3}, {static_cast<double>(q.end + 60), q.g + 0.0, 0.3}, {static_cast<double>(t.len()), static_cast<double>(t.toe()), 1}});
    lay.cut(std::max(0, q.square - 262), q.yard, q.g); lay.cut(q.yard, q.end, q.g + q.sink);
    t.anchors = {{"main", lay.x((q.a + q.b) / 2), q.g}, {"toe", lay.x((q.yard + q.end) / 2), q.g + q.sink}};
}
// Above the ordinary sky there is only night. A tower that tall needs something to stand against: cloud, lit from the ground.
void overcast(const Kit& k) {
    if (k.land.s.sky < 200) return;
    const int L = k.site.len(), lid = -k.land.s.sky;
    for (int i = 0; i < 34; ++i) {
        Rng r(hash(k.seed, i, 0, 330));
        const double w = r.range(120, 460), h = r.range(6, 22), at = r.u();
        const int cx = R(w + 8 + at * std::max(0.0, L - 2 * w - 16)), cy = lid + 160 + i * (900 - 160) / 34 + r.in(-20, 20);
        const P tone = i % 3 == 0 ? ink::SOOT : ink::IRON;
        // Sample two-row bands at their centres. R(h) can include a last
        // band whose centre is outside the ellipse, where no ink belongs.
        for (int v = 0; v + 1 < h; v += 2) {
            const double q = (v + 1) / h;
            const int half = R(w * std::sqrt(1 - q * q));
            k.p.box(FAR, cx - half, cy - v, 2 * half, 2, tone);
        }
    }
}
void land_campus(const Kit& k, std::vector<Socket>* out) {
    const Plots q = plots_of(k.site);
    overcast(k);
    k.p.box(PLAY, q.square, q.g, q.a - q.square, 5, ink::DRESS).box(PLAY, q.square, q.g + 5, q.a - q.square, 5, campus::AGG).box(PLAY, q.b, q.g, q.yard - q.b, 9, ink::BOARD).box(PLAY, q.b, q.g, q.yard - q.b, 1, ink::PALE);
    for (const int u : {q.yard, q.end - 14}) k.p.box(PLAY, u, q.g, 14, q.sink + 30, campus::SEEP).box(PLAY, u - 1, q.g - 4, 16, 5, ink::PALE);
    k.p.box(PLAY, q.yard + 14, q.g + q.sink, q.end - q.yard - 28, 10, ink::ASPHALT).box(PLAY, q.yard + 14, q.g + q.sink + 10, q.end - q.yard - 28, 5, campus::AGG);
    offer(out, "ground", Up, q.a, q.g, q.b, q.g, {"site"}); offer(out, "ground", Up, q.b + 24, q.g, q.yard, q.g, {"service"});
    offer(out, "ground", Up, q.yard + 18, q.g + q.sink, q.end - 18, q.g + q.sink, {"yard"}, 0, q.sink); offer(out, "ground", Up, q.square + 6, q.g, q.a - 10, q.g, {"square"});
    if (q.square > 170) offer(out, "ground", Up, std::max(14, q.square - 250), q.g, q.square - 16, q.g, {"works"});
    offer(out, "slope", Up, 8, q.g, q.square - 262, q.g, {"near"}); offer(out, "slope", Up, q.end + 10, q.g, k.site.len() - 8, q.g, {"far"});
}
void end_campus(const Kit&) {}
const Planners& campus_planners() {
    static const Planners all{{"storeys", campus::make_storeys}, {"transfer", campus::make_transfer}, {"waist", campus::make_waist}, {"crown", campus::make_crown}, {"riser", campus::make_riser}, {"headquarters", campus::make_headquarters}, {"deep-hall", campus::make_deep}, {"retrofit", campus::make_retrofit}, {"glasshouse", campus::make_glasshouse}, {"cupola", campus::make_cupola}, {"ring", campus::make_ring}, {"curtain", campus::make_curtain}, {"climbing-crane", campus::make_climber}, {"cabins", campus::make_cabins}, {"roof-garden", campus::make_garden}, {"workshops", campus::make_workshops}};
    return all;
}
void add_campus(Catalogue& c) {
    const auto core = [] { return number("lifts", 0.5, 0.5, -1, 1, "Where the lift bay stands across the width, if nothing below decides it. -1: there is none"); };
    add_module(c, "storeys", "Floors on column lines, each a slab that can fall by itself, with rooms, lifts and a skin that only hangs", {"pier", "ground", "deck"}, {"pier", "deck", "face", "landing"}, 120, 900, span(300, 480),
        {number("storeys", 3, 4, 1, 14, "How many"), number("pitch", 96, 112, 60, 180, "Floor to floor"), number("service", 0, 0, 0, 60, "Of that, a storey for pipes inside the ceiling"), number("column", 20, 22, 12, 40, "Width of a column at the lowest floor"), number("bay", 118, 140, 70, 200, "Column to column where nothing below decides it"), core(),
         number("left", 10, 10, 0, 40, "Floor beyond the first column"), number("right", 10, 10, 0, 40, "Floor beyond the last"), choice("face", {"jade", "clear", "ribbed", "sheet", "none", "shell"}, "Its skin. shell: floors and columns, never finished"), choice("frame", {"concrete", "dark", "pale"}, "Tone of its columns"), choice("sides", {"both", "left", "right"}, "Which ends are glazed"),
         number("shut_low", 0, 0, 0, 1, "Share of the left part behind finished facade, at the lowest floor"), number("shut_high", 0, 0, 0, 1, "And at the highest"), choice("program", {"research", "corporate", "tenants", "growing", "works"}, "What the floors are for"),
         number("hall", 0, 0, 0, 14, "The floor from which a wind tunnel takes two. 0: none"), number("glow", 0, 0, 0, 14, "The floor with the growing lamps. 0: none"), number("sealed", 0, 0, 0, 14, "The floor that was welded shut. 0: none")});
    add_module(c, "transfer", "A storey that is all truss: gathers columns, and lets what stands on it reach out past what it stands on", {"pier", "ground", "deck"}, {"pier", "deck", "under", "landing"}, 120, 900, span(300, 480),
        {number("height", 56, 64, 40, 120, "Chord to chord"), number("post", 22, 24, 10, 40, "Width of its posts"), core(), number("left", 0, 0, 0, 200, "How far it reaches out past the first column"), number("right", 0, 0, 0, 200, "And past the last"), number("strut", 100, 110, 0, 240, "How far down the raking strut under a reach comes back to the column")});
    add_module(c, "waist", "A storey without floors, where the frame is left in view, with a lobby and a garden in it", {"pier", "ground", "deck"}, {"pier", "deck", "landing", "cellar"}, 120, 900, span(300, 480),
        {number("height", 138, 160, 60, 320, "Of the gap"), number("column", 26, 28, 14, 48, "Width of its columns"), core(), number("garden", 3, 5, 0, 12, "Trees"), number("lobby", 1, 1, 0, 1, "1: a glass room beside the lifts"), number("cellar", 0, 0, 0, 1, "1: on the ground, it leaves its columns for something below to carry on")});
    add_module(c, "crown", "Cooling towers behind a screen cut at a slant, a mast, a landing pad", {"pier", "deck", "ground"}, {"deck"}, 120, 900, span(300, 480),
        {number("height", 90, 120, 30, 260, "Of the screen at its high end"), number("low", 24, 40, 10, 200, "And at its low end"), choice("screen", {"slats", "frame", "none"}, "frame: it was never clad"), number("mast", 0, 0, 0, 320, "Above the roof"), number("pad", 0, 0, 0, 160, "Reach of the landing pad")});
    add_module(c, "riser", "A concrete shaft with the goods lift, the stairs, every duct, and a bridge to each floor beside it", {"ground", "deck"}, {"face", "deck"}, 90, 170, span(108, 124),
        {number("height", 800, 1000, 160, 1500, "To its roof"), number("stacks", 3, 3, 0, 6, "Flues on top"), number("flue", 90, 130, 0, 240, "Height of the tallest")});
    add_module(c, "headquarters", "An older stone house with one great arched room, built through and built over", {"ground", "deck"}, {"pier", "deck", "face", "landing", "cellar"}, 300, 900, span(560, 640),
        {number("hall", 138, 148, 100, 220, "Height of the great room"), number("storeys", 2, 2, 0, 5, "Floors over it"), number("storey", 58, 62, 50, 100, "Height of one"), number("wing", 120, 150, 0, 260, "Width of the part that was never built over"), number("bay", 116, 130, 80, 180, "Pier to pier"), core(), number("cellar", 1, 1, 0, 1, "1: leaves its piers for something below to carry on")});
    add_module(c, "deep-hall", "Strongrooms, a hall for dropping things in, and the raft it all stands on", {"cellar"}, {"landing"}, 120, 900, span(300, 480),
        {number("upper", 84, 84, 60, 140, "Depth of the first floor down"), number("hall", 176, 196, 100, 300, "Of the hall under it"), number("water", 1, 1, 0, 1, "0: the heat store is drained"), core()});
    add_module(c, "retrofit", "Machines, tanks and huts that later tenants bolted to a wall, one over another, each on its own bracket", {"face"}, {}, 24, 200, span(24, 24), {number("boxes", 3, 5, 1, 9, "How many"), number("out", 92, 124, 40, 160, "How far the widest stands out")});
    add_module(c, "cupola", "A stone drum under a copper dome, with a lantern on it", {"deck", "ground"}, {}, 70, 180, span(86, 110), {number("height", 100, 116, 70, 220, "To the foot of the lantern")});
    add_module(c, "workshops", "A long low brick works under north lights: where the money came from", {"ground"}, {}, 120, 600, span(180, 260), {number("height", 56, 64, 40, 100, "To its gutters"), number("bay", 56, 66, 40, 100, "Pier to pier")});
    add_module(c, "roof-garden", "Long boxes of earth with hedge and small trees", {"deck", "ground", "roof"}, {}, 50, 900, span(120, 300), {number("height", 34, 44, 20, 70, "Of the tallest tree")});
    add_module(c, "cabins", "Site cabins stacked one, two or three high", {"deck", "ground"}, {}, 60, 900, span(120, 260), {number("high", 2, 3, 1, 5, "At most")});
    add_module(c, "climbing-crane", "A crane that went up with the building and stayed", {"deck"}, {}, 30, 60, span(40, 40), {number("height", 80, 120, 40, 260, "To its turntable"), number("reach", 170, 220, -400, 400, "Of its arm: positive towards the low side")});
    add_module(c, "curtain", "A double glass facade hung from a wall, storey by storey, each on one bracket", {"face"}, {}, 24, 60, span(24, 24), {number("storeys", 2, 5, 1, 14, "How many cassettes"), number("pitch", 84, 104, 50, 180, "Height of one"), choice("face", {"clear", "jade", "ribbed", "sheet"}, "Its outer skin")});
    add_module(c, "ring", "A brass ring on a plinth: art bought by the yard", {"ground", "deck"}, {}, 40, 120, span(56, 64), {number("height", 50, 62, 30, 110, "Of the whole")});
    add_module(c, "glasshouse", "A light glass vault with trees in it", {"deck", "ground", "roof"}, {}, 60, 400, span(120, 200), {number("height", 54, 70, 36, 120, "To its crown")});
    add_landform(c, "campus", "City ground prepared for one very tall building", {"main"}, {"ground", "slope"}, 420, 440, 1.5,
        {number("plot", 860, 900, 300, 1100, "Width kept for the tower"), number("yard", 230, 330, 120, 600, "Width of the sunk yard"), number("sink", 84, 84, 20, 160, "How deep it lies"), number("square", 230, 330, 0, 800, "Paved ground in front"), number("lean", 0.44, 0.6, 0, 1, "Where it all lies along the district")});
}
constexpr std::string_view kCampusShipped = R"json({"kinds":{
"tower":{"title":"Research tower","what":"One company's laboratories, built through the roof of its first headquarters","weight":0,"landform":"campus","variants":{
 "stacked":{"title":"Stacked","shape":"main","rules":[
  {"id":"first-house","module":"headquarters","on":"ground","of":"site","take":"fill","set":{"lifts":0.6,"wing":[120,136]}},
  {"id":"cellars","module":"deep-hall","on":"cellar","take":"fill"},
  {"id":"gather","module":"transfer","on":"pier","of":"first-house","share":0.83,"align":"end","set":{"post":[28,30]}},
  {"id":"labs","module":"storeys","on":"pier","of":"gather","set":{"storeys":5,"pitch":[104,106],"service":25,"column":28,"face":"jade","frame":"dark","sides":"left","shut_low":0.35,"shut_high":1,"hall":2,"glow":4,"sealed":1}},
  {"id":"gap","module":"waist","on":"pier","of":"labs","share":0.6,"align":"start"},
  {"id":"reach","module":"transfer","on":"pier","of":"gap","set":{"height":[50,56],"post":18,"left":[116,126],"strut":[100,112]}},
  {"id":"offices","module":"storeys","on":"pier","of":"reach","set":{"storeys":3,"pitch":[78,82],"column":16,"face":"sheet","frame":"pale","program":"corporate","shut_low":1,"shut_high":0.12}},
  {"id":"top","module":"crown","on":"pier","of":"offices","set":{"pad":[80,96],"mast":[180,200]}},
  {"id":"spine","module":"riser","on":"ground","of":"service","take":"fill"},
  {"id":"shoulder","module":"glasshouse","on":"deck","of":"labs","align":"start","width":[150,170],"inset":16},
  {"id":"old-corner","module":"cupola","on":"deck","of":"first-house","align":"start","inset":4,"width":[84,90]},
  {"id":"added","module":"retrofit","on":"face","of":"spine","take":"pack","dense":0.8,"gap":[20,90]},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"},
  {"id":"art","module":"ring","on":"ground","of":"square","align":"middle"},
  {"id":"trees","module":"scrub","on":"ground","of":"square","take":"pack","dense":0.7,"gap":[6,14],"set":{"height":[40,54],"dead":0}},
  {"id":"lights","module":"lamp","on":"ground","of":"square","take":"pack","dense":0.5,"gap":[30,60]},
  {"id":"old-shops","module":"workshops","on":"ground","of":"works","take":"fill"},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[8,50]}]},
 "slab-and-spine":{"title":"Slab and spine","shape":"main","ground":{"plot":[600,640]},"rules":[
  {"id":"stilts","module":"waist","on":"ground","of":"site","align":"end","width":[266,284],"set":{"height":[150,170],"column":30,"lifts":-1,"garden":[1,3],"cellar":1}},
  {"id":"cellars","module":"deep-hall","on":"cellar","take":"fill","set":{"lifts":-1}},
  {"id":"gather","module":"transfer","on":"pier","of":"stilts","set":{"post":26}},
  {"id":"labs","module":"storeys","on":"pier","of":"gather","set":{"storeys":[4,5],"pitch":[104,108],"service":24,"column":26,"face":"jade","frame":"dark","sides":"left","shut_low":0.8,"shut_high":0.25,"hall":[1,3],"glow":[2,4]}},
  {"id":"seam","module":"transfer","on":"pier","of":"labs","set":{"height":[50,54],"post":18}},
  {"id":"offices","module":"storeys","on":"pier","of":"seam","set":{"storeys":[4,5],"pitch":[78,82],"column":18,"face":"clear","frame":"pale","sides":"left","program":"corporate","shut_low":0.6,"shut_high":0.1}},
  {"id":"top","module":"crown","on":"pier","of":"offices","set":{"height":[60,80],"low":[30,40],"pad":[70,90]}},
  {"id":"spine","module":"riser","on":"ground","of":"service","take":"fill","set":{"height":[1120,1220],"stacks":4,"flue":[60,90]}},
  {"id":"first-house","module":"headquarters","on":"ground","of":"site","align":"start","width":[300,310],"set":{"lifts":-1,"wing":0,"storeys":1,"cellar":0}},
  {"id":"old-corner","module":"cupola","on":"deck","of":"first-house","align":"start","inset":10,"width":[84,90]},
  {"id":"added","module":"retrofit","on":"face","of":"spine","take":"pack","dense":0.7,"gap":[30,120]},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"},
  {"id":"trees","module":"scrub","on":"ground","of":"square","take":"pack","dense":0.7,"gap":[6,14],"set":{"height":[40,54],"dead":0}},
  {"id":"lights","module":"lamp","on":"ground","of":"square","take":"pack","dense":0.5,"gap":[30,60]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[8,50]}]},
 "terraces":{"title":"Research terraces","shape":"main","ground":{"plot":[880,960]},"rules":[
  {"id":"hall","module":"storeys","on":"ground","of":"site","take":"fill","set":{"storeys":2,"pitch":[108,114],"service":26,"column":30,"lifts":0.68,"face":"ribbed","sides":"left","program":"works","hall":1}},
  {"id":"gather","module":"transfer","on":"pier","of":"hall","share":0.86,"align":"end"},
  {"id":"first","module":"storeys","on":"pier","of":"gather","set":{"storeys":2,"pitch":[104,108],"service":25,"column":24,"face":"jade","frame":"dark","sides":"left","shut_low":0.55,"shut_high":0.2,"glow":2}},
  {"id":"second","module":"storeys","on":"pier","of":"first","share":0.72,"align":"end","set":{"storeys":2,"pitch":[104,108],"service":25,"column":20,"face":"jade","frame":"dark","sides":"left","shut_low":0.5,"shut_high":0.2}},
  {"id":"third","module":"storeys","on":"pier","of":"second","share":0.6,"align":"end","set":{"storeys":2,"pitch":[80,84],"column":16,"face":"sheet","frame":"pale","program":"corporate","shut_low":0.7,"shut_high":0.1}},
  {"id":"top","module":"crown","on":"pier","of":"third","set":{"height":[70,90],"low":[20,30],"mast":[160,190]}},
  {"id":"spine","module":"riser","on":"ground","of":"service","take":"fill","set":{"height":[860,960]}},
  {"id":"terrace-houses","module":"glasshouse","on":"deck","of":["hall","first","second"],"take":"each","width":[100,170],"align":"middle"},
  {"id":"terrace-trees","module":"roof-garden","on":"deck","of":["hall","first","second"],"take":"fill"},
  {"id":"added","module":"retrofit","on":"face","of":"spine","take":"pack","dense":0.7,"gap":[30,120]},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"},
  {"id":"old-shops","module":"workshops","on":"ground","of":"works","take":"fill"},
  {"id":"trees","module":"scrub","on":"ground","of":"square","take":"pack","dense":0.7,"gap":[6,14],"set":{"height":[40,54],"dead":0}},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[8,50]}]},
 "unfinished":{"title":"Unfinished","extends":"tower/stacked","drop":["top","art","reach","offices","shoulder"],"ground":{"lean":[0.5,0.6]},
  "tune":{"labs":{"set":{"storeys":4,"face":"ribbed","program":"tenants","shut_low":0.7,"shut_high":0,"hall":0,"glow":2,"sealed":3}},"gap":{"share":0.8,"set":{"garden":0,"lobby":0,"height":[118,130]}},"spine":{"set":{"height":[1080,1160],"stacks":1}},"trees":{"dense":0.3}},
  "rules":[
   {"id":"shell","before":"spine","module":"storeys","on":"pier","of":"gap","set":{"storeys":4,"pitch":[80,86],"column":18,"face":"shell"}},
   {"id":"arm","before":"spine","module":"climbing-crane","on":"deck","of":"shell","align":"middle","set":{"height":[70,84],"reach":[-250,-210]}},
   {"id":"camp","before":"growth","module":"cabins","on":"deck","of":["labs"],"take":"fill"},
   {"id":"squat","before":"growth","module":"retrofit","on":"face","of":"labs","without":["glazed"],"take":"one","chance":0.5}]}}}
}})json";
