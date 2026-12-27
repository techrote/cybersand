// Paint values, seeded choice, noise, and the clipped four-plane canvas the planner draws on.
// Only + - * / and sqrt touch a coordinate, so Windows and Linux builds agree to the cell.
using P = Paint;
using std::int64_t;
using std::uint64_t;

constexpr P look(int material, int finish) { return static_cast<P>(material) | static_cast<P>(finish) << 16U; }
namespace ink {
// ground
constexpr P TURF = 56, EARTH = 109, CLAY = 103, HEARTH = 204, CHALK = 99, GYPSUM = 107, BASALT = 100, COALROCK = 95,
    FACET = look(40, 16), DEEP = look(40, 17), DRESS = look(40, 18), GABION = 112, COBBLE = 41, MOSSCOB = 42, OBSIDIAN = 101,
    PEAT = 202, WATER = 3, MOSS = 97, MOSSD = look(97, 22), MOSSF = look(97, 23), MOSSDRY = look(97, 24);
// masonry
constexpr P BRICK = 57, BLUE = 38, RED = 43, KILN = look(57, 8), LIME = look(57, 9), GLAZE = look(57, 10), FIREBRICK = 104, PLASTER = 44,
    TILE = 70, TERRAZZO = 111, SLATE = 49, MARBLE = 98;
// concrete
constexpr P CONC = 58, SOOT = look(58, 1), PALE = look(58, 2), BOARD = look(58, 4), ASPHALT = 59;
// timber
constexpr P OAK = 46, TAR = look(46, 3), SILVER = look(46, 11), FLAKE = look(46, 12), PINE = 81, WALNUT = 84, CHAR = 90, LOG = 83;
// metal
constexpr P IRON = 50, LEAD = 51, BRONZE = 52, COPPER = 53, VERDI = 54, PLATE = 62, MATTE = look(62, 5), SCORED = look(62, 6),
    EDGE = look(62, 7), PAINT = 63, OXIDE = look(63, 19), BONE = look(63, 20), BAND = look(63, 21), NAVY = look(63, 30),
    SIGNAL = look(63, 31), CORR = 64, RUST = 65, GRATE = 66, MESH = 67, PIPE = 68, CUPIPE = 69, RUBBER = 73, CABLE = 74,
    HAZARD = 76, ZINC = 113, BARE = 117, BRASS = 119;
// glass and light
constexpr P PANE = look(72, 13), FLUTE = look(72, 14), AMBER = look(72, 15), LIT = look(72, 28), COOL = look(72, 29),
    BLOCK = 120, CYAN = 77, LAMP = 79, WHITE = 80, LRED = look(231, 27), LGREEN = look(231, 26), LAMBER = look(231, 25);
}

uint64_t mix(uint64_t v) noexcept {
    v += UINT64_C(0x9e3779b97f4a7c15);
    v = (v ^ (v >> 30U)) * UINT64_C(0xbf58476d1ce4e5b9);
    v = (v ^ (v >> 27U)) * UINT64_C(0x94d049bb133111eb);
    return v ^ (v >> 31U);
}
uint64_t hash(uint64_t seed, int64_t a, int64_t b = 0, uint64_t lane = 0) noexcept {
    return mix(seed ^ mix(static_cast<uint64_t>(a)) ^ std::rotl(mix(static_cast<uint64_t>(b)), 27) ^ mix(lane + 0x51ed27));
}
double unit(uint64_t v) noexcept { return static_cast<double>(v >> 11U) * 0x1.0p-53; }
int fdiv(int a, int b) noexcept { const int q = a / b; return q - static_cast<int>(a % b < 0); }
int fmod_(int a, int b) noexcept { const int r = a % b; return r < 0 ? r + b : r; }
int I(double v) noexcept { return static_cast<int>(std::floor(v)); }
int R(double v) noexcept { return static_cast<int>(std::floor(v + 0.5)); }
double smooth(double t) noexcept { return t * t * (3.0 - 2.0 * t); }
double clamp01(double t) noexcept { return t < 0.0 ? 0.0 : t > 1.0 ? 1.0 : t; }
double mixd(double a, double b, double t) noexcept { return a + (b - a) * t; }
// Smooth value noise, -1 .. 1.
double noise1(uint64_t seed, double x, double scale, uint64_t lane) noexcept {
    const double s = x / scale, f = std::floor(s);
    const auto i = static_cast<int64_t>(f);
    return 2.0 * mixd(unit(hash(seed, i, 0, lane)), unit(hash(seed, i + 1, 0, lane)), smooth(s - f)) - 1.0;
}
double noise2(uint64_t seed, double x, double y, double sx, double sy, uint64_t lane) noexcept {
    const double a = x / sx, b = y / sy, fa = std::floor(a), fb = std::floor(b);
    const auto i = static_cast<int64_t>(fa), j = static_cast<int64_t>(fb);
    const double u = smooth(a - fa), v = smooth(b - fb);
    return 2.0 * mixd(mixd(unit(hash(seed, i, j, lane)), unit(hash(seed, i + 1, j, lane)), u),
        mixd(unit(hash(seed, i, j + 1, lane)), unit(hash(seed, i + 1, j + 1, lane)), u), v) - 1.0;
}

