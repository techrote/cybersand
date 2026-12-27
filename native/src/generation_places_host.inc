// Hosts and what lives on them. A works is one oversized thing built for a purpose, and it outlasts the purpose: a wall that
// held the sea, a hall that held machines, a frame that carried a crane. Later people build small rooms wherever it offers
// them a footing. Three constructions do most of it:
//   hold   an old mass of piers and openings, some closed since. The piers carry; what fills an opening does not.
//   cage   a steel frame of uneven bays, standing on the hold's piers, each bay as high as what hangs in it.
//   pod    one small room, fixed to a face, a deck or the underside of a girder by something that really bears it.
// These, the cranes, tanks and the older building kit are the drawing side of modules. What stands on what is decided by rules
// (generation_places_modules.inc), so none of them knows what it stands on or what stands on it.
// What carries is on Play and painted in the frame's colour with a bright edge. Steel on the rear layer is scenery, always drawn
// thinner and in iron, so nobody has to guess which cut matters.

// ---- weathering has causes
P sooted(P v) noexcept {
    switch (v) {
    case ink::BRICK: case ink::RED: case ink::BLUE: return ink::KILN;
    case ink::LIME: case ink::PLASTER: case ink::CONC: case ink::PALE: case ink::BOARD: case ink::TILE: return ink::SOOT;
    case ink::DRESS: case ink::COBBLE: return ink::DEEP;
    case ink::CORR: case ink::PAINT: case ink::BONE: case ink::NAVY: case ink::BAND: case ink::PLATE: case ink::SCORED: return ink::MATTE;
    case ink::OXIDE: case ink::SIGNAL: return ink::RUST;
    default: return 0;
    }
}
P weeded(P v) noexcept {                                                    // hard materials only become other hard ones: a stain never weakens a wall
    switch (v) {
    case ink::BRICK: case ink::RED: case ink::KILN: case ink::LIME: case ink::DRESS: case ink::COBBLE: case ink::DEEP: case ink::BLUE: case ink::PLASTER: case ink::CONC: case ink::PALE: case ink::BOARD: case ink::SOOT: return ink::MOSSCOB;
    case ink::CORR: case ink::PAINT: case ink::MATTE: case ink::PLATE: case ink::SCORED: case ink::OXIDE: case ink::NAVY: case ink::SIGNAL: case ink::IRON: case ink::BAND: case ink::BONE: return ink::RUST;
    case ink::OAK: case ink::SILVER: return ink::TAR;
    default: return 0;
    }
}
// Smoke leaves at one point and climbs the wall above it, widening and thinning.
void soot(const Kit& k, const Area& a, uint64_t seed) {
    const int half = a.w / 2 + a.h / 5 + 6;
    if (a.h < 2 || !k.sees(a.u - half, a.y - a.h, 2 * half, a.h)) return;
    k.c.each(PLAY, k.p.flip ? k.p.ox - a.u - half : k.p.ox + a.u - half, a.y - a.h, 2 * half, a.h, [&](int x, int y, P& v, std::uint8_t& tag) {
        if (tag != Built && tag != Skin) return;
        const double up = (a.y - y) / static_cast<double>(a.h), wide = a.w * 0.5 + (a.y - y) * 0.2, off = std::abs(x - (k.p.flip ? k.p.ox - a.u : k.p.ox + a.u)) / wide;
        if (off < 1 && noise2(seed, x, y, 5, 19, 120) + 1.35 * (1 - up) * (1 - off * off) > 0.45) if (const P to = sooted(v); to != 0) v = to;
    });
}
// Where water stands it writes its own level on everything that stands in it: a dry stain above, weed at the line, rust below.
void tide(const Kit& k, int u0, int u1, int level) {
    if (k.land.s.water <= 0 || u1 <= u0) return;
    const auto mark = [&](int x, int y, P& v) {
        const double d = y - level + noise1(k.seed, x, 11, 121) * 4;
        if (d < -15) return;
        const P to = d < -5 ? sooted(v) : d < 15 || noise2(k.seed, x, y, 7, 12, 122) > d / 90 - 0.2 ? weeded(v) : 0;
        if (to != 0) v = to;
    };
    const int x = k.p.flip ? k.p.ox - u1 : k.p.ox + u0;
    k.c.each(PLAY, x, level - 20, u1 - u0, 100, [&](int a, int y, P& v, std::uint8_t& tag) { if (tag == Built || tag == Skin) mark(a, y, v); });
    k.c.each(REAR, x, level - 20, u1 - u0, 60, [&](int a, int y, P& v, std::uint8_t&) { if (v != ink::MATTE && v != ink::IRON && v != ink::SOOT) mark(a, y, v); });
}
// Numbers as tall as a storey, sprayed on by whoever had to find the place in the dark. Read the same way round on mirrored ground.
void stencil(const Kit& k, int u, int y, int number, int z, P paint, uint64_t seed) {
    constexpr std::array<int, 10> font{0b111101101101111, 0b010110010010111, 0b111001111100111, 0b111001111001111, 0b101101111001001, 0b111100111001111, 0b111100111101111, 0b111001001001001, 0b111101111101111, 0b111101111001111};
    const int w = 7 * z, x0 = k.p.flip ? k.p.ox - u - w : k.p.ox + u;
    k.c.each(PLAY, x0, y, w, 5 * z, [&](int x, int q, P& v, std::uint8_t& tag) {
        const int a = (x - x0) / z, b = (q - y) / z;
        if ((tag != Built && tag != Skin) || a == 3 || sooted(v) == 0) return;
        const int digit = a < 3 ? number / 10 % 10 : number % 10, bit = a < 3 ? a : a - 4;
        if ((font[static_cast<std::size_t>(digit)] >> (14 - (b * 3 + bit)) & 1) != 0 && noise2(seed, x, q, 5, 7, 123) < 0.55) v = paint;
    });
}

