// Falling water made useful. The height of a cliff is the whole point: water is gathered on top, brought to the edge,
// and dropped in steel to a long hall at the foot. Where the cliff is sound the drop and the hall go inside it.
struct Fall { int brow, foot, top, floor, hall0, hall1, river0, river, basin0, basin1, pipes, form; bool inside; };
Fall fall_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 210));
    Fall q{};
    const int L = t.len();
    q.brow = R(L * r.range(0.30, 0.42));
    q.foot = q.brow + r.in(110, 190);
    q.top = t.top() + 10;
    q.floor = t.toe() - r.in(2, 26);
    q.pipes = r.in(2, 4);
    q.river0 = R(L * r.range(0.80, 0.86));
    q.hall0 = q.foot + r.in(26, 50); q.hall1 = q.river0 - r.in(16, 30);
    q.river = q.floor + 34;
    q.basin1 = q.brow - r.in(60, 90); q.basin0 = std::max(60, q.basin1 - r.in(170, 260));
    const Lay lay{const_cast<Site&>(t), !t.right};
    double sum = 0;
    for (int i = 0; i < 24; ++i) sum += soundness(bed_paint(geo_of(s), lay.x(q.brow - 160 + i * 14), q.floor - 60 - i % 5 * 34));
    // 0: steel down the face. 1: through the rock, wherever the rock is fit for it. 2: an old small station half way, and the
    // one that replaced it at the foot. 3: the lake is held at the very edge, and what is not wanted goes down a stair.
    q.form = r.in(0, 3);
    if (sum / 24 > 0.55 && r.chance(0.7)) q.form = 1; else if (q.form == 1) q.form = 0;
    if (t.form >= 0) q.form = t.form;
    q.inside = q.form == 1;
    if (q.form == 3) { q.basin1 = q.brow - 34; q.basin0 = std::max(60, q.basin1 - r.in(240, 340)); }
    return q;
}
void plan_power(const Settings& s, Site& t) {
    const Fall q = fall_of(s, t);
    t.form = q.form;
    const Lay lay{t, !t.right};
    const double L = t.len();
    lay.natural({{0, static_cast<double>(t.top()), 1}, {q.basin0 - 30.0, q.top - 3.0, 0.4}, {q.brow - 24.0, q.top + 0.0, 0.3}, {q.brow + 14.0, q.top + 26.0, 0.6}, {q.foot - 26.0, q.floor - 40.0, 0.9}, {q.foot + 14.0, q.floor + 2.0, 0.3},
        {q.river0 + 0.0, q.floor + 6.0, 0.2}, {q.river0 + 40.0, q.river + 44.0, 0.2}, {L * 0.94, q.river + 36.0, 0.3}, {L * 0.975, q.river - 14.0, 0.4}, {L, static_cast<double>(t.toe()), 1}});
    lay.cut(q.basin0 - 26, q.brow - 10, q.top);
    lay.cut(q.foot + 8, q.river0, q.floor);
    if (q.form == 2) { const int y = (q.top + q.floor) / 2 + 14; lay.cut((q.brow + q.foot) / 2 - 20, (q.brow + q.foot) / 2 + 72, y); }
    if (q.form == 3) for (int i = 0; i < 7; ++i) lay.cut(q.brow - 10 + (q.foot + 18 - q.brow) * i / 7, q.brow - 10 + (q.foot + 18 - q.brow) * (i + 1) / 7, q.top + 24 + (q.floor - q.top - 24) * (i + 1) / 7);
    lay.slope(q.river0, q.river0 + 60, q.river + 40, q.river + 46);
    t.anchors = {{"crest", lay.x(q.brow), q.top}, {"water", lay.x((q.brow + q.foot) / 2), (q.top + q.floor) / 2}, {"toe", lay.x((q.hall0 + q.hall1) / 2), q.floor}};
}
// A pipe that comes down the face on saddles. Hollow, and thick enough to be worth cutting open.
void penstock(const Kit& k, int q, double x0, double y0, double x1, double y1, double d) {
    k.p.line(q, x0, y0, x1, y1, d, ink::BARE).line(q, x0, y0 - d * 0.30, x1, y1 - d * 0.30, 2, ink::EDGE);
    if (q == PLAY) { k.p.line(PLAY, x0, y0, x1, y1, d - 6, 0).line(REAR, x0, y0, x1, y1, d - 6, ink::BASALT); if (k.land.s.water > 0) k.p.line(REAR, x0, y0 + 2, x1, y1 + 2, 3, ink::GLAZE); }
    const double n = std::sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)), nx = -(y1 - y0) / n, ny = (x1 - x0) / n;
    for (double v = 20; v < n - 8; v += 31) { const double x = mixd(x0, x1, v / n), y = mixd(y0, y1, v / n), e = d / 2 + 2; k.p.line(q == PLAY ? PLAY : q, x - nx * e, y - ny * e, x + nx * (q == PLAY ? 1 - d / 2 : e), y + ny * (q == PLAY ? 1 - d / 2 : e), 3, ink::OXIDE); if (q == PLAY) k.p.box(PLAY, R(x + nx * (d / 2 + 5)) - 7, R(y + ny * (d / 2 + 5)) - 6, 14, 13, k.s.plinth); }
}
void draw_power(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Fall q = fall_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len(), head = q.top + 10, bed = q.top + 56;
    const bool wet = land.s.water > 0;
    // The forebay: a walled lake that lets the turbines wait for nothing.
    k.p.box(PLAY, q.basin0 - 14, q.top - 4, q.basin1 - q.basin0 + 28, bed - q.top + 16, s.hold).clear(q.basin0, q.top - 4, q.basin1 - q.basin0, bed - q.top + 4).box(REAR, q.basin0, q.top + 2, q.basin1 - q.basin0, bed - q.top - 2, ink::SOOT);
    if (wet) k.p.box(PLAY, q.basin0, head, q.basin1 - q.basin0, bed - head, ink::WATER, Wet);
    k.p.box(PLAY, q.basin0 - 17, q.top - 8, 20, 5, s.hold_cap).box(PLAY, q.basin1 - 3, q.top - 8, 20, 5, s.hold_cap);
    ground_line(k, q.basin0 - 6, bed + 12, 6); ground_line(k, q.basin1 + 6, bed + 12, 6);
    {   // the feeder that fills it, off the high ground
        const int f = head - 2;
        tube(k, {0, f - 8.0, q.basin0 - 13.0, f + 2.0, 0}, 26, Use::Water, r.next());
        k.p.clear(q.basin0 - 14, f - 22, 14, 22);
    }
    // Screen house at the lip, and the gates below it.
    const int g0 = q.basin1 + 14, gw = q.brow - 12 - g0;
    if (q.form != 3) {
        Block h{};
        h.u = g0; h.w = std::max(44, gw); h.floor = q.top; h.storeys = 2; h.hall = 2; h.height = 40; h.bay = 24; h.clad_b = r.chance(0.5) ? 1 : 0.5; h.roof = s.era == Era::Concrete ? Roof::Flat : Roof::Mansard; h.rooms.fill(Room::Pumps);
        block(k, h, r.next());
    }
    {   // surge tower: when the turbines shut, the water in the pipes has to go somewhere
        const int u = q.basin1 - 24, h = r.in(130, 190), w = 38, y = q.top;
        const P skin = s.era == Era::Masonry ? ink::RUST : s.era == Era::Civic ? ink::LIME : ink::BOARD;
        for (const int e : {-16, 0, 16}) k.p.line(REAR, u + e * 1.2, y + 14, u + e, y - h + 56, 5, s.frame);
        for (int v = y - 10; v > y - h + 64; v -= 32) k.p.line(REAR, u - 19, v, u + 19, v - 30, 1, s.brace).line(REAR, u + 19, v, u - 19, v - 30, 1, s.brace);
        k.p.box(REAR, u - 4, y - h + 56, 8, h - 46, ink::BARE).box(REAR, u - w / 2, y - h, w, 58, skin).box(REAR, u + w / 5, y - h, w * 3 / 10, 58, ink::SOOT);
        for (int v = y - h + 9; v < y - h + 56; v += 15) k.p.box(REAR, u - w / 2 - 2, v, w + 4, 3, s.trim);
        k.p.arc(REAR, u, y - h, w / 2.0 + 2, 11, 0, s.roof, -1, 0).box(REAR, u - 1, y - h - 26, 2, 16, ink::IRON);
    }
    const double x0 = q.brow - 26, y0 = q.top + 24;
    const int hall_w = q.hall1 - q.hall0;
    if (q.inside) {
        // Inside the mountain: a pressure shaft bored at the slope a crew could climb, a cavern, and a tail tunnel to the river.
        const int high = r.in(128, 160), want = std::min(330, q.brow - 40), m = q.brow - want / 2 - r.in(0, 20), f = q.floor + r.in(0, 20);
        Hall h{m - want / 2, m + want / 2, f, high, Room::Turbine, Vault::Rough};
        if (sound_in(k, h.u0, h.u1, f - high - 30, f - high) < 0.75) { h.form = Vault::Arch; h.u0 = m - 120; h.u1 = m + 120; }
        hall(k, h, r.next());
        const int drop = std::clamp(q.basin1 - 26, h.u0 + 40, h.u1 - 60);                            // straight down from the lake to the machines
        shaft(k, drop, bed + 14, f - high + 22, 20, false);
        k.p.box(PLAY, drop - 5, bed + 8, 30, 6, s.slab).box(PLAY, drop + 3, bed, 14, 14, ink::GRATE);
        k.p.box(REAR, drop + 4, bed + 14, 12, f - 74 - bed - 14, ink::BARE).box(REAR, drop + 5, bed + 14, 3, f - 74 - bed - 14, ink::EDGE);
        tube(k, {static_cast<double>(h.u1 - 4), static_cast<double>(f), static_cast<double>(q.foot + 24), static_cast<double>(q.floor), 0}, 42, Use::Rail, r.next());
        k.p.box(PLAY, q.foot + 4, q.floor - 62, 24, 64, s.hold).clear(q.foot + 4, q.floor - 42, 24, 42).box(REAR, q.foot + 4, q.floor - 42, 24, 42, s.back).box(PLAY, q.foot + 2, q.floor - 66, 28, 5, s.hold_cap).box(PLAY, q.foot + 4, q.floor, 24, 6, s.slab);
        shaft(k, q.brow - 40, q.top, f - high + 24, 28, true);
        k.p.clear(q.brow - 40, f - high + 20, 28, 12);
    }
    if (q.form == 3) {                                                 // a stair for the flood: every step takes a little of the fall
        for (int i = 0; i < 7; ++i) {
            const int a = q.brow - 10 + (q.foot + 18 - q.brow) * i / 7, e = q.brow - 10 + (q.foot + 18 - q.brow) * (i + 1) / 7, y = q.top + 24 + (q.floor - q.top - 24) * (i + 1) / 7, up = y - (q.floor - q.top - 24) / 7;
            k.p.box(PLAY, a - 8, up - 2, 9, y - up + 16, s.hold).box(PLAY, a, y, e - a + 2, 13, s.slab).box(PLAY, a - 10, up - 5, 13, 4, s.hold_cap).box(PLAY, e - 9, y - 7, 8, 7, s.slab);
            if (wet) k.p.box(PLAY, a + 1, y - 6, e - a - 10, 6, ink::WATER, Wet).box(REAR, a + 1, up - 8, 9, y - up + 4, ink::WATER).box(REAR, a + 3, up - 8, 2, y - up + 2, ink::FLUTE);
        }
        for (int i = 0; i < 3; ++i) k.p.box(REAR, q.basin1 + 12 - i * 26, q.top - 44, 5, 48, s.frame).box(REAR, q.basin1 - 10 - i * 26, q.top - 34, 22, 26, s.metal);
        k.p.box(REAR, q.basin1 - 70, q.top - 50, 96, 7, s.frame).box(REAR, q.basin1 - 74, q.top - 53, 104, 3, s.roof);
    }
    {
        const int n = q.inside || q.form == 3 ? 1 : q.pipes;
        for (int i = n - 1; i >= 0; --i) {
            const double off = i * 15.0;
            penstock(k, i == 0 && q.form != 3 ? PLAY : REAR, x0 - off * 0.4, y0 - 4 + off * 0.2, q.foot + 16 + off, q.floor - 10, i == 0 ? 17 : 13);
            if (i == 0) k.p.box(PLAY, q.brow - 34, q.top + 12, 22, 26, s.slab);
        }
        if (q.form == 2) {                                              // the first station, still turning over on its ledge
            const Kit old = k.in_era(r.next(), 1.0);
            const int u = (q.brow + q.foot) / 2 - 16, y = (q.top + q.floor) / 2 + 14;
            Block h{};
            h.u = u; h.w = 82; h.floor = y; h.storeys = 2; h.hall = 2; h.height = 36; h.bay = 27; h.roof = any_roof(old, r); h.rise = 16; h.clad_b = r.chance(0.5) ? 1 : 0.6; h.rooms.fill(Room::Turbine);
            retaining(old, u + 90, y, k.natural(u + 100) + 8, r.next());
            block(old, h, r.next());
        }
        k.p.box(PLAY, q.foot + 6, q.floor - 12, q.hall0 - q.foot + 10, 13, ink::BARE).clear(q.foot + 6, q.floor - 9, q.hall0 - q.foot + 10, 7).box(REAR, q.foot + 6, q.floor - 9, q.hall0 - q.foot + 10, 7, ink::BASALT);
        // A stair and a rope railway beside the pipes: everything heavy went down this way once.
        for (int v = 0; v < 40; ++v) { const double a = v / 40.0; k.p.box(REAR, R(mixd(q.brow - 6, q.foot + 60, a)), R(mixd(q.top + 2, q.floor - 6, a)) - 4, 8, 2, ink::OAK); }
        k.p.line(REAR, q.brow - 6, q.top - 5, q.foot + 62, q.floor - 14, 1, s.accent);
        const double at = r.range(0.25, 0.7);
        const int cu = R(mixd(q.brow - 6, q.foot + 60, at)), cy = R(mixd(q.top + 2, q.floor - 6, at)) - 6;
        k.p.box(REAR, cu - 14, cy - 24, 28, 22, s.accent).box(REAR, cu - 11, cy - 20, 9, 11, ink::LIT).box(REAR, cu + 2, cy - 20, 9, 11, ink::LIT).box(REAR, cu - 16, cy - 27, 32, 4, s.roof);
    }
    // The hall. As long as the river bank allows, one bay to a machine, and tall enough to lift a rotor over its neighbour.
    if (hall_w > 120) {
        Brief b{};
        const int tower = std::min(70, hall_w / 5);
        b.u = q.hall0; b.w = hall_w - tower; b.floor = q.floor; b.height = r.in(42, 50); b.storeys = r.in(3, 4); b.bay = s.era == Era::Concrete ? 56 : 42;
        const double clad = clamp01(land.s.cladding * 1.2);
        const bool west = r.chance(0.5);
        b.clad_a = west ? 0 : 1 - clad; b.clad_b = b.clad_a + clad;
        b.rooms.fill(Room::Turbine); b.great = q.inside ? Room::Work : Room::Turbine;
        Block h = block_of(b);
        h.hall = h.storeys; h.cellars = 1; h.roof = s.era == Era::Masonry ? Roof::Lantern : s.era == Era::Civic ? Roof::Barrel : Roof::Shells;
        block(k, h, r.next());
        Block e{};                                                                                     // offices and switchgear in a tower at one end
        e.u = q.hall0 + b.w; e.w = tower; e.floor = q.floor; e.height = 44; e.storeys = b.storeys + r.in(1, 2); e.bay = tower / 2; e.clad_b = 1; e.roof = s.era == Era::Civic ? Roof::Dome : s.era == Era::Masonry ? Roof::Mansard : Roof::Flat; e.join_a = true;
        e.rooms.fill(Room::Office); e.rooms[0] = Room::Switch; e.rooms[1] = Room::Switch;
        block(k, e, r.next());
        // draught tubes under every other bay, and the race that takes the water away
        const int race = q.floor + 60;
        k.p.box(PLAY, q.hall0 + 8, race, q.river0 - q.hall0 - 4, 30, s.slab).clear(q.hall0 + 16, race + 4, q.river0 - q.hall0 - 8, 20).box(REAR, q.hall0 + 16, race + 4, q.river0 - q.hall0 - 8, 20, ink::BASALT);
        if (wet) k.p.box(PLAY, q.hall0 + 16, race + 4, q.river0 - q.hall0 - 8, 20, ink::WATER, Wet);
        for (int i = 0; i < bays(h); i += 2) { const int u = (grid(h, i) + grid(h, i + 1)) / 2; k.p.poly(REAR, {{u - 7.0, q.floor + 8.0}, {u + 7.0, q.floor + 8.0}, {u + 15.0, race + 6.0}, {u - 5.0, race + 6.0}}, ink::BARE); }
    }
    retaining(k, q.river0, q.floor, q.river + 38, r.next());
    if (wet) k.p.clear(q.river0 - 34, q.floor + 64, 34, 20).box(REAR, q.river0 - 34, q.floor + 64, 34, 20, ink::BASALT).box(PLAY, q.river0 - 34, q.floor + 64, 34, 20, ink::WATER, Wet);
    lake(k, q.river0, L, q.river);
    // Power leaves the way the water came: up, over the brow and away.
    {
        const int y = q.floor, sy = q.hall1 - 60;
        int pu = 40, py = k.finished(40) - 128, last_u = pu, last_y = py;
        pylon(k, pu, k.finished(pu), 128);
        for (const int u : {q.basin0 - 44, q.brow - 44}) if (u > last_u + 90) { const int e = k.finished(u), h = r.in(120, 150); pylon(k, u, e, h); wires(k, last_u, last_y, u, e - h); last_u = u; last_y = e - h; }
        wires(k, last_u, last_y, sy, y - 290);
        (void)pu; (void)py;
    }
    fringe(k, 14, q.basin0 - 60, r.next());
    fringe(k, R(L * 0.955), L - 8, r.next());
    for (int i = 0; i < 5; ++i) { const int u = r.in(q.brow + 20, q.foot - 10), h = r.in(18, 36); tree(c, REAR, k.x(u), k.natural(u) + 3, h, h + 8, r.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
}
