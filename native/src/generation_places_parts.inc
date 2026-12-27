// Construction vocabulary. Each part is drawn as something that was built: it has a load path, joints, an edge
// and a back. Play carries what is solid; Rear carries the room behind it, so a broken wall opens onto a place.
struct Style {
    P wall, plinth, trim, cap;          // facade and its dressings
    P back, dado, dim;                  // rear wall of a room, its lower band, its shadow
    P slab, lip, frame, brace;          // floors and skeleton
    P roof, ridge, metal, accent, lamp;
    P hold, hold_cap;                   // what retains earth
    Era era;
};
Style style_of(Family f, Era e, uint64_t seed) {
    using namespace ink;
    Style s{};
    switch (e) {
    case Era::Masonry: s = {BRICK, DRESS, DRESS, DRESS, KILN, GLAZE, IRON, SOOT, DRESS, IRON, TAR, SLATE, LEAD, COPPER, BRASS, LAMP, COBBLE, DRESS, e}; break;
    case Era::Civic: s = {LIME, DRESS, VERDI, VERDI, SOOT, TILE, NAVY, CONC, PALE, BRONZE, IRON, VERDI, BRASS, BRONZE, BRASS, LAMP, PALE, DRESS, e}; break;
    case Era::Concrete: s = {BOARD, SOOT, PALE, PALE, SOOT, NAVY, MATTE, CONC, PALE, OXIDE, MATTE, ZINC, EDGE, SCORED, SIGNAL, WHITE, BOARD, PALE, e}; break;
    }
    const bool alt = (hash(seed, 1, 0, 90) & 1U) != 0;
    if (f == Family::Hillside) {
        if (e == Era::Masonry) { s.wall = alt ? RED : BRICK; s.back = TAR; s.dado = KILN; s.frame = TAR; s.brace = OAK; s.roof = alt ? CORR : SLATE; s.accent = OXIDE; s.metal = BARE; }
        if (e == Era::Civic) { s.wall = PALE; s.trim = BRONZE; s.cap = BRONZE; s.back = NAVY; s.dado = GLAZE; s.roof = VERDI; }
        if (e == Era::Concrete) { s.wall = alt ? CORR : BOARD; s.trim = OXIDE; s.dado = MATTE; s.metal = RUST; }
    }
    if (f == Family::Buried) {
        if (e == Era::Masonry) { s.back = KILN; s.dado = alt ? TILE : GLAZE; s.wall = LIME; s.metal = LEAD; }
        if (e == Era::Civic) { s.wall = TILE; s.back = alt ? GLAZE : SOOT; s.dado = TILE; s.trim = BRASS; }
        if (e == Era::Concrete) { s.back = SOOT; s.dado = alt ? BONE : NAVY; s.metal = SCORED; }
    }
    if (f == Family::Waterworks && e == Era::Concrete) { s.dado = alt ? GLAZE : NAVY; s.metal = COPPER; }
    return s;
}

struct Kit {                            // one district's hand: where it draws, on what ground, in which manner
    const Land& land;
    const Site& site;
    Canvas& c;
    Pen p;
    Style s;
    uint64_t seed;
    Kit(const Land& l, const Site& t, Canvas& canvas, bool flip) : land(l), site(t), c(canvas),
        p{&canvas, flip ? t.x1 : t.x0, flip}, s(style_of(t.family, t.era, t.seed)), seed(t.seed) {}
    [[nodiscard]] Rng rng(int a, int b = 0) const noexcept { return Rng(hash(seed, a, b, 91)); }
    [[nodiscard]] int x(int u) const noexcept { return p.flip ? p.ox - 1 - u : p.ox + u; }
    [[nodiscard]] int natural(int u) const noexcept { return land.natural(x(u)); }
    [[nodiscard]] int finished(int u) const noexcept { return land.finished(x(u)); }
    [[nodiscard]] int rock(int u) const noexcept { return land.rock(x(u)); }
    [[nodiscard]] double wear() const noexcept { return land.s.wear; }
    // The same hand in another period: what was added later, or what the works grew around.
    [[nodiscard]] Kit in_era(uint64_t h, double share) const {
        Kit other(*this);
        if (unit(hash(h, 0, 0, 97)) < share) {
            const int e = weighted(land.s.eras, hash(h, 1, 0, 97), static_cast<int>(s.era));
            other.s = style_of(site.family, static_cast<Era>(e), h);
        } else other.s = style_of(site.family, s.era, h);
        return other;
    }
    [[nodiscard]] bool sees(int u, int y, int w, int h) const noexcept { return c.sees(p.flip ? p.ox - u - w : p.ox + u, y, w, h); }
};

// ---- light
void pendant(const Kit& k, int u, int y, int drop) {
    k.p.box(REAR, u, y, 1, drop, ink::IRON).box(REAR, u - 4, y + drop, 9, 2, k.s.metal).box(REAR, u - 1, y + drop + 2, 3, 1, k.s.lamp);
}
void tube_light(const Kit& k, int u, int y, int w) { k.p.box(REAR, u, y, w, 2, ink::MATTE).box(REAR, u + w / 2 - 3, y + 2, 6, 1, k.s.era == Era::Concrete ? ink::WHITE : ink::LAMP); }
void lamp_post(const Kit& k, int u, int y, int h) {
    k.p.box(REAR, u - 1, y - h, 2, h, ink::IRON).box(REAR, u - 2, y - 5, 4, 5, ink::MATTE).box(REAR, u - 5, y - h - 2, 10, 2, k.s.metal).box(REAR, u - 4, y - h, 8, 2, k.s.lamp);
}
// ---- pipes, on the rear layer unless they carry something across the open
void pipe_h(const Kit& k, int q, int u, int y, int w, int t, P body, int every = 34) {
    k.p.box(q, u, y, w, t, body).box(q, u, y, w, std::max(1, t / 4), body == ink::COPPER ? ink::BRASS : ink::EDGE).box(q, u, y + t - 1, w, 1, ink::IRON);
    for (int i = every / 2; i < w - 3; i += every) k.p.box(q, u + i, y - 1, 3, t + 2, ink::MATTE).box(q, u + i, y - 1, 1, t + 2, ink::SCORED);
}
void pipe_v(const Kit& k, int q, int u, int y, int h, int t, P body, int every = 30) {
    k.p.box(q, u, y, t, h, body).box(q, u, y, std::max(1, t / 4), h, body == ink::COPPER ? ink::BRASS : ink::EDGE).box(q, u + t - 1, y, 1, h, ink::IRON);
    for (int i = every / 2; i < h - 3; i += every) k.p.box(q, u - 1, y + i, t + 2, 3, ink::MATTE).box(q, u - 1, y + i, t + 2, 1, ink::SCORED);
}
void valve(const Kit& k, int q, int cx, int cy, int r) { k.p.ring(q, cx, cy, r, 2, k.s.accent).box(q, cx - r, cy - 1, 2 * r, 1, k.s.accent).box(q, cx - 1, cy - r, 1, 2 * r, k.s.accent).box(q, cx - 1, cy - 1, 2, 2, ink::EDGE); }
void ladder(const Kit& k, int q, int u, int y, int h) {
    k.p.box(q, u, y, 1, h, ink::SCORED).box(q, u + 7, y, 1, h, ink::SCORED);
    for (int i = 3; i < h; i += 5) k.p.box(q, u + 1, y + i, 6, 1, ink::SCORED);
}
void rail(const Kit& k, int q, int u, int y, int w, int h = 11) {
    const P v = k.s.era == Era::Masonry ? ink::IRON : k.s.era == Era::Civic ? ink::BRONZE : ink::SIGNAL;
    k.p.box(q, u, y - h, w, 1, v).box(q, u, y - h / 2, w, 1, v);
    for (int i = 0; i < w; i += 14) k.p.box(q, u + i, y - h, 1, h, v);
    k.p.box(q, u + w - 1, y - h, 1, h, v);
}
void stair(const Kit& k, int u0, int y0, int u1, int y1) {      // one flight on the rear layer, from the top (u0,y0) down
    const int n = std::max(1, (y1 - y0) / 4), dir = u1 > u0 ? 1 : -1;
    for (int i = 0; i < n; ++i) {
        const int a = u0 + (u1 - u0) * i / n, b = u0 + (u1 - u0) * (i + 1) / n, y = y0 + (y1 - y0) * i / n, w = std::abs(b - a);
        k.p.box(REAR, dir > 0 ? a : b, y, w, 2, k.s.lip).box(REAR, dir > 0 ? a : b, y + 2, w, 5, k.s.frame);
        if (i % 3 == 0) k.p.box(REAR, dir > 0 ? a : b, y - 10, 1, 10, k.s.accent);
    }
    k.p.line(REAR, u0, y0 - 10, u1, y1 - 10, 1, k.s.accent);
}
void truss(const Kit& k, int q, int u, int y, int w, int h, int bay, P chord, P web) {
    const int n = std::max(1, w / bay);
    for (int i = 0; i < n; ++i) {
        const double a = u + static_cast<double>(w) * i / n, b = u + static_cast<double>(w) * (i + 1) / n;
        k.p.line(q, a, i % 2 ? y + 2 : y + h - 2, b, i % 2 ? y + h - 2 : y + 2, 2, web).box(q, R(a), y, 2, h, web);
    }
    k.p.box(q, u, y, w, 3, chord).box(q, u, y + h - 3, w, 3, chord).box(q, u + w - 2, y, 2, h, web);
}

