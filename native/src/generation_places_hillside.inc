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
    q.form = r.in(0, 2);
    if (t.form >= 0) q.form = t.form;
    const int n = std::clamp(R(D / (q.form == 1 ? r.range(50, 62) : q.form == 0 ? r.range(46, 60) : r.range(64, 92))), 3, q.form == 1 ? 6 : 7);
    std::vector<double> w, d;
    const int great = r.in(1, std::max(1, n - 2));
    double sw = 0, sd = 0;
    for (int i = 0; i < n; ++i) { const double a = r.range(0.6, 1.5), b = r.range(0.7, 1.4); w.push_back(q.form == 2 && i == great ? 2.6 : a); d.push_back(b); sw += w.back(); sd += b; }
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
    t.form = q.form;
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
void draw_hillside(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Hill q = hill_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int n = static_cast<int>(q.bench.size()), L = t.len();
    const auto B = [&](int i) -> const Bench& { return q.bench[static_cast<std::size_t>(i)]; };
    const int riser = B(0).u0 - 52, limit = water_table(land.s.seed) - 16;
    // What the hill was opened for. The adit at the toe drains it and brings the ore out level with the railway; the shaft
    // comes down to meet it; and from that road the miners went wherever the ground paid.
    const int haul = q.quay + 6;
    {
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
        if (lived) casemates(k, u, -1, bottom, bottom - top, deep, h); else retaining(k, u, top, bottom, h);
    }
    const std::array<Room, 5> flow{Room::Vats, Room::Press, Room::Forge, Room::Work, Room::Store};
    int stack_at = -1, widest = 0;
    for (int i = 1; i < n; ++i) if (B(i).u1 - B(i).u0 > B(widest).u1 - B(widest).u0) widest = i;
    for (int i = n - 1; i >= 0; --i) {
        const auto& b = B(i);
        const int w = b.u1 - b.u0, drop = i > 0 ? b.y - B(i - 1).y : 60;
        Rng h = k.rng(2, i);
        const int crest = s.era == Era::Masonry ? 14 : 10;                       // room for the wall that starts the next bench
        const int clear = h.in(6, 18);
        int gap = 0, bw = std::max(50, w - crest - clear);
        const int lift = std::max(1, R(drop / 48.0));
        Brief m{};
        m.u = b.u0; m.floor = b.y; m.bay = s.era == Era::Concrete ? h.in(48, 60) : h.in(34, 44);
        m.height = std::clamp(drop / lift, 40, 58);                               // whole storeys to the bench above, so an upper floor walks out onto it
        const double clad = land.s.cladding * h.range(0.6, 1.5);
        if (h.chance(0.5)) { m.clad_a = 0; m.clad_b = clamp01(clad); } else { m.clad_a = clamp01(1 - clad); m.clad_b = 1; }
        for (std::size_t a = 0; a < m.rooms.size(); ++a) m.rooms[a] = a == 0 ? flow[static_cast<std::size_t>(std::min(4, i * 5 / n))] : small_use(h);
        m.great = great_use(h);
        m.cellars = q.form == 1 ? 0 : h.chance(0.5) ? 1 : 0;
        const Kit own = k.in_era(h.next(), 0.3);
        int top = 0;
        if (q.form == 0) {                                                         // one roof line stepping down the slope
            Block shed = block_of(m);
            shed.w = bw; shed.storeys = i == 0 ? h.in(3, 4) : lift + h.in(1, 2); shed.roof = Roof::Shed; shed.rise = std::min(46, 14 + bw / 7);
            if (h.chance(0.3) && shed.storeys > 1) shed.hall = 2;
            block(own, shed, h.next()); top = block_top(shed);
        } else if (q.form == 1) {                                                  // low houses along the edge of each terrace, gardens behind
            bw = std::max(50, R(bw * h.range(0.5, 0.8))); gap = h.chance(0.5) ? 0 : w - crest - clear - bw;
            m.footings = false;                                                    // the walls of the rooms below carry them
            m.u += std::max(0, gap); m.w = bw; m.storeys = h.in(1, 3); m.height = h.in(40, 46);
            const Mass kind = h.pick(std::array<Mass, 3>{Mass::Row, Mass::Row, Mass::Steps});
            mass(own, m, kind, h.next()); top = b.y - m.storeys * m.height;
            const int g0 = gap > 0 ? b.u0 + 10 : m.u + bw + 14, g1 = gap > 0 ? m.u - 10 : b.u1 - crest - 6;
            for (int u = g0; u < g1; u += 24) { const P tips = h.chance(0.5) ? ink::MOSS : ink::MOSSF; tree(c, REAR, k.x(u), b.y + 1, 18, 34, h.next(), ink::CHAR, ink::MOSSD, tips); }
        } else {
            m.w = bw; m.storeys = i == widest ? 5 : std::max(lift + 1, h.in(1, 3));
            const Mass kind = i == widest ? (h.chance(0.5) ? Mass::Nave : Mass::Court) : h.pick(std::array<Mass, 4>{Mass::Slab, Mass::Podium, Mass::Steps, Mass::Slab});
            if (i != widest && h.chance(0.25)) { bunker(own, b.u0 + 6, b.y, std::min(bw, 120), h.in(120, 160), ink::HEARTH); bw = std::min(bw, 120) + 6; top = b.y - 130; }
            else { mass(own, m, kind, h.next()); top = b.y - m.storeys * m.height; }
        }
        if (i > 1 && q.form != 1 && h.chance(0.45)) { const auto& up = B(i - 2); const double y0 = top - 4, y1 = up.y - 58; if (y0 > y1 + 24) conveyor(own, b.u0 + bw * 0.4, y0, up.u1 - 30, y1); }
        const int yard = m.u + bw + 8, edge = b.u1 - crest - 2;
        if (q.form != 1 && edge - yard > 26) { rail(k, REAR, yard, b.y - 4, edge - yard); if (edge - yard > 60) { lamp_post(k, yard + 24, b.y, 34); crates(k, yard + 34, b.y, std::min(60, edge - yard - 40), h.next()); } }
        if (stack_at < 0 && q.form != 1 && i > 0 && i < n - 1 && h.chance(0.45)) stack_at = i;
    }
    if (stack_at >= 0) {                                                           // flues run up the hill: the stacks stand on the crest, where the smoke clears it
        const int count = r.in(1, 3);
        for (int i = 0; i < count; ++i) { const int u = riser - 26 - i * 34, tall = r.in(130, 180) - i * 16; if (u > 20) chimney(k, u, k.finished(u) + 2, tall, 22, r.next()); }
    }
    { const int h = r.in(150, 200); headframe(k, riser + 17, B(0).y, h, 1); }
    {   // The quay at the toe: track, platform, wagons under the last building's chutes.
        const int a = B(n - 1).u1 + 6, e = std::min(L - 96, a + 420), y = q.quay;
        track(k, a, e, y);
        k.p.box(PLAY, a, y - 9, std::min(76, e - a), 9, s.slab).box(PLAY, a, y - 10, std::min(78, e - a), 2, s.lip).clear(a, y - 28, 2, 18);
        wagons(k, a + 92, e, y, r.next());
        for (int u = a + 40; u < e; u += 130) lamp_post(k, u, u < a + 78 ? y - 10 : y - 1, 46);
    }
    fringe(k, 12, B(0).u0 - 110, r.next()); fringe(k, L - 90, L - 8, r.next());
}
