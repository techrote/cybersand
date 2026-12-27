// Open country, and the places where work has begun to turn it into something else: a gorge somebody had to cross,
// a face somebody quarried, a hill somebody mined and left.
struct Country { int form, a, b, rim, bed, deck; };
Country country_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 200));
    Country q{};
    const int L = t.len();
    q.form = r.in(0, 2);
    const int half = R(L * r.range(0.15, 0.21)), mid = R(L * r.range(0.44, 0.56));
    q.a = mid - half; q.b = mid + half;
    q.rim = std::min(t.top() + 20, (t.y0 + t.y1) / 2);
    q.bed = std::min(700, q.rim + R(r.range(190, 270) * s.relief));
    q.deck = q.rim - 6;
    return q;
}
void plan_wild(const Settings& s, Site& t) {
    const Country q = country_of(s, t);
    const bool flip = !t.right;
    const auto world = [&](int u) { return static_cast<double>(flip ? t.x1 - u : t.x0 + u); };
    const double L = t.len(), e0 = flip ? t.y1 : t.y0, e1 = flip ? t.y0 : t.y1;
    std::vector<Ctrl> nat{{0, e0, 1}};
    if (q.form == 0) for (const auto& c : {Ctrl{q.a - 30.0, q.rim + 0.0, 0.25}, Ctrl{q.a + 26.0, q.rim + 74.0, 0.5}, Ctrl{q.a + (q.b - q.a) * 0.36, q.bed - 14.0, 0.5}, Ctrl{(q.a + q.b) / 2.0, q.bed + 0.0, 0.3},
        Ctrl{q.a + (q.b - q.a) * 0.68, q.bed - 34.0, 0.6}, Ctrl{q.b - 20.0, q.rim + 58.0, 0.5}, Ctrl{q.b + 34.0, q.rim + 0.0, 0.25}}) nat.push_back(c);
    if (q.form == 1) for (const auto& c : {Ctrl{L * 0.2, (e0 * 2 + q.rim) / 3 - 40, 1}, Ctrl{L * 0.36, q.rim - 70.0, 0.7}, Ctrl{L * 0.72, q.rim + 96.0, 0.8}}) nat.push_back(c);
    if (q.form == 2) for (const auto& c : {Ctrl{L * 0.27, q.rim - 92.0, 1.3}, Ctrl{L * 0.44, q.rim - 118.0, 1.3}, Ctrl{L * 0.66, q.rim - 34.0, 1}}) nat.push_back(c);
    nat.push_back({L, e1, 1});
    t.nat.clear();
    for (const auto& c : nat) t.nat.push_back({world(R(c.x)), c.y, c.rough});
    if (flip) std::reverse(t.nat.begin(), t.nat.end());
    if (q.form == 1) {                                                   // the quarry: floors cut back into the hill
        const int top = q.rim - 52, n = 4;
        for (int i = 0; i < n; ++i) { const int a = R(L * 0.40) + i * R(L * 0.075), b = i == n - 1 ? R(L * 0.80) : a + R(L * 0.075), y = top + (i + 1) * 44; const int l = R(std::min(world(a), world(b))), rr = R(std::max(world(a), world(b))); t.grade.push_back({l, rr, y + 0.0, y + 0.0}); }
    }
    t.anchors = {{"main", t.x0, main_level(s, t.k)}, {"main", t.x1, main_level(s, t.k + 1)}};
    if (q.form == 0) t.anchors.push_back({"crest", R(world(q.a)), q.deck});
}
void viaduct(const Kit& k, const Country& q) {
    const auto& s = k.s;
    const int a = q.a - 52, b = q.b + 56, y = q.deck, span = b - a;
    const auto foot = [&](int u) { return std::max(k.rock(u) + 12, y + 40); };
    const auto pier = [&](int u, int top, int w) {
        const int base = foot(u);
        const double grow = (base - top) * 0.045;
        k.p.poly(REAR, {{u - w / 2.0, top + 0.0}, {u + w / 2.0, top + 0.0}, {u + w / 2.0 + grow, base + 0.0}, {u - w / 2.0 - grow, base + 0.0}}, s.era == Era::Masonry ? ink::BRICK : s.slab);
        k.p.poly(REAR, {{u + w / 5.0, top + 0.0}, {u + w / 2.0, top + 0.0}, {u + w / 2.0 + grow, base + 0.0}, {u + w / 5.0, base + 0.0}}, s.era == Era::Masonry ? ink::KILN : ink::SOOT);
        for (int v = top + 40; v < base - 10; v += 46) k.p.box(REAR, u - w / 2 - 2 - R((v - top) * 0.045), v, w + 4 + 2 * R((v - top) * 0.045), 4, s.trim);
        k.p.box(PLAY, u - w / 2 - 9, base - 14, w + 18, 20, s.plinth);
    };
    if (s.era == Era::Masonry) {
        const int n = std::max(4, span / 92);
        for (int i = 1; i < n; ++i) pier(a + span * i / n, y + 8, 18);
        for (int i = 0; i < n; ++i) {
            const double l = a + static_cast<double>(span) * i / n + 9, rr = a + static_cast<double>(span) * (i + 1) / n - 9, m = (l + rr) / 2, rx = (rr - l) / 2;
            for (int u = R(l) - 9; u < R(rr) + 9; ++u) { const double v = (u + 0.5 - m) / rx, h = std::abs(v) < 1 ? 40 * (1 - std::sqrt(1 - v * v)) : 40; k.p.box(REAR, u, y + 6, 1, 8 + R(h), ink::BRICK); if (std::abs(v) < 1) k.p.box(REAR, u, y + 10 + R(h), 1, 4, ink::DRESS); }
        }
    } else if (s.era == Era::Civic) {
        const double m = (a + b) / 2.0, rx = span / 2.0 - 30, rise = std::min(150.0, q.bed - y - 60.0);
        for (int j = -1; j <= 1; j += 2) for (double v = 0; v < 1; v += 1.0 / 90) { const double w = v + 1.0 / 90, y0 = y + 18 + rise * v * v, y1 = y + 18 + rise * w * w; k.p.line(REAR, m + j * v * rx, y0, m + j * w * rx, y1, 11 + 7 * v, ink::PALE); }
        for (int i = 1; i < 12; ++i) { const double v = std::abs(-1 + 2.0 * i / 12), u = m + (-1 + 2.0 * i / 12) * rx; k.p.box(REAR, R(u) - 3, y + 6, 6, R(14 + rise * v * v), ink::CONC); }
        for (const double u : {m - rx, m + rx}) k.p.box(PLAY, R(u) - 20, R(y + 6 + rise), 40, 40, s.plinth);
    } else {
        const int n = std::max(2, span / 170);
        for (int i = 1; i < n; ++i) pier(a + span * i / n, y + 34, 13);
        truss(k, REAR, a, y + 5, span, 32, 26, ink::OXIDE, ink::OXIDE);
    }
    k.p.box(PLAY, a - 40, y, span + 80, 6, s.slab).box(PLAY, a - 40, y - 2, span + 80, 3, ink::COBBLE).box(REAR, a - 40, y - 5, span + 80, 2, ink::SCORED);
    rail(k, REAR, a - 40, y - 2, span + 80, 13);
    for (const int u : {a - 26, b - 8}) k.p.box(PLAY, u, y + 6, 34, foot(u + 17) - y - 6, s.hold).box(PLAY, u - 3, y + 4, 40, 5, s.hold_cap);          // abutments keyed into the rim
    for (int u = a; u < b; u += 104) lamp_post(k, u, y - 2, 34);
}
void old_drift(const Kit& k, int u0, int u1, int f) {                       // a timbered working, some of it down
    for (int u = std::min(u0, u1); u < std::max(u0, u1); ++u) { const int top = f - 26 + R(noise1(k.seed, u, 13, 201) * 3); k.p.clear(u, top, 1, f - top); }
    for (int u = std::min(u0, u1) + 6, i = 0; u < std::max(u0, u1) - 6; u += 27, ++i) {
        if (hash(k.seed, i, f, 202) % 5 == 0) { k.p.line(REAR, u, f - 1, u + 16, f - 20, 3, ink::TAR); continue; }
        k.p.box(REAR, u, f - 24, 3, 24, ink::OAK).box(REAR, u + 15, f - 24, 3, 24, ink::OAK).box(REAR, u - 2, f - 27, 22, 4, ink::OAK);
        if (i % 4 == 1) k.p.box(REAR, u + 8, f - 20, 3, 2, ink::LAMP);
    }
    k.p.box(REAR, std::min(u0, u1), f - 2, std::abs(u1 - u0), 1, ink::RUST);
}
void draw_wild(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Country q = country_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len(), riser = q.form == 2 ? R(L * 0.40) : q.form == 0 ? q.a - 130 : R(L * 0.24);
    // caves open off the steep ground
    for (int i = 0; i < 5; ++i) {
        const int u = r.in(80, L - 80), rx = r.in(50, 150), ry = r.in(16, 34), y = std::max(k.natural(u) + 84 + ry, k.natural(u) + r.in(90, 220));
        if (y < 770) { cave(land, c, k.x(u), y, rx, ry); if (r.chance(0.6)) { const int beside = r.in(-60, 60), lift = r.in(-26, 26); cave(land, c, k.x(u + beside), y + lift, rx / 2, ry + 8); } }
    }
    service_main(k, riser, 30);
    shaft(k, riser, k.finished(riser + 15) - 4, main_level(land.s, t.right ? t.k : t.k + 1) - 34, 30, true);
    if (q.form == 0) {
        // the stream lies in the lowest hollow of the gorge
        int low = (q.a + q.b) / 2;
        for (int u = q.a + 30; u < q.b - 30; ++u) if (k.finished(u) > k.finished(low)) low = u;
        lake(k, low, q.b, k.finished(low) - 20); lake(k, low - 1, q.a, k.finished(low) - 20);
        viaduct(k, q);
        for (int i = 0; i < 9; ++i) { const int u = r.in(q.a + 40, q.b - 30), y = k.finished(u), rx = r.in(6, 17), ry = r.in(5, 11); k.p.arc(PLAY, u, y + 2, rx, ry, 0, r.chance(0.5) ? ink::FACET : ink::DEEP, -1, 1, Ground); }
    }
    if (q.form == 1) {                                                       // quarry: sawn faces, a derrick, blocks waiting
        for (int i = 0; i < 4; ++i) {
            const int a = R(L * 0.40) + i * R(L * 0.075), y = q.rim - 52 + (i + 1) * 44;
            for (int v = y - 40; v < y - 4; v += 12) k.p.box(PLAY, a - 3, v, 3, 1, ink::IRON);
            if (i > 0) ladder(k, REAR, a + 4, y - 44, 44);
        }
        const int f = q.rim - 52 + 4 * 44, a = R(L * 0.66);
        for (int i = 0; i < 6; ++i) { const int u = a - 60 + i * 27 + r.in(0, 6), w = r.in(16, 26), h = r.in(10, 16); k.p.box(PLAY, u, f - h, w, h, ink::DRESS).box(PLAY, u, f - h, w, 1, ink::EDGE); if (r.chance(0.4)) k.p.box(PLAY, u + 3, f - h - 12, w - 6, 12, ink::DRESS); }
        k.p.line(REAR, a, f, a, f - 170, 5, ink::OAK).line(REAR, a, f - 164, a + 104, f - 128, 4, ink::OAK).line(REAR, a, f - 170, a - 96, f, 1, ink::IRON).line(REAR, a, f - 168, a + 104, f - 130, 1, ink::IRON).box(REAR, a + 92, f - 132, 1, 92, ink::IRON).box(REAR, a + 80, f - 40, 24, 14, ink::DRESS).box(REAR, a - 8, f - 14, 16, 14, ink::TAR);
        Block h{};
        h.u = R(L * 0.735); h.w = 78; h.floor = f; h.storeys = 1; h.height = 46; h.roof = Roof::Shed; h.rise = 20; h.bay = 39; h.clad_a = 0.5; h.clad_b = 1; h.rooms.fill(Room::Work);
        block(k, h, r.next());
    }
    if (q.form == 2) {                                                       // a mine somebody left
        int f = k.natural(riser) + 74;
        for (int i = 0; i < 4 && f < 760; ++i, f += r.in(64, 92)) { const int l = r.in(110, 300), e = r.in(110, 320); old_drift(k, riser - l, riser + 2, f); old_drift(k, riser + 28, riser + 30 + e, f + r.in(-3, 3)); }
        const int u = riser + 15, y = k.finished(u);
        k.p.line(REAR, u - 26, y, u - 6, y - 96, 4, ink::OAK).line(REAR, u + 26, y, u + 6, y - 96, 4, ink::OAK).box(REAR, u - 13, y - 48, 26, 3, ink::OAK).ring(REAR, u, y - 100, 12, 3, ink::RUST).line(REAR, u + 9, y - 94, u + 74, y - 22, 1, ink::IRON);
        Block h{};
        h.u = riser + 52; h.w = 88; h.floor = k.finished(riser + 96); h.storeys = 1; h.height = 46; h.roof = Roof::Gable; h.bay = 44; h.clad_a = 0.5; h.clad_b = 1; h.rooms.fill(Room::Engine);
        block(k, h, r.next());
        for (int v = riser + 160; v < riser + 300; ++v) { const double w = (v - riser - 230) / 70.0; const int top = k.finished(v) - R(46 * (1 - w * w)); k.p.box(PLAY, v, top, 1, k.finished(v) - top + 2, ink::HEARTH, Ground); }
        k.p.stain(PLAY, riser + 160, y - 160, 140, 260, {ink::HEARTH}, ink::FACET, 0.4, k.seed, 9, 5);
    }
    for (int u = 14; u < L - 8; u += 27) {
        Rng h = k.rng(4, u);
        const bool busy = (q.form == 0 && u > q.a - 150 && u < q.b + 70) || (q.form == 1 && u > R(L * 0.38) && u < R(L * 0.82)) || (q.form == 2 && u > riser - 60 && u < riser + 310);
        if (!busy && gentle(land, k.x(u)) && h.chance(0.66)) { const P tips = h.chance(0.8) ? ink::MOSS : ink::MOSSF; tree(c, REAR, k.x(u), k.natural(u) + 2, 46, 120, h.next(), ink::CHAR, ink::MOSSD, tips); }
    }
    (void)s;
}
