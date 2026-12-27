// A district dug, not stacked. In soil it is a box: piles first, then walls, struts and a roof slab that carries the street.
// In rock it is a cavern: an arch, bolted, with pillars of rock left standing between one hall and the next.
struct Cavern { int u0, u1, floor, height; Room use; };
struct Dig { int street, box0, box1, box_top, box_floor, pit0, pit1, riser, deep; std::vector<Cavern> halls; bool open_pit, well; int form; };
Dig dig_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 120));
    Dig q{};
    const int L = t.len();
    q.form = r.in(0, 2);
    q.street = (t.y0 + t.y1) / 2;
    q.box0 = R(L * r.range(0.13, 0.20)); q.box1 = R(L * r.range(0.66, 0.84));
    q.box_top = q.street + r.in(44, 58);
    q.box_floor = q.box_top + (q.form == 1 ? 104 : 148);
    q.open_pit = r.chance(0.5);
    q.well = !q.open_pit;                                                              // finished districts have daylight instead of an open cut
    const int pw = r.in(120, 170);
    q.pit0 = r.chance(0.5) ? q.box1 - pw - 26 : q.box0 + 26; q.pit1 = q.pit0 + pw;
    q.riser = q.pit0 > L / 2 ? q.box0 + r.in(60, 120) : q.box1 - r.in(100, 160);
    const int n = q.form == 2 ? 1 : r.in(2, 3), span = R(L * 0.90) - R(L * 0.09), rock = 46;
    const int top = q.box_floor + 58, main = std::max(main_level(s, t.k), main_level(s, t.k + 1));
    q.deep = std::clamp(top + r.in(96, 124), top + 90, std::max(top + 90, main - 70));
    const bool station = r.chance(0.5);
    const std::array<Room, 5> uses{Room::Turbine, Room::Engine, Room::Vats, Room::Boilers, Room::Pumps};
    int u = R(L * 0.09);
    const int start = r.in(0, 4);
    for (int i = 0; i < n; ++i) {
        const int w = (span - rock * (n - 1)) / n + (n > 1 ? r.in(-46, 46) * (i % 2 ? 1 : -1) / 1 : 0);
        const int a = n == 1 ? R(L * 0.24) : u, e = n == 1 ? R(L * 0.76) : std::min(R(L * 0.91), u + w);
        q.halls.push_back({a, e, q.deep + (n == 1 ? 20 : 0), n == 1 ? 132 : r.in(84, 112), station && i == n / 2 ? Room::Train : uses[static_cast<std::size_t>((start + i) % 5)]});
        u = e + rock;
    }
    return q;
}
void plan_buried(const Settings& s, Site& t) {
    const Dig q = dig_of(s, t);
    const auto a = static_cast<double>(t.x0), b = static_cast<double>(t.x1), L = b - a;
    t.nat = {{a, static_cast<double>(t.y0), 1}, {a + L * 0.10, q.street - 5.0, 0.35}, {a + L * 0.9, q.street - 5.0, 0.35}, {b, static_cast<double>(t.y1), 1}};
    const bool flip = !t.right;
    const auto world = [&](int u) { return flip ? t.x1 - u : t.x0 + u; };
    t.grade.push_back({R(a + L * 0.09), R(a + L * 0.91), static_cast<double>(q.street), static_cast<double>(q.street)});
    t.anchors = {{"shaft", world(q.riser), q.street}, {"main", t.x0, main_level(s, t.k)}, {"main", t.x1, main_level(s, t.k + 1)}};
}
void cavern(const Kit& k, const Cavern& v, uint64_t seed) {
    const int w = v.u1 - v.u0;
    if (!k.sees(v.u0 - 90, v.floor - v.height - 60, w + 180, v.height + 110)) return;
    const auto& s = k.s;
    const int spring = v.floor - v.height * 55 / 100, rise = v.height - (v.floor - spring), t = 7;
    const double m = (v.u0 + v.u1) / 2.0, rx = w / 2.0;
    room(k, v.u0, v.floor - v.height, w, v.height, v.use, seed, false);
    for (int u = v.u0 - t; u < v.u1 + t; ++u) {
        const double a = (u + 0.5 - m) / (rx + t), b = (u + 0.5 - m) / rx;
        const int outer = spring - R((rise + t) * std::sqrt(std::max(0.0, 1 - a * a)));
        const bool in = std::abs(b) < 1;
        const int inner = in ? spring - R(rise * std::sqrt(1 - b * b)) : v.floor;
        k.p.box(PLAY, u, outer, 1, (in ? inner : v.floor + 8) - outer, s.slab);
        if (in) k.p.clear(u, inner, 1, v.floor - inner);
    }
    k.p.box(PLAY, v.u0 - t, v.floor, w + 2 * t, 9, s.slab).box(PLAY, v.u0, v.floor, w, 2, s.lip);
    for (int i = 1; i < 12; ++i) {                                                                    // bolts fan out from the arch into sound rock
        const double a = -1 + 2.0 * i / 12, y = spring - (rise + t) * std::sqrt(1 - a * a), x = m + a * (rx + t);
        k.p.line(PLAY, x, y + 1, x + a * 17, y - 26 * std::sqrt(1 - a * a) - 4, 1, ink::SCORED).box(PLAY, R(x) - 2, R(y) - 1, 5, 3, ink::IRON);
    }
    for (int u = v.u0 + 26; u < v.u1 - 16; u += 52) {                                                  // ribs across the hall
        const double b = (u + 0.5 - m) / rx;
        const int y = spring - R(rise * std::sqrt(std::max(0.0, 1 - b * b)));
        k.p.box(REAR, u, y, 6, 14, s.frame).box(REAR, u + 1, y, 4, v.floor - y - 2, s.dim);
    }
    k.p.box(REAR, v.u0, spring - 3, w, 4, s.trim).box(REAR, v.u0, spring + 1, w, 2, s.frame);
}
void draw_buried(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Dig q = dig_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len(), a0 = R(L * 0.09), a1 = R(L * 0.91);
    service_main(k, q.riser, 38);
    for (const auto& h : q.halls) cavern(k, h, r.next());
    for (std::size_t i = 0; i + 1 < q.halls.size(); ++i) {                                              // ways through the rock pillars
        const auto &a = q.halls[i], &b = q.halls[i + 1];
        gallery(k, a.u1 - 2, b.u0 + 2, a.floor, 34, false, r.next());
    }
    // The box. Piles were drilled from the street and socketed in rock; everything else hangs between them.
    const int bw = q.box1 - q.box0, floors = q.box_floor - q.box_top > 120 ? 3 : 2, fh = (q.box_floor - q.box_top) / floors;
    k.p.clear(q.box0, q.box_top, bw, q.box_floor - q.box_top);
    for (int f = 0; f < floors; ++f) {
        const int y = q.box_top + f * fh;
        for (int u = q.box0 + 6, i = 0; u < q.box1 - 30; ++i) {
            const int w = std::min(q.box1 - 6 - u, r.in(150, 260));
            const Room use = f == floors - 1 ? r.pick(std::array<Room, 4>{Room::Pumps, Room::Boilers, Room::Vats, Room::Turbine}) : r.pick(std::array<Room, 6>{Room::Switch, Room::Work, Room::Store, Room::Office, Room::Pipes, Room::Vats});
            room(k, u, y, w, fh, use, r.next(), false);
            if (i > 0) k.p.box(PLAY, u - 2, y, 4, fh - 30, s.wall).box(REAR, u - 3, y, 6, fh, s.dim);
            u += w;
        }
    }
    for (int f = 0; f <= floors; ++f) {
        const int y = q.box_top + f * fh, h = f == 0 ? 12 : f == floors ? 13 : 7;
        k.p.box(PLAY, q.box0, f == 0 ? y - h : y, bw, h, s.slab).box(PLAY, q.box0, f == 0 ? y - 2 : y, bw, 2, f == 0 ? s.trim : s.lip);
        if (f > 0 && f < floors) for (int u = q.box0 + 16; u < q.box1 - 10; u += 21) k.p.box(REAR, u, y + 7, 3, 4, s.frame);
    }
    for (int u = q.box0 + 64, i = 0; u < q.box1 - 40; u += 72, ++i) {                                        // columns in line from roof slab to pile cap
        // Every third one stands in Play and truly carries the street. The rest are seen behind it, so the floors stay open.
        const bool real = i % 3 == 1 && (u + 9 < q.pit0 - 4 || u > q.pit1 + 4) && (u + 14 < q.riser - 6 || u > q.riser + 50);
        if (real) for (int f = 0; f < floors; ++f) { const int y = q.box_top + f * fh; k.p.box(PLAY, u, y, 9, fh, s.frame).box(PLAY, u + 1, y, 2, fh, s.trim).box(PLAY, u - 4, y + (f ? 7 : 0), 17, 5, s.frame).box(PLAY, u - 3, y + fh - 4, 15, 4, s.plinth); }
        k.p.box(REAR, u, q.box_top, 9, q.box_floor - q.box_top, s.frame).box(REAR, u + 1, q.box_top, 2, q.box_floor - q.box_top, s.trim);
        for (int f = 0; f < floors; ++f) k.p.poly(REAR, {{u - 9.0, q.box_top + f * fh + (f ? 7.0 : 0.0)}, {u + 18.0, q.box_top + f * fh + (f ? 7.0 : 0.0)}, {u + 9.0, q.box_top + f * fh + 17.0}, {u + 0.0, q.box_top + f * fh + 17.0}}, s.frame);
        footing(k, u, q.box_floor + 13, 9, s.slab, s.plinth);
    }
    for (const int side : {0, 1}) {
        const int u = side ? q.box1 : q.box0 - 11, out = side ? 1 : -1, foot = std::max(q.box_floor + 34, k.rock(u) + 24);
        k.p.box(PLAY, u, q.street + 8, 11, foot - q.street - 8, s.hold).box(PLAY, u + (side ? 8 : 0), q.street + 8, 3, foot - q.street - 8, ink::SCORED);
        for (int y = q.street + 30; y < q.box_floor - 6; y += 40) {
            k.p.box(PLAY, u + (side ? 11 : -5), y, 5, 7, ink::RUST);
            const double x = side ? u + 16 : u - 5;
            k.p.line(PLAY, x, y + 3, x + out * 96, y + 34, 2, ink::SCORED).line(PLAY, x + out * 54, y + 21, x + out * 96, y + 34, 6, s.slab);
        }
    }
    // An open cut, still braced: the one place the street looks down into what it stands on.
    if (q.open_pit) {
        const int w = q.pit1 - q.pit0;
        k.p.clear(q.pit0, q.street - 2, w, q.box_top + fh - q.street + 2).box(REAR, q.pit0, q.street, w, q.box_top - q.street, ink::SOOT);
        for (int u = q.pit0; u < q.pit1; u += 13) k.p.box(REAR, u, q.street, 3, q.box_top - q.street, ink::RUST).box(REAR, u + 3, q.street, 10, q.box_top - q.street, ink::TAR);
        for (int y = q.street + 12; y < q.box_top + fh - 24; y += 34) k.p.box(PLAY, q.pit0, y, w, 5, ink::OXIDE).box(PLAY, q.pit0, y, w, 1, ink::EDGE).box(PLAY, q.pit0, y - 3, 6, 11, ink::RUST).box(PLAY, q.pit1 - 6, y - 3, 6, 11, ink::RUST).box(REAR, q.pit0, y + 1, w, 3, ink::RUST);
        k.p.box(PLAY, q.pit0 - 8, q.street - 3, 8, q.box_top - q.street + 6, s.slab).box(PLAY, q.pit1, q.street - 3, 8, q.box_top - q.street + 6, s.slab);
        rail(k, REAR, q.pit0 - 14, q.street - 2, w + 28, 13);
        const int m = q.pit0 > L / 2 ? q.pit0 - 34 : q.pit1 + 34, dir = q.pit0 > L / 2 ? 1 : -1;            // derrick
        truss(k, REAR, m - 5, q.street - 128, 10, 128, 10, ink::SIGNAL, ink::SIGNAL);
        for (int y = q.street - 120; y < q.street - 4; y += 14) k.p.line(REAR, m - 4, y, m + 4, y + 12, 1, ink::SIGNAL);
        k.p.line(REAR, m, q.street - 122, m + dir * (w * 0.75), q.street - 158, 4, ink::SIGNAL).line(REAR, m, q.street - 122, m - dir * 40, q.street - 122, 4, ink::SIGNAL).box(REAR, m - dir * 40 - 8, q.street - 124, 16, 14, ink::IRON);
        k.p.box(REAR, R(m + dir * (w * 0.74)), q.street - 156, 1, 176, ink::IRON).box(REAR, R(m + dir * (w * 0.74)) - 16, q.street + 20, 33, 5, ink::OXIDE);
    }
    if (q.well) {
        // A light well: the street opens, the floors stop at balconies, and bridges cross where people need to.
        const int w = q.pit1 - q.pit0, top = q.street - 2, h = q.box_floor - top;
        k.p.clear(q.pit0, top, w, h).box(REAR, q.pit0, top, w, h, s.dim).box(REAR, q.pit0, q.box_floor - 14, w, 14, s.dado);
        k.p.box(PLAY, q.pit0 - 8, top - 1, 8, q.box_top - top, s.slab).box(PLAY, q.pit1, top - 1, 8, q.box_top - top, s.slab);
        for (int u = q.pit0 + 9; u + 13 < q.pit1; u += 21) for (int f = 0; f < floors; ++f) k.p.box(REAR, u, q.box_top + f * fh + 9, 13, fh - 24, (u / 21 + f) % 3 ? ink::AMBER : ink::LIT).box(REAR, u + 6, q.box_top + f * fh + 9, 1, fh - 24, s.frame);
        for (int f = 1; f < floors; ++f) {
            const int y = q.box_top + f * fh;
            k.p.box(PLAY, q.pit0, y, 15, 7, s.slab).box(PLAY, q.pit0, y, 15, 2, s.lip).box(PLAY, q.pit1 - 15, y, 15, 7, s.slab).box(PLAY, q.pit1 - 15, y, 15, 2, s.lip);
            rail(k, REAR, q.pit0, y, 15); rail(k, REAR, q.pit1 - 15, y, 15);
            if (f % 2) { k.p.box(PLAY, q.pit0 + 15, y, w - 30, 4, s.frame).box(PLAY, q.pit0 + 15, y, w - 30, 1, s.lip); rail(k, REAR, q.pit0 + 15, y, w - 30); truss(k, REAR, q.pit0 + 15, y + 4, w - 30, 9, 14, s.frame, s.brace); }
        }
        const double m = (q.pit0 + q.pit1) / 2.0;                                                    // the roof that keeps the rain out of it
        k.p.arc(PLAY, m, top, w / 2.0 + 8, 40, 4, s.frame, -1, 0).arc(REAR, m, top, w / 2.0 + 4, 36, 0, ink::FLUTE, -1, 0);
        for (int i = 1; i < 8; ++i) { const double a = -1 + i / 4.0; k.p.line(REAR, m + a * (w / 2.0), top, m + a * (w / 2.0) * 0.9, top - 36 * std::sqrt(1 - a * a * 0.96), 2, s.frame); }
        k.p.box(PLAY, q.pit0 - 12, top - 6, 14, 8, s.trim).box(PLAY, q.pit1 - 2, top - 6, 14, 8, s.trim);
    }
    // Between the street and the roof: what every old street carries, each pipe in its own trench.
    for (int u = a0 + 30; u < a1 - 30; ) {
        Rng h = k.rng(2, u);
        const int kind = h.in(0, 3), y = q.street + h.in(24, 34);
        const bool clash = (u > q.pit0 - 34 && u < q.pit1 + 34) || std::abs(u - q.riser - 19) < 48;
        if (!clash) {
            k.p.poly(PLAY, {{u - 22.0, q.street + 9.0}, {u + 22.0, q.street + 9.0}, {u + 16.0, y + 13.0}, {u - 16.0, y + 13.0}}, ink::EARTH).box(PLAY, u - 15, y + 8, 30, 6, ink::GABION);
            const auto bore = [&](double x, double yy, double rx, double ry, P lining, P behind_) { k.p.arc(PLAY, x, yy, rx + 3, ry + 3, 0, lining).arc(PLAY, x, yy, rx, ry, 0, 0).arc(REAR, x, yy, rx, ry, 0, behind_); };
            if (kind == 0) { bore(u, y, 9, 11, s.era == Era::Masonry ? ink::BRICK : ink::CONC, ink::KILN); if (land.s.water > 0) k.p.arc(PLAY, u, y, 9, 11, 0, ink::WATER, 0.45, 1, Wet); }
            else if (kind == 1) { bore(u - 8, y + 1, 5, 5, ink::IRON, ink::BASALT); bore(u + 8, y - 2, 6, 6, ink::PIPE, ink::BASALT); }
            else if (kind == 2) { k.p.box(PLAY, u - 14, y - 8, 28, 17, ink::CONC); for (int i = 0; i < 6; ++i) k.p.arc(PLAY, u - 9 + i % 3 * 9, y - 4 + i / 3 * 8, 3, 3, 0, i % 2 ? ink::CABLE : ink::RUBBER); }
            else { k.p.box(PLAY, u - 17, y - 11, 34, 23, ink::KILN).clear(u - 13, y - 8, 26, 16).box(REAR, u - 13, y - 8, 26, 16, ink::SOOT).box(REAR, u - 13, y - 5, 26, 4, s.metal).box(REAR, u - 13, y + 1, 26, 3, ink::OXIDE); }
        }
        u += h.in(62, 118);
    }
    // The street and the little that shows of all this above it.
    k.p.box(PLAY, a0, q.street, a1 - a0, 4, ink::ASPHALT).box(PLAY, a0, q.street + 4, a1 - a0, 5, ink::COBBLE);
    k.p.clear(q.pit0, q.street, q.pit1 - q.pit0, 9);
    shaft(k, q.riser, q.street, main_level(land.s, t.right ? t.k : t.k + 1) - 34, 38, true);
    // The shaft opens towards the longer floor. Its other wall is unbroken: with the columns it is the core that holds the box up.
    const bool open_left = q.riser - q.box0 > q.box1 - q.riser;
    for (int f = 0; f < floors; ++f) k.p.clear(open_left ? q.riser - 6 : q.riser + 37, q.box_top + (f + 1) * fh - 30, 7, 30);
    for (const auto& h : q.halls) if (h.u0 < q.riser + 30 && h.u1 > q.riser + 8) k.p.clear(q.riser - 6, h.floor - 32, 50, 32); else if (std::min(std::abs(h.u0 - q.riser), std::abs(h.u1 - q.riser)) < 200) {
        if (h.u0 > q.riser) gallery(k, q.riser + 38, h.u0 + 2, h.floor, 34, false, 3); else gallery(k, h.u1 - 2, q.riser, h.floor, 34, false, 4);
    }
    {   // ventilation tower over the shaft: the landmark
        Block h{};
        h.u = q.riser - 18; h.w = 74; h.floor = q.street; h.storeys = r.in(3, 4); h.height = 50; h.bay = 37; h.roof = Roof::Flat; h.clad_a = 0; h.clad_b = r.chance(0.5) ? 1 : 0.5; h.footings = false;
        h.rooms.fill(Room::Pipes); h.rooms[0] = Room::Stair;
        block(k, h, r.next());
        k.p.clear(q.riser, q.street, 38, 9).box(PLAY, q.riser, q.street, 38, 2, ink::GRATE);
        const int top = block_top(h);
        k.p.box(REAR, h.u + 12, top - 46, 50, 40, s.wall).box(REAR, h.u + 9, top - 49, 56, 5, s.cap);
        for (int i = 0; i < 5; ++i) k.p.box(REAR, h.u + 16 + i * 9, top - 40, 5, 28, ink::MATTE);
        k.p.box(REAR, h.u + 35, top - 88, 3, 40, ink::IRON).box(REAR, h.u + 34, top - 91, 5, 3, ink::LRED);
    }
    for (int u = a0 + 26; u < a1 - 60; ) {
        Rng h = k.rng(3, u);
        const int w = h.in(92, 196);
        const bool clash = (u + w > q.pit0 - 52 && u < q.pit1 + 52) || (u + w > q.riser - 34 && u < q.riser + 74) || u + w > a1 - 20;
        if (!clash && h.chance(0.86)) {
            Block b{};
            b.u = u; b.w = w; b.floor = q.street; b.storeys = std::clamp(5 - std::abs(u + w / 2 - q.riser) / 150 + h.in(-1, 1), 1, 6); b.height = h.in(40, 48); if (h.chance(0.25) && b.storeys > 2) b.hall = 2; b.bay = h.in(30, 40); b.footings = false;
            b.roof = h.pick(std::array<Roof, 4>{Roof::Flat, Roof::Gable, Roof::Barrel, Roof::Flat});
            const double clad = clamp01(land.s.cladding * h.range(0.8, 1.8));
            b.clad_a = h.chance(0.5) ? 0 : 1 - clad; b.clad_b = b.clad_a + clad;
            for (auto& m : b.rooms) m = h.pick(std::array<Room, 5>{Room::Store, Room::Office, Room::Work, Room::Switch, Room::Stair});
            const Kit own = k.in_era(h.next(), 0.45);
            grown_block(own, b, h.next(), 0.35);
            for (const int e : {u + 8, u + w - 16}) k.p.box(PLAY, e, q.street + 9, 8, 14, s.slab);
        } else if (!clash) lamp_post(k, u + w / 2, q.street, 48);
        u += w + (h.chance(0.6) ? 2 : h.in(18, 40));
    }
}
