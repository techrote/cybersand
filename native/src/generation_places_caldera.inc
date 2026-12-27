// A crater that was worked for its heat, and what somebody built over the vent afterwards.
//   first   Engineers cut the inside of the cone into basalt benches, held each by a wall with vaults behind it, and lined the throat with
//           firebrick. A lake on the high rim feeds one great main; a valve house on the lowest bench can drown the vent.
//   then    The mountain broke the low lip once and ran down the outside. The works never recovered.
//   later   Somebody with other plans anchored one girder in the rock from rim to rim and hung a command room under it.
// Lava is only ever touched by firebrick, heat tile or granite; basalt and obsidian would slowly melt into it.
namespace vulcan {
constexpr P LAVA = 8, SNOW = 105, SHIELD = 131, FUSIBLE = 206, WIRE = 146, LATCH = 165, SHUTTER = 228, SLAT = 229, GRANITE = 40,
    HOT = look(62, 40), WELD = look(62, 45), ROLLED = look(62, 33), FIREBOX = look(57, 41), CINDER = look(109, 57), WIRED = look(240, 66),
    ARMOUR = look(244, 73), ROPE = look(49, 53), RIVETS = look(119, 49), FROSTED = 121;

// ---- the shape of the mountain
enum Form : int { Vent, Lake, Breach };
struct Crater {
    int form = Vent, L = 0;
    int crest = 0, ya = 0;                              // the high lip
    int s0 = 0, f0 = 0, ys = 0, lake0 = 0, lake1 = 0;    // the shelf behind it, and the lake on that
    std::vector<Bench> a, b;                            // benches from the shelf down to the vent, and from the vent up to the low lip
    int p0 = 0, p1 = 0, yc = 0, yl = 0, neck = 0;        // the throat: its edges, the top of its lining, the lava
    int lip = 0, lip1 = 0, yb = 0, end = 0;             // the low lip and the far end of the flow that left over it
    int beam = 0, deep = 0, outlet = 0, ledge = 0, water = 0, plug = 0, toe = 0, floor = 0;
    double dip = 0;
    [[nodiscard]] int mid() const noexcept { return (p0 + p1) / 2; }
    [[nodiscard]] bool lake() const noexcept { return lake1 - lake0 >= 44; }
};
Crater crater_of(const Site& t, bool tall) {                  // tall: there is sky above row 0 for the high lip to stand in
    Rng r(hash(t.seed, 0, 0, 330));
    Crater q;
    q.form = t.shape == "lake" ? Lake : t.shape == "breach" ? Breach : Vent;
    const int L = q.L = t.len();
    const double z = std::clamp(L / 2000.0, 0.42, 1.2), j0 = r.range(-0.012, 0.012), j1 = r.range(-0.014, 0.014), j2 = r.range(-0.01, 0.014), up = given(t, "rim", r.range(420, 480)), fall = given(t, "depth", r.range(500, 545)), wide = given(t, "throat", r.range(290, 340));
    q.crest = R(L * (0.145 + j0));
    q.ya = std::max(tall ? -20 : 84, t.top() - R(std::min(up, q.crest * 1.5)));
    q.ys = std::max(q.ya + 40, t.top() - R(std::min(up - 150, q.crest * 0.9)));
    q.s0 = q.crest + R(30 * z) + 22;
    q.f0 = R(L * (0.315 + j1));
    q.ledge = std::max(18, R(34 * z));
    const double D = q.form == Breach ? std::clamp(t.toe() + 84.0 - q.ys, 335.0, 470.0) : std::min(fall, L * 0.3);
    q.yl = q.ys + R(D); q.yc = q.yl - 28;
    q.p0 = R(L * (0.44 + j2)); q.p1 = q.p0 + R(wide * z);
    q.neck = R(std::clamp(wide * z * 0.2, 34.0, 70.0));
    q.lip = std::max(R(L * (0.765 + j1)), q.p1 + 150); q.lip1 = q.lip + R(132 * z);
    q.deep = std::clamp(R((q.lip - q.f0) * 0.08), 36, 84);
    q.beam = q.ys + 14; q.outlet = q.beam + q.deep + 46;
    q.yb = q.beam + q.deep + 5;
    q.end = q.lip1 + R((L - q.lip1) * 0.66);
    q.lake0 = q.s0 + 8; q.lake1 = q.f0 - 20 - R(96 * z);
    q.dip = given(t, "saddle", r.range(70, 100)) * z;
    const int inner = q.p0 - q.ledge;
    if (D > 330) { const int f1 = q.f0 + R((inner - q.f0) * 0.29); q.a = {{q.f0, f1, q.ys + R(D * 0.45)}, {f1, inner, q.ys + R(D * 0.70)}}; }
    else q.a = {{q.f0, inner, std::max(q.ys + R(D * 0.58), q.outlet + 40)}};
    if (q.form == Vent) {
        const int g = q.p1 + q.ledge;
        if (D > 330) { const int m = g + R((q.lip - g) * 0.53); q.b = {{g, m, q.ys + R(D * 0.73)}, {m, q.lip, q.ys + R(D * 0.47)}}; } else q.b = {{g, q.lip, q.ys + R(D * 0.62)}};
    }
    q.toe = q.form == Breach ? q.yc + 34 : R(mixd(q.yb, t.toe(), 0.86));
    if (q.form == Breach) { q.end = L - R(L * 0.055); q.lip1 = q.lip + R(118 * z); }
    if (q.form == Lake) {                               // the throat was stopped, and the crater filled up with rain. What was the lining is now a dry shaft in the lake
        q.lake1 = q.lake0;
        const int quay = q.ys + R(D * 0.40), bed_ = quay + 24 + R(128 * z);
        q.water = quay + 26; q.floor = bed_; q.plug = q.yc;
        q.neck = R(std::clamp(wide * z * 0.46, 96.0, 160.0));                                          // here: the clear width of the shaft
        const int half = q.neck / 2 + 26, m = q.mid();
        q.p0 = m - half; q.p1 = m + half;
        q.a = {{q.f0, q.f0 + R((q.p0 - q.f0) * 0.36), quay}};
        q.b = {{q.lip - R((q.lip - q.p1) * 0.40), q.lip, quay + 8}};
    }
    return q;
}
// The other side of the crater, seen across it: high where it joins the two lips, low in the middle.
int far_rim(const Crater& q, uint64_t seed, int u) {
    const int e = q.lip1;
    const double t = clamp01(static_cast<double>(u - q.f0) / (e - q.f0)), y1 = q.form == Breach ? q.yc - 34 : q.yb + 4;
    return R(mixd(q.ys + 6, y1, t) + q.dip * 4 * t * (1 - t) * (1 + 0.25 * t) + noise1(seed, u, 120, 331) * 13 + noise1(seed, u, 34, 332) * 5);
}
// What ran out set in tongues, one over the end of the last: each thickens downhill and stops at a steep front.
double under_flow(const Crater& q, double u) {              // the ground it ran over
    const int from = q.form == Breach ? q.p1 + q.ledge : q.lip1;
    const double t = clamp01((u - from) / (q.end - from));
    return q.form == Breach ? mixd(q.yc + 30, q.toe + 14, t) : mixd(q.yb + 14, q.toe, t * (1.25 - 0.25 * t));
}
std::vector<Ctrl> flow_top(const Crater& q) {               // its surface, as a chain of points
    std::vector<Ctrl> v;
    if (q.form == Lake) return v;
    const int from = q.form == Breach ? q.p1 + q.ledge : q.lip1, n = q.form == Breach ? 4 : 3;
    for (int i = 0; i < n; ++i) {
        const double a = from + (q.end - from) * (i + 0.12 * (i % 2)) / n, b = i + 1 == n ? q.end : from + (q.end - from) * (i + 1 + 0.12 * ((i + 1) % 2)) / n;
        v.push_back({i == 0 ? a : a + 1, i == 0 && q.form == Breach ? q.yc + 0.0 : under_flow(q, a) - (i == 0 ? 14 : 16), 0});
        const double fat = q.form == Breach ? 50 : 50;
        v.push_back({b - 40, under_flow(q, b - 40) - fat, 0}); v.push_back({b - 17, under_flow(q, b - 17) - fat - 1, 0}); v.push_back({b - 5, under_flow(q, b) - fat * 0.7, 0});
        v.push_back({b, under_flow(q, b) - (i + 1 == n ? -2 : 16), 0});
    }
    return v;
}
// The cone is built of what it threw out: every bed leans away from the vent. Dark flows, and now and then thin red cinder.
P bed(const Crater& q, uint64_t seed, int u, int y, double fold) {
    const bool low = u > q.mid();
    const double s = y + (low ? -(u - q.lip) * 0.46 : (u - q.crest) * 0.52) + fold;
    const int j = fdiv(I(s), 62);
    const auto edge = [&](int i) { return i * 62 + unit(hash(seed, i, low, 334)) * 44; };
    const int i = s < edge(j) ? j - 1 : j;
    const auto h = hash(seed, i, low, 335);
    const double in = s - edge(i);
    if (in < 3 + static_cast<double>(h >> 9 & 3U)) return h % 5 == 0 ? CINDER : ink::SOOT;
    return h % 9 < 5 ? ink::DEEP : h % 9 < 7 ? ink::BASALT : in < 13 + static_cast<double>(h >> 12 & 15U) ? ink::FACET : ink::DEEP;
}
int throat_half(const Crater& q, int y) {                // of the throat at this row: a basin, a funnel, then the conduit
    const double full = (q.p1 - q.p0) / 2.0, n = q.neck / 2.0;
    const int a = q.yl + 40, b = q.yl + 150;
    return R(y < a ? full : y > b ? n : mixd(full, n, smooth(static_cast<double>(y - a) / (b - a)) * 0.35 + 0.65 * (y - a) / static_cast<double>(b - a)));
}
int throat_middle(const Crater& q, uint64_t seed, int y) { return q.mid() + (y < q.yl + 90 ? 0 : R(noise1(seed, y, 90, 336) * std::min(26.0, (y - q.yl - 90) * 0.2))); }

void mountain(const Kit& k, const Crater& q) {
    Canvas& c = k.c;
    const uint64_t seed = k.seed;
    const auto U = [&](int x) { return k.p.flip ? k.p.ox - 1 - x : x - k.p.ox; };
    for (int x = std::max(c.x0, k.site.x0); x < std::min(c.x0 + c.w, k.site.x1); ++x) {
        const int u = U(x), f = k.land.finished(x), flow = q.form == Lake || u < (q.form == Breach ? q.p1 + q.ledge : q.lip) || u >= q.end ? 0 : u < q.lip1 && q.form == Vent ? 15 : std::max(0, R(under_flow(q, u)) - f);
        const double fold = noise1(seed, x, 230, 337) * 20 + noise1(seed, x, 51, 338) * 5;
        const int pile = R(std::min(u, q.L - u) * 2.3 + 14 + noise1(seed, x, 70, 344) * 9);                              // at its foot the cone is only a skin over the older country
        for (int y = c.y0; y < std::min(c.y0 + c.h, f); ++y) if (const auto i = c.at(x, y); c.tag[i] == Ground || c.tag[i] == Wet) { c.a[PLAY][i] = 0; c.tag[i] = Air; }      // the drips of a cave that was dug away
        for (int y = std::max(c.y0, f); y < c.y0 + c.h; ++y) {
            const auto i = c.at(x, y);
            const int d = y - f, half = throat_half(q, y);
            if (c.tag[i] == Built || c.tag[i] == Skin || ((c.tag[i] == Air || c.tag[i] == Wet) && d > pile)) continue;                       // a cave in the old country stays, one under the cone was filled
            if (d > pile && d > flow) continue;
            P v = d == pile || d + 1 == pile ? ink::SOOT : bed(q, seed, u, y, fold);
            if (std::abs(u - q.mid()) < half + 74 && y > q.yc - 20 && v != ink::FACET) v = ink::DEEP;                       // baked and cracked round the conduit
            if (u > q.lake0 - 14 && u < q.lake1 + 40 && y < q.ys + 90) v = ink::DEEP;
            if (d < flow) v = d < 6 + R(noise1(seed, x, 11, 339) * 2) ? ROPE : d > flow - 5 ? CINDER : d < 11 + R(noise1(seed, x, 23, 346) * 3) ? ink::OBSIDIAN : ink::BASALT;
            else if (flow == 0 && d < 9 && (u < q.crest - 30 || u > q.end)) v = d < 3 && y > 390 + R(noise1(seed, x, 40, 340) * 26) ? ink::TURF : noise2(seed, x, y, 26, 7, 345) > 0.35 ? CINDER : ink::SOOT;
            c.a[PLAY][i] = v;
            c.tag[i] = v != ink::TURF ? Built : Ground;                                                                     // nothing grows on it
        }
    }
    // Behind the front of the mountain is more of it, and inside the crater its far side.
    for (int x = fdiv(std::max(c.x0, k.site.x0), 8) * 8; x < std::min(c.x0 + c.w, k.site.x1); x += 8) {
        const int u = U(x), w = std::min(8, k.site.x1 - x), l = std::max(x, k.site.x0);
        const bool in = u >= q.f0 - 8 && u <= (q.form == Breach ? q.lip : q.lip1);
        const int top = in ? far_rim(q, seed, u) : std::max(k.land.finished(x), k.land.finished(x + 7)) + 3;
        if (in) c.box(REAR, l, -kSky, w - (l - x), top + kSky, 0);
        c.box(REAR, l, std::min(top, k.land.finished(x) + 4), w - (l - x), kDepth + kSky, ink::DEEP);
        if (!in) continue;
        c.box(REAR, l, top, w - (l - x), 4, ink::SOOT);
        // The same rock again on the planes behind, a little lower: what falls off this wall falls off a mountain, not off a sheet of paper.
        c.box(MID, l, top + 14, w - (l - x), kDepth + kSky, ink::BASALT);
        if (u > q.f0 + 70 && u < q.lip - 40) c.box(FAR, l, top - 26, w - (l - x), kDepth + kSky, ink::SOOT);
    }
}
// Seen across the crater the old works stand in elevation: walls of arches, closer together towards the sides as on any round wall.
void far_wall(const Kit& k, const Crater& q) {
    if (!k.sees(q.f0 - 20, q.ya, q.lip1 - q.f0 + 40, kDepth)) return;
    std::vector<int> level;
    for (const auto& e : q.a) level.push_back(e.y);
    level.push_back(q.form == Lake ? q.floor : q.yc);
    const int e1 = q.form == Breach ? q.mid() + 60 : q.lip, half = (e1 - q.f0) / 2, m = q.f0 + half;
    const auto fx = [&](double t) { return m + R(t * (1.5 - 0.5 * t * t) * half); };
    for (std::size_t i = 0; i + 1 < level.size(); ++i) {
        const int y0 = level[i], h = level[i + 1] - y0;
        const bool great = i + 2 < level.size() || level.size() == 2;
        const int n = great ? 17 : 13, ah = R(h * (great ? 0.66 : 0.46));
        // the wall itself, only as far as the far rim stands above it
        for (int u = fdiv(q.f0, 8) * 8; u < e1; u += 8) { const int y = std::max(y0, far_rim(q, k.seed, k.p.flip ? u + 7 : u) + 14); if (y < y0 + h) k.p.box(REAR, u, y, 8, y0 + h - y, great ? ink::KILN : ink::SOOT); }
        if (far_rim(q, k.seed, m) + 10 < y0) k.p.box(REAR, q.f0, y0 - 4, e1 - q.f0, 5, ink::DRESS).box(REAR, q.f0, y0 + 1, e1 - q.f0, 3, ink::MATTE);
        for (int j = 0; j < n; ++j) {
            const double a = -1 + 2.0 * j / n, b = -1 + 2.0 * (j + 1) / n;
            const int l = fx(a), r = fx(b), w = r - l, base = y0 + h - 8;
            const auto g = hash(k.seed, j, static_cast<int64_t>(i), 341);
            if (w < 12 || far_rim(q, k.seed, (l + r) / 2) > base - ah - 10) continue;
            const int pier = std::max(3, w / (great ? 5 : 3)), aw = w - pier, c = (l + r) / 2, rise = std::min(aw / 2, ah / 2);
            k.p.box(REAR, l - pier / 2, y0 + 4, pier, h - 4, great ? ink::SOOT : ink::KILN);
            if (g % 7 == 0) continue;                                                                                 // walled up
            k.p.arc(REAR, c, base - ah + rise, aw / 2.0 + 3, rise + 3, 0, GRANITE, -1, 0).box(REAR, c - aw / 2, base - ah + rise, aw, ah - rise, ink::COALROCK).arc(REAR, c, base - ah + rise, aw / 2.0, rise, 0, ink::COALROCK, -1, 0);
            if (g % 11 == 1) k.p.box(REAR, c - aw / 5, base - 22, 5, 9, ink::LIT);
            else if (g % 7 == 2) k.p.box(REAR, c - aw / 2, base - ah / 3, aw, ah / 3, ink::MATTE);
        }
    }
    // A path cut in the bare rock over the top wall, and the ring main that goes right round the throat, just clear of the heat.
    if (level.size() > 1) {
        const int y0 = level[0] - 4;
        double u = m + half * 0.10, v = y0;
        for (int i = 0; i < 4; ++i) {
            const double e = u + (i % 2 ? -1 : 1) * (74 + static_cast<double>(hash(k.seed, i, 0, 355) % 50U)), w = v - 27;
            if (far_rim(q, k.seed, R(e)) + 16 > w || e < q.f0 + 90 || e > e1 - 60) break;
            k.p.line(REAR, u, v, e, w, 3, GRANITE).box(REAR, R(e) - 6, R(w) - 1, 12, 3, GRANITE);
            u = e; v = w;
        }
    }
    if (q.form == Lake) return;
    const int l = q.p0 - q.ledge - 6, r = q.p1 + q.ledge + 6, y = q.yc - 34;
    k.p.box(REAR, l, y, r - l, 15, ROLLED).box(REAR, l, y, r - l, 1, ink::EDGE).box(REAR, l, y + 14, r - l, 2, ink::IRON);
    for (int u = l + 20; u < r - 8; u += 44) k.p.box(REAR, u, y - 3, 5, 21, ink::MATTE).box(REAR, u + 20, y + 16, 5, 9, ink::BARE).box(REAR, u + 17, y + 24, 11, 3, ink::IRON);
}
// Firebrick from the coping down to where the rock is hot enough to hold by itself, in a jacket of basalt columns and iron hoops.
void throat(const Kit& k, const Crater& q) {
    const int span = q.p1 - q.p0;
    if (!k.sees(q.p0 - 160, q.yc - 40, span + 320, kDepth)) return;
    if (q.form == Lake) return;
    const auto side = [&](int m, int half, int off, int w, int y, P v) { k.p.box(PLAY, m - half - off - w, y, w, 1, v).box(PLAY, m + half + off, y, w, 1, v); };
    for (int y = q.yc; y < kDepth; ++y) {
        const int half = throat_half(q, y), m = throat_middle(q, k.seed, y);
        if (y < q.yl + 128) {
            if (y > q.yc + 8 && y < q.yl + 64) side(m, half, 16, 20, y, (y - q.yc) % 27 < 3 ? ink::IRON : ink::BASALT);
            side(m, half, 0, 16, y, ink::FIREBRICK);
            if (std::abs(y - q.yl) < 11) side(m, half, 0, 5, y, SHIELD);
        } else side(m, half, 0, 14, y, ink::DEEP);
        k.p.box(PLAY, m - half, y, 2 * half, 1, y < q.yl ? 0 : LAVA, y < q.yl ? Air : Wet);
    }
    for (const int d : {-1, 1}) {                                                                                     // the coping, a walk round the rim of it, and its rail
        const int u = d < 0 ? q.p0 - q.ledge - 2 : q.p1 - 3;
        k.p.box(PLAY, u, q.yc, q.ledge + 5, 9, ink::DRESS).box(PLAY, u, q.yc + 9, q.ledge + 5, 2, ink::IRON);
        rail(k, REAR, d < 0 ? q.p0 - q.ledge + 6 : q.p1 + 2, q.yc, q.ledge - 8, 10);
    }
}
// Behind the lining, on the wet side: a vault that runs right round the throat with the ring main in it, and a pane to look at the lava through.
void coolant_gallery(const Kit& k, const Crater& q) {
    const int w = std::max(38, R(q.ledge * 1.7)), u1 = q.p0 - 40, u0 = u1 - w, y0 = q.yc + 14, y1 = y0 + 48;
    if (!k.sees(u0 - 40, y0 - 30, w + 100, 110)) return;
    k.p.box(PLAY, u0 - 12, y0 - 5, w + 24, y1 - y0 + 15, ink::KILN);
    for (int u = u0; u < u1; ++u) { const double v = (u + 0.5 - (u0 + u1) / 2.0) / (w / 2.0); const int d = R(20 * (1 - std::sqrt(std::max(0.0, 1 - v * v)))); k.p.box(PLAY, u, y0 + d - 5, 1, 5, ink::BLUE).clear(u, y0 + d, 1, y1 - y0 - d); }
    k.p.box(REAR, u0, y0, w, y1 - y0, ink::GLAZE).box(REAR, u0, y1 - 8, w, 8, ink::SOOT).box(REAR, u0, y0, 8, y1 - y0, ink::SOOT).box(PLAY, u0, y1, w, 3, ink::DRESS);
    k.p.box(REAR, u0 + 8, y0 + 15, w - 8, 17, ROLLED).box(REAR, u0 + 8, y0 + 15, w - 8, 2, ink::EDGE).box(REAR, u0 + 8, y0 + 31, w - 8, 1, ink::IRON);
    for (int u = u0 + 14; u < u1 - 6; u += 19) k.p.box(REAR, u, y0 + 12, 4, 23, ink::MATTE);
    valve(k, REAR, u0 + 14, y1 - 10, 6);
    k.p.box(REAR, u0 + w / 2 - 6, y0 + 4, 12, 3, ink::MATTE).box(REAR, u0 + w / 2 - 4, y0 + 7, 8, 1, ink::WHITE);
    if (q.form == Vent) k.p.box(PLAY, u1 - 2, q.yl - 18, q.p0 - u1 + 2, 14, ink::IRON).clear(u1 - 2, q.yl - 15, q.p0 - u1 - 6, 8).box(REAR, u1 - 2, q.yl - 15, q.p0 - u1 + 2, 8, ink::KILN).box(PLAY, q.p0 - 8, q.yl - 15, 5, 8, look(240, 67)).clear(q.p0 - 3, q.yl - 15, 3, 8);
}
// The old engineers let the mountain overflow on purpose, and only one way: through a tap hole in the lining and down a runner into a pit
// bedded with snow. Lava on snow freezes right through and plugs the runner by itself; a tank with a fusible floor hangs over it in case it does not.
// Whoever came later put a refuge behind the pit, with air of its own.
int frost_lock(const Kit& k, const Crater& q) {
    const int len = std::max(70, R(q.ledge * 3.4)), x1 = q.p1 + 16 + len, pit = 72, w = 124, tap = q.yl + 14, roof_ = tap - 2, x2 = x1 + pit, sill = q.yl + 62, u = x2 + 14, e = u + w;
    if (!k.sees(q.p1 - 10, q.yc, e - q.p1 + 80, 200)) return e;
    const P ring = ink::BLUE;
    k.p.box(PLAY, q.p1 + 16, roof_ - 8, len + 6, 8, ring).box(PLAY, x1 - 8, roof_ - 12, pit + 22, 130, ink::DRESS);
    for (int v = 0; v < len + 1; ++v) { const int f = tap + 15 + v * 20 / len; k.p.clear(q.p1 + 16 + v, roof_, 1, f - roof_).box(REAR, q.p1 + 16 + v, roof_, 1, f - roof_, ink::KILN).box(PLAY, q.p1 + 16 + v, f, 1, 9, ink::FIREBRICK); }
    k.p.box(PLAY, q.p1, tap - 4, 18, 4, ink::IRON).box(PLAY, q.p1 + 5, tap + 15, 13, 4, ink::IRON).box(PLAY, q.p1 + 16, tap - 2, 4, 17, ink::HAZARD);                      // the tap hole, shut with a plate behind its brick
    k.p.clear(x1, roof_, pit, 96).box(REAR, x1, roof_, pit, 96, ink::SLATE).box(REAR, x1, roof_, pit, 4, ink::SOOT);
    k.p.box(PLAY, x1, roof_ + 52, pit, 44, SNOW, Fill).box(PLAY, x1 - 2, roof_ + 96, pit + 4, 8, ink::DRESS);
    if (k.land.s.water > 0) {
        k.p.box(PLAY, x1 - 6, roof_ - 26, pit + 12, 26, WELD).box(PLAY, x1, roof_ - 21, pit, 16, ink::WATER, Wet).box(PLAY, x1 + 16, roof_ - 5, pit - 32, 5, FUSIBLE).box(PLAY, x1 - 8, roof_ - 27, pit + 16, 2, ink::IRON);
        for (int a = x1 + 2; a < x1 + pit; a += 14) k.p.box(PLAY, a, roof_ - 25, 1, 3, ink::EDGE);
    }
    // the bulkhead, its door, and the room behind it
    k.p.box(PLAY, x2, roof_ - 12, 14, 116, ink::CONC).box(PLAY, x2 + 3, sill - 34, 8, 34, ARMOUR).box(PLAY, x2, sill - 36, 14, 2, ink::HAZARD).box(PLAY, x2 - 1, sill, 16, 3, ink::SCORED);
    k.p.box(PLAY, u - 1, sill - 62, w + 13, 74, ink::CONC).box(PLAY, u - 1, sill - 62, w + 13, 2, ink::SOOT).clear(u, sill - 52, w, 52).box(REAR, u, sill - 52, w, 52, ink::CONC).box(REAR, u, sill - 16, w, 14, ink::MATTE).box(REAR, u, sill - 52, w, 4, ink::SOOT).box(PLAY, u, sill, w, 2, ink::PALE);
    for (int i = 0; i < 2; ++i) k.p.box(REAR, u + 8, sill - 16 - i * 17, 36, 3, ink::IRON).box(REAR, u + 9, sill - 20 - i * 17, 34, 4, i == 0 ? ink::NAVY : ink::BONE).box(REAR, u + 9, sill - 21 - i * 17, 7, 2, ink::BONE);          // bunks
    k.p.box(REAR, u + 7, sill - 44, 2, 42, ink::IRON).box(REAR, u + 44, sill - 44, 2, 42, ink::IRON);
    for (int i = 0; i < 4; ++i) k.p.box(REAR, u + 56 + i * 9, sill - 32, 7, 30, i % 2 == 0 ? ink::BAND : ink::ZINC).arc(REAR, u + 59.5 + i * 9, sill - 32, 3.5, 4, 0, ink::EDGE, -1, 0).box(REAR, u + 58 + i * 9, sill - 39, 3, 3, ink::BRASS);      // air
    k.p.box(REAR, u + 56, sill - 41, 36, 2, ink::BARE).box(REAR, u + 50, sill - 47, 14, 3, ink::MATTE).box(REAR, u + 53, sill - 44, 8, 1, ink::WHITE).box(REAR, u + 24, sill - 48, 5, 3, ink::LRED);
    const int up = e - 24;                                                                                            // the way out: up into the vaults behind the lowest wall
    k.p.box(PLAY, up - 5, q.yc + 8, 28, sill - 52 - q.yc - 8, ink::CONC).clear(up, q.yc + 8, 18, sill - 50 - q.yc).box(REAR, up, q.yc + 8, 18, sill - 50 - q.yc, ink::SOOT);
    ladder(k, REAR, up + 5, q.yc + 2, sill - q.yc - 4);
    return e;
}
// The lake on the rim, the dam between it and the drop, and the well that leads its water down to the outlet in the crater wall.
void rim_lake(const Kit& k, const Crater& q) {
    if (!q.lake()) return;
    const int bed_ = q.ys + 58, top = q.ys + 9, well = q.lake1 - 30, w = 24;
    if (!k.sees(q.lake0 - 60, q.ys - 40, q.f0 - q.lake0 + 120, q.outlet - q.ys + 100)) return;
    const auto depth_at = [&](int u) { const double t = clamp01((u - q.lake0) / 46.0); return top + R((bed_ - top) * smooth(t)) + R(noise1(k.seed, u, 17, 342) * 2 * t); };
    for (int u = q.lake0 - 6; u < q.lake1; ++u) {
        const int d = std::max(top + 2, depth_at(u));
        if (u >= q.lake0) k.p.box(PLAY, u, q.ys - 3, 1, d - q.ys + 3, 0).box(REAR, u, q.ys + 2, 1, d - q.ys, ink::SLATE);
        if (u >= q.lake0 && k.land.s.water > 0) k.p.box(PLAY, u, top, 1, d - top, ink::WATER, Wet);
        k.p.box(PLAY, u, d, 1, 7, u % 23 < 9 ? ink::FACET : ink::DEEP);
    }
    // the dam: dressed stone outside, rubble within, stepped on the side that is pushed
    k.p.poly(PLAY, {{q.lake1 + 0.0, q.ys - 7.0}, {q.lake1 + 22.0, q.ys - 7.0}, {q.lake1 + 30.0, bed_ + 14.0}, {q.lake1 - 0.0, bed_ + 14.0}}, ink::BLUE).box(PLAY, q.lake1 - 3, q.ys - 11, 29, 5, ink::DRESS);
    for (int i = 0; i < 3; ++i) k.p.box(PLAY, q.lake1 + 2, q.ys + 6 + i * 17, 24, 2, ink::DRESS);
    // the well and the culvert
    const int c = q.outlet;
    k.p.box(PLAY, well - 7, bed_ - 2, w + 14, c - bed_ + 22, ink::BLUE).box(PLAY, well - 7, c - 20, q.f0 - well + 7, 40, ink::BLUE);
    k.p.box(PLAY, well, bed_ - 3, w, c + 12 - bed_ + 3, k.land.s.water > 0 ? ink::WATER : P{0}, k.land.s.water > 0 ? Wet : Air).box(PLAY, well, c - 12, q.f0 - 12 - well, 24, k.land.s.water > 0 ? ink::WATER : P{0}, k.land.s.water > 0 ? Wet : Air);
    k.p.box(REAR, well, bed_, w, c + 12 - bed_, ink::SLATE).box(REAR, well, c - 12, q.f0 - well, 24, ink::SLATE);
    for (int u = well - 2; u < well + w + 2; u += 5) k.p.box(PLAY, u, bed_ - 12, 1, 12, ink::IRON);                       // a screen, or the first dead goat ends the works
    // The head gate is kept shut and the main below it full: one charge drowns the vent, and the lake is still there for the next.
    k.p.box(PLAY, well - 7, bed_ - 3, w + 14, 7, ink::IRON).box(PLAY, well - 7, bed_ - 3, w + 14, 1, ink::EDGE).box(PLAY, well + w / 2 - 5, bed_ - 6, 10, 4, ink::BRASS);
    k.p.box(REAR, well + w / 2 - 1, q.ys - 24, 2, bed_ - q.ys + 20, ink::BARE).ring(REAR, well + w / 2, q.ys - 26, 9, 2, ink::OXIDE).box(REAR, well + w / 2 - 9, q.ys - 27, 18, 1, ink::OXIDE).box(REAR, well + w / 2 - 12, q.ys - 12, 24, 3, ink::MATTE).box(REAR, well + w / 2 + 8, q.ys - 12, 40, 2, ink::GRATE);
    k.p.box(PLAY, q.f0 - 12, c - 18, 9, 36, ink::IRON).box(PLAY, q.f0 - 3, c - 21, 5, 42, ink::MATTE);                    // shut with a blank flange until a pipe is led from it
}
// A road through the low lip, from the vaults to the open flank.
void lip_road(const Kit& k, const Crater& q) {
    if (q.b.empty() || q.form != Vent) return;
    const int y = q.b.back().y, from = q.lip + 120;
    int u = from + 40;
    while (u < q.L - 40 && k.finished(u) < y - 44) u += 4;
    if (u - from < 60 || u >= q.L - 40 || !k.sees(from - 20, y - 90, u - from + 80, 130)) return;
    k.p.box(PLAY, from, y - 47, u - from + 6, 56, ink::KILN).clear(from, y - 40, u - from + 6, 40).box(REAR, from, y - 40, u - from + 6, 40, ink::SOOT).box(REAR, from, y - 6, u - from + 6, 6, ink::MATTE).box(PLAY, from, y, u - from + 6, 3, ink::DRESS);
    for (int a = from + 26; a < u; a += 58) k.p.box(REAR, a, y - 40, 8, 40, ink::KILN).box(REAR, a + 26, y - 38, 10, 3, ink::MATTE).box(REAR, a + 28, y - 35, 6, 1, k.s.lamp);
    k.p.box(PLAY, u - 14, y - 60, 24, 62, ink::BLUE).box(PLAY, u - 18, y - 65, 32, 6, ink::DRESS).box(PLAY, u - 6, y - 38, 8, 38, ink::HAZARD).box(PLAY, u - 4, y - 38, 4, 38, ink::MATTE).box(PLAY, u - 16, y, 30, 7, ink::DRESS);
    k.p.box(PLAY, from + (u - from) / 2 - 7, y - 40, 14, 40, ink::KILN).box(PLAY, from + (u - from) / 2 - 4, y - 32, 8, 32, ink::MATTE);
}
// ---- the drowned crater. A lake lies on the rubble that stopped the vent; in the middle the old lining stands out of it as a dry shaft,
// with a plug at its foot and the mountain under the plug.
void drowned(const Kit& k, const Crater& q) {
    if (q.form != Lake) return;
    const int m = q.mid(), half = q.neck / 2, top = q.water - 40, foot = q.plug, edge0 = q.a.back().u1, edge1 = q.b.front().u0;
    const bool wet = k.land.s.water > 0;
    if (!k.sees(edge0 - 60, top - 60, edge1 - edge0 + 120, kDepth)) return;
    struct { P wall, coping; } const o{ink::BLUE, ink::DRESS};
    // the lake, on a bed of rubble and drowned masonry
    for (int u = edge0; u < edge1; ++u) {
        const double t = std::min(u - edge0, edge1 - u) / 70.0;
        const int d = q.floor - R(46 * (1 - smooth(clamp01(t)))) + R(noise1(k.seed, u, 31, 347) * 6 + noise1(k.seed, u, 9, 348) * 2);
        k.p.box(PLAY, u, q.water - 26, 1, d - q.water + 26, 0, Air);
        if (wet) k.p.box(PLAY, u, q.water, 1, d - q.water, ink::WATER, Wet);
        k.p.box(PLAY, u, d, 1, std::max(9 + u % 5, q.floor + 9 - d), u % 13 < 7 ? ink::FACET : GRANITE);
    }
    for (int i = 0; i < 3; ++i) for (const int d : {-1, 1}) {                                                  // stumps of the lower vaults, still standing in it
        const int c = m + d * (half + 70 + i * 66 + static_cast<int>(hash(k.seed, i, d, 349) % 17U)), h = 26 + static_cast<int>(hash(k.seed, i, d, 350) % 44U);
        if (c < edge0 + 40 || c > edge1 - 40 || (hash(k.seed, i, d, 351) & 3U) == 0U) continue;
        k.p.box(PLAY, c - 9, q.floor - h, 18, h + 12, GRANITE).box(PLAY, c - 13, q.floor - h - 5, 26, 6, o.coping);
        if (h > 48) k.p.line(PLAY, c + d * 8, q.floor - h + 2, c + d * 34, q.floor - h - 14, 8, GRANITE);
    }
    // the shaft: brick on the inside, stone on the outside, iron hoops, and floors for the pumps
    k.p.poly(PLAY, {{m - half - 22.0, top + 0.0}, {m + half + 22.0, top + 0.0}, {m + half + 34.0, q.floor + 14.0}, {m + half + 26.0, foot + 0.0}, {m - half - 26.0, foot + 0.0}, {m - half - 34.0, q.floor + 14.0}}, o.wall).box(PLAY, m - half - 9, top, 2 * half + 18, foot - top, ink::FIREBRICK);
    for (int y = top + 22; y < foot - 10; y += 38) k.p.box(PLAY, m - half - 26, y, 26, 4, ink::IRON).box(PLAY, m + half, y, 26, 4, ink::IRON);
    k.p.clear(m - half, top, 2 * half, foot - top).box(REAR, m - half, top, 2 * half, foot - top, ink::KILN).box(REAR, m - half, top, 12, foot - top, ink::SOOT).box(REAR, m + half - 12, top, 12, foot - top, ink::SOOT);
    k.p.box(PLAY, m - half - 30, top - 6, 60 + 2 * half, 8, o.coping).box(PLAY, m - half, top - 6, 2 * half, 3, ink::GRATE).box(PLAY, m - half, top - 3, 2 * half, 5, ink::IRON);
    const int n = std::max(1, (foot - top) / 92);
    for (int i = 1; i <= n; ++i) {
        const int y = top + (foot - top) * i / (n + 1), gap = i % 2 ? 1 : -1;
        const int l = gap > 0 ? m - half : m - half + 30, w = 2 * half - 30;
        k.p.box(PLAY, l, y, w, 3, ink::GRATE).box(PLAY, l, y + 3, w, 6, ink::BONE).box(PLAY, gap > 0 ? l : l + w - 9, y + 9, 9, 7, o.wall);
        motor(k, l + 10, y, i % 2 ? ink::BAND : ink::VERDI); if (w > 108) motor(k, l + 62, y, ink::NAVY);
        rail(k, REAR, l, y, w, 10); for (const int c : {l + 18, l + w - 24}) k.p.box(REAR, c, y - 54, 1, 6, ink::IRON).box(REAR, c - 6, y - 48, 13, 3, ink::MATTE).box(REAR, c - 4, y - 45, 9, 1, i == n ? ink::LAMP : ink::WHITE);
        ladder(k, REAR, gap > 0 ? m + half - 22 : m - half + 12, y - (foot - top) / (n + 1) + 9, (foot - top) / (n + 1));
    }
    pipe_v(k, REAR, m - 13, top, foot - top - 18, 13, ink::VERDI, 40); pipe_v(k, REAR, m + 5, top, foot - top - 18, 13, ink::COPPER, 40);
    ladder(k, REAR, m + half - 22, foot - (foot - top) / (n + 1), (foot - top) / (n + 1) - 2);
    // the plug, what is under it, and one narrow pane to watch it through
    const int cap = 46;
    k.p.box(PLAY, m - half - 34, foot, 2 * half + 68, cap, ink::DRESS).box(PLAY, m - half - 34, foot + cap - 12, 2 * half + 68, 12, ink::FIREBRICK).box(PLAY, m - half, foot, 2 * half, 3, ink::PALE);
    for (int u = m - half - 20; u < m + half + 20; u += 21) k.p.box(PLAY, u, foot + 9, 9, 4, ink::IRON);
    for (int y = foot + cap; y < kDepth; ++y) {
        const double t = clamp01((y - foot - cap) / 110.0);
        const int h = R(mixd(half + 10, 26, smooth(t)) + noise1(k.seed, y, 40, 352) * 4), c = m + R(noise1(k.seed, y, 90, 336) * 22 * t);
        const bool gas = y < foot + cap + 16;                                                                  // it has sunk a little since
        k.p.box(PLAY, c - h - 15, y, 2 * h + 30, 1, y < foot + cap + 90 ? ink::FIREBRICK : ink::DEEP).box(PLAY, c - h, y, 2 * h, 1, gas ? P{0} : LAVA, gas ? Air : Wet);
    }
    k.p.box(PLAY, m + half + 10, foot + 4, 9, cap - 6, ink::IRON);
}
// What the flow left of the wall it went through: broken vaults, up to their springing in it.
void broken_vaults(const Kit& k, const Crater& q) {
    if (q.form != Breach) return;
    const int from = q.p1 + q.ledge + 46, to = q.lip - 120;
    for (int i = 0; i < 4; ++i) {
        const auto h = hash(k.seed, i, 0, 353);
        const int u = i < 3 ? from + (to - from) * (2 * i + 1) / 6 + static_cast<int>(h % 31U) - 15 : q.lip1 + 150 + static_cast<int>(h % 40U), w = 58 + static_cast<int>(h >> 8 & 31U), g = k.finished(u + w / 2), up = 40 + static_cast<int>(h >> 16 & 31U), pier = 15;
        if (to - from < 120 || (h >> 24 & 3U) == 0U || !k.sees(u - 40, g - up - 60, w + 100, up + 120)) continue;
        const int left = (h >> 28 & 1U) != 0U ? 0 : 1;                                                              // one pier went, and took half the arch with it
        k.p.box(PLAY, left == 0 ? u : u + w - pier, g - up, pier, std::max(k.finished(left == 0 ? u + 8 : u + w - 8), g) - g + up + 24, GRANITE).box(PLAY, left == 0 ? u - 3 : u + w - pier - 3, g - up - 4, pier + 6, 5, ink::DRESS);
        for (int v = 0; v < w * 6 / 10; ++v) {
            const double s = 1 - static_cast<double>(v) / (w / 2.0);
            const int a = left == 0 ? u + pier + v : u + w - pier - 1 - v, y = g - up + 2 - R((w / 2.6) * std::sqrt(std::max(0.0, 1 - s * s)));
            k.p.box(PLAY, a, y - 13 - static_cast<int>(hash(k.seed, v / 5, i, 354) % 7U), 1, 20 + static_cast<int>(hash(k.seed, v / 5, i, 354) % 7U), v % 9 == 0 ? ink::DRESS : ink::BLUE);
        }
        const int s = left == 0 ? u + w - pier : u, gs = std::max(k.finished(s + 2), k.finished(s + pier - 2));
        k.p.box(PLAY, s, gs - 12, pier, 30, GRANITE);
    }
}
// ---- what is behind the walls. Each room is for one thing, has one light where somebody works, and is dark elsewhere.
enum class Nook : std::uint8_t { Quarters, Study, Armoury, Dock, Coolers, Boilers, Turbine, Work, Store, Archive, Mess, Pumps, Dark };
const std::vector<std::pair<const char*, Nook>>& nook_names() {
    static const std::vector<std::pair<const char*, Nook>> n{{"quarters", Nook::Quarters}, {"study", Nook::Study}, {"armoury", Nook::Armoury}, {"dock", Nook::Dock}, {"coolers", Nook::Coolers}, {"boilers", Nook::Boilers}, {"turbine", Nook::Turbine}, {"work", Nook::Work}, {"store", Nook::Store}, {"archive", Nook::Archive}, {"mess", Nook::Mess}, {"pumps", Nook::Pumps}, {"dark", Nook::Dark}};
    return n;
}
Nook nook_named(const std::string& s, Nook otherwise) { for (const auto& [n, v] : nook_names()) if (s == n) return v; return otherwise; }
void hung_lamp(const Kit& k, int c, int y, int drop, bool cool) { k.p.box(REAR, c, y, 1, drop, ink::IRON).box(REAR, c - 5, y + drop, 11, 3, ink::MATTE).box(REAR, c - 3, y + drop + 3, 7, 1, cool ? ink::WHITE : ink::LAMP); }
void gauge(const Kit& k, int c, int y, int r) { k.p.disc(REAR, c, y, r, ink::BONE).ring(REAR, c, y, r, 2, ink::BRASS).line(REAR, c, y, c + r * 0.5, y - r * 0.5, 1, ink::OXIDE); }
// Something low and heavy that goes out through the lip when it has to.
void crawler(const Kit& k, int u, int y, P body) {
    k.p.box(REAR, u + 2, y - 13, 82, 12, ink::RUBBER).box(REAR, u + 2, y - 14, 82, 2, ink::IRON);
    for (int i = 0; i < 6; ++i) k.p.disc(REAR, u + 10 + i * 13, y - 7, 5, ink::BARE).disc(REAR, u + 10 + i * 13, y - 7, 2, ink::IRON);
    k.p.poly(REAR, {{u + 0.0, y - 15.0}, {u + 6.0, y - 27.0}, {u + 60.0, y - 27.0}, {u + 66.0, y - 40.0}, {u + 82.0, y - 40.0}, {u + 88.0, y - 15.0}}, body).box(REAR, u + 6, y - 27, 54, 2, ink::EDGE).box(REAR, u + 68, y - 36, 14, 7, ink::PANE).box(REAR, u + 14, y - 23, 30, 2, ink::IRON).box(REAR, u + 86, y - 22, 3, 3, ink::LIT);
    k.p.box(REAR, u + 20, y - 34, 22, 7, ink::MATTE).box(REAR, u + 41, y - 32, 14, 2, ink::BARE);
}
void nook(const Kit& k, int u, int y, int w, int h, Nook kind, uint64_t seed) {
    if (!k.sees(u - 20, y - 20, w + 40, h + 40) || w < 16 || h < 24) return;
    if (h > 82 && (kind == Nook::Quarters || kind == Nook::Study || kind == Nook::Mess || kind == Nook::Armoury || kind == Nook::Work)) {
        // Too high to live in as it is: somebody put a timber floor half way up.
        const int low = std::min(50, h / 2), mid = y + h - low;
        nook(k, u, y, w, h - low - 4, kind == Nook::Quarters ? Nook::Archive : kind == Nook::Mess ? Nook::Quarters : Nook::Store, seed ^ 11);
        nook(k, u, mid, w, low, kind, seed);
        k.p.box(REAR, u, mid - 4, w, 4, ink::OAK).box(REAR, u, mid, w, 2, ink::TAR);
        for (int a = u + 12; a < u + w - 6; a += 34) k.p.box(REAR, a, mid + 2, 3, 6, ink::OAK);
        ladder(k, REAR, u + w * 2 / 3, mid - 12, low + 8);
        return;
    }
    Rng r(seed);
    const int f = y + h, c = u + w / 2;
    const auto wall_ = [&](P back, P dado, int high) { k.p.box(REAR, u, y, w, h, back).box(REAR, u, f - high, w, high, dado).box(REAR, u, f - high - 1, w, 1, ink::IRON).box(REAR, u, y, w, 5, ink::SOOT).box(REAR, u, y + 5, 5, h - 5, ink::SOOT); };
    switch (kind) {
    case Nook::Quarters: {
        wall_(look(81, 55), ink::WALNUT, 15);
        const int n = std::max(1, (w - 8) / 40);
        for (int i = 0; i < n; ++i) { const int a = u + 7 + i * 40; if (a + 30 > u + w) break; for (int j = 0; j < (h > 44 ? 2 : 1); ++j) k.p.box(REAR, a, f - 12 - j * 17, 28, 2, ink::OAK).box(REAR, a + 1, f - 15 - j * 17, 26, 3, (i + j) % 2 ? ink::OXIDE : ink::NAVY).box(REAR, a + 1, f - 16 - j * 17, 6, 2, ink::BONE); k.p.box(REAR, a - 1, f - (h > 44 ? 34 : 18), 1, h > 44 ? 32 : 16, ink::TAR).box(REAR, a + 28, f - (h > 44 ? 34 : 18), 1, h > 44 ? 32 : 16, ink::TAR); }
        hung_lamp(k, u + w - 14, y + 4, 9, false);
        break;
    }
    case Nook::Study: {
        wall_(ink::WALNUT, ink::TAR, 12);
        shelf(k, u + w - 38, f - 2, 32, std::min(h - 10, 42), r.next());
        k.p.box(REAR, u + 12, f - 14, 30, 3, ink::PINE).box(REAR, u + 14, f - 11, 3, 9, ink::TAR).box(REAR, u + 37, f - 11, 3, 9, ink::TAR).box(REAR, u + 20, f - 17, 8, 3, ink::BONE).box(REAR, u + 5, f - 18, 4, 16, ink::OXIDE).box(REAR, u + 5, f - 9, 10, 3, ink::OXIDE).box(REAR, u + 33, f - 22, 1, 8, ink::BRASS).box(REAR, u + 30, f - 23, 6, 2, ink::GLAZE).box(REAR, u + 31, f - 21, 4, 1, ink::LAMP);
        if (h > 40) k.p.frame(REAR, u + 14, y + 10, 24, 14, 2, ink::BRASS).box(REAR, u + 16, y + 12, 20, 10, ink::OXIDE).poly(REAR, {{u + 18.0, y + 22.0}, {u + 26.0, y + 14.0}, {u + 34.0, y + 22.0}}, ink::COALROCK);
        break;
    }
    case Nook::Armoury: {
        wall_(ink::SOOT, ink::MATTE, 13);
        for (int a = u + 9; a + 7 < u + w - 8; a += 9) k.p.box(REAR, a, f - 32, 2, 24, ink::BARE).box(REAR, a - 1, f - 16, 4, 9, ink::OAK).box(REAR, a, f - 33, 2, 2, ink::EDGE);
        k.p.box(REAR, u + 6, f - 29, w - 14, 2, ink::IRON).box(REAR, u + 6, f - 9, w - 14, 3, ink::IRON);
        if (h > 52) { for (int a = u + 10; a + 16 < u + w - 8; a += 22) k.p.arc(REAR, a + 8, f - 42, 7, 6, 0, ink::RUST, -1, 0.5).box(REAR, a + 3, f - 43, 10, 2, ink::PANE); k.p.box(REAR, u + 6, f - 38, w - 14, 2, ink::OAK); }
        hung_lamp(k, c, y + 4, 6, true);
        break;
    }
    case Nook::Dock: {
        wall_(ink::KILN, ink::SOOT, 20);
        k.p.box(REAR, u, y + 14, w, 5, ink::MATTE).box(REAR, u, y + 14, w, 1, ink::EDGE).box(REAR, c + 18, y + 10, 16, 10, ink::OXIDE).box(REAR, c + 25, y + 20, 1, std::max(2, h - 74), ink::IRON);
        if (w > 100) crawler(k, u + (w - 92) / 2 - 4, f - 2, seed % 2 == 0 ? ink::OXIDE : ink::BAND); else crates(k, u + 8, f - 2, w - 16, r.next());
        k.p.box(REAR, u + 6, f - 4, w - 12, 2, ink::HAZARD);
        hung_lamp(k, u + 22, y + 6, 14, false);
        break;
    }
    case Nook::Coolers: {                                                        // the main, split into tubes, with cold water running over them
        wall_(ink::GLAZE, ink::SOOT, 9);
        k.p.box(REAR, u, y + 9, w, 9, ROLLED).box(REAR, u, y + 9, w, 1, ink::EDGE);
        for (int a = u + 10; a + 26 < u + w; a += 34) { k.p.box(REAR, a, f - 30, 24, 24, ink::ZINC).box(REAR, a, f - 30, 24, 2, ink::EDGE); for (int j = 3; j < 23; j += 4) k.p.box(REAR, a + j, f - 27, 2, 20, ink::COPPER); k.p.box(REAR, a + 9, y + 18, 6, h - 46, ink::BARE); }
        hung_lamp(k, u + w - 12, y + 18, 3, true);
        break;
    }
    case Nook::Boilers: wall_(ink::KILN, ink::SOOT, 12); if (h > 66) hung_boiler(k, u + 4, y + 2, w - 8, h - 4); else if (w >= 66) boiler(k, c - 30, f - 2); pipe_h(k, REAR, u, y + 7, w, 6, ink::BARE); break;
    case Nook::Turbine: wall_(ink::KILN, ink::GLAZE, 16); if (h > 70 && w >= 92) generator(k, c - 43, f - 2, h - 14, ink::NAVY); else if (w >= 74) turbine(k, c - 33, f - 2); pipe_h(k, REAR, u, y + 8, w, 9, ink::ZINC); hung_lamp(k, u + 12, y + 17, 5, false); break;
    case Nook::Work: wall_(ink::KILN, ink::SOOT, 14); for (int a = u + 8, i = 0; a + 42 < u + w; a += 50, ++i) if (i % 2 == 0) bench(k, a, f - 2, 40); else shelf(k, a, f - 2, 34, std::min(h - 12, 36), r.next()); break;
    case Nook::Store: wall_(ink::SOOT, ink::KILN, 12); crates(k, u + 6, f - 2, w - 10, r.next()); break;
    case Nook::Archive: wall_(ink::SOOT, ink::TAR, 10); for (int a = u + 8; a + 30 < u + w; a += 38) shelf(k, a, f - 2, 32, std::min(h - 12, 60), r.next()); hung_lamp(k, c, y + 4, 8, false); break;
    case Nook::Mess: wall_(ink::BRICK, ink::GLAZE, 15); if (w > 50) k.p.box(REAR, u + 10, f - 14, w - 48, 3, ink::PINE).box(REAR, u + 14, f - 11, 3, 9, ink::IRON).box(REAR, u + w - 46, f - 11, 3, 9, ink::IRON).box(REAR, u + 8, f - 8, w - 44, 2, ink::OAK); k.p.box(REAR, u + w - 30, f - 30, 22, 28, ink::BARE).box(REAR, u + w - 27, f - 14, 10, 7, ink::LAMP).box(REAR, u + w - 22, y + 4, 5, h - 34, ink::RUST); hung_lamp(k, u + std::max(10, w / 3), y + 4, 9, false); break;
    case Nook::Pumps: wall_(ink::GLAZE, ink::SOOT, 12); for (int a = u + 6; a + 46 < u + w; a += 56) motor(k, a, f - 2, ink::NAVY); pipe_h(k, REAR, u, y + 8, w, 8, ROLLED); break;
    case Nook::Dark: k.p.box(REAR, u, y, w, h, ink::SOOT).box(REAR, u, y, w, 8, ink::COALROCK); break;
    }
}
// Old construction in the manner of its period. What came later is steel in every period.
struct Old { P wall, ring, coping, fill; };
Old old_of(const Kit& k) {
    if (k.s.era == Era::Masonry) return {GRANITE, ink::BLUE, ink::DRESS, ink::KILN};
    if (k.s.hold == ink::LIME) return {ink::LIME, ink::BLUE, ink::DRESS, ink::GLAZE};
    if (k.s.era == Era::Civic) return {ink::BRICK, ink::DRESS, ink::DRESS, ink::KILN};
    return {ink::BOARD, ink::SOOT, ink::PALE, ink::SOOT};
}
// What stands under a pier: a pad keyed into the rock where a crater was cut to it, and the ordinary footing of its period anywhere else.
void seat(const Kit& k, int c, int y, int load) {
    if (k.land.c.kinds[static_cast<std::size_t>(k.site.kind)].landform != "caldera") { ground_line(k, c, y, load); return; }
    k.p.box(PLAY, c - 6 - load, y, 12 + 2 * load, 7, ink::DRESS).box(PLAY, c - 2 - load, y + 7, 4 + 2 * load, 8, GRANITE);
}
// ---- the wall that holds a bench, and the vaults it is made of. They run round the crater; here they are cut across, so every one shows
// as an arch between two piers. `dir`: which way they go into the ground. Freestanding, it is a solid base to build on.
struct Vaults { int face, dir, top, foot, deep; std::vector<int> pier; std::vector<int> floor; int thick; int use; Nook front; bool cut; };
// What a row of vaults is for. One after another, so that no two neighbours are the same.
Nook programme(int use, int i) {
    constexpr std::array<std::array<Nook, 5>, 4> list{{{Nook::Quarters, Nook::Mess, Nook::Dark, Nook::Study, Nook::Quarters}, {Nook::Boilers, Nook::Pumps, Nook::Dark, Nook::Coolers, Nook::Work}, {Nook::Store, Nook::Archive, Nook::Dark, Nook::Work, Nook::Store}, {Nook::Armoury, Nook::Store, Nook::Work, Nook::Dark, Nook::Archive}}};
    return list[static_cast<std::size_t>(use)][static_cast<std::size_t>(i % 5)];
}
void vaults_of(Vaults& q, int bay, Rng& r) {
    q.thick = std::clamp(bay / 5, 12, 20);
    int a = 14;
    q.pier.push_back(0);
    while (true) { a += R(bay * r.range(0.66, 1.42)); if (a > q.deep - q.thick - 26) break; q.pier.push_back(a); a += q.thick; }
    q.pier.push_back(q.deep);
}
void draw_vaults(const Kit& k, const Vaults& q, uint64_t seed) {
    const auto o = old_of(k);
    const int d = q.dir, H = q.foot - q.top;
    if (!k.sees(d < 0 ? q.face - q.deep - 40 : q.face - 40, q.top - 30, q.deep + 80, H + 70)) return;
    const auto X = [&](int a, int w) { return d < 0 ? q.face - a - w : q.face + a; };
    const double out = std::clamp(H * 0.16, 5.0, 24.0);
    k.p.box(PLAY, X(0, q.deep), q.top, q.deep, H + 9, o.wall);
    k.p.poly(PLAY, {{q.face + 0.0, q.top + 0.0}, {q.face - d * out, q.foot + 0.0}, {q.face - d * out, q.foot + 5.0}, {q.face + 0.0, q.foot + 5.0}}, o.wall);      // it leans with the slope
    if (q.cut) k.p.poly(PLAY, {{q.face + d * (q.deep + 0.0), q.top + 0.0}, {q.face + d * (q.deep + out), q.foot + 0.0}, {q.face + d * (q.deep + 0.0), q.foot + 0.0}}, o.wall);
    k.p.stain(PLAY, X(0, q.deep), q.top, q.deep, H, {o.wall}, sooted(o.wall) != 0 ? sooted(o.wall) : ink::SOOT, 0.12 + k.wear() * 0.2, seed, 31, 44);
    Rng r(seed);
    auto order = static_cast<int>(seed >> 9U & 3U);
    for (std::size_t t = 0; t < q.floor.size(); ++t) {
        const int f = q.floor[t], yt = t + 1 < q.floor.size() ? q.floor[t + 1] + 9 : q.top + (q.floor.size() == 1 ? std::max(12, H / 7) : 12);
        for (std::size_t i = 0; i + 1 < q.pier.size();) {
            const uint64_t g = r.next();
            const std::size_t e = t > 0 && i > 0 && i + 2 < q.pier.size() && g % 4 == 0 ? i + 2 : i + 1;                   // a wide vault may stand over two narrow ones
            const int a = i == 0 ? 14 : q.pier[i] + q.thick, b = e + 1 == q.pier.size() ? q.deep - 10 : q.pier[e], w = b - a, h = f - yt;
            const bool last = e + 1 == q.pier.size();
            if (w < 18) { i = e; continue; }
            const int rise = std::min(w * 4 / 10, h / 2), u = X(a, w);
            const Nook use = i == 0 && t == 0 ? q.front : programme(q.use, order++);
            nook(k, u, yt, w, h, use == Nook::Dock && w < 100 ? Nook::Store : use, g);
            for (int v = 0; v < w; ++v) { const double s = (v + 0.5 - w / 2.0) / (w / 2.0); const int c = yt + R(rise * (1 - std::sqrt(std::max(0.0, 1 - s * s)))); k.p.clear(u + v, c, 1, f - c).box(PLAY, u + v, c - 6, 1, 6, o.ring); }
            k.p.box(PLAY, u + w / 2 - 3, yt - 8, 7, 10, o.coping);                                                     // keystone
            if (!last) {                                                                                                // a door in the cross wall, shut: it carries until it is taken out
                const int pw = q.thick, pu = X(b, pw);
                k.p.box(PLAY, pu - 1, yt + rise - 2, pw + 2, 4, o.coping).box(PLAY, pu, f - 28, pw, 28, ink::MATTE).box(PLAY, pu - 1, f - 31, pw + 2, 3, ink::IRON).box(PLAY, pu, f - 15, pw, 1, ink::SCORED);
            }
            if (i == 0) {                                                                                              // the front wall: a way out on the bench below, or a window over it
                const int fw = 14 + R(out), fu = d < 0 ? q.face - 14 : q.face - R(out), hh = t == 0 && q.front == Nook::Dock ? h - rise / 2 - 8 : 32;
                if (t == 0) k.p.box(PLAY, fu, f - hh - 5, fw, 5, o.coping).box(PLAY, fu, f - hh, fw, hh, 0).box(PLAY, X(3, 6), f - hh, 6, hh, q.front == Nook::Dock ? ink::BAND : ink::MATTE).box(REAR, fu, f - hh, fw, hh, ink::SOOT);
                else k.p.box(PLAY, fu, f - 41, fw, 4, o.coping).box(PLAY, fu, f - 37, fw, 25, ink::PANE).box(PLAY, fu + fw / 2, f - 37, 1, 25, ink::IRON).box(PLAY, fu, f - 26, fw, 1, ink::IRON).box(REAR, fu, f - 37, fw, 25, ink::AMBER).box(PLAY, fu, f - 12, fw + 3, 3, o.coping);
            }
            i = e;
        }
        k.p.box(PLAY, X(0, q.deep), f, q.deep, 8, o.wall).box(PLAY, X(12, q.deep - 20), f, q.deep - 20, 2, o.coping);
        k.p.box(PLAY, d < 0 ? q.face - 14 : q.face - 5, yt - 9, 19, 4, o.coping);                                       // a string course at every floor
    }
    k.p.box(PLAY, X(-5, q.cut ? q.deep + 10 : 34), q.top - 4, q.cut ? q.deep + 10 : 34, 7, o.coping);
}
Draw make_vaults(Placing& p) {
    Rng r(p.seed);
    const bool side = p.side != 0;
    Vaults q{};
    q.dir = p.side < 0 ? -1 : 1;
    q.cut = !side;
    q.face = p.u; q.foot = p.y; q.top = side ? p.y - p.w : p.y - p.in("height");
    q.deep = side ? std::min(p.in("deep"), p.back > 0 ? p.back : 400) : p.w;
    if (!side) q.top = std::max(q.top, std::max(p.ceiling(p.u, p.u + p.w, p.y), p.lid()) + 20);
    const int H = q.foot - q.top, most = p.in("tiers");
    if (H < 46 || q.deep < 60) return {};
    const int n = std::clamp(most > 0 ? most : R(H / 72.0), 1, std::max(1, H / 50));
    for (int i = 0; i < n; ++i) q.floor.push_back(q.foot - (i == 0 ? 0 : R((H - 6.0) * (i + 0.12) / n)));
    const auto& use = p.word_of("use");
    q.use = use == "living" ? 0 : use == "plant" ? 1 : use == "stores" ? 2 : use == "guard" ? 3 : r.in(0, 3); q.front = nook_named(p.word_of("front"), r.pick(std::array<Nook, 5>{Nook::Work, Nook::Mess, Nook::Coolers, Nook::Quarters, Nook::Turbine}));
    vaults_of(q, std::max({p.in("bay"), R(H * 0.92 / n), q.front == Nook::Dock ? 112 : 0}), r);      // a tall vault is a wide one
    if (q.front == Nook::Dock && q.pier.size() > 1 && q.pier[1] < 120 && q.deep > 150) q.pier = {0, 124, q.deep};
    p.top = q.top;
    p.offer("deck", Up, (side && q.dir < 0 ? p.u - q.deep : p.u) + 4, q.top - 4, (side && q.dir < 0 ? p.u : p.u + q.deep) - 4, q.top - 4, {"vaults"});
    if (n > 1) p.offer("face", side ? (q.dir < 0 ? Right : Left) : Left, p.u, q.top + 4, p.u, q.floor[1] - 44);
    for (const int a : q.pier) p.bears(q.dir < 0 ? q.face - a - q.thick / 2 : q.face + a + q.thick / 2, q.foot - 40);
    p.covers(q.dir < 0 ? q.face - 7 : q.face + 7, q.foot - 16);
    const uint64_t s = r.next();
    const bool grounded = p.on == "ground";
    return [q, s, grounded](const Kit& k) { draw_vaults(k, q, s); if (grounded) for (const int a : q.pier) seat(k, std::clamp(q.face + a + q.thick / 2, q.face + 6, q.face + q.deep - 6), q.foot + 8, 8); };
}

// ---- the girder. Plate where it is held and lattice where it is not, flanges doubled towards the middle, as anybody would who had to buy the steel.
struct Beam { int u0, u1, y, deep, grip; double reach; bool rock, stay, crab; P web, flange; uint64_t seed; int legs; };
void draw_beam(const Kit& k, const Beam& q) {
    const int e = q.reach < 1 ? q.u0 + R((q.u1 - q.u0) * q.reach) : q.u1, w = e - q.u0, y = q.y, b = q.y + q.deep, span = q.u1 - q.u0;
    if (!k.sees(q.u0 - q.grip - 60, y - 150, span + 2 * q.grip + 330, 720)) return;
    const auto o = old_of(k);
    Rng r(q.seed);
    const auto cover = [&](int u) { const double t = std::abs(2.0 * (u - q.u0) / span - 1); return 8 + (t < 0.7 ? 3 : 0) + (t < 0.4 ? 3 : 0); };
    // What it is held by: a block keyed into the rock on one side with ties going back from it, a tower on the other.
    if (q.rock) {
        const int a0 = q.u0 - q.grip;
        k.p.box(PLAY, a0, y - 10, q.grip + 6, q.deep + 34, ink::DRESS).box(PLAY, a0 - 3, y - 14, q.grip + 14, 6, ink::PALE).box(PLAY, a0 - 8, b + 18, q.grip + 14, 7, o.ring);
        for (int i = 0; i < 3; ++i) { const int v = y + 8 + i * (q.deep - 14) / 2; k.p.box(PLAY, a0 + 8, v, q.grip - 8, 3, ink::SCORED).box(PLAY, a0 + 4, v - 6, 5, 15, ink::IRON); }
        k.p.poly(PLAY, {{q.u0 + 0.0, b - 2.0}, {q.u0 + q.deep * 1.1, b - 2.0}, {q.u0 + 0.0, b + q.deep * 0.62}}, q.web).line(PLAY, q.u0 + q.deep * 1.1, b, q.u0, b + q.deep * 0.62, 6, q.flange);     // a haunch, deepest where it is held
        k.p.box(PLAY, q.u0 - 5, y - 6, 9, q.deep + 50, ink::IRON);
    } else k.p.box(PLAY, q.u0 - 20, b, 40, q.legs, o.wall).box(PLAY, q.u0 - 26, b, 52, 8, o.coping).box(PLAY, q.u0 - 28, b + q.legs - 10, 56, 11, o.coping);
    rail(k, REAR, q.u0 + 6, y, w - 12, 11);
    for (int u = q.u0 + 150; u < e - 60; u += 260) lamp_post(k, u, y, 34);
    // the web
    const int panel = 60, n = std::max(3, R(static_cast<double>(span) / panel)), torn = q.reach < 1 ? 1 : 0;
    for (int i = 0; i < n; ++i) {
        const int a = q.u0 + span * i / n, c = q.u0 + span * (i + 1) / n, pw = c - a;
        if (a >= e) break;
        const double t = std::abs((i + 0.5) / n * 2 - 1);
        const double at = (i + 0.5) / n;
        const bool loaded = q.reach >= 1 ? at > 0.42 && at < 0.42 + 330.0 / span : at > q.reach - 280.0 / span && at < q.reach - 0.06, plate = t > 0.74 || loaded;      // solid where something heavy hangs from it
        const int it = cover(a) + 3, ib = cover(a) + 9;
        if (plate) {
            k.p.box(PLAY, a, y + 6, std::min(pw, e - a), q.deep - 12, q.web);
            const int hole = q.deep / 3;
            if (loaded) { k.p.line(PLAY, a + 6, y + 22, c - 6, b - 28, 1, ink::RUST).line(PLAY, a + 6, b - 28, c - 6, y + 22, 1, ink::RUST).frame(PLAY, a + 6, y + 20, pw - 12, q.deep - 46, 1, ink::RUST); for (int v = y + 24; v < b - 28; v += 8) k.p.box(PLAY, a + 8, v, 1, 1, ink::SCORED).box(PLAY, c - 9, v, 1, 1, ink::SCORED); }
            else k.p.arc(PLAY, a + pw / 2.0, y + q.deep / 2.0, 11, hole / 2.0 + 3, 0, q.flange).arc(PLAY, a + pw / 2.0, y + q.deep / 2.0, 8, hole / 2.0, 0, 0, -1, 1, Air).box(REAR, a + pw / 2 - 9, y + q.deep / 2 - hole / 2 - 2, 18, hole + 4, ink::MATTE);
        } else {
            const bool down = i % 2 != 0;                          // which way this one leans: from the top chord down, or from the bottom one up
            const double v0 = down ? y + it - 1.0 : b - ib + 1.0, v1 = down ? b - ib + 1.0 : y + it - 1.0;
            k.p.line(PLAY, a, v0, c, v1, 15, q.web).line(PLAY, a, v0 - 4, c, v1 - 4, 1, ink::EDGE);
            for (const int g : {a, c}) { const bool top = down == (g == a); const double v = top ? y + it - 1.0 : b - ib + 1.0, in = top ? 15 : -15; k.p.poly(PLAY, {{g - 21.0, v}, {g + 21.0, v}, {g + 6.0, v + in}, {g - 6.0, v + in}}, q.web); }
        }
        k.p.box(PLAY, a - 5, y + 4, 10, q.deep - 8, q.web).box(PLAY, a - 5, y + 4, 1, q.deep - 8, ink::SCORED).box(PLAY, a + 4, y + 4, 1, q.deep - 8, ink::IRON);
    }
    // a walkway and the mains inside it, seen through the lattice
    k.p.box(REAR, q.u0, b - 25, w, 3, ink::GRATE).box(REAR, q.u0, b - 34, w, 1, ink::BRASS).box(REAR, q.u0, y + 19, w, 6, ink::ZINC).box(REAR, q.u0, y + 19, w, 1, ink::EDGE);
    for (int u = q.u0 + 90; u < e - 40; u += 180) k.p.box(REAR, u, y + 26, 9, 3, ink::MATTE).box(REAR, u + 2, y + 29, 5, 1, ink::LAMP);
    for (int u = q.u0 + 200; u < e - 120; u += 330) k.p.box(REAR, u, b, 3, 9, ink::IRON).box(REAR, u - 7, b + 9, 17, 5, ink::MATTE).box(REAR, u - 5, b + 14, 13, 1, ink::WHITE);          // floodlights, for whoever has to work below
    for (int u = q.u0; u < e; u += 4) { const int h = cover(u) + 3, hb = h + 6; const int d = torn != 0 && u > e - 60 ? R((u - e + 60) * (u - e + 60) * 0.012) : 0; k.p.box(PLAY, u, y + d / 3, 4, h, q.flange); if (torn == 0 || u < e - 22) k.p.box(PLAY, u, b - hb + d, 4, hb, q.flange).box(PLAY, u, b - hb + d, 4, 1, ink::SCORED).box(PLAY, u + 1, b - hb + d + 5, 1, 1, ink::SCORED); k.p.box(PLAY, u, y + d / 3, 4, 1, ink::EDGE).box(PLAY, u + 1, y + d / 3 + 4, 1, 1, ink::SCORED).box(PLAY, u + 1, b - 4 + d, 1, 1, ink::SCORED); }
    if (torn != 0) { for (int i = 0; i < 5; ++i) k.p.box(PLAY, e - 9, y + 12 + i * (q.deep - 30) / 5, r.in(10, 24), 5, q.web); k.p.box(PLAY, e - 14, y + 6, 8, q.deep - 12, q.web); return; }
    // The far end lies on the low lip and is tied down behind it over a tower.
    if (q.rock) {
        const int t0 = q.u1 + 14, tw = 66, top = y - 118;
        k.p.box(PLAY, q.u1 - 3, y, q.grip + 28, 8, q.flange).box(PLAY, q.u1 - 3, y + 8, q.grip + 28, q.deep - 16, q.web).box(PLAY, q.u1 - 3, b - 8, q.grip + 28, 8, q.flange).box(PLAY, q.u1 - 3, y, q.grip + 28, 1, ink::EDGE);
        for (int u = q.u1 + 6; u < q.u1 + q.grip + 20; u += 15) k.p.box(PLAY, u, y + 8, 3, q.deep - 16, q.flange);
        k.p.box(PLAY, q.u1 - 10, b, q.grip + 44, 9, ink::DRESS);
        k.p.poly(PLAY, {{t0 - 8.0, y + 0.0}, {t0 - 3.0, top + 0.0}, {t0 + tw + 3.0, top + 0.0}, {t0 + tw + 8.0, y + 0.0}}, o.wall);
        k.p.arc(PLAY, t0 + tw / 2.0, y - 32, 17, 17, 0, o.ring, -1, 0).box(PLAY, t0 + tw / 2 - 17, y - 32, 34, 32, o.ring).arc(PLAY, t0 + tw / 2.0, y - 32, 12, 12, 0, 0, -1, 0, Air).clear(t0 + tw / 2 - 12, y - 32, 24, 32).box(REAR, t0 + tw / 2 - 12, y - 44, 24, 44, ink::SOOT);
        k.p.box(PLAY, t0 - 9, top - 6, tw + 18, 8, o.coping).box(PLAY, t0 - 5, top + 24, tw + 10, 4, o.coping).box(PLAY, t0 + tw / 2 - 8, top + 34, 16, 5, o.coping);
        if (q.stay) {
            const int sx = t0 + tw / 2;
            k.p.box(PLAY, sx - 20, top - 13, 40, 8, ink::IRON).box(PLAY, sx - 13, top - 19, 26, 7, ink::MATTE);
            for (const int o2 : {0, 7}) k.p.line(PLAY, sx - 8, top - 14 - o2, q.u1 - span * 0.2 + o2 * 3, y + 3, 4, q.web);
            k.p.line(PLAY, sx + 8, top - 15, q.u1 + q.grip + 96, b + 8, 6, q.web).box(PLAY, q.u1 + q.grip + 78, b + 2, 40, 26, ink::DRESS).box(PLAY, q.u1 + q.grip + 74, b - 1, 48, 5, o.coping);
        }
    } else k.p.box(PLAY, q.u1 - 20, b, 40, q.legs, o.wall).box(PLAY, q.u1 - 26, b, 52, 8, o.coping).box(PLAY, q.u1 - 28, b + q.legs - 10, 56, 11, o.coping);
    if (q.crab) {                                              // the travelling hook: it lowered the lining, and it can lower other things
        const int c = q.u0 + span * r.in(20, 27) / 100, drop = 96;
        k.p.box(PLAY, c - 24, b, 48, 7, ink::IRON).box(PLAY, c - 18, b + 7, 36, 12, q.web).box(PLAY, c - 18, b + 7, 36, 1, ink::SCORED);
        for (const int d : {-9, 7}) k.p.box(PLAY, c + d, b + 19, 2, drop, ink::SCORED);
        k.p.box(PLAY, c - 13, b + 19 + drop, 26, 11, ink::OXIDE).box(PLAY, c - 13, b + 19 + drop, 26, 2, ink::HAZARD).box(PLAY, c - 2, b + 30 + drop, 5, 9, ink::BARE).box(PLAY, c - 7, b + 39 + drop, 10, 3, ink::BARE).box(PLAY, c - 7, b + 34 + drop, 3, 5, ink::BARE);
    }
}
Draw make_girder(Placing& p) {
    Rng r(p.seed);
    Beam q{};
    const bool rock = p.on == "span";
    q.rock = rock; q.reach = p.num("reach"); q.grip = p.in("grip"); q.seed = r.next();
    q.deep = p.in("deep") > 0 ? p.in("deep") : std::clamp(R(p.w * 0.08), 36, 84);
    q.u0 = rock ? p.u : p.u + 30; q.u1 = rock ? p.u + p.w : p.u + p.w - 30; q.y = p.y; q.legs = 0;
    if (!rock) { q.legs = p.in("clear"); q.y = p.y - q.legs - q.deep; const int top = std::max(p.ceiling(p.u, p.u + p.w, p.y), p.lid()) + 34; if (q.y < top) { q.legs -= top - q.y; q.y = top; } if (q.legs < 50 || p.w < 170) return {}; }
    q.stay = p.num("stay") > 0.5 && q.y > p.lid() + 130; q.crab = r.u() < p.num("crab");
    const P paint = r.pick(std::array<P, 3>{ink::OXIDE, ink::OXIDE, ink::NAVY});
    q.web = p.word_of("paint") == "oxide" ? ink::OXIDE : p.word_of("paint") == "midnight" ? ink::NAVY : p.word_of("paint") == "bare" ? WELD : p.word_of("paint") == "bone" ? ink::BONE : paint;
    q.flange = ink::MATTE;
    const int span = q.u1 - q.u0, e = q.u0 + R(span * std::min(1.0, q.reach)), b = q.y + q.deep, room_ = rock ? p.room - q.deep : q.legs;
    p.top = q.y;
    if (q.reach >= 1) { p.offer("deck", Up, q.u0 + 12, q.y, q.u0 + span * 44 / 100, q.y, {"girder", "open"}); p.offer("deck", Up, q.u0 + span * 45 / 100, q.y, q.u0 + span * 78 / 100, q.y, {"girder", "over"}); }
    else p.offer("deck", Up, q.u0 + 12, q.y, e - 70, q.y, {"girder", "over"});
    if (q.reach >= 1) { p.offer("under", Down, q.u0 + span * 45 / 100, b, q.u0 + span * 84 / 100, b, {"girder", "over"}, room_); p.offer("under", Down, q.u0 + span * 30 / 100, b, q.u0 + span * 42 / 100, b, {"girder", "beside"}, room_); }
    else p.offer("under", Down, q.u0 + 70, b, e - 30, b, {"girder", "over"}, room_);
    p.a.taken.push_back({q.u0, q.y, e - q.u0, q.deep});
    p.overhead(q.u0, b, e, b);
    p.bears(q.u0 + 8, q.y + q.deep / 2); if (q.reach >= 1) p.bears(q.u1 - 8, q.y + q.deep / 2);
    const bool grounded = p.on == "ground";
    const int y = p.y;
    return [q, grounded, y](const Kit& k) { draw_beam(k, q); if (grounded) for (const int c : {q.u0, q.u1}) seat(k, c, y + 1, 10); };
}

// ---- the command room. Its windows lean out over whatever it watches, its floor is hung from its roof, and its roof from what is above it.
struct Bridge { int u, y, w, h, drop, dir; bool hung; uint64_t seed; };        // y: of what it hangs from, or of the ground
void draw_bridge(const Kit& k, const Bridge& q) {
    if (!k.sees(q.u - 40, q.y - (q.hung ? 10 : q.h + q.drop + 60), q.w + 80, q.h + q.drop + 90)) return;
    const int w = q.w, y0 = q.hung ? q.y + q.drop : q.y - q.drop - q.h, y1 = y0 + q.h * 60 / 100, yb = y0 + q.h, mid = w * 61 / 100;
    const auto X = [&](int a, int bw) { return q.dir < 0 ? q.u + a : q.u + w - a - bw; };
    const auto A = [&](double a) { return q.dir < 0 ? q.u + a : q.u + w - a; };
    const P skin = WELD, steel = ink::OXIDE;
    // room by room, from the window back
    k.p.poly(PLAY, {{A(6), y0 + 8.0}, {A(w - 3), y0 + 4.0}, {A(w - 3), y1 + 0.0}, {A(50), y1 + 0.0}}, 0, Air).poly(REAR, {{A(8), y0 + 8.0}, {A(mid), y0 + 6.0}, {A(mid), y1 + 0.0}, {A(50), y1 + 0.0}}, ink::MATTE);
    {   // the hall: one long table, high-backed chairs, a wall of instruments, and the chair nobody else sits in
        const int f = y1, l = 58, hall_w = mid - l - 8;
        k.p.box(REAR, X(l, hall_w), f - 16, hall_w, 14, ink::WALNUT).box(REAR, X(l - 6, hall_w + 8), f - 2, hall_w + 8, 2, ink::IRON).box(REAR, X(20, mid - 24), y0 + 8, mid - 24, 4, ink::SOOT);
        const int tw = std::min(74, hall_w - 26), t0 = l + 26;
        for (int i = 0; i < tw / 15; ++i) k.p.box(REAR, X(t0 + 4 + i * 15, 6), f - 23, 6, 20, ink::RUBBER).box(REAR, X(t0 + 4 + i * 15, 6), f - 23, 6, 1, ink::BRASS);
        k.p.box(REAR, X(t0, tw), f - 13, tw, 3, ink::PINE).box(REAR, X(t0, tw), f - 10, tw, 1, ink::TAR).box(REAR, X(t0 + 8, 5), f - 9, 5, 7, ink::TAR).box(REAR, X(t0 + tw - 13, 5), f - 9, 5, 7, ink::TAR);
        k.p.box(REAR, X(t0 + 10, 1), y0 + 10, 1, 18, ink::IRON).box(REAR, X(t0 + tw - 11, 1), y0 + 10, 1, 18, ink::IRON).box(REAR, X(t0 + 4, tw - 8), y0 + 28, tw - 8, 3, ink::BRASS).box(REAR, X(t0 + 8, tw - 16), y0 + 31, tw - 16, 1, ink::LAMP);
        for (int i = 0; i < 3; ++i) gauge(k, R(A(t0 + 18 + i * 17)), y0 + 20 + (i == 1 ? -1 : 2), i == 1 ? 8 : 6);
        k.p.box(REAR, X(l - 12, 20), f - 12, 20, 10, ink::MATTE).poly(REAR, {{A(l - 14), f - 12.0}, {A(l + 8), f - 12.0}, {A(l + 8), f - 19.0}, {A(l - 4), f - 15.0}}, ink::IRON);
        k.p.box(REAR, X(l - 8, 4), f - 14, 4, 1, ink::CYAN).box(REAR, X(l - 2, 3), f - 15, 3, 1, ink::LAMBER).box(REAR, X(l + 2, 3), f - 16, 3, 1, ink::LGREEN);
        k.p.box(REAR, X(l + 12, 7), f - 26, 7, 24, ink::OXIDE).box(REAR, X(l + 9, 11), f - 9, 11, 3, ink::OXIDE).box(REAR, X(l + 12, 7), f - 27, 7, 1, ink::BRASS);
    }
    {   // behind it, two floors: where the work is written down, and where whoever runs this sleeps
        const int l = mid + 5, rw = w - 8 - l, hh = (y1 - y0 - 12) / 2;
        k.p.box(REAR, X(l, rw), y0 + 6, rw, y1 - y0 - 6, ink::WALNUT);
        k.p.box(REAR, X(l + 6, rw / 2 - 4), y1 - 25, rw / 2 - 4, 23, ink::NAVY).box(REAR, X(l + 6, rw / 2 - 4), y1 - 25, rw / 2 - 4, 1, ink::EDGE);
        for (int i = 0; i < 3; ++i) k.p.box(REAR, X(l + 9 + i * 12, 9), y1 - 22, 9, 7, i == 1 ? ink::CYAN : ink::PANE).box(REAR, X(l + 10 + i * 12, 2), y1 - 11, 2, 2, i == 2 ? ink::LRED : ink::LGREEN).box(REAR, X(l + 14 + i * 12, 2), y1 - 11, 2, 2, ink::LAMBER);
        shelf(k, X(l + rw - 32, 28), y1 - 2, 28, 24, q.seed ^ 5);
        k.p.box(PLAY, X(l - 1, rw + 2), y0 + 6 + hh, rw + 2, 5, skin).box(PLAY, X(l - 1, rw + 2), y0 + 6 + hh, rw + 2, 1, ink::OAK).clear(X(l + rw / 2 - 2, 14), y0 + 6 + hh, 14, 5);
        ladder(k, REAR, X(l + rw / 2, 8), y0 + 12, y1 - y0 - 14);
        const int f2 = y0 + 6 + hh;
        k.p.box(REAR, X(l + rw - 34, 28), f2 - 7, 28, 5, ink::OXIDE).box(REAR, X(l + rw - 34, 28), f2 - 3, 28, 2, ink::TAR).box(REAR, X(l + rw - 11, 7), f2 - 9, 7, 3, ink::BONE).box(REAR, X(l + rw - 6, 2), f2 - 13, 2, 11, ink::BRASS);
        k.p.disc(REAR, A(l + 14), f2 - 13, 7, ink::BRASS).disc(REAR, A(l + 14), f2 - 13, 5, ink::AMBER).box(REAR, X(l + 27, 4), f2 - 11, 4, 9, ink::PINE).box(REAR, X(l + 26, 6), f2 - 15, 6, 3, ink::GLAZE).box(REAR, X(l + 27, 4), f2 - 12, 4, 1, ink::LAMP);
    }
    // the shell: roof, back wall, cross wall, floor
    k.p.poly(PLAY, {{A(-6), y0 + 6.0}, {A(16), y0 - 1.0}, {A(w), y0 - 1.0}, {A(w), y0 + 9.0}, {A(16), y0 + 9.0}, {A(-4), y0 + 13.0}}, skin).line(PLAY, A(-6), y0 + 6, A(16), y0 - 1, 2, ink::EDGE).box(PLAY, X(16, w - 16), y0 - 2, w - 16, 2, ink::SCORED);
    k.p.box(PLAY, X(w - 7, 7), y0, 7, y1 - y0 + 8, skin).box(PLAY, X(mid - 2, 7), y0 + 6, 7, y1 - y0 - 6, skin).box(PLAY, X(mid - 2, 7), y1 - 29, 7, 29, ink::WALNUT).box(PLAY, X(mid - 2, 7), y1 - 31, 7, 2, ink::BRASS);
    k.p.box(PLAY, X(44, w - 44), y1, w - 44, 10, skin).box(PLAY, X(44, w - 44), y1, w - 44, 2, ink::OAK);
    k.p.box(PLAY, X(w * 36 / 100, 5), y0 + 6, 5, y1 - y0 - 6, ink::MATTE).box(PLAY, X(w * 36 / 100, 1), y0 + 6, 1, y1 - y0 - 6, ink::SCORED);
    k.p.box(PLAY, X(w - 7, 7), y1 - 30, 7, 30, ink::MATTE).box(PLAY, X(w - 5, 3), y0 + 14, 3, 12, ink::PANE);
    // the window, leaning out: heavy bars, wired panes, a sill to stand at, and over it the box the shutter comes down from
    k.p.line(PLAY, A(2), y0 + 12, A(47), y1 + 1, 6, WIRED);
    for (int i = 0; i <= 4; ++i) { const double t = i / 4.0; k.p.box(PLAY, R(A(mixd(2, 47, t))) - 4, R(mixd(y0 + 12, y1 + 1, t)) - 4, 8, 7, ink::MATTE); }
    k.p.line(PLAY, A(-3), y0 + 12, A(44), y1 + 4, 2, ink::SCORED);
    k.p.box(PLAY, X(-13, 17), y0 + 2, 17, 13, ink::MATTE).box(PLAY, X(-13, 17), y0 + 2, 17, 2, ink::EDGE).box(PLAY, X(-11, 4), y0 + 15, 4, 13, SHIELD).box(PLAY, X(-13, 8), y0 + 26, 8, 3, ink::HAZARD);
    // the belly, and the tiles that keep the heat of the vent off it
    const std::array<Pt, 5> belly{{{A(40), y1 + 8.0}, {A(82), yb + 0.0}, {A(w * 0.68), yb + 0.0}, {A(w - 8), y1 + 24.0}, {A(w - 1), y1 + 8.0}}}, inside{{{A(58), y1 + 8.0}, {A(86), yb - 9.0}, {A(w * 0.67), yb - 9.0}, {A(w - 16), y1 + 18.0}, {A(w - 12), y1 + 8.0}}};
    k.p.poly(PLAY, std::span<const Pt>(belly), skin).poly(PLAY, std::span<const Pt>(inside), 0, Air).poly(REAR, std::span<const Pt>(inside), ink::SOOT);
    for (int a = 92; a < w * 68 / 100 - 8; a += 40) k.p.box(PLAY, X(a, 5), y1 + 8, 5, yb - y1 - 8, ink::MATTE);
    k.p.box(REAR, X(88, w / 3), y1 + 16, w / 3, 7, ROLLED).box(REAR, X(88, w / 3), y1 + 16, w / 3, 1, ink::EDGE).box(REAR, X(100, 16), yb - 20, 16, 10, ink::OXIDE);
    const auto tiles = [&](double a0, double b0, double a1, double b1) { k.p.line(PLAY, A(a0), b0, A(a1), b1, 6, SHIELD); };
    tiles(38, y1 + 10, 82, yb + 2); tiles(80, yb + 2, w * 0.68 + 2, yb + 2); tiles(w * 0.68, yb + 2, w - 8, y1 + 26);
    // a lance to take the temperature with
    k.p.box(PLAY, X(104, 5), yb, 5, q.hung ? 74 : 12, ink::MATTE).box(PLAY, X(104, 1), yb, 1, q.hung ? 74 : 12, ink::SCORED).box(PLAY, X(100, 13), yb + 3, 13, 9, ink::IRON);
    if (q.hung) k.p.box(PLAY, X(101, 11), yb + 72, 11, 13, RIVETS).box(PLAY, X(104, 5), yb + 85, 5, 9, SHIELD).line(PLAY, A(104), yb + 30, A(84), yb + 2, 2, ink::IRON);
    // what holds it: a cradle bolted along the girder, so that no hook pulls on one place of it, and four straps
    if (q.hung) {
        const int from = 48, len = w - 48 + 14, deep = 16;
        k.p.box(PLAY, X(from, len), q.y - 1, len, deep + 1, ink::MATTE).box(PLAY, X(from, len), q.y + deep - 1, len, 1, ink::IRON).box(PLAY, X(from, len), q.y + 1, len, 1, ink::SCORED);
        for (int a = from + 5; a < from + len - 4; a += 9) k.p.box(PLAY, X(a, 2), q.y + 4, 2, 2, ink::SCORED).box(PLAY, X(a, 2), q.y + 10, 2, 2, ink::SCORED);
        for (const auto& [a, top] : {std::pair{26, 64}, std::pair{w * 36 / 100 + 2, w * 36 / 100 + 2}, std::pair{mid + 2, mid + 2}, std::pair{w - 12, w - 12}}) {
            k.p.line(PLAY, A(top), q.y - 1, A(a), y0 + 1, 11, steel).line(PLAY, A(top - 4), q.y + 8, A(a - 4), y0 - 6, 2, ink::SCORED);
            k.p.box(PLAY, R(A(top)) - 11, q.y + 12, 22, 9, ink::MATTE).box(PLAY, R(A(a)) - 17, y0 - 10, 34, 10, ink::MATTE).box(PLAY, R(A(top)) - 3, q.y + 14, 6, 5, ink::BRASS).box(PLAY, R(A(a)) - 3, y0 - 8, 6, 5, ink::BRASS);
        }
        const int l = mid + 14, tw = 30;                        // the stair comes down in a trunk of its own that hangs clear of the girder: hot steel moves
        k.p.box(PLAY, X(l, 4), q.y + 20, 4, q.drop - 21, skin).box(PLAY, X(l + tw - 4, 4), q.y + 20, 4, q.drop - 21, skin).clear(X(l + 4, tw - 8), q.y + 16, tw - 8, q.drop - 9).box(REAR, X(l + 4, tw - 8), q.y + 16, tw - 8, q.drop - 9, ink::SOOT);
        ladder(k, REAR, X(l + 10, 8), q.y, q.drop + 20);
    } else for (const int a : {60, mid, w - 20}) k.p.line(PLAY, A(a), y1 + 10, A(a), q.y, 12, steel).box(PLAY, R(A(a)) - 14, q.y - 8, 28, 9, ink::DRESS);
}
Draw make_command(Placing& p) {
    Bridge q{};
    q.hung = p.on == "under"; q.w = std::clamp(p.w, 170, 300); q.h = p.in("height"); q.drop = q.hung ? p.in("drop") : p.in("lift"); q.u = p.u; q.y = p.y; q.seed = p.seed;
    q.dir = p.num("prow") < 0 ? -1 : 1;
    if (q.hung) {
        while (p.room > 0 && q.drop + q.h + 70 > p.room && q.drop > 20) q.drop -= 6;
        if (p.room > 0 && q.drop + q.h + 40 > p.room) return {};
        if (!p.clear(q.u, q.y + 6, q.w, q.drop + q.h)) return {};
        p.top = q.y;
    } else { const int top = std::max(p.ceiling(p.u, p.u + q.w, p.y), p.lid()) + 20; if (p.y - q.drop - q.h < top) return {}; p.top = p.y - q.drop - q.h; }
    const int y0 = q.hung ? q.y + q.drop : p.top, mid = q.w * 61 / 100;
    const auto A = [&](int a) { return q.dir < 0 ? q.u + a : q.u + q.w - a; };
    for (const int a : {45, q.w * 36 / 100 + 2, mid + 2, q.w - 12}) p.bears(A(a), q.hung ? q.y + q.drop / 2 : p.y - q.drop / 2);
    p.covers(A(24), y0 + q.h * 3 / 10);
    p.a.taken.push_back({q.u, y0, q.w, q.h});
    p.w = q.w;
    if (!q.hung) p.offer("roof", Up, q.u + 20, y0 - 2, q.u + q.w - 20, y0 - 2);
    p.k.needs(Flow::Power, A(mid + 20), y0 + 20);
    const bool grounded = p.on == "ground";
    return [q, grounded, mid](const Kit& k) { draw_bridge(k, q); if (grounded) for (const int a : {60, mid, q.w - 20}) seat(k, q.dir < 0 ? q.u + a : q.u + q.w - a, q.y + 1, 6); };
}

// ---- the main, from the lake to the valves. Hollow, and full of what it carries.
void bar(const Kit& k, int p, double x0, double y0, double x1, double y1, double t, P v, std::uint8_t tag) {
    const double dx = x1 - x0, dy = y1 - y0, n = std::sqrt(dx * dx + dy * dy);
    if (n < 0.5) return;
    if (std::abs(dx) >= std::abs(dy)) { const int a = R(std::min(x0, x1)), b = R(std::max(x0, x1)), h = std::max(1, R(t * n / std::abs(dx))); for (int u = a; u < b; ++u) k.p.box(p, u, R(y0 + (u + 0.5 - x0) * dy / dx - h * 0.5), 1, h, v, tag); }
    else { const int a = R(std::min(y0, y1)), b = R(std::max(y0, y1)), h = std::max(1, R(t * n / std::abs(dy))); for (int y = a; y < b; ++y) k.p.box(p, R(x0 + (y + 0.5 - y0) * dx / dy - h * 0.5), y, h, 1, v, tag); }
}
void draw_main(const Kit& k, int u0, int y0, int u1, int y1, int bore, int more, uint64_t seed) {
    if (!k.sees(std::min(u0, u1) - 90, std::min(y0, y1) - 60, std::abs(u1 - u0) + 180, std::abs(y1 - y0) + 220)) return;
    const auto o = old_of(k);
    const int wall_ = 9, t = bore + 2 * wall_, d = u1 > u0 ? 1 : -1;
    const double a = u0 + d * 16.0, n = std::sqrt((u1 - a) * (u1 - a) + (y1 - y0) * static_cast<double>(y1 - y0)), ex = (u1 - a) / n, ey = (y1 - y0) / n, nx = -ey, ny = ex;
    const bool wet = k.land.s.water > 0;
    for (int i = more; i > 0; --i) {                                                                                  // its elders, seen behind it: iron, and out of use
        const double off = i * 31.0 * (nx * d > 0 ? 1 : -1), v0 = y0 - 10.0 * i;
        const double far = std::max(20.0, (y1 - 92.0 - v0 - ny * off) / std::max(0.2, ey));                        // they end behind the roof of the valve house
        bar(k, REAR, a + nx * off - ex * 20, v0 + ny * off - ey * 20, a + nx * off + ex * far, v0 + ny * off + ey * far, 27, i % 2 ? ink::MATTE : ink::BARE, Built);
        bar(k, REAR, a + nx * (off - 9) - ex * 20, v0 + ny * (off - 9) - ey * 20, a + nx * (off - 9) + ex * far, v0 + ny * (off - 9) + ey * far, 3, ink::BARE, Built);
        for (double s = 10; s < far - 8; s += 47) k.p.line(REAR, a + ex * s + nx * (off - 16), v0 + ey * s + ny * (off - 16), a + ex * s + nx * (off + 16), v0 + ey * s + ny * (off + 16), 5, ink::IRON);
    }
    k.p.box(PLAY, d > 0 ? u0 - 6 : u0 - 26, y0 - t / 2, 32, t, ink::PLATE).disc(PLAY, a, y0, t / 2.0, ink::PLATE);
    bar(k, PLAY, a, y0, u1, y1, t, ink::PLATE, Built);
    for (const double s : {-1.0, 1.0}) bar(k, PLAY, a + nx * s * (t / 2.0 - 1.5), y0 + ny * s * (t / 2.0 - 1.5), u1 + nx * s * (t / 2.0 - 1.5), y1 + ny * s * (t / 2.0 - 1.5), 2, ny * s < 0 ? ink::EDGE : ink::IRON, Built);
    for (double s = 24; s < n - 20; s += 46) for (const double e : {-1.0, 1.0}) k.p.line(PLAY, a + ex * s + nx * e * (bore / 2.0 + 2), y0 + ey * s + ny * e * (bore / 2.0 + 2), a + ex * s + nx * e * (t / 2.0 + 5), y0 + ey * s + ny * e * (t / 2.0 + 5), 7, ink::MATTE);
    k.p.box(PLAY, d > 0 ? u0 - 14 : u0, y0 - bore / 2, 14, bore, wet ? ink::WATER : P{0}, wet ? Wet : Air);
    k.p.box(PLAY, d > 0 ? u0 - 2 : u0 - 16, y0 - bore / 2, 20, bore, wet ? ink::WATER : P{0}, wet ? Wet : Air).arc(PLAY, a, y0, bore / 2.0, bore / 2.0, 0, wet ? ink::WATER : P{0}, -1, 1, wet ? Wet : Air);
    bar(k, PLAY, a, y0, u1, y1, bore, wet ? ink::WATER : P{0}, wet ? Wet : Air);
    k.p.arc(PLAY, u1, y1, bore / 2.0, bore / 2.0, 0, wet ? ink::WATER : P{0}, -1, 1, wet ? Wet : Air);
    bar(k, REAR, a, y0, u1, y1, bore, ink::SLATE, Built);
    // Saddles: one wherever it passes close over something that can carry it.
    for (double s = 40; s < n - 40; s += 30) { const int u = R(a + ex * s), low = R(y0 + ey * s + t * 0.5 / std::max(0.3, std::abs(ex))), g = k.finished(u); if (g - low > 3 && g - low < 70 && (static_cast<int>(s) / 30) % 2 == 0) k.p.box(PLAY, u - 9, low - 2, 18, g - low + 8, o.ring).box(PLAY, u - 13, low - 3, 26, 5, o.coping); }
    (void)seed;
}
Draw make_main(Placing& p) {
    const int u0 = p.u, y0 = p.on == "outlet" ? p.y - 15 : p.y, u1 = p.u2, y1 = p.y2 + (p.rule.to == "inlet" ? 18 : -8);
    if (std::abs(u1 - u0) < 40 || y1 < y0 - 10) return {};
    const int bore = p.in("bore"), more = p.in("beside");
    const uint64_t s = p.seed;
    p.top = y0; p.bears(u0 + (u1 > u0 ? 16 : -16), y0); p.overhead(u0, y0 + 20, u1, y1 + 20);
    return [=](const Kit& k) { draw_main(k, u0, y0, u1, y1, bore, more, s); };
}

// ---- the valve house: a tank under a gear loft. A shutter stands in the hole in its floor; under that a culvert leads to a lip over the drop.
struct Valves { int u, w, y, h, spout, dir; uint64_t seed; };
void draw_valves(const Kit& k, const Valves& q) {
    if (!k.sees(q.u - 130, q.y - q.h - 50, q.w + 260, q.h + 120)) return;
    const auto o = old_of(k);
    const int y = q.y, top = y - q.h, e = q.u + q.w, tank = y - 58, d = q.dir, hole = d > 0 ? e - 36 : q.u + 24;
    const bool wet = k.land.s.water > 0;
    const auto side = [&](int a, int w) { return d > 0 ? q.u + a : e - a - w; };                                       // from the uphill wall
    k.p.box(PLAY, q.u, top, q.w, q.h, o.wall).stain(PLAY, q.u, top, q.w, q.h, {o.wall}, sooted(o.wall) != 0 ? sooted(o.wall) : ink::SOOT, 0.16, q.seed, 17, 30);
    for (const int a : {q.u, e - 9}) k.p.box(PLAY, a, top, 9, q.h, o.ring);
    k.p.box(PLAY, q.u - 3, y - 9, q.w + 6, 9, o.coping).box(PLAY, q.u - 2, tank - 7, q.w + 4, 4, o.coping);
    // the loft
    k.p.clear(q.u + 9, top + 8, q.w - 18, tank - 7 - top - 8).box(REAR, q.u + 9, top + 8, q.w - 18, tank - top - 14, ink::KILN);
    const int lf = tank - 7, c = q.u + q.w / 2;
    k.p.box(REAR, q.u + 9, lf - 3, q.w - 18, 3, ink::IRON).box(REAR, side(52, 0) - 2, lf - 24, 4, 22, ink::MATTE).ring(REAR, side(52, 0), lf - 26, 17, 3, ink::OXIDE).box(REAR, side(52, 0) - 16, lf - 27, 32, 2, ink::OXIDE).box(REAR, side(52, 0) - 1, lf - 42, 2, 32, ink::OXIDE).disc(REAR, side(52, 0), lf - 26, 4, ink::BRASS);
    k.p.box(REAR, side(74, 9), lf - 26, 9, 24, ink::MATTE).box(REAR, side(76, 5), lf - 23, 5, 3, ink::LGREEN).box(REAR, side(76, 5), lf - 17, 5, 2, ink::LAMBER).box(REAR, c - 5, top + 10, 11, 3, ink::MATTE).box(REAR, c - 3, top + 13, 7, 1, ink::LAMP);
    // a standpipe, so that a shutter dropped in a hurry does not burst the main
    { const int s = side(13, 16); k.p.box(PLAY, s, top - 58, 16, 58 + lf - top, ink::PLATE).box(PLAY, s, top - 58, 3, 58 + lf - top, ink::EDGE).box(PLAY, s + 13, top - 58, 3, 58 + lf - top, ink::IRON).box(PLAY, s - 3, top - 62, 22, 6, ink::MATTE); for (int v = top - 44; v < top - 4; v += 19) k.p.box(PLAY, s - 2, v, 20, 4, ink::MATTE); }
    // the roof: slate on a low vault
    k.p.arc(PLAY, c, top + 8, q.w / 2.0 + 6, 22, 7, ink::SLATE, -1, 0).arc(REAR, c, top + 8, q.w / 2.0, 16, 0, ink::KILN, -1, 0).box(PLAY, q.u - 7, top + 5, 14, 6, o.coping).box(PLAY, e - 7, top + 5, 14, 6, o.coping).box(PLAY, c - 7, top - 20, 14, 7, ink::LEAD).box(PLAY, c - 1, top - 34, 2, 15, ink::IRON);
    // the tank, the hole, the shutter in it, and the culvert
    k.p.box(PLAY, q.u + 11, tank - 3, q.w - 22, 55, WELD).box(PLAY, q.u + 16, tank + 2, q.w - 32, 44, wet ? ink::WATER : P{0}, wet ? Wet : Air).box(REAR, q.u + 16, tank + 2, q.w - 32, 44, ink::SLATE);
    const int cu = y + 6, cf = cu + 22, face = d > 0 ? e + q.spout : q.u - q.spout, l = d > 0 ? hole - 6 : face, rr = d > 0 ? face : hole + 18;
    if (q.spout > 0) {
        k.p.box(PLAY, l - (d > 0 ? 8 : 0), y, rr - l + 8, cf - y + 9, o.ring).box(PLAY, l, cf, rr - l, 3, ink::PLATE);
        const int brow = d > 0 ? e + 4 : q.u - 4;                                                                      // beyond the house the culvert is an open trough on a bracket
        k.p.box(PLAY, d > 0 ? brow : face, y, std::abs(face - brow), cu - y, 0, Air).clear(l, cu, rr - l, cf - cu).box(REAR, l, cu, rr - l, cf - cu, ink::SLATE);
        k.p.box(PLAY, d > 0 ? face - 4 : face, cf - 2, 4, 12, ink::IRON);
    }
    k.p.box(PLAY, hole - 4, tank - 12, 20, 14, ink::MATTE).box(PLAY, hole - 4, tank - 12, 20, 1, ink::EDGE).box(PLAY, hole, tank + 2, 12, 1, SHUTTER).box(PLAY, hole, tank + 3, 12, (q.spout > 0 ? cf : y - 3) - tank - 3, SLAT);
    // Its trip: a brass pedestal in the loft with a button of bare wire on it. A spark on that opens the shutter, once.
    const int px = hole + 3 - d * 22, wy = tank - 5;
    k.p.box(PLAY, px, lf - 13, 7, 13, ink::BRASS).box(PLAY, px - 1, lf - 2, 9, 2, ink::MATTE).box(PLAY, px + 2, lf - 15, 3, 2, WIRE).box(PLAY, px + 3, lf - 13, 1, wy - lf + 14, WIRE);
    k.p.box(PLAY, std::min(px + 3, hole + 5), wy, std::abs(hole + 2 - px) + 1, 1, WIRE).box(PLAY, hole + 5, wy, 1, tank - wy, WIRE).box(PLAY, hole + 5, tank, 1, 2, LATCH);
}
Draw make_valves(Placing& p) {
    Valves q{};
    q.u = p.u; q.w = p.w; q.y = p.y; q.seed = p.seed; q.h = p.in("height"); q.dir = p.num("side") < 0 ? -1 : 1;
    if (q.w < 84 || p.y - q.h - 40 < std::max(p.ceiling(p.u, p.u + p.w, p.y), p.lid())) return {};
    // The lip reaches out until there is a drop under it. On level ground there is none, and no lip.
    const int e = q.dir > 0 ? q.u + q.w : q.u, want = p.in("spout");
    for (int a = 4; a < 130 && q.spout == 0; a += 2) if (p.k.finished(e + q.dir * a) > p.y + 90) q.spout = a + want;
    p.top = q.y - q.h - 14;
    p.offer("inlet", Up, q.u + (q.dir > 0 ? 24 : q.w - 40), q.y - 54, q.u + (q.dir > 0 ? 40 : q.w - 24), q.y - 54, {"valves"});
    p.covers(q.u + q.w / 2, q.y - q.h + 20); p.bears(q.u + 5, q.y - 20); p.bears(q.u + q.w - 5, q.y - 20);
    const bool grounded = p.on == "ground";
    return [q, grounded](const Kit& k) { draw_valves(k, q); if (grounded && q.spout == 0) for (const int a : {8, q.w / 2, q.w - 8}) seat(k, q.u + a, q.y + 1, 6); };
}

// ---- the tower in the lake that its water is drawn off through, at whichever depth is clean
Draw make_intake(Placing& p) {
    const int c = p.u + p.w / 2, w = std::min(p.w, 60), y = p.y, deep = p.on == "water" ? std::max(12, p.back) : 0, h = std::min(p.in("height"), y - std::max(p.ceiling(p.u, p.u + p.w, y), p.lid()) - 60), bridge = p.in("bridge");
    if (h < 40) return {};
    p.top = y - h - 40; p.bears(c, y - 10); p.covers(c, y - h + 20);
    p.a.taken.push_back({c - w / 2, y - h - 30, w, h + 30});
    const uint64_t s = p.seed;
    const bool grounded = p.on == "ground";
    return [=](const Kit& k) {
        if (!k.sees(c - w - 20 - std::abs(bridge), y - h - 80, 2 * w + 40 + 2 * std::abs(bridge), h + deep + 120)) return;
        const auto o = old_of(k);
        const int l = c - w / 2, top = y - h;
        k.p.poly(PLAY, {{l + 4.0, top + 0.0}, {l + w - 4.0, top + 0.0}, {l + w + 2.0, y + deep + 8.0}, {l - 2.0, y + deep + 8.0}}, o.wall).stain(PLAY, l - 2, top, w + 4, h + deep, {o.wall}, sooted(o.wall) != 0 ? sooted(o.wall) : ink::SOOT, 0.2, s, 13, 26);
        for (int v = top + 30; v < y; v += 34) k.p.box(PLAY, l - 1, v, w + 2, 3, o.ring);
        k.p.box(PLAY, l - 5, top - 5, w + 10, 7, o.coping).clear(l + 10, top + 6, w - 20, h - 12).box(REAR, l + 10, top + 6, w - 20, h - 12, ink::KILN).box(PLAY, l + 10, top + 34, w - 20, 4, ink::IRON);
        k.p.box(REAR, c - 1, top + 8, 3, h - 16, ink::BARE).ring(REAR, c, top + 22, 8, 2, ink::OXIDE).box(REAR, c - 8, top + 21, 17, 1, ink::OXIDE).box(REAR, l + 12, top + 10, 6, 1, ink::LAMP);
        k.p.box(PLAY, l + 3, top + 12, 7, 16, ink::PANE).box(PLAY, l + w - 10, top + 12, 7, 16, ink::PANE);
        k.p.poly(PLAY, {{l - 7.0, top - 4.0}, {c + 0.0, top - 34.0}, {l + w + 7.0, top - 4.0}}, ink::SLATE).box(PLAY, c - 2, top - 46, 4, 14, ink::LEAD).box(REAR, c - 6, top - 14, 12, 7, ink::LIT);
        if (std::abs(bridge) > 20) { const int d = bridge > 0 ? 1 : -1, a = d > 0 ? l + w - 2 : l + 2 + bridge, bw = std::abs(bridge); k.p.box(PLAY, a, y - 12, bw, 4, ink::IRON).box(PLAY, a, y - 13, bw, 1, ink::GRATE).line(PLAY, d > 0 ? a : a + bw, y + 6, (d > 0 ? a : a + bw) + d * 26, y - 9, 3, ink::IRON); rail(k, REAR, a, y - 13, bw, 10); if (deep > 0) for (const int g : {a + 4, a + bw - 8}) k.p.box(PLAY, g, y - 9, 4, deep + 14, ink::IRON); }
        if (grounded) { seat(k, l + 5, y + 7, 6); seat(k, l + w - 5, y + 7, 6); }
    };
}

// ---- what stands highest: a tower for watching the mountain, with its drum of paper, its mast and its light. It has moved since it was built, or it has not.
struct Lean {                                              // draws upright things on a slant, a few rows at a time
    const Kit& k; int y; double by;
    void box(int p, int u, int v, int w, int h, P c, std::uint8_t t = Built) const {
        if (std::abs(by) < 0.001) { k.p.box(p, u, v, w, h, c, t); return; }
        for (int q = v; q < v + h;) { const int at = R((y - q) * by); int e = q + 1; while (e < v + h && R((y - e) * by) == at) ++e; k.p.box(p, u + at, q, w, e - q, c, t); q = e; }
    }
};
Draw make_watch(Placing& p) {
    const int w = p.w, u = p.u, y = p.y, h = std::min(p.in("height"), y - std::max(p.ceiling(u, u + w, y), p.lid()) - 60);
    const double by = p.num("lean");
    if (h < 60) return {};
    p.top = y - h - 40; p.bears(u + 6, y - 14); p.bears(u + w - 6, y - 14); p.covers(u + w / 2, y - h + 20);
    if (std::abs(by) < 0.02) p.offer("face", Left, u, y - h + 30, u, y - 40);
    const uint64_t s = p.seed;
    const bool grounded = p.on == "ground";
    return [=](const Kit& k) {
        const int out = R(std::abs(by) * h) + 40;
        if (!k.sees(u - out - 30, y - h - 110, w + 2 * out + 60, h + 200)) return;
        const auto o = old_of(k);
        const Lean t{k, y, by};
        const int n = std::max(2, h / 48), fh = h / n, top = y - n * fh;
        Rng r(s);
        t.box(PLAY, u, top, w, y - top + 6, o.wall); t.box(PLAY, u, top, 9, y - top, o.ring); t.box(PLAY, u + w - 9, top, 9, y - top, o.ring);
        for (int i = 0; i < n; ++i) {
            const int a = y - (i + 1) * fh + 7, hh = fh - 7;
            t.box(PLAY, u + 9, a, w - 18, hh, 0, Air); t.box(REAR, u + 9, a, w - 18, hh, i % 2 ? ink::WALNUT : ink::KILN); t.box(REAR, u + 9, a, w - 18, 4, ink::SOOT);
            if (i + 1 == n) { t.box(REAR, u + 16, a + hh - 18, w - 34, 14, ink::BONE); t.box(REAR, u + 16, a + hh - 12, w - 34, 1, ink::OXIDE); t.box(REAR, u + 13, a + hh - 21, 4, 19, ink::BRASS); t.box(REAR, u + w - 20, a + hh - 21, 4, 19, ink::BRASS); t.box(REAR, u + w / 2 - 4, a + 6, 9, 2, ink::LAMP); }
            else if (i == 0) { t.box(REAR, u + 14, a + hh - 22, 14, 20, ink::MATTE); t.box(REAR, u + 32, a + hh - 13, 16, 11, ink::OAK); }
            else { t.box(REAR, u + 14, a + hh - 24, w / 3, 2, ink::OAK); t.box(REAR, u + 15, a + hh - 30, w / 3 - 2, 6, i % 2 ? ink::OXIDE : ink::GLAZE); t.box(REAR, u + w - 34, a + hh - 13, 20, 3, ink::PINE); }
            t.box(PLAY, u - 2, a - 7, w + 4, 7, o.coping); t.box(PLAY, u + 9, a - 3, w - 18, 3, ink::OAK);
            const int side = r.in(0, 1) * (w - 9);
            t.box(PLAY, u + side, a + 9, 9, std::min(18, hh - 14), ink::PANE);
        }
        t.box(PLAY, u - 2, y - 28, 11, 28, ink::MATTE); t.box(PLAY, u - 7, top - 5, w + 14, 8, o.coping);
        for (int a = 0; a + 9 < w + 14; a += 17) t.box(PLAY, u - 7 + a, top - 13, 10, 9, o.wall);                      // battlements, for no better reason than the rest of it
        const int c = u + w / 2;
        t.box(PLAY, c - 13, top - 30, 26, 26, WELD); t.box(PLAY, c - 9, top - 26, 18, 13, 0, Air); t.box(REAR, c - 9, top - 26, 18, 13, ink::LIT); t.box(PLAY, c - 17, top - 34, 34, 5, ink::LEAD); t.box(PLAY, c - 2, top - 74, 4, 42, ink::IRON); t.box(PLAY, c - 13, top - 62, 26, 2, ink::IRON); t.box(PLAY, c - 8, top - 52, 16, 2, ink::IRON);
        t.box(REAR, c - 2, top - 78, 4, 4, ink::LRED);
        if (std::abs(by) > 0.02) {                          // it went over with the ground. Somebody has propped it
            const int d = by > 0 ? 1 : -1, a = d > 0 ? u + w : u;
            for (const auto& [v, foot] : {std::pair{h * 6 / 10, 74}, std::pair{h * 3 / 10, 44}}) { const int px = a + R(v * by), g = k.finished(a + d * foot); k.p.line(PLAY, px, y - v, a + d * foot, g, 7, ink::OXIDE).box(PLAY, px - 5, y - v - 6, 10, 13, ink::MATTE).box(PLAY, a + d * foot - 12, g - 3, 24, 12, ink::DRESS); }
        }
        k.p.poly(PLAY, {{u - 6.0, y + 0.0}, {u + w + 6.0, y + 0.0}, {u + w + 15.0, y + 34.0}, {u - 15.0, y + 34.0}}, o.wall).box(PLAY, u - 9, y - 2, w + 18, 6, o.coping).box(PLAY, u - 14, y + 26, w + 28, 4, o.ring);
        (void)grounded;
    };
}

// ---- on top of the girder, over what hangs from it: the sheaves and the counterweight that can let it down
Draw make_winch(Placing& p) {
    const int u = p.u, w = p.w, y = p.y, h = std::min(p.in("height"), y - std::max(p.ceiling(u, u + w, y), p.lid()) - 30);
    if (h < 36) return {};
    p.top = y - h - 16; p.bears(u + 4, y - 14); p.bears(u + w - 5, y - 14); p.covers(u + w / 2, y - h + 14); p.k.needs(Flow::Power, u + w - 14, y - h + 14);
    return [=](const Kit& k) {
        if (!k.sees(u - 30, y - h - 40, w + 60, h + 60)) return;
        const int top = y - h, n = std::max(2, w / 44);
        const P steel = ink::OXIDE;
        k.p.clear(u, top, w, h).box(REAR, u, top, w, h, ink::KILN).box(REAR, u, top, w, 6, ink::SOOT);
        for (int i = 0; i < 2; ++i) { const int c = u + w * (i == 0 ? 30 : 68) / 100, rr = std::min(19, h / 2 - 5) - i * 4; k.p.ring(REAR, c, y - rr - 7, rr, 4, ink::BARE).disc(REAR, c, y - rr - 7, 4, ink::BRASS).box(REAR, c - rr, y - rr - 8, 2 * rr, 2, ink::BARE).box(REAR, c - 1, y - 2 * rr - 7, 2, 2 * rr, ink::BARE).box(REAR, c - rr - 3, y - 6, 2 * rr + 6, 5, ink::MATTE); }
        k.p.box(REAR, u + w / 2 - 6, top + 8, 12, 3, ink::MATTE).box(REAR, u + w / 2 - 4, top + 11, 8, 1, ink::LAMP);
        for (int i = 0; i <= n; ++i) { const int a = u + (w - 8) * i / n; k.p.box(PLAY, a, top, 8, h, steel).box(PLAY, a, top, 2, h, ink::SCORED).box(PLAY, a - 3, y - 6, 14, 6, ink::MATTE); }
        k.p.box(PLAY, u - 4, top - 2, w + 8, 7, steel).box(PLAY, u - 4, top - 2, w + 8, 1, ink::EDGE);
        { const Covering covering(k.c); for (int i = 0; i < n; ++i) { const int a = u + (w - 8) * i / n + 8, bw = u + (w - 8) * (i + 1) / n - a; k.p.box(PLAY, a, top + 5, bw, i % 2 == 0 ? h / 3 : 7, ink::CORR).box(PLAY, a, top + 5, bw, 1, ink::IRON); } }
        k.p.poly(PLAY, {{u - 9.0, top - 1.0}, {u + w * 0.34, top - 17.0}, {u + w * 0.62, top - 17.0}, {u + w + 9.0, top - 1.0}}, ink::LEAD).box(PLAY, R(u + w * 0.42), top - 26, 12, 10, ink::MATTE).box(PLAY, R(u + w * 0.42) - 3, top - 28, 18, 3, ink::IRON);
    };
}
} // namespace vulcan

