// A valley and the ways people have found across it. Depth and width choose the bridge: arches where a pier can be built
// every few yards, a single rib or a pair of cantilevers where the river or bad ground leaves no room for one.
enum class Way : std::uint8_t { Arches, Rib, Cantilever, Stayed };
struct Valley { int a, b, deck, bed, water, r0, r1; Way way; std::vector<int> piers; int shelf_a, shelf_b, ya, yb; };
Valley valley_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 220));
    Valley q{};
    const int L = t.len();
    const double half = r.range(0.27, 0.36), mid = r.range(0.45, 0.55), lean = r.range(-0.12, 0.12);
    q.a = R(L * (mid - half)); q.b = R(L * (mid + half));
    q.deck = std::max(t.y0, t.y1) - r.in(2, 16);
    q.bed = std::min(760, q.deck + R(r.range(190, 330) * mixd(1, s.relief, 0.7)));
    q.water = q.bed - 26;
    const int w = q.b - q.a, rm = R(mixd(q.a, q.b, 0.5 + lean)), rw = r.in(70, 120);
    q.r0 = rm - rw / 2; q.r1 = rm + rw / 2;
    q.shelf_a = r.in(60, 120); q.shelf_b = r.in(60, 120);
    q.ya = q.deck + R((q.bed - q.deck) * r.range(0.45, 0.62)); q.yb = q.deck + R((q.bed - q.deck) * r.range(0.5, 0.7));
    const int deep = q.bed - q.deck;
    const double roll = r.u();
    if (t.era == Era::Masonry) q.way = Way::Arches;
    else if (t.era == Era::Civic) q.way = w < 620 || roll < 0.6 ? Way::Rib : Way::Cantilever;
    else q.way = deep > 230 && roll < 0.55 ? Way::Stayed : Way::Cantilever;
    if (t.form >= 0) q.way = static_cast<Way>(t.form);
    // Piers stand as far apart as the valley is deep, and never in the river if a longer span can miss it.
    const int span = std::clamp(R(deep * r.range(0.34, 0.50)), 62, 130);
    if (q.way == Way::Arches) { const int n = std::max(3, R(static_cast<double>(w + 60) / span)); for (int i = 1; i < n; ++i) q.piers.push_back(q.a - 30 + (w + 60) * i / n); }
    else if (q.way == Way::Rib) q.piers = {};
    else q.piers = {std::min(q.r0 - 40, q.a + w * 27 / 100), std::max(q.r1 + 40, q.b - w * 27 / 100)};
    return q;
}
void plan_crossing(const Settings& s, Site& t) {
    const Valley q = valley_of(s, t);
    t.form = static_cast<int>(q.way);
    const Lay lay{t, !t.right};
    const double e0 = t.right ? t.y0 : t.y1, e1 = t.right ? t.y1 : t.y0, D = q.bed - q.deck;
    lay.natural({{0, e0, 1}, {q.a - 34.0, q.deck + 2.0, 0.3}, {q.a + 22.0, q.deck + D * 0.2, 0.6}, {q.a + 70.0, q.ya - 4.0, 0.4}, {q.a + 70.0 + q.shelf_a, q.ya + 6.0, 0.3}, {q.r0 - 26.0, q.bed - 34.0, 0.4}, {(q.r0 + q.r1) / 2.0, q.bed + 10.0, 0.2},
        {q.r1 + 26.0, q.bed - 34.0, 0.4}, {q.b - 70.0 - q.shelf_b, q.yb + 6.0, 0.3}, {q.b - 70.0, q.yb - 4.0, 0.4}, {q.b - 22.0, q.deck + D * 0.22, 0.6}, {q.b + 34.0, q.deck + 2.0, 0.3}, {static_cast<double>(t.len()), e1, 1}});
    lay.cut(q.a + 58, q.a + 64 + q.shelf_a, q.ya);
    lay.cut(q.b - 64 - q.shelf_b, q.b - 58, q.yb);
    t.anchors = {{"crest", lay.x((q.a + q.b) / 2), q.deck}, {"water", lay.x((q.r0 + q.r1) / 2), q.water}};
}
void pier(const Kit& k, int plane, int u, int top, int w, double grow) {
    const auto& s = k.s;
    const int base = std::max(k.rock(u) + 12, top + 40);
    const double g = (base - top) * grow;
    const P body = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::PALE : s.slab, dark = s.era == Era::Masonry ? ink::KILN : ink::SOOT;
    k.p.poly(plane, {{u - w / 2.0, top + 0.0}, {u + w / 2.0, top + 0.0}, {u + w / 2.0 + g, base + 0.0}, {u - w / 2.0 - g, base + 0.0}}, body).poly(plane, {{u + w / 5.0, top + 0.0}, {u + w / 2.0, top + 0.0}, {u + w / 2.0 + g, base + 0.0}, {u + w / 5.0 + g * 0.4, base + 0.0}}, dark);
    for (int v = top + 40; v < base - 10; v += 46) k.p.box(plane, u - w / 2 - 2 - R((v - top) * grow), v, w + 4 + 2 * R((v - top) * grow), 4, s.trim);
    k.p.box(PLAY, u - w / 2 - 9 - R(g), base - 14, w + 18 + 2 * R(g), 22, s.plinth);
    for (int a = R(u - w / 2.0 - g); a < R(u + w / 2.0 + g); ++a) { const int e = std::max(k.finished(a) - 2, top); k.p.box(PLAY, a, e, 1, base - e, body); }       // what the ground hides of it is solid too
    if (base - k.finished(u) > 30) for (int a = -w / 2 - 4; a <= w / 2 + 2; a += 9) k.p.box(PLAY, u + a, base + 8, 4, 22, s.era == Era::Masonry ? ink::OAK : ink::CONC);
}
void arches(const Kit& k, int plane, double l, double e, int y, double rise, int over, P body, P ring) {
    const double m = (l + e) / 2, rx = (e - l) / 2;
    for (int u = R(l); u < R(e); ++u) { const double v = (u + 0.5 - m) / rx, h = rise * (1 - std::sqrt(std::max(0.0, 1 - v * v))); k.p.box(plane, u, y, 1, over + R(h), body).box(plane, u, y + over + R(h), 1, 4, ring); }
}
void draw_crossing(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Valley q = valley_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len(), a = q.a - 30, b = q.b + 30, y = q.deck, deep = q.bed - q.deck;
    const bool wet = land.s.water > 0;
    int low = (q.r0 + q.r1) / 2;
    for (int u = q.r0; u < q.r1; ++u) if (k.finished(u) > k.finished(low)) low = u;
    lake(k, low, q.b, q.water); lake(k, low - 1, q.a, q.water);
    const P body = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::PALE : s.slab, ring = s.era == Era::Masonry ? ink::DRESS : ink::CONC;
    switch (q.way) {
    case Way::Arches: {
        const int tiers = deep > 210 ? 2 : 1, lower = y + std::max(92, deep * 45 / 100);
        std::vector<int> line{a};
        line.insert(line.end(), q.piers.begin(), q.piers.end());
        line.push_back(b);
        for (const int u : q.piers) pier(k, REAR, u, y + 10, tiers > 1 ? 18 : 16, 0.035);
        for (std::size_t i = 0; i + 1 < line.size(); ++i) {
            const int l = line[i] + 8, e = line[i + 1] - 8;
            arches(k, REAR, l, e, y + 4, std::min(46.0, (e - l) * 0.5), 12, body, ring);
            if (tiers > 1 && std::min(k.finished(l), k.finished(e)) > lower + 40) { arches(k, REAR, l - 3, e + 3, lower, std::min(36.0, (e - l) * 0.42), 8, body, ring); k.p.box(REAR, l - 10, lower - 3, e - l + 20, 4, s.trim); rail(k, REAR, l - 8, lower - 3, e - l + 16, 9); }
        }
        // Where the land rises to meet them the arches are walled up and let: a workshop to every bay.
        for (std::size_t i = 0; i + 1 < line.size(); ++i) {
            const int l = line[i] + 10, w = line[i + 1] - 10 - l, g = std::min(k.finished(l), k.finished(l + w));
            if (g - y > 128 || g - y < 58 || w < 40) continue;
            k.p.box(PLAY, l - 4, g - 1, w + 8, 10, s.plinth).box(PLAY, l - 4, g - 46, w + 8, 6, s.trim).box(PLAY, l - 4, g - 40, 5, 40, body).box(PLAY, l + w - 1, g - 40, 5, 40, body).clear(l - 4, g - 30, 5, 30);
            const Room use = small_use(r);
            room(k, l, g - 40, w, 40, use, r.next(), nullptr);
        }
        break;
    }
    case Way::Rib: {
        const double m = (a + b) / 2.0, rx = (b - a) / 2.0 - 34, rise = std::min({200.0, rx * 0.52, static_cast<double>(std::min(k.natural(R(m - rx)), k.natural(R(m + rx))) - y) + 50}), crown = y + 16;
        for (int j = -1; j <= 1; j += 2) for (int i = 0; i < 60; ++i) {
            const double v = i / 60.0, w = (i + 1) / 60.0, y0 = crown + rise * v * v, y1 = crown + rise * w * w, d0 = 17 + 27 * v, d1 = 17 + 27 * w;
            k.p.line(REAR, m + j * v * rx, y0, m + j * w * rx, y1, 7, s.frame).line(REAR, m + j * v * rx, y0 + d0, m + j * w * rx, y1 + d1, 7, s.frame);
            if (i % 3 == 0) k.p.line(REAR, m + j * v * rx, y0 + (i % 2 ? d0 : 0), m + j * std::min(1.0, v + 0.05) * rx, crown + rise * (v + 0.05) * (v + 0.05) + (i % 2 ? 0 : d0), 2, s.brace);
        }
        for (int i = 1; i < 16; ++i) { const double v = -1 + 2.0 * i / 16, u = m + v * rx; if (rise * v * v > 6) k.p.box(REAR, R(u) - 3, y + 6, 7, R(12 + rise * v * v), s.frame).box(REAR, R(u) - 7, y + 6, 15, 4, s.frame); }
        // The thrust goes into the rock through hollow towers; somebody keeps the bridge from inside them.
        for (const int side : {-1, 1}) {
            const int u = R(m + side * rx), e = R(crown + rise) + 10;
            k.p.poly(PLAY, {{u - side * 6.0, e - 22.0}, {u + side * 60.0, e - 40.0}, {u + side * 60.0, e + 62.0}, {u + side * 12.0, e + 50.0}, {u - side * 6.0, e + 34.0}}, s.hold).poly(PLAY, {{u - side * 10.0, e - 24.0}, {u + side * 2.0, e - 28.0}, {u + side * 2.0, e + 38.0}, {u - side * 10.0, e + 34.0}}, s.plinth);
        }
        break;
    }
    case Way::Cantilever: {
        const int p0 = q.piers[0], p1 = q.piers[1], mid = (p0 + p1) / 2;
        const auto depth_at = [&](int u) { const int d = std::min(std::abs(u - p0), std::abs(u - p1)); const double reach = u < p0 ? p0 - a : u > p1 ? b - p1 : (p1 - p0) / 2.0, v = clamp01(1 - d / reach); return 12 + R(46 * v * v); };
        for (const int u : q.piers) pier(k, PLAY, u, y + depth_at(u), s.era == Era::Civic ? 24 : 16, 0.02);
        if (s.era == Era::Concrete) {                                   // a hollow box, deepest over its piers
            for (int u = a; u < b; ++u) { const int d = depth_at(u); k.p.box(PLAY, u, y + 6, 1, d, fmod_(u - a, 29) == 0 ? ink::SOOT : s.slab); if (d > 24) k.p.clear(u, y + 12, 1, d - 13).box(REAR, u, y + 12, 1, d - 13, fmod_(u - a, 29) < 3 ? s.slab : s.dim); }
            k.p.box(PLAY, mid - 2, y + 6, 4, 13, ink::RUBBER);
        } else {                                                        // the same shape in steel: arms that balance on their towers
            for (const int u : q.piers) { lattice(k, REAR, u, y + 4, 26, u, y - 88, 12, 3, s.frame, s.brace, 4); for (const int d : {-1, 1}) { const int e = d < 0 ? (u == p0 ? a : mid) : (u == p0 ? mid : b); k.p.line(REAR, u, y - 88, e, y - 8, 5, s.frame); for (int i = 1; i < 6; ++i) { const double v = i / 6.0; const int x = R(mixd(u, e, v)); k.p.box(REAR, x - 1, R(mixd(y - 88, y - 8, v)), 3, R(mixd(88, 8, v)) + depth_at(x) + 8, s.brace).line(REAR, x, mixd(y - 88, y - 8, v), mixd(u, e, v - 1.0 / 6), y + 4, 1, s.brace); } } }
            for (int u = a; u < b; ++u) k.p.box(REAR, u, y + 5 + depth_at(u), 1, 5, s.frame);
        }
        break;
    }
    case Way::Stayed: {
        const int p = r.chance(0.5) ? q.piers[0] : q.piers[1], h = std::min(y - 40, r.in(180, 240)), far_end = p == q.piers[0] ? b : a, near_end = p == q.piers[0] ? a : b, d = far_end > p ? 1 : -1;
        pier(k, PLAY, p, y + 8, 20, 0.016);
        k.p.poly(REAR, {{p - 11.0, y + 8.0}, {p - 5.0, y - h + 0.0}, {p + 5.0, y - h + 0.0}, {p + 11.0, y + 8.0}}, s.slab).poly(REAR, {{p + 4.0, y + 8.0}, {p + 1.0, y - h + 0.0}, {p + 5.0, y - h + 0.0}, {p + 11.0, y + 8.0}}, ink::SOOT).box(REAR, p - 2, y - h - 8, 5, 8, ink::LRED);
        for (int i = 1; i <= 9; ++i) { const double v = i / 9.0, m = y - h + 14 + (1 - v) * h * 0.42; k.p.line(REAR, p, m, p + (far_end - p) * v * 0.92, y - 2, 1, ink::EDGE).line(REAR, p, m, p + (near_end - p) * v, y - 2, 1, ink::EDGE); }
        k.p.box(PLAY, std::min(a, b), y + 6, b - a, 10, s.slab).box(PLAY, near_end - d * 44, y + 6, 60, 60, s.slab);
        const int prop = p == q.piers[0] ? q.piers[1] : q.piers[0];
        pier(k, REAR, prop, y + 16, 12, 0.01);
        break;
    }
    }
    k.p.box(PLAY, a - 40, y, b - a + 80, 6, s.slab).box(PLAY, a - 40, y - 2, b - a + 80, 3, ink::COBBLE).box(REAR, a - 40, y - 5, b - a + 80, 2, ink::SCORED);
    rail(k, REAR, a - 40, y - 2, b - a + 80, 13);
    const bool lived = q.way == Way::Arches && r.chance(0.4);
    if (lived) {                                                       // where every pier can carry a house, sooner or later every pier does
        const int gate = r.in(0, 2);
        for (std::size_t i = 0; i + 1 < q.piers.size(); ++i) {
            const int l = q.piers[i], w = q.piers[i + 1] - l;
            const bool open = r.chance(0.18);
            const uint64_t h = r.next();
            if (open) { lamp_post(k, l + w / 2, y - 2, 34); continue; }
            Brief m{};
            m.u = l; m.w = w - 2; m.floor = y - 2; m.storeys = r.in(2, 4); m.height = r.in(40, 44); m.bay = std::max(26, w / 3); m.clad_b = r.chance(0.7) ? 1 : 0.4; m.footings = false;
            for (auto& v : m.rooms) v = small_use(r);
            const Kit own = k.in_era(r.next(), 0.3);
            const bool row = r.chance(0.5);
            mass(own, m, gate == 0 || row ? Mass::Row : Mass::Slab, h);
        }
    } else for (int u = a; u < b; u += 104) lamp_post(k, u, y - 2, 34);
    for (const int side : {0, 1}) {                                     // abutments: hollow, floored, and keyed into the valley wall
        const int u = side ? b - 14 : a - 34, w = 48, f = std::max({k.rock(u + w / 2) + 14, y + 92, q.way == Way::Rib ? y + 16 + deep / 2 : 0});
        k.p.box(PLAY, u, y + 6, w, f - y - 6, s.hold).box(PLAY, u - 4, y + 3, w + 8, 6, s.hold_cap).box(PLAY, u - 5, f - 8, w + 10, 14, s.plinth);
        for (int v = y + 16; v + 40 < f; v += 46) { k.p.clear(u + 9, v, w - 18, 36); const Room use = small_use(r); room(k, u + 9, v, w - 18, 36, use, r.next(), nullptr); }
        const int hw = r.in(40, 60);
        Block h{};
        h.u = side ? u + w + 10 : u - 10 - hw; h.w = hw; h.floor = k.finished(h.u + hw / 2); h.storeys = r.in(1, 2); h.height = 42; h.bay = hw / 2; h.clad_b = 1; h.roof = any_roof(k, r); h.rise = 14; h.rooms.fill(Room::Office);
        block(k, h, r.next());
    }
    // What was here before the high bridge: a lower one by the river, or the stumps of it, or a weir, and the mill that paid for it.
    const int before = r.in(0, 3);
    {
        const Kit old = k.in_era(r.next(), 0.8);
        const int h0 = q.r0 - 44, h1 = q.r1 + 44, yy = std::min(k.finished(h0), k.finished(h1)) - 8;
        const double m = (h0 + h1) / 2.0, rx = (h1 - h0) / 2.0;
        const bool broken = before == 1;
        if (before == 2) {                                              // weir and sluices: the river held up for the wheel
            const int w0 = low - 9;
            k.p.box(PLAY, w0, q.water - 8, 18, std::max(12, k.finished(low) - q.water + 22), ink::DRESS).box(PLAY, w0 - 3, q.water - 11, 24, 4, s.trim);
            for (int i = -2; i <= 2; ++i) k.p.box(REAR, low + i * 24 - 2, q.water - 34, 4, 40, ink::OAK).box(REAR, low + i * 24 + 3, q.water - 16, 17, 16, ink::TAR);
            k.p.box(REAR, low - 60, q.water - 37, 120, 4, ink::OAK);
        }
        if (before < 2) for (int u = h0; u < h1; ++u) {
            const double v = (u + 0.5 - m) / rx, g = 26 * (1 - v * v), arch = std::abs(v) < 0.72 ? 1 - std::sqrt(1 - v * v / 0.52) : 1;
            if (broken && std::abs(v - 0.1) < 0.26) continue;
            const int top = yy - R(g), under = std::abs(v) < 0.72 ? yy - R(g) + 14 + R(arch * 32) : k.finished(u) + 4;
            k.p.box(PLAY, u, top, 1, std::max(9, under - top), fmod_(u, 9) < 2 ? ink::COBBLE : ink::DRESS).box(REAR, u, top - 7, 1, 7, ink::COBBLE);
        }
        for (const int side : {0, 1}) {
            const int u = side ? q.b - 64 - q.shelf_b : q.a + 62, w = side ? q.shelf_b : q.shelf_a, f = side ? q.yb : q.ya;
            Brief m2{};
            m2.u = u; m2.w = std::max(56, w - 6); m2.floor = f; m2.storeys = std::clamp((f - y - 60) / 48, 1, 4); m2.height = r.in(40, 48); m2.bay = 34; m2.clad_a = 0; m2.clad_b = land.s.cladding > 0.2 ? 1 : 0.4; m2.great = Room::Loom; m2.cellars = 1;
            for (auto& v : m2.rooms) v = small_use(r);
            const Mass kind = r.pick(std::array<Mass, 3>{Mass::Row, Mass::Slab, Mass::Steps});
            mass(old, m2, kind, r.next());
            retaining(old, side ? u - 2 : u + w + 2, f, std::min(f + 60, k.natural(side ? u - 20 : u + w + 20) + 4), r.next());
        }
        if (wet) { const int u = q.r1 + 2, yw = q.water; k.p.ring(REAR, u, yw - 14, 26, 4, ink::OAK).ring(REAR, u, yw - 14, 5, 5, ink::IRON); for (int i = 0; i < 8; ++i) { constexpr std::array<Pt, 8> d{{{1, 0}, {0.7, 0.7}, {0, 1}, {-0.7, 0.7}, {-1, 0}, {-0.7, -0.7}, {0, -1}, {0.7, -0.7}}}; const auto& e = d[static_cast<std::size_t>(i)]; k.p.line(REAR, u, yw - 14, u + e.x * 24, yw - 14 + e.y * 24, 2, ink::OAK).box(REAR, u + R(e.x * 27) - 3, yw - 14 + R(e.y * 27) - 2, 7, 4, ink::TAR); } }
    }
    for (int i = 0; i < 12; ++i) { const int u = r.in(q.a + 30, q.b - 30), h = r.in(24, 58); if (gentle(land, k.x(u)) && std::abs(k.finished(u) - k.natural(u)) < 2 && (u < q.r0 - 10 || u > q.r1 + 10)) tree(c, REAR, k.x(u), k.natural(u) + 2, h, h + 14, r.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
    fringe(k, 14, a - 110, r.next()); fringe(k, b + 110, L - 8, r.next());
}
