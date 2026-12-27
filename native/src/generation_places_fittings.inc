// Common to the six surveyed sites. Design coordinates are measured down
// from the top of the drawing. Only the Plan boundary converts to strip y.
namespace editions {
void space(Canvas& c, const std::string& role, int x, int y, int w, int h) {
    if (c.survey) c.survey->push_back({role, "room", "site", x, y, w, h, {}, {}});
}

void conduit(Canvas& c, int plane, int x, int y, int w, int h, P casing, P trim) {
    if (w < 1 || h < 1) return;
    const int n = std::max(w, h), d = std::min(w, h);
    const auto strip = [&](int u, int v, int a, int b, P stock) {
        if (w >= h) c.box(plane, x + u, y + v, a, b, stock);
        else c.box(plane, x + v, y + u, b, a, stock);
    };
    strip(0, 0, n, d, casing);
    if (d > 3) strip(0, d - 2, n, 2, ink::MATTE);
    if (d > 6) strip(0, 1, n, 1, ink::ZINC);
    for (int i = 0; i < n - 3; i += 52) strip(i, -1, 3, d + 2, trim);
    if (n >= 8) strip(n - 3, -1, 3, d + 2, trim);
}

void placard(Canvas& c, int plane, int x, int y, int w, P face, P lamp) {
    c.box(plane, x, y, w, 9, look(62,114)).box(plane, x + 1, y + 1, w - 2, 6, face)
        .box(plane, x + 3, y + 2, w - 6, 2, lamp);
    for (int a = 8; a < w - 4; a += 9) c.box(plane, x + a, y + 1, 1, 6, ink::MATTE);
}

// Break in the render, two exposed stirrups and a line of aggregate.
// On a dressing plane these have neither mass nor support authority.
void scab(Canvas& c, int plane, int x, int y, int w, int h) {
    c.box(plane, x, y + h / 3, w, h - h / 3, look(311,93))
        .box(plane, x + w / 4, y, w / 2, h, look(58,101))
        .box(plane, x + 3, y + h / 3 + 1, w - 6, h / 2, look(58,102));
    for (int a = 5; a < w - 3; a += 8)
        c.box(plane, x + a, y + h / 3, 1, h - h / 3, ink::RUST);
}
}
