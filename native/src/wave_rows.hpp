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

// Ask for a cache line that will be read soon. A hint: any address will do.
#if defined(__GNUC__) || defined(__clang__)
#define CYBERSAND_PREFETCH(at) __builtin_prefetch(at)
#elif defined(_MSC_VER) && (defined(_M_X64) || defined(_M_IX86))
#include <intrin.h>
#define CYBERSAND_PREFETCH(at) _mm_prefetch(reinterpret_cast<const char*>(at), _MM_HINT_T0)
#else
#define CYBERSAND_PREFETCH(at) static_cast<void>(at)
#endif

namespace cybersand::detail {
// One short breath while another worker finishes a neighbouring strip.
inline void pause_briefly() noexcept {
#if defined(CYBERSAND_WAVE_AVX2)
    _mm_pause();
#endif
}
} // namespace cybersand::detail

namespace cybersand::detail::wave_rows {

// Bit k describes column k of the strip.
struct Masks {
    std::uint64_t water = 0, oil = 0, empty = 0;
    std::uint64_t exact = 0; // Water holding exactly one full cell
    std::uint64_t full = 0;  // the Full mark of the previous column pass
};

// The face law with every setting resolved for one chunk (rested chunks use other
// damping), for the kinds of face that make up nearly all of a moving pool and its
// falls. Everything else is left to the literal law in world_wave.inc.
struct FaceLaw {
    std::int32_t smoothing = 0, calm = 0, calm_shift = 0, damp_shift = 0, gain = 0;
    std::int32_t rest_head = 0, stick = 0, level_shift = 0, share_shift = 0;
    std::int32_t coast = 0, draw = 0, deep_draw = 0, draw_head = 0;
    // Sealed stacks:
    std::int32_t lid_gain = 0, lid_damp_shift = 0, lid_rest_head = 0;
    // Falling Water:
    std::int32_t loose_gain = 0, stream = 0, pour_shift = 0, maximum = 0;
    bool drawing = false;       // spill is on: a bulk face may exceed coast
    bool deep_stacks = false;   // `gain` is only right between stacks of three rows or more
};
// One row of a strip and what it touches: element 0 is the cell or face west of
// column 0, so column k is element k + 1; two cells east of the last column follow.
struct FaceRow {
    alignas(32) std::int32_t prior[72], heads[72], mass[72];
    std::uint8_t meta[96];
    std::uint8_t below[96]; // the same columns one row down
};
struct Faces {
    std::uint64_t done = 0;   // faces whose flux was written
    std::uint64_t relief = 0; // whole units falling Water sheds through them this round
    bool moving = false;      // any of them is not zero
};
// Bits of the derived cell marks, as in World::WaveChunk.
inline constexpr std::uint8_t kGain = 3, kNormal = 1, kConfined = 2, kFull = 4, kSolid = 8, kWet = 16;
inline constexpr int kDepthShift = 5, kFalling = 6;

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

struct Contents { std::uint64_t water = 0, empty = 0; };

// Which of 64 cells hold Water and which hold nothing.
inline Contents contents(const void* row, std::uint32_t water) noexcept {
    std::uint8_t w[64], e[64];
    const auto* bytes = static_cast<const unsigned char*>(row);
    for (std::int32_t k = 0; k < 64; ++k) {
        std::uint16_t material;
        std::memcpy(&material, bytes + static_cast<std::size_t>(k) * 8U, sizeof(material));
        w[k] = material == water;
        e[k] = material == 0U;
    }
    return {pack(w, 64), pack(e, 64)};
}

// Which of 64 cells a body covers.
inline std::uint64_t covered(const std::uint16_t* bodies) noexcept {
    std::uint8_t c[64];
    for (std::int32_t k = 0; k < 64; ++k) c[k] = bodies[k] != 0U;
    return pack(c, 64);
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

// Faces that carry nothing: a solid on either side, no Water on either side, or two
// wet cells below every responding band. `pressed` keeps Water beside a solid out,
// because the solid may be a body that has to feel it. meta[0] is the west cell.
inline std::uint64_t zero_faces(std::int32_t* flux, const std::uint8_t* meta, std::uint64_t todo, bool pressed, std::int32_t columns) noexcept {
    std::uint64_t zero = 0;
    for (std::int32_t k = 0; k < columns; ++k) {
        const auto a = meta[k + 1], b = meta[k + 2];
        const auto any = static_cast<std::uint8_t>(a | b), both = static_cast<std::uint8_t>(a & b);
        const bool wet = (any & kWet) != 0U;
        const bool nothing = !wet || ((any & kSolid) != 0U && !pressed) || ((both & kWet) != 0U && (any & kGain) == 0U);
        zero |= static_cast<std::uint64_t>(nothing) << k;
    }
    zero &= todo;
    for (std::int32_t k = 0; k < columns; ++k) if (((zero >> k) & 1U) != 0U) flux[k] = 0;
    return zero;
}

inline Faces faces(std::int32_t*, const FaceRow&, std::uint64_t, const std::uint32_t*, std::uint32_t, bool, const FaceLaw&, std::int32_t) noexcept {
    return {}; // the literal face law handles every face
}
inline void masses(const void* row, std::int32_t* out, std::int32_t columns) noexcept {
    const auto* bytes = static_cast<const unsigned char*>(row);
    for (std::int32_t k = 0; k < columns; ++k) {
        std::uint64_t word;
        std::memcpy(&word, bytes + static_cast<std::size_t>(k) * 8U, sizeof(word));
        out[k] = static_cast<std::int32_t>((word >> 16U) & 65535U);
    }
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

CYBERSAND_WAVE_AVX2_TARGET inline portable::Contents contents(const void* row, std::uint32_t water) noexcept {
    portable::Contents result;
    const auto* bytes = static_cast<const unsigned char*>(row);
    const auto materials = _mm256_set1_epi32(65535), is_water = _mm256_set1_epi32(static_cast<int>(water)), zero = _mm256_setzero_si256();
    for (std::int32_t k = 0; k < 64; k += 8) {
        const auto material = _mm256_and_si256(low_words(bytes + static_cast<std::size_t>(k) * 8U), materials);
        result.water |= lanes(_mm256_cmpeq_epi32(material, is_water)) << k;
        result.empty |= lanes(_mm256_cmpeq_epi32(material, zero)) << k;
    }
    return result;
}

CYBERSAND_WAVE_AVX2_TARGET inline std::uint64_t covered(const std::uint16_t* bodies) noexcept {
    std::uint64_t result = 0;
    const auto zero = _mm256_setzero_si256();
    for (std::int32_t k = 0; k < 64; k += 32) {
        const auto a = _mm256_cmpeq_epi16(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(bodies + k)), zero);
        const auto b = _mm256_cmpeq_epi16(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(bodies + k + 16)), zero);
        const auto free = _mm256_permute4x64_epi64(_mm256_packs_epi16(a, b), 0xD8);
        result |= static_cast<std::uint64_t>(~static_cast<std::uint32_t>(_mm256_movemask_epi8(free))) << k;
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
CYBERSAND_WAVE_AVX2_TARGET inline __m256i all(int value) noexcept { return _mm256_set1_epi32(value); }
CYBERSAND_WAVE_AVX2_TARGET inline __m256i is(__m256i marks, int bits, int value) noexcept {
    return _mm256_cmpeq_epi32(_mm256_and_si256(marks, all(bits)), all(value));
}
// Resting Water with ordinary gain: the only neighbour smoothing listens to.
CYBERSAND_WAVE_AVX2_TARGET inline __m256i joins(__m256i marks) noexcept {
    return _mm256_and_si256(is(marks, kWet | kGain, kWet | kNormal), _mm256_cmpgt_epi32(all(kFalling), _mm256_srli_epi32(marks, kDepthShift)));
}
CYBERSAND_WAVE_AVX2_TARGET inline __m256i bounded(__m256i value, __m256i most) noexcept { // |value| <= most
    return _mm256_cmpeq_epi32(_mm256_max_epi32(_mm256_abs_epi32(value), most), most);
}

CYBERSAND_WAVE_AVX2_TARGET inline void masses(const void* row, std::int32_t* out, std::int32_t columns) noexcept {
    if ((columns & 7) != 0) { portable::masses(row, out, columns); return; }
    const auto* bytes = static_cast<const unsigned char*>(row);
    for (std::int32_t k = 0; k < columns; k += 8)
        _mm256_storeu_si256(reinterpret_cast<__m256i*>(out + k), _mm256_srli_epi32(low_words(bytes + static_cast<std::size_t>(k) * 8U), 16));
}

CYBERSAND_WAVE_AVX2_TARGET inline std::uint64_t zero_faces(std::int32_t* flux, const std::uint8_t* meta, std::uint64_t todo, bool pressed,
                                                           std::int32_t columns) noexcept {
    if ((columns & 15) != 0) return portable::zero_faces(flux, meta, todo, pressed, columns);
    const auto none = _mm_setzero_si128();
    const auto wet = _mm_set1_epi8(static_cast<char>(kWet)), solid = _mm_set1_epi8(static_cast<char>(kSolid)), gain = _mm_set1_epi8(static_cast<char>(kGain));
    std::uint64_t zero = 0;
    for (std::int32_t k = 0; k < columns; k += 16) {
        const auto a = _mm_loadu_si128(reinterpret_cast<const __m128i*>(meta + k + 1));
        const auto b = _mm_loadu_si128(reinterpret_cast<const __m128i*>(meta + k + 2));
        const auto any = _mm_or_si128(a, b), both = _mm_and_si128(a, b);
        const auto dry = _mm_cmpeq_epi8(_mm_and_si128(any, wet), none);
        const auto deep = _mm_and_si128(_mm_cmpeq_epi8(_mm_and_si128(both, wet), wet), _mm_cmpeq_epi8(_mm_and_si128(any, gain), none));
        auto nothing = _mm_or_si128(dry, deep);
        if (!pressed) nothing = _mm_or_si128(nothing, _mm_cmpeq_epi8(_mm_and_si128(any, solid), solid));
        zero |= static_cast<std::uint64_t>(static_cast<std::uint32_t>(_mm_movemask_epi8(nothing))) << k;
    }
    zero &= todo;
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto here = (zero >> k) & 255U;
        if (here == 0U) continue;
        auto* const at = reinterpret_cast<__m256i*>(flux + k);
        _mm256_storeu_si256(at, _mm256_andnot_si256(spread(here), _mm256_loadu_si256(at)));
    }
    return zero;
}

// Eight faces at a time, for the faces in `todo`. Three kinds of pair are taken:
//   resting   two full resting cells; ordinary gain with smoothing, or sealed;
//   falling   two unsupported cells;
//   shedding  an unsupported cell beside Empty air (needs the row below).
// A pair whose numbers could leave 32 bits is left to the literal law.
CYBERSAND_WAVE_AVX2_TARGET inline Faces faces(std::int32_t* flux, const FaceRow& row, std::uint64_t todo, const std::uint32_t* key,
                                              std::uint32_t phase, bool has_below, const FaceLaw& law, std::int32_t columns) noexcept {
    Faces result;
    if ((columns & 7) != 0) return result;
    const auto zero = _mm256_setzero_si256(), one = all(1), ones = all(-1);
    const auto calm_shift = _mm_cvtsi32_si128(law.calm_shift), damp_shift = _mm_cvtsi32_si128(law.damp_shift), lid_damp = _mm_cvtsi32_si128(law.lid_damp_shift);
    const auto share_shift = _mm_cvtsi32_si128(law.share_shift), pour_shift = _mm_cvtsi32_si128(law.pour_shift);
    const auto drawn_deep = all(law.deep_draw != 0 ? std::min(law.draw, law.deep_draw) : law.draw);
    auto relief = _mm256_setzero_si256();
    for (std::int32_t k = 0; k < columns; k += 8) {
        const auto here = (todo >> k) & 255U;
        if (here == 0U) continue;
        const auto a = wide(row.meta + k + 1), b = wide(row.meta + k + 2);
        const auto depth_a = _mm256_srli_epi32(a, kDepthShift), depth_b = _mm256_srli_epi32(b, kDepthShift);
        const auto both = _mm256_and_si256(a, b);
        const auto depth = _mm256_max_epi32(depth_a, depth_b);
        const auto full = _mm256_and_si256(is(both, kWet | kFull, kWet | kFull), _mm256_cmpgt_epi32(all(kFalling), depth));
        const auto lid = _mm256_and_si256(full, _mm256_or_si256(is(a, kGain, kConfined), is(b, kGain, kConfined)));
        auto pool = _mm256_andnot_si256(lid, _mm256_and_si256(full, _mm256_or_si256(is(a, kGain, kNormal), is(b, kGain, kNormal))));
        if (law.deep_stacks) pool = _mm256_and_si256(pool, _mm256_and_si256(is(both, kGain, kNormal),
            _mm256_cmpgt_epi32(_mm256_min_epi32(depth_a, depth_b), one)));
        const auto falls_a = _mm256_cmpeq_epi32(depth_a, all(kFalling)), falls_b = _mm256_cmpeq_epi32(depth_b, all(kFalling));
        const auto falling = _mm256_and_si256(falls_a, falls_b);
        const auto shedding = !has_below ? zero
            : _mm256_or_si256(_mm256_and_si256(falls_a, _mm256_cmpeq_epi32(b, zero)), _mm256_and_si256(falls_b, _mm256_cmpeq_epi32(a, zero)));
        const auto loose = _mm256_or_si256(falling, shedding);
        auto take = _mm256_and_si256(spread(here), _mm256_or_si256(_mm256_or_si256(pool, lid), loose));
        if (_mm256_testz_si256(take, take)) continue;

        auto flow = load(flux + k);
        take = _mm256_and_si256(take, bounded(flow, _mm256_blendv_epi8(all(1 << 28), all(1 << 22), pool)));
        if (law.smoothing != 0 && !_mm256_testz_si256(pool, take)) {
            // Anything but connected resting Water is a zero gradient.
            const auto west = _mm256_blendv_epi8(flow, load(row.prior + k), joins(wide(row.meta + k)));
            const auto east = _mm256_blendv_epi8(flow, load(row.prior + k + 2), joins(wide(row.meta + k + 3)));
            const auto fits = _mm256_and_si256(bounded(west, all(1 << 22)), bounded(east, all(1 << 22)));
            take = _mm256_andnot_si256(_mm256_andnot_si256(fits, pool), take);
            const auto curve = _mm256_sub_epi32(_mm256_add_epi32(west, east), _mm256_slli_epi32(flow, 1));
            const auto scaled = _mm256_mullo_epi32(curve, all(law.smoothing));
            // Division by 256 toward zero, as in the literal law.
            const auto bias = _mm256_and_si256(_mm256_srai_epi32(scaled, 31), all(255));
            flow = _mm256_add_epi32(flow, _mm256_and_si256(pool, _mm256_srai_epi32(_mm256_add_epi32(scaled, bias), 8)));
        }
        const auto head = _mm256_sub_epi32(load(row.heads + k + 1), load(row.heads + k + 2));
        const auto steep = _mm256_abs_epi32(head);
        const auto gain = _mm256_blendv_epi8(_mm256_blendv_epi8(all(law.gain), all(law.loose_gain), loose), all(law.lid_gain), lid);
        take = _mm256_and_si256(take, _mm256_cmpgt_epi32(all((1 << 29) / std::max({1, law.gain, law.loose_gain, law.lid_gain})), steep));
        const auto taken = lanes(take);
        if (taken == 0U) continue;

        const auto speed = _mm256_abs_epi32(flow);
        const auto damped = _mm256_blendv_epi8(_mm256_srl_epi32(speed, damp_shift), _mm256_srl_epi32(speed, lid_damp), lid);
        const auto lost = _mm256_max_epi32(one, _mm256_blendv_epi8(damped, _mm256_srl_epi32(speed, calm_shift), _mm256_cmpgt_epi32(all(law.calm), speed)));
        flow = _mm256_add_epi32(_mm256_sub_epi32(flow, _mm256_sign_epi32(lost, flow)), _mm256_mullo_epi32(head, gain));
        const auto even = _mm256_blendv_epi8(all(law.rest_head), all(law.lid_rest_head), lid);
        const auto level = _mm256_andnot_si256(shedding, _mm256_andnot_si256(_mm256_cmpgt_epi32(steep, even),
                                                                            _mm256_cmpgt_epi32(all(law.stick), _mm256_abs_epi32(flow))));
        flow = _mm256_andnot_si256(level, flow);

        const auto east = _mm256_cmpgt_epi32(flow, zero);
        const auto mass_a = load(row.mass + k + 1), mass_b = load(row.mass + k + 2);
        const auto donor = _mm256_blendv_epi8(mass_b, mass_a, east), other = _mm256_blendv_epi8(mass_a, mass_b, east);
        const auto along = _mm256_cmpeq_epi32(_mm256_cmpgt_epi32(head, zero), east);
        const auto downhill = _mm256_and_si256(along, _mm256_srlv_epi32(steep, _mm256_add_epi32(depth, all(law.level_shift))));
        auto carry = all(law.coast);
        if (law.drawing) {
            const auto feeds = _mm256_or_si256(along, _mm256_xor_si256(_mm256_cmpgt_epi32(steep, all(law.draw_head)), ones));
            const auto drawn = _mm256_blendv_epi8(all(law.draw), drawn_deep, _mm256_cmpgt_epi32(depth, all(2)));
            carry = _mm256_blendv_epi8(carry, _mm256_max_epi32(carry, drawn), feeds);
        }
        auto units = _mm256_min_epi32(_mm256_srl_epi32(donor, share_shift), _mm256_max_epi32(carry, downhill));
        auto sheds = zero;
        if (!_mm256_testz_si256(loose, take)) {
            // Only the dense part of a stream spreads, into half the room there is.
            const auto spare = _mm256_srli_epi32(_mm256_max_epi32(zero, _mm256_sub_epi32(donor, all(law.stream))), 1);
            const auto room = _mm256_srli_epi32(_mm256_max_epi32(zero, _mm256_sub_epi32(all(law.maximum), other)), 1);
            auto open = falling;
            if (has_below) { // Air over nothing that could hold Water up.
                const auto under = _mm256_blendv_epi8(wide(row.below + k + 1), wide(row.below + k + 2), east);
                const auto free = _mm256_andnot_si256(is(under, kSolid, kSolid), _mm256_or_si256(is(under, kWet, 0),
                    _mm256_cmpeq_epi32(_mm256_srli_epi32(under, kDepthShift), all(kFalling))));
                open = _mm256_or_si256(open, _mm256_and_si256(shedding, free));
            }
            const auto shed = _mm256_blendv_epi8(_mm256_srl_epi32(donor, pour_shift), _mm256_min_epi32(spare, room), open);
            units = _mm256_blendv_epi8(units, shed, loose);
            sheds = _mm256_and_si256(_mm256_and_si256(take, open), loose);
        }
        units = _mm256_min_epi32(units, _mm256_srli_epi32(_mm256_sub_epi32(all(65535), other), 1));
        const auto cap = _mm256_slli_epi32(units, 12);
        flow = _mm256_max_epi32(_mm256_min_epi32(flow, cap), _mm256_sub_epi32(zero, cap));
        auto* const at = reinterpret_cast<__m256i*>(flux + k);
        _mm256_storeu_si256(at, _mm256_blendv_epi8(_mm256_loadu_si256(at), flow, take));
        if (!_mm256_testz_si256(sheds, sheds)) {
            const auto dither = _mm256_and_si256(_mm256_add_epi32(_mm256_loadu_si256(reinterpret_cast<const __m256i*>(key + k)),
                all(static_cast<int>(phase))), all(4095));
            relief = _mm256_add_epi32(relief, _mm256_and_si256(sheds, _mm256_abs_epi32(_mm256_srai_epi32(_mm256_add_epi32(flow, dither), 12))));
        }
        result.done |= taken << k;
        result.moving = result.moving || !_mm256_testz_si256(flow, take);
    }
    alignas(32) std::int32_t sums[8];
    _mm256_store_si256(reinterpret_cast<__m256i*>(sums), relief);
    for (const auto sum : sums) result.relief += static_cast<std::uint64_t>(sum);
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
    decltype(&portable::masses) masses = portable::masses;
    decltype(&portable::zero_faces) zero_faces = portable::zero_faces;
    decltype(&portable::faces) faces = portable::faces;
    decltype(&portable::transfers) transfers = portable::transfers;
    decltype(&portable::contents) contents = portable::contents;
    decltype(&portable::covered) covered = portable::covered;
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
        kernels = {avx2::classify, avx2::tally, avx2::pool_heads, avx2::dry_cells, avx2::masses, avx2::zero_faces, avx2::faces, avx2::transfers,
                   avx2::contents, avx2::covered, true};
#endif
    (void)allow_vector;
    return kernels;
}

} // namespace cybersand::detail::wave_rows
