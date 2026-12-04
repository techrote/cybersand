#include "cybersand/sha256.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <span>
#include <vector>

int main() {
    using cybersand::Sha256;
#ifdef __EMSCRIPTEN__
    if (Sha256::hardware_accelerated()) return 10;
#endif
    std::cerr << "hardware_accelerated=" << Sha256::hardware_accelerated() << '\n';
    constexpr std::array<std::size_t, 20> lengths{
        0, 1, 2, 7, 31, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129,
        255, 1024, 65537, 1000000};
    constexpr std::array<std::size_t, 7> chunks{1, 7, 55, 64, 65, 129, 4096};
    for (auto n : lengths) {
        for (unsigned pattern = 0; pattern < 3; ++pattern) {
            std::vector<std::uint8_t> backing(n + 1);
            auto input = std::span<std::uint8_t>(backing).subspan(1);
            for (std::size_t i = 0; i < n; ++i) {
                input[i] = static_cast<std::uint8_t>(pattern == 0 ? 0 :
                    pattern == 1 ? 97 : (i * 73U + (i >> 3U) * 19U + 41U) & 255U);
            }
            auto digest = Sha256::of(input);
            if (digest != Sha256::portable_of(input)) return 11;
            for (bool portable : {false, true}) {
                for (auto chunk : chunks) {
                    Sha256 h;
                    if (portable) h.use_portable_compression();
                    h.update({});
                    for (std::size_t offset = 0; offset < n;) {
                        const auto count = std::min(chunk, n - offset);
                        h.update(input.subspan(offset, count));
                        h.update({});
                        offset += count;
                    }
                    if (h.finish() != digest) return 12;
                    if (h.finish() != Sha256::of({})) return 13;
                    h.update(input);
                    if (h.finish() != digest) return 14;
                }
            }
            std::cout << n << ',' << pattern << ',' << Sha256::hex(digest) << '\n';
        }
    }
}