// ---- what stands in a room, seen against its rear wall. Every prop stands on `y`.
void motor(const Kit& k, int u, int y, P body) {
    k.p.box(REAR, u, y - 4, 44, 4, ink::DRESS).box(REAR, u + 2, y - 18, 20, 14, body).box(REAR, u + 2, y - 18, 20, 2, ink::EDGE);
    for (int i = 5; i < 20; i += 4) k.p.box(REAR, u + i, y - 14, 1, 8, ink::MATTE);
    k.p.box(REAR, u + 22, y - 12, 6, 3, ink::EDGE).disc(REAR, u + 35, y - 13, 9, k.s.metal).ring(REAR, u + 35, y - 13, 9, 2, ink::IRON).disc(REAR, u + 35, y - 13, 3, ink::EDGE);
}
void beam_engine(const Kit& k, int u, int y, int h) {            // vertical compound engine, taller than a storey
    const int w = 74;
    k.p.box(REAR, u, y - 6, w, 6, ink::DRESS);
    for (int i = 0; i < 3; ++i) {
        const int a = u + 6 + i * 23, r = 6 + i * 2;
        k.p.box(REAR, a + 7 - r / 2, y - h + 10, r + 4, 18, i == 1 ? ink::OXIDE : k.s.wall).box(REAR, a + 5 - r / 2, y - h + 8, r + 8, 3, ink::BRASS).box(REAR, a + 5 - r / 2, y - h + 27, r + 8, 3, ink::BRASS);
        k.p.box(REAR, a + 8, y - h + 30, 2, h - 56, ink::EDGE).line(REAR, a, y - 7, a + 5, y - h + 30, 3, ink::IRON).line(REAR, a + 18, y - 7, a + 13, y - h + 30, 3, ink::IRON);
        k.p.line(REAR, a + 9, y - 28, a + 14, y - 13, 2, ink::EDGE);
    }
    k.p.box(REAR, u + 4, y - 14, w - 8, 3, ink::EDGE).ring(REAR, u + w + 8, y - 22, 21, 4, ink::OXIDE).box(REAR, u + w - 13, y - 23, 42, 2, ink::OXIDE).box(REAR, u + w + 7, y - 43, 2, 42, ink::OXIDE);
    k.p.box(REAR, u, y - h / 2, w, 3, ink::GRATE);
    rail(k, REAR, u, y - h / 2, w, 9);
}
void boiler(const Kit& k, int u, int y) {
    k.p.box(REAR, u + 4, y - 8, 52, 8, ink::KILN).arc(REAR, u + 30, y - 23, 30, 16, 0, ink::MATTE).arc(REAR, u + 30, y - 23, 30, 16, 3, ink::IRON);
    for (int i = 10; i < 54; i += 11) k.p.box(REAR, u + i, y - 37, 2, 28, ink::BARE);
    k.p.box(REAR, u + 9, y - 22, 10, 9, ink::IRON).box(REAR, u + 11, y - 19, 6, 4, ink::LAMP).box(REAR, u + 42, y - 48, 7, 12, ink::RUST).disc(REAR, u + 27, y - 30, 3, ink::BRASS);
}
void turbine(const Kit& k, int u, int y) {
    k.p.box(REAR, u, y - 5, 66, 5, ink::DRESS).arc(REAR, u + 20, y - 5, 18, 23, 0, ink::BAND, -1, 0).arc(REAR, u + 20, y - 5, 18, 23, 2, k.s.accent, -1, 0);
    k.p.arc(REAR, u + 47, y - 5, 15, 17, 0, k.s.metal, -1, 0).box(REAR, u + 33, y - 15, 6, 4, ink::EDGE).box(REAR, u + 8, y - 12, 24, 1, ink::MATTE).box(REAR, u + 42, y - 9, 10, 2, ink::LGREEN);
}
void cabinets(const Kit& k, int u, int y, int n, uint64_t h) {
    Rng r(h);
    const P body = r.chance(0.35) ? ink::BONE : r.chance(0.5) ? ink::NAVY : ink::MATTE;
    for (int i = 0; i < n; ++i) {
        const int a = u + i * 13;
        k.p.box(REAR, a, y - 30, 12, 30, body).box(REAR, a, y - 30, 12, 2, ink::EDGE).box(REAR, a + 11, y - 28, 1, 28, ink::IRON).box(REAR, a + 2, y - 26, 8, 6, ink::MATTE);
        k.p.box(REAR, a + 3, y - 24, 2, 2, r.chance(0.6) ? ink::LGREEN : ink::LRED).box(REAR, a + 7, y - 24, 2, 2, ink::LAMBER);
        for (int q = 0; q < 3; ++q) k.p.box(REAR, a + 2, y - 15 + q * 3, 8, 1, ink::MATTE);
    }
}
void vat(const Kit& k, int u, int y, int w, int h, P body) {
    k.p.box(REAR, u + 2, y - 5, 4, 5, ink::IRON).box(REAR, u + w - 6, y - 5, 4, 5, ink::IRON).box(REAR, u, y - h, w, h - 5, body).box(REAR, u + 1, y - h, 3, h - 5, ink::EDGE).box(REAR, u + w - 3, y - h, 3, h - 5, ink::IRON);
    k.p.arc(REAR, u + w / 2.0, y - h, w / 2.0, 6, 0, body, -1, 0);
    for (int i = 8; i < h - 8; i += 13) k.p.box(REAR, u - 1, y - h + i, w + 2, 2, ink::BARE);
    k.p.box(REAR, u + w / 2 - 1, y - h + 10, 2, h - 24, ink::FLUTE);
}
void crates(const Kit& k, int u, int y, int w, uint64_t h) {
    Rng r(h);
    for (int a = 0; a < w - 12;) {
        const int cw = r.in(12, 20), n = r.in(1, 3);
        for (int i = 0; i < n; ++i) k.p.box(REAR, a + u + i, y - (i + 1) * 13, cw - i * 3, 13, i % 2 ? ink::SILVER : ink::OAK).frame(REAR, a + u + i, y - (i + 1) * 13, cw - i * 3, 13, 1, ink::TAR);
        a += cw + r.in(2, 12);
    }
}
void shelf(const Kit& k, int u, int y, int w, int h, uint64_t seed) {
    Rng r(seed);
    k.p.box(REAR, u, y - h, 2, h, ink::TAR).box(REAR, u + w - 2, y - h, 2, h, ink::TAR);
    for (int q = y - h; q < y - 6; q += 13) {
        k.p.box(REAR, u, q + 12, w, 2, ink::TAR);
        for (int a = u + 3; a < u + w - 6;) { const int t = r.in(3, 7), g = r.in(5, 10); if (r.chance(0.8)) k.p.box(REAR, a, q + 12 - g, t, g, r.pick(std::array<P, 6>{ink::COPPER, ink::BONE, ink::OXIDE, ink::GLAZE, ink::BRASS, ink::NAVY})); a += t + 1; }
    }
}
void bench(const Kit& k, int u, int y, int w) {
    k.p.box(REAR, u, y - 14, w, 3, ink::OAK).box(REAR, u + 2, y - 11, 3, 11, ink::TAR).box(REAR, u + w - 5, y - 11, 3, 11, ink::TAR).box(REAR, u + 6, y - 19, 7, 5, ink::OXIDE).box(REAR, u + w / 2, y - 22, 1, 8, ink::IRON).box(REAR, u + w / 2 - 3, y - 23, 7, 2, k.s.metal).box(REAR, u + w / 2 - 2, y - 21, 5, 1, k.s.lamp);
}
void gantry(const Kit& k, int u, int y, int w, int at) {         // travelling crane under a hall roof
    k.p.box(REAR, u, y, w, 5, ink::MATTE).box(REAR, u, y, w, 1, ink::EDGE).box(REAR, u + at - 9, y - 4, 18, 9, k.s.accent).box(REAR, u + at - 1, y + 5, 1, 24, ink::IRON).box(REAR, u + at + 2, y + 5, 1, 24, ink::IRON).box(REAR, u + at - 3, y + 29, 8, 5, ink::SIGNAL);
}
enum class Room : std::uint8_t { Pumps, Engine, Boilers, Turbine, Switch, Vats, Store, Work, Pipes, Office, Stair, Train, Bare };

