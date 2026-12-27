// Underground. Nothing here runs at a fixed depth. A work goes where the rock lets it: broad unlined chambers in sound
// rock, ribbed arches where the crown is doubtful, short bays on piers in soft ground, and a seam or a vein is followed
// wherever it goes, stops at the fault that cut it and is found again on the other side.
double soundness(P v) noexcept {
    switch (v) {
    case ink::FACET: case ink::DEEP: case ink::BASALT: case ink::MARBLE: return 1.0;
    case ink::CHALK: return 0.62;
    case ink::HEARTH: return 0.5;
    case ink::COALROCK: return 0.34;
    case ink::CLAY: return 0.2;
    default: return 0.08;
    }
}
double sound_at(const Kit& k, int u, int y) {
    const int x = k.x(u);
    return y < k.land.rock(x) + 8 ? 0.0 : soundness(bed_paint(k.land.geo(), x, y));
}
double sound_in(const Kit& k, int u0, int u1, int y0, int y1) {
    double sum = 0;
    for (int i = 0; i < 8; ++i) for (int j = 0; j < 4; ++j) sum += sound_at(k, u0 + (u1 - u0) * (2 * i + 1) / 16, y0 + (y1 - y0) * (2 * j + 1) / 8);
    return sum / 32;
}
// The floor level between lo and hi at which a room of this size has the best rock over its head.
int best_floor(const Kit& k, int u0, int u1, int height, int lo, int hi) {
    int best = lo;
    double most = -1;
    for (int f = lo; f <= hi; f += 14) {
        const double v = sound_in(k, u0, u1, f - height - 26, f - height + 6) + 0.35 * sound_in(k, u0, u1, f - height, f) - (f - lo) * 0.0004;
        if (v > most + 0.02) { most = v; best = f; }
    }
    return best;
}
// The wall of a void is the same bed further in. What marks the opening is its skin, sprayed on where people work.
P rock_back(const Kit& k, int u, int y) { return behind(bed_paint(k.land.geo(), fdiv(k.x(u), 6) * 6, fdiv(y, 6) * 6)); }

