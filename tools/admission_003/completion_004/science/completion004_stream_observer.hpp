#pragma once
// Diagnostic hook for an explicitly exported, identity-recorded source copy.
// Production repository sources never include this header.
#include <cstddef>
#include <cstdint>
#include <vector>
namespace completion004_observer {
extern bool active;
extern std::vector<std::uint8_t> bytes;
extern std::size_t policy_begin;
extern std::size_t policy_end;
extern unsigned policy_marks;
inline void byte(std::uint8_t value) noexcept {
    if (active) bytes.push_back(value);
}
inline void mark_policy(bool end) noexcept {
    if (!active) return;
    if (end) policy_end=bytes.size(); else policy_begin=bytes.size();
    ++policy_marks;
}
}