void plan_caldera(const Settings& s, Site& t) {
    using namespace vulcan;
    const Crater q = crater_of(t, s.sky >= 200);
    const Lay lay{t, !t.right};
    const double L = q.L, high = t.top(), low = t.toe();
    std::vector<Ctrl> nat{{0, high, 1}, {q.crest * 0.52, mixd(high, q.ya, 0.40), 0.7}, {q.crest + 0.0, q.ya + 0.0, 0.3}, {q.s0 + 0.0, q.ys - 2.0, 0.1}, {q.f0 + 0.0, q.ys - 2.0, 0.1}};
    const double low_ = q.form == Lake ? q.floor : q.yl + 20.0, rim = q.form == Lake ? q.floor - 4.0 : q.yc - 40.0;
    nat.push_back({q.p0 - 12.0, rim, 0.1}); nat.push_back({q.mid() + 0.0, low_, 0.1});
    if (q.form == Breach) { nat.push_back({q.p1 + q.ledge + 20.0, q.yc - 14.0, 0.1}); 
        // One piece of the wall is left, standing in what ran past it.
        nat.push_back({q.lip - 74.0, q.yc - 6.0, 0.1}); nat.push_back({q.lip - 10.0, q.yb + 26.0, 0.2}); nat.push_back({q.lip + 14.0, q.yb - 1.0, 0.1}); nat.push_back({q.lip1 - 6.0, q.yb + 2.0, 0.1}); nat.push_back({q.lip1 + 40.0, mixd(q.yb, q.yc, 0.45), 0.3}); nat.push_back({q.lip1 + 96.0, q.yc - 4.0, 0.1});
        nat.push_back({q.end + 10.0, q.toe + 6.0, 0.2}); }
    else {
        nat.push_back({q.p1 + 12.0, rim, 0.1}); nat.push_back({q.lip + 0.0, q.yb - 1.0, 0.1}); nat.push_back({q.lip1 + 0.0, q.yb + 6.0, 0.1});
        if (q.form == Vent) { nat.push_back({q.end + 14.0, q.toe + 4.0, 0.3}); }
        else nat.push_back({mixd(q.lip1, L, 0.5), mixd(q.yb, low, 0.62), 0.6});
    }
    nat.push_back({L, low, 1});
    lay.natural(nat);
    lay.cut(q.crest - 34, q.crest + 40, q.ya);
    lay.slope(q.crest + 40, q.s0, q.ya, q.ys);
    lay.cut(q.s0, q.f0, q.ys);
    for (const auto& e : q.a) lay.cut(e.u0, e.u1, e.y);
    for (const auto& e : q.b) lay.cut(e.u0, e.u1, e.y);
    if (q.form == Lake) lay.cut(q.a.back().u1, q.b.front().u0, q.floor);
    else { lay.cut(q.p0 - q.ledge, q.p0, q.yc); lay.cut(q.p1, q.p1 + q.ledge, q.yc); lay.cut(q.p0, q.p1, q.yl); }
    const auto flow = flow_top(q);
    for (std::size_t i = 0; i + 1 < flow.size(); ++i) if (flow[i + 1].x - flow[i].x >= 1.5) lay.slope(R(flow[i].x), R(flow[i + 1].x), flow[i].y, flow[i + 1].y);
    if (q.form == Breach) { lay.slope(q.lip - 60, q.lip, q.yc - 10, q.yb + 70); lay.slope(q.lip1, q.lip1 + 86, q.yb, q.yc - 12); }
    lay.cut(q.lip, q.lip1, q.yb);
    t.anchors = {{"crest", lay.x(q.crest), q.ya}, {"vent", lay.x(q.mid()), q.yl}, {"lip", lay.x(q.lip), q.yb}};
}
void land_caldera(const Kit& k, std::vector<Socket>* out) {
    using namespace vulcan;
    const Crater q = crater_of(k.site, k.land.s.sky >= 200);
    if (!k.survey) {
        mountain(k, q);
        far_wall(k, q);
        throat(k, q);
        if (q.form != Lake) coolant_gallery(k, q);
        drowned(k, q);
        broken_vaults(k, q);
        rim_lake(k, q);
        lip_road(k, q);
    }
    int behind_wall = 200;
    if (q.form == Vent && given(k.site, "refuge", 1) > 0.5) { const int e = frost_lock(k, q); behind_wall = std::max(60, e + 4 - (q.p1 + q.ledge)); }
    const int L = q.L;
    offer(out, "ground", Up, q.crest - 32, q.ya, q.crest + 38, q.ya, {"crest", "rim"});
    offer(out, "ground", Up, q.lake() ? q.lake1 + 28 : q.s0 + 4, q.ys, q.f0 - 4, q.ys, {"shelf", "rim"});
    if (q.lake()) { offer(out, "water", Up, q.lake0 + 6, q.ys + 9, q.lake1 - 36, q.ys + 9, {"header"}, 0, 49); offer(out, "outlet", Right, q.f0, q.outlet - 15, q.f0, q.outlet + 15); }
    offer(out, "span", Up, q.f0, q.beam, q.lip, q.beam, {"crater"}, q.yl - q.beam);
    const int n = static_cast<int>(q.a.size()), m = static_cast<int>(q.b.size());
    for (int i = 0; i < n; ++i) {
        const auto& e = q.a[static_cast<std::size_t>(i)];
        const bool low_ = i + 1 == n;
        offer(out, "ground", Up, e.u0 + 14, e.y, e.u1 - 4, e.y, {"bench", "wet", low_ ? "lowest" : "upper"});
        const int top = i == 0 ? (q.form == Lake ? q.ys + 40 : q.outlet + 26) : q.a[static_cast<std::size_t>(i) - 1].y;
        offer(out, "riser", Right, e.u0, top, e.u0, e.y, {"wet", i == 0 ? "first" : "second"}, 0, i == 0 ? 330 : 270);
    }
    if (q.form != Lake) offer(out, "riser", Right, q.p0 - q.ledge, q.a.back().y + 40, q.p0 - q.ledge, q.yc, {"wet", "last"}, 0, 230);
    else {
        const int c = q.mid(), half = q.neck / 2, top = q.water - 46;
        offer(out, "deck", Up, c - half - 28, top, c + half + 28, top, {"shaft"});
        offer(out, "water", Up, q.a.back().u1 + 10, q.water, c - half - 40, q.water, {"lake", "wet"}, 0, q.floor - q.water - 40); offer(out, "water", Up, c + half + 40, q.water, q.b.front().u0 - 10, q.water, {"lake", "dry"}, 0, q.floor - q.water - 40);
    }
    for (int i = 0; i < m; ++i) {
        const auto& e = q.b[static_cast<std::size_t>(i)];
        offer(out, "ground", Up, e.u0 + 4, e.y, e.u1 - 18, e.y, {"bench", "dry", i == 0 ? "lowest" : "upper"});
        offer(out, "riser", Left, e.u0, e.y, e.u0, i == 0 ? (q.form == Lake ? e.y + 4 : q.yc) : q.b[static_cast<std::size_t>(i) - 1].y, {"dry", i == 0 ? "last" : "second"}, 0, i == 0 ? behind_wall : 270);
        if (i + 1 == m) offer(out, "riser", Left, q.lip, q.yb + 10, q.lip, e.y, {"dry", "first"}, 0, q.lip1 - q.lip + 20);
    }
    if (q.form == Breach) {
        offer(out, "riser", Left, q.lip, q.yb + 40, q.lip, q.yc - 12, {"ruin"}, 0, q.lip1 - q.lip - 8);
        offer(out, "ground", Up, q.p1 + q.ledge + 20, q.yc + 2, q.lip - 90, q.yc + 2, {"plain", "near"}); offer(out, "slope", Up, q.lip1 + 100, q.toe, q.end - 10, q.toe, {"plain", "far"});
    }
    offer(out, "ground", Up, q.lip + 4, q.yb, q.lip1 - 4, q.yb, {"lip", "rim"});
    offer(out, "slope", Up, 10, k.site.top(), q.crest - 40, q.ya, {"flank", "high"});
    offer(out, "slope", Up, q.form != Lake ? q.end + 20 : q.lip1 + 20, q.yb, L - 10, k.site.toe(), {"flank", "low"});
}
void end_caldera(const Kit& k) {
    using namespace vulcan;
    const Crater q = crater_of(k.site, k.land.s.sky >= 200);
    // Everything near the vent has been smoked for a century.
    const int x0 = k.p.flip ? k.p.ox - q.p1 - 40 : k.p.ox + q.p0 - 40;
    k.c.each(PLAY, x0, q.yc - 130, q.p1 - q.p0 + 80, 160, [&](int x, int y, P& v, std::uint8_t& tag) {
        if (tag != Built && tag != Skin) return;
        if (noise2(k.seed, x, y, 9, 23, 343) + (y - q.yc + 40) / 90.0 > 0.75) if (const P to = sooted(v); to != 0 && v != ink::DRESS) v = to;
    });
}
const Planners& caldera_planners() {
    static const Planners all{{"vaults", vulcan::make_vaults}, {"great-girder", vulcan::make_girder}, {"command-room", vulcan::make_command}, {"downpipe", vulcan::make_main}, {"valve-house", vulcan::make_valves}, {"intake-tower", vulcan::make_intake}, {"watch-tower", vulcan::make_watch}, {"winch-house", vulcan::make_winch}};
    return all;
}
void add_caldera(Catalogue& c) {
    std::vector<std::string> uses{"auto"};
    for (const auto& n : vulcan::nook_names()) uses.emplace_back(n.first);
    add_module(c, "vaults", "A wall that holds a bench, made of vaults one behind another; on level ground, a base to build on", {"riser", "ground", "deck"}, {"deck", "face"}, 60, 400, span(150, 280), {number("height", 96, 150, 46, 300, "Of a freestanding one"), number("deep", 210, 300, 60, 400, "How far the vaults go into the ground"), number("bay", 62, 84, 40, 140, "Width of one vault, before they are made uneven"), number("tiers", 0, 0, 0, 4, "One over the other. 0: as many as fit"), choice("front", uses, "What the first vault behind the wall is for"), choice("use", {"auto", "living", "plant", "stores", "guard"}, "What the others are for")});
    add_module(c, "great-girder", "One riveted girder from abutment to abutment, or the stump of one", {"span", "ground", "deck"}, {"deck", "under"}, 170, 1400, span(300, 600), {number("deep", 0, 0, 0, 90, "Depth. 0: from its length"), number("reach", 1, 1, 0.2, 1, "Share of its length still there"), number("grip", 84, 100, 40, 160, "How far its ends go into what holds them"), number("stay", 1, 1, 0, 1, "Whether the low end is tied back over a tower"), number("crab", 1, 1, 0, 1, "Chance of a travelling hook under it"), number("clear", 90, 150, 50, 380, "Under it, where it stands on piers of its own"), choice("paint", {"auto", "oxide", "midnight", "bare", "bone"}, "Of its web")});
    add_module(c, "command-room", "A glazed room that leans out over what it watches, hung from a girder or raised on legs", {"under", "ground", "deck"}, {"roof"}, 170, 300, span(256, 290), {number("height", 128, 142, 96, 160, "Roof to belly"), number("drop", 46, 60, 20, 140, "Length of its hangers"), number("lift", 40, 60, 20, 200, "Height of its legs, where it has them"), number("prow", -1, -1, -1, 1, "Which way it looks: under 0 to the high side")});
    add_module(c, "downpipe", "A main as thick as a room, full of water, on saddles", {"any"}, {}, 1, 2000, span(1, 2000), {number("bore", 24, 24, 12, 34, "Clear width inside"), number("beside", 2, 2, 0, 3, "Older mains behind it")}, true);
    add_module(c, "valve-house", "A tank under a gear loft, with a shutter in its floor over a culvert and a lip", {"ground", "deck"}, {"inlet"}, 84, 130, span(92, 108), {number("height", 118, 128, 96, 170, "To its eaves"), number("spout", 26, 26, 4, 60, "How far its lip reaches beyond the edge"), number("side", 1, 1, -1, 1, "Which way it lets go: under 0 to the high side")});
    add_module(c, "intake-tower", "A stone tower in a lake that water is drawn off through", {"water", "ground", "deck"}, {}, 40, 70, span(44, 56), {number("height", 64, 90, 40, 200, "Above the water"), number("bridge", 60, 90, -200, 200, "Length of its footbridge: positive towards the low side")});
    add_module(c, "watch-tower", "A tower for watching the mountain, upright or not", {"ground", "deck"}, {"face"}, 44, 110, span(66, 80), {number("height", 140, 180, 60, 360, "Without its mast"), number("lean", 0, 0, -0.25, 0.25, "Cells over per cell up: positive towards the low side")});
    add_module(c, "winch-house", "Sheaves and a counterweight in a steel house, over something heavy that hangs", {"deck", "ground"}, {}, 70, 180, span(104, 132), {number("height", 44, 56, 36, 90, "To its eaves")});
    add_landform(c, "caldera", "A crater and what was built into its walls and over its vent", {"vent", "lake", "breach"}, {"ground", "riser", "span", "water", "outlet", "slope"}, 432, 470, 2, {number("rim", 420, 480, 200, 560, "How far the high lip stands above the country round it"), number("depth", 500, 545, 230, 580, "From the shelf on the rim down to the lava"), number("throat", 290, 340, 160, 420, "Width of the vent, in a district of the ordinary length"), number("saddle", 70, 100, 20, 260, "How far the opposite rim dips"), number("refuge", 1, 1, 0, 1, "Whether there is an overflow, a snow pit and a refuge behind it")});
}
constexpr std::string_view kCalderaShipped = R"json({
"styles":{
 "crater-iron":{"base":"civic","wall":["steel-plate",45],"trim":"steel-matte","frame":"paint-oxide","brace":"iron","roof":"lead","back":"brick-soot","dado":"steel-matte","accent":"brass","metal":"pipe"},
 "crater-cool":{"base":"civic","wall":"paint-bone","trim":"verdigris","frame":"paint-bone","brace":"steel-pale","roof":"verdigris","back":"brick-glazed","dado":"tile","accent":"brass","metal":"copper","hold":"brick-limewash"}},