// ---- a window in the facade (Play, seen from outside) or in a rear wall (looking out)
void window(const Kit& k, int q, int u, int y, int w, int h, P glass) {
    const auto& s = k.s;
    if (s.era == Era::Masonry) {
        const int rise = std::min(h / 3, w / 2);
        if (q == PLAY) k.p.box(q, u - 2, y + rise - 1, w + 4, h - rise + 1, s.trim).arc(q, u + w / 2.0, y + rise, w / 2.0 + 2, rise + 2, 0, s.trim, -1, 0);
        k.p.box(q, u, y + rise, w, h - rise, glass).arc(q, u + w / 2.0, y + rise, w / 2.0, rise, 0, glass, -1, 0);
        for (int a = 5; a < w - 2; a += 6) k.p.box(q, u + a, y + rise / 2, 1, h - rise / 2, s.frame);
        for (int b = rise; b < h - 2; b += 8) k.p.box(q, u, y + b, w, 1, s.frame);
        if (q == PLAY) k.p.box(q, u - 3, y + h, w + 6, 2, s.trim).box(q, u + w / 2 - 1, y - 3, 3, 4, s.trim);
    } else if (s.era == Era::Civic) {
        if (q == PLAY) k.p.box(q, u - 2, y - 3, w + 4, h + 5, s.trim);
        k.p.box(q, u, y, w, h, glass);
        for (int a = 4; a < w - 2; a += 5) k.p.box(q, u + a, y, 1, h, s.frame);
        k.p.box(q, u, y + h / 3, w, 2, s.frame);
    } else {
        if (q == PLAY) k.p.box(q, u - 1, y - 2, w + 2, h + 4, s.trim);
        k.p.box(q, u, y, w, h, glass);
        for (int a = 11; a < w - 3; a += 12) k.p.box(q, u + a, y, 2, h, s.frame);
        k.p.box(q, u, y + h - 5, w, 1, s.frame);
    }
}
// The space behind a cut: rear wall with its dado, light and what the room is for. y is the ceiling, h to the floor.
void fit_out(const Kit& k, int u, int y, int w, int h, Room kind, uint64_t seed);
void room(const Kit& k, int u, int y, int w, int h, Room kind, uint64_t seed, bool daylight) {
    if (!k.sees(u - 56, y - 8, w + 112, h + 16) || w < 6 || h < 8) return;           // wheels, crates and coaches may reach past a room
    Rng r(seed);
    const auto& s = k.s;
    const int f = y + h, dado = std::min(16, h / 3);
    k.p.box(REAR, u, y, w, h, s.back).box(REAR, u, y, w, 3, s.dim).box(REAR, u, f - dado, w, dado, s.dado).box(REAR, u, f - dado - 2, w, 2, s.lip == s.dado ? s.frame : s.trim).box(REAR, u, f - 2, w, 2, ink::IRON);
    for (int a = u + 40; a < u + w - 12; a += 64) k.p.box(REAR, a, y + 3, 4, h - 5, s.frame).box(REAR, a - 2, y + 3, 8, 3, s.frame);   // wall posts
    const bool tall = h > 72;
    if (daylight && (tall || kind == Room::Office || kind == Room::Work || kind == Room::Store)) {
        const int ww = s.era == Era::Concrete ? 34 : tall ? 20 : 14, wh = tall ? h * 5 / 9 : std::max(12, h - dado - 16), step = s.era == Era::Concrete ? 46 : tall ? 36 : 28;
        for (int a = u + 8 + (w - 16) % step / 2; a + ww < u + w - 4; a += step) window(k, REAR, a, y + 8, ww, wh, r.chance(0.2) ? ink::LIT : ink::PANE);
    }
    if (tall) gantry(k, u, y + 9, w, r.in(w / 4, w * 3 / 4));
    // A long hall is laid out in stretches: machines, then somewhere to stand, switch, mend or climb.
    constexpr std::array<Room, 6> between{Room::Switch, Room::Work, Room::Pipes, Room::Store, Room::Office, Room::Vats};
    for (int a = u, i = 0; a < u + w; ++i) {
        const int left = u + w - a, part = left < 250 || kind == Room::Train ? left : std::min(left - 90, i % 2 ? r.in(70, 120) : r.in(120, 220));
        const Room use = i % 2 ? r.pick(between) : i % 4 == 2 && kind != Room::Bare ? static_cast<Room>((static_cast<int>(kind) + 1) % 6) : kind;
        fit_out(k, a, y, part, h, kind == Room::Bare || kind == Room::Train ? kind : use, r.next());
        if (a + part < u + w && !tall) k.p.box(REAR, a + part - 2, y + 3, 4, h - 5, s.dim);
        a += part;
    }
    if (kind != Room::Stair) for (int a = u + 22; a < u + w - 8; a += tall ? 58 : 46) { if (s.era == Era::Concrete) tube_light(k, a - 8, y + 4, 18); else pendant(k, a, y + 3, tall ? 20 : 7); }
}
void fit_out(const Kit& k, int u, int y, int w, int h, Room kind, uint64_t seed) {
    Rng r(seed);
    const auto& s = k.s;
    const int f = y + h;
    const bool tall = h > 72;
    const auto along = [&](int width, int gap, auto draw) { const int n = std::max(1, (w - 6 + gap) / (width + gap)); if (w < width + 6) return; int a = u + (w - (n * (width + gap) - gap)) / 2; for (int i = 0; i < n; ++i, a += width + gap) draw(a, i); };
    switch (kind) {
    case Room::Pumps: along(46, 12, [&](int a, int i) { motor(k, a, f - 2, i % 2 ? ink::NAVY : ink::OXIDE); pipe_v(k, REAR, a + 33, y + 6, h - 30, 6, s.metal); valve(k, REAR, a + 36, f - 34, 5); }); break;
    case Room::Engine: if (tall && w >= 114) along(108, 18, [&](int a, int) { beam_engine(k, a, f - 2, std::min(h - 34, 104)); }); else if (tall && w >= 74) { turbine(k, u + (w - 66) / 2, f - 2); pipe_v(k, REAR, u + w / 2 + 20, y + 6, h - 30, 8, s.metal); valve(k, REAR, u + w / 2 + 24, f - 44, 7); } else along(46, 14, [&](int a, int) { motor(k, a, f - 2, ink::OXIDE); }); break;
    case Room::Boilers: along(62, 8, [&](int a, int) { boiler(k, a, f - 2); }); break;
    case Room::Turbine: along(68, 14, [&](int a, int) { turbine(k, a, f - 2); }); break;
    case Room::Switch: { const int n = std::max(1, (w - 16) / 13); cabinets(k, u + (w - n * 13) / 2, f - 2, n, r.next()); k.p.box(REAR, u + 3, y + 5, w - 6, 4, ink::CABLE).box(REAR, u + 3, y + 9, w - 6, 1, ink::IRON); break; }
    case Room::Vats: { const int big = r.in(24, 38), tallest = std::min(h - 14, r.in(34, 70)); along(big, 9, [&](int a, int i) { vat(k, a, f - 2, big, tallest - (i * 7) % 12, i % 3 == 1 ? ink::GLAZE : s.metal); }); } pipe_h(k, REAR, u, y + 5, w, 4, ink::COPPER); break;
    case Room::Store: crates(k, u + 5, f - 2, w - 10, r.next()); break;
    case Room::Work: along(44, 10, [&](int a, int i) { if (i % 2) shelf(k, a, f - 2, 40, std::min(39, h - 10), r.next()); else bench(k, a, f - 2, 44); }); break;
    case Room::Pipes: for (int i = 0; i < 3 && 8 + i * 11 < h - 8; ++i) pipe_h(k, REAR, u, y + 6 + i * 11, w, 5 + i % 2 * 2, i == 1 ? ink::OXIDE : i == 2 ? ink::COPPER : s.metal, 34 + i * 9); along(12, 60, [&](int a, int) { valve(k, REAR, a + 6, y + 9, 6); }); break;
    case Room::Office: along(34, 12, [&](int a, int i) { if (i % 2) shelf(k, a, f - 2, 30, std::min(26, h - 12), r.next()); else bench(k, a, f - 2, 34); }); break;
    case Room::Stair: { int a = y, side = 0; while (a < f - 6) { const int b = std::min(f, a + 23); stair(k, side ? u + w - 6 : u + 6, a, side ? u + 6 : u + w - 6, b); a = b; side ^= 1; } break; }
    case Room::Train: {                                                            // a platform, and what stops at it
        k.p.box(REAR, u, f - 12, w, 12, s.lip).box(REAR, u, f - 12, w, 1, ink::HAZARD).box(REAR, u, f - 3, w, 1, ink::SCORED);
        const P coach = r.pick(std::array<P, 3>{ink::OXIDE, ink::BAND, ink::NAVY});
        for (int a = u + r.in(4, 30), i = 0; a + 96 < u + w && i < 3; a += 100, ++i) {
            k.p.box(REAR, a, f - 46, 96, 34, coach).box(REAR, a, f - 48, 96, 3, ink::EDGE).box(REAR, a, f - 20, 96, 2, ink::BONE).box(REAR, a + 95, f - 40, 5, 24, ink::RUBBER);
            for (int e = 6; e < 88; e += 15) if (e == 36 || e == 66) k.p.box(REAR, a + e, f - 42, 12, 30, ink::MATTE).box(REAR, a + e + 2, f - 39, 8, 12, ink::LIT); else k.p.box(REAR, a + e, f - 40, 11, 13, ink::LIT);
            for (const int e : {12, 26, 66, 80}) k.p.disc(REAR, a + e, f - 7, 5, ink::BARE);
        }
        break;
    }
    case Room::Bare: break;
    }
}

