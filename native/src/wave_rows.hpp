#pragma once

// Row kernels for Wave Water. A strip owns up to 64 columns, so one row of it
// fits a 64-bit mask and a few vector registers. Every function here is integer
// arithmetic with one defined result: the portable and the AVX2 versions are
// interchangeable, and tests compare them. Nothing here knows about World.

#include <algorithm>
#include <bit>
#include <cstdint>
#include <cstring>

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__)) && !defined(__EMSCRIPTEN__)
#define CYBERSAND_WAVE_AVX2 1
#include <cpuid.h>
#include <immintrin.h>
#define CYBERSAND_WAVE_AVX2_TARGET __attribute__((target("avx2")))
#endif

namespace cybersand::detail::wave_rows {

// Bit k describes column k of the strip.
struct Masks {
    std::uint64_t water = 0, oil = 0, empty = 0;
    std::uint64_t exact = 0; // Water holding exactly one full cell
    std::uint64_t full = 0;  // the Full mark of the previous column pass
};

// The face law between two resting, full, deep-stacked cells, with every
// setting already resolved for the chunk (rested chunks use other damping).
struct PoolLaw {
    std::int32_t smoothing = 0, calm = 0, calm_shift = 0, damp_shift = 0, gain = 0;
    std::int32_t rest_head = 0, stick = 0, level_shift = 0, share_shift = 0;
    std::int32_t coast = 0, draw = 0, deep_draw = 0, draw_head = 0;
    bool drawing = false; // spill is on: a bulk face may exceed coast
};
struct PoolFaces {
    std::uint64_t done = 0;  // faces whose flux was written
    bool moving = false;     // any of them is not zero
};

namespace portable {

inline std::uint64_t pack(const std::uint8_t* flags, std::int32_t columns) noexcept {
    std::uint64_t bits = 0;
    for (std::int32_t k = 0; k < columns; ++k) bits |= static_cast<std::uint64_t>(flags[k] & 1U) << k;
    return bits;
}

inline Masks classify(const void* row, const std::uint8_t* meta, std::int32_t columns, std::uint32_t water,
                      std::uint32_t oil, std::uint32_t maximum, std::uint8_t full) noexcept {
    std::uint8_t w[64], o[64], e[64], x[64], f[64];
    const auto* bytes = static_cast<const unsigned char*>(row);
    for (std::int32_t k = 0; k < columns; ++k) {
        std::uint64_t word;
        std::memcpy(&word, bytes + static_cast<std::size_t>(k) * 8U, sizeof(word));
        const auto low = static_cast<std::uint32_t>(word);
        const auto material = low & 65535U;
        w[k] = material == water;
        o[k] = material == oil;
        e[k] = material == 0U;
        x[k] = low == (water | (maximum << 16U));
        f[k] = (meta[k] & full) != 0U;
    }
    return {pack(w, columns), pack(o, columns), pack(e, columns), pack(x, columns), pack(f, columns)};
}

struct Extremes { std::uint64_t over = 0, hollow = 0; };

// Add one row to each column's running account of its current run.
inline Extremes tally(const void* row, std::uint64_t which, std::uint64_t below_top, std::int32_t r, std::int32_t maximum,
                      std::int32_t* excess, std::int32_t* lacking, std::int32_t* odd, std::int32_t) noexcept {
    Extremes result;
    const auto* bytes = static_cast<const unsigned char*>(row);
    for (; which != 0U; which &= which - 1U) {
        const auto k = std::countr_zero(which);
        const auto own = std::uint64_t{1} << k;
        std::uint64_t word;
        std::memcpy(&word, bytes + static_cast<std::size_t>(k) * 8U, sizeof(word));
        const auto held = static_cast<std::int32_t>((word >> 16U) & 65535U);
        excess[k] += held - maximum;
        if (held < maximum && (below_top & own) != 0U) lacking[k] += maximum - held;
        if (held > maximum) result.over |= own;
        if (held == 0) result.hollow |= own;
        odd[k] = r;
    }
    return result;
}

// Heads and marks of the live columns of one row: head = base + rise, bounded.
inline void pool_heads(std::int32_t* heads, std::uint8_t* meta, const std::int32_t* base, std::int32_t rise, std::int32_t most,
                       const std::uint8_t* marks, std::uint64_t live, std::int32_t columns) noexcept {
    for (std::int32_t k = 0; k < columns; ++k) {
        if (((live >> k) & 1U) == 0U) continue;
        heads[k] = std::min(base[k] + rise, most);
        meta[k] = marks[k];
    }
}

// Dry cells: no head, and the solid mark where the cell is not Empty.
inline void dry_cells(std::int32_t* heads, std::uint8_t* meta, std::uint64_t which, std::uint64_t solid,
                      std::uint8_t mark, std::int32_t columns) noexcept {
    for (std::int32_t k = 0; k < columns; ++k) {
        if (((which >> k) & 1U) == 0U) continue;
        heads[k] = 0;
        meta[k] = ((solid >> k) & 1U) != 0U ? mark : std::uint8_t{0};
    }
}

inline PoolFaces pool_faces(std::int32_t*, const std::int32_t*, const std::int32_t*, const std::uint8_t*,
                            const void*, std::int32_t, std::int32_t, const PoolLaw&) noexcept {
    return {}; // the literal face law handles every face
}

// Whole units through each face, and the change each cell sees. `incoming` is
// what the face left of column 0 carries. Returns the cells that change.
inline std::uint64_t transfers(const std::int32_t* flux, const std::uint32_t* key, std::uint32_t phase, std::int32_t shift,
                               std::int32_t incoming, std::int32_t* out, std::int32_t* delta, std::int32_t columns) noexcept {
    std::uint64_t changed = 0;
    for (std::int32_t k = 0; k < columns; ++k) {
        out[k] = (flux[k] + static_cast<std::int32_t>((key[k] + phase) & 4095U)) >> shift;
        delta[k] = incoming - out[k];
        incoming = out[k];
        changed |= static_cast<std::uint64_t>(delta[k] != 0) << k;
    }
    return changed;
}

} // namespace portable

#if defined(CYBERSAND_WAVE_AVX2)
namespace avx2 {

CYBERSAND_WAVE_AVX2_TARGET inline __m256i low_words(const unsigned char* at) noexcept {
    const auto a = _mm256_loadu_si256(reinterpret_cast<const __m256i*>(at));
    const auto b = _mm256_loadu_si256(reinterpret_cast<const __m256i*>(at + 32));
    const auto mixed = _mm256_shuffle_ps(_mm256_castsi256_ps(a), _mm256_castsi256_ps(b), 0x88);
    return _mm256_permute4x64_epi64(_mm256_castps_si256(mixed), 0xD8);
}

CYBERSAND_WAVE_AVX2_TARGET inline std::uint64_t lanes(__m256i mask) noexcept {
    return static_cast<std::uint64_t>(static_cast<std::uint32_t>(_mm256_movemask_ps(_mm256_castsi256_ps(mask))));
}

CYBERSAND_WAVE_AVX2_TARGET inline __m256i spread(std::uint64_t bits) noexcept {
    const auto lane = _mm256_setr_epi32(1, 2, 4, 8, 16, 32, 64, 128);
    return _mm256_cmpeq_epi32(_mm256_and_si256(_mm256_set1_epi32(static_cast<int>(bits & 255U)), lane), lane);
}

CYBERSAND_WAVE_AVX2_TARGET inline Masks classify(const void* row, const std::uint8_t* meta, std::int32_t columns, std::uint32_t water,
                                                 std::uint32_t oil, std::uint32_t maximum, std::uint8_t full) noexcept {
    if ((columns & 15) != 0) return portable::classify(row, meta, columns, water, oil, maximum, full);
    Masks result;
    const auto* bytes = static_cast<const unsigned char*>(row);
    const auto materials = _mm256_set1_epi32(65535);
    const auto is_water = _mm256_set1_epi32(static_cast<int>(water)), is_oil = _mm256_set1_epi32(static_cast<int>(oil));
    const auto is_exact = _mm256_set1_epi32(static_cast<int>(water | (maximum << 16U)));
    const auto zero = _mm256_setzero_si256();
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto low = low_words(bytes + static_cast<std::size_t>(k) * 8U);
        const auto exact = lanes(_mm256_cmpeq_epi32(low, is_exact));
        if (exact == 255U) { // the inside of a pool
            result.exact |= exact << k;
            result.water |= exact << k;
            continue;
        }
        const auto material = _mm256_and_si256(low, materials);
        result.exact |= exact << k;
        result.water |= lanes(_mm256_cmpeq_epi32(material, is_water)) << k;
        result.oil |= lanes(_mm256_cmpeq_epi32(material, is_oil)) << k;
        result.empty |= lanes(_mm256_cmpeq_epi32(material, zero)) << k;
    }
    const auto bit = _mm_set1_epi8(static_cast<char>(full));
    for (std::int32_t k = 0; k < columns; k += 16) {
        const auto marks = _mm_loadu_si128(reinterpret_cast<const __m128i*>(meta + k));
        const auto set = _mm_cmpeq_epi8(_mm_and_si128(marks, bit), bit);
        result.full |= static_cast<std::uint64_t>(static_cast<std::uint32_t>(_mm_movemask_epi8(set))) << k;
    }
    return result;
}

CYBERSAND_WAVE_AVX2_TARGET inline portable::Extremes tally(const void* row, std::uint64_t which, std::uint64_t below_top, std::int32_t r,
                                                          std::int32_t maximum, std::int32_t* excess, std::int32_t* lacking, std::int32_t* odd,
                                                          std::int32_t columns) noexcept {
    if ((columns & 7) != 0 || std::popcount(which) < 6)
        return portable::tally(row, which, below_top, r, maximum, excess, lacking, odd, columns);
    portable::Extremes result;
    const auto* bytes = static_cast<const unsigned char*>(row);
    const auto most = _mm256_set1_epi32(maximum), zero = _mm256_setzero_si256(), here = _mm256_set1_epi32(r);
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto lane = (which >> k) & 255U;
        if (lane == 0U) continue;
        const auto take = spread(lane), below = spread(below_top >> k);
        const auto held = _mm256_srli_epi32(low_words(bytes + static_cast<std::size_t>(k) * 8U), 16);
        const auto more = _mm256_sub_epi32(held, most);
        auto* const e = reinterpret_cast<__m256i*>(excess + k);
        auto* const l = reinterpret_cast<__m256i*>(lacking + k);
        auto* const o = reinterpret_cast<__m256i*>(odd + k);
        _mm256_storeu_si256(e, _mm256_add_epi32(_mm256_loadu_si256(e), _mm256_and_si256(more, take)));
        const auto less = _mm256_max_epi32(_mm256_sub_epi32(zero, more), zero);
        _mm256_storeu_si256(l, _mm256_add_epi32(_mm256_loadu_si256(l), _mm256_and_si256(less, _mm256_and_si256(take, below))));
        _mm256_storeu_si256(o, _mm256_blendv_epi8(_mm256_loadu_si256(o), here, take));
        result.over |= (lanes(_mm256_cmpgt_epi32(held, most)) & lane) << k;
        result.hollow |= (lanes(_mm256_cmpeq_epi32(held, zero)) & lane) << k;
    }
    return result;
}

