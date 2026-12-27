// A district dug, not stacked, in one of four ways. Which one, how deep and where it widens follow the ground: a braced
// box where soil is deep, terraces open to the sky where a bank will stand, a round well where the ground presses from
// every side, and separate chambers, each at its own depth, where there is rock worth cutting.
enum class Dug : std::uint8_t { Box, Court, Well, Rooms };
struct Dig {
    Dug form; int street, a, b;                        // the works between these
    int c, w, levels, height;                          // the main opening: middle, width, storeys below the street
    int riser;
    std::vector<int> in;                               // how far each level steps in on either side
};
Dig dig_of(const Settings& s, const Site& t) {
    Rng r(hash(t.seed, 0, 0, 120));
    Dig q{};
    const int L = t.len();
    q.street = (t.y0 + t.y1) / 2;
    q.a = R(L * 0.08); q.b = R(L * 0.92);
    // Soil over rock at the middle of the site decides what can be dug there.
    const int mx = (t.x0 + t.x1) / 2;
    const double rock = basement(geo_of(s), mx) - q.street, roll = r.u();
    if (rock < 190) q.form = roll < 0.65 ? Dug::Rooms : Dug::Well;
    else if (rock < 300) q.form = roll < 0.35 ? Dug::Court : roll < 0.65 ? Dug::Well : roll < 0.85 ? Dug::Box : Dug::Rooms;
    else q.form = roll < 0.45 ? Dug::Box : roll < 0.8 ? Dug::Court : Dug::Well;
    if (t.form >= 0) q.form = static_cast<Dug>(t.form);
    const int c = R(L * r.range(0.34, 0.66));
    q.levels = r.in(2, 4); q.height = r.in(46, 58);
    q.w = q.form == Dug::Box ? R(L * r.range(0.36, 0.62)) : q.form == Dug::Court ? R(L * r.range(0.42, 0.60)) : q.form == Dug::Well ? r.in(150, 240) : R(L * r.range(0.30, 0.5));
    if (q.form == Dug::Well) q.levels = r.in(4, 6);
    q.levels = std::max(2, q.levels + (s.depth > 0.75 ? 1 : s.depth < 0.25 ? -1 : 0));
    q.c = std::clamp(c, q.a + q.w / 2 + 30, q.b - q.w / 2 - 30);
    const int step = q.form == Dug::Court ? r.in(34, 56) : r.in(0, 40);
    for (int i = 0; i < q.levels; ++i) q.in.push_back(q.form == Dug::Court ? step * i : i == q.levels - 1 ? step : 0);
    const int beside = r.in(46, 90);
    q.riser = q.c > L / 2 ? q.c - q.w / 2 - beside : q.c + q.w / 2 + beside - 34;
    q.riser = std::clamp(q.riser, q.a + 10, q.b - 50);
    return q;
}
void plan_buried(const Settings& s, Site& t) {
    const Dig q = dig_of(s, t);
    t.form = static_cast<int>(q.form);
    const auto a = static_cast<double>(t.x0), b = static_cast<double>(t.x1), L = b - a;
    t.nat = {{a, static_cast<double>(t.y0), 1}, {a + L * 0.10, q.street - 5.0, 0.35}, {a + L * 0.9, q.street - 5.0, 0.35}, {b, static_cast<double>(t.y1), 1}};
    const Lay lay{t, !t.right};
    lay.cut(q.a, q.b, q.street);
    if (q.form == Dug::Court) for (int i = 0; i < q.levels; ++i) lay.cut(q.c - q.w / 2 + q.in[static_cast<std::size_t>(i)], q.c + q.w / 2 - q.in[static_cast<std::size_t>(i)], q.street + (i + 1) * q.height);
    t.anchors = {{"shaft", lay.x(q.riser), q.street}, {q.form == Dug::Well ? "shaft" : "water", lay.x(q.c), q.street + q.levels * q.height / 2}};
}
// What a street carries under it: every pipe in its own trench, never where something bigger has been dug.
void under_street(const Kit& k, int a, int b, int street, int no0, int no1, int riser) {
    const auto& s = k.s;
    for (int u = a + 30; u < b - 30;) {
        Rng h = k.rng(2, u);
        const int kind = h.in(0, 5), y = street + h.in(24, 34);
        const bool clash = (u > no0 - 34 && u < no1 + 34) || std::abs(u - riser - 19) < 60;
        if (!clash && kind < 4) {
            k.p.poly(PLAY, {{u - 22.0, street + 9.0}, {u + 22.0, street + 9.0}, {u + 16.0, y + 13.0}, {u - 16.0, y + 13.0}}, ink::EARTH).box(PLAY, u - 15, y + 8, 30, 6, ink::GABION);
            const auto bore = [&](double x, double yy, double rx, double ry, P lining, P behind_) { k.p.arc(PLAY, x, yy, rx + 3, ry + 3, 0, lining).arc(PLAY, x, yy, rx, ry, 0, 0).arc(REAR, x, yy, rx, ry, 0, behind_); };
            if (kind == 0) { bore(u, y, 9, 11, s.era == Era::Masonry ? ink::BRICK : ink::CONC, ink::KILN); if (k.land.s.water > 0) k.p.arc(PLAY, u, y, 9, 11, 0, ink::WATER, 0.45, 1, Wet); }
            else if (kind == 1) { bore(u - 8, y + 1, 5, 5, ink::IRON, ink::BASALT); bore(u + 8, y - 2, 6, 6, ink::PIPE, ink::BASALT); }
            else if (kind == 2) { k.p.box(PLAY, u - 14, y - 8, 28, 17, ink::CONC); for (int i = 0; i < 6; ++i) k.p.arc(PLAY, u - 9 + i % 3 * 9, y - 4 + i / 3 * 8, 3, 3, 0, i % 2 ? ink::CABLE : ink::RUBBER); }
            else { k.p.box(PLAY, u - 17, y - 11, 34, 23, ink::KILN).clear(u - 13, y - 8, 26, 16).box(REAR, u - 13, y - 8, 26, 16, ink::SOOT).box(REAR, u - 13, y - 5, 26, 4, s.metal).box(REAR, u - 13, y + 1, 26, 3, ink::OXIDE); }
        }
        u += h.in(62, 118);
    }
    k.p.box(PLAY, a, street, b - a, 4, ink::ASPHALT).box(PLAY, a, street + 4, b - a, 5, ink::COBBLE);
}
// Houses along a street. `high` is where they stand tallest; `most` how many storeys that is.
void street_row(const Kit& k, int a, int b, int street, int no0, int no1, int high, int most, std::initializer_list<Mass> masses, int roof0 = 0, int roof1 = 0) {
    const std::vector<Mass> kinds(masses);
    int before = -1;
    for (int u = a + 24; u < b - 70;) {
        Rng h = k.rng(3, u);
        int w = h.in(96, 250);
        const bool open = h.chance(0.14);
        if (u + w > b - 16) w = b - 16 - u;
        if (u < no1 + 30 && u + w > no0 - 30) { if (no0 - 30 - u > 90) w = no0 - 30 - u; else { u = no1 + 30; continue; } }
        const int away = std::abs(u + w / 2 - high), storeys = std::clamp(most - away / 170 + h.in(-1, 1), 1, most);
        if (open) { for (int e = u + 24; e < u + w - 10; e += 58) lamp_post(k, e, street, 48); if (w > 110) tree(k.c, REAR, k.x(u + w / 2), street + 1, 52, 84, h.next(), ink::CHAR, ink::MOSSD, ink::MOSS); }
        else {
            int pick = static_cast<int>(h.next() % kinds.size());
            if (pick == before) pick = (pick + 1) % static_cast<int>(kinds.size());                        // no two alike side by side
            before = pick;
            Brief q{};
            q.u = u; q.w = w; q.floor = street; q.storeys = storeys; q.height = h.in(42, 50); q.bay = k.s.era == Era::Concrete ? h.in(46, 60) : h.in(34, 44);
            const double clad = clamp01(k.land.s.cladding * h.range(0.7, 1.7));
            q.clad_a = h.chance(0.5) ? 0 : 1 - clad; q.clad_b = q.clad_a + clad;
            for (auto& m : q.rooms) m = small_use(h);
            q.great = great_use(h);
            const bool over = u + w > roof0 && u < roof1;                                                   // on the box itself: its columns are the footings
            q.cellars = h.chance(0.3) && !over ? 1 : 0; q.footings = !over;
            const Kit own = k.in_era(h.next(), 0.35);
            mass(own, q, kinds[static_cast<std::size_t>(pick)], h.next());
        }
        u += w + (h.chance(0.55) ? 3 : h.in(18, 46));
    }
}
void draw_buried(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, 0, t.len() + 160, kDepth)) return;
    const Kit k(land, t, c, !t.right);
    const Dig q = dig_of(land.s, t);
    const auto& s = k.s;
    Rng r = k.rng(1);
    const int L = t.len(), u0 = q.c - q.w / 2, u1 = q.c + q.w / 2, base = q.street + q.levels * q.height;
    const int limit = water_table(land.s.seed) - 22;
    int bottom = base;                                                     // where the shaft ends and tunnels meet it
    const int below = r.in(0, 9);                                          // 0-4 a hall, 5-7 a cistern, else the ground is left alone
    const double wanted = r.u();
    const bool cavern = below < 8 && wanted < land.s.depth * 2;
    const Room deep_use = r.chance(0.35) ? Room::Train : great_use(r);
    if (q.form != Dug::Rooms && cavern && base + 150 < limit) {
        const int middle = q.c + r.in(-190, 190), want = r.in(190, 460), high = below > 4 ? r.in(70, 96) : r.in(96, 176);
        const Hall h = hall_for(k, middle, std::min(want, L - 160), high, base + high + 40, std::min(limit, base + high + 190), deep_use);
        if (below > 4) {                                                   // the town's water, in the dark, under vaults
            const int w = h.u1 - h.u0;
            k.p.box(PLAY, h.u0 - 9, h.floor - high - 9, w + 18, high + 22, s.slab);
            vaults(k, h.u0, h.floor - high, w, high, 52);
            pour(k, h.u0, h.u1, h.floor - high / 2, h.floor);
            for (const int e : {h.u0, h.u1 - 26}) k.p.box(PLAY, e, h.floor - high / 2 - 4, 26, 5, s.lip);
        } else hall(k, h, r.next());
        const int side = h.u0 > q.riser + 34 ? h.u0 : h.u1 < q.riser ? h.u1 : q.riser;
        const int land_ = below > 4 ? h.floor - high / 2 - 4 : h.floor;            // a cistern is entered over the water
        tube(k, {static_cast<double>(std::min(side, q.riser + 17)), static_cast<double>(land_), static_cast<double>(std::max(side, q.riser + 17)), static_cast<double>(land_), 0}, 36, Use::Walk, r.next());
        bottom = land_;
        links(k, std::min(h.u0, q.riser), land_, std::max(h.u1, q.riser + 34), land_);
    } else if (q.form != Dug::Rooms) links(k, q.riser + 4, std::min(limit, base + 60), q.riser + 30, std::min(limit, base + 60)), bottom = std::min(limit, base + 60);
    under_street(k, q.a, q.b, q.street, q.form == Dug::Rooms ? q.riser : u0, q.form == Dug::Rooms ? q.riser + 34 : u1, q.riser);

    if (q.form == Dug::Box) {
        // Piles first, from the street; then the roof; then down, floor by floor, each slab holding the walls apart.
        const int first = q.street + r.in(16, 40), top = first + 12, n = std::max(3, q.w / (s.era == Era::Concrete ? 74 : 56)), pit = r.in(1, std::max(1, n - 2)), pits = q.w > 380 ? 2 : 1;
        const int fh = (base - top) / q.levels;
        const auto col = [&](int i) { return u0 + q.w * i / n; };
        // One room is what the box was dug for. The floors above it stop at its edge and look down into it.
        const int gw = std::clamp(R(n * r.range(0.34, 0.6)), 2, n), g0 = r.in(0, n - gw), g1 = g0 + gw, gt = q.levels > 2 ? r.in(0, 1) : 0;
        const Room heart = r.chance(0.35) ? Room::Train : great_use(r);
        for (int f = 0; f < q.levels; ++f) {
            const int in = q.in[static_cast<std::size_t>(f)], y = top + f * fh, a = u0 + in, w = q.w - 2 * in;
            k.p.clear(a, y, w, fh);
            for (int e = a, i = 0; e < a + w - 30; ++i) {
                const int rw = std::min(a + w - e, r.in(150, 270));
                const Room use = f == q.levels - 1 ? great_use(r) : small_use(r);
                room(k, e, y, rw, fh, use, r.next(), nullptr);
                e += rw;
            }
            for (int i = 1; i < n; ++i) { const int e = col(i); if (e < a + 8 || e > a + w - 8) continue; const bool real = i % 3 == 0; k.p.box(REAR, e - 5, y, 10, fh, s.frame).box(REAR, e - 5, y, 2, fh, s.trim).poly(PLAY, {{e - 15.0, y + 0.0}, {e + 15.0, y + 0.0}, {e + 5.0, y + 12.0}, {e - 5.0, y + 12.0}}, s.slab); if (real) { k.p.box(PLAY, e - 5, y, 10, fh - 31, s.slab); leaf(k, e - 5, 10, y + fh - 1); } }
            for (const int side : {0, 1}) {
                const int e = side ? a + w : a - 11, foot = f == q.levels - 1 ? std::max(base + 34, std::min(k.rock(e) + 24, base + 110)) : y + fh + 8, from = f == 0 ? q.street + 8 : y;
                k.p.box(PLAY, e, from, 11, foot - from, s.hold).box(PLAY, e + (side ? 8 : 0), from, 3, foot - from, ink::SCORED);
                const double x = side ? e + 16 : e - 5, d = side ? 1 : -1;
                k.p.box(PLAY, e + (side ? 11 : -5), y + 12, 5, 7, ink::RUST).line(PLAY, x, y + 15, x + d * 96, y + 46, 2, ink::SCORED).line(PLAY, x + d * 54, y + 33, x + d * 96, y + 46, 6, s.slab);
            }
            k.p.box(PLAY, a - 2, y + fh - 1, w + 4, f + 1 == q.levels ? 15 : 8, s.slab).box(PLAY, a, y + fh - 1, w, 2, s.lip);
        }
        {
            const int in = q.in.back(), a = std::max(col(g0), u0 + in + 2), e = std::min(col(g1), u1 - in - 2), y = top + gt * fh + (gt ? 7 : 0), h = base - 1 - y;
            k.p.clear(a, y, e - a, h);
            room(k, a, y, e - a, h, heart, r.next(), nullptr);
            for (int i = g0; i <= g1; ++i) {                                                              // columns the whole height of it, thick enough to go unbraced
                const int c2 = std::clamp(col(i), a + 8, e - 8);
                k.p.box(REAR, c2 - 8, y, 16, h, s.frame).box(REAR, c2 - 8, y, 3, h, s.trim).box(REAR, c2 + 5, y, 3, h, s.dim).poly(PLAY, {{c2 - 30.0, y + 0.0}, {c2 + 30.0, y + 0.0}, {c2 + 8.0, y + 24.0}, {c2 - 8.0, y + 24.0}}, s.slab);
                if (i > g0 && i < g1 && (i - g0) % 3 == 2) k.p.box(PLAY, c2 - 8, y, 16, h, s.frame).box(PLAY, c2 - 8, y, 3, h, s.trim).box(PLAY, c2 - 12, y + h - 8, 24, 8, s.plinth);      // the street stands on these
            }
            for (int f = gt; f + 1 < q.levels; ++f) for (const int side : {0, 1}) {                      // galleries along both ends
                const int fl = top + (f + 1) * fh - 1, len = r.in(16, 34), x = side ? e - len : a;
                k.p.box(PLAY, x, fl, len, 7, s.slab).box(PLAY, x, fl, len, 2, s.lip); rail(k, REAR, x, fl, len);
            }
        }
        k.p.box(PLAY, u0 - 11, first, q.w + 22, 12, s.slab).box(PLAY, u0, first + 10, q.w, 2, s.trim);
        for (int i = 0; i <= n; ++i) ground_line(k, col(i), base + 14, 6);
        // Bays left open from street to floor: daylight, and the one place where all of it can be seen at once.
        for (int j = 0; j < pits; ++j) {
            const int i = j == 0 ? pit : (pit + n / 2) % std::max(1, n - 1), a = col(i) + 6, w = col(i + 1) - a - 6;
            const int down = j == 0 ? base - 2 : top + fh;
            k.p.clear(a, q.street - 2, w, down - q.street + 2).box(REAR, a, q.street, w, down - q.street, s.dim);
            for (int y = q.street + 14; y < down - 20; y += 30) k.p.box(REAR, a, y, w, 3, s.trim).box(REAR, a + 6, y + 8, w - 12, 15, y / 30 % 3 ? ink::AMBER : ink::LIT);
            k.p.box(PLAY, a - 6, q.street - 6, 6, first - q.street + 18, s.slab).box(PLAY, a + w, q.street - 6, 6, first - q.street + 18, s.slab);
            k.p.arc(PLAY, a + w / 2.0, q.street - 6, w / 2.0 + 7, 26, 4, s.frame, -1, 0).arc(REAR, a + w / 2.0, q.street - 6, w / 2.0 + 3, 22, 0, ink::FLUTE, -1, 0);
        }
    }
    if (q.form == Dug::Court) {
        for (int i = 0; i < q.levels; ++i) {
            const int in = q.in[static_cast<std::size_t>(i)], fl = q.street + (i + 1) * q.height, deep = r.in(74, 170);
            const int other = r.in(74, 170);
            casemates(k, u0 + in, -1, fl, q.height, deep, r.next());
            casemates(k, u1 - in, 1, fl, q.height, other, r.next());
            const int next = i + 1 < q.levels ? q.in[static_cast<std::size_t>(i + 1)] - in : 0;
            if (next > 10) for (const int side : {0, 1}) {
                const int a = side ? u1 - in - next : u0 + in;
                k.p.box(PLAY, a, fl, next, 7, s.slab).box(PLAY, a, fl, next, 2, s.lip); rail(k, REAR, a, fl, next);
                if (next > 30 && r.chance(0.6)) tree(c, REAR, k.x(a + next / 2), fl, 22, 40, r.next(), ink::CHAR, ink::MOSSD, ink::MOSS);
            }
            // The far side of the court is built the same way, and seen face on.
            const int y = fl - q.height, w = u1 - u0 - 2 * in;
            k.p.box(REAR, u0 + in, y, w, q.height, i % 2 ? s.back : s.dim).box(REAR, u0 + in, y, w, 4, s.trim).box(REAR, u0 + in, y + 4, w, 2, s.frame);
            for (int a = u0 + in + 16; a < u1 - in - 26; a += 44) { window(k, REAR, a, y + 13, 24, q.height - 21, hash(k.seed, a, i, 121) % 3 ? ink::AMBER : ink::LIT); k.p.box(REAR, a + 32, y + 6, 5, q.height - 6, s.frame); }
        }
        const int in = q.in.back(), w = u1 - u0 - 2 * in;
        k.p.box(PLAY, u0 + in, base, w, 10, s.slab).box(PLAY, u0 + in, base, w, 2, s.lip);
        if (w > 150) {                                                                                 // the rain that falls in is kept
            const int pw = w / 3, a = q.c - pw / 2;
            k.p.box(PLAY, a - 6, base, pw + 12, 34, s.slab).clear(a, base, pw, 26).box(REAR, a, base, pw, 26, ink::GLAZE);
            if (land.s.water > 0) k.p.box(PLAY, a, base + 6, pw, 20, ink::WATER, Wet);
            for (const int e : {a - 34, a + pw + 26}) tree(c, REAR, k.x(e), base, 40, 66, r.next(), ink::CHAR, ink::MOSSD, ink::MOSSF);
        }
        const int cross = q.street + r.in(0, q.levels - 2) * q.height, ci = (cross - q.street) / q.height, cin = ci > 0 ? q.in[static_cast<std::size_t>(ci - 1)] : 0;
        k.p.box(PLAY, u0 + cin, cross, u1 - u0 - 2 * cin, 5, s.frame).box(PLAY, u0 + cin, cross, u1 - u0 - 2 * cin, 1, s.lip);
        truss(k, REAR, u0 + cin, cross + 5, u1 - u0 - 2 * cin, 16, 24, s.frame, s.brace); rail(k, REAR, u0 + cin, cross, u1 - u0 - 2 * cin);
        rail(k, REAR, u0 - 2, q.street, 40); rail(k, REAR, u1 - 38, q.street, 40);
    }
    const bool roofed = r.chance(0.7);
    if (q.form == Dug::Well) rotunda(k, u0, q.w, q.street, q.levels, q.height, r.next(), roofed);
    if (q.form == Dug::Rooms) {
        // Every chamber sits in the bed that suits it. What joins them climbs or falls to reach the next.
        const int n = r.in(2, 4), rows = r.in(1, 2);
        struct Node { int u, floor; };
        std::vector<Node> at{{q.riser + 17, q.street + 70}};
        for (int row = 0; row < rows; ++row) for (int i = 0; i < n; ++i) {
            const int cell = (q.b - q.a) / n, want = std::min(cell - 60, r.in(130, 330)), high = r.in(74, 150), m = q.a + cell * i + cell / 2 + r.in(-20, 20);
            const Room use = r.chance(0.2) ? Room::Train : great_use(r);
            if (r.chance(row ? 0.45 : 0.12)) { (void)r.next(); continue; }
            const int lo = q.street + 70 + high + row * 170, hi = std::min(limit, lo + 130);
            if (lo + 10 > hi) { (void)r.next(); continue; }
            const Hall h = hall_for(k, m, want, high, lo, hi, use, false);
            hall(k, h, r.next());
            at.push_back({(h.u0 + h.u1) / 2, h.floor});
            const Node from = at[at.size() - 2];
            const bool rightward = at.back().u > from.u;
            const int e0 = from.u, e1 = rightward ? h.u0 + 6 : h.u1 - 6;
            if (std::abs(e1 - e0) > 60 && at.size() > 2) tube(k, {static_cast<double>(e0), static_cast<double>(from.floor), static_cast<double>(e1), static_cast<double>(h.floor), 0}, 34, std::abs(from.floor - h.floor) > 50 ? Use::Rope : Use::Walk, r.next());
            bottom = std::max(bottom, h.floor);
        }
        if (at.size() > 1) {
            Node near = at[1];                                                                          // the closest one, so the way in passes through no other
            for (std::size_t i = 2; i < at.size(); ++i) if (std::abs(at[i].u - q.riser) < std::abs(near.u - q.riser)) near = at[i];
            bottom = near.floor; tube(k, {q.riser + 17.0, static_cast<double>(near.floor), static_cast<double>(near.u), static_cast<double>(near.floor), 0}, 34, Use::Walk, r.next()); }
    }
    if (q.form == Dug::Rooms) { bottom = std::max(bottom, std::min(limit, base + 40)); links(k, q.riser, bottom, q.riser + 34, bottom); }
    shaft(k, q.riser, q.street, bottom, 34, true);
    if (q.form == Dug::Box) { const bool left = q.riser < u0; k.p.clear(left ? q.riser + 34 : u1 - 2, base - 33, left ? u0 - q.riser - 34 + 2 : q.riser - u1 + 2, 32).box(REAR, left ? q.riser + 34 : u1 - 2, base - 33, left ? u0 - q.riser - 32 : q.riser - u1 + 4, 32, s.back).box(PLAY, left ? q.riser + 34 : u1, base - 1, left ? u0 - q.riser - 34 : q.riser - u1, 7, s.slab); }
    {   // what stands over the shaft tells from far off that there is something below
        Block h{};
        h.u = q.riser - 18; h.w = 70; h.floor = q.street; h.storeys = q.form == Dug::Well || q.form == Dug::Court ? 2 : r.in(2, 4); h.height = 50; h.bay = 35; h.clad_b = 1; h.footings = false;
        h.roof = s.era == Era::Civic ? Roof::Dome : s.era == Era::Masonry ? Roof::Mansard : Roof::Flat;
        h.rooms.fill(Room::Pipes); h.rooms[0] = Room::Stair;
        block(k, h, r.next());
        k.p.clear(q.riser, q.street, 34, 9).box(PLAY, q.riser, q.street, 34, 2, ink::GRATE);
        if (s.era == Era::Concrete) { const int top = block_top(h); k.p.poly(REAR, {{h.u + 14.0, top - 6.0}, {h.u + 22.0, top - 74.0}, {h.u + 48.0, top - 74.0}, {h.u + 56.0, top - 6.0}}, s.wall).box(REAR, h.u + 18, top - 80, 34, 7, s.cap); for (int i = 0; i < 4; ++i) k.p.box(REAR, h.u + 25 + i * 6, top - 68, 3, 40, ink::MATTE); }
    }
    const int no0 = q.form == Dug::Rooms ? q.riser - 18 : std::min(u0, q.riser - 18), no1 = q.form == Dug::Rooms ? q.riser + 52 : std::max(u1, q.riser + 52);
    // A box carries houses on its roof. The other ways of digging leave the sky open, and the town stands back from the edge.
    const int most = r.in(2, 6), peak = r.in(q.a, q.b);
    if (q.form == Dug::Box) street_row(k, q.a, q.b, q.street, q.riser - 18, q.riser + 52, peak, most, {Mass::Podium, Mass::Court, Mass::Slab, Mass::Bridge}, u0 - 12, u1 + 12);
    else if (q.form == Dug::Rooms) street_row(k, q.a, q.b, q.street, no0, no1, peak, std::max(2, most - 2), {Mass::Nave, Mass::Row, Mass::Court, Mass::Slab});
    else street_row(k, q.a, q.b, q.street, no0, no1, q.form == Dug::Well ? q.a : q.b, std::max(3, most), {Mass::Steps, Mass::Row, Mass::Stilts, Mass::Podium});
}