struct Path {                                          // the floor of a tunnel
    double u0, y0, u1, y1, bend = 0;
    [[nodiscard]] double at(double u) const noexcept { const double t = clamp01((u - u0) / (u1 - u0)); return mixd(y0, y1, mixd(t, smooth(t), 0.7)) + bend * 4 * t * (1 - t); }
};
enum class Use : std::uint8_t { Rail, Water, Walk, Cable, Rope, Old };
// A tunnel of clear height d along a path. Loose stretches are ringed, sound ones are left as rock and bolted; the change
// is made at a collar, where the crew changed its method.
void tube(const Kit& k, const Path& p, int d, Use use, uint64_t seed) {
    const int a = R(std::min(p.u0, p.u1)), b = R(std::max(p.u0, p.u1));
    const auto& s = k.s;
    const auto line = [&](int u) { const Path q = p.u0 <= p.u1 ? p : Path{p.u1, p.y1, p.u0, p.y0, p.bend}; return R(q.at(u + 0.5)); };
    int lo = kDepth, hi = 0;
    for (int i = 0; i <= 16; ++i) { const int y = line(a + (b - a) * i / 16); lo = std::min(lo, y); hi = std::max(hi, y); }
    if (b - a < 4 || !k.sees(a - 40, lo - d - 70, b - a + 80, hi - lo + d + 130)) return;
    constexpr int step = 56;
    const auto rung = [&](int i) { const int u = i * step + step / 2, y = line(std::clamp(u, a, b - 1)); return sound_in(k, u - 24, u + 24, y - d - 20, y - d + 4) < 0.66; };
    const P ring = s.era == Era::Masonry ? ink::BRICK : s.era == Era::Civic ? ink::IRON : ink::CONC;
    int last = fdiv(a, step) - 5;
    bool loose = false;
    // A long bore cuts the ground above it from the ground below. Every two hundred cells or so something is left across it:
    // a pillar in an old working, elsewhere a bulkhead with a flood door. They carry, and they are easily taken out again.
    const int doors = std::max(b - a > 70 ? 1 : 0, (b - a) / 210), thick = use == Use::Old ? 22 : 14;
    const auto shut = [&](int u) { for (int i = 0; i < doors; ++i) { const int at = a + (b - a) * (2 * i + 1) / (2 * doors) + static_cast<int>(hash(seed, i, 0, 118) % 41) - 20; if (u >= at - thick / 2 && u < at + thick / 2) return u - at + thick / 2; } return -1; };
    for (int u = a; u < b; ++u) {
        if (const int in = shut(u); in >= 0) {
            const int y = line(u);
            if (use == Use::Old) { k.p.box(REAR, u, y - d, 1, d, ink::COALROCK); continue; }
            k.p.box(PLAY, u, y - d - 7, 1, d + 14, in < 3 || in >= thick - 3 ? s.hold_cap : s.hold);
            if (in >= 3 && in < thick - 3) k.p.box(PLAY, u, y - 27, 1, 27, in == 3 || in == thick - 4 ? ink::HAZARD : s.metal).box(PLAY, u, y - 28, 1, 2, ink::IRON);
            continue;
        }
        const int i = fdiv(u, step), y = line(u), slope = std::abs(line(u + 1) - line(u - 1)) / 2;
        if (i != last) { last = i; loose = rung(i); }
        const int top = y - d + (loose || use == Use::Rail ? 0 : R(noise1(seed, u, 19, 96) * 2.4 + noise1(seed, u, 6, 97) * 1.2));
        const int t = loose ? 5 + 2 * slope : 0;
        const bool joint = fmod_(u, 13) == 0;
        if (t > 0) k.p.box(PLAY, u, top - t, 1, t, joint ? s.frame : ring).box(PLAY, u, y, 1, t, joint ? s.frame : ring);
        else { k.p.box(PLAY, u, y, 1, 3, use == Use::Old ? ink::HEARTH : ink::GABION); if (use != Use::Old) k.p.box(PLAY, u, top - 2, 1, 2, ink::CONC); }
        k.p.clear(u, top, 1, y - top);
        for (int v = top; v < y; ++v) {
            const double h = (v + 0.5 - (top + y) / 2.0) / ((y - top) / 2.0);                     // the far side of a round bore is lit from the middle
            k.p.box(REAR, u, v, 1, 1, loose ? (joint ? s.dim : std::abs(h) > 0.72 ? s.dim : s.back) : rock_back(k, u, v));
        }
        if (u % step == 0 && loose != rung(i - 1)) k.p.box(PLAY, u - 4, top - 8, 8, 9, s.hold).box(PLAY, u - 4, y - 1, 8, 8, s.hold);
    }
    for (int j = fdiv(a + 12, 27) + 1; j * 27 < b - 12; ++j) if (const int u = j * 27; !rung(fdiv(u, step))) {
        const int y = line(u) - d;
        k.p.line(PLAY, u, y, u - 6, y - 21, 1, ink::SCORED).box(PLAY, u - 2, y - 2, 5, 2, ink::IRON);
        if (use != Use::Old && j % 3 == 0) k.p.box(REAR, u - 1, y, 3, d, s.frame).box(REAR, u - 5, y, 11, 3, s.frame);
    }
    const auto along = [&](int every, int from, auto f) { for (int j = fdiv(a + 10, every) + 1; j * every + from < b - 10; ++j) f(j * every + from, line(j * every + from)); };
    const auto run = [&](int up, int t, P v) { for (int u = a; u < b; ++u) k.p.box(REAR, u, line(u) - up, 1, t, v); };
    switch (use) {
    case Use::Rail:
        along(9, 0, [&](int u, int y) { k.p.box(REAR, u, y - 2, 5, 2, ink::TAR); });
        run(3, 1, ink::SCORED); run(d - 4, 2, ink::CABLE); run(d / 2, 1, ink::IRON);
        break;
    case Use::Water:
        run(d / 3, d / 3, ink::MOSSCOB); run(d / 3 + 1, 1, ink::EDGE);
        along(70, 0, [&](int u, int y) { k.p.box(REAR, u, y - d + 3, 4, d - 3, s.dim); });
        break;
    case Use::Cable: run(d - 5, 2, ink::CABLE); run(d - 9, 2, ink::RUBBER); run(d - 13, 2, ink::CABLE); along(24, 3, [&](int u, int y) { k.p.box(REAR, u, y - d + 3, 2, 14, s.frame); }); break;
    case Use::Rope: along(7, 0, [&](int u, int y) { k.p.box(REAR, u, y - 3, 5, 3, ink::OAK); }); run(4, 1, ink::EDGE); run(9, 1, ink::IRON); break;
    case Use::Walk: run(d / 2 + 4, 4, s.metal); run(2, 2, s.lip); break;
    case Use::Old:
        along(34, 5, [&](int u, int y) {
            const auto h = hash(seed, u, 0, 98);
            if (h % 6 == 0) { k.p.poly(PLAY, {{u - 17.0, y + 0.0}, {u - 5.0, y - d * 0.55}, {u + 7.0, y - d * 0.42}, {u + 19.0, y + 0.0}}, ink::HEARTH, Ground).line(REAR, u, y - 2, u + 14, y - d + 5, 3, ink::TAR); return; }
            k.p.box(REAR, u, y - d + 2, 3, d - 2, ink::OAK).box(REAR, u + 16, y - d + 2, 3, d - 2, ink::OAK).box(REAR, u - 3, y - d, 25, 4, ink::OAK);
        });
        run(2, 1, ink::RUST);
        break;
    }
    if (use != Use::Old) along(92, 21, [&](int u, int y) { k.p.box(REAR, u - 1, y - d + 7, 8, 3, ink::MATTE).box(REAR, u, y - d + 10, 6, 2, s.lamp); });
}