CYBERSAND_WAVE_AVX2_TARGET inline __m128i spread_bytes(std::uint64_t bits) noexcept {
    const auto lane = _mm_setr_epi8(1, 2, 4, 8, 16, 32, 64, static_cast<char>(-128), 1, 2, 4, 8, 16, 32, 64, static_cast<char>(-128));
    const auto pick = _mm_setr_epi8(0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1);
    const auto wide = _mm_shuffle_epi8(_mm_cvtsi32_si128(static_cast<int>(bits & 65535U)), pick);
    return _mm_cmpeq_epi8(_mm_and_si128(wide, lane), lane);
}

CYBERSAND_WAVE_AVX2_TARGET inline void pool_heads(std::int32_t* heads, std::uint8_t* meta, const std::int32_t* base, std::int32_t rise, std::int32_t most,
                                                  const std::uint8_t* marks, std::uint64_t live, std::int32_t columns) noexcept {
    if ((columns & 15) != 0) { portable::pool_heads(heads, meta, base, rise, most, marks, live, columns); return; }
    const auto add = _mm256_set1_epi32(rise), bound = _mm256_set1_epi32(most);
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto here = (live >> k) & 255U;
        if (here == 0U) continue;
        const auto value = _mm256_min_epi32(_mm256_add_epi32(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(base + k)), add), bound);
        auto* const at = reinterpret_cast<__m256i*>(heads + k);
        if (here == 255U) _mm256_storeu_si256(at, value);
        else _mm256_storeu_si256(at, _mm256_blendv_epi8(_mm256_loadu_si256(at), value, spread(here)));
    }
    for (std::int32_t k = 0; k < columns; k += 16) {
        const auto here = (live >> k) & 65535U;
        if (here == 0U) continue;
        auto* const at = reinterpret_cast<__m128i*>(meta + k);
        const auto value = _mm_loadu_si128(reinterpret_cast<const __m128i*>(marks + k));
        if (here == 65535U) _mm_storeu_si128(at, value);
        else _mm_storeu_si128(at, _mm_blendv_epi8(_mm_loadu_si128(at), value, spread_bytes(here)));
    }
}

