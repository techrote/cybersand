// What lies beyond. The far layer is an hour of the day and an industrial horizon; the middle layer is the next hillside.
// Both keep to a few quiet tones, so whatever stands in front of them stays readable.
namespace far_ink { constexpr P NIGHT = 101, DUSK = 50, OLIVE = 169, UMBER = 171, RUSSET = 167, EMBER = 186; }
void far_works(const Pen& p, int plane, int u, int y, Rng& r, P body, P edge, P light, double size) {
    const auto z = [&](double v) { return std::max(1, R(v * size)); };
    const auto lights = [&](int a, int b, int w, int h, double share) { for (int q = b + z(6); q < b + h - z(6); q += z(9)) for (int e = a + z(5); e < a + w - z(5); e += z(8)) if (r.chance(share)) p.box(plane, e, q, z(3), z(4), light); };
    switch (r.in(0, 11)) {
    case 0: for (int i = 0, n = r.in(2, 4); i < n; ++i) { const int h = z(r.in(90, 170)), a = u + i * z(26); p.poly(plane, {{a + 0.0, y + 9.0}, {a + z(3) + 0.0, y - h + 0.0}, {a + z(9) + 0.0, y - h + 0.0}, {a + z(12) + 0.0, y + 9.0}}, body).box(plane, a + z(2), y - h, z(8), z(3), edge); } break;
    case 1: { const int w = z(84), h = z(r.in(56, 84)); p.box(plane, u, y - h, w, h + 9, body).arc(plane, u + w / 2.0, y - h, w / 2.0, z(13), 0, body, -1, 0); for (int i = 0; i <= 6; ++i) p.box(plane, u + i * w / 6 - 1, y - h - z(24), z(2), h + z(24), edge); p.box(plane, u, y - h - z(24), w, z(3), edge).box(plane, u, y - h / 2 - z(10), w, z(2), edge); break; }
    case 2: { const int n = r.in(3, 5), h = z(34); for (int i = 0; i < n; ++i) p.poly(plane, {{u + i * z(30) + 0.0, y - h + 0.0}, {u + i * z(30) + 0.0, y - h - z(18) + 0.0}, {u + (i + 1) * z(30) + 0.0, y - h + 0.0}}, body); p.box(plane, u, y - h, n * z(30), h + 9, body); lights(u, y - h, n * z(30), h, 0.16); break; }
    case 3: { const int w = z(r.in(34, 52)), h = z(r.in(110, 190)); p.box(plane, u, y - h, w, h + 9, body).box(plane, u + z(7), y - h - z(16), w - z(14), z(16), body).box(plane, u + w / 2, y - h - z(46), z(2), z(30), edge).box(plane, u, y - h, w, z(2), edge); lights(u, y - h, w, h, 0.24); break; }
    case 4: for (int v = 0, h = z(130); v < h; ++v) { const double t = static_cast<double>(v) / h, k = 0.62 + 0.55 * (t - 0.3) * (t - 0.3) * 1.6; p.box(plane, u + z(46) - R(z(46) * k), y - h + v, 2 * R(z(46) * k), 1, v < z(4) ? edge : body); } break;
    case 5: { const int h = z(r.in(120, 160)), c = u + z(20); p.line(plane, c - z(16), y + 6, c - z(3), y - h, z(3), edge).line(plane, c + z(16), y + 6, c + z(3), y - h, z(3), edge).box(plane, c - z(24), y - h + z(14), z(48), z(2), edge).box(plane, c - z(18), y - h + z(34), z(36), z(2), edge); break; }
    case 6: { const int h = z(r.in(100, 140)); p.line(plane, u, y + 6, u + z(14), y - h, z(4), edge).line(plane, u + z(28), y + 6, u + z(14), y - h, z(4), edge).ring(plane, u + z(14), y - h - z(8), z(11), z(3), edge).box(plane, u + z(30), y - z(40), z(60), z(49), body); lights(u + z(30), y - z(40), z(60), z(40), 0.2); break; }
    case 7: { const int n = r.in(3, 6), h = z(r.in(60, 100)), b = z(44); p.box(plane, u, y - h, n * b, z(12), body).box(plane, u, y - h, n * b, z(2), edge); for (int i = 0; i <= n; ++i) p.box(plane, u + i * b - z(4), y - h, z(8), h + 9, body); break; }                           // a viaduct that has lost its railway
    case 8: { const int h = z(r.in(120, 170)), w = z(r.in(130, 190)), a = u + z(10), e = u + w; p.box(plane, u, y - h, w + z(20), z(12), body).box(plane, u, y - h, w + z(20), z(2), edge); for (const int c : {a, e}) p.line(plane, c - z(13), y + 6, c, y - h, z(4), body).line(plane, c + z(13), y + 6, c, y - h, z(4), body); p.box(plane, u + w / 3, y - h - z(14), z(26), z(14), body).box(plane, u + w / 2, y - h, z(1), h / 2, edge); break; }
    case 9: { int x = u, h = z(r.in(50, 80)); for (int i = 0, n = r.in(3, 5); i < n; ++i) { const int w = z(r.in(26, 50)), up = z(r.in(-30, 56)); p.box(plane, x, y - h, w, h + 9, body).box(plane, x, y - h, w, z(2), edge); lights(x, y - h, w, h, 0.13); x += w; h = std::clamp(h + up, z(30), z(190)); } break; }                         // stepped, one era on another
    default: { const int w = z(r.in(60, 120)), h = z(r.in(26, 58)); p.box(plane, u, y - h, w, h + 9, body).poly(plane, {{u - 3.0, y - h + 0.0}, {u + w / 2.0, y - h - z(20) + 0.0}, {u + w + 3.0, y - h + 0.0}}, body); lights(u, y - h, w, h, 0.18); break; }
    }
}
void draw_far(const Land& land, Canvas& c) {
    const auto seed = land.s.seed;
    using namespace far_ink;
    constexpr std::array<std::array<P, 6>, 4> hours{{{NIGHT, DUSK, OLIVE, UMBER, RUSSET, EMBER}, {NIGHT, NIGHT, DUSK, ink::SOOT, OLIVE, UMBER}, {ink::SOOT, DUSK, DUSK, OLIVE, OLIVE, UMBER}, {NIGHT, ink::SOOT, DUSK, OLIVE, RUSSET, EMBER}}};
    const auto& tones = hours[hash(seed, 0, 0, 130) % hours.size()];
    const Pen p{&c, 0};
    const int x1 = c.x0 + c.w;
    for (int x = fdiv(c.x0, 4) * 4; x < x1; x += 4) {
        int top = std::min(0, c.y0);
        for (int i = 0; i < 6; ++i) {
            const int e = i == 5 ? kDepth : 62 + i * 88 + R(noise1(seed, x, 420, 131 + static_cast<uint64_t>(i)) * 26 + noise1(seed, x, 90, 141 + static_cast<uint64_t>(i)) * 7);
            c.box(FAR, x, top, 4, e - top, tones[static_cast<std::size_t>(i)]);
            top = std::max(top, e);
        }
    }
    for (int j = fdiv(c.x0, 260) - 2; j * 260 < x1 + 600; ++j) for (int q = 0; q < 3; ++q) {                       // cloud in long flat streaks
        Rng r(hash(seed, j, q, 150));
        const int cx = j * 260 + r.in(0, 260), cy = r.in(60, 400), w = r.in(90, 300), h = r.in(3, 9), band = std::clamp((cy - 30) / 88, 0, 4);
        for (int v = 0; v < h; v += 2) { const double t = (v + 1.0) / h; const int half = R(w * std::sqrt(1 - t * t)); p.box(FAR, cx - half, cy - v, 2 * half, 2, tones[static_cast<std::size_t>(band + 1)]); }
    }
    struct Ridge { int y, amp; double wide; P land, body, edge; int step; double size; uint64_t lane; };
    for (const auto& q : {Ridge{452, 34, 520, DUSK, DUSK, ink::SOOT, 150, 0.8, 160}, Ridge{512, 40, 390, ink::SOOT, ink::SOOT, ink::MATTE, 210, 1.25, 170}}) {
        const auto line = [&](int x) { return q.y + R(noise1(seed, x, q.wide, q.lane) * q.amp + noise1(seed, x, q.wide / 5, q.lane + 1) * q.amp / 5); };
        for (int j = fdiv(c.x0, q.step) - 2; j * q.step < x1 + 40; ++j) { Rng r(hash(seed, j, 0, q.lane + 2)); const int u = j * q.step + r.in(0, q.step / 2); if (r.chance(0.72)) far_works(p, FAR, u, line(u + 20) + 4, r, q.body, q.edge, r.chance(0.7) ? ink::LIT : ink::COOL, q.size); }
        for (int x = fdiv(c.x0, 4) * 4; x < x1; x += 4) c.box(FAR, x, line(x), 4, kDepth, q.land);
    }
    // the next hill along
    const auto hill = [&](int x) { return 452 + R(noise1(seed, x, 640, 180) * 78 + noise1(seed, x, 170, 181) * 20 + noise1(seed, x, 40, 182) * 3); };
    for (int j = fdiv(c.x0, 230) - 2; j * 230 < x1 + 40; ++j) {
        Rng r(hash(seed, j, 0, 183));
        const int u = j * 230 + r.in(0, 120);
        if (r.chance(0.78)) { const P body = r.chance(0.35) ? ink::KILN : ink::SOOT; const double size = r.range(1.3, 2.1); far_works(p, MID, u, hill(u + 24) + 5, r, body, ink::MATTE, ink::LIT, size); }
        for (int i = 0; i < 5; ++i) { const int a = j * 230 + r.in(0, 230); const bool here = r.chance(0.16); const uint64_t g = r.next(); if (here) tree(c, MID, a, hill(a) + 3, 26, 48, g, ink::CHAR, ink::MOSSD, ink::MOSSD); }
    }
    for (int x = fdiv(c.x0, 4) * 4; x < x1; x += 4) c.box(MID, x, hill(x), 4, 3, noise1(seed, x, 210, 183) > 0.35 ? ink::MOSSD : ink::DEEP).box(MID, x, hill(x) + 4, 4, kDepth, ink::SOOT);
    // Its face falls towards us in shelves: a road, a wall, a few lit houses, woods in the hollows between.
    constexpr std::array<P, 4> shelf_ink{ink::SOOT, ink::MATTE, ink::SOOT, look(40, 17)};
    for (int v = 1; v <= 6; ++v) {
        const auto lane = 184 + static_cast<uint64_t>(v) * 3;
        const auto line = [&](int x) { return hill(x) + v * 50 - 14 + R(noise1(seed, x, 290, lane) * 24 + noise1(seed, x, 71, lane + 1) * 6); };
        for (int x = fdiv(c.x0, 8) * 8; x < x1; x += 8) { const int y = line(x); c.box(MID, x, y, 8, kDepth, shelf_ink[static_cast<std::size_t>(v % 4)]).box(MID, x, y, 8, 3, noise1(seed, x, 130, lane + 2) > 0.5 ? ink::MOSSD : ink::DEEP); }
        for (int j = fdiv(c.x0, 170) - 1; j * 170 < x1 + 40; ++j) {
            Rng r(hash(seed, j, v, 199));
            const int u = j * 170 + r.in(0, 110);
            if (r.chance(0.5)) { const P body = r.chance(0.5) ? ink::KILN : ink::BASALT; const double size = r.range(0.55, 0.85); far_works(p, MID, u, line(u + 20) + 3, r, body, ink::MATTE, ink::LIT, size); }
            else if (r.chance(0.16)) for (int i = 0, e = r.in(2, 4); i < e; ++i) { const int a = u + i * r.in(14, 26); tree(c, MID, a, line(a) + 2, 26, 46, r.next(), ink::CHAR, ink::MOSSD, ink::MOSSD); }
        }
    }
}