// ---- chambers
enum class Vault : std::uint8_t { Rough, Arch, Bays, Props };
struct Hall { int u0, u1, floor, height; Room use; Vault form; };
// The rock over a hall decides how it is held up, and how far it may span before it has to be held up at all.
Hall hall_for(const Kit& k, int middle, int want, int height, int lo, int hi, Room use, bool made_ground_ok = true) {
    Hall h{middle - want / 2, middle + want / 2, 0, height, use, Vault::Arch};
    h.floor = best_floor(k, h.u0, h.u1, height, lo, hi);
    const double q = sound_in(k, h.u0, h.u1, h.floor - height - 30, h.floor - height + 4);
    if (q > 0.8) h.form = Vault::Rough;
    else if (q > 0.42) { h.form = Vault::Arch; const int w = std::min(want, 250); h.u0 = middle - w / 2; h.u1 = middle + w / 2; }
    else { h.form = made_ground_ok && q < 0.22 ? Vault::Props : Vault::Bays; h.height = std::min(height, 92); }
    return h;
}
void hall(const Kit& k, const Hall& h, uint64_t seed) {
    const auto& s = k.s;
    const int w = h.u1 - h.u0, f = h.floor, top = f - h.height;
    if (w < 30 || !k.sees(h.u0 - 160, top - 90, w + 320, h.height + 180)) return;
    const double m = (h.u0 + h.u1) / 2.0, rx = w / 2.0;
    if (h.form == Vault::Rough) {
        // Blasted out in benches. The crown breaks along whatever bed it met; only the floor and the machines are made.
        const auto crown = [&](int u) { const double v = std::abs(u + 0.5 - m) / rx; return top + R(h.height * 0.62 * std::max(0.0, v - 0.45) * std::max(0.0, v - 0.45) * 3.3 + noise1(seed, u, 37, 101) * 6 + noise1(seed, u, 9, 102) * 2.5); };
        for (int u = h.u0; u < h.u1; ++u) {
            const int c = std::min(crown(u), f - 14);
            k.p.box(PLAY, u, c - 3, 1, 3, fmod_(u, 31) == 20 ? ink::MOSSCOB : ink::CONC);                // a skin of sprayed concrete keeps small stones from falling
            k.p.clear(u, c, 1, f - c);
            for (int y = c; y < f; ++y) k.p.box(REAR, u, y, 1, 1, rock_back(k, u, y));
            if (fmod_(u, 31) == 7) k.p.line(PLAY, u, c, u + (u - m) * 0.09, c - 30, 1, ink::SCORED).box(PLAY, u - 3, c - 2, 7, 3, ink::IRON);
        }
        k.p.box(PLAY, h.u0 - 4, f, w + 8, 8, s.slab).box(PLAY, h.u0, f, w, 2, s.lip).box(REAR, h.u0, f - 3, w, 3, ink::IRON);
        // A house of its own stands inside, clear of the walls: the rock drips.
        const int in = std::max(16, w / 9), hh = h.height * 5 / 9;
        for (int u = h.u0 + in; u <= h.u1 - in; u += 44) k.p.box(REAR, u - 3, f - hh, 6, hh, s.frame).box(REAR, u - 3, f - hh, 2, hh, s.trim);
        k.p.box(REAR, h.u0 + in - 8, f - hh - 5, w - 2 * in + 16, 5, s.frame).box(REAR, h.u0 + in - 8, f - hh - 6, w - 2 * in + 16, 1, ink::EDGE);
        gantry(k, h.u0 + in, f - hh + 6, w - 2 * in, w / 3);
        int a = h.u0 + in;
        Rng r(seed);
        for (int i = 0; a < h.u1 - in - 40; ++i) { const int left = h.u1 - in - a, part = left < 200 ? left : r.in(110, 170); fit_out(k, a, f - hh, part, hh, i % 3 == 1 ? Room::Switch : h.use, r.next()); a += part; }
        for (int u = h.u0 + 30; u < h.u1 - 20; u += 88) { const int c = crown(u); k.p.box(REAR, u, c, 1, 16, ink::IRON).box(REAR, u - 5, c + 16, 11, 3, ink::MATTE).box(REAR, u - 3, c + 19, 7, 1, s.lamp); }
        return;
    }
    if (h.form == Vault::Arch) {
        const int spring = f - h.height * 52 / 100, rise = spring - top, t = s.era == Era::Masonry ? 10 : 7;
        room(k, h.u0, top, w, h.height, h.use, seed, nullptr);
        for (int u = h.u0 - t; u < h.u1 + t; ++u) {
            const double a = (u + 0.5 - m) / (rx + t), b = (u + 0.5 - m) / rx;
            const int outer = spring - R((rise + t) * std::sqrt(std::max(0.0, 1 - a * a)));
            const bool in = std::abs(b) < 1;
            const int inner = in ? spring - R(rise * std::sqrt(1 - b * b)) : f;
            k.p.box(PLAY, u, outer, 1, (in ? inner : f + 8) - outer, fmod_(u, 17) == 0 ? s.frame : s.era == Era::Masonry ? ink::BRICK : s.slab);
            if (in) k.p.clear(u, inner, 1, f - inner);
        }
        k.p.box(PLAY, h.u0 - t, f, w + 2 * t, 9, s.slab).box(PLAY, h.u0, f, w, 2, s.lip);
        for (int u = h.u0 + 26; u < h.u1 - 16; u += 52) {
            const double b = (u + 0.5 - m) / rx;
            const int y = spring - R(rise * std::sqrt(std::max(0.0, 1 - b * b)));
            k.p.box(REAR, u, y, 6, 14, s.frame).box(REAR, u + 1, y, 4, f - y - 2, s.dim);
        }
        k.p.box(REAR, h.u0, spring - 3, w, 4, s.trim).box(REAR, h.u0, spring + 1, w, 2, s.frame);
        return;
    }
    // Soft ground: short spans. In a drained cut the roof lies flat on props; under weight every bay is a vault on piers.
    const int n = std::max(2, w / (h.form == Vault::Bays ? 62 : 44));
    room(k, h.u0, top, w, h.height, h.use, seed, nullptr);
    k.p.clear(h.u0, top, w, h.height);
    if (h.form == Vault::Bays) {
        const P body = s.era == Era::Masonry ? ink::BRICK : s.slab;
        for (int i = 0; i < n; ++i) {
            const double a = h.u0 + static_cast<double>(w) * i / n, b = h.u0 + static_cast<double>(w) * (i + 1) / n, c = (a + b) / 2, e = (b - a) / 2;
            for (int u = R(a); u < R(b); ++u) { const double v = (u + 0.5 - c) / e; k.p.box(PLAY, u, top - 9, 1, 9 + R(24 * (1 - std::sqrt(std::max(0.0, 1 - v * v)))), body); }
            // The pier is a pair of legs with a way through: it carries, and the floor still runs on.
            if (i > 0) k.p.box(PLAY, R(a) - 8, top + 18, 16, h.height - 18 - 34, body).box(PLAY, R(a) - 11, top + 16, 22, 5, s.trim).box(REAR, R(a) - 8, f - 34, 16, 34, s.dim).box(REAR, R(a) - 8, f - 34, 4, 34, body).box(REAR, R(a) + 4, f - 34, 4, 34, body).box(PLAY, R(a) - 10, f, 20, 20, s.plinth);
            if (i > 0 && i % 2 == 1) { k.p.box(PLAY, R(a) - 8, f - 34, 16, 34, body); leaf(k, R(a) - 8, 16, f); }         // every other one is shut, and takes the weight
        }
        k.p.box(PLAY, h.u0 - 10, top - 9, 10, h.height + 20, body).box(PLAY, h.u1, top - 9, 10, h.height + 20, body);
    } else {
        k.p.box(PLAY, h.u0 - 6, top - 9, w + 12, 9, s.slab);
        for (int i = 0; i <= n; ++i) {
            const int u = h.u0 + w * i / n;
            k.p.box(REAR, u - 3, top, 6, h.height, s.frame).box(REAR, u - 3, top, 2, h.height, s.trim).box(PLAY, u - 9, top, 18, 4, s.frame).box(PLAY, u - 5, top + 4, 10, 4, s.frame);
            if (i > 0 && i < n && i % 3 == 0) k.p.box(PLAY, u - 3, top, 6, h.height, s.frame).box(PLAY, u - 3, top, 2, h.height, s.trim);
        }
        for (int u = h.u0; u < h.u1; u += 13) k.p.box(PLAY, u, top - 12, 3, 3, ink::RUST);
        for (const int e : {h.u0 - 9, h.u1}) { k.p.box(PLAY, e, top - 22, 9, h.height + 60, s.hold); for (int y = top + 10; y < f - 8; y += 30) k.p.box(PLAY, e + (e < h.u0 ? 7 : -1), y, 3, 6, ink::RUST); }
    }
    k.p.box(PLAY, h.u0 - 4, f, w + 8, 10, s.slab).box(PLAY, h.u0, f, w, 2, s.lip);
}