CYBERSAND_WAVE_AVX2_TARGET inline void dry_cells(std::int32_t* heads, std::uint8_t* meta, std::uint64_t which, std::uint64_t solid,
                                                 std::uint8_t mark, std::int32_t columns) noexcept {
    if ((columns & 15) != 0) { portable::dry_cells(heads, meta, which, solid, mark, columns); return; }
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto here = (which >> k) & 255U;
        if (here == 0U) continue;
        auto* const at = reinterpret_cast<__m256i*>(heads + k);
        _mm256_storeu_si256(at, _mm256_andnot_si256(spread(here), _mm256_loadu_si256(at)));
    }
    const auto solid_mark = _mm_set1_epi8(static_cast<char>(mark));
    for (std::int32_t k = 0; k < columns; k += 16) {
        const auto here = (which >> k) & 65535U;
        if (here == 0U) continue;
        auto* const at = reinterpret_cast<__m128i*>(meta + k);
        const auto value = _mm_and_si128(spread_bytes(solid >> k), solid_mark);
        _mm_storeu_si128(at, _mm_blendv_epi8(_mm_loadu_si128(at), value, spread_bytes(here)));
    }
}

CYBERSAND_WAVE_AVX2_TARGET inline __m256i load(const std::int32_t* at) noexcept {
    return _mm256_loadu_si256(reinterpret_cast<const __m256i*>(at));
}
CYBERSAND_WAVE_AVX2_TARGET inline __m256i wide(const std::uint8_t* at) noexcept {
    return _mm256_cvtepu8_epi32(_mm_loadl_epi64(reinterpret_cast<const __m128i*>(at)));
}
// Full, resting, with ordinary gain, in a stack of three or more responding rows.
CYBERSAND_WAVE_AVX2_TARGET inline __m256i deep_pool(__m256i marks, __m256i depth) noexcept {
    return _mm256_and_si256(_mm256_cmpeq_epi32(_mm256_and_si256(marks, _mm256_set1_epi32(31)), _mm256_set1_epi32(16 | 4 | 1)),
        _mm256_and_si256(_mm256_cmpgt_epi32(depth, _mm256_set1_epi32(1)), _mm256_cmpgt_epi32(_mm256_set1_epi32(6), depth)));
}
// Resting Water with ordinary gain: the only neighbour smoothing listens to.
CYBERSAND_WAVE_AVX2_TARGET inline __m256i joins(const std::uint8_t* at) noexcept {
    const auto marks = wide(at);
    return _mm256_and_si256(
        _mm256_cmpeq_epi32(_mm256_and_si256(marks, _mm256_set1_epi32(16 | 3)), _mm256_set1_epi32(16 | 1)),
        _mm256_cmpgt_epi32(_mm256_set1_epi32(6), _mm256_srli_epi32(marks, 5)));
}