struct Rng {
    uint64_t s;
    explicit Rng(uint64_t seed) : s(seed) {}
    uint64_t next() noexcept { s += UINT64_C(0x9e3779b97f4a7c15); return mix(s); }
    double u() noexcept { return unit(next()); }
    int in(int a, int b) noexcept { return a + static_cast<int>(next() % static_cast<uint64_t>(std::max(1, b - a + 1))); }
    double range(double a, double b) noexcept { return a + (b - a) * u(); }
    bool chance(double p) noexcept { return u() < p; }
    template<class T, std::size_t N> const T& pick(const std::array<T, N>& v) noexcept { return v[next() % N]; }
};

// What a Play cell is, so later passes can dress ground without touching a building and the reverse.
// Built carries. Skin only covers: take it off and whatever it hid is still held up.
enum Tag : std::uint8_t { Air, Ground, Fill, Built, Wet, Skin };
struct Pt { double x, y; };
constexpr int PLAY = 0, REAR = 1, MID = 2, FAR = 3;

struct Canvas {
    int x0, y0, w, h;
    std::array<std::vector<P>, kPlanes> a;
    std::vector<std::uint8_t> tag;
    std::vector<Part>* survey = nullptr;                // optional, for a zero-area inventory pass
    bool skin = false;                                 // while set, what would be Built is Skin
    bool into = false;                                 // while set, only open space is filled, and never right up to what is above it
    explicit Canvas(const RectI64& r) : x0(static_cast<int>(r.x)), y0(static_cast<int>(r.y)),
        w(static_cast<int>(r.width)), h(static_cast<int>(r.height)) {
        const auto n = static_cast<std::size_t>(w) * static_cast<std::size_t>(h);
        for (auto& plane : a) plane.assign(n, 0);
        tag.assign(n, Air);
    }
    [[nodiscard]] std::size_t at(int x, int y) const noexcept {
        return static_cast<std::size_t>(y - y0) * static_cast<std::size_t>(w) + static_cast<std::size_t>(x - x0);
    }
    [[nodiscard]] bool has(int x, int y) const noexcept { return x >= x0 && y >= y0 && x < x0 + w && y < y0 + h; }
    [[nodiscard]] bool sees(int x, int y, int bw, int bh) const noexcept {
        // A zero-area survey canvas must never enter draw-only branches. Otherwise
        // a frame straddling its origin can add cladding to the service routing
        // plan for one slice and leave it out of the neighbouring slice.
        return w > 0 && h > 0 && bw > 0 && bh > 0 &&
               x < x0 + w && y < y0 + h && x + bw > x0 && y + bh > y0;
    }
    Canvas& box(int p, int x, int y, int bw, int bh, P v, std::uint8_t t = Built) noexcept {
        const int l = std::max(x, x0), r = std::min(x + bw, x0 + w), top = std::max(y, y0), b = std::min(y + bh, y0 + h);
        if (l >= r || top >= b) return *this;
        auto& plane = a[static_cast<std::size_t>(p)];
        if (skin && t == Built) t = Skin;
        if (into && p == PLAY && v != 0) {
            // Weight takes the shortest way down. A filling that touched the arch over it would carry the arch, so it stops two short.
            for (int q = top; q < b; ++q) for (int c = l; c < r; ++c) {
                const auto i = at(c, q);
                const auto bears = [&](int up) { return q - up >= y0 && tag[at(c, q - up)] == Built; };
                if ((tag[i] == Air || tag[i] == Skin) && !bears(1) && !bears(2)) { plane[i] = v; tag[i] = Skin; }
            }
            return *this;
        }
        for (int q = top; q < b; ++q) {
            const auto i = static_cast<std::ptrdiff_t>(at(l, q));
            std::fill_n(plane.begin() + i, r - l, v);
            if (p == PLAY) std::fill_n(tag.begin() + i, r - l, v == 0 ? std::uint8_t{Air} : t);
        }
        return *this;
    }
    // Visit the cells of a box that lie in this window: f(x, y, paint&, tag&).
    template<class F> void each(int p, int x, int y, int bw, int bh, F f) {
        const int l = std::max(x, x0), r = std::min(x + bw, x0 + w), top = std::max(y, y0), b = std::min(y + bh, y0 + h);
        for (int q = top; q < b; ++q) for (int c = l; c < r; ++c) { const auto i = at(c, q); f(c, q, a[static_cast<std::size_t>(p)][i], tag[i]); }
    }
};

