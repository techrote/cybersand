#include "cybersand/workbench_canvas.hpp"
#include "cybersand/material_baseline.hpp"
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>

int main() try {
    using cybersand::workbench_canvas::valid;
    for (const auto pair : std::array<std::array<std::int64_t,2>,9>{{
            {{512,512}},{{768,512}},{{2048,512}},{{1024,1024}},{{2048,1024}},
            {{4096,1024}},{{8192,1024}},{{1024,8192}},{{4096,2048}}}})
        if (!valid(pair[0],pair[1])) throw std::runtime_error("supported extent refused");
    for (const auto pair : std::array<std::array<std::int64_t,2>,7>{{
            {{0,512}},{{511,512}},{{513,512}},{{8256,512}},{{8192,1088}},
            {{4096,4096}},{{2147483647,2147483647}}}})
        if (valid(pair[0],pair[1])) throw std::runtime_error("invalid extent admitted");
    if (valid(256,256) || !valid(256,256,256)) throw std::runtime_error("legacy native admission changed");
    if (cybersand::material_baseline::byte_count(8192,1024) != 16777216U)
        throw std::runtime_error("principal material plane byte count differs");
    std::cout << "WORKBENCH_CANVAS PASS\n";
    return 0;
} catch(const std::exception& error) {
    std::cerr << error.what() << '\n';
    return 1;
}
