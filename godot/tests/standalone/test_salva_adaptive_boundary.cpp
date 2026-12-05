#include "salva_adaptive_boundary.hpp"
#include <cassert>
#include <chrono>
#include <iostream>
#include <random>
using namespace cybersand::salva_boundary;

static void verify(const Rows& source) {
    const auto result = rectangles(source);
    assert(result.size() <= partition(source, false).size());
    assert(result.size() <= partition(source, true).size());
    Rows coverage{};
    for (const auto& r : result) {
        assert(r.x >= 0 && r.y >= 0 && r.width > 0 && r.height > 0);
        assert(r.x + r.width <= extent && r.y + r.height <= extent);
        for (int y = r.y; y < r.y + r.height; ++y)
            for (int x = r.x; x < r.x + r.width; ++x) {
                assert(!occupied(coverage, x, y));
                set(coverage, x, y);
            }
    }
    assert(coverage == source);
}
static void report(const char* name, const Rows& source) {
    verify(source);
    auto h = partition(source, false).size();
    auto v = partition(source, true).size();
    auto selected = rectangles(source).size();
    std::cout << name << ": row=" << h << " column=" << v << " selected=" << selected << '\n';
}
int main() {
    Rows hard{}, powder{};
    verify(hard);
    for (int y = 0; y < 64; ++y) hard[y] = ~std::uint64_t{0};
    report("solid", hard);
    hard = {};
    for (int y = 0; y < 64; ++y) {
        for (int x = 0; x < 64; ++x) {
            if (x == 3 || x == 6 || y == 63 || (x >= 20 && x <= 22 && y < 50)) set(hard, x, y);
        }
    }
    assert(packed_mask(hard, powder, true) == hard);
    report("narrow_channel", hard);
    hard = {};
    for (int x = 0; x < 64; ++x) for (int y = 40 - (x % 17); y < 56; ++y) set(hard, x, y);
    report("irregular_roof", hard);
    Rows transposed{};
    for (int y = 0; y < 64; ++y) for (int x = 0; x < 64; ++x)
        if (occupied(hard, x, y)) set(transposed, y, x);
    assert(partition(transposed, true).size() < partition(transposed, false).size());
    report("transposed_roof", transposed);
    // A geometric adversary to four-cell snapping, not a Salva physical test.
    // Two full-height hard walls occupy x=3 and x=6, leaving a two-cell gap.
    Rows gap{}, coarse{};
    for (int y = 0; y < 64; ++y) {
        set(gap, 3, y); set(gap, 6, y);
        for (int x = 0; x < 8; ++x) set(coarse, x, y);
    }
    const auto exact_gap = packed_mask(gap, powder, true);
    assert(exact_gap == gap && !occupied(exact_gap, 4, 32) && !occupied(exact_gap, 5, 32));
    assert(occupied(coarse, 4, 32) && occupied(coarse, 5, 32));
    verify(exact_gap);
    int false_solid = 0;
    for (int y = 0; y < 64; ++y) for (int x = 0; x < 64; ++x)
        if (occupied(coarse, x, y) && !occupied(gap, x, y)) ++false_solid;
    assert(false_solid == 384);
    std::cout << "two-cell gap: four-cell snapped false-solid cells=" << false_solid
              << " adaptive false-solid cells=0\n";
    hard = {};
    for (int y = 0; y < 61; ++y) for (int dx = 0; dx < 3; ++dx) set(hard, y + dx, y);
    report("diagonal", hard);
    hard = {};
    for (int y = 2; y < 4; ++y) for (int x = 0; x < 4; ++x) set(powder, x, y);
    set(hard, 63, 63);
    auto trimmed = packed_mask(hard, powder, true);
    auto full = packed_mask(hard, powder, false);
    assert(!occupied(trimmed, 0, 0) && occupied(trimmed, 0, 2));
    assert(occupied(full, 0, 0) && occupied(full, 63, 63));
    set(powder, 8, 8);
    assert(!occupied(packed_mask(hard, powder, true), 8, 8));
    verify(trimmed); verify(full);
    const auto start = std::chrono::steady_clock::now();
    for (unsigned bits = 0; bits < 65536; ++bits) {
        Rows rows{};
        for (unsigned i = 0; i < 16; ++i) if ((bits >> i) & 1U) set(rows, i % 4, i / 4);
        verify(rows);
    }
    std::mt19937_64 rng(0x53414c5641ULL);
    for (int i = 0; i < 256; ++i) {
        Rows rows{};
        for (auto& row : rows) row = rng();
        verify(rows);
    }
    std::cout << "PASS: 65536 exhaustive masks, 256 seeded random masks and named geometry/powder controls; "
              << std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count() << " s\n";
}
