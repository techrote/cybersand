#include "../../godot/native_extension/workbench_extent.hpp"

#include <cstdint>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace {
std::uint64_t checks = 0;
void require(bool value, const char* reason) {
    ++checks;
    if (!value) throw std::runtime_error(reason);
}
}

int main() {
    using cybersand::workbench::valid_extent;
    try {
        require(valid_extent(256, 256), "native controlled-fixture minimum changed");
        require(valid_extent(512, 512), "ordinary minimum refused");
        require(valid_extent(2048, 2048), "legacy maximum refused");
        require(valid_extent(8192, 1024) && valid_extent(1024, 8192), "eight-megacell transect refused");
        require(valid_extent(4096, 2048) && valid_extent(2048, 4096), "equal-area mature forest refused");
        require(!valid_extent(8192, 1088) && !valid_extent(1088, 8192), "one row of chunks exceeds the cell budget");
        require(!valid_extent(8192, 8192), "side maximum incorrectly admitted a 64-megacell square");
        require(!valid_extent(8256, 512) && !valid_extent(512, 8256), "overlong narrow canvas passed");
        require(!valid_extent(192, 1024) && !valid_extent(1024, 192), "below-minimum canvas passed");
        require(!valid_extent(8191, 1024) && !valid_extent(1024, 1023), "non-chunk-aligned canvas passed");
        for (const auto invalid : {std::int64_t{0}, std::int64_t{-1},
                                  std::numeric_limits<std::int64_t>::min(),
                                  std::numeric_limits<std::int64_t>::max()}) {
            require(!valid_extent(invalid, 1024) && !valid_extent(1024, invalid),
                    "invalid signed extent passed or overflowed");
        }
        // Exhaust the small admission lattice without constructing any World.
        // This checks the area envelope independently via bounded division.
        for (std::int64_t width = 256; width <= 8256; width += 64) {
            for (std::int64_t height = 256; height <= 8256; height += 64) {
                const bool expected = width <= 8192 && height <= 8192 && height <= 8'388'608 / width;
                require(valid_extent(width, height) == expected, "extent envelope differs from finite division control");
                require(valid_extent(width, height) == valid_extent(height, width), "canvas capacity is orientation-dependent");
            }
        }
        std::cout << "WORKBENCH_EXTENT PASS checks=" << checks << '\n';
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "WORKBENCH_EXTENT FAIL " << error.what() << '\n';
        return 1;
    }
}