void shaft(const Kit& k, int u, int top, int bottom, int w, bool lift) {
    const auto& s = k.s;
    const int t = 5, h = bottom - top;
    if (h < 8 || !k.sees(u - t - 12, top - 12, w + 2 * t + 24, h + 24)) return;
    // Lined through soil and bad beds, bare where the rock stands by itself.
    k.p.clear(u, top, w, h);
    for (int y = top; y < bottom; y += 16) {
        const int e = std::min(16, bottom - y);
        const bool loose = sound_at(k, u - 6, y + 8) < 0.6 || sound_at(k, u + w + 6, y + 8) < 0.6 || y < top + 48;
        k.p.box(REAR, u, y, w, e, loose ? s.back : rock_back(k, u, y));
        if (loose) k.p.box(PLAY, u - t, y, t, e, s.slab).box(PLAY, u + w, y, t, e, s.slab).box(PLAY, u - t - 2, y + 12, 2, 4, s.slab).box(PLAY, u + w + t, y + 12, 2, 4, s.slab);
        else k.p.box(PLAY, u - 2, y + 6, 2, 3, ink::IRON).box(PLAY, u + w, y + 6, 2, 3, ink::IRON);
        k.p.box(REAR, u, y + 6, w, 2, s.frame);
    }
    ladder(k, REAR, u + 3, top, h);
    if (w > 24) pipe_v(k, REAR, u + w - 9, top, h, 5, s.metal);
    if (lift) {
        const int at = top + h * static_cast<int>(20 + hash(k.seed, u, 0, 103) % 60) / 100;
        k.p.box(REAR, u + w / 2 - 6, top, 1, h, ink::SCORED).box(REAR, u + w / 2 + 8, top, 1, h, ink::SCORED).box(REAR, u + w / 2 + 1, top, 1, at - top, ink::IRON);
        k.p.box(REAR, u + w / 2 - 8, at, 18, 26, s.accent).box(REAR, u + w / 2 - 6, at + 4, 14, 14, ink::LIT).box(REAR, u + w / 2 + 1, at + 4, 1, 22, ink::IRON);
    }
    for (int y = top + 30; y < bottom - 10; y += 74) k.p.box(REAR, u + w / 2 - 3, y, 6, 2, s.lamp);
}

