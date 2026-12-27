// A works that exists because of what lies under it. The shafts go where the seams are; everything above ground is there
// to lift, wash, load and tip what they bring up.
struct Pit { int y, main, second, bank0, bank1, heap0, heap1, tall; };
Pit pit_of(const Settings&, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 240));
    Pit q{};
    const int L = t.len();
    q.y = (t.y0 + t.y1) / 2;
    q.bank0 = R(L * r.range(0.16, 0.24)); q.bank1 = R(L * r.range(0.70, 0.78));
    q.main = q.bank0 + r.in(130, 260); q.second = q.main + r.in(150, 230);
    q.heap0 = q.bank1 + r.in(6, 24); q.heap1 = std::min(L - 24, q.heap0 + r.in(230, 330)); q.tall = r.in(96, 150);
    return q;
}
void plan_colliery(const Settings& s, Site& t) {
    const Pit q = pit_of(s, t);
    t.form = 0;
    const Lay lay{t, !t.right};
    const double L = t.len(), e0 = t.right ? t.y0 : t.y1, e1 = t.right ? t.y1 : t.y0;
    lay.natural({{0, e0, 1}, {q.bank0 - 40.0, q.y - 8.0, 0.4}, {(q.bank0 + q.bank1) / 2.0, q.y - 4.0, 0.3}, {q.bank1 + 40.0, q.y + 6.0, 0.4}, {L, e1, 1}});
    lay.cut(q.bank0, q.bank1, q.y);
    t.anchors = {{"shaft", lay.x(q.main), q.y}, {"crest", lay.x((q.heap0 + q.heap1) / 2), q.y - q.tall / 2}};
}
void draw_colliery(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Pit q = pit_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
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
    fringe(k, 12, q.bank0 - 26, r.next()); fringe(k, q.heap1 + 14, L - 8, r.next());
    for (int u = q.heap0 + 20; u < q.heap1 - 20; u += 34) { Rng h = k.rng(9, u); const double v = std::abs(u - (q.heap0 + q.heap1) / 2.0) / ((q.heap1 - q.heap0) / 2.0); if (v > 0.45 && h.chance(0.5)) tree(c, REAR, k.x(u), k.finished(u) - R(q.tall * std::min(1.0, (1 - v) * 1.12)) + 4, 16, 34, h.next(), ink::CHAR, ink::MOSSD, ink::MOSSDRY); }
}