// ---- runs
// Pipes and cable are laid after everything else, by the shortest way that stays on a wall, goes round windows, and joins a run
// already there. A cell of cladding takes the pipe on Play; an open room shows it against its back wall; it passes behind steel.
void serve(const Kit& k, const Net& n) {
    constexpr int g = 6;
    if (n.ports.empty()) return;
    int u0 = n.ports[0].u, u1 = u0, y0 = n.ports[0].y, y1 = y0;
    for (const auto& p : n.ports) { u0 = std::min(u0, p.u); u1 = std::max(u1, p.u); y0 = std::min(y0, p.y); y1 = std::max(y1, p.y); }
    u0 = fdiv(u0 - 60, g) * g; y0 = fdiv(std::max(0, y0 - 60), g) * g;
    if (!k.sees(u0, y0, u1 - u0 + 120, y1 - y0 + 120)) return;
    const int W = (u1 - u0 + 60) / g + 1, H = (y1 - y0 + 60) / g + 1;
    std::vector<std::uint8_t> cost(static_cast<std::size_t>(W * H), 11), used(static_cast<std::size_t>(W * H), 0);
    const auto cell = [&](int a, int b) { return static_cast<std::size_t>(b * W + a); };
    const auto lay = [&](const Area& q, std::uint8_t v) {
        for (int b = std::max(0, fdiv(q.y - y0, g)); b < std::min(H, fdiv(q.y + q.h - y0 - 1, g) + 1); ++b) for (int a = std::max(0, fdiv(q.u - u0, g)); a < std::min(W, fdiv(q.u + q.w - u0 - 1, g) + 1); ++a) cost[cell(a, b)] = v;
    };
    for (const auto& q : n.mount) lay(q, 3);
    for (const auto& q : n.blocked) lay(q, 60);
    struct Step { int d, at; };
    const auto later = [](const Step& a, const Step& b) { return a.d != b.d ? a.d > b.d : a.at > b.at; };
    std::vector<int> best, from;
    const auto& kinds = k.land.c.services;
    std::vector<std::vector<int>> next(kinds.size()), load(kinds.size());                        // per service: where a cell leads, and how much passes it
    for (std::size_t f = 0; f < kinds.size(); ++f) { next[f].assign(cost.size(), -1); load[f].assign(cost.size(), 0); }
    std::vector<std::size_t> ends;
    for (std::size_t i = 0; i < n.ports.size(); ++i) {
        const Port& sink = n.ports[i];
        if (sink.source) continue;
        int near = -1, dist = 620;
        for (std::size_t j = 0; j < n.ports.size(); ++j) { const Port& s = n.ports[j]; const int d = std::abs(s.u - sink.u) + std::abs(s.y - sink.y); if (s.source && s.flow == sink.flow && d < dist) { dist = d; near = static_cast<int>(j); } }
        if (near < 0) continue;
        const Port& source = n.ports[static_cast<std::size_t>(near)];
        const auto f = static_cast<std::size_t>(sink.flow);
        const auto mine = static_cast<std::uint8_t>(1 + static_cast<int>(sink.flow));
        const int sa = (sink.u - u0) / g, sb = (sink.y - y0) / g, ea = (source.u - u0) / g, eb = (source.y - y0) / g;
        const int la = std::max(0, std::min(sa, ea) - 16), lb = std::max(0, std::min(sb, eb) - 14), ra = std::min(W, std::max(sa, ea) + 17), rb = std::min(H, std::max(sb, eb) + 15);
        best.assign(cost.size(), 1 << 28); from.assign(cost.size(), -1);
        std::vector<Step> heap{{0, sb * W + sa}};
        best[cell(sa, sb)] = 0;
        int end = -1;
        while (!heap.empty()) {
            std::pop_heap(heap.begin(), heap.end(), later);
            const Step t = heap.back(); heap.pop_back();
            const auto at = static_cast<std::size_t>(t.at);
            if (t.d > best[at]) continue;
            if (t.at == eb * W + ea || (t.d > 0 && used[at] == mine)) { end = t.at; break; }
            const int a = t.at % W, b = t.at / W, back = from[at];
            for (const auto& [da, db] : {std::pair{0, -1}, std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, 1}}) {
                const int na = a + da, nb = b + db;
                if (na < la || nb < lb || na >= ra || nb >= rb) continue;
                const auto to = cell(na, nb);
                const bool turn = back >= 0 && t.at - back != nb * W + na - t.at;
                const int d = t.d + cost[to] + (turn ? 9 : 0) + (used[to] != 0 && used[to] != mine ? 8 : 0);
                if (d < best[to]) { best[to] = d; from[to] = t.at; heap.push_back({d, static_cast<int>(to)}); std::push_heap(heap.begin(), heap.end(), later); }
            }
        }
        if (end < 0) continue;
        if (!kinds[f].second.slung) {                    // a rigid pipe bridges a gap, not a sky
            int air = 0, most = 0;
            for (int c = end; c >= 0; c = from[static_cast<std::size_t>(c)]) { air = cost[static_cast<std::size_t>(c)] == 11 ? air + 1 : 0; most = std::max(most, air); }
            if (most > 22) continue;
        }
        for (int c = end; from[static_cast<std::size_t>(c)] >= 0; c = from[static_cast<std::size_t>(c)]) next[f][static_cast<std::size_t>(from[static_cast<std::size_t>(c)])] = c;
        int steps = 0;
        for (int c = sb * W + sa; c >= 0 && steps < W * H; c = next[f][static_cast<std::size_t>(c)], ++steps) { used[static_cast<std::size_t>(c)] = mine; ++load[f][static_cast<std::size_t>(c)]; }
        ends.push_back(i);
    }
    const auto off = [](std::size_t f) { return std::array<int, 4>{0, 1, 2, -1}[f % 4]; };
    const auto put = [&](int u, int y, int w, int h, P v, bool lit) {
        if (!k.sees(u, y, w, h)) return;
        k.c.each(PLAY, k.p.flip ? k.p.ox - u - w : k.p.ox + u, y, w, h, [&](int x, int q, P& paint, std::uint8_t& tag) {
            const P to = lit && q == y ? ink::EDGE : v;
            if (tag == Skin) paint = to; else if (tag == Air) k.c.a[REAR][k.c.at(x, q)] = to;
        });
    };
    for (std::size_t f = 0; f < kinds.size(); ++f) for (int c = 0; c < W * H; ++c) {
        const auto at = static_cast<std::size_t>(c);
        const int to = next[f][at], much = load[f][at];
        if (to < 0 || much == 0) continue;
        const bool air = cost[at] == 11;
        const int t = std::min(9, kinds[f].second.thick + much), a = u0 + (c % W) * g + off(f), b = y0 + (c / W) * g + off(f), e = u0 + (to % W) * g + off(f), h = y0 + (to / W) * g + off(f);
        const P body = kinds[f].second.body;
        const bool slung = kinds[f].second.slung;
        if (air && slung) continue;                                                           // slung, below
        put(std::min(a, e), std::min(b, h), std::abs(a - e) + t, std::abs(b - h) + t, body, b == h && !slung);
        if ((c % W + c / W) % 5 == 2) { if (b == h) put(a + 1, b - 1, 2, t + 2, ink::IRON, false); else put(a - 1, b + 1, t + 2, 2, ink::IRON, false); }
        if (air && b == h && (c % W) % 9 == 0) put(a, b + t, 2, 9, ink::IRON, false);
    }
    // Cable does not turn corners in the air. Where a run leaves one wall for another it is simply hung between them.
    for (std::size_t f = 0; f < kinds.size(); ++f) if (kinds[f].second.slung) for (int c = 0; c < W * H; ++c) {
        const auto at = static_cast<std::size_t>(c);
        if (load[f][at] == 0 || cost[at] == 11 || next[f][at] < 0 || cost[static_cast<std::size_t>(next[f][at])] != 11) continue;
        int e = next[f][at], steps = 0;
        while (next[f][static_cast<std::size_t>(e)] >= 0 && cost[static_cast<std::size_t>(e)] == 11 && steps++ < W * H) e = next[f][static_cast<std::size_t>(e)];
        const int a = u0 + (c % W) * g, b = y0 + (c / W) * g, u = u0 + (e % W) * g, v = y0 + (e / W) * g;
        for (int i = 0; i < std::min(3, load[f][at]); ++i) sag(k, REAR, a, b + i * 3, u, v + i * 3, 8 + std::abs(u - a) * 0.09 + i * 4, i == 1 ? kinds[f].second.body : ink::RUBBER);
    }
    for (const auto i : ends) {
        const Port& sink = n.ports[i];
        put(sink.u - 4, sink.y - 5, 9, 10, ink::MATTE, false);                                  // the box it ends in
        put(sink.u - 2, sink.y - 3, 2, 2, kinds[static_cast<std::size_t>(sink.flow)].second.slung ? ink::LAMBER : ink::BRASS, false);
    }
}
void weather(const Kit& k, const Net& n, uint64_t seed) { for (std::size_t i = 0; i < n.fumes.size(); ++i) soot(k, n.fumes[i], hash(seed, static_cast<int64_t>(i), 0, 125)); }