// ---- what the rock itself is worth
// The upper face of cover bed i at a column. Folded and thrown with everything else; cut off by the old land surface.
double seam_y(const Geo& seed, int x, int i) noexcept {
    double y = 500;
    for (int n = 0; n < 5; ++n) y += bed_floor(seed, i, false) - bed_at(seed, x, R(y)).s;
    return y;
}
bool pays(P body) noexcept { return body == ink::PEAT || body == ink::COALROCK || body == ink::CHALK || body == ink::MARBLE; }
// Finds a bed worth working under (u, y0..y1). Returns its number, or false.
bool find_seam(const Kit& k, int u, int y0, int y1, int& found) {
    const Geo seed = k.land.geo();
    const int x = k.x(u);
    for (int y = y0; y < y1; y += 9) {
        if (y > basement(seed, x) - 24) return false;
        const int i = bed_index(seed, bed_at(seed, x, y).s, false);
        if (pays(cover_bed(seed, i).body)) { found = i; return true; }
    }
    return false;
}
// A seam worked outward from a shaft: rooms with pillars of the seam left between them, props under the roof, and behind
// the working face the waste, where the roof has been let down. At a fault the seam is gone; a heading looks for it.
void seam_works(const Kit& k, int u, int dir, int reach, int bed, uint64_t seed) {
    const Geo world = k.land.geo();
    const auto level = [&](int v) { return R(seam_y(world, k.x(v), bed)); };
    const auto thick = [&](int v) { return std::clamp(R(seam_y(world, k.x(v), bed + 1)) - level(v), 14, 32); };
    if (!k.sees(std::min(u, u + dir * reach) - 30, 0, reach + 60, kDepth)) return;
    Rng r(seed);
    const int waste = reach - r.in(90, 170), pillar = r.in(15, 24), span = pillar + r.in(40, 70);
    int before = level(u);
    const bool coal = cover_bed(world, bed).body == ink::PEAT || cover_bed(world, bed).body == ink::COALROCK;
    for (int d = 0; d < reach; ++d) {
        const int v = u + dir * d, y = level(v), h = thick(v);
        if (y > basement(world, k.x(v)) - 10 || y < k.rock(v) + 30) break;
        if (std::abs(y - before) > 9) {                                                               // thrown by a fault
            const int a = std::min(y, before), e = std::max(y + h, before + h);
            k.p.clear(std::min(v, v + dir * 16), a, 16, e - a).box(REAR, std::min(v, v + dir * 16), a, 16, e - a, ink::COALROCK);
            ladder(k, REAR, std::min(v, v + dir * 16) + 4, a, e - a);
            before = y; d += 15;
            continue;
        }
        before = y;
        const int in = d % span;
        if (in >= span - pillar && d > 30) continue;
        const bool let_down = d > 90 && d < waste && (hash(seed, d / span, 0, 104) % 5) < 2;
        if (let_down) {
            const int sag = R(h * 0.55 + noise1(seed, v, 11, 105) * h * 0.3);
            k.p.box(PLAY, v, y, 1, h, noise2(seed, v, y, 5, 4, 106) > 0 ? ink::HEARTH : ink::FACET, Ground).clear(v, y - 5, 1, std::max(0, h - sag));
            k.p.box(REAR, v, y - 5, 1, h + 5, ink::COALROCK);
            continue;
        }
        k.p.clear(v, y, 1, h).box(REAR, v, y, 1, h, coal ? ink::COALROCK : ink::DEEP).box(REAR, v, y + h - 2, 1, 1, ink::SCORED);
        if (in % 17 == 4 || in % 17 == 5) k.p.box(REAR, v, y, 1, h, ink::OAK);
        if (in % 17 > 1 && in % 17 < 8) k.p.box(REAR, v, y, 1, 3, ink::OAK);
        if (in == 26 && h > 18) k.p.box(REAR, v, y + 6, 1, 2, k.s.lamp);
        if (in > 30 && in < 47 && d % 3 != 0 && hash(seed, d / span, 1, 104) % 3 == 0) k.p.box(REAR, v, y + h - 13, 1, 9, ink::RUST);         // a tub left on the road
    }
}
// Dykes are steep walls of other rock. Where one is worth having it is taken out from below, floor by floor.
bool dyke_near(const Kit& k, int u, int within, int& column, int& number) {
    const Geo seed = k.land.geo();
    const int x = k.x(u), d = fdiv(x, kDykes);
    for (int q = d - 1; q <= d + 1; ++q) if (has_dyke(seed, q)) { const int at = R(dyke_x(seed, q, 600)); if (std::abs(at - x) < within) { column = k.p.flip ? k.p.ox - 1 - at : at - k.p.ox; number = q; return true; } }
    return false;
}
void stope(const Kit& k, int number, int y0, int y1, uint64_t seed) {
    const Geo world = k.land.geo();
    const auto at = [&](int y) { const int x = R(dyke_x(world, number, y)); return k.p.flip ? k.p.ox - 1 - x : x - k.p.ox; };
    for (int y = y0; y < y1; ++y) {
        const int half = 9 + R(noise1(seed, y, 31, 107) * 4 + noise1(seed, y, 9, 108) * 2), u = at(y);
        const int in = fmod_(y - y0, 64);
        if (in > 52 && (hash(seed, (y - y0) / 64, 0, 109) & 1U)) continue;                              // a sill pillar left in
        k.p.clear(u - half, y, 2 * half, 1).box(REAR, u - half, y, 2 * half, 1, ink::BASALT);
        if (in < 4) k.p.box(REAR, u - half, y, 2 * half, 1, in < 2 ? ink::OAK : ink::TAR);
        if (in == 0) k.p.box(PLAY, u - half, y, half - 3, 3, ink::OAK);
        if (in == 30) k.p.line(PLAY, u - half - 1, y + 7, u + half + 1, y - 4, 3, ink::OAK);
    }
    for (int y = y0 + 8; y < y1 - 20; y += 64) ladder(k, REAR, at(y) + 1, y, 56);
}

