// Assembly. A landform offers sockets; rules put modules on them; every module offers sockets of its own. Planning a module gives
// back how to draw it, so what was decided once is drawn the same whatever part of the land is being looked at.
using Draw = std::function<void(const Kit&)>;
enum Facing : int { Up, Down, Left, Right };
struct Socket {
    std::string role;
    std::vector<std::string> tags;                      // the rule and the module it came from, and whatever the maker adds
    int facing = Up, u0 = 0, y0 = 0, u1 = 0, y1 = 0;     // a level span, or an upright one for Left and Right
    int room = 0;                                       // clear height where there is a limit; 0 is the sky
    int back = 0;                                       // the ground behind its left end stands this much higher; in water, its depth
    std::vector<int> points;                            // what really bears, where that matters
    std::vector<std::pair<int, int>> free;
};
// How a landform offers a place to build. While drawing there is nobody to offer it to.
void offer(std::vector<Socket>* out, const char* role, int facing, int u0, int y0, int u1, int y1, std::vector<std::string> tags = {}, int room_ = 0, int back = 0) {
    if (out == nullptr || (facing < Left ? u1 - u0 < 16 : y1 - y0 < 16)) return;
    Socket s{role, std::move(tags), facing, u0, y0, u1, y1, room_, back, {}, {}};
    s.free = {facing < Left ? std::pair{u0, u1} : std::pair{y0, y1}};
    out->push_back(std::move(s));
}
struct Placed { std::string id, module, on; Draw draw; Style style; Part note; };
struct Overhead { double u0, y0, u1, y1; };
struct Assembly {
    const Kit& k;
    const Catalogue& c;
    std::vector<Socket> sockets;
    std::vector<Placed> parts;
    std::vector<Area> taken;
    std::vector<Overhead> above;
    int depth = 0;
};
bool lies(const Area& a, const Area& b) { return a.u < b.u + b.w && b.u < a.u + a.w && a.y < b.y + b.h && b.y < a.y + a.h; }
struct Placing {
    Assembly& a;
    const Kit& k;                                       // surveying: draws nothing
    const ModuleSpec& spec;
    const RuleSpec& rule;
    int u, y, w, room, back, side;                      // side: where what holds it is, -1 left, 1 right, 0 below or above
    std::string on;
    std::vector<int> points;
    int u2 = 0, y2 = 0;                                  // the other end of something that joins
    std::map<std::string, double> number;
    std::map<std::string, std::string> name;
    uint64_t seed;
    std::vector<std::string> tags;
    std::vector<Anchor> bearing, cover;
    std::vector<Socket> offers;
    int top = 0;                                        // set by the module: how high it reaches
    [[nodiscard]] double num(const char* n) const { return number.at(n); }
    [[nodiscard]] int in(const char* n) const { return R(number.at(n)); }
    [[nodiscard]] const std::string& word_of(const char* n) const { return name.at(n); }
    void offer(const char* role, int facing, int u0, int y0, int u1, int y1, std::vector<std::string> more = {}, int room_ = 0, int back_ = 0, std::vector<int> at = {}) {
        if (facing < Left ? u1 - u0 < 8 : y1 - y0 < 8) return;
        Socket s{role, tags, facing, u0, y0, u1, y1, room_, back_, std::move(at), {}};
        s.tags.insert(s.tags.end(), more.begin(), more.end());
        s.free = {facing < Left ? std::pair{u0, u1} : std::pair{y0, y1}};
        offers.push_back(std::move(s));
    }
    void bears(int bu, int by) { bearing.push_back({"bearing", bu, by}); }
    void covers(int cu, int cy) { cover.push_back({"cover", cu, cy}); }
    [[nodiscard]] int lid() const { return -k.land.s.sky; }             // the top of the sky
    // Lowest thing hanging over a stretch at this level; the lid where only the sky is.
    [[nodiscard]] int ceiling(int u0, int u1, int level) const {
        int low = room > 0 ? level - room : lid();
        for (const auto& o : a.above) for (const int c : {u0, (u0 + u1) / 2, u1}) if (c >= o.u0 && c <= o.u1) { const int v = R(mixd(o.y0, o.y1, o.u1 > o.u0 ? (c - o.u0) / (o.u1 - o.u0) : 0)); if (v < level - 6) low = std::max(low, v); }
        return low;
    }
    [[nodiscard]] bool clear(int cu, int cy, int cw, int ch) const {
        for (const auto& t : a.taken) if (lies({cu, cy, cw, ch}, t)) return false;
        for (const int c : {cu + 3, cu + cw / 2, cu + cw - 3}) if (k.finished(c) < cy + ch - 2) return false;
        return true;
    }
    void overhead(double u0, double y0, double u1, double y1) const { if (u0 > u1) { std::swap(u0, u1); std::swap(y0, y1); } a.above.push_back({u0, y0, u1, y1}); }
};
const std::map<std::string, Room>& room_names() {
    static const std::map<std::string, Room> n{{"pumps", Room::Pumps}, {"engine", Room::Engine}, {"boilers", Room::Boilers}, {"turbine", Room::Turbine}, {"switch", Room::Switch}, {"vats", Room::Vats}, {"store", Room::Store}, {"work", Room::Work}, {"pipes", Room::Pipes}, {"office", Room::Office}, {"forge", Room::Forge}, {"press", Room::Press}, {"archive", Room::Archive}, {"canteen", Room::Canteen}, {"loom", Room::Loom}};
    return n;
}
int use_of(const Placing& p) { const auto& n = p.word_of("use"); const auto at = room_names().find(n); return at == room_names().end() ? -1 : static_cast<int>(at->second); }        // -1: up to the module
double share_under_sheet(const Placing& p, const char* n, double low, double more) { const double v = p.num(n); return v < 0 ? low + more * p.k.land.s.cladding : v; }

