// A works that uses its hill. Goods come in at the crest and fall from floor to floor to the railway at the toe, so every
// building stands one bench below the last, its back against the wall that holds up its neighbour.
// Three ways to do it: a chain of sheds sharing their floors, terraces whose walls are lived in, or one great mill
// with smaller buildings gathered above and below it.
struct Bench { int u0, u1, y; };
struct Hill { std::vector<Bench> bench; int form, quay; };
Hill hill_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 100));
    Hill q;
    const int L = t.len(), D = t.toe() - t.top(), z0 = R(L * r.range(0.10, 0.18)), z1 = R(L * r.range(0.80, 0.88));
    (void)r.next();
    q.form = t.shape == "rooms" ? 1 : 0;
    const int n = std::clamp(R(D / given(t, "step", q.form == 1 ? r.range(50, 62) : r.range(50, 92))), 3, 7);
    const double wide = given(t, "great", r.range(1.2, 2.6));
    std::vector<double> w, d;
    const int great = r.in(1, std::max(1, n - 2));
    double sw = 0, sd = 0;
    for (int i = 0; i < n; ++i) { const double a = r.range(0.6, 1.5), b = r.range(0.7, 1.4); w.push_back(i == great ? std::max(a, wide) : a); d.push_back(b); sw += w.back(); sd += b; }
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
    const Lay lay{t, !t.right};
    std::vector<Ctrl> nat{{0, static_cast<double>(t.top()), 1}};
    for (std::size_t i = 0; i < q.bench.size(); ++i) {
        const auto& b = q.bench[i];
        const double below = i + 1 < q.bench.size() ? q.bench[i + 1].y : q.quay;
        if (i % 2 == 0) nat.push_back({(b.u0 * 0.55 + b.u1 * 0.45), mixd(b.y, below, 0.12), 0.45});
    }
    nat.push_back({static_cast<double>(q.bench.back().u1 + 40), static_cast<double>(q.quay), 0.3});
    nat.push_back({static_cast<double>(t.len()), static_cast<double>(t.toe()), 1});
    lay.natural(nat);
    for (const auto& b : q.bench) lay.cut(b.u0, b.u1, b.y);
    lay.cut(q.bench.front().u0 - 92, q.bench.front().u0, q.bench.front().y);
    lay.cut(q.bench.back().u1, t.len() - 90, q.quay);
    t.anchors = {{"crest", lay.x(q.bench.front().u0), q.bench.front().y}, {"toe", lay.x(q.bench.back().u1), q.quay}};
}
// A slope cut into benches, the walls that hold them, the shaft at the crest, the road at the toe, and what was mined between.
void land_benches(const Kit& k, std::vector<Socket>* out) {
    const Land& land = k.land;
    const Site& t = k.site;
    const Hill q = hill_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int n = static_cast<int>(q.bench.size()), L = t.len();
    const auto B = [&](int i) -> const Bench& { return q.bench[static_cast<std::size_t>(i)]; };
    const int riser = std::max(24, B(0).u0 - 52), limit = water_table(land.s.seed) - 16;
    // What the hill was opened for. The adit at the toe drains it and brings the ore out level with the railway; the shaft
    // comes down to meet it; and from that road the miners went wherever the ground paid.
    const int haul = q.quay + 6;
    if (unit(hash(k.seed, 0, 0, 232)) < given(t, "mine", 1)) {
        int bed = 0, at = 0, dyke = 0;
        const bool vein = dyke_near(k, (riser + B(n - 1).u1) / 2, (B(n - 1).u1 - riser) / 2, at, dyke);
        if (vein) stope(k, dyke, std::max(k.natural(at) + 70, haul - 260), std::min(limit, haul + 170), r.next());
        const int stop = vein && r.chance(0.6) ? at : riser + 10;
        const int mouth = B(n - 1).u1 + 6;
        if (haul < limit) tube(k, {static_cast<double>(std::min(stop, riser + 10)), haul - 10.0, static_cast<double>(mouth), haul + 0.0, 0}, 32, Use::Rail, r.next());
        if (find_seam(k, riser + 17, B(0).y + 90, std::min(limit, haul + 150), bed)) { const int left = r.in(60, 140), right = r.in(180, 420); seam_works(k, riser, -1, std::min(left, riser - 10), bed, r.next()); seam_works(k, riser + 34, 1, right, bed, r.next()); }
        k.p.box(PLAY, mouth - 12, haul - 52, 16, 54, s.hold).clear(mouth - 12, haul - 34, 16, 32).box(REAR, mouth - 12, haul - 34, 16, 32, s.back).box(PLAY, mouth - 14, haul - 56, 20, 5, s.hold_cap);
        shaft(k, riser, B(0).y, haul - 4, 34, true);
        // Ore passes: raises from the road to the bench that wants feeding.
        for (int i = 1; i < n - 1; ++i) if (r.chance(0.35)) { const int u = B(i).u0 + (B(i).u1 - B(i).u0) / 2 + r.in(-20, 20), top = B(i).y + 66; if (haul - 44 > top + 30) { for (int y = top; y < haul - 30; ++y) { const int e = u + R(noise1(k.seed, y, 40, 116) * 6), w = 7 + R(noise1(k.seed, y, 13, 117) * 2); k.p.clear(e - w, y, 2 * w, 1).box(REAR, e - w, y, 2 * w, 1, ink::BASALT); } k.p.poly(PLAY, {{u - 16.0, haul - 44.0}, {u - 5.0, haul - 30.0}, {u - 5.0, haul - 24.0}, {u - 16.0, haul - 24.0}}, ink::RUST); } }
        links(k, riser + 4, haul - 8, L - 100, haul);
    }
    for (int i = 1; i <= n; ++i) {
        const int u = i < n ? B(i).u0 : B(n - 1).u1, top = B(i - 1).y, bottom = i < n ? B(i).y : q.quay;
        const int deep = std::min(150, (B(i - 1).u1 - B(i - 1).u0) * 6 / 10);
        const bool lived = q.form == 1 && bottom - top > 38 && deep > 60;
        const uint64_t h = r.next();
        if (lived) casemates(k, u, -1, bottom, bottom - top, deep, h); else retaining(k, u, top, bottom, h, i < n);
    }
    int widest = 0;
    for (int i = 1; i < n; ++i) if (B(i).u1 - B(i).u0 > B(widest).u1 - B(widest).u0) widest = i;
    const int crest = s.era == Era::Masonry ? 14 : 10;                       // room for the wall that starts the next bench
    for (int i = 0; i < n; ++i) offer(out, "ground", Up, B(i).u0 + 3, B(i).y, B(i).u1 - crest, B(i).y, {"bench", i == widest ? "great" : "lesser", i == 0 ? "top" : i + 1 == n ? "toe" : "middle", i > widest ? "below" : "above"}, 0, i > 0 ? B(i).y - B(i - 1).y : 0);
    offer(out, "ground", Up, riser - 12, B(0).y, riser + 48, B(0).y, {"shaft"});
    offer(out, "slope", Up, 12, B(0).y, riser - 18, B(0).y, {"crest"}); offer(out, "slope", Up, L - 90, q.quay, L - 8, q.quay, {"far"});
    const int a = B(n - 1).u1 + 6, e = L - 96;                                // the yard at the toe, level with the railway
    k.p.box(PLAY, a, q.quay - 9, std::min(76, e - a), 9, s.slab).box(PLAY, a, q.quay - 10, std::min(78, e - a), 2, s.lip).clear(a, q.quay - 28, 2, 18);
    offer(out, "ground", Up, a + 84, q.quay, std::max(a + 92, e), q.quay, {"yard"});
}
