// Offline reading of the engine's own load field (object_shard_strain.hpp) for a drawn Play plane, to see before opening
// the map what works hard and how far a cut goes. strain.py builds and drives it. Blows from falling pieces are left out,
// so the collapse it reports is the least that will happen.
#define private public
#include "cybersand/object_shard_strain.hpp"
#undef private
#include <cstdio>
#include <cstdlib>
using namespace cybersand; using namespace cybersand::object_shard;
int main(int argc, char** argv) {
    const int W = std::atoi(argv[2]), H = std::atoi(argv[3]); std::vector<std::uint16_t> a(static_cast<std::size_t>(W) * H);
    auto* f = std::fopen(argv[1], "rb"); if (!f || std::fread(a.data(), 2, a.size(), f) != a.size()) return 2; std::fclose(f);
    const auto carries = [&](std::size_t i) { return kStrain.carries[a[i]] != 0U; };
    StrainField s; s.configure(0, 0, W, H);
    const StrainField::Reader read = [&](std::int64_t x, std::int64_t y, std::array<Material, 64>& out) {
        float loose = 0; for (int k = 0; k < 64; ++k) { const auto m = a[(y + k / 8) * W + x + k % 8]; out[k] = static_cast<Material>(m); loose += kStrain.loose[m]; } return loose; };
    s.settle(3); for (int i = 0; i < 4; ++i) s.answer(read);
    struct Hot { float v; int x, y, below; }; std::vector<Hot> hot;
    for (int below = 0; below < 2; ++below) for (std::size_t i = 0; i < s.blocks_.size(); ++i) { const auto v = s.sides_[below][i].drawn / 1.35F; if (v > 1.F) hot.push_back({v, int(i % s.wide_) * 8 + 4, int(i / s.wide_) * 8 + 4, below}); }
    std::sort(hot.begin(), hot.end(), [](const Hot& p, const Hot& q) { return p.v > q.v; });
    std::printf("hot %zu\n", hot.size()); for (std::size_t i = 0; i < hot.size() && i < 60; ++i) std::printf("h %.2f %d %d %s\n", hot[i].v, hot[i].x, hot[i].y, hot[i].below ? "below" : "side");
    s.settled();
    // PROBE="x,y x,y": the load at a cell's node, how far it is from the hull, and where the load goes next
    const auto probe = [&](const char* when) {
        const char* q = std::getenv("PROBE"); int x, y, n;
        while (q && std::sscanf(q, "%d,%d%n", &x, &y, &n) == 2) {
            q += n; const auto i = std::size_t(y / 8) * s.wide_ + x / 8; const auto& b = s.blocks_[i]; const auto part = b.part[(y & 7) * 8 + (x & 7)]; if (!part) { std::printf("  %s %d,%d empty\n", when, x, y); continue; }
            const auto v = b.first + part - 1U; std::printf("  %s %d,%d load %.0f way %u ->", when, x, y, s.nodes_[v].load, s.nodes_[v].way);
            s.each(v, [&](const StrainField::Edge& e, std::uint32_t u) { if (s.nodes_[u].way < s.nodes_[v].way) std::printf(" %s %.0f/%u", e.below ? (e.a == v ? "down" : "up") : (e.a == v ? "right" : "left"), e.load, s.nodes_[u].way); }); std::printf("\n");
        }
    };
    probe("drawn");
    const auto clear = [&](int x, int y) { if (x >= 0 && y >= 0 && x < W && y < H && a[std::size_t(y) * W + x] != 0U) { a[std::size_t(y) * W + x] = 0U; s.touch(x, y); return 1; } return 0; };
    int cut = 0; for (int q = 4; q + 2 < argc; q += 3) { const int cx = std::atoi(argv[q]), cy = std::atoi(argv[q + 1]), r = std::atoi(argv[q + 2]); for (int y = -r; y <= r; ++y) for (int x = -r; x <= r; ++x) if (x * x + y * y <= r * r && kStrain.carries[a[std::size_t(cy + y) * W + cx + x]]) cut += clear(cx + x, cy + y); }
    if (argc < 5) return 0;
    std::vector<std::uint8_t> mark(a.size()); std::vector<std::uint32_t> stack; long fell = 0; int x0 = W, y0 = H, x1 = 0, y1 = 0, breaks = 0, shown = 0;
    const auto drop = [&] {      // whatever no longer reaches an edge is gone
        std::fill(mark.begin(), mark.end(), 0U); stack.clear();
        const auto see = [&](int x, int y) { const auto i = std::size_t(y) * W + x; if (!mark[i] && carries(i)) { mark[i] = 1U; stack.push_back(std::uint32_t(i)); } };
        for (int x = 0; x < W; ++x) { see(x, 0); see(x, H - 1); } for (int y = 0; y < H; ++y) { see(0, y); see(W - 1, y); }
        while (!stack.empty()) { const auto i = stack.back(); stack.pop_back(); const int x = int(i % W), y = int(i / W); if (x) see(x - 1, y); if (y) see(x, y - 1); if (x + 1 < W) see(x + 1, y); if (y + 1 < H) see(x, y + 1); }
        for (std::size_t i = 0; i < a.size(); ++i) if (!mark[i] && carries(i)) { const int x = int(i % W), y = int(i / W); clear(x, y); ++fell; x0 = std::min(x0, x); y0 = std::min(y0, y); x1 = std::max(x1, x); y1 = std::max(y1, y); }
    };
    drop(); std::printf("cut %d, first fall %ld\n", cut, fell);
    for (int turn = 0; turn < 240; ++turn) {
        s.taken(); s.answer(read); if (turn == 0 || turn == 9) probe(turn ? "turn 9" : "after"); const auto found = std::vector<StrainField::Fracture>(s.fractures().begin(), s.fractures().end());
        for (const auto& q : found) { ++breaks; if (shown++ < 14) std::printf("  turn %d gives %.2f at %d %d %s\n", turn, q.stress, int(q.x), int(q.y), q.upright ? "side" : "below"); for (int k = 0; k < q.width; ++k) for (int t = 0; t < 2; ++t) clear(int(q.x) + (q.upright ? t : k), int(q.y) + (q.upright ? k : t)); }
        if (!found.empty()) drop();
    }
    std::printf("breaks %d fell %ld in x %d-%d y %d-%d\n", breaks, fell, x0, x1, y0, y1);
}
