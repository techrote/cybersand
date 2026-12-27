// The edge of deep water. Land stops at a wall that has to stand in mud and carry cranes, so half of what is built here
// is below the quay: piles, tie rods, culverts, and a dock dug lower than the sea and kept dry by one gate.
struct Quay { int form, edge, y, sea, bed, far_, dock0, dock1, sill; };
Quay quay_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 230));
    Quay q{};
    const int L = t.len();
    q.form = r.in(0, 2);
    if (t.form >= 0) q.form = t.form;
    q.y = std::clamp((t.top() + t.toe()) / 2 + 6, 440, 560);
    q.sea = q.y + r.in(26, 40);
    q.bed = q.sea + r.in(88, 130);
    q.edge = R(L * (q.form == 0 ? r.range(0.60, 0.68) : r.range(0.42, 0.54)));
    q.far_ = R(L * 0.93);
    const int w = r.in(250, 330);
    q.dock1 = q.edge - 26; q.dock0 = q.dock1 - std::min(w, q.edge - 260);
    q.sill = q.sea + r.in(62, 84);
    return q;
}
void plan_harbour(const Settings& s, Site& t) {
    const Quay q = quay_of(s, t);
    t.form = q.form;
    const Lay lay{t, !t.right};
    const double L = t.len();
    lay.natural({{0, static_cast<double>(t.top()), 1}, {L * 0.09, q.y - 14.0, 0.5}, {L * 0.16, q.y + 0.0, 0.2}, {q.edge - 8.0, q.y + 4.0, 0.1}, {q.edge + 40.0, q.bed + 0.0, 0.1}, {L * 0.80, q.bed - 8.0, 0.5}, {q.far_ - 20.0, q.sea + 10.0, 0.4}, {q.far_ + 16.0, q.sea - 22.0, 0.4}, {L, static_cast<double>(t.toe()), 1}});
    lay.cut(R(L * 0.13), q.edge, q.y);
    lay.slope(q.edge, q.edge + 60, q.bed + 0.0, q.bed + 4.0);
    t.anchors = {{"water", lay.x(q.edge + 60), q.sea}, {q.form == 0 ? "shaft" : "crest", lay.x((q.dock0 + q.dock1) / 2), q.y}};
}
void quay_wall(const Kit& k, const Quay& q, int behind_, uint64_t seed) {
    const auto& s = k.s;
    Rng r(seed);
    const int foot = q.bed + 46, u = q.edge;
    if (s.era == Era::Masonry) {
        k.p.poly(PLAY, {{u - 20.0, q.y + 0.0}, {u + 0.0, q.y + 0.0}, {u + 4.0, q.bed + 16.0}, {u - 54.0, q.bed + 16.0}, {u - 48.0, q.bed - 30.0}, {u - 34.0, q.bed - 34.0}, {u - 32.0, q.sea + 24.0}}, ink::DRESS).poly(PLAY, {{u - 14.0, q.y + 10.0}, {u - 7.0, q.y + 10.0}, {u - 7.0, q.bed + 6.0}, {u - 40.0, q.bed + 6.0}, {u - 26.0, q.sea + 24.0}}, ink::COBBLE);
        for (int a = u - 52; a < u + 4; a += 9) k.p.box(PLAY, a, q.bed + 16, 4, 40, ink::OAK);
    } else {
        k.p.box(PLAY, u - 7, q.y, 7, foot - q.y + 30, s.era == Era::Civic ? ink::RUST : s.slab).box(PLAY, u - 2, q.y, 2, foot - q.y + 30, ink::SCORED);
        k.p.line(PLAY, u - 6, q.y + 30, u - behind_, q.y + 36, 2, ink::SCORED).box(PLAY, u - behind_ - 6, q.y + 16, 9, 44, s.slab);        // tied back to a buried plate
        k.p.box(PLAY, u - 78, q.y + 6, 78, 13, s.slab);                                              // the deck behind it stands on piles of its own
        for (int a = u - 70; a < u - 12; a += 20) k.p.box(PLAY, a, q.y + 19, 6, std::max(60, k.rock(a) + 26 - q.y - 19), s.era == Era::Civic ? ink::PALE : s.slab);
    }
    k.p.box(PLAY, u - 26, q.y - 3, 30, 8, s.hold_cap).box(PLAY, u + 2, q.y + 8, 4, q.sea - q.y + 12, ink::RUBBER);
    for (const int a : {u - 16, u - 8}) k.p.box(PLAY, a, q.y - 9, 5, 6, ink::IRON);
}
void portal_crane(const Kit& k, int u, int y, int reach, int dir, uint64_t seed) {
    Rng r(seed);
    const P leg = r.chance(0.5) ? ink::NAVY : leg_paint(k);
    const int h = r.in(96, 140);
    lattice(k, REAR, u - 24, y - 4, 10, u - 12, y - h, 8, 5, leg, leg);
    lattice(k, REAR, u + 24, y - 4, 10, u + 12, y - h, 8, 5, leg, leg);
    k.p.box(REAR, u - 30, y - 10, 14, 7, ink::IRON).box(REAR, u + 17, y - 10, 14, 7, ink::IRON).box(REAR, u - 25, y - 46, 50, 5, leg);
    k.p.box(REAR, u - 20, y - h - 6, 40, 7, leg).box(REAR, u - 15 - dir * 8, y - h - 30, 30, 24, leg).box(REAR, dir > 0 ? u + 2 : u - 14, y - h - 26, 12, 11, ink::LIT).box(REAR, u - dir * 34 - 9, y - h - 26, 18, 18, ink::SOOT);
    const int tip = u + dir * reach, ty = y - h - 54;
    k.p.line(REAR, u + dir * 6, y - h - 22, tip, ty, 4, leg).line(REAR, u, y - h - 62, tip, ty, 1, ink::IRON).line(REAR, u, y - h - 28, u, y - h - 62, 4, leg).line(REAR, u, y - h - 62, u - dir * 34, y - h - 24, 1, ink::IRON);
    const int drop = r.in(60, 150);
    k.p.box(REAR, tip, ty, 1, drop, ink::IRON).box(REAR, tip - 3, ty + drop, 7, 5, ink::SIGNAL);
    if (r.chance(0.6)) k.p.box(REAR, tip - 13, ty + drop + 9, 27, 14, ink::OAK).frame(REAR, tip - 13, ty + drop + 9, 27, 14, 1, ink::TAR);
}
// A ship cut lengthwise: plates, frames, decks, an engine low and aft. Built like a building that has to float.
void ship(const Kit& k, int u, int keel, int len, int depth, int dir, uint64_t seed) {
    if (!k.sees(u - 140, keel - depth - 230, len + 280, depth + 260)) return;
    Rng r(seed);
    const P hull = r.pick(std::array<P, 3>{ink::OXIDE, ink::NAVY, ink::MATTE});
    const int deck_y = keel - depth;
    const auto w0 = [&](int y) { const double v = static_cast<double>(y - deck_y) / depth; return dir > 0 ? R(30 * v * v) : R(52 * v * v * v); };         // stern
    const auto w1 = [&](int y) { const double v = static_cast<double>(y - deck_y) / depth; return dir > 0 ? R(52 * v * v * v) : R(30 * v * v); };         // bow
    for (int y = deck_y - 8; y < keel; ++y) {
        const int yy = std::max(y, deck_y), a = u + w0(yy), e = u + len - w1(yy), t = y > keel - 10 ? 9 : 4;
        k.p.box(PLAY, a, y, e - a, 1, y > keel - 7 ? hull : 0).box(PLAY, a, y, t, 1, y > keel - depth / 3 ? ink::OXIDE : hull).box(PLAY, e - t, y, t, 1, y > keel - depth / 3 ? ink::OXIDE : hull);
        if (y >= deck_y) k.p.box(REAR, a + t, y, e - a - 2 * t, 1, fmod_(y - deck_y, 15) == 0 ? ink::IRON : ink::MATTE);
    }
    const int mid = deck_y + depth / 2, in0 = u + 24, in1 = u + len - 44;
    k.p.box(PLAY, u + w0(deck_y) + 2, deck_y, len - 8, 4, ink::EDGE).box(PLAY, in0 - 14, mid, in1 - in0 + 28, 4, ink::PLATE);
    const int n = std::max(3, len / 78);
    for (int i = 0; i < n; ++i) {
        const int a = in0 + (in1 - in0) * i / n, w = in0 + (in1 - in0) * (i + 1) / n - a;
        if (i > 0) k.p.box(PLAY, a - 2, deck_y + 4, 4, depth - 12 - (i % 2 ? 0 : 30), ink::PLATE);
        const Room above = r.pick(std::array<Room, 4>{Room::Store, Room::Office, Room::Pipes, Room::Canteen});
        fit_out(k, a, deck_y + 4, w, mid - deck_y - 4, above, r.next());
        fit_out(k, a, mid + 4, w, keel - 7 - mid - 4, i == (dir > 0 ? 1 : n - 2) ? Room::Boilers : i == (dir > 0 ? 0 : n - 1) ? Room::Engine : Room::Store, r.next());
        if (i % 2 == 1) k.p.clear(a + w / 3, deck_y, w / 3, 4);                                         // hatch
    }
    // Above deck no two are alike: a tramp with its house amidships or aft, a tall ship, a tanker that is mostly pipe.
    const int type = r.in(0, 3), by = deck_y - 8;
    const auto along = [&](double v) { return dir > 0 ? u + R(len * v) : u + len - R(len * v); };
    if (type < 3) {
        const double at = type == 0 ? 0.24 : type == 1 ? 0.52 : 0.16;
        const int decks = r.in(2, 4), w = r.in(58, 88), bu = along(at) - w / 2;
        const P paint = r.chance(0.5) ? ink::PALE : ink::BONE;
        for (int i = 0; i < decks; ++i) {
            const int a = bu + i * 7, e = w - i * 15, v = by - 23 * (i + 1);
            if (e < 22) break;
            k.p.box(PLAY, a - 3, v, e + 6, 3, ink::EDGE).box(REAR, a + 3, v + 3, e - 6, 20, paint).box(PLAY, a, v + 3, 3, 20, paint).box(PLAY, a + e - 3, v + 3, 3, 20, paint);
            for (int q = 8; q < e - 10; q += 11) k.p.box(REAR, a + q, v + 8, 6, 7, i + 1 == decks ? ink::LIT : ink::PANE);
        }
        const int top = by - 23 * decks, funnels = type == 1 ? r.in(1, 3) : 1;
        for (int i = 0; i < funnels; ++i) { const int c = along(at + (i - (funnels - 1) / 2.0) * 0.12 + (funnels == 1 ? 0.02 : 0)), y0 = funnels == 1 ? top + 12 : by; k.p.poly(REAR, {{c - 13.0, y0 + 0.0}, {c - 10.0, top - 40.0}, {c + 10.0, top - 40.0}, {c + 13.0, y0 + 0.0}}, hull).box(REAR, c - 10, top - 33, 21, 8, ink::SIGNAL); }
    }
    if (type == 3) for (const double v : {0.22, 0.5, 0.76}) {                                               // three masts, square yards
        const int c = along(v), t = v == 0.5 ? 190 : 160;
        k.p.box(REAR, c, by - t, 4, t + 10, ink::OAK);
        for (int i = 0; i < 4; ++i) { const int w = 62 - i * 11, y = by - 34 - i * (t - 40) / 4; k.p.box(REAR, c - w / 2, y, w, 3, ink::OAK).box(REAR, c - w / 2 + 2, y + 3, w - 4, 5, ink::BONE); }
        k.p.line(REAR, c, by - t + 4, along(v + 0.16), by, 1, ink::IRON).line(REAR, c, by - t + 4, along(v - 0.13), by, 1, ink::IRON);
    } else if (type == 2) { pipe_h(k, REAR, std::min(along(0.34), along(0.92)), by - 16, R(len * 0.58), 6, ink::OXIDE, 30); for (int i = 0; i < 4; ++i) valve(k, REAR, along(0.42 + i * 0.13), by - 22, 5); }
    else for (const double v : {type == 0 ? 0.5 : 0.24, 0.78}) { const int c = along(v); k.p.box(REAR, c, by - 110, 3, 112, ink::OAK).line(REAR, c, by - 20, c + 42, by - 76, 2, ink::OAK).line(REAR, c, by - 20, c - 42, by - 76, 2, ink::OAK).line(REAR, c, by - 108, c + 42, by - 76, 1, ink::IRON).line(REAR, c, by - 108, c - 42, by - 76, 1, ink::IRON); }
}
void draw_harbour(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Quay q = quay_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len();
    const bool wet = land.s.water > 0;
    const int first = R(L * 0.15);
    const int tie = r.in(120, 160);
    quay_wall(k, q, tie, r.next());
    lake(k, q.edge, L, q.sea);
    int land_end = q.edge - 34;
    if (q.form == 0) {                                                     // graving dock
        const int a = q.dock0, b = q.dock1, f = q.sill + 24, steps = 5, tread = 13;
        land_end = a - 26;
        k.p.box(PLAY, a - 22, q.y - 2, b - a + 34, f - q.y + 34, s.era == Era::Masonry ? ink::DRESS : s.slab);
        for (int i = 0; i < steps; ++i) {                                                               // altars: ledges to shore a hull against
            const int y0 = q.y - 4 + (f - q.y + 4) * i / steps, y1 = q.y - 4 + (f - q.y + 4) * (i + 1) / steps;
            k.p.clear(a + i * tread, y0, b - a - i * tread, y1 - y0).box(REAR, a + i * tread, y0, b - a - i * tread, y1 - y0, i % 2 ? ink::COBBLE : ink::SOOT).box(REAR, a, y1 - 3, b - a, 3, s.trim);
        }
        for (int u = a + 80; u < b - 10; u += 26) k.p.box(PLAY, u, f - 14, 12, 14, ink::OAK);
        const int bow = r.chance(0.5) ? 1 : -1;
        ship(k, a + 76, f - 14, b - a - 92, 74, bow, r.next());
        k.p.box(PLAY, b, q.y - 12, 26, f - q.y + 26, ink::RUST).clear(b + 7, q.y - 4, 12, 22).clear(b + 7, q.y + 26, 12, f - q.y - 22).box(REAR, b + 7, q.y - 4, 12, f - q.y + 8, ink::MATTE).box(PLAY, b - 2, q.y - 16, 30, 5, ink::EDGE); rail(k, REAR, b, q.y - 16, 26);     // the caisson that is the gate
        // Under the floor: the culvert that empties it, and the pumps at the low end.
        const Hall h{a - 210, a - 40, f + 34, 74, Room::Pumps, Vault::Bays};
        hall(k, h, r.next());
        k.p.box(PLAY, a - 44, f + 10, 110, 28, s.slab).clear(a - 44, f + 14, 104, 18).box(REAR, a - 44, f + 14, 104, 18, ink::BASALT).box(PLAY, a + 52, f, 9, 14, ink::GRATE);
        shaft(k, a - 200, q.y, h.floor - 60, 26, true); k.p.clear(a - 200, h.floor - 64, 26, 10);
        portal_crane(k, a - 4 - 30, q.y, 130, 1, r.next());
    } else if (q.form == 1) {                                              // finger pier: a street on stilts, running out
        const int reach = std::min(q.far_ - q.edge - 90, r.in(270, 380)), y = q.y + 2;
        k.p.box(PLAY, q.edge, y, reach, 9, s.slab).box(PLAY, q.edge, y, reach, 2, s.lip);
        for (int u = q.edge + 22, i = 0; u < q.edge + reach; u += 34, ++i) { const int f = std::max(k.rock(u) + 14, q.bed + 30); k.p.box(i % 3 == 0 ? PLAY : REAR, u, y + 9, 7, f - y - 9, s.era == Era::Masonry ? ink::OAK : s.slab); if (i % 2) k.p.line(REAR, u - 30, y + 14, u + 3, q.sea + 18, 3, ink::TAR); }
        Brief b{};
        b.u = q.edge + 34; b.w = reach - 110; b.floor = y; b.storeys = 1; b.height = 48; b.bay = 46; b.clad_a = 0; b.clad_b = clamp01(land.s.cladding + 0.2); b.rooms.fill(Room::Store); b.footings = false;
        Block shed = block_of(b); shed.roof = r.chance(0.5) ? Roof::Saw : Roof::Shells;
        block(k, shed, r.next());
        const int arm = r.in(90, 130);
        portal_crane(k, q.edge + reach - 36, y, arm, 1, r.next());
        const int sl = std::min(300, q.far_ - q.edge - reach - 60);
        if (sl > 170) ship(k, q.edge + reach + 14, q.sea + 40, sl, 70, 1, r.next());
        k.p.box(REAR, q.edge + reach - 6, y - 60, 5, 60, ink::BONE).box(REAR, q.edge + reach - 10, y - 74, 13, 14, ink::LRED);
    } else {                                                               // slip: a hull going down to the water on its own weight
        const int a = q.edge + 40, len = std::min(310, q.far_ - a - 60);
        const int bow = r.chance(0.5) ? 1 : -1, arm = r.in(120, 160), arm2 = r.in(90, 120), way = r.chance(0.5) ? 1 : -1;
        ship(k, a, q.sea + 42, len, 78, bow, r.next());
        portal_crane(k, q.edge - 40, q.y, arm, 1, r.next());
        const int more = q.edge - 230;
        if (more > first + 160) portal_crane(k, more, q.y, arm2, way, r.next());
    }
    // Warehouses: deep, blind towards the town, gabled towards the water, cellars dry or not used.
    track(k, first - 10, land_end + (q.form == 0 ? 0 : 20), q.y);
    int u = first;
    for (int i = 0; u < land_end - 90; ++i) {
        const int left = land_end - 40 - u, w = left < 330 ? left : r.in(150, 270);
        if (w < 80) break;
        Brief b{};
        b.u = u; b.w = w; b.floor = q.y; b.storeys = r.in(3, 5); b.height = r.in(40, 46); b.bay = s.era == Era::Concrete ? 54 : 36;
        const double clad = clamp01(land.s.cladding * r.range(0.8, 1.6));
        b.clad_a = 0; b.clad_b = clad; b.cellars = s.era == Era::Masonry && r.chance(0.6) ? 1 : 0;
        for (auto& m : b.rooms) m = r.chance(0.55) ? Room::Store : small_use(r);
        b.great = r.chance(0.4) ? Room::Store : great_use(r);
        const Mass kind = s.era == Era::Concrete ? r.pick(std::array<Mass, 3>{Mass::Nave, Mass::Bridge, Mass::Slab}) : r.pick(std::array<Mass, 4>{Mass::Row, Mass::Nave, Mass::Row, Mass::Court});
        const Kit own = k.in_era(r.next(), 0.3);
        const bool tanks = i > 0 && r.chance(0.3);
        if (tanks) { const int n = std::max(2, w / 58), h = r.in(120, 180); for (int j = 0; j < n; ++j) silo(k, u + j * (w / n), q.y, w / n - 4, h, s.era == Era::Masonry ? ink::BRICK : s.slab, ink::EARTH); k.p.box(PLAY, u - 2, q.y - h - 34, w, 5, s.roof).box(PLAY, u, q.y - h - 30, 4, 24, s.wall).box(PLAY, u + w - 8, q.y - h - 30, 4, 24, s.wall).box(REAR, u + 4, q.y - h - 29, w - 12, 22, s.back).box(REAR, u + 10, q.y - h - 22, w - 24, 9, ink::LIT); }
        else mass(own, b, kind, r.next());
        const int gap = r.chance(0.4) ? r.in(26, 60) : 5;
        if (gap > 25) crates(k, u + w + 5, q.y, gap - 8, r.next());
        u += w + gap;
    }
    links(k, first + 40, q.y + 130, first + 70, q.y + 130);
    fringe(k, 12, first - 30, r.next()); fringe(k, q.far_ + 24, L - 8, r.next());
    if (wet) for (int i = 0; i < 3; ++i) { const int b = r.in(q.edge + 60, q.far_ - 60); k.p.poly(REAR, {{b - 7.0, q.sea + 2.0}, {b - 3.0, q.sea - 14.0}, {b + 3.0, q.sea - 14.0}, {b + 7.0, q.sea + 2.0}}, i % 2 ? ink::SIGNAL : ink::BAND).box(REAR, b - 1, q.sea - 19, 3, 5, ink::LAMBER); }
}