struct Filling {                                       // everything drawn while this lives fills an opening
    Canvas& c;
    explicit Filling(Canvas& canvas) : c(canvas) { c.into = true; }
    ~Filling() { c.into = false; }
    Filling(const Filling&) = delete;
    Filling& operator=(const Filling&) = delete;
};
struct Covering {                                      // everything drawn while this lives is cladding
    Canvas& c; bool was;
    explicit Covering(Canvas& canvas) : c(canvas), was(canvas.skin) { c.skin = true; }
    ~Covering() { c.skin = was; }
    Covering(const Covering&) = delete;
    Covering& operator=(const Covering&) = delete;
};

// Draws in a district's own coordinates. A mirrored district is drawn by the same rules.
struct Pen {
    Canvas* c;
    int ox;
    bool flip = false;
    [[nodiscard]] int wx(int u) const noexcept { return flip ? ox - u : ox + u; }        // the cell edge at u
    const Pen& box(int p, int u, int y, int w, int h, P v, std::uint8_t t = Built) const noexcept {
        if (w > 0 && h > 0) c->box(p, flip ? ox - u - w : ox + u, y, w, h, v, t);
        return *this;
    }
    const Pen& clear(int u, int y, int w, int h) const noexcept { return box(PLAY, u, y, w, h, 0); }
    const Pen& frame(int p, int u, int y, int w, int h, int t, P v) const noexcept {
        box(p, u, y, w, t, v); box(p, u, y + h - t, w, t, v); box(p, u, y + t, t, h - 2 * t, v);
        return box(p, u + w - t, y + t, t, h - 2 * t, v);
    }
    const Pen& poly(int p, std::span<const Pt> q, P v, std::uint8_t t = Built) const {
        double lo = q[0].y, hi = q[0].y;
        for (const auto& k : q) { lo = std::min(lo, k.y); hi = std::max(hi, k.y); }
        const int a = std::max(I(lo), c->y0), b = std::min(I(hi) + 1, c->y0 + c->h);
        std::array<double, 24> cut{};
        for (int y = a; y < b; ++y) {
            const double m = y + 0.5;
            std::size_t n = 0;
            for (std::size_t i = 0; i < q.size() && n < cut.size(); ++i) {
                const Pt &s = q[i], &e = q[(i + 1) % q.size()];
                if ((s.y <= m) != (e.y <= m)) cut[n++] = s.x + (m - s.y) * (e.x - s.x) / (e.y - s.y);
            }
            std::sort(cut.begin(), cut.begin() + static_cast<std::ptrdiff_t>(n));
            for (std::size_t i = 0; i + 1 < n; i += 2) { const int l = R(cut[i]), r = R(cut[i + 1]); box(p, l, y, r - l, 1, v, t); }
        }
        return *this;
    }
    const Pen& poly(int p, std::initializer_list<Pt> q, P v, std::uint8_t t = Built) const { return poly(p, std::span<const Pt>(q.begin(), q.size()), v, t); }
    const Pen& line(int p, double x0, double y0, double x1, double y1, double t, P v) const {
        const double dx = x1 - x0, dy = y1 - y0, n = std::sqrt(dx * dx + dy * dy);
        if (n < 0.5) return *this;
        if (std::abs(dy) < 0.5) return box(p, R(std::min(x0, x1)), R(y0 - t / 2), R(std::abs(dx)), std::max(1, R(t)), v);
        if (std::abs(dx) < 0.5) return box(p, R(x0 - t / 2), R(std::min(y0, y1)), std::max(1, R(t)), R(std::abs(dy)), v);
        // A shallow bar keeps its thickness by column, a steep one by row, so thin braces never break up.
        if (std::abs(dx) >= std::abs(dy)) {
            const int a = R(std::min(x0, x1)), b = R(std::max(x0, x1)), k = std::max(1, R(t * n / std::abs(dx)));
            for (int u = a; u < b; ++u) box(p, u, R(y0 + (u + 0.5 - x0) * dy / dx - k * 0.5), 1, k, v);
        } else {
            const int a = R(std::min(y0, y1)), b = R(std::max(y0, y1)), k = std::max(1, R(t * n / std::abs(dy)));
            for (int y = a; y < b; ++y) box(p, R(x0 + (y + 0.5 - y0) * dx / dy - k * 0.5), y, k, 1, v);
        }
        return *this;
    }
    // Ellipse from the outer radius inwards; thick 0 fills it. from/to are rows as fractions of ry (-1 top .. 1 bottom).
    const Pen& arc(int p, double cx, double cy, double rx, double ry, double thick, P v, double from = -1, double to = 1, std::uint8_t t = Built) const {
        for (int y = R(cy + from * ry); y < R(cy + to * ry); ++y) {
            const double k = (y + 0.5 - cy) / ry;
            if (std::abs(k) >= 1) continue;
            const double half = rx * std::sqrt(1 - k * k);
            double in = 0;
            if (thick > 0 && ry > thick && rx > thick) { const double q = (y + 0.5 - cy) / (ry - thick); if (std::abs(q) < 1) in = (rx - thick) * std::sqrt(1 - q * q); }
            const int l = R(cx - half), r = R(cx + half), il = R(cx - in), ir = R(cx + in);
            if (in <= 0) box(p, l, y, r - l, 1, v, t); else { box(p, l, y, il - l, 1, v, t); box(p, ir, y, r - ir, 1, v, t); }
        }
        return *this;
    }
    const Pen& disc(int p, double cx, double cy, double r, P v) const { return arc(p, cx, cy, r, r, 0, v); }
    const Pen& ring(int p, double cx, double cy, double r, double t, P v) const { return arc(p, cx, cy, r, r, t, v); }
    // Dirt runs. It starts under a ledge at (u, y), goes straight down as far as there was water to carry it, and thins out.
    const Pen& runs(int p, int u, int y, int w, int h, std::initializer_list<P> from, P to, double share, uint64_t seed) const {
        c->each(p, flip ? ox - u - w : ox + u, y, w, h, [&](int x, int q, P& v, std::uint8_t&) {
            if (std::find(from.begin(), from.end(), v) == from.end()) return;
            const double much = noise1(seed, x, 26, 78) * 0.5 + unit(hash(seed, fdiv(x, 2), 0, 79)) - 1.12 + share * 1.3;
            if (much > 0 && q - y < h * std::min(1.0, much * 1.7) - static_cast<double>(hash(seed, x, q, 80) % 7)) v = to;
        });
        return *this;
    }
    // Repaint cells of one value where noise allows it: wear that respects what is there.
    const Pen& stain(int p, int u, int y, int w, int h, std::initializer_list<P> from, P to, double share, uint64_t seed, double sx, double sy) const {
        c->each(p, flip ? ox - u - w : ox + u, y, w, h, [&](int x, int q, P& v, std::uint8_t&) {
            if (std::find(from.begin(), from.end(), v) != from.end() && noise2(seed, x, q, sx, sy, 77) > 1 - 2 * share) v = to;
        });
        return *this;
    }
};