// Faces first..last-1 of one row, all inside one chunk with a cell to spare on
// either side. Only faces between two full resting cells of stacks at least
// three responding rows deep are taken; a row holding a flux too large for
// 32-bit arithmetic is left to the literal law. Pointers address the strip's
// first column.
CYBERSAND_WAVE_AVX2_TARGET inline PoolFaces pool_faces(std::int32_t* flux, const std::int32_t* prior, const std::int32_t* heads,
                                                       const std::uint8_t* meta, const void* row, std::int32_t first, std::int32_t last,
                                                       const PoolLaw& law) noexcept {
    PoolFaces result;
    const auto* bytes = static_cast<const unsigned char*>(row);
    const auto one = _mm256_set1_epi32(1), zero = _mm256_setzero_si256();
    const auto order = _mm256_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7);
    const auto calm = _mm256_set1_epi32(law.calm), limit = _mm256_set1_epi32(1 << 22);
    const auto calm_shift = _mm_cvtsi32_si128(law.calm_shift), damp_shift = _mm_cvtsi32_si128(law.damp_shift);
    const auto share_shift = _mm_cvtsi32_si128(law.share_shift);
    const auto deep_draw = _mm256_set1_epi32(law.deep_draw != 0 ? std::min(law.draw, law.deep_draw) : law.draw);
    const auto draw = _mm256_set1_epi32(law.draw), coast = _mm256_set1_epi32(law.coast);
    if (last - first < 8) return result;
    for (auto next = first; next < last;) {
        // The last group reaches back over faces already done, and leaves them.
        const auto k = std::min(next, last - 8);
        const auto fresh = _mm256_cmpgt_epi32(order, _mm256_set1_epi32(next - k - 1));
        next = k + 8;
        const auto meta_a = wide(meta + k), meta_b = wide(meta + k + 1);
        const auto depth_a = _mm256_srli_epi32(meta_a, 5), depth_b = _mm256_srli_epi32(meta_b, 5);
        const auto take = _mm256_and_si256(fresh, _mm256_and_si256(deep_pool(meta_a, depth_a), deep_pool(meta_b, depth_b)));
        const auto taken = lanes(take);
        if (taken == 0U) continue;
        auto flow = load(flux + k);
        auto large = _mm256_cmpgt_epi32(_mm256_abs_epi32(flow), limit);
        if (law.smoothing != 0) {
            // Anything but connected resting Water is a zero gradient.
            const auto west = _mm256_blendv_epi8(flow, load(prior + k - 1), joins(meta + k - 1));
            const auto east = _mm256_blendv_epi8(flow, load(prior + k + 1), joins(meta + k + 2));
            large = _mm256_or_si256(large, _mm256_or_si256(_mm256_cmpgt_epi32(_mm256_abs_epi32(west), limit),
                                                          _mm256_cmpgt_epi32(_mm256_abs_epi32(east), limit)));
            const auto curve = _mm256_sub_epi32(_mm256_add_epi32(west, east), _mm256_slli_epi32(flow, 1));
            const auto scaled = _mm256_mullo_epi32(curve, _mm256_set1_epi32(law.smoothing));
            // Division by 256 toward zero, as in the literal law.
            const auto bias = _mm256_and_si256(_mm256_srai_epi32(scaled, 31), _mm256_set1_epi32(255));
            flow = _mm256_add_epi32(flow, _mm256_srai_epi32(_mm256_add_epi32(scaled, bias), 8));
        }
        if (!_mm256_testz_si256(large, take)) continue;
        const auto head = _mm256_sub_epi32(load(heads + k), load(heads + k + 1));
        const auto steep = _mm256_abs_epi32(head);
        const auto speed = _mm256_abs_epi32(flow);
        const auto lost = _mm256_max_epi32(one, _mm256_blendv_epi8(_mm256_srl_epi32(speed, damp_shift),
            _mm256_srl_epi32(speed, calm_shift), _mm256_cmpgt_epi32(calm, speed)));
        flow = _mm256_add_epi32(_mm256_sub_epi32(flow, _mm256_sign_epi32(lost, flow)),
                                _mm256_mullo_epi32(head, _mm256_set1_epi32(law.gain)));
        const auto level = _mm256_andnot_si256(_mm256_cmpgt_epi32(steep, _mm256_set1_epi32(law.rest_head)),
                                               _mm256_cmpgt_epi32(_mm256_set1_epi32(law.stick), _mm256_abs_epi32(flow)));
        flow = _mm256_andnot_si256(level, flow);
        const auto east = _mm256_cmpgt_epi32(flow, zero);
        const auto along = _mm256_cmpeq_epi32(_mm256_cmpgt_epi32(head, zero), east);
        const auto depth = _mm256_max_epi32(depth_a, depth_b);
        const auto downhill = _mm256_and_si256(along,
            _mm256_srlv_epi32(steep, _mm256_add_epi32(depth, _mm256_set1_epi32(law.level_shift))));
        auto carry = coast;
        if (law.drawing) {
            const auto feeds = _mm256_or_si256(along,
                _mm256_xor_si256(_mm256_cmpgt_epi32(steep, _mm256_set1_epi32(law.draw_head)), _mm256_set1_epi32(-1)));
            const auto drawn = _mm256_blendv_epi8(draw, deep_draw, _mm256_cmpgt_epi32(depth, _mm256_set1_epi32(2)));
            carry = _mm256_blendv_epi8(coast, _mm256_max_epi32(coast, drawn), feeds);
        }
        const auto mass_a = _mm256_srli_epi32(low_words(bytes + static_cast<std::size_t>(k) * 8U), 16);
        const auto mass_b = _mm256_srli_epi32(low_words(bytes + static_cast<std::size_t>(k + 1) * 8U), 16);
        const auto donor = _mm256_blendv_epi8(mass_b, mass_a, east), other = _mm256_blendv_epi8(mass_a, mass_b, east);
        auto units = _mm256_min_epi32(_mm256_srl_epi32(donor, share_shift), _mm256_max_epi32(carry, downhill));
        units = _mm256_min_epi32(units, _mm256_srli_epi32(_mm256_sub_epi32(_mm256_set1_epi32(65535), other), 1));
        const auto cap = _mm256_slli_epi32(units, 12);
        flow = _mm256_max_epi32(_mm256_min_epi32(flow, cap), _mm256_sub_epi32(zero, cap));
        auto* const at = reinterpret_cast<__m256i*>(flux + k);
        _mm256_storeu_si256(at, _mm256_blendv_epi8(_mm256_loadu_si256(at), flow, take));
        result.done |= taken << k;
        result.moving = result.moving || !_mm256_testz_si256(flow, take);
    }
    return result;
}