// ---- the modules, each as a planner. What it returns draws what it decided.
Draw make_hold(Placing& p) {
    Rng r(p.seed);
    const int use = use_of(p), top_limit = p.ceiling(p.u, p.u + p.w, p.y);
    int h = p.in("height");
    if (top_limit > p.lid()) h = std::min(h, p.y - top_limit - 10);
    h = std::min(h, p.y - p.lid() - 60);
    if (h < 46) return {};
    Hold q = hold_of(p.u, p.w, p.y, h, p.in("bay"), use < 0 ? great_use(r) : static_cast<Room>(use), r);
    const int cellar = p.in("cellar"), through = p.in("through");
    q.open = p.num("open") < 0 ? 0.55 - p.k.land.s.cladding * 0.45 : p.num("open");
    q.footings = cellar < 20 && p.on == "ground"; q.through = through;
    const uint64_t a = r.next(), b = r.next();
    const int top = hold_top(q);
    p.top = top;
    p.offer("pier", Up, q.u, top - 5, q.u + q.w, top - 5, {}, 0, 0, q.pier);
    p.offer("deck", Up, q.u + 4, top - 5, q.u + q.w - 4, top - 5);
    p.offer("face", Left, q.u, top + 6, q.u, p.y - 34); p.offer("face", Right, q.u + q.w, top + 6, q.u + q.w, p.y - 34);
    const int crown = top + std::max(16, q.h * 22 / 100);
    for (std::size_t i = 0; i + 1 < q.pier.size(); ++i) { const int l = q.pier[i] - q.thick / 2 + q.thick, e = q.pier[i + 1] - q.thick / 2; p.offer("opening", Up, l, p.y, e, p.y, {}, p.y - crown); p.covers((l + e) / 2, (crown + p.y) / 2); }
    for (const int c : q.pier) p.bears(c, p.y - 30);
    p.k.gives(Flow::Power, q.u + q.w / 2, top + 14);
    if (use == static_cast<int>(Room::Turbine)) p.k.needs(Flow::Water, q.pier.front() + q.thick, p.y - 30);
    return [q, a, b, cellar](const Kit& k) {
        if (cellar >= 20) undercroft(k, q, cellar, Room::Pumps, a);
        hold(k, q, b);
    };
}
Draw make_cage(Placing& p) {
    Rng r(p.seed);
    const double sky = p.k.land.s.skyline;
    std::vector<int> at = p.points;
    if (at.empty()) {
        const int e = p.u + p.w - 7;
        const double lo = p.num("bay") * 0.8, hi = p.num("bay") * 1.25;
        for (int u = p.u + 7; u <= e;) { at.push_back(u); u += R(r.range(lo, hi)); }
        if (e - at.back() > 34 || at.size() < 2) at.push_back(e); else at.back() = e;
    }
    const int storeys = std::max(1, R(p.num("storeys") * sky)), use = use_of(p);
    Cage q;
    for (const int c : at) if (q.col.empty() || c - q.col.back() > 44) q.col.push_back(c);
    if (q.col.size() < 2) return {};
    const int n = static_cast<int>(q.col.size()) - 1;
    q.deck.push_back(p.y);
    const double lo = p.num("storey") * 0.86, hi = p.num("storey") * 1.14;
    // Where the ground behind stands higher, one of the floors walks out on to it.
    const int step = p.back > 76 ? 2 : p.back > 34 ? 1 : 0;
    for (int i = 1; i <= storeys; ++i) { const int h = R(r.range(lo, hi)), next = i <= step && p.back < 150 ? p.y - p.back * i / step : q.deck.back() - h; if (next < p.lid() + 66) break; q.deck.push_back(next); }
    const int most = static_cast<int>(q.deck.size()) - 1, high = n > 1 ? r.in(0, n - 1) : 0;
    const auto& outline = p.word_of("outline");
    for (int i = 0; i < n; ++i) {
        const double roll = r.u(), pop = r.u();
        const int away = outline == "steps" ? i : std::abs(i - high), less = outline == "level" ? 0 : away * (roll < 0.6 ? 1 : 2) - (pop < 0.2 ? 1 : 0);
        int t = std::clamp(most - std::max(0, less), 1, std::max(1, most));
        const int limit = p.ceiling(q.col[static_cast<std::size_t>(i)] - 8, q.col[static_cast<std::size_t>(i) + 1] + 8, p.y);
        while (t > 0 && (t > most || q.deck[static_cast<std::size_t>(t)] - 44 < limit)) --t;
        q.tall.push_back(t);
    }
    if (*std::max_element(q.tall.begin(), q.tall.end()) == 0) return {};
    q.footings = p.on == "ground"; q.clad = share_under_sheet(p, "clad", 0.32, 0.5); q.heavy = p.num("plant"); q.use = use < 0 ? Room::Work : static_cast<Room>(use);
    q.jetty = p.in("jetty");
    if (std::abs(q.jetty) < 24) q.jetty = 0;
    else {                                              // it runs out only into empty air
        const int i = q.jetty > 0 ? n - 1 : 0, t = q.tall[static_cast<std::size_t>(i)], c = q.jetty > 0 ? q.col.back() : q.col.front();
        const int y1 = q.deck[static_cast<std::size_t>(std::max(0, t - 2))], y0 = q.deck[static_cast<std::size_t>(t)] - 40;
        if (t < 1 || !p.clear(q.jetty > 0 ? c + 8 : c - 8 + q.jetty, y0, std::abs(q.jetty), y1 - y0 - 6)) q.jetty = 0;
        else { p.a.taken.push_back({q.jetty > 0 ? c : c + q.jetty, y0, std::abs(q.jetty), y1 - y0}); p.offer("under", Down, q.jetty > 0 ? c + 10 : c + q.jetty + 6, y0 + 50, q.jetty > 0 ? c + q.jetty * 6 / 10 : c - 10, y0 + 50, {"jetty"}, y1 - y0 - 50); }
    }
    p.top = cage_peak(q);
    for (int i = 0; i < n; ++i) if (q.tall[static_cast<std::size_t>(i)] > 0) p.offer("deck", Up, q.col[static_cast<std::size_t>(i)] + 8, cage_top(q, i), q.col[static_cast<std::size_t>(i) + 1] - 8, cage_top(q, i), {"roof", i > 0 && cage_top(q, i - 1) < cage_top(q, i) - 20 ? "nook" : i + 1 < n && cage_top(q, i + 1) < cage_top(q, i) - 20 ? "nook" : "crest"});
    p.offer("face", Left, q.col.front() - 5, cage_top(q, 0) + 8, q.col.front() - 5, p.y - 30); p.offer("face", Right, q.col.back() + 5, cage_top(q, n - 1) + 8, q.col.back() + 5, p.y - 30);
    for (std::size_t i = 0; i < q.col.size(); ++i) p.bears(q.col[i], p.y - 24);
    p.covers((q.col[0] + q.col[1]) / 2, p.y - 30);
    const uint64_t s = r.next();
    return [q, s](const Kit& k) { cage(k, q, s); };
}
Draw make_pod(Placing& p) {
    const int h = p.in("height"), use = use_of(p);
    const uint64_t seed = p.seed;
    int u = p.u, y = p.y, w = p.w, side = 0, reach = 0;
    Fix fix = Fix::Stand;
    if (p.side != 0) {                                  // on a face: brackets, and only where there is air under it
        side = p.side; w = p.in("out"); u = side < 0 ? p.u : p.u - w; reach = std::clamp(R(w * 0.55), 16, 46); fix = Fix::Bracket;
        if (!p.clear(u + (side < 0 ? 3 : 1), y - h - 4, w - 4, h + reach / 2)) return {};
        p.bears(side < 0 ? u + 10 : u + w - 10, y + reach * 6 / 10);
    } else if (p.on == "under") {
        reach = p.in("drop"); y = p.y + reach + h; fix = Fix::Hung;
        if ((p.room > 0 && reach + h + 8 > p.room) || !p.clear(u, p.y + 3, w, reach + h)) return {};
        p.bears(u + 5, p.y + reach / 2 + 1); p.bears(u + w - 6, p.y + reach / 2 + 1);
    } else if (p.on == "slope") {
        const int a = p.k.finished(u + 5), e = p.k.finished(u + w - 5);
        y = std::min(a, e) - p.in("lift");
        if (std::max(a, e) - y > 90) return {};
        p.bears(u + 5, (y + a) / 2 + 2); p.bears(u + w - 5, (y + e) / 2 + 2);
    }
    if (fix == Fix::Stand && p.ceiling(u, u + w, y) > y - h - 6) return {};
    p.top = y - h - 4;
    p.a.taken.push_back({u, y - h, w, h});
    p.offer("roof", Up, u + 3, y - h - 4, u + w - 3, y - h - 4);
    p.covers(u + w / 2, y - h / 2);
    const bool legs = p.on == "slope";
    return [=](const Kit& k) {
        if (legs) {
            const int a = k.finished(u + 5), e = k.finished(u + w - 5);
            for (const int c : {u + 5, u + w - 5}) { const int f = k.finished(c); k.p.box(PLAY, c - 2, y, 4, f - y + 6, k.s.frame).box(PLAY, c - 7, f - 1, 14, 10, k.s.plinth); }
            k.p.line(PLAY, u + 5, y + 3, u + w - 5, std::max(y + 6, std::max(a, e) - 6), 2, k.s.frame);
        }
        pod(k, u, y, w, h, side, fix, reach, seed, use);
    };
}
Draw make_gantry(Placing& p) {
    const int deep = p.in("deep"), ua = p.u + 36, ub = p.u + p.w - 36;
    const int limit = p.ceiling(p.u, p.u + p.w, p.y), clear = std::min(p.in("clear"), p.y - std::max(limit, p.lid() + 60) - deep - 10);
    if (clear < 70 || ub - ua < 80) return {};
    const int y = p.y - clear, yb = p.y2 != 0 ? p.y2 : p.y, ya = p.y;
    const uint64_t s = p.seed;
    const bool load = unit(hash(s, 1)) < p.num("load");
    const int stance = p.in("stance");
    p.top = y;
    p.offer("deck", Up, ua - 40, y, ub + 40, y, {"girder"});
    p.offer("under", Down, ua + 40, y + deep, ub - 40, y + deep, {"girder"}, clear - deep - 60);
    p.a.taken.push_back({ua - 40, y, ub - ua + 80, deep});
    p.overhead(ua - 40, y + deep, ub + 40, y + deep);
    p.bears(ua, p.y - 40); p.bears(ub, yb - 40);
    return [=](const Kit& k) { goliath(k, ua, ya, ub, yb, clear, deep, stance, load, s); };
}
Draw make_tower_crane(Placing& p) {
    const int c = p.u + p.w / 2, h = std::min(p.in("height"), p.y - p.lid() - 110), reach = p.in("reach");
    if (h < 80 || std::abs(reach) < 40) return {};
    const uint64_t s = p.seed;
    const int y = p.y, top = y - h, dir = reach > 0 ? 1 : -1;
    const std::array<int, 3> level{y - h * 28 / 100, y - h * 52 / 100, y - h * 76 / 100};
    p.top = top - 62;
    for (const int v : level) p.offer("deck", Up, c - 24, v, c + 24, v, {"between"}, h / 5);
    p.offer("deck", Up, dir > 0 ? c - 60 : c + 12, top - 14, dir > 0 ? c - 12 : c + 60, top - 14, {"cab"});
    p.offer("face", Left, c - 34, top + 30, c - 34, y - 30); p.offer("face", Right, c + 34, top + 30, c + 34, y - 30);
    p.overhead(c + dir * 40, top - 6, c + reach, top - 6);
    p.a.taken.push_back({c - 34, top, 68, h}); p.a.taken.push_back({std::min(c, c + reach), top - 62, std::abs(reach), 56});
    p.bears(c - 32, y - 20); p.bears(c + 32, y - 20);
    return [=](const Kit& k) { titan(k, c, y, h, std::abs(reach), dir, level, s); };
}
Draw make_tank(Placing& p) {
    int h = p.in("height"), legs = p.in("legs");
    const int limit = p.ceiling(p.u, p.u + p.w, p.y), w = p.w, u = p.u, y = p.y, deep = p.on == "water" ? p.back : 0;
    h = std::min(h, p.y - std::max(limit, p.lid() + 56) - 14); legs = std::min(legs, h - 40);
    if (h < 40) return {};
    const uint64_t s = p.seed;
    p.top = y - h;
    p.offer("face", Left, u, y - h + 16, u, y - 30); p.offer("face", Right, u + w, y - h + 16, u + w, y - 30);
    p.offer("roof", Up, u + 8, y - h, u + w - 8, y - h);
    if (legs > 50) p.offer("under", Down, u + 4, y - legs + 3, u + w - 4, y - legs + 3, {}, legs - 8);
    if (legs > 0) for (const int e : {4, w / 3, w * 2 / 3, w - 11}) p.bears(u + e + 3, y - legs / 2); else p.bears(u + 3, y - 12);
    p.covers(u + w / 2, y - legs - (h - legs) / 2);
    return [=](const Kit& k) { if (deep > 0) k.p.box(PLAY, u - 8, y, w + 16, deep, k.s.slab); drum(k, u, y, w, h, std::max(0, legs), deep > 0, s); };
}
Draw make_jacket(Placing& p) {
    const int n = std::max(2, R(p.w / p.num("bay"))), deck = p.y - p.in("height"), sea = p.y, w = p.w, u = p.u;
    std::vector<int> col;
    for (int i = 0; i <= n; ++i) col.push_back(u + 14 + (w - 28) * i / n + (i == 0 || i == n ? 0 : static_cast<int>(hash(p.seed, i, 0, 3) % 25) - 12));
    const uint64_t s = p.seed;
    const int bed = p.y + std::max(40, p.back);
    p.top = deck - 4;
    p.offer("pier", Up, u, deck - 4, u + w, deck - 4, {}, 0, 0, col);
    p.offer("deck", Up, u, deck - 4, u + w, deck - 4);
    for (std::size_t i = 0; i + 1 < col.size(); ++i) p.offer("under", Down, col[i] + 12, deck + 26, col[i + 1] - 12, deck + 26, {}, sea - deck - 26);
    for (const int c : col) p.bears(c, sea - 16);
    return [=](const Kit& k) { jacket(k, u, w, deck, sea, bed, col, s); };
}
Draw make_ship(Placing& p) {
    const int depth = p.in("depth"), keel = p.on == "water" ? p.y + p.in("draught") : p.y, u = p.u, w = p.w;
    const uint64_t s = p.seed;
    const int bow = (s >> 9 & 1U) != 0U ? 1 : -1;
    const auto& n = p.word_of("type");
    const int type = n == "tramp" ? 0 : n == "liner" ? 1 : n == "tanker" ? 2 : n == "sail" ? 3 : static_cast<int>(s % 3);
    p.top = keel - depth; p.offer("deck", Up, u + 40, keel - depth, u + w - 50, keel - depth, {"ship"});
    return [=](const Kit& k) { ship(k, u, keel, w, depth, bow, type, s); };
}
Draw make_chimney(Placing& p) {
    const int c = p.u + p.w / 2, w = p.w, y = p.on == "slope" ? p.k.finished(c) + 2 : p.y, h = std::min(p.in("height"), y - p.lid() - 40);
    const uint64_t s = p.seed;
    if (h < 40 || p.ceiling(p.u, p.u + w, y) > p.lid()) return {};
    p.top = y - h; p.bears(c, y - 10); p.a.taken.push_back({p.u, y - h, w, h});
    return [=](const Kit& k) { chimney(k, c, y, h, w, s); };
}
Draw make_hopper(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = std::min(p.in("height"), y - std::max(p.ceiling(u, u + w, y), p.lid() + 50) - 10);
    if (h < 70) return {};
    const P fill = (p.seed & 1U) != 0U ? ink::HEARTH : ink::COALROCK;
    p.top = y - h; p.bears(u + 3, y - 20); p.bears(u + w - 4, y - 20); p.covers(u + w / 2, y - h + 30);
    return [=](const Kit& k) { bunker(k, u, y, w, h, fill); };
}
Draw make_silos(Placing& p) {
    const int u = p.u, y = p.y, w = p.w, h = std::min(p.in("height"), y - std::max(p.ceiling(u, u + w, y), p.lid() + 50) - 50), n = std::max(1, w / p.in("bin"));
    if (h < 60) return {};
    p.top = y - h - 36; p.offer("face", Left, u, y - h + 10, u, y - 30); p.offer("face", Right, u + w, y - h + 10, u + w, y - 30); p.offer("deck", Up, u + 4, y - h - 35, u + w - 4, y - h - 35, {"roof"});
    for (int i = 0; i < n; ++i) p.covers(u + w * i / n + w / n / 2, y - h / 3);
    p.bears(u + 2, y - 14);
    return [=](const Kit& k) {
        const auto& s = k.s;
        for (int j = 0; j < n; ++j) silo(k, u + w * j / n, y, w / n - 4, h, s.era == Era::Masonry ? s.wall : s.slab, ink::EARTH);
        k.p.box(PLAY, u - 2, y - h - 34, w, 5, s.roof).box(PLAY, u, y - h - 30, 4, 34, s.frame).box(PLAY, u + w - 8, y - h - 30, 4, 34, s.frame).box(REAR, u + 4, y - h - 29, w - 12, 22, s.back).box(REAR, u + 10, y - h - 22, w - 24, 7, ink::PANE);
    };
}
Draw make_headframe(Placing& p) {
    const int c = p.u + p.w / 2, y = p.y, h = std::min(p.in("height"), y - p.lid() - 84);
    if (h < 80) return {};
    p.top = y - h - 60; p.a.taken.push_back({p.u - 6, y - h, p.w + 12, h}); p.offer("face", Right, c + 26, y - h * 3 / 5, c + 26, y - 40, {"tower"});
    return [=](const Kit& k) { headframe(k, c, y, h, 1); };
}
Draw make_boxes(Placing& p) {
    const int u = p.u, y = p.y, w = p.w;
    int high = p.in("high");
    const int limit = p.ceiling(u, u + w, y);
    while (high > 0 && y - high * 25 < limit + 4) --high;
    if (high < 1) return {};
    const uint64_t s = p.seed;
    p.top = y - high * 25; p.offer("roof", Up, u + 2, p.top, u + w - 4, p.top);
    return [=](const Kit& k) {
        for (int j = 0; j < high; ++j) {
            const uint64_t g = hash(s, j, 0, 5);
            const int a = u + static_cast<int>(g >> 7 & 3U), v = y - (j + 1) * 25;
            const Sheets q = sheets(g);
            if (g % 9 == 0) { pod(k, a, v + 25, w - 6, 25, 0, Fix::Stand, 0, g, -1); continue; }
            k.p.box(PLAY, a, v, w - 6, 25, q.edge).box(PLAY, a + 2, v + 2, w - 10, 21, q.skin == ink::SILVER ? ink::OXIDE : q.skin).box(PLAY, a, v, w - 6, 1, ink::SCORED);
            for (int e = 6; e < w - 10; e += 6) k.p.box(PLAY, a + e, v + 3, 1, 19, q.edge);
        }
    };
}
Draw make_plant(Placing& p) {
    const auto& n = p.word_of("kind");
    const int kind = n == "fans" ? 0 : n == "tank" ? 1 : n == "mast" ? 2 : n == "crates" ? 3 : static_cast<int>(p.seed % 4), u = p.u, y = p.y;
    const uint64_t s = p.seed;
    if (p.ceiling(u, u + 32, y) > y - 50) return {};
    p.top = y - 40;
    return [=](const Kit& k) {
        if (kind == 0) { k.p.box(PLAY, u, y - 18, 30, 18, ink::ZINC).box(PLAY, u, y - 18, 30, 2, ink::SCORED); for (const int e : {8, 22}) k.p.disc(PLAY, u + e, y - 8, 6, ink::IRON).ring(PLAY, u + e, y - 8, 6, 1, ink::SCORED); k.needs(Flow::Power, u + 15, y - 4); }
        else if (kind == 1) { for (const int e : {2, 26}) k.p.box(PLAY, u + e, y - 16, 3, 16, k.s.frame); k.p.box(PLAY, u, y - 46, 32, 31, ink::RUST).box(PLAY, u, y - 46, 32, 2, ink::SCORED).box(PLAY, u, y - 36, 32, 1, ink::IRON).box(PLAY, u, y - 25, 32, 1, ink::IRON); k.gives(Flow::Water, u + 16, y - 14); }
        else if (kind == 2) k.p.box(REAR, u + 10, y - 62, 2, 62, ink::BARE).line(REAR, u + 11, y - 40, u + 2, y, 1, ink::IRON).line(REAR, u + 11, y - 40, u + 24, y, 1, ink::IRON).box(REAR, u + 4, y - 52, 15, 2, ink::BARE).box(REAR, u + 10, y - 64, 2, 2, ink::LRED);
        else crates(k, u, y, 34, s);
    };
}
Draw make_canopy(Placing& p) {                         // a sheet roof on short posts: what a deck gets when nobody needs it for more
    const int u = p.u, y = p.y, w = p.w, rise = p.in("rise");
    p.top = y - rise - 8;
    return [=](const Kit& k) { k.p.line(PLAY, u - 5, y - rise - 6, u + w + 5, y - rise + 6, 4, k.s.roof).box(PLAY, u + 1, y - rise - 5, 3, rise + 5, k.s.frame).box(PLAY, u + w - 4, y - rise + 4, 3, rise - 4, k.s.frame); if (w > 90) k.p.box(PLAY, u + w / 2, y - rise, 3, rise, k.s.frame); };
}
Draw make_vessel(Placing& p) {
    const int u = p.u, y = p.y, w = p.w, h = std::min(p.in("height"), y - std::max(p.ceiling(u, u + w, y), p.lid() + 50) - 10);
    const bool boiler = p.word_of("kind") == "boiler";
    if (h < 60 || (boiler && h < 96)) return {};
    const uint64_t s = p.seed;
    p.top = y - h; p.bears(u + 4, y - 16); p.bears(u + w - 5, y - 16);
    return [=](const Kit& k) {                         // the frame that holds it is real; what it holds is seen behind
        for (const int c : {u, u + w - 7}) k.p.box(PLAY, c, y - h, 7, h, k.s.frame).box(PLAY, c, y - h, 2, h, ink::SCORED).box(PLAY, c - 4, y - 6, 15, 6, k.s.plinth);
        k.p.box(PLAY, u, y - h, w, 6, k.s.frame).box(PLAY, u, y - h, w, 1, ink::SCORED);
        const int m = u + w / 2;
        if (boiler) { hung_boiler(k, u + 7, y - h + 6, w - 14, h - 6); k.gives(Flow::Steam, m, y - h + 20); k.needs(Flow::Water, m - 14, y - h + 24); } else { vessel(k, u + 7, y - h + 6, w - 14, h - 6, s); k.needs(Flow::Steam, m, y - h + 12); }
        if (y > k.rock(m) - 200 && std::abs(k.finished(m) - y) < 6) for (const int c : {u + 3, u + w - 4}) ground_line(k, c, y, 6);
    };
}
Draw make_house(Placing& p) {
    Rng r(p.seed);
    static const std::array<std::pair<const char*, Mass>, 8> masses{{{"slab", Mass::Slab}, {"steps", Mass::Steps}, {"podium", Mass::Podium}, {"court", Mass::Court}, {"stilts", Mass::Stilts}, {"bridge", Mass::Bridge}, {"row", Mass::Row}, {"nave", Mass::Nave}}};
    static const std::array<const char*, 11> roofs{"flat", "gable", "saw", "shed", "barrel", "lantern", "dome", "shells", "glass", "mansard", "bare"};
    Mass kind = Mass::Slab;
    for (const auto& [n, m] : masses) if (p.word_of("mass") == n) kind = m;
    if (p.w < 96 && kind != Mass::Row && kind != Mass::Slab) kind = Mass::Slab;
    int roof_ = -1;
    for (std::size_t i = 0; i < roofs.size(); ++i) if (p.word_of("roof") == roofs[i]) roof_ = static_cast<int>(i);
    const int use = use_of(p), height = p.in("storey"), limit = p.ceiling(p.u, p.u + p.w, p.y);
    const double sky = p.k.land.s.skyline;
    Brief b{};
    b.u = p.u; b.w = p.w; b.floor = p.y; b.storeys = std::max(1, p.in("storeys")); b.height = height; b.bay = p.in("bay"); b.cellars = p.on == "ground" ? p.in("cellars") : 0; b.footings = p.on == "ground";
    if (limit > p.lid()) while (b.storeys > 0 && p.y - R(b.storeys * sky) * height - 40 < limit) --b.storeys;
    if (b.storeys < 1) return {};
    const double clad = share_under_sheet(p, "clad", 0.05, r.range(0.7, 1.5));
    if (r.chance(0.5)) { b.clad_a = 0; b.clad_b = clamp01(clad); } else { b.clad_a = clamp01(1 - clad); b.clad_b = 1; }
    for (auto& m : b.rooms) m = use < 0 ? small_use(r) : static_cast<Room>(use);
    b.great = use < 0 ? great_use(r) : static_cast<Room>(use);
    const uint64_t s = r.next();
    const int top = p.y - std::max(1, R(b.storeys * sky)) * height;
    p.top = top - 20;
    p.offer("face", Left, p.u - 2, top + 10, p.u - 2, p.y - 34); p.offer("face", Right, p.u + p.w + 2, top + 10, p.u + p.w + 2, p.y - 34);
    if (roof_ == 0 && kind == Mass::Slab) p.offer("deck", Up, b.u + 8, top - 7, b.u + b.w - 8, top - 7, {"roof"});
    p.bears(p.u + 4, p.y - 20); p.bears(p.u + p.w - 5, p.y - 20); p.covers(p.u + p.w / 2, p.y - height / 2);
    return [=](const Kit& k) { Kit own(k); own.roof = roof_; mass(own, b, kind, s); };
}
Draw make_quay_crane(Placing& p) {
    const int c = p.u + p.w / 2, y = p.y, reach = p.in("reach"), dir = reach >= 0 ? 1 : -1;
    const uint64_t s = p.seed;
    p.top = y - 190;
    return [=](const Kit& k) { portal_crane(k, c, y, std::abs(reach), dir, s); };
}
Draw make_heap(Placing& p) { const int u = p.u, w = p.w, h = std::min(p.in("height"), w * 4 / 10); const uint64_t s = p.seed; p.top = p.y - h; return [=](const Kit& k) { heap(k, u, u + w, h, s, s % 3 == 0 ? ink::COALROCK : ink::HEARTH, s % 2 == 0 ? ink::RUST : ink::COBBLE); }; }
Draw make_wagons(Placing& p) { const int u = p.u, w = p.w, y = p.y; const uint64_t s = p.seed; p.top = y - 48; return [=](const Kit& k) { track(k, u, u + w, y); wagons(k, u + 8, u + w - 6, y, s); }; }
Draw make_pylon(Placing& p) { const int c = p.u + p.w / 2, y = p.on == "slope" ? p.k.finished(c) : p.y, h = p.in("height"); p.top = y - h; p.offer("top", Up, c - 8, y - h, c + 8, y - h); return [=](const Kit& k) { pylon(k, c, y, h); }; }
Draw make_lamp(Placing& p) { const int c = p.u + p.w / 2, y = p.y, h = p.in("height"); p.top = y - h; return [=](const Kit& k) { lamp_post(k, c, y, h); }; }
Draw make_scrub(Placing& p) {
    const int c = p.u + p.w / 2, h = p.in("height"), y = p.k.finished(c);
    if (!gentle(p.k.land, p.k.x(c))) return {};
    const bool dead = unit(hash(p.seed, 2)) < p.num("dead");
    const uint64_t s = p.seed;
    p.top = y - h;
    return [=](const Kit& k) {
        if (dead) k.p.line(REAR, c - 1, y + 3, c + 2, y - h * 0.8, 3, ink::CHAR).line(REAR, c + 1, y - h * 0.4, c + 11, y - h * 0.86, 2, ink::CHAR).line(REAR, c + 1, y - h * 0.55, c - 7, y - h * 0.9, 1, ink::CHAR);
        else tree(k.c, REAR, k.x(c), y + 2, h * 8 / 10, h, s, ink::CHAR, ink::MOSSD, s % 5 == 0 ? ink::MOSSF : ink::MOSS);
    };
}
Draw make_margin(Placing& p) {                         // field walls, a hut, scrap, a main on stools: the seam between land and works
    const int a = p.u, e = p.u + p.w, h = p.in("height");
    const uint64_t s = p.seed;
    return [=](const Kit& k) { fringe(k, a, e, s, h / 2, h); };
}
Draw make_infill(Placing& p) {
    const auto& n = p.word_of("kind");
    const uint64_t s = p.seed;
    const int kind = n == "brick" ? 0 : n == "sheet" ? 1 : n == "glass" ? 2 : n == "shutter" ? 3 : static_cast<int>(s % 4), u = p.u, w = p.w, y = p.y, h = p.room > 0 ? p.room : 60;
    p.top = y - h; p.covers(u + w / 2, y - h / 2);
    return [=](const Kit& k) {
        const Filling filling(k.c);
        if (kind == 1) { sheeting(k, u, y - h, w, h + 2, sheets(s), s, 0.08); return; }
        const Covering covering(k.c);
        if (kind == 0) k.p.box(PLAY, u, y - h, w, h, k.s.wall == ink::KILN ? ink::RED : ink::KILN);
        else if (kind == 2) window(k, PLAY, u + 2, y - h + 3, w - 4, h - 5, ink::PANE);
        else { k.p.box(PLAY, u, y - h, w, h, ink::MATTE).box(PLAY, u, y - 6, w, 6, ink::HAZARD); for (int v = y - h + 4; v < y - 6; v += 5) k.p.box(PLAY, u, v, w, 1, ink::IRON); }
    };
}
// Things that run from one place to another. Their ends stand where the sockets are; between them they pass over.
Draw make_skipway(Placing& p) {
    const int lift = p.in("clear");
    double x0 = p.u, y0 = p.y - lift, x1 = p.u2, y1 = p.y2 - p.in("clear_to");
    if (x0 > x1) { std::swap(x0, x1); std::swap(y0, y1); }
    if (x1 - x0 < 60) return {};
    const uint64_t s = p.seed;
    p.overhead(x0, y0 + 10, x1, y1 + 10);
    p.top = R(std::min(y0, y1));
    std::vector<int> at;
    for (double v = 18; v < x1 - x0; v += 128) at.push_back(R(x0 + v));
    if (x1 - at.back() > 50) at.push_back(R(x1) - 12);
    for (const int c : at) p.bears(c, R(mixd(y0, y1, (c - x0) / (x1 - x0))) + 24);
    return [=](const Kit& k) {
        for (const int c : at) { const int v = R(mixd(y0, y1, (c - x0) / (x1 - x0))) + 4, f = k.finished(c); trestle(k, c, v, std::min(f, v + 420), ink::RUST); }
        incline(k, x0, y0, x1, y1, s);
    };
}
Draw make_gangway(Placing& p) {
    int x0 = std::min(p.u, p.u2), x1 = std::max(p.u, p.u2);
    const int y0 = p.u < p.u2 ? p.y : p.y2, y1 = p.u < p.u2 ? p.y2 : p.y;
    if (x1 - x0 < 16 || std::abs(y1 - y0) > (x1 - x0)) return {};
    if (std::abs(y1 - y0) < 7) { p.offer("deck", Up, x0 + 10, y0, x1 - 10, y0, {"way"}); p.offer("under", Down, x0 + 10, y0 + 17, x1 - 10, y0 + 17, {"way"}, 60); }
    p.top = std::min(y0, y1) - 10; p.overhead(x0, y0 + 18, x1, y1 + 18); p.bears(x0 + 6, y0 + 8); p.bears(x1 - 6, y1 + 8);
    return [=](const Kit& k) {
        if (std::abs(y1 - y0) < 7) { truss(k, PLAY, x0 - 6, y0, x1 - x0 + 12, 17, 21, k.s.frame, k.s.frame); rail(k, REAR, x0 - 6, y0, x1 - x0 + 12); return; }
        k.p.line(PLAY, x0 - 6, y0 + 2, x1 + 6, y1 + 2, 5, k.s.frame).line(REAR, x0 - 6, y0 - 9, x1 + 6, y1 - 9, 1, k.s.accent);
        for (int u = x0; u < x1; u += 9) k.p.box(REAR, u, R(mixd(y0, y1, static_cast<double>(u - x0) / (x1 - x0))) - 9, 1, 10, k.s.accent);
    };
}
Draw make_line(Placing& p) {
    const int lift = p.in("clear"), n = p.in("wires"), x0 = p.u, y0 = p.y - (p.on == "top" ? 0 : lift), x1 = p.u2, y1 = p.y2 - (p.rule.to == "top" ? 0 : lift);
    p.top = std::min(y0, y1);
    if (p.on == "top" && p.rule.to == "top") return [=](const Kit& k) { wires(k, x0, y0, x1, y1); };      // from pylon to pylon, on their arms
    return [=](const Kit& k) { for (int i = 0; i < n; ++i) sag(k, REAR, x0 - 16 + i * 16, y0 + 8 + i * 7, x1 - 16 + i * 16, y1 + 8 + i * 7, 14 + std::abs(x1 - x0) * 0.05, ink::IRON); };
}
Draw make_gen(Placing& p) {
    const int u = p.u, y = p.y, w = p.w, h = std::min(p.in("height"), std::max(16, p.on == "under" ? p.room - 4 : p.y - std::max(p.ceiling(u, u + w, y), p.lid() + 40) - 6)), y0 = p.on == "under" ? y : y - h;
    std::map<std::string, double> values;
    for (const char* n : {"1", "2", "3"}) if (const auto& key = p.word_of((std::string("n") + n).c_str()); key != "-") values[key] = p.num((std::string("p") + n).c_str());
    if (!p.k.land.s.fills) throw std::invalid_argument("places: a `gen` part needs a host that knows GEN's modules");
    const CellFill cells = p.k.land.s.fills({p.word_of("name"), static_cast<std::uint32_t>(p.in("version")), w, h, values, p.seed, id_of(p.k.s.wall), id_of(p.k.s.frame), id_of(p.k.s.metal)});
    if (!cells) return {};
    p.top = y0; p.offer("deck", Up, u + 4, y0, u + w - 4, y0, {"roof"}); p.offer("face", Left, u, y0 + 8, u, y - 30); p.offer("face", Right, u + w, y0 + 8, u + w, y - 30);
    const bool grounded = p.on == "ground";
    return [=](const Kit& k) {
        k.c.each(PLAY, k.p.flip ? k.p.ox - u - w : k.p.ox + u, y0, w, h, [&](int x, int q, P& v, std::uint8_t& tag) {
            const auto id = cells(k.p.flip ? k.p.ox - 1 - x - u : x - k.p.ox - u, q - y0, id_of(v));
            if (id != 0) { v = id; tag = Built; }
        });
        if (grounded) for (int c = u + 8; c < u + w; c += 70) ground_line(k, c, y, 6);
    };
}
Draw make_stamp(Placing& p, const StampSpec& t) {
    const bool turned = p.k.p.flip && !t.mirror;                                                        // it may not be mirrored, so it is turned back
    int foot = t.h;
    for (const auto& j : t.joints) if (j.facing == Down && p.side == 0 && p.on != "under") foot = j.y1;
    const int u = p.side < 0 ? p.u : p.side > 0 ? p.u - t.w : p.u, y0 = p.on == "under" ? p.y : p.y - foot, w = t.w;
    if (y0 < p.lid() + 20) return {};
    p.top = y0; p.w = w;
    for (const auto& j : t.joints) {
        const int a = turned ? w - j.u1 : j.u0, e = turned ? w - j.u0 : j.u1, f = j.facing < Left || !turned ? j.facing : j.facing == Left ? Right : Left;
        p.offer(j.role.c_str(), f, u + a, y0 + j.y0, u + e, y0 + j.y1 - (f < Left ? 1 : 0), j.tags);
    }
    const StampSpec* cells = &t;
    return [=](const Kit& k) {
        k.c.each(PLAY, k.p.flip ? k.p.ox - u - w : k.p.ox + u, y0, w, cells->h, [&](int x, int q, P& v, std::uint8_t& tag) {
            const int a = k.p.flip ? k.p.ox - 1 - x - u : x - k.p.ox - u;
            const auto id = cells->cells[static_cast<std::size_t>(q - y0) * static_cast<std::size_t>(w) + static_cast<std::size_t>(turned ? w - 1 - a : a)];
            if (id != 0) { v = id; tag = Built; }
        });
    };
}
using Planner = Draw (*)(Placing&);
using Planners = std::map<std::string, Planner>;
const Planners& caldera_planners();                    // places with modules of their own keep them, their landform and their rules in one file
const Planners& shelter_planners();
const Planners& campus_planners();
Planner planner_of(const std::string& id) {
    static const std::map<std::string, Planner> all{{"hold", make_hold}, {"cage", make_cage}, {"pod", make_pod}, {"gantry", make_gantry}, {"tower-crane", make_tower_crane}, {"tank", make_tank}, {"jacket", make_jacket}, {"ship", make_ship},
        {"chimney", make_chimney}, {"hopper", make_hopper}, {"silos", make_silos}, {"headframe", make_headframe}, {"boxes", make_boxes}, {"plant", make_plant}, {"canopy", make_canopy}, {"vessel", make_vessel}, {"house", make_house}, {"quay-crane", make_quay_crane},
        {"heap", make_heap}, {"wagons", make_wagons}, {"pylon", make_pylon}, {"lamp", make_lamp}, {"scrub", make_scrub}, {"margin", make_margin}, {"infill", make_infill}, {"skipway", make_skipway}, {"gangway", make_gangway}, {"line", make_line}, {"gen", make_gen}};
    if (const auto at = all.find(id); at != all.end()) return at->second;
    for (const auto* more : {&caldera_planners(), &shelter_planners(), &campus_planners()}) if (const auto at = more->find(id); at != more->end()) return at->second;
    return nullptr;
}