// ---- a town's well: a round shaft wide enough to live in. Ring beams hold it open; galleries hang from the rings.
void rotunda(const Kit& k, int u, int w, int top, int storeys, int height, uint64_t seed, bool roofed) {
    const auto& s = k.s;
    const int h = storeys * height, f = top + h, t = 11;
    if (!k.sees(u - 130, top - 160, w + 260, h + 260)) return;
    Rng r(seed);
    k.p.box(PLAY, u - t, top - 4, w + 2 * t, h + 18, s.hold).clear(u, top - 4, w, h + 4);
    for (int a = 0; a < w; ++a) {                                                                     // the far wall is a half cylinder
        const double v = (a + 0.5) / w * 2 - 1, turn = std::sqrt(1 - v * v);
        k.p.box(REAR, u + a, top - 4, 1, h + 4, turn < 0.42 ? s.dim : turn < 0.78 ? s.back : s.dado);
    }
    for (int q = 0; q < storeys; ++q) {
        const int y = top + (q + 1) * height;
        k.p.box(REAR, u, y - 2, w, 5, s.trim).box(REAR, u, y + 3, w, 2, s.dim);
        // Doors stand closer together towards the sides, as they do on a round wall.
        for (int i = 0; i < 11; ++i) {
            const double v = -1 + (2.0 * i + 1) / 11, x = v * (1.5 - 0.5 * v * v), dw = 15 * std::sqrt(1 - x * x) + 2;
            const int c = u + w / 2 + R(x * w / 2);
            if (dw > 5) window(k, REAR, c - R(dw / 2), y - height + 15, R(dw), height - 19, hash(seed, i, q, 110) % 11 == 0 ? ink::LIT : hash(seed, i, q, 110) % 5 == 0 ? ink::AMBER : hash(seed, i, q, 110) % 5 == 1 ? ink::RUST : ink::PANE);
        }
        if (q + 1 == storeys) break;
        const int ledge = r.in(20, 30);
        for (const int side : {0, 1}) {
            const int a = side ? u + w - ledge : u;
            k.p.box(PLAY, a, y, ledge, 6, s.slab).box(PLAY, a, y, ledge, 2, s.lip).box(PLAY, side ? a + ledge - 9 : a, y + 6, 9, 5, s.slab);
            rail(k, REAR, a, y, ledge);
        }
        if (q % 2 == static_cast<int>(seed & 1U)) { k.p.box(PLAY, u + ledge, y + 1, w - 2 * ledge, 4, s.frame).box(PLAY, u + ledge, y, w - 2 * ledge, 1, s.lip); truss(k, REAR, u + ledge, y + 5, w - 2 * ledge, 10, 15, s.frame, s.brace); rail(k, REAR, u + ledge, y, w - 2 * ledge); }
        k.p.box(PLAY, u - t - 7, y - 3, 8, 14, s.slab).box(PLAY, u + w + t - 1, y - 3, 8, 14, s.slab);
    }
    const int c = u + w / 2 - 15;                                                                      // the lift stands free in the middle
    k.p.box(REAR, c, top - 40, 30, h + 36, s.frame).box(REAR, c + 4, top - 36, 22, h + 32, ink::PANE);
    for (int y = top - 30; y < f - 8; y += 18) k.p.box(REAR, c, y, 30, 2, s.frame);
    k.p.box(REAR, c + 5, top + h / 3, 20, 28, s.accent).box(REAR, c + 8, top + h / 3 + 5, 14, 13, ink::LIT);
    k.p.box(PLAY, u, f, w, 14, s.slab).box(PLAY, u, f, w, 2, s.lip);
    fit_out(k, u + 6, f - height, w / 2 - 26, height, Room::Pumps, r.next());
    fit_out(k, u + w / 2 + 20, f - height, w / 2 - 26, height, Room::Turbine, r.next());
    if (roofed) {
        k.p.arc(PLAY, u + w / 2.0, top - 2, w / 2.0 + 12, w * 0.30, 5, s.frame, -1, 0).arc(REAR, u + w / 2.0, top - 2, w / 2.0 + 7, w * 0.30 - 5, 0, ink::FLUTE, -1, 0);
        for (int i = 1; i < 10; ++i) { const double a = -1 + i / 5.0, q = std::sqrt(std::max(0.0, 1 - a * a)); k.p.line(REAR, u + w / 2.0 + a * w / 2, top - 3, u + w / 2.0 + a * w * 0.45, top - w * 0.29 * q, 2, s.frame); }
        k.p.box(PLAY, u + w / 2 - 14, top - R(w * 0.30) - 14, 28, 13, s.trim).box(REAR, u + w / 2 - 1, top - R(w * 0.30) - 50, 3, 38, ink::IRON);
    } else rail(k, REAR, u - 4, top - 4, w + 8, 13);
}

