// The solver's simplified outline of a loose piece: it must stay within a cell of the real
// edge, keep holes a body can enter, never cross itself, and leave plain boxes alone.
#include "cybersand/convex_outline.hpp"

#include <cstdio>
#include <cstdlib>
#include <string>

using namespace cybersand::convex_outline;
namespace {
void require(bool ok, const char* what) { if (!ok) { std::fprintf(stderr, "FAILED: %s\n", what); std::exit(1); } }
struct Mask {
    int w, h; std::vector<char> at;
    Mask(int width, int height) : w(width), h(height), at(static_cast<std::size_t>(width * height)) {}
    char& operator()(int x, int y) { return at[static_cast<std::size_t>(y * w + x)]; }
    [[nodiscard]] bool solid(int x, int y) const { return x >= 0 && y >= 0 && x < w && y < h && at[static_cast<std::size_t>(y * w + x)] != 0; }
    [[nodiscard]] std::vector<std::int32_t> rows() const {
        std::vector<std::int32_t> out;
        for (int y = 0; y < h; ++y) for (int x = 0; x < w; ++x) if (solid(x, y)) {
            const int first = x; while (solid(x, y)) ++x;
            out.insert(out.end(), {first, y, x - first, 1});
        }
        return out;
    }
};
float cross(Point a, Point b, Point p) { return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x); }
bool inside(const Quad& q, Point p) { for (int i = 0; i < 4; ++i) if (cross(q[i], q[(i + 1) % 4], p) < -1.0e-3F) return false; return true; }
bool convex(const Quad& q) { for (int i = 0; i < 4; ++i) if (cross(q[i], q[(i + 1) % 4], q[(i + 2) % 4]) < -1.0e-3F) return false; return true; }
// Every covered cell centre is within `reach` cells of a real one, and the other way about.
void close_to(const Mask& mask, const std::vector<Quad>& quads, int reach, int may_miss, const char* what) {
    int stray = 0, missed = 0;
    for (const auto& q : quads) require(convex(q), what);
    for (int y = -3; y < mask.h + 3; ++y) for (int x = -3; x < mask.w + 3; ++x) {
        const Point p{static_cast<float>(x) + 0.5F, static_cast<float>(y) + 0.5F};
        const bool covered = std::any_of(quads.begin(), quads.end(), [&](const Quad& q) { return inside(q, p); });
        bool near_solid = false, near_cover = covered;
        for (int dy = -reach; dy <= reach; ++dy) for (int dx = -reach; dx <= reach; ++dx) {
            near_solid = near_solid || mask.solid(x + dx, y + dy);
            const Point o{p.x + static_cast<float>(dx), p.y + static_cast<float>(dy)};
            near_cover = near_cover || (mask.solid(x, y) && std::any_of(quads.begin(), quads.end(), [&](const Quad& q) { return inside(q, o); }));
        }
        stray += covered && !near_solid; missed += mask.solid(x, y) && !near_cover;
    }
    if (stray != 0 || missed > may_miss) std::fprintf(stderr, "%s: stray %d missed %d\n", what, stray, missed);
    require(stray == 0 && missed <= may_miss, what);
}
}
int main() {
    const std::vector<std::int32_t> box{0, 0, 40, 12};
    const auto one = cover(box);
    require(one.size() == 1 && one[0] == Quad{{{0, 0}, {40, 0}, {40, 12}, {0, 12}}}, "a box stays that box");

    Mask slope(80, 80);
    for (int y = 0; y < 80; ++y) for (int x = 0; x <= y; ++x) slope(x, y) = 1;
    const auto ramp = cover(slope.rows());
    require(ramp.size() <= 2, "an eighty step staircase is one straight edge");
    close_to(slope, ramp, 1, 0, "staircase");

    // Thin legs with a hole between them that a body could stand in.
    Mask gate(60, 40);
    for (int y = 0; y < 40; ++y) for (int x = 0; x < 60; ++x) gate(x, y) = y < 8 || x < 7 || x >= 53;
    const auto frame = cover(gate.rows());
    require(frame.size() <= 4, "a frame takes a few parts");
    close_to(gate, frame, 1, 0, "frame");

    // Acid: ragged edges, pits, slits and crumbs, from a fixed generator.
    std::uint32_t seed = 12345; const auto roll = [&] { seed = seed * 1664525U + 1013904223U; return seed >> 16U; };
    for (int piece = 0; piece < 40; ++piece) {
        Mask torn(90, 60);
        int left = 8, right = 78;
        for (int y = 0; y < 60; ++y) {
            left = std::clamp(left + static_cast<int>(roll() % 5U) - 2, 0, 30); right = std::clamp(right + static_cast<int>(roll() % 5U) - 2, 50, 90);
            for (int x = left; x < right; ++x) torn(x, y) = roll() % 23U != 0U;
        }
        const auto exact = torn.rows(); const auto parts = cover(exact);
        require(parts.size() * 3U < exact.size() / 4U, "a corroded piece needs far fewer parts");
        close_to(torn, parts, 3, 12, "corroded piece");
        const auto again = cover(exact);
        require(again == parts, "the same piece gives the same parts");
    }
    // A scrap keeps its shape, and something always remains to collide with.
    Mask scrap(5, 5); scrap(2, 0) = scrap(2, 1) = scrap(1, 1) = scrap(3, 4) = 1;
    require(!cover(scrap.rows()).empty(), "scrap");
    require(cover({}).empty(), "nothing has no outline");
    std::puts("outline tests passed");
}