// ---- rules
Style style_named(const Catalogue& c, const std::string& name, Family f, uint64_t seed) {
    const auto& spec = c.styles.at(name);
    Style s = style_of(f, static_cast<Era>(spec.base), seed);
    static const std::map<std::string, P Style::*> role{{"wall", &Style::wall}, {"plinth", &Style::plinth}, {"trim", &Style::trim}, {"cap", &Style::cap}, {"back", &Style::back}, {"dado", &Style::dado}, {"dim", &Style::dim}, {"slab", &Style::slab}, {"lip", &Style::lip}, {"frame", &Style::frame}, {"brace", &Style::brace},
        {"roof", &Style::roof}, {"ridge", &Style::ridge}, {"metal", &Style::metal}, {"accent", &Style::accent}, {"lamp", &Style::lamp}, {"hold", &Style::hold}, {"hold_cap", &Style::hold_cap}, {"panel", &Style::panel}};
    for (const auto& [n, p] : spec.paint) s.*role.at(n) = p;
    return s;
}
bool carries_any(const Socket& s, const std::vector<std::string>& wanted) { return std::any_of(wanted.begin(), wanted.end(), [&](const auto& t) { return std::find(s.tags.begin(), s.tags.end(), t) != s.tags.end(); }); }
bool holds(const RuleSpec& q, const Kit& k) {
    const auto& s = k.land.s;
    for (const auto& [n, v] : q.when) {
        if (n == "extent") continue;                    // of a socket, asked when one is chosen
        if (n == "era") { if ((static_cast<unsigned>(v.first) >> static_cast<unsigned>(k.site.era) & 1U) == 0U) return false; continue; }
        const double is = n == "rock" ? s.rock : n == "depth" ? s.depth : n == "skyline" ? s.skyline : n == "cladding" ? s.cladding : n == "mixing" ? s.mixing : n == "wear" ? s.wear : n == "water" ? s.water : n == "relief" ? s.relief : k.site.len();
        if (is < v.first || is > v.second) return false;
    }
    return true;
}
void book(std::vector<std::pair<int, int>>& free, int lo, int hi) {
    std::vector<std::pair<int, int>> left;
    for (const auto& [a, b] : free) { if (hi <= a || lo >= b) { left.emplace_back(a, b); continue; } if (lo > a) left.emplace_back(a, lo); if (hi < b) left.emplace_back(hi, b); }
    free = std::move(left);
}
void assemble(Assembly& a, const std::vector<RuleSpec>& rules, uint64_t seed, const std::vector<std::string>& scope);
// Puts one module on one socket, over [lo, hi) of it. Says how far up or along it really reaches, or 0 if it would not go.
int place(Assembly& a, const RuleSpec& q, std::size_t on, int lo, int hi, uint64_t seed, const std::vector<std::string>& scope, const Socket* to = nullptr) {
    constexpr std::size_t kMaxParts = 700;
    if (a.parts.size() >= kMaxParts) return 0;
    const ModuleSpec& m = *a.c.module(q.module);
    const Socket s = a.sockets[on];
    Placing p{a, a.k, m, q, s.facing < Left ? lo : s.u0, s.facing < Left ? s.y0 : hi, hi - lo, s.room, s.back, s.facing == Left ? 1 : s.facing == Right ? -1 : 0, s.role, {}, 0, 0, {}, {}, seed, {}, {}, {}, {}, 0};
    if (s.role == "span") p.y2 = s.y1;
    p.tags = scope;
    for (const auto& t : {q.id, q.module}) if (std::find(p.tags.begin(), p.tags.end(), t) == p.tags.end()) p.tags.push_back(t);
    Rng r(hash(seed, 0, 0, 301));
    for (const auto& spec : m.parameters) {
        const auto set = q.set.find(spec.name);
        const Setting& v = set != q.set.end() ? set->second : spec.standard;
        const double roll = r.u();
        if (spec.standard.text) p.name[spec.name] = set == q.set.end() ? v.names.front() : v.names[static_cast<std::size_t>(roll * static_cast<double>(v.names.size())) % v.names.size()];
        else p.number[spec.name] = mixd(v.lo, v.hi, roll);
    }
    if (!s.points.empty()) { for (const int c : s.points) if (c >= lo && c <= hi) p.points.push_back(c); }
    if (to != nullptr) { p.u2 = std::clamp((lo + hi) / 2, to->u0, to->u1); p.y2 = to->facing < Left ? to->y0 : (to->y0 + to->y1) / 2; p.u = std::clamp(p.u2, s.u0, s.u1); p.u2 = std::clamp(p.u, to->u0, to->u1); p.y = s.facing < Left ? s.y0 : std::clamp(p.y2, s.y0, s.y1); }
    p.top = p.y;
    const Kit& k = a.k;
    const std::size_t first = a.parts.size();
    int reach = p.w;
    if (const auto inner = a.c.assemblies.find(q.module); inner != a.c.assemblies.end()) {          // a module made of rules is planned on a site of its own
        if (a.depth >= 6) return 0;
        auto outer = std::move(a.sockets);
        Socket here = s;
        if (s.facing < Left) { here.u0 = lo; here.u1 = hi; } else { here.y0 = lo; here.y1 = hi; }
        here.free = {{lo, hi}};
        a.sockets = {here};
        ++a.depth;
        assemble(a, inner->second, hash(seed, 0, 0, 302), p.tags);
        --a.depth;
        auto made = std::move(a.sockets);
        a.sockets = std::move(outer);
        for (std::size_t i = 1; i < made.size(); ++i) a.sockets.push_back(std::move(made[i]));
        if (a.parts.size() == first) return 0;
    } else {
        Kit own(k);
        const uint64_t h = hash(seed, 0, 0, 303);
        own.s = q.style == "same" ? k.s : q.style == "later" ? k.in_era(h, 1.0).s : q.style == "mixed" ? k.in_era(h, 0.6).s : style_named(a.c, q.style, k.site.family, h);
        const auto stamp = a.c.stamps.find(q.module);
        Placing styled{p.a, own, p.spec, p.rule, p.u, p.y, p.w, p.room, p.back, p.side, p.on, p.points, p.u2, p.y2, p.number, p.name, p.seed, p.tags, {}, {}, {}, p.top};
        Draw draw = stamp != a.c.stamps.end() ? make_stamp(styled, stamp->second) : planner_of(q.module)(styled);
        if (!draw) return 0;
        Part note{q.id, q.module, s.role, std::min(styled.u, m.joins ? styled.u2 : styled.u), styled.top, m.joins ? std::abs(styled.u2 - styled.u) : styled.w, std::max(1, styled.y - styled.top), styled.bearing, styled.cover};
        draw(own);                                      // in survey this only asks what it needs
        for (const auto& [names, gives] : {std::pair{&q.needs, false}, std::pair{&q.gives, true}}) for (const auto& n : *names) for (std::size_t i = 0; i < a.c.services.size(); ++i) if (a.c.services[i].first == n) { const int cu = styled.u + styled.w / 2, cy = (styled.top + styled.y) / 2; if (gives) k.gives(static_cast<Flow>(i), cu, cy); else k.needs(static_cast<Flow>(i), cu, cy); }
        a.parts.push_back({q.id, q.module, s.role, std::move(draw), own.s, std::move(note)});
        if (!m.joins && s.facing == Up && q.module != "infill") a.taken.push_back({styled.u + 1, styled.top, std::max(1, styled.w - 2), std::max(1, styled.y - styled.top - 1)});
        for (auto& o : styled.offers) a.sockets.push_back(std::move(o));
        reach = styled.w;
    }
    if (to == nullptr) {                                 // whatever else could be put here now has to go beside it: a deck and the piers under it are one place
        const int gap = 2, l = p.points.empty() ? lo : p.points.front() - 6, h = p.points.empty() ? hi : p.points.back() + 6;
        for (std::size_t i = 0; i < a.sockets.size(); ++i) {
            auto& o = a.sockets[i];
            const bool same = s.facing < Left ? o.facing == s.facing && std::abs(o.y0 - s.y0) <= 9 : o.facing == s.facing && std::abs(o.u0 - s.u0) <= 9;
            if (same && std::find(o.tags.begin(), o.tags.end(), q.id) == o.tags.end()) book(o.free, l - gap, h + gap);
        }
    }
    return std::max(1, reach);
}
void assemble(Assembly& a, const std::vector<RuleSpec>& rules, uint64_t seed, const std::vector<std::string>& scope) {
    for (const auto& q : rules) {
        if (!holds(q, a.k)) continue;
        const ModuleSpec& m = *a.c.module(q.module);
        Rng r(hash(seed, static_cast<int64_t>(name_hash(q.id) >> 1U), 0, 304));                           // by name: adding a rule leaves the others as they were
        const auto extent = q.when.find("extent");
        const auto fits = [&](const Socket& s, const std::string& role, const std::vector<std::string>& of) {
            if (s.role != role || (!of.empty() && !carries_any(s, of)) || carries_any(s, q.without)) return false;
            const int e = s.facing < Left ? s.u1 - s.u0 : s.y1 - s.y0;
            return extent == q.when.end() || (e >= extent->second.first && e <= extent->second.second);
        };
        std::vector<std::size_t> on;
        for (std::size_t i = 0; i < a.sockets.size(); ++i) if (fits(a.sockets[i], q.on, q.of)) on.push_back(i);
        if (on.empty()) continue;
        const auto middle = [&](std::size_t i) { return a.sockets[i].u0 + a.sockets[i].u1; };
        const auto most = [&](std::size_t i) { int w = 0; for (const auto& [l, h] : a.sockets[i].free) w = std::max(w, h - l); return w; };
        const auto sorted = [&](auto less) { std::stable_sort(on.begin(), on.end(), less); };
        if (q.order == "first") sorted([&](auto x, auto y) { return middle(x) < middle(y); });
        else if (q.order == "last") sorted([&](auto x, auto y) { return middle(x) > middle(y); });
        else if (q.order == "widest") sorted([&](auto x, auto y) { return most(x) > most(y); });
        else if (q.order == "highest") sorted([&](auto x, auto y) { return a.sockets[x].y0 < a.sockets[y].y0; });
        else if (q.order == "lowest") sorted([&](auto x, auto y) { return a.sockets[x].y0 > a.sockets[y].y0; });
        const auto roll = [&](const Setting& v) { const double t = r.u(); return R(mixd(v.lo, v.hi, t)); };
        if (m.joins) {                                   // the nearest pair that will do, then the next
            const int n = std::max(1, roll(q.count));
            for (int i = 0; i < n && i < static_cast<int>(on.size()); ++i) {
                const bool yes = r.chance(q.chance);
                const uint64_t s = r.next();
                if (!yes) continue;
                const std::size_t from = on[static_cast<std::size_t>(i)];
                int best = -1, near = 1 << 28;
                for (std::size_t j = 0; j < a.sockets.size(); ++j) if (j != from && fits(a.sockets[j], q.to, q.to_of)) { const int gap = std::max({0, a.sockets[j].u0 - a.sockets[from].u1, a.sockets[from].u0 - a.sockets[j].u1}), d = gap + std::abs(a.sockets[j].y0 - a.sockets[from].y0) / 3; if (d < near) { near = d; best = static_cast<int>(j); } }
                if (best < 0) continue;
                const Socket other = a.sockets[static_cast<std::size_t>(best)], &here = a.sockets[from];
                const int lo = here.u1 <= other.u0 ? here.u1 : here.u0 >= other.u1 ? here.u0 : std::max(here.u0, other.u0);
                (void)place(a, q, from, lo, lo + 1, s, scope, &other);
            }
            continue;
        }
        const auto wanted = [&](int free) {
            const double t = r.u();
            const int w = q.share.hi > 0 ? R(free * mixd(q.share.lo, q.share.hi, t)) : q.width.hi > 0 ? R(mixd(q.width.lo, q.width.hi, t)) : R(mixd(m.width.lo, m.width.hi, t));
            return static_cast<int>(std::clamp(static_cast<double>(std::min(w, free)), std::min(m.narrow, static_cast<double>(free)), m.wide));
        };
        const auto gaps = [&](std::size_t i) { const int in = R(q.inset.lo); auto v = a.sockets[i].free; for (auto& [l, h] : v) { l += in; h -= in; } std::erase_if(v, [&](const auto& e) { return e.second - e.first < (a.sockets[i].facing < Left ? m.narrow : 24); }); return v; };
        if (q.on == "pier") {                            // a frame takes its columns from the piers: a run of them, or all
            const int n = std::max(1, roll(q.count));
            for (int i = 0; i < n && i < static_cast<int>(on.size()); ++i) {
                const bool yes = r.chance(q.chance);
                const double share = q.share.hi > 0 ? mixd(q.share.lo, q.share.hi, r.u()) : 1, where = r.u();
                const uint64_t s = r.next();
                const Socket at = a.sockets[on[static_cast<std::size_t>(i)]];
                if (!yes || at.points.size() < 2 || at.free.empty()) continue;
                const int spans = static_cast<int>(at.points.size()) - 1, take = std::clamp(R(spans * share), 1, spans), from = q.align == "start" ? 0 : q.align == "end" ? spans - take : R(where * (spans - take));
                const int lo = at.points[static_cast<std::size_t>(from)], hi = at.points[static_cast<std::size_t>(from + take)];
                if (std::none_of(at.free.begin(), at.free.end(), [&](const auto& f) { return f.first <= lo && f.second >= hi; })) continue;
                (void)place(a, q, on[static_cast<std::size_t>(i)], lo, hi, s, scope);
            }
            continue;
        }
        if (q.take == "one") {
            const int n = roll(q.count);
            for (int i = 0; i < n; ++i) {
                const bool yes = r.chance(q.chance);
                const uint64_t pick = r.next(), s = r.next();
                const double where = r.u();
                std::vector<std::size_t> open;
                for (const auto j : on) if (!gaps(j).empty()) open.push_back(j);
                if (!yes || open.empty()) { (void)r.next(); continue; }
                const std::size_t j = q.order == "any" ? open[pick % open.size()] : open.front();
                const auto free = gaps(j);
                const auto& [l, h] = q.align == "start" ? free.front() : q.align == "end" ? free.back() : *std::max_element(free.begin(), free.end(), [](const auto& x, const auto& y) { return x.second - x.first < y.second - y.first; });
                const int w = a.sockets[j].facing < Left ? wanted(h - l) : 24, slack = std::max(0, h - l - w);
                const int at = q.align == "start" ? l : q.align == "end" ? h - w : q.align == "middle" ? l + slack / 2 : l + R(where * slack);
                (void)place(a, q, j, at, at + w, s, scope);
            }
            continue;
        }
        for (const auto j : on) {
            const bool yes = r.chance(q.chance);
            const uint64_t own = r.next();
            if (!yes) continue;
            Rng t(own);
            if (q.take == "each") {
                const auto free = gaps(j);
                if (free.empty()) continue;
                const auto& [l, h] = *std::max_element(free.begin(), free.end(), [](const auto& x, const auto& y) { return x.second - x.first < y.second - y.first; });
                const int w = a.sockets[j].facing < Left ? wanted(h - l) : 24, slack = std::max(0, h - l - w), at = q.align == "start" ? l : q.align == "end" ? h - w : q.align == "middle" ? l + slack / 2 : l + R(t.u() * slack);
                (void)place(a, q, j, at, at + w, t.next(), scope);
            } else if (q.take == "fill" || q.take == "all") {
                for (const auto& [l, h] : gaps(j)) { const int w = std::min(h - l, static_cast<int>(m.wide)), at = q.align == "end" ? h - w : l; (void)place(a, q, j, at, at + w, t.next(), scope); }
            } else {                                     // pack: one after another, upwards on a face, along everything else
                const bool upright = a.sockets[j].facing >= Left;
                for (const auto& [l, h] : gaps(j)) {
                    int at = upright ? h - t.in(0, 12) : l + t.in(0, 10);
                    for (int i = 0; i < 64; ++i) {
                        const double step = mixd(q.gap.lo, q.gap.hi, t.u()), often = t.u(), width = t.u();
                        const uint64_t s = t.next();
                        const int want = upright ? 40 : R(q.width.hi > 0 ? mixd(q.width.lo, q.width.hi, width) : mixd(m.width.lo, m.width.hi, width));
                        if (upright ? at - 30 < l : at + std::min(want, static_cast<int>(m.narrow)) > h) break;
                        const int w = upright ? want : std::min(want, h - at);
                        if (w < m.narrow && !upright) break;
                        const std::size_t before = a.parts.size();
                        int reach = w;
                        if (often < q.dense) { if (upright) (void)place(a, q, j, at - 24, at, s, scope); else if (const int e = place(a, q, j, at, at + w, s, scope); e > 1) reach = e; }
                        if (upright && a.parts.size() > before) reach = std::max(24, at - a.parts.back().note.y);
                        at += (upright ? -1 : 1) * (reach + R(step));
                    }
                }
            }
        }
    }
}
