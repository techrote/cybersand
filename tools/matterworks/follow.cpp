// Follow a run through the engine's own load field (object_shard_strain.hpp). The first plane is the drawing and sets what each
// contact is meant to bear; the later ones are the same map as the bench saw it, with its grain, water, clay and metal moved on.
// Prints every contact that would give. Offline: blows from falling pieces are left out. follow.py builds and drives it.
#define private public
#include "cybersand/object_shard_strain.hpp"
#undef private
#include <cstdio>
#include <cstdlib>
#include <map>
using namespace cybersand; using namespace cybersand::object_shard;
int main(int argc, char** argv) {
    const int W = std::atoi(argv[2]), H = std::atoi(argv[3]); const auto n = static_cast<std::size_t>(W) * H; std::vector<std::uint16_t> a(n), b(n);
    auto* f = std::fopen(argv[1], "rb"); if (!f || std::fread(a.data(), 2, n, f) != n) return 2;
    StrainField s; s.configure(0, 0, W, H);
    const StrainField::Reader read = [&](std::int64_t x, std::int64_t y, std::array<Material, 64>& out) {
        float loose = 0; for (int k = 0; k < 64; ++k) { const auto m = a[(y + k / 8) * W + x + k % 8]; out[k] = static_cast<Material>(m); loose += kStrain.loose[m]; } return loose; };
    s.settle(3); for (int i = 0; i < 4; ++i) s.answer(read); s.settled();
    std::map<std::pair<int, int>, float> seen; std::array<std::vector<float>, 2> worst; for (auto& w : worst) w.assign(s.blocks_.size(), 0.F); int plane = 0;
    while (std::fread(b.data(), 2, n, f) == n) {
        ++plane; for (std::size_t i = 0; i < n; ++i) if (a[i] != b[i]) s.touch(static_cast<int>(i % W), static_cast<int>(i / W)); a = b;
        for (int i = 0; i < 6; ++i) { s.taken(); s.answer(read); for (int below = 0; below < 2; ++below) for (std::size_t k = 0; k < s.blocks_.size(); ++k) worst[below][k] = std::max(worst[below][k], s.sides_[below][k].feels); for (const auto& q : s.fractures()) if (auto [it, fresh] = seen.try_emplace({int(q.x) / 24, int(q.y) / 24}, q.stress); fresh) { const auto k = std::size_t(q.y / 8) * s.wide_ + (q.upright ? q.x : q.x) / 8; const auto& t = s.sections_[s.section_of_[(q.upright ? k : k) * 2U + (q.upright ? 0U : 1U)]]; float strength = 0; for (const auto& e : s.edges_) if (e.block == k && e.below == (q.upright ? 0U : 1U)) strength = e.strength; std::printf("frame %d gives %.2f at %d %d %s depth %.0f load %.0f lever %.0f strength %.0f\n", plane, q.stress, int(q.x), int(q.y), q.upright ? "side" : "below", t.depth, t.load, t.lever, strength); } }
    }
    // what came close: a contact that carries more than it was drawn with, and more than half of what it bears
    struct Near { float v; int x, y, below; }; std::vector<Near> close; for (int below = 0; below < 2; ++below) for (std::size_t i = 0; i < worst[below].size(); ++i) if (worst[below][i] > .78F && worst[below][i] <= 1.F) close.push_back({worst[below][i], int(i % s.wide_) * 8 + 4, int(i / s.wide_) * 8 + 4, below});
    std::sort(close.begin(), close.end(), [](const Near& p, const Near& q) { return p.v > q.v; }); for (std::size_t i = 0; i < close.size() && i < 14; ++i) std::printf("near %.2f %d %d %s\n", close[i].v, close[i].x, close[i].y, close[i].below ? "below" : "side");
    std::printf("planes %d places %zu\n", plane, seen.size());
}
