// Construction vocabulary. Each part is drawn as something that was built: it has a load path, joints, an edge
// and a back. Play carries what is solid; Rear carries the room behind it, so a broken wall opens onto a place.
struct Style {
    P wall, plinth, trim, cap;          // facade and its dressings
    P back, dado, dim;                  // rear wall of a room, its lower band, its shadow
    P slab, lip, frame, brace;          // floors and skeleton
    P roof, ridge, metal, accent, lamp;
    P hold, hold_cap;                   // what retains earth
    Era era;
    P panel = 0;                        // the band under a window, where it is a colour of its own
};
Style style_of(Family f, Era e, uint64_t seed) {
    using namespace ink;
    Style s{};
    // Three ways to build a works, none of them for show. Masonry is dark brick dressed with engineering brick; the riveted
    // period hangs plate and plaster on a steel skeleton; concrete shows the boards it was cast in. Paint is what was in stock.
    const auto any = [&](uint64_t lane, auto list) { return list[hash(seed, static_cast<int64_t>(lane), 0, 90) % list.size()]; };
    switch (e) {
    case Era::Masonry: s = {BRICK, COBBLE, BLUE, BLUE, KILN, GLAZE, IRON, SOOT, DRESS, IRON, TAR, CORR, LEAD, RUST, OXIDE, LAMP, COBBLE, DRESS, e};
        s.wall = any(1, std::array<P, 4>{BRICK, KILN, RED, BRICK}); s.roof = any(2, std::array<P, 3>{CORR, SLATE, LEAD}); s.dado = any(3, std::array<P, 3>{GLAZE, SOOT, BLUE}); break;
    case Era::Civic: s = {PLASTER, DEEP, IRON, RUST, SOOT, MATTE, NAVY, CONC, SCORED, PAINT, IRON, LEAD, SCORED, PIPE, BAND, LAMP, PALE, RUST, e};
        s.wall = any(1, std::array<P, 4>{BLUE, PAINT, BRICK, CONC}); s.frame = any(2, std::array<P, 4>{PAINT, OXIDE, BAND, RUST}); s.dado = any(3, std::array<P, 3>{MATTE, TILE, GLAZE}); if (s.wall == PAINT) s.trim = RUST; break;
    case Era::Concrete: s = {BOARD, SOOT, SOOT, SOOT, SOOT, MATTE, MATTE, CONC, PALE, OXIDE, MATTE, CORR, EDGE, SCORED, SIGNAL, WHITE, BOARD, PALE, e};
        s.wall = any(1, std::array<P, 4>{BOARD, CONC, SOOT, BOARD}); s.panel = any(2, std::array<P, 6>{0, 0, RUST, CORR, OXIDE, NAVY}); s.frame = any(3, std::array<P, 4>{OXIDE, MATTE, NAVY, RUST}); if (s.wall == SOOT) s.trim = CONC; break;
    }
    if (f == Family::Buried && e == Era::Civic) { s.wall = TILE; s.dado = TILE; s.back = GLAZE; }
    if (f == Family::Buried && e == Era::Masonry) s.wall = LIME;
    if (f == Family::Waterworks && e != Era::Concrete) s.metal = COPPER;
    return s;
}

// What a district's machines ask of each other. Whoever draws a machine says here what it gives or needs, what a run of pipe
// may be fixed to, and what it has to go round; the runs themselves are laid last, when everything they serve is standing.
enum class Flow : std::uint8_t { Power, Steam, Water, Air };
struct Port { int u, y; Flow flow; bool source; };
struct Area { int u, y, w, h; };
struct Net { std::vector<Port> ports; std::vector<Area> blocked, mount, fumes; };

