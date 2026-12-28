// Open country, and the places where people have only begun on it: a gorge with a fall at its head, a face somebody
// quarried, a crag with the remains of a tower on it.
struct Country { int form, a, b, rim, bed, deck; };
Country country_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 200));
    Country q{};
    const int L = t.len();
    q.form = r.in(0, 2);
    q.form = t.shape == "quarry" ? 1 : t.shape == "crag" ? 2 : 0;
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
    t.anchors = {{"crest", R(world(q.form == 0 ? q.a : R(L * 0.44))), q.form == 2 ? q.rim - 118 : q.deck}};
}
void land_wild(const Kit& k, std::vector<Socket>* out) {
    const Land& land = k.land;
    const Site& t = k.site;
    [[maybe_unused]] Canvas& c = k.c;
    const Country q = country_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len();
    // caves open off the steep ground
    for (int i = 0; i < 5; ++i) {
        const int u = r.in(80, L - 80), rx = r.in(50, 150), ry = r.in(16, 34), y = std::max(k.natural(u) + 84 + ry, k.natural(u) + r.in(90, 220));
        if (y < 770) { cave(land, c, k.x(u), y, rx, ry); if (r.chance(0.6)) { const int beside = r.in(-60, 60), lift = r.in(-26, 26); cave(land, c, k.x(u + beside), y + lift, rx / 2, ry + 8); } }
    }
    if (q.form == 0) {
        // the stream lies in the lowest hollow of the gorge
        int low = (q.a + q.b) / 2;
        for (int u = q.a + 30; u < q.b - 30; ++u) if (k.finished(u) > k.finished(low)) low = u;
        lake(k, low, q.b, k.finished(low) - 20); lake(k, low - 1, q.a, k.finished(low) - 20);
        {   // a rope bridge, and the hut of whoever looks after it
            const int a = q.a - 20, b = q.b + 24, y = q.deck + 4;
            double last = y;
            for (int u = a - 5; u < b + 5; u += 5) { const double v = clamp01(static_cast<double>(u - a) / (b - a)), e = y + 34 * 4 * v * (1 - v); k.p.box(PLAY, u, R(e), 5, 4, u / 5 % 3 ? ink::OAK : ink::SILVER).line(REAR, u, last - 15, u + 5, e - 15, 1, ink::IRON); if (u / 5 % 3 == 0) k.p.box(REAR, u, R(e) - 14, 1, 14, ink::TAR); last = e; }
            for (const int u : {a - 5, b}) k.p.box(PLAY, u, y - 24, 6, 40, ink::LOG).box(PLAY, u - 7, y + 12, 20, 12, ink::COBBLE);
        }
        if (land.s.water > 0) {                                                  // a fall down the steeper side, drawn where it cannot run dry
            for (int u = low + 50; u < q.b + 6; ++u) { const int f = k.finished(u), w = 8 + (q.b - u) / 40, lip = std::max(f - w, q.rim - 2); k.p.box(REAR, u, lip, 1, std::max(0, f - lip) + 2, ink::WATER).box(REAR, u, lip, 1, 1, (u / 3) % 3 ? ink::FLUTE : ink::EDGE); if (fmod_(u, 7) == 0) k.p.box(REAR, u, lip + 3, 1, 4, ink::FLUTE); }
        }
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
    if (q.form == 2) {                                                       // the crag: a keep nobody holds, and hollows under it
        const int m = R(L * 0.43), y = k.finished(m) + 6;
        const Kit old = k.in_era(r.next(), 0.0);
        const int h = r.in(120, 190), w = r.in(78, 104);
        for (const int side : {0, 1}) {
            const int e = side ? m + w / 2 - 14 : m - w / 2;
            for (int a = 0; a < 14; ++a) { const int top = y - h + R((side ? 0.55 : 0.12) * h + std::abs(noise1(k.seed, e + a, 5, 203)) * 22), f = std::max(k.finished(e + a) + 12, y); k.p.box(PLAY, e + a, top, 1, f - top, (e + a + top) / 9 % 3 ? ink::COBBLE : ink::DRESS); }
        }
        for (int a = m - w / 2 + 14; a < m + w / 2 - 14; ++a) { const int top = y - h + R(0.3 * h + noise1(k.seed, a, 17, 204) * 26); k.p.box(REAR, a, top, 1, y - top + 8, ink::COBBLE).box(PLAY, a, y - 1, 1, std::max(8, k.finished(a) - y + 6), ink::DRESS); }
        for (int v = y - 44; v > y - h * 2 / 3; v -= 42) { k.p.box(PLAY, m - w / 2 + 14, v, r.in(12, 30), 6, ink::OAK).box(REAR, m - 5, v + 9, 9, 20, 0).box(REAR, m - 7, v + 6, 13, 3, ink::DRESS); }
        for (int i = 0; i < 7; ++i) { const int u = m + r.in(40, 150) * (i % 2 ? 1 : -1), rx = r.in(5, 13), ry = r.in(4, 9); k.p.arc(PLAY, u, k.finished(u) + 1, rx, ry, 0, ink::COBBLE, -1, 1, Ground); }
        for (const int d : {-1, 1}) for (int a = 0; a < 90; ++a) { const int u = m + d * (w / 2 + 6 + a), f = k.finished(u); if (a % 31 < 25) k.p.box(PLAY, u, f - 16 + R(noise1(k.seed, u, 9, 205) * 6), 1, 20, a % 5 ? ink::COBBLE : ink::MOSSCOB); }
        (void)old;
    }
    for (int u = 14; u < L - 8; u += 27) {
        Rng h = k.rng(4, u);
        const bool busy = (q.form == 0 && u > q.a - 150 && u < q.b + 70) || (q.form == 1 && u > R(L * 0.38) && u < R(L * 0.82)) || (q.form == 2 && std::abs(u - R(L * 0.43)) < 80);
        if (!busy && gentle(land, k.x(u)) && h.chance(0.66)) { const P tips = h.chance(0.8) ? ink::MOSS : ink::MOSSF; tree(c, REAR, k.x(u), k.natural(u) + 2, 46, 120, h.next(), ink::CHAR, ink::MOSSD, tips); }
    }
    (void)s;
    const int b0 = q.form == 0 ? q.a - 150 : q.form == 1 ? R(L * 0.38) : R(L * 0.43) - 130, b1 = q.form == 0 ? q.b + 70 : q.form == 1 ? R(L * 0.82) : R(L * 0.43) + 130;
    offer(out, "slope", Up, 14, q.rim, b0, q.rim, {"open"}); offer(out, "slope", Up, b1, q.rim, L - 8, q.rim, {"open"});
}
