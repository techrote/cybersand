// Things that stand in the open and give a works its outline.
P leg_paint(const Kit& k) noexcept { return k.s.era == Era::Masonry ? ink::OXIDE : k.s.era == Era::Civic ? ink::VERDI : ink::SIGNAL; }
void lattice(const Kit& k, int q, double u0, double y0, double w0, double u1, double y1, double w1, int bays_, P leg, P web, double t = 3) {        // a tapering braced mast
    k.p.line(q, u0 - w0 / 2, y0, u1 - w1 / 2, y1, t, leg).line(q, u0 + w0 / 2, y0, u1 + w1 / 2, y1, t, leg);
    for (int i = 0; i < bays_; ++i) {
        const double a = static_cast<double>(i) / bays_, b = static_cast<double>(i + 1) / bays_;
        const double ua = mixd(u0, u1, a), ub = mixd(u0, u1, b), ya = mixd(y0, y1, a), yb = mixd(y0, y1, b), wa = mixd(w0, w1, a) / 2, wb = mixd(w0, w1, b) / 2;
        k.p.line(q, ua - wa, ya, ub + wb, yb, 1, web).line(q, ua + wa, ya, ub - wb, yb, 1, web).line(q, ub - wb, yb, ub + wb, yb, 1, web);
    }
}
void sag(const Kit& k, int q, double u0, double y0, double u1, double y1, double drop, P v) {
    double x = u0, y = y0;
    for (int i = 1; i <= 14; ++i) { const double t = i / 14.0, nx = mixd(u0, u1, t), ny = mixd(y0, y1, t) + drop * 4 * t * (1 - t); k.p.line(q, x, y, nx, ny, 1, v); x = nx; y = ny; }
}
void pylon(const Kit& k, int u, int y, int h) {
    const P v = ink::BARE;
    lattice(k, REAR, u, y + 4, 34, u, y - h, 6, 6, v, ink::IRON, 2);
    for (int i = 0; i < 3; ++i) { const int v2 = y - h + 6 + i * 20, w = 30 + (i == 1 ? 10 : 0); k.p.line(REAR, u - w, v2 + 3, u, v2 - 4, 2, v).line(REAR, u + w, v2 + 3, u, v2 - 4, 2, v).box(REAR, u - w, v2 + 4, 2, 6, ink::BLOCK).box(REAR, u + w - 1, v2 + 4, 2, 6, ink::BLOCK); }
    for (const int a : {u - 20, u + 13}) { const int f = std::max(y, k.finished(a + 4)); k.p.box(PLAY, a, y - 2, 8, f - y + 12, k.s.slab); }
}
void wires(const Kit& k, int u0, int y0, int u1, int y1) { for (int i = 0; i < 3; ++i) { const int w = 30 + (i == 1 ? 10 : 0), v = 16 + i * 20; sag(k, REAR, u0 - w, y0 + v, u1 - w, y1 + v, 26, ink::IRON); sag(k, REAR, u0 + w, y0 + v, u1 + w, y1 + v, 26, ink::IRON); } }
// A hopper on legs, loaded from above, with wagons drawn through below.
void bunker(const Kit& k, int u, int y, int w, int h, P fill) {
    const auto& s = k.s;
    const int legs = 40, top = y - h, neck = y - legs, n = std::max(1, w / 54);
    k.p.box(PLAY, u, top, w, h - legs - 20, s.wall).clear(u + 5, top, w - 10, h - legs - 20).box(REAR, u + 5, top, w - 10, h - legs - 20, s.dim);
    k.p.box(PLAY, u + 5, top + h / 5, w - 10, h - legs - 20 - h / 5, fill, Fill);
    for (int i = 0; i < n; ++i) {
        const double a = u + static_cast<double>(w) * i / n, b = u + static_cast<double>(w) * (i + 1) / n, m = (a + b) / 2;
        k.p.poly(PLAY, {{a, neck - 20.0}, {b, neck - 20.0}, {m + 7, neck + 0.0}, {m - 7, neck + 0.0}}, s.metal).poly(PLAY, {{a + 6, neck - 20.0}, {b - 6, neck - 20.0}, {m + 3, neck - 3.0}, {m - 3, neck - 3.0}}, fill, Fill).box(PLAY, R(m) - 8, neck - 2, 16, 4, s.accent);
    }
    for (int i = 0; i <= n; ++i) { const int a = std::clamp(u + w * i / n, u + 3, u + w - 4); k.p.box(PLAY, a - 3, neck - 22, 6, 6, s.frame).box(i == 0 || i == n ? PLAY : REAR, a - 3, neck - 18, 6, legs + 18, s.frame).box(PLAY, a - 6, y - 4, 12, 9, s.plinth); }
    for (int v = top + 14; v < neck - 24; v += 20) k.p.box(PLAY, u - 1, v, 6, 2, s.trim).box(PLAY, u + w - 5, v, 6, 2, s.trim);
    k.p.line(REAR, u + 3, neck - 16, u + w - 3, y - 4, 2, s.brace).line(REAR, u + w - 3, neck - 16, u + 3, y - 4, 2, s.brace);
}
void silo(const Kit& k, int u, int y, int w, int h, P skin, P fill) {
    const auto& s = k.s;
    const int top = y - h;
    k.p.box(PLAY, u, top, w, h, skin).clear(u + 4, top + 5, w - 8, h - 11).box(REAR, u + 4, top + 5, w - 8, h - 11, s.dim);
    for (int a = 0; a < w - 8; ++a) { const double v = (a + 0.5) / (w - 8) * 2 - 1; k.p.box(PLAY, u + 4 + a, top + h / 3 + R(10 * v * v), 1, h - h / 3 - 6 - R(10 * v * v), fill, Fill); }
    for (int v = top + 16; v < y - 6; v += 24) k.p.box(PLAY, u - 2, v, 6, 3, s.trim).box(PLAY, u + w - 4, v, 6, 3, s.trim);
    k.p.arc(PLAY, u + w / 2.0, top + 2, w / 2.0 + 2, 12, 0, s.roof, -1, 0).box(PLAY, u - 3, y - 6, w + 6, 10, s.plinth);
    ladder(k, REAR, u + w - 14, top + 5, h - 11);
}
void conveyor(const Kit& k, double x0, double y0, double x1, double y1) {
    const auto& s = k.s;
    k.p.line(REAR, x0, y0, x1, y1, 21, s.frame).line(REAR, x0, y0 - 1, x1, y1 - 1, 17, s.era == Era::Masonry ? ink::TAR : ink::CORR).line(REAR, x0, y0 - 11, x1, y1 - 11, 3, s.roof).line(REAR, x0, y0 + 9, x1, y1 + 9, 2, s.metal);
    for (int e = 1; e < 9; ++e) { const double v = e / 9.0; k.p.box(REAR, R(mixd(x0, x1, v)) - 3, R(mixd(y0, y1, v)) - 4, 6, 5, ink::LIT); }
    const int n = std::max(1, R(std::abs(x1 - x0) / 110));
    for (int i = 1; i <= n; ++i) { const double v = (i - 0.5) / n; const int u = R(mixd(x0, x1, v)), top = R(mixd(y0, y1, v)) + 10, e = k.finished(u); if (e > top + 8) { lattice(k, REAR, u, e, 24, u, top, 9, std::max(1, (e - top) / 40), s.frame, s.brace); k.p.box(PLAY, u - 15, e - 3, 30, 8, s.plinth); } }
}
void headframe(const Kit& k, int u, int y, int h, int back) {      // back: which way the hoist rope runs
    const auto& s = k.s;
    const P leg = leg_paint(k);
    if (s.era == Era::Concrete) {                                    // the hoist sits on top of a closed tower
        k.p.box(REAR, u - 25, y - h, 50, h, s.wall).box(REAR, u + 9, y - h, 16, h, ink::SOOT).box(REAR, u - 34, y - h - 34, 68, 36, s.wall).box(REAR, u - 36, y - h - 38, 72, 5, s.cap).box(REAR, u - 28, y - h - 24, 56, 13, ink::LIT);
        for (int a = -22; a < 26; a += 12) k.p.box(REAR, u + a, y - h - 24, 2, 13, s.frame);
        for (int v = y - h + 20; v < y - 20; v += 34) k.p.box(REAR, u - 25, v, 50, 1, ink::SOOT).box(REAR, u - 16, v + 8, 8, 14, ink::PANE);
        return;
    }
    lattice(k, REAR, u, y - 4, 50, u, y - h, 15, 5, leg, leg, 5);
    k.p.line(REAR, u + back * 82, y - 6, u + back * 7, y - h + 12, 5, leg).line(REAR, u + back * 48, y - 6, u + back * 6, y - h / 2, 2, leg);
    for (const int e : {-9, 9}) k.p.ring(REAR, u + e, y - h - 8 - (e > 0 ? 7 : 0), 15, 3, s.accent).box(REAR, u + e - 14, y - h - 9 - (e > 0 ? 7 : 0), 28, 1, s.accent).box(REAR, u + e, y - h - 22 - (e > 0 ? 7 : 0), 1, 28, s.accent);
    k.p.box(REAR, u - 13, y - h + 8, 26, 4, leg).line(REAR, u + back * 13, y - h, u + back * 150, y - 34, 1, ink::IRON).box(REAR, u - 1, y - h + 10, 2, h - 14, ink::IRON);
    k.p.poly(REAR, {{u - 31.0, y - h - 27.0}, {u + 0.0, y - h - 46.0}, {u + 31.0, y - h - 27.0}}, s.roof).box(REAR, u - 1, y - h - 62, 2, 17, ink::IRON).box(REAR, u - 2, y - h - 64, 4, 3, ink::LRED);
}
void track(const Kit& k, int u0, int u1, int y) {
    k.p.box(PLAY, u0, y, u1 - u0, 4, ink::COBBLE).box(PLAY, u0, y + 4, u1 - u0, 6, ink::GABION).box(REAR, u0, y - 4, u1 - u0, 2, ink::SCORED);
    for (int u = u0 + 4; u < u1 - 6; u += 10) k.p.box(PLAY, u, y - 1, 6, 1, ink::TAR);
}
void wagons(const Kit& k, int u0, int u1, int y, uint64_t seed) {
    for (int u = u0, i = 0; u + 56 < u1; ++i, u += 62) {
        Rng h(hash(seed, i, 0, 111));
        const P body = h.pick(std::array<P, 4>{ink::OXIDE, ink::RUST, ink::NAVY, ink::BARE});
        const bool gone = h.chance(0.25), box = h.chance(0.3);
        if (gone) continue;
        if (box) k.p.box(REAR, u, y - 46, 54, 34, body).box(REAR, u - 1, y - 48, 56, 3, ink::EDGE).box(REAR, u + 18, y - 42, 18, 28, ink::MATTE);
        else { k.p.poly(REAR, {{u + 0.0, y - 36.0}, {u + 54.0, y - 36.0}, {u + 48.0, y - 14.0}, {u + 6.0, y - 14.0}}, body).box(REAR, u - 1, y - 38, 56, 3, ink::EDGE); for (int d = 10; d < 50; d += 13) k.p.box(REAR, u + d, y - 35, 2, 20, ink::IRON); }
        k.p.box(REAR, u + 2, y - 14, 50, 4, ink::IRON);
        for (const int d : {13, 41}) k.p.disc(REAR, u + d, y - 9, 6, ink::BARE).disc(REAR, u + d, y - 9, 2, ink::EDGE);
    }
}
// The seam between land and works: fields give way to walls, sheds and a track before anything large begins.
void fringe(const Kit& k, int u0, int u1, uint64_t seed, int low = 44, int high = 96) {
    for (int u = u0; u < u1; u += 29) {
        Rng h(hash(seed, u, 0, 112));
        const int kind = h.in(0, 9), y = k.natural(u);
        if (!gentle(k.land, k.x(u)) || std::abs(k.finished(u) - y) > 2) continue;
        const P tips = h.chance(0.8) ? ink::MOSS : ink::MOSSF;
        const bool green = k.site.family == Family::Wild ? kind < 5 : kind < 2;
        if (green) tree(k.c, REAR, k.x(u), y + 2, low, high, h.next(), ink::CHAR, ink::MOSSD, tips);
        else if (kind == 2) k.p.line(REAR, u + 8, y + 3, u + 11, y - 34, 3, ink::CHAR).line(REAR, u + 10, y - 18, u + 20, y - 36, 2, ink::CHAR).line(REAR, u + 10, y - 24, u + 2, y - 38, 1, ink::CHAR);        // a tree the smoke killed
        else if (kind == 3) for (int a = 0; a < 29; ++a) { const int f = k.natural(u + a); k.p.box(REAR, u + a, y - 19, 1, 7, a % 14 < 2 ? ink::MATTE : ink::PIPE); if (a % 14 == 0) k.p.box(REAR, u + a, y - 12, 3, std::max(2, f - y + 14), ink::IRON); }                                      // a main on stools
        else if (kind == 4) for (int j = 0; j < 4; ++j) { const int d = h.in(8, 15), a = h.in(0, 16); const bool rust = h.chance(0.6); k.p.box(PLAY, u + a, k.natural(u + a + d / 2) - d + 3, d, d, rust ? ink::RUST : ink::MATTE, Fill); }                                                   // scrap
        else if (kind == 5) for (int a = 0; a < 27; ++a) k.p.box(PLAY, u + a, k.natural(u + a) - 8 + static_cast<int>(hash(seed, u + a / 3, 1, 113) % 3), 1, 10, a % 4 ? ink::COBBLE : ink::MOSSCOB);        // dry stone wall
        else if (kind == 6 && u + 60 < u1 && std::abs(k.natural(u + 46) - y) < 9) {
            const int f = std::max(y, k.natural(u + 46));
            k.p.box(PLAY, u, f - 28, 46, 30, ink::SILVER).clear(u + 4, f - 25, 38, 25).box(REAR, u + 4, f - 25, 38, 25, ink::TAR).poly(PLAY, {{u - 5.0, f - 28.0}, {u + 23.0, f - 45.0}, {u + 51.0, f - 28.0}}, k.s.roof).box(PLAY, u + 14, f - 23, 16, 23, 0).box(REAR, u + 32, f - 18, 7, 8, ink::LIT).box(PLAY, u - 1, f, 48, 6, ink::COBBLE);
        } else if (kind == 7) for (int a = 0; a < 28; a += 9) k.p.box(REAR, u + a, k.natural(u + a) - 15, 2, 17, ink::OAK).box(REAR, u + a, k.natural(u + a) - 12, 9, 1, ink::SILVER).box(REAR, u + a, k.natural(u + a) - 6, 9, 1, ink::SILVER);
    }
}
void heap(const Kit& k, int u0, int u1, int h, uint64_t seed, P body, P spill) {       // tipped from the top, at the slope it takes by itself
    const double m = (u0 + u1) / 2.0, half = (u1 - u0) / 2.0;
    for (int u = u0; u < u1; ++u) {
        const double v = 1 - std::abs(u + 0.5 - m) / half;
        const int f = k.finished(u), top = f - R(h * std::min(1.0, v * 1.12) + noise1(seed, u, 13, 114) * 3 * v);
        for (int y = top; y < f + 3; ++y) k.p.box(PLAY, u, y, 1, 1, noise2(seed, u + (y - f) * (u < m ? 0.9 : -0.9), y, 9, 40, 115) > 0.25 ? spill : body, Fill);
        k.p.box(REAR, u, top + 2, 1, std::max(0, f - top - 2), behind(body));
    }
}
// A bank that is lived in. The wall that holds the ground back has rooms behind it; its cross walls are what it leans on.
void casemates(const Kit& k, int face, int dir, int floor, int height, int deep, uint64_t seed) {        // dir: which way the rooms run into the ground
    const auto& s = k.s;
    Rng r(seed);
    const int u = dir > 0 ? face : face - deep, t = s.era == Era::Masonry ? 9 : 6;
    if (!k.sees(u - 140, floor - height - 40, deep + 280, height + 100)) return;
    const int top = floor - height + 7;
    k.p.box(PLAY, u, top - 7, deep, height + 14, s.hold);
    const int n = std::max(1, deep / 74);
    for (int i = 0; i < n; ++i) {
        const int a = u + t + (deep - 2 * t) * i / n, e = u + t + (deep - 2 * t) * (i + 1) / n - (i + 1 < n ? t : 0), w = e - a;
        const Room use = small_use(r);
        k.p.clear(a, top, w, floor - top);
        room(k, a, top, w, floor - top, use, r.next(), nullptr);
        if (s.era == Era::Masonry) for (int c = a; c < e; ++c) { const double v = (c + 0.5 - (a + e) / 2.0) / (w / 2.0); k.p.box(PLAY, c, top, 1, R(13 * (1 - std::sqrt(std::max(0.0, 1 - v * v)))), ink::BRICK); }
        if (i + 1 < n) leaf(k, e, t, floor);
    }
    // The face: a doorway or a window in the wall's own thickness, and a drip course over it.
    const int f = dir > 0 ? u : u + deep - t;
    k.p.box(PLAY, f, floor - 32, t, 32, ink::PANE).box(PLAY, f, floor - 17, t, 2, s.trim).box(REAR, f, floor - 32, t, 32, ink::LIT).box(PLAY, f - 3, floor - 36, t + 6, 4, s.trim).box(PLAY, u, floor, deep, 2, s.lip).box(PLAY, u, floor + 2, deep, 6, s.slab);
    const int back = dir > 0 ? u + deep : u;                                                              // drained behind, tied into the ground
    k.p.box(PLAY, dir > 0 ? back : back - 6, top - 4, 6, height + 8, ink::GABION);
    if (height > 40) k.p.line(PLAY, back, floor - 20, back + dir * 74, floor + 6, 2, ink::SCORED).line(PLAY, back + dir * 40, floor - 6, back + dir * 74, floor + 6, 6, s.slab);
}
void vaults(const Kit& k, int u, int y, int w, int h, int bay) {                                   // a roofed cistern: piers, arches, and more of them behind
    const auto& s = k.s;
    const int n = std::max(2, w / bay);
    const P brick = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::LIME : ink::CONC, dark = s.era == Era::Masonry ? ink::KILN : ink::SOOT;
    k.p.clear(u, y, w, h).box(REAR, u, y, w, h, ink::BASALT);
    for (int i = 0; i < n * 2; ++i) { const double a = u + w * (i + 0.5) / (n * 2.0), b = w / (n * 2.0); k.p.box(REAR, R(a - b / 2) - 2, y, 5, h, dark).arc(REAR, a, y + b * 0.62, b / 2 + 2, b * 0.52, 5, dark, -1, 0); }
    for (int i = 0; i < n; ++i) {
        const double a = u + static_cast<double>(w) * i / n, b = u + static_cast<double>(w) * (i + 1) / n, m = (a + b) / 2, rx = (b - a) / 2;
        for (int v = R(a); v < R(b); ++v) { const double q = (v + 0.5 - m) / rx; k.p.box(PLAY, v, y - 1, 1, 1 + R(16 * (1 - std::sqrt(std::max(0.0, 1 - q * q)))), brick); }
        if (i > 0) k.p.box(PLAY, R(a) - 3, y, 7, h, brick).box(PLAY, R(a) - 5, y + 14, 11, 3, s.trim).box(PLAY, R(a) - 6, y + h - 5, 13, 5, s.plinth);
    }
}
void pour(const Kit& k, int u0, int u1, int level, int bottom) {                                  // level water between two walls, down to the floor named
    if (k.land.s.water <= 0) return;
    k.c.each(PLAY, k.p.flip ? k.p.ox - u1 : k.p.ox + u0, level, u1 - u0, bottom - level, [](int, int, P& v, std::uint8_t& tag) { if (tag == Air) { v = ink::WATER; tag = Wet; } });
}
void portal_crane(const Kit& k, int u, int y, int reach, int dir, uint64_t seed) {
    Rng r(seed);
    const P leg = r.chance(0.5) ? ink::NAVY : leg_paint(k);
    const int h = r.in(96, 140);
    lattice(k, REAR, u - 24, y - 4, 10, u - 12, y - h, 8, 5, leg, leg);
    lattice(k, REAR, u + 24, y - 4, 10, u + 12, y - h, 8, 5, leg, leg);
    k.p.box(REAR, u - 30, y - 10, 14, 7, ink::IRON).box(REAR, u + 17, y - 10, 14, 7, ink::IRON).box(REAR, u - 25, y - 46, 50, 5, leg);
    k.p.box(REAR, u - 20, y - h - 6, 40, 7, leg).box(REAR, u - 15 - dir * 8, y - h - 30, 30, 24, leg).box(REAR, dir > 0 ? u + 2 : u - 14, y - h - 26, 12, 11, ink::LIT).box(REAR, u - dir * 34 - 9, y - h - 26, 18, 18, ink::SOOT);
    const int tip = u + dir * reach, ty = y - h - 54;
    k.p.line(REAR, u + dir * 6, y - h - 22, tip, ty, 4, leg).line(REAR, u, y - h - 62, tip, ty, 1, ink::IRON).line(REAR, u, y - h - 28, u, y - h - 62, 4, leg).line(REAR, u, y - h - 62, u - dir * 34, y - h - 24, 1, ink::IRON);
    const int drop = r.in(60, 150);
    k.p.box(REAR, tip, ty, 1, drop, ink::IRON).box(REAR, tip - 3, ty + drop, 7, 5, ink::SIGNAL);
    if (r.chance(0.6)) k.p.box(REAR, tip - 13, ty + drop + 9, 27, 14, ink::OAK).frame(REAR, tip - 13, ty + drop + 9, 27, 14, 1, ink::TAR);
}
// A ship cut lengthwise: plates, frames, decks, an engine low and aft. Built like a building that has to float.
void ship(const Kit& k, int u, int keel, int len, int depth, int dir, int type, uint64_t seed) {
    if (!k.sees(u - 140, keel - depth - 230, len + 280, depth + 260)) return;
    Rng r(seed);
    const P hull = r.pick(std::array<P, 3>{ink::OXIDE, ink::NAVY, ink::MATTE});
    const int deck_y = keel - depth;
    const auto w0 = [&](int y) { const double v = static_cast<double>(y - deck_y) / depth; return dir > 0 ? R(30 * v * v) : R(52 * v * v * v); };         // stern
    const auto w1 = [&](int y) { const double v = static_cast<double>(y - deck_y) / depth; return dir > 0 ? R(52 * v * v * v) : R(30 * v * v); };         // bow
    for (int y = deck_y - 8; y < keel; ++y) {
        const int yy = std::max(y, deck_y), a = u + w0(yy), e = u + len - w1(yy), t = y > keel - 10 ? 9 : 4;
        k.p.box(PLAY, a, y, e - a, 1, y > keel - 7 ? hull : 0).box(PLAY, a, y, t, 1, y > keel - depth / 3 ? ink::OXIDE : hull).box(PLAY, e - t, y, t, 1, y > keel - depth / 3 ? ink::OXIDE : hull);
        if (y >= deck_y) k.p.box(REAR, a + t, y, e - a - 2 * t, 1, fmod_(y - deck_y, 15) == 0 ? ink::IRON : ink::MATTE);
    }
    const int mid = deck_y + depth / 2, in0 = u + 24, in1 = u + len - 44;
    k.p.box(PLAY, u + w0(deck_y) + 1, deck_y, len - w0(deck_y) - w1(deck_y) - 2, 4, ink::EDGE).box(PLAY, u + w0(mid) + 1, mid, len - w0(mid) - w1(mid) - 2, 4, ink::PLATE);
    const int n = std::max(3, len / 78);
    for (int i = 0; i < n; ++i) {
        const int a = in0 + (in1 - in0) * i / n, w = in0 + (in1 - in0) * (i + 1) / n - a;
        if (i > 0) k.p.box(PLAY, a - 2, deck_y + 4, 4, i % 2 ? depth - 10 : mid - deck_y - 3, ink::PLATE);      // to the keel, or to the deck below
        const Room above = r.pick(std::array<Room, 4>{Room::Store, Room::Office, Room::Pipes, Room::Canteen});
        fit_out(k, a, deck_y + 4, w, mid - deck_y - 4, above, r.next());
        fit_out(k, a, mid + 4, w, keel - 7 - mid - 4, i == (dir > 0 ? 1 : n - 2) ? Room::Boilers : i == (dir > 0 ? 0 : n - 1) ? Room::Engine : Room::Store, r.next());
        if (i % 2 == 1) k.p.clear(a + w / 3, deck_y, w / 3, 4);                                         // hatch
    }
    // Above deck no two are alike: a tramp with its house amidships or aft, a tall ship, a tanker that is mostly pipe.
    (void)r.next();
    const int by = deck_y + 1;
    const auto along = [&](double v) { return dir > 0 ? u + R(len * v) : u + len - R(len * v); };
    if (type < 3) {
        const double at = type == 0 ? 0.24 : type == 1 ? 0.52 : 0.16;
        const int decks = r.in(2, 4), w = r.in(58, 88), bu = along(at) - w / 2;
        const P paint = r.chance(0.5) ? ink::RUST : ink::BONE;
        k.p.box(PLAY, bu - 4, deck_y, w + 8, 4, ink::EDGE);                                             // no hatch under a house
        for (int i = 0; i < decks; ++i) {
            const int a = bu + i * 7, e = w - i * 15, v = by - 23 * (i + 1);
            if (e < 22) break;
            k.p.box(PLAY, a - 3, v, e + 6, 3, ink::EDGE).box(REAR, a + 3, v + 3, e - 6, 20, paint).box(PLAY, a, v + 3, 3, 20, paint).box(PLAY, a + e - 3, v + 3, 3, 20, paint);
            for (int q = 8; q < e - 10; q += 11) k.p.box(REAR, a + q, v + 8, 6, 7, i + 1 == decks ? ink::LIT : ink::PANE);
        }
        const int top = by - 23 * decks, funnels = type == 1 ? r.in(1, 3) : 1;
        for (int i = 0; i < funnels; ++i) { const int c = along(at + (i - (funnels - 1) / 2.0) * 0.12 + (funnels == 1 ? 0.02 : 0)), y0 = funnels == 1 ? top + 12 : by; k.p.poly(REAR, {{c - 13.0, y0 + 0.0}, {c - 10.0, top - 40.0}, {c + 10.0, top - 40.0}, {c + 13.0, y0 + 0.0}}, hull).box(REAR, c - 10, top - 33, 21, 8, ink::SIGNAL); }
    }
    if (type == 3) for (const double v : {0.22, 0.5, 0.76}) {                                               // three masts, square yards
        const int c = along(v), t = v == 0.5 ? 190 : 160;
        k.p.box(REAR, c, by - t, 4, t + 10, ink::OAK);
        for (int i = 0; i < 4; ++i) { const int w = 62 - i * 11, y = by - 34 - i * (t - 40) / 4; k.p.box(REAR, c - w / 2, y, w, 3, ink::OAK).box(REAR, c - w / 2 + 2, y + 3, w - 4, 5, ink::BONE); }
        k.p.line(REAR, c, by - t + 4, along(v + 0.16), by, 1, ink::IRON).line(REAR, c, by - t + 4, along(v - 0.13), by, 1, ink::IRON);
    } else if (type == 2) { pipe_h(k, REAR, std::min(along(0.34), along(0.92)), by - 16, R(len * 0.58), 6, ink::OXIDE, 30); for (int i = 0; i < 4; ++i) valve(k, REAR, along(0.42 + i * 0.13), by - 22, 5); }
    else for (const double v : {type == 0 ? 0.5 : 0.24, 0.78}) { const int c = along(v); k.p.box(REAR, c, by - 110, 3, 112, ink::OAK).line(REAR, c, by - 20, c + 42, by - 76, 2, ink::OAK).line(REAR, c, by - 20, c - 42, by - 76, 2, ink::OAK).line(REAR, c, by - 108, c + 42, by - 76, 1, ink::IRON).line(REAR, c, by - 108, c - 42, by - 76, 1, ink::IRON); }
}
