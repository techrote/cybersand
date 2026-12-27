// A works that uses its hill. Goods come in at the crest and fall from floor to floor to the railway at the toe, so every
// building stands one bench below the last, its back against the wall that holds up its neighbour.
struct Bench { int u0, u1, y; };
struct Hill { std::vector<Bench> bench; int form, quay; };
Hill hill_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 100));
    Hill q;
    const int L = t.len(), z0 = R(L * r.range(0.10, 0.15)), z1 = R(L * r.range(0.82, 0.88)), D = t.toe() - t.top();
    q.form = r.in(0, 2);
    const int n = std::clamp(R(D / (q.form == 1 ? r.range(66, 84) : r.range(50, 64))), 3, 7);
    std::vector<double> w, d;
    double sw = 0, sd = 0;
    for (int i = 0; i < n; ++i) { w.push_back(q.form == 2 && i == n / 2 ? 2.4 : r.range(0.7, 1.35)); d.push_back(r.range(0.75, 1.3)); sw += w.back(); sd += d.back(); }
    double u = z0, y = t.top() + 6;
    for (int i = 0; i < n; ++i) {
        const double e = u + (z1 - z0) * w[static_cast<std::size_t>(i)] / sw;
        q.bench.push_back({R(u), R(e), R(y)});
        u = e; y += (D - 12) * d[static_cast<std::size_t>(i)] / sd;
    }
    q.quay = R(y);
    return q;
}
void plan_hillside(const Settings& s, Site& t) {
    const Hill q = hill_of(s, t);
    const bool flip = !t.right;
    const auto world = [&](int u) { return flip ? t.x1 - u : t.x0 + u; };
    std::vector<Ctrl> nat{{0, static_cast<double>(t.top()), 1}};
    for (std::size_t i = 0; i < q.bench.size(); ++i) {
        const auto& b = q.bench[i];
        const double below = i + 1 < q.bench.size() ? q.bench[i + 1].y : q.quay;
        if (i % 2 == 0) nat.push_back({(b.u0 * 0.55 + b.u1 * 0.45), mixd(b.y, below, 0.12), 0.45});
    }
    nat.push_back({static_cast<double>(q.bench.back().u1 + 40), static_cast<double>(q.quay), 0.3});
    nat.push_back({static_cast<double>(t.len()), static_cast<double>(t.toe()), 1});
    t.nat.clear();
    for (auto& c : nat) t.nat.push_back({static_cast<double>(world(R(c.x))), c.y, c.rough});
    if (flip) std::reverse(t.nat.begin(), t.nat.end());
    const auto cut = [&](int a, int b, int y) { const int l = std::min(world(a), world(b)), rr = std::max(world(a), world(b)); t.grade.push_back({l, rr, static_cast<double>(y), static_cast<double>(y)}); };
    for (const auto& b : q.bench) cut(b.u0, b.u1, b.y);
    cut(q.bench.front().u0 - 92, q.bench.front().u0, q.bench.front().y);
    cut(q.bench.back().u1, t.len() - 90, q.quay);
    t.anchors = {{"crest", world(q.bench.front().u0), q.bench.front().y}, {"toe", world(q.bench.back().u1), q.quay},
        {"main", t.x0, main_level(s, t.k)}, {"main", t.x1, main_level(s, t.k + 1)}};
}
void draw_hillside(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Hill q = hill_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int n = static_cast<int>(q.bench.size());
    const auto B = [&](int i) -> const Bench& { return q.bench[static_cast<std::size_t>(i)]; };
    // Under the works: the shaft the hill was opened by, down to the gallery that drains and serves it.
    const int riser = B(0).u0 - 52;
    service_main(k, riser, 34);
    shaft(k, riser, B(0).y, main_level(land.s, t.right ? t.k : t.k + 1) - 34, 34, true);
    for (int i = 1; i <= n; ++i) {
        const int u = i < n ? B(i).u0 : B(n - 1).u1, top = B(i - 1).y, bottom = i < n ? B(i).y : q.quay;
        retaining(k, u, top, bottom, r.next());
    }
    const std::array<Room, 5> flow{Room::Vats, Room::Turbine, Room::Boilers, Room::Work, Room::Store};
    int stack_at = -1;
    for (int i = n - 1; i >= 0; --i) {
        const auto& b = B(i);
        const int w = b.u1 - b.u0, drop = i > 0 ? b.y - B(i - 1).y : 60;
        Rng h = k.rng(2, i);
        const int crest = s.era == Era::Masonry ? 14 : 10;                       // room for the wall that starts the next bench
        int gap = 0, bw = w - crest - h.in(6, 18);
        if (q.form == 1) { bw = R(bw * h.range(0.66, 0.92)); gap = h.chance(0.7) ? 0 : h.in(30, 60); if (gap + bw > w - crest) gap = 0; }
        if (bw < 70) bw = std::max(50, w - crest - 8);
        Block k1{};
        k1.u = b.u0 + gap; k1.w = bw; k1.floor = b.y; k1.bay = h.in(34, 46);
        // Whole storeys to the bench above, so an upper floor walks out onto it.
        const int lift = std::max(1, R(drop / 48.0));
        k1.height = std::clamp(drop / lift, 40, 62);
        k1.storeys = i == 0 ? h.in(3, 4) : q.form == 0 ? lift + h.in(1, 2) : std::max(lift + 1, h.in(2, 4));
        k1.cellars = h.chance(0.55) ? 1 : h.chance(0.3) ? 2 : 0;
        const bool great = q.form == 2 && i == n / 2;
        if (great) { k1.storeys = 4; k1.hall = 3; }
        else if (h.chance(0.3) && k1.storeys > 1) k1.hall = 2;
        k1.roof = great ? (h.chance(0.5) ? Roof::Lantern : Roof::Saw) : q.form == 0 && i > 0 ? Roof::Shed : h.pick(std::array<Roof, 5>{Roof::Gable, Roof::Saw, Roof::Flat, Roof::Shed, Roof::Barrel});
        k1.rise = std::min(46, 14 + bw / 7);
        const double clad = land.s.cladding * h.range(0.6, 1.5);
        if (h.chance(0.5)) { k1.clad_a = 0; k1.clad_b = clamp01(clad); } else { k1.clad_a = clamp01(1 - clad); k1.clad_b = 1; }
        for (std::size_t a = 0; a < k1.rooms.size(); ++a) k1.rooms[a] = a == 0 ? (great ? Room::Engine : flow[static_cast<std::size_t>(std::min(4, i * 5 / n))]) : h.pick(std::array<Room, 5>{Room::Work, Room::Store, Room::Switch, Room::Office, Room::Pipes});
        const Kit own = k.in_era(h.next(), 0.3);
        grown_block(own, k1, h.next(), q.form == 0 ? 0.12 : 0.4);
        // Goods ride up the hill again under cover: a belt gallery from this roof to the floor that needs them.
        if (i > 1 && (q.form == 0 ? h.chance(0.3) : h.chance(0.5))) {
            const auto& up = B(i - 2);
            const double x0 = b.u0 + bw * 0.4, y0 = block_top(k1) - 4, x1 = up.u1 - 30, y1 = up.y - 58;
            if (y0 > y1 + 24) {
                k.p.line(REAR, x0, y0, x1, y1, 21, s.frame).line(REAR, x0, y0 - 1, x1, y1 - 1, 17, s.era == Era::Masonry ? ink::TAR : ink::CORR).line(REAR, x0, y0 - 11, x1, y1 - 11, 3, s.roof);
                for (int e = 1; e < 9; ++e) { const double v = e / 9.0; k.p.box(REAR, R(mixd(x0, x1, v)) - 3, R(mixd(y0, y1, v)) - 4, 6, 5, ink::LIT); }
                for (const double v : {0.36, 0.68}) { const int u = R(mixd(x0, x1, v)), top = R(mixd(y0, y1, v)) + 9, e = k.finished(u); if (e > top) k.p.line(REAR, u, top, u - 9, e, 3, s.frame).line(REAR, u, top, u + 9, e, 3, s.frame).box(REAR, u - 6, (top + e) / 2, 12, 2, s.frame); }
            }
        }
        // The hopper that feeds the next building down, through the wall between them.
        if (i + 1 < n) {
            const int a = b.u1 - 30, y = b.y + 8, y2 = std::min(B(i + 1).y - 40, y + 40);
            if (gap + bw > w - 60) k.p.poly(REAR, {{a - 14.0, b.y - 22.0}, {a + 14.0, b.y - 22.0}, {a + 5.0, b.y - 4.0}, {a - 5.0, b.y - 4.0}}, ink::RUST).line(REAR, a, b.y - 4, b.u1 + 22, y2 + 16, 7, ink::BARE);
        }
        // Whatever is left of the bench is a yard: railed at the drop, with a stair to the bench below.
        const int yard = k1.u + bw + 8, edge = b.u1 - crest - 2;
        if (edge - yard > 26) { rail(k, REAR, yard, b.y - 4, edge - yard); if (edge - yard > 60) { lamp_post(k, yard + 24, b.y, 34); crates(k, yard + 34, b.y, std::min(60, edge - yard - 40), h.next()); } }
        if (stack_at < 0 && i > 0 && i < n - 1 && (great || h.chance(0.45))) stack_at = i;
    }
    if (stack_at >= 0) {
        const auto& b = B(stack_at);
        const int count = 1 + r.in(0, 2);
        for (int i = 0; i < count; ++i) { const int tall = r.in(170, 230) - i * 18; chimney(k, b.u0 + 26 + i * 40, b.y - 8, tall, 22, r.next()); }
    }
    // Headworks on the crest: what the works was built around, and what is seen first from anywhere.
    {
        const int u = riser + 17, y = B(0).y, h = r.in(150, 200);
        const P leg = s.era == Era::Masonry ? ink::OXIDE : s.era == Era::Civic ? ink::VERDI : ink::SIGNAL;
        const int base = y - 100;
        k.p.line(REAR, u - 24, y - 8, u - 7, y - h, 5, leg).line(REAR, u + 24, y - 8, u + 7, y - h, 5, leg).line(REAR, u + 78, y - 8, u + 8, y - h + 12, 5, leg);
        for (int q2 = 0; q2 < 5; ++q2) { const double a = 24 - 17.0 * q2 / 5, e = 24 - 17.0 * (q2 + 1) / 5, ya = y - 8 - (h - 8.0) * q2 / 5, ye = y - 8 - (h - 8.0) * (q2 + 1) / 5; k.p.line(REAR, u - a, ya, u + e, ye, 2, leg).line(REAR, u + a, ya, u - e, ye, 2, leg).line(REAR, u - e, ye, u + e, ye, 2, leg); }
        k.p.ring(REAR, u, y - h - 6, 17, 4, s.accent).box(REAR, u - 16, y - h - 7, 32, 2, s.accent).box(REAR, u - 1, y - h - 22, 2, 32, s.accent).box(REAR, u - 11, y - h + 8, 22, 4, leg);
        k.p.line(REAR, u + 15, y - h + 4, u + 120, base + 88, 1, ink::IRON).box(REAR, u - 1, y - h + 10, 2, h - 20, ink::IRON);
        k.p.poly(REAR, {{u - 28.0, y - h - 18.0}, {u + 0.0, y - h - 40.0}, {u + 28.0, y - h - 18.0}}, s.roof).box(REAR, u - 1, y - h - 56, 2, 17, ink::IRON).box(REAR, u - 2, y - h - 58, 4, 3, ink::LRED);
    }
    // The quay at the toe: track, platform, wagons under the last building's chutes.
    {
        const int a = B(n - 1).u1 + 6, e = std::min(t.len() - 96, a + 420), y = q.quay;
        k.p.box(PLAY, a, y, e - a, 4, ink::COBBLE).box(PLAY, a, y + 4, e - a, 6, ink::GABION).box(PLAY, a, y - 9, std::min(76, e - a), 9, s.slab).box(PLAY, a, y - 10, std::min(78, e - a), 2, s.lip);
        for (int u = a + 82; u < e - 4; u += 10) k.p.box(PLAY, u, y - 1, 6, 1, ink::TAR);
        k.p.box(REAR, a + 78, y - 4, e - a - 78, 2, ink::SCORED);
        Rng h = k.rng(3);
        for (int u = a + 92, i = 0; u + 56 < e && i < 5; ++i, u += 62) {
            const P body = h.pick(std::array<P, 4>{ink::OXIDE, ink::RUST, ink::NAVY, ink::BARE});
            if (h.chance(0.2)) continue;
            k.p.poly(REAR, {{u + 0.0, y - 36.0}, {u + 54.0, y - 36.0}, {u + 48.0, y - 14.0}, {u + 6.0, y - 14.0}}, body).box(REAR, u - 1, y - 38, 56, 3, ink::EDGE).box(REAR, u + 2, y - 14, 50, 4, ink::IRON);
            for (int d = 10; d < 50; d += 13) k.p.box(REAR, u + d, y - 35, 2, 20, ink::IRON);
            for (const int d : {13, 41}) k.p.disc(REAR, u + d, y - 9, 6, ink::BARE).disc(REAR, u + d, y - 9, 2, ink::EDGE);
        }
        for (int u = a + 40; u < e; u += 130) lamp_post(k, u, u < a + 78 ? y - 10 : y - 1, 46);
    }
    // Trees keep the ground nobody has dug.
    for (int u = 12; u < t.len(); u += 30) {
        Rng h = k.rng(4, u);
        if ((u < B(0).u0 - 110 || u > t.len() - 90) && gentle(land, k.x(u)) && h.chance(0.6)) tree(c, REAR, k.x(u), k.natural(u) + 2, 44, 96, h.next(), ink::CHAR, ink::MOSSD, ink::MOSS);
    }
}