// ---- pods
struct Sheets { P skin, patch, edge, roof; };
Sheets sheets(uint64_t h) {
    constexpr std::array<Sheets, 9> stock{{{ink::CORR, ink::RUST, ink::IRON, ink::TAR}, {ink::PAINT, ink::RUST, ink::IRON, ink::CORR}, {ink::OXIDE, ink::MATTE, ink::IRON, ink::LEAD}, {ink::BONE, ink::RUST, ink::MATTE, ink::TAR}, {ink::NAVY, ink::CORR, ink::SCORED, ink::LEAD},
        {ink::MATTE, ink::OXIDE, ink::SCORED, ink::CORR}, {ink::SILVER, ink::RUST, ink::TAR, ink::CORR}, {ink::BAND, ink::RUST, ink::IRON, ink::LEAD}, {ink::RUST, ink::CORR, ink::IRON, ink::TAR}}};
    return stock[h % stock.size()];
}
// Sheet cladding over one opening of a frame: panels of one stock, some swapped, some gone, and a strip of light where hands work.
// It hangs from the beam above and stops short of the deck below, so it never becomes a column.
void sheeting(const Kit& k, int u, int y, int w, int full, const Sheets& q, uint64_t seed, double gone) {
    const int h = full - 2;
    if (w < 6 || h < 6) return;
    k.mounts(u, y, w, h);
    const bool strip = h > 24 && hash(seed, 0, 0, 126) % 4 != 0;
    if (strip) k.around(u, y + 8, w, 12);
    if (!k.sees(u, y, w, h)) return;
    const Covering covering(k.c);
    Rng r(seed);
    for (int a = 0, i = 0; a < w; ++i) {
        const int pw = std::min(w - a, r.in(13, 27));
        const double roll = r.u();
        const int cut = r.in(h / 3, h);
        const bool slats = r.chance(0.16);
        if (roll < gone) { a += pw; continue; }                                                     // blown off, or never put on
        const P v = roll < gone + 0.13 ? q.patch : q.skin;
        const int low = roll > 0.9 ? cut : h;                                                       // a sheet too short for its place
        k.p.box(PLAY, u + a, y, pw, low, v).box(PLAY, u + a, y, 1, low, q.edge);
        if (slats) for (int b = 5; b < low - 4; b += 4) k.p.box(PLAY, u + a + 2, y + b, pw - 3, 2, ink::IRON);
        else if (strip && low > 22) k.p.box(PLAY, u + a + 2, y + 9, pw - 3, 9, ink::IRON).box(PLAY, u + a + 3, y + 10, pw - 5, 7, hash(seed, i, 1, 126) % 9 == 0 ? ink::AMBER : ink::PANE);
        k.p.stain(PLAY, u + a, y + low - 11, pw, 11, {v}, v == ink::RUST ? ink::OXIDE : ink::RUST, 0.08 + k.wear() * 0.34, seed, 4, 7);
        a += pw;
    }
    k.p.box(PLAY, u, y, w, 2, q.edge);
}
enum class Fix : std::uint8_t { Bracket, Hung, Stand };
// (u, y) is the left end of its floor. side: where its host is, -1 left, 1 right, 0 below or above. reach: length of brace, rod or leg.
void pod(const Kit& k, int u, int y, int w, int h, int side, Fix fix, int reach, uint64_t seed, int given = -1) {
    Rng r(seed);
    const Sheets q = sheets(r.next());
    const bool open = r.chance(0.75 - k.land.s.cladding * 0.7), stove = r.chance(0.4), tank = r.chance(0.3);
    const Room any = r.pick(std::array<Room, 7>{Room::Work, Room::Switch, Room::Store, Room::Office, Room::Work, Room::Canteen, Room::Pipes}), use = given < 0 ? any : static_cast<Room>(given);
    const int flue = r.in(6, std::max(7, w - 12)), sag = r.in(0, 3), top = y - h, wall = side < 0 ? u + 8 : u + w - 8;
    k.needs(use == Room::Pipes ? Flow::Water : Flow::Power, side == 0 ? u + w / 2 : wall, top + 9);
    if (stove) k.smokes(u + flue, top - 16, 9, 70);
    if (!k.sees(u - 70, top - 60, w + 140, h + reach + 90)) return;
    // What bears it, all of it on Play.
    k.p.box(PLAY, u - (side < 0 ? 7 : 0), y, w + (side != 0 ? 7 : 0), 4, k.s.frame).box(PLAY, u, y, w, 1, ink::SCORED);
    if (fix == Fix::Bracket) {
        const double in = side < 0 ? u - 5 : u + w + 5, out = side < 0 ? u + w - 5 : u + 5, mid = (in + out) / 2;
        k.p.line(PLAY, out, y + 3, in, y + 3 + reach, 4, k.s.frame).line(PLAY, mid, y + 3, in, y + 3 + reach / 2.0, 3, k.s.frame).box(PLAY, R(in) - (side < 0 ? 4 : 0), y - 4, 5, reach + 16, k.s.frame);
        for (int v = y; v < y + reach + 10; v += 12) k.p.box(PLAY, R(in) - (side < 0 ? 2 : -1), v, 1, 2, ink::SCORED);
    } else if (fix == Fix::Hung) for (const int a : {u + 4, u + w - 7}) k.p.box(PLAY, a, top - reach - 2, 3, reach + 6, k.s.frame).box(PLAY, a - 2, top - reach - 2, 7, 4, k.s.frame);
    else if (reach > 0) for (const int a : {u + 3, u + w - 7}) k.p.box(PLAY, a, y + 4, 4, reach - 4, k.s.frame).box(PLAY, a - 2, y + reach - 2, 8, 3, k.s.frame);
    // A shell around a room, and the room is there whether or not anybody can see in.
    k.p.box(PLAY, u, top, w, h, q.edge).clear(u + 3, top + 3, w - 6, h - 3);
    room(k, u + 3, top + 3, w - 6, h - 3, use, r.next(), nullptr);
    if (!open) sheeting(k, u + 3, top + 3, w - 6, h - 3, q, r.next(), 0.05 + k.wear() * 0.08);
    else k.p.box(PLAY, u + 3, top + 3, r.in(0, w / 3), h - 3, q.skin, Skin);
    k.p.line(PLAY, u - 5, top - 1 + (side < 0 ? 0 : sag), u + w + 5, top - 1 + (side < 0 ? sag : 0), 3, q.roof);
    if (stove) k.p.box(REAR, u + flue, top - 16, 4, 16, ink::BARE).box(REAR, u + flue - 2, top - 18, 8, 3, ink::IRON);
    if (tank && w > 40) { const int a = u + (flue > w / 2 ? 5 : w - 23); k.p.box(PLAY, a, top - 17, 18, 19, ink::RUST).box(PLAY, a, top - 17, 18, 2, ink::SCORED).box(PLAY, a, top - 10, 18, 1, ink::IRON); }
}
// ---- the old mass
struct Hold {
    int u, w, floor, h;
    std::vector<int> pier;                              // centres, the two ends included
    int thick;                                          // of a pier
    Room use = Room::Turbine;
    bool footings = true;
    double open = 0.35;                                 // share of openings left open to view
    int through = -1;                                   // this opening takes a great pipe
};
Hold hold_of(int u, int w, int floor, int h, int bay, Room use, Rng& r) {
    Hold q{u, w, floor, h, {}, std::clamp(bay / 4, 15, 30), use};
    q.pier.push_back(u + q.thick / 2);
    for (int a = u + q.thick / 2;;) { a += R(bay * r.range(0.62, 1.45)); if (a > u + w - q.thick / 2 - bay * 6 / 10) break; q.pier.push_back(a); }
    q.pier.push_back(u + w - q.thick + q.thick / 2);
    return q;
}
int hold_top(const Hold& q) { return q.floor - q.h; }
void hung_boiler(const Kit& k, int u, int y, int w, int h);
void vessel(const Kit& k, int u, int y, int w, int h, uint64_t seed);
// One bay of a great room, floor to crane: the machine, its duct up and its drain down, a walkway at the height of its bearings,
// and one light where somebody has to read a gauge. The room behind is otherwise dark.
void bay_fit(const Kit& k, int u, int y, int w, int h, Room use, int i, uint64_t seed) {
    const auto& s = k.s;
    Rng r(seed);
    const int f = y + h, c = u + w / 2, walk = f - std::min(h - 26, 62);
    const double roll = r.u();
    const bool tall = h > 92;
    // against the far wall: a flat pilaster, a high window, ducts that come from next door and go on
    k.p.box(REAR, u - 5, y, 10, h, s.dim);
    if (tall && w > 44) window(k, REAR, c - 14, y + 4, 28, std::min(34, h / 3), ink::PANE);
    pipe_h(k, REAR, u, walk - 24, w, 7, i % 2 == 0 ? ink::ZINC : ink::BARE, 31);
    k.p.box(REAR, u, walk - 13, w, 3, ink::CABLE);
    if (roll < 0.16) {                                                                              // taken out and never replaced: its bed, its bolts, a chain
        k.p.box(REAR, c - 26, f - 8, 52, 6, ink::DRESS).box(REAR, c - 20, f - 12, 3, 4, ink::RUST).box(REAR, c + 16, f - 12, 3, 4, ink::RUST).box(REAR, c, y, 1, h / 2, ink::SCORED).box(REAR, c - 3, y + h / 2, 7, 5, ink::RUST);
        crates(k, c - 22, f - 8, 40, r.next());
        return;
    }
    if (use == Room::Turbine && w > 58 && tall) {
        const P body = i % 3 == 1 ? ink::BAND : i % 3 == 2 ? ink::RUST : ink::NAVY;
        generator(k, c - 43, f - 2, h, body);
        k.p.box(REAR, c - 5, y, 10, h - 78, ink::BARE).box(REAR, c - 5, y, 2, h - 78, ink::EDGE).box(REAR, c + 26, walk - 12, 2, f - walk - 18, ink::CABLE);
    } else if (use == Room::Boilers || (use == Room::Forge && i % 2 == 1 && tall)) {
        hung_boiler(k, u + 4, y, w - 8, h - 2);
    } else if (use == Room::Vats || (tall && i % 4 == 3)) {
        vessel(k, u + 4, y, w - 8, h - 2, r.next());
    } else {
        fit_out(k, u + 6, std::max(y, walk + 3), w - 12, f - std::max(y, walk + 3), use, r.next());
        pipe_v(k, REAR, c + 9, walk - 20, f - walk, 5, ink::RUST);
    }
    if (tall && w > 50) {
        k.p.box(REAR, u, walk, w, 3, ink::GRATE).box(REAR, u, walk + 3, w, 1, ink::IRON); rail(k, REAR, u, walk, w, 10);
        if (r.chance(0.5)) ladder(k, REAR, u + 9, walk, f - walk - 2);
        if (r.chance(0.4)) cabinets(k, u + w / 2 - 20, walk, 3, r.next());
    }
    k.p.box(REAR, c - 24, y, 1, 22, ink::IRON).box(REAR, c - 29, y + 22, 11, 3, ink::MATTE).box(REAR, c - 27, y + 25, 7, 1, s.lamp);
}
void hold(const Kit& k, const Hold& q, uint64_t seed) {
    const auto& s = k.s;
    const int top = hold_top(q), n = static_cast<int>(q.pier.size()) - 1;
    const auto P_ = [&](int i) { return q.pier[static_cast<std::size_t>(i)]; };
    k.mounts(q.u, top, q.w, q.h);
    const int crown = top + std::max(16, q.h * 22 / 100);                                             // underside of the solid band
    for (int i = 0; i < n; ++i) k.around(P_(i) + q.thick / 2 + 2, crown + 4, P_(i + 1) - P_(i) - q.thick - 4, q.h);
    if (!k.sees(q.u - 40, top - 40, q.w + 80, kDepth)) return;
    Rng r(seed);
    k.p.clear(q.u, top, q.w, q.h);
    // The far wall, a crane that runs the whole length, and in every bay one machine with what it hangs on.
    k.p.box(REAR, q.u + 6, top + 8, q.w - 12, q.h - 8, s.back).box(REAR, q.u + 6, q.floor - 18, q.w - 12, 16, s.dado).box(REAR, q.u + 6, q.floor - 2, q.w - 12, 2, ink::IRON);
    k.p.box(REAR, q.u + 6, crown + 14, q.w - 12, 6, ink::MATTE).box(REAR, q.u + 6, crown + 14, q.w - 12, 1, ink::SCORED);
    for (int i = 0; i < n; ++i) bay_fit(k, P_(i), crown + 20, P_(i + 1) - P_(i), q.floor - crown - 20, q.use, i, hash(seed, i, 0, 119));
    const P body = s.era == Era::Masonry ? s.wall : s.era == Era::Civic ? ink::DRESS : s.wall;
    k.p.box(PLAY, q.u, top, q.w, crown - top, body);
    for (int i = 0; i <= n; ++i) {                                                                    // piers, heavier as they come down
        const int c = P_(i), t = q.thick;
        k.p.poly(PLAY, {{c - t / 2.0, top + 0.0}, {c - t / 2.0 + t, top + 0.0}, {c - t / 2.0 + t + 3, q.floor + 0.0}, {c - t / 2.0 - 3, q.floor + 0.0}}, body);
        k.p.box(PLAY, c - t / 2 - 5, q.floor - 9, t + 10, 9, s.plinth).box(PLAY, c - t / 2 - 3, top - 4, t + 6, 6, ink::DRESS);
        if (s.era == Era::Civic) for (int v = top + 6; v < q.floor - 12; v += 22) k.p.box(PLAY, c - t / 2, v, t, 1, ink::SOOT);
        if (q.footings) ground_line(k, c, q.floor + 8, 8);
    }
    for (int i = 0; i < n; ++i) {
        const int a = P_(i) - q.thick / 2 + q.thick, e = P_(i + 1) - q.thick / 2, w = e - a, y = crown, h = q.floor - y;
        const double roll = r.u(), m = (a + e) / 2.0;
        const int kind = r.in(0, 9), later_w = std::max(12, w * r.in(30, 60) / 100), later_h = std::max(16, h * r.in(25, 45) / 100);
        const uint64_t g = r.next();
        if (w < 12) { k.p.box(PLAY, a, y, w, h, body); continue; }
        // The head of the opening is structure and stays whatever fills it.
        const int rise = s.era == Era::Masonry ? std::min(w * 4 / 10, h / 2) : 0;
        if (s.era == Era::Masonry) for (int u = a; u < e; ++u) { const double v = (u + 0.5 - m) / (w / 2.0); const int d = R(rise * (1 - std::sqrt(std::max(0.0, 1 - v * v)))); k.p.box(PLAY, u, y, 1, d, body).box(PLAY, u, y + d, 1, 6, s.trim); }
        else if (s.era == Era::Civic) { k.p.box(PLAY, a - 4, y - 7, w + 8, 10, s.frame).box(PLAY, a - 4, y - 7, w + 8, 1, ink::SCORED).box(PLAY, a - 4, y + 2, w + 8, 1, ink::IRON); for (int u = a; u < e; u += 7) k.p.box(PLAY, u, y - 3, 1, 1, ink::SCORED); }
        else k.p.poly(PLAY, {{a + 0.0, y + 0.0}, {a + 16.0, y + 0.0}, {a + 0.0, y + 22.0}}, body).poly(PLAY, {{e + 0.0, y + 0.0}, {e - 16.0, y + 0.0}, {e + 0.0, y + 22.0}}, body);
        if (roll < q.open && i != q.through) continue;
        const Filling filling(k.c);                                                                   // the head is structure; what follows only closes the hole
        const auto infill = [&](P v) { k.p.box(PLAY, a, y, w, h, v); };
        if (i == q.through) { infill(s.era == Era::Concrete ? ink::SOOT : ink::PLATE); continue; }
        if (kind < 4) {                                                                               // closed in newer work, with a smaller hole for a smaller use
            infill(body == ink::KILN ? ink::RED : s.era == Era::Masonry ? (g % 3 == 0 ? ink::BLUE : ink::KILN) : g % 2 == 0 ? ink::BRICK : ink::KILN);
            const Covering covering(k.c);
            const int u = a + (w - later_w) / 2 + static_cast<int>(g % 9) - 4;
            if (g % 3 != 0) { k.p.box(PLAY, u - 4, q.floor - later_h - 5, later_w + 8, 5, ink::RUST); if (g % 3 == 1) window(k, PLAY, u, q.floor - later_h, later_w, later_h * 6 / 10, ink::PANE); else k.p.box(PLAY, u, q.floor - later_h, later_w, later_h, ink::MATTE).box(PLAY, u, q.floor - 5, later_w, 5, ink::HAZARD); }
        } else if (kind < 7) { infill(ink::CORR); sheeting(k, a, y + rise + 7, w, h - rise - 7, sheets(g), g, 0.08); }
        else { infill(ink::PANE); const Covering covering(k.c); for (int u = a + 8; u < e; u += 9) k.p.box(PLAY, u, y + rise, 1, h - rise, ink::IRON); for (int v = y + rise + 10; v < q.floor; v += 11) k.p.box(PLAY, a, v, w, 1, ink::IRON); for (int j = 0; j < w * h / 420; ++j) { const auto z = hash(g, j, 0, 127); const int u = a + static_cast<int>(z % static_cast<uint64_t>(w)) / 9 * 9, v = y + rise + 11 * static_cast<int>(z >> 20 & 7U); if (v + 10 < q.floor) k.p.box(PLAY, u, v, std::min(8, e - u), 9, z % 5 == 0 ? ink::AMBER : z % 2 == 0 ? ink::SOOT : ink::RUST); } }
    }
    // The band over the openings remembers: pockets of a floor that is gone, the roof line of a neighbour, ties, a number.
    if (crown - top > 22) {
        const int p0 = q.u + r.in(10, std::max(11, q.w / 2)), len = r.in(60, 140);
        if (r.chance(0.7)) for (int u = p0; u < std::min(p0 + len, q.u + q.w - 12); u += 12) k.p.box(PLAY, u, top + 12, 5, 6, ink::SOOT).box(PLAY, u, top + 12, 5, 1, ink::RUST);
        if (s.era == Era::Masonry) for (int i = 0; i < n; ++i) { const int c = P_(i) + (P_(i + 1) - P_(i)) / 2; k.p.line(PLAY, c - 6, top + 9, c + 6, top + 21, 2, ink::IRON).line(PLAY, c + 6, top + 9, c - 6, top + 21, 2, ink::IRON); }
    }
    k.p.runs(PLAY, q.u, top, q.w, q.h * 3 / 4, {body}, sooted(body) != 0 ? sooted(body) : ink::SOOT, 0.25 + k.wear() * 0.6, seed);
    if (r.chance(0.6) && q.h > 90) { const int c = P_(std::min(n, 1)); stencil(k, c - 14, top + 8, static_cast<int>(seed % 90) + 7, 3, ink::BONE, seed); }
    k.p.box(PLAY, q.u - 4, top - 5, q.w + 8, 6, s.cap).box(PLAY, q.u - 6, q.floor, q.w + 12, 9, s.slab).box(PLAY, q.u, q.floor, q.w, 2, s.lip);
}