struct Kit {                            // one district's hand: where it draws, on what ground, in which manner
    const Land& land;
    const Site& site;
    Canvas& c;
    Pen p;
    Style s;
    uint64_t seed;
    Net* net = nullptr;
    int roof = -1;                                      // a roof somebody asked for
    bool survey = false;                                // only asking what will stand here and what it needs: nothing is drawn
    void needs(Flow f, int u, int y) const { if (net != nullptr) net->ports.push_back({u, y, f, false}); }
    void gives(Flow f, int u, int y) const { if (net != nullptr) net->ports.push_back({u, y, f, true}); }
    void around(int u, int y, int w, int h) const { if (net != nullptr) net->blocked.push_back({u, y, w, h}); }
    void mounts(int u, int y, int w, int h) const { if (net != nullptr) net->mount.push_back({u, y, w, h}); }
    void smokes(int u, int y, int w, int h) const { if (net != nullptr) net->fumes.push_back({u, y, w, h}); }         // w wide at the outlet, h of wall above it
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
        if (unit(hash(h, 0, 0, 97)) < share * 2 * land.s.mixing) {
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
void generator(const Kit& k, int u, int y, int h, P body) {      // upright, on a pit of its own: the size of a small house
    const int w = 86, t = std::min(h, 78);
    k.p.box(REAR, u, y - 9, w, 9, ink::DRESS).box(REAR, u + 5, y - t + 26, w - 10, t - 35, body).box(REAR, u + 5, y - t + 26, 5, t - 35, ink::EDGE).box(REAR, u + w - 14, y - t + 26, 9, t - 35, ink::IRON);
    for (int a = 16; a < w - 16; a += 9) k.p.box(REAR, u + a, y - t + 34, 3, t - 51, ink::MATTE);
    k.p.box(REAR, u + 1, y - t + 24, w - 2, 4, ink::EDGE).arc(REAR, u + w / 2.0, y - t + 24, w / 2.0 - 8, 15, 0, k.s.metal, -1, 0).box(REAR, u + w / 2 - 9, y - t, 18, 13, k.s.accent).box(REAR, u + w / 2 - 4, y - t - 4, 8, 4, ink::BRASS);
    rail(k, REAR, u - 4, y - 9, w + 8, 10);
    k.p.box(REAR, u + w / 2 - 6, y - 24, 12, 6, ink::LGREEN).box(REAR, u + 12, y - 7, 9, 3, ink::LAMP);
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
enum class Room : std::uint8_t { Pumps, Engine, Boilers, Turbine, Switch, Vats, Store, Work, Pipes, Office, Stair, Train, Bare, Forge, Press, Archive, Canteen, Loom };

struct Opening;
void far_windows(const Kit& k, const std::vector<Opening>& lights, uint64_t seed);
// ---- a window in the facade (Play, seen from outside) or in a rear wall (looking out)
// Works glazing: small panes in iron, replaced one at a time with whatever was to hand.
void window(const Kit& k, int q, int u, int y, int w, int h, P glass) {
    const auto& s = k.s;
    const bool front = q == PLAY, arched = s.era == Era::Masonry && w > 9;
    const int rise = arched ? std::min(h / 4, w / 3) : 0, pane = s.era == Era::Concrete ? 12 : 7;
    if (front) { k.p.box(q, u - 2, y + rise - 1, w + 4, h - rise + 3, s.trim); if (arched) k.p.arc(q, u + w / 2.0, y + rise, w / 2.0 + 2, rise + 2, 0, s.trim, -1, 0); }
    k.p.box(q, u, y + rise, w, h - rise, glass);
    if (arched) k.p.arc(q, u + w / 2.0, y + rise, w / 2.0, rise, 0, glass, -1, 0);
    if (front && glass == ink::PANE) for (int b = rise; b < h; b += 9) for (int a = 0; a < w; a += pane) {
        const auto g = static_cast<int>(hash(k.seed, u + a, y + b, 88) % 100);
        if (g < 10) k.p.box(q, u + a, y + b, std::min(pane, w - a), std::min(9, h - b), ink::FLUTE);
        else if (g < 10 + R(k.wear() * 22)) k.p.box(q, u + a, y + b, std::min(pane, w - a), std::min(9, h - b), g % 3 == 0 ? ink::MATTE : g % 3 == 1 ? ink::RUST : ink::SOOT);
        else if (g > 96) k.p.box(q, u + a, y + b, std::min(pane, w - a), std::min(9, h - b), ink::AMBER);
    }
    for (int a = pane - 1; a < w - 1; a += pane) k.p.box(q, u + a, y + rise / 2, 1, h - rise / 2, ink::IRON);
    for (int b = rise + 8; b < h - 2; b += front ? 9 : 18) k.p.box(q, u, y + b, w, 1, ink::IRON);
    if (front) k.p.box(q, u - 3, y + h, w + 6, 2, s.era == Era::Concrete ? ink::PALE : s.plinth);
}
// The space behind a cut: rear wall with its dado, light and what the room is for. y is the ceiling, h to the floor.
void fit_out(const Kit& k, int u, int y, int w, int h, Room kind, uint64_t seed);
void room(const Kit& k, int u, int y, int w, int h, Room kind, uint64_t seed, const std::vector<Opening>* lights) {
    if (!k.sees(u - 130, y - 40, w + 260, h + 80) || w < 6 || h < 8) return;           // wheels, crates and coaches may reach past a room
    Rng r(seed);
    const auto& s = k.s;
    const int f = y + h, dado = std::min(16, h / 3);
    k.p.box(REAR, u, y, w, h, s.back).box(REAR, u, y, w, 3, s.dim).box(REAR, u, f - dado, w, dado, s.dado).box(REAR, u, f - dado - 2, w, 2, s.lip == s.dado ? s.frame : s.trim).box(REAR, u, f - 2, w, 2, ink::IRON);
    const bool tall = h > 72;
    if (lights != nullptr) far_windows(k, *lights, r.next());
    if (tall) gantry(k, u, y + 9, w, r.in(w / 4, w * 3 / 4));
    // A long hall is laid out in stretches: machines, then somewhere to stand, switch, mend or climb.
    constexpr std::array<Room, 8> between{Room::Switch, Room::Work, Room::Pipes, Room::Store, Room::Office, Room::Vats, Room::Archive, Room::Canteen};
    for (int a = u, i = 0; a < u + w; ++i) {
        const bool great = h > 112;                                                   // one purpose, repeated: that is what a great room is
        const int left = u + w - a, part = left < (great ? 420 : 250) || kind == Room::Train ? left : std::min(left - 90, i % 2 ? r.in(70, 120) : great ? r.in(300, 380) : r.in(120, 220));
        const Room use = great && i % 2 == 0 ? kind : i % 2 ? r.pick(between) : i % 4 == 2 && static_cast<int>(kind) < 6 ? static_cast<Room>((static_cast<int>(kind) + 1) % 6) : kind;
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
    case Room::Turbine: if (h > 112 && w > 100) { along(86, 34, [&](int a, int i) { generator(k, a, f - 2, h - 46, i % 3 == 1 ? ink::BAND : ink::NAVY); }); break; } along(68, 14, [&](int a, int) { turbine(k, a, f - 2); }); break;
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
    case Room::Forge:                                                              // hearths, a hood over each, and a hammer between them
        along(58, 26, [&](int a, int i) {
            const int hood = std::min(h - 12, 74);
            k.p.box(REAR, a, f - 24, 40, 22, ink::KILN).box(REAR, a + 5, f - 20, 30, 12, ink::RUST).box(REAR, a + 8, f - 17, 24, 8, ink::LAMP).box(REAR, a, f - 26, 40, 3, ink::IRON);
            k.p.poly(REAR, {{a + 0.0, f - 36.0}, {a + 40.0, f - 36.0}, {a + 25.0, f - hood + 0.0}, {a + 15.0, f - hood + 0.0}}, ink::BARE).box(REAR, a + 15, y + 3, 10, h - hood - 1, ink::BARE).box(REAR, a - 1, f - 37, 42, 3, ink::EDGE);
            if (i % 2 == 0) k.p.box(REAR, a + 46, f - 10, 12, 8, ink::IRON).box(REAR, a + 49, f - 40, 6, 24, ink::OXIDE).box(REAR, a + 44, f - 46, 16, 7, ink::MATTE);
        });
        break;
    case Room::Press: {                                                            // one long machine, roller after roller
        const int n = std::max(1, (w - 20) / 34), a0 = u + (w - n * 34) / 2, r0 = std::clamp(h / 6, 7, 13);
        k.p.box(REAR, a0 - 6, f - 8, n * 34 + 12, 6, ink::DRESS).box(REAR, a0 - 4, f - 12 - 4 * r0, n * 34 + 8, 3, ink::MATTE);
        for (int i = 0; i < n; ++i) { const int c = a0 + 17 + i * 34; k.p.box(REAR, c - 15, f - 10 - 4 * r0, 4, 4 * r0 + 2, ink::BAND).disc(REAR, c, f - 9 - r0, r0, ink::BARE).ring(REAR, c, f - 9 - r0, r0, 2, ink::EDGE).disc(REAR, c, f - 9 - 3 * r0, r0 - 2, ink::BRASS).disc(REAR, c, f - 9 - r0, 2, ink::OXIDE); if (i % 4 == 3) k.p.box(REAR, c - 12, f - 20 - 4 * r0, 22, 8, s.accent); }
        k.p.box(REAR, a0, f - 9 - 2 * r0, n * 34, 1, ink::BONE);
        break;
    }
    case Room::Archive: for (int a = u + 6; a + 30 < u + w - 4; a += 36) shelf(k, a, f - 2, 32, h - 9, r.next()); if (w > 90) { const int a = u + r.in(20, w - 40); k.p.line(REAR, a, f - 2, a + 12, y + 8, 2, ink::OAK).line(REAR, a + 9, f - 2, a + 21, y + 8, 2, ink::OAK); } break;
    case Room::Canteen: along(52, 14, [&](int a, int i) { k.p.box(REAR, a, f - 14, 40, 3, ink::PINE).box(REAR, a + 5, f - 11, 3, 9, ink::IRON).box(REAR, a + 32, f - 11, 3, 9, ink::IRON).box(REAR, a - 5, f - 8, 50, 2, ink::OAK).box(REAR, a + 8 + i * 5 % 16, f - 18, 4, 4, ink::BONE).box(REAR, a + 24, f - 17, 3, 3, ink::COPPER); }); if (w > 70) k.p.box(REAR, u + 4, f - 34, 26, 32, ink::GLAZE).box(REAR, u + 7, f - 30, 9, 9, ink::LAMP).box(REAR, u + 19, f - 44, 6, 12, ink::COPPER); break;
    case Room::Loom: along(38, 8, [&](int a, int i) { k.p.box(REAR, a, f - 28, 3, 26, ink::OAK).box(REAR, a + 33, f - 28, 3, 26, ink::OAK).box(REAR, a, f - 30, 36, 3, ink::OAK).box(REAR, a + 3, f - 24, 30, 15, i % 3 == 0 ? ink::OXIDE : i % 3 == 1 ? ink::BONE : ink::NAVY).box(REAR, a + 3, f - 19, 30, 1, ink::BRASS).disc(REAR, a + 30, f - 8, 5, ink::TAR).box(REAR, a + 34, y + 9, 1, h - 40, ink::RUBBER); }); k.p.box(REAR, u, y + 7, w, 2, ink::EDGE); break;
    case Room::Bare: break;
    }
}
// What a small room and a great one are likely to be for.
Room small_use(Rng& r) { return r.pick(std::array<Room, 9>{Room::Work, Room::Store, Room::Office, Room::Switch, Room::Archive, Room::Canteen, Room::Loom, Room::Office, Room::Vats}); }
Room great_use(Rng& r) { return r.pick(std::array<Room, 8>{Room::Turbine, Room::Engine, Room::Forge, Room::Press, Room::Boilers, Room::Vats, Room::Forge, Room::Press}); }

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
void retaining(const Kit& k, int u, int top, int bottom, uint64_t seed, bool tied = true) {        // tied: false where a cellar lies behind it
    const int h = bottom - top;
    if (h < 8) return;
    const auto& s = k.s;
    Rng r(seed);
    const int crest = s.era == Era::Masonry ? 10 : 7, foot = crest + (s.era == Era::Masonry ? h * 26 / 100 : h * 12 / 100), toe = s.era == Era::Masonry ? 3 : 9;
    const double b0 = u - crest, b1 = u - foot;
    k.p.poly(PLAY, {{b0 - 9, top + 6.0}, {b0, top + 6.0}, {b1, bottom + 2.0}, {b1 - 7, bottom + 2.0}}, ink::GABION);
    if (h > 58 && tied) for (int y = top + 24; y < bottom - 16; y += 38) {                        // anchors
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
    if (h > 58 && tied) for (int y = top + 24; y < bottom - 16; y += 38) k.p.box(PLAY, u - 1, y - 5, 4, 10, ink::IRON).box(PLAY, u + 3, y - 2, 2, 4, s.accent);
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
// One grid carries everything: a column line runs from its footing to the roof, floors span between lines, and the
// windows of both long walls stand in the bays. So whatever a cut opens still belongs to the building around it.
enum class Roof : std::uint8_t { Flat, Gable, Saw, Shed, Barrel, Lantern, Dome, Shells, Glass, Mansard, Bare };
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
    bool turn = false;                          // the shed falls the other way
    int legs = 0;                               // stands this high on columns, open underneath
    bool join_a = false, join_b = false;        // shares that end wall with its neighbour
    int jut = 0;                                // floors reach past the end walls
    uint64_t beat = 0;                          // 0: even bays. Otherwise every bay is as wide as what it was built for
};
int block_top(const Block& b) { return b.floor - b.legs - b.storeys * b.height; }
int bays(const Block& b) { return std::max(1, R(static_cast<double>(b.w) / b.bay)); }
int grid(const Block& b, int i) {
    const int n = bays(b), even = b.u + b.w * i / n;
    return b.beat == 0 || i <= 0 || i >= n ? even : even + R((unit(hash(b.beat, i, 0, 99)) - 0.5) * 0.56 * b.w / n);
}
int base_of(const Block& b) { return b.floor - b.legs; }
int wall_at(const Kit& k, const Block& b, int q) {                // masonry stands by its weight: thicker the more it carries
    return k.s.era == Era::Masonry ? 6 + std::min(8, 2 * std::max(0, b.storeys - 1 - q)) : k.s.era == Era::Civic ? 6 : 5;
}
// The windows of one storey, bay by bay. Facade and rear wall both ask here.
struct Opening { int u, y, w, h; };
Opening opening(const Kit& k, const Block& b, int q, int span, int i) {
    const auto e = k.s.era;
    const int a = grid(b, i), bw = grid(b, i + 1) - a, y = base_of(b) - (q + span) * b.height, h = span * b.height;
    const bool attic = span == 1 && b.storeys > 2 && q + span >= b.storeys, shop = span == 1 && q == 0 && b.storeys > 1 && b.legs == 0;
    int ww = e == Era::Concrete ? bw - 7 : e == Era::Civic ? bw * 5 / 9 : std::min(bw - 14, 20 + 4 * (span - 1));
    if (attic) ww = ww * 3 / 4; else if (shop && e != Era::Concrete) ww = std::min(bw - 10, ww + 7);
    const int wh = attic ? (h - 19) * 3 / 5 : e == Era::Concrete ? (span > 1 ? h - 26 : h - 28) : h - 20;
    return {a + (bw - ww) / 2, y + (e == Era::Concrete ? 13 : 10) + (attic ? 4 : 0), ww, wh};
}

void far_windows(const Kit& k, const std::vector<Opening>& lights, uint64_t seed) {
    for (std::size_t i = 0; i < lights.size(); ++i) {
        const auto& o = lights[i];
        const auto g = hash(seed, static_cast<int64_t>(i), 0, 94);
        if (o.w < 6 || o.h < 10 || g % 5 < 2) continue;                                    // the far wall has blank bays too
        const int h = std::min(o.h, 34 + static_cast<int>(g >> 8 & 15U));
        window(k, REAR, o.u, o.y, o.w, h, o.w * h < 330 && g % 7 == 0 ? ink::AMBER : ink::PANE);
    }
}
void roof(const Kit& k, const Block& b, uint64_t seed) {
    const int top = block_top(b), u = b.u - 3, w = b.w + 6;
    const auto& s = k.s;
    Rng r(seed);
    const double m = b.u + b.w / 2.0;
    switch (b.roof) {
    case Roof::Gable: case Roof::Lantern: {
        const double h = std::min(54.0, b.w * 0.24);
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
    case Roof::Mansard: {
        const double h = std::min(40.0, 20 + b.w * 0.12), in = 13;
        k.p.poly(REAR, {{b.u + 0.0, top + 0.0}, {b.u + in, top - h}, {b.u + b.w - in, top - h}, {b.u + b.w + 0.0, top + 0.0}}, s.back);
        k.p.line(PLAY, u + 2, top, b.u + in, top - h, 6, s.roof).line(PLAY, u + w - 2, top, b.u + b.w - in, top - h, 6, s.roof).box(PLAY, b.u + R(in) - 4, R(top - h) - 5, b.w - 2 * R(in) + 8, 6, s.ridge);
        for (int i = 0; i < bays(b); ++i) { const int c = (grid(b, i) + grid(b, i + 1)) / 2; if (c - b.u < 24 || b.u + b.w - c < 24) continue; k.p.box(REAR, c - 6, R(top - h * 0.72), 12, R(h * 0.6), (i + seed) % 3 ? ink::AMBER : ink::LIT).frame(REAR, c - 8, R(top - h * 0.72) - 2, 16, R(h * 0.6) + 4, 2, s.trim); }
        k.p.box(PLAY, u - 2, top - 3, 9, 5, s.trim).box(PLAY, u + w - 7, top - 3, 9, 5, s.trim);
        break;
    }
    case Roof::Saw: {
        const int n = std::max(2, bays(b));
        for (int i = 0; i < n; ++i) {
            const double a = b.u + static_cast<double>(b.w) * (b.turn ? i + 1 : i) / n, e = b.u + static_cast<double>(b.w) * (b.turn ? i : i + 1) / n;
            k.p.poly(REAR, {{a, top + 0.0}, {a, top - 26.0}, {e, top + 0.0}}, s.back).box(REAR, R(a) - (b.turn ? 4 : 0), top - 24, 4, 22, ink::LIT);
            k.p.box(PLAY, R(a) - (b.turn ? 3 : 0), top - 27, 3, 27, s.frame).line(PLAY, a, top - 27, e, top - 1, 5, s.roof);
            k.p.line(REAR, a, top - 3, (a + e) / 2, top - 14, 2, s.frame);
        }
        k.p.box(PLAY, u, top - 2, w, 4, s.trim);
        break;
    }
    case Roof::Shed: {
        const double fall = b.rise, a = b.turn ? b.u + b.w : b.u, e = b.turn ? b.u : b.u + b.w, d = b.turn ? -1 : 1;
        k.p.poly(REAR, {{a, top + 0.0}, {a, top - fall}, {e, top + 0.0}}, s.back).box(REAR, b.u, top - 4, b.w, 3, s.frame);
        for (int c = 22; c < b.w - 10; c += 30) k.p.line(REAR, a + d * c, top - 2, a + d * (c - 14), top - fall * (1 - (c - 14.0) / b.w) + 5, 2, s.brace);
        k.p.box(PLAY, b.turn ? b.u + b.w - 6 : b.u, R(top - fall), 6, R(fall), s.wall).line(PLAY, a - d * 5, top - fall - 2, e + d * 8, top - 1, 6, s.roof).box(PLAY, R(e) - (b.turn ? 10 : -2), top - 3, 8, 3, s.trim);
        break;
    }
    case Roof::Barrel: case Roof::Dome: case Roof::Glass: {
        const double h = b.roof == Roof::Dome ? b.w * 0.42 : std::min(b.roof == Roof::Glass ? 60.0 : 46.0, b.w * 0.24);
        const P skin = b.roof == Roof::Glass ? s.frame : s.roof;
        k.p.arc(REAR, m, top, b.w / 2.0, h, 0, b.roof == Roof::Glass ? ink::FLUTE : s.back, -1, 0).arc(PLAY, m, top, b.w / 2.0 + 4, h + 6, b.roof == Roof::Glass ? 4 : 7, skin, -1, 0);
        if (b.roof == Roof::Glass) for (int i = 1; i < 2 * bays(b); ++i) { const double v = -1 + static_cast<double>(i) / bays(b), q = std::sqrt(std::max(0.0, 1 - v * v)); k.p.box(REAR, R(m + v * b.w / 2), R(top - h * q), 2, R(h * q), s.frame); }
        else for (int a = b.u + 14; a < b.u + b.w - 8; a += 24) { const double v = (a + 4.5 - m) / (b.w / 2.0), q = h * std::sqrt(std::max(0.0, 1 - v * v)); if (q > 16) k.p.box(REAR, a, R(top - q * 0.7), 9, R(q * 0.42), ink::AMBER); }
        if (b.roof == Roof::Dome) k.p.box(PLAY, R(m) - 13, R(top - h) - 22, 26, 20, s.trim).box(REAR, R(m) - 9, R(top - h) - 19, 18, 15, ink::LIT).clear(R(m) - 9, R(top - h) - 19, 18, 15).arc(PLAY, m, top - h - 22, 15, 11, 0, s.roof, -1, 0).box(PLAY, R(m) - 1, R(top - h) - 50, 2, 18, s.accent).box(PLAY, u - 3, top - 7, w + 6, 8, s.trim);
        k.p.box(REAR, b.u, top - 4, b.w, 3, s.frame).box(PLAY, u - 2, top - 4, 9, 6, s.trim).box(PLAY, u + w - 7, top - 4, 9, 6, s.trim);
        break;
    }
    case Roof::Shells: {                                          // thin vaults that need no truss, one to a bay
        const int n = std::max(2, bays(b));
        for (int i = 0; i < n; ++i) {
            const double a = b.u + static_cast<double>(b.w) * i / n, e = b.u + static_cast<double>(b.w) * (i + 1) / n;
            k.p.arc(REAR, (a + e) / 2, top - 6, (e - a) / 2, 17, 0, ink::PANE, -1, 0).arc(PLAY, (a + e) / 2, top - 6, (e - a) / 2 + 3, 20, 4, s.slab, -1, 0);
            k.p.box(PLAY, R(a) - 2, top - 8, 5, 9, s.trim);
        }
        k.p.box(PLAY, u, top - 6, w, 6, s.slab).box(PLAY, u + w - 5, top - 8, 5, 9, s.trim);
        break;
    }
    case Roof::Bare: {                                            // the next storey was begun and never roofed: columns, some beams, sheets lashed over
        k.p.box(PLAY, u, top - 5, w, 6, s.slab);
        for (int i = 0; i <= bays(b); ++i) {
            const int c = std::clamp(grid(b, i), b.u + 3, b.u + b.w - 4), h = r.in(16, 40);
            k.p.box(PLAY, c - 3, top - h, 6, h - 5, s.frame).box(PLAY, c - 3, top - h, 1, h - 5, ink::SCORED);
            if (s.era != Era::Civic) for (int a = -2; a < 3; a += 2) k.p.box(PLAY, c + a, top - h - 7, 1, 7, ink::RUST);
            if (i < bays(b) && r.chance(0.55)) { const int e = std::clamp(grid(b, i + 1), b.u + 3, b.u + b.w - 4); k.p.box(PLAY, c, top - 18, e - c, 3, ink::RUST); if (r.chance(0.5)) k.p.box(REAR, c + 3, top - 15, e - c - 6, 10, r.chance(0.5) ? ink::NAVY : ink::CORR); }
        }
        rail(k, REAR, u, top - 5, w, 10);
        break;
    }
    case Roof::Flat: {
        k.p.box(PLAY, u, top - 5, w, 6, s.slab).box(PLAY, u, top - 7, w, 2, s.roof).box(PLAY, u, top - 14, 5, 9, s.wall).box(PLAY, u + w - 5, top - 14, 5, 9, s.wall).box(PLAY, u - 1, top - 16, 7, 2, s.cap).box(PLAY, u + w - 6, top - 16, 7, 2, s.cap);
        for (int a = b.u + 14; a < b.u + b.w - 40;) {                                          // plant on the roof
            const int kind = r.in(0, 4);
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
// A floor in section. Masonry turns little brick arches between iron joists; steel carries a thin slab on deep beams;
// concrete is one thick plate that swells where it meets a column.
void deck(const Kit& k, const Block& b, int u, int w, int y) {
    const auto& s = k.s;
    const int e = u + w;
    if (s.era == Era::Masonry) {
        k.p.box(PLAY, u, y, w, 2, s.lip);
        for (int a = u; a < e; ++a) { const int in = fmod_(a - b.u, 16); const double v = (in - 8.5) / 6.5; k.p.box(PLAY, a, y + 2, 1, in < 2 ? 6 : 2 + R(4 * (1 - std::sqrt(std::max(0.0, 1 - v * v)))), in < 2 ? ink::IRON : ink::BRICK); }
    } else if (s.era == Era::Civic) {
        k.p.box(PLAY, u, y, w, 1, s.lip).box(PLAY, u, y + 1, w, 2, s.slab).box(PLAY, u, y + 3, w, 1, ink::SCORED).box(PLAY, u, y + 4, w, 3, s.frame).box(PLAY, u, y + 7, w, 1, ink::SCORED);
        for (int a = u + 5; a < e; a += 11) k.p.box(PLAY, a, y + 5, 1, 1, ink::BRASS);
    } else {
        k.p.box(PLAY, u, y, w, 2, s.lip).box(PLAY, u, y + 2, w, 6, s.slab);
        for (int i = 1; i < bays(b); ++i) { const int c = grid(b, i); if (c - 13 >= u && c + 13 <= e) k.p.box(PLAY, c - 13, y + 8, 26, 2, s.slab).box(PLAY, c - 8, y + 10, 16, 3, s.slab); }
    }
}
// What stands under a column line, down to rock.
void ground_line(const Kit& k, int c, int y, int load) {
    const auto& s = k.s;
    const int rock = k.rock(c) + 5, depth = rock - y;
    if (s.era == Era::Masonry) {                                   // courses that widen until the ground can bear them
        const int d = std::clamp(depth, 14, 44), w = 5 + load;
        for (int i = 0; i < 4; ++i) k.p.box(PLAY, c - w - i * 3, y + d * i / 4, 2 * (w + i * 3), d - d * i / 4, i % 2 ? ink::COBBLE : ink::DRESS);
        if (depth > 44) for (int a = c - w - 7; a < c + w + 8; a += 7) k.p.box(PLAY, a, y + d, 3, depth - d + 4, ink::OAK);       // elm piles, driven to refusal
        return;
    }
    if (s.era == Era::Civic) {
        k.p.box(PLAY, c - 4, y, 8, std::clamp(depth - 12, 4, 26), s.slab).box(PLAY, c - 12, y + std::clamp(depth - 12, 4, 26), 24, 11, s.slab);
        for (int a = c - 10; a < c + 10; a += 5) k.p.box(PLAY, a, y + std::clamp(depth - 12, 4, 26) + 3, 3, 3, ink::IRON);
        if (depth > 38) for (const int a : {c - 9, c + 6}) k.p.box(PLAY, a, y + 37, 3, depth - 34, ink::RUST).box(PLAY, a - 1, y + depth, 5, 5, s.slab);
        return;
    }
    k.p.box(PLAY, c - 10, y, 20, 9, s.slab);
    if (depth > 12) k.p.box(PLAY, c - 4, y + 9, 8, depth + 8, s.slab).box(PLAY, c - 4, y + 9, 2, depth + 8, ink::SOOT); // one bored pile, socketed
}
void door_leaf(const Kit& k, int a, int bw, int floor) {
    const auto& s = k.s;
    k.p.box(PLAY, a + bw / 2 - 11, floor - 32, 22, 32, s.trim).box(PLAY, a + bw / 2 - 8, floor - 29, 16, 29, s.era == Era::Masonry ? ink::FLAKE : s.metal).box(PLAY, a + bw / 2 - 1, floor - 27, 1, 27, ink::IRON).box(PLAY, a + bw / 2 - 14, floor - 35, 28, 3, s.cap);
}
// The street wall over part of the frame. Its joints are those of the way it was made, and it ends as that kind of wall
// ends: brick in teeth, stone in broken blocks, concrete a whole panel at a time.
// What fills a bay tells what is behind it: stores are nearly blind and load through a shutter, plant breathes through louvres,
// people get windows. A tenth of everything has been closed since, and the closing is newer than the wall.
void face_of(const Kit& k, const Opening& o, Room use, double turn, uint64_t h) {
    const auto& s = k.s;
    const bool plant = use == Room::Boilers || use == Room::Forge || use == Room::Switch || use == Room::Engine || use == Room::Turbine, store = use == Room::Store || use == Room::Archive || use == Room::Vats;
    if (turn > 0.86 - k.wear() * 0.12) {                                                                 // closed: plate over the hole, or brick in it
        if (h % 3 == 0) { k.p.box(PLAY, o.u - 2, o.y - 1, o.w + 4, o.h + 3, s.trim).box(PLAY, o.u, o.y + 1, o.w, o.h - 1, s.wall == ink::KILN ? ink::RED : s.era == Era::Masonry ? ink::KILN : ink::BLUE); return; }
        const P sheet = h % 3 == 1 ? ink::RUST : ink::CORR;
        k.p.box(PLAY, o.u - 3, o.y - 2, o.w + 6, o.h + 4, sheet).box(PLAY, o.u - 3, o.y - 2, o.w + 6, 1, ink::SCORED);
        if (h % 5 < 3) k.p.box(PLAY, o.u + o.w / 3, o.y + o.h / 2, o.w / 2 + 5, o.h / 2 - 2, sheet == ink::RUST ? ink::OXIDE : ink::MATTE);
        return;
    }
    if (store) {
        if (turn < 0.3 && o.h > 20) { k.p.box(PLAY, o.u - 3, o.y - 3, o.w + 6, 3, ink::IRON).box(PLAY, o.u - 1, o.y, o.w + 2, o.h + 6, ink::MATTE); for (int v = o.y + 3; v < o.y + o.h + 5; v += 4) k.p.box(PLAY, o.u - 1, v, o.w + 2, 1, ink::IRON); k.p.box(PLAY, o.u - 1, o.y + o.h + 3, o.w + 2, 3, ink::HAZARD); }
        else if (turn < 0.7) k.p.box(PLAY, o.u, o.y + 2, o.w, 8, s.trim).box(PLAY, o.u + 2, o.y + 4, o.w - 4, 4, ink::PANE);
        return;
    }
    if (plant && turn < 0.45) { k.p.box(PLAY, o.u - 1, o.y - 1, o.w + 2, o.h + 2, ink::IRON); for (int v = o.y + 1; v < o.y + o.h - 1; v += 4) k.p.box(PLAY, o.u + 1, v, o.w - 2, 2, ink::MATTE).box(PLAY, o.u + 1, v, o.w - 2, 1, ink::SCORED); return; }
    window(k, PLAY, o.u, o.y, o.w, o.h, ink::PANE);
}
void facade(const Kit& k, const Block& b, uint64_t seed) {
    const int n = bays(b);
    int i0 = R(b.clad_a * n), i1 = R(b.clad_b * n);
    if (i0 >= i1) return;
    const auto& s = k.s;
    const int top = block_top(b), low = base_of(b);
    if (!k.sees(b.u - 40, top - 16, b.w + 80, b.storeys * b.height + 32)) return;
    const Covering covering(k.c);
    Rng r(seed);
    const bool whole = i0 == 0 && i1 == n;
    const P aged = s.wall == ink::BRICK || s.wall == ink::RED ? ink::KILN : s.wall == ink::CORR ? ink::RUST : s.wall == ink::BOARD ? ink::SOOT : ink::CONC;
    const P joint = s.era == Era::Civic ? ink::CONC : ink::SOOT;
    const int blind = r.in(0, 2 * n * b.storeys), renewed = r.in(0, 2 * n);                          // a window walled up; a bay put back later
    for (int q = 0; q < b.storeys;) {
        const int span = q == 0 && b.hall > 1 ? b.hall : 1, y = low - (q + span) * b.height, h = span * b.height;
        const bool last = q + span >= b.storeys;
        if (q > 0 && !whole && n > 2) { if (i0 > 0) i0 = std::clamp(i0 + r.in(-1, 1), 1, n - 1); if (i1 < n) i1 = std::clamp(i1 + r.in(-1, 1), 1, n - 1); if (i0 >= i1) { i0 = 0; i1 = 1; } }
        const int l = grid(b, i0), rr = grid(b, i1), w = rr - l;
        const int door = q == 0 && b.legs == 0 ? (i0 == 0 ? 0 : i1 - 1) : -1;
        k.p.box(PLAY, l, y, w, h, s.wall).runs(PLAY, l, y, w, h, {s.wall}, aged, k.wear() * 0.7, seed + static_cast<uint64_t>(q));
        if (s.era == Era::Civic) for (int v = y + 11, c = 0; v < y + h; v += 12, ++c) { k.p.box(PLAY, l, v, w, 1, joint); for (int a = l + (c % 2 ? 9 : 20); a < rr; a += 23) k.p.box(PLAY, a, v - 11, 1, 11, joint); }
        if (s.era == Era::Concrete && s.panel != 0) k.p.box(PLAY, l, y + h - (span > 1 ? 13 : 15), w, span > 1 ? 13 : 15, s.panel).stain(PLAY, l, y + h - 15, w, 15, {s.panel}, s.wall, k.wear() * 0.3, seed ^ 3, 9, 6);
        if (s.era == Era::Concrete) { k.p.box(PLAY, l, y + h - 9, w, 1, joint); for (int i = i0; i < i1; ++i) { const int a = grid(b, i), bw = grid(b, i + 1) - a; k.p.box(PLAY, a, y, 1, h, joint); for (int c = a + 7; c < a + bw - 4; c += 12) k.p.box(PLAY, c, y + 5, 1, 1, joint).box(PLAY, c, y + h - 5, 1, 1, joint); } }
        for (int i = i0; i < i1; ++i) {
            const int a = grid(b, i), bw = grid(b, i + 1) - a;
            const bool lost = r.chance(0.05 + k.wear() * 0.10);
            const double turn = r.u();
            const Room use = b.rooms[static_cast<std::size_t>(std::min(q, 7))];
            if (i == renewed && n > 3 && s.era != Era::Concrete) {                                    // rebuilt after some accident, by whoever was there
                k.p.box(PLAY, a + 1, y, bw - 2, h, s.era == Era::Masonry ? (s.wall == ink::RED ? ink::BRICK : ink::RED) : ink::PALE).box(PLAY, a + 1, y, 2, h, ink::CONC).box(PLAY, a + bw - 3, y, 2, h, ink::CONC).box(PLAY, a + 1, y, bw - 2, 4, ink::CONC);
            }
            if (i == door && span == 1) continue;
            Opening o = opening(k, b, q, span, i);
            if (i == door) o.h -= 30;
            if (q * n + i == blind && s.era != Era::Concrete) { k.p.box(PLAY, o.u - 2, o.y - 1, o.w + 4, o.h + 3, s.trim).box(PLAY, o.u, o.y + 2, o.w, o.h - 2, s.era == Era::Masonry ? ink::KILN : ink::CONC); continue; }
            face_of(k, o, use, lost ? 0.99 : turn, hash(seed, i, q, 87));
        }
        if (s.era != Era::Concrete) for (int i = i0; i <= i1; ++i) {
            const int a = std::min(grid(b, i), rr) - (i == i0 ? 0 : i == i1 ? 7 : 3);
            if (s.era == Era::Civic) { k.p.box(PLAY, a, y, 7, h, s.frame).box(PLAY, a, y, 1, h, ink::SCORED).box(PLAY, a + 6, y, 1, h, ink::IRON); for (int v = y + 5; v < y + h - 3; v += 6) k.p.box(PLAY, a + 3, v, 1, 1, ink::IRON); }     // the skeleton shows, rivets and all
            else if (i == i0 || i == i1) k.p.box(PLAY, a, y, 7, h, s.trim);
            else if (span > 1) k.p.poly(PLAY, {{a - 1.0, y + 14.0}, {a + 8.0, y + 14.0}, {a + 10.0, y + h + 0.0}, {a - 3.0, y + h + 0.0}}, s.wall).box(PLAY, a - 2, y + 12, 11, 3, s.trim);      // a pier that thickens as it comes down
        }
        if (q > 0) k.p.box(PLAY, l, y + h - 2, w, s.era == Era::Concrete ? 6 : 3, s.trim);
        else if (b.legs == 0) {
            k.p.box(PLAY, l, low - 11, w, 11, s.plinth).box(PLAY, l, low - 12, w, 1, s.trim).stain(PLAY, l, low - 26, w, 26, {s.wall, s.plinth}, ink::MOSSCOB, k.wear() * 0.16, seed ^ 5, 13, 9);
            door_leaf(k, grid(b, door), grid(b, door + 1) - grid(b, door), low);
        }
        // Mending shows. Iron ties pull a bulging wall back to its floors; spalled concrete is cut out and faced again.
        if (s.era == Era::Masonry && q > 0 && k.wear() > 0.25) for (int i = i0 + 1; i < i1; i += 2) { const int c = grid(b, i), v = y + h + 1; k.p.line(PLAY, c - 4, v - 4, c + 5, v + 5, 2, ink::IRON).line(PLAY, c + 5, v - 4, c - 4, v + 5, 2, ink::IRON); }
        if (s.era == Era::Concrete) for (int i = i0; i < i1; ++i) { const auto g = hash(seed, i, q, 93); if (unit(g) < k.wear() * 0.4) { const int a = grid(b, i) + 2 + static_cast<int>(g % 9U), pw = 10 + static_cast<int>(g >> 8 & 15U); k.p.box(PLAY, a, y + 1, pw, 8, ink::PALE); if ((g >> 20 & 1U) != 0U) for (int v = y + 2; v < y + 9; v += 3) k.p.box(PLAY, a + 1, v, pw - 2, 1, ink::RUST); } }
        if (last) { k.p.box(PLAY, l - 1, top - 3, w + 2, 5, s.cap); }
        for (const int e : {i0 > 0 ? l : -1, i1 < n ? rr : -1}) if (e >= 0 && s.era != Era::Concrete) {
            const int course = s.era == Era::Masonry ? 4 : 12;
            for (int v = y; v < y + h; v += course) { const int t = s.era == Era::Masonry ? 2 + (v / 4 % 2) * 4 + static_cast<int>(hash(seed, v, e, 92) % 3) : static_cast<int>(hash(seed, v, e, 92) % 3) * 6; if (t > 0) k.p.clear(e == l ? e : e - t, v, t, std::min(course, y + h - v)); }
        }
        q += span;
    }
}
// A shut door in a wall that carries. It fills the opening, so the load goes straight down; take the leaf out and it is a way through.
void leaf(const Kit& k, int u, int w, int floor) {
    const auto& s = k.s;
    k.p.box(PLAY, u, floor - 30, w, 30, s.era == Era::Masonry ? ink::FLAKE : s.metal).box(PLAY, u, floor - 32, w, 2, s.trim).box(PLAY, u, floor - 16, w, 1, ink::IRON).box(PLAY, u + w / 2, floor - 14, 1, 2, ink::BRASS);
}
void block(const Kit& k, const Block& b, uint64_t seed) {
    const int top = block_top(b), n = bays(b), low = base_of(b);
    if (k.net != nullptr && b.clad_b > b.clad_a) {
        k.mounts(b.u, top, b.w, b.storeys * b.height);
        for (int q = b.hall > 1 ? b.hall : 0; q < b.storeys; ++q) for (int i = 0; i < n; ++i) { const Opening o = opening(k, b, q, 1, i); k.around(o.u - 3, o.y - 3, o.w + 6, o.h + 6); }
    }
    if (!k.sees(b.u - 110, top - 120 - b.w / 2, b.w + 220, kDepth)) return;
    const auto& s = k.s;
    Rng r(seed);
    const int thick = s.era == Era::Concrete ? 8 : s.era == Era::Civic ? 5 : 6;                       // column seen behind the rooms
    // Of the lines between the ends, one in every hundred-odd cells carries all the way down. The others only brace.
    const int every = std::max(1, 118 * n / std::max(1, b.w));
    const auto carries = [&](int i) { return i > 0 && i < n && i % every == 0 && n - i >= (every + 1) / 2; };
    const auto bearing = [&](int i) { return i > 0 && i < n && (carries(i) || (s.era == Era::Masonry ? i % 2 == 0 : s.era == Era::Civic ? i % 4 == 2 : i == n / 2 || i == n / 2 + 1)); };
    k.p.clear(b.u, top, b.w, b.storeys * b.height);
    if (b.legs > 0) {                                                                                 // lifted off the ground on raking columns
        k.p.clear(b.u, low, b.w, b.legs);
        for (int i = 0; i <= n; i += 2) {
            const int c = std::clamp(grid(b, i), b.u + 12, b.u + b.w - 12);
            for (const int side : {-1, 1}) k.p.line(i % 4 == 0 ? PLAY : REAR, c, b.floor, c + side * 13, low + 8, 6, s.slab);
            k.p.box(PLAY, c - 7, b.floor - 5, 14, 6, s.plinth);
        }
    }
    // Rooms, seen against the far wall with its windows in the same bays as those of the street front.
    for (int q = 0; q < b.storeys;) {
        const int span = q == 0 && b.hall > 1 ? b.hall : 1, y = low - (q + span) * b.height, h = span * b.height, t = wall_at(k, b, q);
        const bool open_air = low - q * b.height <= k.natural(b.u + b.w / 2) + 8;
        std::vector<Opening> lights;
        if (open_air) for (int i = 0; i < n; ++i) lights.push_back(opening(k, b, q, span, i));
        const Room main = b.rooms[static_cast<std::size_t>(std::min(q, 7))];
        room(k, b.u + (b.join_a ? 0 : t), y, b.w - (b.join_a ? 0 : t) - (b.join_b ? 0 : t), h, main, r.next(), open_air ? &lights : nullptr);
        for (int i = 1; i < n; ++i) {
            const int c = grid(b, i);
            k.p.box(REAR, c - thick / 2, y, thick, h, s.frame).box(REAR, c - thick / 2, y, 1, h, s.trim);
            if (s.era == Era::Concrete) k.p.poly(REAR, {{c - 12.0, y + 8.0}, {c + 12.0, y + 8.0}, {c + 4.0, y + 18.0}, {c - 4.0, y + 18.0}}, s.frame);
            if (s.era == Era::Civic) k.p.line(REAR, c - 13, y + 7, c - 2, y + 20, 2, s.frame).line(REAR, c + 13, y + 7, c + 2, y + 20, 2, s.frame);
            if (span > 1 && carries(i) && b.w > 190 && i == (n + 1) / 2) { k.p.box(PLAY, c - 5, y, 10, h, s.era == Era::Masonry ? s.wall : s.frame).box(PLAY, c - 5, y, 2, h, s.trim).box(PLAY, c - 9, y, 18, 5, s.trim).box(PLAY, c - 8, y + h - 7, 16, 7, s.plinth); continue; }      // too wide to roof in one
            if (!bearing(i) || span > 1) continue;
            // Lines that hold the building square. Each leaves a doorway: an arch, a braced portal, or a slot between walls.
            const int door = 31;
            if (s.era == Era::Masonry) { k.p.box(PLAY, c - 5, y, 10, h - door, ink::BRICK); for (int a = -5; a < 5; ++a) k.p.box(PLAY, c + a, y + h - door, 1, R(std::abs(a + 0.5) * 0.7), ink::DRESS); }
            else if (s.era == Era::Civic) k.p.box(PLAY, c - 2, y, 5, h - door, s.frame).line(PLAY, c, y + 9, c - 16, y + 8, 2, s.frame).line(PLAY, c - 13, y + 7, c - 2, y + 17, 3, s.brace).line(PLAY, c + 14, y + 7, c + 3, y + 17, 3, s.brace);
            else k.p.box(PLAY, c - 3, y, 6, h - door, s.slab);
            if (carries(i)) leaf(k, s.era == Era::Masonry ? c - 5 : s.era == Era::Civic ? c - 2 : c - 3, s.era == Era::Masonry ? 10 : s.era == Era::Civic ? 5 : 6, y + h);
        }
        q += span;
    }
    // Floors, end walls and what they rest on.
    for (int q = 0; q <= b.storeys; ++q) {
        if (q > 0 && q < b.hall) continue;
        const int y = low - q * b.height, j = q > 0 && q < b.storeys ? b.jut : 0;
        deck(k, b, b.u - j, b.w + 2 * j, y);
        if (j > 0) { rail(k, REAR, b.u - j, y, j); rail(k, REAR, b.u + b.w, y, j); }
        if (q > 0) for (int i = 0; i < n; ++i) for (int a = grid(b, i) + 9; a < grid(b, i + 1) - 6; a += 12) k.p.box(REAR, a, y + 7, 3, 3, s.frame);
    }
    constexpr int door = 30;
    for (const int side : {0, 1}) {
        if (side ? b.join_b : b.join_a) continue;
        const int ground = k.finished(side ? b.u + b.w + 6 : b.u - 6);
        for (int q = 0; q < b.storeys; ++q) {
            const int t = wall_at(k, b, q), a = side ? b.u + b.w - t : b.u, fl = low - q * b.height;
            k.p.box(PLAY, a, fl - b.height, t, b.height, s.era == Era::Concrete ? s.slab : s.wall);
            if (s.era == Era::Civic) k.p.box(PLAY, side ? a : a + t - 3, fl - b.height, 3, b.height, s.frame);           // steel inside, stone out
            if (q > 0 && q < b.hall) continue;
            if (std::abs(ground - fl) < 7) { leaf(k, a, t, fl); k.p.box(PLAY, a - (side ? 0 : 2), fl - door - 4, t + 2, 4, s.trim); }
            else if (fl < ground - 6 && (q > 0 || b.legs > 0)) k.p.box(PLAY, a + 1, fl - b.height + 13, t - 2, b.height - 26, ink::PANE).box(PLAY, a, fl - b.height + 10, t, 3, s.trim).box(PLAY, a, fl - 14, t, 2, s.trim);
        }
        const int t = wall_at(k, b, 0), a = side ? b.u + b.w - t : b.u;
        if (b.legs == 0) k.p.box(PLAY, a - (side ? 0 : 2), low - 8, t + 2, 8, s.plinth);
        if (b.legs == 0 && std::abs(ground - low) < 7) leaf(k, a, t, low);
        if (s.era == Era::Masonry && b.hall > 1 && b.legs == 0) {                                       // a tall wall leans on buttresses
            const int g = std::min(ground, low), hh = b.hall * b.height;
            if (g > low - hh * 2 / 3) k.p.poly(PLAY, {{side ? b.u + b.w + 0.0 : b.u + 0.0, low - hh * 0.8}, {side ? b.u + b.w + 6.0 : b.u - 6.0, low - hh * 0.66}, {side ? b.u + b.w + 14.0 : b.u - 14.0, g + 3.0}, {side ? b.u + b.w + 0.0 : b.u + 0.0, g + 3.0}}, s.wall).line(PLAY, side ? b.u + b.w + 0 : b.u, low - hh * 0.8, side ? b.u + b.w + 6 : b.u - 6, low - hh * 0.66, 3, s.trim);
        }
    }
    int bottom = low + 8;
    for (int q = 0; q < b.cellars && b.legs == 0; ++q) {                                               // dug out below, walled against the earth
        constexpr int deep = 42;
        k.p.box(PLAY, b.u - 3, bottom, b.w + 6, deep + 9, s.hold).clear(b.u + 7, bottom, b.w - 14, deep);
        const Room use = r.pick(std::array<Room, 5>{Room::Boilers, Room::Pipes, Room::Store, Room::Vats, Room::Pumps});
        room(k, b.u + 7, bottom, b.w - 14, deep, use, r.next(), nullptr);
        for (int i = 0; i < n; ++i) {
            const int a = grid(b, i), e = grid(b, i + 1);
            if (s.era == Era::Masonry) for (int c = std::max(a, b.u + 7); c < std::min(e, b.u + b.w - 7); ++c) { const double v = (c + 0.5 - (a + e) / 2.0) / ((e - a) / 2.0); k.p.box(PLAY, c, bottom, 1, R(14 * (1 - std::sqrt(std::max(0.0, 1 - v * v)))), ink::BRICK); }
            if (i > 0) k.p.box(REAR, a - 5, bottom, 10, deep, s.dim).box(REAR, a - 5, bottom, 2, deep, s.trim);
            if (carries(i)) { k.p.box(PLAY, a - 5, bottom, 10, deep, s.hold); leaf(k, a - 5, 10, bottom + deep); }
        }
        k.p.box(PLAY, b.u - 3, bottom + deep, b.w + 6, 9, s.slab).box(PLAY, b.u + 7, bottom + deep, b.w - 14, 2, s.lip).clear(b.u + 14, bottom - 9, 24, 23);
        ladder(k, REAR, b.u + 20, bottom - 8, deep + 8);
        bottom += deep + 9;
    }
    if (b.footings) for (int i = 0; i <= n; ++i) {
        if (b.legs > 0 ? i % 2 != 0 : s.era == Era::Masonry && i > 0 && i < n && !bearing(i)) continue;
        ground_line(k, i == 0 ? b.u + 4 : i == n ? b.u + b.w - 4 : grid(b, i), b.legs > 0 ? b.floor + 1 : bottom, std::min(8, b.storeys));
    }
    roof(k, b, r.next());
    facade(k, b, r.next());
}

// ---- masses. The outline comes first: what a building is for decides how it stands.
enum class Mass : std::uint8_t { Slab, Steps, Podium, Court, Stilts, Bridge, Row, Nave };
struct Brief {
    int u, w, floor, storeys, height, bay;
    double clad_a, clad_b;
    std::array<Room, 8> rooms;
    Room great = Room::Engine;                  // what its tall room is for, when it has one
    int cellars = 0;
    bool footings = true;
};
Block block_of(const Brief& q) {
    Block b{};
    b.u = q.u; b.w = q.w; b.floor = q.floor; b.storeys = q.storeys; b.height = q.height; b.bay = q.bay;
    b.clad_a = q.clad_a; b.clad_b = q.clad_b; b.rooms = q.rooms; b.cellars = q.cellars; b.footings = q.footings;
    b.beat = hash(static_cast<uint64_t>(q.u + 4096), q.w, q.floor, 89) | 1U;
    return b;
}
Roof any_roof(const Kit& k, Rng& r) {
    if (k.roof >= 0) { (void)r.next(); return static_cast<Roof>(k.roof); }
    constexpr std::array<std::array<Roof, 5>, kEras> own{{{Roof::Flat, Roof::Saw, Roof::Gable, Roof::Shed, Roof::Lantern}, {Roof::Bare, Roof::Saw, Roof::Flat, Roof::Shed, Roof::Bare}, {Roof::Flat, Roof::Shells, Roof::Bare, Roof::Flat, Roof::Shed}}};
    return r.pick(own[static_cast<std::size_t>(k.s.era)]);
}
// Later storeys on an older house. Its walls were never meant for them, so the new frame brings its own columns down
// through the old rooms to footings of their own, and a deep girder gathers the load on the way.
void raise(const Kit& k, const Block& host, int storeys, uint64_t seed) {
    Rng r(seed);
    Block up = host;
    const Kit later = k.in_era(r.next(), 1.0);
    const int in = r.in(-10, host.w / 6), out = r.in(4, host.w / 5);
    up.u = host.u + in; up.w = std::max(56, host.w - in - out); up.floor = block_top(host) - 16; up.storeys = storeys; up.hall = 0; up.cellars = 0; up.footings = false; up.height = r.in(40, 47); up.bay = r.in(38, 58); up.legs = 0;
    up.join_a = up.join_b = false;
    up.roof = any_roof(later, r); up.rise = 20;
    up.clad_a = r.chance(0.5) ? 0 : 0.4; up.clad_b = up.clad_a + 0.6;
    for (auto& m : up.rooms) m = small_use(r);
    const int girder = up.floor + 8, roof_ = block_top(host);
    truss(later, PLAY, up.u, girder, up.w, roof_ - girder + 1, 22, later.s.frame, later.s.brace);
    for (int i = 0; i <= bays(up); i += std::max(1, bays(up))) {                                       // the two lines that go all the way
        const int c = std::clamp(grid(up, i), host.u + 16, host.u + host.w - 16);
        later.p.box(REAR, c - 5, roof_, 10, host.floor - roof_, later.s.frame).box(REAR, c - 5, roof_, 2, host.floor - roof_, later.s.accent);
        for (int v = roof_ + 14; v < host.floor; v += 30) later.p.box(REAR, c - 7, v, 14, 4, later.s.brace);
        if (host.footings) later.p.box(PLAY, c - 4, host.floor + 8 + host.cellars * 51, 8, std::max(20, k.rock(c) + 34 - host.floor - 8 - host.cellars * 51), ink::CONC);
    }
    block(later, up, r.next());
}
void mass(const Kit& k, const Brief& q, Mass m, uint64_t seed) {
    Rng r(seed);
    Block b = block_of(q);
    const bool turn = r.chance(0.5);
    b.storeys = std::max(1, R(b.storeys * k.land.s.skyline));
    // Leave the sky some room.
    while (b.storeys > 1 && b.floor - b.storeys * b.height < 92) --b.storeys;
    switch (m) {
    case Mass::Steps: {                                            // each part a storey or two lower than the one it leans on
        const int n = q.w > 210 ? 3 : 2, cut = std::max(1, b.storeys / n);
        for (int i = 0; i < n; ++i) {
            const int j = turn ? n - 1 - i : i;
            Block part = b;
            part.u = b.u + b.w * j / n; part.w = b.u + b.w * (j + 1) / n - part.u;
            part.storeys = std::max(1, b.storeys - i * cut);
            part.join_a = j > 0; part.join_b = j + 1 < n;
            if (part.storeys > (i + 1 < n ? std::max(1, b.storeys - (i + 1) * cut) : 0)) (turn ? part.join_a : part.join_b) = false;     // the taller one keeps its wall
            part.roof = i == 0 ? any_roof(k, r) : r.chance(0.5) ? Roof::Flat : Roof::Shed; part.rise = 16; part.turn = turn;
            part.clad_a = 0; part.clad_b = r.chance(clamp01(0.25 + q.clad_b - q.clad_a)) ? 1 : 0;
            block(k, part, r.next());
        }
        return;
    }
    case Mass::Podium: {
        Block low = b, high = b;
        low.storeys = std::max(1, std::min(2, b.storeys - 1)); low.roof = Roof::Flat; low.hall = low.storeys > 1 && r.chance(0.5) ? 2 : 0; if (low.hall) low.rooms[0] = q.great;
        high.w = std::max(64, b.w * r.in(34, 48) / 100); high.u = turn ? b.u + b.w - high.w - r.in(0, 14) : b.u + r.in(0, 14);
        high.floor = block_top(low); high.storeys = std::max(1, b.storeys - low.storeys); high.cellars = 0; high.footings = false; high.roof = any_roof(k, r); high.rise = 18; high.clad_a = 0; high.clad_b = r.chance(0.6) ? 1 : 0.5;
        block(k, low, r.next());
        for (int i = 0; i <= bays(high); ++i) { const int c = std::clamp(grid(high, i), high.u + 4, high.u + high.w - 5); k.p.box(REAR, c - 5, block_top(low), 10, low.floor - block_top(low), k.s.frame).box(REAR, c - 5, block_top(low), 2, low.floor - block_top(low), k.s.trim); }
        block(k, high, r.next());
        return;
    }
    case Mass::Court: {                                            // two wings, and between them a hall under glass
        Block a = b, c = b, mid = b;
        a.w = c.w = std::max(54, b.w * 3 / 10); c.u = b.u + b.w - c.w; mid.u = a.u + a.w; mid.w = c.u - mid.u;
        mid.storeys = std::max(2, b.storeys * 6 / 10); mid.hall = mid.storeys; mid.roof = k.s.era == Era::Concrete ? Roof::Shells : Roof::Glass; mid.join_a = mid.join_b = true; mid.clad_a = mid.clad_b = 0; mid.rooms[0] = q.great;
        a.roof = any_roof(k, r); c.roof = a.roof; a.rise = c.rise = 18; c.turn = true;
        const int less = r.in(0, 2);
        c.storeys = std::max(1, b.storeys - less);
        a.clad_a = c.clad_a = 0; a.clad_b = r.chance(0.6) ? 1 : 0; c.clad_b = a.clad_b > 0 ? 0 : 1;
        block(k, mid, r.next()); block(k, a, r.next()); block(k, c, r.next());
        return;
    }
    case Mass::Stilts: b.legs = 40; b.storeys = std::max(1, b.storeys - 1); b.cellars = 0; b.jut = k.s.era == Era::Concrete ? 9 : 0; b.roof = Roof::Flat; block(k, b, r.next()); return;
    case Mass::Bridge: {                                           // two towers and a few storeys that span from one to the other
        Block a = b, c = b, top = b;
        a.w = c.w = std::max(48, b.w / 5); c.u = b.u + b.w - c.w;
        a.storeys = c.storeys = std::max(3, b.storeys); a.clad_a = c.clad_a = 0; a.clad_b = 1; c.clad_b = r.chance(0.5) ? 1 : 0;
        const int up = std::max(1, a.storeys / 3);
        top.u = a.u + a.w; top.w = c.u - top.u; top.floor = b.floor - (a.storeys - up) * b.height; top.storeys = up; top.join_a = top.join_b = true; top.footings = false; top.cellars = 0; top.hall = 0;
        a.roof = c.roof = top.roof = Roof::Flat;
        truss(k, PLAY, top.u, top.floor + 8, top.w, 18, 24, k.s.frame, k.s.brace);
        block(k, top, r.next()); block(k, a, r.next()); block(k, c, r.next());
        return;
    }
    case Mass::Row: {                                              // narrow houses, each with its own gable and its own idea of height
        const int n = std::max(2, b.w / 66);
        for (int i = 0; i < n; ++i) {
            Block h = b;
            h.u = b.u + b.w * i / n; h.w = b.u + b.w * (i + 1) / n - h.u; h.bay = h.w / 2; h.height = b.height + r.in(-3, 3); h.storeys = std::max(1, b.storeys + r.in(-1, 1)); h.hall = 0;
            h.roof = r.pick(std::array<Roof, 4>{Roof::Shed, Roof::Flat, Roof::Gable, Roof::Shed}); h.rise = 22; h.turn = r.chance(0.5);
            const bool open = r.chance(1 - clamp01(q.clad_b - q.clad_a + 0.15));
            h.clad_a = 0; h.clad_b = open ? 0 : 1;
            const Kit own = k.in_era(r.next(), 0.25);
            block(own, h, r.next());
        }
        return;
    }
    case Mass::Nave: {                                             // one great room with lower aisles against it
        Block mid = b, a = b, c = b;
        a.w = c.w = std::max(42, b.w / 5); c.u = b.u + b.w - c.w; mid.u = a.u + a.w; mid.w = c.u - mid.u;
        mid.storeys = std::max(3, b.storeys); mid.hall = mid.storeys; mid.rooms[0] = q.great; mid.roof = k.s.era == Era::Masonry ? Roof::Lantern : k.s.era == Era::Civic ? Roof::Barrel : Roof::Shells; mid.join_a = mid.join_b = true;
        a.storeys = c.storeys = std::max(1, mid.storeys - 2); a.roof = c.roof = Roof::Shed; a.rise = c.rise = 20; a.turn = true; a.clad_a = c.clad_a = 0; a.clad_b = 1; c.clad_b = r.chance(0.5) ? 1 : 0;
        block(k, a, r.next()); block(k, c, r.next()); block(k, mid, r.next());
        // Above the aisles the great room has walls of its own, on the columns that part it from them.
        for (const int e : {mid.u, mid.u + mid.w - 6}) { const int y0 = block_top(mid), y1 = block_top(a) - 2; k.p.box(PLAY, e, y0, 6, y1 - y0, k.s.wall); for (int v = y0 + 8; v < y1 - 24; v += 26) k.p.box(PLAY, e, v, 6, 18, ink::PANE); k.p.box(REAR, e, y1, 6, b.floor - y1, k.s.frame); }
        return;
    }
    case Mass::Slab: break;
    }
    if (b.roof == Roof::Flat) b.roof = any_roof(k, r);
    b.rise = 20; b.turn = turn;
    if (b.storeys > 2 && b.hall == 0 && r.chance(0.3)) { b.hall = 2; b.rooms[0] = q.great; }
    const int extra = r.in(1, 2);
    const bool grown = b.w >= 90 && block_top(b) > 190 && r.chance(0.6 * k.land.s.mixing);
    if (grown) b.roof = Roof::Flat;
    block(k, b, r.next());
    if (grown) raise(k, b, extra, r.next());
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
