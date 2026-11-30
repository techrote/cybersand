#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <span>
#include <string>

#if (defined(__x86_64__) || defined(__i386__)) && (defined(__GNUC__) || defined(__clang__)) && !defined(__EMSCRIPTEN__)
#define CYBERSAND_SHA256_X86_SHA 1
#include <cpuid.h>
#include <immintrin.h>
#endif

namespace cybersand {

// FIPS 180-4 SHA-256 for construction-time identity (liquid policy hashes).
// Not used on tick paths; no allocation beyond the caller's buffers.
class Sha256 final {
public:
    using Digest = std::array<std::uint8_t, 32>;

    Sha256() noexcept { reset(); }

    void reset() noexcept {
        state_ = {0x6a09e667U, 0xbb67ae85U, 0x3c6ef372U, 0xa54ff53aU,
                  0x510e527fU, 0x9b05688cU, 0x1f83d9abU, 0x5be0cd19U};
        buffered_ = 0;
        length_ = 0;
    }

    // Whole 64-byte blocks are compressed straight from the caller's bytes.
    // FIPS 180-4 output is independent of how input is split or which
    // compression path (portable or x86 SHA extensions) runs.
    void update(std::span<const std::uint8_t> bytes) noexcept {
        // An empty span may have a null data pointer; never hand it to memcpy,
        // even while a partial block is buffered.
        if (bytes.empty()) return;
        const std::uint8_t* data = bytes.data();
        std::size_t size = bytes.size();
        length_ += static_cast<std::uint64_t>(size);
        if (buffered_ != 0U) {
            const auto take = size < buffer_.size() - buffered_ ? size : buffer_.size() - buffered_;
            std::memcpy(buffer_.data() + buffered_, data, take);
            buffered_ += take; data += take; size -= take;
            if (buffered_ < buffer_.size()) return;
            compress_blocks(buffer_.data(), 1U);
            buffered_ = 0;
        }
        if (const auto blocks = size / buffer_.size(); blocks != 0U) {
            compress_blocks(data, blocks);
            data += blocks * buffer_.size(); size -= blocks * buffer_.size();
        }
        if (size != 0U) {
            std::memcpy(buffer_.data(), data, size);
            buffered_ = size;
        }
    }

    [[nodiscard]] Digest finish() noexcept {
        const auto bit_length = length_ * 8U;
        buffer_[buffered_++] = 0x80U;
        if (buffered_ > 56U) {
            while (buffered_ < buffer_.size()) buffer_[buffered_++] = 0U;
            compress_blocks(buffer_.data(), 1U);
            buffered_ = 0;
        }
        while (buffered_ < 56U) buffer_[buffered_++] = 0U;
        for (int shift = 56; shift >= 0; shift -= 8)
            buffer_[buffered_++] = static_cast<std::uint8_t>(bit_length >> shift);
        compress_blocks(buffer_.data(), 1U);
        Digest digest{};
        for (std::size_t i = 0; i < state_.size(); ++i) {
            for (std::size_t b = 0; b < 4U; ++b)
                digest[i * 4U + b] = static_cast<std::uint8_t>(state_[i] >> (24U - 8U * b));
        }
        reset();
        return digest;
    }

    [[nodiscard]] static Digest of(std::span<const std::uint8_t> bytes) noexcept {
        Sha256 hash;
        hash.update(bytes);
        return hash.finish();
    }

    // Regression control for streaming callers: compress only with the portable
    // path from now on. The digest is unchanged.
    void use_portable_compression() noexcept { portable_only_ = true; }

    // Regression control: the same digest using only the portable compression.
    [[nodiscard]] static Digest portable_of(std::span<const std::uint8_t> bytes) noexcept {
        Sha256 hash;
        hash.portable_only_ = true;
        hash.update(bytes);
        return hash.finish();
    }

    // True when this process uses the x86 SHA extensions for compression.
    [[nodiscard]] static bool hardware_accelerated() noexcept {
#ifdef CYBERSAND_SHA256_X86_SHA
        static const bool available = [] {
            unsigned a = 0, b = 0, c = 0, d = 0;
            if (!__get_cpuid(1, &a, &b, &c, &d)) return false;
            const bool ssse3 = (c >> 9U) & 1U, sse41 = (c >> 19U) & 1U;
            if (!__get_cpuid_count(7, 0, &a, &b, &c, &d)) return false;
            return ssse3 && sse41 && ((b >> 29U) & 1U);
        }();
        return available;
#else
        return false;
#endif
    }

    [[nodiscard]] static std::string hex(const Digest& digest) {
        static constexpr char kDigits[] = "0123456789abcdef";
        std::string result(digest.size() * 2U, '0');
        for (std::size_t i = 0; i < digest.size(); ++i) {
            result[i * 2U] = kDigits[digest[i] >> 4U];
            result[i * 2U + 1U] = kDigits[digest[i] & 0x0fU];
        }
        return result;
    }

private:
    [[nodiscard]] static constexpr std::uint32_t rotr(std::uint32_t value, unsigned bits) noexcept {
        return (value >> bits) | (value << (32U - bits));
    }

    void compress_blocks(const std::uint8_t* data, std::size_t blocks) noexcept {
#ifdef CYBERSAND_SHA256_X86_SHA
        if (!portable_only_ && hardware_accelerated()) {
            compress_x86_sha(state_.data(), data, blocks);
            return;
        }
#endif
        for (; blocks != 0U; --blocks, data += 64) compress_portable(data);
    }