// A floor below the floor, for what is wet, loud or in the way. Its piers stand under the piers above, so the load goes straight on.
void undercroft(const Kit& k, const Hold& q, int deep, Room use, uint64_t seed) {
    const auto& s = k.s;
    const int y = q.floor + 9, f = y + deep, e = q.u + q.w;
    if (!k.sees(q.u - 150, y - 10, q.w + 300, kDepth)) return;
    Rng r(seed);
    k.p.box(PLAY, q.u - 4, y, q.w + 8, deep + 9, s.hold).clear(q.u + 7, y, q.w - 14, deep);
    room(k, q.u + 7, y, q.w - 14, deep, use, r.next(), nullptr);
    for (std::size_t i = 0; i < q.pier.size(); ++i) {
        const int c = q.pier[i];
        if (i > 0 && i + 1 < q.pier.size()) k.p.box(PLAY, c - q.thick / 2, y, q.thick, deep, s.hold).box(PLAY, c - q.thick / 2 - 3, f - 7, q.thick + 6, 7, s.plinth);
        ground_line(k, i == 0 ? q.u + 4 : i + 1 == q.pier.size() ? e - 4 : c, f + 8, 8);
    }
    k.p.box(PLAY, q.u - 4, f, q.w + 8, 9, s.slab).box(PLAY, q.u + 7, f, q.w - 14, 2, s.lip).stain(PLAY, q.u - 4, y, q.w + 8, deep, {s.hold}, weeded(s.hold) != 0 ? weeded(s.hold) : ink::SOOT, 0.2 + k.wear() * 0.2, seed, 9, 11);
}