// ---- what meets the ground
// A footing goes down until it finds rock and is keyed into it. Long ones become piles under a cap.
void footing(const Kit& k, int u, int y, int w, P body, P pad) {
    const int rock = k.rock(u + w / 2) + 5, depth = rock - y;
    if (depth <= 0) { k.p.box(PLAY, u - 3, y, w + 6, 8, pad); return; }
    if (depth < 74) { k.p.box(PLAY, u, y, w, depth, body).box(PLAY, u - 4, rock - 7, w + 8, 7, pad).box(PLAY, u - 1, y, w + 2, 4, pad); return; }
    k.p.box(PLAY, u - 6, y, w + 12, 7, pad);
    for (const int a : {u - 4, u + w / 2 - 1, u + w + 1}) k.p.box(PLAY, a, y + 7, 3, depth, body).box(PLAY, a - 1, y + 7 + depth, 5, 5, pad);
}
// Holds the ground on its uphill side (smaller u). The face stands at u; everything behind it is there for the earth:
// a drained gravel back, weep holes, and past a certain height anchors grouted into rock.
void retaining(const Kit& k, int u, int top, int bottom, uint64_t seed) {
    const int h = bottom - top;
    if (h < 8) return;
    const auto& s = k.s;
    Rng r(seed);
    const int crest = s.era == Era::Masonry ? 10 : 7, foot = crest + (s.era == Era::Masonry ? h * 26 / 100 : h * 12 / 100), toe = s.era == Era::Masonry ? 3 : 9;
    const double b0 = u - crest, b1 = u - foot;
    k.p.poly(PLAY, {{b0 - 9, top + 6.0}, {b0, top + 6.0}, {b1, bottom + 2.0}, {b1 - 7, bottom + 2.0}}, ink::GABION);
    if (h > 58) for (int y = top + 24; y < bottom - 16; y += 38) {                        // anchors
        const double reach = std::min(150.0, 54.0 + h * 0.55), ex = u - foot - reach, ey = y + reach * 0.34;
        k.p.line(PLAY, u, y, ex, ey, 2, ink::SCORED).line(PLAY, u - foot - reach * 0.55, y + (foot + reach * 0.55) * reach * 0.34 / (reach + foot), ex, ey, 6, s.slab);
    }
    k.p.poly(PLAY, {{b0, static_cast<double>(top)}, {static_cast<double>(u), static_cast<double>(top)}, {static_cast<double>(u), bottom + 9.0}, {b1, bottom + 9.0}}, s.hold);
    k.p.box(PLAY, u - foot - 3, bottom + 4, foot + toe + 3, 9, s.era == Era::Masonry ? ink::DRESS : s.slab);
    if (s.era != Era::Masonry) for (int y = top + 30; y < bottom; y += 34) k.p.box(PLAY, u - 2, y, 2, 1, ink::IRON);             // day joints
    for (int y = top + 16; y < bottom - 5; y += 19) {
        k.p.box(PLAY, u - 5, y, 5, 2, ink::PIPE);
        if (r.chance(0.3 + k.wear() * 0.6)) { const int run = r.in(5, 14); k.p.box(PLAY, u - 2, y + 2, 2, run, r.chance(0.5) ? ink::MOSSD : ink::RUST); }
    }
    if (h > 58) for (int y = top + 24; y < bottom - 16; y += 38) k.p.box(PLAY, u - 1, y - 5, 4, 10, ink::IRON).box(PLAY, u + 3, y - 2, 2, 4, s.accent);
    k.p.box(PLAY, u - crest - 2, top - 4, crest + 5, 4, s.hold_cap).stain(PLAY, u - foot, top, foot, h / 2, {s.hold}, s.era == Era::Masonry ? ink::MOSSCOB : ink::SOOT, k.wear() * 0.45, seed, 9, 26);
}

