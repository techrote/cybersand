// Water is caught high, held by a dam, cleaned in basins that step down the bank, and leaves by the river.
// Every level follows from the reservoir: a basin stands exactly as much lower as the water needs to get there.
enum class Unit : std::uint8_t { Settle, Filter, Well, Pumps };
struct Process { Unit kind; int u0, u1, deck, water, bed; };
struct Works { int form, head, dam, height, crest, toe, river0, river1, river, drop; std::vector<Process> units; };
Works works_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 110));
    Works q{};
    const int L = t.len();
    // Three ways to have water at the top of a bank: hold a valley back, bring it across one, or pump it up from the river.
    (void)r.next();
    q.form = t.shape == "aqueduct" ? 1 : t.shape == "tower" ? 2 : 0;
    q.head = t.top() + 12;
    q.height = r.in(118, 158);
    q.dam = R(L * (q.form == 2 ? r.range(0.10, 0.14) : r.range(0.22, 0.31)));
    q.crest = q.head - 13;
    q.toe = q.head + (q.form == 0 ? q.height : 22);
    int u = q.dam + (q.form == 0 ? 22 + R(q.height * 0.62) + r.in(58, 76) : 24), deck = q.toe - 6;
    q.river0 = R(L * r.range(0.76, 0.80));
    const int room_for = q.river0 - u;
    std::vector<Unit> chain;
    if (room_for > 640) chain = {Unit::Settle, Unit::Settle, Unit::Filter, Unit::Pumps};
    else if (room_for > 430) chain = r.chance(0.5) ? std::vector<Unit>{Unit::Settle, Unit::Filter, Unit::Pumps} : std::vector<Unit>{Unit::Settle, Unit::Well, Unit::Pumps};
    else chain = {Unit::Filter, Unit::Pumps};
    if (chain.size() == 4 && r.chance(0.4)) chain[1] = Unit::Well;
    if (q.form == 2) chain.front() = Unit::Well;                                             // a covered reservoir under the tower
    std::vector<double> w;
    double sum = 0;
    for (const auto kind : chain) { w.push_back(kind == Unit::Settle ? r.range(0.9, 1.2) : kind == Unit::Well ? 1.15 : kind == Unit::Filter ? r.range(1.1, 1.35) : r.range(1.35, 1.6)); sum += w.back(); }
    q.drop = q.form == 0 ? r.in(24, 38) : r.in(38, 54);
    for (std::size_t i = 0; i < chain.size(); ++i) {
        const int e = i + 1 == chain.size() ? q.river0 : u + R(room_for * w[i] / sum);
        q.units.push_back({chain[i], u, e, deck, deck + 9, deck + 9 + (chain[i] == Unit::Settle ? r.in(44, 58) : 26)});
        u = e; deck += q.drop;
    }
    q.river1 = R(L * 0.915);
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
    if (q.form == 1) { nat[1] = {q.dam * 0.24, t.top() + 34.0, 0.6}; nat[2] = {q.dam * 0.55, q.head + q.height * 0.82, 0.5}; nat[3] = {q.dam - 14.0, q.head + 26.0, 0.2}; }
    if (q.form == 2) { nat[1] = {q.dam * 0.4, t.top() + 0.0, 0.8}; nat[2] = {q.dam * 0.7, t.top() + 4.0, 0.5}; nat[3] = {q.dam - 6.0, q.toe - 8.0, 0.2}; }
    t.nat.clear();
    for (auto& c : nat) t.nat.push_back({static_cast<double>(world(R(c.x))), c.y, c.rough});
    if (flip) std::reverse(t.nat.begin(), t.nat.end());
    const auto cut = [&](int a, int b, int y) { const int l = std::min(world(a), world(b)), rr = std::max(world(a), world(b)); t.grade.push_back({l, rr, static_cast<double>(y), static_cast<double>(y)}); };
    if (q.form == 0) cut(q.dam, q.units.front().u0, q.toe);
    if (q.form == 2) cut(q.dam - 54, q.units.front().u0, q.toe - 8);
    for (const auto& b : q.units) cut(b.u0, b.u1, b.deck);
    {   // dredged to a flat bed beside the quay
        const int l = std::min(world(q.river0), world(q.river0 + 58)), rr = std::max(world(q.river0), world(q.river0 + 58));
        t.grade.push_back({l, rr, q.river + (flip ? 55.0 : 50.0), q.river + (flip ? 50.0 : 55.0)});
    }
    t.anchors = {{"water", world(q.dam), q.head}, {"crest", world(q.dam + 10), q.crest}, {"water", world(q.river0 + 40), q.river}};
}
// Water carried across a valley on arches, from a tunnel mouth in the far slope. It arrives at the height it left.
void aqueduct(const Kit& k, const Works& q, Rng& r) {
    const auto& s = k.s;
    const int a = 26, b = q.dam + 26, y = q.head - 6, n = std::max(3, (b - a) / 62);
    const P body = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::PALE : ink::BOARD, dark = s.era == Era::Masonry ? ink::KILN : ink::SOOT, stone = s.era == Era::Concrete ? ink::CONC : ink::DRESS;
    for (int i = 0; i < n; ++i) {
        const double l = a + static_cast<double>(b - a) * i / n, e = a + static_cast<double>(b - a) * (i + 1) / n, m = (l + e) / 2, rx = (e - l) / 2 - 6;
        const int base = std::max(k.rock(R(l)) + 6, y + 30);
        k.p.box(REAR, R(l) - 7, y + 16, 14, base - y - 16, body).box(REAR, R(l) + 2, y + 16, 5, base - y - 16, dark).box(PLAY, R(l) - 11, base - 12, 22, 16, stone);
        for (int v = y + 58; v < base - 20; v += 52) k.p.box(REAR, R(l) - 9, v, 18, 4, stone);
        for (int u = R(l); u < R(e); ++u) {
            const double v = (u + 0.5 - m) / rx, h = std::abs(v) < 1 ? 26 * (1 - std::sqrt(1 - v * v)) : 26;
            k.p.box(REAR, u, y + 14, 1, 6 + R(h), body);
            if (std::abs(v) < 1) k.p.box(REAR, u, y + 18 + R(h), 1, 4, stone);
            if (base - y > 120) { const int w = y + 92; k.p.box(REAR, u, w, 1, 4 + R(h * 0.6), body).box(REAR, u, w - 2, 1, 2, stone); }       // a lower tier where the valley is deep
        }
    }
    k.p.box(PLAY, a - 14, y, b - a + 14, 18, stone).clear(a - 14, y, b - a + 8, 13).box(REAR, a - 14, y, b - a + 8, 13, dark).box(PLAY, a - 14, y + 18, b - a + 14, 2, s.lip).box(REAR, a - 14, y - 7, b - a + 14, 7, body).box(REAR, a - 14, y - 8, b - a + 14, 2, stone);
    if (k.land.s.water > 0) pour(k, a - 14, b - 6, q.head, y + 13);
    k.p.arc(PLAY, a - 12, y + 6, 18, 25, 0, stone).arc(PLAY, a - 12, y + 6, 11, 18, 0, 0).arc(REAR, a - 12, y + 6, 11, 18, 0, ink::BASALT).box(PLAY, a - 24, y + 13, 30, 7, stone);           // tunnel mouth
    if (k.land.s.water > 0) pour(k, a - 23, a, q.head, y + 13);
    const int w = 34, top = y - r.in(52, 78);                                                  // the valve house it runs into
    k.p.box(PLAY, b - 8, top, w, y - top + 26, s.wall).clear(b - 1, top + 7, w - 14, y - top + 6).box(REAR, b - 1, top + 7, w - 14, y - top + 6, s.back).box(PLAY, b - 10, top - 4, w + 4, 5, s.cap);
    window(k, PLAY, b + 4, top + 12, 11, 24, ink::LIT);
    valve(k, REAR, b + 9, y - 6, 6);
    if (s.era == Era::Concrete) k.p.box(PLAY, b - 12, top - 9, w + 8, 5, s.roof); else k.p.poly(PLAY, {{b - 14.0, top - 4.0}, {b - 8 + w / 2.0, top - 28.0}, {b - 2.0 + w, top - 4.0}}, s.roof);
}
// A tank above everything it serves, filled by a main that climbs the whole bank from the pumps.
void water_tower(const Kit& k, const Works& q, const Process& pumps, Rng& r) {
    const auto& s = k.s;
    const int u = q.dam - 6, y = k.finished(u) + 2, h = r.in(150, 200), w = r.in(37, 48) * 2, th = r.in(50, 66), tank = y - h;
    k.p.line(REAR, u + 8, y + 4, pumps.u0 + 40, pumps.deck + 24, 9, ink::BARE).line(REAR, u + 8, y + 1, pumps.u0 + 40, pumps.deck + 21, 2, ink::EDGE);
    if (s.era == Era::Masonry) {
        k.p.poly(PLAY, {{u - w * 0.36, y + 0.0}, {u - w * 0.30, tank + th + 0.0}, {u + w * 0.30, tank + th + 0.0}, {u + w * 0.36, y + 0.0}}, ink::BRICK);
        for (int v = tank + th + 14, i = 0; v < y - 40; v += 34, ++i) for (const int a : {-14, 4}) { k.p.box(PLAY, u + a - 2, v - 2, 14, 23, ink::DRESS).box(PLAY, u + a, v, 10, 19, (i + a) % 3 == 0 ? ink::LIT : ink::PANE).box(PLAY, u + a + 5, v, 1, 19, ink::IRON); }
        for (int a = -R(w * 0.30); a <= R(w * 0.30); a += 12) k.p.box(PLAY, u + a - 1, tank + th - 4, 5, 12, ink::DRESS);
        k.p.box(PLAY, u - R(w * 0.36) - 4, y - 10, R(w * 0.72) + 8, 12, ink::DRESS).box(PLAY, u - 8, y - 32, 16, 30, ink::FLAKE);
    } else {
        for (const double a : {-0.36, -0.12, 0.12, 0.36}) k.p.line(PLAY, u + a * w * 1.15, y, u + a * w, tank + th, s.era == Era::Civic ? 6 : 5, s.era == Era::Civic ? ink::PALE : s.frame);
        for (int v = tank + th + 30; v < y - 14; v += 36) k.p.box(REAR, u - R(w * 0.38), v, R(w * 0.76), 4, s.era == Era::Civic ? ink::PALE : s.frame);
        if (s.era == Era::Concrete) for (int v = tank + th; v < y - 30; v += 36) k.p.line(REAR, u - w * 0.37, v, u + w * 0.37, v + 34, 1, ink::IRON).line(REAR, u + w * 0.37, v, u - w * 0.37, v + 34, 1, ink::IRON);
    }
    k.p.box(REAR, u - 4, tank + th, 8, y - tank - th, ink::BARE).box(REAR, u - 3, tank + th, 2, y - tank - th, ink::EDGE);
    const P skin = s.era == Era::Masonry ? ink::RUST : s.era == Era::Civic ? ink::LIME : ink::BOARD;
    k.p.box(PLAY, u - w / 2, tank, w, th, skin).clear(u - w / 2 + 6, tank + 6, w - 12, th - 12).box(REAR, u - w / 2 + 6, tank + 6, w - 12, th - 12, ink::SOOT);
    if (k.land.s.water > 0) pour(k, u - w / 2 + 6, u + w / 2 - 6, tank + 16, tank + th - 6);
    for (int v = tank + 10; v < tank + th - 4; v += 13) k.p.box(PLAY, u - w / 2 - 2, v, 8, 3, s.trim).box(PLAY, u + w / 2 - 6, v, 8, 3, s.trim);
    k.p.box(PLAY, u - w / 2 - 6, tank + th - 2, w + 12, 5, s.cap).box(PLAY, u - w / 2 - 5, tank - 3, w + 10, 5, s.cap);
    rail(k, REAR, u - w / 2 - 5, tank + th - 2, w + 10, 9);
    if (s.era == Era::Concrete) k.p.box(PLAY, u - w / 2 + 8, tank - 8, w - 16, 5, s.roof); else k.p.poly(PLAY, {{u - w / 2 - 6.0, tank - 3.0}, {u + 0.0, tank - 34.0}, {u + w / 2 + 6.0, tank - 3.0}}, s.roof);
    k.p.box(REAR, u - 1, tank - 58, 2, 28, ink::IRON).box(REAR, u - 2, tank - 60, 4, 3, ink::LRED);
    ladder(k, REAR, u + w / 2 - 14, tank + th, y - tank - th);
    footing(k, u - R(w * 0.36), y, 8, s.slab, s.plinth);
    footing(k, u + R(w * 0.30), y, 8, s.slab, s.plinth);
}
void land_basins(const Kit& k, std::vector<Socket>* out) {
    const Land& land = k.land;
    const Site& t = k.site;
    Canvas& c = k.c;
    const Works q = works_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const bool wet = land.s.water > 0;
    const auto& last = q.units.back();
    const int riser = last.u0 + 26, pump_floor = last.deck + 44;
    {   // Below the pumps, a second source: a shaft sunk to a bed that holds water, and headings driven along it to gather more.
        const int limit = water_table(land.s.seed) - 20, lo = pump_floor + 110;
        const bool deep = lo + 60 < limit && r.chance(0.65);
        const int f = deep ? best_floor(k, riser - 160, riser + 120, 44, lo, std::min(limit, lo + 170)) : pump_floor + 90;
        shaft(k, riser, pump_floor + 8, f, 30, false);
        if (deep) {
            const int left = r.in(150, 330), right = r.in(60, 150), fall = r.in(8, 30);
            tube(k, {static_cast<double>(riser - left), static_cast<double>(f - fall), riser + 2.0, static_cast<double>(f), 0}, 30, Use::Water, r.next());
            const Hall h = hall_for(k, riser + 24 + right / 2, right + 40, 66, f, f + 1, Room::Pumps, false);
            hall(k, h, r.next());
            k.p.clear(riser + 24, f - 30, 12, 30).box(REAR, riser + 24, f - 30, 12, 30, s.dim);
        }
        links(k, riser, f, riser + 30, f);
        // The dam has a throat of its own: a bell mouth in the lake, a drop through rock, and a tunnel that comes out below.
        if (q.form == 0) {
            const int u = std::max(40, q.dam / 2 - 20), f2 = q.toe + 58, mouth = std::max(k.finished(u), k.finished(u + 26)) + 2;
            if (mouth < f2 - 50) { tube(k, {u + 13.0, f2 - 14.0, static_cast<double>(q.units.front().u0 - 14), f2 + 0.0, 0}, 32, Use::Water, r.next()); shaft(k, u, mouth + 9, f2 - 36, 26, false); k.p.clear(u, f2 - 48, 26, 18).box(PLAY, u - 8, mouth, 42, 9, s.slab); shaft(k, q.units.front().u0 - 40, q.toe + 30, f2 - 26, 20, false); k.p.clear(q.units.front().u0 - 40, f2 - 34, 20, 14); }
        }
    }

    int from = q.dam + 26, level = q.toe - 26;
    if (q.form == 1) { aqueduct(k, q, r); from = q.dam + 10; level = q.head + 14; }
    if (q.form == 2) { water_tower(k, q, last, r); from = q.dam + 14; level = q.toe - 10; }
    if (q.form == 0) {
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
    lake(k, d - 1, 0, q.head);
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
    }
    // The conduit: one falling line from the head to the pumps, seen wherever the ground is open.
    for (std::size_t i = 0; i < q.units.size(); ++i) {
        const auto& b = q.units[i];
        const int w = b.u1 - b.u0;
        const bool end = i + 1 == q.units.size();
        const int next_deck = end ? q.river + 8 : b.deck + q.drop;
        retaining(k, b.u1, b.deck, end ? q.river + 44 : next_deck, r.next());
        const int inner1 = b.u1 - (s.era == Era::Masonry ? 26 : 20);
        const int under = b.bed + 8;
        if (b.kind == Unit::Filter) {                                                            // filtered water waits in the dark under its own beds
            const int cell = r.in(44, 66);
            k.p.box(PLAY, b.u0 + 2, under, inner1 - b.u0 + 4, cell + 10, s.slab);
            vaults(k, b.u0 + 10, under + 6, inner1 - b.u0 - 10, cell - 4, 40);
            pour(k, b.u0 + 10, inner1, under + 6 + cell / 2, under + 2 + cell);
        }
        if (b.kind == Unit::Settle) {                                                            // a solid floor falling to a sludge drain
            k.p.box(PLAY, b.u0 + 2, under, inner1 - b.u0 + 4, 14, s.slab);
            for (int u = b.u0 + 20; u < inner1 - 14; u += 48) ground_line(k, u, under + 14, 3);
            k.p.arc(PLAY, b.u0 + 30, under + 12, 13, 13, 0, s.slab).arc(PLAY, b.u0 + 30, under + 12, 8, 8, 0, 0).arc(REAR, b.u0 + 30, under + 12, 8, 8, 0, ink::BASALT);
        }
        switch (b.kind) {
        case Unit::Settle: {
            k.p.box(PLAY, b.u0 + 2, b.deck - 2, inner1 - b.u0 + 4, b.bed - b.deck + 10, s.slab).clear(b.u0 + 10, b.deck - 2, inner1 - b.u0 - 10, b.bed - b.deck + 2);
            k.p.box(REAR, b.u0 + 10, b.deck + 2, inner1 - b.u0 - 10, b.bed - b.deck, s.era == Era::Masonry ? ink::GLAZE : ink::SOOT);
            for (int u = b.u0 + 34; u < inner1 - 10; u += 40) k.p.box(REAR, u, b.deck, 5, b.bed - b.deck, s.dim);
            k.p.poly(PLAY, {{b.u0 + 10.0, b.bed - 14.0}, {b.u0 + 44.0, b.bed + 1.0}, {b.u0 + 10.0, b.bed + 1.0}}, s.slab).poly(PLAY, {{inner1 + 0.0, b.bed - 9.0}, {inner1 + 0.0, b.bed + 1.0}, {inner1 - 60.0, b.bed + 1.0}}, s.slab);
            k.p.box(PLAY, b.u0 + w / 2, b.deck - 2, 4, b.bed - b.deck - 14, s.plinth).box(PLAY, b.u0 + 8, b.deck - 4, inner1 - b.u0 - 6, 3, s.frame);              // baffle: slows the water, lets the clear part under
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
                k.p.clear(a, b.deck, e, b.bed - b.deck).box(REAR, a, b.deck, e, b.bed - b.deck, ink::GLAZE).box(PLAY, a, b.bed - 14, e, 9, ink::TERRAZZO).box(PLAY, a, b.bed - 5, e, 5, ink::GABION);
                pour(k, a, a + e, b.water - 3, b.bed);
                k.p.box(REAR, a + e / 2 - 3, b.bed + 8, 6, 14, ink::CUPIPE).box(REAR, a - 6, b.deck - 14, 2, 14, s.accent).box(REAR, a - 9, b.deck - 18, 8, 5, s.metal);
            }
            break;
        }
        case Unit::Well: {
            const int y = b.deck + 14, h = b.bed + 8 - y + (q.form == 2 && i == 0 ? 78 : 34);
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
            k.p.clear(riser, pump_floor, 30, 9);
            k.p.box(PLAY, riser, pump_floor, 30, 2, ink::GRATE);
            const int tall = r.in(190, 250);
            chimney(k, b.u0 - 14 + (i > 0 ? 0 : 30), b.deck - q.drop, tall, 26, r.next());
            break;
        }
        }
        // line to the next level
        const int to = b.kind == Unit::Pumps ? b.u0 + 60 : b.u0 + 14, in = b.kind == Unit::Pumps ? pump_floor - 20 : b.water + 6;
        k.p.line(REAR, from, level, to, in, 11, s.metal).line(REAR, from, level - 3, to, in - 3, 2, ink::EDGE);
        from = inner1 - 6; level = b.bed - 6;
    }
    // The river, and the far bank nobody had to build.
    lake(k, q.river0, t.len(), q.river);
    {
        const int y = q.river - 16;
        k.p.arc(PLAY, q.river0 - 2, y, 9, 13, 0, s.trim, -1, 1).box(PLAY, q.river0 - 20, y - 9, 24, 18, 0).box(REAR, q.river0 - 20, y - 9, 24, 18, ink::BASALT).box(PLAY, q.river0 - 20, y + 5, 22, 4, s.slab);
        if (wet) k.p.box(REAR, q.river0, y + 2, 6, 22, ink::WATER);
        for (int u = q.river1 - 90; u < q.river1 + 30; u += 13) { Rng h = k.rng(5, u); const int bed = k.finished(u), rx = h.in(6, 13), ry = h.in(5, 9); k.p.arc(PLAY, u, bed, rx, ry, 0, h.chance(0.5) ? ink::FACET : ink::DEEP); }
        for (int u = q.river1; u < t.len(); u += 30) { Rng h = k.rng(6, u); if (gentle(land, k.x(u)) && h.chance(0.7)) tree(c, REAR, k.x(u), k.natural(u) + 2, 50, 104, h.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
        for (int u = 6; u < (q.form == 0 ? q.dam / 3 : q.form == 2 ? q.dam - 70 : 0); u += 30) { Rng h = k.rng(7, u); if (gentle(land, k.x(u)) && h.chance(0.7)) tree(c, REAR, k.x(u), k.natural(u) + 2, 50, 110, h.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
    }
    for (const auto& b : q.units) if (b.kind == Unit::Settle) offer(out, "span", Up, b.u0 - 30, b.deck - 6, b.u1 - (k.s.era == Era::Masonry ? 26 : 20) + 40, b.deck - 6, {"basin"});
    offer(out, "water", Up, q.river0 + 64, q.river, q.river1 - 20, q.river, {"river"}, 0, 44);
    offer(out, "slope", Up, q.river1 + 10, q.river, t.len() - 8, q.river, {"far"});
    if (q.form != 1) offer(out, "slope", Up, 8, q.head, q.form == 0 ? q.dam / 3 : q.dam - 70, q.head, {"crest"});
}
void end_basins(const Kit& k) { const Works q = works_of(k.land.s, k.site); tide(k, q.river0 - 14, k.site.len(), q.river); }
