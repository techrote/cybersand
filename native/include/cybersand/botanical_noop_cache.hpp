#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <new>
#include <vector>

namespace cybersand::detail {

// Disposable certificates only; never native cell or saved state. Packed bytes
// require exclusive source-byte ownership during a phase. The caller chooses
// the byte fallback when its chunk/core geometry cannot prove that ownership.
class BotanicalNoopCache final {
public:
    [[nodiscard]] static constexpr bool packed_geometry(
        std::int32_t chunk_size, std::int32_t core_size, std::uint32_t workers) noexcept {
        return workers == 1 || (chunk_size % 8 == 0 && core_size % 8 == 0);
    }

    [[nodiscard]] static constexpr std::size_t reservation_bytes(
        std::size_t cells, bool packed) noexcept {
        return packed ? cells / 8 + (cells % 8 != 0) : cells;
    }

    [[nodiscard]] bool empty() const noexcept { return bits_.empty(); }
    [[nodiscard]] bool allocation_refused() const noexcept { return allocation_refused_; }
    [[nodiscard]] std::size_t capacity() const noexcept { return bits_.capacity(); }

    // Coordinator only, after all source writers drain. Failure leaves literal
    // execution available and suppresses repeated allocation attempts.
    bool prepare(std::size_t cells, bool packed) noexcept {
        if (bits_.empty() && !allocation_refused_) {
            try {
                bits_.resize(reservation_bytes(cells, packed), 0);
                packed_ = packed;
            } catch (const std::bad_alloc&) {
                allocation_refused_ = true;
            }
        }
        return !bits_.empty();
    }

    [[nodiscard]] bool contains(std::size_t index) const noexcept {
        return (bits_[packed_ ? index >> 3U : index] & mask(index)) != 0;
    }

    void set(std::size_t index) noexcept {
        bits_[packed_ ? index >> 3U : index] |= mask(index);
    }

    void reset(std::size_t index) noexcept {
        bits_[packed_ ? index >> 3U : index] &= static_cast<std::uint8_t>(~mask(index));
    }

    // Coordinator only. Preserve every certificate outside the exact logical
    // interval, including the leading/trailing bits sharing an endpoint byte.
    void invalidate(std::size_t begin, std::size_t count) noexcept {
        if (count == 0 || bits_.empty()) return;
        if (!packed_) {
            std::fill_n(bits_.begin() + static_cast<std::ptrdiff_t>(begin), count, 0);
            return;
        }
        const auto end = begin + count - 1;
        const auto first = begin >> 3U, last = end >> 3U;
        const auto leading = static_cast<std::uint8_t>(0xffU << (begin & 7U));
        const auto trailing = static_cast<std::uint8_t>(0xffU >> (7U - (end & 7U)));
        if (first == last) {
            bits_[first] &= static_cast<std::uint8_t>(~(leading & trailing));
            return;
        }
        bits_[first] &= static_cast<std::uint8_t>(~leading);
        std::fill_n(bits_.begin() + static_cast<std::ptrdiff_t>(first + 1), last - first - 1, 0);
        bits_[last] &= static_cast<std::uint8_t>(~trailing);
    }

    void invalidate_all() noexcept { std::fill(bits_.begin(), bits_.end(), 0); }

private:
    [[nodiscard]] std::uint8_t mask(std::size_t index) const noexcept {
        return static_cast<std::uint8_t>(packed_ ? 1U << (index & 7U) : 1U);
    }

    std::vector<std::uint8_t> bits_;
    bool packed_ = false;
    bool allocation_refused_ = false;
};

} // namespace cybersand::detail