// Open water between two points, on a bed of stones. Bare earth under water is soon a slide, so the lining follows the
// bank: a column needs as much of it as its neighbours stand above or below it. Returns once the shore is reached.
void lake(const Kit& k, int u0, int u1, int level) {
    if (k.land.s.water <= 0) return;
    const int dir = u1 > u0 ? 1 : -1;
    for (int u = u0; u != u1; u += dir) {
        const int bed = k.finished(u), side = std::max(std::abs(bed - k.finished(u - 1)), std::abs(bed - k.finished(u + 1)));
        if (bed <= level) { if (std::abs(u - u0) > 60) { k.p.box(PLAY, u, bed, 1, 9, ink::FACET, Ground).box(PLAY, u + dir, k.finished(u + dir), 1, 6, ink::FACET, Ground); break; } continue; }
        k.p.box(PLAY, u, level, 1, bed - level, ink::WATER, Wet).box(PLAY, u, bed, 1, side + 5, (u / 7 + bed / 3) % 5 == 0 ? ink::DEEP : ink::FACET, Ground);
    }
}

// ---- buildings
enum class Roof : std::uint8_t { Flat, Gable, Saw, Shed, Barrel, Lantern };
struct Block {
    int u, w, floor, storeys, height;           // ground-floor level and storey height
    Roof roof = Roof::Flat;
    int bay = 40;
    double clad_a = 0, clad_b = 0;              // share of the length that keeps its facade
    std::array<Room, 8> rooms{};                // by storey
    int hall = 0;                               // this many lowest storeys form one tall room
    bool footings = true;
    int rise = 0;                               // fall of a shed roof
    int cellars = 0;
};
int block_top(const Block& b) { return b.floor - b.storeys * b.height; }

