#pragma once

#include <cstddef>
#include <cstdint>

namespace cybersand::bit_rows {

// Word index and bit position of a non-negative offset in a packed row of
// 64-bit words (bit offset % 64 of word offset / 64). Both are computed in
// 64-bit arithmetic before any narrowing, so an offset at or beyond 2^32 keeps
// its exact word on 32-bit hosts. Callers guarantee the word index fits their
// validated size_t word count.
struct Position {
    std::size_t word = 0;
    unsigned bit = 0;
};

[[nodiscard]] constexpr Position position(std::int64_t offset) noexcept {
    const auto value = static_cast<std::uint64_t>(offset);
    return {static_cast<std::size_t>(value / 64U), static_cast<unsigned>(value % 64U)};
}

} // namespace cybersand::bit_rows