CYBERSAND_WAVE_AVX2_TARGET inline std::uint64_t transfers(const std::int32_t* flux, const std::uint32_t* key, std::uint32_t phase, std::int32_t shift,
                                                          std::int32_t incoming, std::int32_t* out, std::int32_t* delta, std::int32_t columns) noexcept {
    if ((columns & 7) != 0) return portable::transfers(flux, key, phase, shift, incoming, out, delta, columns);
    const auto add = _mm256_set1_epi32(static_cast<int>(phase)), low = _mm256_set1_epi32(4095), zero = _mm256_setzero_si256();
    const auto count = _mm_cvtsi32_si128(shift);
    const auto turn = _mm256_setr_epi32(7, 0, 1, 2, 3, 4, 5, 6);
    auto before = _mm256_set1_epi32(incoming);
    std::uint64_t changed = 0;
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto dither = _mm256_and_si256(_mm256_add_epi32(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(key + k)), add), low);
        const auto units = _mm256_sra_epi32(_mm256_add_epi32(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(flux + k)), dither), count);
        const auto turned = _mm256_permutevar8x32_epi32(units, turn);
        const auto arriving = _mm256_blend_epi32(turned, before, 1);
        const auto net = _mm256_sub_epi32(arriving, units);
        _mm256_storeu_si256(reinterpret_cast<__m256i*>(out + k), units);
        _mm256_storeu_si256(reinterpret_cast<__m256i*>(delta + k), net);
        changed |= (lanes(_mm256_cmpeq_epi32(net, zero)) ^ 255U) << k;
        before = turned;
    }
    return changed;
}

} // namespace avx2
#endif

