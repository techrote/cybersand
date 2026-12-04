#include "cybersand/botanical_noop_cache.hpp"

#include <array>
#include <atomic>
#include <cstdlib>
#include <iostream>
#include <map>
#include <new>
#include <stdexcept>
#include <tuple>

#if defined(__has_feature)
#if __has_feature(address_sanitizer)
#define CYBERSAND_CACHE_TEST_ASAN 1
#endif
#endif
#if defined(__SANITIZE_ADDRESS__)
#define CYBERSAND_CACHE_TEST_ASAN 1
#endif

// Keep sanitizer allocation interception intact. The ordinary binary alone
// injects one genuine allocator failure into the optional storage admission.
#if !defined(CYBERSAND_CACHE_TEST_ASAN)
namespace allocation_probe {
std::atomic<bool> refuse_next{false};
std::atomic<unsigned> refusals{0};
void* allocate(std::size_t size) {
    if (refuse_next.exchange(false)) {
        ++refusals;
        throw std::bad_alloc();
    }
    if (auto* result = std::malloc(size ? size : 1)) return result;
    throw std::bad_alloc();
}
void release(void* pointer) noexcept { std::free(pointer); }
}
void* operator new(std::size_t size) { return allocation_probe::allocate(size); }
void* operator new[](std::size_t size) { return allocation_probe::allocate(size); }
void operator delete(void* pointer) noexcept { allocation_probe::release(pointer); }
void operator delete[](void* pointer) noexcept { allocation_probe::release(pointer); }
void operator delete(void* pointer, std::size_t) noexcept { allocation_probe::release(pointer); }
void operator delete[](void* pointer, std::size_t) noexcept { allocation_probe::release(pointer); }
#endif

namespace {
using Cache = cybersand::detail::BotanicalNoopCache;
std::uint64_t checks = 0;
void require(bool condition, const char* detail) {
    ++checks;
    if (!condition) throw std::runtime_error(detail);
}

void interval_oracle() {
    // Exhaust every interval through partial endpoint bytes and complete rows.
    // The oracle is a literal logical array, independent of byte masks.
    for (const bool packed : {false, true}) {
        for (std::size_t cells = 1; cells <= 65; ++cells) {
            Cache cache;
            require(cache.empty() && cache.capacity() == 0, "eager cache allocation");
            require(cache.prepare(cells, packed), "cache preparation failed");
            require(cache.capacity() >= Cache::reservation_bytes(cells, packed), "short allocation");
            for (std::size_t begin = 0; begin <= cells; ++begin) {
                for (std::size_t count = 0; count <= cells - begin; ++count) {
                    for (unsigned pattern = 0; pattern < 3; ++pattern) {
                        cache.invalidate_all();
                        std::array<bool, 65> expected{};
                        for (std::size_t index = 0; index < cells; ++index) {
                            expected[index] = pattern == 0 || (pattern == 1 ? index % 3 == 0 : index % 5 != 0);
                            if (expected[index]) cache.set(index);
                        }
                        cache.invalidate(begin, count);
                        for (std::size_t index = begin; index < begin + count; ++index) expected[index] = false;
                        for (std::size_t index = 0; index < cells; ++index)
                            require(cache.contains(index) == expected[index], "interval cleared wrong logical cell");
                    }
                }
            }
            for (std::size_t index = 0; index < cells; ++index) cache.set(index);
            for (std::size_t index = 0; index < cells; ++index) {
                cache.reset(index);
                for (std::size_t other = 0; other < cells; ++other)
                    require(cache.contains(other) == (other > index), "single-cell reset damaged neighbor");
            }
        }
    }
}

int floor_div(int value, int divisor) {
    const int quotient = value / divisor;
    return value % divisor < 0 ? quotient - 1 : quotient;
}

void geometry_oracle() {
    // Enumerate actual byte owners for negative and positive source cores.
    // Every byte touched in a phase must have one source-core owner.
    for (const int chunk : {8, 12, 16, 18, 24, 32, 48, 64, 128}) {
        for (const int core : {4, 6, 8, 12, 16, 24, 32, 64}) {
            if (chunk < core || chunk % core != 0) continue;
            const bool packed = Cache::packed_geometry(chunk, core, 4);
            require(packed == (chunk % 8 == 0 && core % 8 == 0), "unsupported packed geometry");
            for (int phase = 0; phase < 4; ++phase) {
                std::map<std::tuple<int, int, int>, std::pair<int, int>> owners;
                for (int cy = -3; cy <= 3; ++cy) for (int cx = -3; cx <= 3; ++cx) {
                    if (((cx & 1) | ((cy & 1) << 1)) != phase) continue;
                    for (int y = cy * core; y < (cy + 1) * core; ++y)
                        for (int x = cx * core; x < (cx + 1) * core; ++x) {
                            const int sx = floor_div(x, chunk), sy = floor_div(y, chunk);
                            const int index = (y - sy * chunk) * chunk + (x - sx * chunk);
                            const auto key = std::make_tuple(sx, sy, packed ? index / 8 : index);
                            const auto [found, inserted] = owners.emplace(key, std::make_pair(cx, cy));
                            require(inserted || found->second == std::make_pair(cx, cy),
                                "same-phase source cores share a certificate byte");
                        }
                }
            }
        }
    }
    require(Cache::packed_geometry(13, 7, 1), "serial execution should permit packing");
    require(!Cache::packed_geometry(18, 6, 4), "unaligned multiworker geometry must use bytes");
}

void allocation_refusal() {
#if !defined(CYBERSAND_CACHE_TEST_ASAN)
    for (const bool packed : {false, true}) {
        Cache cache;
        const auto before = allocation_probe::refusals.load();
        allocation_probe::refuse_next = true;
        require(!cache.prepare(16384, packed), "optional allocation failure was accepted");
        require(cache.empty() && cache.capacity() == 0 && cache.allocation_refused(),
            "allocation refusal did not retain empty literal fallback");
        require(!cache.prepare(16384, packed), "refused cache retried allocation");
        require(allocation_probe::refusals == before + 1, "allocation failure was not injected once");
        cache.invalidate(0, 16384);
        cache.invalidate_all();
    }
#endif
}
} // namespace

int main() {
    try {
        interval_oracle();
        geometry_oracle();
        allocation_refusal();
        std::cout << "BOTANICAL_NOOP_STORAGE PASS checks=" << checks
#if defined(CYBERSAND_CACHE_TEST_ASAN)
                  << " allocation_fault=ordinary_binary_only"
#else
                  << " allocation_fault=passed"
#endif
                  << '\n';
    } catch (const std::exception& error) {
        std::cerr << "BOTANICAL_NOOP_STORAGE FAIL checks=" << checks << " reason=" << error.what() << '\n';
        return 1;
    }
}