"kinds":{"caldera":{"title":"Caldera works","what":"A crater worked for its heat, and what was hung over the vent afterwards","landform":"caldera","variants":{
 "works":{"title":"Girder over the vent","shape":"vent","rules":[
  {"id":"walls-first","module":"vaults","on":"riser","of":"first","take":"all","set":{"front":["dock"],"use":["guard","stores"]}},
  {"id":"walls-second","module":"vaults","on":"riser","of":"second","take":"all","set":{"front":["quarters","mess","work"],"use":["living","living","stores"],"tiers":[1,2]}},
  {"id":"walls-cold","module":"vaults","on":"riser","of":"wet","without":["first","second"],"take":"all","set":{"front":"coolers","use":"plant","tiers":1}},
  {"id":"walls-hot","module":"vaults","on":"riser","of":"last","without":["wet"],"take":"all","set":{"front":"turbine","use":"plant","tiers":1,"bay":[104,124]}},
  {"id":"girder","module":"great-girder","on":"span","of":"crater","take":"fill"},
  {"id":"command","module":"command-room","on":"under","of":"over","take":"one","align":"start"},
  {"id":"valves","module":"valve-house","on":"ground","of":"wet","order":"lowest","align":"end"},
  {"id":"main","module":"downpipe","on":"outlet","to":"inlet","to_of":"valves"},
  {"id":"intake","module":"intake-tower","on":"water","of":"header","align":"start"},
  {"id":"watch","module":"watch-tower","on":"ground","of":"crest","align":"middle"},
  {"id":"winch","module":"winch-house","on":"deck","of":"over","align":"start","inset":60},
  {"id":"condenser","module":"vessel","on":"ground","of":"dry","order":"lowest","align":"end","width":[58,70],"style":"crater-iron","set":{"height":[96,124]}},
  {"id":"receiver","module":"tank","on":"ground","of":"dry","order":"lowest","align":"end","width":[44,54],"inset":8,"style":"crater-iron","set":{"height":[66,84],"legs":[14,20]}},
  {"id":"huts","module":"pod","on":"slope","of":"low","take":"pack","dense":0.35,"gap":[10,60],"style":"crater-iron"},
  {"id":"bench-lights","module":"lamp","on":"ground","of":"bench","take":"pack","dense":0.5,"gap":[30,90]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.3,"gap":[8,60],"set":{"dead":0.75}}]},
 "drowned":{"title":"Drowned crater","shape":"lake","rules":[
  {"id":"walls","module":"vaults","on":"riser","of":"first","take":"all","style":"crater-cool","set":{"front":["mess","study"],"use":["living","stores"]}},
  {"id":"pump-house","module":"cage","on":"deck","of":"shaft","take":"fill","style":"crater-cool","set":{"storeys":[2,3],"plant":0.3,"clad":0.7,"use":"pumps","outline":"level"}},
  {"id":"hoist","module":"headframe","on":"deck","of":"pump-house","style":"crater-cool","set":{"height":[120,160]}},
  {"id":"causeway","module":"gangway","on":"ground","of":"bench","to":"deck","to_of":"shaft","count":2},
  {"id":"dredger","module":"ship","on":"water","of":"lake","align":"middle","width":[160,200],"set":{"depth":46,"draught":24}},
  {"id":"terrace","module":"vaults","on":"ground","of":"shelf","take":"fill","style":"crater-cool","set":{"height":[52,60],"tiers":1,"front":"mess","use":"living"}},
  {"id":"baths","module":"house","on":"deck","of":"terrace","take":"each","share":[0.7,0.9],"align":"middle","style":"verdigris","set":{"storeys":[1,3],"mass":["nave","slab"],"roof":["glass","dome"],"use":"canteen"}},
  {"id":"watch","module":"watch-tower","on":"ground","of":"crest","align":"middle"},
  {"id":"quay-lights","module":"lamp","on":"ground","of":"bench","take":"pack","dense":0.7,"gap":[24,70]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.55,"gap":[4,36],"set":{"dead":0.15}}]},
 "breach":{"title":"Breached wall","shape":"breach","rules":[
  {"id":"walls-first","module":"vaults","on":"riser","of":"first","take":"all","set":{"front":["work","dock"],"use":["guard","stores"]}},
  {"id":"walls-second","module":"vaults","on":"riser","of":["second","last"],"take":"all","set":{"front":["mess","quarters","coolers"],"use":["living","plant"]}},
  {"id":"ruin","module":"vaults","on":"riser","of":"ruin","take":"all","set":{"front":"dark","use":"stores"}},
  {"id":"stump","module":"great-girder","on":"span","of":"crater","take":"fill","set":{"reach":[0.5,0.58],"crab":0}},
  {"id":"command","module":"command-room","on":"under","of":"over","take":"one","align":"end","width":[190,224],"set":{"height":[112,122],"drop":[40,52],"prow":1}},
  {"id":"valves","module":"valve-house","on":"ground","of":"wet","order":"lowest","align":"end"},
  {"id":"main","module":"downpipe","on":"outlet","to":"inlet","to_of":"valves"},
  {"id":"intake","module":"intake-tower","on":"water","of":"header","align":"start"},
  {"id":"leaning","module":"watch-tower","on":"ground","of":"lip","align":"middle","width":[62,74],"set":{"height":[150,190],"lean":[0.1,0.15]}},
  {"id":"camp","module":"pod","on":"slope","of":"plain","take":"pack","dense":0.55,"gap":[6,60],"style":"crater-iron","set":{"lift":[6,18]}},
  {"id":"camp-upper","module":"pod","on":"roof","of":"camp","take":"each","chance":0.35,"style":"crater-iron"},
  {"id":"scrap","module":"boxes","on":"ground","of":"plain","take":"pack","dense":0.4,"gap":[8,50],"set":{"high":[1,3]}},
  {"id":"bench-lights","module":"lamp","on":"ground","of":["bench","plain"],"take":"pack","dense":0.4,"gap":[40,110]},
  {"id":"growth","module":"scrub","on":"slope","of":"flank","take":"pack","dense":0.3,"gap":[8,60],"set":{"dead":0.75}}]}}}
}}
)json";
