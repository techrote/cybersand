#include <cstddef>
#include <cstdint>

// Independent reducer over the captured bytes, not a World implementation.
extern "C" std::uint64_t pf_bridge_fnv(const char* data, std::size_t size) {
    std::uint64_t value = 1469598103934665603ULL;
    for (std::size_t i = 0; i < size; ++i) {
        value ^= static_cast<unsigned char>(data[i]);
        value *= 1099511628211ULL;
    }
    return value;
}
