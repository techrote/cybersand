// The edge of deep water. Land stops at a wall that has to stand in mud and carry cranes, so half of what is built here
// is below the quay: piles, tie rods, culverts, and a dock dug lower than the sea and kept dry by one gate.
struct Quay { int form, edge, y, sea, bed, far_, dock0, dock1, sill; };
Quay quay_of(const Settings&, const Site& t) {                    // form 0: with a dock dug beside the water
    Rng r(hash(t.seed, 0, 0, 230));
    Quay q{};
    const int L = t.len();
    (void)r.next();
    q.form = t.shape == "dock" ? 0 : 1;
    q.y = std::clamp((t.top() + t.toe()) / 2 + 6, 440, 560);
    q.sea = q.y + R(given(t, "quay", r.in(26, 40)));
    q.bed = std::min(q.sea + R(given(t, "deep", r.in(88, 130))), 860);
    q.edge = R(L * given(t, "edge", q.form == 0 ? r.range(0.60, 0.68) : r.range(0.42, 0.54)));
    q.far_ = R(L * 0.93);
    const int w = R(given(t, "dock", r.in(250, 330)));
    q.dock1 = q.edge - 26; q.dock0 = q.dock1 - std::min(w, q.edge - 260);
    q.sill = q.sea + r.in(62, 84);
    return q;
}
void plan_harbour(const Settings& s, Site& t) {
    const Quay q = quay_of(s, t);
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
    k.p.box(PLAY, u - 26, q.y - 3, 30, 8, s.hold_cap).box(PLAY, u, q.y + 8, 5, q.sea - q.y + 12, ink::RUBBER);
    for (const int a : {u - 16, u - 8}) k.p.box(PLAY, a, q.y - 9, 5, 6, ink::IRON);
}
// Quay, water and, where there is one, the dock with its gate and pumps. Whatever stands here is not this function's business.
void land_quay(const Kit& k, std::vector<Socket>* out) {
    const Land& land = k.land;
    const Quay q = quay_of(land.s, k.site);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = k.site.len(), first = R(L * 0.15), tie = r.in(120, 160);
    quay_wall(k, q, tie, r.next());
    lake(k, q.edge, L, q.sea);
    int land_end = q.edge - 34;
    if (q.form == 0) {
        const int a = q.dock0, b = q.dock1, f = q.sill + 24, steps = 5, tread = 13;
        land_end = a - 100;
        k.p.box(PLAY, a - 22, q.y - 2, b - a + 34, f - q.y + 34, s.era == Era::Masonry ? ink::DRESS : s.slab);
        for (int i = 0; i < steps; ++i) {                                                               // altars: ledges to shore a hull against
            const int y0 = q.y - 4 + (f - q.y + 4) * i / steps, y1 = q.y - 4 + (f - q.y + 4) * (i + 1) / steps;
            k.p.clear(a + i * tread, y0, b - a - i * tread, y1 - y0).box(REAR, a + i * tread, y0, b - a - i * tread, y1 - y0, i % 2 ? ink::COBBLE : ink::SOOT).box(REAR, a, y1 - 3, b - a, 3, s.trim);
        }
        for (int u = a + 80; u < b - 10; u += 26) k.p.box(PLAY, u, f - 14, 12, 14, ink::OAK);
        k.p.box(PLAY, b, q.y - 12, 26, f - q.y + 26, ink::RUST).clear(b + 7, q.y - 4, 12, 22).clear(b + 7, q.y + 26, 12, f - q.y - 22).box(REAR, b + 7, q.y - 4, 12, f - q.y + 8, ink::MATTE).box(PLAY, b - 2, q.y - 16, 30, 5, ink::EDGE); rail(k, REAR, b, q.y - 16, 26);     // the caisson that is the gate
        const Hall h{a - 210, a - 40, f + 34, 74, Room::Pumps, Vault::Bays};                             // the culvert that empties it, and the pumps at the low end
        hall(k, h, r.next());
        k.p.box(PLAY, a - 44, f + 10, 110, 28, s.slab).clear(a - 44, f + 14, 104, 18).box(REAR, a - 44, f + 14, 104, 18, ink::BASALT).box(PLAY, a + 52, f, 9, 14, ink::GRATE);
        shaft(k, a - 200, q.y, h.floor - 60, 26, true); k.p.clear(a - 200, h.floor - 64, 26, 10);
        k.p.box(PLAY, q.edge + 40, q.y + 2, 74, std::max(40, k.rock(q.edge + 76) + 20 - q.y), s.era == Era::Masonry ? ink::DRESS : s.slab).box(PLAY, q.edge + 34, q.y - 2, 86, 7, s.hold_cap);          // a rail on a pier of its own, out in the water
        offer(out, "dock", Up, a + 70, f - 14, b - 14, f - 14);
        offer(out, "span", Up, a - 94, q.y, q.edge + 113, q.y - 2);
        offer(out, "ground", Up, first, q.y, a - 214, q.y, {"land"}); offer(out, "ground", Up, a - 166, q.y, land_end, q.y, {"quayside"});
        offer(out, "water", Up, q.edge + 130, q.sea, q.far_ - 34, q.sea, {"sea"}, 0, q.bed - q.sea);
    } else {
        offer(out, "ground", Up, first, q.y, land_end - 92, q.y, {"land"}); offer(out, "ground", Up, land_end - 86, q.y, land_end + 6, q.y, {"quayside"});
        offer(out, "water", Up, q.edge + 34, q.sea, q.far_ - 34, q.sea, {"sea"}, 0, q.bed - q.sea);
    }
    track(k, first - 10, q.form == 0 ? q.dock0 - 26 : land_end + 20, q.y);
    offer(out, "slope", Up, 12, q.y, first - 24, q.y, {"inland"}); offer(out, "slope", Up, q.far_ + 24, q.sea, L - 8, q.sea, {"far"});
    links(k, first + 40, q.y + 130, first + 70, q.y + 130);
    if (land.s.water > 0) for (int i = 0; i < 3; ++i) { const int b = r.in(q.edge + 60, q.far_ - 60); k.p.poly(REAR, {{b - 7.0, q.sea + 2.0}, {b - 3.0, q.sea - 14.0}, {b + 3.0, q.sea - 14.0}, {b + 7.0, q.sea + 2.0}}, i % 2 ? ink::SIGNAL : ink::BAND).box(REAR, b - 1, q.sea - 19, 3, 5, ink::LAMBER); }
}
void end_quay(const Kit& k) { const Quay q = quay_of(k.land.s, k.site); tide(k, q.edge - 6, q.far_, q.sea); }