// ---- the cage
enum class Load : std::uint8_t { Open, Room, Boiler, Vessel, Bunker };
struct Cage {
    std::vector<int> col, deck, tall;                   // column centres; levels from its floor up; storeys of each bay
    int thick = 9;
    bool footings = false;
    double clad = 0.5, heavy = 0.5;                     // share under sheet; how readily two storeys become one for plant
    int jetty = 0;                                      // how far its top runs out past an end: negative left, positive right
    Room use = Room::Work;
    P steel = 0;
};
int cage_top(const Cage& q, int bay) { return q.deck[static_cast<std::size_t>(q.tall[static_cast<std::size_t>(bay)])]; }
int cage_peak(const Cage& q) { int y = q.deck.front(); for (std::size_t i = 0; i < q.tall.size(); ++i) y = std::min(y, cage_top(q, static_cast<int>(i))); return y; }
void hung_boiler(const Kit& k, int u, int y, int w, int h) {                                           // hangs from its top steel, free to grow downwards when hot
    const int b = std::min(w - 12, 74), a = u + (w - b) / 2, f = y + h, body = h - 52;
    for (const int e : {4, b / 3, b * 2 / 3, b - 6}) k.p.box(REAR, a + e, y, 2, 14, ink::SCORED);
    k.p.arc(REAR, a + b / 2.0, y + 18, b / 2.0 - 4, 8, 0, ink::BARE).box(REAR, a, y + 26, b, body, ink::ZINC).box(REAR, a, y + 26, 3, body, ink::SCORED).box(REAR, a + b - 6, y + 26, 6, body, ink::SOOT);
    for (int v = y + 34; v < y + 20 + body; v += 15) k.p.box(REAR, a - 1, v, b + 2, 2, ink::IRON);
    for (int e = 9; e < b - 9; e += 5) k.p.box(REAR, a + e, y + 29, 1, body / 3, ink::RUST);
    const int fire = y + 26 + body - 20;
    k.p.box(REAR, a + 6, fire, b - 12, 13, ink::IRON); for (int e = 9; e < b - 14; e += 13) k.p.box(REAR, a + e, fire + 3, 8, 7, ink::LAMP);
    k.p.poly(REAR, {{a + 0.0, y + 26.0 + body}, {a + b + 0.0, y + 26.0 + body}, {a + b * 0.62, f - 9.0}, {a + b * 0.38, f - 9.0}}, ink::RUST).box(REAR, a + b / 3, f - 9, b / 3, 7, ink::MATTE);
}
void vessel(const Kit& k, int u, int y, int w, int h, uint64_t seed) {                                   // a column that something rises through and drips down
    const int d = std::clamp(w * 5 / 10, 22, 52), a = u + (w - d) / 2, f = y + h;
    const P body = std::array<P, 4>{ink::BARE, ink::ZINC, ink::OXIDE, ink::MATTE}[seed % 4];
    k.p.box(REAR, a + 3, f - 14, d - 6, 12, ink::IRON).box(REAR, a, y + 20, d, h - 33, body).arc(REAR, a + d / 2.0, y + 20, d / 2.0, 11, 0, body, -1, 0).box(REAR, a + 2, y + 20, 3, h - 33, ink::EDGE).box(REAR, a + d - 7, y + 20, 7, h - 33, ink::SOOT);
    for (int v = y + 30; v < f - 20; v += 21) k.p.box(REAR, a - 1, v, d + 2, 2, ink::IRON);
    k.p.box(REAR, a + d / 2 - 3, y, 6, 12, ink::PIPE).box(REAR, a - 12, y + h / 2, d + 24, 3, ink::GRATE);
    rail(k, REAR, a - 12, y + h / 2, 12, 9); rail(k, REAR, a + d, y + h / 2, 12, 9); ladder(k, REAR, a - 10, y + h / 2, h / 2 - 2);
}
void cage(const Kit& k, const Cage& q, uint64_t seed) {
    const auto& s = k.s;
    const int n = static_cast<int>(q.col.size()) - 1;
    if (n < 1) return;
    Rng r(seed);
    const P steel = q.steel != 0 ? q.steel : s.frame;
    const auto C = [&](int i) { return q.col[static_cast<std::size_t>(i)]; };
    const auto D = [&](int j) { return q.deck[static_cast<std::size_t>(j)]; };
    struct Cell { int bay, low, high; Load load; bool clad; uint64_t seed; };
    std::vector<Cell> cells;
    for (int i = 0; i < n; ++i) for (int j = 0, t = q.tall[static_cast<std::size_t>(i)]; j < t;) {
        const int w = C(i + 1) - C(i);
        const double roll = r.u(), kind = r.u(), sheet = r.u();
        const int more = r.in(2, 3);
        const uint64_t h = r.next();
        int span = 1;
        Load load = roll < 0.24 ? Load::Open : Load::Room;
        if (w > 62 && t - j >= 2 && roll > 1 - q.heavy) { span = std::min(more, t - j); load = kind < 0.42 && D(j) - D(j + span) > 104 ? Load::Boiler : kind < 0.72 ? Load::Vessel : Load::Bunker; }
        cells.push_back({i, j, j + span, load, sheet < q.clad && load != Load::Open, h});
        const int mid = (C(i) + C(i + 1)) / 2, top = D(j + span);
        if (load == Load::Boiler) { k.gives(Flow::Steam, mid + 20, top + 20); k.needs(Flow::Water, mid - 24, top + 24); }
        else if (load == Load::Vessel) { k.needs(Flow::Steam, mid, top + 10); k.gives(Flow::Water, mid, D(j) - 14); }
        else if (load == Load::Room && h % 3 == 0) k.gives(Flow::Power, C(i) + 14, top + 13); else if (load == Load::Room) k.needs(Flow::Power, C(i + 1) - 14, top + 14);
        j += span;
    }
    const int peak = cage_peak(q);
    if (!k.sees(C(0) - 200, peak - 130, C(n) - C(0) + 400, kDepth)) return;
    // What each bay holds, against its back wall if it has one.
    for (const auto& e : cells) {
        const int a = C(e.bay) + q.thick / 2, w = C(e.bay + 1) - C(e.bay) - q.thick, y = D(e.high), h = D(e.low) - y;
        k.p.clear(a, y, w, h);
        if (e.load == Load::Room) room(k, a, y + 6, w, h - 6, e.seed % 3 == 0 ? Room::Switch : e.seed % 3 == 1 ? q.use : small_use(r), e.seed, nullptr);
        else if (e.load == Load::Open) { k.p.line(REAR, a, y + 6, a + w, y + h, 2, ink::IRON).line(REAR, a + w, y + 6, a, y + h, 2, ink::IRON); if (e.seed % 2 == 0) pipe_h(k, REAR, a, y + 12, w, 6, ink::BARE); }
        else {
            if (e.clad) k.p.box(REAR, a, y, w, h, s.back);
            if (e.load == Load::Boiler) hung_boiler(k, a, y + 6, w, h - 6); else if (e.load == Load::Vessel) vessel(k, a, y + 6, w, h - 6, e.seed);
            else {                                                                                    // a bunker full of coal: the heaviest thing in the building
                const double m = a + w / 2.0, neck = y + h * 0.62, foot = y + h * 0.86;
                const P fill = e.seed % 2 == 0 ? ink::COALROCK : ink::HEARTH;
                k.p.box(PLAY, a, y + 6, 4, R(neck) - y - 6, ink::PLATE).box(PLAY, a + w - 4, y + 6, 4, R(neck) - y - 6, ink::PLATE).box(PLAY, a + 4, y + 6 + h / 5, w - 8, R(neck) - y - 6 - h / 5, fill, Fill).box(REAR, a + 4, y + 6, w - 8, h / 5, ink::SOOT);
                k.p.poly(PLAY, {{a + 0.0, neck}, {a + w + 0.0, neck}, {m + 9, foot}, {m - 9, foot}}, ink::RUST).poly(PLAY, {{a + 6.0, neck - 1}, {a + w - 6.0, neck - 1}, {m + 5, foot - 3}, {m - 5, foot - 3}}, fill, Fill).box(PLAY, R(m) - 9, R(foot), 18, 4, ink::SIGNAL);
                k.p.line(REAR, a, y + h, m, foot, 2, ink::IRON).line(REAR, a + w, y + h, m, foot, 2, ink::IRON);
            }
        }
    }
    // Decks and beams, cut away only where plant hangs through them.
    for (int i = 0; i < n; ++i) for (int j = 0; j <= q.tall[static_cast<std::size_t>(i)]; ++j) {
        bool cut = false;
        for (const auto& e : cells) cut = cut || (e.bay == i && e.low < j && j < e.high);
        if (cut || (j == 0 && !q.footings)) continue;
        const int a = C(i), w = C(i + 1) - a, y = D(j);
        k.p.box(PLAY, a, y, w, 2, ink::GRATE).box(PLAY, a, y + 2, w, 4, steel).box(PLAY, a, y + 6, w, 1, ink::IRON);
        if (j > 0) k.p.line(PLAY, a + 3, y + 20, a + 17, y + 5, 3, steel).line(PLAY, a + w - 3, y + 20, a + w - 17, y + 5, 3, steel);
    }
    // Columns run unbroken from the highest thing they carry to whatever stands below.
    for (int i = 0; i <= n; ++i) {
        const int top = std::min(i > 0 ? cage_top(q, i - 1) : 1 << 20, i < n ? cage_top(q, i) : 1 << 20), c = C(i) - q.thick / 2;
        const int over = r.in(0, 5);
        k.p.box(PLAY, c, top - over, q.thick, D(0) - top + over, steel).box(PLAY, c, top - over, 2, D(0) - top + over, ink::SCORED).box(PLAY, c + q.thick - 2, top - over, 2, D(0) - top + over, ink::IRON);
        for (const int y : q.deck) if (y >= top && y < D(0)) k.p.box(PLAY, c - 3, y - 5, q.thick + 6, 14, steel).box(PLAY, c - 1, y - 2, 1, 1, ink::IRON).box(PLAY, c + q.thick, y - 2, 1, 1, ink::IRON).box(PLAY, c - 1, y + 5, 1, 1, ink::IRON).box(PLAY, c + q.thick, y + 5, 1, 1, ink::IRON);
        k.p.box(PLAY, c - 5, D(0) - 5, q.thick + 10, 5, ink::IRON);
        if (q.footings) ground_line(k, C(i), D(0) + 6, 8);
    }
    for (const auto& e : cells) if (e.clad) sheeting(k, C(e.bay) + q.thick / 2, D(e.high) + 7, C(e.bay + 1) - C(e.bay) - q.thick, D(e.low) - D(e.high) - 7, sheets(hash(seed, e.bay / 2, 0, 128)), e.seed, 0.06 + k.wear() * 0.14);
    for (const auto& e : cells) if (e.load == Load::Boiler) {                                          // smoke goes straight up through whatever was built since
        const int c = (C(e.bay) + C(e.bay + 1)) / 2 + 12, y = cage_top(q, e.bay), h = 44 + static_cast<int>(e.seed % 50);
        k.p.box(PLAY, c - 7, y - h, 14, h + 2, ink::RUST).box(PLAY, c - 7, y - h, 3, h, ink::SCORED).box(PLAY, c + 3, y - h, 4, h, ink::KILN).box(PLAY, c - 9, y - h - 3, 18, 5, ink::IRON).box(PLAY, c - 9, y - h / 2, 18, 3, ink::IRON);
        k.p.stain(PLAY, c - 7, y - h, 14, h / 2, {ink::RUST, ink::SCORED}, ink::KILN, 0.5, e.seed, 4, 16);
    }
    if (q.jetty != 0 && D(static_cast<int>(q.deck.size()) - 1) < D(0)) {
        // The top runs out past its last column to where a hook is wanted. One raking strut takes that load back into the frame.
        const int side = q.jetty > 0 ? 1 : -1, i = side > 0 ? n - 1 : 0, c = side > 0 ? C(n) : C(0), out = std::abs(q.jetty), t = q.tall[static_cast<std::size_t>(i)];
        if (t >= 1) {
            const int y = D(t), low = D(std::max(0, t - 2)) - 4, end = c + side * out;
            k.p.box(PLAY, std::min(c, end), y, out, 2, ink::GRATE).box(PLAY, std::min(c, end), y + 2, out, 7, steel).box(PLAY, std::min(c, end), y + 9, out, 1, ink::IRON);
            k.p.line(PLAY, end - side * 8, y + 8, c, low, 7, steel).line(PLAY, end - side * 8, y + 6, c, low - 2, 1, ink::SCORED).line(PLAY, c + side * out / 2, y + 8, c + side * out * 0.45, y + 8 + (low - y - 8) * 0.45, 3, steel);
            k.p.box(REAR, end - side * 14 - 8, y + 11, 16, 7, ink::SIGNAL).box(REAR, end - side * 14, y + 18, 1, 74, ink::IRON).box(REAR, end - side * 14 - 3, y + 92, 7, 6, ink::SIGNAL);
            rail(k, REAR, std::min(c, end), y, out, 10);
        }
    }
}

