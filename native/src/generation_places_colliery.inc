// A works that exists because of what lies under it. The shafts go where the seams are; everything above ground is there
// to lift, wash, load and tip what they bring up. Three generations of doing it: an engine house that pumps and winds with
// one beam, twin shafts under headframes, and a road driven down at a slope with a belt in it and no shaft at all.
struct Pit { int form, y, main, second, bank0, bank1, heap0, heap1, tall; };
Pit pit_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 240));
    Pit q{};
    const int L = t.len();
    (void)r.next();
    q.form = t.shape == "drift" ? 1 : t.shape == "engine-house" ? 2 : 0;
    q.y = (t.y0 + t.y1) / 2;
    q.bank0 = R(L * r.range(0.16, 0.24)); q.bank1 = R(L * r.range(0.70, 0.78));
    q.main = q.bank0 + r.in(130, 260); q.second = q.main + r.in(150, 230);
    q.heap0 = q.bank1 + r.in(6, 24); q.heap1 = std::min(L - 24, q.heap0 + r.in(230, 330)); q.tall = r.in(96, 150);
    return q;
}
void plan_colliery(const Settings& s, Site& t) {
    const Pit q = pit_of(s, t);
    const Lay lay{t, !t.right};
    const double L = t.len(), e0 = t.right ? t.y0 : t.y1, e1 = t.right ? t.y1 : t.y0;
    lay.natural({{0, e0, 1}, {q.bank0 - 40.0, q.y - 8.0, 0.4}, {(q.bank0 + q.bank1) / 2.0, q.y - 4.0, 0.3}, {q.bank1 + 40.0, q.y + 6.0, 0.4}, {L, e1, 1}});
    lay.cut(q.bank0, q.bank1, q.y);
    t.anchors = {{"shaft", lay.x(q.main), q.y}, {"crest", lay.x((q.heap0 + q.heap1) / 2), q.y - q.tall / 2}};
}
// No shaft: the road goes down at one in four until it meets a seam, and the belt brings everything up it.
void draw_drift_mine(const Kit& k, const Pit& q, Rng& r) {
    const auto& s = k.s;
    const Geo geo = k.land.geo();
    const int L = k.site.len(), limit = water_table(k.land.s.seed) - 16, mouth = q.bank0 + 70, run = std::min(L - mouth - 330, r.in(420, 640));
    const int foot = mouth + run;
    int bed = 0;
    const bool seam = find_seam(k, foot, q.y + 110, std::min(limit, q.y + 330), bed);
    const int f = seam ? R(seam_y(geo, k.x(foot), bed)) + 28 : std::min(limit, q.y + 230);
    if (seam) { const int left = r.in(180, 340), right = r.in(140, 260); seam_works(k, foot, -1, left, bed, r.next()); seam_works(k, foot + 30, 1, std::min(right, L - foot - 60), bed, r.next()); }
    else { const Hall h = hall_for(k, foot + 60, r.in(140, 200), 78, f, f + 1, Room::Pumps, false); hall(k, h, r.next()); }
    tube(k, {static_cast<double>(mouth), static_cast<double>(q.y), foot + 30.0, static_cast<double>(f), 0}, 38, Use::Rope, r.next());
    k.p.clear(foot - 4, f - 34, 40, 34).box(REAR, foot - 4, f - 34, 40, 34, s.back).box(PLAY, foot - 6, f, 44, 6, s.slab);
    links(k, foot, f, foot + 30, f);
    {   // the mouth: wing walls holding back the cutting, a fan house over it
        k.p.box(PLAY, mouth - 6, q.y - 52, 60, 14, s.hold).box(PLAY, mouth - 10, q.y - 57, 68, 5, s.hold_cap).clear(mouth - 30, q.y - 38, 84, 38).box(REAR, mouth, q.y - 38, 54, 38, s.back).box(PLAY, mouth + 48, q.y - 42, 10, 44, s.hold);
        k.p.box(PLAY, mouth - 30, q.y, 34, 6, s.slab);
        Block h{};
        h.u = mouth + 4; h.w = 78; h.floor = q.y - 57; h.storeys = 1; h.height = 44; h.bay = 39; h.roof = Roof::Shed; h.rise = 18; h.clad_b = 1; h.footings = false; h.rooms.fill(Room::Engine);
        k.p.box(PLAY, mouth + 54, q.y - 52, 32, 52, s.hold);
        block(k, h, r.next());
    }
    // Silos: the belt climbs to their heads, trains draw from their feet.
    const int n = r.in(3, 5), w = r.in(46, 58), s0 = q.bank0 + (q.bank1 - q.bank0) / 2 - n * w / 2 + r.in(-30, 60), h = r.in(170, 230);
    conveyor(k, mouth - 20, q.y - 14, s0 + 10, q.y - h - 14);
    for (int i = 0; i < n; ++i) silo(k, s0 + i * w, q.y, w - 3, h, s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::LIME : s.slab, i % 3 == 2 ? ink::HEARTH : ink::COALROCK);
    k.p.box(PLAY, s0 - 4, q.y - h - 40, n * w + 6, 5, s.roof).box(PLAY, s0, q.y - h - 36, 4, 40, s.frame).box(PLAY, s0 + n * w - 9, q.y - h - 36, 4, 40, s.frame).box(REAR, s0 + 4, q.y - h - 35, n * w - 8, 26, s.back).box(REAR, s0 + 12, q.y - h - 27, n * w - 24, 10, ink::LIT);
    Brief b{};
    b.u = s0 + n * w + 20; b.w = q.bank1 - b.u - 10; b.floor = q.y; b.storeys = r.in(3, 4); b.height = 44; b.bay = s.era == Era::Concrete ? 54 : 38; b.clad_b = clamp01(k.land.s.cladding * 1.5); b.great = great_use(r);
    for (auto& m : b.rooms) m = small_use(r);
    const Mass kind = r.pick(std::array<Mass, 3>{Mass::Nave, Mass::Steps, Mass::Podium});
    if (b.w > 110) { const Kit own = k.in_era(r.next(), 0.35); mass(own, b, kind, r.next()); conveyor(k, s0 + n * w - 8, q.y - h - 24, b.u + b.w * 0.45, q.y - b.storeys * 44 + 30); }
    track(k, s0 - 60, q.bank1, q.y); wagons(k, s0 - 56, s0 + n * w, q.y, r.next());
}
// One engine did everything: its beam rocks through the wall of the house, half of it inside over the cylinder, half of it
// out over the shaft with the pump rod hanging from it. They followed veins, so what is below is steep and narrow.
void draw_engine_house(const Kit& k, const Pit& q, Rng& r) {
    const Geo geo = k.land.geo();
    const int L = k.site.len(), limit = water_table(k.land.s.seed) - 16;
    int at = 0, dyke = 0, sh = q.main;
    const bool vein = dyke_near(k, (q.bank0 + q.bank1) / 2, (q.bank1 - q.bank0) / 2 - 120, at, dyke);
    if (vein) { sh = std::clamp(at + r.in(60, 130), q.bank0 + 120, q.bank1 - 160); stope(k, dyke, q.y + 74, std::min(limit, q.y + 390), r.next()); }
    int f = q.y + 96, last = f;
    for (int i = 0; i < 4 && f < limit; ++i, f += r.in(66, 92)) {                       // levels, one to a season
        int to = sh + 13 - r.in(120, 300);
        if (vein) { const int x = R(dyke_x(geo, dyke, f - 12)); to = k.p.flip ? k.p.ox - 1 - x : x - k.p.ox; }
        const int far_ = r.in(90, 340);
        tube(k, {static_cast<double>(std::min(to, sh + 13)), static_cast<double>(f), static_cast<double>(std::max(to, sh + 13)), static_cast<double>(f), 0}, 27, Use::Old, r.next());
        if (r.chance(0.6)) tube(k, {sh + 13.0, static_cast<double>(f), static_cast<double>(std::min(L - 40, sh + 13 + far_)), f - 5.0, 0}, 25, Use::Old, r.next());
        last = f;
    }
    links(k, sh, last, sh + 26, last);
    shaft(k, sh, q.y, last, 26, false);
    const auto house = [&](const Kit& own, int shaft_u, int side, int storeys) {
        Block h{};
        h.w = 66; h.u = side > 0 ? shaft_u + 40 : shaft_u - 14 - h.w; h.floor = q.y; h.storeys = storeys; h.hall = storeys; h.height = 44; h.bay = 33; h.roof = Roof::Gable; h.clad_a = 0; h.clad_b = 0.5; h.cellars = 1; h.rooms.fill(Room::Engine);
        block(own, h, r.next());
        const int top = q.y - storeys * 44 + 34, wall = side > 0 ? h.u : h.u + h.w;             // the bob, over the wall it bears on
        own.p.clear(wall - 9, top - 16, 18, 26).box(PLAY, wall - 8, top + 10, 16, 8, ink::DRESS);
        own.p.poly(REAR, {{wall - side * 50.0, top + 5.0}, {wall + 0.0, top - 15.0}, {wall + side * 46.0, top - 1.0}, {wall + side * 46.0, top + 5.0}, {wall + 0.0, top + 9.0}, {wall - side * 50.0, top + 11.0}}, ink::OXIDE).disc(REAR, wall, top + 1, 6, ink::BRASS);
        own.p.box(REAR, wall - side * 48 - 2, top + 8, 5, q.y - top + 40, ink::OAK).box(REAR, wall + side * 40 - 2, top + 5, 4, 60, ink::EDGE);
        const int tall = r.in(170, 220);
        chimney(own, side > 0 ? h.u + h.w + 16 : h.u - 16, q.y, tall, 24, r.next());
    };
    house(k, sh, 1, r.in(3, 4));
    headframe(k, sh + 13, q.y, r.in(96, 124), -1);
    const int second = sh - r.in(260, 340);
    if (second > q.bank0 + 110) { const Kit old = k.in_era(r.next(), 0.6); const int storeys = r.in(2, 3); house(old, second, -1, storeys); k.p.box(PLAY, second - 6, q.y - 4, 40, 6, ink::OAK); }
    // Dressing floors: sheds along a stream of tailings, each tip a little beyond the last.
    Brief b{};
    b.u = sh + 170; b.w = std::min(q.bank1 - b.u - 6, 300); b.floor = q.y; b.storeys = 2; b.height = 42; b.bay = 34; b.clad_b = clamp01(k.land.s.cladding * 1.4); b.great = Room::Forge; b.rooms.fill(Room::Work); b.rooms[0] = Room::Vats;
    const Mass kind = r.chance(0.5) ? Mass::Row : Mass::Steps;
    if (b.w > 90) mass(k, b, kind, r.next());
    for (int i = 0, u = q.bank0 + 4; i < 3; ++i) { const int w = r.in(70, 120), h = r.in(26, 52); if (u + w > sh - 110 || (u < second + 60 && u + w > second - 130)) break; heap(k, u, u + w, h, r.next(), ink::HEARTH, ink::RUST); u += w - 14; }
}
void land_pithead(const Kit& k, std::vector<Socket>* out) {
    const Land& land = k.land;
    const Site& t = k.site;
    [[maybe_unused]] Canvas& c = k.c;
    const Pit q = pit_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    if (q.form != 0) {
        if (q.form == 1) draw_drift_mine(k, q, r); else draw_engine_house(k, q, r);
        heap(k, q.heap0, q.heap1, q.tall, r.next(), ink::HEARTH, q.form == 1 ? ink::COALROCK : ink::RUST);
        offer(out, "slope", Up, 12, q.y, q.bank0 - 26, q.y, {"edge"}); offer(out, "slope", Up, q.heap1 + 14, q.y, t.len() - 8, q.y, {"edge"});
        return;
    }
    const int L = t.len(), limit = water_table(land.s.seed) - 16;
    // Seams first: they were there before any of this.
    int deep0 = q.y + 120, deep1 = q.y + 120, found = 0, from = q.y + 90, number = -99999;
    for (int i = 0; i < 3 && from < limit; ++i) {
        int bed = 0;
        if (!find_seam(k, q.main, from, std::min(limit, from + 240), bed)) break;
        if (bed == number) { from += 30; --i; if (from >= limit) break; continue; }
        number = bed;
        const int y = R(seam_y(land.geo(), k.x(q.main + 17), bed)), left = r.in(200, 460), right = r.in(260, 560);
        seam_works(k, q.main, -1, std::min(left, q.main - 20), bed, r.next());
        seam_works(k, q.main + 34, 1, std::min(right, L - q.main - 60), bed, r.next());
        const int f = y + 28;
        k.p.clear(q.main - 14, f - 34, 62, 34).box(REAR, q.main - 14, f - 34, 62, 34, s.back).box(PLAY, q.main - 14, f, 62, 5, s.slab);
        deep0 = f; if (found < 2) deep1 = R(seam_y(land.geo(), k.x(q.second + 13), bed)) + 26;
        ++found; from = y + 58;
    }
    if (found == 0) {                                                      // nothing that burns: they followed the vein instead, or drove for it and failed
        int at = 0, dyke = 0;
        const int f = std::min(limit, q.y + 270);
        if (dyke_near(k, q.main, 520, at, dyke)) { stope(k, dyke, q.y + 90, std::min(limit, q.y + 380), r.next()); const int lv = q.y + 210; const auto dx = [&](int y) { const int x = R(dyke_x(land.geo(), dyke, y)); return k.p.flip ? k.p.ox - 1 - x : x - k.p.ox; }; for (const int e : {lv, f}) { const int u = dx(e - 14); tube(k, {std::min(q.main + 17.0, u + 0.0), e + 0.0, std::max(q.main + 17.0, u + 0.0), e + 0.0, 0}, 30, Use::Old, r.next()); } }
        else { tube(k, {q.main - 260.0, f - 40.0, q.main + 6.0, f + 0.0, 0}, 30, Use::Old, r.next()); tube(k, {q.main + 28.0, f - 90.0, q.main + 330.0, f - 60.0, 0}, 28, Use::Old, r.next()); }
        deep0 = deep1 = f;
    }
    {   // the lowest place of all is where the water goes, so that is where the pumps are
        const int f = std::min(limit, deep0 + 74), want = r.in(110, 170);
        const Hall h = hall_for(k, q.second + 13 + want / 3, want, 70, f, f + 1, Room::Pumps, false);
        if (f > deep0 + 40) { hall(k, h, r.next()); deep1 = h.floor; }
    }
    links(k, q.main, deep0, q.second + 26, std::max(deep1, deep0));
    shaft(k, q.main, q.y, deep0, 34, true);
    shaft(k, q.second, q.y, std::max(deep1, q.y + 60), 26, false);
    // Bank level.
    const int fr = r.in(150, 215), fr2 = r.in(110, 150);
    headframe(k, q.main + 17, q.y, fr, -1);
    headframe(k, q.second + 13, q.y, fr2, 1);
    k.p.box(PLAY, q.main - 8, q.y - 4, 8, 14, s.slab).box(PLAY, q.main + 34, q.y - 4, 8, 14, s.slab).box(PLAY, q.second - 8, q.y - 4, 8, 14, s.slab).box(PLAY, q.second + 26, q.y - 4, 8, 14, s.slab);
    const auto house = [&](const Kit& own, int u, int w, int storeys, int hall_, Room use, Roof top, double clad) {
        Block b{};
        b.u = u; b.w = w; b.floor = q.y; b.storeys = storeys; b.hall = hall_; b.height = r.in(42, 48); b.bay = 38; b.roof = top; b.rise = 20; b.clad_a = 0; b.clad_b = clamp01(clad); b.rooms.fill(use); b.cellars = hall_ > 0 ? 1 : 0;
        block(own, b, r.next());
    };
    const Roof grand = s.era == Era::Concrete ? Roof::Shells : s.era == Era::Civic ? Roof::Glass : Roof::Gable;
    const int w0 = std::min(q.main - q.bank0 - 104, r.in(100, 150));
    if (w0 > 60) house(k, q.main - 100 - w0, w0, 2, 2, Room::Engine, grand, land.s.cladding * 1.5);                       // winding house, in line with its rope
    if (q.main - 100 - w0 - q.bank0 > 60) { Brief b{}; b.u = q.bank0; b.w = q.main - 106 - w0 - q.bank0; b.floor = q.y; b.storeys = 2; b.height = 44; b.bay = 34; b.clad_b = 1; for (auto& m : b.rooms) m = small_use(r); const Kit own = k.in_era(r.next(), 0.3); const Mass kind = r.chance(0.5) ? Mass::Row : Mass::Slab; mass(own, b, kind, r.next()); }
    const int w1 = r.in(84, 120);
    house(k.in_era(r.next(), 0.4), q.second + 76, w1, 2, 2, Room::Engine, grand, land.s.cladding * 1.2);
    // Washery: lifted over the sidings so that everything leaves it by falling.
    const int wash = q.second + 76 + w1 + 30, ww = std::max(120, std::min(q.bank1 - wash - 10, 250));
    {
        Block b{};
        b.u = wash; b.w = ww; b.floor = q.y; b.legs = 46; b.storeys = r.in(3, 4); b.height = 44; b.bay = s.era == Era::Concrete ? 56 : 40; b.roof = s.era == Era::Concrete ? Roof::Flat : Roof::Saw; b.clad_a = r.chance(0.5) ? 0 : 0.35; b.clad_b = b.clad_a + clamp01(land.s.cladding * 1.2) * 0.65;
        b.rooms = {Room::Vats, Room::Turbine, Room::Vats, Room::Work, Room::Work, Room::Work, Room::Work, Room::Work};
        block(k, b, r.next());
        conveyor(k, q.main + 40, q.y - 60, wash + 20, block_top(b) + 26);
        conveyor(k, wash + ww - 20, block_top(b) + 40, (q.heap0 + q.heap1) / 2.0, k.finished((q.heap0 + q.heap1) / 2) - q.tall - 16);
    }
    track(k, q.second + 40, q.bank1, q.y);
    wagons(k, wash + 6, q.bank1 - 6, q.y, r.next());
    const P spill = r.chance(0.5) ? ink::COALROCK : ink::FACET;
    heap(k, q.heap0, q.heap1, q.tall, r.next(), ink::HEARTH, spill);
    if (r.chance(0.7)) { const int u = q.main - 62; const int h = r.in(170, 230); chimney(k, u, q.y - 6, h, 22, r.next()); }
    offer(out, "slope", Up, 12, q.y, q.bank0 - 26, q.y, {"edge"}); offer(out, "slope", Up, q.heap1 + 14, q.y, L - 8, q.y, {"edge"});
    for (int u = q.heap0 + 20; u < q.heap1 - 20; u += 34) { Rng h = k.rng(9, u); const double v = std::abs(u - (q.heap0 + q.heap1) / 2.0) / ((q.heap1 - q.heap0) / 2.0); if (v > 0.45 && h.chance(0.5)) tree(c, REAR, k.x(u), k.finished(u) - R(q.tall * std::min(1.0, (1 - v) * 1.12)) + 4, 16, 34, h.next(), ink::CHAR, ink::MOSSD, ink::MOSSDRY); }
}