struct Kernels {
    decltype(&portable::classify) classify = portable::classify;
    decltype(&portable::tally) tally = portable::tally;
    decltype(&portable::pool_heads) pool_heads = portable::pool_heads;
    decltype(&portable::dry_cells) dry_cells = portable::dry_cells;
    decltype(&portable::pool_faces) pool_faces = portable::pool_faces;
    decltype(&portable::transfers) transfers = portable::transfers;
    bool vector = false;
};

[[nodiscard]] inline bool processor_has_avx2() noexcept {
#if defined(CYBERSAND_WAVE_AVX2)
    // The operating system must save the wide registers as well.
    unsigned a = 0, b = 0, c = 0, d = 0;
    if (__get_cpuid(1, &a, &b, &c, &d) == 0 || (c & (1U << 27U)) == 0U) return false;
    unsigned low = 0, high = 0;
    __asm__ volatile("xgetbv" : "=a"(low), "=d"(high) : "c"(0));
    if ((low & 6U) != 6U) return false;
    return __get_cpuid_count(7, 0, &a, &b, &c, &d) != 0 && (b & (1U << 5U)) != 0U;
#else
    return false;
#endif
}

[[nodiscard]] inline Kernels select(bool allow_vector) noexcept {
    Kernels kernels;
#if defined(CYBERSAND_WAVE_AVX2)
    static const bool available = processor_has_avx2();
    if (allow_vector && available)
        kernels = {avx2::classify, avx2::tally, avx2::pool_heads, avx2::dry_cells, avx2::pool_faces, avx2::transfers, true};
#endif
    (void)allow_vector;
    return kernels;
}

} // namespace cybersand::detail::wave_rows