void roof(const Kit& k, const Block& b, uint64_t seed) {
    const int top = block_top(b), u = b.u - 3, w = b.w + 6;
    const auto& s = k.s;
    Rng r(seed);
    switch (b.roof) {
    case Roof::Gable: case Roof::Lantern: {
        const double h = std::min(54.0, b.w * 0.24), m = b.u + b.w / 2.0;
        k.p.poly(REAR, {{b.u + 0.0, top + 0.0}, {m, top - h}, {b.u + b.w + 0.0, top + 0.0}}, s.back);
        for (int a = b.u + 18; a < b.u + b.w - 8; a += 26) k.p.line(REAR, a, top - 3, m, top - h + 4, 2, s.frame);
        k.p.box(REAR, b.u, top - 4, b.w, 3, s.frame);
        k.p.line(PLAY, u, top, m, top - h, 7, s.roof).line(PLAY, m, top - h, u + w, top, 7, s.roof).box(PLAY, R(m) - 5, R(top - h) - 5, 10, 5, s.ridge);
        k.p.box(PLAY, u - 2, top - 3, 9, 5, s.trim).box(PLAY, u + w - 7, top - 3, 9, 5, s.trim);
        if (b.roof == Roof::Lantern) {
            const int lw = std::max(24, b.w / 4), l = R(m) - lw / 2, y = R(top - h * (1 - static_cast<double>(lw) / b.w)) - 14;
            k.p.box(PLAY, l, y, 3, 18, s.frame).box(PLAY, l + lw - 3, y, 3, 18, s.frame).box(REAR, l + 3, y, lw - 6, 18, ink::LIT);
            for (int a = l + 8; a < l + lw - 5; a += 7) k.p.box(REAR, a, y, 1, 18, s.frame);
            k.p.line(PLAY, l - 5, y + 1, m, y - 10, 4, s.roof).line(PLAY, m, y - 10, l + lw + 5, y + 1, 4, s.roof).box(PLAY, R(m) - 1, y - 24, 2, 13, s.accent);
        }
        break;
    }
    case Roof::Saw: {
        const int n = std::max(2, b.w / 52);
        for (int i = 0; i < n; ++i) {
            const double a = b.u + static_cast<double>(b.w) * i / n, e = b.u + static_cast<double>(b.w) * (i + 1) / n;
            k.p.poly(REAR, {{a, top + 0.0}, {a, top - 26.0}, {e, top + 0.0}}, s.back).box(REAR, R(a), top - 24, 4, 22, ink::LIT);
            k.p.box(PLAY, R(a), top - 27, 3, 27, s.frame).line(PLAY, a, top - 27, e, top - 1, 5, s.roof);
            k.p.line(REAR, a + 4, top - 3, (a + e) / 2, top - 14, 2, s.frame);
        }
        k.p.box(PLAY, u, top - 2, w, 4, s.trim);
        break;
    }
    case Roof::Shed: {
        const double fall = b.rise;
        k.p.poly(REAR, {{b.u + 0.0, top + 0.0}, {b.u + 0.0, top - fall}, {b.u + b.w + 0.0, top + 0.0}}, s.back).box(REAR, b.u, top - 4, b.w, 3, s.frame);
        for (int a = b.u + 22; a < b.u + b.w - 10; a += 30) k.p.line(REAR, a, top - 2, a - 14, top - fall * (1 - (a - 14.0 - b.u) / b.w) + 5, 2, s.brace);
        k.p.box(PLAY, b.u, R(top - fall), 6, R(fall), s.wall).line(PLAY, u - 2, top - fall - 2, u + w + 5, top - 1, 6, s.roof).box(PLAY, u + w - 1, top - 3, 8, 3, s.trim);
        break;
    }
    case Roof::Barrel: {
        const double h = std::min(46.0, b.w * 0.22), m = b.u + b.w / 2.0;
        k.p.arc(REAR, m, top, b.w / 2.0, h, 0, s.back, -1, 0).arc(PLAY, m, top, b.w / 2.0 + 4, h + 6, 7, s.roof, -1, 0);
        for (int a = b.u + 14; a < b.u + b.w - 8; a += 24) k.p.box(REAR, a, top - R(h * 0.6), 9, R(h * 0.4), ink::AMBER);
        k.p.box(REAR, b.u, top - 4, b.w, 3, s.frame).box(PLAY, u - 2, top - 4, 9, 6, s.trim).box(PLAY, u + w - 7, top - 4, 9, 6, s.trim);
        break;
    }
    case Roof::Flat: {
        k.p.box(PLAY, u, top - 5, w, 6, s.slab).box(PLAY, u, top - 7, w, 2, s.roof).box(PLAY, u, top - 14, 5, 9, s.wall).box(PLAY, u + w - 5, top - 14, 5, 9, s.wall).box(PLAY, u - 1, top - 16, 7, 2, s.cap).box(PLAY, u + w - 6, top - 16, 7, 2, s.cap);
        for (int a = b.u + 14; a < b.u + b.w - 40;) {                                          // plant on the roof
            const int kind = r.in(0, 3);
            if (kind == 0) { k.p.box(REAR, a, top - 26, 30, 19, s.metal).box(REAR, a, top - 27, 30, 2, ink::EDGE); for (int q = 3; q < 28; q += 5) k.p.box(REAR, a + q, top - 22, 2, 12, ink::MATTE); }
            else if (kind == 1) { k.p.box(REAR, a + 8, top - 34, 5, 28, s.metal).arc(REAR, a + 10.5, top - 34, 7, 5, 0, ink::EDGE, -1, 0); }
            else if (kind == 2) { k.p.box(REAR, a + 3, top - 17, 2, 10, ink::IRON).box(REAR, a + 27, top - 17, 2, 10, ink::IRON).box(REAR, a, top - 40, 32, 24, s.era == Era::Masonry ? ink::TAR : ink::RUST).box(REAR, a - 1, top - 33, 34, 2, ink::IRON).box(REAR, a - 1, top - 23, 34, 2, ink::IRON).poly(REAR, {{a - 2.0, top - 40.0}, {a + 16.0, top - 49.0}, {a + 34.0, top - 40.0}}, s.roof); }
            else rail(k, REAR, a, top - 7, 34, 10);
            a += r.in(44, 86);
        }
        break;
    }
    }
}
// Street face over part of the frame: plinth, piers, courses, windows, cornice. How far it reaches differs from storey to
// storey, so what is left open steps like a real demolition or an unfinished build, and its edge is toothed like real bonding.
void door_leaf(const Kit& k, int a, int bw, int floor) {
    const auto& s = k.s;
    k.p.box(PLAY, a + bw / 2 - 11, floor - 32, 22, 32, s.trim).box(PLAY, a + bw / 2 - 8, floor - 29, 16, 29, s.era == Era::Masonry ? ink::FLAKE : s.metal).box(PLAY, a + bw / 2 - 1, floor - 27, 1, 27, ink::IRON).box(PLAY, a + bw / 2 - 14, floor - 35, 28, 3, s.cap);
}
void facade(const Kit& k, const Block& b, uint64_t seed) {
    const int n = std::max(1, b.w / b.bay), bw = b.w / n;
    int i0 = R(b.clad_a * n), i1 = R(b.clad_b * n);
    if (i0 >= i1) return;
    const auto& s = k.s;
    const int top = block_top(b);
    if (!k.sees(b.u - 16, top - 16, b.w + 32, b.storeys * b.height + 32)) return;
    Rng r(seed);
    const bool whole = i0 == 0 && i1 == n;
    const P aged = s.wall == ink::BRICK || s.wall == ink::RED ? ink::KILN : s.wall == ink::CORR ? ink::RUST : s.wall == ink::BOARD ? ink::SOOT : ink::CONC;
    for (int q = 0; q < b.storeys;) {
        const int span = q == 0 && b.hall > 1 ? b.hall : 1, y = b.floor - (q + span) * b.height, h = span * b.height;
        const bool last = q + span >= b.storeys, attic = span == 1 && b.storeys > 2 && last, shop = span == 1 && q == 0 && b.storeys > 1;
        if (q > 0 && !whole && n > 2) { if (i0 > 0) i0 = std::clamp(i0 + r.in(-1, 1), 1, n - 1); if (i1 < n) i1 = std::clamp(i1 + r.in(-1, 1), 1, n - 1); if (i0 >= i1) { i0 = 0; i1 = 1; } }
        const int l = b.u + i0 * bw, rr = i1 == n ? b.u + b.w : b.u + i1 * bw, w = rr - l;
        k.p.box(PLAY, l, y, w, h, s.wall);
        k.p.stain(PLAY, l, y, w, h, {s.wall}, aged, k.wear() * 0.42, seed, 7, 30);
        if (s.era == Era::Masonry && k.wear() > 0.2) k.p.stain(PLAY, l, y, w, h, {s.wall, aged}, ink::PLASTER, k.wear() * 0.10, seed ^ 9, 24, 17);
        const int ww = s.era == Era::Concrete ? bw - 9 : s.era == Era::Civic ? bw * 5 / 9 : std::min(bw - 16, 22), wh = h - (s.era == Era::Concrete ? 25 : 19);
        const int door = q == 0 ? (i0 == 0 ? 0 : i1 - 1) : -1;
        for (int i = i0; i < i1; ++i) {
            const int a = b.u + i * bw;
            if (i == door && span == 1) continue;
            const int ww2 = attic ? ww * 3 / 4 : shop ? std::min(bw - 11, ww + 7) : ww, wh2 = attic ? wh * 3 / 5 : wh - (i == door ? 30 : 0);
            window(k, PLAY, a + (bw - ww2) / 2, y + (s.era == Era::Concrete ? 11 : 9) + (attic ? 4 : 0), ww2, wh2, r.chance(0.05 + k.wear() * 0.10) ? ink::FLAKE : ink::PANE);
        }
        for (int i = i0; i <= i1; ++i) {                                                        // piers
            const int a = std::min(b.u + i * bw, rr) - (i == i0 ? 0 : i == i1 ? 7 : 3);
            if (s.era == Era::Civic) k.p.box(PLAY, a, y - (last ? 4 : 0), 7, h, s.trim).box(PLAY, a + 2, y - (last ? 9 : 0), 3, h, ink::PALE);
            else if (s.era == Era::Masonry) { if (i == i0 || i == i1) for (int v = y + 4; v < y + h - 4; v += 12) k.p.box(PLAY, a - (v / 12 % 2), v, v / 12 % 2 ? 9 : 7, 5, s.trim); else k.p.box(PLAY, a, y, 7, h, s.wall); }
            else k.p.box(PLAY, a, y, 6, h, s.trim);
        }
        if (q > 0) k.p.box(PLAY, l, y + h - 2, w, s.era == Era::Concrete ? 5 : 3, s.trim);
        else {
            k.p.box(PLAY, l, b.floor - 11, w, 11, s.plinth).box(PLAY, l, b.floor - 12, w, 1, s.trim).stain(PLAY, l, b.floor - 26, w, 26, {s.wall, s.plinth}, ink::MOSSCOB, k.wear() * 0.16, seed ^ 5, 13, 9);
            door_leaf(k, b.u + door * bw, bw, b.floor);
        }
        if (last) { k.p.box(PLAY, l - 1, top - 3, w + 2, 5, s.cap); if (s.era == Era::Masonry) for (int a = l + 2; a < rr - 3; a += 7) k.p.box(PLAY, a, top + 2, 3, 3, s.trim); }
        for (const int e : {i0 > 0 ? l : -1, i1 < n ? rr : -1}) if (e >= 0) for (int v = y; v < y + h; v += 4) {
            const int t = 2 + static_cast<int>(hash(seed, v, e, 92) % 7);
            k.p.clear(e == l ? e : e - t, v, t, 4);
        }
        q += span;
    }
}
void block(const Kit& k, const Block& b, uint64_t seed) {
    const int top = block_top(b), t = 6;
    if (!k.sees(b.u - 90, top - 110, b.w + 180, kDepth)) return;
    const auto& s = k.s;
    Rng r(seed);
    k.p.clear(b.u, top, b.w, b.storeys * b.height);
    // rooms first, from the walls that divide them
    for (int q = 0; q < b.storeys;) {
        const int span = q == 0 && b.hall > 1 ? b.hall : 1, y = b.floor - (q + span) * b.height, h = span * b.height;
        const Room main = b.rooms[static_cast<std::size_t>(std::min(q, 7))];
        const bool open_air = b.floor - q * b.height <= k.natural(b.u + b.w / 2) + 8;
        if (span > 1 || b.w < 130) room(k, b.u + t, y, b.w - 2 * t, h, main, r.next(), open_air);
        else {
            const int side = r.in(58, std::max(60, b.w / 3)), at = r.chance(0.5) ? b.u + t : b.u + b.w - t - side;
            const Room small = r.pick(std::array<Room, 5>{Room::Office, Room::Switch, Room::Store, Room::Work, Room::Stair});
            room(k, b.u + t, y, b.w - 2 * t, h, main, r.next(), open_air);
            room(k, at, y, side, h, small, r.next(), open_air && small != Room::Stair);
            const int wall = at == b.u + t ? at + side : at - 4;
            k.p.box(REAR, wall, y, 4, h, s.dim).box(PLAY, wall, y, 4, h - 28, s.wall);              // partition, with its door left open
        }
        q += span;
    }
    // frame: floors, outer walls, columns where a floor needs them
    for (int q = 0; q <= b.storeys; ++q) {
        if (q > 0 && q < b.hall) continue;
        const int y = b.floor - q * b.height;
        k.p.box(PLAY, b.u, y, b.w, q == 0 ? 8 : 6, s.slab).box(PLAY, b.u, y, b.w, 2, s.lip);
        if (q > 0) for (int a = b.u + 10; a < b.u + b.w - 10; a += b.bay / 2) k.p.box(REAR, a, y + 6, 3, 4, s.frame);     // joist ends
    }
    const int door = 30;
    for (const int side : {0, 1}) {
        const int a = side ? b.u + b.w - t : b.u;
        k.p.box(PLAY, a, top, t, b.storeys * b.height, s.wall);
        const int ground = k.finished(side ? b.u + b.w + 6 : b.u - 6);
        for (int q = 0; q < b.storeys; ++q) if (q == 0 || q >= b.hall) {
            const int fl = b.floor - q * b.height;
            if (std::abs(ground - fl) < 7) k.p.clear(a, fl - door, t, door).box(PLAY, a - (side ? 0 : 2), fl - door - 4, t + 2, 4, s.trim);
            else if (fl < ground - 6 && q > 0) k.p.box(PLAY, a + 1, fl - b.height + 13, t - 2, b.height - 26, ink::PANE).box(PLAY, a, fl - b.height + 10, t, 3, s.trim).box(PLAY, a, fl - 14, t, 2, s.trim);
        }
        k.p.box(PLAY, a - (side ? 0 : 2), b.floor - 8, t + 2, 8, s.plinth);
        if (std::abs(ground - b.floor) < 7) k.p.clear(a - 2, b.floor - 8, t + 4, 8);
    }
    if (b.hall <= 1 && b.w > 150) for (int a = b.u + 2 * b.bay; a < b.u + b.w - b.bay; a += 2 * b.bay) for (int q = 0; q < b.storeys; ++q)
        k.p.box(REAR, a, b.floor - (q + 1) * b.height + 6, 5, b.height - 6, s.frame).box(REAR, a - 3, b.floor - (q + 1) * b.height + 6, 11, 3, s.frame);
    int bottom = b.floor + 8;
    for (int q = 0; q < b.cellars; ++q) {                                                      // dug out below, walled against the earth
        constexpr int deep = 40;
        k.p.box(PLAY, b.u - 3, bottom, b.w + 6, deep + 9, s.hold).clear(b.u + 7, bottom, b.w - 14, deep);
        const Room use = r.pick(std::array<Room, 5>{Room::Boilers, Room::Pipes, Room::Store, Room::Vats, Room::Pumps});
        room(k, b.u + 7, bottom, b.w - 14, deep, use, r.next(), false);
        k.p.box(PLAY, b.u - 3, bottom + deep, b.w + 6, 9, s.slab).box(PLAY, b.u + 7, bottom + deep, b.w - 14, 2, s.lip).clear(b.u + 14, bottom - 9, 24, 9);
        ladder(k, REAR, b.u + 20, bottom - 8, deep + 8);
        bottom += deep + 9;
    }
    if (b.footings) {
        footing(k, b.u, bottom, 8, s.slab, s.plinth);
        footing(k, b.u + b.w - 8, bottom, 8, s.slab, s.plinth);
        const int n = std::max(1, b.w / 90);
        for (int i = 1; i < n; ++i) footing(k, b.u + b.w * i / n - 4, bottom, 8, s.slab, s.plinth);
    }
    roof(k, b, r.next());
    facade(k, b, r.next());
}
// A building with a past: raised by a later hand, set back so the old cornice still shows.
void grown_block(const Kit& k, Block b, uint64_t seed, double chance) {
    Rng r(seed);
    while (b.storeys > 1 && b.storeys > b.hall && block_top(b) < 74) --b.storeys;               // leave the sky some room
    if (b.w < 84 || block_top(b) < 210 || !r.chance(chance)) { block(k, b, r.next()); return; }
    Block up = b;
    const int in = r.in(8, b.w / 6);
    up.u = b.u + in; up.w = b.w - in - r.in(6, b.w / 5); up.floor = block_top(b) - 6; up.storeys = r.in(1, 2); up.hall = 0; up.cellars = 0; up.footings = false; up.height = r.in(42, 48);
    up.roof = r.pick(std::array<Roof, 4>{Roof::Flat, Roof::Saw, Roof::Barrel, Roof::Shed}); up.rise = 18;
    up.clad_a = r.chance(0.5) ? 0 : 0.4; up.clad_b = up.clad_a + 0.6;
    for (auto& m : up.rooms) m = r.pick(std::array<Room, 4>{Room::Office, Room::Work, Room::Switch, Room::Store});
    b.roof = Roof::Flat;
    block(k, b, r.next());
    const Kit later = k.in_era(r.next(), 1.0);
    block(later, up, r.next());
}
void chimney(const Kit& k, int u, int y, int h, int w, uint64_t seed) {
    const auto& s = k.s;
    const double t = w * 0.62;
    const P body = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::LIME : ink::BOARD;
    k.p.poly(PLAY, {{u - w / 2.0, y + 0.0}, {u - t / 2, y - h + 0.0}, {u + t / 2, y - h + 0.0}, {u + w / 2.0, y + 0.0}}, body);
    k.p.poly(PLAY, {{u + w * 0.22, y + 0.0}, {u + t * 0.22, y - h + 0.0}, {u + t / 2, y - h + 0.0}, {u + w / 2.0, y + 0.0}}, s.era == Era::Masonry ? ink::KILN : ink::SOOT);
    for (int q = 24; q < h - 20; q += 30) { const double a = w / 2.0 + (t - w) / 2 * q / h + 1; k.p.box(PLAY, R(u - a), y - q, R(2 * a), 2, s.era == Era::Concrete ? ink::SIGNAL : ink::IRON); }
    k.p.box(PLAY, R(u - t / 2) - 3, y - h - 2, R(t) + 6, 6, s.trim).box(PLAY, R(u - t / 2) - 1, y - h + 6, R(t) + 2, 3, s.trim).box(PLAY, u - w / 2 - 5, y - 12, w + 10, 12, s.plinth);
    k.p.stain(PLAY, u - w, y - h, 2 * w, h / 2, {body}, ink::SOOT == body ? ink::MATTE : ink::KILN, 0.3 + k.wear() * 0.3, seed, 6, 34);
    footing(k, u - w / 2, y, w, s.slab, s.plinth);
}
bool gentle(const Land& land, int x) { return std::abs(land.natural(x + 9) - land.natural(x - 9)) < 14; }          // where a tree can hold
void tree(Canvas& c, int plane, int x, int y, int low, int high, uint64_t seed, P bark, P leaf, P light) {
    Rng r(seed);
    const int h = r.in(low, high);
    const Pen p{&c, 0};
    const double lean = r.range(-0.12, 0.12);
    if (r.chance(0.42)) {                                                                            // conifer
        p.line(plane, x, y, x + lean * h * 0.4, y - h, 2, bark);
        for (int q = h / 7; q < h; q += 5) { const int w = R((h - q) * 0.30 + r.in(0, 4)); p.box(plane, R(x + lean * q * 0.4) - w, y - q - 4, 2 * w, 3, leaf).box(plane, R(x + lean * q * 0.4) - w + 2, y - q - 5, w, 1, light); }
        return;
    }
    const double cx = x + lean * h, cy = y - h * 0.62;
    p.line(plane, x, y, cx, cy, std::max(3, h / 18), bark);
    const int n = r.in(5, 8);
    for (int i = 0; i < n; ++i) {
        const double a = cx + r.range(-0.36, 0.36) * h, b = cy - r.range(-0.08, 0.36) * h, q = h * r.range(0.11, 0.2);
        p.line(plane, cx, cy + h * 0.06, a, b, 2, bark);
        p.arc(plane, a, b, q * 1.35, q, 0, leaf).arc(plane, a - q * 0.3, b - q * 0.4, q * 0.8, q * 0.42, 0, light);
    }
}
// ---- underground
int main_level(const Settings& s, int64_t k) {        // the service gallery crosses each district boundary at this floor level
    return 822 + static_cast<int>(hash(s.seed, k, 0, 95) % 56);      // below every foundation and every basin
}
// A driven gallery. In loose ground it is lined all round; in rock it keeps a rock crown pinned with bolts.
// With `ties` it is one that crosses the whole country. Cut in one piece it would sever the ground above from the ground
// below, so rock is left standing across it: the way goes on behind, framed by a portal on either side.
struct Tie { int begin, end; };                       // distances from the riser, on one side of it
Tie tie_at(uint64_t seed, int n) noexcept {
    const auto h = hash(seed, n, 0, 98);
    const int begin = 130 + n * 520 + static_cast<int>(h % 250);
    return {begin, begin + 78 + static_cast<int>(h >> 16 & 127U)};
}
void gallery(const Kit& k, int u0, int u1, int f, int h, bool services, uint64_t seed, const int* ties = nullptr) {
    if (u0 > u1) std::swap(u0, u1);
    const int w = u1 - u0;
    if (w < 4 || !k.sees(u0 - 40, f - h - 40, w + 80, h + 60)) return;
    const auto& s = k.s;
    const int t = 5, crown = h / 4;
    // Which stretch between two ties a column is in; -1 stands for the rock itself.
    const auto stretch = [&](int u) {
        if (ties == nullptr) return 0;
        const bool west = u < *ties;
        const int d = west ? *ties - u : u - *ties - 30;
        const int n = std::max(0, d) / 520;
        for (int q = std::max(0, n - 1); q <= n; ++q) { const Tie t2 = tie_at(k.site.seed ^ (west ? 1U : 2U), q); if (d >= t2.begin && d < t2.end) return -1; if (d < t2.begin) return q * 2 + west; }
        return (n + 1) * 2 + west;
    };
    const auto tied = [&](int u) { return stretch(u) < 0; };
    for (int u = u0; u < u1; ++u) {
        const bool loose = f - h < k.rock(u);
        if (tied(u)) {
            const bool edge = !tied(u - 7) || !tied(u + 7);
            if (edge) k.p.box(PLAY, u, f - h - 6, 1, h + 12, s.hold);
            k.p.box(REAR, u, f - h, 1, h, s.dim);
            continue;
        }
        k.p.box(PLAY, u, f, 1, 1, s.lip).box(PLAY, u, f + 1, 1, 4, s.slab).box(PLAY, u, f + 5, 1, 4, ink::GABION);
        const int top = f - h, wob = loose ? 0 : R(noise1(seed, u, 26, 96) * 3);
        k.p.box(PLAY, u, top - t + wob, 1, h + t - wob, 0);
        k.p.box(REAR, u, top - t + wob, 1, h + t - wob, loose ? s.back : u / 4 % 9 == 0 ? ink::BASALT : ink::DEEP);
        if (loose) k.p.box(PLAY, u, top - t, 1, t, s.slab).box(REAR, u, f - 14, 1, 14, s.dado);
    }
    for (int u = u0 + 18; u < u1 - 8; u += 44) {
        if (tied(u - 12) || tied(u) || tied(u + 28)) continue;
        const bool loose = f - h < k.rock(u);
        if (loose) k.p.box(REAR, u, f - h, 4, h, s.frame).box(REAR, u - 5, f - h, 14, 3, s.frame).box(REAR, u - 3, f - h + 3, 10, 2, s.frame);
        else k.p.line(PLAY, u, f - h - 2, u - 9, f - h - 25, 1, ink::SCORED).box(PLAY, u - 2, f - h - 4, 5, 2, ink::IRON).line(PLAY, u + 20, f - h - 2, u + 27, f - h - 24, 1, ink::SCORED).box(PLAY, u + 18, f - h - 4, 5, 2, ink::IRON);
    }
    if (services) for (int a = u0; a < u1;) {                                    // each stretch was fitted out for something else
        const int part = stretch(a);
        int e = a + 1;
        while (e < u1 && stretch(e) == part) ++e;
        const int y = f - h, sw = e - a;
        if (part >= 0) switch (hash(k.site.seed, part, 0, 99) % 4) {
        case 0: pipe_h(k, REAR, a, y + 5, sw, 8, s.metal, 52); pipe_h(k, REAR, a, y + 16, sw, 4, ink::OXIDE, 38); k.p.box(REAR, a, y + 23, sw, 3, ink::CABLE).box(REAR, a, y + 26, sw, 1, ink::IRON); break;
        case 1: pipe_h(k, REAR, a, y + 4, sw, 13, ink::BARE, 70); k.p.box(REAR, a, y + 20, sw, 2, ink::CABLE); break;
        case 2: for (const int v : {5, 10, 15}) k.p.box(REAR, a, y + v, sw, 2, v == 10 ? ink::CABLE : ink::RUBBER); for (int u = a + 9; u < e - 4; u += 22) k.p.box(REAR, u, y + 3, 2, 17, s.frame); if (sw > 60) cabinets(k, a + sw / 3, f - 2, 3, k.seed ^ static_cast<uint64_t>(part)); break;
        default: pipe_h(k, REAR, a, f - 13, sw, 6, ink::COPPER, 44); if (sw > 90) crates(k, a + sw / 2, f - 2, 40, k.seed ^ static_cast<uint64_t>(part)); break;
        }
        a = e;
    }
    for (int u = u0 + 40; u < u1 - 8; u += 88) k.p.box(REAR, u - 1, f - h + crown + 12, 8, 3, ink::MATTE).box(REAR, u, f - h + crown + 15, 6, 2, s.lamp);
    for (int u = u0 + 4; u < u1 - 6; u += 9) k.p.box(REAR, u, f - 2, 5, 2, ink::TAR);
    k.p.box(REAR, u0, f - 3, w, 1, ink::SCORED);
}
void shaft(const Kit& k, int u, int top, int bottom, int w, bool lift) {
    const auto& s = k.s;
    const int t = 5, h = bottom - top;
    if (h < 8 || !k.sees(u - t - 12, top - 12, w + 2 * t + 24, h + 24)) return;
    k.p.box(PLAY, u - t, top, w + 2 * t, h, s.slab).clear(u, top, w, h).box(REAR, u, top, w, h, s.back);
    for (int y = top + 12; y < bottom; y += 26) k.p.box(REAR, u, y, w, 2, s.frame).box(PLAY, u - t - 2, y, 2, 6, s.slab).box(PLAY, u + w + t, y, 2, 6, s.slab);
    ladder(k, REAR, u + 3, top, h);
    pipe_v(k, REAR, u + w - 9, top, h, 5, s.metal);
    if (lift) {
        const int at = top + h * 2 / 5;
        k.p.box(REAR, u + w / 2 - 6, top, 1, h, ink::SCORED).box(REAR, u + w / 2 + 8, top, 1, h, ink::SCORED).box(REAR, u + w / 2 + 1, top, 1, at - top, ink::IRON);
        k.p.box(REAR, u + w / 2 - 8, at, 18, 26, s.accent).box(REAR, u + w / 2 - 6, at + 4, 14, 14, ink::LIT).box(REAR, u + w / 2 + 1, at + 4, 1, 22, ink::IRON);
    }
    for (int y = top + 30; y < bottom - 10; y += 74) k.p.box(REAR, u + w / 2 - 3, y, 6, 2, s.lamp);
}
// The gallery that ties one district to the next: level from each end to a riser that takes up the difference.
void service_main(const Kit& k, int riser, int w) {
    const int a = main_level(k.land.s, k.site.k), b = main_level(k.land.s, k.site.k + 1), first = k.p.flip ? b : a, last = k.p.flip ? a : b;
    gallery(k, 0, riser + w, first, 36, true, k.seed ^ 11, &riser);
    gallery(k, riser, k.site.len(), last, 36, true, k.seed ^ 12, &riser);
    if (std::abs(first - last) > 6) {
        const int top = std::min(first, last) - 36, bottom = std::max(first, last);
        shaft(k, riser, top, bottom, w, true);
        k.p.clear(riser - 6, first - 34, 7, 34).clear(riser + w - 1, last - 34, 7, 34).box(PLAY, riser - 5, bottom, w + 10, 6, k.s.slab);
        k.p.clear(first < last ? riser - 5 : riser, std::min(first, last), 0, 0);
    }
}
