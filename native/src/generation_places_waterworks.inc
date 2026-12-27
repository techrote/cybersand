// Water is caught high, held by a dam, cleaned in basins that step down the bank, and leaves by the river.
// Every level follows from the reservoir: a basin stands exactly as much lower as the water needs to get there.
enum class Unit : std::uint8_t { Settle, Filter, Well, Pumps };
struct Process { Unit kind; int u0, u1, deck, water, bed; };
struct Works { int head, dam, height, crest, toe, river0, river1, river, drop; std::vector<Process> units; };
Works works_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 110));
    Works q{};
    const int L = t.len();
    q.head = t.top() + 12;
    q.height = r.in(118, 158);
    q.dam = R(L * r.range(0.22, 0.31));
    q.crest = q.head - 13;
    q.toe = q.head + q.height;
    int u = q.dam + 22 + R(q.height * 0.62) + r.in(58, 76), deck = q.toe - 6;
    q.river0 = R(L * r.range(0.79, 0.83));
    const int room_for = q.river0 - u;
    std::vector<Unit> chain;
    if (room_for > 640) chain = {Unit::Settle, Unit::Settle, Unit::Filter, Unit::Pumps};
    else if (room_for > 430) chain = r.chance(0.5) ? std::vector<Unit>{Unit::Settle, Unit::Filter, Unit::Pumps} : std::vector<Unit>{Unit::Settle, Unit::Well, Unit::Pumps};
    else chain = {Unit::Filter, Unit::Pumps};
    if (chain.size() == 4 && r.chance(0.4)) chain[1] = Unit::Well;
    std::vector<double> w;
    double sum = 0;
    for (const auto kind : chain) { w.push_back(kind == Unit::Settle ? r.range(0.9, 1.2) : kind == Unit::Well ? 1.15 : kind == Unit::Filter ? r.range(1.1, 1.35) : r.range(1.35, 1.6)); sum += w.back(); }
    q.drop = r.in(24, 38);
    for (std::size_t i = 0; i < chain.size(); ++i) {
        const int e = i + 1 == chain.size() ? q.river0 : u + R(room_for * w[i] / sum);
        q.units.push_back({chain[i], u, e, deck, deck + 9, deck + 9 + (chain[i] == Unit::Settle ? r.in(44, 58) : 26)});
        u = e; deck += q.drop;
    }
    q.river1 = R(L * 0.955);
    q.river = std::max(t.toe() + 26, deck - q.drop + 46);
    return q;
}
void plan_waterworks(const Settings& s, Site& t) {
    const Works q = works_of(s, t);
    const bool flip = !t.right;
    const auto world = [&](int u) { return flip ? t.x1 - u : t.x0 + u; };
    std::vector<Ctrl> nat{{0, static_cast<double>(t.top()), 1}, {q.dam * 0.30, q.head - 6.0, 0.5}, {q.dam * 0.62, q.head + q.height * 0.55, 0.5}, {q.dam + 0.0, q.toe - 6.0, 0.2},
        {q.units.front().u0 + 0.0, q.toe - 10.0, 0.3}, {(q.units.front().u0 + q.river0) / 2.0, (q.toe + q.units.back().deck) / 2.0 - 16, 0.6}, {q.river0 - 6.0, q.units.back().deck + 4.0, 0.3},
        {q.river0 + 46.0, q.river + 54.0, 0.3}, {(q.river0 + q.river1) / 2.0 + 20, q.river + 46.0, 0.3}, {q.river1 + 0.0, q.river - 6.0, 0.4}, {static_cast<double>(t.len()), static_cast<double>(t.toe()), 1}};
    t.nat.clear();
    for (auto& c : nat) t.nat.push_back({static_cast<double>(world(R(c.x))), c.y, c.rough});
    if (flip) std::reverse(t.nat.begin(), t.nat.end());
    const auto cut = [&](int a, int b, int y) { const int l = std::min(world(a), world(b)), rr = std::max(world(a), world(b)); t.grade.push_back({l, rr, static_cast<double>(y), static_cast<double>(y)}); };
    cut(q.dam, q.units.front().u0, q.toe);
    for (const auto& b : q.units) cut(b.u0, b.u1, b.deck);
    cut(q.river0, q.river0 + 8, q.river + 50);
    t.anchors = {{"water", world(q.dam), q.head}, {"crest", world(q.dam + 10), q.crest}, {"water", world(q.river0 + 40), q.river},
        {"main", t.x0, main_level(s, t.k)}, {"main", t.x1, main_level(s, t.k + 1)}};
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
void draw_waterworks(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Works q = works_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const bool wet = land.s.water > 0;
    const auto& last = q.units.back();
    const int riser = last.u0 + 26, pump_floor = last.deck + 44;
    service_main(k, riser, 30);
    shaft(k, riser, pump_floor + 8, main_level(land.s, t.right ? t.k : t.k + 1) - 34, 30, false);

    // The dam. Upright to the water, sloped to the valley, hollow where somebody has to look at it.
    const int crest_w = 24, slope = R(q.height * 0.62), d = q.dam, base = q.toe + 16;
    const P body = s.era == Era::Masonry ? ink::DRESS : s.era == Era::Civic ? ink::PALE : ink::BOARD, heart = s.era == Era::Masonry ? ink::COBBLE : ink::CONC;
    // behind the section: the rest of the wall crossing the valley, its spillway bays running
    k.p.box(REAR, d, q.crest + 6, crest_w + slope + 34, q.height + 10, s.era == Era::Masonry ? ink::COBBLE : ink::SOOT);
    for (int i = 0; i < 4; ++i) {
        const int a = d + crest_w + 2 + i * 27;
        k.p.box(REAR, a, q.crest + 2, 5, q.height + 14, ink::DRESS).box(REAR, a - 2, q.crest, 9, 4, s.trim);
        if (wet && i != 1) k.p.box(REAR, a + 6, q.crest + 16, 19, q.height, ink::WATER).box(REAR, a + 9 + i, q.crest + 16, 2, q.height, ink::FLUTE).box(REAR, a + 17, q.crest + 16, 1, q.height, ink::EDGE);
        k.p.arc(REAR, a + 15.5, q.crest + 14, 11, 9, 3, ink::DRESS, -1, 0);
    }
    k.p.box(REAR, d + crest_w, q.crest - 1, slope + 40, 4, s.lip);
    rail(k, REAR, d + crest_w, q.crest - 1, slope + 40, 10);
    // section
    for (int y = q.crest; y < base; ++y) {
        const int step = std::max(0, y - q.crest - 14) / 9 * 9, w = crest_w + R(step * 0.68);
        k.p.box(PLAY, d, y, w, 1, body);
        if (w > 30) k.p.box(PLAY, d + 9, y, w - 20, 1, heart);
    }
    k.p.box(PLAY, d - 12, base - 8, crest_w + slope + 30, 14, body).box(PLAY, d - 8, base + 6, 9, 34, body).box(PLAY, d + 14, base + 6, 2, 60, ink::CONC).box(PLAY, d + 26, base + 6, 2, 46, ink::CONC);   // heel key and grout curtain
    k.p.box(PLAY, d - 3, q.crest - 4, crest_w + 6, 5, s.hold_cap).box(PLAY, d - 3, q.crest - 11, 4, 7, body).box(PLAY, d + crest_w - 1, q.crest - 11, 4, 7, body);
    for (int y = q.crest + 34, i = 0; y < base - 34; y += 44, ++i) {                                 // inspection galleries, stepping out with the wall
        const int w = 20 + i * 5, a = d + 10;
        k.p.box(PLAY, a - 3, y - 3, w + 6, 34, body).clear(a, y, w, 28).box(REAR, a, y, w, 28, s.dim).box(REAR, a, y + 20, w, 8, s.dado).box(REAR, a + w / 2 - 3, y + 2, 6, 2, s.lamp);
        pipe_h(k, REAR, a, y + 7, w, 4, s.metal, 14);
        if (i > 0) k.p.clear(a + 4, y - 16, 9, 18).box(REAR, a + 4, y - 16, 9, 16, s.dim), ladder(k, REAR, a + 5, y - 16, 44);
    }
    k.p.stain(PLAY, d, q.crest + 20, crest_w + slope, q.height, {body}, s.era == Era::Masonry ? ink::MOSSCOB : ink::SOOT, 0.12 + k.wear() * 0.3, r.next(), 5, 26);
    // stilling pool: the fall spends itself here before anything else may use the water
    const int p0 = d + crest_w + slope + 6, p1 = q.units.front().u0 - 10;
    if (p1 - p0 > 24) {
        k.p.box(PLAY, p0 - 6, q.toe, p1 - p0 + 12, 30, s.slab).clear(p0, q.toe - 2, p1 - p0, 26).box(REAR, p0, q.toe - 2, p1 - p0, 26, ink::SOOT);
        for (int u = p0 + 12; u < p1 - 8; u += 17) k.p.poly(PLAY, {{u + 0.0, q.toe + 24.0}, {u + 0.0, q.toe + 13.0}, {u + 4.0, q.toe + 13.0}, {u + 9.0, q.toe + 24.0}}, body);
        pour(k, p0, p1, q.toe + 5, q.toe + 24);
    }
    // the lake
    if (wet) for (int u = d - 1; u > 0; --u) { const int bed = k.finished(u); if (bed <= q.head) break; k.p.box(PLAY, u, q.head, 1, bed - q.head, ink::WATER, Wet); }
    {   // intake tower: draws from three depths, because the best water is seldom at one
        const int a = d - 48, w = 30, top = q.crest - 62, foot = std::max(q.head + 40, k.finished(a + w / 2) + 6);
        k.p.box(PLAY, a, top, w, foot - top, s.wall).clear(a + 7, top + 8, w - 14, foot - top - 18).box(REAR, a + 7, top + 8, w - 14, foot - top - 18, s.back).box(PLAY, a - 6, foot - 8, w + 12, 26, body);
        for (int i = 0; i < 3; ++i) { const int y = q.head + 14 + i * 26; if (y < foot - 24) k.p.box(PLAY, a - 3, y - 3, 10, 16, s.trim).clear(a - 3, y, 10, 10).box(PLAY, a, y, 1, 10, ink::GRATE).box(PLAY, a + 3, y, 1, 10, ink::GRATE); }
        if (wet) k.p.box(PLAY, a - 3, q.head + 14, 0, 0, 0), pour(k, a - 3, a + w - 7, q.head, foot);
        k.p.box(REAR, a + w / 2 - 1, top + 10, 2, foot - top - 24, ink::EDGE); valve(k, REAR, a + w / 2, top + 22, 6);
        k.p.box(PLAY, a - 2, q.crest - 8, w + 4, 4, s.trim).box(PLAY, a - 3, top - 2, w + 6, 5, s.cap);
        window(k, PLAY, a + 9, top + 14, 12, 26, ink::LIT);
        if (s.era == Era::Concrete) k.p.box(PLAY, a - 5, top - 7, w + 10, 5, s.roof);
        else k.p.poly(PLAY, {{a - 7.0, top - 2.0}, {a + w / 2.0, top - 34.0}, {a + w + 7.0, top - 2.0}}, s.roof).box(PLAY, a + w / 2 - 1, top - 48, 2, 15, s.accent);
        k.p.box(PLAY, a + w, q.crest - 4, d - a - w, 5, s.frame).box(PLAY, a + w, q.crest - 5, d - a - w, 1, s.lip);
        rail(k, REAR, a + w, q.crest - 4, d - a - w);
    }
    for (int u = d + crest_w + 20; u < d + crest_w + slope + 40; u += 52) lamp_post(k, u, q.crest - 1, 30);
    // The conduit: one falling line from the dam to the pumps, seen wherever the ground is open.
    int from = d + 26, level = q.toe - 26;
    for (std::size_t i = 0; i < q.units.size(); ++i) {
        const auto& b = q.units[i];
        const int w = b.u1 - b.u0;
        const bool end = i + 1 == q.units.size();
        const int next_deck = end ? q.river + 8 : b.deck + q.drop;
        retaining(k, b.u1, b.deck, end ? q.river + 44 : next_deck, r.next());
        const int inner1 = b.u1 - (s.era == Era::Masonry ? 26 : 20);
        const int under = b.bed + 8, gh = 36;                                                    // pipe gallery below the water
        if (b.kind != Unit::Pumps) {
            if (b.kind != Unit::Well) gallery(k, b.u0 + 8, inner1, under + gh, gh - 2, true, r.next());
            k.p.box(PLAY, b.u0 + 2, under, 6, gh + 5, s.slab).box(PLAY, inner1, under, 6, gh + 5, s.slab);
        }
        switch (b.kind) {
        case Unit::Settle: {
            k.p.box(PLAY, b.u0 + 2, b.deck - 2, inner1 - b.u0 + 4, b.bed - b.deck + 10, s.slab).clear(b.u0 + 10, b.deck - 2, inner1 - b.u0 - 10, b.bed - b.deck + 2);
            k.p.box(REAR, b.u0 + 10, b.deck + 2, inner1 - b.u0 - 10, b.bed - b.deck, s.era == Era::Masonry ? ink::GLAZE : ink::SOOT);
            for (int u = b.u0 + 34; u < inner1 - 10; u += 40) k.p.box(REAR, u, b.deck, 5, b.bed - b.deck, s.dim);
            k.p.poly(PLAY, {{b.u0 + 10.0, b.bed - 14.0}, {b.u0 + 44.0, b.bed + 1.0}, {b.u0 + 10.0, b.bed + 1.0}}, s.slab).poly(PLAY, {{inner1 + 0.0, b.bed - 9.0}, {inner1 + 0.0, b.bed + 1.0}, {inner1 - 60.0, b.bed + 1.0}}, s.slab);
            k.p.box(PLAY, b.u0 + w / 2, b.deck - 2, 4, b.bed - b.deck - 14, s.plinth);              // baffle: slows the water, lets the clear part under
            pour(k, b.u0 + 10, inner1, b.water, b.bed);
            k.p.box(PLAY, b.u0 - 1, b.deck - 6, 14, 5, s.lip).box(PLAY, inner1 - 3, b.deck - 6, 14, 5, s.lip);
            rail(k, REAR, b.u0 + 12, b.deck - 2, inner1 - b.u0 - 12);
            const int m = b.u0 + w / 3;                                                                // sludge bridge on rails
            truss(k, REAR, m, b.deck - 24, 74, 13, 14, s.frame, s.brace);
            k.p.box(REAR, m + 4, b.deck - 11, 4, 9, s.frame).box(REAR, m + 66, b.deck - 11, 4, 9, s.frame).box(REAR, m + 30, b.deck - 40, 22, 16, s.accent).box(REAR, m + 34, b.deck - 37, 13, 7, ink::LIT).box(REAR, m + 14, b.deck - 11, 2, b.bed - b.deck, s.frame);
            break;
        }
        case Unit::Filter: {
            Block h{};
            h.u = b.u0 + 4; h.w = inner1 - b.u0 - 2; h.floor = b.deck; h.storeys = 2; h.hall = 2; h.height = r.in(44, 52); h.bay = 38; h.footings = false;
            h.roof = s.era == Era::Concrete ? Roof::Saw : r.chance(0.5) ? Roof::Barrel : Roof::Lantern;
            h.clad_a = 0; h.clad_b = clamp01(land.s.cladding * 1.1); h.rooms[0] = Room::Bare;
            k.p.box(PLAY, b.u0 + 2, b.deck + 6, inner1 - b.u0 + 4, b.bed - b.deck + 2, s.slab);
            block(k, h, r.next());
            const int n = std::max(2, (h.w - 24) / 52), bw = (h.w - 24) / n;
            for (int i2 = 0; i2 < n; ++i2) {                                                        // beds: water over sand over gravel over drains
                const int a = h.u + 12 + i2 * bw + 5, e = bw - 10;
                k.p.clear(a, b.deck, e, b.bed - b.deck).box(REAR, a, b.deck, e, b.bed - b.deck, ink::GLAZE).box(PLAY, a, b.bed - 14, e, 9, ink::CLAY).box(PLAY, a, b.bed - 5, e, 5, ink::GABION);
                pour(k, a, a + e, b.water - 3, b.bed);
                k.p.box(REAR, a + e / 2 - 3, b.bed + 8, 6, 14, ink::CUPIPE).box(REAR, a - 6, b.deck - 14, 2, 14, s.accent).box(REAR, a - 9, b.deck - 18, 8, 5, s.metal);
            }
            break;
        }
        case Unit::Well: {
            const int y = b.deck + 14, h = b.bed + 8 - y + 34;
            k.p.box(PLAY, b.u0 + 2, y - 8, inner1 - b.u0 + 4, h + 16, s.slab);
            vaults(k, b.u0 + 10, y, inner1 - b.u0 - 10, h, 46);
            pour(k, b.u0 + 10, inner1, y + h * 2 / 5, y + h);
            for (int u = b.u0 + 40; u < inner1 - 20; u += 78) k.p.box(REAR, u, b.deck - 20, 8, 20, s.metal).box(REAR, u - 3, b.deck - 24, 14, 5, s.roof).box(PLAY, u + 1, b.deck, 6, y - b.deck, 0);
            break;
        }
        case Unit::Pumps: {
            Block h{};
            h.u = b.u0 + 10; h.w = inner1 - b.u0 - 8; h.floor = pump_floor; h.height = 48; h.storeys = 4; h.hall = 3; h.bay = std::max(34, h.w / 5);
            h.roof = s.era == Era::Concrete ? Roof::Flat : r.chance(0.5) ? Roof::Lantern : Roof::Gable;
            h.rooms = {Room::Engine, Room::Engine, Room::Engine, Room::Switch, Room::Office, Room::Office, Room::Office, Room::Office};
            const double clad = clamp01(land.s.cladding * 0.9);
            h.clad_a = 1 - clad; h.clad_b = 1;
            h.cellars = 1;
            block(k, h, r.next());
            k.p.box(PLAY, h.u, b.deck, h.w, 1, 0).clear(riser, pump_floor, 30, 9);
            k.p.box(PLAY, riser, pump_floor, 30, 2, ink::GRATE);
            chimney(k, b.u0 - 14 + (i > 0 ? 0 : 30), b.deck - q.drop, r.in(190, 250), 26, r.next());
            break;
        }
        }
        // line to the next level
        const int to = b.kind == Unit::Pumps ? b.u0 + 60 : b.u0 + 14, in = b.kind == Unit::Pumps ? pump_floor - 20 : b.water + 6;
        k.p.line(REAR, from, level, to, in, 11, s.metal).line(REAR, from, level - 3, to, in - 3, 2, ink::EDGE);
        from = inner1 - 6; level = b.bed - 6;
    }
    // The river, and the far bank nobody had to build.
    if (wet) for (int u = q.river0; u < t.len(); ++u) { const int bed = k.finished(u); if (bed > q.river) k.p.box(PLAY, u, q.river, 1, bed - q.river, ink::WATER, Wet); else if (u > q.river0 + 60) break; }
    {
        const int y = q.river - 16;
        k.p.arc(PLAY, q.river0 - 2, y, 9, 13, 0, s.trim, -1, 1).box(PLAY, q.river0 - 20, y - 9, 24, 18, 0).box(REAR, q.river0 - 20, y - 9, 24, 18, ink::BASALT).box(PLAY, q.river0 - 20, y + 5, 22, 4, s.slab);
        if (wet) k.p.box(REAR, q.river0, y + 2, 6, 22, ink::WATER);
        for (int u = q.river1 - 90; u < q.river1 + 30; u += 13) { Rng h = k.rng(5, u); const int bed = k.finished(u); k.p.arc(PLAY, u, bed, h.in(6, 13), h.in(5, 9), 0, h.chance(0.5) ? ink::FACET : ink::DEEP); }
        for (int u = q.river1; u < t.len(); u += 30) { Rng h = k.rng(6, u); if (h.chance(0.7)) tree(c, REAR, k.x(u), k.natural(u) + 2, h.in(50, 104), h.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
        for (int u = 6; u < q.dam / 3; u += 30) { Rng h = k.rng(7, u); if (h.chance(0.7)) tree(c, REAR, k.x(u), k.natural(u) + 2, h.in(50, 110), h.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
    }
}