// ---- cranes large enough to be the place
// Two legs, one girder, and a year's work hanging under it.
void goliath(const Kit& k, int ua, int ya, int ub, int yb, int clear, int deep, int stance, bool load, uint64_t seed) {
    const int y = std::min(ya, yb) - clear, u0 = ua - 46, u1 = ub + 46;
    Rng r(seed);
    const P steel = r.pick(std::array<P, 4>{ink::OXIDE, ink::PAINT, ink::RUST, ink::SIGNAL}), web = ink::IRON;
    const int hook = r.in(35, 65);
    const int cu = ua + (ub - ua) * hook / 100, drop = clear * r.in(30, 52) / 100, lw = r.in(56, 90), lh = r.in(30, 46);
    k.mounts(u0, y, u1 - u0, deep);
    if (!k.sees(u0 - 60, y - 90, u1 - u0 + 120, kDepth)) return;
    for (const auto& [c, f, open] : {std::tuple{ua, ya, stance + 0.0}, std::tuple{ub, yb, std::min(26.0, stance + 0.0)}}) {                // one stiff leg, one that gives
        k.p.line(PLAY, c - open / 2, f - 8, c - std::min(9.0, open / 2), y + deep, 7, steel).line(PLAY, c + open / 2, f - 8, c + std::min(9.0, open / 2), y + deep, 7, steel);
        for (int i = 1; i < 5; ++i) { const double t = i / 5.0, v = mixd(y + deep, f - 8, t), w = mixd(9, open / 2, t); k.p.box(PLAY, R(c - w), R(v), R(2 * w), 4, steel); if (i < 4) { const double t2 = (i + 1) / 5.0; k.p.line(REAR, c - w, v, c + mixd(9, open / 2, t2), mixd(y + deep, f - 8, t2), 2, web); } }
        const int shoe = std::min(24, 8 + stance / 2);
        k.p.box(PLAY, R(c - open / 2) - shoe / 2, f - 10, shoe, 11, ink::HAZARD).box(PLAY, R(c + open / 2) - shoe / 2, f - 10, shoe, 11, ink::HAZARD);
        if (stance > 30) for (const double e : {c - open / 2, c + open / 2}) ground_line(k, R(e), f + 1, 7);
    }
    truss(k, PLAY, u0, y, u1 - u0, deep, 34, steel, steel);
    k.p.box(PLAY, u0, y, u1 - u0, 5, steel).box(PLAY, u0, y + deep - 5, u1 - u0, 6, steel).box(PLAY, u0, y, u1 - u0, 1, ink::SCORED).box(PLAY, u0, y + deep, u1 - u0, 1, ink::IRON);
    rail(k, REAR, u0, y, u1 - u0, 10);
    stencil(k, u0 + 16, y + 7, static_cast<int>(seed % 80) + 11, 4, ink::BONE, seed);
    // The load: a section of whatever is being built or broken, on wire that carries it.
    if (!load) return;
    k.p.box(PLAY, cu - 20, y + deep + 1, 40, 9, ink::SIGNAL).box(PLAY, cu - 20, y + deep + 8, 40, 2, ink::IRON);
    for (const int e : {-13, 12}) k.p.box(PLAY, cu + e, y + deep + 10, 2, drop, ink::SCORED);
    const int ly = y + deep + 10 + drop;
    k.p.box(PLAY, cu - 18, ly, 36, 6, ink::SIGNAL).line(PLAY, cu - 14, ly + 5, cu - lw / 2 + 4, ly + 21, 3, ink::SCORED).line(PLAY, cu + 14, ly + 5, cu + lw / 2 - 4, ly + 21, 3, ink::SCORED);
    k.p.box(PLAY, cu - lw / 2, ly + 19, lw, 4, ink::PLATE).box(PLAY, cu - lw / 2, ly + 23, 5, lh, ink::OXIDE).box(PLAY, cu + lw / 2 - 5, ly + 23, 5, lh - 9, ink::OXIDE).box(PLAY, cu - lw / 2 + 5, ly + 23 + lh / 2, lw - 10, 3, ink::PLATE).box(REAR, cu - lw / 2 + 5, ly + 23, lw - 10, lh - 9, ink::MATTE);
    for (int e = 14; e < lw - 8; e += 14) k.p.box(REAR, cu - lw / 2 + e, ly + 23, 2, lh - 9, ink::IRON);
}
// A fixed tower with one long arm, and landings between its legs.
void titan(const Kit& k, int u, int y, int h, int reach, int dir, const std::array<int, 3>& level, uint64_t seed) {
    Rng r(seed);
    const P steel = r.pick(std::array<P, 4>{ink::PAINT, ink::OXIDE, ink::RUST, ink::NAVY});
    const int w = 64, top = y - h, back = reach * 4 / 10, tip = u + dir * reach, tail = u - dir * back;
    k.mounts(u - w / 2, top, w, h);
    if (!k.sees(std::min(tip, tail) - 40, top - 90, reach + back + 80, kDepth)) return;
    lattice(k, PLAY, u, y - 4, w, u, top, w - 14, 5, steel, steel, 7);
    for (const int e : {-w / 2, w / 2}) { k.p.box(PLAY, u + e - 9, y - 9, 18, 9, k.s.plinth); ground_line(k, u + e, y, 8); }
    for (const int v : level) k.p.box(PLAY, u - w / 2 + 2, v, w - 4, 2, ink::GRATE).box(PLAY, u - w / 2 + 2, v + 2, w - 4, 4, steel);
    ladder(k, REAR, u - 4, top, h);
    k.p.box(PLAY, u - 34, top - 6, 68, 8, ink::IRON).box(PLAY, u - 30, top - 10, 60, 5, steel);
    // The arm is deepest over the tower and thins to its tip; the ballast behind keeps it level.
    k.p.box(PLAY, std::min(tip, tail), top - 14, reach + back, 5, steel).box(PLAY, std::min(tip, tail), top - 14, reach + back, 1, ink::SCORED);
    k.p.line(PLAY, u, top - 62, tip, top - 24, 4, steel).line(PLAY, u, top - 62, tail, top - 34, 4, steel).box(PLAY, u - 4, top - 62, 8, 50, steel);
    const int n = reach / 34;
    for (int i = 1; i <= n; ++i) { const double t = static_cast<double>(i) / n, a = u + dir * reach * t, v = mixd(top - 62, top - 24, t), a0 = u + dir * reach * (t - 1.0 / n); k.p.line(PLAY, a0, top - 12, a, v, 2, steel).line(PLAY, a, top - 12, a, v, 2, steel); }
    k.p.line(PLAY, tail, top - 12, tail, top - 34, 3, steel).line(PLAY, u, top - 12, tail, top - 34, 2, steel).box(PLAY, tail - 16, top - 9, 32, 30, ink::CONC).box(PLAY, tail - 16, top - 9, 32, 2, ink::HAZARD);
    const int cu = u + dir * reach * r.in(45, 85) / 100, drop = r.in(80, 170);
    k.p.box(PLAY, cu - 12, top - 9, 24, 7, ink::SIGNAL).box(REAR, cu - 5, top - 2, 1, drop, ink::SCORED).box(REAR, cu + 5, top - 2, 1, drop, ink::SCORED).box(REAR, cu - 9, top - 2 + drop, 19, 8, ink::SIGNAL).ring(REAR, cu, top + 13 + drop, 6, 2, ink::SCORED);
    k.p.box(REAR, tip, top - 40, 2, 26, ink::IRON).box(REAR, tip - 1, top - 43, 4, 3, ink::LRED);
}
// Something round and very large on legs or on the ground, and the rooms that lean on it.
void drum(const Kit& k, int u, int y, int w, int h, int legs, bool afloat, uint64_t seed) {        // afloat: on a block of its own, not on the ground
    Rng r(seed);
    const int top = y - h, low = y - legs;
    const P skin = k.s.era == Era::Concrete ? r.pick(std::array<P, 3>{ink::BOARD, ink::SOOT, ink::CONC}) : k.s.era == Era::Civic ? r.pick(std::array<P, 3>{ink::PAINT, ink::RUST, ink::PLATE}) : r.pick(std::array<P, 2>{ink::RUST, ink::KILN});
    k.mounts(u, top, w, h - legs);
    if (!k.sees(u - 40, top - 50, w + 80, kDepth)) return;
    if (legs > 0) {
        for (const int e : {4, w / 3, w * 2 / 3, w - 11}) { k.p.box(PLAY, u + e, low, 7, legs, k.s.frame).box(PLAY, u + e, low, 2, legs, ink::SCORED); if (!afloat) ground_line(k, u + e + 3, y, 7); }
        for (int v = low + 12; v < y - 24; v += 44) k.p.line(REAR, u + 6, v, u + w - 8, v + 34, 2, ink::IRON).line(REAR, u + w - 8, v, u + 6, v + 34, 2, ink::IRON);
    }
    // Hollow: a shell, and what it holds.
    k.p.box(PLAY, u, top, w, low - top, skin).clear(u + 7, top + 10, w - 14, low - top - 18).box(REAR, u + 7, top + 10, w - 14, low - top - 18, ink::MATTE);
    if (k.land.s.water > 0) k.p.box(PLAY, u + 7, top + 26, w - 14, low - top - 34, ink::WATER, Wet);
    if (seed % 5 < 3) { const Covering covering(k.c); k.p.box(PLAY, u + 7, top + 10, w - 14, low - top - 18, skin).box(PLAY, u + w - 19, top + 10, 12, low - top - 18, sooted(skin) != 0 ? sooted(skin) : ink::KILN); }
    else { const Covering covering(k.c); k.p.box(PLAY, u + 7, top + 10, w * 3 / 5, low - top - 18, skin).box(PLAY, u + w * 3 / 5 + 2, top + 10, 5, low - top - 18, sooted(skin) != 0 ? sooted(skin) : ink::KILN); }
    for (int v = top + 14; v < low - 6; v += 24) k.p.box(PLAY, u - 2, v, 9, 3, ink::IRON).box(PLAY, u + w - 7, v, 9, 3, ink::IRON).box(PLAY, u + 7, v, w * 3 / 5, 2, ink::IRON, Skin);
    k.p.runs(PLAY, u, top + 6, w, low - top - 6, {skin}, skin == ink::RUST ? ink::OXIDE : ink::RUST, 0.2 + k.wear() * 0.6, seed);
    k.p.arc(PLAY, u + w / 2.0, top + 2, w / 2.0 + 3, std::min(26.0, w * 0.2), 5, k.s.roof, -1, 0).box(PLAY, u - 4, low - 4, w + 8, 6, k.s.slab);
    if (legs == 0 && !afloat) for (int a = u + 6; a < u + w; a += std::max(24, w / 3 - 5)) ground_line(k, a, y + 1, 8);
    rail(k, REAR, u, top, w, 10);
    stencil(k, u + w / 7, top + 34, static_cast<int>(seed % 90) + 5, 5, ink::BONE, seed);
}
// A belt or a skip road carried over everything on trestles that stand wherever they were let.
void incline(const Kit& k, double x0, double y0, double x1, double y1, uint64_t seed) {
    if (!k.sees(R(std::min(x0, x1)) - 40, -kSky, R(std::abs(x1 - x0)) + 80, kDepth + kSky)) return;
    Rng r(seed);
    const P steel = r.pick(std::array<P, 3>{ink::RUST, ink::PAINT, ink::OXIDE});
    const double n = std::abs(x1 - x0);
    k.p.line(PLAY, x0, y0, x1, y1, 5, steel).line(PLAY, x0, y0 - 26, x1, y1 - 26, 4, steel).line(REAR, x0, y0 - 12, x1, y1 - 12, 22, ink::SOOT);
    for (double a = 0; a < n; a += 26) { const double t = a / n, u = std::min(1.0, (a + 26) / n); k.p.line(PLAY, mixd(x0, x1, t), mixd(y0, y1, t), mixd(x0, x1, u), mixd(y0, y1, u) - 26, 2, steel).line(PLAY, mixd(x0, x1, t), mixd(y0, y1, t), mixd(x0, x1, t), mixd(y0, y1, t) - 26, 2, steel); }
    for (double a = 6; a < n - 30; a += 31) { const double t = a / n; const bool gone = r.chance(0.3); const P v = r.chance(0.7) ? ink::CORR : ink::RUST; if (!gone) for (int e = 0; e < 27; ++e) { const double q = (a + e) / n; k.p.box(PLAY, R(mixd(x0, x1, q)), R(mixd(y0, y1, q)) - 22, 1, 13, v, Skin); } else k.p.box(REAR, R(mixd(x0, x1, t + 14 / n)) - 3, R(mixd(y0, y1, t + 14 / n)) - 20, 7, 2, k.s.lamp); }
}
void trestle(const Kit& k, int u, int top, int foot, P steel) {                                         // a bent under a belt: two raking legs and what ties them
    if (foot - top < 10) return;
    const double w = 10 + (foot - top) * 0.13;
    k.p.line(PLAY, u - w, foot, u - 4, top, 5, steel).line(PLAY, u + w, foot, u + 4, top, 5, steel);
    for (int v = top + 40; v < foot - 20; v += 46) { const double t = (v - top) / static_cast<double>(foot - top), a = mixd(4, w, t); k.p.box(PLAY, R(u - a), v, R(2 * a), 3, steel); }
    k.p.box(PLAY, u - R(w) - 7, foot - 4, 14, 8, k.s.plinth).box(PLAY, u + R(w) - 7, foot - 4, 14, 8, k.s.plinth);
}
// Legs in deep water, raked outwards and keyed into the bed, and the deck they carry.
void jacket(const Kit& k, int u, int w, int deck, int sea, int bed, const std::vector<int>& col, uint64_t seed) {
    if (!k.sees(u - 60, deck - 20, w + 120, kDepth)) return;
    const auto& s = k.s;
    const P steel = std::array<P, 4>{ink::SIGNAL, ink::OXIDE, ink::PAINT, ink::RUST}[seed % 4];
    const int n = static_cast<int>(col.size()) - 1;
    for (int i = 0; i <= n; ++i) {
        const double lean = (static_cast<double>(i) / n - 0.5) * 44;
        const int c = col[static_cast<std::size_t>(i)], f = std::max(k.rock(c + R(lean)) + 16, bed + 34);
        k.p.line(PLAY, c, deck + 12, c + lean, f, i == 0 || i == n ? 13 : 10, s.era == Era::Concrete ? s.slab : steel).line(PLAY, c - 3, deck + 12, c + lean - 3, f, 2, ink::SCORED);
        if (i < n) { const int e = col[static_cast<std::size_t>(i) + 1]; for (int v = 0; v < 2; ++v) { const int a = deck + 18 + v * 62; k.p.line(PLAY, c, a, e, a + 56, 4, steel).line(REAR, e, a, c, a + 56, 3, ink::IRON); } }
    }
    truss(k, PLAY, u, deck, w, 24, 23, steel, steel);
    k.p.box(PLAY, u - 4, deck - 4, w + 8, 6, ink::GRATE).box(PLAY, u - 4, deck + 1, w + 8, 4, steel).box(PLAY, u, deck + 21, w, 5, steel);
    rail(k, REAR, u - 4, deck - 4, w + 8, 10);
    (void)sea;
}