    static constexpr std::array<std::uint32_t, 64> kRound{
            0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU, 0x59f111f1U,
            0x923f82a4U, 0xab1c5ed5U, 0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U,
            0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U, 0xc19bf174U, 0xe49b69c1U, 0xefbe4786U,
            0x0fc19dc6U, 0x240ca1ccU, 0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU,
            0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U, 0xc6e00bf3U, 0xd5a79147U,
            0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU, 0x53380d13U,
            0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U, 0xa2bfe8a1U, 0xa81a664bU,
            0xc24b8b70U, 0xc76c51a3U, 0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U,
            0x19a4c116U, 0x1e376c08U, 0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU,
            0x5b9cca4fU, 0x682e6ff3U, 0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U,
            0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U};

#ifdef CYBERSAND_SHA256_X86_SHA
    // Intel SHA-extension compression of whole blocks (four rounds per step).
    __attribute__((target("sha,sse4.1,ssse3")))
    static void compress_x86_sha(std::uint32_t* state, const std::uint8_t* data, std::size_t blocks) noexcept {
        const __m128i mask = _mm_set_epi64x(0x0c0d0e0f08090a0bULL, 0x0405060700010203ULL);
        __m128i tmp = _mm_loadu_si128(reinterpret_cast<const __m128i*>(state));
        __m128i state1 = _mm_loadu_si128(reinterpret_cast<const __m128i*>(state + 4));
        tmp = _mm_shuffle_epi32(tmp, 0xB1);
        state1 = _mm_shuffle_epi32(state1, 0x1B);
        __m128i state0 = _mm_alignr_epi8(tmp, state1, 8);
        state1 = _mm_blend_epi16(state1, tmp, 0xF0);
        for (; blocks != 0U; --blocks, data += 64) {
            const __m128i abef = state0, cdgh = state1;
            __m128i m[4];
            for (int i = 0; i < 16; ++i) {
                if (i < 4) m[i] = _mm_shuffle_epi8(
                    _mm_loadu_si128(reinterpret_cast<const __m128i*>(data + 16 * i)), mask);
                __m128i msg = _mm_add_epi32(m[i & 3],
                    _mm_loadu_si128(reinterpret_cast<const __m128i*>(kRound.data() + 4 * i)));
                state1 = _mm_sha256rnds2_epu32(state1, state0, msg);
                if (i >= 3 && i <= 14) {
                    const __m128i carried = _mm_alignr_epi8(m[i & 3], m[(i + 3) & 3], 4);
                    m[(i + 1) & 3] = _mm_sha256msg2_epu32(_mm_add_epi32(m[(i + 1) & 3], carried), m[i & 3]);
                }
                msg = _mm_shuffle_epi32(msg, 0x0E);
                state0 = _mm_sha256rnds2_epu32(state0, state1, msg);
                if (i >= 1 && i <= 12) m[(i + 3) & 3] = _mm_sha256msg1_epu32(m[(i + 3) & 3], m[i & 3]);
            }
            state0 = _mm_add_epi32(state0, abef);
            state1 = _mm_add_epi32(state1, cdgh);
        }
        tmp = _mm_shuffle_epi32(state0, 0x1B);
        state1 = _mm_shuffle_epi32(state1, 0xB1);
        state0 = _mm_blend_epi16(tmp, state1, 0xF0);
        state1 = _mm_alignr_epi8(state1, tmp, 8);
        _mm_storeu_si128(reinterpret_cast<__m128i*>(state), state0);
        _mm_storeu_si128(reinterpret_cast<__m128i*>(state + 4), state1);
    }
#endif

    void compress_portable(const std::uint8_t* block) noexcept {
        std::array<std::uint32_t, 64> w{};
        for (std::size_t i = 0; i < 16U; ++i) {
            w[i] = (static_cast<std::uint32_t>(block[i * 4U]) << 24U) |
                   (static_cast<std::uint32_t>(block[i * 4U + 1U]) << 16U) |
                   (static_cast<std::uint32_t>(block[i * 4U + 2U]) << 8U) |
                   static_cast<std::uint32_t>(block[i * 4U + 3U]);
        }
        for (std::size_t i = 16; i < 64U; ++i) {
            const auto s0 = rotr(w[i - 15U], 7U) ^ rotr(w[i - 15U], 18U) ^ (w[i - 15U] >> 3U);
            const auto s1 = rotr(w[i - 2U], 17U) ^ rotr(w[i - 2U], 19U) ^ (w[i - 2U] >> 10U);
            w[i] = w[i - 16U] + s0 + w[i - 7U] + s1;
        }
        auto [a, b, c, d, e, f, g, h] = state_;
        for (std::size_t i = 0; i < 64U; ++i) {
            const auto t1 = h + (rotr(e, 6U) ^ rotr(e, 11U) ^ rotr(e, 25U)) +
                            ((e & f) ^ (~e & g)) + kRound[i] + w[i];
            const auto t2 = (rotr(a, 2U) ^ rotr(a, 13U) ^ rotr(a, 22U)) +
                            ((a & b) ^ (a & c) ^ (b & c));
            h = g; g = f; f = e; e = d + t1;
            d = c; c = b; b = a; a = t1 + t2;
        }
        state_[0] += a; state_[1] += b; state_[2] += c; state_[3] += d;
        state_[4] += e; state_[5] += f; state_[6] += g; state_[7] += h;
    }

    std::array<std::uint32_t, 8> state_{};
    std::array<std::uint8_t, 64> buffer_{};
    std::size_t buffered_ = 0;
    std::uint64_t length_ = 0;
    bool portable_only_ = false;
};

}  // namespace cybersand