// ---- joins. A few districts share a tunnel; most do not. Both sides ask here, so they always agree.
struct Link { bool open; int floor, d; Use use; };
bool has_hub(Family f) noexcept { return f != Family::Wild && f != Family::Crossing && f != Family::Power; }
Link link_at(const Settings& s, int64_t k) {
    const Family left = family_at(s, k - 1), here = family_at(s, k);
    Rng r(hash(s.seed, k, 0, 95));
    Link q{};
    const auto is = [&](Family f) { return left == f || here == f; };
    const double roll = s.depth > 0 ? r.u() / (2 * s.depth) : 1;
    const int down = r.in(250, 340);                                       // under anything either side is likely to found on
    q.floor = std::min(water_table(s.seed) - 18, height_at(s, k) + down);
    if (is(Family::Buried) || is(Family::Harbour)) { q.use = Use::Rail; q.d = 44; q.open = roll < 0.42; }
    else if (is(Family::Waterworks)) { q.use = Use::Water; q.d = 34; q.open = roll < 0.35; }
    else { q.use = Use::Old; q.d = 26; q.open = roll < 0.3; }
    if (!has_hub(left) || !has_hub(here)) q.open = false;                 // a tunnel needs a reason at both ends
    return q;
}
// Brings whatever arrives at either end of a district to the shaft inside it that wants it. A tunnel keeps to a grade a
// train or a stream can manage; what is left of the difference is made up in a shaft beside the place it serves.
void links(const Kit& k, int u0, int y0, int u1, int y1) {
    const Link a = link_at(k.land.s, k.p.flip ? k.site.k + 1 : k.site.k), b = link_at(k.land.s, k.p.flip ? k.site.k : k.site.k + 1);
    const auto run = [&](const Link& q, int from, int to, int y, int side, uint64_t lane) {
        if (!q.open || std::abs(to - from) < 60) return;
        // It arrives under the works, not through them: rising only as far as leaves ground between its crown and the floor above.
        const double grade = std::abs(to - from) * 0.07, end = std::clamp(static_cast<double>(std::max(y, q.floor - 30)), q.floor - grade, q.floor + grade);
        const int e = R(end), w = 28, at = side < 0 ? to - w - 12 : to + 12;
        const bool drop = std::abs(e - y) > 12;
        const double stop = drop ? at + w / 2.0 : to;
        const Path p = from < to ? Path{static_cast<double>(from), static_cast<double>(q.floor), stop, end, 0} : Path{stop, end, static_cast<double>(from), static_cast<double>(q.floor), 0};
        tube(k, p, q.d, q.use, k.seed ^ lane);
        if (!drop) return;
        const int top = std::min(e - q.d + 4, y - 34), bottom = std::max(e, y);
        shaft(k, at, top, bottom, w, true);
        k.p.box(PLAY, at - 5, bottom, w + 10, 6, k.s.slab);
        const int g0 = side < 0 ? at + w - 2 : to - 2, g1 = side < 0 ? to + 2 : at + 2;                // the way across at the upper or lower landing
        k.p.clear(g0, y - 32, g1 - g0, 32).box(REAR, g0, y - 32, g1 - g0, 32, k.s.back).box(PLAY, g0, y, g1 - g0, 6, k.s.slab);
        k.p.clear(at, e - q.d + 6, side < 0 ? w / 2 : w, q.d - 6);
    };
    run(a, 0, u0, y0, -1, 21);
    run(b, k.site.len(), u1, y1, 1, 22);
}
