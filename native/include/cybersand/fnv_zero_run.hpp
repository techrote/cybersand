#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <type_traits>

namespace cybersand {

// Exact FNV-1a-64 accumulation with batched zero bytes (WB800-06A).
//
// One FNV-1a step is `hash ^= byte; hash *= prime` in unsigned 64-bit modular
// arithmetic. For a zero byte the xor is the identity, so a run of n zero bytes
// is exactly `hash *= prime^n (mod 2^64)`. This accumulator counts pending zero
// bytes and applies them as one multiplication before the next non-zero byte
// and before value() returns, so its result equals the serial per-byte stream
// for every byte sequence, whatever the initial value. Integers enter in
// little-endian order of their unsigned two's-complement representation,
// exactly as the per-byte hash_integer helpers write them.
class ZeroRunFnv1a {
public:
    static constexpr std::uint64_t kPrime = 1099511628211ULL;

    explicit constexpr ZeroRunFnv1a(std::uint64_t initial) noexcept : hash_(initial) {}

    // prime^n mod 2^64.
    [[nodiscard]] static constexpr std::uint64_t prime_power(std::uint64_t n) noexcept {
        if (n < kSmall.size()) return kSmall[static_cast<std::size_t>(n)];
        std::uint64_t result = 1U;
        for (std::size_t bit = 0; n != 0U; ++bit, n >>= 1U)
            if ((n & 1U) != 0U) result *= kSquares[bit];
        return result;
    }

    constexpr void byte(std::uint8_t value) noexcept {
        if (value == 0U) {
            ++pending_zeros_;
            return;
        }
        flush();
        hash_ ^= value;
        hash_ *= kPrime;
    }

    template <typename Integer>
    constexpr void integer(Integer value) noexcept {
        static_assert(std::is_integral_v<Integer> && !std::is_same_v<Integer, bool>);
        using Unsigned = std::make_unsigned_t<Integer>;
        auto bits = static_cast<std::uint64_t>(static_cast<Unsigned>(value));
        for (std::size_t index = 0; index < sizeof(Integer); ++index) {
            // The remaining high-order bytes are all zero.
            if (bits == 0U) {
                pending_zeros_ += sizeof(Integer) - index;
                return;
            }
            byte(static_cast<std::uint8_t>(bits & 0xffU));
            bits >>= 8U;
        }
    }

    // Exactly `count` zero bytes.
    constexpr void zeros(std::uint64_t count) noexcept { pending_zeros_ += count; }

    [[nodiscard]] constexpr std::uint64_t value() noexcept {
        flush();
        return hash_;
    }

private:
    static constexpr std::array<std::uint64_t, 65> kSmall = [] {
        std::array<std::uint64_t, 65> table{};
        table[0] = 1U;
        for (std::size_t i = 1; i < table.size(); ++i) table[i] = table[i - 1U] * kPrime;
        return table;
    }();
    // prime^(2^k) mod 2^64.
    static constexpr std::array<std::uint64_t, 64> kSquares = [] {
        std::array<std::uint64_t, 64> table{};
        table[0] = kPrime;
        for (std::size_t i = 1; i < table.size(); ++i) table[i] = table[i - 1U] * table[i - 1U];
        return table;
    }();

    constexpr void flush() noexcept {
        if (pending_zeros_ != 0U) {
            hash_ *= prime_power(pending_zeros_);
            pending_zeros_ = 0U;
        }
    }

    std::uint64_t hash_;
    std::uint64_t pending_zeros_ = 0U;
};

} // namespace cybersand
